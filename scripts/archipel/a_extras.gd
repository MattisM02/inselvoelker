extends Node3D
## Alles, was der Archipel-Modus zusätzlich auf der Karte zeigt: Gebäude in den Bauplätzen, Häfen,
## pendelnde Schiffe, Handelsposten, Monumente, Bauplatz-Sockel der Feld-Ansicht und die Nebelbank (a_fog.gd).
## Steht neben der Brett-Ansicht (board_view.gd) in derselben Welt.

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const ASealanes = preload("res://scripts/archipel/a_sealanes.gd")
const AFog = preload("res://scripts/archipel/a_fog.gd")

## Abstand der sechs äußeren Bauplätze von der Feldmitte und Lage des mittleren Platzes.
const SLOT_R := 0.6
const CENTER_OFF := Vector2(0.0, -0.24)
const BUILDING_SCALE := 1.55
const SHIP_SCALE := 1.7
## Sekunden für eine Fahrt hin und zurück: mindestens, und je Längeneinheit des Seewegs.
const SHIP_PERIOD := 9.0
const SHIP_SECONDS := 1.3
const SHIP_Y := BoardView.SEA_H + 0.02

var _game: AGame
var _colors: Array = []
var _nodes := {}
var _ships: Array = []
var _pads: Node3D
var _pads_hex := -1
var _ghost: Node3D
var _ghost_base := Vector3.ZERO
var _ring: MeshInstance3D
var fog: AFog
var lanes: ASealanes
## Brett-Ansicht: unter ihren Würfeln weicht der Nebel zurück.
var view: BoardView
var _time := 0.0
var reduced := false


func setup(g: AGame, colors: Array) -> void:
	_game = g
	_colors = colors
	lanes = ASealanes.new()
	lanes.setup(g.board)
	fog = AFog.new()
	fog.setup(g.board)
	add_child(fog)


## Mitte eines Bauplatzes in der Welt.
func slot_pos(hi: int, s: int) -> Vector3:
	var h: Dictionary = _game.board.hexes[hi]
	var off := CENTER_OFF
	if s < 6:
		var v: int = h.vertices[s]
		var dir := Vector2.from_angle(deg_to_rad(60.0 * s - 30.0))
		if v >= 0:
			dir = (_game.board.vertices[v].pos - h.pos).normalized()
		off = dir * SLOT_R
	var y := BoardView.TILE_H + BoardView.relief(str(h.terrain) if h.terrain != "market" else "desert", off.x, off.y, int(h.number) > 0)
	return Vector3(h.pos.x + off.x, y, h.pos.y + off.y)


func vertex_pos(vi: int) -> Vector3:
	var p: Vector2 = _game.board.vertices[vi].pos
	return Vector3(p.x, BoardView.TILE_H, p.y)


## Platz des Monuments: hinten auf dem mittleren Feld der Heimatinsel.
func monument_pos(p: int) -> Vector3:
	var isl: Dictionary = _game.board.islands[_game.players[p].home]
	var hi: int = _game.board.hex_at.get(isl.anchor, isl.hexes[0])
	var h: Dictionary = _game.board.hexes[hi]
	return Vector3(h.pos.x, BoardView.TILE_H + 0.05, h.pos.y - 0.45)


## Gleicht alle Zusatz-Figuren mit dem Spielstand ab (nur Geändertes wird gebaut oder entfernt).
func sync() -> void:
	var want := {}
	var g := _game
	for hi in g.slots.size():
		if not g.visible.has(hi):
			continue
		for s in g.slots[hi].size():
			var b = g.slots[hi][s]
			if b != null:
				want["b%d_%d_%d_%s_%d_%d" % [hi, s, b.owner, b.kind, b.level, b.ware]] = ["building", hi, s, b]
	for vi in g.harbor.size():
		if g.harbor[vi] and g.village[vi] >= 0:
			want["h%d_%d" % [vi, g.village[vi]]] = ["harbor", vi, g.village[vi]]
	for p in g.players.size():
		want["m%d_%d" % [p, g.players[p].monument]] = ["monument", p]
		for island in g.players[p].posts:
			want["p%d_%d" % [p, island]] = ["post", p, island]
	for key in _nodes.keys():
		if not want.has(key):
			_nodes[key].queue_free()
			_nodes.erase(key)
	for key in want:
		if _nodes.has(key):
			continue
		var d: Array = want[key]
		var node: Node3D
		match d[0]:
			"building":
				var b: Dictionary = d[3]
				var col: Color = _colors[b.owner]
				node = Models.prod_building(b.ware, b.level, col) if b.kind == "prod" else Models.workshop(b.ware, b.level, col)
				node.scale *= BUILDING_SCALE
				node.position = slot_pos(d[1], d[2])
				node.rotation.y = -0.25
			"harbor":
				node = Models.harbor(_colors[d[2]])
				var dir := lanes.sea_dir(d[1])
				node.position = vertex_pos(d[1]) + Vector3(dir.x, 0, dir.y) * 0.22 + Vector3(0, -0.1, 0)
				node.rotation.y = atan2(dir.x, dir.y)
				node.scale = Vector3.ONE * 1.25
			"monument":
				var p: int = d[1]
				node = Models.monument(str(g.players[p].people), int(g.players[p].monument), _colors[p])
				node.position = monument_pos(p)
				node.scale = Vector3.ONE * 1.7
			"post":
				node = Models.post(_colors[d[1]])
				var verts := g.island_vertices(d[2])
				var coast: Array = []
				for v in verts:
					if g.board.vertices[v].coastal and g.village[v] < 0:
						coast.append(v)
				var v2: int = coast[(int(d[1]) * 5 + 2) % coast.size()] if not coast.is_empty() else verts[0]
				node.position = vertex_pos(v2) + Vector3(0, 0.02, 0)
				node.scale = Vector3.ONE * 1.6
		if node != null:
			add_child(node)
			_nodes[key] = node
			if not reduced and is_inside_tree():
				# Neues kurz aufploppen lassen.
				var target := node.scale
				node.scale = target * 0.2
				var tw := create_tween()
				tw.set_speed_scale(Tempo.rate())
				tw.tween_property(node, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fog.sync(_game.visible)  # vor den Schiffen: sie fragen die Nebeldichte ab
	_sync_ships()


func _sync_ships() -> void:
	var g := _game
	var piers: Array = []
	for vi in g.harbor.size():
		if g.harbor[vi] and g.village[vi] >= 0:
			piers.append(vi)
	lanes.set_piers(piers, g.port_visible())
	var want: Array = []
	for p in g.players.size():
		var pl: Dictionary = g.players[p]
		for island in pl.routes:
			var r: Dictionary = pl.routes[island]
			if int(r.home_v) < 0 or int(r.far_v) < 0:
				continue
			for i in int(r.ships):
				want.append({"player": p, "path": lanes.route(r.home_v, r.far_v, i), "phase": float(i) / maxf(1.0, float(r.ships)) + 0.13 * p, "island": island})
		var homes := g.harbors_of(p)
		if not homes.is_empty():
			for at in lanes.spots(homes[0], int(pl.ships_free)):
				want.append({"player": p, "path": null, "at": at, "phase": 0.0, "island": -1})
	while _ships.size() > want.size():
		_ships.pop_back().node.queue_free()
	for i in want.size():
		if i >= _ships.size():
			var node := Models.ship(_colors[want[i].player])
			node.scale = Vector3.ONE * SHIP_SCALE
			add_child(node)
			_ships.append({"node": node, "player": -1})
		var s: Dictionary = _ships[i]
		if s.player != want[i].player:
			var old: Node3D = s.node
			var pos := old.position
			old.queue_free()
			s.node = Models.ship(_colors[want[i].player])
			s.node.scale = Vector3.ONE * SHIP_SCALE
			s.node.position = pos
			s["aimed"] = false
			add_child(s.node)
		s.merge(want[i], true)
	_move_ships()


func _process(delta: float) -> void:
	_time += delta
	if fog != null:
		fog.reduced = reduced
		fog.advance(delta * Tempo.rate(), view.dice_spot() if view != null else Vector4.ZERO)
	_move_ships(delta)
	if _ghost != null:
		_ghost.position = _ghost_base + Vector3(0, 0.05 + (0.0 if reduced else sin(_time * 3.0) * 0.025), 0)
	if _ring != null and not reduced:
		_ring.scale = Vector3.ONE * (1.0 + sin(_time * 4.0) * 0.06)


## Schiffe pendeln auf ihrem Seeweg, den Bug in Fahrtrichtung, und wenden während der Liegezeit am Steg.
func _move_ships(delta := 0.0) -> void:
	for s in _ships:
		var node: Node3D = s.node
		if s.path == null or (s.path as Curve2D).point_count < 2:
			# Freies Schiff am Hafen (oder kein Weg übers Wasser): liegt ruhig da.
			node.visible = s.path == null
			if node.visible:
				node.position = Vector3(s.at.x, SHIP_Y + sin(_time * 1.3 + s.at.x) * 0.012, s.at.y)
			continue
		var path: Curve2D = s.path
		var length := path.get_baked_length()
		var t := fposmod(_time / maxf(SHIP_PERIOD, length * SHIP_SECONDS) + float(s.phase), 1.0)
		if reduced or _game.route_blocked(s.player, s.island):
			t = 0.0
		# Hin und zurück, an den Enden kurz liegen bleiben; die Wende beginnt gleich nach der Ankunft.
		var u := smoothstep(0.06, 0.44, t) if t < 0.5 else 1.0 - smoothstep(0.56, 0.94, t)
		var out := fposmod(t + 0.06, 1.0) < 0.5
		var at := path.sample_baked(u * length)
		var a := path.sample_baked(maxf(0.0, u * length - 0.15))
		var dir := path.sample_baked(minf(length, u * length + 0.15)) - a
		if not out:
			dir = -dir
		# Im Nebel taucht das Schiff unter: sein Weg um verdecktes Land verrät nichts.
		var mist := smoothstep(0.25, 0.8, fog.density(at))
		node.visible = mist < 1.0
		node.position = Vector3(at.x, SHIP_Y - 0.6 * mist + sin(_time * 1.6 + float(s.phase) * 6.0) * 0.012, at.y)
		var yaw := atan2(dir.x, dir.y)
		node.rotation.y = yaw if not s.get("aimed", false) else lerp_angle(node.rotation.y, yaw, 1.0 - exp(-delta * 4.0))
		s["aimed"] = true


## Feld-Ansicht: zeigt die sieben Bauplätze eines Felds als Sockel (hi = -1 blendet sie aus).
func show_pads(hi: int, player := -1) -> void:
	if _pads != null:
		_pads.queue_free()
		_pads = null
	_ghost = null
	_ring = null
	_pads_hex = hi
	if hi < 0:
		return
	_pads = Node3D.new()
	add_child(_pads)
	for s in _game.slots[hi].size():
		var free: bool = _game.slots[hi][s] == null and (player < 0 or _game.slot_allowed(player, hi, s))
		var pad := Models.slot_pad(free)
		pad.position = slot_pos(hi, s) - Vector3(0, 0.004, 0)
		_pads.add_child(pad)


## Feld-Ansicht: markiert Bauplatz s mit einem goldenen Ring und zeigt darauf die Vorschau des Gebäudes.
func select_pad(hi: int, s: int, ghost: Node3D) -> void:
	if _pads == null:
		show_pads(hi)
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var pos := slot_pos(hi, s)
	if _ring == null:
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.2
		torus.outer_radius = 0.25
		torus.rings = 20
		torus.ring_segments = 6
		_ring.mesh = torus
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#cfae62")
		m.emission_enabled = true
		m.emission = Color("#cfae62")
		m.emission_energy_multiplier = 0.6
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pads.add_child(_ring)
	_ring.position = pos + Vector3(0, 0.03, 0)
	if ghost == null:
		return
	_ghost = ghost
	_ghost.scale *= BUILDING_SCALE
	# Steht dort schon ein Gebäude (Ausbau), schwebt die Vorschau darüber.
	_ghost_base = pos + Vector3(0, 0.5 if _game.slots[hi][s] != null else 0.0, 0)
	_ghost.position = _ghost_base
	_ghost.rotation.y = -0.25
	_pads.add_child(_ghost)
