extends RefCounted
## Seewege fürs Auge: Wege der Schiffe übers Wasser, mit Abstand zu Strand, Stegen und Hafenschild.
## Wegsuche auf einem feinen Gitter, danach geglättet; jeder Punkt der Kurve bleibt gegen Land geprüft.
## Reine Ansicht: Reichweite und Sturm-Sperre rechnet weiter a_game.gd. Wege werden zwischengespeichert.

const STEP := 0.25
## Abstand zur Mitte eines Landfelds: Ecke 1,0, Strand bis etwa 1,25. KEEP hält die Kurve, LANE eine Nebenspur.
const KEEP := 1.45
const LANE := 1.38
const WISH := 2.1  # bis hierhin kostet Küstennähe extra
const PIER_R := 0.5
const LANE_W := 0.3

var _board
var _land := PackedVector2Array()
var _grid: AStarGrid2D
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _key := ""
## Stege: [Mittelpunkt, Radius, Ecke (-1 = Handelshafen)]
var _piers: Array = []
## Weitere feste Hindernisse an der Küste, gleich aufgebaut (Landzungen der Monumente).
var blocks: Array = []
var _cache := {}


func setup(board) -> void:
	_board = board
	var box := Rect2(board.hexes[0].pos, Vector2.ZERO)
	for h in board.hexes:
		box = box.expand(h.pos)
		if h.land:
			_land.append(h.pos)
	box = box.grow(1.0)
	_origin = box.position
	_size = Vector2i((box.size / STEP).ceil())


## Stege (Ecken mit Hafen) und Handelshafen (nur wenn aufgedeckt); nur Wege, denen ein Steg im Weg steht, werden neu gesucht.
func set_piers(harbors: Array, port_seen: bool) -> void:
	var key := "%s%s" % [harbors, port_seen]
	if key == _key:
		return
	_key = key
	_piers.clear()
	_piers.append_array(blocks)
	for vi in harbors:
		_piers.append([_board.vertices[vi].pos + sea_dir(vi) * 0.4, PIER_R, vi])
	if port_seen and not _board.trade_port.is_empty():
		var tp: Dictionary = _board.trade_port
		var mid: Vector2 = (_board.vertices[tp.vertices[0]].pos + _board.vertices[tp.vertices[1]].pos) * 0.5
		_piers.append([mid + (_board.hexes[tp.sea_hex].pos - mid).normalized() * 0.6, 0.75, -1])
	for k: String in _cache.keys():
		var ends := k.trim_prefix("p").split("_")
		var pts: PackedVector2Array = _cache.get("p%s_%s" % [ends[0], ends[1]], PackedVector2Array())
		if k.begins_with("s") or _hits_pier(pts, [int(ends[0]), int(ends[1])]):
			_cache.erase(k)
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE * STEP
	_grid.offset = _origin
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for p in _land:
		for c in _cells(p, WISH):
			var d := _at(c).distance_to(p)
			if d < KEEP:
				_grid.set_point_solid(c)
			else:
				_grid.set_point_weight_scale(c, maxf(_grid.get_point_weight_scale(c), 1.0 + 3.0 * (WISH - d) / (WISH - KEEP)))
	for pier in _piers:
		for c in _cells(pier[0], pier[1]):
			_grid.set_point_weight_scale(c, 25.0)


func _hits_pier(pts: PackedVector2Array, own: Array) -> bool:
	if pts.is_empty():
		return true
	for pier in _piers:
		if not own.has(pier[2]):
			for p in pts:
				if p.distance_to(pier[0]) < pier[1]:
					return true
	return false


func _cells(p: Vector2, r: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := (p - _origin) / STEP
	var n := r / STEP
	for y in range(maxi(0, ceili(c.y - n)), mini(_size.y - 1, floori(c.y + n)) + 1):
		for x in range(maxi(0, ceili(c.x - n)), mini(_size.x - 1, floori(c.x + n)) + 1):
			if Vector2(x, y).distance_to(c) <= n:
				out.append(Vector2i(x, y))
	return out


func _at(c: Vector2i) -> Vector2:
	return _origin + Vector2(c) * STEP


## Richtung von einer Küsten-Ecke aufs Meer hinaus.
func sea_dir(vi: int) -> Vector2:
	var land := Vector2.ZERO
	var lands: Array = _board.land_hexes_of_vertex(vi)
	if lands.is_empty():
		return Vector2.DOWN
	for hi in lands:
		land += _board.hexes[hi].pos
	return (_board.vertices[vi].pos - land / lands.size()).normalized()


## Abstand zur Mitte des nächsten Landfelds.
func land_dist(p: Vector2) -> float:
	var best := INF
	for q in _land:
		best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


func _free(p: Vector2, keep: float, own: Array) -> bool:
	for pier in _piers:
		if not own.has(pier[2]) and p.distance_to(pier[0]) < pier[1]:
			return false
	return land_dist(p) >= keep


## Liegeplatz vor dem Steg an Ecke vi: 0,75 vor der Ecke, in engen Buchten der nächste freie Punkt.
func berth(vi: int) -> Vector2:
	var want: Vector2 = _board.vertices[vi].pos + sea_dir(vi) * 0.75
	return want if land_dist(want) >= KEEP else _nearest(want, [], [vi])


## Plätze für n freie Schiffe nahe dem Liegeplatz an Ecke vi, nebeneinander auf dem Wasser.
func spots(vi: int, n: int) -> Array[Vector2]:
	var key := "s%d_%d" % [vi, n]
	if not _cache.has(key):
		var at := berth(vi)
		var taken: Array[Vector2] = [at]
		for i in n:
			taken.append(_nearest(at, taken, []))
		_cache[key] = taken.slice(1)
	return _cache[key]


func _nearest(want: Vector2, taken: Array, own: Array) -> Vector2:
	var best := want
	var best_d := INF
	for c in _cells(want, 3.0):
		var p := _at(c)
		var d := p.distance_to(want)
		if d < best_d and _free(p, KEEP, own) and taken.all(func(t): return p.distance_to(t) >= 0.6):
			best = p
			best_d = d
	return best


## Weg vom Liegeplatz an Ecke a zu dem an Ecke b; lane versetzt mehrere Schiffe (0, 1, 2 ... = Mitte, rechts, links).
## Leere Kurve, wenn es keinen Weg übers Wasser gibt.
func route(a: int, b: int, lane := 0) -> Curve2D:
	var key := "%d_%d_%d" % [a, b, lane % 3]
	if not _cache.has(key):
		var curve := Curve2D.new()
		curve.bake_interval = 0.1
		for p in _shift(_points(a, b), [0.0, LANE_W, -LANE_W][lane % 3]):
			curve.add_point(p)
		_cache[key] = curve
	return _cache[key]


func _points(a: int, b: int) -> PackedVector2Array:
	var key := "p%d_%d" % [a, b]
	if _cache.has(key):
		return _cache[key]
	var from := berth(a)
	var to := berth(b)
	var raw := _grid.get_point_path(_open_cell(from), _open_cell(to))
	var pts := PackedVector2Array()
	if not raw.is_empty():
		raw.insert(0, from)
		raw.append(to)
		# Gleichmäßig unterteilen, dann glätten: Punkte wandern zur Mitte ihrer Nachbarn, aber nie ans Land oder an einen Steg.
		var line := Curve2D.new()
		for p in raw:
			line.add_point(p)
		var n := maxi(2, ceili(line.get_baked_length() / 0.2))
		for i in n + 1:
			pts.append(line.sample_baked(line.get_baked_length() * i / n))
		var own := [a, b]
		for pass_no in 30:
			for reach in [4, 1]:
				for i in range(1, n):
					var r := mini(reach, mini(i, n - i))
					var p := pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.6)
					if _free(p, KEEP, own):
						pts[i] = p
	_cache[key] = pts
	return pts


func _open_cell(p: Vector2) -> Vector2i:
	var best := Vector2i(((p - _origin) / STEP).round())
	var best_d := INF
	for c in _cells(p, 1.0):
		var d := _at(c).distance_to(p)
		if d < best_d and not _grid.is_point_solid(c):
			best = c
			best_d = d
	return best


## Nebenspur: seitlich versetzt, an engen Stellen näher an der Mitte.
func _shift(pts: PackedVector2Array, off: float) -> PackedVector2Array:
	if off == 0.0 or pts.size() < 2:
		return pts
	var out := PackedVector2Array()
	for i in pts.size():
		var side := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * off
		for f in [1.0, 0.6, 0.3, 0.0]:
			if f == 0.0 or land_dist(pts[i] + side * f) >= LANE:
				out.append(pts[i] + side * f)
				break
	return out
