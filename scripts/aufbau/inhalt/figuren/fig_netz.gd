extends RefCounted
## Modelle der Figuren-Bibliothek: Insulaner, Wächter, Lasten, Schaf und Vogel. Alles aus dem Code, Low Poly mit
## flachen Flächen und Farbe je Ecke, ohne Texturen und Konturen. Maße in Metern (Insulaner mit Hut etwa 1,8),
## Ursprung am Boden in der Mitte, Blick nach +Z. Jedes Modell ist ein Mesh für das Material aus fig_rig.gd.

const Grundform = preload("res://scripts/aufbau/inhalt/grundform.gd")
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

## UV2.y: Gruppe (0 = immer; siehe „Neue Bausteine“), aus der Variable `gruppe` beim Bauen.
static func teil(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, gelenk := 0, maske := 0.0, zeig := 0) -> void:
	var arrays := Grundform.arrays(mesh)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_mit_custom(st)
	st.set_smooth_group(-1)
	st.set_color(col)
	# Dieselbe Farbe roh in CUSTOM0: Der GLES3-/Web-Renderer multipliziert COLOR im Vertex-Shader mit der
	# Instanzfarbe des MultiMesh (ohne use_colors = 0 → schwarz) und rechnet sie anders um. CUSTOM0 kommt unverändert an.
	st.set_custom(0, Color(col.r, col.g, col.b, 1.0))
	st.set_uv(Vector2(gelenk, maske))
	st.set_uv2(Vector2(zeig, gruppe))
	for i in idx:
		st.add_vertex(xf * verts[i])


## CUSTOM0 (rohe Farbe) für dieses SurfaceTool einschalten, bevor die erste Ecke kommt.
static func _mit_custom(st: SurfaceTool) -> void:
	var id := st.get_instance_id()
	if not _custom.has(id):
		_custom[id] = true
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)


## Beim Bauen gesetzt: Zylinder ohne Deckel (Enden liegen in Gelenken, Stiefeln oder Ärmeln).
static var ohne_deckel := false
## Nur den unteren Deckel weglassen (er steckt im Stiefel, im Gesicht oder unter der Krempe).
static var ohne_boden := false


static func cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 0
	# Spitzen brauchen keinen Deckel; Glieder, deren Enden verdeckt sind, auch nicht (ohne_deckel).
	c.cap_top = top > 0.0 and not ohne_deckel
	c.cap_bottom = bottom > 0.0 and not ohne_deckel and not ohne_boden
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
	teil(st, cyl(0.022, 0.026, 0.66, 4), at(h.x, h.y, 0.2, quer), WOOD, P.HR, 0.0, P.WZ_AXT)
	teil(st, box(0.045, 0.2, 0.13), at(h.x, h.y - 0.075, 0.46), STEEL, P.HR, 0.0, P.WZ_AXT)
	teil(st, box(0.02, 0.06, 0.16), at(h.x, h.y - 0.19, 0.46), STEEL.lightened(0.25), P.HR, 0.0, P.WZ_AXT)
	# Hacke
	teil(st, cyl(0.022, 0.026, 0.74, 4), at(h.x, h.y, 0.24, quer), WOOD, P.HR, 0.0, P.WZ_HACKE)
	teil(st, box(0.055, 0.3, 0.07), at(h.x, h.y, 0.6), STEEL.darkened(0.15), P.HR, 0.0, P.WZ_HACKE)
	teil(st, cyl(0.0, 0.036, 0.16, 3), at(h.x, h.y - 0.23, 0.6, Vector3(PI, 0, 0)), STEEL, P.HR, 0.0, P.WZ_HACKE)
	teil(st, cyl(0.0, 0.036, 0.16, 3), at(h.x, h.y + 0.23, 0.6), STEEL, P.HR, 0.0, P.WZ_HACKE)
	# Spaten
	teil(st, cyl(0.02, 0.024, 0.86, 4), at(h.x, h.y, 0.2, quer), WOOD, P.HR, 0.0, P.WZ_SPATEN)
	teil(st, box(0.11, 0.03, 0.04), at(h.x, h.y, -0.24), WOOD.darkened(0.15), P.HR, 0.0, P.WZ_SPATEN)
	teil(st, box(0.19, 0.028, 0.26), at(h.x, h.y, 0.76), STEEL.darkened(0.1), P.HR, 0.0, P.WZ_SPATEN)
	# Sichel: kurzer Griff, Klinge als Bogen aus drei Stücken
	teil(st, cyl(0.022, 0.024, 0.16, 4), at(h.x, h.y, 0.03, quer), WOOD, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.05, 0.16), at(h.x, h.y - 0.03, 0.18, Vector3(0.4, 0, 0)), STEEL, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.05, 0.17), at(h.x, h.y - 0.13, 0.27, Vector3(1.2, 0, 0)), STEEL, P.HR, 0.0, P.WZ_SICHEL)
	teil(st, box(0.02, 0.045, 0.15), at(h.x, h.y - 0.25, 0.25, Vector3(2.1, 0, 0)), STEEL.lightened(0.2), P.HR, 0.0, P.WZ_SICHEL)
	# Schere (Bügelschere für die Schafe)
	teil(st, box(0.03, 0.025, 0.24), at(h.x + 0.025, h.y, 0.16, Vector3(0, -0.1, 0)), STEEL, P.HR, 0.0, P.WZ_SCHERE)
	teil(st, box(0.03, 0.025, 0.24), at(h.x - 0.025, h.y, 0.16, Vector3(0, 0.1, 0)), STEEL.darkened(0.12), P.HR, 0.0, P.WZ_SCHERE)
	teil(st, box(0.09, 0.03, 0.04), at(h.x, h.y, 0.0), STEEL.darkened(0.25), P.HR, 0.0, P.WZ_SCHERE)
	# Hammer
	teil(st, cyl(0.022, 0.026, 0.4, 4), at(h.x, h.y, 0.13, quer), WOOD, P.HR, 0.0, P.WZ_HAMMER)
	teil(st, box(0.1, 0.22, 0.11), at(h.x, h.y, 0.34), STEEL.darkened(0.2), P.HR, 0.0, P.WZ_HAMMER)
	# Saatbeutel an der linken Hüfte mit Riemen über die Brust
	teil(st, ball(0.13, 5, 2), at(0.25, 0.66, 0.08, Vector3.ZERO, Vector3(0.8, 1.0, 1.0)), SACK, P.R, 0.0, P.WZ_SAAT)
	teil(st, box(0.05, 0.62, 0.02), at(0.02, 0.86, 0.215, Vector3(-0.17, 0, -0.62)), LEATHER, P.R, 0.0, P.WZ_SAAT)
	ohne_deckel = true
	teil(st, cyl(0.1, 0.1, 0.02, 5), at(0.25, 0.76, 0.08), STRAW, P.R, 0.0, P.WZ_SAAT)
	ohne_deckel = false
	# Kiepe auf dem Rücken mit zwei Gurten
	teil(st, cyl(0.23, 0.16, 0.46, 6), at(0, 0.9, -0.36), STRAW.darkened(0.12), P.LA, 0.0, P.WZ_KIEPE)
	ohne_deckel = true
	teil(st, cyl(0.245, 0.235, 0.05, 6), at(0, 1.13, -0.36), STRAW.darkened(0.3), P.LA, 0.0, P.WZ_KIEPE)
	ohne_deckel = false
	teil(st, box(0.3, 0.02, 0.3), at(0, 1.1, -0.36), STRAW.darkened(0.5), P.LA, 0.0, P.WZ_KIEPE)
	for side in [1.0, -1.0]:
		teil(st, box(0.05, 0.42, 0.02), at(side * 0.12, 0.87, 0.222, Vector3(-0.15, 0, 0)), LEATHER, P.R, 0.0, P.WZ_KIEPE)


# --- Neue Bausteine (Insulaner und Wächter ab Fassung 2) --------------------------------
# Verjüngte Glieder statt Kästen, Hände mit Daumen an den Handgelenken, ein Rumpf aus Hüfte, Bauch und Brust,
# Kopf mit Ohren, Brauen, Wangen und Mund. Die alten Bausteine oben (_beine, _arme, _kopf) bleiben unverändert für
# Helden und Räuber. Gruppen (UV2.y) lassen den Shader aus dem Keim wählen: 1 Bauch, 2 Brust (Körperbau),
# 10..13 Frisur, 20..23 Bart; nicht gewählte Teile fallen auf ihr Gelenk zusammen (wie ein nicht gezeigtes Werkzeug).

const G_BAUCH := 1
const G_BRUST := 2
const G_HAAR := 10
const G_BART := 20
const MUND := Color("#a86a58")
const LEINEN := Color("#f3ead8")

## Gruppe für die folgenden teil()-Aufrufe (0 = immer sichtbar, kein Körperbau).
static var gruppe := 0


static func _oval(x: float, y: float, z: float, tief := 0.8, rot := Vector3.ZERO) -> Transform3D:
	return at(x, y, z, rot, Vector3(1.0, 1.0, tief))


static func _beine2(st: SurfaceTool, hose: Color, stiefel: Color, umschlag := Color(0, 0, 0, 0)) -> void:
	var sohle := stiefel.darkened(0.35)
	for side in [1.0, -1.0]:
		var bein := P.BL if side > 0.0 else P.BR
		var schien := P.SL if side > 0.0 else P.SR
		var fuss := P.FL if side > 0.0 else P.FR
		var x: float = side * 0.11
		ohne_deckel = true
		teil(st, cyl(0.088, 0.072, 0.3, 8), _oval(x, 0.43, 0.0, 0.92), hose, bein, MASKE_STOFF)
		# Fassung 3: Wade und Fessel statt eines Kegels; das Knie ist eine Kugel am Schienbein und schließt die Beuge.
		teil(st, cyl(0.068, 0.075, 0.1, 8), _oval(x, 0.27, -0.004, 0.97), hose.darkened(0.05), schien, MASKE_STOFF)
		teil(st, cyl(0.075, 0.057, 0.13, 8), _oval(x, 0.155, -0.004, 0.97), hose.darkened(0.07), schien, MASKE_STOFF)
		ohne_deckel = false
		teil(st, ball(0.073, 6, 1), at(x, 0.305, 0.004, Vector3.ZERO, Vector3(1.0, 0.85, 1.0)), hose.darkened(0.025), schien, MASKE_STOFF)
		if umschlag.a > 0.0:
			teil(st, cyl(0.072, 0.074, 0.045, 8), at(x, 0.16, 0.0), umschlag, schien, MASKE_STOFF)
		# Stiefel: Schaft mit Rand, Rist mit Riemen, runde Kappe, Sohle (wie früher von Ferse -0,095 bis Spitze 0,175).
		ohne_deckel = true
		teil(st, cyl(0.066, 0.07, 0.11, 8), at(x, 0.115, -0.005), stiefel, fuss)
		if umschlag.a <= 0.0:
			teil(st, cyl(0.071, 0.069, 0.028, 8), at(x, 0.158, -0.005), stiefel.lightened(0.09), fuss)
		ohne_deckel = false
		teil(st, box(0.13, 0.075, 0.2), at(x, 0.05, 0.0), stiefel, fuss)
		teil(st, cyl(0.065, 0.065, 0.13, 7), at(x, 0.045, 0.1, Vector3(0, 0, PI * 0.5), Vector3(1.0, 1.0, 0.85)), stiefel.lightened(0.04), fuss)
		teil(st, box(0.136, 0.022, 0.05), at(x, 0.083, 0.035, Vector3(0.25, 0, 0)), stiefel.darkened(0.22), fuss)
		teil(st, box(0.145, 0.022, 0.268), at(x, 0.011, 0.039), sohle, fuss)


static func _arme2(st: SurfaceTool, aermel: Color, stulpe := Color(0, 0, 0, 0)) -> void:
	var rand := stulpe if stulpe.a > 0.0 else aermel.darkened(0.12)
	for side in [1.0, -1.0]:
		var ober := P.OL if side > 0.0 else P.OR
		var unter := P.UL if side > 0.0 else P.UR
		var hand := P.HL if side > 0.0 else P.HR
		var x: float = side * P.SCHULTER
		teil(st, ball(0.088, 6, 2), at(x - side * 0.01, 1.0, 0.0, Vector3.ZERO, Vector3(1.0, 0.85, 1.0)), aermel, ober, MASKE_STOFF)
		ohne_deckel = true
		teil(st, cyl(0.07, 0.06, 0.22, 8), at(x, 0.89, 0.0), aermel, ober, MASKE_STOFF)
		teil(st, cyl(0.062, 0.05, 0.19, 8), at(x, 0.7, 0.0), aermel.darkened(0.06), unter, MASKE_STOFF)
		teil(st, cyl(0.063, 0.063, 0.035, 8), at(x, 0.615, 0.0), rand, unter, MASKE_STOFF)
		ohne_deckel = false
		# Fassung 3: Ellbogen als Kugel am Unterarm (schließt die Beuge).
		teil(st, ball(0.062, 6, 1), at(x, 0.782, -0.004, Vector3.ZERO, Vector3(1.0, 0.9, 1.0)), aermel.darkened(0.03), unter, MASKE_STOFF)
		# Hand: Ballen, zwei Fingergruppen (die hinteren etwas mehr gekrümmt), Daumen in zwei Gliedern nach vorn innen.
		teil(st, box(0.07, 0.07, 0.085), at(x, 0.555, 0.0), SKIN, hand, MASKE_HAUT)
		teil(st, box(0.06, 0.056, 0.04), at(x, 0.508, 0.026, Vector3(0.14, 0, 0)), SKIN.darkened(0.04), hand, MASKE_HAUT)
		teil(st, box(0.058, 0.048, 0.036), at(x - side * 0.004, 0.512, -0.017, Vector3(0.26, 0, side * -0.12)), SKIN.darkened(0.07), hand, MASKE_HAUT)
		teil(st, box(0.03, 0.04, 0.032), at(x - side * 0.024, 0.552, 0.048, Vector3(0.3, 0, side * 0.25)), SKIN.darkened(0.05), hand, MASKE_HAUT)
		teil(st, box(0.026, 0.036, 0.028), at(x - side * 0.034, 0.522, 0.062, Vector3(0.55, 0, side * 0.4)), SKIN.darkened(0.08), hand, MASKE_HAUT)


## Kopf mit Gesicht. Frisuren und Bärte kommen als Varianten dazu (_haare, _bart).
static func _kopf2(st: SurfaceTool) -> void:
	ohne_deckel = true
	teil(st, cyl(0.062, 0.075, 0.09, 6), at(0, 1.12, -0.005), SKIN.darkened(0.1), P.K, MASKE_HAUT)
	ohne_deckel = false
	# Fassung 3: Schädel und Kiefer feiner gerundet, Kinn, Nase mit Flügeln.
	teil(st, ball(0.19, 10, 4), at(0, 1.305, 0.0, Vector3.ZERO, Vector3(1.0, 1.05, 0.95)), SKIN, P.K, MASKE_HAUT)
	teil(st, ball(0.15, 7, 3), at(0, 1.235, 0.035, Vector3.ZERO, Vector3(1.0, 0.75, 0.95)), SKIN, P.K, MASKE_HAUT)
	teil(st, box(0.085, 0.04, 0.04), at(0, 1.16, 0.135, Vector3(-0.25, 0, 0)), SKIN.darkened(0.03), P.K, MASKE_HAUT)
	ohne_boden = true
	teil(st, cyl(0.018, 0.034, 0.075, 5), at(0, 1.282, 0.2, Vector3(PI * 0.5 + 0.25, 0, 0)), SKIN.darkened(0.08), P.K, MASKE_HAUT)
	ohne_boden = false
	teil(st, box(0.06, 0.022, 0.03), at(0, 1.262, 0.186), SKIN.darkened(0.11), P.K, MASKE_HAUT)
	for side in [1.0, -1.0]:
		teil(st, box(0.035, 0.07, 0.05), at(side * 0.188, 1.3, -0.005, Vector3(0, 0, side * 0.15)), SKIN.darkened(0.1), P.K, MASKE_HAUT)
		teil(st, box(0.012, 0.035, 0.024), at(side * 0.207, 1.302, 0.0, Vector3(0, 0, side * 0.15)), SKIN.darkened(0.2), P.K, MASKE_HAUT)
		teil(st, box(0.034, 0.044, 0.02), at(side * 0.07, 1.332, 0.172), EYE, P.K)
		teil(st, box(0.064, 0.016, 0.022), at(side * 0.072, 1.378, 0.172, Vector3(0, 0, side * -0.12)), HAIR.darkened(0.1), P.K, MASKE_HAAR)
	teil(st, box(0.05, 0.012, 0.012), at(0, 1.215, 0.172), MUND, P.K, MASKE_HAUT)


## Lage der Haarkappe: eine Kugel, nach hinten oben versetzt, sodass Stirn, Gesicht und Ohren frei bleiben.
static func _haarkappe() -> Transform3D:
	return at(0, 1.385, -0.04, Vector3.ZERO, Vector3(1.02, 0.8, 1.0))


## Vier Frisuren (Gruppe 10..13): kurz, Schopf bis in den Nacken, Zopf, fast kahl. lang = false lässt die
## Haare unter einem Kopftuch weg und zeigt nur Zopf oder Knoten.
static func _haare(st: SurfaceTool, lang := true) -> void:
	var h := HAIR
	if lang:
		# Fassung 3: Die Haare liegen als Kappe um den Hinterkopf statt als Kästen.
		gruppe = G_HAAR
		teil(st, ball(0.205, 8, 2), _haarkappe(), h, P.K, MASKE_HAAR)
		teil(st, box(0.2, 0.035, 0.05), at(0, 1.452, 0.105, Vector3(0.5, 0, 0)), h.darkened(0.06), P.K, MASKE_HAAR)
		gruppe = G_HAAR + 1
		teil(st, ball(0.205, 8, 2), _haarkappe(), h, P.K, MASKE_HAAR)
		teil(st, box(0.36, 0.2, 0.13), at(0, 1.22, -0.13, Vector3(0.12, 0, 0)), h.darkened(0.04), P.K, MASKE_HAAR)
		for side in [1.0, -1.0]:
			teil(st, box(0.05, 0.16, 0.1), at(side * 0.175, 1.33, 0.06), h, P.K, MASKE_HAAR)
		gruppe = G_HAAR + 3
		teil(st, box(0.36, 0.12, 0.14), at(0, 1.3, -0.12), h, P.K, MASKE_HAAR)
	gruppe = G_HAAR + 2
	if lang:
		teil(st, ball(0.205, 8, 2), _haarkappe(), h, P.K, MASKE_HAAR)
	teil(st, ball(0.07, 5, 2), at(0, 1.27, -0.2), h, P.K, MASKE_HAAR)
	ohne_deckel = true
	teil(st, cyl(0.045, 0.025, 0.2, 4), at(0, 1.13, -0.215, Vector3(-0.2, 0, 0)), h, P.K, MASKE_HAAR)
	teil(st, cyl(0.03, 0.03, 0.03, 4), at(0, 1.025, -0.24), Color("#b8865a"), P.K)
	ohne_deckel = false
	if not lang:
		gruppe = G_HAAR + 1
		teil(st, ball(0.085, 5, 2), at(0, 1.33, -0.21), h, P.K, MASKE_HAAR)
	gruppe = 0


## Bärte (Gruppe 20..23): keiner, Vollbart, Schnurrbart, keiner.
static func _bart(st: SurfaceTool) -> void:
	gruppe = G_BART + 1
	teil(st, box(0.27, 0.1, 0.12), at(0, 1.215, 0.115), HAIR, P.K, MASKE_HAAR)
	teil(st, cyl(0.0, 0.1, 0.12, 5), at(0, 1.125, 0.13, Vector3(PI, 0, 0), Vector3(1.2, 1.0, 0.8)), HAIR, P.K, MASKE_HAAR)
	gruppe = G_BART + 2
	for side in [1.0, -1.0]:
		teil(st, box(0.075, 0.03, 0.03), at(side * 0.04, 1.245, 0.19, Vector3(0, 0, side * -0.3)), HAIR, P.K, MASKE_HAAR)
	gruppe = 0


## Rumpf: Hüfte (am Becken), Kittel mit Saum, Bauch und Brust (Körperbau), Schulterpasse. weite: Kittel breiter.
static func _rumpf(st: SurfaceTool, hose: Color, kittel: Color, guertel: Color, weite := 0.0) -> void:
	var w := 1.0 + weite
	# Innen liegende Deckel sieht man nie: weglassen.
	ohne_deckel = true
	teil(st, cyl(0.2 * w, 0.205 * w, 0.14, 10), _oval(0, 0.6, 0, 0.8), hose, P.W, MASKE_STOFF)
	gruppe = G_BAUCH
	teil(st, cyl(0.218 * w, 0.255 * w, 0.2, 10), _oval(0, 0.63, 0.005, 0.8), kittel, P.R, MASKE_STOFF)
	teil(st, cyl(0.205 * w, 0.218 * w, 0.17, 10), _oval(0, 0.8, 0.0, 0.8), kittel, P.R, MASKE_STOFF)
	teil(st, cyl(0.214 * w, 0.214 * w, 0.055, 10), _oval(0, 0.73, 0.0, 0.83), guertel, P.R)
	gruppe = G_BRUST
	teil(st, cyl(0.222 * w, 0.205 * w, 0.2, 10), _oval(0, 0.965, 0.0, 0.78), kittel, P.R, MASKE_STOFF)
	ohne_deckel = false
	gruppe = G_BAUCH
	teil(st, cyl(0.258 * w, 0.258 * w, 0.03, 10), _oval(0, 0.54, 0.005, 0.8), kittel.darkened(0.1), P.R, MASKE_STOFF)
	teil(st, box(0.06, 0.05, 0.02), at(0, 0.73, 0.18), STEEL.lightened(0.1), P.R)
	gruppe = 0
	ohne_deckel = true
	teil(st, cyl(0.11, 0.21 * w, 0.075, 10), _oval(0, 1.1, 0.0, 0.82), kittel.darkened(0.04), P.R, MASKE_STOFF)
	ohne_deckel = false
	# Fassung 3: Halsausschnitt mit zwei Kragenecken.
	for side in [1.0, -1.0]:
		teil(st, box(0.085, 0.022, 0.05), at(side * 0.05, 1.118, 0.098, Vector3(0.5, 0, side * -0.55)), kittel.darkened(0.13), P.R, MASKE_STOFF)


## Der Insulaner. art: "kittel" (Hose und Kittel) oder "kleid" (langes Kleid mit Schürze und Kopftuch).
## Je Volk ein Mesh mit eigener Tracht; Hut und Gürtel tragen Farbe und Form des Volks.
##   circle Handelsliga: Krempenhut mit Feder, Schärpe, Geldbeutel, Halskrause
##   triangle Bergvolk: Gugel mit Schulterkragen, Lederschurz, kräftiger Wuchs
##   diamond Waldläufer: Moosgrüner Kittel, Umhang mit Kapuze im Nacken, Messer am Gürtel
##   square Seefahrerbund: Streifenhemd, Halstuch, hochgekrempelte Hose, flache Mütze
static func insulaner(col: Color, form: String, art := "kittel") -> ArrayMesh:
	var key := "i_%s_%s_%s" % [col.to_html(false), form, art]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var t := _tracht(col, form)
	if art == "kleid":
		var kleid: Color = t.kleid
		_beine2(st, kleid.darkened(0.3), BOOT)
		teil(st, cyl(0.2, 0.205, 0.14, 8), _oval(0, 0.6, 0, 0.8), kleid.darkened(0.2), P.W, MASKE_STOFF)
		gruppe = G_BAUCH
		teil(st, cyl(0.21, 0.315, 0.52, 8), _oval(0, 0.58, 0.0, 0.85), kleid, P.R, MASKE_STOFF)
		teil(st, cyl(0.318, 0.318, 0.035, 8), _oval(0, 0.33, 0.0, 0.85), kleid.darkened(0.12), P.R, MASKE_STOFF)
		teil(st, box(0.3, 0.46, 0.03), at(0, 0.6, 0.215, Vector3(-0.12, 0, 0)), LEINEN, P.R)
		teil(st, cyl(0.212, 0.212, 0.05, 8), _oval(0, 0.82, 0.0, 0.83), col, P.R)
		gruppe = G_BRUST
		teil(st, cyl(0.215, 0.2, 0.2, 8), _oval(0, 0.95, 0.0, 0.78), t.mieder, P.R, MASKE_STOFF)
		gruppe = 0
		for i in 3:
			teil(st, box(0.07, 0.012, 0.012), at(0, 0.89 + i * 0.05, 0.165, Vector3(0, 0, 0.5 * (1 - 2 * (i % 2)))), LEINEN, P.R)
		teil(st, cyl(0.11, 0.2, 0.075, 8), _oval(0, 1.09, 0.0, 0.82), LEINEN, P.R, MASKE_STOFF)
		_arme2(st, kleid.lightened(0.05), LEINEN)
		_kopf2(st)
		_haare(st, false)
		# Kopftuch unter dem Hut, hinten ein Knoten
		teil(st, box(0.37, 0.24, 0.22), at(0, 1.36, -0.09), t.tuch, P.K, MASKE_STOFF)
		teil(st, box(0.34, 0.06, 0.3), at(0, 1.455, 0.0), t.tuch, P.K, MASKE_STOFF)
		teil(st, box(0.12, 0.1, 0.08), at(0, 1.22, -0.2), t.tuch.darkened(0.12), P.K)
	else:
		_beine2(st, t.hose, t.stiefel, t.umschlag)
		_rumpf(st, t.hose, t.kittel, col, t.weite)
		_arme2(st, t.aermel)
		_kopf2(st)
		_haare(st)
		_bart(st)
	_zier(st, col, form, art)
	_hut2(st, col, form)
	_werkzeuge(st)
	var mesh := _end(st, AABB(Vector3(-1.5, -0.6, -1.5), Vector3(3.0, 3.4, 3.0)))
	_cache[key] = mesh
	return mesh


## Farben der Tracht je Volk.
static func _tracht(col: Color, form: String) -> Dictionary:
	var t := {
		"hose": TROUSERS, "stiefel": BOOT, "kittel": TUNIC, "aermel": TUNIC.darkened(0.05), "umschlag": Color(0, 0, 0, 0),
		"weite": 0.0, "kleid": DRESS, "mieder": DRESS.darkened(0.15), "tuch": TUNIC.darkened(0.03),
	}
	match form:
		"circle":
			t.kittel = Color("#f0dfbd")
			t.aermel = Color("#e9d4ad")
			t.kleid = Color("#e3c49a")
			t.mieder = col.darkened(0.2).lerp(Color("#8a5d3a"), 0.4)
			t.tuch = Color("#f4e7cc")
		"triangle":
			t.hose = Color("#4e4036")
			t.stiefel = Color("#35291f")
			t.kittel = Color("#cdbb98")
			t.aermel = Color("#c2ae8a")
			t.weite = 0.06
			t.kleid = Color("#b9a585")
			t.mieder = Color("#6e5543")
			t.tuch = col.lightened(0.55)
		"diamond":
			t.hose = Color("#5a5040")
			t.kittel = Color("#a4ad7e")
			t.aermel = Color("#97a173")
			t.kleid = Color("#a7ae84")
			t.mieder = Color("#6f7d52")
			t.tuch = col.lightened(0.3)
		"square":
			t.hose = Color("#6c7487")
			t.kittel = LEINEN
			t.aermel = LEINEN.darkened(0.04)
			t.umschlag = Color("#d8d2c2")
			t.kleid = Color("#9fb0c8")
			t.mieder = col.darkened(0.1)
			t.tuch = LEINEN
	return t


## Was die Tracht eines Volks ausmacht (über dem Rumpf).
static func _zier(st: SurfaceTool, col: Color, form: String, art: String) -> void:
	var kleid := art == "kleid"
	match form:
		"circle":
			# Halskrause und Geldbeutel; im Kittel dazu eine Schärpe.
			teil(st, cyl(0.12, 0.14, 0.04, 7), at(0, 1.115, 0.0), LEINEN, P.R)
			teil(st, ball(0.06, 5, 2), at(0.215, 0.66, 0.07, Vector3.ZERO, Vector3(0.8, 1.0, 0.8)), LEATHER, P.R)
			teil(st, cyl(0.02, 0.02, 0.025, 5), at(0.215, 0.715, 0.07), col, P.R)
			if not kleid:
				teil(st, box(0.07, 0.6, 0.02), at(0.02, 0.9, 0.172, Vector3(-0.05, 0, -0.62)), col.lightened(0.15), P.R)
		"triangle":
			# Gugel: Schulterkragen in der Volksfarbe; im Kittel ein Lederschurz.
			teil(st, cyl(0.14, 0.32, 0.15, 8), _oval(0, 1.05, 0.0, 0.85), col, P.R)
			teil(st, cyl(0.322, 0.322, 0.03, 8), _oval(0, 0.98, 0.0, 0.85), col.darkened(0.2), P.R)
			if not kleid:
				gruppe = G_BAUCH
				teil(st, box(0.3, 0.4, 0.03), at(0, 0.66, 0.205, Vector3(-0.1, 0, 0)), LEATHER, P.R)
				gruppe = 0
		"diamond":
			# Umhang auf dem Rücken, die Kapuze liegt im Nacken; Messer am Gürtel.
			var moos := Color("#6f7d52")
			teil(st, box(0.44, 0.62, 0.035), at(0, 0.8, -0.2, Vector3(0.12, 0, 0)), moos, P.R, MASKE_STOFF)
			teil(st, box(0.46, 0.04, 0.04), at(0, 0.5, -0.24), col, P.R)
			teil(st, cyl(0.13, 0.17, 0.12, 7), at(0, 1.14, -0.12, Vector3(-0.5, 0, 0)), moos.darkened(0.08), P.R, MASKE_STOFF)
			if not kleid:
				teil(st, box(0.04, 0.17, 0.05), at(-0.2, 0.64, 0.08, Vector3(0, 0, 0.15)), LEATHER.darkened(0.2), P.R)
				teil(st, box(0.03, 0.05, 0.04), at(-0.205, 0.75, 0.08), WOOD.darkened(0.2), P.R)
		"square":
			# Streifenhemd und Halstuch.
			if not kleid:
				gruppe = G_BRUST
				ohne_deckel = true
				for y in [0.91, 1.01]:
					teil(st, cyl(0.226, 0.226, 0.03, 8), _oval(0, y, 0.0, 0.79), col.lightened(0.1), P.R, MASKE_STOFF)
				gruppe = G_BAUCH
				teil(st, cyl(0.222, 0.222, 0.03, 8), _oval(0, 0.81, 0.0, 0.81), col.lightened(0.1), P.R, MASKE_STOFF)
				ohne_deckel = false
				gruppe = 0
			ohne_boden = true
			teil(st, cyl(0.0, 0.1, 0.13, 3), at(0, 1.05, 0.15, Vector3(PI, 0, 0), Vector3(1.0, 1.0, 0.4)), Color("#c8574a"), P.R)
			ohne_boden = false
			ohne_deckel = true
			teil(st, cyl(0.1, 0.115, 0.04, 8), at(0, 1.12, 0.0), Color("#c8574a"), P.R)
			ohne_deckel = false


## Hut in Form und Farbe des Volks (etwas feiner als früher, gleiche Höhe).
static func _hut2(st: SurfaceTool, col: Color, form: String) -> void:
	var dark := col.darkened(0.25)
	match form:
		"circle":
			teil(st, cyl(0.35, 0.37, 0.05, 8), at(0, 1.5, 0), col, P.K)
			ohne_boden = true
			teil(st, cyl(0.172, 0.2, 0.17, 8), at(0, 1.6, 0), dark, P.K)
			ohne_boden = false
			ohne_deckel = true
			teil(st, cyl(0.203, 0.203, 0.035, 8), at(0, 1.54, 0), col.lightened(0.25), P.K)
			ohne_deckel = false
			teil(st, box(0.03, 0.26, 0.07), at(0.17, 1.67, -0.04, Vector3(0.35, 0, -0.35)), LEINEN, P.K)
		"triangle":
			# Spitze Gugel-Kapuze, nach hinten gekippt
			teil(st, cyl(0.0, 0.25, 0.5, 6), at(0, 1.66, -0.06, Vector3(-0.22, 0, 0)), col, P.K)
			teil(st, cyl(0.255, 0.26, 0.05, 6), at(0, 1.43, -0.01, Vector3(-0.22, 0, 0)), dark, P.K)
		"diamond":
			teil(st, cyl(0.0, 0.29, 0.3, 4), at(0, 1.69, 0, Vector3(0, PI * 0.25, 0)), col, P.K)
			teil(st, cyl(0.29, 0.17, 0.12, 4), at(0, 1.49, 0, Vector3(0, PI * 0.25, 0)), dark, P.K)
			teil(st, box(0.03, 0.16, 0.06), at(-0.13, 1.66, 0.05, Vector3(0, 0, 0.5)), Color("#7d8a5a"), P.K)
		_:
			# Flache Mütze mit Schirm
			teil(st, box(0.4, 0.1, 0.4), at(0, 1.5, -0.01), col, P.K)
			teil(st, box(0.44, 0.04, 0.44), at(0, 1.56, -0.01), col.lightened(0.1), P.K)
			teil(st, box(0.3, 0.025, 0.14), at(0, 1.47, 0.24, Vector3(0.15, 0, 0)), dark, P.K)
			teil(st, box(0.405, 0.03, 0.405), at(0, 1.448, -0.01), LEINEN, P.K)


## Der Wächter: Waffenrock in der Volksfarbe über dem Lederwams, Helm und Schildzeichen in der Form des Volks, Speer.
static func waechter(col: Color, form: String) -> ArrayMesh:
	var key := "w_%s_%s" % [col.to_html(false), form]
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var dark := col.darkened(0.25)
	_beine2(st, TROUSERS.darkened(0.1), BOOT)
	_rumpf(st, TROUSERS.darkened(0.1), LEATHER, LEATHER.darkened(0.35), 0.04)
	# Waffenrock vorn und hinten, mit Saum
	gruppe = G_BAUCH
	teil(st, box(0.3, 0.5, 0.03), at(0, 0.78, 0.19, Vector3(-0.05, 0, 0)), col, P.R, MASKE_STOFF)
	teil(st, box(0.3, 0.5, 0.03), at(0, 0.78, -0.19, Vector3(0.05, 0, 0)), col.darkened(0.08), P.R, MASKE_STOFF)
	teil(st, box(0.31, 0.04, 0.035), at(0, 0.545, 0.2), dark, P.R)
	gruppe = 0
	_form(st, Vector3(0, 0.88, 0.208), Vector3(0, 0, 1), 0.09, form, LEINEN, P.R)
	teil(st, cyl(0.226, 0.226, 0.055, 8), _oval(0, 0.73, 0.0, 0.83), LEATHER.darkened(0.35), P.R)
	_arme2(st, LEATHER.lightened(0.08), LEATHER.darkened(0.25))
	for side in [1.0, -1.0]:
		var ober := P.OL if side > 0.0 else P.OR
		teil(st, ball(0.11, 7, 3), at(side * P.SCHULTER, 1.02, 0, Vector3.ZERO, Vector3(1.0, 0.6, 1.0)), STEEL.darkened(0.1), ober)
	_kopf2(st)
	_bart(st)
	_helm(st, col, form)
	# Schild am linken Unterarm, außen: runde Tafel mit Rand, Zeichen und Buckel
	var hoch := Vector3(0, 0, PI * 0.5)
	var sx := P.SCHULTER + 0.085
	teil(st, cyl(0.31, 0.31, 0.035, 10), at(sx, 0.69, 0, hoch), dark, P.UL)
	teil(st, cyl(0.27, 0.27, 0.03, 10), at(sx + 0.012, 0.69, 0, hoch), col, P.UL)
	_form(st, Vector3(sx + 0.03, 0.69, 0), Vector3(1, 0, 0), 0.2, form, LEINEN.darkened(0.05), P.UL)
	teil(st, ball(0.06, 6, 2), at(sx + 0.035, 0.69, 0), STEEL, P.UL)
	# Speer in der rechten Hand: Schaft in der Ruhepose nach +Z
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	var quer := Vector3(PI * 0.5, 0, 0)
	teil(st, cyl(0.02, 0.024, 2.0, 6), at(h.x, h.y, 0.24, quer), WOOD, P.HR)
	teil(st, cyl(0.0, 0.05, 0.24, 4), at(h.x, h.y, 1.36, quer), STEEL, P.HR)
	teil(st, cyl(0.034, 0.034, 0.05, 6), at(h.x, h.y, 1.22, quer), col, P.HR)
	teil(st, cyl(0.026, 0.02, 0.05, 6), at(h.x, h.y, -0.74, quer), STEEL.darkened(0.2), P.HR)
	var mesh := _end(st, AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4)))
	_cache[key] = mesh
	return mesh


## Schlüssel der Truppen (Fassung 3), fest mit dem Kern abgestimmt.
const TRUPPEN: Array = ["bogenschuetze", "speertraeger", "spaeher"]
static var _truppen: GDScript = null


## Eine Truppe in Farbe und Form des Volks, aufzurufen wie waechter(): key ist "bogenschuetze", "speertraeger"
## oder "spaeher" (sonst null). Gebaut in fig_truppen.gd; dort stehen auch die passenden Tätigkeiten.
static func truppe(key: String, col: Color, form: String) -> ArrayMesh:
	if _truppen == null:
		_truppen = load("res://scripts/aufbau/inhalt/figuren/fig_truppen.gd")
	return _truppen.mesh(key, col, form)


## Zeichen des Volks als flaches Stück (Kreis, Dreieck, Raute, Quadrat); seine Fläche zeigt nach `normale`
## (+Z oder +X), die Spitze des Dreiecks nach oben.
static func _form(st: SurfaceTool, ort: Vector3, normale: Vector3, groesse: float, form: String, farbe: Color, gelenk: int) -> void:
	var b := Basis.from_euler(Vector3(PI * 0.5, 0, 0)) if normale.z > 0.5 else Basis.from_euler(Vector3(0, 0, -PI * 0.5)) * Basis(Vector3.UP, PI * 0.5)
	var m: Mesh
	var extra := Basis.IDENTITY
	match form:
		"circle":
			m = cyl(groesse * 0.5, groesse * 0.5, 0.012, 8)
		"triangle":
			m = cyl(groesse * 0.58, groesse * 0.58, 0.012, 3)
			extra = Basis(Vector3.UP, PI)
		"diamond":
			m = cyl(groesse * 0.55, groesse * 0.55, 0.012, 4)
			extra = Basis.IDENTITY.scaled(Vector3(0.75, 1.0, 1.0))
		_:
			m = cyl(groesse * 0.6, groesse * 0.6, 0.012, 4)
			extra = Basis(Vector3.UP, PI * 0.25)
	teil(st, m, Transform3D(b * extra, ort), farbe, gelenk)


## Helm je Volk: Eisenhut mit Krempe, spitzer Nasalhelm, Lederkappe mit Blatt, flacher Topfhelm.
static func _helm(st: SurfaceTool, col: Color, form: String) -> void:
	teil(st, box(0.32, 0.18, 0.06), at(0, 1.27, -0.18), LEATHER.darkened(0.25), P.K)
	match form:
		"circle":
			teil(st, cyl(0.16, 0.215, 0.17, 10), at(0, 1.45, 0), STEEL, P.K)
			teil(st, cyl(0.31, 0.32, 0.03, 10), at(0, 1.37, 0), STEEL.darkened(0.15), P.K)
			teil(st, ball(0.075, 6, 3), at(0, 1.56, 0), col, P.K)
		"triangle":
			teil(st, cyl(0.0, 0.215, 0.32, 8), at(0, 1.53, 0), STEEL, P.K)
			teil(st, cyl(0.222, 0.225, 0.04, 8), at(0, 1.38, 0), STEEL.darkened(0.2), P.K)
			teil(st, box(0.04, 0.13, 0.03), at(0, 1.31, 0.205), STEEL.darkened(0.2), P.K)
			# Zier oben auf dem Helm; der Wächter bleibt kleiner als die Helden (helden_test).
			teil(st, cyl(0.0, 0.05, 0.1, 4), at(0, 1.69, 0), col, P.K)
		"diamond":
			teil(st, cyl(0.15, 0.215, 0.16, 8), at(0, 1.44, 0), LEATHER.darkened(0.1), P.K)
			teil(st, cyl(0.218, 0.222, 0.035, 8), at(0, 1.365, 0), col.darkened(0.15), P.K)
			teil(st, box(0.03, 0.2, 0.08), at(0.1, 1.58, -0.03, Vector3(0.2, 0, -0.5)), Color("#7d8a5a"), P.K)
			teil(st, cyl(0.0, 0.09, 0.12, 4), at(0, 1.58, 0, Vector3(0, PI * 0.25, 0)), col, P.K)
		_:
			teil(st, cyl(0.2, 0.215, 0.18, 8), at(0, 1.45, 0), STEEL, P.K)
			teil(st, cyl(0.2, 0.2, 0.025, 8), at(0, 1.545, 0), STEEL.lightened(0.15), P.K)
			teil(st, box(0.3, 0.035, 0.05), at(0, 1.34, 0.2), STEEL.darkened(0.2), P.K)
			teil(st, box(0.13, 0.1, 0.13), at(0, 1.6, 0), col, P.K)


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
