extends Node
## Aufbau-Inhalt, Wetter: Fenster, Fackeln und Feuerstellen, die nachts stärker leuchten.
## Baut die Teile und stellt ihre Helligkeit nach der Nacht (0 Tag … 1 Nacht). Die Teile gehören der
## Szene, die sie einhängt; dieser Knoten merkt sie sich nur und vergisst, was gelöscht wurde.
##
##     var scheibe = lichter.fenster(0.5, 0.6)     # Viereck nach +Z, Ursprung in der Mitte
##     haus.add_child(scheibe)                     # knapp vor die Wand setzen
##     platz.add_child(lichter.fackel())           # Ursprung am Boden
##     lichter.setze_nacht(himmel.nacht())
##
## Fenster gehen nicht alle zugleich an: drei Gruppen (früh, mittel, spät), zufällig verteilt.
## Fackeln und Feuer brennen immer; ihr Lichtschein (OmniLight3D) wächst mit der Nacht.

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/wetter/we_leuchten.gdshader")

const GRUPPEN := 3
## Nacht-Wert, ab dem eine Fenstergruppe angeht, und ab dem sie voll leuchtet.
const SCHWELLEN: Array = [[0.12, 0.4], [0.3, 0.6], [0.5, 0.85]]
const FENSTER_HELL := 2.6
const FLAMME_HELL := 3.2

var nacht := 0.0
## Regen und Sturm lassen die Flammen stärker züngeln (0..1).
var unruhe := 0.0
var fenster_materialien: Array[ShaderMaterial] = []
var flamme_material: ShaderMaterial
var holz_material: StandardMaterial3D

var _scheine: Array = []
var _fenster := 0
var _uhr := 0.0
var _rng := RandomNumberGenerator.new()

static var _mesh_cache := {}


func _init() -> void:
	_rng.seed = 1224
	for g in GRUPPEN:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("grund", Farben.FENSTER_TAG)
		m.set_shader_parameter("glut", Farben.FENSTER_NACHT)
		fenster_materialien.append(m)
	flamme_material = ShaderMaterial.new()
	flamme_material.shader = SHADER
	flamme_material.set_shader_parameter("grund", Color.BLACK)
	flamme_material.set_shader_parameter("glut", Color.WHITE)
	flamme_material.set_shader_parameter("zuengeln", 0.05)
	holz_material = StandardMaterial3D.new()
	holz_material.vertex_color_use_as_albedo = true
	holz_material.vertex_color_is_srgb = true
	holz_material.roughness = 1.0
	holz_material.metallic_specular = 0.0
	setze_nacht(0.0)


func _process(delta: float) -> void:
	_uhr += delta
	var i := _scheine.size() - 1
	while i >= 0:
		var e: Array = _scheine[i]
		var licht = (e[0] as WeakRef).get_ref()
		if licht == null:
			_scheine.remove_at(i)
		else:
			# Ruhiges Flackern aus zwei Schwingungen, je Licht versetzt.
			var ph: float = e[2]
			var f := 1.0 + (sin(_uhr * 7.3 + ph) * 0.07 + sin(_uhr * 13.1 + ph * 2.0) * 0.05) * (1.0 + unruhe)
			(licht as OmniLight3D).light_energy = float(e[1]) * _schein() * f
			(licht as OmniLight3D).visible = _schein() > 0.02
		i -= 1


# --- Bauen --------------------------------------------------------------------------------------

## Fensterscheibe mit Sprossenkreuz: Viereck in der XY-Ebene, Blick nach +Z, Ursprung in der Mitte.
func fenster(breite := 0.5, hoehe := 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = &"Fenster"
	mi.mesh = _fenster_mesh()
	mi.scale = Vector3(breite, hoehe, 1.0)
	mi.material_override = fenster_materialien[_rng.randi() % GRUPPEN]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"wetter_frei", true)
	_fenster += 1
	return mi


## Fackel auf einem Pfahl, 1,9 hoch, Ursprung am Boden. mit_licht: wirft nachts einen Lichtschein.
func fackel(mit_licht := true) -> Node3D:
	var n := Node3D.new()
	n.name = &"Fackel"
	n.add_child(_koerper(_fackel_mesh()))
	n.add_child(_flamme(Vector3(0, 1.78, 0), 1.0))
	if mit_licht:
		n.add_child(_licht(Vector3(0, 2.0, 0), 1.5, 8.0))
	return n


## Feuerstelle: Steinring, Scheite, große Flamme. Ursprung am Boden.
func feuerstelle(mit_licht := true) -> Node3D:
	var n := Node3D.new()
	n.name = &"Feuerstelle"
	n.add_child(_koerper(_feuer_mesh()))
	n.add_child(_flamme(Vector3(0, 0.28, 0), 2.6))
	if mit_licht:
		n.add_child(_licht(Vector3(0, 1.1, 0), 2.4, 13.0))
	return n


## Nur der Lichtschein, für eigene Lampen: OmniLight3D, das mit der Nacht wächst und flackert.
func schein(staerke := 1.5, reichweite := 8.0) -> OmniLight3D:
	return _licht(Vector3.ZERO, staerke, reichweite)


func _koerper(mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = &"Koerper"
	mi.mesh = mesh
	mi.material_override = holz_material
	return mi


func _flamme(wo: Vector3, groesse: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = &"Flamme"
	mi.mesh = _flamme_mesh()
	mi.position = wo
	mi.scale = Vector3.ONE * groesse
	mi.material_override = flamme_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"wetter_frei", true)
	return mi


func _licht(wo: Vector3, staerke: float, reichweite: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = &"Schein"
	l.position = wo
	l.light_color = Farben.FACKEL_LICHT
	l.omni_range = reichweite
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.light_energy = staerke * _schein()
	l.visible = _schein() > 0.02
	_scheine.append([weakref(l), staerke, _rng.randf() * TAU])
	return l


# --- Ansteuern ----------------------------------------------------------------------------------

## 0 Tag … 1 Nacht (himmel.nacht()).
func setze_nacht(n: float) -> void:
	nacht = clampf(n, 0.0, 1.0)
	for g in GRUPPEN:
		fenster_materialien[g].set_shader_parameter("leuchten", fenster_hell(g))
	# Am Tag ist die Flamme blasser, damit sie im Sonnenlicht nicht glüht wie eine Lampe.
	flamme_material.set_shader_parameter("leuchten", lerpf(1.5, FLAMME_HELL, nacht))


func setze_unruhe(u: float) -> void:
	unruhe = clampf(u, 0.0, 1.0)
	flamme_material.set_shader_parameter("zuengeln", lerpf(0.05, 0.11, unruhe))


## Eigenlicht der Fenstergruppe g (0 aus … FENSTER_HELL).
func fenster_hell(g: int) -> float:
	var s: Array = SCHWELLEN[clampi(g, 0, GRUPPEN - 1)]
	return smoothstep(s[0], s[1], nacht) * FENSTER_HELL


## Anteil des Lichtscheins von Fackeln und Feuer (0 am Tag … 1 in der Nacht).
func _schein() -> float:
	return smoothstep(0.1, 0.75, nacht)


## Wie viele Lichtscheine noch leben.
func scheine() -> int:
	var n := 0
	for e in _scheine:
		if (e[0] as WeakRef).get_ref() != null:
			n += 1
	return n


func fenster_gebaut() -> int:
	return _fenster


# --- Meshes -------------------------------------------------------------------------------------

static func _teil(st: SurfaceTool, mesh: PrimitiveMesh, xf: Transform3D, farbe: Color, wiege := 0.0) -> void:
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_smooth_group(-1)
	for i in idx:
		var v: Vector3 = verts[i]
		st.set_color(farbe)
		# UV.x: wie stark der Punkt züngelt (oben mehr als unten).
		st.set_uv(Vector2(wiege * clampf(v.y + 0.5, 0.0, 1.0), 0.0))
		st.add_vertex(xf * v)


static func _fertig(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


static func _walze(oben: float, unten: float, h: float, seiten := 5) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = oben
	m.bottom_radius = unten
	m.height = h
	m.radial_segments = seiten
	m.rings = 1
	return m


static func _kasten(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func _fenster_mesh() -> ArrayMesh:
	if not _mesh_cache.has("fenster"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_teil(st, _kasten(Vector3(1.0, 1.0, 0.02)), Transform3D.IDENTITY, Color.WHITE)
		var sprosse := Color(0.2, 0.17, 0.15)
		_teil(st, _kasten(Vector3(0.09, 1.0, 0.05)), Transform3D.IDENTITY, sprosse)
		_teil(st, _kasten(Vector3(1.0, 0.09, 0.05)), Transform3D.IDENTITY, sprosse)
		_mesh_cache["fenster"] = _fertig(st)
	return _mesh_cache["fenster"]


static func _flamme_mesh() -> ArrayMesh:
	if not _mesh_cache.has("flamme"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Kantiger Tropfen: unten bauchig, oben spitz; innen ein heller Kern.
		_teil(st, _walze(0.0, 0.13, 0.36), Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Farben.FLAMME, 1.0)
		_teil(st, _walze(0.13, 0.05, 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), Farben.FLAMME, 0.15)
		_teil(st, _walze(0.0, 0.07, 0.2, 4), Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0.16, 0)), Farben.FLAMME_KERN, 0.6)
		_mesh_cache["flamme"] = _fertig(st)
	return _mesh_cache["flamme"]


static func _fackel_mesh() -> ArrayMesh:
	if not _mesh_cache.has("fackel"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_teil(st, _walze(0.05, 0.07, 1.7), Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)), Farben.HOLZ)
		_teil(st, _walze(0.11, 0.07, 0.16, 6), Transform3D(Basis.IDENTITY, Vector3(0, 1.74, 0)), Farben.HOLZ.darkened(0.45))
		_teil(st, _walze(0.12, 0.16, 0.1, 6), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Farben.STEIN)
		_mesh_cache["fackel"] = _fertig(st)
	return _mesh_cache["fackel"]


static func _feuer_mesh() -> ArrayMesh:
	if not _mesh_cache.has("feuer"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 7:
			var w := TAU * float(i) / 7.0
			var gross := 0.2 + 0.05 * float(i % 3)
			_teil(st, _kasten(Vector3(gross, gross * 0.8, gross)),
				Transform3D(Basis(Vector3.UP, w * 1.7).rotated(Vector3.RIGHT, 0.2), Vector3(cos(w) * 0.62, gross * 0.3, sin(w) * 0.62)),
				Farben.STEIN.darkened(0.08 * float(i % 2)))
		for i in 3:
			var w := TAU * float(i) / 3.0 + 0.4
			_teil(st, _walze(0.07, 0.08, 0.8), Transform3D(Basis(Vector3.UP, w) * Basis(Vector3.RIGHT, 1.25), Vector3(0, 0.2, 0)),
				Farben.HOLZ.darkened(0.25))
		_mesh_cache["feuer"] = _fertig(st)
	return _mesh_cache["feuer"]
