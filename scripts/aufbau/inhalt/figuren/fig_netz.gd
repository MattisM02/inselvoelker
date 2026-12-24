extends RefCounted
## Modelle der Figuren-Bibliothek: Insulaner, Wächter, Lasten, Schaf und Vogel. Alles aus dem Code, Low Poly mit
## flachen Flächen und Farbe je Ecke, ohne Texturen und Konturen. Maße in Metern (Insulaner mit Hut etwa 1,8),
## Ursprung am Boden in der Mitte, Blick nach +Z. Jedes Modell ist ein Mesh für das Material aus fig_rig.gd.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")

const SKIN := Color("#d9a583")
const HAIR := Color("#6a4a33")
const TUNIC := Color("#efe4c8")
const DRESS := Color("#d9c7a3")
const TROUSERS := Color("#5d4a3a")
const BOOT := Color("#3f3026")
const LEATHER := Color("#8a6a48")
const WOOD := Color("#9a7149")
const STEEL := Color("#a9aeb2")
const STRAW := Color("#cfa860")
const SACK := Color("#b79a6c")
const EYE := Color("#3a2c24")
const WOOL := Color("#f1ead6")
const SHEEP_FACE := Color("#4d4038")
const BIRD := Color("#8f7a66")
const BIRD_BELLY := Color("#e3d6c0")
const BEAK := Color("#d79a4a")
## Lasten in der Reihenfolge der Rohstoffe (Holz, Lehm, Wolle, Getreide, Erz).
const LOAD_COLORS: Array = [Color("#8a5d3a"), Color("#a9573a"), Color("#f1ead6"), Color("#dcb45e"), Color("#7b838c")]
const FORMEN: Array = ["circle", "triangle", "diamond", "square"]

const MASKE_HAUT := 1.0
const MASKE_HAAR := 2.0
const MASKE_STOFF := 3.0

static var _cache := {}
## SurfaceTools, die CUSTOM0 schon tragen (auch fremde, die teil() nutzen: Tiere, Helden, Räuber).
static var _custom := {}


# --- Bausteine ----------------------------------------------------------------------

static func teil(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, gelenk := 0, maske := 0.0, zeig := 0) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_mit_custom(st)
	st.set_smooth_group(-1)
	st.set_color(col)
	# Dieselbe Farbe roh in CUSTOM0: Der GLES3-/Web-Renderer multipliziert COLOR im Vertex-Shader mit der
	# Instanzfarbe des MultiMesh (ohne use_colors = 0 → schwarz) und rechnet sie anders um. CUSTOM0 kommt unverändert an.
	st.set_custom(0, Color(col.r, col.g, col.b, 1.0))
	st.set_uv(Vector2(gelenk, maske))
	st.set_uv2(Vector2(zeig, 0))
	for i in idx:
		st.add_vertex(xf * verts[i])


## CUSTOM0 (rohe Farbe) für dieses SurfaceTool einschalten, bevor die erste Ecke kommt.
static func _mit_custom(st: SurfaceTool) -> void:
	var id := st.get_instance_id()
	if not _custom.has(id):
		_custom[id] = true
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)


static func cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func ball(r: float, seg := 6, rings := 3) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func at(x: float, y: float, z: float, rot := Vector3.ZERO, scale := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled_local(scale), Vector3(x, y, z))


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mit_custom(st)
	return st


static func _end(st: SurfaceTool, rand: AABB) -> ArrayMesh:
	st.generate_normals()
	var mesh := st.commit()
	# Die Bewegung im Shader reicht über die Ruhepose hinaus (Arme hoch, Werkzeug, Sprung).
	mesh.custom_aabb = rand
	return mesh


static func flaechen(mesh: Mesh) -> int:
	var arrays := mesh.surface_get_arrays(0)
	var idx = arrays[Mesh.ARRAY_INDEX]
	if idx != null and (idx as PackedInt32Array).size() > 0:
		return (idx as PackedInt32Array).size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# --- Insulaner ----------------------------------------------------------------------

static func _beine(st: SurfaceTool, hose: Color, stiefel: Color) -> void:
	for side in [1.0, -1.0]:
		var bein := P.BL if side > 0.0 else P.BR
		var schien := P.SL if side > 0.0 else P.SR
		teil(st, box(0.17, 0.3, 0.18), at(side * 0.11, 0.43, 0), hose, bein)
		teil(st, box(0.15, 0.2, 0.16), at(side * 0.11, 0.22, 0), hose.darkened(0.08), schien)
		teil(st, box(0.18, 0.12, 0.27), at(side * 0.11, 0.06, 0.04), stiefel, P.FL if side > 0.0 else P.FR)


static func _arme(st: SurfaceTool, aermel: Color) -> void:
	for side in [1.0, -1.0]:
		var ober := P.OL if side > 0.0 else P.OR
		var unter := P.UL if side > 0.0 else P.UR
		var x: float = side * P.SCHULTER
		teil(st, box(0.125, 0.27, 0.135), at(x, 0.905, 0), aermel, ober, MASKE_STOFF)
		teil(st, box(0.11, 0.17, 0.12), at(x, 0.705, 0), aermel.darkened(0.07), unter, MASKE_STOFF)
		teil(st, box(0.1, 0.11, 0.11), at(x, 0.57, 0), SKIN, unter, MASKE_HAUT)


static func _kopf(st: SurfaceTool, haar := true) -> void:
	teil(st, cyl(0.07, 0.09, 0.08), at(0, 1.115, 0), SKIN.darkened(0.12), P.R, MASKE_HAUT)
	teil(st, ball(0.2), at(0, 1.31, 0), SKIN, P.K, MASKE_HAUT)
	teil(st, box(0.06, 0.06, 0.07), at(0, 1.285, 0.2), SKIN.darkened(0.1), P.K, MASKE_HAUT)
	for side in [1.0, -1.0]:
		teil(st, box(0.036, 0.042, 0.02), at(side * 0.078, 1.335, 0.178), EYE, P.K)
	if haar:
		teil(st, box(0.33, 0.17, 0.16), at(0, 1.35, -0.115), HAIR, P.K, MASKE_HAAR)
		teil(st, box(0.3, 0.07, 0.25), at(0, 1.455, -0.03), HAIR, P.K, MASKE_HAAR)


## Hut in Form und Farbe des Volks.
static func _hut(st: SurfaceTool, col: Color, form: String) -> void:
	var dark := col.darkened(0.25)
	match form:
		"circle":
			teil(st, cyl(0.345, 0.36, 0.06, 8), at(0, 1.5, 0), col, P.K)
			teil(st, cyl(0.15, 0.195, 0.18, 8), at(0, 1.61, 0), dark, P.K)
		"triangle":
			teil(st, cyl(0.0, 0.32, 0.5, 5), at(0, 1.73, 0), col, P.K)
			teil(st, cyl(0.33, 0.33, 0.045, 5), at(0, 1.49, 0), dark, P.K)
		"diamond":
			teil(st, cyl(0.0, 0.31, 0.33, 4), at(0, 1.705, 0, Vector3(0, PI * 0.25, 0)), col, P.K)
			teil(st, cyl(0.31, 0.15, 0.135, 4), at(0, 1.48, 0, Vector3(0, PI * 0.25, 0)), dark, P.K)
		_:
			teil(st, box(0.52, 0.09, 0.52), at(0, 1.51, 0), dark, P.K)
			teil(st, box(0.375, 0.225, 0.375), at(0, 1.66, 0), col, P.K)


## Werkzeuge in der rechten Hand: Griff am Handgelenk, Stiel in der Ruhepose nach +Z, Schneide nach -Y.
## Sichtbar ist immer nur das Werkzeug der laufenden Tätigkeit.
static func _werkzeuge(st: SurfaceTool) -> void:
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	var quer := Vector3(PI * 0.5, 0, 0)
	# Axt
	teil(st, cyl(0.022, 0.026, 0.66, 5), at(h.x, h.y, 0.2, quer), WOOD, P.HR, 0.0, P.WZ_AXT)
	teil(st, box(0.045, 0.2, 0.13), at(h.x, h.y - 0.075, 0.46), STEEL, P.HR, 0.0, P.WZ_AXT)
	teil(st, box(0.02, 0.06, 0.16), at(h.x, h.y - 0.19, 0.46), STEEL.lightened(0.25), P.HR, 0.0, P.WZ_AXT)
	# Hacke
	teil(st, cyl(0.022, 0.026, 0.74, 5), at(h.x, h.y, 0.24, quer), WOOD, P.HR, 0.0, P.WZ_HACKE)
	teil(st, box(0.055, 0.3, 0.07), at(h.x, h.y, 0.6), STEEL.darkened(0.15), P.HR, 0.0, P.WZ_HACKE)
	teil(st, cyl(0.0, 0.036, 0.16, 4), at(h.x, h.y - 0.23, 0.6, Vector3(PI, 0, 0)), STEEL, P.HR, 0.0, P.WZ_HACKE)
	teil(st, cyl(0.0, 0.036, 0.16, 4), at(h.x, h.y + 0.23, 0.6), STEEL, P.HR, 0.0, P.WZ_HACKE)
	# Spaten
	teil(st, cyl(0.02, 0.024, 0.86, 5), at(h.x, h.y, 0.2, quer), WOOD, P.HR, 0.0, P.WZ_SPATEN)
	teil(st, box(0.11, 0.03, 0.04), at(h.x, h.y, -0.24), WOOD.darkened(0.15), P.HR, 0.0, P.WZ_SPATEN)
	teil(st, box(0.19, 0.028, 0.26), at(h.x, h.y, 0.76), STEEL.darkened(0.1), P.HR, 0.0, P.WZ_SPATEN)
	# Sichel: kurzer Griff, Klinge als Bogen aus drei Stücken
	teil(st, cyl(0.022, 0.024, 0.16, 5), at(h.x, h.y, 0.03, quer), WOOD, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.05, 0.16), at(h.x, h.y - 0.03, 0.18, Vector3(0.4, 0, 0)), STEEL, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.05, 0.17), at(h.x, h.y - 0.13, 0.27, Vector3(1.2, 0, 0)), STEEL, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.045, 0.15), at(h.x, h.y - 0.25, 0.25, Vector3(2.1, 0, 0)), STEEL.lightened(0.2), P.HR, 0.0, P.WZ_SICHEL)
	# Schere (Bügelschere für die Schafe)
	teil(st, box(0.03, 0.025, 0.24), at(h.x + 0.025, h.y, 0.16, Vector3(0, -0.1, 0)), STEEL, P.HR, 0.0, P.WZ_SCHERE)
	teil(st, box(0.03, 0.025, 0.24), at(h.x - 0.025, h.y, 0.16, Vector3(0, 0.1, 0)), STEEL.darkened(0.12), P.HR, 0.0, P.WZ_SCHERE)
	teil(st, box(0.09, 0.03, 0.04), at(h.x, h.y, 0.0), STEEL.darkened(0.25), P.HR, 0.0, P.WZ_SCHERE)
	# Hammer
	teil(st, cyl(0.022, 0.026, 0.4, 5), at(h.x, h.y, 0.13, quer), WOOD, P.HR, 0.0, P.WZ_HAMMER)
	teil(st, box(0.1, 0.22, 0.11), at(h.x, h.y, 0.34), STEEL.darkened(0.2), P.HR, 0.0, P.WZ_HAMMER)
	# Saatbeutel an der linken Hüfte mit Riemen über die Brust
	teil(st, ball(0.13, 6, 3), at(0.25, 0.66, 0.08, Vector3.ZERO, Vector3(0.8, 1.0, 1.0)), SACK, P.R, 0.0, P.WZ_SAAT)
	teil(st, box(0.05, 0.62, 0.02), at(0.02, 0.86, 0.215, Vector3(-0.17, 0, -0.62)), LEATHER, P.R, 0.0, P.WZ_SAAT)
	teil(st, cyl(0.1, 0.1, 0.02, 6), at(0.25, 0.76, 0.08), STRAW, P.R, 0.0, P.WZ_SAAT)
	# Kiepe auf dem Rücken mit zwei Gurten
	teil(st, cyl(0.23, 0.16, 0.46, 6), at(0, 0.9, -0.36), STRAW.darkened(0.12), P.LA, 0.0, P.WZ_KIEPE)
	teil(st, cyl(0.245, 0.235, 0.05, 6), at(0, 1.13, -0.36), STRAW.darkened(0.3), P.LA, 0.0, P.WZ_KIEPE)
	teil(st, cyl(0.2, 0.2, 0.02, 6), at(0, 1.1, -0.36), STRAW.darkened(0.5), P.LA, 0.0, P.WZ_KIEPE)
	for side in [1.0, -1.0]:
		teil(st, box(0.05, 0.42, 0.02), at(side * 0.12, 0.87, 0.222, Vector3(-0.15, 0, 0)), LEATHER, P.R, 0.0, P.WZ_KIEPE)


## Der Insulaner. art: "kittel" (Hose und Kittel) oder "kleid" (langes Kleid mit Schürze und Kopftuch).
## Je Volk ein Mesh: Hut und Gürtel tragen Farbe und Form des Volks.
static func insulaner(col: Color, form: String, art := "kittel") -> ArrayMesh:
	var key := "i_%s_%s_%s" % [col.to_html(false), form, art]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	if art == "kleid":
		_beine(st, DRESS.darkened(0.3), BOOT)
		teil(st, cyl(0.19, 0.3, 0.72, 6), at(0, 0.72, 0), DRESS, P.R, MASKE_STOFF)
		teil(st, cyl(0.2, 0.235, 0.2, 6), at(0, 0.98, 0), TUNIC, P.R)
		_arme(st, DRESS.darkened(0.06))
		_kopf(st, false)
		# Kopftuch unter dem Hut, hinten ein Knoten
		teil(st, box(0.36, 0.2, 0.2), at(0, 1.35, -0.1), TUNIC.darkened(0.04), P.K)
		teil(st, box(0.14, 0.12, 0.1), at(0, 1.23, -0.2), TUNIC.darkened(0.12), P.K)
	else:
		_beine(st, TROUSERS, BOOT)
		teil(st, cyl(0.19, 0.27, 0.56, 6), at(0, 0.8, 0), TUNIC, P.R, MASKE_STOFF)
		_arme(st, TUNIC.darkened(0.06))
		_kopf(st)
	teil(st, cyl(0.1, 0.19, 0.05, 6), at(0, 1.1, 0), TUNIC.darkened(0.1), P.R)
	teil(st, cyl(0.258, 0.27, 0.085, 6), at(0, 0.645, 0), col, P.R)
	_hut(st, col, form)
	_werkzeuge(st)
	var mesh := _end(st, AABB(Vector3(-1.5, -0.6, -1.5), Vector3(3.0, 3.4, 3.0)))
	_cache[key] = mesh
	return mesh


## Der Wächter: Lederwams, Helm mit Zier in der Form des Volks, Schild in der Volksfarbe, Speer.
static func waechter(col: Color, form: String) -> ArrayMesh:
	var key := "w_%s_%s" % [col.to_html(false), form]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var dark := col.darkened(0.25)
	_beine(st, TROUSERS.darkened(0.1), BOOT)
	teil(st, cyl(0.2, 0.275, 0.56, 6), at(0, 0.8, 0), LEATHER, P.R)
	teil(st, cyl(0.21, 0.24, 0.16, 6), at(0, 1.0, 0), LEATHER.darkened(0.18), P.R)
	teil(st, cyl(0.1, 0.2, 0.05, 6), at(0, 1.1, 0), LEATHER.darkened(0.3), P.R)
	teil(st, cyl(0.262, 0.274, 0.085, 6), at(0, 0.645, 0), col, P.R)
	_arme(st, LEATHER.lightened(0.08))
	for side in [1.0, -1.0]:
		teil(st, box(0.16, 0.08, 0.17), at(side * P.SCHULTER, 1.02, 0), LEATHER.darkened(0.3), P.OL if side > 0.0 else P.OR)
	_kopf(st, false)
	# Helm mit Nasenschutz und Nackenleder
	teil(st, cyl(0.15, 0.218, 0.17, 6), at(0, 1.44, 0), STEEL, P.K)
	teil(st, cyl(0.218, 0.225, 0.035, 6), at(0, 1.355, 0), STEEL.darkened(0.2), P.K)
	teil(st, box(0.04, 0.13, 0.03), at(0, 1.31, 0.205), STEEL.darkened(0.2), P.K)
	teil(st, box(0.3, 0.16, 0.05), at(0, 1.27, -0.19), LEATHER.darkened(0.25), P.K)
	match form:
		"circle":
			teil(st, ball(0.085, 6, 3), at(0, 1.585, 0), col, P.K)
		"triangle":
			teil(st, cyl(0.0, 0.1, 0.24, 5), at(0, 1.645, 0), col, P.K)
		"diamond":
			teil(st, cyl(0.0, 0.1, 0.13, 4), at(0, 1.66, 0, Vector3(0, PI * 0.25, 0)), col, P.K)
			teil(st, cyl(0.1, 0.03, 0.07, 4), at(0, 1.56, 0, Vector3(0, PI * 0.25, 0)), dark, P.K)
		_:
			teil(st, box(0.15, 0.13, 0.15), at(0, 1.59, 0), col, P.K)
	# Schild am linken Unterarm, außen: runde Tafel mit Rand und Buckel
	var hoch := Vector3(0, 0, PI * 0.5)
	var sx := P.SCHULTER + 0.085
	teil(st, cyl(0.31, 0.31, 0.035, 8), at(sx, 0.69, 0, hoch), dark, P.UL)
	teil(st, cyl(0.27, 0.27, 0.03, 8), at(sx + 0.012, 0.69, 0, hoch), col, P.UL)
	teil(st, ball(0.07, 6, 2), at(sx + 0.025, 0.69, 0), STEEL, P.UL)
	# Speer in der rechten Hand: Schaft in der Ruhepose nach +Z
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	var quer := Vector3(PI * 0.5, 0, 0)
	teil(st, cyl(0.02, 0.024, 2.0, 5), at(h.x, h.y, 0.24, quer), WOOD, P.HR)
	teil(st, cyl(0.0, 0.05, 0.24, 4), at(h.x, h.y, 1.36, quer), STEEL, P.HR)
	teil(st, cyl(0.034, 0.034, 0.05, 5), at(h.x, h.y, 1.22, quer), col, P.HR)
	var mesh := _end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


## Was in der Kiepe liegt (0 Holz, 1 Lehm, 2 Wolle, 3 Getreide, 4 Erz). Gleiches Material, gleiche
## INSTANCE_CUSTOM-Werte und gleiche Lage wie die Figur: dann sitzt die Last bei jeder Bewegung richtig.
static func last(r: int) -> ArrayMesh:
	var key := "l_%d" % r
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var c: Color = LOAD_COLORS[clampi(r, 0, LOAD_COLORS.size() - 1)]
	var y := 1.13
	var z := -0.36
	match r:
		0:
			for i in 3:
				var x := (i - 1) * 0.11
				teil(st, cyl(0.055, 0.055, 0.52, 6), at(x, y + 0.14, z + 0.02 * (i % 2), Vector3(0.12 * (i - 1), 0, 0.1 * (i - 1))), c, P.LA)
				teil(st, cyl(0.056, 0.056, 0.012, 6), at(x + 0.026 * (i - 1), y + 0.4, z + 0.02 * (i % 2) + 0.03 * (i - 1)), c.lightened(0.35), P.LA)
		1:
			teil(st, box(0.26, 0.09, 0.14), at(0, y + 0.03, z), c, P.LA)
			teil(st, box(0.26, 0.09, 0.14), at(0.01, y + 0.125, z, Vector3(0, 0.5, 0)), c.lightened(0.08), P.LA)
			teil(st, box(0.2, 0.08, 0.13), at(-0.01, y + 0.21, z, Vector3(0, -0.3, 0)), c.darkened(0.06), P.LA)
		2:
			teil(st, ball(0.17, 6, 3), at(0, y + 0.08, z), c, P.LA)
			teil(st, ball(0.12, 5, 3), at(0.12, y + 0.06, z + 0.03), c.darkened(0.05), P.LA)
			teil(st, ball(0.11, 5, 3), at(-0.11, y + 0.07, z - 0.03), c.darkened(0.03), P.LA)
		3:
			teil(st, cyl(0.17, 0.07, 0.34, 6), at(0, y + 0.19, z), c, P.LA)
			teil(st, cyl(0.08, 0.08, 0.05, 6), at(0, y + 0.07, z), Color("#8a5d3a"), P.LA)
			teil(st, cyl(0.12, 0.05, 0.26, 5), at(0.1, y + 0.13, z + 0.04, Vector3(0, 0, -0.5)), c.darkened(0.07), P.LA)
		_:
			teil(st, ball(0.15, 5, 2), at(0, y + 0.07, z), c, P.LA)
			teil(st, ball(0.1, 4, 2), at(0.12, y + 0.05, z + 0.04), c.lightened(0.12), P.LA)
			teil(st, ball(0.09, 4, 2), at(-0.1, y + 0.04, z - 0.05), c.darkened(0.1), P.LA)
	var mesh := _end(st, AABB(Vector3(-1.5, -0.6, -1.5), Vector3(3.0, 3.4, 3.0)))
	_cache[key] = mesh
	return mesh


# --- Tiere --------------------------------------------------------------------------

## Schaf der Heide: Wollkörper, dunkles Gesicht und dunkle Beine. Etwa 0,95 hoch, 1,2 lang.
static func schaf() -> ArrayMesh:
	if _cache.has("schaf"):
		return _cache["schaf"]
	var st := _begin()
	teil(st, ball(0.36, 7, 4), at(0, 0.62, -0.02, Vector3.ZERO, Vector3(0.95, 0.86, 1.36)), WOOL, T.S_RUMPF, MASKE_STOFF)
	teil(st, ball(0.22, 6, 3), at(0, 0.83, 0.2, Vector3.ZERO, Vector3(1.1, 0.8, 1.0)), WOOL.darkened(0.04), T.S_RUMPF, MASKE_STOFF)
	teil(st, ball(0.2, 6, 3), at(0, 0.8, -0.26, Vector3.ZERO, Vector3(1.15, 0.8, 1.0)), WOOL.darkened(0.06), T.S_RUMPF, MASKE_STOFF)
	teil(st, cyl(0.1, 0.15, 0.3, 6), at(0, 0.8, 0.42, Vector3(0.75, 0, 0)), WOOL.darkened(0.08), T.S_HALS, MASKE_STOFF)
	teil(st, box(0.19, 0.19, 0.3), at(0, 0.9, 0.6, Vector3(0.25, 0, 0)), SHEEP_FACE, T.S_KOPF)
	teil(st, box(0.15, 0.12, 0.1), at(0, 0.84, 0.76, Vector3(0.25, 0, 0)), SHEEP_FACE.lightened(0.1), T.S_KOPF)
	teil(st, ball(0.12, 5, 2), at(0, 1.0, 0.52), WOOL, T.S_KOPF, MASKE_STOFF)
	for side in [1.0, -1.0]:
		teil(st, box(0.14, 0.04, 0.08), at(side * 0.16, 0.94, 0.5, Vector3(0, 0, -0.35 * side)), SHEEP_FACE, T.S_KOPF)
		teil(st, box(0.03, 0.03, 0.02), at(side * 0.075, 0.93, 0.74), EYE.lightened(0.5), T.S_KOPF)
	var beine := [[0.17, 0.28, T.S_VL], [-0.17, 0.28, T.S_VR], [0.17, -0.3, T.S_HL], [-0.17, -0.3, T.S_HR]]
	for b in beine:
		teil(st, box(0.09, 0.44, 0.09), at(b[0], 0.22, b[1]), SHEEP_FACE, b[2])
		teil(st, box(0.1, 0.05, 0.11), at(b[0], 0.025, float(b[1]) + 0.01), EYE, b[2])
	teil(st, ball(0.08, 5, 2), at(0, 0.66, -0.5), WOOL.darkened(0.05), T.S_SCHWANZ, MASKE_STOFF)
	var mesh := _end(st, AABB(Vector3(-1.2, -0.3, -1.4), Vector3(2.4, 2.0, 2.8)))
	_cache["schaf"] = mesh
	return mesh


## Kleiner Vogel: Flügel ausgebreitet gebaut (die Sitzposen legen sie an). Etwa 0,3 lang, Spannweite 0,6.
static func vogel() -> ArrayMesh:
	if _cache.has("vogel"):
		return _cache["vogel"]
	var st := _begin()
	teil(st, ball(0.07, 6, 3), at(0, 0.1, 0, Vector3(-0.25, 0, 0), Vector3(0.9, 0.85, 1.5)), BIRD, T.V_RUMPF, MASKE_STOFF)
	teil(st, ball(0.05, 5, 2), at(0, 0.082, 0.02, Vector3(-0.25, 0, 0), Vector3(0.9, 0.8, 1.3)), BIRD_BELLY, T.V_RUMPF)
	teil(st, ball(0.05, 6, 3), at(0, 0.16, 0.085), BIRD.darkened(0.12), T.V_KOPF, MASKE_STOFF)
	teil(st, cyl(0.0, 0.018, 0.05, 4), at(0, 0.155, 0.15, Vector3(PI * 0.5, 0, 0)), BEAK, T.V_KOPF)
	for side in [1.0, -1.0]:
		teil(st, box(0.012, 0.012, 0.008), at(side * 0.035, 0.172, 0.118), EYE, T.V_KOPF)
		var innen := T.V_FL_L if side > 0.0 else T.V_FL_R
		var aussen := T.V_SP_L if side > 0.0 else T.V_SP_R
		teil(st, box(0.14, 0.012, 0.11), at(side * 0.105, 0.125, -0.005), BIRD.darkened(0.1), innen, MASKE_STOFF)
		teil(st, box(0.14, 0.01, 0.085), at(side * 0.235, 0.125, -0.02, Vector3(0, -0.25 * side, 0)), BIRD.darkened(0.25), aussen, MASKE_STOFF)
		teil(st, box(0.008, 0.07, 0.008), at(side * 0.025, 0.035, 0.0), BEAK.darkened(0.25), T.V_BEINE)
		teil(st, box(0.022, 0.006, 0.04), at(side * 0.025, 0.003, 0.012), BEAK.darkened(0.25), T.V_BEINE)
	teil(st, box(0.07, 0.01, 0.13), at(0, 0.085, -0.14, Vector3(0.2, 0, 0)), BIRD.darkened(0.3), T.V_SCHWANZ, MASKE_STOFF)
	var mesh := _end(st, AABB(Vector3(-0.6, -0.3, -0.6), Vector3(1.2, 1.0, 1.2)))
	_cache["vogel"] = mesh
	return mesh
