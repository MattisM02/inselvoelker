extends Node3D
## Aufbau: die sichtbaren Insulaner. Kleine Low-Poly-Figuren wie bemaltes Holz (Kittel, Schärpe und Hut in
## Volksfarbe, Hutform = Volksform), aus dem Code gebaut. Je Volk ein MultiMesh; Beine und Arme bewegt der
## Vertex-Shader (Gehen, Arbeiten, Tragen), dazu je Rohstoff ein MultiMesh für die Last und eins für Laternen.
## Die Lage kommt aus dem Regelkern (b_game.gd, pos_of) und wird zwischen zwei Zeitschritten geglättet.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const Res = preload("res://scripts/core/res.gd")

## Größe der Figur auf dem Brett (Modell ist 0,21 hoch).
const FIGURE_SCALE := 2.3
const MAX_FIGURES := 40
## Abstand zur Mitte eines Zahlenchips, den Figuren einhalten (Chip-Radius 0,3).
const CHIP_KEEP_OUT := 0.43
const SKIN := Color("#d9a583")
const TUNIC := Color("#efe4c8")
const TROUSERS := Color("#5d4a3a")
const BOOT := Color("#3f3026")
## Lasten: Stamm, Ziegel, Wollballen, Garbe, Erzbrocken.
const LOAD_COLORS: Array = [Color("#8a5d3a"), Color("#a9573a"), Color("#f1ead6"), Color("#dcb45e"), Color("#7b838c")]

const SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// UV.x: 0 Rumpf, 1 linkes Bein, 2 rechtes Bein, 3 linker Arm, 4 rechter Arm; UV.y: Höhe des Gelenks.
// INSTANCE_CUSTOM: x Schrittphase, y Art (0 steht, 1 geht, 2 arbeitet, 3 trägt).
varying vec3 tint;
void vertex() {
	float part = UV.x;
	float mode = INSTANCE_CUSTOM.y;
	float swing = 0.0;
	if (part > 0.5) {
		float side = (part < 1.5 || part > 3.5) ? 1.0 : -1.0;
		if (mode > 0.5 && (mode < 1.5 || mode > 2.5)) {
			swing = sin(INSTANCE_CUSTOM.x) * 0.75 * side;
		}
		if (part > 2.5) {
			if (mode > 2.5) {
				swing = -2.5;
			} else if (mode > 1.5) {
				swing = -1.0 + sin(INSTANCE_CUSTOM.x) * 0.8;
			}
		}
		vec3 v = VERTEX - vec3(0.0, UV.y, 0.0);
		float c = cos(swing);
		float s = sin(swing);
		VERTEX = vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c) + vec3(0.0, UV.y, 0.0);
		NORMAL = vec3(NORMAL.x, NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
	}
	vec3 c3 = COLOR.rgb;
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""

var game: BGame
var reduced := false
var _bodies: Array = []  # je Spieler ein MultiMeshInstance3D
var _loads: Array = []  # je Rohstoff
var _lanterns: MultiMeshInstance3D
var _clock := 0.0
static var _shader: Shader = null


func setup(g: BGame, colors: Array) -> void:
	game = g
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	for p in g.players.size():
		var shape := str(KtArt.PEOPLE.get(g.players[p].people_id, {}).get("shape", "circle"))
		_bodies.append(_multi(figure_mesh(colors[p], shape), mat, true))
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = 1.0
	for r in Res.COUNT:
		_loads.append(_multi(load_mesh(r), plain, false))
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.roughness = 1.0
	glow.emission_enabled = true
	glow.emission = Color("#ffcf7a")
	glow.emission_energy_multiplier = 0.9
	_lanterns = _multi(lantern_mesh(), glow, false)


func _multi(mesh: Mesh, mat: Material, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = MAX_FIGURES
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Die Figuren laufen über die ganze Insel: nie wegschneiden, nur weil der Ursprung nicht im Bild ist.
	node.custom_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 8, 60))
	add_child(node)
	return node


# --- Modelle --------------------------------------------------------------------

## Hängt ein Grundkörper-Mesh mit Farbe, Teilnummer und Gelenkhöhe an (flache Flächen, Low Poly).
static func _add(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, part := 0.0, pivot := 0.0) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_smooth_group(-1)
	st.set_color(col)
	st.set_uv(Vector2(part, pivot))
	for i in idx:
		st.add_vertex(xf * verts[i])


static func _cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _ball(r: float, seg := 6, rings := 3) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func _at(x: float, y: float, z: float, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), Vector3(x, y, z))


## Die Figur: Stiefel und Hose, Kittel mit Schärpe, Arme, Kopf, Hut. Blick nach +Z.
static func figure_mesh(col: Color, shape: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := col.darkened(0.25)
	for side in [-1.0, 1.0]:
		var part := 1.0 if side < 0.0 else 2.0
		_add(st, _box(Vector3(0.024, 0.04, 0.026)), _at(side * 0.017, 0.04, 0.0), TROUSERS, part, 0.06)
		_add(st, _box(Vector3(0.027, 0.02, 0.036)), _at(side * 0.017, 0.01, 0.004), BOOT, part, 0.06)
		var arm := 3.0 if side < 0.0 else 4.0
		_add(st, _box(Vector3(0.016, 0.046, 0.018)), _at(side * 0.043, 0.104, 0.0), TUNIC.darkened(0.06), arm, 0.126)
		_add(st, _box(Vector3(0.015, 0.014, 0.016)), _at(side * 0.043, 0.075, 0.0), SKIN, arm, 0.126)
	_add(st, _cyl(0.027, 0.041, 0.075), _at(0, 0.094, 0), TUNIC)
	_add(st, _cyl(0.0375, 0.041, 0.016), _at(0, 0.072, 0), col)
	_add(st, _cyl(0.014, 0.018, 0.012), _at(0, 0.136, 0), SKIN.darkened(0.12))
	_add(st, _ball(0.029), _at(0, 0.164, 0), SKIN)
	# Nase gibt der Figur eine Blickrichtung.
	_add(st, _box(Vector3(0.008, 0.008, 0.01)), _at(0, 0.162, 0.029), SKIN.darkened(0.1))
	match shape:
		"circle":
			_add(st, _cyl(0.046, 0.048, 0.008, 8), _at(0, 0.187, 0), col)
			_add(st, _cyl(0.02, 0.026, 0.024, 8), _at(0, 0.202, 0), dark)
		"triangle":
			_add(st, _cyl(0.0, 0.043, 0.066, 5), _at(0, 0.217, 0), col)
			_add(st, _cyl(0.044, 0.044, 0.006, 5), _at(0, 0.185, 0), dark)
		"diamond":
			_add(st, _cyl(0.0, 0.041, 0.044, 4), _at(0, 0.214, 0, Vector3(0, PI * 0.25, 0)), col)
			_add(st, _cyl(0.041, 0.02, 0.018, 4), _at(0, 0.184, 0, Vector3(0, PI * 0.25, 0)), dark)
		_:
			_add(st, _box(Vector3(0.07, 0.012, 0.07)), _at(0, 0.188, 0), dark)
			_add(st, _box(Vector3(0.05, 0.03, 0.05)), _at(0, 0.208, 0), col)
	st.generate_normals()
	return st.commit()


## Was ein Insulaner trägt (über dem Kopf gehalten): Stamm, Ziegel, Wollballen, Garbe, Erzbrocken.
static func load_mesh(r: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Color = LOAD_COLORS[r]
	match r:
		Res.WOOD:
			_add(st, _cyl(0.017, 0.017, 0.12, 6), _at(0, 0.017, 0, Vector3(0, 0, PI * 0.5)), c)
			_add(st, _cyl(0.0175, 0.0175, 0.004, 6), _at(0.06, 0.017, 0, Vector3(0, 0, PI * 0.5)), c.lightened(0.35))
			_add(st, _cyl(0.0175, 0.0175, 0.004, 6), _at(-0.06, 0.017, 0, Vector3(0, 0, PI * 0.5)), c.lightened(0.35))
		Res.BRICK:
			_add(st, _box(Vector3(0.06, 0.022, 0.034)), _at(0, 0.011, 0), c)
			_add(st, _box(Vector3(0.06, 0.022, 0.034)), _at(0.006, 0.034, 0, Vector3(0, 0.3, 0)), c.lightened(0.08))
		Res.WOOL:
			_add(st, _ball(0.03, 6, 3), _at(0, 0.026, 0), c)
			_add(st, _ball(0.022, 5, 3), _at(0.028, 0.02, 0.004), c.darkened(0.05))
			_add(st, _ball(0.02, 5, 3), _at(-0.026, 0.018, -0.004), c.darkened(0.03))
		Res.GRAIN:
			_add(st, _cyl(0.03, 0.014, 0.07, 6), _at(0, 0.035, 0), c)
			_add(st, _cyl(0.016, 0.016, 0.01, 6), _at(0, 0.022, 0), Color("#8a5d3a"))
		_:
			_add(st, _ball(0.03, 5, 2), _at(0, 0.024, 0), c)
			_add(st, _ball(0.018, 4, 2), _at(0.022, 0.016, 0.01), c.lightened(0.12))
	st.generate_normals()
	return st.commit()


## Laterne am Stab: das Zeichen des Wächters.
static func lantern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add(st, _box(Vector3(0.008, 0.22, 0.008)), _at(0, 0.11, 0), Color("#4a3523"))
	_add(st, _box(Vector3(0.04, 0.006, 0.006)), _at(0.018, 0.215, 0), Color("#4a3523"))
	_add(st, _box(Vector3(0.026, 0.034, 0.026)), _at(0.036, 0.19, 0), Color("#ffd98a"))
	_add(st, _cyl(0.0, 0.022, 0.014, 4), _at(0.036, 0.214, 0), Color("#4a3523"))
	st.generate_normals()
	return st.commit()


# --- Lage -----------------------------------------------------------------------

## Fester Versatz je Insulaner, damit nicht alle auf demselben Fleck stehen: von der Ecke weg ins Land.
func offset_of(isl: Dictionary) -> Vector2:
	var hp: Vector2 = game.board.vertices[int(isl.home)].pos
	var inland := Vector2.ZERO
	for hi in game.board.vertices[int(isl.home)].hexes:
		if game.board.hexes[hi].land:
			inland += game.board.hexes[hi].pos - hp
	var dir := inland.normalized() if inland.length() > 0.01 else Vector2(0, 1)
	var id := int(isl.id)
	return dir.rotated(((id * 7) % 5 - 2) * 0.5) * (0.17 + 0.03 * (id % 3))


## Höhe des Bodens an einer Brettstelle (Landschaftsform des nächsten Landfelds).
func ground_y(p: Vector2) -> float:
	var best := -1
	var best_d := INF
	for hi in game.board.hexes.size():
		var h: Dictionary = game.board.hexes[hi]
		if not h.land:
			continue
		var d := p.distance_squared_to(h.pos)
		if d < best_d:
			best_d = d
			best = hi
	if best < 0:
		return BoardView.TILE_H
	var h: Dictionary = game.board.hexes[best]
	var local: Vector2 = p - h.pos
	return BoardView.TILE_H + BoardView.relief(str(h.terrain), local.x, local.y, int(h.number) > 0)


## Ort eines Insulaners in der Welt; alpha = Anteil bis zum nächsten Zeitschritt.
func world_pos(isl: Dictionary, alpha := 0.0) -> Vector3:
	var a := Vector2(float(isl.x0), float(isl.y0))
	var b := Vector2(float(isl.x1), float(isl.y1))
	var p := b
	if isl.act in ["out", "back", "to_site", "home"]:
		p = a.lerp(b, clampf((float(isl.t) + alpha) / float(maxi(1, int(isl.dur))), 0.0, 1.0))
	p = _off_chip(p + offset_of(isl))
	return Vector3(p.x, ground_y(p), p.y)


## Niemand steht auf einem Zahlenchip: Wer darauf landen würde, rückt an dessen Rand.
func _off_chip(p: Vector2) -> Vector2:
	for hi in game.board.hexes.size():
		var h: Dictionary = game.board.hexes[hi]
		if not h.land or int(h.number) <= 0:
			continue
		var c: Vector2 = h.pos + BoardView.TERRACE_C
		var d := p - c
		if d.length() < CHIP_KEEP_OUT:
			return c + (d.normalized() if d.length() > 0.001 else Vector2(0, -1)) * CHIP_KEEP_OUT
	return p


func _facing(isl: Dictionary) -> float:
	var a := Vector2(float(isl.x0), float(isl.y0))
	var b := Vector2(float(isl.x1), float(isl.y1))
	var dir := b - a
	if isl.act == "work" and int(isl.hex) >= 0:
		dir = game.board.hexes[int(isl.hex)].pos - b
	elif isl.act == "build":
		dir = -offset_of(isl)
	if dir.length() < 0.01:
		return 0.0
	return atan2(dir.x, dir.y)


## alpha = Anteil bis zum nächsten Zeitschritt (0..1); steht die Uhr, bleiben die Figuren ruhig.
func update(alpha: float, delta: float, running: bool) -> void:
	if game == null:
		return
	if running:
		_clock += delta
	var counts: Array = []
	counts.resize(_bodies.size())
	counts.fill(0)
	var loads: Array = [0, 0, 0, 0, 0]
	var lanterns := 0
	for isl in game.islanders:
		var p := int(isl.player)
		if int(counts[p]) >= MAX_FIGURES:
			continue
		var walking: bool = isl.act in ["out", "back", "to_site", "home"]
		var moving: bool = running and (walking or isl.act in ["work", "build"])
		var pos := world_pos(isl, alpha if running and walking else 0.0)
		var phase := _clock * (9.0 if walking else 5.0) + float(int(isl.id)) * 1.7
		var mode := 0.0
		if walking:
			mode = 3.0 if int(isl.carry) >= 0 else 1.0
		elif isl.act in ["work", "build"]:
			mode = 2.0
		if not moving or reduced:
			phase = 0.6
		var bob := 0.0
		var lean := 0.0
		if moving and not reduced:
			bob = absf(sin(phase)) * 0.012 if walking else 0.0
			lean = (0.22 + sin(phase) * 0.16) if mode == 2.0 else 0.0
		var basis := Basis(Vector3.UP, _facing(isl)) * Basis(Vector3.RIGHT, lean)
		var xf := Transform3D(basis.scaled(Vector3.ONE * FIGURE_SCALE), pos + Vector3(0, bob, 0))
		var mm: MultiMesh = _bodies[p].multimesh
		mm.set_instance_transform(int(counts[p]), xf)
		mm.set_instance_custom_data(int(counts[p]), Color(phase, mode, 0, 0))
		counts[p] = int(counts[p]) + 1
		var r := int(isl.carry)
		if r >= 0 and r < Res.COUNT and walking and int(loads[r]) < MAX_FIGURES:
			_loads[r].multimesh.set_instance_transform(int(loads[r]), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.235, 0.0)))
			loads[r] = int(loads[r]) + 1
		if isl.job == "guard" and lanterns < MAX_FIGURES:
			_lanterns.multimesh.set_instance_transform(lanterns, xf * Transform3D(Basis.IDENTITY, Vector3(0.062, 0.0, 0.01)))
			lanterns += 1
	for p in _bodies.size():
		_bodies[p].multimesh.visible_instance_count = int(counts[p])
	for r in Res.COUNT:
		_loads[r].multimesh.visible_instance_count = int(loads[r])
	_lanterns.multimesh.visible_instance_count = lanterns


## Wie viele Figuren gerade zu sehen sind (Tests).
func shown() -> int:
	var n := 0
	for b in _bodies:
		n += b.multimesh.visible_instance_count
	return n
