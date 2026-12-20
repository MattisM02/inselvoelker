extends RefCounted
## Fahrspur eines Schiffs: dicht abgetastete, geglättete Linie übers Wasser mit Richtung und Höchsttempo je Punkt.

const STEP := 0.05

var pts := PackedVector2Array()
var length := 0.0
var cruise := 0.0
## Ecken der Stege, an denen es anlegt (-1 = keiner).
var ports: Array[int] = []
var _dirs := PackedVector2Array()
var _limit := PackedFloat32Array()


## line: gleichmäßig unterteilte Linie. top = Reisetempo, spin = größte Drehung (rad/s), brake = Bremsen.
func _init(line: PackedVector2Array, top: float, spin: float, brake: float) -> void:
	pts = line
	cruise = top
	var n := pts.size()
	_dirs.resize(n)
	_limit.resize(n)
	for i in n:
		_dirs[i] = (_p(i + 2) - _p(i - 2)).normalized()
	for i in n:
		var bend := absf(_dirs[_i(i - 2)].angle_to(_dirs[_i(i + 2)])) / (4.0 * STEP)
		_limit[i] = minf(top, spin / maxf(bend, 0.001))
	# Vor einer Kurve rechtzeitig langsamer werden (rückwärts durch die Spur).
	for i in range(n - 2, -1, -1):
		_limit[i] = minf(_limit[i], sqrt(_limit[_i(i + 1)] * _limit[_i(i + 1)] + 2.0 * brake * STEP))
	length = STEP * (n - 1)


func _i(i: int) -> int:
	return clampi(i, 0, pts.size() - 1)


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
