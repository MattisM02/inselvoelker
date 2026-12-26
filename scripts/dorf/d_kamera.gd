extends RefCounted
## Aufbau NEU („Dorf“): die Bodenkamera als Rechenmodell, ohne Knoten und ohne Eingaben.
## Das Ziel (at, yaw, pitch, dist) setzt die Steuerung (d_steuerung.gd); das Bild (now_*) folgt ihm weich.
## Tasten und Sticks fahren über drive(): Sie beschleunigen sanft und gleiten aus. Am Rand des Landes läuft
## die Fahrt weich aus, die Kamera sinkt nie in den Boden und kein Hügel schiebt sich vor den Blickpunkt.
## d_world.gd setzt eye und focus jedes Bild auf seine Camera3D.

## Höhere Kamera (Mattis 24.12.2026): erhöhter, leicht schräger Blick über ein größeres Stück Land.
const PITCH_MIN := 38.0
const PITCH_MAX := 70.0
const DIST_MIN := 22.0
const DIST_MAX := 175.0
const PITCH_START := 52.0
const DIST_START := 62.0
## Senkrechter Öffnungswinkel der Camera3D (für die Rechnung „Bodenpunkt unter dem Zeiger“).
const FOV := 36.0
## So schnell folgt das Bild dem Ziel (je Sekunde); GRIP gilt, solange die Maus den Boden greift.
const FOLLOW := 18.0
const GRIP := 45.0
## Anfahren und Ausgleiten von Tasten und Sticks (je Sekunde).
const ACCEL := 12.0
const BRAKE := 6.5
## Schwenken: Welteinheiten je Sekunde und je Einheit Abstand (weit weg schwenkt schneller). Mattis 25.12.2026: „Das
## Bewegen mit der Kamera muss schneller gehen“ – 0,74 → 1,1 (Tasten, Stick, Bildrand).
const PAN_RATE := 1.1
## Drehen (Bogenmaß), Neigen (Grad) und Zoomen (e-fach) je Sekunde bei vollem Ausschlag.
const TURN_RATE := 1.9
const TILT_RATE := 34.0
const ZOOM_RATE := 1.15
## Die letzten Einheiten vor dem Rand bremsen die Fahrt nach außen weich ab.
const SOFT_EDGE := 20.0
## Ebenso die letzten Grad der Neigung und das letzte Stück des Zooms (als Logarithmus des Abstands).
const SOFT_PITCH := 5.0
const SOFT_ZOOM := 0.22
## Mindesthöhe der Kamera über dem Gelände.
const CLEAR := 2.0
const FLOOR := 1.2

## Ziel: Blickpunkt am Boden, Drehung, Neigung (Grad über dem Boden), Abstand.
var at := Vector2.ZERO
var yaw := 0.6
var pitch := PITCH_START
var dist := DIST_START
## Der Blickpunkt bleibt in diesem Umkreis.
var limit := 1e6
## Geländehöhe: func(x, z) -> float.
var ground := Callable()

## Das Bild jetzt.
var now_at := Vector2.ZERO
var now_yaw := 0.6
var now_pitch := PITCH_START
var now_dist := DIST_START
var eye := Vector3.ZERO
var focus := Vector3.ZERO
## Sekunden, die das Bild dem Ziel noch fest folgt (Greifen mit der Maus).
var grip := 0.0

var _set := false
var _move := Vector2.ZERO
var _turn := 0.0
var _tilt := 0.0
var _zoom := 0.0
var _focus_y := 0.0
var _lift := 0.0
## Laufende Fahrt (Doppelklick, Heimweg): {t, dur, at, yaw, pitch, dist} oder leer.
var _ride := {}


func bound() -> void:
	pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
	dist = clampf(dist, DIST_MIN, DIST_MAX)
	if at.length() > limit:
		at = at.normalized() * limit


## Blickrichtung und Rechts am Boden (x, z).
func forward() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func right() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


## Verschiebt den Blickpunkt (v: x rechts, y nach vorn, in Welteinheiten).
func pan(v: Vector2) -> void:
	_ride = {}
	at += right() * v.x + forward() * v.y
	bound()


## Tasten und Sticks, jedes Bild: move (x rechts, y vorn), turn (rechts herum), tilt (steiler) und
## zoom (heran), je -1 bis 1. Sanft anfahren, ausgleiten, am Rand weich auslaufen.
func drive(move: Vector2, turn: float, tilt: float, zoom: float, delta: float) -> void:
	if move != Vector2.ZERO or turn != 0.0 or tilt != 0.0 or zoom != 0.0:
		_ride = {}
	var rate := ACCEL if move.length() > _move.length() or move.dot(_move) < 0.0 else BRAKE
	_move = _move.lerp(move, 1.0 - exp(-delta * rate))
	if move == Vector2.ZERO and _move.length() < 0.004:
		_move = Vector2.ZERO
	_turn = _ease(_turn, turn, delta)
	_tilt = _ease(_tilt, tilt, delta)
	_zoom = _ease(_zoom, zoom, delta)
	if _move != Vector2.ZERO:
		var step := (right() * _move.x + forward() * _move.y) * PAN_RATE * dist * delta
		var r := at.length()
		if r > 0.001:
			var out := at / r
			var o := step.dot(out)
			if o > 0.0:
				step -= out * o * (1.0 - clampf((limit - r) / SOFT_EDGE, 0.0, 1.0))
		at += step
	yaw -= _turn * TURN_RATE * delta
	# Auch Neigung und Zoom laufen an ihren Grenzen weich aus statt anzuschlagen.
	if _tilt != 0.0:
		var room := (PITCH_MAX - pitch) if _tilt > 0.0 else (pitch - PITCH_MIN)
		pitch += _tilt * TILT_RATE * delta * clampf(room / SOFT_PITCH, 0.0, 1.0)
		if room < 0.02:
			pitch = PITCH_MAX if _tilt > 0.0 else PITCH_MIN
	if _zoom != 0.0:
		var room := log(dist / DIST_MIN) if _zoom > 0.0 else log(DIST_MAX / dist)
		dist *= exp(-_zoom * ZOOM_RATE * delta * clampf(room / SOFT_ZOOM, 0.0, 1.0))
		if room < 0.002:
			dist = DIST_MIN if _zoom > 0.0 else DIST_MAX
	bound()


func _ease(cur: float, want: float, delta: float) -> float:
	var rate := ACCEL if absf(want) > absf(cur) or want * cur < 0.0 else BRAKE
	var out := lerpf(cur, want, 1.0 - exp(-delta * rate))
	return 0.0 if want == 0.0 and absf(out) < 0.004 else out


## Hält jede Fahrt an (Pause, Sprung).
func halt() -> void:
	_move = Vector2.ZERO
	_turn = 0.0
	_tilt = 0.0
	_zoom = 0.0


## Bewegt sich das Bild noch?
func moving() -> bool:
	return not _ride.is_empty() or _move != Vector2.ZERO or _turn != 0.0 or _tilt != 0.0 or _zoom != 0.0 \
		or now_at.distance_to(at) > 0.02 or absf(angle_difference(now_yaw, yaw)) > 0.001 \
		or absf(now_pitch - pitch) > 0.02 or absf(now_dist - dist) > 0.02


## Weiche Fahrt zu einem Ort (Doppelklick, Heimweg): beginnt und endet sanft.
## Abgesichert (Kern 6, Absturz nach zweimal Tippen auf die Minikarte): ein ungültiges Ziel wird nicht angefahren,
## und die Dauer ist immer endlich; sonst endete die Fahrt nie und der Blick liefe auf NaN.
func ride_to(target: Vector2, to_pitch := -1.0, to_dist := -1.0) -> void:
	if not target.is_finite():
		return
	if not (now_at.is_finite() and is_finite(now_dist) and now_dist > 0.0):
		_set = false
	halt()
	_ride = {"t": 0.0, "at": now_at, "yaw": now_yaw, "pitch": now_pitch, "dist": now_dist}
	at = target
	if to_pitch >= 0.0:
		pitch = to_pitch
	if to_dist >= 0.0:
		dist = to_dist
	bound()
	var dur := 0.45 + now_at.distance_to(at) / 160.0 + absf(log(dist / maxf(now_dist, 0.01))) * 0.25
	_ride.dur = clampf(dur, 0.45, 1.1) if is_finite(dur) else 0.6


## Bodenpunkt (x, z) unter einem Bildpunkt, gerechnet am Ziel und auf der Ebene des Blickpunkts.
## null, wenn der Sehstrahl den Boden nicht trifft.
func ground_point(px: Vector2, view: Vector2) -> Variant:
	if view.x <= 0.0 or view.y <= 0.0:
		return null
	var p := deg_to_rad(pitch)
	var back := Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := back.cross(side)
	var th := tan(deg_to_rad(FOV) * 0.5)
	var dir := -back + side * ((px.x / view.x * 2.0 - 1.0) * th * view.x / view.y) + up * ((1.0 - px.y / view.y * 2.0) * th)
	if dir.y > -0.02:
		return null
	var hit := back * dist + dir * (back.y * dist / -dir.y)
	return at + Vector2(hit.x, hit.z)


## Zoomt um einen Faktor (< 1 heran); der Bodenpunkt unter dem Zeiger bleibt unter dem Zeiger.
func zoom_at(factor: float, px: Vector2, view: Vector2) -> void:
	_ride = {}
	var before = ground_point(px, view)
	dist = clampf(dist * factor, DIST_MIN, DIST_MAX)
	var after = ground_point(px, view)
	if before != null and after != null:
		at += (before as Vector2) - (after as Vector2)
	bound()


## Greifen: Der Bodenpunkt, der unter from lag, liegt danach unter to.
func grab(from: Vector2, to: Vector2, view: Vector2) -> void:
	_ride = {}
	var a = ground_point(from, view)
	var b = ground_point(to, view)
	if a != null and b != null:
		at += (a as Vector2) - (b as Vector2)
		grip = 0.2
	bound()


## Ein Bild weiter: Das Bild folgt dem Ziel; snap setzt es sofort.
func step(delta: float, snap := false) -> void:
	bound()
	if snap or not _set:
		_set = true
		_ride = {}
		halt()
		now_at = at
		now_yaw = yaw
		now_pitch = pitch
		now_dist = dist
		_pose(0.0, true)
		return
	if not _ride.is_empty():
		var dur := float(_ride.get("dur", 0.6))
		_ride.t = minf(1.0, float(_ride.t) + delta / (dur if is_finite(dur) and dur > 0.0 else 0.6))
		if not is_finite(float(_ride.t)):
			_ride.t = 1.0
		var s := smoothstep(0.0, 1.0, float(_ride.t))
		now_at = (_ride.at as Vector2).lerp(at, s)
		now_yaw = lerp_angle(float(_ride.yaw), yaw, s)
		now_pitch = lerpf(float(_ride.pitch), pitch, s)
		now_dist = lerpf(float(_ride.dist), dist, s)
		if float(_ride.t) >= 1.0:
			_ride = {}
	else:
		var k := 1.0 - exp(-delta * (GRIP if grip > 0.0 else FOLLOW))
		grip = maxf(0.0, grip - delta)
		now_at = now_at.lerp(at, k)
		now_yaw = lerp_angle(now_yaw, yaw, k)
		now_pitch = lerpf(now_pitch, pitch, k)
		now_dist = lerpf(now_dist, dist, k)
	_pose(delta, false)


func _height(x: float, z: float) -> float:
	return float(ground.call(x, z)) if ground.is_valid() else 0.0


## Auge und Blickpunkt aus dem Bild. Die Höhe des Blickpunkts folgt dem Gelände weich (kein Wippen über
## Buckeln); steht Gelände zwischen Auge und Blickpunkt, hebt sich das Auge, schnell hinauf, ruhig zurück.
func _pose(delta: float, snap: bool) -> void:
	var gy := _height(now_at.x, now_at.y)
	_focus_y = gy if snap else lerpf(_focus_y, gy, 1.0 - exp(-delta * 6.0))
	focus = Vector3(now_at.x, _focus_y, now_at.y)
	var p := deg_to_rad(now_pitch)
	var back := Vector3(sin(now_yaw) * cos(p), sin(p), cos(now_yaw) * cos(p))
	var need := 0.0
	for t in [1.0, 0.8, 0.6, 0.4]:
		var s: Vector3 = focus + back * (now_dist * t)
		need = maxf(need, (_height(s.x, s.z) + (CLEAR if t == 1.0 else CLEAR * 0.5) - s.y) / t)
	if snap:
		_lift = need
	else:
		_lift = lerpf(_lift, need, 1.0 - exp(-delta * (16.0 if need > _lift else 3.0)))
	eye = focus + back * now_dist
	eye.y += _lift
	eye.y = maxf(eye.y, _height(eye.x, eye.z) + FLOOR)
