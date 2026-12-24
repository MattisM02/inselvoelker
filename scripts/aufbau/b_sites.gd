extends Node3D
## Aufbau: Baustellen (Gerüst, das mit dem Fortschritt wächst) und Wahrzeichen auf dem Brett.
## Gleicht sich mit dem Regelkern ab (sync): neue Baustellen erscheinen, fertige verschwinden.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BPeople = preload("res://scripts/aufbau/b_people.gd")

const WOOD := Color("#a67c52")
const WOOD_LIGHT := Color("#c9a274")
const STONE := Color("#e6dcc4")

var game: BGame
var colors: Array = []
var _nodes := {}  # Baustellen-Id -> Node3D
var _marks := {}  # Spieler -> Wahrzeichen
static var _mats := {}


static func _mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		_mats[key] = m
	return _mats[key]


static func _part(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _pos(s: Dictionary) -> Vector3:
	var p: Vector2 = game.site_pos(s)
	return Vector3(p.x, BoardView.TILE_H, p.y)


## Gerüst einer Siedlung, Stadt oder eines Wahrzeichens: vier Pfosten, Querhölzer, darin wächst der Bau ("Fill").
func _scaffold(big: bool) -> Node3D:
	var n := Node3D.new()
	var w := 0.19 if big else 0.15
	var h := 0.42 if big else 0.3
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_part(n, BPeople._box(Vector3(0.022, h, 0.022)), WOOD, Vector3(sx * w, h * 0.5, sz * w))
	for k in (3 if big else 2):
		var y := h * (0.35 + 0.3 * k) if big else h * (0.45 + 0.42 * k)
		for sz in [-1.0, 1.0]:
			_part(n, BPeople._box(Vector3(w * 2.0 + 0.04, 0.018, 0.018)), WOOD_LIGHT, Vector3(0, y, sz * w))
		for sx in [-1.0, 1.0]:
			_part(n, BPeople._box(Vector3(0.018, 0.018, w * 2.0 + 0.04)), WOOD_LIGHT, Vector3(sx * w, y, 0))
	_part(n, BPeople._box(Vector3(w * 2.0, 0.014, 0.09)), WOOD_LIGHT, Vector3(0, h * 0.62, w * 0.55))
	var fill := _part(n, BPeople._box(Vector3(w * 1.5, 1.0, w * 1.5)), STONE, Vector3.ZERO)
	fill.name = "Fill"
	fill.set_meta("height", h * 0.8)
	return n


## Wegbaustelle: Pflöcke an beiden Enden, dazwischen wachsen die Bohlen.
func _road_site(ei: int) -> Node3D:
	var n := Node3D.new()
	var e = game.board.edges[ei]
	var a: Vector2 = game.board.vertices[e.a].pos
	var b: Vector2 = game.board.vertices[e.b].pos
	n.rotation.y = atan2((b - a).x, (b - a).y)
	for sz in [-0.3, 0.3]:
		_part(n, BPeople._box(Vector3(0.02, 0.12, 0.02)), WOOD, Vector3(0.05, 0.06, sz))
		_part(n, BPeople._box(Vector3(0.02, 0.12, 0.02)), WOOD, Vector3(-0.05, 0.06, sz))
	var fill := _part(n, BPeople._box(Vector3(0.1, 0.024, 0.6)), WOOD_LIGHT, Vector3(0, 0.012, 0))
	fill.name = "Fill"
	fill.set_meta("road", true)
	return n


## Wahrzeichen: schlanker Turm mit Dach und Wimpel in Volksfarbe, neben der Stadt.
func _landmark(col: Color) -> Node3D:
	var n := Node3D.new()
	_part(n, BPeople._cyl(0.085, 0.11, 0.06, 6), STONE.darkened(0.12), Vector3(0, 0.03, 0))
	_part(n, BPeople._cyl(0.062, 0.078, 0.42, 6), STONE, Vector3(0, 0.27, 0))
	_part(n, BPeople._cyl(0.088, 0.07, 0.05, 6), STONE.darkened(0.06), Vector3(0, 0.5, 0))
	_part(n, BPeople._cyl(0.0, 0.1, 0.16, 6), col, Vector3(0, 0.605, 0))
	_part(n, BPeople._box(Vector3(0.008, 0.14, 0.008)), WOOD.darkened(0.3), Vector3(0, 0.74, 0))
	_part(n, BPeople._box(Vector3(0.09, 0.045, 0.006)), col.lightened(0.15), Vector3(0.05, 0.78, 0))
	_part(n, BPeople._box(Vector3(0.03, 0.06, 0.012)), Color("#4a3523"), Vector3(0, 0.3, 0.07))
	return n


func sync() -> void:
	if game == null:
		return
	var seen := {}
	for s in game.sites:
		var id := int(s.id)
		seen[id] = true
		if not _nodes.has(id):
			var node: Node3D = _road_site(int(s.at)) if s.kind == "road" else _scaffold(s.kind != "settlement")
			node.position = _pos(s)
			if s.kind == "landmark":
				node.position += _landmark_offset(int(s.at))
			add_child(node)
			_nodes[id] = node
		var fill: MeshInstance3D = _nodes[id].get_node("Fill")
		var k := clampf(float(s.progress) / float(maxi(1, int(s.need))), 0.0, 1.0)
		fill.visible = k > 0.02
		if fill.has_meta("road"):
			fill.scale = Vector3(1, 1, maxf(k, 0.02))
		else:
			var h: float = float(fill.get_meta("height")) * maxf(k, 0.02)
			fill.scale = Vector3(1, h, 1)
			fill.position.y = h * 0.5
	for id in _nodes.keys():
		if not seen.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	for p in game.landmarks:
		if not _marks.has(p):
			var mark := _landmark(colors[int(p)])
			var v := int(game.landmarks[p])
			var vp: Vector2 = game.board.vertices[v].pos
			mark.position = Vector3(vp.x, BoardView.TILE_H, vp.y) + _landmark_offset(v)
			add_child(mark)
			_marks[p] = mark


## Das Wahrzeichen steht neben der Stadt, landeinwärts.
func _landmark_offset(v: int) -> Vector3:
	var vp: Vector2 = game.board.vertices[v].pos
	var inland := Vector2.ZERO
	for hi in game.board.vertices[v].hexes:
		if game.board.hexes[hi].land:
			inland += game.board.hexes[hi].pos - vp
	var d := inland.normalized() * 0.34 if inland.length() > 0.01 else Vector2(0, 0.34)
	return Vector3(d.x, 0, d.y)


func count() -> int:
	return _nodes.size()
