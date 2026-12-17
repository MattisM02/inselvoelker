extends RefCounted
## Blockouts (Code, ohne Credits) für Vorschlag B: je Volk Siedlung, Stadt, Straße als Low-Poly-Mesh.
## Einheiten wie die GLB-Figuren: Siedlung ca. 0,27 breit, Stadt ca. 0,42, Straße 0,62 × 0,2; Vorderseite +Z.

const WOOD := Color("#8a6240")
const WOOD_D := Color("#5d4029")
const WOOD_L := Color("#a98257")
const STONE := Color("#98938a")
const STONE_D := Color("#75716b")
const STONE_L := Color("#b3ada1")
const PLASTER := Color("#b9935f")
const DRIFT := Color("#a48f72")
const DOOR := Color("#46301f")
const LIGHT := Color("#f1c766")
const ROPE := Color("#c9ab76")

var _v := PackedVector3Array()
var _c := PackedColorArray()
var _xf := Transform3D.IDENTITY


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var l := col.srgb_to_linear()
	for p in [a, b, c]:
		_v.append(_xf * p)
		_c.append(l)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


## Quader, Mitte der Unterseite bei p; top = Verjüngung oben.
func box(p: Vector3, s: Vector3, col: Color, top := 1.0) -> void:
	var x := s.x * 0.5
	var z := s.z * 0.5
	var b := [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z)]
	var u := []
	for q in b:
		u.append(p + Vector3(q.x * top, s.y, q.z * top))
	for i in 4:
		b[i] += p
	for i in 4:
		var j := (i + 1) % 4
		_quad(b[i], b[j], u[j], u[i], col)
	_quad(u[0], u[1], u[2], u[3], col)


## Vieleck-Säule bzw. Kegel (r1 = 0).
func cyl(p: Vector3, r0: float, r1: float, h: float, n: int, col: Color, cap := true) -> void:
	for i in n:
		var a := TAU * (i + 0.5) / n
		var b := TAU * (i + 1.5) / n
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var t := p + Vector3(0, h, 0)
		if r1 <= 0.0:
			_tri(p + da * r0, p + db * r0, t, col.darkened(0.05 * (i % 2)))
		else:
			_quad(p + da * r0, p + db * r0, t + db * r1, t + da * r1, col)
			if cap:
				_tri(t, t + da * r1, t + db * r1, col)


## Satteldach aus abgestuften Schindelreihen. First längs Z (along_z) oder X; w = Spannweite, l = Länge.
func gable(p: Vector3, w: float, l: float, h: float, along_z: bool, col: Color, wall: Color, rows := 3, over := 0.03) -> void:
	var keep := _xf
	_xf = _xf * Transform3D(Basis(Vector3.UP, 0.0 if along_z else PI * 0.5), p)
	var hw := w * 0.5
	for e in [-1.0, 1.0]:
		var z: float = e * (l * 0.5 - over)
		_tri(Vector3(-hw + over, 0, z), Vector3(hw - over, 0, z), Vector3(0, h - 0.01, z), wall)
	for side in [-1.0, 1.0]:
		for r in rows:
			var t0 := float(r) / rows
			var t1 := float(r + 1) / rows
			var lift := 0.022
			var a := Vector3(side * hw * (1.0 - t0), h * t0 - 0.012, 0)
			var b := Vector3(side * hw * (1.0 - t1), h * t1 - 0.012, 0)
			var nrm := Vector3(side * h, hw, 0).normalized()
			var a1 := a + nrm * lift
			var b1 := b + nrm * lift * 0.45
			var zz := Vector3(0, 0, l * 0.5)
			var cc := col.darkened(0.07 * (rows - 1 - r) / maxf(1.0, rows - 1))
			_quad(a1 - zz, a1 + zz, b1 + zz, b1 - zz, cc)
			_quad(a - zz, a + zz, a1 + zz, a1 - zz, col.darkened(0.22))
			for e in [-1.0, 1.0]:
				_quad(a + zz * e, b + zz * e, b1 + zz * e, a1 + zz * e, col.darkened(0.16))
	box(Vector3(0, h - 0.012, 0), Vector3(0.028, 0.026, l + 0.01), col.lightened(0.06))
	_xf = keep


func window(p: Vector3, w := 0.035, h := 0.04) -> void:
	box(p + Vector3(0, -0.006, 0), Vector3(w + 0.016, h + 0.012, 0.008), WOOD_D)
	box(p, Vector3(w, h, 0.014), LIGHT)


func door(p: Vector3, w := 0.05, h := 0.075) -> void:
	box(p, Vector3(w + 0.02, h + 0.012, 0.01), WOOD_D)
	box(p, Vector3(w, h, 0.016), DOOR)


## Fahnenmast mit großer, leicht gewellter Fahne in Volksfarbe.
func flag(p: Vector3, h: float, col: Color, w := 0.13, fh := 0.075) -> void:
	box(p, Vector3(0.014, h, 0.014), WOOD_D)
	var y := p.y + h - fh - 0.004
	var seg := 3
	for i in seg:
		var x0 := p.x + 0.007 + w * i / seg
		var x1 := p.x + 0.007 + w * (i + 1) / seg
		var z0 := p.z + (0.016 if i % 2 else 0.0)
		var z1 := p.z + (0.0 if i % 2 else 0.016)
		var s0 := 0.08 * fh * i
		var s1 := 0.08 * fh * (i + 1)
		_quad(Vector3(x0, y + s0, z0), Vector3(x1, y + s1, z1), Vector3(x1, y + fh - s1, z1), Vector3(x0, y + fh - s0, z0), col.darkened(0.08 * (i % 2)))


func battlements(p: Vector3, sx: float, sz: float, col: Color, s := 0.04, n := 3) -> void:
	for i in n:
		var t := -0.5 + float(i) / (n - 1)
		for e in [-0.5, 0.5]:
			box(p + Vector3(t * (sx - s), 0, e * (sz - s)), Vector3(s, s, s), col)
			if i > 0 and i < n - 1:
				box(p + Vector3(e * (sx - s), 0, t * (sz - s)), Vector3(s, s, s), col)


func timber(p: Vector3, s: Vector3) -> void:
	for x in [-0.5, 0.0, 0.5]:
		box(p + Vector3(x * s.x, 0, s.z * 0.5), Vector3(0.018, s.y, 0.012), WOOD_D)
	for y in [0.0, s.y - 0.016]:
		box(p + Vector3(0, y, s.z * 0.5), Vector3(s.x, 0.016, 0.012), WOOD_D)
		for e in [-0.5, 0.5]:
			box(p + Vector3(e * s.x, y, 0), Vector3(0.012, 0.016, s.z), WOOD_D)
	for e in [-0.5, 0.5]:
		for z in [-0.5, 0.0]:
			box(p + Vector3(e * s.x, 0, z * s.z), Vector3(0.012, s.y, 0.018), WOOD_D)


func logs(p: Vector3, s: Vector3, n: int) -> void:
	var h := s.y / n
	for i in n:
		var c := WOOD if i % 2 else WOOD.darkened(0.14)
		box(p + Vector3(0, i * h, 0), Vector3(s.x + (0.03 if i % 2 else 0.0), h * 0.96, s.z + (0.0 if i % 2 else 0.03)), c)


func awning(p: Vector3, w: float, d: float, col: Color) -> void:
	var n := 4
	for i in n:
		var x0 := p.x - w * 0.5 + w * i / n
		var x1 := x0 + w / n
		_quad(Vector3(x0, p.y, p.z), Vector3(x1, p.y, p.z), Vector3(x1, p.y - 0.035, p.z + d), Vector3(x0, p.y - 0.035, p.z + d), col if i % 2 == 0 else WOOD)
	for e in [-0.46, 0.46]:
		box(Vector3(p.x + e * w, 0.0, p.z + d - 0.01), Vector3(0.01, p.y - 0.035, 0.01), WOOD_D)
	box(Vector3(p.x, 0.0, p.z + d * 0.55), Vector3(w * 0.8, 0.035, d * 0.5), WOOD_L)


func build(kind: String, volk: String, col: Color) -> ArrayMesh:
	_v.clear()
	_c.clear()
	_xf = Transform3D.IDENTITY
	call("_%s_%s" % [kind, volk], col)
	var nrm := PackedVector3Array()
	for i in range(0, _v.size(), 3):
		var n := (_v[i + 2] - _v[i]).cross(_v[i + 1] - _v[i]).normalized()
		for k in 3:
			nrm.append(n)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- Handelsliga: Fachwerk, Marktstand, Stadt mit Glockenturm -----------------------------

func _settlement_handelsliga(col: Color) -> void:
	box(Vector3(0, 0, -0.01), Vector3(0.2, 0.025, 0.2), STONE_D)
	box(Vector3(0, 0.025, -0.01), Vector3(0.18, 0.09, 0.18), PLASTER)
	timber(Vector3(0, 0.025, -0.01), Vector3(0.18, 0.09, 0.18))
	door(Vector3(-0.045, 0.02, 0.083), 0.04, 0.065)
	gable(Vector3(0, 0.115, -0.01), 0.25, 0.23, 0.14, true, col, PLASTER)
	window(Vector3(0, 0.14, 0.076), 0.03, 0.035)
	awning(Vector3(0.055, 0.085, 0.085), 0.085, 0.06, col)
	box(Vector3(0.07, 0.16, -0.06), Vector3(0.035, 0.09, 0.035), STONE)


func _city_handelsliga(col: Color) -> void:
	box(Vector3(0.05, 0, 0), Vector3(0.3, 0.03, 0.24), STONE_D)
	box(Vector3(0.05, 0.03, 0), Vector3(0.28, 0.13, 0.21), PLASTER)
	timber(Vector3(0.05, 0.03, 0), Vector3(0.28, 0.13, 0.21))
	door(Vector3(0.05, 0.02, 0.1), 0.055, 0.085)
	window(Vector3(0.14, 0.075, 0.1))
	gable(Vector3(0.05, 0.16, 0), 0.27, 0.34, 0.13, false, col, PLASTER)
	# Glockenturm
	box(Vector3(-0.13, 0, 0.02), Vector3(0.14, 0.2, 0.14), STONE)
	box(Vector3(-0.13, 0.2, 0.02), Vector3(0.13, 0.12, 0.13), PLASTER)
	timber(Vector3(-0.13, 0.2, 0.02), Vector3(0.13, 0.12, 0.13))
	window(Vector3(-0.13, 0.24, 0.085), 0.035, 0.05)
	_xf = Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(-0.13, 0.32, 0.02))
	for r in 3:
		cyl(Vector3(0, r * 0.045, 0), 0.135 - r * 0.04, 0.085 - r * 0.0425 if r < 2 else 0.0, 0.05 if r < 2 else 0.08, 4, col.darkened(0.06 * (2 - r)))
	_xf = Transform3D.IDENTITY
	flag(Vector3(-0.13, 0.46, 0.02), 0.15, col, 0.15, 0.09)
	awning(Vector3(0.15, 0.1, 0.105), 0.13, 0.07, col)


func _road_handelsliga(col: Color) -> void:
	box(Vector3.ZERO, Vector3(0.62, 0.03, 0.17), WOOD_D)
	for e in [-1.0, 1.0]:
		box(Vector3(0, 0, e * 0.085), Vector3(0.62, 0.045, 0.022), WOOD)
	for i in 5:
		box(Vector3(-0.248 + i * 0.124, 0.03, 0), Vector3(0.112, 0.022, 0.135), col.darkened(0.07 * (i % 2)), 0.94)


# --- Bergvolk: Stein, Minentor, Stadt als Burg mit Turm -----------------------------------

func _settlement_bergvolk(col: Color) -> void:
	box(Vector3.ZERO, Vector3(0.25, 0.05, 0.2), STONE_D, 0.96)
	box(Vector3(0, 0.05, 0), Vector3(0.235, 0.07, 0.185), STONE, 0.96)
	for x in [-0.11, 0.11]:
		box(Vector3(x, 0, 0.085), Vector3(0.045, 0.1, 0.04), STONE_L, 0.9)
	door(Vector3(0, 0, 0.092), 0.07, 0.08)
	box(Vector3(0, 0.083, 0.1), Vector3(0.115, 0.02, 0.025), WOOD)
	gable(Vector3(0, 0.115, 0), 0.24, 0.29, 0.1, false, col, STONE)
	box(Vector3(0.085, 0.15, -0.045), Vector3(0.045, 0.09, 0.045), STONE_D)


func _city_bergvolk(col: Color) -> void:
	# Bergfried hinten, Halle vorn, Eckturm
	box(Vector3(0.05, 0, 0.02), Vector3(0.3, 0.06, 0.24), STONE_D, 0.97)
	box(Vector3(0.05, 0.06, 0.02), Vector3(0.285, 0.1, 0.225), STONE, 0.98)
	battlements(Vector3(0.05, 0.16, 0.02), 0.28, 0.22, STONE_L, 0.042, 4)
	gable(Vector3(0.06, 0.165, 0.01), 0.15, 0.2, 0.09, false, col, STONE)
	door(Vector3(0.06, 0, 0.135), 0.07, 0.1)
	cyl(Vector3(-0.12, 0, -0.01), 0.1, 0.085, 0.3, 8, STONE)
	cyl(Vector3(-0.12, 0.29, -0.01), 0.1, 0.1, 0.045, 8, STONE_L)
	window(Vector3(-0.12, 0.2, 0.072), 0.026, 0.045)
	cyl(Vector3(-0.12, 0.335, -0.01), 0.125, 0.0, 0.15, 8, col)
	flag(Vector3(-0.12, 0.45, -0.01), 0.16, col, 0.15, 0.09)
	cyl(Vector3(0.19, 0, 0.11), 0.05, 0.045, 0.2, 6, STONE_L)
	cyl(Vector3(0.19, 0.2, 0.11), 0.07, 0.0, 0.09, 6, col)


func _road_bergvolk(col: Color) -> void:
	box(Vector3.ZERO, Vector3(0.62, 0.035, 0.18), STONE_D, 0.98)
	for i in 7:
		for e in [-1.0, 1.0]:
			box(Vector3(-0.265 + i * 0.0885, 0, e * 0.083), Vector3(0.08, 0.052 - 0.006 * (i % 2), 0.034), STONE if i % 2 else STONE_L, 0.9)
	for i in 4:
		box(Vector3(-0.2325 + i * 0.155, 0.033, 0), Vector3(0.143, 0.02, 0.118), col.lightened(0.05 * (i % 2)), 0.95)


# --- Waldläufer: Blockhaus mit steilem Dach, Stadt mit Hochsitz-Turm -----------------------

func _settlement_waldlaeufer(col: Color) -> void:
	logs(Vector3(0, 0, -0.01), Vector3(0.18, 0.09, 0.19), 4)
	door(Vector3(0, 0, 0.1), 0.05, 0.08)
	gable(Vector3(0, 0.075, -0.015), 0.27, 0.22, 0.17, true, col, WOOD, 4)
	window(Vector3(0, 0.125, 0.068), 0.032, 0.035)


func _city_waldlaeufer(col: Color) -> void:
	logs(Vector3(0.07, 0, 0), Vector3(0.25, 0.1, 0.22), 4)
	door(Vector3(0.07, 0, 0.115), 0.055, 0.08)
	window(Vector3(0.15, 0.04, 0.115), 0.03, 0.03)
	gable(Vector3(0.07, 0.09, 0), 0.28, 0.32, 0.1, false, col, WOOD)
	logs(Vector3(0.07, 0.14, 0), Vector3(0.13, 0.08, 0.12), 3)
	gable(Vector3(0.07, 0.205, 0), 0.2, 0.2, 0.13, true, col, WOOD)
	# Ausguck: vier schräge Beine, Plattform, Dach
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box(Vector3(-0.15 + x * 0.045, 0, 0.03 + z * 0.045), Vector3(0.02, 0.27, 0.02), WOOD_D)
	for y in [0.09, 0.18]:
		box(Vector3(-0.15, y, 0.075), Vector3(0.11, 0.014, 0.012), WOOD)
	box(Vector3(-0.15, 0.26, 0.03), Vector3(0.14, 0.02, 0.14), WOOD_L)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box(Vector3(-0.15 + x * 0.055, 0.28, 0.03 + z * 0.055), Vector3(0.014, 0.075, 0.014), WOOD_D)
	box(Vector3(-0.15, 0.28, 0.09), Vector3(0.12, 0.03, 0.01), WOOD)
	_xf = Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(-0.15, 0.35, 0.03))
	cyl(Vector3.ZERO, 0.135, 0.075, 0.045, 4, col.darkened(0.06))
	cyl(Vector3(0, 0.045, 0), 0.085, 0.0, 0.07, 4, col)
	_xf = Transform3D.IDENTITY
	flag(Vector3(-0.15, 0.44, 0.03), 0.16, col, 0.15, 0.09)


func _road_waldlaeufer(col: Color) -> void:
	for e in [-1.0, 1.0]:
		box(Vector3(0, 0, e * 0.06), Vector3(0.62, 0.03, 0.03), WOOD_D)
	for i in 8:
		var w := 0.19 + 0.018 * (i % 2)
		box(Vector3(-0.2713 + i * 0.0775, 0.028, 0), Vector3(0.068, 0.024, w * 0.72), col.lightened(0.07 * (i % 2)))
		for e in [-1.0, 1.0]:
			box(Vector3(-0.2713 + i * 0.0775, 0.028, e * w * 0.43), Vector3(0.068, 0.024, w * 0.14), WOOD_L if i % 2 else WOOD)


# --- Seefahrerbund: Fischerhaus, Stadt mit hohem Leuchtturm --------------------------------

func _settlement_seefahrerbund(col: Color) -> void:
	box(Vector3(0.01, 0, 0), Vector3(0.25, 0.02, 0.23), WOOD_L)
	for x in [-0.11, 0.13]:
		box(Vector3(x, 0, 0.11), Vector3(0.022, 0.055, 0.022), WOOD_D)
	for i in 3:
		box(Vector3(0, 0.02 + i * 0.03, -0.02), Vector3(0.2, 0.029, 0.15), DRIFT if i % 2 == 0 else DRIFT.darkened(0.1))
	door(Vector3(-0.045, 0.015, 0.053), 0.045, 0.07)
	window(Vector3(0.05, 0.05, 0.053), 0.04, 0.035)
	gable(Vector3(0, 0.105, -0.02), 0.21, 0.25, 0.1, false, col, DRIFT)
	# Rettungsring am Giebel, Mast
	flag(Vector3(0.115, 0.0, -0.02), 0.29, col, 0.06, 0.05)


func _city_seefahrerbund(col: Color) -> void:
	box(Vector3(0.02, 0, 0), Vector3(0.4, 0.02, 0.27), WOOD_L)
	for i in 4:
		box(Vector3(0.08, 0.02 + i * 0.032, 0), Vector3(0.24, 0.031, 0.19), DRIFT if i % 2 == 0 else DRIFT.darkened(0.1))
	door(Vector3(0.05, 0.015, 0.093), 0.055, 0.085)
	window(Vector3(0.14, 0.06, 0.093))
	gable(Vector3(0.085, 0.14, 0), 0.25, 0.28, 0.12, false, col, DRIFT)
	# Leuchtturm: Stein mit zwei Ringen in Volksfarbe, Laterne, Haube
	var x := -0.12
	cyl(Vector3(x, 0, 0.02), 0.1, 0.092, 0.06, 8, STONE_D)
	var r := 0.088
	for i in 4:
		cyl(Vector3(x, 0.06 + i * 0.065, 0.02), r, r - 0.008, 0.065, 8, STONE_L if i % 2 == 0 else col)
		r -= 0.008
	cyl(Vector3(x, 0.32, 0.02), 0.085, 0.085, 0.018, 8, WOOD_D)
	cyl(Vector3(x, 0.338, 0.02), 0.045, 0.045, 0.055, 8, LIGHT)
	cyl(Vector3(x, 0.393, 0.02), 0.085, 0.0, 0.085, 8, col)
	flag(Vector3(x, 0.45, 0.02), 0.15, col, 0.15, 0.09)


func _road_seefahrerbund(col: Color) -> void:
	for x in [-0.27, 0.0, 0.27]:
		for e in [-1.0, 1.0]:
			box(Vector3(x, 0, e * 0.085), Vector3(0.032, 0.085, 0.032), WOOD_D)
			box(Vector3(x, 0.085, e * 0.085), Vector3(0.036, 0.01, 0.036), ROPE)
	for e in [-1.0, 1.0]:
		box(Vector3(0, 0.062, e * 0.085), Vector3(0.56, 0.01, 0.01), ROPE)
		box(Vector3(0, 0, e * 0.07), Vector3(0.62, 0.028, 0.02), WOOD)
	for i in 8:
		box(Vector3(-0.2713 + i * 0.0775, 0.026, 0), Vector3(0.068, 0.02, 0.14), col.lightened(0.07 * (i % 2)))
