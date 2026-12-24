extends Node
## Aufbau NEU („Dorf“): Standbilder der Bodenansicht am echten Bildschirm (d_screen.gd) – Mockups und Kontrolle.
## Spielt ein kleines Drehbuch (sammeln, bauen, wachsen) und legt Bilder ohne Beschriftung ab. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const DMesh = preload("res://scripts/dorf/d_mesh.gd")

var _out := ""
var scr
var game: DGame


func _ready() -> void:
	var people := "bergvolk"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a.begins_with("--volk="):
			people = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": people, "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	game = scr.game
	_run.call_deferred()


func _shot(shot_name: String, with_hud: bool) -> void:
	scr.hud.visible = with_hud
	scr._aim()
	if not with_hud:
		scr.world.mark("", -1)
	scr.world.update(1.0, 0.016, true)
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _cam(at: Vector2, yaw: float, pitch: float, dist: float) -> void:
	scr.world.cam_at = at
	scr.world.cam_yaw = yaw
	scr.world.cam_pitch = pitch
	scr.world.cam_dist = dist
	scr.world._place_camera(true)


## Regelkern ohne Bild vorspulen.
func _forward(seconds: float) -> void:
	for k in int(seconds * DGame.TICKS_PER_SECOND):
		scr.world.remember()
		game.step()
	scr.world.sync()


func _nearest(kind: String, at: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for nd in game.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0 and game.workers_at("n", int(nd.id)) < game.slots_at("n", int(nd.id)):
			var d := at.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = int(nd.id)
	return best


func _spot(type: String, around: Vector2, from := 5.0) -> Vector2:
	for ring in 14:
		for k in 16:
			var at := around + Vector2.from_angle(TAU * k / 16.0 + ring * 0.4) * (from + ring * 1.3)
			if game.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return around


func _build(type: String, around: Vector2, rot: int, from := 5.0) -> void:
	var at := _spot(type, around, from)
	game.cmd(0, "build", [type, at.x, at.y, rot])


## Spult vor, bis an der Quelle gerade gearbeitet wird; gibt die Blickrichtung von der Seite des Arbeiters zurück.
func _until_working(node: int) -> float:
	for k in 900:
		for isl in game.islanders:
			if str(isl.tk) == "n" and int(isl.t) == node and str(isl.st) == "work" and int(isl.w) > 3:
				scr.world.sync()
				var d := Vector2(isl.x - game.nodes[node].x, isl.z - game.nodes[node].z)
				return atan2(d.x, d.y) + 0.7
		scr.world.remember()
		game.step()
	return 0.0


func _run() -> void:
	var s: Vector2 = game.players[0].start
	_cam(s, 0.6, 52.0, 62.0)
	await _shot("01_start", false)
	_cam(s, 0.6, 62.0, 105.0)
	await _shot("02_landschaften", false)

	# Drehbuch: sammeln, Hütten, Lager, Acker, Pferch, wachsen.
	game.players[0].res = [40, 30, 12, 12, 4]
	var tree := _nearest("tree", s)
	var rock := _nearest("rock", s)
	var clay := _nearest("clay", s)
	game.cmd(0, "send", ["n", tree])
	game.cmd(0, "send", ["n", clay])
	_build("huette", s + Vector2(7, 3), 1)
	_forward(22.0)
	_build("huette", s + Vector2(-7, 5), 7)
	_build("acker", s + Vector2(2, 10), 0, 3.0)
	for k in 6:
		game.cmd(0, "train", [])
		_forward(16.0)
		if k == 1:
			_build("pferch", s + Vector2(-9, -4), 0, 3.0)
		if k == 2:
			_build("lager", Vector2(game.nodes[rock].x, game.nodes[rock].z), 2, 5.0)
			game.cmd(0, "send", ["n", rock])
			game.cmd(0, "send", ["n", rock])
		if k == 3:
			game.cmd(0, "send", ["n", tree])
			game.cmd(0, "send", ["n", _nearest("grain", s)])
		if k == 4:
			game.cmd(0, "send", ["n", _nearest("schaf", s)])
			_build("huette", s + Vector2(9, 8), 2)
	_forward(30.0)
	game.players[0].res = [14, 9, 3, 6, 5]
	_build("huette", s + Vector2(8, -6), 3)
	game.cmd(0, "train", [])
	_forward(4.0)
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("03_dorf_im_bau", true)
	_cam(s + Vector2(1, 2), 3.6, 40.0, 40.0)
	await _shot("04_dorf_nah", false)

	# Die Landschaften einzeln: Felsland, Lehmhügel, Kornaue, Heide.
	var n := 5
	for kind in ["fels", "lehm", "korn", "heide"]:
		var best := {}
		for pt in game.patches:
			if str(pt.kind) == kind and (best.is_empty() or s.distance_to(Vector2(pt.x, pt.z)) < s.distance_to(Vector2(best.x, best.z))):
				best = pt
		_cam(Vector2(best.x, best.z), 0.9 + n, 46.0, 44.0)
		await _shot("%02d_%s" % [n, kind], false)
		n += 1

	# Bauen: Hütte am Zeiger, Grundriss, Oberfläche.
	scr.hud.ghost = "huette"
	scr._ghost_rot = 1
	_cam(_spot("huette", s + Vector2(-3, -8)), 0.3, 50.0, 46.0)
	await _shot("09_bauen", true)
	scr.hud.ghost = ""
	_cam(Vector2(game.nodes[clay].x, game.nodes[clay].z), 5.2, 48.0, 40.0)
	await _shot("10_zeigen", true)

	# Wehr: Schmiede und Kaserne stehen, ein Schmied arbeitet, Wächter am Sammelbanner.
	game.players[0].res = [60, 60, 10, 10, 30]
	_build("schmiede", s + Vector2(-12, 3), 1, 4.0)
	_build("kaserne", s + Vector2(-4, -12), 0, 4.0)
	_forward(60.0)
	for b in game.buildings:
		if str(b.type) == "schmiede":
			game.cmd(0, "send", ["b", int(b.id)])
	game.players[0].arms = 4
	for k in 4:
		game.cmd(0, "train", [])
	_forward(40.0)
	for k in 4:
		game.cmd(0, "enlist", [])
	_forward(25.0)
	game.cmd(0, "rally", [s.x + 6.0, s.y - 13.0])
	_forward(14.0)
	_cam(s + Vector2(-3, -7), 0.5, 50.0, 46.0)
	await _shot("11_wehr", true)
	_cam(s + Vector2(1, -12), 2.4, 40.0, 24.0)
	await _shot("12_waechter", false)
	# Selbst gesetzt: gepflasterter Weg, Zaun mit Tor, Mauer, Zierde.
	game.players[0].res = [200, 200, 200, 200, 200]
	var org := s + Vector2(10, 10)
	for k in 7:
		game.cmd(0, "deco", ["pflaster", org.x + k * 4.0, org.y, 0])
	for k in 4:
		game.cmd(0, "deco", ["pfad", org.x + 12.0, org.y + 4.0 + k * 4.0, 0])
	for k in 5:
		game.cmd(0, "deco", ["zauntor" if k == 2 else "holzzaun", org.x + k * 4.0, org.y - 4.0, 0])
	for k in 3:
		game.cmd(0, "deco", ["holzzaun", org.x, org.y - 8.0 - k * 4.0, 1])
	for k in 4:
		game.cmd(0, "deco", ["mauertor" if k == 1 else "steinmauer", org.x + 4.0 + k * 4.0, org.y + 8.0, 0])
	var nth := 0
	for kind in ["fackel", "brunnen", "bank", "blumenbeet", "pflanzkuebel", "fahne", "marktstand", "vogelscheuche", "mauerpfeiler"]:
		game.cmd(0, "deco", [kind, org.x + 3.0 + (nth % 5) * 3.2, org.y + 3.2 + (nth / 5) * 2.6, nth])
		nth += 1
	print("DORF_GESETZT ", game.props.size())
	scr.hud.set_page(1)
	_cam(org + Vector2(10, 2), 0.5, 46.0, 34.0)
	await _shot("18_gesetzt", true)
	scr.hud.set_page(2)
	_cam(org + Vector2(10, 4), 2.2, 34.0, 22.0)
	await _shot("19_gesetzt_nah", true)
	scr.hud.set_page(0)
	# Tageszeit und Wetter (aus der Wetter-Bibliothek): Abend, Nacht mit Fackeln, Regen.
	var wd = scr.world
	_cam(s, 0.6, 50.0, 46.0)
	for pair in [["13_abend", 20.4, "klar"], ["14_nacht", 23.5, "klar"], ["15_regen", 14.0, "regen"]]:
		wd.hour = float(pair[1])
		wd.wetter.setze_zeit(wd.hour)
		wd.wetter.setze(str(pair[2]), 0.8, 0.0)
		wd.wetter.setze_naesse(0.8 if str(pair[2]) == "regen" else 0.0)
		wd.wetter.sofort()
		wd._weather_left = 999.0
		for k in 20:
			await get_tree().process_frame
		await _shot(str(pair[0]), false)
	# Tiere: das nächste Wild im Wald und die Hoftiere am Acker.
	var best := -1
	for id in wd.leben.ids():
		if wd.leben.art_von(id) in ["reh", "hirsch", "ziege"] and (best < 0 or Vector2(wd.leben.ort(id).x, wd.leben.ort(id).z).distance_to(s) < Vector2(wd.leben.ort(best).x, wd.leben.ort(best).z).distance_to(s)):
			best = id
	print("DORF_TIERE ", wd.leben.anzahl())
	wd.hour = 9.0
	wd.wetter.setze("klar", 1.0, 0.0)
	wd.wetter.setze_naesse(0.0)
	wd.wetter.setze_zeit(9.0)
	wd.wetter.sofort()
	if best >= 0:
		var o: Vector3 = wd.leben.ort(best)
		_cam(Vector2(o.x, o.z), 0.6, 36.0, 24.0)
		for k in 30:
			await get_tree().process_frame
		await _shot("16_wild", false)
	for b in game.buildings:
		if str(b.type) == "acker" and bool(b.done):
			_cam(Vector2(b.x, b.z), 0.6, 40.0, 22.0)
			for k in 30:
				await get_tree().process_frame
			await _shot("17_hof", false)
			break
	if not OS.get_cmdline_user_args().has("--nah"):
		get_tree().quit()
		return

	# Tätigkeiten aus der Nähe (näher als im Spiel erlaubt, nur zum Prüfen der Bewegungen und Werkzeuge).
	game.players[0].res = [30, 30, 10, 10, 5]
	_build("huette", s + Vector2(-9, 7), 5)
	for kind in ["tree", "rock", "clay", "grain", "schaf"]:
		game.cmd(0, "send", ["n", _nearest(kind, s)])
	var names := {DMesh.MODE_CHOP: "axt", DMesh.MODE_MINE: "hacke", DMesh.MODE_DIG: "spaten", DMesh.MODE_REAP: "sichel",
		DMesh.MODE_SHEAR: "schere", DMesh.MODE_HAMMER: "hammer", DMesh.MODE_CARRY: "tragen", DMesh.MODE_IDLE: "warten"}
	for mode in names:
		for tries in 240:
			_forward(0.3)
			scr.world.update(1.0, 0.016, true)
			var found := -1
			for id in scr.world.modes:
				if scr.world.modes[id] == mode:
					found = int(id)
			if found >= 0:
				var isl: Dictionary = game.islanders.filter(func(i): return int(i.id) == found)[0]
				var at := Vector2(isl.x, isl.z)
				var yaw: float = scr.world._face.get(found, 0.0) + 1.9
				for frame in 2:
					scr.world._clock += 0.45 * frame
					_cam(at, yaw, 30.0, 9.0)
					await _shot("t_%s_%d" % [names[mode], frame + 1], false)
				break
	get_tree().quit()
