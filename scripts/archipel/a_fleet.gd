extends Node3D
## Alle Schiffe des Archipel-Modus: fahren weich auf ihren Seewegen (a_track.gd), legen an, weichen sich aus und
## liegen auf den Wellen. Reine Ansicht. Gerechnet wird in festen Schritten und dazwischen überblendet, damit die
## Fahrt bei jeder Bildrate gleich aussieht. Die Wegsuche läuft nebenher in einem eigenen Faden.
##
## Verkehr: Jeder Seeweg hat Halteplätze – die Stege und Stellen im freien Wasser, die kein anderer Weg kreuzt. Ein
## Schiff bekommt immer nur die Strecke bis zum nächsten freien Halteplatz zugeteilt. Kreuzen sich zwei zugeteilte
## Strecken, hat die früher zugeteilte Vorfahrt. So steht niemand einem anderen im Weg und nichts verkeilt sich.

const BoardView = preload("res://scripts/view/board_view.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
const Track = preload("res://scripts/archipel/a_track.gd")
const AMonumentSite = preload("res://scripts/archipel/a_monument_site.gd")
const AFog = preload("res://scripts/archipel/a_fog.gd")
const WAKE_SHADER := preload("res://assets/shaders/wake.gdshader")

const SHIP_SCALE := 1.7
const WATER_Y := BoardView.SEA_H - 0.01
## Rechenschritt; mehr als CATCH_UP Sekunden werden nach einem Hänger nicht nachgeholt.
const DT := 1.0 / 30.0
const CATCH_UP := 0.2
## Anfahren, Bremsen (Feld-Einheiten/s²), Ruck (wie schnell sich die Beschleunigung ändert).
const ACCEL := 0.2
const BRAKE := Sealanes.BRAKE
const JERK := 0.7
## Drehung: höchstens SPIN rad/s, sie baut sich mit SPIN_UP auf und ab.
const SPIN := 0.9
const SPIN_UP := 2.2
## Liegezeit zum Be- und Entladen in Sekunden.
const STAY := Vector2(1.8, 3.2)
## Rumpf: halbe Länge der Mittellinie (0,19 breit); GAP = Abstand der Mittellinien, den ein Schiff zu anderen hält.
const HALF := 0.2
const GAP := 0.26
## So weit schaut der Händler voraus.
const LOOK := 1.8
## Takt der Seewege für die Vorfahrt; so viel Abstand haben Halteplätze eines Wegs mindestens.
const GRID := 0.1
const SLOT := 0.7
## Ab so viel Weg ohne Halteplatz wird eine Bucht gesucht.
const BAY_GAP := 2.0
## Höchstens so viele Schiffe je Seeweg sind zu sehen; mit mehr stauen sie sich vor den Stegen.
const SHOW := 1
## Steht eins trotzdem so lange auf der Strecke bzw. an einem Halteplatz, taucht es weg und an freier Stelle wieder auf.
const LOST := 12.0
const LOST_SLOT := 40.0
## So lange ruht eins höchstens am Steg, weil am Ziel Andrang ist.
const REST := 25.0
## So lange braucht ein Schiff am Steg vom Einlaufen bis zum Ablegen.
const SERVICE := 9.0
## Mit so viel Abstand zu anderen legt eins zum selben Ziel ab.
const SPACING := 20.0
## Wartet eins so viel länger als ein anderes, hat es Vorrang.
const PATIENCE := 1.0
## Nach so langer Wartezeit wird geprüft, ob Schiffe im Kreis aufeinander warten.
const RING := 4.0
## Tempo, solange der Bug noch nicht in Fahrtrichtung zeigt (langsames Drehen am Steg).
const CREEP := 0.05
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
	var track: Track
	## Rundfahrt, auf die es nach der einfachen Fahrt am Hafen einschwenkt.
	var next: Track
	var spot := Vector2.INF
	var s := 0.0
	var v := 0.0
	var a := 0.0
	## Seitlicher Versatz zur Spur (rechts = plus) und sein Tempo.
	var off := 0.0
	var off_v := 0.0
	var yaw := 0.0
	var spin := 0.0
	var pos := Vector2.ZERO
	var was := Vector2.ZERO
	var was_yaw := 0.0
	var stay := 0.0
	var docked := false
	## So viele Sekunden steht es schon außerhalb des Stegs.
	var stuck := 0.0
	## So lange nach einer Notbremse.
	var hit := 0.0
	## Zugeteilte Strecken voraus: [Weg bis zu ihrem Ende, Rang]; kleiner Rang = Vorfahrt. Die letzte endet am Halteplatz.
	var legs: Array = []
	## Davon schon freigegeben: So weit darf es ohne Halt fahren.
	var go := 0.0
	## Wartet so lange auf die nächste Strecke.
	var wait := 0.0
	## Bleibt nach dem Wegtauchen fort, damit die anderen Platz haben.
	var gives_way := false
	## Wem es gerade Vorfahrt lässt.
	var yields: Ship
	## Wer ihm die nächste Strecke gerade versperrt.
	var foe: Ship
	## Segelt gemächlicher, weil am Ziel gerade ein anderes ankommt.
	var ease := false
	## Taucht gerade weg (größer null) oder wieder auf.
	var sink := 0.0
	## Steg, den es belegt (-1 = keiner), und der Weg seit dem Ablegen.
	var port := -1
	var gone := INF
	## Händler: schneller als die Frachtschiffe.
	var haste := 1.0
	var size := 1.0
	## Abstand von der Modellmitte zur Rumpfmitte (Bug länger als Heck); pos ist die Rumpfmitte.
	var nose := 0.0725
	## Platz voraus bis zu einem anderen Schiff.
	var clear := INF
	var pace := 1.0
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

	## Weg bis zum zugeteilten Halteplatz.
	func left() -> float:
		return legs[-1][0] if not legs.is_empty() else 0.0

	## Rang der Strecke, auf der es nach dem Weg d ist.
	func rank(d: float) -> int:
		for l in legs:
			if d <= l[0] + 0.001:
				return l[1]
		return legs[-1][1] if not legs.is_empty() else 0


var ships: Array[Ship] = []
var reduced := false
var view: BoardView
var fog: AFog
## Spieler und Insel des Seewegs, dessen Schiffe gerade verborgen sind (die Seekarte zeigt die Abfahrt selbst).
var veiled := Vector2i(-1, -1)
## false: Wegsuche sofort statt im Nebenfaden (Tests).
var threaded := true
## Andere große Schiffe im Wasser (Händler): Ship-Objekte, denen ausgewichen wird.
var guests: Array[Ship] = []

var _game
var _colors: Array = []
## Wege für den Hauptfaden (Anfahrten, Landabstand); _finder gehört allein dem Nebenfaden.
var lanes: Sealanes
var _finder: Sealanes
var _bent := {}  # nur Nebenfaden: Seeweg -> derselbe mit Buchten
## Wer gerade am Steg ist oder ihn anfährt: Ecke -> Ship.
var held := {}
## Wo sich Seewege zu nahe kommen: Weg -> {anderer Weg -> {Stelle -> [Stellen des anderen]}}, Stellen im Takt GRID.
var _meet := {}
var _cells := {}
var _slots := {}  # Weg -> Halteplätze (Weglängen, aufsteigend)
var _ranks := 0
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

## Gleicht die Schiffe mit dem Spielstand ab. Wege, die sich ändern, sucht der Nebenfaden; bis dahin fährt alles weiter.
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
			routes.append([p, int(island), int(r.home_v), int(r.far_v), int(r.ships)])
		var homes: Array = g.harbors_of(p)
		if not homes.is_empty():
			free.append([p, homes[0], int(pl.ships_free)])
	_order = {"piers": piers, "port": g.port_visible(), "routes": routes, "free": free}
	_plan()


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
	var tracks: Array = []
	for r in order.routes:
		var t := _finder.loop(r[2], r[3])
		if _bent.has(t) and _finder.blocked(_bent[t]):
			_bent.erase(t)
		tracks.append(_bent.get(t, t))
	var all := tracks.filter(func(t): return t != null)
	var web := {"meet": {}, "cells": {}}
	for t in all:
		_weave(web, t)
	for i in tracks.size():
		if tracks[i] != null:
			tracks[i] = _with_bays(web, tracks[i])
	all = tracks.filter(func(t): return t != null)
	var slots := {}
	for t in all:
		slots[t] = _find_slots(web.meet, t)
	var spots: Array = []
	for f in order.free:
		spots.append(_finder.spots(f[1], f[2], all))
	return {"order": order, "tracks": tracks, "spots": spots, "web": web, "slots": slots}


## Trägt ein, wo der Weg t anderen (und sich selbst) so nahe kommt, dass sich zwei Rümpfe berühren könnten.
static func _weave(web: Dictionary, t: Track) -> void:
	if web.meet.has(t):
		return
	web.meet[t] = {}
	var n := _marks(t)
	for i in n:
		var c := Vector2i((t.pts[i * 2] / 0.7).floor())
		web.cells.get_or_add(c, []).append([t, i])
	for i in n:
		var p := t.pts[i * 2]
		var h := t.dir(i * GRID) * HALF
		var c := Vector2i((p / 0.7).floor())
		for y in range(-1, 2):
			for x in range(-1, 2):
				for e: Array in web.cells.get(c + Vector2i(x, y), []):
					var o: Track = e[0]
					var q := o.pts[e[1] * 2]
					if p.distance_squared_to(q) < 0.45 and _apart(p, h, q, o.dir(e[1] * GRID) * HALF) < GAP:
						web.meet[t].get_or_add(o, {}).get_or_add(i, []).append(e[1])
						if o != t:
							web.meet[o].get_or_add(t, {}).get_or_add(e[1], []).append(i)


static func _unweave(web: Dictionary, t: Track) -> void:
	for o in web.meet:
		web.meet[o].erase(t)
	web.meet.erase(t)
	for c in web.cells:
		web.cells[c] = web.cells[c].filter(func(e): return e[0] != t)


## Legt Buchten an, wo der Weg lange keinen Halteplatz hat: ein sanfter Bogen ins freie Wasser neben den anderen Wegen.
func _with_bays(web: Dictionary, t: Track) -> Track:
	var tried := []  # Anfang der Lücken ohne Platz für eine Bucht
	for round_no in 8:
		var slots := _find_slots(web.meet, t)
		var found := false
		for i in slots.size():
			var long := fposmod(slots[(i + 1) % slots.size()] - slots[i], t.length)
			if long < BAY_GAP or tried.any(func(p): return p.distance_to(t.at(slots[i])) < 0.3):
				continue
			var bent := _bay(web, t, slots[i], long)
			if bent == null:
				tried.append(t.at(slots[i]))
				continue
			_unweave(web, t)
			_weave(web, bent)
			for k in _bent.keys():
				if _bent[k] == t:
					_bent[k] = bent
			_bent.get_or_add(t, bent)
			t = bent
			found = true
			break
		if not found:
			break
	return t


## Bucht irgendwo zwischen den Weglängen from und from + long, möglichst in der Mitte; null, wenn es keinen Platz gibt.
func _bay(web: Dictionary, t: Track, from: float, long: float) -> Track:
	var half := minf(1.5, long * 0.5 - 0.1)
	var d := 0.0
	while d <= long * 0.5 - half + 0.05:
		for s: float in [from + long * 0.5 + d, from + long * 0.5 - d]:
			for off: float in [0.25, -0.25, 0.4, -0.4, 0.55, -0.55, 0.7, -0.7]:
				if absf(off) > half * 0.45 or not _calm(web, t, s, off):
					continue
				var pts := t.pts.duplicate()
				var ok := true
				for i in range(ceili((s - half) / Track.STEP), floori((s + half) / Track.STEP) + 1):
					var at := i * Track.STEP
					var p := t.at(at) + _side(t.dir(at)) * off * (0.5 + 0.5 * cos(PI * (at - s) / half))
					if not _finder.clear_of(p):
						ok = false
						break
					pts[posmod(i, pts.size())] = p
				if ok:
					return _finder.remake(t, pts)
		d += 0.3
	return null


## Stört ein Schiff an der Stelle s mit dem Versatz off keinen Weg?
func _calm(web: Dictionary, t: Track, s: float, off: float) -> bool:
	var h := t.dir(s) * HALF
	var p := t.at(s) + _side(t.dir(s)) * off
	if not _finder.clear_of(p):
		return false
	var c := Vector2i((p / 0.7).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			for e: Array in web.cells.get(c + Vector2i(x, y), []):
				var o: Track = e[0]
				if o == t and _ring(t, e[1] * GRID - s) < 1.6:
					continue
				if _apart(p, h, o.pts[e[1] * 2], o.dir(e[1] * GRID) * HALF) < GAP + 0.05:
					return false
	return true


static func _marks(t: Track) -> int:
	return t.pts.size() / 2


## Halteplätze eines Wegs: seine Stege und dazwischen Stellen, an denen ein wartendes Schiff niemandem im Weg liegt.
static func _find_slots(meet: Dictionary, t: Track) -> Array[float]:
	var out: Array[float] = []
	out.append_array(t.docks)
	if t.closed:
		var n := _marks(t)
		for i in n:
			var at := i * GRID
			if out.any(func(d): return _ring(t, at - d) < SLOT):
				continue
			var ok := true
			var port := t.next_port(at)
			for o in meet[t]:
				# Auf gemeinsamer Spur zum selben Steg stellt sich der Nächste einfach dahinter an.
				if meet[t][o].get(i, []).any(func(k): return _ring(t, (k - i) * GRID) > SLOT if o == t \
						else o.dir(k * GRID).dot(t.dir(at)) < 0.8 or o.next_port(k * GRID) != port):
					ok = false
					break
			if ok:
				out.append(at)
	out.sort()
	return out


## Kürzester Abstand zweier Stellen einer Rundfahrt.
static func _ring(t: Track, d: float) -> float:
	return absf(fposmod(d + t.length * 0.5, t.length) - t.length * 0.5)


## Verteilt die Schiffe auf die gefundenen Wege: Was schon fährt, bleibt in Fahrt.
func _adopt() -> void:
	var order: Dictionary = _result.order
	lanes.set_piers(order.piers, order.port)
	_meet = _result.web.meet
	_cells = _result.web.cells
	_slots = _result.slots
	var pool: Array[Ship] = []
	var kept: Array[Ship] = []
	for s in ships:
		var mine: Array = order.routes.filter(func(r): return r[0] == s.player and r[1] == s.island)
		var same := kept.filter(func(k): return k.player == s.player and k.island == s.island).size()
		if s.island >= 0 and not mine.is_empty() and same < mini(SHOW, mine[0][4]):
			kept.append(s)
		else:
			pool.append(s)
	for i in order.routes.size():
		var r: Array = order.routes[i]
		var track: Track = _result.tracks[i]
		var crew := kept.filter(func(k): return k.player == r[0] and k.island == r[1])
		for k in crew.size():
			_join(crew[k], track)
		for k in range(crew.size(), mini(SHOW, r[4])):
			var s := _hire(pool, r[0])
			s.island = r[1]
			s.spot = Vector2.INF
			if _fresh or s.pos == Vector2.INF:
				_launch(s, track, (k + 0.35 + 0.13 * r[0]) / SHOW if _fresh else 0.0)
			else:
				_join(s, track)
			kept.append(s)
	for i in order.free.size():
		var f: Array = order.free[i]
		var open: Array = _result.spots[i].duplicate()
		var idle := pool.filter(func(s): return s.player == f[0] and s.spot != Vector2.INF)
		for s in idle:  # wer seinen Platz behalten kann, bleibt liegen
			if open.has(s.spot):
				open.erase(s.spot)
				pool.erase(s)
				kept.append(s)
		for at: Vector2 in open:
			var s := _hire(pool, f[0])
			s.island = -1
			s.spot = at
			s.next = null
			free_port(s)
			var ride: Track = null if s.pos == Vector2.INF else lanes.ride(s.pos, s.heading() if s.v > 0.05 else Vector2.ZERO, at)
			if ride == null:
				s.track = null
				s.v = 0.0
				s.off = 0.0
				s.pos = at
				var sea: Vector2 = at - _game.board.vertices[f[1]].pos
				s.yaw = atan2(sea.x, sea.y) + PI * 0.5
				s.was = at
				s.was_yaw = s.yaw
			else:
				_set_track(s, ride, 0.0)
				_coast_on(s)
			kept.append(s)
	for s in pool:
		free_port(s)
		s.node.queue_free()
	ships = kept
	for s in ships:
		if s.track != null and not _meet.has(s.track):
			_know(s.track)
	_fresh = false
	rig()
	_draw(0.0)


## Zeigt das zweite Segel an Schiffen, deren Seeweg eines hat.
func rig() -> void:
	for s in ships:
		var route: Dictionary = _game.players[s.player].routes.get(s.island, {})
		s.node.get_node("Segel").visible = int(route.get("sails", 0)) > 0


## Nimmt eine einfache Fahrt in die Vorfahrt-Tabelle auf.
func _know(t: Track) -> void:
	_weave({"meet": _meet, "cells": _cells}, t)
	_slots[t] = _find_slots(_meet, t)


func _hire(pool: Array[Ship], p: int) -> Ship:
	for s in pool:
		if s.player == p:
			pool.erase(s)
			return s
	var s := Ship.new()
	s.node = Models.ship(_colors[p])
	s.player = p
	s.pos = Vector2.INF
	enlist(s)
	ships.append(s)
	s.node.scale = Vector3.ONE * SHIP_SCALE
	add_child(s.node)
	return s


## Nummer (Vorfahrt) und eigener Takt eines Schiffs, damit nichts im Gleichschritt fährt.
func enlist(s: Ship) -> void:
	_num += 1
	s.num = _num
	s.beat = fposmod(_num * 2.399963, TAU)
	s.pace = 0.9 + 0.1 * fposmod(_num * 0.618034, 1.0)


## Setzt ein neues Schiff auf einen freien Halteplatz der Rundfahrt, gesucht ab dem Anteil part des Wegs.
## Ist gerade keiner frei, taucht es später auf.
func _launch(s: Ship, track: Track, part: float) -> void:
	free_port(s)
	s.track = null
	s.next = track
	s.pos = Vector2.INF
	s.legs = []
	s.v = 0.0
	s.a = 0.0
	s.stuck = 0.0
	s.wait = 0.0
	s.foe = null
	s.docked = false
	s.gives_way = false
	if track == null:
		return
	var slots: Array = _slots[track]
	var first := 0
	while first < slots.size() - 1 and slots[first] < fposmod(track.docks[0] + part * track.length, track.length):
		first += 1
	var order := range(slots.size()).map(func(k): return slots[(first + k) % slots.size()])
	if _fresh:  # anfangs am fernen Steg: Auf See stünden sonst alle zugleich vor dem Heimathafen an
		order.push_front(track.docks[1])
	for at: float in order:
		if not _free_slot(s, track, at):
			continue
		_set_track(s, track, at)
		s.next = null
		_ranks += 1
		s.legs = [[0.0, _ranks]]
		s.pos = track.at(at)
		var d := track.dir(at)
		s.yaw = atan2(d.x, d.y)
		s.spin = 0.0
		s.was = s.pos
		s.was_yaw = s.yaw
		var port := _port_at(track, at)
		if port >= 0:
			s.docked = true
			s.stay = STAY.x * fposmod(s.num * 0.37, 1.0)
		return


## Liegt an der Stelle at niemand, und will dort auch niemand durch?
func _free_slot(s: Ship, track: Track, at: float) -> bool:
	var port := _port_at(track, at)
	if port >= 0 and (held.get(port, s) != s or ships.any(func(o): return o != s and _bound(o) == port)):
		return false
	var k := _mark(track, at)
	for o in ships:
		if o != s and o.track != null:
			for m: int in _meeting(track, o.track, k):
				if _ahead(o, m) <= o.left() + 0.06:
					return false
		elif o != s and o.pos != Vector2.INF and o.pos.distance_to(track.at(at)) < 0.6:
			return false
	return guests.all(func(o): return o.pos.distance_to(track.at(at)) > 1.0)


func _set_track(s: Ship, track: Track, at: float) -> void:
	s.track = track
	s.s = at
	s.off = 0.0
	s.off_v = 0.0
	s.docked = false
	s.clear = INF
	s.legs = []
	s.go = 0.0
	s.wait = 0.0


## Bringt ein Schiff ohne Sprung auf eine (neue) Rundfahrt: nahe dabei schert es ein, sonst fährt es zum Hafen.
func _join(s: Ship, track: Track) -> void:
	if track == null or s.track == track or s.next == track:
		return
	s.next = null
	if s.pos == Vector2.INF:
		_launch(s, track, 0.0)
		return
	var at := track.near(s.pos, s.heading())
	if at >= 0.0 and s.pos.distance_to(track.at(at)) < 0.45:
		var d := track.dir(at)
		var keep := s.docked
		if not keep:
			at = fposmod(at + (s.pos - track.at(at)).dot(d), track.length)  # genau, sonst ruckt es
		_set_track(s, track, at)
		s.docked = keep
		if not keep:
			_coast_on(s)
		s.off = (s.pos - track.at(at)).dot(Vector2(-d.y, d.x))
		return
	var ride := lanes.ride(s.pos, s.heading() if s.v > 0.05 else Vector2.ZERO, track.at(track.docks[0]), track.dir(track.docks[0]))
	if ride == null:
		_launch(s, track, 0.0)
		return
	_set_track(s, ride, 0.0)
	ride.ports = [track.ports[0]]
	s.next = track
	_coast_on(s)


## Neuer Weg mitten in der Fahrt: Der Bremsweg gehört ihm auf jeden Fall.
func _coast_on(s: Ship) -> void:
	_ranks += 1
	s.legs = [[minf(s.v * s.v / (1.2 * BRAKE) + 0.02, INF if s.track.closed else s.track.length), _ranks]]
	s.go = s.left()


# ---------------------------------------------------------------- Fahrt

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
	for s: Ship in ships + guests:
		s.was = s.pos
		s.was_yaw = s.yaw
		if s.num < 0:
			if s.track != null:
				if _tick % 3 == 0:
					_look_out(s)
				_drive(s)
		elif s.track != null:
			if (_tick + s.num) % 3 == 0:
				_plan_ahead(s)
			_sail(s)
		elif s.next != null and (_tick + s.num) % 30 == 0:
			_launch(s, s.next, fposmod(s.num * 0.37 + _clock * 0.01, 1.0))
			s.size = 0.0
		_froth(s)


# -- Vorfahrt

static func _mark(t: Track, at: float) -> int:
	var n := _marks(t)
	return posmod(roundi(at / GRID), n) if t.closed else clampi(roundi(at / GRID), 0, n - 1)


## Stellen des Wegs b, die der Stelle k auf a zu nahe kommen.
func _meeting(a: Track, b: Track, k: int) -> Array:
	var all: Dictionary = _meet.get(a, {})
	return all[b].get(k, []) if all.has(b) else []


## Weg, den das Schiff bis zur Stelle m seines Wegs noch vor sich hat (INF = schon vorbei).
func _ahead(o: Ship, m: int) -> float:
	var d := m * GRID - o.s
	if o.track.closed:
		d = fposmod(d + 0.06, o.track.length) - 0.06
	return d if d >= -0.06 else INF


## Ecke des Stegs, falls die Stelle at eine Anlegestelle ist (-1 = keine).
func _port_at(t: Track, at: float) -> int:
	for i in t.ports.size():
		if absf(t.docks[i] - at) < 0.02 or (t.closed and _ring(t, t.docks[i] - at) < 0.02):
			return t.ports[i]
	return -1


## Steg, an dem die zugeteilte Strecke endet (-1 = keiner).
func _bound(s: Ship) -> int:
	return _port_at(s.track, s.s + s.left()) if s.track != null else -1


## Ecke des nächsten Stegs nach der zugeteilten Strecke (-1 = keiner).
func _wants(s: Ship) -> int:
	return s.track.next_port(s.s + s.left() + 0.06) if s.track != null else -1


## Bleibt ein beladenes Schiff besser noch am Steg? Ja, wenn am Ziel schon andere anstehen und hier keiner wartet.
func _rests(s: Ship) -> bool:
	if s.wait > REST or not s.track.closed:
		return false
	var here := _bound(s)
	if ships.any(func(o): return o != s and (not o.docked and _aim(o) == here or o.foe == s and o.wait > 0.0)):
		return false
	return _crowded(s)


## Der Steg, zu dem es unterwegs ist (am Steg: der nächste).
func _aim(s: Ship) -> int:
	return _wants(s) if s.docked or _bound(s) < 0 else _bound(s)


## Geschätzte Zeit bis zur Ankunft dort.
func _eta(s: Ship) -> float:
	return (s.track.to_dock(s.s + 0.06 if s.docked else s.s) + 0.5) / 0.5


## Kommt an seinem Ziel kurz vorher schon ein anderes an (oder liegt noch dort)?
func _crowded(s: Ship) -> bool:
	var port := _aim(s)
	if port < 0:
		return false
	var mine := _eta(s)
	for o in ships:
		if o == s or o.track == null:
			continue
		var there: bool = o.docked and _close(_bound(o), port)
		if there and mine < SERVICE:
			return true
		if not o.docked and _close(_aim(o), port):
			var gap := mine - _eta(o)
			var span := SPACING if s.docked else SERVICE
			if gap < span and (gap > 0.0 or s.docked and gap > -span or gap == 0.0 and o.num < s.num):
				return true
	return false


func _close(a: int, b: int) -> bool:
	return a >= 0 and (a == b or lanes.berth(a).distance_to(lanes.berth(b)) < 1.0)


## Weg vom Ende der zugeteilten Strecke bis zum nächsten Halteplatz.
func _next_leg(s: Ship) -> float:
	var t := s.track
	var from := s.s + s.left()
	if not t.closed:
		return maxf(0.0, t.length - from)
	var best := t.length
	for d: float in _slots[t]:
		var gap := fposmod(d - from, t.length)
		if gap > 0.05 and gap < best:
			best = gap
	return best


func _plan_ahead(s: Ship) -> void:
	var stop := s.v * s.v / (1.2 * BRAKE)
	# Am Steg erst nach dem Laden.
	if (s.stay <= 0.1 and s.left() < 0.01) if s.docked else (s.left() < stop + 2.4 and _port_at(s.track, s.s + s.left()) < 0):
		if not (s.docked and _rests(s)) and _extend(s):
			s.wait = 0.0
			s.stuck = 0.0
		else:
			s.wait += 0.1
			if s.wait > RING and s.left() < 0.01 and s.sink <= 0.0 and _ringed(s):
				_make_room(s)
	_release(s, 1.8 if s.docked else stop + 1.0)
	if (_tick / 3 + s.num) % 5 == 0:
		s.ease = not s.docked and not ships.any(func(o): return o.foe == s and o.wait > 0.0 or o.yields == s) and _crowded(s)


## Warten Schiffe im Kreis aufeinander?
func _ringed(s: Ship) -> bool:
	var o := s.foe
	for k in 8:
		if o == null or o.wait <= 0.0 or o.left() > 0.01:
			return false
		if o == s:
			return true
		o = o.foe
	return false


## Löst den Kreis: Das Schiff taucht weg. Fährt auf seinem Seeweg noch ein anderes, bleibt es bis zur nächsten Änderung fort.
func _make_room(s: Ship) -> void:
	s.sink = 1.0
	s.gives_way = ships.any(func(o): return o != s and o.player == s.player and o.island == s.island and o.track != null and o.sink <= 0.0)


## Teilt dem Schiff die Strecke bis zum nächsten Halteplatz zu, wenn dort niemand liegt und es dort keinem im Weg ist.
func _extend(s: Ship) -> bool:
	var t := s.track
	var long := _next_leg(s)
	if long < 0.05:
		return true
	var base := s.left()
	var end := s.s + base + long
	var port := _port_at(t, fposmod(end, t.length) if t.closed else end)
	s.foe = null
	if port >= 0:
		if held.get(port, s) != s:
			return false
		for o in ships:
			if o != s and _bound(o) == port:
				s.foe = o
				return false
	var last := _mark(t, end)
	var all: Dictionary = _meet[t]
	for o in ships:
		if o == s or o.track == null:
			continue
		if all.has(o.track):
			var map: Dictionary = all[o.track]
			var their_end := o.left()
			var d := base + GRID
			while d < base + long:
				for m: int in map.get(_mark(t, s.s + d), []):
					if absf(_ahead(o, m) - their_end) < 0.06:
						s.foe = o
						return false  # dort liegt es oder wird es liegen
				d += GRID
			var exit := their_end + (_next_leg(o) if port >= 0 and o.docked else 0.0)
			for m: int in map.get(last, []):
				if _ahead(o, m) <= exit + 0.06:
					s.foe = o
					return false  # läge auf seinem Weg
	# Wer schon länger auf dieselbe Stelle wartet, kommt zuerst – außer jemand kann erst weiter, wenn dieses hier fährt.
	if s.left() > 0.05 or not ships.any(func(o): return o.foe == s and o.wait > 0.0):
		for o in ships:
			if o != s and o.foe != s and o.track != null and all.has(o.track) and (_urge(o) > _urge(s) + PATIENCE or port >= 0 and not o.docked and o.wait > 0.0 \
					and _wants(o) == port and o.track.to_dock(o.s + o.left()) < long - 0.01):
				var wish := o.left() + _next_leg(o)
				for m: int in all[o.track].get(last, []):
					if _ahead(o, m) <= wish + 0.06:
						s.foe = o
						return false  # läge auf der Strecke, auf die es wartet
				var goal := _mark(o.track, o.s + wish)
				var d := base + GRID
				while d < base + long + GRID:
					if goal in all[o.track].get(_mark(t, s.s + minf(d, base + long)), []):
						s.foe = o
						return false
					d += GRID
	for o in guests:
		var d := base + GRID
		while d < base + long + GRID:
			var at := minf(d, base + long)
			if _apart(t.at(s.s + at), t.dir(s.s + at) * HALF, _goal(o), o.heading() * o.half()) < 0.36:
				return false
			d += GRID
	_ranks += 1
	s.legs.append([base + long, _ranks])
	return true


## Wie dringend es weiterwill: Am Steg fällt Warten weniger auf als auf See.
func _urge(s: Ship) -> float:
	return s.wait - (6.0 if s.docked else 0.0)


## Wo ein Gast (Händler) liegt oder liegen wird.
func _goal(o: Ship) -> Vector2:
	return o.track.at(o.track.length) if o.track != null else o.pos


## Gibt die zugeteilte Strecke bis reach voraus frei, soweit dort niemand mit Vorfahrt durchmuss.
func _release(s: Ship, reach: float) -> void:
	var t := s.track
	var left := s.left()
	var near := ships.filter(func(o): return o != s and o.track != null and _meet[t].has(o.track))
	var in_way := _in_guests_way(s)
	var d := s.go
	var from := INF  # Anfang einer Kreuzung, durch die es noch vor den anderen käme
	var soon := INF
	var clean := 0
	s.yields = null
	while d < left - 0.001 and (d < reach or from < INF):
		d = minf(d + GRID, left)
		if d > left - 0.002:
			d = left
		var rank := s.rank(d)
		var k := _mark(t, s.s + d)
		var first := INF
		var other: Ship = null
		for o: Ship in near:
			for m: int in _meet[t][o.track].get(k, []):
				var a := _ahead(o, m)
				if a <= o.go + 0.06:
					s.yields = o
					return
				if a <= o.left() + 0.06 and o.rank(a) < rank:
					first = minf(first, a / Sealanes.CRUISE)
					other = o
		if not guests.is_empty() and _guest_near(t.at(s.s + d), t.dir(s.s + d) * HALF, in_way):
			return
		if first < INF:
			from = minf(from, d)
			soon = minf(soon, first)
			# Nur hinein, wenn es deutlich vor dem anderen wieder heraus ist.
			if (d + 0.3) / maxf(s.v, 0.3) + 1.0 > soon:
				s.yields = other
				return
			clean = 0
		else:
			# Eine Stelle Reserve, damit der Rumpf beim Halten sicher frei liegt.
			clean += 1
			if from == INF or clean > 1 or d == left:
				from = INF
				soon = INF
				s.go = maxf(s.go, d if d == left else d - GRID)


## Liegt der Rumpf gerade selbst im Weg eines Gasts? Dann fährt es weiter, statt stehen zu bleiben.
func _in_guests_way(s: Ship) -> bool:
	return guests.any(func(o): return o.track != null and _on_way(o, s.pos, s.heading() * HALF))


func _on_way(o: Ship, p: Vector2, h: Vector2) -> bool:
	var d := o.s
	while d < o.track.length:
		if o.track.at(d).distance_squared_to(p) < 0.6 and _apart(p, h, o.track.at(d), o.track.dir(d) * o.half()) < 0.36:
			return true
		d += 0.15
	return false


func _guest_near(p: Vector2, h: Vector2, in_way: bool) -> bool:
	for o in guests:
		if _apart(p, h, o.pos, o.heading() * o.half()) < 0.36 or (not in_way and o.track != null and _on_way(o, p, h)):
			return true
	return false


## Ein Rechenschritt eines Frachters auf seiner zugeteilten Strecke.
func _sail(s: Ship) -> void:
	var t := s.track
	if s.sink > 0.0:
		s.sink -= DT
		s.size = maxf(0.0, s.size - DT / 0.8)
		if s.size <= 0.0:
			s.sink = 0.0
			if s.gives_way:
				_launch(s, null, 0.0)
			else:
				_launch(s, t if t.closed else s.next, fposmod(s.num * 0.37 + _clock * 0.01, 1.0))
			return
	elif s.size < 1.0:
		s.size = minf(1.0, s.size + DT / 0.8)
	var left := s.left()
	if s.docked:
		s.v = 0.0
		s.a = 0.0
		s.stay -= DT * (2.0 if ships.any(func(o): return o.wait > 0.0 and not o.docked and _wants(o) == _bound(s)) else 1.0)
		if not t.closed and s.stay <= 0.0:
			# Angekommen: auf die Rundfahrt, oder am Liegeplatz der freien Schiffe bleiben.
			var next := s.next
			s.next = null
			if next == null:
				s.track = null
				s.pos = t.at(t.length) + _side(t.dir(t.length)) * s.off
				return
			_set_track(s, next, next.docks[0])
			_ranks += 1
			s.legs = [[0.0, _ranks]]
			s.off = (s.pos - next.at(s.s)).dot(_side(next.dir(s.s)))
			s.docked = true
			return
		if s.stay > 0.0 or s.go < minf(1.5, left - 0.01) or left < 0.01:
			_steer(s, t.dir(s.s))
			return
		s.docked = false
		s.gone = 0.0
		_call("off", s)
	elif left < 0.004 and (_port_at(t, s.s) >= 0 or not t.closed and s.s > t.length - 0.01):
		s.docked = true
		_call("land", s)
		s.stay = lerpf(STAY.x, STAY.y, fposmod(s.num * 0.37 + _clock * 0.1, 1.0)) if t.closed or s.next != null else 0.0
		return
	s.stuck = s.stuck + DT if s.v < 0.02 else 0.0
	if s.sink <= 0.0 and s.stuck > (LOST_SLOT if left < 0.05 else LOST):
		s.sink = 1.0
	var brake := BRAKE * 0.6
	var want := t.limit(s.s + s.v * 0.15) * s.pace * (0.55 if s.ease else 1.0)
	var room := s.go if s.go < left - 0.001 else left
	want = minf(want, minf(sqrt(2.0 * brake * room), room * 1.2 + (0.008 if room == left else 0.0)))
	if s.wait > 0.0:
		want = minf(want, maxf(0.04, left * 0.15))  # dort ist noch besetzt: gemächlich heran
	elif s.yields != null:
		want = minf(want, maxf(0.06, s.go * 0.4))  # gemächlich auf die Kreuzung zu
	# Zeigt der Bug noch woandershin, erst langsam herumdrehen.
	var dir := t.dir(s.s + s.v * 0.35)
	want = minf(want, lerpf(CREEP, t.cruise, 1.0 - smoothstep(0.2, 0.75, absf(s.heading().angle_to(dir)))))
	s.a = move_toward(s.a, clampf((want - s.v) * 4.0, -BRAKE * 1.5, ACCEL), JERK * DT)
	s.v = maxf(0.0, s.v + s.a * DT)
	if s.v == 0.0:
		s.a = maxf(s.a, 0.0)
	# Außen in der Kurve ist der Weg länger, innen kürzer.
	var bend := t.dir(s.s - 0.05).angle_to(t.dir(s.s + 0.05)) / 0.1
	var step := minf(s.v * DT / clampf(1.0 - bend * s.off, 0.6, 2.5), room)
	s.s += step
	s.gone += step
	s.go = maxf(0.0, s.go - step)
	for l in s.legs:
		l[0] = maxf(0.0, l[0] - step)
	while s.legs.size() > 1 and s.legs[0][0] <= 0.0:
		s.legs.pop_front()
	# Versatz aus einem Wegwechsel sachte abbauen.
	var most := 0.25 * s.v
	s.off_v = move_toward(s.off_v, clampf(-s.off * 1.2, -most, most), 0.25 * DT)
	s.off_v = clampf(s.off_v, -most, most)
	s.off += s.off_v * DT
	s.pos = t.at(s.s) + _side(t.dir(s.s)) * s.off
	if t.closed:
		s.s = fposmod(s.s, t.length)
	_steer(s, dir + _side(dir) * (s.off_v / maxf(s.v, 0.15)))


# -- Gäste (Händler): freie Fahrt nach Sicht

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
		if o != s and o.track != null and (o.pos.distance_to(lanes.berth(port)) < ZONE_OUT \
				or (_bound(o) >= 0 and lanes.berth(_bound(o)).distance_to(lanes.berth(port)) < CLOSE)):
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
			var gap := 0.2 + 0.1 * (s.scale + o.scale - 2.0 * SHIP_SCALE) / SHIP_SCALE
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
		var lies := o.v < 0.03 or (o.v < 0.25 and o.go < 0.4)  # steht oder bremst gerade
		var leads := along > 0.4 and s.heading().dot(o.pos - s.pos) > 0.0
		var now := _apart(s.pos, mine, o.pos, his)
		var gap := GAP + 0.1 * (s.scale + o.scale - 2.0 * SHIP_SCALE) / SHIP_SCALE
		if leads and not lies and now < gap:
			return 0.0  # zu dicht hinter einem fahrenden Schiff: abreißen lassen
		var ahead: bool = not lies and not leads and o.num < s.num and o.track != null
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
			if ahead:
				# Das andere hat Vorfahrt: Wo ist es, während dieses hier durchfährt?
				for late: float in [0.0, 0.8]:
					var go := o.s + o.v * minf(d / maxf(s.v, 0.2) + late, 4.0)
					var there := o.track.at(go)
					if at.distance_squared_to(there) > 2.5:
						continue
					var od := o.track.dir(go)
					to = minf(to, _apart(at, dir * s.half(), there + _side(od) * o.off, od * o.half()))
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
		var p: Vector2 = s.pos + fwd * HALF * 0.75 * big + _side(fwd) * side * 0.085 * big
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
