extends Node3D
## Aufbau: Baustellen (Gerüst, das mit dem Fortschritt wächst) und die Wahrzeichen der vier Völker auf dem Brett.
## Gleicht sich mit dem Regelkern ab (sync): neue Baustellen erscheinen, fertige verschwinden.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BPeople = preload("res://scripts/aufbau/b_people.gd")

## Ein Wahrzeichen ist fertig geworden (b_fields.gd lässt es nachfedern).
signal raised(node: Node3D)

const WOOD := Color("#a67c52")
const WOOD_LIGHT := Color("#c9a274")
const STONE := Color("#e6dcc4")

var game: BGame
var colors: Array = []
var _nodes := {}  # Baustellen-Id -> Node3D
var _marks := {}  # Spieler -> Wahrzeichen
## Erst nach dem ersten Abgleich gilt ein Wahrzeichen als „gerade fertig geworden“ (nicht beim Laden).
var _synced := false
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


## Wahrzeichen je Volk, Low Poly aus dem Code (ein Mesh mit Eckenfarben, ein Material), in der Bauart des Volks:
## Handelsliga – Kontor mit Glockenturm und Markise · Bergvolk – Bergfried mit Zinnen auf dem Fels ·
## Waldläufer – Hüterbaum mit Baumhaus · Seefahrerbund – Leuchtturm mit Wärterhaus.
## Nur Dach, Fahne, Markise und Band tragen die Volksfarbe; Holz, Stein und Putz bleiben natürlich.
const PLASTER := Color("#efe4c8")
const TIMBER := Color("#5a4230")
const ROCK := Color("#8b8f94")
const GOLD := Color("#e0bf78")
const LAMP := Color("#ffd98a")
## Größe des Modells auf dem Brett: Die Kamera blickt steil von oben, hohe Bauten wirken sonst klein.
const LANDMARK_SCALE := {"handelsliga": 1.5, "bergvolk": 1.3, "waldlaeufer": 1.25, "seefahrerbund": 1.5}
## Abstand des Wahrzeichens von der Ecke seiner Stadt (Brett-Einheiten).
const LANDMARK_AWAY := 0.44
static var _landmark_meshes := {}


static func _sq(x: float, y: float, z: float, s: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(s), Vector3(x, y, z))


static func _prism(s: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = s
	return p


## Das Modell des Wahrzeichens eines Volks: [Körper, Lichter] (Lichter leuchten warm; kann leer sein).
static func landmark_meshes(pid: String, col: Color) -> Array:
	var key := "%s|%s" % [pid, col.to_html()]
	if _landmark_meshes.has(key):
		return _landmark_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lit := SurfaceTool.new()
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var P := BPeople
	var light := col.lightened(0.18)
	match pid:
		"handelsliga":
			# Kontor: Steinsockel, Fachwerkhalle mit steilem Dach, Glockenturm mit goldener Kugel, Markise mit Kisten.
			P._add(st, P._box(Vector3(0.36, 0.04, 0.28)), P._at(0, 0.02, 0), STONE.darkened(0.1))
			P._add(st, P._box(Vector3(0.3, 0.17, 0.22)), P._at(0, 0.125, 0), PLASTER)
			for x in [-0.146, -0.05, 0.05, 0.146]:
				P._add(st, P._box(Vector3(0.012, 0.17, 0.008)), P._at(x, 0.125, 0.111), TIMBER)
			P._add(st, P._box(Vector3(0.3, 0.012, 0.008)), P._at(0, 0.15, 0.111), TIMBER)
			P._add(st, P._box(Vector3(0.05, 0.085, 0.01)), P._at(-0.098, 0.083, 0.112), TIMBER.darkened(0.25))
			P._add(st, _prism(Vector3(0.26, 0.15, 0.36)), P._at(0, 0.285, 0, Vector3(0, PI * 0.5, 0)), col)
			P._add(st, P._box(Vector3(0.11, 0.5, 0.11)), P._at(0.085, 0.29, -0.045), PLASTER.darkened(0.07))
			P._add(st, P._box(Vector3(0.112, 0.012, 0.112)), P._at(0.085, 0.43, -0.045), TIMBER)
			P._add(st, P._box(Vector3(0.062, 0.07, 0.114)), P._at(0.085, 0.485, -0.045), TIMBER.darkened(0.3))
			P._add(st, P._box(Vector3(0.114, 0.07, 0.062)), P._at(0.085, 0.485, -0.045), TIMBER.darkened(0.3))
			P._add(lit, P._ball(0.022, 5, 2), P._at(0.085, 0.482, -0.045), GOLD)
			P._add(st, P._cyl(0.0, 0.098, 0.15, 4), P._at(0.085, 0.615, -0.045, Vector3(0, PI * 0.25, 0)), col)
			P._add(st, P._ball(0.018, 5, 2), P._at(0.085, 0.7, -0.045), GOLD)
			P._add(st, P._box(Vector3(0.2, 0.008, 0.085)), P._at(0.035, 0.115, 0.158, Vector3(0.38, 0, 0)), light)
			P._add(st, P._box(Vector3(0.05, 0.009, 0.087)), P._at(0.035, 0.116, 0.158, Vector3(0.38, 0, 0)), PLASTER)
			for x in [-0.06, 0.13]:
				P._add(st, P._box(Vector3(0.01, 0.1, 0.01)), P._at(x, 0.05, 0.19), TIMBER)
			P._add(st, P._box(Vector3(0.05, 0.04, 0.04)), P._at(0.06, 0.06, 0.17), WOOD_LIGHT)
			P._add(st, P._box(Vector3(0.04, 0.035, 0.04)), P._at(0.01, 0.057, 0.175, Vector3(0, 0.3, 0)), WOOD)
		"bergvolk":
			# Bergfried: Fels, runder Turm mit Zinnenkranz, Wachturm mit Kegeldach und Fahne, Tor, Nebenturm.
			P._add(st, P._ball(0.21, 6, 3), _sq(0, 0.03, 0, Vector3(1.0, 0.34, 0.9)), ROCK)
			P._add(st, P._ball(0.09, 5, 2), _sq(-0.17, 0.03, 0.1, Vector3(1.0, 0.6, 1.0)), ROCK.darkened(0.1))
			P._add(st, P._cyl(0.13, 0.155, 0.44, 8), P._at(0, 0.29, 0), STONE.darkened(0.12))
			P._add(st, P._cyl(0.158, 0.15, 0.03, 8), P._at(0, 0.5, 0), STONE.darkened(0.25))
			P._add(st, P._cyl(0.165, 0.158, 0.05, 8), P._at(0, 0.54, 0), STONE.darkened(0.08))
			for k in 8:
				var a := TAU * k / 8.0
				P._add(st, P._box(Vector3(0.05, 0.05, 0.034)), P._at(sin(a) * 0.148, 0.59, cos(a) * 0.148, Vector3(0, a, 0)), STONE.darkened(0.04))
			P._add(st, P._cyl(0.075, 0.085, 0.17, 6), P._at(0, 0.65, 0), STONE.darkened(0.15))
			P._add(st, P._cyl(0.0, 0.108, 0.17, 6), P._at(0, 0.82, 0), col)
			P._add(st, P._box(Vector3(0.008, 0.1, 0.008)), P._at(0, 0.945, 0), TIMBER)
			P._add(st, P._box(Vector3(0.085, 0.05, 0.006)), P._at(0.046, 0.965, 0), light)
			P._add(st, P._box(Vector3(0.07, 0.11, 0.02)), P._at(0, 0.13, 0.15), TIMBER.darkened(0.3))
			P._add(st, P._box(Vector3(0.09, 0.02, 0.03)), P._at(0, 0.195, 0.15), STONE.darkened(0.3))
			P._add(lit, P._box(Vector3(0.022, 0.05, 0.012)), P._at(0.06, 0.36, 0.125, Vector3(0, 0.45, 0)), LAMP)
			P._add(lit, P._box(Vector3(0.022, 0.05, 0.012)), P._at(-0.06, 0.36, 0.125, Vector3(0, -0.45, 0)), LAMP)
			P._add(st, P._cyl(0.055, 0.065, 0.3, 6), P._at(0.175, 0.2, 0.03), STONE.darkened(0.18))
			P._add(st, P._cyl(0.0, 0.075, 0.12, 6), P._at(0.175, 0.41, 0.03), col.darkened(0.08))
		"waldlaeufer":
			# Hüterbaum: Wurzeln, Stamm, Plattform mit Baumhaus und Leiter, darüber die Krone in drei Stufen, Laternen.
			P._add(st, P._cyl(0.075, 0.13, 0.07, 6), P._at(0, 0.035, 0), TIMBER)
			P._add(st, P._cyl(0.052, 0.075, 0.56, 6), P._at(0, 0.33, 0), TIMBER.lightened(0.08))
			P._add(st, P._cyl(0.185, 0.17, 0.02, 6), P._at(0, 0.3, 0), WOOD_LIGHT)
			for k in 6:
				var a := TAU * (k + 0.5) / 6.0
				P._add(st, P._box(Vector3(0.012, 0.05, 0.012)), P._at(sin(a) * 0.165, 0.335, cos(a) * 0.165), WOOD)
			P._add(st, P._box(Vector3(0.13, 0.1, 0.11)), P._at(0.075, 0.36, 0.04), WOOD.lightened(0.1))
			P._add(st, P._box(Vector3(0.035, 0.06, 0.006)), P._at(0.075, 0.345, 0.097), TIMBER.darkened(0.3))
			P._add(st, P._cyl(0.0, 0.115, 0.1, 4), P._at(0.075, 0.46, 0.04, Vector3(0, PI * 0.25, 0)), col)
			P._add(st, P._box(Vector3(0.05, 0.31, 0.008)), P._at(-0.1, 0.15, 0.13, Vector3(-0.28, 0.5, 0)), WOOD_LIGHT.darkened(0.1))
			P._add(st, P._cyl(0.03, 0.29, 0.2, 7), P._at(0, 0.64, 0), Color("#4f6f3a"))
			P._add(st, P._cyl(0.02, 0.225, 0.19, 7), P._at(0, 0.78, 0, Vector3(0, 0.4, 0)), Color("#5d7d44"))
			P._add(st, P._cyl(0.0, 0.15, 0.19, 7), P._at(0, 0.915, 0, Vector3(0, 0.8, 0)), Color("#6c8c4f"))
			P._add(st, P._box(Vector3(0.006, 0.07, 0.006)), P._at(-0.13, 0.5, 0.06), TIMBER)
			P._add(lit, P._box(Vector3(0.026, 0.032, 0.026)), P._at(-0.13, 0.455, 0.06), LAMP)
			P._add(st, P._box(Vector3(0.006, 0.07, 0.006)), P._at(0.12, 0.5, -0.1), TIMBER)
			P._add(lit, P._box(Vector3(0.026, 0.032, 0.026)), P._at(0.12, 0.455, -0.1), LAMP)
			P._add(st, P._box(Vector3(0.07, 0.04, 0.006)), P._at(0.15, 0.43, 0.04), light)
		_:
			# Leuchtturm: Fels und Sockel, Turm in drei Bändern (das mittlere in Volksfarbe), Umgang, Laterne, Haube,
			# daneben das Wärterhaus.
			P._add(st, P._ball(0.2, 6, 3), _sq(0, 0.02, 0, Vector3(1.0, 0.3, 0.9)), ROCK)
			P._add(st, P._cyl(0.15, 0.17, 0.05, 8), P._at(0, 0.065, 0), STONE.darkened(0.15))
			P._add(st, P._cyl(0.108, 0.128, 0.17, 8), P._at(0, 0.175, 0), PLASTER)
			P._add(st, P._cyl(0.092, 0.108, 0.14, 8), P._at(0, 0.33, 0), col)
			P._add(st, P._cyl(0.08, 0.092, 0.14, 8), P._at(0, 0.47, 0), PLASTER)
			P._add(st, P._cyl(0.122, 0.108, 0.022, 8), P._at(0, 0.551, 0), TIMBER)
			for k in 8:
				var a := TAU * k / 8.0
				P._add(st, P._box(Vector3(0.008, 0.034, 0.008)), P._at(sin(a) * 0.112, 0.578, cos(a) * 0.112), TIMBER.lightened(0.15))
			P._add(lit, P._cyl(0.058, 0.058, 0.09, 6), P._at(0, 0.607, 0), LAMP)
			P._add(st, P._cyl(0.075, 0.07, 0.012, 6), P._at(0, 0.657, 0), TIMBER)
			P._add(st, P._cyl(0.0, 0.088, 0.085, 6), P._at(0, 0.705, 0), col.darkened(0.06))
			P._add(st, P._ball(0.014, 5, 2), P._at(0, 0.755, 0), GOLD)
			P._add(st, P._box(Vector3(0.04, 0.075, 0.012)), P._at(0, 0.128, 0.124), TIMBER.darkened(0.3))
			P._add(st, P._box(Vector3(0.022, 0.034, 0.01)), P._at(0, 0.34, 0.1), TIMBER.darkened(0.3))
			P._add(st, P._box(Vector3(0.13, 0.09, 0.11)), P._at(0.165, 0.085, 0.03), PLASTER.darkened(0.05))
			P._add(st, _prism(Vector3(0.13, 0.07, 0.15)), P._at(0.165, 0.165, 0.03, Vector3(0, PI * 0.5, 0)), light)
			P._add(lit, P._box(Vector3(0.03, 0.03, 0.006)), P._at(0.165, 0.09, 0.087), LAMP)
	st.generate_normals()
	lit.generate_normals()
	var out: Array = [st.commit(), lit.commit()]
	_landmark_meshes[key] = out
	return out


## Wahrzeichen eines Volks neben seiner Stadt: Körper ("Body") und warm leuchtende Lichter ("Glow").
static func landmark_node(pid: String, col: Color) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * float(LANDMARK_SCALE.get(pid, 1.4))
	var meshes := landmark_meshes(pid, col)
	var body := MeshInstance3D.new()
	body.name = "Body"  # i18n: aus
	body.mesh = meshes[0]
	body.material_override = _paint()
	n.add_child(body)
	if (meshes[1] as ArrayMesh).get_surface_count() > 0:
		var glow := MeshInstance3D.new()
		glow.name = "Glow"  # i18n: aus
		glow.mesh = meshes[1]
		glow.material_override = _lamp()
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(glow)
	return n

## Ein Material für alle Wahrzeichen: Die Farben stehen an den Ecken.
static func _paint() -> StandardMaterial3D:
	if not _mats.has("paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		_mats["paint"] = m
	return _mats["paint"]


## Fenster, Laternen und das Feuer des Leuchtturms leuchten warm.
static func _lamp() -> StandardMaterial3D:
	if not _mats.has("lamp"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.emission_enabled = true
		m.emission = Color("#ffcf7a")
		m.emission_energy_multiplier = 1.1
		_mats["lamp"] = m
	return _mats["lamp"]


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
			var mark := landmark_node(str(game.players[int(p)].people_id), colors[int(p)])
			var v := int(game.landmarks[p])
			var vp: Vector2 = game.board.vertices[v].pos
			mark.position = Vector3(vp.x, BoardView.TILE_H, vp.y) + _landmark_offset(v)
			add_child(mark)
			_marks[p] = mark
			if _synced:
				raised.emit(mark)
	_synced = true


## Das Wahrzeichen steht dicht neben der Stadt auf einem angrenzenden Landfeld. Gesucht wird rund um die Ecke der
## Platz, der keinen der drei Wege berührt, nicht auf einem Zahlenchip steht und – die Kamera blickt von vorn oben –
## keinen Chip hinter sich verdeckt. Bei Gleichstand der linke. Nur Ansicht: Der Regelkern kennt nur die Ecke.
func _landmark_offset(v: int) -> Vector3:
	var vp: Vector2 = game.board.vertices[v].pos
	var hexes: Array = game.board.vertices[v].hexes
	# Die Wege gehen von der Ecke genau von den Feldmitten weg.
	var roads: Array = []
	for hi in hexes:
		roads.append((vp - game.board.hexes[hi].pos).normalized())
	var best := Vector2(0, -LANDMARK_AWAY)
	var best_score := -INF
	for k in 24:
		var d := Vector2.from_angle(TAU * k / 24.0) * LANDMARK_AWAY
		var p := vp + d
		var home := -1
		for hi in hexes:
			var local: Vector2 = p - game.board.hexes[hi].pos
			if game.board.hexes[hi].land and BoardView.hex_r(local.x, local.y) < 0.9:
				home = int(hi)
		if home < 0:
			continue
		var road_gap := INF
		for r in roads:
			var along := clampf(d.dot(r), 0.0, 1.0)
			road_gap = minf(road_gap, d.distance_to(r * along))
		if road_gap < 0.23:
			continue
		var score := road_gap - 0.02 * d.x
		for hi in hexes:
			var h: Dictionary = game.board.hexes[hi]
			if not h.land or int(h.number) <= 0:
				continue
			var chip: Vector2 = h.pos + BoardView.TERRACE_C
			if p.distance_to(chip) < 0.55:
				score -= 10.0
			# Hinter dem Turm (von der Kamera aus) liegt ein Streifen im Sichtschatten: dort soll kein Chip liegen.
			if absf(chip.x - p.x) < 0.42 and chip.y < p.y and chip.y > p.y - 0.8:
				score -= 5.0
		if score > best_score:
			best_score = score
			best = d
	var out := vp + best
	var y := 0.0
	for hi in hexes:
		var h: Dictionary = game.board.hexes[hi]
		var local: Vector2 = out - h.pos
		if h.land and BoardView.hex_r(local.x, local.y) < 1.0:
			y = BoardView.relief(str(h.terrain), local.x, local.y, int(h.number) > 0)
	return Vector3(best.x, y, best.y)


## Das Wahrzeichen des Spielers p auf dem Brett (null: noch keins) – für Tests und Bildwerkzeuge.
func landmark_of(p: int) -> Node3D:
	return _marks.get(p)


func count() -> int:
	return _nodes.size()
