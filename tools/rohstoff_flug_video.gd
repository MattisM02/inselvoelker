extends Node
## Nimmt den Flug der Rohstoffe auf und misst ihn Bild für Bild (nur für Videos und Messungen, nicht im Spiel).
## Immer dieselbe Szene (fester Zufall, feste Bildrate), damit vorher und nachher vergleichbar sind.
## Start (mit Fenster):
##   godot --path . --fixed-fps 60 --audio-driver Dummy --screen 1 res://tools/rohstoff_flug_video.tscn --
##     --mode=klassisch|archipel --log=DATEI.csv [--bilder=ORDNER] [--speed=normal] [--kamera]
##     [--groesse=1280x720] [--ui=125]
## --bilder speichert jedes Bild (1920 x 1080, mit --groesse anders; --ui = UI-Größe in Prozent) als ORDNER/b_0001.jpg …;
## daraus schneidet ffmpeg das Video. Die Bildnummern sind die der CSV.
## Klassisch: Wurf mit viel Ertrag für mehrere Spieler → Bankhandel → Handel → Handelsmonopol → Wurf eines Computers.
## Archipel: zwei Würfe mit Ertrag. --kamera schwenkt die Kamera während des Flugs.
## CSV: bild;art;id;x;y;groesse;deckkraft;drehung je sichtbarer Münze, dazu „zahl“-Zeilen mit den angezeigten Beständen
## und „zeit“-Zeilen mit der Rechenzeit des Bilds (ms).

const Res = preload("res://scripts/core/res.gd")
const KB := -1

var _mode := "klassisch"
var _log_path := ""
var _speed := "normal"
var _camera := false
var _shots := ""
var _size := Vector2i(1920, 1080)
var _ui := 100
var _main: Node
var _gs
var _log: FileAccess
var _frame := 0
var _recording := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--mode": _mode = v
			"--log": _log_path = v
			"--speed": _speed = v
			"--kamera": _camera = true
			"--bilder": _shots = v
			"--groesse": _size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
			"--ui": _ui = int(v)
	if _log_path != "":
		_log = FileAccess.open(_log_path, FileAccess.WRITE)
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
		RenderingServer.frame_post_draw.connect(_save_frame)
	_run.call_deferred()


func _save_frame() -> void:
	if _recording and _frame > 0:
		get_viewport().get_texture().get_image().save_jpg(_shots.path_join("b_%04d.jpg" % _frame), 0.93)


func _big_window() -> void:
	if _shots == "":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(_size)
	if _ui != 100:
		get_tree().root.content_scale_factor = _ui / 100.0
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(KB, cmd)
	InputRouter.released.emit(KB, cmd)


func _mark(text: String) -> void:
	print("MARKE %s %d" % [text, _frame])
	if _log != null:
		_log.store_line("%d;marke;%s" % [_frame, text])


func _process(_delta: float) -> void:
	if not _recording or _gs == null:
		return
	_frame += 1
	if _log == null:
		return
	_log.store_line("%d;zeit;%.3f" % [_frame, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	if _mode == "klassisch":
		var fx = _gs.fx
		# Rechenzeit des Flug-Codes allein: derselbe Schritt noch einmal mit Zeit 0 (ändert nichts am Ablauf).
		var t0 := Time.get_ticks_usec()
		fx._update_flyers(0.0)
		_log.store_line("%d;fxzeit;%d" % [_frame, Time.get_ticks_usec() - t0])
		for i in fx._flyers.size():
			var f = fx._flyers[i]
			var n: Control = f.node
			if f.active and n.visible:
				var c: Vector2 = n.position + n.pivot_offset
				_log.store_line("%d;flug;%d;%.2f;%.2f;%.3f;%.3f;%.3f" % [_frame, i, c.x, c.y, n.scale.x, n.modulate.a, n.rotation])
		var g = _gs.game
		for p in g.players.size():
			_log.store_line("%d;zahl;%d;%s" % [_frame, p, ",".join(_gs.hud.shown_res(p).map(func(x): return str(x)))])
	else:
		var hud = _gs.hud
		for f in hud._floats.get_children():
			if f.is_queued_for_deletion() or not f.visible:
				continue
			var c: Vector2 = f.position + f.pivot_offset
			_log.store_line("%d;flug;%d;%.2f;%.2f;%.3f;%.3f;%.3f" % [_frame, f.get_instance_id() % 100000, c.x, c.y, f.scale.x, f.modulate.a, f.rotation])
		for p in _gs.game.players.size():
			_log.store_line("%d;zahl;%d;%s" % [_frame, p, ",".join(hud.base._seen_stock(p).map(func(x): return str(x)))])


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://rohstoff_flug_video_%d" % int(Time.get_unix_time_from_system())
	_main.game_seed = 11
	add_child(_main)
	await _frames(10)
	_main.fly_in = 0
	_main.settings["bot_speed"] = _speed
	if _mode == "archipel":
		await _archipel()
	else:
		await _classic()
	await _frames(30)
	print("FERTIG %d" % _frame)
	if _log != null:
		_log.close()
	get_tree().quit()


# --- Klassisch ---------------------------------------------------------------------------

## Ertrag je Zahl mit dem heutigen Stand: [Karten gesamt, Karten für Spieler 0, Spieler mit Ertrag].
func _yield_of(g, sum: int) -> Array:
	var total := 0
	var mine := 0
	var who := {}
	for hi in g.board.hexes.size():
		var h = g.board.hexes[hi]
		if not h.land or int(h.number) != sum or hi == int(g.storm_hex) or not Res.TERRAIN_RES.has(h.terrain):
			continue
		for v in h.vertices:
			if v >= 0 and g.buildings.has(v):
				var n := 2 if g.buildings[v].city else 1
				total += n
				who[int(g.buildings[v].player)] = true
				if int(g.buildings[v].player) == 0:
					mine += n
	return [total, mine, who.size()]


func _classic() -> void:
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis", "speed": _speed})
	_gs = _main._game
	if _gs.intro != null:
		_gs.intro.queue_free()
		_gs.intro = null
	_gs._intro_done = true
	_gs.bot_delay = 1000.0
	_big_window()
	var g = _gs.game
	while g.phase == g.Phase.START_ROLL:
		g.roll_for_order()
	while g.phase == g.Phase.SETUP_SETTLEMENT or g.phase == g.Phase.SETUP_ROAD:
		if g.phase == g.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	# Alles Städte, dazu weitere Städte an den Feldern der besten Zahl: viele Münzen für mehrere Spieler.
	for v in g.buildings:
		g.buildings[v].city = true
	var best := 0
	var best_n := -1
	for sum in [4, 5, 6, 8, 9, 10]:
		var y := _yield_of(g, sum)
		var score: int = int(y[0]) + 4 * int(y[2]) + (6 if int(y[1]) > 0 else 0)
		if score > best_n:
			best_n = score
			best = sum
	var next_p := 0
	for hi in g.board.hexes.size():
		var h = g.board.hexes[hi]
		if not h.land or int(h.number) != best or hi == int(g.storm_hex):
			continue
		for k in [0, 2, 4]:
			var v: int = h.vertices[k]
			if v < 0 or g.buildings.has(v):
				continue
			var near := false
			for w in g.board.vertices[v].neighbors:
				if g.buildings.has(w):
					near = true
			if near:
				continue
			g.buildings[v] = {"player": next_p, "city": true}
			next_p = (next_p + 1) % g.players.size()
	var second := 0
	for sum in [6, 8, 5, 9, 4, 10]:
		if sum != best and int(_yield_of(g, sum)[0]) >= 4:
			second = sum
			break
	print("ZAHL %d: %s, danach %d: %s" % [best, _yield_of(g, best), second, _yield_of(g, second)])
	g.players[0].res = [2, 1, 0, 1, 5]
	g.players[1].res = [2, 3, 3, 0, 1]
	g.players[2].res = [1, 2, 1, 2, 0]
	g.players[3].res = [0, 2, 0, 1, 1]
	g.active = 0
	g.turn_number = 5
	g.phase = g.Phase.ROLL
	_gs.view.sync(g)
	_gs.fx.cancel_flights()
	_gs.fx.start_seq.clear()
	for s in _gs._since.values():
		s.shown = true
	_gs.revealed_for = 0
	_gs.forced_roll = best
	_gs._advance()
	await _frames(90)
	_recording = true
	_mark("start")
	await _frames(30)
	_press(&"accept")
	_mark("wurf")
	if _camera:
		_pan.call_deferred()
	await _wait_roll(g)
	await _frames(240)
	_mark("bank")
	g.bank_trade(4, 0)
	await _frames(150)
	_mark("handel")
	g.players[0].res[0] -= 2
	g.players[1].res[0] += 2
	g.players[1].res[1] -= 2
	g.players[1].res[2] -= 1
	g.players[0].res[1] += 2
	g.players[0].res[2] += 1
	g.event.emit("trade_done", {"from": 0, "to": 1, "give": [2, 0, 0, 0, 0], "want": [0, 2, 1, 0, 0], "reason": ""})
	_gs._refresh()
	await _frames(150)
	_mark("monopol")
	var taken: Array = [0, 0, 0, 0]
	for p in [1, 2, 3]:
		taken[p] = int(g.players[p].res[1])
		g.players[0].res[1] += taken[p]
		g.players[p].res[1] = 0
	g.event.emit("monopoly", {"player": 0, "resource": 1, "count": taken[1] + taken[2] + taken[3], "taken": taken})
	_gs._refresh()
	await _frames(180)
	if second > 0:
		_mark("computer")
		g.end_turn()
		_gs.forced_roll = second
		_gs.bot_delay = 0.4
		_gs._advance()
		await _wait_roll(g)
		_gs.bot_delay = 1000.0
		await _frames(300)
	_mark("ende")
	_recording = false


## Wartet, bis gewürfelt ist (höchstens 10 s).
func _wait_roll(g) -> void:
	var done := [false]
	var cb := func(kind, _d): if kind == "rolled": done[0] = true
	g.event.connect(cb)
	for i in 600:
		if done[0]:
			break
		await get_tree().process_frame
	g.event.disconnect(cb)
	_mark("gewuerfelt")


## Schwenkt die Kamera langsam, während Münzen fliegen.
func _pan() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var base := cam.position
	for i in 420:
		await get_tree().process_frame
		if not is_instance_valid(cam):
			return
		cam.position = base + Vector3(sin(i / 420.0 * TAU) * 1.6, 0, sin(i / 420.0 * PI) * 0.9)
	cam.position = base


# --- Archipel ----------------------------------------------------------------------------

func _archipel_score(g, sum: int) -> int:
	var n := 0
	var mine := 0
	for hi in g.board.hexes.size():
		if int(g.board.hexes[hi].number) == sum and hi != g.storm_hex:
			for b in g.slots[hi]:
				if b != null and b.kind == "prod":
					n += 1
					if int(b.owner) == 0:
						mine += 1
	return n + (4 if mine > 0 else 0)


func _archipel() -> void:
	var seats := [{"device": KB, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": _speed, "test": true})
	await _frames(60)
	_gs = _main._game
	_big_window()
	var s = _gs
	var g = s.game
	# Ein paar Runden Computer, damit Felder Stufen haben und mehr als ein Gut je Wurf kommt.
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
	var sums: Array = [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]
	sums.sort_custom(func(a, b): return _archipel_score(g, a) > _archipel_score(g, b))
	_recording = true
	_mark("start")
	await _frames(30)
	for k in 2:
		var sum: int = sums[k]
		print("ZAHL %d: %d" % [sum, _archipel_score(g, sum)])
		s._token += 1
		g.current = 0
		s.mode = "roll"
		s._refresh()
		s.mode = "dice"
		var a := clampi(sum - 1, 1, 6) if sum != 4 else 3
		s._throwing = [a, sum - a]
		_mark("wurf")
		s._land()
		await _frames(300)
	_mark("ende")
	_recording = false
