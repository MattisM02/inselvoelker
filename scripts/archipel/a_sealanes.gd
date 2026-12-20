extends RefCounted
## Seewege fürs Auge: Wege der Schiffe übers Wasser, mit Abstand zu Strand, Stegen und Hafenschild.
## Wegsuche auf einem feinen Gitter, danach geglättet; jeder Punkt bleibt gegen Land geprüft. Ein Seeweg ist eine
## Rundfahrt (a_track.gd): hin rechts, zurück auf der anderen Seite, an beiden Häfen ein Bogen mit Anlegestelle.
## Reine Ansicht: Reichweite rechnet weiter a_game.gd. Wege werden zwischengespeichert.

const Track = preload("res://scripts/archipel/a_track.gd")

const STEP := 0.25
## Abstand zur Mitte eines Landfelds: Ecke 1,0, Strand bis etwa 1,25. KEEP gilt für die Wegsuche, MID für die
## Mittellinie (in engen Durchfahrten die Mitte), LANE für die Fahrspuren.
const KEEP := 1.45
const MID := 1.56
const LANE := 1.4
const WISH := 2.1  # bis hierhin kostet Küstennähe extra
## Steg (Models.harbor in a_extras.gd): reicht von der Ecke aus bis PIER_END, der Querkopf ist PIER_HEAD breit.
## Freizuhalten ist ein Kreis um PIER_MID; längsseits vor dem Kopf liegt ein Schiff BERTH vor der Ecke.
const PIER_END := 0.92
const PIER_HEAD := 0.43
const PIER_W := 0.15
const PIER_MID := 0.5
const PIER_R := 0.68
const BERTH := 1.2
## Hier beginnt und endet die gezeichnete Linie (a_shipping.gd, a_seamap.gd); näher als JOIN laufen zwei zusammen.
const HEAD := 0.95
const JOIN := 0.42
## Halbe Länge eines Schiffs mit etwas Luft.
const TIP := 0.3
## Halber Abstand der Gegenspuren.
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
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
var _key := ""
## Stege: [Mittelpunkt, Radius, Ecke (-1 = Handelshafen)]
var _piers: Array = []
## Weitere feste Hindernisse an der Küste, gleich aufgebaut (Landzungen der Monumente).
var blocks: Array = []
var _loops := {}  # "a_b_platz" -> {track, ends, own}
var _spots := {}
var _drawn := {}  # gezeichnete Linien: "a_b" -> Punkte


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
	var key := pier_key(harbors, port_seen)
	if key == _key:
		return
	_key = key
	var old := _piers
	_piers = blocks.duplicate()
	for vi in harbors:
		_piers.append([_board.vertices[vi].pos + sea_dir(vi) * PIER_MID, PIER_R, vi])
	if port_seen and not _board.trade_port.is_empty():
		var tp: Dictionary = _board.trade_port
		var mid: Vector2 = (_board.vertices[tp.vertices[0]].pos + _board.vertices[tp.vertices[1]].pos) * 0.5
		_piers.append([mid + (_board.hexes[tp.sea_hex].pos - mid).normalized() * 0.6, 0.75, -1])
	_spots.clear()
	_drawn.clear()
	for k: String in _loops.keys():
		var l: Dictionary = _loops[k]
		if _hits_pier(l.track.pts, l.own, _piers.filter(func(p): return not old.has(p))):
			_loops.erase(k)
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
	for pier in _piers:
		for c in _cells(pier[0], pier[1]):
			_grid.set_point_weight_scale(c, 25.0)
		_crowd(pier)


static func pier_key(harbors: Array, port_seen: bool) -> String:
	return "%s%s" % [harbors, port_seen]


## Ist die Linie schon gesucht (line() kostet dann nichts)?
func knows(a: int, b: int) -> bool:
	return _drawn.has("%d_%d" % [a, b])


## Übernimmt anderswo gesuchte Linien (line()), wenn sie zu denselben Stegen gehören.
func learn(key: String, found: Dictionary) -> void:
	if key == _key:
		_drawn.merge(found)


## Ecken mit Steg.
func ports() -> Array:
	return _piers.map(func(p): return p[2]).filter(func(v): return v >= 0)


func _crowd(pier: Array) -> void:
	for c in _cells(pier[0], pier[1] + 0.6):
		_room[c.y * _size.x + c.x] = minf(_room[c.y * _size.x + c.x], _at(c).distance_to(pier[0]) - pier[1] - LANE_W)


func _hits_pier(pts: PackedVector2Array, own: Array, piers: Array) -> bool:
	for pier in piers:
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


## Genug Wasser für ein Schiff, auch neben den Stegen?
func clear_of(p: Vector2) -> bool:
	return land_dist(p) >= LANE - 0.02 and not _piers.any(func(k): return p.distance_to(k[0]) < k[1] - 0.02)


## Liegeplatz längsseits vor dem Kopf des Stegs an Ecke vi (Mitte des Schiffs, Rumpf quer zum Steg).
func berth(vi: int, out := BERTH) -> Vector2:
	return _board.vertices[vi].pos + sea_dir(vi) * out


## Plätze für n freie Schiffe nahe dem Liegeplatz an Ecke vi: nebeneinander auf dem Wasser und neben den Fahrspuren.
func spots(vi: int, n: int, tracks: Array = []) -> Array[Vector2]:
	var key := "%d_%d_%s" % [vi, n, tracks.map(func(t): return t.get_instance_id())]
	if not _spots.has(key):
		var at := berth(vi)
		var out := sea_dir(vi)
		var along := Vector2(-out.y, out.x) * 0.5
		# Vor dem Steg bleibt Platz, auch für den breiteren Händler.
		var taken: Array[Vector2] = [at, at + out * 0.6, at + along + out * 0.2, at - along + out * 0.2,
			at + along + out * 0.7, at - along + out * 0.7]
		var lane: Array[Vector2] = []
		for t in tracks:
			for i in range(0, t.pts.size(), 4):
				if t.pts[i].distance_to(at) < 3.5:
					lane.append(t.pts[i])
		for i in n:
			taken.append(_nearest(at, taken, lane))
		_spots[key] = taken.slice(6)
	return _spots[key]


func _nearest(want: Vector2, taken: Array, lane: Array) -> Vector2:
	var best := want
	var best_d := INF
	for c in _cells(want, 3.0):
		var p := _at(c)
		# Auf einer Fahrspur nur, wenn es sonst keinen Platz gibt.
		var d := p.distance_to(want)
		if d < best_d and _free(p, 1.62) and taken.all(func(t): return p.distance_to(t) > 0.65):
			if lane.any(func(t): return p.distance_to(t) < 0.55):
				d += 10.0
			if d < best_d:
				best = p
				best_d = d
	return best


## Rundfahrt zwischen den Häfen an Ecke a (docks[0]) und b; null, wenn es keinen Weg übers Wasser gibt.
func loop(a: int, b: int) -> Track:
	var key := "%d_%d" % [a, b]
	if _loops.has(key):
		return _loops[key].track
	# Die eigenen Stege zählen immer als Hindernis, auch wenn dort noch keiner steht.
	var known := _piers
	# Um fremde Stege einen größeren Bogen, damit dort ein Schiff liegen kann.
	_piers = known.map(func(p): return p if p[2] == a or p[2] == b or p[2] < 0 else [p[0], p[1] + 0.33, p[2]])
	for vi in [a, b]:
		if not known.any(func(p): return p[2] == vi):
			_piers.append([berth(vi, PIER_MID), PIER_R, vi])
			_crowd(_piers[-1])
	var mid := _middle(berth(a, BERTH + 0.4), berth(b, BERTH + 0.4))
	if mid.is_empty():
		_piers = known
		return null
	var back := mid.duplicate()
	back.reverse()
	# Am Hafen b: herein, längsseits vorbei, hinaus; dann auf der anderen Seite zurück und am Hafen a genauso.
	var eb := _harbour(mid, b)
	var ea := _harbour(back, a)
	var raw := _lane(mid, int(ea.off), mid.size() - 1 - int(eb.cut))
	raw.append_array(eb.line)
	raw.append_array(_lane(back, int(eb.off), mid.size() - 1 - int(ea.cut)))
	raw.append_array(ea.line)
	var track := Track.new(_smooth(raw, [berth(a), berth(b)]), true, CRUISE, SPIN, BRAKE * 0.6)
	_piers = known
	_moor(track, [a, b])
	_loops[key] = {"track": track, "own": [a, b]}
	return track


## Steht der Rundfahrt ein fremder Steg im Weg?
func blocked(t: Track) -> bool:
	return _hits_pier(t.pts, t.ports, _piers)


## Derselbe Seeweg mit leicht veränderter Linie.
func remake(t: Track, line: PackedVector2Array) -> Track:
	var track := Track.new(_even(line, Track.STEP, true), true, CRUISE, SPIN, BRAKE * 0.6)
	_moor(track, t.ports)
	return track


func _moor(track: Track, ports: Array) -> void:
	for vi: int in ports:
		# Angelegt wird dort, wo die Spur dem Liegeplatz am nächsten kommt.
		var best := 0
		var pier := berth(vi)
		for i in track.pts.size():
			if track.pts[i].distance_squared_to(pier) < track.pts[best].distance_squared_to(pier):
				best = i
		track.docks.append(best * Track.STEP)
		track.ports.append(vi)


## Fahrspur rechts neben der Mittellinie von Punkt i bis k.
func _lane(mid: PackedVector2Array, i: int, k: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for j in range(i, k + 1):
		out.append(mid[j] + _right(mid, j) * LANE_W)
	return out


static func _right(mid: PackedVector2Array, j: int) -> Vector2:
	var t := (mid[mini(j + 1, mid.size() - 1)] - mid[maxi(j - 1, 0)]).normalized()
	return Vector2(-t.y, t.x)


## Manöver am Hafen vi, wenn man auf der Mittellinie mid ankommt: von der rechten Spur herein, längsseits an den
## Liegeplatz und auf der Gegenspur hinaus, jeweils mit dem größten Bogen, den der Platz hergibt.
## cut und off = so viele Punkte vor dem Ende verlässt man die Mittellinie und kehrt auf sie zurück.
func _harbour(mid: PackedVector2Array, vi: int) -> Dictionary:
	var at := berth(vi)
	var out := sea_dir(vi)
	var along := Vector2(-out.y, out.x)
	var best := {}
	var best_cost := INF
	var n := mid.size() - 1
	for t: Vector2 in [along, -along]:
		var come := {"cost": INF}
		var go := {"cost": INF}
		for r: float in [0.6, 0.5, 0.4, 0.3, 0.22, 0.15]:
			# Enge Bögen kosten Zeit; ein kleiner Umweg ist besser.
			var slow := (0.6 - r) * 8.0
			if slow >= come.cost and slow >= go.cost:
				break
			for wish in [3, 6, 9, 12, 16]:
				var cut := mini(wish, n * 2 / 5)
				var m := mid[n - cut]
				var right := _right(mid, n - cut)
				var fwd := Vector2(right.y, -right.x)
				var way := _curve(m + right * LANE_W, fwd, at - t * 0.3, t, r)
				way.cost += slow - cut * 0.2
				if way.cost < come.cost:
					come = way
					come.cut = cut
				way = _curve(at + t * 0.36, t, m - right * LANE_W, -fwd, r)
				way.cost += slow - cut * 0.2
				if way.cost < go.cost:
					go = way
					go.cut = cut
		# Mit dem Steg an Steuerbord kreuzen sich Ein- und Ausfahrt nicht.
		var cost: float = come.cost + go.cost + (0.0 if t == along else 1.5)
		if cost < best_cost:
			best_cost = cost
			best = {"cut": come.cut, "off": go.cut, "line": come.line + PackedVector2Array([at - t * 0.3, at - t * 0.2, at - t * 0.1, at, at + t * 0.1, at + t * 0.2, at + t * 0.3]) + go.line}
	return best


## Kürzeste Bahn aus Bogen, Gerade, Bogen (Halbmesser r) von p in Richtung d nach q in Richtung e (Dubins).
## cost = Länge, dazu 100 je Punkt, der Land oder Stegen zu nahe kommt.
func _curve(p: Vector2, d: Vector2, q: Vector2, e: Vector2, r: float) -> Dictionary:
	var best := {"cost": INF, "line": PackedVector2Array()}
	for s1: float in [1.0, -1.0]:  # 1 = rechts herum
		for s2: float in [1.0, -1.0]:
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


## Wegpunkte vom Hafen an Ecke a zu dem an Ecke b (Hinweg der Rundfahrt, vom einen Liegeplatz zum anderen), z. B. für
## eine Seekarte. lane wählt nur Hin- (0) oder Rückweg (1) und darf fehlen. Leere Kurve ohne Weg.
func route(a: int, b: int, lane := 0) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = 0.1
	var track := loop(a, b)
	if track != null:
		var from := track.docks[lane % 2]
		var long := fposmod(track.docks[(lane + 1) % 2] - from, track.length)
		var n := ceili(long / 0.1)
		for i in n + 1:
			curve.add_point(track.at(from + long * i / n))
	return curve


## Linie eines Seewegs fürs Auge, vom Kopf des Stegs an Ecke a zu dem an Ecke b, Punkte alle 0,1: der kürzeste ruhige
## Bogen übers Wasser, ohne die Manöver der Schiffe vor den Häfen. Leer ohne Weg.
func line(a: int, b: int) -> PackedVector2Array:
	var key := "%d_%d" % [a, b]
	if not _drawn.has(key):
		var known := _piers
		# Die eigenen Stege hält die Linie nur knapp frei, denn sie endet an ihrem Kopf.
		_piers = known.filter(func(p): return p[2] != a and p[2] != b)
		for vi in [a, b]:
			_piers.append([berth(vi, 0.45), 0.45, vi])
		var pts := _middle(berth(a, BERTH + 0.3), berth(b, BERTH + 0.3))
		if not pts.is_empty():
			pts.insert(0, berth(a, HEAD))
			pts.append(berth(b, HEAD))
			# Erst grob, dann fein: das spart den größten Teil der Rechenzeit.
			pts = _calm(_even(pts, 0.2, false), 1, 1 << 30, 150, 0, 2)
			pts = _calm(_even(pts, 0.1, false), 1, 1 << 30, 10, 24)
		_piers = known
		_drawn[key] = pts
	return _drawn[key]


## Linien aus dem Hafen an Ecke a zu mehreren Zielen. Wo sich zwei nahe kommen, laufen sie ab dort auf derselben Bahn nach
## Hause: Jede spätere mündet sanft in eine frühere.
func lines(a: int, goals: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for b: int in goals:
		var own := line(a, b)
		var best := own
		var best_at := 0
		for trunk in out:
			# Letzte Stelle (von zu Hause aus), an der die eigene Linie der früheren nahe ist.
			for i in range(own.size() - 1, best_at, -1):
				var j := _closest(trunk, own[i])
				if own[i].distance_to(trunk[j]) < JOIN:
					var from := mini(i + 5, own.size() - 1)
					var to := maxi(0, j - 9)
					if to > 4 and to + own.size() - from < own.size() * 1.25:
						var way := trunk.slice(0, to + 1)
						var gap := maxi(1, ceili(trunk[to].distance_to(own[from]) / 0.1))
						for k in range(1, gap):
							way.append(trunk[to].lerp(own[from], float(k) / gap))
						way.append_array(own.slice(from))
						best = _calm(way, to - 4, to + gap + 14, 60, 30)
						best_at = i
					break
		out.append(best)
	return out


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
func _calm(pts: PackedVector2Array, first: int, last: int, passes: int, after: int, wide := 5) -> PackedVector2Array:
	var n := pts.size() - 1
	first = maxi(1, first)
	last = mini(last, n - 1)
	for pass_no in passes:
		for reach in [wide, 1]:
			for i in range(first, last + 1):
				var r := mini(reach, mini(i, n - i))
				pts[i] = pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.6)
				if pass_no % 4 == 0 or pass_no == passes - 1:
					pts[i] = _push(pts[i], LANE + 0.08, 0.12)
	# Nachgezogen mit weniger Abstand zum Ufer: Aus den Ecken entlang der Küste werden weite Bögen.
	for pass_no in after:
		for i in range(first, last + 1):
			pts[i] = pts[i].lerp((pts[i - 1] + pts[i + 1]) * 0.5, 0.6)
			if pass_no < after - 4:
				pts[i] = _push(pts[i], LANE - 0.1, -0.1)
	return pts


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
	return Track.new(_smooth(lead, [q] if along != Vector2.ZERO else [], false), false, CRUISE * haste, SPIN * minf(haste, 3.0), BRAKE * 0.6 * haste * haste)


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


## Vom Liegeplatz p (Bug in Richtung heading) im weiten Bogen dist weit aufs Meer hinaus, ungefähr in Richtung out.
func leave(p: Vector2, heading: Vector2, out: Vector2, dist: float, haste := 1.0) -> Track:
	var best := {"cost": 90.0}
	for turn: float in [0.0, 0.5, -0.5, 0.9, -0.9, 1.3, -1.3]:
		var dir := out.rotated(turn)
		var way := _curve(p, heading, p + dir * dist, dir, 0.45)
		if way.cost < best.cost:
			best = way
	if not best.has("line"):
		return null
	return Track.new(_smooth(best.line, [p], false), false, CRUISE * haste, SPIN * minf(haste, 3.0), BRAKE * 0.6 * haste * haste)


## Umweg von p nach q (dort in Richtung along) um stehende Schiffe herum; null, wenn kein Platz ist.
func detour(p: Vector2, q: Vector2, along: Vector2, ships: PackedVector2Array, haste := 1.0) -> Track:
	var known := _piers
	var room := _room.duplicate()
	_piers = known.duplicate()
	var shut: Array[Vector2i] = []
	var wide := 0.4 if haste == 1.0 else 0.6
	for b in ships:
		_piers.append([b, wide, -2])
		_crowd(_piers[-1])
		for c in _cells(b, wide + 0.02):
			if not _grid.is_point_solid(c):
				_grid.set_point_solid(c)
				shut.append(c)
	var track := ride(p, Vector2.ZERO, q, along, haste)
	for c in shut:
		_grid.set_point_solid(c, false)
	_piers = known
	_room = room
	if track != null:
		for x in track.pts:
			for b in ships:
				if x.distance_to(b) < wide - 0.1 and x.distance_to(p) > 0.15:
					return null
	return track


## Geglättete Mittellinie von p nach q, Punkte alle 0,2; leer ohne Weg.
func _middle(p: Vector2, q: Vector2) -> PackedVector2Array:
	var raw := _grid.get_point_path(_open_cell(p), _open_cell(q))
	if raw.is_empty():
		return raw
	raw.insert(0, p)
	raw.append(q)
	var pts := _even(raw, 0.2, false)
	var n := pts.size() - 1
	for pass_no in 20:
		for reach in [4, 1]:
			for i in range(1, n):
				var r := mini(reach, mini(i, n - i))
				pts[i] = _centre(pts[i].lerp((pts[i - r] + pts[i + r]) * 0.5, 0.6))
	return pts


## Gleichmäßig unterteilte Linie mit höchstens gap Abstand (bei Ringen ohne doppelten Anfangspunkt).
func _even(raw: PackedVector2Array, gap: float, ring: bool) -> PackedVector2Array:
	var line := raw.duplicate()
	if ring:
		line.append(raw[0])
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var n := maxi(2, roundi(total / gap))
	var out := PackedVector2Array([line[0]])
	var seg := 0
	var done := 0.0
	for i in range(1, n if ring else n + 1):
		var want := total * i / n
		while seg < line.size() - 2 and done + line[seg].distance_to(line[seg + 1]) < want:
			done += line[seg].distance_to(line[seg + 1])
			seg += 1
		out.append(line[seg].lerp(line[seg + 1], clampf((want - done) / maxf(line[seg].distance_to(line[seg + 1]), 0.00001), 0.0, 1.0)))
	return out


## Rundet eine rohe Spur zu weichen Bögen. Kein Punkt wandert ans Land; an den Liegeplätzen bleibt sie fast, wie sie ist.
func _smooth(raw: PackedVector2Array, docks: Array, ring := true) -> PackedVector2Array:
	var pts := _even(raw, 0.1, ring)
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
			for i in n:
				if not ring and (i == 0 or i == n - 1):
					continue
				var r: int = reach if ring else mini(reach, mini(i, n - 1 - i))
				var p := pts[i].lerp((pts[posmod(i - r, n)] + pts[(i + r) % n]) * 0.5, 0.5)
				if pass_no < 11 or give[i] < 0.2:
					p = from[i] + (p - from[i]).limit_length(give[i])
				pts[i] = _push(p, LANE)
	# Fein unterteilen; die letzten Knicke zwischen den Punkten verschwinden.
	pts = _even(pts, Track.STEP, ring)
	n = pts.size()
	for pass_no in 3:
		var src := pts.duplicate()
		for i in n:
			if ring or (i > 1 and i < n - 2):
				pts[i] = (src[posmod(i - 2, n)] + src[posmod(i - 1, n)] * 2.0 + src[i] * 2.0 + src[(i + 1) % n] * 2.0 + src[(i + 2) % n]) / 8.0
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
