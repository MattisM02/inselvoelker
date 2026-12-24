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
## Heimatfeld: die fünf Werkstätten (Platz = Ware) stehen im Kreis ums Monument, in fester Größe.
const HOME_SLOTS: Array[Vector2] = [Vector2(0.54, -0.31), Vector2(0.54, 0.31), Vector2(0.0, 0.62), Vector2(-0.54, 0.31), Vector2(-0.54, -0.31)]
const HOME_SIZE := 1.4
## Goldring um den gewählten Bauplatz der Feld-Ansicht: Außenmaß auf dem Heimatfeld und auf einem Zahlenfeld, Breite.
const RING_HOME := 0.31
const RING_FIELD := 0.42
const RING_WIDTH := 0.08
const RING_GLOW := 0.12
## Größe in den Kacheln der Leiste; auf dem Brett bestimmt _fit() die Größe (Vorschau: preview_size).
const BUILDING_SCALE := 1.55
## Höchste Größe je Bauplatz: hinten und in der Mitte ist Luft, seitlich weniger, vorn neben dem Chip am wenigsten.
const SLOT_CAP: Array[float] = [2.5, 2.1, 1.75, 1.75, 2.1, 2.5, 2.7]
const SIZE_MIN := 1.1
## Anteil der gemessenen Grundfläche, der wirklich Platz braucht (die Höfe sind nicht rund).
const FOOTPRINT := 0.9
## Besitzrahmen auf dem Feld: Außenmaß und Breite des Sechseck-Rahmens, Höhe über der Feldkante. Neben der Volksfarbe
## trägt jeder Spieler ein eigenes Muster (welche der sechs Seiten gezeichnet sind), damit der Besitz auch ohne Farbsehen
## lesbar bleibt.
const MARK_R := 0.9
const MARK_W := 0.07
const MARK_LIFT := 0.035
const MARK_SIDES: Array = [[0, 1, 2, 3, 4, 5], [0, 2, 4], [0, 1, 3, 4], [1, 3, 5]]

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
var _cleared := {}
## Besitzrahmen je Feld: {hex: {owner, node}}.
var _marks := {}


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


## Größe jedes Gebäudes nach dem Platz, den es hat: ein einzelnes Gebäude steht groß auf seinem Feld,
## füllt sich das Feld, rücken alle weich zusammen, ohne sich zu berühren (SLOT_CAP, SIZE_MIN). Requisiten
## des Felds, die einem Gebäude im Weg stehen oder es verdecken, weichen (BoardView.clear_props).
func _fit() -> void:
	var fields := {}
	for key in _nodes:
		var n: Node3D = _nodes[key]
		if n.has_meta("slot"):
			var hi: int = n.get_meta("hex")
			if not fields.has(hi):
				fields[hi] = []
			fields[hi].append(n)
	for hi in fields:
		var list: Array = fields[hi]
		var where: Array[int] = []
		var radii: Array[float] = []
		for n in list:
			where.append(int(n.get_meta("slot")))
			radii.append(float(n.get_meta("radius")))
		var size := _sizes(where, radii)
		if is_home_field(hi):
			for i in size.size():
				size[i] = HOME_SIZE / float(list[i].get_meta("size"))
		var spots: Array = []
		var sig := ""
		for i in list.size():
			var n: Node3D = list[i]
			var goal: float = snappedf(size[i] * float(n.get_meta("size")), 0.01)
			spots.append([slot_offset(hi, int(n.get_meta("slot"))), float(n.get_meta("radius")) / float(n.get_meta("size")) * goal * 0.7])  # Bäume dürfen an den Hofecken stehen
			sig += "%d:%.2f " % [n.get_meta("slot"), goal]
			if is_equal_approx(float(n.get_meta("goal", -1.0)), goal):
				continue
			var fresh := not n.has_meta("goal")
			n.set_meta("goal", goal)
			if n.has_meta("tween") and is_instance_valid(n.get_meta("tween")):
				(n.get_meta("tween") as Tween).kill()
			if reduced or not is_inside_tree():
				n.scale = Vector3.ONE * goal
				continue
			if fresh:
				n.scale = Vector3.ONE * goal * 0.2
			var tw := create_tween()
			tw.set_speed_scale(Tempo.rate())
			tw.tween_property(n, "scale", Vector3.ONE * goal, 0.35 if fresh else 0.45).set_trans(Tween.TRANS_BACK if fresh else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			n.set_meta("tween", tw)
		if view != null and _cleared.get(hi, "") != sig:
			_cleared[hi] = sig
			view.clear_props(hi, spots, reduced)
	# Felder ohne Gebäude bekommen ihre Requisiten zurück.
	for hi in _cleared.keys():
		if not fields.has(hi):
			_cleared.erase(hi)
			if view != null:
				view.clear_props(hi, [], reduced)


## Größen für die Gebäude eines Felds: where = ihre Bauplätze, radii = ihre Grundflächen ("radius").
static func _sizes(where: Array[int], radii: Array[float]) -> Array[float]:
	var size: Array[float] = []
	for s in where:
		size.append(SLOT_CAP[s])
	for step in 8:
		for i in where.size():
			for j in range(i + 1, where.size()):
				var room: float = SLOTS[where[i]].distance_to(SLOTS[where[j]])
				var need: float = (radii[i] * size[i] + radii[j] * size[j]) * FOOTPRINT
				if need > room:
					size[i] *= room / need
					size[j] *= room / need
	for i in size.size():
		size[i] = maxf(size[i], SIZE_MIN)
	return size


## Größe, die ein Gebäude (ghost) auf Bauplatz s von Feld hi bekäme: die Vorschau steht so groß wie später das Gebäude.
func preview_size(hi: int, s: int, ghost: Node3D) -> float:
	if is_home_field(hi):
		return HOME_SIZE / float(ghost.get_meta("size", 1.0))
	var where: Array[int] = [s]
	var radii: Array[float] = [float(ghost.get_meta("radius", 0.18))]
	for key in _nodes:
		var n: Node3D = _nodes[key]
		if n.has_meta("slot") and int(n.get_meta("hex")) == hi and int(n.get_meta("slot")) != s:
			where.append(int(n.get_meta("slot")))
			radii.append(float(n.get_meta("radius")))
	return _sizes(where, radii)[0]


func is_home_field(hi: int) -> bool:
	return str(_game.board.hexes[hi].terrain) == "homefield"


## Lage eines Platzes um die Feldmitte.
func slot_offset(hi: int, s: int) -> Vector2:
	return HOME_SLOTS[s] if is_home_field(hi) and s < HOME_SLOTS.size() else SLOTS[s]


## Mitte eines Bauplatzes in der Welt.
func slot_pos(hi: int, s: int) -> Vector3:
	var h: Dictionary = _game.board.hexes[hi]
	var off: Vector2 = slot_offset(hi, s)
	var y := BoardView.TILE_H + BoardView.relief(str(h.terrain) if not h.terrain in ["market", "homefield"] else "desert", off.x, off.y, int(h.number) > 0)
	return Vector3(h.pos.x + off.x, y, h.pos.y + off.y)


func vertex_pos(vi: int) -> Vector3:
	var p: Vector2 = _game.board.vertices[vi].pos
	return Vector3(p.x, BoardView.TILE_H, p.y)


## Platz des Monuments: feste Landzunge an der Nordküste der Heimatinsel.
func monument_pos(p: int) -> Vector3:
	return sites.pos(p)


## Wem das Feld gehört: sein Besitzer (erschlossenes Zahlenfeld) oder der Spieler, dessen Heimatfeld es ist; sonst -1.
func owner_of_field(hi: int) -> int:
	var p := _game.field_owner(hi)
	if p >= 0:
		return p
	for i in _game.players.size():
		if _game.home_field(i) == hi:
			return i
	return -1


## Besitzer je gerahmtem Feld ({hex: Spieler}): genau die sichtbaren Felder mit Besitzer.
func mark_owners() -> Dictionary:
	var out := {}
	for hi in _marks:
		out[hi] = int(_marks[hi].owner)
	return out


## Farbe des Besitzrahmens von Feld hi (Color.TRANSPARENT = kein Rahmen).
func mark_color(hi: int) -> Color:
	if not _marks.has(hi):
		return Color.TRANSPARENT
	return (_marks[hi].node as MeshInstance3D).material_override.albedo_color


func _sync_marks() -> void:
	var want := {}
	for hi in _game.board.hexes.size():
		if _game.visible.has(hi) and _game.board.hexes[hi].land:
			var p := owner_of_field(hi)
			if p >= 0:
				want[hi] = p
	for hi in _marks.keys():
		if not want.has(hi) or int(_marks[hi].owner) != int(want[hi]):
			_marks[hi].node.queue_free()
			_marks.erase(hi)
	for hi in want:
		if _marks.has(hi):
			continue
		var p: int = want[hi]
		var node := MeshInstance3D.new()
		node.mesh = _mark_mesh(p)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = _colors[p]
		mat.emission_enabled = true
		mat.emission = _colors[p]
		mat.emission_energy_multiplier = 0.5
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h: Dictionary = _game.board.hexes[hi]
		node.position = Vector3(h.pos.x, BoardView.TILE_H + MARK_LIFT, h.pos.y)
		add_child(node)
		_marks[hi] = {"owner": p, "node": node}


## Rahmen mit den Seiten des Musters von Spieler p (flach, ohne Kontur).
func _mark_mesh(p: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: Array = MARK_SIDES[p % MARK_SIDES.size()]
	for i in sides:
		var a0 := deg_to_rad(60.0 * i - 30.0)
		var a1 := deg_to_rad(60.0 * (i + 1) - 30.0)
		var o0 := Vector3(cos(a0), 0, sin(a0)) * MARK_R
		var o1 := Vector3(cos(a1), 0, sin(a1)) * MARK_R
		var i0 := Vector3(cos(a0), 0, sin(a0)) * (MARK_R - MARK_W)
		var i1 := Vector3(cos(a1), 0, sin(a1)) * (MARK_R - MARK_W)
		for tri in [[o0, i1, o1], [o0, i0, i1]]:
			for v in tri:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	return st.commit()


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
				node.set_meta("hex", d[1])
				node.set_meta("slot", d[2])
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
			if not reduced and is_inside_tree() and d[0] != "building":
				# Neues kurz aufploppen lassen (Gebäude: siehe _fit).
				var target := node.scale
				node.scale = target * 0.2
				var tw := create_tween()
				tw.set_speed_scale(Tempo.rate())
				tw.tween_property(node, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sync_marks()
	_fit()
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


## Feld-Ansicht: zeigt die Plätze eines Felds als Sockel (hi = -1 blendet sie aus): auf dem Heimatfeld die fünf
## Werkstatt-Plätze, auf einem Zahlenfeld die Mitte.
func show_pads(hi: int, _player := -1) -> void:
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
		if (s < HOME_SLOTS.size()) != is_home_field(hi) or (s != AGame.CENTER_SLOT and not is_home_field(hi)):
			continue
		var free: bool = _game.slots[hi][s] == null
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
		# Wenig Eigenleuchten: Mit 0,6 wurde das Gold im warmen Licht fast so hell wie der Sand des Heimatfelds.
		m.emission_energy_multiplier = RING_GLOW
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pads.add_child(_ring)
	# Der Ring liegt sichtbar außen um die Vorschau (Kritik 23.12.: mit 0,25 verschwand er ganz unter dem Gebäude).
	# Auf dem Heimatfeld stehen die Plätze 0,62 auseinander: Der Ring bleibt innerhalb des halben Abstands.
	var torus := _ring.mesh as TorusMesh
	var outer := RING_HOME if is_home_field(hi) else RING_FIELD
	torus.outer_radius = outer
	torus.inner_radius = outer - RING_WIDTH
	_ring.position = pos + Vector3(0, 0.03, 0)
	if ghost == null:
		return
	_ghost = ghost
	if ghost is Leben:
		ghost.ruhig = true
	_ghost.scale *= preview_size(hi, s, ghost)
	# Steht dort schon ein Gebäude (Ausbau), schwebt die Vorschau darüber.
	_ghost_base = pos + Vector3(0, 0.5 if _game.slots[hi][s] != null else 0.0, 0)
	_ghost.position = _ghost_base
	_ghost.rotation.y = -0.25
	_pads.add_child(_ghost)
