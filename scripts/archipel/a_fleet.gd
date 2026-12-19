extends Node3D
## Alle Schiffe des Archipel-Modus: fahren weich auf ihren Seewegen (a_track.gd), legen an, weichen sich aus und
## liegen auf den Wellen. Reine Ansicht. Gerechnet wird in festen Schritten und dazwischen überblendet, damit die
## Fahrt bei jeder Bildrate gleich aussieht. Die Wegsuche läuft nebenher in einem eigenen Faden.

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
const LOOK := 1.8
## So lange wartet ein Schiff vor einem anderen, dann sucht es einen Umweg; nach PASS fährt es notfalls hindurch.
const JAM := 4.0
const PASS := 30.0
## Tempo, solange der Bug noch nicht in Fahrtrichtung zeigt (langsames Drehen am Steg).
const CREEP := 0.05
## Am Steg ist Platz für ein Schiff: So weit davor warten die anderen, so weit danach ist er wieder frei.
const ZONE_IN := 1.6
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
	## Auf einem Umweg: Stelle auf next, an der es wieder einschert (-1 = kein Umweg).
	var back := -1.0
	var spot := Vector2.INF
	var s := 0.0
	var v := 0.0
	var a := 0.0
	## Seitlicher Versatz zur Spur (rechts = plus), sein Tempo und Ziel.
	var off := 0.0
	var off_v := 0.0
	var off_to := 0.0
	var yaw := 0.0
	var spin := 0.0
	var pos := Vector2.ZERO
	var was := Vector2.ZERO
	var was_yaw := 0.0
	var stay := 0.0
	var docked := false
	## Nach dem Ablegen: so weit zählt die eben verlassene Anlegestelle noch nicht wieder.
	var skip := 0.0
	## Sekunden, die es schon vor einem Hindernis wartet.
	var stuck := 0.0
	var by: Ship
	## So lange nach einer Notbremse.
	var hit := 0.0
	## Rückt noch so lange für ein anderes zur Seite.
	var aside := 0.0
	## Steg, den es belegt (-1 = keiner), und der Weg seit dem Ablegen.
	var port := -1
	var gone := INF
	## Händler: schneller als die Frachtschiffe.
	var haste := 1.0
	var size := 1.0
	## Abstand von der Modellmitte zur Rumpfmitte (Bug länger als Heck); pos ist die Rumpfmitte.
	var nose := 0.0725
	## Platz voraus bis zu einem anderen Schiff oder zum Sturm.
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
## Wer gerade am Steg ist oder ihn anfährt: Ecke -> Ship.
var held := {}
var _lines := {}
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
	node.name = "Kielwasser"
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
		tracks.append(_finder.loop(r[2], r[3]))
	var all := tracks.filter(func(t): return t != null)
	var spots: Array = []
	for f in order.free:
		spots.append(_finder.spots(f[1], f[2], all))
	return {"order": order, "tracks": tracks, "spots": spots}


## Verteilt die Schiffe auf die gefundenen Wege: Was schon fährt, bleibt in Fahrt.
func _adopt() -> void:
	var order: Dictionary = _result.order
	lanes.set_piers(order.piers, order.port)
	_lines.clear()
	var pool: Array[Ship] = []
	var kept: Array[Ship] = []
	for s in ships:
		var mine: Array = order.routes.filter(func(r): return r[0] == s.player and r[1] == s.island)
		var same := kept.filter(func(k): return k.player == s.player and k.island == s.island).size()
		if s.island >= 0 and not mine.is_empty() and same < mine[0][4]:
			kept.append(s)
		else:
			pool.append(s)
	for i in order.routes.size():
		var r: Array = order.routes[i]
		var track: Track = _result.tracks[i]
		var crew := kept.filter(func(k): return k.player == r[0] and k.island == r[1])
		for k in crew.size():
			_join(crew[k], track)
		for k in range(crew.size(), r[4]):
			var s := _hire(pool, r[0])
			s.island = r[1]
			s.spot = Vector2.INF
			if _fresh or s.pos == Vector2.INF:
				_launch(s, track, (k + 0.35 + 0.13 * r[0]) / float(r[4]) if _fresh else 0.0)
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
			kept.append(s)
	for s in pool:
		free_port(s)
		s.node.queue_free()
	ships = kept
	_fresh = false
	_draw(0.0)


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


## Setzt ein neues Schiff ohne Anfahrt auf die Rundfahrt (part = Anteil des Wegs).
func _launch(s: Ship, track: Track, part: float) -> void:
	if track == null:
		s.track = null
		s.pos = Vector2.INF
		return
	# Nicht auf ein anderes Schiff setzen.
	for k in 40:
		_set_track(s, track, fposmod(track.docks[0] + (part + k * 0.025) * track.length, track.length))
		s.pos = track.at(s.s)
		if not ships.any(func(o): return o != s and o.pos != Vector2.INF and o.pos.distance_to(s.pos) < 1.3) \
				and track.to_dock(s.s) > ZONE_IN + 0.1 and track.to_dock(s.s - ZONE_OUT) > ZONE_OUT:
			break
	var d := track.dir(s.s)
	s.yaw = atan2(d.x, d.y)
	s.was = s.pos
	s.was_yaw = s.yaw
	s.v = minf(track.limit(s.s), sqrt(2.0 * BRAKE * 0.6 * track.to_dock(s.s))) * s.pace


func _set_track(s: Ship, track: Track, at: float) -> void:
	s.track = track
	s.s = at
	s.off = 0.0
	s.off_v = 0.0
	s.off_to = 0.0
	s.docked = false
	s.skip = 0.0
	s.clear = INF
	s.back = -1.0


## Bringt ein Schiff ohne Sprung auf eine (neue) Rundfahrt: nahe dabei schert es ein, sonst fährt es zum Hafen.
func _join(s: Ship, track: Track) -> void:
	if track == null or s.track == track or s.next == track:
		return
	s.back = -1.0
	s.next = null
	if s.pos == Vector2.INF:
		_launch(s, track, 0.0)
		return
	var at := track.near(s.pos, s.heading())
	if at >= 0.0 and s.pos.distance_to(track.at(at)) < 0.45:
		var d := track.dir(at)
		var keep := s.docked
		var skip := s.skip
		_set_track(s, track, at)
		s.docked = keep
		s.skip = skip
		s.off = (s.pos - track.at(at)).dot(Vector2(-d.y, d.x))
		return
	var ride := lanes.ride(s.pos, s.heading() if s.v > 0.05 else Vector2.ZERO, track.at(track.docks[0]), track.dir(track.docks[0]))
	if ride == null:
		_launch(s, track, 0.0)
		return
	_set_track(s, ride, 0.0)
	ride.ports = [track.ports[0]]
	s.next = track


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
		if s.track != null:
			if (_tick + s.num) % 3 == 0:
				_look_out(s)
			_drive(s)
		_froth(s)


## Ein Rechenschritt eines Schiffs auf seiner Spur.
func _drive(s: Ship) -> void:
	var t := s.track
	if s.back >= 0.0 and s.s > t.length - 0.06:
		# Umweg zu Ende: wieder auf dem Seeweg.
		var on := s.next
		var here := fposmod(s.back + s.s - t.length, on.length)
		s.next = null
		_set_track(s, on, here)
		s.off = (s.pos - on.at(here)).dot(_side(on.dir(here)))
		t = on
	var dock := INF if s.back >= 0.0 else t.to_dock(s.s + s.skip) + s.skip
	if s.docked:
		s.v = 0.0
		s.a = 0.0
		s.stay -= DT
		if s.stay > 0.0:
			_steer(s, t.dir(s.s))
			return
		if not t.closed:
			if s.next == null:
				# Am Liegeplatz der freien Schiffe: bleibt hier.
				s.track = null
				s.pos = t.at(t.length) + _side(t.dir(t.length)) * s.off
				return
			var next := s.next
			s.next = null
			_set_track(s, next, next.docks[0])
			s.off = (s.pos - next.at(s.s)).dot(_side(next.dir(s.s)))
			t = next
			s.docked = true
		if (_blocked(s) and not _wanted(s)) or s.clear < 0.25:
			s.stay = 0.5  # Sturm auf dem Seeweg oder Ausfahrt versperrt: im Hafen warten
			return
		s.docked = false
		s.skip = 0.05
		s.gone = 0.0
		_call("off", s)
		dock = t.to_dock(s.s + s.skip) + s.skip
	elif dock < 0.004 and s.v > 0.05:
		s.skip = 0.05  # zu schnell zum Anlegen (Seeweg hat sich eben geändert): vorbei und zum nächsten Hafen
		dock = t.to_dock(s.s + s.skip) + s.skip
	elif dock < 0.004:
		s.docked = true
		_call("land", s)
		s.stay = lerpf(STAY.x, STAY.y, fposmod(s.num * 0.37 + _clock * 0.1, 1.0)) if t.closed or s.next != null else 0.0
		return
	var brake := BRAKE * 0.6 * s.haste * s.haste
	var want := minf(t.limit(s.s + s.v * 0.15) * s.pace, minf(sqrt(2.0 * brake * dock), dock * 1.2 * s.haste + 0.008))
	if _blocked(s) and s.gone < 1.6:
		# Sturm, aber der Steg wird gebraucht: vor dem Hafen warten.
		want = minf(want, sqrt(2.0 * brake * maxf(1.5 - s.gone, 0.0)))
	want = minf(want, sqrt(2.0 * brake * maxf(_gate(s, dock), 0.0)))
	want = minf(want, sqrt(2.0 * brake * maxf(s.clear - 0.06, 0.0)))
	# Zeigt der Bug noch woandershin, erst langsam herumdrehen.
	var dir := t.dir(s.s + s.v * 0.35)
	var miss := absf(s.heading().angle_to(dir))
	want = minf(want, lerpf(CREEP, t.cruise, 1.0 - smoothstep(0.2, 0.75, miss)))
	s.a = move_toward(s.a, clampf((want - s.v) * 4.0 * s.haste, -BRAKE * 1.5 * s.haste * s.haste, ACCEL * s.haste * s.haste), JERK * pow(s.haste, 3.0) * DT)
	s.v = maxf(0.0, s.v + s.a * DT)
	if s.v == 0.0:
		s.a = maxf(s.a, 0.0)
	# Außen in der Kurve ist der Weg länger, innen kürzer.
	var bend := t.dir(s.s - 0.05).angle_to(t.dir(s.s + 0.05)) / 0.1
	if s.hit > 0.0 and dock > 1.1:
		_fend(s, dir)
	var old := s.s
	var old_off := s.off
	s.s += minf(s.v * DT / clampf(1.0 - bend * s.off, 0.6, 2.5), dock)
	s.skip = maxf(0.0, s.skip - s.v * DT)
	s.gone += s.v * DT
	# Seitlich höchstens ein Viertel des Tempos: Es schert aus, statt zu rutschen.
	# Beim Warten treibt es sachte zur Seite, wenn es jemandem im Weg liegt.
	var most := maxf(0.25 * s.v, 0.06 if s.aside > 0.0 else 0.0)
	s.aside = maxf(0.0, s.aside - DT)
	s.off_v = move_toward(s.off_v, clampf((s.off_to - s.off) * 1.2, -most, most), 0.25 * DT)
	s.off_v = clampf(s.off_v, -most, most)
	s.off += s.off_v * DT
	var at := t.at(s.s) + _side(t.dir(s.s)) * s.off
	if at != s.pos and s.stuck < PASS and _bumps(s, at):
		# Notbremse: nie in einen anderen Rumpf.
		s.v = maxf(0.0, s.v - 0.6 * DT)
		s.a = 0.0
		s.off_v = 0.0
		s.hit = 0.5
		s.stuck += DT
		s.s = old
		s.off = old_off
	else:
		s.pos = at
	if t.closed:
		s.s = fposmod(s.s, t.length)
	_steer(s, dir + _side(dir) * (s.off_v / maxf(s.v, 0.15)))


## Der Steg ist für ein Schiff: Freie Strecke bis zur Wartelinie, solange ein anderes ihn belegt; sonst belegt es ihn.
func _gate(s: Ship, dock: float) -> float:
	var t := s.track
	if s.port >= 0 and t.next_port(s.s + s.skip) != s.port and s.gone > ZONE_OUT * s.scale / SHIP_SCALE:
		free_port(s)
	var port := t.next_port(s.s + s.skip)
	if port < 0 or port == s.port or dock > 4.5:
		return INF
	var line := _line(t, port, dock + s.s)
	var other := _holder(port, s)
	if other == null and dock < line + 0.9:
		for o: Ship in ships + guests:
			# Wer näher davor wartet, ist zuerst dran.
			if o != s and o.track != null and o.port != port and o.pos.distance_to(s.pos) < 3.0 and o.track.next_port(o.s + o.skip) == port \
					and o.track.to_dock(o.s + o.skip) < dock - 0.01 and not _blocked(o):
				return dock - line if dock > line - 0.1 else INF
		free_port(s)
		held[port] = s
		s.port = port
		return INF
	# Schon hinter der Linie (Seeweg hat sich gerade geändert): nicht mehr anhalten, der Blick voraus passt auf.
	return INF if other == null or dock < line - 0.1 else dock - line


## Wartelinie vor dem Steg port (Anlegestelle bei Weglänge at): nicht vor einem fremden Steg.
func _line(t: Track, port: int, at: float) -> float:
	var key := [t, port]
	if not _lines.has(key):
		var line := ZONE_IN
		while line < 3.2 and lanes.ports().any(func(k): return k != port and lanes.berth(k).distance_to(t.at(at - line)) < 0.95):
			line += 0.2
		_lines[key] = line if line < 3.2 else ZONE_IN
	return _lines[key]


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
	return null


## Wartet ein Schiff, das fahren darf, auf den Steg, an dem s liegt?
func _wanted(s: Ship) -> bool:
	for o: Ship in ships + guests:
		if o != s and o.track != null and not o.docked and o.pos.distance_to(s.pos) < 2.5 and o.track.next_port(o.s + o.skip) == s.port and not _blocked(o):
			return true
	return false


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


func _blocked(s: Ship) -> bool:
	return s.island >= 0 and _game.route_blocked(s.player, s.island)


## Blick voraus: Platz bis zum nächsten Schiff auf dem eigenen Weg, ausweichen oder warten.
func _look_out(s: Ship) -> void:
	var t := s.track
	# Am Hafen wird nicht ausgeschert, nur gewartet.
	var swerve := t.to_dock(s.s) > 1.1 and not s.docked and s.back < 0.0
	if not swerve:
		s.off_to = 0.0
	if s.aside > 0.0:
		if not _wet(s, s.off_to):
			s.off_to = 0.0
		s.clear = _room(s, near_of(s), s.off_to)
		return
	var near := near_of(s)
	s.by = null
	var best := _room(s, near, s.off_to)
	var keep := s.off_to
	# Ist die Spur frei, zurück in die Mitte; sonst eine freie Seite suchen, rechts zuerst.
	for off in [0.0, 0.17, -0.17, 0.32, -0.32, 0.45]:
		if off != keep and (off == 0.0 or swerve) and (best < LOOK or off == 0.0) and _wet(s, off):
			if off < 0.0 and s.by != null and s.by.v > 0.03 and s.heading().dot(s.by.heading()) < 0.0:
				continue  # Entgegenkommende weichen beide nach rechts aus
			var r := _room(s, near, off)
			if r > best + 0.2 or (off == 0.0 and r >= LOOK):
				best = r
				s.off_to = off
				if r >= LOOK:
					break
	if not _wet(s, s.off_to):
		s.off_to = 0.0
	if _blocked(s) and not s.docked:
		# Sturm auf dem Seeweg: weiter zum nächsten Hafen, aber nicht in den Sturm hinein.
		var storm: Vector2 = _game.board.hexes[_game.storm_hex].pos
		var d := 0.2
		while d < minf(LOOK + 0.4, t.to_dock(s.s)):
			if t.at(s.s + d).distance_to(storm) < 1.1 and s.pos.distance_to(storm) > 1.0:
				best = minf(best, d - 0.2)
				break
			d += 0.2
	if (s.docked and s.stay > 0.6) or s.v > 0.1:
		s.stuck = maxf(0.0, s.stuck - 0.3)
	elif best < 0.25 and s.hit == 0.0 and (s.by == null or s.by.track != s.track):
		s.stuck += 0.1  # hinter dem Vordermann auf demselben Seeweg wartet es geduldig
	s.clear = best
	if best < 0.3 and s.stuck > 0.5 and s.by != null:
		_ask_aside(s, s.by)
	s.hit = maxf(0.0, s.hit - 0.1)
	if (best < 0.3 or s.hit > 0.0) and s.stuck > JAM and s.v < 0.05 and (_tick / 3 + s.num) % 12 == 0:
		_go_round(s)


## Zu dicht neben einem anderen: sachte seitlich abrücken.
func _fend(s: Ship, dir: Vector2) -> void:
	var side := _side(dir)
	var push := 0.0
	for o in near_of(s):
		if _apart(s.pos, s.heading() * s.half(), o.pos, o.heading() * o.half()) < 0.25:
			push += signf((s.pos - o.pos).dot(side))
	var to := s.pos + side * signf(push) * 0.06 * DT
	if push != 0.0 and lanes.clear_of(to) and not _bumps(s, to):
		s.off += signf(push) * 0.06 * DT
		s.pos = to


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


## Festgefahren: im Bogen um die stehenden Schiffe herum und weiter vorn zurück auf den Seeweg.
func _go_round(s: Ship) -> void:
	if s.docked or lanes.land_dist(s.pos) < 1.52:
		return  # dicht am Ufer fehlt der Platz zum Drehen
	var blocks := PackedVector2Array()
	for o in near_of(s):
		if o.v < 0.1:
			blocks.append(o.pos)
	var t := s.next if s.back >= 0.0 else s.track
	if not t.closed:
		# Einfache Fahrt: auf neuem Weg zum selben Ziel.
		var other := lanes.detour(s.pos, t.at(t.length), t.dir(t.length), blocks)
		if other != null and other.length < (t.length - s.s) * 2.0 + 2.0:
			other.ports = t.ports
			_swap(s, other)
		return
	var from := t.near(s.pos, t.dir(s.back) if s.back >= 0.0 else s.track.dir(s.s))
	if from < 0.0:
		return
	var dock := t.to_dock(from + s.skip) + s.skip
	for d: float in [0.8, 1.2, 1.8, 2.4, 3.0, dock - 0.3]:
		var at := fposmod(from + d, t.length)
		var q := t.at(at)
		if dock < d + 0.29 or d < 0.2 or lanes.land_dist(q) < 1.55 or near_of(s).any(func(o): return o.pos.distance_to(q) < 0.6):
			continue
		var ride := lanes.detour(s.pos, q, t.dir(at), blocks)
		if ride == null or ride.length > d * 2.0 + 1.0:
			continue
		ride.ports = []
		_swap(s, ride)
		s.next = t
		s.back = at
		return


func _swap(s: Ship, track: Track) -> void:
	var stuck := s.stuck
	_set_track(s, track, 0.0)
	s.stuck = stuck * 0.5


func near_of(s: Ship) -> Array[Ship]:
	var out: Array[Ship] = []
	for o: Ship in ships + guests:
		if o != s and o.pos != Vector2.INF and o.pos.distance_squared_to(s.pos) < 6.0:
			out.append(o)
	return out


## Ein wartendes Schiff o liegt s im Weg: Es rückt zur freien Seite, weg von der Spur von s.
func _ask_aside(s: Ship, o: Ship) -> void:
	if o.track == null or o.docked or o.v > 0.06 or o.aside > 0.0 or (o.port >= 0 and o.track.to_dock(o.s) < 1.1):
		return
	var right := _side(o.track.dir(o.s))
	var way := s.track.at(s.s + 0.5)
	var first := 1.0 if (o.pos - way).dot(right) >= 0.0 else -1.0
	for off: float in [0.42 * first, 0.3 * first, -0.42 * first]:
		if _wet(o, off):
			o.off_to = off
			o.aside = 6.0
			return


## Bleibt das Schiff mit dem Versatz off auf dem nächsten Stück über Wasser?
func _wet(s: Ship, off: float) -> bool:
	if off == 0.0:
		return true
	for d in [0.0, 0.3, 0.6, 0.9, 1.2]:
		var q := s.track.at(s.s + d) + _side(s.track.dir(s.s + d)) * off
		if not lanes.clear_of(q):
			return false
	return true


## Freie Strecke voraus mit dem Versatz off (INF = nichts im Weg): Rumpf gegen Rumpf, jetzt und wo das andere dann ist.
func _room(s: Ship, near: Array[Ship], off: float) -> float:
	var t := s.track
	var stop := LOOK if t.closed else minf(LOOK, t.length - s.s)
	var end := stop
	var mine := s.heading() * s.half()
	# Eigene Stellen voraus, einmal für alle Nachbarn.
	var ats := PackedVector2Array()
	var dirs := PackedVector2Array()
	for o in near:
		var his := o.heading() * o.half()
		var along := s.heading().dot(o.heading())
		if s.stuck > PASS and along < 0.4:
			continue
		if along > 0.4 and s.heading().dot(o.pos - s.pos) <= 0.0:
			continue  # fährt hinterher und passt selbst auf
		var lies := o.v < 0.03 or (o.v < 0.25 and o.clear < 0.4)  # steht oder bremst gerade
		var leads := along > 0.4 and s.heading().dot(o.pos - s.pos) > 0.0
		var now := _apart(s.pos, mine, o.pos, his)
		# Stehen sich zwei gegenseitig im Weg, rückt das wartende nach einer Weile dichter vorbei.
		var gap := GAP + 0.1 * (s.scale + o.scale - 2.0 * SHIP_SCALE) / SHIP_SCALE - 0.06 * smoothstep(3.0, 6.0, s.stuck)
		if leads and not lies and now < gap:
			if end > 0.0:
				s.by = o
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
				ats.append(t.at(s.s + d) + _side(dirs[i]) * lerpf(s.off, off, minf(1.0, d / 1.1)))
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
				s.by = o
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
