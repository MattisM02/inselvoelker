extends Node
## Neue Archipel-Gebäude in einer echten Partie (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1920x1080 --screen 1 --audio-driver Dummy res://tools/gebaeude_im_spiel.tscn -- --out=pfad.png [--rounds=15]
##   [--voll] alle Bauplätze aller Felder bebaut, ganze Karte sichtbar, dann Bildzeit messen
##   [--alt] mit --voll: dieselbe Szene mit den früheren Modellen (Vergleich der Bildzeit)

const AGame = preload("res://scripts/archipel/a_game.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")

var _out := "user://gebaeude_im_spiel.png"
var _rounds := 15
var _full := false
var _old := false
var _size := Vector2i(2560, 1440)
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--rounds="):
			_rounds = int(a.trim_prefix("--rounds="))
		elif a == "--voll":
			_full = true
		elif a == "--alt":
			_old = true
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://gebaeude_im_spiel_saves"
	add_child(_main)
	await _frames(40)
	# Bildgröße fest (Standard 2560x1440): randloses Fenster oben links auf dem gewählten Bildschirm.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(_size)
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))
	await _frames(10)
	var seats := [
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	screen.bot_delay = 0.02
	var guard := 0
	while screen.game.round_no < _rounds and screen.game.phase != AGame.Phase.GAME_OVER and guard < 20000:
		guard += 1
		screen.bot_delay = 0.02
		if not screen.is_bot(screen.game.current):
			if screen.mode == "main":
				screen._do_action("end")
			elif screen.mode == "list":
				_press(&"back")
			elif ["roll", "yield", "pick"].has(screen.mode):
				_press(&"accept")
		await get_tree().process_frame
	screen.bot_delay = 1000.0
	screen.set_process(false)  # Partie anhalten, Kamera und Gebäude laufen weiter
	print("Runde: ", screen.game.round_no)
	if _full:
		_fill(screen)
	await _frames(120)
	await _shot(_out)
	# Nah an das Feld mit den meisten Gebäuden.
	var best := 0
	var most := -1
	for hi in screen.game.slots.size():
		var c := 0
		for b in screen.game.slots[hi]:
			c += 1 if b != null else 0
		if screen.game.visible.has(hi) and c > most:
			most = c
			best = hi
	var hp: Vector2 = screen.game.board.hexes[best].pos
	# Eigene Kamera in Spielrichtung, damit Züge der Computer den Ausschnitt nicht verschieben.
	var cam := Camera3D.new()
	cam.fov = 26.0
	screen.view.add_child(cam)
	var tgt := Vector3(hp.x + 0.6, 0.2, hp.y + 0.3)
	cam.look_at_from_position(tgt + Vector3(0, 16, 8.5).normalized() * 11.0, tgt)
	cam.make_current()
	await _frames(30)
	await _shot(_out.get_basename() + "_nah.png")
	if _full:
		await _measure(screen)
	get_tree().quit()


## Alle Bauplätze aller Landfelder bebauen (Ertrag und Werkstatt, Stufen 1 bis 3, vier Besitzer).
func _fill(screen) -> void:
	var g: AGame = screen.game
	var n := 0
	for hi in g.slots.size():
		if not g.board.hexes[hi].land or g.board.hex_res(hi) < 0:
			continue
		g.visible[hi] = true
		for s in g.slots[hi].size():
			g.slots[hi][s] = {"owner": n % g.players.size(), "kind": "prod" if n % 2 == 0 else "work", "level": 1 + n % 3,
				"ware": g.board.hex_res(hi), "paused": false, "used": 0, "bonus_used": false}
			n += 1
	screen.extras.sync()
	if _old:
		for key in screen.extras._nodes.keys():
			if not str(key).begins_with("b"):
				continue
			var was: Node3D = screen.extras._nodes[key]
			var d := str(key).split("_")
			var col: Color = screen.extras._colors[int(d[2])]
			var node := Models.prod_building(int(d[5]), int(d[4]), col) if d[3] == "prod" else Models.workshop(int(d[5]), int(d[4]), col)
			node.scale *= AExtras.BUILDING_SCALE
			node.position = was.position
			node.rotation.y = -0.25
			screen.extras.add_child(node)
			was.queue_free()
			screen.extras._nodes[key] = node
	print("Gebäude: ", n, " alt" if _old else " neu")


func _measure(_screen) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _frames(60)
	var cpu := 0.0
	var gpu := 0.0
	var times: Array[float] = []
	var t := Time.get_ticks_usec()
	for i in 600:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - t) / 1000.0)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		t = now
	times.sort()
	var sum := 0.0
	for x in times:
		sum += x
	print("Rendern je Bild ms: CPU %.2f  GPU %.2f  | Spiellogik %.2f" % [cpu / times.size(), gpu / times.size(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	print("Bildzeit ms: Mittel %.2f  Median %.2f  95%% %.2f  Max %.2f  | Draw Calls %d  Dreiecke %d" % [sum / times.size(), times[times.size() / 2],
		times[int(times.size() * 0.95)], times[-1], int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))])


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	# Manche Bildschirme liefern ein Vielfaches der Fenstergröße (Skalierung): auf die Zielgröße rechnen.
	if img.get_size() != _size:
		img.resize(_size.x, _size.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(path)
	print("Bild: ", path)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
