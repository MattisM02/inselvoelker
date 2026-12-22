extends Node3D
## Monumente der vier Völker samt Baustelle. Der Bauplatz liegt ab Spielbeginn fest auf einer kleinen Landzunge an
## der Nordküste der Heimatinsel: Dahinter ist nur Meer, er verdeckt also weder Zahl noch Dorf oder Bauplatz.
## Stufe 0 ist Fundament, Gerüst, Baustoff und Fahne in Volksfarbe; mit jeder Stufe wächst der Bau (a_models.gd),
## das Gerüst steht um das nächste Stück, bei der letzten verschwindet es.
## Leistung: Jede Baustelle ist ein einziges Netz mit Eckenfarben (plus eines für Leuchtendes).

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Models = preload("res://scripts/archipel/a_models.gd")

const SIZE := 1.55
## Mitte der Landzunge vor der Mitte des Küstenfelds (Kante 0,87) und ihr Radius am Boden.
const OUT := 1.44
const RADIUS := 0.5
## So weit halten Schiffe Abstand (a_sealanes.gd).
const KEEP := 0.75
const LAST := 3

var reduced := false
var _game: AGame
var _colors: Array = []
var _nodes: Array = []  # je Spieler {node, stage}
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _time := 0.0
## Spieler, dessen Baustelle hervorgehoben ist (-1 = keine).
var marked := -1

static var _baked := {}
static var _paint: StandardMaterial3D


func setup(g: AGame, colors: Array) -> void:
	_game = g
	_colors = colors
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.56
	torus.rings = 24
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color("#cfae62")
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color("#cfae62")
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)


## Küstenkante der Landzunge auf Insel isl: {hex, dir}. Nördlichste Kante, deren Ecken nur dieses eine Landfeld
## berühren: So laufen Stege an beiden Ecken von der Landzunge weg. Hängt nur von der Karte ab (alte Spielstände passen).
static func coast_edge(board, isl: int) -> Dictionary:
	var best := {}
	var best_z := INF
	for hi in board.islands[isl].hexes:
		var h: Dictionary = board.hexes[hi]
		for i in 6:
			var a: int = h.vertices[i]
			var b: int = h.vertices[(i + 1) % 6]
			if board.land_hexes_of_vertex(a).size() != 1 or board.land_hexes_of_vertex(b).size() != 1:
				continue
			var mid: Vector2 = (board.vertices[a].pos + board.vertices[b].pos) * 0.5
			var dir: Vector2 = (mid - h.pos).normalized()
			var at: Vector2 = h.pos + dir * OUT
			if at.y < best_z - 0.01 or (at.y < best_z + 0.01 and dir.x > best.dir.x):
				best_z = at.y
				best = {"hex": hi, "dir": dir}
	return best


## Meerfeld, in das die Landzunge ragt.
static func sea_hex(board, isl: int) -> int:
	var e := coast_edge(board, isl)
	for hi in board.neighbors_of_hex(e.hex):
		if (board.hexes[hi].pos - board.hexes[e.hex].pos).normalized().dot(e.dir) > 0.99:
			return hi
	return -1


## Heimatfeld der Insel (Konzept 22.12.) oder -1: dort steht dann das Monument statt auf der Landzunge.
static func home_field(board, isl: int) -> int:
	for hi in board.islands[isl].hexes:
		if board.hexes[hi].terrain == "homefield":
			return hi
	return -1


## Mitte der Baustelle auf dem Brett.
static func spot(board, isl: int) -> Vector2:
	var hf := home_field(board, isl)
	if hf >= 0:
		return board.hexes[hf].pos + Vector2(0, 0.05)
	var e := coast_edge(board, isl)
	return board.hexes[e.hex].pos + e.dir * OUT


func pos(p: int) -> Vector3:
	var at := spot(_game.board, int(_game.players[p].home))
	return Vector3(at.x, BoardView.TILE_H, at.y)


## Baut nur, was sich geändert hat.
func sync() -> void:
	for p in _game.players.size():
		var stage := int(_game.players[p].monument)
		if p < _nodes.size() and _nodes[p].stage == stage:
			continue
		var node := build(str(_game.players[p].people), stage, _colors[p], coast_edge(_game.board, int(_game.players[p].home)).dir, home_field(_game.board, int(_game.players[p].home)) < 0)
		node.position = pos(p)
		add_child(node)
		if p >= _nodes.size():
			_nodes.append({"node": node, "stage": stage})
			continue
		_nodes[p].node.queue_free()
		_nodes[p] = {"node": node, "stage": stage}
		if not reduced and is_inside_tree():
			# Die neue Stufe wächst aus dem Boden.
			node.scale.y = 0.6
			var tw := node.create_tween()
			tw.set_speed_scale(Tempo.rate())
			tw.tween_property(node, "scale:y", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hebt die Baustelle von Spieler p hervor (-1 = keine).
func mark(p: int) -> void:
	if p == marked:
		return
	marked = p
	_ring.visible = p >= 0
	if p >= 0:
		_ring.position = pos(p) + Vector3(0, 0.03, 0)


func _process(delta: float) -> void:
	if marked < 0:
		return
	_time += delta
	_ring_mat.emission_energy_multiplier = 0.7 if reduced else 0.7 + sin(_time * 4.0) * 0.3


# ---------------------------------------------------------------- Formen

## Fertige Figur einer Stufe (0 bis LAST); dir zeigt vom Küstenfeld aufs Meer.
static func build(people: String, stage: int, color: Color, dir := Vector2(0.5, -0.866), headland := true) -> Node3D:
	var key := "%s|%d|%s|%.2f|%s" % [people, stage, color.to_html(), dir.angle(), headland]
	if not _baked.has(key):
		var n := Node3D.new()
		if headland:
			_headland(n, dir)
		var body := Node3D.new()
		body.scale = Vector3.ONE * SIZE
		n.add_child(body)
		var m: Node3D = _groundwork(people, color) if stage <= 0 else Models.monument(people, stage, color)
		body.add_child(m)
		if stage < LAST:
			_works(body, people, stage, color)
		_baked[key] = _bake(n)
		n.free()
	var out := Node3D.new()
	for part in _baked[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		out.add_child(mi)
	return out


## Landzunge: facettierter Sandsockel, mit der Küste verbunden.
static func _headland(n: Node3D, dir: Vector2) -> void:
	var foot := BoardView.BEACH_FOOT_H - BoardView.TILE_H
	Models.cyl(n, RADIUS + 0.2, RADIUS, -foot - 0.004, 9, BoardView.BOARD_SAND, Vector3(0, foot, 0))
	var neck := Models.box(n, Vector3(0.78, -foot - 0.008, OUT - 0.87), BoardView.BOARD_SAND)
	var back := -dir * (OUT - 0.87) * 0.5
	neck.position = Vector3(back.x, (foot - 0.008) * 0.5, back.y)
	neck.rotation.y = atan2(dir.x, dir.y)
	for r in [[0.9, 0.07], [2.3, 0.05], [-0.7, 0.06]]:
		var a: float = dir.angle() + r[0]
		Models.ball(n, Vector3(r[1], r[1] * 0.7, r[1]), Models.STONE, Vector3(cos(a) * 0.52, -0.02, sin(a) * 0.52))


## Stufe 0: Fundament, an dem man das spätere Monument schon ahnt.
static func _groundwork(people: String, color: Color) -> Node3D:
	var n := Node3D.new()
	Models.cyl(n, 0.3, 0.32, 0.03, 8, Color("#e6dcc0"))
	match people:
		"bergvolk":
			# Erste Quaderreihe des Turms, vorn offen für das Tor.
			for q in [[0.0, -0.12, 0.3, 0.06], [-0.12, 0.0, 0.06, 0.18], [0.12, 0.0, 0.06, 0.18], [-0.1, 0.12, 0.1, 0.06], [0.1, 0.12, 0.1, 0.06]]:
				Models.box(n, Vector3(q[2], 0.06, q[3]), Models.STONE, Vector3(q[0], 0.03, q[1]))
			Models.box(n, Vector3(0.09, 0.05, 0.06), Models.STONE.lightened(0.08), Vector3(-0.1, 0.09, -0.12))
		"waldlaeufer":
			# Junger Baum und der Balkenrost der Halle.
			Models.cyl(n, 0.03, 0.02, 0.2, 6, Models.WOOD_DARK, Vector3(-0.12, 0.03, -0.1))
			Models.ball(n, Vector3(0.1, 0.09, 0.1), Models.LEAF, Vector3(-0.12, 0.27, -0.1))
			for x in [-0.12, 0.04, 0.2]:
				Models.box(n, Vector3(0.03, 0.03, 0.26), Models.WOOD, Vector3(x, 0.03, 0.06))
			for z in [-0.05, 0.17]:
				Models.box(n, Vector3(0.36, 0.03, 0.03), Models.WOOD.lightened(0.1), Vector3(0.04, 0.05, z))
		"handelsliga":
			# Steinsohle und Ständer der Markthalle.
			Models.box(n, Vector3(0.42, 0.025, 0.26), Models.STONE, Vector3(0, 0.03, 0))
			for x in [-0.18, -0.06, 0.06, 0.18]:
				Models.box(n, Vector3(0.025, 0.12, 0.025), Models.WOOD_DARK, Vector3(x, 0.055, -0.11))
			Models.box(n, Vector3(0.4, 0.022, 0.025), Models.WOOD_DARK, Vector3(0, 0.175, -0.11))
			Models.box(n, Vector3(0.12, 0.06, 0.02), Models.PLASTER, Vector3(-0.12, 0.055, -0.11))
		_:
			# Runder Sockel des Leuchtturms mit dem ersten Stück Mauer.
			Models.cyl(n, 0.19, 0.18, 0.04, 8, Models.STONE, Vector3(0, 0.03, 0))
			Models.cyl(n, 0.15, 0.147, 0.03, 8, Models.WOOL_WHITE, Vector3(0, 0.07, 0))
			Models.cyl(n, 0.11, 0.11, 0.004, 8, Models.STONE_DARK, Vector3(0, 0.1, 0))
			for x in [-0.09, 0.02]:
				Models.box(n, Vector3(0.07, 0.04, 0.05), Models.WOOL_WHITE, Vector3(x, 0.1, -0.1))
	return n


## Gerüst um das nächste Stück, Baustoff des Volks und Fahne. Verschwindet mit der letzten Stufe.
static func _works(n: Node3D, people: String, stage: int, color: Color) -> void:
	var front := Vector3(0.2, 0.03, 0.23)
	match people:
		"bergvolk":
			_scaffold(n, Vector3(0, 0.03, 0), 0.4, 0.38, [0.26, 0.42, 0.62][stage])
			_stones(n, front, Models.STONE)
		"waldlaeufer":
			_scaffold(n, Vector3(0.04, 0.03, 0.06) if stage < 1 else Vector3(-0.12, 0.03, -0.1), 0.42 if stage < 1 else 0.24, 0.3 if stage < 1 else 0.22, [0.24, 0.42, 0.56][stage])
			for i in 3:
				var log := Models.cyl(n, 0.022, 0.022, 0.17, 6, Models.WOOD.lightened(0.08), Vector3.ZERO)
				log.rotation.z = PI * 0.5
				log.position = front + Vector3(0.0, 0.022 + (0.038 if i == 2 else 0.0), [-0.024, 0.024, 0.0][i])
		"handelsliga":
			_scaffold(n, Vector3(0, 0.03, 0), 0.48, 0.32, [0.24, 0.36, 0.46][stage])
			Models.box(n, Vector3(0.07, 0.06, 0.07), Models.WOOD, front)
			Models.box(n, Vector3(0.055, 0.05, 0.055), Models.WOOD.lightened(0.12), front + Vector3(0.0, 0.06, 0.0))
			Models.box(n, Vector3(0.06, 0.045, 0.05), Models.CLAY, front + Vector3(-0.09, 0, 0.01))
		_:
			_scaffold(n, Vector3(0, 0.03, 0), 0.36, 0.34, [0.26, 0.44, 0.64][stage])
			_stones(n, front, Models.WOOL_WHITE.darkened(0.06))
	# Fahne in Volksfarbe, links vorn und höher als das Gerüst des Anfangs.
	Models.box(n, Vector3(0.016, 0.46, 0.016), Models.WOOD_DARK, Vector3(-0.29, 0.0, 0.14))
	Models.box(n, Vector3(0.17, 0.11, 0.01), color, Vector3(-0.2, 0.34, 0.14))


static func _stones(n: Node3D, at: Vector3, color: Color) -> void:
	for q in [[-0.05, 0.0, 0.0], [0.025, 0.0, 0.01], [-0.01, 0.042, 0.0]]:
		Models.box(n, Vector3(0.066, 0.04, 0.05), color, at + Vector3(q[0], q[1], q[2]))


## Holzgerüst: vier Ständer, umlaufende Riegel, schmale Laufstege hinten und seitlich, Strebe und Leiter.
static func _scaffold(n: Node3D, at: Vector3, w: float, d: float, h: float) -> void:
	var plank := Models.WOOD.lightened(0.12)
	var x := w * 0.5
	var z := d * 0.5
	for sx in [-x, x]:
		for sz in [-z, z]:
			Models.box(n, Vector3(0.016, h + 0.03, 0.016), Models.WOOD_DARK, at + Vector3(sx, 0, sz))
	var levels := maxi(1, roundi(h / 0.2))
	for i in levels:
		var y := h * (i + 1.0) / levels - 0.03
		for sz in [-z, z]:
			Models.box(n, Vector3(w + 0.04, 0.012, 0.012), Models.WOOD, at + Vector3(0, y, sz))
		for sx in [-x, x]:
			Models.box(n, Vector3(0.03, 0.01, d + 0.03), plank, at + Vector3(sx, y + 0.01, 0))
		Models.box(n, Vector3(w, 0.01, 0.03), plank, at + Vector3(0, y + 0.01, -z))
	for side in [-1.0, 1.0]:
		var brace := Models.box(n, Vector3(0.01, sqrt(w * w + h * h) * 0.96, 0.01), Models.WOOD, Vector3.ZERO)
		brace.position = at + Vector3(0, h * 0.5, -z - 0.004 * side)
		brace.rotation.z = side * atan2(w, h)
	# Leiter vorn rechts, angelehnt.
	for sx in [-0.022, 0.022]:
		var rail := Models.box(n, Vector3(0.009, h * 1.02, 0.009), plank, Vector3.ZERO)
		rail.position = at + Vector3(x - 0.06 + sx, h * 0.5, z + 0.03)
		rail.rotation.x = -0.14
	for i in maxi(3, roundi(h / 0.055)):
		var f := (i + 0.5) / maxi(3, roundi(h / 0.055))
		Models.box(n, Vector3(0.044, 0.008, 0.008), plank, at + Vector3(x - 0.06, h * f, z + 0.03 - (f - 0.5) * h * 0.14))


## Fasst alle Teile zu höchstens zwei Netzen zusammen: Farbe je Ecke, Leuchtendes getrennt. Liefert [[Netz, Material]].
static func _bake(root: Node3D) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var glow := {}  # Material -> [Ecken, Normalen]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var up := mi.get_parent()
		while up != root:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx = arr[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = idx if idx != null and idx.size() > 0 else PackedInt32Array(range(v.size()))
		var nb := t.basis.inverse().transposed()
		var m: StandardMaterial3D = mi.material_override
		if m.emission_enabled and not glow.has(m):
			glow[m] = [PackedVector3Array(), PackedVector3Array()]
		for i in order:
			var at := t * v[i]
			var no := (nb * nn[i]).normalized()
			if m.emission_enabled:
				glow[m][0].append(at)
				glow[m][1].append(no)
			else:
				verts.append(at)
				norms.append(no)
				cols.append(m.albedo_color)
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.92
	var out := [[_mesh(verts, norms, cols), _paint]]
	for m in glow:
		out.append([_mesh(glow[m][0], glow[m][1], PackedColorArray()), m])
	return out


static func _mesh(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	if not cols.is_empty():
		arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
