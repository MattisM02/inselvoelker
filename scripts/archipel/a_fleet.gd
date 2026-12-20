extends Node3D
## Alle Schiffe des Archipel-Modus. Reine Ansicht: Jedes Schiff zeigt den Stand seines Seewegs (routes[insel].out).
## Am Ende des Zugs legt es ab, fährt hinüber und lädt dort; zu Beginn des nächsten Zugs kommt es heim. Dazwischen liegt
## es still. Wege: a_sealanes.gd, a_track.gd; die Wegsuche läuft nebenher in einem eigenen Faden.
##
## Jedes Schiff hat zwei feste Plätze, daheim und drüben, an denen es niemandem im Weg liegt. Kämen sich zwei
## unterwegs zu nahe, legt das spätere etwas später ab.

const BoardView = preload("res://scripts/view/board_view.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
const Track = preload("res://scripts/archipel/a_track.gd")
const AMonumentSite = preload("res://scripts/archipel/a_monument_site.gd")
const AFog = preload("res://scripts/archipel/a_fog.gd")
const Tempo = preload("res://scripts/core/tempo.gd")
const WAKE_SHADER := preload("res://assets/shaders/wake.gdshader")

const SHIP_SCALE := 2.35
const WATER_Y := BoardView.SEA_H - 0.01
## Rechenschritt; mehr als CATCH_UP Sekunden werden nach einem Hänger nicht nachgeholt.
const DT := 1.0 / 30.0
const CATCH_UP := 0.2
## Anfahren, Bremsen (Feld-Einheiten/s²), Ruck, Drehung (rad/s, rad/s²): nur für den Händler.
const ACCEL := 0.2
const BRAKE := Sealanes.BRAKE
const JERK := 0.7
const SPIN := 0.9
const SPIN_UP := 2.2
const CREEP := 0.05
## Rumpf: halbe Länge der Mittellinie (0,26 breit); GAP = Abstand der Mittellinien, den ein Schiff zu anderen hält.
const HALF := 0.28
const GAP := 0.34
## Näher dürfen sich zwei in Fahrt nicht kommen.
const TOUCH := 0.27
## So weit schaut der Händler voraus.
const LOOK := 1.8
## So viele Schiffe eines Seewegs sind höchstens zu sehen; sie fahren hintereinander.
const SHOW := 1
## Größte halbe Länge eines Bogens um ein liegendes Schiff.
const BEND := 1.3
## Dauer der Fahrten bei „Normal“ in Sekunden je Feld-Einheit, dazu kürzeste und längste Dauer. Auf die Heimfahrt
## wartet der Spieler: Sie ist kurz.
const OUTWARD := Vector3(0.6, 2.5, 6.0)
const HOMEWARD := Vector3(0.16, 1.0, 1.35)
const SHIFT_PLACE := Vector3(0.8, 1.2, 4.0)
## So viel später legt das nächste Schiff an, und so lange wartet eins höchstens, bis der Weg frei ist.
const STAGGER := 0.12
const WAIT_OUT := 5.0
const WAIT_HOME := 0.36
## So weit nach dem Ablegen ist der Steg wieder frei.
const ZONE_OUT := 0.95
## Liegen zwei Stege so dicht beieinander, gelten sie als einer.
const CLOSE := 1.9
const WAKE_LIFE := 2.6
const WAKE_STEP := 0.09
const WAKE_MAX := 1600


## Ein sichtbares Schiff legt ab ("off") oder an ("land").
signal moored(kind: String, ship: Ship)


class Ship:
	var node: Node3D
	var player := -1
	var island := -1  # -1 = freies Schiff am Hafen
	var num := 0
	## Das wievielte seines Seewegs; das erste trägt die Ladung.
	var nth := 0
	## Rundfahrt seines Seewegs und seine Plätze darauf (Weglängen: daheim, drüben).
	var loop: Track
	var stops := Vector2.ZERO
	## Ist es drüben oder auf dem Weg dorthin?
	var out := false
	var spot := Vector2.INF
	## Laufende Fahrt: von s0 aus way weit (negativ = rückwärts) auf track, Zeitpunkte je Wegstück in times.
	var track: Track
	var s0 := 0.0
	var way := 0.0
	var secs := 0.0
	var t := 0.0  # negativ = wartet noch aufs Ablegen
	var times := PackedFloat32Array()
	## Bögen um liegende Schiffe: (Weg ab s0, Versatz nach rechts, halbe Länge).
	var bends: Array[Vector3] = []
	## Rest eines Versatzes, der weich verschwindet (Seeweg wurde neu gelegt).
	var shift := Vector2.ZERO
	var s := 0.0
	var v := 0.0
	var a := 0.0
	var yaw := 0.0
	var spin := 0.0
	var pos := Vector2.ZERO
	var was := Vector2.ZERO
	var was_yaw := 0.0
	var docked := false
	## Nur Händler: Zeit nach einer Notbremse, belegter Steg, Weg seit dem Ablegen, Eile, Platz voraus.
	var hit := 0.0
	var port := -1
	var gone := INF
	var haste := 1.0
	var clear := INF
	var pace := 1.0
	var size := 1.0
	## Abstand von der Modellmitte zur Rumpfmitte (Bug länger als Heck); pos ist die Rumpfmitte.
	var nose := 0.0725
	var beat := 0.0
	var roll := 0.0
	var pitch := 0.0
	var foam := 0.0
	var scale := SHIP_SCALE
	var hidden := false

	func heading() -> Vector2:
		return Vector2(sin(yaw), cos(yaw))

	func half() -> float:
		return HALF * scale / SHIP_SCALE

	func moving() -> bool:
		return track != null

	## Anteil der Strecke, der zur Zeit at (Sekunden seit dem Ablegen) geschafft ist.
	func part(at: float) -> float:
		if at <= 0.0:
			return 0.0
		if at >= secs:
			return 1.0
		var f := at / secs
		var i := clampi(times.bsearch(f), 1, times.size() - 1)
		return (i - 1 + (f - times[i - 1]) / maxf(times[i] - times[i - 1], 0.000001)) / (times.size() - 1)

	## Lage und Bug zur Zeit at der laufenden Fahrt (ohne Fahrt: wo es liegt).
	func pose(at: float) -> Array[Vector2]:
		if track == null:
			return [pos, heading()]
		return at_way(way * part(at))

	## Lage und Bug nach dem Weg d der laufenden Fahrt, samt den Bögen um liegende Schiffe.
	func at_way(d: float) -> Array[Vector2]:
		var p := track.at(s0 + d)
		var dir := track.dir(s0 + d)
		var side := Vector2(-dir.y, dir.x)
		var off := 0.0
		var lean := 0.0
		for b in bends:
			var x := (d - b.x) / b.z
			if absf(x) < 1.0:
				off += b.y * (0.5 + 0.5 * cos(PI * x))
				lean -= b.y * 0.5 * PI / b.z * sin(PI * x)
		return [p + side * off, (dir + side * lean).normalized()]


var ships: Array[Ship] = []
var reduced := false
var view: BoardView
var fog: AFog
## Spieler und Insel des Seewegs, dessen Schiffe gerade verborgen sind (die Seekarte zeigt die Abfahrt selbst).
var veiled := Vector2i(-1, -1)
## false: Wegsuche sofort statt im Nebenfaden (Tests).
var threaded := true
## Andere große Schiffe im Wasser (Händler).
var guests: Array[Ship] = []
## Heimfahrten dieses Spielers warten auf land() (der Bildschirm ruft es, wenn der Spieler hinschaut); -1 = keine.
var hold := -1

## Linien der Seewege fürs Auge: [{player, pts, beside}], bei jeder Änderung eine neue Liste.
var drawn: Array = []

var _game
var _colors: Array = []
## Wege für den Hauptfaden (Anfahrten, Landabstand); _finder gehört allein dem Nebenfaden.
var lanes: Sealanes
var _finder: Sealanes
## Vom Händler belegte Stege: Ecke -> Ship.
var held := {}
var _order := {}
var _planned := ""
var _task := -1
var _result := {}
var _fresh := true
var _rest := 0.0
var _clock := 0.0
var _num := 0
var _tick := 0
var _wake: MultiMesh
var _wake_mat: ShaderMaterial
var _wake_at := 0


func setup(game, colors: Array) -> void:
	_game = game
	_colors = colors
	_finder = Sealanes.new()
	_finder.setup(game.board)
	lanes = Sealanes.new()
	lanes.setup(game.board)
	for pl in game.players:
		for l: Sealanes in [_finder, lanes]:
			l.blocks.append([AMonumentSite.spot(game.board, int(pl.home)), AMonumentSite.KEEP, -1])
	_wake = MultiMesh.new()
	_wake.transform_format = MultiMesh.TRANSFORM_3D
	_wake.mesh = _flake()
	_wake.instance_count = WAKE_MAX
	for i in WAKE_MAX:
		_wake.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3.ZERO, Vector3.BACK), Vector3.ZERO))
	_wake.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 3, 80))
	_wake_mat = ShaderMaterial.new()
	_wake_mat.shader = WAKE_SHADER
	_wake_mat.render_priority = -2  # unter dem Nebel
	_wake_mat.set_shader_parameter("life", WAKE_LIFE)
	var node := MultiMeshInstance3D.new()
	node.name = "wake"
	node.multimesh = _wake
	node.material_override = _wake_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Schaumflocke: längliches Sechseck, 0,07 lang.
static func _flake() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		for k in [0.0, i, i + 1]:
			var p := Vector2.from_angle(k * TAU / 6.0) if not (k is float) else Vector2.ZERO
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x * 0.022, 0, p.y * 0.05))
	return st.commit()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# ---------------------------------------------------------------- Aufträge

## Gleicht die Schiffe mit dem Spielstand ab: neue Seewege, freie Schiffe und wer ablegen oder heimkommen soll.
func sync() -> void:
	var g = _game
	var piers: Array = []
	for vi in g.harbor.size():
		if g.harbor[vi] and g.village[vi] >= 0:
			piers.append(vi)
	var routes: Array = []
	var free: Array = []
	for p in g.players.size():
		var pl: Dictionary = g.players[p]
		for island in pl.routes:
			var r: Dictionary = pl.routes[island]
			if int(r.home_v) < 0 or int(r.far_v) < 0:
				continue
			routes.append([p, int(island), int(r.home_v), int(r.far_v), mini(SHOW, int(r.ships))])
		var homes: Array = g.harbors_of(p)
		if not homes.is_empty():
			free.append([p, homes[0], int(pl.ships_free)])
	_order = {"piers": piers, "port": g.port_visible(), "routes": routes, "free": free}
	_plan()
	_dispatch()


func _plan() -> void:
	var key := str(_order)
	if key == _planned or _task >= 0:
		return
	_planned = key
	if _fresh or not threaded or not is_inside_tree():
		_result = _search(_order)
		_adopt()
	else:
		_task = WorkerThreadPool.add_task(func(): _result = _search(_order))


## Läuft im Nebenfaden: fasst nur _finder und die Bestellung an.
func _search(order: Dictionary) -> Dictionary:
	_finder.set_piers(order.piers, order.port)
	var loops: Array = order.routes.map(func(r): return _finder.loop(r[2], r[3]))
	var all := loops.filter(func(t): return t != null)
	var taken: Array = []  # [Ort, halber Rumpf] aller Liegeplätze
	var stops: Array = []
	for i in loops.size():
		# An beiden Enden in derselben Reihenfolge, sonst müssten sie sich unterwegs überholen.
		var ends := [[], []]
		for end in (2 if loops[i] != null else 0):
			for k in int(order.routes[i][4]):
				ends[end].append(_stop(loops[i], end, taken, all))
			ends[end].sort_custom(func(x, y): return fposmod(loops[i].docks[end] - x, loops[i].length) < fposmod(loops[i].docks[end] - y, loops[i].length))
		var mine: Array[Vector2] = []
		for k in ends[0].size():
			mine.append(Vector2(ends[0][k], ends[1][k]))
		stops.append(mine)
	var spots: Array = []
	for f in order.free:
		spots.append(_finder.spots(f[1], f[2], all))
	# Gezeichnete Linien (a_shipping.gd), je Spieler und Heimathafen zusammen.
	var groups := {}
	for r in order.routes:
		groups.get_or_add(Vector2i(r[0], r[2]), []).append(r[3])
	var drawn: Array = []
	for key: Vector2i in groups:
		var ways := _finder.lines(key.y, groups[key])
		for i in ways.size():
			if ways[i].size() > 1:
				drawn.append({"player": key.x, "pts": ways[i], "beside": _finder.beside(ways[i], ways.slice(0, i))})
	return {"order": order, "loops": loops, "stops": stops, "spots": spots, "drawn": drawn}


## Liegeplatz auf der Rundfahrt t am Ende end: der Steg oder, wenn dort schon eins liegt, dahinter – möglichst da, wo
## keine andere Rundfahrt vorbeiführt.
static func _stop(t: Track, end: int, taken: Array, all: Array) -> float:
	var best := t.docks[end]
	var best_cost := INF
	var back := 0.0
	while back < minf(4.0, t.length * 0.3):
		var d := fposmod(t.docks[end] - back, t.length)
		var p := t.at(d)
		var h := t.dir(d) * HALF
		if taken.all(func(o): return _apart(p, h, o[0], o[1]) > GAP):
			var cost := back * 0.5 + (1.0 if back > 0.0 else 0.0)
			for o: Track in all:
				if back == 0.0 and o.ports.has(t.ports[end]):
					continue  # am Steg selbst kommen alle vorbei, die dort anlegen
				# Auf dem eigenen Weg liegt es immer; die eigene Gegenspur und fremde Wege bleiben frei.
				for i in range(0, o.pts.size(), 3):
					if o.pts[i].distance_squared_to(p) < 0.8 and (o != t or absf(_gap(t, i * Track.STEP - d)) > 0.8) \
							and _apart(p, h, o.pts[i], o.dir(i * Track.STEP) * HALF) < GAP:
						cost += 0.6
			if cost < best_cost:
				best_cost = cost
				best = d
			if best_cost <= back * 0.5:
				break
		back += 0.1
	var at := t.at(best)
	taken.append([at, t.dir(best) * HALF])
	return best


## Kürzester Abstand d auf der Rundfahrt t, mit Vorzeichen.
static func _gap(t: Track, d: float) -> float:
	return fposmod(d + t.length * 0.5, t.length) - t.length * 0.5


## Verteilt die Schiffe auf die gefundenen Wege. Was es schon gibt, bleibt und rückt höchstens an seinen neuen Platz.
func _adopt() -> void:
	var order: Dictionary = _result.order
	lanes.set_piers(order.piers, order.port)
	drawn = _result.drawn
	var pool: Array[Ship] = ships.duplicate()
	var kept: Array[Ship] = []
	var jobs: Array = []
	for i in order.routes.size():
		var r: Array = order.routes[i]
		for k in _result.stops[i].size():
			var found := pool.filter(func(s): return s.player == r[0] and s.island == r[1] and s.nth == k)
			jobs.append([i, k, found[0] if not found.is_empty() else null])
			if not found.is_empty():
				pool.erase(found[0])
	for job: Array in jobs:
		var r: Array = order.routes[job[0]]
		var loop: Track = _result.loops[job[0]]
		var stops: Vector2 = _result.stops[job[0]][job[1]]
		var s: Ship = job[2]
		if s != null:
			kept.append(s)
			_relane(s, loop, stops)
			continue
		s = _hire(pool, r[0])
		kept.append(s)
		s.island = r[1]
		s.nth = job[1]
		s.spot = Vector2.INF
		s.loop = loop
		s.stops = stops
		s.out = _route_out(s)
		_settle(s, loop.at(s.stops[int(s.out)]), loop.dir(s.stops[int(s.out)]))
	for i in order.free.size():
		var f: Array = order.free[i]
		var open: Array = _result.spots[i].duplicate()
		for s in pool.filter(func(s): return s.player == f[0] and s.spot != Vector2.INF):
			if open.has(s.spot):  # wer seinen Platz behalten kann, bleibt liegen
				open.erase(s.spot)
				pool.erase(s)
				kept.append(s)
		for at: Vector2 in open:
			var s := _hire(pool, f[0])
			s.island = -1
			s.loop = null
			s.out = false
			s.spot = at
			var sea: Vector2 = at - _game.board.vertices[f[1]].pos
			_settle(s, at, Vector2(sea.y, -sea.x).normalized())
			kept.append(s)
	for s in pool:
		s.node.queue_free()
	ships = kept
	_fresh = false
	_dispatch()
	rig()
	_draw(0.0)


## Zeigt das zweite Segel an Schiffen, deren Seeweg eines hat.
func rig() -> void:
	for s in ships:
		var route: Dictionary = _game.players[s.player].routes.get(s.island, {})
		s.node.get_node("Segel").visible = int(route.get("sails", 0)) > 0


func _hire(pool: Array[Ship], p: int) -> Ship:
	for s in pool:
		if s.player == p:
			pool.erase(s)
			return s
	var s := Ship.new()
	s.node = Models.ship(_colors[p])
	s.player = p
	s.pos = Vector2.INF
	_num += 1
	s.num = _num
	s.beat = fposmod(_num * 2.399963, TAU)
	ships.append(s)
	s.node.scale = Vector3.ONE * SHIP_SCALE
	add_child(s.node)
	return s


## Ist das Schiff laut Spielstand gerade drüben?
func _route_out(s: Ship) -> bool:
	return bool(_game.players[s.player].routes.get(s.island, {}).get("out", false))


## Bringt ein Schiff an einen Platz: neue stehen gleich da, die anderen fahren hin.
func _settle(s: Ship, at: Vector2, dir: Vector2) -> void:
	if s.pos != Vector2.INF and not reduced and not _fresh:
		var ride := lanes.ride(s.pos, Vector2.ZERO, at, dir if s.loop != null else Vector2.ZERO)
		if ride != null:
			_start(s, ride, 0.0, ride.length, SHIFT_PLACE)
			return
	_put(s, at, dir)


func _put(s: Ship, at: Vector2, dir: Vector2) -> void:
	s.track = null
	s.v = 0.0
	s.a = 0.0
	s.spin = 0.0
	s.shift = Vector2.ZERO
	s.docked = true
	s.pos = at
	s.yaw = atan2(dir.x, dir.y)
	s.was = at
	s.was_yaw = s.yaw


## Derselbe Seeweg, neu gelegt (anderer Steg im Weg) oder mit anderem Liegeplatz.
func _relane(s: Ship, loop: Track, stops: Vector2) -> void:
	var old := s.loop
	s.loop = loop
	if loop == old and stops == s.stops:
		return
	s.stops = stops
	var goal: float = stops[int(s.out)]
	if s.track == null:
		if s.pos.distance_to(loop.at(goal)) < 0.02:
			_put(s, loop.at(goal), loop.dir(goal))
		else:
			_settle(s, loop.at(goal), loop.dir(goal))
	elif s.track == old:
		var at := loop.near(s.pos, s.heading())
		if at < 0.0:
			_put(s, loop.at(goal), loop.dir(goal))
			return
		var way := fposmod(goal - at, loop.length)
		if way > loop.length - 0.4:
			_put(s, loop.at(goal), loop.dir(goal))
			return
		var left := maxf(0.3, s.secs - s.t)
		s.shift = s.pos - loop.at(at)
		_start(s, loop, at, way, Vector3(0, left, left))


# ---------------------------------------------------------------- Fahrten

## Wer laut Spielstand drüben sein soll, legt ab; wer daheim sein soll, kommt heim.
func _dispatch() -> void:
	_sail(_groups(func(s): return _route_out(s) and not s.out), true)
	for p in _game.players.size():
		if p != hold:
			land(p)


## Schiffe des Spielers p laufen ein. Liefert die Sekunden, bis das letzte angelegt hat (0 = keins unterwegs).
func land(p: int) -> float:
	if hold == p:
		hold = -1
	var last := 0.0
	var home := _groups(func(s): return s.player == p and s.out and not _route_out(s))
	_sail(home, false)
	for group in home:
		for s: Ship in group:
			last = maxf(last, s.secs - s.t if s.moving() else 0.0)
	return last / Tempo.rate()


## Die passenden Schiffe nach Seewegen; wer daheim vorn am Steg liegt, zuerst.
func _groups(want: Callable) -> Array:
	var by := {}
	for s in ships:
		if s.loop != null and want.call(s):
			by.get_or_add(Vector2i(s.player, s.island), []).append(s)
	var out: Array = by.values()
	for group: Array in out:
		group.sort_custom(func(a, b): return a.nth < b.nth)
	out.sort_custom(func(a, b): return _behind(a[0]) < _behind(b[0]))
	return out


## So weit liegt der Heimatplatz hinter dem Steg.
static func _behind(s: Ship) -> float:
	return fposmod(s.loop.docks[0] - s.stops.x, s.loop.length)


## Alle Schiffe des Spielers sofort ans Ziel (der Spieler drückt die Ankunft weg).
func finish(p: int) -> void:
	for s in ships:
		if s.player == p and s.moving() and s.loop != null and not s.out:
			s.t = maxf(s.t, s.secs - 0.12)


## Schickt Geleitzüge (die Schiffe je eines Seewegs) zum anderen Ende, jeden dann, wenn der Weg am freiesten ist.
func _sail(groups: Array, out: bool) -> void:
	var convoys: Array = []
	for group in groups:
		var convoy := _set_off(group, out)
		if not convoy.is_empty():
			convoys.append(convoy)
	# Wer zuerst an der Reihe war, kannte die Abfahrt der anderen noch nicht: noch einmal, bis alles passt.
	var open := convoys
	for round_no in 3:
		open = open.filter(func(c): return _time(c, out, 0.0 if out else STAGGER * convoys.find(c)) > 0)
		if open.is_empty() or convoys.size() < 2:
			break


## Die Schiffe eines Seewegs fahren hintereinander los; liefert die, die wirklich fahren.
func _set_off(group: Array, out: bool) -> Array[Ship]:
	var convoy: Array[Ship] = []
	for s: Ship in group:
		s.out = out
		var goal: float = s.stops[int(out)]
		var from := s.s0 + s.way * s.part(s.t) if s.track == s.loop else s.loop.near(s.pos, s.heading())
		if from < 0.0:
			from = s.stops[int(not out)]
		var way := fposmod(goal - from, s.loop.length)
		if reduced or way < 0.02 or way > s.loop.length - 0.02:
			_put(s, s.loop.at(goal), s.loop.dir(goal))
			continue
		s.shift = s.pos - s.loop.at(from)
		_start(s, s.loop, from, way, OUTWARD if out else HOMEWARD)
		if not convoy.is_empty():  # im Takt des ersten, so bleibt der Abstand
			s.secs = convoy[0].secs
			s.times = convoy[0].times
		_dodge(s)
		convoy.append(s)
	return convoy


## Sucht die Abfahrt ab wait mit den wenigsten Begegnungen; liefert, wie viele bleiben.
func _time(convoy: Array[Ship], out: bool, wait: float) -> int:
	var best := wait
	var least := 9999
	var tries := wait
	# Liegende Schiffe umfährt _dodge; warten hilft nur bei fahrenden.
	var others: Array[Ship] = ships.filter(func(o): return o.moving() and not convoy.has(o))
	if others.is_empty():
		for s in convoy:
			s.t = -wait
		return 0
	var gap := 0.06 if convoy[0].secs < 2.0 else 0.2
	var poses := convoy.map(func(s): return range(ceili(s.secs / gap)).map(func(i): return s.pose(i * gap)))
	while tries <= wait + (WAIT_OUT if out else WAIT_HOME) and least > 0:
		var hits := 0
		for s in convoy:
			s.t = -tries
		for i in convoy.size():
			hits += _conflicts(convoy[i], poses[i], gap, others)
		if hits < least:
			least = hits
			best = tries
		tries += 0.4 if out else 0.06
	for s in convoy:
		s.t = -best
	return least


## Legt sanfte Bögen um alle Liegeplätze neben dem Weg, ob gerade jemand dort liegt oder nicht.
func _dodge(s: Ship) -> void:
	s.bends = []
	var berths: Array = []
	for o: Ship in ships:
		if o.loop == null:
			berths.append([o.pos, o.heading() * HALF])
		elif o.player != s.player or o.island != s.island:
			for d: float in [o.stops.x, o.stops.y]:
				berths.append([o.loop.at(d), o.loop.dir(d) * HALF])
	var line := PackedVector2Array()
	for i in int(s.way / 0.1):
		line.append(s.track.at(s.s0 + i * 0.1))
	for b: Array in berths:
		var his: Vector2 = b[1]
		var there: Vector2 = b[0]
		var near := -1.0
		var gap := GAP
		for i in range(4, int(s.way / 0.1) - 4):
			var d := i * 0.1
			var at := line[i]
			if at.distance_squared_to(there) < 0.8:
				var now := _apart(at, s.track.dir(s.s0 + d) * HALF, there, his)
				if now < gap:
					gap = now
					near = d
		if near < 0.0:
			continue
		for off: float in [0.12, -0.12, 0.2, -0.2, 0.28, -0.28, 0.36, -0.36, 0.45, -0.45, 0.55, -0.55]:
			s.bends.append(Vector3(near, off, minf(BEND, minf(near, s.way - near))))
			var ok := true
			for k in range(-9, 10):
				var pose := s.at_way(clampf(near + k * 0.1, 0.0, s.way))
				if _apart(pose[0], pose[1] * HALF, there, his) < GAP - 0.03 or not lanes.clear_of(pose[0]):
					ok = false
					break
			if ok:
				break
			s.bends.pop_back()


func _start(s: Ship, track: Track, from: float, way: float, pace: Vector3) -> void:
	s.track = track
	s.s0 = from
	s.way = way
	s.bends = []
	s.secs = clampf(way * pace.x, pace.y, pace.z)
	s.t = 0.0
	# Zeitbedarf je Wegstück: weich anfahren und auslaufen, in Kurven langsamer.
	var n := maxi(2, ceili(way / 0.1))
	s.times.resize(n + 1)
	s.times[0] = 0.0
	for i in n:
		var d := (i + 0.5) / n * way
		var fast := minf(sqrt(track.limit(from + d) / track.cruise), minf(sqrt(d / 0.9) + 0.06, sqrt((way - d) / 1.3) + 0.04))
		s.times[i + 1] = s.times[i] + 1.0 / minf(1.0, fast)
	for i in n + 1:
		s.times[i] /= s.times[n]


## Wie oft kämen sich das Schiff und andere fahrende zu nahe? poses = seine Lage alle gap Sekunden ab dem Ablegen.
func _conflicts(s: Ship, poses: Array, gap: float, others: Array[Ship]) -> int:
	var hits := 0
	for o in others:
		for i in poses.size():
			var his := o.pose(o.t + i * gap - s.t)
			if poses[i][0].distance_squared_to(his[0]) < 0.8 and _apart(poses[i][0], poses[i][1] * HALF, his[0], his[1] * HALF) < TOUCH:
				hits += 1
	return hits


func advance(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_adopt()
		_plan()
	_rest = minf(_rest + delta, CATCH_UP)
	while _rest >= DT:
		_rest -= DT
		_step()
	_draw(delta)


func _step() -> void:
	_clock += DT
	_tick += 1
	for s in guests:
		s.was = s.pos
		s.was_yaw = s.yaw
		if s.track != null:
			if _tick % 3 == 0:
				_look_out(s)
			_drive(s)
		_froth(s)
	for s in ships:
		s.was = s.pos
		s.was_yaw = s.yaw
		if s.track != null:
			_voyage(s)
			_froth(s)


## Ein Rechenschritt der laufenden Fahrt.
func _voyage(s: Ship) -> void:
	var step := DT * Tempo.rate()
	var waits := s.t < 0.0
	s.t += step
	if s.t < 0.0:
		return
	if (waits or s.docked) and s.t < s.secs:
		s.docked = false
		_call("off", s)
	s.shift *= exp(-step * 3.0)
	var pose := s.pose(s.t)
	var at := pose[0] + s.shift
	var v := s.pos.distance_to(at) / DT
	s.a = lerpf(s.a, (v - s.v) / DT, 0.3)
	s.v = v
	s.pos = at
	# Der Bug folgt der Spur; nach einem Wegwechsel dreht er weich ein.
	var miss := angle_difference(s.yaw, atan2(pose[1].x, pose[1].y))
	var turn := miss * (1.0 - exp(-step * (4.0 + 10.0 * v)))
	s.spin = turn / DT
	s.yaw = wrapf(s.yaw + turn, -PI, PI)
	if s.t >= s.secs and absf(miss) < 0.03 and s.shift.length() < 0.01:
		s.track = null
		s.v = 0.0
		s.a = 0.0
		s.spin = 0.0
		s.docked = true
		_call("land", s)


# ---------------------------------------------------------------- Händler

## Ein Rechenschritt eines Gasts auf seiner einfachen Fahrt.
func _drive(s: Ship) -> void:
	var t := s.track
	var dock := t.to_dock(s.s)
	if s.docked:
		s.track = null
		s.v = 0.0
		s.pos = t.at(t.length)
		return
	if dock < 0.004:
		s.docked = true
		_call("land", s)
		return
	if s.port >= 0 and t.ports.is_empty() and s.gone > ZONE_OUT * s.scale / SHIP_SCALE:
		free_port(s)
	var brake := BRAKE * 0.6 * s.haste * s.haste
	var want := minf(t.limit(s.s + s.v * 0.15) * s.pace, minf(sqrt(2.0 * brake * dock), dock * 1.2 * s.haste + 0.008))
	want = minf(want, sqrt(2.0 * brake * maxf(s.clear - 0.06, 0.0)))
	# Zeigt der Bug noch woandershin, erst langsam herumdrehen.
	var dir := t.dir(s.s + s.v * 0.35)
	want = minf(want, lerpf(CREEP, t.cruise, 1.0 - smoothstep(0.2, 0.75, absf(s.heading().angle_to(dir)))))
	s.a = move_toward(s.a, clampf((want - s.v) * 4.0 * s.haste, -BRAKE * 1.5 * s.haste * s.haste, ACCEL * s.haste * s.haste), JERK * pow(s.haste, 3.0) * DT)
	s.v = maxf(0.0, s.v + s.a * DT)
	if s.v == 0.0:
		s.a = maxf(s.a, 0.0)
	var old := s.s
	s.s += minf(s.v * DT, dock)
	s.gone += s.v * DT
	var at := t.at(s.s)
	if at != s.pos and _bumps(s, at):
		# Notbremse: nie in einen anderen Rumpf.
		s.v = maxf(0.0, s.v - 0.6 * DT)
		s.a = 0.0
		s.hit = 0.5
		s.s = old
	else:
		s.pos = at
	_steer(s, dir)


func _call(kind: String, s: Ship) -> void:
	if not s.hidden:
		moored.emit(kind, s)


## Für die Töne: [Schiff, Ort, Tempo 0..1] aller sichtbaren Schiffe in Fahrt.
func voices() -> Array:
	var out := []
	for s: Ship in ships + guests:
		if not s.hidden and s.v > 0.05 and s.pos != Vector2.INF:
			out.append([s, Vector3(s.pos.x, WATER_Y, s.pos.y), minf(1.0, s.v / Sealanes.CRUISE)])
	return out


## Welches andere Schiff belegt den Steg port oder einen dicht daneben?
func _holder(port: int, s: Ship) -> Ship:
	for k: int in held:
		if held[k] != s and (k == port or lanes.berth(k).distance_to(lanes.berth(port)) < CLOSE):
			return held[k]
	for o in ships:
		if o != s and o.pos.distance_to(lanes.berth(port)) < ZONE_OUT:
			return o
	return null


func free_port(s: Ship) -> void:
	if s.port >= 0 and held.get(s.port) == s:
		held.erase(s.port)
	s.port = -1


static func _side(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


## Dreht den Bug träge nach dir.
func _steer(s: Ship, dir: Vector2) -> void:
	var miss := angle_difference(s.yaw, atan2(dir.x, dir.y))
	# So schnell, dass die Drehung vor dem Ziel noch sanft ausklingt.
	var want := signf(miss) * minf(minf(absf(miss) * 6.0, sqrt(1.6 * SPIN_UP * s.haste * absf(miss))), SPIN * s.haste)
	s.spin = move_toward(s.spin, want, SPIN_UP * s.haste * DT)
	var yaw := s.yaw
	s.yaw = wrapf(s.yaw + s.spin * DT, -PI, PI)
	if s.hit > 0.0 and s.v < 0.05:
		# Auf der Stelle nicht in einen anderen Rumpf drehen.
		for o in near_of(s):
			var his := o.heading() * o.half()
			var now := _apart(s.pos, s.heading() * s.half(), o.pos, his)
			if now < 0.2 and now < _apart(s.pos, Vector2(sin(yaw), cos(yaw)) * s.half(), o.pos, his):
				s.yaw = yaw
				s.spin = 0.0
				return


## Blick voraus eines Gasts: Platz bis zum nächsten Schiff auf seinem Weg.
func _look_out(s: Ship) -> void:
	s.clear = _room(s, near_of(s))
	s.hit = maxf(0.0, s.hit - 0.1)


## Würde das Schiff an der Stelle at einem anderen zu nahe kommen als jetzt?
func _bumps(s: Ship, at: Vector2) -> bool:
	var mine := s.heading() * s.half()
	for o: Ship in ships + guests:
		if o != s and o.pos != Vector2.INF and o.pos.distance_squared_to(at) < 0.8:
			var his := o.heading() * o.half()
			var gap := TOUCH + 0.1 * (s.scale + o.scale - 2.0 * SHIP_SCALE) / SHIP_SCALE
			var d := _apart(at, mine, o.pos, his)
			if d < gap and d < _apart(s.pos, mine, o.pos, his) - 0.0001:
				return true
	return false


func near_of(s: Ship) -> Array[Ship]:
	var out: Array[Ship] = []
	for o: Ship in ships + guests:
		if o != s and o.pos != Vector2.INF and o.pos.distance_squared_to(s.pos) < 6.0:
			out.append(o)
	return out


## Freie Strecke voraus (INF = nichts im Weg): Rumpf gegen Rumpf, jetzt und wo das andere dann ist.
func _room(s: Ship, near: Array[Ship]) -> float:
	var t := s.track
	var stop := minf(LOOK, t.length - s.s)
	var end := stop
	var mine := s.heading() * s.half()
	# Eigene Stellen voraus, einmal für alle Nachbarn.
	var ats := PackedVector2Array()
	var dirs := PackedVector2Array()
	for o in near:
		var his := o.heading() * o.half()
		var along := s.heading().dot(o.heading())
		if along > 0.4 and s.heading().dot(o.pos - s.pos) <= 0.0:
			continue  # fährt hinterher und passt selbst auf
		var lies := o.v < 0.03 or (o.track != null and o.num >= 0 and o.secs - o.t < 0.3)  # steht oder bremst gerade
		var leads := along > 0.4 and s.heading().dot(o.pos - s.pos) > 0.0
		var now := _apart(s.pos, mine, o.pos, his)
		var gap := GAP + 0.1 * (s.scale + o.scale - 2.0 * SHIP_SCALE) / SHIP_SCALE
		if leads and not lies and now < gap:
			return 0.0  # zu dicht hinter einem fahrenden Schiff: abreißen lassen
		var i := -1
		while true:
			i += 1
			var d := 0.1 + 0.12 * i
			if d >= end:
				break
			if i == ats.size():
				dirs.append(t.dir(s.s + d))
				ats.append(t.at(s.s + d))
			var dir := dirs[i]
			var at := ats[i]
			var to := INF
			if (lies or leads or d < 0.4) and at.distance_squared_to(o.pos) < 1.5:
				to = _apart(at, dir * s.half(), o.pos, his)
			# Was schon zu nah ist, zählt nur, wenn es noch näher käme.
			if to < gap and to < now - 0.01:
				end = d - 0.1
				break
	return end if end < stop - 0.001 else INF


## Abstand zweier Rümpfe (Mitte und halbe Länge als Strecke).
static func _apart(a: Vector2, ha: Vector2, b: Vector2, hb: Vector2) -> float:
	if a.distance_squared_to(b) > 1.5:
		return a.distance_to(b) - 0.5  # weit weg: grob genügt
	var c := Geometry2D.get_closest_points_between_segments(a - ha, a + ha, b - hb, b + hb)
	return c[0].distance_to(c[1])


# ---------------------------------------------------------------- Bild

func _draw(delta: float) -> void:
	var f := _rest / DT
	for s: Ship in ships + guests:
		_place(s, f, delta)
	if _wake_mat != null:
		_wake_mat.set_shader_parameter("clock", _clock + _rest)
		_wake_mat.set_shader_parameter("sea_clock", view.sea_clock() if view != null else 0.0)


## Stellt ein Schiff auf: Lage zwischen zwei Rechenschritten, auf den Wellen, im Nebel untergetaucht.
func _place(s: Ship, f: float, delta: float) -> void:
	if s.pos == Vector2.INF:
		s.node.visible = false
		return
	var at := s.was.lerp(s.pos, f)
	var yaw := lerp_angle(s.was_yaw, s.yaw, f)
	var mist := smoothstep(0.25, 0.8, fog.density(at)) if fog != null else 0.0
	s.hidden = mist >= 1.0 or (s.island >= 0 and veiled == Vector2i(s.player, s.island))
	s.node.visible = not s.hidden
	if s.hidden:
		return
	var wave := view.sea_wave(at) if view != null else Vector3.ZERO
	var calm := 0.25 if reduced else 1.0
	var fwd := Vector2(sin(yaw), cos(yaw))
	var t := _clock + _rest
	# Das Wasser kippt das Deck, dazu eigenes Schaukeln; in der Kurve legt es sich nach außen, beim Anfahren hebt sich der Bug.
	var want_pitch := -(wave.y * fwd.x + wave.z * fwd.y) * 1.3 + sin(t * 1.25 + s.beat) * 0.03 - clampf(s.a, -0.2, 0.2) * 0.25
	var want_roll := (wave.y * fwd.y - wave.z * fwd.x) * 1.3 + sin(t * 0.95 + s.beat * 2.0) * 0.045 + clampf(s.spin * s.v * 0.55, -0.2, 0.2)
	var k := 1.0 if delta <= 0.0 else 1.0 - exp(-delta * 5.0)
	s.pitch = lerpf(s.pitch, want_pitch * calm, k)
	s.roll = lerpf(s.roll, want_roll * calm, k)
	s.node.basis = Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(s.pitch, 0, s.roll)) * Basis.from_scale(Vector3.ONE * s.scale * maxf(s.size, 0.01))
	var heave := wave.x + sin(t * 1.4 + s.beat) * 0.006 * calm
	at -= fwd * s.nose * s.scale
	s.node.position = Vector3(at.x, WATER_Y - 0.004 * s.scale - 0.36 * s.scale * mist + heave, at.y)


## Kielwasser: je gefahrenem Stück zwei Flocken am Heck und zwei am Bug, stärker mit dem Tempo.
func _froth(s: Ship) -> void:
	if s.hidden or s.v < 0.05 or s.pos == Vector2.INF:
		return
	s.foam += s.v * DT
	if s.foam < WAKE_STEP:
		return
	s.foam = fposmod(s.foam, WAKE_STEP)
	var power := smoothstep(0.06, 0.55, s.v)
	var fwd := s.heading()
	var big := s.scale / SHIP_SCALE
	for side in [-1.0, 1.0]:
		var p: Vector2 = s.pos + fwd * HALF * 0.75 * big + _side(fwd) * side * 0.12 * big
		var turn: float = s.yaw + side * -0.35 + 0.3 * sin(_wake_at * 2.4)
		var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * (0.75 + 0.35 * absf(sin(_wake_at * 1.7))) * big)
		b.y = Vector3(_clock, power, side)
		# Die Seite bezieht sich auf die Querachse der Flocke.
		_wake.set_instance_transform(_wake_at, Transform3D(b, Vector3(p.x, 0, p.y)))
		_wake_at = (_wake_at + 1) % WAKE_MAX
	var c := s.pos - fwd * HALF * big
	var m := Basis(Vector3.UP, s.yaw + sin(_wake_at * 3.1)).scaled(Vector3.ONE * 0.8 * big)
	m.y = Vector3(_clock, power * 0.7, 0.15 * sin(_wake_at * 5.3))
	_wake.set_instance_transform(_wake_at, Transform3D(m, Vector3(c.x, 0, c.y)))
	_wake_at = (_wake_at + 1) % WAKE_MAX
