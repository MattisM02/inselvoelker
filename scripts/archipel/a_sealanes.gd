extends RefCounted
## Seewege fürs Auge: Wege der Schiffe übers Wasser, mit Abstand zu Strand, Stegen und Hafenschild.
## Wegsuche auf einem feinen Gitter, danach geglättet; jeder Punkt bleibt gegen Land geprüft. Ein Seeweg ist genau eine
## Kurve vom Liegeplatz daheim zum Liegeplatz drüben: Sie wird gezeichnet und in beide Richtungen gefahren (lay()).
## Reine Ansicht: Reichweite rechnet weiter a_game.gd. Wege werden zwischengespeichert.

const Track = preload("res://scripts/archipel/a_track.gd")

const STEP := 0.25
## Abstand zur Mitte eines Landfelds: Ecke 1,0, Strand bis etwa 1,25. KEEP gilt für die Wegsuche, MID für die
## Mittellinie (in engen Durchfahrten die Mitte), LANE für die Fahrspuren.
const KEEP := 1.45
const MID := 1.56
const LANE := 1.4
const WISH := 2.1  # bis hierhin kostet Küstennähe extra
## Weite Bögen (_sweep): so viele Durchgänge weg vom Ufer, Breiten der Rundung (weiteste zuerst), gewünschter Abstand zum Land.
const SWEEP := 30
const MIDDLE := 20  # Durchgänge zur Mitte
const BREATH := 10  # so viele grobe Durchgänge zwischen zwei Haltepunkten (_breathe) …
const BREATH_FINE := 2  # … und so viele feine
const SWEEP_SIGMA: Array[float] = [1.0, 0.7, 0.45, 0.25]
const SEA := 1.75
const BOW := 0.05
## Anlegen: so viel vor dem Liegeplatz verlässt ein Schiff die Linie für seinen Bogen, mit diesen Halbmessern.
const MOOR := 2.0
const MOOR_R: Array[float] = [0.6, 0.45, 0.35]
## So viele Zehntel fährt es am Liegeplatz geradeaus längsseits.
const GLIDE_N := 4
const BOW_MAX := 0.6
## Steg (Models.harbor in a_extras.gd): reicht von der Ecke aus bis PIER_END, der Querkopf ist PIER_HEAD breit.
## Freizuhalten ist ein Kreis um PIER_MID; vor dem Kopf liegt ein Schiff BERTH vor der Ecke, das Heck zum Steg.
const PIER_END := 0.92
const PIER_HEAD := 0.43
const PIER_W := 0.15
const PIER_MID := 0.5
const PIER_R := 0.68
const BERTH := 1.36
## Näher als JOIN laufen zwei Linien desselben Hafens zusammen; erst LEAD Punkte (je 0,1) nach dem Steg.
const JOIN := 0.42
const LEAD := 14
## So stark darf eine gebündelte Linie auf 0,4 knicken (rad).
const JOIN_BEND := 0.35
## Abstand zweier Liegeplätze (das Schiff, 0,9 lang, wendet dort auf der Stelle) und so viel hält eine Linie von einem
## fremden ab.
const APART := 1.0
const PASS := 0.66
## Halbe Länge eines Schiffs mit etwas Luft.
const TIP := 0.37
## Zusätzlicher Abstand der Mittellinie zu Stegen.
const LANE_W := 0.18
## Schiffe: Reisetempo (Feld-Einheiten/s), Drehung (rad/s), Bremsen.
const CRUISE := 0.62
const SPIN := 0.55
const BRAKE := 0.16

var _board
var _land := PackedVector2Array()
var _near_land := {}
var _grid: AStarGrid2D
## Je Gitterpunkt: so weit ist das nächste Hindernis (Land mit MID, Stege) entfernt; offenes Meer = groß.
var _room := PackedFloat32Array()
## _room ohne Stege, und die Gewichte der Zellen unter den Stegen ohne sie (set_piers).
var _land_room := PackedFloat32Array()
var _pier_cells := {}
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _key := ""
## Stege: [Mittelpunkt, Radius, Ecke (-1 = Handelshafen)]
var _piers: Array = []
## Weitere feste Hindernisse an der Küste, gleich aufgebaut (Landzungen der Monumente).
var blocks: Array = []
var _drawn := {}  # Linien ohne Rücksicht auf Schiffe: "a_b" -> Punkte
## Seewege in der Reihenfolge, in der sie gelegt wurden: [Spieler, Insel, Ecke daheim, Ecke drüben] ->
## {ends: beide Liegeplätze, pts, tracks: [heim, hinaus], seen: bekannte Hindernisse}
var _laid := {}


## Die Suche in Stücken (Browser, dort gibt es keine Nebenfäden): Ist until (Mikrosekunden wie Time.get_ticks_usec())
## vorbei, hält lay() zwischen zwei Durchgängen an, bis go kommt. 0: in einem Zug.
signal go
var until := 0


func _breathe() -> void:
	if until > 0 and Time.get_ticks_usec() >= until:
		await go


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
	_grid = null
	_pier_cells.clear()


## Stege (Ecken mit Hafen) und Handelshafen (nur wenn aufgedeckt).
func set_piers(harbors: Array, port_seen: bool) -> void:
	var key := pier_key(harbors, port_seen)
	if key == _key:
		return
	_key = key
	_piers = blocks.duplicate()
	for vi in harbors:
		_piers.append([_board.vertices[vi].pos + sea_dir(vi) * PIER_MID, PIER_R, vi])
	if port_seen and not _board.trade_port.is_empty():
		var tp: Dictionary = _board.trade_port
		var mid: Vector2 = (_board.vertices[tp.vertices[0]].pos + _board.vertices[tp.vertices[1]].pos) * 0.5
		_piers.append([mid + (_board.hexes[tp.sea_hex].pos - mid).normalized() * 0.6, 0.75, -1])
	_drawn.clear()
	if _grid == null:
		_lay_land()
	# Das Land bleibt, nur die Stege wechseln: die alten zurücknehmen, dann die neuen setzen.
	for c in _pier_cells:
		_grid.set_point_weight_scale(c, _pier_cells[c])
	_pier_cells.clear()
	_room = _land_room.duplicate()
	for pier in _piers:
		for c in _cells(pier[0], pier[1]):
			if not _pier_cells.has(c):
				_pier_cells[c] = _grid.get_point_weight_scale(c)
			_grid.set_point_weight_scale(c, 25.0)
		_crowd(pier)


## Raster mit dem Abstand zum Land, einmal je Brett: Das Land ändert sich in der Partie nicht.
func _lay_land() -> void:
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE * STEP
	_grid.offset = _origin
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_room.resize(_size.x * _size.y)
	_room.fill(9.0)
	for p in _land:
		for c in _cells(p, WISH):
			var d := _at(c).distance_to(p)
			_room[c.y * _size.x + c.x] = minf(_room[c.y * _size.x + c.x], d - MID)
			if d < KEEP:
				_grid.set_point_solid(c)
			else:
				_grid.set_point_weight_scale(c, maxf(_grid.get_point_weight_scale(c), 1.0 + 3.0 * (WISH - d) / (WISH - KEEP)))
	_land_room = _room


static func pier_key(harbors: Array, port_seen: bool) -> String:
	return "%s%s" % [harbors, port_seen]


## Übernimmt anderswo gesuchte Linien (line()), wenn sie zu denselben Stegen gehören.
func learn(key: String, found: Dictionary) -> void:
	if key == _key:
		_drawn.merge(found)


func _crowd(pier: Array) -> void:
	for c in _cells(pier[0], pier[1] + 0.6):
		_room[c.y * _size.x + c.x] = minf(_room[c.y * _size.x + c.x], _at(c).distance_to(pier[0]) - pier[1] - LANE_W)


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


## Landfelder in der Nähe von p (je 0,5er Kästchen gemerkt, damit die Prüfung billig bleibt).
func _lands(p: Vector2) -> PackedVector2Array:
	var cell := Vector2i((p * 2.0).floor())
	if not _near_land.has(cell):
		var mid := (Vector2(cell) + Vector2(0.5, 0.5)) * 0.5
		var out := PackedVector2Array()
		var best := INF
		for q in _land:
			best = minf(best, mid.distance_to(q))
		for q in _land:
			# 0,71 = Durchmesser des Kästchens: So ist das nächste Feld für jeden Punkt darin dabei.
			if mid.distance_to(q) <= maxf(best + 0.71, 2.0):
				out.append(q)
		_near_land[cell] = out
	return _near_land[cell]


## Abstand zur Mitte des nächsten Landfelds.
func land_dist(p: Vector2) -> float:
	var best := INF
	for q in _lands(p):
		best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


func _free(p: Vector2, keep: float) -> bool:
	for pier in _piers:
		if p.distance_to(pier[0]) < pier[1] + 0.25:
			return false
	return land_dist(p) >= keep


## Weit weg von Land und Stegen? (Gitterpunkt liegt höchstens 0,18 neben p.)
func _open(p: Vector2) -> bool:
	var c := Vector2i(((p - _origin) / STEP).round()).clamp(Vector2i.ZERO, _size - Vector2i.ONE)
	return _room[c.y * _size.x + c.x] > 0.2


## Schiebt p vom Land (Abstand keep) und von Stegen (Abstand zusätzlich extra) weg; das Land hat das letzte Wort.
func _push(p: Vector2, keep: float, extra := 0.0) -> Vector2:
	if _open(p):
		return p
	for pier in _piers:
		var d := p.distance_to(pier[0])
		if d < pier[1] + extra:
			p = pier[0] + (p - pier[0]) / maxf(d, 0.001) * (pier[1] + extra)
	for k in 4:
		var moved := false
		for q in _lands(p):
			var d := p.distance_to(q)
			if d < keep - 0.0005:
				p = q + (p - q) / maxf(d, 0.001) * keep
				moved = true
		if not moved:
			break
	return p


## Wie _push für die Mittellinie: zwischen zwei Ufern pendelt sie sich in der Mitte ein.
func _centre(p: Vector2) -> Vector2:
	if _open(p):
		return p
	p = _push(p, KEEP, LANE_W)
	for k in 3:
		var shove := Vector2.ZERO
		for q in _lands(p):
			var d := p.distance_to(q)
			if d < MID:
				shove += (p - q) / maxf(d, 0.001) * (MID - d)
		p += shove * 0.6
	return p


## Liegeplatz vor dem Kopf des Stegs an Ecke vi (Mitte des Schiffs).
func berth(vi: int, out := BERTH) -> Vector2:
	return _board.vertices[vi].pos + sea_dir(vi) * out


## Freier Platz auf dem Wasser möglichst nahe am Steg an Ecke vi, weg von den Plätzen taken und den Linien lines. Ist der
## Platz genau vor dem Steg (Abstand out zur Ecke) frei, dann dort.
func place(vi: int, taken: Array, lines: Array = [], out := BERTH, apart := APART) -> Vector2:
	var want := berth(vi, out)
	var crossed := func(p: Vector2) -> bool: return lines.any(func(l): return p.distance_to(l[_closest(l, p)]) < PASS + 0.05)
	if fits(want, vi) and land_dist(want) >= 1.45 and taken.all(func(t): return want.distance_to(t) > apart) and not crossed.call(want):
		return want
	var best := want
	var best_d := INF
	for keep: float in [1.7, 1.45]:
		for c in _cells(want, 3.0):
			var p := _at(c)
			# Nebeneinander am Ufer, nicht hintereinander: So kommt jedes frei aufs Meer.
			var d := p.distance_to(want) + 1.5 * maxf(0.0, land_dist(p) - keep)
			if d < best_d and _free(p, keep) and taken.all(func(t): return p.distance_to(t) > apart):
				# Auf einer Linie nur, wenn es sonst keinen Platz gibt.
				if crossed.call(p):
					d += 10.0
				if d < best_d:
					best = p
					best_d = d
		if best_d < INF:
			break
	return best


## Steht dem Liegeplatz p an Ecke vi kein fremder Steg im Weg?
func fits(p: Vector2, vi: int) -> bool:
	return _piers.all(func(k): return k[2] == vi or p.distance_to(k[0]) >= k[1] + 0.2)


## Plätze für n freie Schiffe nahe dem Steg an Ecke vi, neben allen Linien.
func spots(vi: int, n: int, taken: Array = [], lines: Array = []) -> Array[Vector2]:
	var at := berth(vi)
	var out := sea_dir(vi)
	var along := Vector2(-out.y, out.x) * 0.5
	# Vor dem Steg bleibt Platz, auch für den breiteren Händler.
	var full: Array = taken + [at, at + out * 0.6, at + along + out * 0.2, at - along + out * 0.2,
		at + along + out * 0.7, at - along + out * 0.7]
	var mine: Array[Vector2] = []
	for i in n:
		mine.append(place(vi, full, lines))
		full.append(mine[-1])
	return mine


## Legt die Seewege routes ([Spieler, Insel, Ecke daheim, Ecke drüben]): jedem an beiden Enden ein eigener Liegeplatz und
## dazwischen eine Linie, die alle anderen Liegeplätze umfährt. Was schon lag und frei ist, bleibt genau so.
## guests = Liegeplätze der Händler.
func lay(routes: Array, guests: Array = []) -> Dictionary:
	var old := _laid
	_laid = {}
	for r in old.keys() + routes:
		if routes.has(r) and not _laid.has(r):
			_laid[r] = old.get(r, {"ends": [], "pts": PackedVector2Array(), "trunk": PackedVector2Array(), "extra": [], "tracks": [] as Array[Track], "seen": null})
	var taken: Array = guests.duplicate()
	for r in _laid:
		var way: Dictionary = _laid[r]
		if not way.ends.is_empty() and not (fits(way.ends[0], r[2]) and fits(way.ends[1], r[3])):
			way.ends = []
			way.seen = null
		taken.append_array(way.ends)
	# Reihum: Neue Plätze meiden die Linien von vorher, neue Linien die Plätze. Kam doch noch einer in den Weg, liegt die
	# Linie im zweiten Durchgang neu.
	for pass_no in 2:
		var fresh := {}  # Häfen mit einer neuen Linie: Was danach in sie mündet, muss mit.
		for r in _laid:
			var way: Dictionary = _laid[r]
			if way.ends.is_empty():
				var lines: Array = _laid.values().map(func(w): return w.pts).filter(func(l): return not l.is_empty())
				for vi: int in [r[2], r[3]]:
					way.ends.append(place(vi, taken, lines))
					taken.append(way.ends[-1])
			var home := Vector2i(r[0], r[2])
			var ships: Array = taken.filter(func(t): return not way.ends.has(t))
			if way.seen == null or fresh.has(home) or _crossed(way.pts, way.seen, ships):
				fresh[home] = true
				await _draw(r, way, ships)
	return _laid


## Zieht die Linie des Seewegs r neu, um die Schiffe ships herum.
func _draw(r: Array, way: Dictionary, ships: Array) -> void:
	way.seen = _piers + ships
	var trunks: Array = []
	for o in _laid:
		if o == r:
			break
		if o[0] == r[0] and o[2] == r[2] and not _laid[o].pts.is_empty():
			trunks.append(_laid[o].trunk)
	var shut := _shut(ships, PASS)
	var trunk := _join(trunks, await _line(way.ends[0], way.ends[1], r[2], r[3]))
	_reopen(shut)
	if trunk.is_empty():
		trunk = await _line(way.ends[0], way.ends[1], r[2], r[3])
	way.trunk = trunk
	way.pts = PackedVector2Array()
	way.extra = []
	way.tracks = [] as Array[Track]
	if trunk.is_empty():
		return
	# Die letzten Stücke vor beiden Stegen: längsseits heran und vorwärts wieder hinaus (wie an einer Haltestelle).
	var even := _even(trunk, 0.1)
	var back := even.duplicate()
	back.reverse()
	shut = _shut(ships, PASS)
	var a := await _moor(way.ends[0], r[2], even)
	var b := await _moor(way.ends[1], r[3], back)
	_reopen(shut)
	# Wo kein Platz für den Bogen ist, bleibt es dort beim geraden Weg an den Steg.
	var none := {"cut": 0, "away": PackedVector2Array(), "into": PackedVector2Array()}
	if a.is_empty():
		a = none
	if b.is_empty():
		b = none
	if a.cut + b.cut >= even.size() - 2:
		a = none
		b = none
	way.pts = _moored(a, b, even, way.ends[1])
	# Bilden die Bögen mit der Linie eine Schlinge, bleibt es an dem Ende beim geraden Weg.
	for drop in [[none, b], [a, none], [none, none]]:
		if not _knotted(way.pts):
			break
		a = drop[0]
		b = drop[1]
		way.pts = _moored(a, b, even, way.ends[1])
	var mid := even.slice(a.cut, even.size() - b.cut)
	var dim := mid.duplicate()
	dim.reverse()
	var home: PackedVector2Array = b.away + (dim.slice(0, -1) + a.into + PackedVector2Array([way.ends[0]]) if a.cut > 0 else dim)
	if a.cut > 0:
		way.extra.append(a.into + PackedVector2Array([way.ends[0]]))
	if b.cut > 0:
		way.extra.append(b.away + PackedVector2Array([mid[-1]]))
	for pts: PackedVector2Array in [home, way.pts]:
		way.tracks.append(Track.new(_even(pts, Track.STEP), CRUISE, SPIN, BRAKE * 0.6))


## Die Fahrt hinaus: Bogen a vom Liegeplatz, die Linie even dazwischen, Bogen b bis an den Platz end.
static func _moored(a: Dictionary, b: Dictionary, even: PackedVector2Array, end: Vector2) -> PackedVector2Array:
	var mid := even.slice(a.cut, even.size() - b.cut)
	return a.away + (mid.slice(0, -1) + b.into + PackedVector2Array([end]) if b.cut > 0 else mid)


## Kommt die Linie sich selbst wieder nahe (eine Schlinge)?
static func _knotted(pts: PackedVector2Array) -> bool:
	for i in pts.size():
		var j := i + 12
		while j < pts.size():
			var d := pts[i].distance_to(pts[j])
			if d < 0.12:
				return true
			j += maxi(1, floori((d - 0.12) / 0.1))  # Punkte liegen höchstens 0,1 auseinander
	return false


## Strafe für einen Anlegebogen curve am Platz at: Schleifen (er kommt der Linie line hinter Punkt cut oder dem Platz
## selbst wieder nahe) und Rumpf über dem Steg (von der Ecke pier PIER_END weit in Richtung sea).
func _moor_cost(curve: PackedVector2Array, at: Vector2, pier: Vector2, sea: Vector2, line: PackedVector2Array, cut: int) -> float:
	var cost := 0.0
	for i in range(cut + 3, mini(line.size(), cut + 60), 2):
		for x in curve:
			if x.distance_squared_to(line[i]) < 0.04 and x.distance_squared_to(line[cut]) > 0.25:
				cost += 100.0
				break
	for i in curve.size():
		for j in range(i + 12, curve.size()):
			if curve[i].distance_squared_to(curve[j]) < 0.04:
				return cost + 100.0
	var tip := pier + sea * PIER_END
	for k in curve.size():
		var x := curve[k]
		var far := minf(k, curve.size() - k) * 0.1
		if far > 1.0 and x.distance_to(at) < 0.3:
			cost += 100.0
		if land_dist(x) < LANE - 0.01:
			cost += 100.0
		if far > 0.3 and x.distance_to(Geometry2D.get_closest_point_to_segment(x, pier, tip)) < 0.62:
			cost += 100.0
	return cost


## Anlegen am Liegeplatz at des Stegs an Ecke vi; line = die Linie von dort hinaus (Punkte alle 0,1). Das Schiff liegt
## längsseits, die Bordwand parallel zum Querkopf, und fährt in Bugrichtung (head) wieder los: away = Bogen vom Platz bis
## an Punkt cut der Linie, into = Bogen von dort zurück bis an den Platz (ohne Endpunkte). Die Bugrichtung ist die, mit der
## beide Bögen am kürzesten und freiesten sind. Leer, wenn die Linie zu kurz ist.
func _moor(at: Vector2, vi: int, line: PackedVector2Array) -> Dictionary:
	var cut := mini(roundi(MOOR / 0.1), line.size() / 2 - 2)
	if cut < 6:
		return {}
	var q := line[cut]
	var e := (line[cut + 1] - line[cut - 1]).normalized()
	var sea := sea_dir(vi)
	var pier: Vector2 = _board.vertices[vi].pos
	var best := {}
	for side: float in [1.0, -1.0]:
		var head := Vector2(sea.y, -sea.x) * side
		# Am liebsten dreht der Bogen am Liegeplatz seewärts, weg von Steg und Ufer.
		var seaward := signf(Vector2(-head.y, head.x).dot(sea))
		# Ein Stück geradeaus längsseits am Steg: Dort gleitet es aus und legt an.
		var glide := PackedVector2Array()
		for k in GLIDE_N:
			glide.append(at + head * 0.1 * k)
		var off := at + head * 0.1 * GLIDE_N
		var on := at - head * 0.1 * GLIDE_N
		var slide := PackedVector2Array()
		for k in GLIDE_N:
			slide.append(on + head * 0.1 * k)
		for turn: float in [seaward, 0.0]:
			var away := {}
			var into := {}
			for r: float in MOOR_R:
				# Der weiteste Bogen, der frei bleibt.
				var w := _curve(off, head, q, e, r, turn)
				w.line = glide + w.line
				w.cost += _moor_cost(w.line, at, pier, sea, line, cut)
				if away.is_empty() or (away.cost >= 100.0 and w.cost < away.cost):
					away = w
				var i := _curve(q, -e, on, head, r, 0.0, turn)
				i.line = i.line + slide
				i.cost += _moor_cost(i.line, at, pier, sea, line, cut)
				if into.is_empty() or (into.cost >= 100.0 and i.cost < into.cost):
					into = i
				await _breathe()
			var cost: float = away.cost + into.cost
			if best.is_empty() or cost < best.cost:
				best = {"cost": cost, "head": head, "away": away.line, "into": into.line, "cut": cut}
	if best.cost >= 100.0:
		return {}
	return best


## Liegt der Linie ein Steg oder Schiff im Weg, das sie noch nicht kannte?
func _crossed(pts: PackedVector2Array, seen: Array, ships: Array) -> bool:
	for k in _piers + ships:
		if not seen.has(k):
			var at: Vector2 = k if k is Vector2 else k[0]
			var wide: float = PASS if k is Vector2 else k[1]
			for p in pts:
				if p.distance_to(at) < wide - 0.02:
					return true
	return false


## Führt job aus, während um jedes Schiff in ships ein Kreis gesperrt ist.
func _around(ships: Array, wide: float, job: Callable) -> Variant:
	var shut := _shut(ships, wide)
	var out = job.call()
	_reopen(shut)
	return out


## Sperrt um jedes Schiff in ships einen Kreis; _reopen() mit dem Ergebnis stellt den Stand davor wieder her.
func _shut(ships: Array, wide: float) -> Array:
	var known := _piers
	var room := _room.duplicate()
	_piers = known.duplicate()
	var shut: Array[Vector2i] = []
	for b: Vector2 in ships:
		_piers.append([b, wide, -2])
		_crowd(_piers[-1])
		for c in _cells(b, wide + 0.02):
			if not _grid.is_point_solid(c):
				_grid.set_point_solid(c)
				shut.append(c)
	return [known, room, shut]


func _reopen(before: Array) -> void:
	for c: Vector2i in before[2]:
		_grid.set_point_solid(c, false)
	_piers = before[0]
	_room = before[1]


## Linie zwischen den Liegeplätzen an zwei Ecken, ohne Rücksicht auf Schiffe (Seekarte), Punkte alle 0,1. Leer ohne Weg.
func line(a: int, b: int) -> PackedVector2Array:
	var key := "%d_%d" % [a, b]
	if not _drawn.has(key):
		_drawn[key] = await _line(berth(a), berth(b), a, b)
	return _drawn[key]


## Der kürzeste ruhige Bogen übers Wasser vom Liegeplatz p an Ecke a zum Liegeplatz q an Ecke b.
func _line(p: Vector2, q: Vector2, a: int, b: int) -> PackedVector2Array:
	var known := _piers
	# Die eigenen Stege zählen immer als Hindernis, auch wenn dort noch keiner steht.
	_piers = known.duplicate()
	for vi in [a, b]:
		if not known.any(func(k): return k[2] == vi):
			_piers.append([berth(vi, PIER_MID), PIER_R, vi])
			_crowd(_piers[-1])
	var pts := _raw(p, q)
	if not pts.is_empty():
		for pass_no in MIDDLE:
			pts = _to_middle(pts)
			await _breathe()
		# Erst grob, dann fein: das spart den größten Teil der Rechenzeit.
		for pass_no in range(0, 150, BREATH):
			pts = _calm(pts, 1, 1 << 30, 150, 0, 2, pass_no, pass_no + BREATH)
			await _breathe()
		pts = _even(pts, 0.1)
		for pass_no in range(0, 10 + 24, BREATH_FINE):
			pts = _calm(pts, 1, 1 << 30, 10, 24, 5, pass_no, pass_no + BREATH_FINE)
			await _breathe()
		pts = await _sweep(pts)
	_piers = known
	return pts


## Weite Bögen wie bei einem echten Schiff: erst, wo Platz ist, bis SEA vom Ufer weg (in engen Durchfahrten zur Mitte),
## dann über ein ganzes Feld hinweg gerundet, sodass kein Knick und kein Hin und Her bleibt. Käme der Bogen dem Land oder
## einem Steg zu nahe, wird er enger.
func _sweep(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size() - 1
	if n < 8:
		return pts
	pts = _bow(pts)
	for pass_no in SWEEP:
		for i in range(1, n):
			var p := pts[i].lerp((pts[i - 1] + pts[i + 1]) * 0.5, 0.5)
			var wide := smoothstep(0.4, 1.6, minf(i, n - i) * 0.1)
			if wide > 0.0 and not _open(p):
				var shove := Vector2.ZERO
				for q in _lands(p):
					var d := p.distance_to(q)
					if d < SEA:
						shove += (p - q) / maxf(d, 0.001) * (SEA - d)
				p += shove * 0.3 * wide
			pts[i] = _push(p, LANE, LANE_W)
		await _breathe()
	# Je Stelle der weiteste Bogen, der dort und ringsum frei bleibt; dazwischen weich übergeblendet.
	var levels: Array[PackedVector2Array] = []
	for sigma: float in SWEEP_SIGMA:
		levels.append(_gauss(pts, sigma))
	levels.append(pts)
	var pick := PackedFloat32Array()
	pick.resize(n + 1)
	pick.fill(levels.size() - 1)
	for l in range(levels.size() - 2, -1, -1):
		var bad := PackedInt32Array()
		for i in n + 1:
			if not _clear(levels[l][i]):
				bad.append(i)
		for i in n + 1:
			if bad.is_empty() or Array(bad).all(func(b): return absi(b - i) > 15):
				pick[i] = l
	var soft := PackedFloat32Array(pick)
	for i in n + 1:
		var sum := 0.0
		var w_all := 0.0
		for k in range(maxi(0, i - 20), mini(n, i + 20) + 1):
			var w := exp(-0.5 * (k - i) * (k - i) / 64.0)
			sum += maxf(pick[k], pick[i]) * w if absi(k - i) <= 4 else pick[k] * w
			w_all += w
		soft[i] = maxf(pick[i], sum / w_all)
	var out := pts.duplicate()
	for i in range(1, n):
		var l := mini(floori(soft[i]), levels.size() - 2)
		out[i] = levels[l][i].lerp(levels[l + 1][i], soft[i] - l)
	if Array(out).all(_clear):
		return out
	for round_ in levels:
		if Array(round_).all(_clear):
			return round_
	return pts


## Weit genug weg von Land und Stegen für eine fertige Linie?
func _clear(p: Vector2) -> bool:
	return _open(p) or (land_dist(p) >= LANE - 0.03 and _piers.all(func(k): return p.distance_to(k[0]) >= k[1] - 0.03))


## Biegt die Linie zu einem flachen Bogen (Stich BOW der Länge, höchstens BOW_MAX), zu der Seite mit mehr Wasser.
func _bow(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size() - 1
	var along := PackedFloat32Array([0.0])
	for i in n:
		along.append(along[i] + pts[i].distance_to(pts[i + 1]))
	var total := along[n]
	var side := (pts[n] - pts[0]).orthogonal().normalized()
	var sag := minf(total * BOW, BOW_MAX)
	var best := pts
	var best_score := -INF
	for dir: float in [1.0, -1.0, 0.0]:
		var bent := pts.duplicate()
		var score := 0.0
		for i in range(1, n):
			bent[i] += side * dir * sag * sin(PI * along[i] / total)
			score += minf(land_dist(bent[i]), WISH + 0.4)
		# Gleich viel Wasser: lieber gebogen als gerade (die gerade Linie kommt zuletzt).
		if score > best_score:
			best = bent
			best_score = score
	return best


## Gauß-geglättet mit Breite sigma (Feld-Einheiten, Punkte je 0,1); zu den Enden hin schmaler, die Enden bleiben.
static func _gauss(pts: PackedVector2Array, sigma: float) -> PackedVector2Array:
	var n := pts.size() - 1
	var out := pts.duplicate()
	for i in range(1, n):
		var s := minf(sigma * 10.0, minf(i, n - i) * 0.5)
		var r := mini(ceili(s * 2.5), mini(i, n - i))
		var sum := Vector2.ZERO
		var w_all := 0.0
		for k in range(-r, r + 1):
			var w := exp(-0.5 * k * k / maxf(s * s, 0.01))
			sum += pts[i + k] * w
			w_all += w
		out[i] = sum / w_all
	return out


## Kommt die Linie own einer früheren aus demselben Hafen (trunks) nahe, läuft sie bis dort auf deren Bahn: Sie schert
## kurz nach dem Steg ein und später sanft wieder aus.
func _join(trunks: Array, own: PackedVector2Array) -> PackedVector2Array:
	var best := own
	var best_at := 0
	for trunk: PackedVector2Array in trunks:
		# Letzte Stelle (von zu Hause aus), an der die eigene Linie der früheren nahe ist.
		for i in range(own.size() - 1, best_at, -1):
			var j := _closest(trunk, own[i])
			if own[i].distance_to(trunk[j]) < JOIN:
				var from := mini(i + 5, own.size() - 1)
				var to := j - 9
				for lead: int in [LEAD, LEAD + 12]:
					if to > lead + 10 and to + own.size() - from < own.size() * 1.25:
						var way := own.slice(0, 1)
						_bridge(way, trunk[lead])
						var on := way.size()
						way.append_array(trunk.slice(lead, to + 1))
						var off := way.size()
						_bridge(way, own[from])
						var end := way.size()
						way.append_array(own.slice(from))
						way = _calm(way, 1, on + 4, 60, 30)
						way = _calm(way, off - 5, end + 14, 60, 30)
						# Liegt ein Schiff oder Steg dazwischen, bleibt sie lieber für sich.
						if _clean(way):
							best = way
							best_at = i
							break
				break
	return best


## Hält die ganze Linie Abstand zu Land, Stegen und Schiffen, und ist sie ohne Knick?
func _clean(pts: PackedVector2Array) -> bool:
	for i in range(2, pts.size() - 2):
		if absf((pts[i] - pts[i - 2]).angle_to(pts[i + 2] - pts[i])) > JOIN_BEND:
			return false
	return Array(pts).all(func(p): return _open(p) or (land_dist(p) >= LANE - 0.05 and _piers.all(func(k): return p.distance_to(k[0]) >= k[1] - 0.05)))


## Verlängert die Linie gerade bis kurz vor to.
static func _bridge(way: PackedVector2Array, to: Vector2) -> void:
	var from := way[-1]
	var gap := maxi(1, ceili(from.distance_to(to) / 0.1))
	for k in range(1, gap):
		way.append(from.lerp(to, float(k) / gap))


## Je Punkt von pts der nächste Punkt einer der Linien before und deren Querrichtung; INF = keine in der Nähe.
func beside(pts: PackedVector2Array, before: Array) -> Array[PackedVector2Array]:
	var at := PackedVector2Array()
	var across := PackedVector2Array()
	for p in pts:
		var other := Vector2.INF
		var side := Vector2.ZERO
		for other_line: PackedVector2Array in before:
			if other_line.size() < 2:
				continue
			var j := _closest(other_line, p)
			if p.distance_to(other_line[j]) < minf(1.0, p.distance_to(other)):
				other = other_line[j]
				side = (other_line[mini(j + 1, other_line.size() - 1)] - other_line[maxi(j - 1, 0)]).normalized().orthogonal()
		at.append(other)
		across.append(side)
	return [at, across]


func _closest(pts: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i in pts.size():
		if pts[i].distance_squared_to(p) < pts[best].distance_squared_to(p):
			best = i
	return best


## Glättet die Punkte first bis last einer offenen Linie; sie bleibt dabei auf dem Wasser.
## Von den passes und danach after Durchgängen laufen nur die Nummern from bis vor to.
func _calm(pts: PackedVector2Array, first: int, last: int, passes: int, after: int, wide := 5,
		from := 0, to := 1 << 30) -> PackedVector2Array:
	var n := pts.size() - 1
	first = maxi(1, first)
	last = mini(last, n - 1)
	for pass_no in range(from, mini(to, passes)):
		for reach in [wide, 1]:
			for i in range(first, last + 1):
				var r := mini(reach, mini(i, n - i))
				pts[i] = pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.6)
				if pass_no % 4 == 0 or pass_no == passes - 1:
					pts[i] = _push(pts[i], LANE + 0.08, 0.12)
	# Nachgezogen mit weniger Abstand zum Ufer: Aus den Ecken entlang der Küste werden weite Bögen.
	for pass_no in range(maxi(0, from - passes), mini(to - passes, after)):
		for i in range(first, last + 1):
			pts[i] = pts[i].lerp((pts[i - 1] + pts[i + 1]) * 0.5, 0.6)
			if pass_no < after - 4:
				pts[i] = _push(pts[i], LANE)
	return pts


## Kürzeste Bahn aus Bogen, Gerade, Bogen (Halbmesser r) von p in Richtung d nach q in Richtung e (Dubins).
## cost = Länge, dazu 100 je Punkt, der Land oder Stegen zu nahe kommt.
## turn1/turn2 (nicht 0): nur dieser Drehsinn für den ersten/letzten Bogen.
func _curve(p: Vector2, d: Vector2, q: Vector2, e: Vector2, r: float, turn1 := 0.0, turn2 := 0.0) -> Dictionary:
	var best := {"cost": INF, "line": PackedVector2Array()}
	for s1: float in ([turn1] if turn1 != 0.0 else [1.0, -1.0]):  # 1 = rechts herum
		for s2: float in ([turn2] if turn2 != 0.0 else [1.0, -1.0]):
			var c1 := p + Vector2(-d.y, d.x) * s1 * r
			var c2 := q + Vector2(-e.y, e.x) * s2 * r
			var v := c2 - c1
			var psi := v.angle()
			if s1 != s2:
				if v.length() < 2.0 * r + 0.001:
					continue
				psi += asin(2.0 * s1 * r / v.length())
			elif v.length() < 0.001:
				psi = e.angle()
			var a1 := fposmod(s1 * (psi - d.angle()), TAU)
			var a2 := fposmod(s2 * (e.angle() - psi), TAU)
			a1 = 0.0 if a1 > TAU - 0.02 else a1
			a2 = 0.0 if a2 > TAU - 0.02 else a2
			var line := PackedVector2Array()
			var n1 := ceili(a1 * r / 0.1)
			for i in n1:
				line.append(c1 + (p - c1).rotated(s1 * a1 * i / n1))
			var u := Vector2.from_angle(psi)
			var from := c1 - Vector2(-u.y, u.x) * s1 * r
			var to := c2 - Vector2(-u.y, u.x) * s2 * r
			var n2 := maxi(1, ceili(from.distance_to(to) / 0.1))
			for i in n2:
				line.append(from.lerp(to, float(i) / n2))
			var n3 := ceili(a2 * r / 0.1)
			for i in n3:
				line.append(c2 + (to - c2).rotated(s2 * a2 * i / n3))
			var cost := (a1 + a2) * r * 1.5 + from.distance_to(to)
			# Winzige Kehren zieht das Glätten zu einer Spitze zusammen.
			if r < 0.35:
				cost += 12.0 * (maxf(0.0, a1 - 2.4) + maxf(0.0, a2 - 2.4))
			for i in line.size():
				if cost >= best.cost:
					break
				var x := line[i]
				if _open(x):
					continue
				if land_dist(x) < LANE - 0.01 or _piers.any(func(k): return x.distance_to(k[0]) < k[1] - 0.01):
					cost += 100.0
				else:
					# Auch Bug und Heck bleiben frei.
					var tip := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized() * TIP
					for y: Vector2 in [x + tip, x - tip]:
						if land_dist(y) < LANE - 0.06 or _piers.any(func(k): return y.distance_to(k[0]) < k[1] + 0.02):
							cost += 20.0
			if cost < best.cost:
				best = {"cost": cost, "line": line}
	return best


## Einfache Fahrt von p nach q; heading = Fahrtrichtung am Anfang (Null = liegt still); haste = schneller als üblich. null ohne Weg.
## Mit along kommt es in dieser Richtung an (längsseits).
func ride(p: Vector2, heading: Vector2, q: Vector2, along := Vector2.ZERO, haste := 1.0) -> Track:
	var lead := PackedVector2Array([p])
	if heading != Vector2.ZERO:
		for k in range(1, 4):
			lead.append(_push(p + heading * 0.15 * k, LANE))
	var tail := PackedVector2Array()
	if along != Vector2.ZERO:
		for k in range(4, 0, -1):
			tail.append(_push(q - along * 0.15 * k, LANE))
	tail.append(q)
	var mid := _middle(lead[-1], tail[0])
	if mid.is_empty():
		return null
	var bend := _swing_in(mid, q, along) if along != Vector2.ZERO else PackedVector2Array()
	if bend.is_empty():
		lead.append_array(mid.slice(1))
		lead.append_array(tail.slice(1))
	else:
		lead.append_array(bend)
	return Track.new(_smooth(lead, [q] if along != Vector2.ZERO else []), CRUISE * haste, SPIN * minf(haste, 3.0), BRAKE * 0.6 * haste * haste)


## Mittellinie mid, die am Ende im weitesten möglichen Bogen in Richtung along nach q einschwenkt; leer, wenn es nicht geht.
func _swing_in(mid: PackedVector2Array, q: Vector2, along: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := mid.size() - 1
	for r: float in [0.5, 0.4, 0.3, 0.22, 0.15]:
		var best := 90.0
		for wish in [4, 7, 10, 2]:
			var i := maxi(0, n - wish)
			var d := (mid[mini(i + 1, n)] - mid[maxi(i - 1, 0)]).normalized()
			if d == Vector2.ZERO:
				continue
			var way := _curve(mid[i], d, q - along * 0.3, along, r)
			if way.cost < best:
				best = way.cost
				out = mid.slice(1, i + 1)
				out.append_array(way.line)
				for k in 4:
					out.append(q - along * 0.1 * (3 - k))
		if not out.is_empty():
			break
	return out


## Vom Liegeplatz p (Bug in Richtung heading) im weiten Bogen dist weit aufs Meer hinaus, ungefähr in Richtung out und um
## die Schiffe ships herum; null, wenn kein Platz ist.
func leave(p: Vector2, heading: Vector2, out: Vector2, dist: float, ships: PackedVector2Array, haste := 1.0) -> Track:
	var best := {"cost": 90.0}
	_around(ships, 0.5, func(): best.merge(_way_out(p, heading, out, dist), true))
	if not best.has("line"):
		return null
	return Track.new(_smooth(best.line, [p]), CRUISE * haste, SPIN * minf(haste, 3.0), BRAKE * 0.6 * haste * haste)


func _way_out(p: Vector2, heading: Vector2, out: Vector2, dist: float) -> Dictionary:
	var best := {"cost": 90.0}
	# Ist es eng, dreht es sich erst auf der Stelle (r = 0).
	for r: float in [0.45, 0.25, 0.0]:
		for turn: float in [0.0, 0.5, -0.5, 0.9, -0.9, 1.3, -1.3, 1.8, -1.8]:
			var dir := out.rotated(turn)
			var way := _curve(p, heading if r > 0.0 else dir, p + dir * dist, dir, maxf(r, 0.25))
			if way.cost < best.cost:
				best = way
		if best.has("line"):
			break
	return best


## Bleibt die Fahrt track mit dem ganzen Rumpf frei von Land und Stegen ?
func afloat(track: Track) -> bool:
	var n := track.pts.size()
	for i in range(2, n, 2):
		var x := track.pts[i]
		if _open(x):
			continue
		if land_dist(x) < LANE - 0.05 or _piers.any(func(k): return k[2] != -2 and x.distance_to(k[0]) < k[1] - 0.05):
			return false
	# Der Rumpf streift keinen Steg (außer ganz am Anfang und Ende, wo er daneben liegt).
	for k in _piers:
		if k[2] < 0:
			continue
		var base: Vector2 = _board.vertices[k[2]].pos
		var tip: Vector2 = base + sea_dir(k[2]) * PIER_END
		for i in range(0, n, 2):
			var x := track.pts[i]
			if x.distance_to(track.pts[0]) > 0.5 and x.distance_to(track.pts[-1]) > 0.5 and x.distance_to(Geometry2D.get_closest_point_to_segment(x, base, tip)) < 0.62:
				return false
	return true


## Umweg von p nach q (dort in Richtung along) um stehende Schiffe herum, möglichst mit viel Abstand; null, wenn kein
## Platz ist.
func detour(p: Vector2, q: Vector2, along: Vector2, ships: PackedVector2Array, haste := 1.0, heading := Vector2.ZERO) -> Track:
	for wide: float in [0.6, 0.46]:
		var track: Track = _around(ships, wide, func(): return ride(p, heading, q, along, haste))
		if track != null and not Array(track.pts).any(func(x): return x.distance_to(p) > 0.15 and Array(ships).any(func(b): return x.distance_to(b) < wide - 0.1)):
			return track
	return null


## Geglättete Mittellinie von p nach q, Punkte alle 0,2; leer ohne Weg.
func _middle(p: Vector2, q: Vector2) -> PackedVector2Array:
	var pts := _raw(p, q)
	if not pts.is_empty():
		for pass_no in MIDDLE:
			pts = _to_middle(pts)
	return pts


## Der rohe Weg über das Raster, Punkte alle 0,2.
func _raw(p: Vector2, q: Vector2) -> PackedVector2Array:
	var raw := _grid.get_point_path(_open_cell(p), _open_cell(q))
	if raw.is_empty():
		return raw
	raw.insert(0, p)
	raw.append(q)
	return _even(raw, 0.2)


## Ein Durchgang: glätten und in engen Durchfahrten zur Mitte rücken.
func _to_middle(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size() - 1
	for reach in [4, 1]:
		for i in range(1, n):
			var r := mini(reach, mini(i, n - i))
			pts[i] = _centre(pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.6))
	return pts


## Gleichmäßig unterteilte Linie mit ungefähr gap Abstand.
func _even(line: PackedVector2Array, gap: float) -> PackedVector2Array:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var n := maxi(2, roundi(total / gap))
	var out := PackedVector2Array([line[0]])
	var seg := 0
	var done := 0.0
	for i in range(1, n + 1):
		var want := total * i / n
		while seg < line.size() - 2 and done + line[seg].distance_to(line[seg + 1]) < want:
			done += line[seg].distance_to(line[seg + 1])
			seg += 1
		out.append(line[seg].lerp(line[seg + 1], clampf((want - done) / maxf(line[seg].distance_to(line[seg + 1]), 0.00001), 0.0, 1.0)))
	return out


## Rundet eine rohe Spur zu weichen Bögen. Kein Punkt wandert ans Land; an den Liegeplätzen bleibt sie fast, wie sie ist.
func _smooth(raw: PackedVector2Array, docks: Array) -> PackedVector2Array:
	var pts := _even(raw, 0.1)
	var n := pts.size()
	var from := pts.duplicate()
	var give := PackedFloat32Array()
	for p in pts:
		var d := INF
		for q: Vector2 in docks:
			d = minf(d, p.distance_to(q))
		give.append(0.015 + 0.25 * smoothstep(0.35, 0.8, d))
	for pass_no in 14:
		for reach in [3, 1]:
			for i in range(1, n - 1):
				var r := mini(reach, mini(i, n - 1 - i))
				var p := pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.5)
				if pass_no < 11 or give[i] < 0.2:
					p = from[i] + (p - from[i]).limit_length(give[i])
				pts[i] = _push(p, LANE)
	# Fein unterteilen; die letzten Knicke zwischen den Punkten verschwinden.
	pts = _even(pts, Track.STEP)
	n = pts.size()
	for pass_no in 3:
		var src := pts.duplicate()
		for i in range(2, n - 2):
			pts[i] = (src[i - 2] + src[i - 1] * 2.0 + src[i] * 2.0 + src[i + 1] * 2.0 + src[i + 2]) / 8.0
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
