extends Node3D
## Seekarte des Archipel-Modus: ein Blick von oben auf alle eigenen Häfen, Seewege und erreichbaren Küsten.
## Ein Druck schickt ein freies Schiff auf einen Seeweg oder zur Überfahrt. Einstieg: open(on_back).
## Regeln und Kosten stehen in a_game.gd, die Wege übers Wasser in a_sealanes.gd; hier ist nur Ansicht.
##
## Je Insel gibt es eine Linie und eine Marke. Weitere mögliche Ecken einer neuen Insel sind kleine Punkte;
## wählt man eine, wandern Linie und Marke dorthin.

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Marks = preload("res://scripts/archipel/a_seamap_marks.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SHADER := preload("res://assets/shaders/sea_route.gdshader")

const FLY_SECONDS := 0.6
## Fast senkrecht: ein Hauch Neigung hält Norden oben.
const DIR := Vector3(0, 1.0, 0.02)
const LINE_Y := BoardView.SEA_H + 0.06
const HALF := 0.3  # halbe Breite des Bandes (Platz für die dickste Linie)
const DASH_SPEED := 0.55

var s  # a_screen.gd
## Wählbare Häfen: {v, island, kind: "route" | "cross", from}
var targets: Array = []
## Gewählte Ziel-Ecke (-1 = keine).
var sel := -1
## Insel -> Ecke, an der gerade Linie und Marke sitzen.
var shown := {}
var marks: Marks
var _on_back := Callable()
var _active := false
var _closing := false
var _fly := 0.0
var _pose := {}
var _goal := {}
var _before := {}
var _lines := {}
var _open_lines := false  # es fehlen noch Linien
var _travel := 0.0
var _trip := {}
var _nav := BoardNav.new()
var _fog_busy := false
var _size := Vector2.ZERO
## Wegsuche im Voraus (prepare): eigener Sucher und Nebenfaden, gefundene Linien samt der Stege, für die sie gelten.
var _finder: Sealanes
var _task := -1
var _stop := false
var _lock := Mutex.new()
var _job := ""
## Neue Bänder je Bild (_sync_lines) und: Abgleich nach einer Überfahrt steht noch aus (_send).
const RIBBONS := 2
var _rebuild_due := false
var _found := {}
var _found_key := ""


func _init(screen) -> void:
	s = screen
	marks = Marks.new()
	marks.map = self


func is_open() -> bool:
	return _active and not _closing


func _me() -> int:
	return s.game.current


func _calm() -> bool:
	return s.instant() or bool(s.settings.get("reduce_motion", false))


# ---------------------------------------------------------------- Öffnen und schließen

## Öffnet die Seekarte des Spielers am Zug; on_back läuft beim Schließen (z. B. zurück zur Leiste).
func open(on_back: Callable) -> void:
	_on_back = on_back
	s.prepare_map()
	if not _active:
		_fly = 0.0
	var view: BoardView = s.view
	_before = {"zoom": view.zoom(), "pan": view.pan(), "yaw": view.yaw(), "focus": view._focus, "goal": view.camera_goal()}
	_active = true
	_closing = false
	_nav.reset()
	sel = -1
	shown = {}
	_take_lines()
	_rebuild_due = false
	rebuild()
	_pose = _goal
	marks.set_kind(s._kind())
	marks.modulate.a = 0.0
	marks.visible = true
	if _calm():
		_fly = 1.0
	_process(0.0)
	Audio.play("ui_confirm")


func close() -> void:
	if not is_open():
		return
	_closing = true
	_end_trip()
	marks.visible = false
	_clear_lines()
	# Entdeckungen bauen das Brett neu auf: die alte Ansicht ausdrücklich zurückholen.
	var view: BoardView = s.view
	view._yaw = _before.yaw
	view.set_focus(_before.focus)
	view.zoom_by(float(_before.zoom) - view.zoom())
	view.set_pan(_before.pan)
	# Mit entdecktem Land wächst die Gesamtansicht: Zoom und Verschiebung so anpassen, dass das Bild gleich bleibt.
	var old: Dictionary = _before.goal
	var now: Dictionary = view.camera_goal()
	if not (old.position as Vector3).is_equal_approx(now.position) or not (old.target as Vector3).is_equal_approx(now.target):
		var ratio: float = (old.position as Vector3).distance_to(old.target) / (now.position as Vector3).distance_to(now.target)
		view.zoom_by(view.zoom() * (ratio - 1.0))
		view.set_pan(view.pan() + old.target - view.camera_goal().target)
	if _calm():
		_fly = 0.0
	_process(0.0)
	if _on_back.is_valid():
		_on_back.call()


# ---------------------------------------------------------------- Ziele

## Gleicht Ziele, Linien und Marken mit dem Spielstand ab; die Auswahl bleibt, wenn es sie noch gibt.
func rebuild() -> void:
	_collect()
	if target(sel).is_empty():
		sel = _first_choice()
	_goal = _fit()
	_sync_lines()
	_show_hints()
	marks.refresh()


func _collect() -> void:
	var g: AGame = s.game
	var p := _me()
	targets = []
	for island in g.players[p].routes:
		var r: Dictionary = g.players[p].routes[island]
		if int(r.home_v) >= 0 and int(r.far_v) >= 0:
			targets.append({"v": int(r.far_v), "island": int(island), "kind": "route", "from": int(r.home_v)})
	var cross: Dictionary = g.cross_targets(p)
	for v in cross:
		targets.append({"v": int(v), "island": int(g.board.vertex_island[v]), "kind": "cross", "from": int(cross[v])})
	var keep := {}
	for t in targets:
		if int(shown.get(t.island, -1)) == int(t.v):
			keep[t.island] = t.v
	shown = keep
	for t in targets:
		if not shown.has(t.island):
			shown[t.island] = _best_corner(int(t.island))


func target(v: int) -> Dictionary:
	for t in targets:
		if int(t.v) == v:
			return t
	return {}


## Beste Ecke einer Insel: die ertragreichsten Felder, bei Gleichstand die kürzere Fahrt.
func _best_corner(island: int) -> int:
	var g: AGame = s.game
	var best := -1
	var best_score := -INF
	for t in targets:
		if int(t.island) != island:
			continue
		var score := -0.1 * g.board.sea_between(int(t.from), int(t.v))
		for hi in g.board.land_hexes_of_vertex(int(t.v)):
			var n := int(g.board.hexes[hi].number)
			if g.board.hex_res(hi) >= 0 and n > 0:
				score += 6 - absi(7 - n)
		if score > best_score:
			best_score = score
			best = int(t.v)
	return best


## Erste Auswahl: was gerade geht, sonst der Seeweg mit den meisten wartenden Gütern.
func _first_choice() -> int:
	var best := -1
	var best_score := -INF
	for t in targets:
		if int(shown[t.island]) != int(t.v):
			continue
		var score := float(waiting(int(t.island))) - (50.0 if blocked(t) else 0.0)
		if t.kind == "cross":
			score += 10.0 - 0.1 * s.game.board.sea_between(int(t.from), int(t.v))
		if score > best_score:
			best_score = score
			best = int(t.v)
	return best


func waiting(island: int) -> int:
	return AGame.total(s.game.players[_me()].depots.get(island, AGame.empty()))


## So viele Rohstoffe bringen die Schiffe dieses Seewegs bei der nächsten Ankunft zusätzlich: je Segel und, wenn
## Proviant an Bord ist, je Schiff.
func extra(island: int) -> int:
	var rules: Dictionary = s.game.rules
	var bread: int = ships_on(island) * int(rules.get("provision_bonus", 1)) if s.game.players[_me()].get("provisioned", false) else 0
	return sails_on(island) * int(rules.get("sail_yield", 0)) + bread


func ships_on(island: int) -> int:
	var routes: Dictionary = s.game.players[_me()].routes
	return int(routes[island].ships) if routes.has(island) else 0


func free_ships() -> int:
	return int(s.game.players[_me()].ships_free)


func blocked(t: Dictionary) -> bool:
	if t.kind == "route":
		return free_ships() <= 0
	return not s.game.can_cross(_me(), int(t.from), int(t.v))


func color() -> Color:
	return s.color_of(_me())


## Liegeplatz eines Hafens auf dem Wasser (Ende der Linie und Platz der Marke).
func berth(v: int) -> Vector3:
	var at: Vector2 = s.extras.lanes.berth(v)
	return Vector3(at.x, LINE_Y, at.y)


func px(pos: Vector3) -> Vector2:
	return s._world_px(pos)


# ---------------------------------------------------------------- Kamera

## Kamera senkrecht über allen eigenen Häfen und Zielen; die Heimatinsel ist immer dabei.
func _fit() -> Dictionary:
	var g: AGame = s.game
	var pts := PackedVector3Array()
	for hi in g.board.islands[g.players[_me()].home].hexes:
		var h: Vector2 = g.board.hexes[hi].pos
		pts.append(Vector3(h.x, 0.2, h.y))
	for v in g.harbors_of(_me()):
		pts.append(berth(v))
	for t in targets:
		pts.append(berth(int(t.v)))
		pts.append(s.extras.vertex_pos(int(t.v)))
	_size = s.get_viewport().get_visible_rect().size
	var m: Array = s.view.fit_margins
	var rect := Rect2(m[0], m[1], _size.x - m[0] - m[2], _size.y - m[1] - m[3]).grow(-Marks.BIG * UITheme.text_scale - 6.0)
	# Auch Protokoll und Zieltafel oben rechts bleiben frei: Kein Ziel liegt samt seiner Marke darunter.
	var blocks := BoardView.block_rects(s.view.fit_blocks, _size).map(func(b): return (b as Rect2).grow(Marks.BIG * UITheme.text_scale + 6.0))
	return BoardView.fit_view_free({"points": pts, "hexes": [], "signs": PackedVector3Array()}, DIR, BoardView.CAMERA_FOV, _size, rect, blocks)


## Weltmaß eines Bildpunkts in der Kartenansicht (für gleich dicke Linien bei jedem Ausschnitt).
func _unit() -> float:
	var d := (_goal.position as Vector3).distance_to(_goal.target)
	return 2.0 * d * tan(deg_to_rad(BoardView.CAMERA_FOV) * 0.5) / _size.y


func _process(delta: float) -> void:
	if not _active:
		return
	# Beim Schließen übernimmt die Feld-Ansicht die Kamera, sobald sie gebraucht wird.
	if _closing and s._field_hex >= 0:
		_active = false
		return
	_fly = move_toward(_fly, 0.0 if _closing else 1.0, delta / FLY_SECONDS)
	if _closing and _fly <= 0.0:
		_active = false
		var end: Dictionary = s.view.camera_goal()
		s.view._cam_pos = end.position
		s.view._cam_target = end.target
		s.view.cam_override = {}
		return
	if not _closing and _size != s.get_viewport().get_visible_rect().size:
		_goal = _fit()
		_sync_lines()
	var k := 1.0 if _calm() else 1.0 - exp(-delta * 6.0)
	_pose = {"position": (_pose.position as Vector3).lerp(_goal.position, k), "target": (_pose.target as Vector3).lerp(_goal.target, k)}
	s.view.cam_override = _between(s.view.camera_goal(), _pose, smoothstep(0.0, 1.0, _fly))
	if _closing:
		return
	marks.modulate.a = smoothstep(0.6, 1.0, _fly)
	if not _calm():
		_travel += delta * DASH_SPEED
	# Nach einer Entdeckung löst sich der Nebel erst auf: danach die Deckung der Linien neu bestimmen.
	if _rebuild_due:
		_rebuild_due = false
		rebuild()
	elif _open_lines:
		_fill_lines()
	var busy: bool = s.extras.fog._blend < 1.0
	if _fog_busy and not busy:
		_clear_lines()
		_sync_lines()
	_fog_busy = busy
	for key in _lines:
		var line: MeshInstance3D = _lines[key]
		line.visible = marks.modulate.a > 0.0
		line.material_override.set_shader_parameter("travel", _travel)
	_move_trip(delta)


## Zwischen zwei Kamerastellungen: Höhe, Drehung und Abstand getrennt, damit die Fahrt ein Bogen wird.
static func _between(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	if f <= 0.0:
		return {"position": a.position, "target": a.target}
	if f >= 1.0:
		return b
	var da: Vector3 = a.position - a.target
	var db: Vector3 = b.position - b.target
	var rise := lerpf(asin(da.normalized().y), asin(db.normalized().y), f)
	var turn := lerp_angle(atan2(da.x, da.z), atan2(db.x, db.z), f)
	var at: Vector3 = (a.target as Vector3).lerp(b.target, f)
	var dir := Vector3(sin(turn) * cos(rise), sin(rise), cos(turn) * cos(rise))
	return {"position": at + dir * lerpf(da.length(), db.length(), f), "target": at}


# ---------------------------------------------------------------- Linien

## Sucht die Linien schon im Nebenfaden, sobald der eigene Zug beginnt: Je Linie dauert das rund 15 ms, beim Öffnen
## würde das Bild sonst kurz stehen. Was beim Öffnen noch fehlt, sucht _sync_lines() wie sonst auch.
func prepare() -> void:
	if not is_open():
		_search()


## Startet die Suche der fehlenden Linien im Nebenfaden, falls nicht schon eine läuft.
func _search() -> void:
	var fleet = s.extras.fleet
	if s.instant() or not fleet.threaded:
		return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_wait()
	var key := Sealanes.pier_key(fleet._order.piers, fleet._order.port)
	_collect()
	# Zuerst die Ecken, die sich gleich zeigen.
	var first := targets.filter(func(t): return int(shown[t.island]) == int(t.v))
	var pairs: Array = (first + targets.filter(func(t): return not first.has(t))).map(func(t): return [int(t.from), int(t.v)])
	var job := "%s%s" % [key, pairs]
	if job == _job or pairs.is_empty():
		return
	_job = job
	if _finder == null:
		_finder = Sealanes.new()
		_finder.setup(s.game.board)
		_finder.blocks = fleet.lanes.blocks.duplicate()
	_found = {}
	_found_key = key
	var piers: Array = fleet._order.piers.duplicate()
	var port: bool = fleet._order.port
	_stop = false
	_task = WorkerThreadPool.add_task(func():
		_finder.set_piers(piers, port)
		for pair: Array in pairs:
			if _stop:
				return
			var pts := _finder.line(pair[0], pair[1])
			_lock.lock()
			_found["%d_%d" % pair] = pts
			_lock.unlock())


## Zeichnet nach, was beim Öffnen oder nach einer Überfahrt noch fehlt, ohne dass das Bild steht: Gesucht wird im
## Nebenfaden, je Bild kommen höchstens RIBBONS neue Bänder dazu. Nur wenn der Nebenfaden nichts Passendes liefert
## (andere Stege als erwartet), sucht wie früher der Hauptfaden, eine Linie je Bild.
func _fill_lines() -> void:
	if s.instant() or not s.extras.fleet.threaded:
		_sync_lines(1)
		return
	_search()
	var running := _task >= 0 and not WorkerThreadPool.is_task_completed(_task)
	_take_lines()
	_sync_lines(0 if running else 1)


func _take_lines() -> void:
	_lock.lock()
	s.extras.lanes.learn(_found_key, _found)
	_lock.unlock()


func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_stop = true
	_wait()


func _clear_lines() -> void:
	for key in _lines:
		_lines[key].queue_free()
	_lines = {}


## searches = so viele neue Wegsuchen dürfen es jetzt sein; der Rest folgt in _process(), eine je Bild.
func _sync_lines(searches := 0) -> void:
	var want := {}
	var unit := _unit()
	for t in targets:
		if int(shown[t.island]) == int(t.v):
			want["%d_%d" % [t.from, t.v]] = t
	for key in _lines.keys():
		if not want.has(key):
			_lines[key].queue_free()
			_lines.erase(key)
	_open_lines = false
	var fresh := 0
	var order: Array = want.keys()
	order.sort_custom(func(a, b): return int(want[a].v) == sel and int(want[b].v) != sel)
	for key in order:
		var t: Dictionary = want[key]
		if not _lines.has(key):
			if not s.instant() and s.extras.fleet.threaded and not s.extras.lanes.knows(int(t.from), int(t.v)):
				if searches <= 0:
					_open_lines = true
					continue
				searches -= 1
			# Ein Band zu bauen kostet einige Millisekunden: die gewählte Linie sofort, der Rest in den nächsten Bildern.
			if fresh >= RIBBONS and not s.instant():
				_open_lines = true
				continue
			fresh += 1
			var mesh := _ribbon(s.extras.lanes.line(int(t.from), int(t.v)))
			if mesh == null:
				continue
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = ShaderMaterial.new()
			node.material_override.shader = SHADER
			add_child(node)
			_lines[key] = node
		var m: ShaderMaterial = _lines[key].material_override
		var chosen := int(t.v) == sel
		var route: bool = t.kind == "route"
		var c: Color = color() if chosen or route else UITheme.PARCHMENT
		c.a = 1.0 if chosen else (0.85 if route else 0.75)
		m.render_priority = -2 if chosen else -3  # beide unter dem Nebel (-1)
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("radius", (3.6 if chosen else 1.9) * unit)
		m.set_shader_parameter("rim", (1.6 if chosen else 0.9) * unit)
		m.set_shader_parameter("period", (28.0 if chosen else 22.0) * unit)
		m.set_shader_parameter("dash", 0.0 if route else 1.0)
		m.set_shader_parameter("shine_tint", UITheme.WOOD if c.get_luminance() > 0.6 else UITheme.PARCHMENT)
		m.set_shader_parameter("shine", 1.0 if route and chosen else 0.0)


## Flaches Band entlang des Schiffswegs; im Nebel durchsichtig, damit der Bogen um verdecktes Land nichts verrät.
func _ribbon(pts: PackedVector2Array) -> ArrayMesh:
	if pts.size() < 2:
		return null
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var run := 0.0
	for i in pts.size():
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var side := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
		var clear := 1.0 - smoothstep(0.2, 0.6, s.extras.fog.density(pts[i]))
		for e in [-HALF, HALF]:
			var q: Vector2 = pts[i] + side * e
			verts.append(Vector3(q.x, LINE_Y, q.y))
			uvs.append(Vector2(run, e))
			cols.append(Color(1, 1, 1, clear))
		if i > 0:
			var n := i * 2
			idx.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# ---------------------------------------------------------------- Abfahrt

## Das losgeschickte Schiff fährt einmal sichtbar vom Hafen zum Ziel; so lange bleibt das Schiff verborgen, das
## a_fleet.gd auf dem Seeweg schon fahren lässt.
func _start_trip(t: Dictionary, pts: PackedVector2Array) -> void:
	_end_trip()
	# Die gezeichnete Linie, ohne die Enden direkt an den Stegen. Eine Rundfahrt zu suchen dauerte hier zu lange.
	if _calm() or pts.size() < 10:
		return
	var path := Curve2D.new()
	for p in pts.slice(3, -3):
		path.add_point(p)
	var ship := Models.ship(color())
	ship.scale = Vector3.ONE * AFleet.SHIP_SCALE * 1.25  # von oben gut zu sehen
	add_child(ship)
	s.extras.fleet.veiled = Vector2i(_me(), int(t.island))
	_trip = {"node": ship, "path": path, "at": 0.0, "secs": clampf(path.get_baked_length() * 0.4, 1.6, 4.0)}
	_move_trip(0.0)


func _move_trip(delta: float) -> void:
	if _trip.is_empty():
		return
	_trip.at += delta * Tempo.rate() / float(_trip.secs)
	if _trip.at >= 1.0:
		_end_trip()
		return
	var path: Curve2D = _trip.path
	var length := path.get_baked_length()
	var d := smoothstep(0.0, 1.0, float(_trip.at)) * length
	var at := path.sample_baked(d)
	var dir := path.sample_baked(minf(length, d + 0.15)) - path.sample_baked(maxf(0.0, d - 0.15))
	_trip.node.position = Vector3(at.x, LINE_Y, at.y)
	_trip.node.rotation.y = atan2(dir.x, dir.y)


func _end_trip() -> void:
	if _trip.is_empty():
		return
	_trip.node.queue_free()
	s.extras.fleet.veiled = Vector2i(-1, -1)
	_trip = {}


# ---------------------------------------------------------------- Eingabe

func handle(cmd: StringName, device: int) -> void:
	if BoardNav.is_dir(cmd):
		var ids: Array = targets.map(func(t): return int(t.v))
		select(_nav.step(self, "", ids, sel, device, InputRouter.nav_vector(device, cmd)))
		return
	match cmd:
		&"lb":
			_cycle(-1)
		&"rb":
			_cycle(1)
		&"accept":
			_send()
		&"x", &"y", &"lt":
			_press_button(cmd)
		&"back":
			close()


func select(v: int) -> void:
	var t := target(v)
	if t.is_empty() or v == sel:
		return
	sel = v
	shown[t.island] = v
	_sync_lines()
	_show_hints()
	marks.refresh()


func _spot(v: int) -> Vector2:
	return s.game.board.vertices[v].pos


## Sprung in Richtung dir (Schnittstelle wie BoardView.step_selection, für BoardNav). Liegt dort nichts, geht es
## zum nächsten Ziel, das man mit Richtungen sonst nie erreicht.
func step_selection(_kind: String, ids: Array, current: int, dir: Vector2) -> int:
	if ids.is_empty():
		return current
	if not ids.has(current):
		return ids[0]
	var next := _ahead(ids, current, dir)
	if next != current:
		return next
	var seen := {current: true}
	var todo: Array = [current]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for d in BoardNav.DIRS.values():
			var n := _ahead(ids, at, d)
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	var best_d := INF
	for id in ids:
		var d := _spot(id).distance_to(_spot(current))
		if not seen.has(id) and d < best_d:
			best_d = d
			next = id
	return next


func _ahead(ids: Array, from: int, dir: Vector2) -> int:
	var best := from
	var best_score := INF
	for id in ids:
		var v := _spot(id) - _spot(from)
		if id == from or v.length() < 0.001:
			continue
		var ang := absf(v.angle_to(dir))
		if ang > BoardView.NAV_CONE:
			continue
		var score := v.length() * (1.0 + BoardView.NAV_ANGLE_WEIGHT * ang * ang)
		if score < best_score:
			best_score = score
			best = id
	return best


## Schultertasten: von Insel zu Insel, im Uhrzeigersinn um die Heimat.
func _cycle(step: int) -> void:
	var order: Array = shown.values()
	if order.is_empty():
		return
	var c: Vector3 = s.home_center(_me())
	var mid := Vector2(c.x, c.z)
	order.sort_custom(func(a, b): return (_spot(a) - mid).angle() < (_spot(b) - mid).angle())
	select(order[posmod(order.find(sel) + step, order.size())])


func _send() -> void:
	var t := target(sel)
	if t.is_empty() or blocked(t):
		Audio.play("not_allowed")
		marks.refuse()
		return
	var g: AGame = s.game
	# Vor dem Abgleich: Danach kennt die Wegsuche einen Steg mehr und finge von vorn an.
	var way: PackedVector2Array = s.extras.lanes.line(int(t.from), int(t.v))
	if t.kind == "route":
		g.assign_ship(_me(), int(t.island))
		Audio.play("ui_confirm")
	else:
		g.cross(_me(), int(t.from), int(t.v))
	s._refresh()
	# Eine Entdeckung baut das Brett neu auf: Die Ziele stimmen sofort, Kamera, Linien und Marken folgen im nächsten Bild.
	if s.instant():
		rebuild()
	else:
		_collect()
		if target(sel).is_empty():
			sel = _first_choice()
		_rebuild_due = true
	if t.kind == "cross":  # ein Schiff auf einem Seeweg legt erst am Zugende ab
		_start_trip(t, way)


func sails_on(island: int) -> int:
	var routes: Dictionary = s.game.players[_me()].routes
	return int(routes[island].get("sails", 0)) if routes.has(island) else 0


## Seeweg, dessen Schiff das nächste Segel bekommt: der gewählte, sonst der erste, dem eines fehlt; -1 = keiner.
func sail_route() -> int:
	var islands: Array = s.game.players[_me()].routes.keys()
	islands.sort()
	islands.push_front(int(target(sel).get("island", -1)))
	for island in islands:
		if ["", "cloth"].has(s.game.sail_block(_me(), island)):
			return island
	return -1


## Zustand eines Knopfs: Kosten, ob er gerade geht, ob er schon benutzt ist und ob er eine Bauaktion braucht.
func button_state(cmd: StringName) -> Dictionary:
	var g: AGame = s.game
	if cmd == &"y":
		var bread := AGame.empty()
		bread[AGame.BREAD] = 1
		return {"cost": bread, "can": g.can_provision(_me()), "used": g.provision_block(_me()) == "used", "builds": false}
	if cmd == &"lt":
		var cloth := AGame.empty()
		cloth[AGame.CLOTH] = 1
		var island := sail_route()
		return {"cost": cloth, "can": g.sail_block(_me(), island) == "", "used": island < 0, "builds": false}
	return {"cost": g.cost_of("ship"), "can": g.can_buy_ship(_me()), "used": false, "builds": true}


func _press_button(cmd: StringName) -> void:
	var ok := false
	match cmd:
		&"y":
			ok = s.game.provision(_me())
		&"lt":
			ok = s.game.set_sail(_me(), sail_route())
		_:
			ok = s.game.buy_ship(_me())
	if not ok:
		Audio.play("not_allowed")
		return
	marks.press(cmd)
	s._refresh()
	rebuild()


## Maus: wählt Marke, Punkt oder Linie unter dem Zeiger und liefert den Befehl für den Klick ("" = nichts).
func hover(pos: Vector2) -> StringName:
	marks.hovered = marks.button_at(pos)
	if marks.hovered != &"":
		return marks.hovered
	var best := -1
	var best_d := INF
	for t in targets:
		var d := px(s.extras.vertex_pos(int(t.v))).distance_to(pos)
		if int(shown[t.island]) == int(t.v):
			d = minf(d, px(berth(int(t.v))).distance_to(pos) - marks.radius(t))
		if d < 16.0 and d < best_d:
			best_d = d
			best = int(t.v)
	if best < 0:
		best_d = 14.0
		for t in targets:
			if int(shown[t.island]) != int(t.v):
				continue
			var pts: PackedVector2Array = s.extras.lanes.line(int(t.from), int(t.v))
			for i in range(0, pts.size(), 2):
				var d := px(Vector3(pts[i].x, LINE_Y, pts[i].y)).distance_to(pos)
				if d < best_d and s.extras.fog.density(pts[i]) < 0.5:
					best_d = d
					best = int(t.v)
	if best < 0:
		return &""
	select(best)
	return &"accept"


func _show_hints() -> void:
	var t := target(sel)
	var text := "B: zurück"
	if not t.is_empty():
		text = "A: Schiff einsetzen · LB/RB: Hafen · B: zurück" if t.kind == "route" else "A: Überfahrt · LB/RB: Hafen · B: zurück"
	s.hud.set_hints(s._kind(), text)
