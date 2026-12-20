extends RefCounted
## Fahrspur eines Schiffs: dicht abgetastete, geglättete Linie übers Wasser mit Richtung und Höchsttempo je Punkt.
## Geschlossen = Rundfahrt zwischen zwei Häfen (hin auf der rechten, zurück auf der anderen Seite), sonst einfache Fahrt.

const STEP := 0.05

var pts := PackedVector2Array()
var closed := false
var length := 0.0
var cruise := 0.0
## Anlegestellen (Weglänge), aufsteigend; bei einfacher Fahrt das Ende.
var docks: Array[float] = []
## Zu jeder Anlegestelle die Ecke mit dem Steg (-1 = keiner).
var ports: Array[int] = []
var _dirs := PackedVector2Array()
var _limit := PackedFloat32Array()


## line: gleichmäßig unterteilte Linie. top = Reisetempo, spin = größte Drehung (rad/s), brake = Bremsen.
func _init(line: PackedVector2Array, ring: bool, top: float, spin: float, brake: float) -> void:
	pts = line
	closed = ring
	cruise = top
	var n := pts.size()
	_dirs.resize(n)
	_limit.resize(n)
	for i in n:
		_dirs[i] = (_p(i + 2) - _p(i - 2)).normalized()
	for i in n:
		var bend := absf(_dirs[_i(i - 2)].angle_to(_dirs[_i(i + 2)])) / (4.0 * STEP)
		_limit[i] = minf(top, spin / maxf(bend, 0.001))
	# Vor einer Kurve rechtzeitig langsamer werden (rückwärts durch die Spur, bei Ringen zweimal).
	for k in range((2 if ring else 1) * n - 2, -1, -1):
		var i := k % n
		_limit[i] = minf(_limit[i], sqrt(_limit[_i(i + 1)] * _limit[_i(i + 1)] + 2.0 * brake * STEP))
	length = STEP * (n if ring else n - 1)
	if not ring:
		docks = [length]


func _i(i: int) -> int:
	return posmod(i, pts.size()) if closed else clampi(i, 0, pts.size() - 1)


func _p(i: int) -> Vector2:
	return pts[_i(i)]


func at(s: float) -> Vector2:
	var f := s / STEP
	var i := floori(f)
	return _p(i).lerp(_p(i + 1), f - i)


func dir(s: float) -> Vector2:
	var f := s / STEP
	var i := floori(f)
	return _dirs[_i(i)].lerp(_dirs[_i(i + 1)], f - i).normalized()


func limit(s: float) -> float:
	var f := s / STEP
	var i := floori(f)
	return lerpf(_limit[_i(i)], _limit[_i(i + 1)], f - i)


## Weg von s bis zur nächsten Anlegestelle (über das Ende der Rundfahrt hinweg).
func to_dock(s: float) -> float:
	var best := INF
	for d in docks:
		best = minf(best, fposmod(d - s, length) if closed else maxf(0.0, d - s))
	return best


## Ecke der nächsten Anlegestelle ab s (-1 = keine).
func next_port(s: float) -> int:
	var best := INF
	var port := -1
	for i in ports.size():
		var d := fposmod(docks[i] - s, length) if closed else maxf(0.0, docks[i] - s)
		if d < best:
			best = d
			port = ports[i]
	return port


## Nächster Punkt der Spur, der ungefähr in Richtung heading führt (-1 = keiner).
func near(p: Vector2, heading: Vector2) -> float:
	var best := -1.0
	var best_d := INF
	for i in pts.size():
		var d := p.distance_squared_to(pts[i])
		if d < best_d and _dirs[i].dot(heading) > 0.87:
			best_d = d
			best = i * STEP
	return best
