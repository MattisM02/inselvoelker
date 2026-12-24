extends Node
## Aufbau NEU („Dorf“): Gameplay-Mitschnitt aller Funktionen am echten Bildschirm (d_screen.gd), gesteuert über
## dieselben Eingaben wie im Spiel (Fadenkreuz, Enter, X, Y). Braucht ein Fenster.
## Speichert jedes Bild selbst in Fenstergröße (Godots Filmschreiber kann nur die Projektgröße 1280×720) als
## <ordner>/bild/f_00001.jpg und daneben die Zeitleiste der Beschriftungen (zeitleiste.json: Bildnummer und Text aus
## dorf_film.json); tools/dorf_film.py baut daraus den Film mit Streifen unter dem Bild.
## Aufruf: godot --audio-driver Dummy --screen 1 --resolution 1920x1080 --fixed-fps 30 --path .
##         res://tools/dorf_film.tscn -- --out=<ordner> [--bis=<bilder>] [--trocken]

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const KB := -1

var _out := ""
var scr
var game: DGame
var _frame := 0
var _limit := 0
var _done := false
var _dry := false
var _marks: Array = []
var _texts := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a == "--trocken":
			# Probe des Drehbuchs: keine Bilder, nur Zeitleiste und Stand am Ende.
			_dry = true
		if a.begins_with("--bis="):
			_limit = int(a.get_slice("=", 1))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_film: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out.path_join("bild"))
	_texts = JSON.parse_string(FileAccess.get_file_as_string("res://tools/dorf_film.json"))
	DSave.dir = _out.path_join("spielstand")
	DSave.delete()
	get_tree().process_frame.connect(_tick)
	RenderingServer.frame_post_draw.connect(_grab)
	_open()
	_run.call_deferred()


## Der Zeiger bleibt das Fadenkreuz, selbst wenn die echte Maus das Fenster streift.
func _tick() -> void:
	if is_instance_valid(scr):
		scr._mouse = false


## Jedes gezeichnete Bild wird abgelegt (auch in der Pause).
func _grab() -> void:
	if _done:
		return
	_frame += 1
	if not _dry:
		get_viewport().get_texture().get_image().save_jpg("%s/bild/f_%05d.jpg" % [_out, _frame], 0.9)
	if _limit > 0 and _frame >= _limit:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var built := 0
	for b in game.buildings:
		if bool(b.done):
			built += 1
	print("DORF_FILM bilder=%d gebaeude=%d/%d insulaner=%d waffen=%d waechter=%d" % [_frame, built, game.buildings.size(),
		game.pop(0), game.arms(0), game.guards(0).size()])
	var f := FileAccess.open(_out.path_join("zeitleiste.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": 30, "frames": _frame, "marks": _marks}))
	f.close()
	get_tree().quit()


func _open() -> void:
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": KB, "people": "bergvolk", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr._mouse = false
	game = scr.game


## Beschriftung ab dem nächsten Bild.
func cap(key: String) -> void:
	_marks.append([_frame + 1, str(_texts.get(key, key))])


func wait(seconds: float) -> void:
	for k in int(seconds * 30.0):
		await get_tree().process_frame


## Kamera gleitet in der Zeit zum neuen Blick (NAN = bleibt).
func glide(at: Vector2, seconds: float, dist := NAN, pitch := NAN, yaw := NAN) -> void:
	var w = scr.world
	var a0: Vector2 = w.cam_at
	var d0: float = w.cam_dist
	var p0: float = w.cam_pitch
	var y0: float = w.cam_yaw
	var n := maxi(1, int(seconds * 30.0))
	for k in n:
		var t := smoothstep(0.0, 1.0, float(k + 1) / n)
		w.cam_at = a0.lerp(at, t)
		if not is_nan(dist):
			w.cam_dist = lerpf(d0, dist, t)
		if not is_nan(pitch):
			w.cam_pitch = lerpf(p0, pitch, t)
		if not is_nan(yaw):
			w.cam_yaw = lerpf(y0, yaw, t)
		await get_tree().process_frame


func press(cmd: StringName) -> void:
	scr._on_pressed(KB, cmd)


func home() -> Vector2:
	return game.players[0].start


func nearest(kind: String, at: Vector2) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for nd in game.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0 and game.workers_at("n", int(nd.id)) < game.slots_at("n", int(nd.id)):
			var d := at.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = nd
	return best


func patch(kind: String) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1e9
	for pt in game.patches:
		var at := Vector2(pt.x, pt.z)
		if str(pt.kind) == kind and at.distance_to(home()) < best_d:
			best_d = at.distance_to(home())
			best = at
	return best


func spot(type: String, around: Vector2, from := 5.0) -> Vector2:
	for ring in 14:
		for k in 16:
			var at := around + Vector2.from_angle(TAU * k / 16.0 + ring * 0.4) * (from + ring * 1.3)
			if game.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return around


## Zeigt auf eine Quelle und schickt mit Enter einen Insulaner.
func send_to(nd: Dictionary, dist := 30.0) -> void:
	await glide(Vector2(nd.x, nd.z), 1.6, dist)
	await wait(0.9)
	press(&"accept")
	await wait(0.5)


## Wählt einen Platz der Leiste mit Y und links/rechts wie am Controller.
func choose(kind: String) -> void:
	if scr.hud.bar_sel < 0:
		press(&"y")
		await wait(0.5)
	# Zur Seite blättern, auf der der Platz liegt (Bauen, Wege und Zäune, Zierde).
	for k in scr.hud.pages.size():
		if scr.hud.slots.has(kind):
			break
		press(&"down")
		await wait(0.5)
	# Nach „Insulaner“ und „Wächter“ bleibt die Leiste offen: von dort weiter.
	for k in posmod(scr.hud.slots.find(kind) - scr.hud.bar_sel, scr.hud.slots.size()):
		press(&"right")
		await wait(0.16)
	await wait(0.5)
	press(&"accept")
	await wait(0.4)


func close_bar() -> void:
	if scr.hud.bar_sel >= 0:
		press(&"back")
		await wait(0.3)


func place(type: String, around: Vector2, from := 5.0, dist := 34.0, turns := 0) -> Vector2:
	await choose(type)
	var at := spot(type, around, from)
	await glide(at, 1.5, dist)
	for k in turns:
		press(&"rb")
		await wait(0.3)
	await wait(0.6)
	press(&"accept")
	await wait(0.4)
	if scr.hud.ghost != "":
		press(&"back")
	await wait(0.3)
	return at


func until(test: Callable, most := 40.0) -> void:
	for k in int(most * 30.0):
		if test.call():
			return
		await get_tree().process_frame


func working(nd: Dictionary) -> bool:
	for isl in game.islanders:
		if str(isl.tk) == "n" and int(isl.t) == int(nd.id) and str(isl.st) == "work":
			return true
	return false


## Schickt jemanden an die Baustelle oder das Gebäude, wenn dort noch keiner arbeitet (zeigen und Enter).
func staff(b: Dictionary, dist := 26.0) -> void:
	# Kurz warten: Wer eben fertig gebaut hat, zählt noch einen Augenblick als Arbeiter.
	await wait(1.2)
	if game.workers_at("b", int(b.id)) > 0 or (bool(b.done) and not game.btype(b).has("res") and not game.btype(b).has("craft")):
		if _dry:
			print("DORF_FILM besetzt/kein Ziel: ", b.type, " leute=", game.workers_at("b", int(b.id)))
		return
	await idle(1)
	await glide(Vector2(b.x, b.z), 1.2, dist, 56.0)
	await wait(0.7)
	if _dry:
		print("DORF_FILM schicke an ", b.type, " fertig=", b.done, " frei=", idle_count(), " ziel=", scr.hud.hover, " leiste=", scr.hud.bar_sel, " geist=", scr.hud.ghost, " pause=", scr.is_paused())
	press(&"accept")
	await wait(0.6)
	if game.workers_at("b", int(b.id)) == 0:
		print("DORF_FILM niemand an ", b.type, ": ", game.why_not(0, "send", ["b", int(b.id)]), " frei=", idle_count(), " ziel=", scr.hud.hover)


func idle_count() -> int:
	var n := 0
	for isl in game.islanders:
		if str(isl.task) == "idle":
			n += 1
	return n


## Sorgt für freie Insulaner: ruft Sammler ab und wartet im Zeitraffer, bis sie abgeliefert haben.
func idle(n: int) -> void:
	if idle_count() >= n:
		return
	for isl in game.islanders:
		if str(isl.task) == "gather" and idle_count() < n:
			game.cmd(0, "recall", [str(isl.tk), int(isl.t)])
	await fast(func(): return idle_count() >= n, 4.0, 25.0)
	if idle_count() < n:
		print("DORF_FILM zu wenig freie Insulaner: ", idle_count(), " von ", n)


func last_building() -> Dictionary:
	return game.buildings[game.buildings.size() - 1]


## Wartet im Zeitraffer.
func fast(test: Callable, scale: float, most: float) -> void:
	Engine.time_scale = scale
	await until(test, most)
	Engine.time_scale = 1.0


func free_all(kinds: Array) -> void:
	for isl in game.islanders:
		if str(isl.task) == "gather" and str(isl.tk) == "n" and str(game.nodes[int(isl.t)].kind) in kinds:
			game.cmd(0, "recall", ["n", int(isl.t)])


func _run() -> void:
	var s := home()
	var w = scr.world
	game.players[0].res = [30, 20, 8, 8, 4]
	# Der Tag bleibt hell, bis der Film die Tageszeit eigens zeigt.
	w.day_speed = 0.25
	w._weather_left = 9999.0
	await wait(0.5)

	# Kamera und Weite.
	cap("kamera")
	await glide(s + Vector2(6, 2), 2.5, NAN, NAN, w.cam_yaw + 0.9)
	await glide(s + Vector2(-5, -3), 2.5, NAN, 44.0, w.cam_yaw - 1.3)
	cap("zoom")
	await glide(s, 2.5, 26.0, 42.0)
	await wait(0.8)
	await glide(s, 4.0, 175.0, 66.0)
	await wait(1.5)
	cap("weit")
	await glide(s, 3.0, 120.0, 60.0, w.cam_yaw + 0.7)
	await glide(patch("wiese"), 3.0, 70.0, 52.0)
	await wait(1.5)
	await glide(s, 2.5, 66.0, 52.0, 0.6)

	# Landschaften.
	cap("wiese")
	await wait(2.0)
	for kind in ["fels", "lehm", "korn", "heide"]:
		cap(kind)
		await glide(patch(kind), 2.2, 46.0, 52.0, w.cam_yaw + 0.5)
		await wait(1.8)
	cap("wald")
	var tree := nearest("tree", s + Vector2(0, 20))
	await glide(Vector2(tree.x, tree.z), 2.2, 38.0, 50.0)
	await wait(1.3)

	# Zeigen und schicken, Holz.
	cap("schicken")
	await glide(Vector2(tree.x, tree.z), 1.6, 24.0, 58.0)
	await wait(1.6)
	press(&"accept")
	await wait(1.4)
	cap("holz")
	await fast(func(): return working(tree), 3.0, 30.0)
	await wait(3.0)
	await fast(func(): return int(tree.left) * 2 <= int(game.cfg.nodes.tree.amount), 3.0, 40.0)
	await wait(4.0)

	# Die anderen Rohstoffe.
	for pair in [["rock", "erz"], ["clay", "lehm_ab"], ["grain", "korn_ab"], ["schaf", "wolle"]]:
		var nd := nearest(pair[0], s)
		await idle(1)
		cap(pair[1])
		await glide(Vector2(nd.x, nd.z), 1.8, 26.0, 58.0)
		await wait(0.8)
		press(&"accept")
		await wait(0.5)
		await fast(func(): return working(nd), 4.0, 40.0)
		await glide(Vector2(nd.x, nd.z), 0.8, 21.0, 54.0)
		await wait(4.0)
		if pair[0] == "grain":
			free_all(["grain"])

	# Tragen, Vorrat, Abrufen.
	cap("tragen")
	await glide(s, 2.0, 44.0, 54.0)
	Engine.time_scale = 2.5
	await wait(7.0)
	Engine.time_scale = 1.0
	cap("abrufen")
	var busy := tree
	for nd in game.nodes:
		if str(nd.kind) == "rock" and game.workers_at("n", int(nd.id)) > 0:
			busy = nd
	await glide(Vector2(busy.x, busy.z), 1.6, 26.0, 58.0)
	await wait(1.0)
	press(&"x")
	await wait(3.0)
	free_all(["tree", "rock", "clay", "schaf", "grain"])

	# Bauen.
	cap("vorrat")
	game.players[0].res = [120, 90, 30, 30, 40]
	await glide(s, 1.6, 46.0, 52.0)
	await wait(1.8)
	cap("stapel")
	await glide(s + Vector2(0, -3), 1.6, 20.0, 44.0, PI)
	await wait(3.0)
	await glide(s, 1.4, 46.0, 52.0, 0.6)
	cap("leiste")
	press(&"y")
	await wait(0.6)
	for k in 8:
		press(&"right")
		await wait(0.28)
	await wait(0.6)
	press(&"back")
	await wait(0.4)
	cap("setzen")
	await place("huette", s + Vector2(9, 3), 5.0, 30.0, 2)
	var hut := last_building()
	cap("rot")
	await choose("huette")
	await glide(s, 1.4, 30.0)
	await wait(1.6)
	press(&"accept")
	await wait(1.2)
	press(&"back")
	cap("baustelle")
	await glide(Vector2(hut.x, hut.z), 1.2, 24.0, 56.0)
	await wait(0.8)
	if game.workers_at("b", int(hut.id)) == 0:
		press(&"accept")
	await wait(1.5)
	cap("wachsen")
	await glide(Vector2(hut.x, hut.z), 1.0, 20.0, 42.0)
	await fast(func(): return bool(hut.done), 2.5, 40.0)
	await wait(2.0)
	cap("lager")
	var store_at := await place("lager", patch("fels"), float(patch_r("fels")) + 3.0, 36.0)
	var store := last_building()
	await staff(store)
	cap("acker")
	await place("acker", s + Vector2(3, 12), 4.0)
	var farm := last_building()
	await staff(farm)
	await place("pferch", s + Vector2(-11, -4), 4.0)
	var pen := last_building()
	await staff(pen)
	await place("huette", s + Vector2(-9, 8), 4.0)
	await staff(last_building())
	await glide(s, 1.5, 48.0, 52.0)
	await fast(func(): return bool(farm.done) and bool(pen.done) and bool(store.done), 5.0, 60.0)
	await staff(farm, 28.0)
	await staff(pen, 28.0)
	await glide(Vector2(farm.x, farm.z), 1.2, 26.0, 46.0)
	Engine.time_scale = 3.0
	await wait(6.0)
	Engine.time_scale = 1.0

	# Pfade, Hoftiere, Wild.
	cap("pfade")
	await _lay("pflaster", s + Vector2(8, 12), Vector2(4, 0), 5, 0)
	cap("zaun")
	await _lay("holzzaun", s + Vector2(8, 8), Vector2(4, 0), 2, 0)
	await _lay("zauntor", s + Vector2(16, 8), Vector2(4, 0), 1, 0)
	await _lay("holzzaun", s + Vector2(20, 8), Vector2(4, 0), 2, 0)
	cap("zierde")
	await _lay("fackel", s + Vector2(7, 14.5), Vector2(4, 0), 1, 0)
	await _lay("brunnen", s + Vector2(14, 16), Vector2(4, 0), 1, 0)
	await _lay("bank", s + Vector2(18, 15.5), Vector2(4, 0), 1, 0)
	cap("abraeumen")
	await choose("abreissen")
	await glide(s + Vector2(18, 15.5), 1.2, 26.0, 50.0)
	await wait(1.0)
	press(&"accept")
	await wait(1.2)
	press(&"back")
	await choose("huette")
	press(&"back")
	await wait(0.4)
	cap("hof")
	# Blick von außen zum Dorf hin, damit kein Dach davor steht.
	var out_f := Vector2(farm.x, farm.z) - s
	await glide(Vector2(farm.x, farm.z), 1.6, 17.0, 40.0, atan2(out_f.x, out_f.y))
	await wait(3.5)
	var out_p := Vector2(pen.x, pen.z) - s
	await glide(Vector2(pen.x, pen.z), 1.8, 18.0, 40.0, atan2(out_p.x, out_p.y))
	await wait(2.5)
	cap("wild")
	for kinds in [["reh", "hirsch", "rehbock"], ["ziege"]]:
		var best := -1
		for id in w.leben.ids():
			if w.leben.art_von(id) in kinds and (best < 0 or _flat(w.leben.ort(id)).distance_to(s) < _flat(w.leben.ort(best)).distance_to(s)):
				best = id
		if best >= 0:
			await glide(_flat(w.leben.ort(best)), 2.4, 22.0, 40.0)
			await wait(1.0)
			await glide(_flat(w.leben.ort(best)), 1.5, 19.0, 38.0)
			await wait(2.5)

	# Sauber auf dem Boden.
	cap("boden")
	await glide(Vector2(hut.x, hut.z), 1.8, 22.0, 38.0, w.cam_yaw + 0.6)
	await wait(2.0)
	await glide(store_at, 2.4, 24.0, 38.0, w.cam_yaw + 0.8)
	await wait(2.5)

	# Wachsen.
	cap("insulaner")
	await glide(s, 1.8, 36.0, 50.0)
	for k in 3:
		await choose("insulaner")
		await wait(0.5)
	await close_bar()
	Engine.time_scale = 4.0
	await wait(6.0)
	Engine.time_scale = 1.0

	# Militär.
	cap("schmiede")
	free_all(["tree", "rock", "clay", "schaf", "grain"])
	var forge_at := await place("schmiede", s + Vector2(-13, 5), 4.0)
	var forge := last_building()
	await staff(forge)
	await glide(forge_at, 1.0, 24.0, 46.0)
	await fast(func(): return bool(forge.done), 4.0, 50.0)
	await staff(forge)
	print("DORF_FILM schmiede fertig=", forge.done, " leute=", game.workers_at("b", int(forge.id)))
	await glide(forge_at, 1.0, 22.0, 44.0)
	await fast(func(): return game.arms(0) >= 3, 3.0, 50.0)
	await wait(1.5)
	cap("kaserne")
	var camp_at := await place("kaserne", s + Vector2(-3, -15), 4.0)
	var camp := last_building()
	await staff(camp)
	await glide(camp_at, 1.0, 26.0, 46.0)
	await fast(func(): return bool(camp.done), 4.0, 50.0)
	await wait(1.0)
	await idle(3)
	print("DORF_FILM vor waechter: waffen=", game.arms(0), " frei=", idle_count(), " gesperrt=", scr.hud.slot_locked(scr.hud.slots.find("waechter")))
	for k in 3:
		await choose("waechter")
		await wait(0.6)
	await close_bar()
	await glide(camp_at, 1.0, 24.0, 44.0)
	await wait(5.0)
	cap("waechter")
	await fast(func(): return game.guards(0).size() >= 3, 2.5, 30.0)
	await glide(camp_at + Vector2(0, 2), 1.5, 22.0, 40.0, w.cam_yaw + 0.8)
	await wait(4.0)
	cap("banner")
	await choose("banner")
	var flag := s + Vector2(12, -13)
	await glide(flag, 1.8, 34.0, 50.0)
	await wait(0.8)
	press(&"accept")
	Engine.time_scale = 1.5
	await wait(7.0)
	Engine.time_scale = 1.0

	# Tageszeit und Wetter.
	cap("abend")
	await glide(s, 2.0, 50.0, 46.0, 0.6)
	w.day_speed = 45.0
	await until(func(): return w.hour >= 20.2, 30.0)
	w.day_speed = 0.0
	await wait(2.5)
	cap("nacht")
	w.day_speed = 4.0
	await until(func(): return w.hour >= 22.8 or w.hour < 5.0, 30.0)
	w.day_speed = 0.0
	await glide(s, 2.0, 34.0, 44.0)
	await wait(3.5)
	w.day_speed = 12.0
	await until(func(): return w.hour >= 8.0 and w.hour < 20.0, 40.0)
	w.day_speed = 0.25
	cap("regen")
	await glide(s, 1.5, 50.0, 48.0)
	w.wetter.setze("regen", 0.85, 3.0)
	await wait(8.0)
	w.wetter.setze("klar", 1.0, 3.0)
	await wait(4.0)

	# Pause, Speichern, Fortsetzen.
	cap("pause")
	await glide(s, 1.5, 52.0, 52.0)
	press(&"start")
	await wait(3.0)
	cap("speichern")
	scr.pause_menu.save_requested.emit()
	await wait(3.5)
	scr.close_pause()
	await wait(0.8)
	cap("fortsetzen")
	scr.save_now()
	scr.queue_free()
	await wait(0.6)
	_open()
	await wait(4.5)

	# Schlussbild.
	cap("dorf")
	await glide(home(), 6.0, 150.0, 60.0, scr.world.cam_yaw + 1.6)
	await wait(2.0)
	_finish()


## Wählt ein Teil der Wege- oder Zierde-Seite und setzt es n-mal in einer Reihe (mit echten Eingaben).
func _lay(kind: String, from: Vector2, step: Vector2, n: int, turns: int) -> void:
	await choose(kind)
	for k in turns:
		press(&"rb")
		await wait(0.2)
	for k in n:
		await glide(from + step * k, 0.9 if k > 0 else 1.5, 28.0, 52.0)
		await wait(0.5)
		press(&"accept")
		await wait(0.5)
	press(&"back")
	await wait(0.3)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func patch_r(kind: String) -> float:
	var at := patch(kind)
	for pt in game.patches:
		if str(pt.kind) == kind and Vector2(pt.x, pt.z).distance_to(at) < 0.1:
			return float(pt.r)
	return 12.0
