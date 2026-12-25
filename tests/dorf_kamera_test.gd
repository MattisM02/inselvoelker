extends Node
## Aufbau NEU („Dorf“): Kamera und übliche Steuerung (d_kamera.gd, d_steuerung.gd) am echten Bildschirm, ohne Fenster.
## Maus (Rad auf den Zeiger, Greifen, Drehen, Rand, Doppelklick), Tastatur (WASD, Q/E, Pos1), Controller aller
## Bauarten (Xbox, PlayStation, Switch Pro, einzelner Joy-Con): Totzone, sanftes Anfahren und Ausgleiten, Grenzen
## am Rand, nie im Boden, kein Ruckeln.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_kamera_test.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DKamera = preload("res://scripts/dorf/d_kamera.gd")
const DSteuerung = preload("res://scripts/dorf/d_steuerung.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KB := -1
const DT := 1.0 / 60.0
## Bildgröße (ohne Fenster die des Viewports); Bildpunkte im Test sind auf 1920 × 1080 bezogen (at()).
var VIEW := Vector2(1920, 1080)

var _fails := 0
var _checks := 0
var scr
var kam: DKamera
var st: DSteuerung


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func near(a: float, b: float, tol: float, msg: String) -> bool:
	return check(absf(a - b) <= tol, "%s (erwartet %.3f, ist %.3f)" % [msg, b, a])


## Bildpunkt, bezogen auf ein Bild von 1920 × 1080.
func at(x: float, y: float) -> Vector2:
	return Vector2(x / 1920.0 * VIEW.x, y / 1080.0 * VIEW.y)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Stick oder Trigger eines Controllers, wie ihn Godot meldet.
func axis(device: int, which: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = which as JoyAxis
	e.axis_value = value
	InputRouter._input(e)


func button(device: int, which: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = which as JoyButton
	e.pressed = down
	InputRouter._input(e)


func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = down
	InputRouter._input(e)


## Lässt die Kamera n Bilder laufen (Eingabe und Bild), ohne die Spieluhr. Gibt die Augpunkte zurück.
func run(n: int) -> Array:
	var eyes: Array = []
	for i in n:
		scr._camera_input(DT)
		scr.world._place_camera(false, DT)
		eyes.append(kam.eye)
	return eyes


func settle() -> void:
	release_all()
	run(240)


func release_all() -> void:
	for d in [0, 1, 2, 3]:
		for a in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			axis(d, a, 0.0)
	for code in [KEY_W, KEY_A, KEY_S, KEY_D]:
		key(code, false)
	InputRouter.mouse_active = false


func reset() -> void:
	release_all()
	st.rest()
	kam.at = scr.game.players[0].start
	kam.yaw = 0.6
	kam.pitch = DKamera.PITCH_START
	kam.dist = DKamera.DIST_START
	scr.world._place_camera(true)


## Ist die Kamera über dem Boden und der Blick auf den Blickpunkt frei?
func clear_view() -> bool:
	var g = scr.game
	if kam.eye.y < g.height(kam.eye.x, kam.eye.z) + DKamera.FLOOR - 0.01:
		return false
	for t in [0.8, 0.6, 0.4]:
		var s: Vector3 = kam.focus.lerp(kam.eye, t)
		if s.y < g.height(s.x, s.z):
			return false
	return true


func _ready() -> void:
	ErrorGuard.install()
	await _run()
	print("dorf_kamera_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(ErrorGuard.code(_fails == 0))


func _run() -> void:
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"}], {"test": true, "fresh": true}, 7)
	await frames(3)
	kam = scr.world.kam
	st = scr.steuerung
	VIEW = scr.hud.size
	check(kam != null and st != null, "Kameramodell und Steuerung hängen am Bildschirm")
	check(st.kam == kam, "die Steuerung fährt die Kamera der Welt")
	var rects: Array = []
	for i in scr.hud.slots.size():
		rects.append(scr.hud.bar_rect(i))
	_keyboard()
	_mouse()
	_pad()
	_pad_kinds()
	_joycon()
	_limits()
	_ground()
	_smooth()
	_pause()
	var after: Array = []
	for i in scr.hud.slots.size():
		after.append(scr.hud.bar_rect(i))
	eq(after, rects, "Knöpfe der Leiste bewegen sich nie, auch nicht mit der Kamera")
	release_all()


# --- Tastatur ---------------------------------------------------------------------

func _keyboard() -> void:
	reset()
	var start: Vector2 = kam.at
	key(KEY_W, true)
	run(1)
	var first := kam.at.distance_to(start)
	run(59)
	var before := kam.at
	run(1)
	var cruise := kam.at.distance_to(before)
	check(first > 0.0, "W schwenkt")
	check(first < cruise * 0.35, "sanftes Anfahren: das erste Bild fährt deutlich langsamer (%.3f gegen %.3f)" % [first, cruise])
	check((kam.at - start).normalized().dot(kam.forward()) > 0.99, "W fährt nach vorn, in Blickrichtung")
	near(cruise / DT, DKamera.PAN_RATE * kam.dist, 1.0, "volle Fahrt hängt am Abstand")
	key(KEY_W, false)
	var stop := kam.at
	run(6)
	check(kam.at.distance_to(stop) > cruise, "Trägheit: nach dem Loslassen gleitet die Fahrt aus")
	run(120)
	var rest := kam.at
	run(30)
	eq(kam.at, rest, "und kommt zur Ruhe")
	check(not kam.moving(), "das Bild steht")
	# Diagonal nicht schneller als geradeaus.
	key(KEY_W, true)
	key(KEY_D, true)
	run(90)
	var p := kam.at
	run(1)
	check(kam.at.distance_to(p) <= cruise * 1.02, "diagonal nicht schneller als geradeaus")
	key(KEY_W, false)
	key(KEY_D, false)
	settle()
	# Q/E drehen um ein Achtel (weich gefahren), mit Bauteil am Zeiger drehen sie das Bauteil.
	var yaw := kam.yaw
	InputRouter.pressed.emit(KB, &"rb")
	InputRouter.released.emit(KB, &"rb")
	near(kam.yaw, yaw + PI * 0.25, 0.001, "E dreht um ein Achtel")
	check(absf(angle_difference(kam.now_yaw, kam.yaw)) > 0.5, "die Drehung springt nicht")
	run(90)
	near(angle_difference(kam.now_yaw, kam.yaw), 0.0, 0.01, "sie fährt weich hin")
	InputRouter.pressed.emit(KB, &"lb")
	InputRouter.released.emit(KB, &"lb")
	near(kam.yaw, yaw, 0.001, "Q dreht zurück")
	# Die Bauleiste hält die Richtungstasten fest.
	settle()
	InputRouter.pressed.emit(KB, &"y")
	check(scr.hud.bar_sel >= 0, "Y öffnet die Leiste")
	var held := kam.at
	key(KEY_D, true)
	run(30)
	eq(kam.at, held, "die Leiste hält die Kamera still")
	key(KEY_D, false)
	InputRouter.pressed.emit(KB, &"back")
	# Pos1: zurück zum Dorf, in der Grundansicht.
	kam.at = scr.game.players[0].start + Vector2(20, -14)
	kam.dist = 140.0
	kam.pitch = 66.0
	scr.world._place_camera(true)
	InputRouter.camera_home.emit(KB)
	eq(kam.at, scr.game.players[0].start, "Pos1 fährt zum Dorf")
	near(kam.dist, DKamera.DIST_START, 0.001, "in der Grundhöhe")
	check(kam.now_at.distance_to(kam.at) > 10.0, "als Fahrt, nicht als Sprung")
	var eyes := run(90)
	check(kam.now_at.distance_to(kam.at) < 0.05 and absf(kam.now_dist - kam.dist) < 0.1, "die Fahrt kommt an")
	var d0 := (eyes[1] as Vector3).distance_to(eyes[0])
	var dmax := 0.0
	for i in range(1, eyes.size()):
		dmax = maxf(dmax, (eyes[i] as Vector3).distance_to(eyes[i - 1]))
	check(d0 < dmax * 0.3, "die Fahrt beginnt sanft")
	check((eyes[-1] as Vector3).distance_to(eyes[-2]) < dmax * 0.05, "und endet sanft")


# --- Maus -------------------------------------------------------------------------

func _mouse() -> void:
	reset()
	# Rad: zoomt auf den Zeiger – der Bodenpunkt unter dem Zeiger bleibt, wo er ist.
	var px := at(1500, 760)
	var under: Vector2 = kam.ground_point(px, VIEW)
	var d := kam.dist
	scr._on_wheel(1, px)
	check(kam.dist < d, "Rad zoomt heran")
	check((kam.ground_point(px, VIEW) as Vector2).distance_to(under) < 0.01, "auf den Zeiger: der Punkt darunter bleibt")
	check(absf(kam.now_dist - d) < 0.01, "der Zoom springt nicht")
	scr._on_wheel(-1, px)
	near(kam.dist, d * 0.9 * 1.1, 0.01, "Rad zoomt hinaus")
	for k in 80:
		scr._on_wheel(1, px)
	eq(kam.dist, DKamera.DIST_MIN, "heran bis zur Nahsicht")
	for k in 80:
		scr._on_wheel(-1, px)
	eq(kam.dist, DKamera.DIST_MAX, "hinaus bis zur Übersicht")
	check(kam.at.length() <= kam.limit + 0.001, "auch der Zoom auf den Zeiger verlässt das Land nicht")
	# Die Rechnung am Modell stimmt mit der echten Kamera überein (flacher Boden am Dorf).
	reset()
	var real = scr.world.ground_at(at(960, 540))
	check(real != null and (real as Vector2).distance_to(kam.at) < 0.6, "Bildmitte zeigt auf den Blickpunkt")
	var corner = scr.world.ground_at(at(1300, 700))
	var model = kam.ground_point(at(1300, 700), VIEW)
	check(corner != null and model != null and (corner as Vector2).distance_to(model) < 1.5, "Modell und Kamera zeigen auf denselben Boden")
	# Greifen: Der Boden unter dem Zeiger folgt dem Zeiger.
	var a := at(900, 600)
	var b := at(1040, 520)
	var grabbed: Vector2 = kam.ground_point(a, VIEW)
	scr._on_drag(MOUSE_BUTTON_MIDDLE, b - a, b)
	check((kam.ground_point(b, VIEW) as Vector2).distance_to(grabbed) < 0.01, "Mittelziehen greift den Boden")
	# Linksziehen mit der Maus zieht den Auswahlrahmen auf, die Kamera bleibt stehen.
	var at1 := kam.at
	scr._on_drag(MOUSE_BUTTON_LEFT, Vector2(60, 40), b + Vector2(60, 40))
	eq(kam.at, at1, "Linksziehen fährt die Kamera nicht")
	check(scr.hud.box.size != Vector2.ZERO, "Linksziehen zieht den Rahmen auf")
	scr._clear_units()
	run(6)
	check(kam.now_at.distance_to(kam.at) < 0.3, "der gegriffene Boden klebt am Zeiger")
	# Rechtsziehen dreht und neigt.
	var yaw := kam.yaw
	var pitch := kam.pitch
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(100, 0), b)
	check(kam.yaw != yaw and kam.pitch == pitch, "Rechtsziehen quer dreht")
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(0, 40), b)
	check(kam.pitch > pitch, "Rechtsziehen hoch/runter neigt")
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(0, -9000), b)
	eq(kam.pitch, DKamera.PITCH_MIN, "nie flach am Boden")
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(0, 9000), b)
	eq(kam.pitch, DKamera.PITCH_MAX, "nie die senkrechte Draufsicht")
	# Rand-Scrollen: erst nach kurzer Wartezeit, nur mit der Maus, nicht während des Ziehens.
	reset()
	st.edge_scroll = true
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = Vector2(VIEW.x - 2, VIEW.y * 0.5)
	var at0 := kam.at
	run(3)
	eq(kam.at, at0, "der Rand wartet einen Augenblick")
	run(40)
	check((kam.at - at0).dot(kam.right()) > 5.0, "Maus am rechten Rand schwenkt nach rechts")
	InputRouter.mouse_pos = Vector2(2, 2)
	settle()
	InputRouter.mouse_active = true
	at0 = kam.at
	run(40)
	var moved := kam.at - at0
	check(moved.dot(kam.right()) < -2.0 and moved.dot(kam.forward()) > 2.0, "Ecke oben links schwenkt schräg")
	InputRouter.mouse_pos = at(900, 500)
	settle()
	InputRouter.mouse_active = true
	at0 = kam.at
	run(30)
	eq(kam.at, at0, "Maus im Bild: kein Schwenk")
	InputRouter.mouse_pos = Vector2(VIEW.x - 2, VIEW.y * 0.5)
	InputRouter.mouse_active = false
	run(30)
	eq(kam.at, at0, "ohne Maus (Tasten, Controller): kein Rand-Scrollen")
	InputRouter.mouse_active = true
	st._mouse_inside = false
	run(30)
	eq(kam.at, at0, "Maus außerhalb des Fensters: kein Rand-Scrollen")
	st._mouse_inside = true
	st.edge_scroll = false
	InputRouter.mouse_pos = at(900, 500)
	# Doppelklick auf freien Boden zentriert, auf der Oberfläche nicht.
	reset()
	var spot := at(1500, 300)
	var free := spot
	for k in 40:
		if not scr._no_ground_click(free):
			break
		free += Vector2(-20, 9)
	var target = scr.world.ground_at(free)
	check(st.center_on(free), "Doppelklick auf freien Boden fährt hin")
	check(kam.at.distance_to(target) < 0.01, "der Punkt unter dem Zeiger wird Blickpunkt")
	run(90)
	check(kam.now_at.distance_to(target) < 0.05, "die Fahrt kommt an")
	var keep := kam.at
	check(not st.center_on(scr.hud.bar_rect(0).get_center()), "Doppelklick auf die Leiste zentriert nicht")
	scr.hud.ghost = "huette"
	check(not st.center_on(free), "mit Bauteil am Zeiger zentriert der Doppelklick nicht")
	scr.hud.ghost = ""
	eq(kam.at, keep, "die Kamera bleibt dann stehen")
	# Zwei Finger: verschieben, zoomen, drehen.
	reset()
	d = kam.dist
	yaw = kam.yaw
	scr._on_touch_gesture(at(900, 500), at(900, 500), 1.25, 0.2)
	near(kam.dist, d / 1.25, 0.01, "zwei Finger spreizen zoomt heran")
	near(kam.yaw, yaw + 0.2, 0.001, "zwei Finger drehen")


# --- Controller -------------------------------------------------------------------

func _pad() -> void:
	reset()
	InputRouter._kinds[0] = "xbox"
	# Totzone: kleines Wackeln bewegt nichts.
	var at0 := kam.at
	axis(0, JOY_AXIS_LEFT_X, 0.15)
	axis(0, JOY_AXIS_LEFT_Y, -0.1)
	axis(0, JOY_AXIS_RIGHT_X, 0.2)
	run(60)
	eq(kam.at, at0, "Totzone: der linke Stick ruht")
	near(kam.yaw, 0.6, 0.0, "Totzone: der rechte Stick ruht")
	# Stufenlos: halber Ausschlag fährt langsam, voller schnell.
	axis(0, JOY_AXIS_RIGHT_X, 0.0)
	axis(0, JOY_AXIS_LEFT_Y, 0.0)
	axis(0, JOY_AXIS_LEFT_X, 0.5)
	run(120)
	var p := kam.at
	run(1)
	var slow := kam.at.distance_to(p)
	axis(0, JOY_AXIS_LEFT_X, 1.0)
	# Wieder zur Mitte, damit die volle Fahrt nicht schon in die Randbremse läuft.
	kam.at = at0
	run(90)
	p = kam.at
	run(1)
	var fast := kam.at.distance_to(p)
	check(slow > 0.0 and slow < fast * 0.45, "halber Ausschlag fährt fein (%.3f gegen %.3f)" % [slow, fast])
	check((kam.at - p).normalized().dot(kam.right()) > 0.99, "Stick rechts fährt nach rechts")
	near(fast / DT, DKamera.PAN_RATE * kam.dist, 1.0, "voller Ausschlag: volle Fahrt wie mit Tasten")
	axis(0, JOY_AXIS_LEFT_X, 0.0)
	var stop := kam.at
	run(4)
	check(kam.at.distance_to(stop) > fast, "Loslassen: sanftes Abbremsen statt Stopp")
	settle()
	# Vorn ist oben am Stick.
	at0 = kam.at
	axis(0, JOY_AXIS_LEFT_Y, -1.0)
	run(30)
	check((kam.at - at0).normalized().dot(kam.forward()) > 0.99, "Stick hoch fährt nach vorn")
	axis(0, JOY_AXIS_LEFT_Y, 0.0)
	settle()
	# Steuerkreuz schwenkt ebenfalls.
	at0 = kam.at
	button(0, JOY_BUTTON_DPAD_LEFT, true)
	run(30)
	check((kam.at - at0).dot(kam.right()) < -3.0, "Steuerkreuz links schwenkt nach links")
	button(0, JOY_BUTTON_DPAD_LEFT, false)
	settle()
	# Rechter Stick: quer dreht, hoch/runter neigt – nie versehentlich beides.
	reset()
	axis(0, JOY_AXIS_RIGHT_X, 1.0)
	axis(0, JOY_AXIS_RIGHT_Y, 0.3)
	run(60)
	check(kam.yaw < 0.6 - 0.8, "rechter Stick nach rechts dreht")
	eq(kam.pitch, DKamera.PITCH_START, "leicht schräg gehalten neigt er dabei nicht")
	at0 = kam.at
	eq(kam.at, scr.game.players[0].start, "und der Blickpunkt bleibt stehen")
	axis(0, JOY_AXIS_RIGHT_X, 0.0)
	axis(0, JOY_AXIS_RIGHT_Y, -1.0)
	run(600)
	eq(kam.pitch, DKamera.PITCH_MIN, "rechter Stick hoch: flacher, bis zur Grenze")
	axis(0, JOY_AXIS_RIGHT_Y, 1.0)
	run(600)
	eq(kam.pitch, DKamera.PITCH_MAX, "rechter Stick runter: steiler, bis zur Grenze")
	axis(0, JOY_AXIS_RIGHT_Y, 0.0)
	# Trigger zoomen stufenlos.
	reset()
	axis(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	run(30)
	check(kam.dist < DKamera.DIST_START - 5.0, "RT zoomt heran")
	check(scr._mouse == false, "der Controller zeigt mit dem Fadenkreuz")
	run(600)
	eq(kam.dist, DKamera.DIST_MIN, "bis zur Nahsicht")
	axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(0, JOY_AXIS_TRIGGER_LEFT, 1.0)
	run(600)
	eq(kam.dist, DKamera.DIST_MAX, "LT zoomt hinaus bis zur Übersicht")
	axis(0, JOY_AXIS_TRIGGER_LEFT, 0.0)
	var d := kam.dist
	run(60)
	check(not kam.moving(), "nach dem Loslassen steht der Zoom")
	eq(kam.dist, d, "und bleibt")
	# Schultertasten zoomen in Stufen (wie im übrigen Spiel); mit Bauteil drehen sie das Bauteil.
	reset()
	var yaw := kam.yaw
	button(0, JOY_BUTTON_RIGHT_SHOULDER, true)
	button(0, JOY_BUTTON_RIGHT_SHOULDER, false)
	near(kam.dist, DKamera.DIST_START * DSteuerung.STEP_ZOOM, 0.001, "RB zoomt eine Stufe heran")
	eq(kam.yaw, yaw, "und dreht am Controller nicht")
	button(0, JOY_BUTTON_LEFT_SHOULDER, true)
	button(0, JOY_BUTTON_LEFT_SHOULDER, false)
	near(kam.dist, DKamera.DIST_START, 0.001, "LB zoomt eine Stufe hinaus")
	scr.hud.ghost = "huette"
	scr._ghost_rot = 0
	button(0, JOY_BUTTON_RIGHT_SHOULDER, true)
	button(0, JOY_BUTTON_RIGHT_SHOULDER, false)
	eq(scr._ghost_rot, 1, "mit Bauteil am Zeiger dreht RB das Bauteil")
	near(kam.dist, DKamera.DIST_START, 0.001, "und zoomt nicht")
	# LB halten dreht dann weiter das Bauteil und fährt nicht heim.
	kam.at = scr.game.players[0].start + Vector2(12, 0)
	scr.world._place_camera(true)
	var away := kam.at
	button(0, JOY_BUTTON_LEFT_SHOULDER, true)
	InputRouter.camera_home.emit(0)
	eq(kam.at, away, "LB halten mit Bauteil: die Kamera bleibt")
	button(0, JOY_BUTTON_LEFT_SHOULDER, false)
	scr._stop_ghost()
	button(0, JOY_BUTTON_LEFT_SHOULDER, true)
	InputRouter.camera_home.emit(0)
	button(0, JOY_BUTTON_LEFT_SHOULDER, false)
	eq(kam.at, scr.game.players[0].start, "LB halten ohne Bauteil: zurück zum Dorf")
	# Zwei Controller am Tisch: beide dürfen führen, zusammen nicht schneller als einer.
	reset()
	InputRouter._kinds[1] = "playstation"
	axis(0, JOY_AXIS_LEFT_X, 1.0)
	axis(1, JOY_AXIS_LEFT_X, 1.0)
	run(120)
	p = kam.at
	run(1)
	check(kam.at.distance_to(p) <= fast * 1.02, "zwei Sticks fahren nicht doppelt so schnell")
	release_all()


## Jede Bauart fährt dieselbe Kamera; die Tasten heißen wie auf dem Gerät.
func _pad_kinds() -> void:
	var names := {"xbox": ["A", "B", "X", "Y"], "playstation": ["Kreuz", "Kreis", "Quadrat", "Dreieck"], "pro": ["A", "B", "Y", "X"],
		"joycon_pair": ["A", "B", "Y", "X"], "steamdeck": ["A", "B", "X", "Y"], "generic": ["A", "B", "X", "Y"]}
	var dev := 2
	var want := 0.0
	for kind in names:
		reset()
		InputRouter._joy.erase(dev)
		InputRouter._kinds[dev] = kind
		axis(dev, JOY_AXIS_LEFT_X, 1.0)
		axis(dev, JOY_AXIS_RIGHT_X, -1.0)
		axis(dev, JOY_AXIS_TRIGGER_LEFT, 1.0)
		run(45)
		var travel := kam.at.distance_to(scr.game.players[0].start)
		if want == 0.0:
			want = travel
		check(travel > 5.0 and absf(travel - want) < 0.001, "%s: linker Stick schwenkt gleich" % kind)
		check(kam.yaw > 0.6 + 0.5, "%s: rechter Stick dreht" % kind)
		check(kam.dist > DKamera.DIST_START + 5.0, "%s: LT zoomt hinaus" % kind)
		release_all()
		# Bestätigen liegt je Bauart auf der gewohnten Taste (Switch: A rechts).
		var accept := JOY_BUTTON_B if kind in ["pro", "joycon_pair"] else JOY_BUTTON_A
		button(dev, JOY_BUTTON_Y, true)
		button(dev, JOY_BUTTON_Y, false)
		check(scr.hud.bar_sel >= 0, "%s: die Leiste öffnet" % kind)
		eq(scr.hud.pad_kind, kind, "%s: Bauart erkannt" % kind)
		var labels: Array = [scr.hud._key(&"accept"), scr.hud._key(&"back"), scr.hud._key(&"x"), scr.hud._key(&"y")]
		eq(labels, names[kind], "%s: Tasten heißen wie auf dem Gerät" % kind)
		button(dev, accept, true)
		button(dev, accept, false)
		check(scr.hud.bm_open, "%s: Bestätigen öffnet das Bau-Panel" % kind)
		button(dev, accept, true)
		button(dev, accept, false)
		eq(scr.hud.ghost, scr.hud.bm_kind(0), "%s: Bestätigen nimmt das Gebäude" % kind)
		scr._stop_ghost()
	InputRouter.pressed.emit(KB, &"y")
	eq(scr.hud._key(&"accept"), "Enter", "Tastatur: Enter")
	InputRouter.pressed.emit(KB, &"back")


## Ein einzelner, quer gehaltener Joy-Con reicht: Stick schwenkt, SL/SR zoomen, SR halten + Stick dreht und neigt.
func _joycon() -> void:
	var dev := 3
	InputRouter._kinds[dev] = "joycon_r"
	reset()
	axis(dev, JOY_AXIS_LEFT_X, 1.0)
	run(30)
	check(kam.at.distance_to(scr.game.players[0].start) > 3.0, "Joy-Con: Stick schwenkt")
	axis(dev, JOY_AXIS_LEFT_X, 0.0)
	reset()
	button(dev, JOY_BUTTON_RIGHT_SHOULDER, true)
	eq(kam.dist, DKamera.DIST_START, "Joy-Con: SR wartet auf das Loslassen")
	button(dev, JOY_BUTTON_RIGHT_SHOULDER, false)
	near(kam.dist, DKamera.DIST_START * DSteuerung.STEP_ZOOM, 0.001, "Joy-Con: SR tippen zoomt heran")
	button(dev, JOY_BUTTON_LEFT_SHOULDER, true)
	button(dev, JOY_BUTTON_LEFT_SHOULDER, false)
	near(kam.dist, DKamera.DIST_START, 0.001, "Joy-Con: SL tippen zoomt hinaus")
	button(dev, JOY_BUTTON_RIGHT_SHOULDER, true)
	axis(dev, JOY_AXIS_LEFT_X, 1.0)
	run(45)
	check(kam.yaw < 0.6 - 0.5, "Joy-Con: SR halten und Stick dreht")
	eq(kam.at, scr.game.players[0].start, "und schwenkt dabei nicht")
	axis(dev, JOY_AXIS_LEFT_X, 0.0)
	axis(dev, JOY_AXIS_LEFT_Y, 1.0)
	run(30)
	check(kam.pitch > DKamera.PITCH_START + 3.0, "Joy-Con: SR halten und Stick runter neigt")
	axis(dev, JOY_AXIS_LEFT_Y, 0.0)
	button(dev, JOY_BUTTON_RIGHT_SHOULDER, false)
	near(kam.dist, DKamera.DIST_START, 0.001, "danach zoomt das Loslassen nicht")
	release_all()


# --- Grenzen, Boden, Ruhe ----------------------------------------------------------

func _limits() -> void:
	reset()
	InputRouter._kinds[0] = "xbox"
	kam.dist = DKamera.DIST_MAX
	axis(0, JOY_AXIS_LEFT_X, 1.0)
	var speeds: Array = []
	var last := kam.at
	var worst := 0.0
	for i in 900:
		run(1)
		speeds.append(kam.at.distance_to(last))
		if speeds.size() > 1:
			worst = maxf(worst, float(speeds[-2]) - float(speeds[-1]))
		last = kam.at
		check_quiet(kam.at.length() <= kam.limit + 0.001, "der Blickpunkt bleibt im Land")
	var top := 0.0
	for s in speeds:
		top = maxf(top, float(s))
	check(kam.at.length() > kam.limit - 1.5, "die Fahrt reicht bis an den Rand (%.1f von %.1f)" % [kam.at.length(), kam.limit])
	check(worst < top * 0.2, "am Rand läuft die Fahrt weich aus, kein Anschlag (größter Ruck %.3f bei Fahrt %.3f)" % [worst, top])
	near(kam.limit, scr.game.play_r - 3.0, 0.001, "Rand: das bespielbare Land")
	axis(0, JOY_AXIS_LEFT_X, 0.0)
	settle()
	# Vom Rand weg geht es sofort wieder.
	var edge := kam.at
	scr.world.pan(Vector2(-10, 0))
	check(kam.at.length() < edge.length(), "vom Rand zurück geht es ungebremst")
	scr.world.pan(Vector2(9000, 9000))
	check(kam.at.length() <= kam.limit + 0.001, "auch ein Sprung bleibt im Land")
	reset()


var _quiet := {}


## Prüft in einer Schleife, meldet einen Fehler aber nur einmal.
func check_quiet(cond: bool, msg: String) -> void:
	if cond or _quiet.has(msg):
		if not _quiet.has(msg + "#ok"):
			_quiet[msg + "#ok"] = true
			_checks += 1
		return
	_quiet[msg] = true
	check(false, msg)


## Nie im Boden, kein Hügel vor dem Blickpunkt – in jeder Stellung und während der Fahrt.
func _ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bad := 0
	for i in 600:
		kam.at = Vector2.from_angle(rng.randf() * TAU) * rng.randf() * kam.limit
		kam.yaw = rng.randf() * TAU
		kam.pitch = lerpf(DKamera.PITCH_MIN, DKamera.PITCH_MAX, rng.randf())
		kam.dist = lerpf(DKamera.DIST_MIN, DKamera.DIST_MAX, rng.randf())
		scr.world._place_camera(true)
		if not clear_view():
			bad += 1
	eq(bad, 0, "600 Stellungen: Kamera über dem Boden, Blick frei")
	# Flach und weit am Rand entlang, dabei drehen: der schwerste Fall.
	reset()
	kam.at = Vector2(kam.limit, 0)
	kam.pitch = DKamera.PITCH_MIN
	kam.dist = DKamera.DIST_MAX
	scr.world._place_camera(true)
	axis(0, JOY_AXIS_RIGHT_X, 1.0)
	axis(0, JOY_AXIS_LEFT_Y, -1.0)
	bad = 0
	for i in 900:
		run(1)
		if kam.eye.y < scr.game.height(kam.eye.x, kam.eye.z) + DKamera.FLOOR - 0.01:
			bad += 1
	eq(bad, 0, "Fahrt am Rand entlang: nie im Boden")
	var cam: Camera3D = scr.world.camera
	check(cam.position.is_equal_approx(kam.eye), "die Camera3D steht am Auge des Modells")
	check(cam.position.y > scr.game.height(cam.position.x, cam.position.z), "Camera3D über dem Boden")
	release_all()
	reset()


## Kein Ruckeln: Zwischen zwei Bildern ändert sich die Fahrt des Auges nur wenig – beim Schwenken, Drehen, Zoomen
## und bei allem zugleich, auch über Buckel am Waldrand.
func _smooth() -> void:
	reset()
	kam.dist = 90.0
	scr.world._place_camera(true)
	var eyes: Array = []
	axis(0, JOY_AXIS_LEFT_X, 0.9)
	axis(0, JOY_AXIS_LEFT_Y, -0.6)
	eyes.append_array(run(120))
	axis(0, JOY_AXIS_RIGHT_X, 1.0)
	eyes.append_array(run(120))
	axis(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	eyes.append_array(run(120))
	axis(0, JOY_AXIS_LEFT_X, -1.0)
	axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(0, JOY_AXIS_TRIGGER_LEFT, 1.0)
	eyes.append_array(run(240))
	release_all()
	eyes.append_array(run(120))
	var top := 0.0
	var jerk := 0.0
	for i in range(2, eyes.size()):
		var v1: Vector3 = eyes[i] - eyes[i - 1]
		var v0: Vector3 = eyes[i - 1] - eyes[i - 2]
		top = maxf(top, v1.length())
		jerk = maxf(jerk, (v1 - v0).length())
	check(top > 0.5, "die Fahrt war in Bewegung")
	check(jerk < top * 0.12, "kein Ruckeln: größte Änderung je Bild %.3f bei Fahrt %.3f" % [jerk, top])
	check((eyes[-1] as Vector3).distance_to(eyes[-2]) < 0.001, "am Ende steht das Bild")
	# Unabhängig von der Bildrate: 30 und 120 Bilder je Sekunde fahren gleich weit.
	var ends: Array = []
	for fps in [30, 120]:
		reset()
		axis(0, JOY_AXIS_LEFT_X, 1.0)
		for i in fps * 2:
			scr._camera_input(1.0 / fps)
			scr.world._place_camera(false, 1.0 / fps)
		ends.append(kam.at)
		release_all()
	check((ends[0] as Vector2).distance_to(ends[1]) < 1.5, "gleiche Fahrt bei 30 und 120 Bildern (%.2f Abstand)" % (ends[0] as Vector2).distance_to(ends[1]))
	reset()


func _pause() -> void:
	reset()
	axis(0, JOY_AXIS_LEFT_X, 1.0)
	run(30)
	InputRouter.pressed.emit(0, &"start")
	check(scr.pause_menu != null, "Start öffnet die Pause")
	var at0 := kam.at
	scr._process(DT)
	scr._process(DT)
	eq(kam.at, at0, "in der Pause steht die Kamera, auch mit gehaltenem Stick")
	scr._on_wheel(1, at(900, 500))
	scr._on_drag(MOUSE_BUTTON_LEFT, Vector2(50, 0), at(900, 500))
	InputRouter.camera_home.emit(KB)
	eq(kam.at, at0, "Rad, Ziehen und Pos1 ruhen in der Pause")
	axis(0, JOY_AXIS_LEFT_X, 0.0)
	scr.close_pause()
	InputRouter.last_key = KEY_ESCAPE
	InputRouter.pressed.emit(KB, &"back")
	check(scr.pause_menu != null, "Esc bleibt Zurück und öffnet ohne etwas Offenes die Pause")
	scr.close_pause()
	InputRouter.last_key = KEY_NONE
	reset()
