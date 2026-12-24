extends Node
## Aufbau NEU („Dorf“): Mitschnitt der Kamerafahrten (d_kamera.gd, d_steuerung.gd) am echten Bildschirm, gesteuert
## über dieselben Eingaben wie im Spiel (Tasten, Maus, Controller-Achsen über den InputRouter). Braucht ein Fenster.
## Speichert jedes Bild als <ordner>/bild/f_00001.jpg und die Zeitleiste der Beschriftungen (zeitleiste.json);
## tools/dorf_kamera_film.py setzt die Beschriftung als Streifen UNTER das Bild und baut den Film.
## Aufruf: godot --audio-driver Dummy --screen 1 --resolution 1920x1080 --fixed-fps 30 --path .
##         res://tools/dorf_kamera_film.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const KB := -1

var _out := ""
var scr
var _frame := 0
var _done := false
var _marks: Array = []
var _stills: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_kamera_film: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out.path_join("bild"))
	DSave.dir = _out.path_join("spielstand")
	DSave.delete()
	RenderingServer.frame_post_draw.connect(_grab)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": KB, "people": "bergvolk", "bot": false, "name": "Mattis"}], {"test": true, "fresh": true}, 7)
	scr._mouse = false
	# Die echte Maus soll den Mitschnitt nicht stören: Der Rand schwenkt nur in seiner Szene.
	scr.steuerung.edge_scroll = false
	InputRouter._kinds[0] = "xbox"
	_run.call_deferred()


func _grab() -> void:
	if _done:
		return
	_frame += 1
	get_viewport().get_texture().get_image().save_jpg("%s/bild/f_%05d.jpg" % [_out, _frame], 0.9)


func cap(text: String) -> void:
	_marks.append([_frame + 1, text])


## Merkt das nächste Bild als Standbild vor.
func still(name: String) -> void:
	_stills.append([_frame + 1, name])


func wait(seconds: float) -> void:
	for k in int(seconds * 30.0):
		await get_tree().process_frame


func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = down
	InputRouter._input(e)


func axis(which: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = which as JoyAxis
	e.axis_value = value
	InputRouter._input(e)


func button(which: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = which as JoyButton
	e.pressed = down
	InputRouter._input(e)


## Zieht die Maus in der Zeit von a nach b (Taste wie im Spiel gemeldet).
func drag(btn: int, a: Vector2, b: Vector2, seconds: float) -> void:
	var n := maxi(1, int(seconds * 30.0))
	var last := a
	for k in n:
		var p := a.lerp(b, smoothstep(0.0, 1.0, float(k + 1) / n))
		scr._on_drag(btn, p - last, p)
		last = p
		await get_tree().process_frame


func _run() -> void:
	var v: Vector2 = scr.hud.size
	await wait(1.0)
	cap("Tastatur: WASD oder Pfeile schwenken. Die Fahrt fährt sanft an und gleitet aus.")
	still("01_start")
	await wait(0.8)
	key(KEY_D, true)
	await wait(1.4)
	key(KEY_D, false)
	await wait(0.9)
	key(KEY_W, true)
	key(KEY_A, true)
	await wait(1.4)
	key(KEY_W, false)
	key(KEY_A, false)
	await wait(1.0)
	cap("Tastatur: Q und E drehen um ein Achtel, weich gefahren.")
	for k in 2:
		InputRouter.pressed.emit(KB, &"rb")
		InputRouter.released.emit(KB, &"rb")
		await wait(0.9)
	InputRouter.pressed.emit(KB, &"lb")
	InputRouter.released.emit(KB, &"lb")
	await wait(1.0)
	cap("Maus: Das Rad zoomt auf die Stelle unter dem Zeiger (hier rechts unten im Bild).")
	var px := Vector2(v.x * 0.7, v.y * 0.62)
	for k in 9:
		scr._on_wheel(1, px)
		await wait(0.12)
	await wait(0.8)
	still("02_nah")
	for k in 16:
		scr._on_wheel(-1, px)
		await wait(0.1)
	await wait(1.0)
	still("03_weit")
	cap("Maus: Linksziehen greift den Boden. Rechts- oder Mittelziehen dreht und neigt.")
	await drag(MOUSE_BUTTON_LEFT, Vector2(v.x * 0.6, v.y * 0.5), Vector2(v.x * 0.3, v.y * 0.62), 1.2)
	await wait(0.5)
	await drag(MOUSE_BUTTON_RIGHT, Vector2(v.x * 0.5, v.y * 0.5), Vector2(v.x * 0.72, v.y * 0.5), 1.2)
	await drag(MOUSE_BUTTON_RIGHT, Vector2(v.x * 0.5, v.y * 0.5), Vector2(v.x * 0.5, v.y * 0.3), 1.0)
	await wait(0.6)
	still("04_flach")
	await drag(MOUSE_BUTTON_RIGHT, Vector2(v.x * 0.5, v.y * 0.3), Vector2(v.x * 0.5, v.y * 0.62), 1.0)
	await wait(0.6)
	still("05_steil")
	cap("Maus: Der Bildrand schwenkt (hier der rechte Rand), nach kurzer Wartezeit.")
	scr.steuerung.edge_scroll = true
	scr.steuerung._mouse_inside = true
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = Vector2(v.x - 2, v.y * 0.5)
	await wait(1.6)
	InputRouter.mouse_pos = v * 0.5
	scr.steuerung.edge_scroll = false
	await wait(0.9)
	InputRouter.mouse_active = false
	cap("Maus: Doppelklick auf freien Boden fährt dorthin.")
	scr.steuerung.center_on(Vector2(v.x * 0.78, v.y * 0.3))
	await wait(1.5)
	scr._mouse = false
	cap("Pos1, Doppelklick mit der mittleren Taste oder LB halten: zurück zum Dorf.")
	InputRouter.camera_home.emit(KB)
	await wait(1.8)
	cap("Controller: Der linke Stick schwenkt stufenlos, erst wenig, dann voll.")
	axis(JOY_AXIS_LEFT_X, 0.45)
	await wait(1.3)
	axis(JOY_AXIS_LEFT_X, 1.0)
	await wait(1.1)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	await wait(1.0)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait(0.9)
	cap("Controller: Der rechte Stick dreht (quer) und neigt (hoch und runter).")
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await wait(1.6)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	await wait(1.1)
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait(1.3)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await wait(0.7)
	cap("Controller: LT und RT zoomen stufenlos, LB und RB in Stufen.")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(1.1)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.5)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(1.8)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(0.5)
	for b in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]:
		button(b, true)
		button(b, false)
		await wait(0.6)
	cap("Am Rand des Landes läuft die Fahrt weich aus. Die Kamera bleibt über dem Boden.")
	axis(JOY_AXIS_LEFT_X, 1.0)
	axis(JOY_AXIS_LEFT_Y, -0.4)
	await wait(4.5)
	still("06_rand")
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	axis(JOY_AXIS_RIGHT_X, -1.0)
	await wait(2.2)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	await wait(0.8)
	cap("Zurück zum Dorf.")
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	InputRouter.camera_home.emit(0)
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(2.2)
	still("07_dorf")
	await wait(0.3)
	_done = true
	var f := FileAccess.open(_out.path_join("zeitleiste.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": 30, "frames": _frame, "marks": _marks, "stills": _stills}))
	f.close()
	print("DORF_KAMERA_FILM bilder=%d" % _frame)
	get_tree().quit()
