extends Node
## Aufbau NEU („Dorf“): übliche Steuerung der Bodenkamera für Maus, Tastatur, Controller und Finger.
## Übersetzt Eingaben in Fahrten des Kameramodells (d_kamera.gd); d_screen.gd reicht die Signale des
## InputRouters hierher durch.
##
## Maus: Rand des Bilds schwenkt, Linksziehen greift den Boden, Rechts- oder Mittelziehen dreht und neigt,
##   Rad zoomt auf den Zeiger, Umschalt/Strg + Rad dreht, Doppelklick auf freien Boden zentriert.
## Tastatur: WASD/Pfeile schwenken, Q/E drehen um ein Achtel, Bild auf/ab (und LT/RT-Tasten) zoomen,
##   Pos1 oder Q halten: zurück zum Dorf.
## Controller: linker Stick schwenkt (stufenlos), rechter Stick dreht (links/rechts) und neigt (hoch/runter),
##   LT/RT zoomen stufenlos, LB/RB zoomen in Stufen (wie im übrigen Spiel), LB halten: zurück zum Dorf.
## Einzelner Joy-Con (quer): SL/SR zoomen in Stufen; SR halten und Stick: drehen und neigen.
## Finger: ein Finger zieht, zwei Finger zoomen und drehen (Doppeltippen fährt nicht heim).

const DKamera = preload("res://scripts/dorf/d_kamera.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

## Totzone und Kennlinie der Sticks: kleine Ausschläge fein, voller Ausschlag volle Fahrt.
const STICK_DEADZONE := 0.2
const STICK_CURVE := 1.6
## Der rechte Stick dreht oder neigt: Die schwächere Achse zählt erst ab diesem Anteil der stärkeren.
const AXIS_LOCK := 0.45
## Rand-Scrollen: so viele Bildpunkte am Rand, nach so vielen Sekunden.
const EDGE_PX := 6.0
const EDGE_DELAY := 0.12
## Zoom je Raste des Rads und je Druck auf LB/RB; Drehung je Raste mit Umschalt/Strg.
const WHEEL_ZOOM := 0.1
const STEP_ZOOM := 0.8
const WHEEL_TURN := PI / 12.0
## Rechts- oder Mittelziehen: Bogenmaß bzw. Grad je Bildpunkt.
const DRAG_YAW := 0.006
const DRAG_PITCH := 0.18

var kam: DKamera
## Bildgröße in Bildpunkten: func() -> Vector2.
var view := Callable()
## Liegt die Oberfläche über diesem Bildpunkt? func(pos) -> bool.
var covered := Callable()
## Bodenpunkt unter einem Bildpunkt im Gelände: func(pos) -> Vector2 oder null.
var ground_at := Callable()
## Wohin „zurück zum Dorf“ fährt.
var home := Vector2.ZERO
## Welche Geräte diese Kamera führen (geteilter Bildschirm: je Bildhälfte ihre). Leer = alle, wie im Spiel allein.
## Maus und Tastatur gelten nur, wenn InputRouter.KEYBOARD darin steht.
var devices: Array = []
## Schwenkt die Maus am Bildrand? Ohne Fenster (Tests) aus.
var edge_scroll := DisplayServer.get_name() != "headless"
var _mouse_inside := true
var _edge_time := 0.0
## Gehaltene Zoom- und Umschalttasten: Gerät -> {Befehl: true}.
var _held := {}
## Hat der Stick gedreht, während SR gehalten war? Dann zoomt das Loslassen nicht.
var _mod_used := {}


func uses(device: int) -> bool:
	return devices.is_empty() or devices.has(device)


func _size() -> Vector2:
	return view.call() if view.is_valid() else Vector2.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_mouse_inside = true


## Doppelklick links auf freien Boden: dorthin fahren. (Der InputRouter meldet keine Doppelklicks; er sieht
## das Ereignis nach diesem Knoten und wertet es wie gewohnt aus.)
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click \
			and not InputRouter.is_emulated(event) and uses(InputRouter.KEYBOARD):
		center_on(event.position)


## Fährt den Blick auf den Bodenpunkt unter pos, wenn dort nichts anderes gemeint ist. true = fährt.
func center_on(pos: Vector2) -> bool:
	if kam == null or not is_instance_valid(kam) or not ground_at.is_valid() or (covered.is_valid() and covered.call(pos)):
		return false
	var at = ground_at.call(pos)
	if at == null or not (at as Vector2).is_finite():
		return false
	kam.ride_to(at)
	return true


## Zurück zum eigenen Dorf, in der Grundansicht (die Drehung bleibt).
func go_home() -> void:
	if kam != null:
		kam.ride_to(home, DKamera.PITCH_START, DKamera.DIST_START)


## Stick mit runder Totzone und Kennlinie, Länge 0–1.
static func shape(v: Vector2, deadzone := STICK_DEADZONE) -> Vector2:
	var n := v.length()
	if n <= deadzone:
		return Vector2.ZERO
	return v / n * pow(minf(1.0, (n - deadzone) / (1.0 - deadzone)), STICK_CURVE)


## Rechter Stick: dreht oder neigt, nicht versehentlich beides.
static func lock_axis(v: Vector2) -> Vector2:
	if absf(v.x) < absf(v.y) * AXIS_LOCK:
		v.x = 0.0
	elif absf(v.y) < absf(v.x) * AXIS_LOCK:
		v.y = 0.0
	return v


func _is_held(device: int, cmd: StringName) -> bool:
	return (_held.get(device, {}) as Dictionary).has(cmd)


## Jedes Bild, solange das Spiel läuft. steer = die Richtungstasten gehören der Kamera (nicht der Leiste).
func tick(delta: float, steer := true) -> void:
	if kam == null:
		return
	var move := Vector2.ZERO
	var turn := 0.0
	var tilt := 0.0
	var zoom := 0.0
	var kb := uses(InputRouter.KEYBOARD)
	if steer and kb:
		var keys := InputRouter.nav_vector(InputRouter.KEYBOARD)
		move += Vector2(keys.x, -keys.y)
	# Jeder Controller, der sich je gemeldet hat (jeder am Tisch darf die Kamera führen).
	for d in InputRouter._joy.keys():
		var dev := int(d)
		if not uses(dev):
			continue
		var st: Dictionary = InputRouter._state(dev)
		var stick := shape(st.get("stick", Vector2.ZERO))
		if stick == Vector2.ZERO and steer:
			stick = InputRouter.nav_vector(dev)
		elif not steer:
			stick = Vector2.ZERO
		if ControllerType.is_sideways(InputRouter.device_kind(dev)) and _is_held(dev, &"rb"):
			# Ein Joy-Con hat keinen zweiten Stick: SR halten macht aus dem Stick den Kamerastick.
			var raw := lock_axis(shape(st.get("stick", Vector2.ZERO)))
			if raw != Vector2.ZERO:
				_mod_used[dev] = true
			turn += raw.x
			tilt += raw.y
		else:
			move += Vector2(stick.x, -stick.y)
		var rs := lock_axis(shape(st.get("rstick", Vector2.ZERO), InputRouter.CAMERA_DEADZONE))
		turn += rs.x
		tilt += rs.y
		zoom += float(_is_held(dev, &"rt")) - float(_is_held(dev, &"lt"))
	if kb:
		zoom += float(_is_held(InputRouter.KEYBOARD, &"rt")) - float(_is_held(InputRouter.KEYBOARD, &"lt"))
		zoom += float(Input.is_physical_key_pressed(KEY_PAGEUP)) - float(Input.is_physical_key_pressed(KEY_PAGEDOWN))
		move += _edge(delta)
	kam.drive(move.limit_length(1.0), clampf(turn, -1.0, 1.0), clampf(tilt, -1.0, 1.0), clampf(zoom, -1.0, 1.0), delta)


## Maus am Bildrand: Richtung des Schwenks (x rechts, y vorn), nach kurzer Wartezeit.
func _edge(delta: float) -> Vector2:
	var pos := InputRouter.mouse_pos
	var size := _size()
	if not edge_scroll or not _mouse_inside or not InputRouter.mouse_active or not InputRouter.focused \
			or not InputRouter._drag.is_empty() or size == Vector2.ZERO:
		_edge_time = 0.0
		return Vector2.ZERO
	var dir := Vector2(float(pos.x >= size.x - EDGE_PX) - float(pos.x <= EDGE_PX), float(pos.y <= EDGE_PX) - float(pos.y >= size.y - EDGE_PX))
	if dir == Vector2.ZERO:
		_edge_time = 0.0
		return Vector2.ZERO
	_edge_time += delta
	return dir.normalized() if _edge_time >= EDGE_DELAY else Vector2.ZERO


## Rad: zoomt auf den Zeiger; mit Umschalt oder Strg dreht es.
func on_wheel(step: int, pos: Vector2) -> void:
	if kam == null or not uses(InputRouter.KEYBOARD):
		return
	if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL):
		kam.yaw += step * WHEEL_TURN
		return
	kam.zoom_at(1.0 - WHEEL_ZOOM * step, pos, _size())


## Mittelziehen (Maus) und Wischen (Finger, kommt als Linksziehen) greifen den Boden, Rechtsziehen dreht und neigt.
func on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if kam == null or not uses(InputRouter.KEYBOARD):
		return
	if button == MOUSE_BUTTON_LEFT or button == MOUSE_BUTTON_MIDDLE:
		kam.grab(pos - rel, pos, _size())
	else:
		kam.yaw -= rel.x * DRAG_YAW
		kam.pitch += rel.y * DRAG_PITCH
		kam.bound()


## Zwei Finger: verschieben, zoomen (scale > 1 = heran) und drehen (im Bild im Uhrzeigersinn positiv).
func on_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	if kam == null:
		return
	kam.grab(from_center, to_center, _size())
	if scale > 0.0:
		kam.zoom_at(1.0 / scale, to_center, _size())
	kam.yaw += angle


## Taste gedrückt. free = kein Bauteil am Zeiger (sonst drehen LB/RB das Bauteil). true = hat die Kamera bewegt.
func on_pressed(device: int, cmd: StringName, free := true) -> bool:
	if kam == null or not uses(device):
		return false
	if cmd == &"lt" or cmd == &"rt":
		_held.get_or_add(device, {})[cmd] = true
		return true
	if cmd != &"lb" and cmd != &"rb":
		return false
	_held.get_or_add(device, {})[cmd] = true
	if not free:
		return false
	var dir := 1 if cmd == &"rb" else -1
	if device == InputRouter.KEYBOARD:
		kam.yaw += dir * PI * 0.25
		return true
	if ControllerType.is_sideways(InputRouter.device_kind(device)) and cmd == &"rb":
		# SR: erst beim Loslassen, falls der Stick inzwischen nicht gedreht hat.
		_mod_used[device] = false
		return false
	_zoom_step(dir)
	return true


func on_released(device: int, cmd: StringName, free := true) -> bool:
	if not uses(device):
		return false
	var was := _is_held(device, cmd)
	if _held.has(device):
		(_held[device] as Dictionary).erase(cmd)
	if kam == null or not was or not free or cmd != &"rb" or device == InputRouter.KEYBOARD:
		return false
	if ControllerType.is_sideways(InputRouter.device_kind(device)) and _mod_used.get(device) == false:
		_mod_used.erase(device)
		_zoom_step(1)
		return true
	_mod_used.erase(device)
	return false


func _zoom_step(dir: int) -> void:
	kam.dist *= STEP_ZOOM if dir > 0 else 1.0 / STEP_ZOOM
	kam.bound()


## Pause: nichts gleitet weiter, keine Taste gilt als gehalten.
func rest() -> void:
	_held = {}
	_mod_used = {}
	_edge_time = 0.0
	if kam != null:
		kam.halt()
