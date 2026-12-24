extends RefCounted
## Aufbau-Inhalt, Biome: gemeinsame Bausteine der Effekte (Teilchen-Meshes und -Material).
## Alle Effekte laufen mit CPUParticles3D bzw. MultiMesh: gleich auf Desktop, Mobile-Renderer und im Web.

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

static var _mats := {}
static var _meshes := {}


## Mattes Teilchenmaterial: Farbe kommt vom Teilchen, auf Wunsch mit Ausblenden und beidseitig.
static func material(durchsichtig: bool, beidseitig := false) -> StandardMaterial3D:
	var key := "%s/%s" % [durchsichtig, beidseitig]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		if durchsichtig:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if beidseitig:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func _fertig(st: SurfaceTool, mat: Material, key: String) -> ArrayMesh:
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	_meshes[key] = mesh
	return mesh


## Facettierte Wolke (Staub, Rauch, Wollflocke).
static func wolke() -> ArrayMesh:
	if _meshes.has("wolke"):
		return _meshes["wolke"]
	var st := M.begin()
	M.add(st, M.ball(0.5, 5, 3), Transform3D.IDENTITY, Color.WHITE, 0.0, 0.07, 0.0)
	return _fertig(st, material(true), "wolke")


## Kantiger Brocken (Steinsplitter, Lehmklumpen, Holzspan).
static func brocken() -> ArrayMesh:
	if _meshes.has("brocken"):
		return _meshes["brocken"]
	var st := M.begin()
	M.add(st, M.ball(0.5, 4, 2), M.at(0, 0, 0, Vector3(0.4, 0.2, 0.1), Vector3(1.2, 0.7, 1.0)), Color.WHITE, 0.0, 0.14, 0.0)
	return _fertig(st, material(false), "brocken")


## Blatt: kleine schräge Raute, von beiden Seiten sichtbar.
static func blatt() -> ArrayMesh:
	if _meshes.has("blatt"):
		return _meshes["blatt"]
	var st := M.begin()
	var xf := Transform3D(Basis.from_euler(Vector3(0.6, 0, 0.35)), Vector3.ZERO)
	var p: Array = [Vector3(0, 0, 0.5), Vector3(0.3, 0, 0), Vector3(0, 0, -0.5), Vector3(-0.3, 0, 0)]
	st.set_smooth_group(-1)
	st.set_color(Color.WHITE)
	for t in [[0, 1, 2], [0, 2, 3]]:
		for k in t:
			st.add_vertex(xf * p[k])
	return _fertig(st, material(false, true), "blatt")
