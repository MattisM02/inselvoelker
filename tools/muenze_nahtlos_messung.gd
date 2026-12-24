extends Node
## Misst die Übergabe Münze ↔ Symbol in echten Bildern (nur Messung, nicht im Spiel): Mattis 24.12. „Die
## Rohstoffmünzen sollen nahtlos zu dem Icon werden.“ Man darf den Moment der Übergabe nicht sehen.
## Start (mit Fenster, die Bilder kommen von der Grafikkarte):
##   godot --path . --fixed-fps 60 --audio-driver Dummy --screen 1 res://tools/muenze_nahtlos_messung.tscn --
##     --out=ORDNER [--mode=klassisch|archipel] [--groesse=1920x1080] [--ui=125] [--speed=…] [--bilder]
## Ablauf: eine feste klassische Partie; Münzen fliegen in die Hand, in die offene Leiste, auf leere Symbole, als
## Stapel, und brechen beim Bezahlen und Tauschen von ihrem Symbol auf.
## Gemessen wird je Übergabe der Unterschied zweier aufeinanderfolgender Bilder im Kreis des Symbols:
##   ankunft: letztes Bild mit der fliegenden Münze (deckungsgleich) ↔ erstes Bild, in dem das Symbol übernimmt
##   aufbruch: letztes Bild nur mit dem Symbol ↔ erstes Bild, in dem die Münze darauf liegt
##   ankunft_im_puls: wie ankunft, aber das Symbol pulsiert oder leuchtet noch von der Änderung davor und bewegt sich
##     deshalb selbst von Bild zu Bild; verglichen wird mit dem Bild danach, je Schritt des Pulses (PULSE_FACTOR)
## Ausgenommen sind die Zahl (Plakette der Hand, Ziffer neben der Leiste – sie soll in diesem Bild springen) und die
## Flächen anderer Münzen, die gerade daneben warten oder gleiten.
## --mode=archipel misst stattdessen die Ertragsmarken des Archipels, die in ihrer Spalte aufgehen.
## Ausgabe: ORDNER/messung.csv (fall;art;bildpunkte;max;mittel;ueber_schwelle) und je Übergabe ein vergrößerter
## Ausschnitt (vorher | nachher | Unterschied ×16). Ende mit Fehler, wenn ein Wert über der Schwelle liegt.
## Stand 24.12.2026: 1920x1080 und 1280x720, UI 100 % und 125 %, alle Spieltempi – ankunft und aufbruch überall 0.

const Res = preload("res://scripts/core/res.gd")
const KB := -1
## Größter erlaubter Unterschied eines Bildpunkts (von 255) und im Mittel: Rundung der Grafikkarte, mehr nicht.
const MAX_DIFF := 2
const MEAN_DIFF := 0.25
## Im Puls: So viel mehr als im Bild danach (je Schritt des Pulses) darf sich im Bild der Übergabe höchstens ändern.
## Mehr als 1, weil in diesen Bildern auch der Glanz des Symbols an- und abschwillt.
const PULSE_FACTOR := 1.5
const PixelXform = preload("res://scripts/ui/pixel_xform.gd")

var _out := ""
var _size := Vector2i(1920, 1080)
var _ui := 100
var _speed := "normal"
var _keep := false
var _main: Node
var _gs
var _case := ""
var _prev: Image
var _prev_state := {}
var _rows: Array = []
var _fail := 0
var _frame := 0
var _on := false
var _seen := 0
var _counted := 0
var _proofs := 0
var _mode := "klassisch"
var _prev2: Image
var _pending: Array = []
var _arrivals := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--out": _out = v
			"--groesse": _size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
			"--ui": _ui = int(v)
			"--speed": _speed = v
			"--bilder": _keep = true
			"--mode": _mode = v
	if _out == "":
		_out = "user://muenze_nahtlos"
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.frame_post_draw.connect(_after_draw)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Bildschirmpunkt (Bildpunkte des Fensters) zu einem Punkt der Oberfläche.
func _px(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


## Nach jedem gezeichneten Bild: Zustand aller fliegenden Münzen festhalten und Übergaben gegen das Bild davor messen.
func _after_draw() -> void:
	if not _on or _gs == null:
		return
	_frame += 1
	var img := get_viewport().get_texture().get_image()
	if _keep:
		img.save_png(_out.path_join("b_%s_%04d.png" % [_case, _frame]))
	var scale: float = get_viewport().get_final_transform().get_scale().x
	var state := {}
	if _mode == "archipel":
		var hud = _gs.hud
		for f in hud._floats.get_children():
			if f.is_queued_for_deletion() or not ("docked" in f) or not f.held:
				continue
			var grow: float = hud.base.good_pulse(f.player, f.good)
			var raw: int = load("res://scripts/archipel/a_game.gd").RAW
			var st2 = hud.base._res_strips[f.player] if f.good < raw else hud.base._ware_strips[f.player]
			var row: int = f.good if f.good < raw else f.good - raw
			state[f.get_instance_id()] = {"docked": bool(f.docked), "to": _px(hud.base.good_anchor(f.player, f.good)),
				"d": hud.base.good_px(f.player, f.good) * scale, "from": Vector2.ZERO, "out_d": 0.0, "skip": Rect2(), "skip_from": Rect2(),
				"c": _px(f.position + f.pivot_offset), "r": 14.0 * f.scale.x * scale + 6.0, "seen": f.visible and f.modulate.a > 0.0, "grow": grow, "glow": float(st2._glow(row)),
				"pulse": hud.base.good_pulse.bind(f.player, f.good)}
	else:
		var fx = _gs.fx
		for i in fx._flyers.size():
			var f = fx._flyers[i]
			if not f.active:
				continue
			var out_d: float = f.out_fn.call() if f.out_fn.is_valid() else 0.0
			var d: float = f.rest_d_fn.call() if (f.rest_d_fn as Callable).is_valid() else 0.0
			var n: Control = f.node
			var grow: float = f.pulse_fn.call() if (f.pulse_fn as Callable).is_valid() else 1.0
			state[i] = {"docked": bool(f.docked), "to": _px(f.to_now), "d": d * scale, "from": _px(f.from), "out_d": out_d * scale,
				"skip": _plaque(f.coin_fn), "skip_from": _plaque(f.src_coin_fn),
				"c": _px(n.position + n.pivot_offset), "r": fx.COIN_D * n.scale.x * scale * 0.5 + 6.0, "seen": n.visible, "grow": grow, "pulse": f.pulse_fn,
				"glow": _glow_at(f)}
	# Übergaben aus dem vorigen Bild, die im Puls ankamen: Jetzt liegt auch das Bild danach vor.
	for job in _pending:
		var after := _diff(_prev, img, job.center, job.d, job.skip, job.others + _others(-1, state))
		var g3: float = job.pulse.call()
		_report(job.kind, job.now, [job.before, after], [job.g1 - job.g0, job.g2 - job.g1, g3 - job.g2])
	_pending.clear()
	if _prev != null:
		for i in _prev_state:
			var was: Dictionary = _prev_state[i]
			if bool(was.docked) and not state.has(i):
				var others := _others(i, state)
				var d: float = float(was.d) * float(was.grow)
				if (was.skip as Rect2).size == Vector2.ZERO:
					# Leiste: Rechts neben dem Symbol steht die Zahl (sie springt und hüpft in diesem Bild); pulsiert das
					# Symbol, reicht der gemessene Kreis sonst bis an ihren Umriss.
					was.skip = Rect2(was.to + Vector2(float(was.d) * 0.5 + 1.0, -d), Vector2(d, d * 2.0))
				var now := _diff(_prev, img, was.to, d, was.skip, others)
				_proof("ankunft", was.to, d, img)
				var pulse: Callable = was.pulse
				var g2: float = pulse.call() if pulse.is_valid() else 1.0
				var key := Vector2i(was.to)
				var busy: bool = _frame - int(_arrivals.get(key, -1000)) < 30
				_arrivals[key] = _frame
				if is_equal_approx(float(was.grow), 1.0) and not busy and float(was.glow) <= 0.0:
					_report("ankunft", now)
				elif _prev2 != null and pulse.is_valid():
					# Pulsiert das Symbol noch von der Münze davor, wächst es von Bild zu Bild weiter (gewollt). Nahtlos
					# heißt dann: Im Bild der Übergabe ändert sich je Schritt des Pulses nicht mehr als im Bild davor
					# und im Bild danach – die Münze war genau so groß wie das Symbol und ist nur dessen Bewegung gefolgt.
					_pending.append({"kind": "ankunft_im_puls", "center": was.to, "d": d, "skip": was.skip, "others": others, "now": now,
						"pulse": pulse, "g0": float(was.grow0), "g1": float(was.grow), "g2": g2,
						"before": _diff(_prev2, _prev, was.to, d, was.skip, others)})
		for i in state:
			var st: Dictionary = state[i]
			if not _prev_state.has(i) and float(st.out_d) > 0.0:
				_report("aufbruch", _diff(_prev, img, st.from, float(st.out_d), st.skip_from, _others(i, state)))
				_proof("aufbruch", st.from, float(st.out_d), img)
	for i in state:
		state[i]["grow0"] = float(_prev_state[i].grow) if _prev_state.has(i) else float(state[i].grow)
	_prev2 = _prev
	_prev = img
	_prev_state = state


## Glanz (0..1) des Symbols, auf das die Münze f zufliegt: in der Hand oder in der Leiste eines Spielers.
func _glow_at(f) -> float:
	var c = f.coin_fn.call() if (f.coin_fn as Callable).is_valid() else null
	if c != null:
		return c.glow_now()
	var hud = _gs.hud
	for p in hud._res_strips.size():
		for r in Res.COUNT:
			if hud.res_anchor(p, r).distance_to(f.to_now) < 1.0:
				return hud._res_strips[p]._glow(r)
	return 0.0


## Kreise [Mitte, Halbmesser] aller anderen sichtbaren Münzen in diesem und im vorigen Bild (mit Schatten): Sie
## bewegen sich (warten, federn, gleiten) und gehören nicht zur gemessenen Übergabe.
func _others(me: int, state: Dictionary) -> Array:
	var out: Array = []
	for st in [_prev_state, state]:
		for i in st:
			if i != me and bool(st[i].seen):
				out.append([st[i].c, float(st[i].r)])
	return out


## Bildschirmrechteck der Plakette (mit Platz für den Hüpfer der Zahl) des Hand-Felds hinter fn, sonst leer.
func _plaque(fn) -> Rect2:
	if not (fn is Callable) or not (fn as Callable).is_valid():
		return Rect2()
	var c = fn.call()
	if c == null:
		return Rect2()
	var t: Transform2D = get_viewport().get_final_transform() * PixelXform.drawn(c as Control)
	var local := Rect2((c as Control).size - Vector2(36, 28), Vector2(36, 28))
	return Rect2(t * local.position, t.basis_xform(local.size)).grow(1.0)


## Unterschied zweier Bilder im Kreis um center: [Bildpunkte, größter, mittlerer, Anzahl über der Schwelle].
func _diff(a_img: Image, b_img: Image, center: Vector2, d: float, skip: Rect2, others: Array) -> Array:
	var rad := d * 0.5 + 1.5
	var n := 0
	var worst := 0
	var sum := 0.0
	var over := 0
	for y in range(maxi(0, int(floor(center.y - rad))), mini(b_img.get_height() - 1, int(ceil(center.y + rad))) + 1):
		for x in range(maxi(0, int(floor(center.x - rad))), mini(b_img.get_width() - 1, int(ceil(center.x + rad))) + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			if p.distance_to(center) > rad or (skip.size != Vector2.ZERO and skip.has_point(p)):
				continue
			var hidden := false
			for o in others:
				hidden = hidden or p.distance_to(o[0]) <= float(o[1])
			if hidden:
				continue
			var a := a_img.get_pixel(x, y)
			var b := b_img.get_pixel(x, y)
			var dd := int(round(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) * 255.0))
			n += 1
			sum += dd
			worst = maxi(worst, dd)
			if dd > MAX_DIFF:
				over += 1
	return [n, worst, sum / maxf(1.0, n), over]


## Wertet eine Übergabe: now = _diff im Bild der Übergabe. Nur im Puls: around = _diff der Bilder davor und danach,
## steps = um wie viel das Symbol in den drei Bildern (davor, Übergabe, danach) gewachsen ist.
func _report(kind: String, now: Array, around: Array = [], steps: Array = []) -> void:
	_seen += 1
	var bad := false
	var note := ""
	if int(now[0]) == 0:
		note = "  (ganz von anderen Münzen verdeckt)"
	elif around.is_empty():
		bad = int(now[1]) > MAX_DIFF or float(now[2]) > MEAN_DIFF
	else:
		# Maß ist das Bild danach (im Bild davor gleitet die Münze selbst noch ihr letztes Stück): Dort bewegt sich
		# nur das Symbol. Erlaubt ist dessen Änderung, hochgerechnet auf den Schritt des Pulses im Bild der Übergabe.
		var usual := float(around[1][2])
		var st := absf(float(steps[2]))
		var rate := usual / st if st > 0.002 else 0.0
		var allowed := maxf(usual, rate * absf(float(steps[1]))) * PULSE_FACTOR + MEAN_DIFF
		bad = float(now[2]) > allowed
		note = "  (danach %.3f; Puls wächst %.4f, danach %.4f; erlaubt %.3f)" % [usual, steps[1], steps[2], allowed]
	if int(now[0]) > 0:
		_counted += 1
	if bad:
		_fail += 1
	_rows.append("%s;%s;%d;%d;%.3f;%d" % [_case, kind, now[0], now[1], now[2], now[3]])
	print("MESSUNG %s %s: %d Bildpunkte, max %d, mittel %.3f, über Schwelle %d%s%s" % [_case, kind, now[0], now[1], now[2], now[3], note, "  FEHLER" if bad else ""])


## Beleg: vorher | nachher | Unterschied ×16, vierfach vergrößert.
func _proof(kind: String, center: Vector2, d: float, img: Image) -> void:
	_proofs += 1
	var rad := d * 0.5 + 12.0
	var rect := Rect2i(maxi(0, int(center.x - rad)), maxi(0, int(center.y - rad)), 0, 0)
	rect.size = Vector2i(mini(img.get_width(), int(center.x + rad) + 1) - rect.position.x, mini(img.get_height(), int(center.y + rad) + 1) - rect.position.y)
	var sheet := Image.create(rect.size.x * 3 + 8, rect.size.y, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.09, 0.08))
	for y in rect.size.y:
		for x in rect.size.x:
			var a := _prev.get_pixel(rect.position.x + x, rect.position.y + y)
			var b := img.get_pixel(rect.position.x + x, rect.position.y + y)
			sheet.set_pixel(x, y, a)
			sheet.set_pixel(rect.size.x + 4 + x, y, b)
			sheet.set_pixel(rect.size.x * 2 + 8 + x, y, Color(minf(1.0, absf(a.r - b.r) * 16.0), minf(1.0, absf(a.g - b.g) * 16.0), minf(1.0, absf(a.b - b.b) * 16.0)))
	sheet.resize(sheet.get_width() * 4, sheet.get_height() * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png(_out.path_join("%s_%s_%02d.png" % [_case, kind, _proofs]))


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://muenze_nahtlos_%d" % int(Time.get_unix_time_from_system())
	_main.game_seed = 11
	add_child(_main)
	await _frames(10)
	_main.fly_in = 0
	_main.settings["bot_speed"] = _speed
	if _mode == "archipel":
		await _archipel()
		_finish(4)
		return
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis", "speed": _speed})
	_gs = _main._game
	if _gs.intro != null:
		_gs.intro.queue_free()
		_gs.intro = null
	_gs._intro_done = true
	_gs.bot_delay = 1000.0
	_window()
	var g = _gs.game
	while g.phase == g.Phase.START_ROLL:
		g.roll_for_order()
	while g.phase == g.Phase.SETUP_SETTLEMENT or g.phase == g.Phase.SETUP_ROAD:
		if g.phase == g.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	g.players[0].res = [2, 1, 0, 1, 5]
	g.players[1].res = [2, 3, 3, 0, 1]
	g.players[2].res = [1, 2, 1, 2, 0]
	g.players[3].res = [0, 2, 0, 1, 1]
	g.active = 0
	g.turn_number = 5
	g.phase = g.Phase.MAIN
	_gs.view.sync(g)
	_gs.fx.cancel_flights()
	_gs.fx.start_seq.clear()
	for s in _gs._since.values():
		s.shown = true
	_gs.revealed_for = 0
	_gs._advance()
	await _frames(120)
	_gs.fx.cancel_flights()
	_gs._refresh()
	await _frames(30)
	var fx = _gs.fx
	var hc: Control = _gs.hud._hand_res.get_child(0)
	print("HAND Feld %s, Tafel %s, Maßstab %.3f, Platz %.1f/%.1f" % [hc.get_global_rect(), _gs.hud._hand_panel.get_global_rect(), _gs.hud._hand_scale(), _gs.hud.res_room(0, 0), _gs.hud.res_lift(0, 0)])
	var mid := func() -> Vector2: return fx._root.size * Vector2(0.5, 0.4)
	_on = true
	# Ankunft in der Hand (2 → 3), auf leerem Symbol der Hand (0 → 1), in der Leiste (3 → 4), auf leerem Symbol der Leiste.
	for job in [["hand", 0, 0, 1], ["hand_leer", 0, 2, 1], ["leiste", 1, 1, 1], ["leiste_leer", 3, 0, 1], ["stapel_hand", 0, 4, 3], ["stapel_leiste", 2, 3, 3]]:
		_case = job[0]
		var list: Array = []
		for i in int(job[3]):
			list.append(int(job[2]))
		g.players[int(job[1])].res[int(job[2])] += int(job[3])
		fx._fly_res(list, mid, int(job[1]))
		_gs._refresh()
		await _frames(150)
	# Aufbruch: Bezahlen an die Bank aus der Hand (4 Erz), danach kommt 1 Holz.
	_case = "bank"
	g.bank_trade(4, 0)
	await _frames(170)
	# Tausch: 2 Holz aus der Hand zu Spieler 1, 2 Lehm und 1 Wolle aus dessen Leiste in die Hand.
	_case = "tausch"
	g.players[0].res[0] -= 2
	g.players[1].res[0] += 2
	g.players[1].res[1] -= 2
	g.players[1].res[2] -= 1
	g.players[0].res[1] += 2
	g.players[0].res[2] += 1
	g.event.emit("trade_done", {"from": 0, "to": 1, "give": [2, 0, 0, 0, 0], "want": [0, 2, 1, 0, 0], "reason": ""})
	_gs._refresh()
	await _frames(170)
	# Abgeben bis auf 0: Das Symbol wird leer, während die Münze darauf noch aufbricht.
	_case = "leer_werden"
	var all: int = int(g.players[2].res[1])
	g.players[2].res[1] = 0
	g.players[0].res[1] += all
	g.event.emit("monopoly", {"player": 0, "resource": 1, "count": all, "taken": [0, 0, all, 0]})
	_gs._refresh()
	await _frames(170)
	_on = false
	_finish(12)


func _window() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(_size)
	if _ui != 100:
		get_tree().root.content_scale_factor = _ui / 100.0
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))


## Archipel: zwei Würfe mit Ertrag (wie rohstoff_flug_video.gd), gemessen wird jede Marke, die in ihrer Spalte aufgeht.
func _archipel() -> void:
	var seats := [{"device": KB, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": _speed, "test": true})
	await _frames(60)
	_gs = _main._game
	_window()
	var s = _gs
	var g = s.game
	var bot = load("res://scripts/archipel/a_bot.gd").new(3)
	var pace: float = s.bot_delay
	s.bot_delay = 0.0
	for i in 6000:
		if int(g.round_no) >= 7 or g.phase == g.Phase.GAME_OVER:
			break
		bot.step(g)
	s.bot_delay = pace
	s._refresh()
	await _frames(120)
	s.hud.gains.dismiss()
	var score := func(sum: int) -> int:
		var n := 0
		for hi in g.board.hexes.size():
			if int(g.board.hexes[hi].number) == sum and hi != g.storm_hex:
				for b in g.slots[hi]:
					if b != null and b.kind == "prod":
						n += 1
		return n
	var sums: Array = [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]
	sums.sort_custom(func(a, b): return score.call(a) > score.call(b))
	_on = true
	for k in 2:
		var sum: int = sums[k]
		_case = "archipel_wurf%d" % (k + 1)
		s._token += 1
		g.current = 0
		s.mode = "roll"
		s._refresh()
		s.mode = "dice"
		var a := clampi(sum - 1, 1, 6) if sum != 4 else 3
		s._throwing = [a, sum - a]
		s._land()
		await _frames(300)
	_on = false


## Schreibt die Tabelle und endet: mit Fehler, wenn etwas über der Schwelle liegt oder weniger als least Übergaben
## wirklich gemessen wurden (nicht ganz verdeckt).
func _finish(least: int) -> void:
	var f := FileAccess.open(_out.path_join("messung.csv"), FileAccess.WRITE)
	f.store_line("fall;art;bildpunkte;max;mittel;ueber_schwelle")
	for r in _rows:
		f.store_line(r)
	f.close()
	print("ERGEBNIS %d Übergaben, davon %d gemessen, %d über der Schwelle (max %d, mittel %.2f)" % [_seen, _counted, _fail, MAX_DIFF, MEAN_DIFF])
	get_tree().quit(1 if _fail > 0 or _counted < least else 0)
