extends Node3D
## Leben auf dem Meer: drei Möwen mit Flügelschlag, springende Fische und ein Segelboot, das um die Insel zieht.
## Alles aus dem Code (Low Poly, Farben je Ecke, critter.gdshader); je Tierart ein MultiMesh, also drei Draw Calls.
## Hängt nur von der Umgebungsuhr ab (animate), damit „Bewegung reduzieren“ alles anhält.

const CRITTER_SHADER := preload("res://assets/shaders/critter.gdshader")

const GULLS := 3
const GULL_SCALE := 1.15
## Flughöhe: niedrig genug, dass die Möwen im Bild über dem Wasser bleiben und keine Zahlen verdecken.
const GULL_H := 1.7
const FISH := 3
## Alle so viele Sekunden springt ein Schwarm; Sprungdauer und Versatz je Fisch.
const FISH_EVERY := 9.0
const FISH_TIME := 0.95
const FISH_GAP := 0.22
const RIPPLE_TIME := 2.2
## Sekunden je Runde des Segelboots.
const SAIL_ROUND := 260.0

var _gulls: MultiMesh
var _fish: MultiMesh
var _boat: MeshInstance3D
var _shore := 4.7
var _sea_y := 0.1
var _sea_mat: ShaderMaterial


## Welle an einer Stelle (BoardView.sea_wave): Höhe, Gefälle in x und z.
var wave := Callable()


## shore: größter Abstand der Wasserlinie von der Mitte; sea_y: Höhe der Wasseroberfläche.
func setup(shore: float, sea_y: float, sea_mat: ShaderMaterial) -> void:
	_shore = shore
	_sea_y = sea_y
	_sea_mat = sea_mat
	name = "SeaLife"
	set_meta("fx_moving", true)  # nie mit unbewegten Teilen zusammenfassen
	var mat := ShaderMaterial.new()
	mat.shader = CRITTER_SHADER
	_gulls = _flock("gulls", gull_mesh(), GULLS, mat)
	_fish = _flock("fish", fish_mesh(), FISH, mat)
	_boat = MeshInstance3D.new()
	_boat.name = "BoatSail"
	_boat.mesh = boat_mesh()
	_boat.material_override = mat
	add_child(_boat)
	animate(0.0, 1.0)


func _flock(n: String, mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # Web-Renderer: ohne Farbspalte malt er die Farben je Ecke mal 0, alles wird schwarz
	mm.mesh = mesh
	mm.instance_count = count
	for k in count:
		mm.set_instance_color(k, Color.WHITE)
	var r := _shore + 4.0
	mm.custom_aabb = AABB(Vector3(-r, -2, -r), Vector3(2 * r, 6, 2 * r))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mm


## Stellung zur Zeit t (Umgebungsuhr in s); calm 0..1 = Stärke der Bewegung.
func animate(t: float, calm: float) -> void:
	for k in GULLS:
		var g := gull_pose(k, t)
		_gulls.set_instance_transform(k, g[0])
		_gulls.set_instance_custom_data(k, Color(g[1], 0, 0, 0))
	for k in FISH:
		_fish.set_instance_transform(k, fish_pose(k, t) if calm > 0.0 else Transform3D(Basis(), Vector3(0, -2, 0)))
	var a := boat_angle(t)
	var r := boat_radius()
	# Das Boot liegt auf den Wellen des Meeres und krängt leicht im Wind (Bug = +X, fährt rechts herum).
	var at := Vector2(cos(a), sin(a)) * r
	var w: Vector3 = wave.call(at) if wave.is_valid() else Vector3.ZERO
	var ahead := Vector2(-sin(a), cos(a))
	_boat.position = Vector3(at.x, _sea_y + w.x, at.y)
	# Deck senkrecht zur Welle, Bug in Fahrtrichtung; dazu Schräglage und leichtes Stampfen.
	var up := Vector3(-w.y, 1.0, -w.z).normalized()
	var fore := (Vector3(ahead.x, 0, ahead.y) - up * Vector3(ahead.x, 0, ahead.y).dot(up)).normalized()
	_boat.basis = Basis(fore, up, fore.cross(up)) * Basis.from_euler(Vector3(0.07 + 0.02 * sin(t * 1.1), 0, 0.02 * sin(t * 1.5)))
	if _sea_mat != null:
		_sea_mat.set_shader_parameter("ripples", ripples(t) if calm > 0.0 else PackedVector4Array([Vector4(), Vector4(), Vector4()]))
		_sea_mat.set_shader_parameter("wake", Vector4(_boat.position.x, _boat.position.z, -sin(a), cos(a)))


## [Transform3D, Flügelwinkel]: Kreisflug nach vorn (+X) mit Schräglage nach innen; Schlagen und Gleiten wechseln.
func gull_pose(k: int, t: float) -> Array:
	var r := _shore + 1.0 + 0.55 * k
	var a := t * TAU / (26.0 + 5.0 * k) + k * 2.3
	var pos := Vector3(cos(a) * r, GULL_H + 0.2 * k + 0.12 * sin(t * 0.7 + k), sin(a) * r)
	var beat := smoothstep(-0.2, 0.3, sin(t * 0.55 + k * 1.9))
	var wing := lerpf(0.2, 0.15 + 0.6 * sin(t * 8.5 + k * 1.3), beat)
	var b := Basis.from_euler(Vector3(0.28, -a - PI * 0.5, 0.0)).scaled_local(Vector3.ONE * GULL_SCALE)
	return [Transform3D(b, pos), wing]


func boat_at() -> Vector3:
	return _boat.position


func boat_radius() -> float:
	return _shore + 3.1


func boat_angle(t: float) -> float:
	return t * TAU / SAIL_ROUND - 0.35


## Absprungstelle [Punkt, Richtung] des Schwarms Nr. n: im Wasser zwischen Küste und Segelboot.
func fish_spot(n: int) -> Array:
	var a := fposmod(float(n) * 2.399963, TAU)  # goldener Winkel: jedes Mal woanders
	return [Vector2.from_angle(a) * (_shore + 1.5), a + PI * 0.5]


## Fisch k zur Zeit t: Sprungbogen, sonst unter Wasser.
func fish_pose(k: int, t: float) -> Transform3D:
	var n := floori(t / FISH_EVERY)
	var s := (t - n * FISH_EVERY - FISH_EVERY * 0.5 - k * FISH_GAP) / FISH_TIME
	if s <= 0.0 or s >= 1.0:
		return Transform3D(Basis(), Vector3(0, -2, 0))
	var spot := fish_spot(n)
	var dir := Vector2.from_angle(spot[1])
	var p: Vector2 = spot[0] + dir * (s - 0.5) * 0.75 + dir.orthogonal() * (k - 1) * 0.2
	var pitch := atan2(0.5 * 4.0 * (1.0 - 2.0 * s), 0.75)
	return Transform3D(Basis.from_euler(Vector3(0, -spot[1], pitch), EULER_ORDER_YXZ), Vector3(p.x, _sea_y - 0.08 + 0.5 * 4.0 * s * (1.0 - s), p.y))


## Wasserringe beim Eintauchen: je Fisch (x, z, Alter 0..1, Stärke).
func ripples(t: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	for k in FISH:
		var start := FISH_EVERY * 0.5 + k * FISH_GAP + FISH_TIME * 0.94
		var n := floori((t - start) / FISH_EVERY)
		var age := (t - start - n * FISH_EVERY) / RIPPLE_TIME
		if n < 0 or age >= 1.0:
			out.append(Vector4.ZERO)
			continue
		var spot := fish_spot(n)
		var dir := Vector2.from_angle(spot[1])
		var p: Vector2 = spot[0] + dir * 0.36 + dir.orthogonal() * (k - 1) * 0.2
		out.append(Vector4(p.x, p.y, age, 1.0 - age))
	return out


# --- Formen (vorn = +X) ---------------------------------------------------------------

static func _tri(st: SurfaceTool, pts: Array, col: Color) -> void:
	for p in pts:
		st.set_color(col)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)


## Geschlossener Körper aus Ringen mit 4 Ecken: rings = [[x, Höhe der Mitte, halbe Breite, halbe Höhe, Farbe], ...].
static func _body(st: SurfaceTool, rings: Array) -> void:
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for q in 4:
			var pts: Array = []
			for e in [[a, q], [b, q], [b, q + 1], [a, q + 1]]:
				var ang: float = e[1] * PI * 0.5
				pts.append(Vector3(e[0][0], e[0][1] + cos(ang) * e[0][3], sin(ang) * e[0][2]))
			_tri(st, [pts[0], pts[1], pts[2]], a[4])
			_tri(st, [pts[0], pts[2], pts[3]], a[4])


static func gull_mesh() -> ArrayMesh:
	var white := Color("#f6f3ea")
	var grey := Color("#a9b2b8")
	var dark := Color("#4b4f55")
	var beak := Color("#e0a04a")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(st, [[-0.12, 0.0, 0.002, 0.002, white], [-0.05, 0.0, 0.026, 0.024, white], [0.03, 0.0, 0.034, 0.032, white],
		[0.085, 0.012, 0.02, 0.02, white], [0.115, 0.016, 0.022, 0.021, white], [0.145, 0.012, 0.008, 0.008, beak],
		[0.18, 0.004, 0.001, 0.001, beak]])
	# Schwanzfächer.
	_tri(st, [Vector3(-0.08, 0.004, 0), Vector3(-0.17, 0.006, 0.035), Vector3(-0.17, 0.006, -0.035)], white)
	# Flügel: UV.x = Abstand vom Gelenk (mit Seite), Höhe und Breite biegt der Shader.
	for side in [-1.0, 1.0]:
		var pts := [[0.06, 0.0], [-0.045, 0.0], [0.075, 0.13], [-0.03, 0.13], [0.03, 0.25], [-0.025, 0.25], [-0.02, 0.33]]
		for f in [[0, 1, 2, grey], [1, 3, 2, grey], [2, 3, 4, grey], [3, 5, 4, grey.lightened(0.15)], [4, 5, 6, dark]]:
			for i in 3:
				var p: Array = pts[f[i]]
				st.set_color(f[3])
				st.set_uv(Vector2(side * p[1], 0))
				st.add_vertex(Vector3(p[0], 0.012, side * p[1]))
	return st.commit()


static func fish_mesh() -> ArrayMesh:
	var back := Color("#6f93a6")
	var belly := Color("#cfdde0")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(st, [[-0.11, 0.0, 0.004, 0.006, back], [-0.02, 0.0, 0.026, 0.04, back], [0.06, 0.0, 0.028, 0.042, belly],
		[0.12, 0.0, 0.002, 0.004, belly]])
	_tri(st, [Vector3(-0.09, 0, 0), Vector3(-0.17, 0.055, 0), Vector3(-0.17, -0.055, 0)], back)
	_tri(st, [Vector3(0.04, 0.035, 0), Vector3(-0.04, 0.075, 0), Vector3(-0.04, 0.03, 0)], back)
	return st.commit()


## Kleines Segelboot: Holzrumpf, Mast, Groß- und Vorsegel in Pergament mit einem roten Streifen.
static func boat_mesh() -> ArrayMesh:
	var wood := Color("#8b5e3c")
	var deck := Color("#c39a69")
	var cloth := Color("#f1e4c6")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rumpf: oben [x, halbe Breite, Höhe], unten schmaler.
	var ribs := [[-0.3, 0.085, 0.12], [-0.05, 0.12, 0.1], [0.17, 0.085, 0.115], [0.36, 0.0, 0.16]]
	for side in [-1.0, 1.0]:
		for i in ribs.size() - 1:
			var a: Array = ribs[i]
			var b: Array = ribs[i + 1]
			var a1 := Vector3(a[0], a[2], a[1] * side)
			var b1 := Vector3(b[0], b[2], b[1] * side)
			var a0 := Vector3(a[0] * 0.85, -0.06, a[1] * 0.5 * side)
			var b0 := Vector3(b[0] * 0.85, -0.06, b[1] * 0.5 * side)
			_tri(st, [a0, b0, b1], wood)
			_tri(st, [a0, b1, a1], wood)
			var ma := Vector3(a[0], a[2] - 0.025, 0)
			var mb := Vector3(b[0], b[2] - 0.025, 0)
			_tri(st, [ma, mb, b1], deck)
			_tri(st, [ma, b1, a1], deck)
	_tri(st, [Vector3(-0.3, 0.12, -0.085), Vector3(-0.3, 0.12, 0.085), Vector3(-0.255, -0.06, 0)], wood)
	# Mast.
	for q in 3:
		var p := Vector2.from_angle(q * TAU / 3.0) * 0.014
		var n := Vector2.from_angle((q + 1) * TAU / 3.0) * 0.014
		_tri(st, [Vector3(0.06 + p.x, 0.06, p.y), Vector3(0.06 + n.x, 0.06, n.y), Vector3(0.06, 0.74, 0)], wood)
	# Segel weit ausgestellt und gebläht, damit man sie auch von schräg oben sieht.
	var top := Vector3(0.045, 0.72, 0)
	var low := Vector3(0.045, 0.2, 0)
	var boom := Vector3(-0.2, 0.2, 0.25)
	var mid := Vector3(-0.1, 0.36, 0.17)
	_tri(st, [top, low, mid], cloth)
	_tri(st, [low, boom, mid], Color("#b5654f"))
	_tri(st, [boom, top, mid], cloth)
	_tri(st, [Vector3(0.075, 0.64, 0), Vector3(0.12, 0.19, 0.17), Vector3(0.34, 0.18, 0)], cloth.darkened(0.06))
	return st.commit()
