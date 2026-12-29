extends Node3D
## Alle Schiffe des Archipel-Modus. Reine Ansicht: Ein Seeweg verbindet dauerhaft (wie eine Straße), sein Schiff
## pendelt ruhig zwischen beiden Häfen und ruht an jedem Ende kurz. Mit den Erträgen hat die Fahrt nichts zu tun, die
## liegen sofort im Lager. Wege: a_sealanes.gd, a_track.gd; die Wegsuche läuft nebenher in einem eigenen Faden.
##
## Gefahren wird genau auf der gezeichneten Linie des Seewegs, hin wie zurück. An beiden Enden liegt das Schiff auf seinem
## eigenen Platz und wendet dort nach dem Anlegen auf der Stelle. Kämen sich zwei unterwegs zu nahe, legt das spätere
## etwas später ab.

const BoardView = preload("res://scripts/view/board_view.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const ShipModels = preload("res://scripts/archipel/a_ship_models.gd")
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
## Ein Schiff dreht nur in Fahrt: höchstens CURL rad je gefahrener Einheit, im Stand kaum (DRIFT rad/s, Wind und Strömung).
const CURL := 8.0
const DRIFT := 0.08
const CREEP := 0.05
## Rumpf (a_ship_models.gd): halbe Länge der Mittellinie (0,35 breit); GAP = Abstand der Mittellinien, den ein Schiff zu anderen hält.
const HALF := 0.31
const GAP := 0.34
## Näher dürfen sich zwei in Fahrt nicht kommen.
const TOUCH := 0.27
## So weit schaut der Händler voraus.
const LOOK := 1.8
## Dauer einer Fahrt bei „Normal“ in Sekunden je Feld-Einheit, dazu kürzeste und längste Dauer: ruhig, in beide
## Richtungen gleich.
const CALM := Vector3(2.4, 7.0, 60.0)
## So lange ruht ein Schiff am Steg, bevor es wieder ablegt (dazu je Schiff bis zu REST_MORE Sekunden).
const REST := 5.0
const REST_MORE := 4.0
const SHIFT_PLACE := Vector3(0.8, 1.2, 4.0)
## So viel später legt das nächste Schiff an, und so lange wartet eins höchstens, bis der Weg frei ist.
const STAGGER := 0.12
const WAIT_OUT := 5.0
## Bleibt in WAIT_OUT jede Abfahrt eine Begegnung (lange Fahrt quer über die Seewege anderer), wartet es lieber länger
## am Steg (gröber gesucht, bis WAIT_LONG), als einen anderen Rumpf zu streifen.
const WAIT_LONG := 30.0
## So viel schneller als der Händler dreht sich ein Schiff am Liegeplatz um.
const TURN := 1.8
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
	## Fahrten auf der Linie seines Seewegs: [heim, hinaus]; leer = freies Schiff.
	var ways: Array[Track] = []
	## Ist es drüben oder auf dem Weg dorthin?
	var out := false
	## Wohin es als Nächstes soll (pendelt von selbst) und wie lange es am Steg noch ruht.
	var want := false
	var rest := 1.0
	var spot := Vector2.INF
	## Laufende Fahrt: von s0 bis zum Ende von track, Zeitpunkte je Wegstück in times.
	var track: Track
	var s0 := 0.0
	var secs := 0.0
	var t := 0.0  # negativ = wartet noch aufs Ablegen
	var times := PackedFloat32Array()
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
		var d := s0 + (track.length - s0) * part(at) if num >= 0 else s + v * at  # Händler: sein Tempo von jetzt
		return [track.at(d), track.dir(d)]

	## Wo das Schiff nach dem Anlegen liegt.
	func berth() -> Vector2:
		return ways[int(out)].pts[-1]

	## Wohin der Bug am Liegeplatz zeigt: dorthin, wo es wieder losfährt.
	func bow() -> Vector2:
		return ways[int(not out)].dir(0.0)


var ships: Array[Ship] = []
var reduced := false
var view: BoardView
var fog: AFog
## Spieler und Insel des Seewegs, dessen Schiffe gerade verborgen sind (die Seekarte zeigt die Abfahrt selbst).
var veiled := Vector2i(-1, -1)
## false: Wegsuche sofort statt im Nebenfaden (Tests).
var threaded := true
## Ohne Nebenfäden (Browser): Wegsuche in Stücken von höchstens SLICE Mikrosekunden je Bild.
var sliced := not OS.has_feature("threads")
const SLICE := 4000
## Andere große Schiffe im Wasser (Händler).
var guests: Array[Ship] = []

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
var _slicing := false
var _found := false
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
			routes.append([p, int(island), int(r.home_v), int(r.far_v)])
	# Wo der Händler liegt oder gleich anlegt.
	var calls: Array = guests.filter(func(s): return s.track == null or not s.track.ports.is_empty()).map(func(s): return s.track.pts[-1] if s.track != null else s.pos)
	_order = {"piers": piers, "port": g.port_visible(), "routes": routes, "free": free, "guests": calls}
	_plan()
	_dispatch()


func _plan() -> void:
	var key := str(_order)
	if key == _planned or _task >= 0 or _slicing:
		return
	_planned = key
	if _fresh or not threaded or not is_inside_tree():
		_finder.until = 0
		_run()
		_adopt()
	elif sliced:
		_slicing = true  # weiter in advance()
		_finder.until = Time.get_ticks_usec() + SLICE
		_run()
	else:
		_task = WorkerThreadPool.add_task(_run)


func _run() -> void:
	_found = false
	_result = await _search(_order)
	_found = true


## Läuft im Nebenfaden oder in Stücken: fasst nur _finder und die Bestellung an.
func _search(order: Dictionary) -> Dictionary:
	_finder.set_piers(order.piers, order.port)
	var laid: Dictionary = await _finder.lay(order.routes, order.guests)
	var ways: Array = order.routes.map(func(r): return laid[r].tracks)
	var taken: Array = order.guests.duplicate()
	var drawn: Array = []  # die Linien (a_shipping.gd)
	var before := {}  # Spieler und Heimathafen -> schon gelegte Linien
	for r in laid:
		taken.append_array(laid[r].ends)
		var pts: PackedVector2Array = laid[r].pts
		if not pts.is_empty():
			var same: Array = before.get_or_add(Vector2i(r[0], r[2]), [])
			drawn.append({"player": r[0], "island": r[1], "pts": pts, "extra": laid[r].extra, "beside": _finder.beside(pts, same)})
			same.append(pts)
	var lines := drawn.map(func(d): return d.pts)
	var spots: Array = []
	for f in order.free:
		spots.append(_finder.spots(f[1], f[2], taken, lines))
		taken.append_array(spots[-1])
	return {"order": order, "ways": ways, "spots": spots, "drawn": drawn}


## Verteilt die Schiffe auf die gefundenen Wege. Was es schon gibt, bleibt und rückt höchstens an seinen neuen Platz.
func _adopt() -> void:
	var order: Dictionary = _result.order
	lanes.set_piers(order.piers, order.port)
	drawn = _result.drawn
	var pool: Array[Ship] = ships.duplicate()
	var kept: Array[Ship] = []
	var jobs: Array = []
	var retimes: Array = []
	for i in order.routes.size():
		if not _result.ways[i].is_empty():
			var r: Array = order.routes[i]
			var found := pool.filter(func(s): return s.player == r[0] and s.island == r[1])
			jobs.append([i, found[0] if not found.is_empty() else null])
			if not found.is_empty():
				pool.erase(found[0])
	for job: Array in jobs:
		var r: Array = order.routes[job[0]]
		var s: Ship = job[1]
		if s != null:
			kept.append(s)
			var rt := _relane(s, _result.ways[job[0]])
			if not rt.is_empty():
				retimes.append(rt)
			continue
		s = _hire(pool, r[0])
		kept.append(s)
		s.island = r[1]
		s.spot = Vector2.INF
		s.ways = _result.ways[job[0]]
		s.out = _route_out(s)
		_settle(s, s.berth(), s.bow())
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
			s.ways = [] as Array[Track]
			s.out = false
			s.spot = at
			var sea: Vector2 = at - _game.board.vertices[f[1]].pos
			_settle(s, at, Vector2(sea.y, -sea.x).normalized())
			kept.append(s)
	for s in pool:
		s.node.queue_free()
	ships = kept
	# Neu gelegte Fahrten abstimmen: erst jede für sich, dann noch einmal mit den neuen Plänen der anderen.
	for pass_no in 2:
		for rt: Array in retimes:
			if (rt[0] as Ship).track == rt[1]:
				_retime(rt[0], rt[1], rt[2], rt[3])
	_fresh = false
	_dispatch()
	rig()
	_draw(0.0)


## Alle Schiffe fahren mit einem Segel (das zweite des Modells bleibt eingeholt).
func rig() -> void:
	for s in ships:
		s.node.get_node("Segel").visible = false


func _hire(pool: Array[Ship], p: int) -> Ship:
	for s in pool:
		if s.player == p:
			pool.erase(s)
			return s
	var s := Ship.new()
	s.node = ShipModels.ship(_colors[p])
	s.player = p
	s.pos = Vector2.INF
	_num += 1
	s.num = _num
	s.beat = fposmod(_num * 2.399963, TAU)
	ships.append(s)
	s.node.scale = Vector3.ONE * SHIP_SCALE
	add_child(s.node)
	return s


## Soll das Schiff gerade drüben sein?
func _route_out(s: Ship) -> bool:
	return s.want


## Bringt ein Schiff an einen Platz: neue stehen gleich da, die anderen fahren hin.
func _settle(s: Ship, at: Vector2, dir: Vector2, pace := SHIFT_PLACE) -> void:
	if s.pos != Vector2.INF and not reduced and not _fresh:
		# Vorwärts los und längsseits an: nie auf der Stelle drehen. Nur wenn dafür kein Platz ist, wie früher.
		var along := dir if not s.ways.is_empty() else Vector2.ZERO
		var ride := lanes.detour(s.pos, at, along, _lying(s, at), 1.0, s.heading())
		if ride == null or not lanes.afloat(ride):
			ride = lanes.ride(s.pos, s.heading(), at, along)
		if ride == null or not lanes.afloat(ride):
			ride = lanes.detour(s.pos, at, Vector2.ZERO, _lying(s, at))
		if ride == null:
			ride = lanes.ride(s.pos, Vector2.ZERO, at)
		if ride != null:
			_start(s, ride, 0.0, pace)
			return
	_put(s, at, dir)


## Orte der anderen Schiffe, die auf dem Weg nach at liegen könnten.
func _lying(s: Ship, at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for o: Ship in ships + guests:
		if o != s and o.pos != Vector2.INF and o.pos.distance_to(at) < s.pos.distance_to(at) + 1.0:
			out.append(o.pos)
	return out


## Freier Platz für den Händler am Steg an Ecke vi, neben allen Schiffen und Linien; out = Abstand zur Ecke.
func guest_berth(vi: int, out: float) -> Vector2:
	var taken: Array = ships.map(func(s): return s.pos)
	for s in ships:
		for way in s.ways:
			taken.append(way.pts[-1])
	return lanes.place(vi, taken, drawn.map(func(d): return d.pts), out, 1.1)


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


## Weiter als so weit (Feld-Einheiten) von der neu gelegten Linie fährt ein Schiff nicht mit Versatz auf ihr weiter.
const RELANE_FAR := 0.6
## So schnell (Feld-Einheiten/s) verschwindet ein Versatz höchstens.
const SHIFT_EASE := 0.3


## Derselbe Seeweg, vielleicht neu gelegt (ein Steg oder Schiff im Weg). Fährt das Schiff auf der neuen Linie weiter,
## liefert es [Schiff, Linie, Stelle, Restzeit] für _retime, sonst [].
func _relane(s: Ship, ways: Array[Track]) -> Array:
	var old := s.ways
	s.ways = ways
	if ways[0] == old[0]:
		return []
	if not old.has(s.track):
		if s.track != null or s.pos.distance_to(s.berth()) > 0.02:
			_settle(s, s.berth(), s.bow())
		return []
	var track := ways[int(s.out)]
	var at := track.near(s.pos, s.heading())
	if at < 0.0 or at > track.length - 0.4:
		_put(s, s.berth(), s.bow())
		return []
	var left := maxf(0.3, s.secs - s.t)
	if s.pos.distance_to(track.at(at)) > RELANE_FAR:
		# Die neue Linie führt ganz woanders entlang (z. B. um die andere Seite der Insel): kein Sprung dorthin,
		# sondern auf freiem Weg von hier zum Ziel (wie beim Umlegen eines liegenden Schiffs).
		_settle(s, s.berth(), s.bow(), CALM)
		return [s, s.track, 0.0, s.secs] if s.track != null else []
	s.shift = s.pos - track.at(at)
	_start(s, track, at, Vector3(0, left, left))
	return [s, track, at, left]


## Nach dem Neulegen fährt das Schiff sofort weiter, ohne Abfahrt, die _time wählen könnte: Kreuzt die neue Linie
## jetzt die eines anderen, nimmt es sich dafür etwas mehr oder weniger Zeit, so dass es niemanden streift.
const RETIME := [1.0, 1.15, 0.9, 1.3, 0.8, 1.5, 1.75, 2.0]


func _retime(s: Ship, track: Track, at: float, left: float) -> void:
	var others: Array[Ship] = ships.filter(func(o): return o.moving() and o != s) + guests
	if others.is_empty():
		return
	var gap := 0.06 if left < 2.0 else 0.2
	var seen: Array = others.map(func(_o): return {})
	var best := 1.0
	var least := 9999
	for f: float in RETIME:
		_start(s, track, at, Vector3(0, left * f, left * f))
		var poses := range(ceili(s.secs / gap)).map(func(i): return s.pose(i * gap))
		var hits := _conflicts(s, poses, gap, others, least, seen)
		if hits < least:
			least = hits
			best = f
		if least == 0:
			break
	_start(s, track, at, Vector3(0, left * best, left * best))


# ---------------------------------------------------------------- Fahrten

## Wer ans andere Ende soll, legt ab. Wer erst noch an seinen Platz fährt, legt danach ab (_voyage).
func _dispatch() -> void:
	for out: bool in [true, false]:
		_sail(ships.filter(func(s): return not s.ways.is_empty() and s.want == out and s.out != out and (s.track == null or s.ways.has(s.track))), out)


## Schickt Schiffe zum anderen Ende ihres Seewegs, jedes dann, wenn der Weg am freiesten ist.
func _sail(who: Array[Ship], out: bool) -> void:
	var off: Array = who.filter(func(s): return _set_off(s, out))
	# Wer dem Ziel am nächsten ist, zuerst: So überholt auf einer gemeinsamen Bahn keiner.
	off.sort_custom(func(a, b): return a.track.length - a.s0 < b.track.length - b.s0)
	# Wer zuerst an der Reihe war, kannte die Abfahrt der anderen noch nicht: noch einmal, bis alles passt.
	var open := off
	for round_no in 3:
		open = open.filter(func(s): return _time(s, STAGGER * off.find(s)) > 0)
		if open.is_empty() or off.size() < 2:
			break


## Das Schiff fährt los; false, wenn es ohne Fahrt gleich am Ziel liegt.
func _set_off(s: Ship, out: bool) -> bool:
	var back := s.ways[int(s.out)]
	s.out = out
	var track := s.ways[int(out)]
	if reduced:
		_put(s, s.berth(), s.bow())
		return false
	# Noch unterwegs: Es kehrt auf derselben Linie um.
	var from := 0.0
	if s.track == back:
		from = back.length - s.s0 - (back.length - s.s0) * s.part(s.t)
	s.shift = s.pos - track.at(from)
	_start(s, track, from, CALM)
	return true


## Sucht die Abfahrt ab wait mit den wenigsten Begegnungen; liefert, wie viele bleiben.
func _time(s: Ship, wait: float) -> int:
	var best := wait
	var least := 9999
	var tries := wait
	var others: Array[Ship] = ships.filter(func(o): return o.moving() and o != s) + guests
	if others.is_empty():
		s.t = -wait
		return 0
	var gap := 0.06 if s.secs < 2.0 else 0.2
	var poses := range(ceili(s.secs / gap)).map(func(i): return s.pose(i * gap))
	# Lagen der anderen je Zeitpunkt ab jetzt: hängen nicht von der eigenen Abfahrt ab, einmal je Aufruf gerechnet.
	var seen: Array = others.map(func(_o): return {})
	while tries <= wait + WAIT_LONG and least > 0:
		s.t = -tries
		var hits := _conflicts(s, poses, gap, others, least, seen)
		if hits < least:
			least = hits
			best = tries
		tries += 0.4 if tries < wait + WAIT_OUT else 0.8
	s.t = -best
	return least


func _start(s: Ship, track: Track, from: float, pace: Vector3) -> void:
	var way := track.length - from
	s.track = track
	s.s0 = from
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
## Ab limit Treffern wird nicht weiter gezählt (die Abfahrt ist dann ohnehin nicht besser).
## seen: je anderem Schiff schon gerechnete Lagen (Zeit in Hundertstelsekunden -> Lage), wird hier ergänzt.
func _conflicts(s: Ship, poses: Array, gap: float, others: Array[Ship], limit := 9999, seen: Array = []) -> int:
	var hits := 0
	for k in others.size():
		var o := others[k]
		var memo: Dictionary = seen[k] if k < seen.size() else {}
		for i in poses.size():
			var when := i * gap - s.t
			var key := roundi(when * 100.0)
			var his: Array = memo.get(key, [])
			if his.is_empty():
				his = o.pose(o.t + when)
				memo[key] = his
			if poses[i][0].distance_squared_to(his[0]) < 0.8 and _apart(poses[i][0], poses[i][1] * HALF, his[0], his[1] * HALF) < TOUCH:
				hits += 1
				if hits >= limit:
					return hits
	return hits


func advance(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_adopt()
		_plan()
	if _slicing:
		if not _found:
			_finder.until = Time.get_ticks_usec() + SLICE
			_finder.go.emit()
		if _found:
			_slicing = false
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
		elif not s.ways.is_empty():
			_steer(s, s.bow(), TURN)
			# Ruhig pendeln: nach der Pause zum anderen Ende. Bei „weniger Bewegung“ bleibt es daheim liegen.
			if not reduced and s.want == s.out:
				s.rest -= DT * Tempo.rate()
				if s.rest <= 0.0:
					s.rest = REST + fposmod(s.beat * 7.0, REST_MORE)
					s.want = not s.out
					_dispatch()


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
	# Weich, aber nie schneller als SHIFT_EASE: sonst schießt das Schiff nach dem Neulegen kurz los.
	s.shift = s.shift.move_toward(s.shift * exp(-step * 3.0), SHIFT_EASE * step)
	var pose := s.pose(s.t)
	var at := pose[0] + s.shift
	var v := s.pos.distance_to(at) / DT
	s.a = lerpf(s.a, (v - s.v) / DT, 0.3)
	s.v = v
	s.pos = at
	# Der Bug folgt der Spur; nach einem Wegwechsel dreht er weich ein.
	var miss := angle_difference(s.yaw, atan2(pose[1].x, pose[1].y))
	var cap := (v * CURL + DRIFT * Tempo.rate()) * DT
	var turn := clampf(miss * (1.0 - exp(-step * (4.0 + 10.0 * v))), -cap, cap)
	s.spin = turn / DT
	s.yaw = wrapf(s.yaw + turn, -PI, PI)
	if s.t >= s.secs and absf(miss) < 0.03 and s.shift.length() < 0.01:
		s.track = null
		s.v = 0.0
		s.a = 0.0
		s.spin = 0.0
		s.docked = true
		_call("land", s)
		if not s.ways.is_empty() and _route_out(s) != s.out:
			_dispatch()


# ---------------------------------------------------------------- Händler

## Ein Rechenschritt eines Gasts auf seiner einfachen Fahrt.
func _drive(s: Ship) -> void:
	var t := s.track
	var dock := maxf(0.0, t.length - s.s)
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
	_steer(s, dir, s.haste)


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


## Größte Drehrate (rad/s) bei Tempo v: wie ein echtes Schiff nur in Fahrt.
static func spin_cap(v: float) -> float:
	return v * CURL + DRIFT


## Dreht den Bug träge nach dir.
func _steer(s: Ship, dir: Vector2, haste: float) -> void:
	var miss := angle_difference(s.yaw, atan2(dir.x, dir.y))
	# So schnell, dass die Drehung vor dem Ziel noch sanft ausklingt.
	var want := signf(miss) * minf(minf(absf(miss) * 6.0, sqrt(1.6 * SPIN_UP * haste * absf(miss))), SPIN * haste)
	s.spin = move_toward(s.spin, want, SPIN_UP * haste * DT)
	var cap := spin_cap(s.v)
	s.spin = clampf(s.spin, -cap, cap)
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
