extends Node3D
## Alles, was der Archipel-Modus zusätzlich auf der Karte zeigt: Gebäude in den Bauplätzen, Häfen,
## Schiffe (a_fleet.gd), Handelsposten, Monumente, Bauplatz-Sockel der Feld-Ansicht und die Nebelbank (a_fog.gd).
## Steht neben der Brett-Ansicht (board_view.gd) in derselben Welt.

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Fx = preload("res://scripts/view/fx.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Bauten = preload("res://scripts/archipel/a_bauten.gd")
const Leben = preload("res://scripts/archipel/a_bauten_leben.gd")
const ASealanes = preload("res://scripts/archipel/a_sealanes.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const ShipSounds = preload("res://scripts/view/ship_sounds.gd")
const AFog = preload("res://scripts/archipel/a_fog.gd")
const AMonumentSite = preload("res://scripts/archipel/a_monument_site.gd")

## Lage der sieben Bauplätze um die Feldmitte (x rechts, z zur Kamera): Platz 0 bis 5 gehört zur
## Feldecke gleicher Nummer (im Uhrzeigersinn ab hinten rechts), Platz 6 ist die Mitte. Der Bogen
## lässt den Zahlenchip vorn frei, auch wenn alle sieben Plätze bebaut sind.
const SLOTS: Array[Vector2] = [Vector2(0.5, -0.36), Vector2(0.63, 0.1), Vector2(0.47, 0.5), Vector2(-0.47, 0.5),
	Vector2(-0.63, 0.1), Vector2(-0.5, -0.36), Vector2(0.0, -0.32)]
const BUILDING_SCALE := 1.55

var _game: AGame
var _colors: Array = []
var _nodes := {}
var _pads: Node3D
var _pads_hex := -1
var _ghost: Node3D
var _ghost_base := Vector3.ZERO
var _ring: MeshInstance3D
var fog: AFog
var fleet: AFleet
var sounds: ShipSounds
## Seewege und Richtungen an der Küste (gehört der Flotte).
var lanes: ASealanes
## Monumente und ihre Baustellen (a_monument_site.gd).
var sites: AMonumentSite
## Brett-Ansicht: unter ihren Würfeln weicht der Nebel zurück.
var view: BoardView
var _time := 0.0
var reduced := false
var _calm := false


func setup(g: AGame, colors: Array) -> void:
	_game = g
	_colors = colors
	fleet = AFleet.new()
	fleet.setup(g, colors)
	lanes = fleet.lanes
	add_child(fleet)
	sounds = ShipSounds.new()
	add_child(sounds)
	fleet.moored.connect(func(kind: String, s: AFleet.Ship): sounds.hit(kind, Vector3(s.pos.x, AFleet.WATER_Y, s.pos.y), s.num < 0))
	sites = AMonumentSite.new()
	sites.setup(g, colors)
	add_child(sites)
	fog = AFog.new()
	fog.setup(g.board)
	add_child(fog)


## Mitte eines Bauplatzes in der Welt.
func slot_pos(hi: int, s: int) -> Vector3:
	var h: Dictionary = _game.board.hexes[hi]
	var off: Vector2 = SLOTS[s]
	var y := BoardView.TILE_H + BoardView.relief(str(h.terrain) if h.terrain != "market" else "desert", off.x, off.y, int(h.number) > 0)
	return Vector3(h.pos.x + off.x, y, h.pos.y + off.y)


func vertex_pos(vi: int) -> Vector3:
	var p: Vector2 = _game.board.vertices[vi].pos
	return Vector3(p.x, BoardView.TILE_H, p.y)


## Platz des Monuments: feste Landzunge an der Nordküste der Heimatinsel.
func monument_pos(p: int) -> Vector3:
	return sites.pos(p)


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
				node = Bauten.ertrag(b.ware, b.level, col) if b.kind == "prod" else Bauten.werkstatt(b.ware, b.level, col)
				node.scale *= BUILDING_SCALE
				node.position = slot_pos(d[1], d[2])
				node.rotation.y = -0.25
			"harbor":
				node = Bauten.hafen(_colors[d[2]])
				var dir := lanes.sea_dir(d[1])
				node.position = vertex_pos(d[1]) + Vector3(dir.x, 0, dir.y) * 0.22 + Vector3(0, -0.1, 0)
				node.rotation.y = atan2(dir.x, dir.y)
				node.scale = Vector3.ONE * 1.08  # Steg bleibt in der Fläche, die Seewege und Schiffe freihalten
			"post":
				node = Bauten.posten(_colors[d[1]])
				var verts := g.island_vertices(d[2])
				var coast: Array = []
				for v in verts:
					if g.board.vertices[v].coastal and g.village[v] < 0:
						coast.append(v)
				var v2: int = coast[(int(d[1]) * 5 + 2) % coast.size()] if not coast.is_empty() else verts[0]
				node.position = vertex_pos(v2) + Vector3(0, 0.02, 0)
				node.scale = Vector3.ONE * 1.3
		if node != null:
			if node is Leben:
				node.ruhig = reduced
			add_child(node)
			_nodes[key] = node
			if not reduced and is_inside_tree():
				# Neues kurz aufploppen lassen.
				var target := node.scale
				node.scale = target * 0.2
				var tw := create_tween()
				tw.set_speed_scale(Tempo.rate())
				tw.tween_property(node, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sites.reduced = reduced
	sites.sync()
	fog.sync(_game.visible)  # vor den Schiffen: sie fragen die Nebeldichte ab
	fleet.fog = fog
	fleet.view = view
	fleet.reduced = reduced
	fleet.sync()


func _process(delta: float) -> void:
	_time += delta
	if fog != null:
		fog.reduced = reduced
		fog.advance(delta * Tempo.rate(), view.dice_spot() if view != null else Vector4.ZERO)
	fleet.reduced = reduced
	fleet.advance(delta)
	if reduced != _calm:
		_calm = reduced
		for n in _nodes.values():
			if n is Leben:
				n.ruhig = reduced
	if view != null:
		sounds.advance(delta, view.camera(), fleet.voices())
	if _ghost != null:
		_ghost.position = _ghost_base + Vector3(0, 0.05 + (0.0 if reduced else sin(_time * 3.0) * 0.025), 0)
	if _ring != null and not reduced:
		_ring.scale = Vector3.ONE * (1.0 + sin(_time * 4.0) * 0.06)


## Kurze Staubwolke, wo ein Gebäude abgerissen wurde.
func dust(hi: int, s: int) -> void:
	if reduced or not is_inside_tree() or not _game.visible.has(hi):
		return
	var p: CPUParticles3D = Fx.make_dust()
	p.amount = 26
	p.lifetime = 0.8
	p.scale_amount_min = 1.1
	p.scale_amount_max = 2.0
	p.speed_scale = Tempo.rate()
	p.position = slot_pos(hi, s) + Vector3(0, 0.08, 0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.restart()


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
	if ghost is Leben:
		ghost.ruhig = true
	_ghost.scale *= BUILDING_SCALE
	# Steht dort schon ein Gebäude (Ausbau), schwebt die Vorschau darüber.
	_ghost_base = pos + Vector3(0, 0.5 if _game.slots[hi][s] != null else 0.0, 0)
	_ghost.position = _ghost_base
	_ghost.rotation.y = -0.25
	_pads.add_child(_ghost)
