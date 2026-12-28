extends RefCounted
## Aufbau-Inhalt, Biome: Werkzeug für Low-Poly-Meshes aus Code.
## Alles landet in EINEM Material (bi_wind.gdshader): Vertexfarben, eine Normale je Fläche, Wind über UV.x.
## Einheiten: 1 = etwa 1 m. Ursprung jedes Props unten in der Mitte, Blick nach +Z.

const Grundform = preload("res://scripts/aufbau/inhalt/grundform.gd")
const SHADER := preload("res://scripts/aufbau/inhalt/biome/bi_wind.gdshader")

static var _mat: ShaderMaterial


## Das gemeinsame Material aller Biom-Meshes (auch für MultiMesh).
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat


## Windstärke (0 = still, 1 = leichter Wind) und Richtung (x, z) für alles, was das Material trägt.
static func setze_wind(staerke: float, richtung := Vector2(0.94, 0.34)) -> void:
	material().set_shader_parameter("wind", staerke)
	if richtung.length() > 0.001:
		material().set_shader_parameter("wind_richtung", richtung.normalized())


static func wind() -> float:
	var v = material().get_shader_parameter("wind")
	return 1.0 if v == null else float(v)


## Windrichtung als Vektor im Raum (waagrecht, Länge 1).
static func wind_richtung() -> Vector3:
	var v = material().get_shader_parameter("wind_richtung")
	var d: Vector2 = Vector2(0.94, 0.34) if v == null else v
	return Vector3(d.x, 0.0, d.y).normalized()


## Schleier über Unerkundetem: Was aus dem Nebelnetz ragt (Baumspitzen), tönt sich genauso wie das Netz. nebel ist
## dessen Material (Karte, Lage, Farben), hoehen die Höhe des Netzes je Ecke, zelle ihr Abstand (m).
static func schleier_an(nebel: ShaderMaterial, hoehen: Texture2D, zelle: float) -> void:
	for k in ["fog", "origin", "span", "texel"]:
		material().set_shader_parameter(k, nebel.get_shader_parameter(k))
	material().set_shader_parameter("netz", hoehen)
	material().set_shader_parameter("netz_zelle", zelle)
	material().set_shader_parameter("schleier_an", 1.0)


## Ohne Nebel (andere Karte, andere Szene): keine Tönung, keine Textur festhalten. Mit karte nur, wenn sie noch gilt
## (die alte Welt geht erst, wenn die neue schon steht).
static func schleier_aus(karte: Texture2D = null) -> void:
	if karte != null and material().get_shader_parameter("fog") != karte:
		return
	material().set_shader_parameter("schleier_an", 0.0)
	material().set_shader_parameter("fog", null)
	material().set_shader_parameter("netz", null)


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func end(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material())
	return mesh


## Fester Zufallswert 0..1 aus einem Punkt (gleicher Punkt, gleicher Wert: gemeinsame Ecken reißen nicht auf).
static func rausch(v: Vector3, salz := 0) -> float:
	var n: int = int(round(v.x * 731.0)) * 73856093
	n ^= int(round(v.y * 731.0)) * 19349663
	n ^= int(round(v.z * 731.0)) * 83492791
	n ^= (salz + 1) * 2654435761
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


## Hängt ein Grundmesh an. sway: Windauslenkung je Meter Höhe. knitter: Ecken zufällig verschieben (Meter),
## damit nichts gedrechselt aussieht. ton: Helligkeit je Fläche leicht streuen (sichtbare Facetten).
static func add(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, sway := 0.0, knitter := 0.0, ton := 0.05, salz := 0) -> void:
	var arrays := Grundform.arrays(mesh)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_smooth_group(-1)
	var i := 0
	while i + 2 < idx.size():
		var p: Array = []
		for k in 3:
			var v: Vector3 = verts[idx[i + k]]
			if knitter > 0.0:
				v += (Vector3(rausch(v, salz), rausch(v, salz + 7), rausch(v, salz + 13)) - Vector3(0.5, 0.5, 0.5)) * 2.0 * knitter
			p.append(xf * v)
		var c := col
		if ton > 0.0:
			var f: float = 1.0 + (rausch((p[0] + p[1] + p[2]) / 3.0, salz + 3) - 0.5) * 2.0 * ton
			c = Color(clampf(col.r * f, 0.0, 1.0), clampf(col.g * f, 0.0, 1.0), clampf(col.b * f, 0.0, 1.0))
		st.set_color(c)
		for k in 3:
			st.set_uv(Vector2(maxf(0.0, p[k].y) * sway, 0.0))
			st.add_vertex(p[k])
		i += 3


## Ein Dreieck, das nach oben zeigt (Boden, Gruben, Dächer von oben).
static func tri_oben(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	if Plane(a, b, c).normal.y < 0.0:
		var t := b
		b = c
		c = t
	st.set_smooth_group(-1)
	st.set_color(col)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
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


static func heller(c: Color, f: float) -> Color:
	return Color(clampf(c.r * (1.0 + f), 0.0, 1.0), clampf(c.g * (1.0 + f), 0.0, 1.0), clampf(c.b * (1.0 + f), 0.0, 1.0))


## Anzahl Dreiecke eines Meshes (für Budgets und Tests).
static func flaechen(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			n += idx.size() / 3
		else:
			n += arrays[Mesh.ARRAY_VERTEX].size() / 3
	return n
