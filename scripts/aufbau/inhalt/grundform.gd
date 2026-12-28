extends RefCounted
## Liest Grundformen (Kugel, Kasten, Zylinder), aus denen der Code Modelle zusammensetzt.
##
## Mesh.surface_get_arrays (auch get_mesh_arrays) holt die Ecken von der Grafikkarte zurück und wartet dafür auf sie:
## rund 0,4 ms je Form, beim Start eines Dorfs über 3500 Mal. Darum wird jede Form nur einmal gelesen, und Kästen und
## Zylinder entstehen aus ihrer Einheitsform – mit genau denselben Zahlen wie aus Godot (tests/dorf_look_test.gd).

## Gelesene Formen: Schlüssel → Mesh-Arrays, in denen nur ARRAY_VERTEX und ARRAY_INDEX gefüllt sind.
static var _formen := {}


## Ecken und Reihenfolge der ersten Fläche. Nur lesen: Die Arrays gehören allen Aufrufern gemeinsam.
static func arrays(mesh: Mesh) -> Array:
	if mesh is SphereMesh:
		var s := mesh as SphereMesh
		return _gemerkt([0, s.radius, s.height, s.radial_segments, s.rings, s.is_hemisphere], s)
	if mesh is BoxMesh:
		var b := mesh as BoxMesh
		if b.subdivide_width + b.subdivide_height + b.subdivide_depth == 0:
			return _kasten(b.size)
	if mesh is CylinderMesh:
		return _zylinder(mesh as CylinderMesh)
	return mesh.surface_get_arrays(0)


static func _gemerkt(key: Array, mesh: Mesh) -> Array:
	if not _formen.has(key):
		var a := mesh.surface_get_arrays(0)
		_formen[key] = _nur(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
	return _formen[key]


static func _nur(ecken: PackedVector3Array, folge: PackedInt32Array) -> Array:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = ecken
	a[Mesh.ARRAY_INDEX] = folge
	return a


static func _kasten(size: Vector3) -> Array:
	var key := [1]
	var eins: Array = _formen[key] if _formen.has(key) else _gemerkt(key, BoxMesh.new())
	var ecken := PackedVector3Array()
	for v: Vector3 in eins[Mesh.ARRAY_VERTEX]:
		ecken.append(v * size)
	return _nur(ecken, eins[Mesh.ARRAY_INDEX])


static func _zylinder(c: CylinderMesh) -> Array:
	var oben := c.cap_top and c.top_radius > 0.0
	var unten := c.cap_bottom and c.bottom_radius > 0.0
	var key := [2, c.radial_segments, c.rings, oben, unten]
	if not _formen.has(key):
		var e := CylinderMesh.new()
		e.top_radius = 1.0
		e.bottom_radius = 1.0
		e.height = 1.0
		e.radial_segments = c.radial_segments
		e.rings = c.rings
		e.cap_top = oben
		e.cap_bottom = unten
		_gemerkt(key, e)
	var eins: Array = _formen[key]
	# Je Ring Höhe und Radius in derselben Reihenfolge und Genauigkeit, in der Godot sie rechnet.
	var spanne := _f32(c.bottom_radius - c.top_radius)
	var halb := _f32(c.height * 0.5)
	var je_ring := c.radial_segments + 1
	var mantel := je_ring * (c.rings + 2)
	var ecken := PackedVector3Array()
	var i := 0
	var r := 0.0
	var y := 0.0
	for v: Vector3 in eins[Mesh.ARRAY_VERTEX]:
		if i >= mantel:
			r = c.top_radius if v.y > 0.0 else c.bottom_radius
			y = halb if v.y > 0.0 else -halb
		elif i % je_ring == 0:
			var t := _f32(float(i / je_ring) / (c.rings + 1))
			r = _f32(c.top_radius + _f32(spanne * t))
			y = _f32(halb - _f32(c.height * t))
		ecken.append(Vector3(v.x * r, y, v.z * r))
		i += 1
	return _nur(ecken, eins[Mesh.ARRAY_INDEX])


## Auf einfache Genauigkeit gerundet (GDScript rechnet doppelt, Godots Formen einfach).
static func _f32(x: float) -> float:
	return Vector2(x, 0.0).x
