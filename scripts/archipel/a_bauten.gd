extends RefCounted
## Gebäude des Archipel-Modus als eigene Low-Poly-Modelle aus dem Code (0 Credits): 5 Ertragsgebäude und
## 5 Werkstätten in je 3 Stufen, Hafen, Handelsposten (das Dorf bleibt das Modell des Volks). Entwurf zum Storyboard vom 19.12.2026, noch nicht im Spiel.
## Jedes Gebäude hat einen eigenen Umriss: Ertrag = offen, Natur, Arbeitsgerät, Unterstand mit Pultdach;
## Werkstatt = festes Haus mit Satteldach und einem großen Wahrzeichen (Rad, Ofen, Leine, Kranbock).
## Die Volksfarbe sitzt nur auf dem Dach. Ein Netz je Gebäude, bewegte Teile als eigene Knoten (a_bauten_leben.gd).
## Maße in Feld-Einheiten vor BUILDING_SCALE; x rechts, z nach vorn (zur Kamera).

const Leben = preload("res://scripts/archipel/a_bauten_leben.gd")

const WOOD := Color("#8f6a48")
const WOOD_DARK := Color("#5e432c")
const WOOD_PALE := Color("#dcc095")
const BARK := Color("#6b4e36")
const PLASTER := Color("#eadfc6")
const STONE := Color("#a8a59c")
const STONE_DARK := Color("#7d7b74")
const STONE_PALE := Color("#d2cdbf")
const BRICK := Color("#b5694b")
const CLAY := Color("#b0705a")
const THATCH := Color("#d4b56c")
const HOLE := Color("#2b211a")
const IRON := Color("#55555b")
const STEEL := Color("#c3c7cb")
const WOOL := Color("#f4eedd")
const LINEN := Color("#e3d6b4")
const SAFFRON := Color("#dba63f")
const SAGE := Color("#7fa58e")
const RUST := Color("#c9774a")
const BREAD := Color("#c98f4a")
const ORE := Color("#7f868e")
const WATER := Color("#8fd0cb")
const LEAF := Color("#6d8a4e")
const FIRE := Color("#ffac40")
const SMOKE := Color("#f1ece2")
const PAD := Color("#e6dcc0")

## Größe je Stufe: die Grundfläche wächst sichtbar mit.
const LEVEL_SIZE := [0.82, 0.92, 1.0]
## Neigung der Mühlenflügel nach hinten (Bogenmaß).
const SAIL_TILT := 0.5

const HEXA := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]

static var _mat_body: StandardMaterial3D
static var _mat_smoke: StandardMaterial3D
static var _puff: Mesh


## Sammelt Flächen mit einer Normale je Fläche und Farbe je Ecke zu einem Netz.
class Bau extends RefCounted:
	var st := SurfaceTool.new()
	var xf := Transform3D.IDENTITY
	var _stack: Array = []
	var _n := 0
	var faces := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func push(pos: Vector3, yaw := 0.0) -> void:
		push_t(Transform3D(Basis(Vector3.UP, yaw), pos))

	func push_t(t: Transform3D) -> void:
		_stack.append(xf)
		xf = xf * t

	func pop() -> void:
		xf = _stack.pop_back()

	## Ebene Fläche; wird so gedreht, dass sie von inside weg zeigt. Jede Fläche ist eine Spur heller oder dunkler.
	func face(pts: Array, col: Color, inside: Vector3) -> void:
		var a: Vector3 = pts[0]
		var nrm := Vector3.ZERO
		for i in range(1, pts.size() - 1):
			nrm += ((pts[i] as Vector3) - a).cross((pts[i + 1] as Vector3) - a)
		if nrm.length_squared() < 1e-16:
			return
		nrm = nrm.normalized()
		var c := Vector3.ZERO
		for p in pts:
			c += p as Vector3
		c /= float(pts.size())
		var order := pts
		if nrm.dot(c - inside) < 0.0:
			nrm = -nrm
			order = pts.duplicate()
			order.reverse()
		_n += 1
		var k := 1.0 + (fposmod(sin(float(_n) * 12.9898) * 43758.5453, 1.0) - 0.5) * 0.07
		var cc := Color(col.r * k, col.g * k, col.b * k, 1.0)
		for i in range(1, order.size() - 1):
			for p in [order[0], order[i + 1], order[i]]:
				st.set_normal(nrm)
				st.set_color(cc)
				st.add_vertex(p as Vector3)
			faces += 1

	## Gewölbter Körper aus Ecken und Flächen (Listen von Ecken-Nummern); cols färbt einzelne Flächen um.
	func solid(verts: Array, fl: Array, col: Color, cols: Array = []) -> void:
		var w: Array = []
		var c := Vector3.ZERO
		for v in verts:
			var p: Vector3 = xf * (v as Vector3)
			w.append(p)
			c += p
		c /= float(w.size())
		for i in fl.size():
			var pts: Array = []
			for idx in fl[i]:
				pts.append(w[idx])
			var fc := col
			if i < cols.size() and cols[i] != null:
				fc = cols[i]
			face(pts, fc, c)

	## Quader, pos = Mitte der Unterseite; top verjüngt die Oberseite (x, z). rot in Bogenmaß.
	func box(size: Vector3, col: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, top := Vector2.ONE, cols: Array = []) -> void:
		var x := size.x * 0.5
		var z := size.z * 0.5
		push_t(Transform3D(Basis.from_euler(rot), pos))
		solid([Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z),
			Vector3(-x * top.x, size.y, -z * top.y), Vector3(x * top.x, size.y, -z * top.y), Vector3(x * top.x, size.y, z * top.y), Vector3(-x * top.x, size.y, z * top.y)], HEXA, col, cols)
		pop()

	## Balken von a nach b mit Querschnitt w × d; side legt fest, wohin die Breite w zeigt.
	func beam(a: Vector3, b: Vector3, w: float, col: Color, d := -1.0, side := Vector3.ZERO, top := Vector2.ONE) -> void:
		var dir := b - a
		var y := dir.normalized()
		var x := side if side != Vector3.ZERO else Vector3.UP.cross(y)
		x = x - y * x.dot(y)
		x = Vector3.RIGHT if x.length() < 0.001 else x.normalized()
		if absf(x.dot(y)) > 0.99:
			x = Vector3.BACK
		var zz := x.cross(y).normalized()
		push_t(Transform3D(Basis(x, y, zz), a))
		box(Vector3(w, dir.length(), w if d < 0.0 else d), col, Vector3.ZERO, Vector3.ZERO, top)
		pop()

	## Walze oder Kegelstumpf, pos = Mitte der Unterseite. cap färbt die Deckel, alt jede zweite Seitenfläche.
	func cyl(rb: float, rt: float, h: float, sides: int, col: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, cap = null, alt = null, phase := 0.0) -> void:
		var verts: Array = []
		for ring in 2:
			for i in sides:
				var a := TAU * (float(i) + phase) / sides
				var r := rb if ring == 0 else rt
				verts.append(Vector3(cos(a) * r, h * ring, sin(a) * r))
		var fl: Array = []
		var cols: Array = []
		for i in sides:
			var j := (i + 1) % sides
			fl.append([i, j, sides + j, sides + i])
			cols.append(alt if alt != null and i % 2 == 1 else null)
		fl.append(range(sides))
		fl.append(range(sides, sides * 2))
		cols.append(cap)
		cols.append(cap)
		push_t(Transform3D(Basis.from_euler(rot), pos))
		solid(verts, fl, col, cols)
		pop()

	## Walze von a nach b (Stämme, Achsen).
	func rod(a: Vector3, b: Vector3, ra: float, rb2: float, sides: int, col: Color, cap = null) -> void:
		var dir := b - a
		var y := dir.normalized()
		var x := Vector3.UP.cross(y)
		x = Vector3.RIGHT if x.length() < 0.001 else x.normalized()
		push_t(Transform3D(Basis(x, y, x.cross(y)), a))
		cyl(ra, rb2, dir.length(), sides, col, Vector3.ZERO, Vector3.ZERO, cap, null, 0.5)
		pop()

	## Halbkugel-Kuppel mit Facetten, pos = Mitte der Grundfläche.
	func dome(r: Vector3, sides: int, rings: int, col: Color, pos := Vector3.ZERO, phase := 0.0) -> void:
		var verts: Array = []
		for k in rings:
			var phi := PI * 0.5 * float(k) / rings
			for i in sides:
				var a := TAU * (float(i) + phase) / sides
				verts.append(Vector3(cos(a) * cos(phi) * r.x, sin(phi) * r.y, sin(a) * cos(phi) * r.z))
		verts.append(Vector3(0, r.y, 0))
		var fl: Array = []
		for k in rings:
			for i in sides:
				var j := (i + 1) % sides
				if k < rings - 1:
					fl.append([k * sides + i, k * sides + j, (k + 1) * sides + j, (k + 1) * sides + i])
				else:
					fl.append([k * sides + i, k * sides + j, rings * sides])
		fl.append(range(sides))
		push(pos)
		solid(verts, fl, col)
		pop()

	## Unregelmäßiger Klumpen (Fels, Schaf, Busch, Sack). ground = true schneidet ihn unten flach ab.
	func blob(r: Vector3, col: Color, pos: Vector3, seed_value: int, jit := 0.16, sides := 6, rings := 4, ground := false) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var grid: Array = []
		for k in rings + 1:
			var phi := -PI * 0.5 + PI * float(k) / rings
			var row: Array = []
			var apex := rng.randf_range(1.0 - jit, 1.0 + jit)
			for i in sides:
				var a := TAU * (float(i) + 0.5 * (k % 2)) / sides
				var m := apex if k == 0 or k == rings else rng.randf_range(1.0 - jit, 1.0 + jit)
				var v := Vector3(cos(a) * cos(phi) * r.x, sin(phi) * r.y, sin(a) * cos(phi) * r.z) * m
				if ground:
					v.y = maxf(v.y, 0.0)
				row.append(xf * (pos + v))
			grid.append(row)
		var c: Vector3 = xf * (pos + Vector3(0, r.y * (0.3 if ground else 0.0), 0))
		for k in rings:
			for i in sides:
				var j := (i + 1) % sides
				face([grid[k][i], grid[k][j], grid[k + 1][i]], col, c)
				face([grid[k][j], grid[k + 1][j], grid[k + 1][i]], col, c)

	## Ringwall (Grube, Brunnen): außen geböscht, innen steil; inner färbt die Innenseite.
	func mound(r_out: float, r_top: float, r_in: float, h: float, sides: int, col: Color, inner: Color, pos := Vector3.ZERO) -> void:
		push(pos)
		for i in sides:
			var a0 := TAU * float(i) / sides
			var a1 := TAU * float(i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var up := Vector3(0, h, 0)
			solid([d0 * r_out, d1 * r_out, d1 * r_in * 0.92, d0 * r_in * 0.92, d0 * r_top + up, d1 * r_top + up, d1 * r_in + up, d0 * r_in + up],
				HEXA, col, [null, null, null, null, inner, null])
		pop()

	## Reif in der xy-Ebene um den Ursprung (Radkranz), Breite entlang z.
	func hoop(r_out: float, r_in: float, width: float, sides: int, col: Color) -> void:
		var z := width * 0.5
		for i in sides:
			var a0 := TAU * float(i) / sides
			var a1 := TAU * float(i + 1) / sides
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			solid([d0 * r_out - Vector3(0, 0, z), d1 * r_out - Vector3(0, 0, z), d1 * r_out + Vector3(0, 0, z), d0 * r_out + Vector3(0, 0, z),
				d0 * r_in - Vector3(0, 0, z), d1 * r_in - Vector3(0, 0, z), d1 * r_in + Vector3(0, 0, z), d0 * r_in + Vector3(0, 0, z)], HEXA, col)

	## Gezahnte Scheibe in der xy-Ebene (Sägeblatt).
	func star(r: float, r_in: float, teeth: int, thick: float, col: Color) -> void:
		var o: Vector3 = xf * Vector3.ZERO
		var n := teeth * 2
		for i in n:
			var a0 := TAU * float(i) / n
			var a1 := TAU * float(i + 1) / n
			var p0 := Vector3(cos(a0), sin(a0), 0) * (r if i % 2 == 0 else r_in)
			var p1 := Vector3(cos(a1), sin(a1), 0) * (r_in if i % 2 == 0 else r)
			var zz := Vector3(0, 0, thick * 0.5)
			face([xf * zz, xf * (p0 + zz), xf * (p1 + zz)], col, o)
			face([xf * -zz, xf * (p0 - zz), xf * (p1 - zz)], col, o)
			face([xf * (p0 - zz), xf * (p1 - zz), xf * (p1 + zz), xf * (p0 + zz)], col.darkened(0.2), o)

	func node(material: Material = null) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material if material != null else a_body()
		return mi

	static func a_body() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.92
		m.metallic = 0.0
		return m


## Sehr helle Volksfarben (Elfenbein) leicht abgetönt, damit das Dach im warmen Licht nicht ausbrennt.
static func _folk(color: Color) -> Color:
	if color.get_luminance() > 0.8:
		return Color(color.r * 0.86, color.g * 0.83, color.b * 0.76)
	return color


## Größe je Stufe setzen und die Grundfläche merken: "radius" = halbe mittlere Breite auf dem Boden
## (Feld-Einheiten vor der Vergrößerung auf dem Brett), "size" = Größe der Stufe.
static func _measure(root: Node3D, size: float) -> void:
	var box: AABB = (root.get_child(0) as MeshInstance3D).mesh.get_aabb()
	root.scale = Vector3.ONE * size
	root.set_meta("size", size)
	root.set_meta("radius", (box.size.x + box.size.z) * 0.25 * size)


## Farbe für Dachlatten, First und Dachkante: bei heller Volksfarbe (Elfenbein) ein warmes Braun,
## damit das Dach auf Stein und Sand einen klaren Rand hat; sonst die Dachfarbe etwas dunkler.
static func _trim(col: Color, dark := 0.16) -> Color:
	if col.get_luminance() > 0.6:
		return Color("#a8622f")
	return col.darkened(dark)


static func _hell(col: Color) -> bool:
	return col.get_luminance() > 0.6


static func _body() -> StandardMaterial3D:
	if _mat_body == null:
		_mat_body = Bau.a_body()
	return _mat_body


static func _finish(root: Node3D, b: Bau) -> void:
	var mi := b.node(_body())
	root.add_child(mi)
	root.move_child(mi, 0)
	root.set_meta("faces", int(root.get_meta("faces", 0)) + b.faces)


## Bewegtes Teil: eigenes Netz mit Drehpunkt pos.
static func _part(root: Node3D, b: Bau, pos: Vector3) -> MeshInstance3D:
	var mi := b.node(_body())
	mi.position = pos
	root.add_child(mi)
	root.set_meta("faces", int(root.get_meta("faces", 0)) + b.faces)
	return mi


## Glut: leuchtendes Netz, das flackert.
static func _glow(root: Leben, b: Bau, energy := 2.2, flicker := 1.4) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = FIRE
	m.emission_enabled = true
	m.emission = FIRE
	m.emission_energy_multiplier = energy
	var mi := b.node(m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if flicker > 0.0:
		root.glow(m, energy, flicker, 5.0)


static func _smoke(root: Leben, origin: Vector3, rise := 0.2, size := 1.0, count := 4) -> void:
	if _puff == null:
		var b := Bau.new()
		b.blob(Vector3(0.03, 0.026, 0.03), SMOKE, Vector3.ZERO, 7, 0.2, 6, 3)
		_puff = b.st.commit()
		_mat_smoke = Bau.a_body()
		_mat_smoke.emission_enabled = true
		_mat_smoke.emission = SMOKE
		_mat_smoke.emission_energy_multiplier = 0.18
	var puffs: Array = []
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = _puff
		mi.material_override = _mat_smoke
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		puffs.append(mi)
	root.smoke(puffs, origin, rise, Vector3(0.07, 0, -0.02), 5.0, size)


# ---------------------------------------------------------------- Bauteile

## Dickes Satteldach, First entlang x, Unterkante der Giebel auf Höhe y.
static func _roof(b: Bau, w: float, d: float, y: float, rh: float, col: Color, ov := 0.022, thick := 0.02) -> void:
	var x := w * 0.5 + ov
	for s: float in [-1.0, 1.0]:
		var a := Vector3(0, y + rh, -s * 0.004)
		var e := Vector3(0, y - ov * rh / (d * 0.5), s * (d * 0.5 + ov))
		var u := (e - a).normalized()
		var n := Vector3(0, absf(u.z), -u.y * s) * thick
		var dx := Vector3(x, 0, 0)
		b.solid([a - dx, a + dx, e + dx, e - dx, a - dx + n, a + dx + n, e + dx + n, e - dx + n], HEXA, col)
		for t: float in [0.38, 0.7, 0.985]:
			var p := a.lerp(e, t) + n * 0.9
			b.beam(p - dx, p + dx, thick * 0.42, _trim(col))
		if _hell(col):
			# Ortgang: warmer Rand an beiden Giebeln.
			for sx: float in [-1.0, 1.0]:
				b.beam(a + dx * sx + n * 0.9, e + dx * sx + n * 0.9, thick * 0.5, _trim(col))
	# Firstbalken deckt die Fuge.
	b.box(Vector3(x * 2.0 + 0.004, thick * 0.9, thick * 1.1), _trim(col, 0.12), Vector3(0, y + rh + thick * 0.55, 0))


## Festes Haus mit Satteldach (First entlang x, Vorderseite +z). Optionen: timber, planks, base, door, windows.
static func _house(b: Bau, pos: Vector3, yaw: float, w: float, d: float, h: float, rh: float, wall: Color, roofc: Color, o := {}) -> void:
	b.push(pos, yaw)
	var x := w * 0.5
	var z := d * 0.5
	# Helles Dach (Elfenbein) über heller Wand verschwimmt: die Wand wird dunkler und wärmer.
	if _hell(roofc) and wall.get_luminance() > 0.55:
		wall = wall.darkened(0.2).lerp(Color("#b98f5e"), 0.35)
	if o.get("base", true):
		b.box(Vector3(w + 0.012, 0.018, d + 0.012), o.get("base_col", STONE), Vector3.ZERO)
	b.box(Vector3(w, h, d), wall)
	b.solid([Vector3(-x, h, -z), Vector3(-x, h, z), Vector3(-x, h + rh, 0), Vector3(x, h, -z), Vector3(x, h, z), Vector3(x, h + rh, 0)],
		[[0, 1, 2], [3, 4, 5], [0, 2, 5, 3], [1, 2, 5, 4]], wall)
	var beam_col: Color = o.get("beam", WOOD_DARK)
	var t := 0.013
	if o.get("timber", false):
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(t, h, t), beam_col, Vector3(sx * (x - t * 0.3), 0, z - t * 0.3))
			b.box(Vector3(t, h, t), beam_col, Vector3(sx * (x - t * 0.3), 0, -z + t * 0.3))
			b.beam(Vector3(sx * (x - 0.01), h * 0.18, z + 0.002), Vector3(sx * x * 0.35, h * 0.95, z + 0.002), t * 0.8, beam_col, 0.006)
		b.box(Vector3(w + 0.006, t, t), beam_col, Vector3(0, h - t * 0.5, z))
		b.box(Vector3(t, t, d + 0.006), beam_col, Vector3(-x, h - t * 0.5, 0))
		b.box(Vector3(t, t, d + 0.006), beam_col, Vector3(x, h - t * 0.5, 0))
	if o.get("planks", false):
		for i in 3:
			b.box(Vector3(w + 0.004, 0.004, d + 0.004), wall.darkened(0.18), Vector3(0, h * (0.25 + 0.25 * i), 0))
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(t, h, t), beam_col, Vector3(sx * (x - t * 0.2), 0, z - t * 0.2))
	if o.has("door"):
		var dx: float = o.door
		b.box(Vector3(0.042, h * 0.66, 0.008), HOLE.lightened(0.12), Vector3(dx, 0.012, z))
		b.box(Vector3(0.054, 0.01, 0.012), beam_col, Vector3(dx, 0.012 + h * 0.66, z))
	for wx: float in o.get("windows", []):
		b.box(Vector3(0.032, 0.03, 0.008), Color("#f0c26a"), Vector3(wx, h * 0.48, z))
		b.box(Vector3(0.04, 0.007, 0.012), beam_col, Vector3(wx, h * 0.48 - 0.007, z))
	_roof(b, w, d, h, rh, roofc)
	b.pop()


## Offener Unterstand mit Pultdach (hinten hoch, vorn tief): das Dach in Volksfarbe zeigt zur Kamera.
static func _shelter(b: Bau, pos: Vector3, yaw: float, w: float, d: float, h: float, roofc: Color, wall := true) -> void:
	b.push(pos, yaw)
	var x := w * 0.5
	var z := d * 0.5
	var hf := h * 0.66
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(0.014, h, 0.014), WOOD_DARK, Vector3(sx * (x - 0.008), 0, -z + 0.008))
		b.box(Vector3(0.014, hf, 0.014), WOOD_DARK, Vector3(sx * (x - 0.008), 0, z - 0.008))
	if wall:
		b.box(Vector3(w - 0.02, h * 0.78, 0.008), WOOD, Vector3(0, 0, -z + 0.006))
	var xo := x + 0.022
	var back := Vector3(0, h + 0.012, -z - 0.022)
	var front := Vector3(0, hf - 0.012, z + 0.03)
	var up := Vector3(0, 0.02, 0.006)
	var dx := Vector3(xo, 0, 0)
	b.solid([back - dx, back + dx, front + dx, front - dx, back - dx + up, back + dx + up, front + dx + up, front - dx + up], HEXA, roofc)
	for t: float in [0.03, 0.36, 0.68, 0.985]:
		var p := back.lerp(front, t) + up * 0.9
		b.beam(p - dx, p + dx, 0.009, _trim(roofc))
	if _hell(roofc):
		for sx: float in [-1.0, 1.0]:
			b.beam(back + dx * sx + up * 0.9, front + dx * sx + up * 0.9, 0.01, _trim(roofc))
	b.pop()


## Stamm mit heller Schnittfläche.
static func _log(b: Bau, a: Vector3, c: Vector3, r: float) -> void:
	b.rod(a, c, r, r * 0.92, 6, BARK, WOOD_PALE)


static func _stack(b: Bau, pos: Vector3, yaw: float, size: Vector3, nx: int, ny: int, nz: int, col: Color, gap := 0.004) -> void:
	b.push(pos, yaw)
	for iy in ny:
		for ix in nx:
			for iz in nz:
				var shade := col.lightened(0.08) if (ix + iy + iz) % 2 == 0 else col.darkened(0.06)
				b.box(size, shade, Vector3((ix - (nx - 1) * 0.5) * (size.x + gap), iy * (size.y + 0.001), (iz - (nz - 1) * 0.5) * (size.z + gap)))
	b.pop()


static func _sack(b: Bau, pos: Vector3, seed_value: int, s := 1.0, col := LINEN) -> void:
	b.blob(Vector3(0.022, 0.028, 0.02) * s, col, pos + Vector3(0, 0.022 * s, 0), seed_value, 0.1, 6, 3)
	b.box(Vector3(0.012, 0.01, 0.012) * s, col.darkened(0.15), pos + Vector3(0, 0.046 * s, 0))


static func _barrel(b: Bau, pos: Vector3, s := 1.0) -> void:
	b.cyl(0.022 * s, 0.027 * s, 0.025 * s, 7, WOOD, pos)
	b.cyl(0.027 * s, 0.022 * s, 0.025 * s, 7, WOOD, pos + Vector3(0, 0.025 * s, 0), Vector3.ZERO, WOOD_DARK)
	b.cyl(0.0285 * s, 0.0285 * s, 0.006 * s, 7, IRON, pos + Vector3(0, 0.022 * s, 0))


static func _sheep(b: Bau, pos: Vector3, yaw: float, s := 1.0) -> void:
	b.push(pos, yaw)
	b.blob(Vector3(0.027, 0.023, 0.034) * s, WOOL, Vector3(0, 0.033 * s, 0), int(pos.x * 9000.0 + pos.z * 700.0) + 3, 0.1, 6, 3)
	b.box(Vector3(0.016, 0.017, 0.02) * s, Color("#4a3a30"), Vector3(0, 0.03 * s, 0.03 * s), Vector3(0.3, 0, 0))
	for lx: float in [-1.0, 1.0]:
		for lz: float in [-1.0, 1.0]:
			b.box(Vector3(0.007, 0.016, 0.007) * s, Color("#4a3a30"), Vector3(lx * 0.013, 0, lz * 0.018) * s)
	b.pop()


## Rad in der xy-Ebene: Kranz, Speichen, auf Wunsch Schaufeln.
static func _wheel(b: Bau, r: float, width: float, spokes: int, paddles: int, col: Color) -> void:
	b.hoop(r, r * 0.84, width, 12, col)
	for i in spokes:
		var a := PI * float(i) / spokes
		var d := Vector3(cos(a), sin(a), 0)
		b.beam(-d * r * 0.9, d * r * 0.9, r * 0.11, col.darkened(0.15), width * 0.5, Vector3(0, 0, 1))
	for i in paddles:
		var a := TAU * (float(i) + 0.5) / paddles
		var d := Vector3(cos(a), sin(a), 0)
		b.beam(d * r * 0.8, d * r * 1.16, width * 1.25, WOOD_PALE.darkened(0.12), r * 0.07, Vector3(0, 0, 1))
	b.cyl(r * 0.16, r * 0.16, width * 1.3, 6, WOOD_DARK, Vector3(0, 0, -width * 0.65), Vector3(PI * 0.5, 0, 0))


## Einfacher Schwenkkran: Mast bei base, Ausleger bis tip. Gibt die Seilspitze zurück.
static func _crane(b: Bau, base: Vector3, h: float, tip: Vector3, weight := false) -> void:
	var top := base + Vector3(0, h, 0)
	var flat := Vector3(tip.x - base.x, 0, tip.z - base.z).normalized()
	b.beam(base, top, 0.02, WOOD_DARK)
	for a in 4:
		var d := Vector3(cos(a * PI * 0.5 + 0.6), 0, sin(a * PI * 0.5 + 0.6))
		b.beam(base + d * 0.05, base + Vector3(0, h * 0.3, 0), 0.012, WOOD)
	var back := top - flat * 0.07 - Vector3(0, 0.035, 0)
	b.beam(back, tip, 0.017, WOOD)
	b.beam(base + Vector3(0, h * 0.5, 0), back.lerp(tip, 0.62), 0.012, WOOD)
	if weight:
		b.box(Vector3(0.04, 0.035, 0.04), STONE_DARK, back - Vector3(0, 0.04, 0))


# ---------------------------------------------------------------- Ertragsgebäude

## Ertragsgebäude je Rohstoff (0 Holzfällerlager, 1 Lehmgrube, 2 Schafstall, 3 Mühle, 4 Mine), Stufe 1–3.
static func ertrag(res: int, level: int, color: Color) -> Node3D:
	color = _folk(color)
	var root := Leben.new()
	var b := Bau.new()
	match res:
		0:
			_holzlager(root, b, level, color)
		1:
			_lehmgrube(root, b, level, color)
		2:
			_schafstall(root, b, level, color)
		3:
			_muehle(root, b, level, color)
		_:
			_mine(root, b, level, color)
	_finish(root, b)
	_measure(root, LEVEL_SIZE[level - 1])
	return root


static func _holzlager(root: Leben, b: Bau, level: int, color: Color) -> void:
	var r := 0.027
	var rows: int = [2, 3, 4][level - 1]
	var layers: int = [2, 3, 3][level - 1]
	var len := 0.2 + 0.02 * level
	var mid := Vector3(-0.045, 0, 0.085)
	for k in layers:
		var cnt := rows - k
		for i in cnt:
			var z := (i - (cnt - 1) * 0.5) * r * 2.02
			var off := 0.012 * sin(float(k * 5 + i * 3))
			_log(b, mid + Vector3(-len * 0.5 + off, r + k * r * 1.74, z), mid + Vector3(len * 0.5 + off, r + k * r * 1.74, z), r)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(Vector3(0.012, r * 1.9 * layers * 0.75, 0.012), WOOD_DARK, mid + Vector3(sx * len * 0.3, 0, sz * (rows * r + 0.008)))
	# Hackklotz mit Axt.
	var st := Vector3(0.13, 0, 0.115)
	b.cyl(0.03, 0.026, 0.032, 7, BARK, st, Vector3.ZERO, WOOD_PALE)
	b.beam(st + Vector3(0.004, 0.03, 0), st + Vector3(0.04, 0.095, -0.006), 0.009, WOOD)
	b.box(Vector3(0.034, 0.022, 0.009), IRON, st + Vector3(-0.004, 0.026, 0), Vector3(0, 0, -0.5))
	# Baumstümpfe.
	b.cyl(0.02, 0.017, 0.018, 6, BARK, Vector3(-0.15, 0, -0.03), Vector3.ZERO, WOOD_PALE)
	# Unterstand mit Brennholz.
	var sw: float = [0.1, 0.12, 0.14][level - 1]
	var sp := Vector3(0.075, 0, -0.1)
	_shelter(b, sp, 0.0, sw, 0.075, 0.105 + 0.012 * level, color)
	_stack(b, sp + Vector3(0, 0, -0.01), 0.0, Vector3(0.026, 0.02, 0.05), int(sw / 0.036), level + 1, 1, WOOD_PALE.darkened(0.1), 0.003)
	if level >= 2:
		# Sägebock mit Stamm und Zugsäge.
		var sb := Vector3(0.145, 0, -0.0)
		for sz: float in [-0.035, 0.035]:
			b.beam(sb + Vector3(-0.028, 0, sz), sb + Vector3(0.02, 0.062, sz), 0.011, WOOD)
			b.beam(sb + Vector3(0.028, 0, sz), sb + Vector3(-0.02, 0.062, sz), 0.011, WOOD)
		_log(b, sb + Vector3(0, 0.052, -0.075), sb + Vector3(0, 0.052, 0.07), 0.021)
		var saw := Bau.new()
		saw.box(Vector3(0.1, 0.03, 0.004), STEEL, Vector3(0, 0, 0))
		saw.box(Vector3(0.012, 0.045, 0.012), WOOD_DARK, Vector3(-0.055, -0.006, 0))
		saw.box(Vector3(0.012, 0.045, 0.012), WOOD_DARK, Vector3(0.055, -0.006, 0))
		var sn := _part(root, saw, sb + Vector3(0, 0.062, 0.012))
		root.bob(sn, Vector3(0.022, 0, 0), 3.2)
	if level >= 3:
		# Dreibein mit hängendem Stamm neben dem Stapel.
		var tc := Vector3(-0.1, 0, -0.075)
		var top := tc + Vector3(0, 0.36, 0)
		for foot: Vector3 in [Vector3(-0.065, 0, 0.05), Vector3(0.07, 0, 0.045), Vector3(0, 0, -0.07)]:
			b.beam(tc + foot, top + Vector3(foot.x, 0, foot.z) * -0.08, 0.016, WOOD)
		b.box(Vector3(0.034, 0.022, 0.034), WOOD_DARK, top - Vector3(0, 0.014, 0))
		var hang := Bau.new()
		hang.beam(Vector3.ZERO, Vector3(0, -0.12, 0), 0.006, WOOD_DARK)
		hang.beam(Vector3(0, -0.12, 0), Vector3(-0.05, -0.16, 0), 0.005, WOOD_DARK)
		hang.beam(Vector3(0, -0.12, 0), Vector3(0.05, -0.16, 0), 0.005, WOOD_DARK)
		_log(hang, Vector3(-0.085, -0.185, 0), Vector3(0.085, -0.185, 0), 0.026)
		var hn := _part(root, hang, top - Vector3(0, 0.02, -0.012))
		root.sway(hn, Vector3(0, 0, 1), 0.07, 1.3)


static func _lehmgrube(root: Leben, b: Bau, level: int, color: Color) -> void:
	var ro: float = [0.105, 0.135, 0.165][level - 1]
	var pit := Vector3(-0.045, 0, 0.045)
	var dark := CLAY.darkened(0.32)
	var rim := Color("#cf9a78")
	b.mound(ro, ro * 0.86, ro * 0.7, 0.034, 9, rim, dark, pit)
	b.cyl(ro * 0.72, ro * 0.72, 0.005, 9, CLAY.darkened(0.5), pit)
	b.cyl(ro * 0.24, ro * 0.24, 0.02, 7, WATER.darkened(0.12), pit + Vector3(0.01, 0, 0))
	b.mound(ro * 0.5, ro * 0.44, ro * 0.3, 0.014, 7, dark.lightened(0.1), CLAY.darkened(0.55), pit + Vector3(0.01, 0.004, 0))
	b.blob(Vector3(0.03, 0.022, 0.028), CLAY.lightened(0.1), pit + Vector3(ro * 0.86, 0.02, -0.03), 4, 0.2, 5, 3, true)
	b.blob(Vector3(0.022, 0.018, 0.022), CLAY.lightened(0.04), pit + Vector3(-ro * 0.5, 0.025, ro * 0.72), 9, 0.2, 5, 3, true)
	# Schwenkkran mit Eimer über der Grube.
	var h: float = [0.17, 0.25, 0.34][level - 1]
	var base := pit + Vector3(-ro * 0.62, 0.02, -ro * 0.82)
	var tip := pit + Vector3(0.012, h + 0.04, 0.0)
	_crane(b, base, h, tip, level >= 2)
	var bucket := Bau.new()
	bucket.beam(Vector3(0, 0.0, 0), Vector3(0, -(h - 0.07), 0), 0.006, WOOD_DARK)
	bucket.cyl(0.018, 0.026, 0.034, 6, WOOD, Vector3(0, -(h - 0.07) - 0.034, 0), Vector3.ZERO, CLAY.darkened(0.2))
	var bn := _part(root, bucket, tip)
	root.bob(bn, Vector3(0, 0.028, 0), 0.9)
	# Unterstand, darunter trocknen Lehmquader.
	var sw: float = [0.09, 0.105, 0.125][level - 1]
	var sp := Vector3(0.11, 0, -0.105)
	_shelter(b, sp, -0.12, sw, 0.075, 0.105 + 0.012 * level, color)
	_stack(b, sp + Vector3(0, 0, 0.0), -0.12, Vector3(0.03, 0.018, 0.022), int(sw / 0.04), level, 2, CLAY.lightened(0.12))
	if level >= 2:
		_stack(b, Vector3(0.14, 0, 0.03), 0.3, Vector3(0.034, 0.02, 0.024), 2, 3, 2, CLAY.lightened(0.16))
		# Schubkarre.
		var wb := Vector3(0.105, 0, 0.13)
		b.box(Vector3(0.05, 0.022, 0.036), WOOD, wb + Vector3(0, 0.02, 0), Vector3(0, 0.5, 0.12), Vector2(1.25, 1.25))
		b.cyl(0.014, 0.014, 0.008, 6, WOOD_DARK, wb + Vector3(-0.03, 0.014, 0.014), Vector3(PI * 0.5, 0.5, 0))
		b.blob(Vector3(0.02, 0.014, 0.014), CLAY, wb + Vector3(0, 0.046, 0), 5, 0.2, 5, 3)
	if level >= 3:
		_stack(b, Vector3(0.165, 0, -0.03), 0.3, Vector3(0.034, 0.02, 0.024), 2, 4, 2, CLAY.lightened(0.2))
		# Zweiter Ausleger.
		b.beam(base + Vector3(0, h * 0.75, 0), base + Vector3(0.11, h * 0.62, -0.06), 0.014, WOOD)
		b.box(Vector3(0.03, 0.03, 0.03), CLAY.lightened(0.15), base + Vector3(0.11, h * 0.62 - 0.07, -0.06))
		b.beam(base + Vector3(0.11, h * 0.62, -0.06), base + Vector3(0.11, h * 0.62 - 0.04, -0.06), 0.005, WOOD_DARK)
		# Leiter in die Grube.
		for sx: float in [-0.012, 0.012]:
			b.beam(pit + Vector3(0.03 + sx, 0.004, 0.03), pit + Vector3(0.06 + sx, 0.06, ro * 0.9), 0.006, WOOD_PALE.darkened(0.2))
		for i in 4:
			var t := 0.2 + 0.2 * i
			b.beam(pit + Vector3(0.018, 0.004, 0.03).lerp(Vector3(0.048, 0.06, ro * 0.9), t), pit + Vector3(0.042, 0.004, 0.03).lerp(Vector3(0.072, 0.06, ro * 0.9), t), 0.005, WOOD_PALE.darkened(0.2))


static func _schafstall(root: Leben, b: Bau, level: int, color: Color) -> void:
	var rr: float = [0.09, 0.125, 0.16][level - 1]
	var n: int = [8, 9, 10][level - 1]
	var c := Vector3(-0.015, 0, 0.05)
	var fence := WOOD_PALE.darkened(0.16)
	# Gatter: Pfosten und zwei Riegel, vorn rechts steht das Tor offen.
	for i in n:
		var a0 := TAU * (float(i) + 0.5) / n + 0.2
		var a1 := TAU * (float(i) + 1.5) / n + 0.2
		var p0 := c + Vector3(cos(a0) * rr, 0, sin(a0) * rr * 0.82)
		var p1 := c + Vector3(cos(a1) * rr, 0, sin(a1) * rr * 0.82)
		b.box(Vector3(0.017, 0.068, 0.017), fence.darkened(0.12), p0)
		if i == 0:
			var gate := p0 + (p1 - p0).rotated(Vector3.UP, 0.9) * 0.8
			for y: float in [0.022, 0.046]:
				b.beam(p0 + Vector3(0, y, 0), gate + Vector3(0, y, 0), 0.008, fence.lightened(0.1))
			b.beam(p0 + Vector3(0, 0.02, 0), gate + Vector3(0, 0.048, 0), 0.006, fence.lightened(0.1))
			continue
		for y: float in [0.022, 0.048]:
			b.beam(p0 + Vector3(0, y, 0), p1 + Vector3(0, y, 0), 0.012, fence)
	# Schafe.
	var count: int = [2, 4, 6][level - 1]
	var spots := [Vector2(-0.3, 0.35), Vector2(0.4, -0.05), Vector2(-0.45, -0.25), Vector2(0.1, 0.5), Vector2(0.55, 0.42), Vector2(0.0, -0.1)]
	for i in count:
		var p := c + Vector3(spots[i].x * rr, 0, spots[i].y * rr * 0.8)
		var yaw := 0.9 * i - 0.6
		if i < 2:
			var sb := Bau.new()
			_sheep(sb, Vector3.ZERO, 0.0)
			var sn := _part(root, sb, p)
			sn.rotation.y = yaw
			root.sway(sn, Vector3(1, 0, 0), 0.16, 1.1, i * 2.0)
		else:
			_sheep(b, p, yaw, 0.82 if i == 5 else 1.0)
	# Offener Stall mit Heu.
	var sw: float = [0.1, 0.12, 0.145][level - 1]
	var sp := Vector3(0.05, 0, -0.105)
	_shelter(b, sp, 0.0, sw, 0.075, 0.1 + 0.012 * level, color)
	b.blob(Vector3(sw * 0.3, 0.035, 0.03), THATCH, sp + Vector3(-sw * 0.12, 0, -0.005), 12, 0.15, 6, 3, true)
	if level >= 2:
		# Tränke und Heuraufe.
		var tr := c + Vector3(-rr * 0.2, 0, rr * 0.36)
		b.box(Vector3(0.06, 0.016, 0.026), WOOD, tr, Vector3(0, 0.4, 0))
		b.box(Vector3(0.05, 0.004, 0.018), WATER, tr + Vector3(0, 0.014, 0), Vector3(0, 0.4, 0))
		b.blob(Vector3(0.03, 0.03, 0.03), THATCH, Vector3(0.14, 0, -0.03), 21, 0.14, 6, 3, true)
	if level >= 3:
		# Wollballen.
		for i in 3:
			b.box(Vector3(0.04, 0.032, 0.036), WOOL, Vector3(0.16, 0.032 * (i / 2), 0.0 + 0.042 * (i % 2)))
			b.box(Vector3(0.008, 0.034, 0.038), RUST, Vector3(0.16, 0.032 * (i / 2), 0.0 + 0.042 * (i % 2)))
		b.blob(Vector3(0.035, 0.04, 0.035), THATCH, Vector3(-0.15, 0, -0.07), 33, 0.14, 6, 3, true)


## Flügelkreuz der Mühle als drehendes Teil.
static func _sails(root: Leben, hub: Vector3, r: float) -> void:
	var s := Bau.new()
	s.cyl(0.018, 0.014, 0.03, 6, WOOD_DARK, Vector3(0, 0, -0.012), Vector3(PI * 0.5, 0, 0))
	for k in 4:
		var a := PI * 0.5 * k + 0.35
		var dir := Vector3(cos(a), sin(a), 0)
		var perp := Vector3(-sin(a), cos(a), 0)
		s.push_t(Transform3D(Basis(dir, perp, Vector3(0, 0, 1)), Vector3(0, 0, 0.008)))
		s.box(Vector3(r, 0.011, 0.011), WOOD_DARK, Vector3(r * 0.5, -0.0055, 0))
		s.box(Vector3(r * 0.72, r * 0.34, 0.005), LINEN, Vector3(r * 0.64, 0.008, 0.003), Vector3(0.12, 0, 0))
		for i in 3:
			s.box(Vector3(0.007, r * 0.35, 0.008), WOOD, Vector3(r * (0.36 + 0.28 * i), 0.006, 0.004), Vector3(0.12, 0, 0))
		s.pop()
	var n := _part(root, s, hub)
	# Das Flügelkreuz ist nach hinten geneigt und gleicht die Drehung des Gebäudes aus: aus Spielhöhe sieht man es fast voll.
	n.rotation = Vector3(-SAIL_TILT, 0.25, 0)
	root.spin(n, Vector3(0, 0, 1), -0.75)


static func _muehle(root: Leben, b: Bau, level: int, color: Color) -> void:
	if level == 1:
		# Bockwindmühle: hölzerner Kasten auf einem Bock.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				b.beam(Vector3(sx * 0.075, 0, sz * 0.07), Vector3(sx * 0.012, 0.1, sz * 0.012), 0.014, WOOD_DARK)
		b.box(Vector3(0.17, 0.012, 0.016), WOOD_DARK, Vector3(0, 0, 0.07))
		b.box(Vector3(0.17, 0.012, 0.016), WOOD_DARK, Vector3(0, 0, -0.07))
		b.box(Vector3(0.022, 0.1, 0.022), WOOD_DARK)
		_house(b, Vector3(0, 0.09, 0), PI * 0.5, 0.115, 0.11, 0.115, 0.06, WOOD.lightened(0.12), color, {"base": false, "planks": true})
		b.box(Vector3(0.03, 0.035, 0.006), HOLE.lightened(0.1), Vector3(0, 0.1, 0.058))
		# Leiter hinten.
		b.beam(Vector3(0.02, 0, -0.14), Vector3(0.02, 0.1, -0.06), 0.008, WOOD_PALE.darkened(0.2))
		b.beam(Vector3(-0.02, 0, -0.14), Vector3(-0.02, 0.1, -0.06), 0.008, WOOD_PALE.darkened(0.2))
		_sack(b, Vector3(0.11, 0, 0.09), 3)
		_sails(root, Vector3(0, 0.222, 0.098), 0.15)
		return
	var h: float = 0.2 if level == 2 else 0.27
	var rb: float = 0.078 if level == 2 else 0.09
	var rt: float = 0.054 if level == 2 else 0.058
	b.cyl(rb + 0.008, rb + 0.002, 0.035, 8, STONE, Vector3.ZERO, Vector3.ZERO, null, null, 0.5)
	b.cyl(rb, rt, h, 8, PLASTER, Vector3.ZERO, Vector3.ZERO, null, null, 0.5)
	b.box(Vector3(0.036, 0.06, 0.012), HOLE.lightened(0.12), Vector3(0, 0.012, rb * 0.9))
	b.box(Vector3(0.022, 0.026, 0.012), HOLE.lightened(0.12), Vector3(0, h * 0.62, rb * 0.92 - (rb - rt) * 0.62))
	if level == 3:
		# Umlauf.
		var gy := 0.115
		b.cyl(0.125, 0.125, 0.012, 8, WOOD, Vector3(0, gy, 0), Vector3.ZERO, WOOD.lightened(0.1), null, 0.5)
		for i in 8:
			var a := TAU * (float(i) + 0.5) / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			b.box(Vector3(0.009, 0.034, 0.009), WOOD_DARK, d * 0.117 + Vector3(0, gy + 0.012, 0))
			b.beam(d * 0.075 + Vector3(0, gy - 0.07, 0), d * 0.115 + Vector3(0, gy, 0), 0.009, WOOD_DARK)
			var a2 := TAU * (float(i) + 1.5) / 8.0
			b.beam(d * 0.117 + Vector3(0, gy + 0.044, 0), Vector3(cos(a2), 0, sin(a2)) * 0.117 + Vector3(0, gy + 0.044, 0), 0.007, WOOD_DARK)
	# Haube in Volksfarbe.
	b.cyl(rt + 0.016, rt + 0.012, 0.014, 8, _trim(color, 0.12), Vector3(0, h, 0), Vector3.ZERO, null, null, 0.5)
	b.cyl(rt + 0.012, 0.012, 0.075 if level == 2 else 0.09, 8, color, Vector3(0, h + 0.014, 0), Vector3.ZERO, null, null, 0.5)
	b.box(Vector3(0.03, 0.03, 0.035), WOOD_DARK, Vector3(0, h + 0.012, rt - 0.004))
	_sack(b, Vector3(0.105, 0, 0.07), 3)
	_sack(b, Vector3(0.135, 0, 0.035), 5, 0.9)
	# Garben.
	for i in (2 if level == 2 else 4):
		var gp := Vector3(-0.12 - 0.035 * (i / 2), 0, 0.075 - 0.07 * (i % 2))
		b.cyl(0.024, 0.008, 0.05, 6, THATCH, gp)
		b.cyl(0.01, 0.02, 0.016, 6, THATCH.lightened(0.12), gp + Vector3(0, 0.048, 0))
	if level == 3:
		_sack(b, Vector3(0.1, 0, 0.115), 8, 0.95)
		# Karren mit Säcken.
		var cp := Vector3(0.15, 0, -0.06)
		b.box(Vector3(0.07, 0.02, 0.045), WOOD, cp + Vector3(0, 0.022, 0), Vector3(0, 0.3, 0))
		for sz: float in [-1.0, 1.0]:
			b.cyl(0.02, 0.02, 0.008, 7, WOOD_DARK, cp + Vector3(0, 0.02, 0).rotated(Vector3.UP, 0.0) + Vector3(sz * 0.008, 0, sz * 0.028), Vector3(PI * 0.5, 0.3, 0))
		_sack(b, cp + Vector3(0, 0.04, 0), 11, 0.8)
	b.box(Vector3(0.022, 0.022, 0.05), WOOD_DARK, Vector3(0, h + 0.022, rt + 0.01), Vector3(-SAIL_TILT, 0, 0))
	_sails(root, Vector3(0, h + 0.036, rt + 0.052), 0.175 if level == 2 else 0.205)


static func _mine(root: Leben, b: Bau, level: int, color: Color) -> void:
	var rk: Vector3 = [Vector3(0.12, 0.165, 0.1), Vector3(0.15, 0.225, 0.12), Vector3(0.172, 0.275, 0.135)][level - 1]
	b.blob(rk, STONE, Vector3(0.0, 0, -0.06), 17, 0.28, 7, 6, true)
	b.blob(rk * Vector3(0.55, 0.5, 0.6), STONE_DARK, Vector3(-0.12, 0, -0.0), 5, 0.22, 6, 4, true)
	b.blob(rk * Vector3(0.45, 0.36, 0.5), STONE.lightened(0.08), Vector3(0.125, 0, -0.03), 8, 0.22, 6, 4, true)
	# Stolleneingang: Türstock aus Balken, dahinter dunkel.
	var z0 := 0.012
	b.box(Vector3(0.1, 0.098, 0.07), WOOD_DARK, Vector3(0, 0, z0), Vector3.ZERO, Vector2.ONE, [null, null, null, null, HOLE, null])
	b.box(Vector3(0.024, 0.1, 0.03), WOOD, Vector3(-0.05, 0, z0 + 0.035))
	b.box(Vector3(0.024, 0.1, 0.03), WOOD, Vector3(0.05, 0, z0 + 0.035))
	b.box(Vector3(0.15, 0.024, 0.034), WOOD, Vector3(0, 0.098, z0 + 0.035))
	# Vordach in Volksfarbe.
	var back := Vector3(0, 0.152, z0 - 0.03)
	var front := Vector3(0, 0.124, z0 + 0.088)
	var dx := Vector3(0.078, 0, 0)
	var up := Vector3(0, 0.02, 0.005)
	b.solid([back - dx, back + dx, front + dx, front - dx, back - dx + up, back + dx + up, front + dx + up, front - dx + up], HEXA, color)
	for t: float in [0.03, 0.5, 0.985]:
		var lp := back.lerp(front, t) + up * 0.9
		b.beam(lp - dx, lp + dx, 0.009, _trim(color))
	b.box(Vector3(0.012, 0.04, 0.012), WOOD_DARK, Vector3(-0.07, 0.11, z0 + 0.075))
	b.box(Vector3(0.012, 0.04, 0.012), WOOD_DARK, Vector3(0.07, 0.11, z0 + 0.075))
	# Gleis und Lore.
	for sx: float in [-0.02, 0.02]:
		b.box(Vector3(0.006, 0.006, 0.17 + 0.06 * level), IRON, Vector3(sx, 0.004, 0.105 + 0.03 * level))
	for i in 4 + 2 * level:
		b.box(Vector3(0.062, 0.005, 0.012), WOOD_DARK, Vector3(0, 0, 0.04 + 0.04 * i))
	var lore := Bau.new()
	for i in level:
		lore.push(Vector3(0, 0, 0.074 * i))
		lore.box(Vector3(0.05, 0.034, 0.058), WOOD, Vector3(0, 0.014, 0), Vector3.ZERO, Vector2(1.3, 1.15))
		lore.box(Vector3(0.056, 0.006, 0.064), IRON, Vector3(0, 0.024, 0))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				lore.cyl(0.011, 0.011, 0.007, 6, IRON, Vector3(sx * 0.024, 0.011, sz * 0.02), Vector3(0, 0, PI * 0.5))
		lore.blob(Vector3(0.028, 0.02, 0.03), ORE.lightened(0.18), Vector3(0, 0.05, 0), 2 + i, 0.3, 5, 3)
		lore.pop()
	var ln := _part(root, lore, Vector3(0, 0.006, 0.13))
	root.bob(ln, Vector3(0, 0, 0.03), 0.8)
	if level >= 2:
		# Erzhalde, Stützbalken und Laterne.
		b.blob(Vector3(0.05, 0.045, 0.045), ORE.lightened(0.15), Vector3(0.14, 0, 0.09), 31, 0.3, 6, 3, true)
		b.blob(Vector3(0.03, 0.026, 0.03), ORE.lightened(0.26), Vector3(0.105, 0, 0.14), 37, 0.3, 5, 3, true)
		b.beam(Vector3(-0.13, 0, 0.07), Vector3(-0.075, 0.11, 0.03), 0.014, WOOD)
		var lamp := Bau.new()
		lamp.box(Vector3(0.016, 0.02, 0.016), FIRE, Vector3(0.078, 0.075, z0 + 0.07))
		_glow(root, lamp, 1.6, 0.5)
		b.box(Vector3(0.02, 0.006, 0.02), IRON, Vector3(0.078, 0.095, z0 + 0.07))
	if level >= 3:
		# Förderturm mit Seilscheibe.
		var base := Vector3(-0.085, 0, -0.085)
		var th := 0.4
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				b.beam(base + Vector3(sx * 0.065, 0, sz * 0.06), base + Vector3(sx * 0.03, th, sz * 0.028), 0.015, WOOD)
		for k in 2:
			var y0 := 0.2 + 0.085 * k
			var y1 := y0 + 0.085
			var w0 := lerpf(0.065, 0.03, y0 / th)
			var w1 := lerpf(0.065, 0.03, y1 / th)
			var d0 := lerpf(0.06, 0.028, y0 / th)
			var d1 := lerpf(0.06, 0.028, y1 / th)
			b.beam(base + Vector3(-w0, y0, d0), base + Vector3(w1, y1, d1), 0.009, WOOD_DARK)
			b.beam(base + Vector3(w0, y0, d0), base + Vector3(-w1, y1, d1), 0.009, WOOD_DARK)
			b.beam(base + Vector3(-w0, y0, d0), base + Vector3(w0, y0, d0), 0.01, WOOD_DARK)
		b.box(Vector3(0.085, 0.014, 0.08), WOOD_DARK, base + Vector3(0, th - 0.004, 0))
		var wh := Bau.new()
		_wheel(wh, 0.05, 0.014, 3, 0, WOOD_DARK)
		var wn := _part(root, wh, base + Vector3(0, th + 0.058, 0.0))
		root.spin(wn, Vector3(0, 0, 1), 1.6)
		for sx: float in [-1.0, 1.0]:
			b.beam(base + Vector3(sx * 0.02, th, -0.016), base + Vector3(0, th + 0.058, -0.016), 0.01, WOOD)
		b.beam(base + Vector3(0.048, th + 0.058, 0.0), Vector3(0.02, 0.12, -0.02), 0.004, HOLE)


# ---------------------------------------------------------------- Werkstätten

## Werkstatt je Ware (0 Sägewerk, 1 Ziegelei, 2 Weberei, 3 Backhaus, 4 Steinmetz), Stufe 1–3.
## Jede Stufe ist größer und bringt ein deutliches Extra (zweiter Ofen, dritte Leine, Obelisk …).
static func werkstatt(raw: int, level: int, color: Color) -> Node3D:
	color = _folk(color)
	var root := Leben.new()
	var b := Bau.new()
	match raw:
		0:
			_saegewerk(root, b, level, color)
		1:
			_ziegelei(root, b, level, color)
		2:
			_weberei(root, b, level, color)
		3:
			_backhaus(root, b, level, color)
		_:
			_steinmetz(root, b, level, color)
	_finish(root, b)
	_measure(root, LEVEL_SIZE[level - 1])
	return root


static func _saegewerk(root: Leben, b: Bau, level: int, color: Color) -> void:
	_house(b, Vector3(-0.08, 0, -0.045), 0.0, 0.16, 0.13, 0.105, 0.075, WOOD.lightened(0.06), color, {"planks": true, "door": -0.03})
	# Radkasten und Gerinne.
	var wc := Vector3(0.125, 0.13, 0.04)
	b.box(Vector3(0.07, 0.125, 0.06), WOOD, Vector3(0.055, 0, -0.03))
	b.box(Vector3(0.29, 0.022, 0.08), STONE, Vector3(0.13, 0, 0.04))
	b.box(Vector3(0.27, 0.006, 0.058), WATER, Vector3(0.13, 0.02, 0.04))
	if level >= 2:
		# Gerinne von hinten rechts: endet neben dem Rad und verdeckt es von oben nicht.
		var ga := Vector3(0.27, 0.262, -0.15)
		var gb := Vector3(0.262, 0.236, 0.02)
		b.beam(ga, gb, 0.04, WOOD, 0.012)
		b.beam(ga + Vector3(0, 0.008, 0), gb + Vector3(0, 0.008, -0.004), 0.026, WATER, 0.006)
		b.beam(gb + Vector3(-0.004, 0.004, 0), gb + Vector3(-0.03, -0.1, 0.01), 0.018, WATER, 0.006)
		for z: float in [-0.15, -0.07]:
			b.beam(Vector3(0.27 - 0.022, 0, z), Vector3(0.27 - 0.012, 0.25, z), 0.011, WOOD_DARK)
			b.beam(Vector3(0.27 + 0.022, 0, z), Vector3(0.27 + 0.012, 0.25, z), 0.011, WOOD_DARK)
	var wh := Bau.new()
	_wheel(wh, 0.125, 0.022, 4, 10, WOOD)  # schmal: aus Spielhöhe sieht man die Radscheibe, nicht die Schaufeln von oben
	var wn := _part(root, wh, wc)
	root.spin(wn, Vector3(0, 0, 1), -1.0)
	# Sägetisch: Stamm, großes Sägeblatt, Bretter.
	var tp := Vector3(-0.075, 0, 0.11)
	b.box(Vector3(0.22, 0.012, 0.055), WOOD, tp + Vector3(0, 0.03, 0))
	for sx: float in [-0.095, 0.095]:
		b.box(Vector3(0.014, 0.03, 0.05), WOOD_DARK, tp + Vector3(sx, 0, 0))
	# Helle Bretter auf dem Tisch, davor das Kennteil: großes, helles, gezacktes Sägeblatt, zur Kamera geneigt.
	_stack(b, tp + Vector3(-0.055, 0.042, 0), 0.0, Vector3(0.1, 0.008, 0.022), 1, 2, 2, WOOD_PALE.lightened(0.12), 0.003)
	_stack(b, tp + Vector3(0.075, 0.042, 0), 0.0, Vector3(0.075, 0.008, 0.022), 1, 3, 2, WOOD_PALE.lightened(0.12), 0.003)
	var bc := tp + Vector3(0.0, 0.118, 0.05)
	for sx: float in [-1.0, 1.0]:
		b.beam(tp + Vector3(sx * 0.03, 0.04, 0.02), bc + Vector3(sx * 0.012, 0, -0.012), 0.012, WOOD_DARK)
	var blade := Bau.new()
	blade.star(0.098, 0.078, 14, 0.007, Color("#e6ebee"))
	blade.cyl(0.03, 0.03, 0.01, 8, STEEL.darkened(0.25), Vector3(0, 0, -0.001), Vector3(PI * 0.5, 0, 0))
	blade.cyl(0.012, 0.012, 0.016, 6, IRON, Vector3(0, 0, -0.004), Vector3(PI * 0.5, 0, 0))
	var bn := _part(root, blade, bc)
	bn.rotation = Vector3(-SAIL_TILT, 0.25, 0)
	root.spin(bn, Vector3(0, 0, 1), -2.6)
	if level >= 2:
		_stack(b, Vector3(0.13, 0, 0.14), 0.2, Vector3(0.09, 0.008, 0.022), 1, 4, 2, WOOD_PALE.lightened(0.12), 0.003)
	if level >= 3:
		# Bretterturm zum Trocknen und Stammlager.
		for i in 7:
			b.push(Vector3(-0.2, 0.017 * i, 0.0), PI * 0.5 * (i % 2))
			for sx: float in [-0.026, 0.026]:
				b.box(Vector3(0.016, 0.014, 0.085), WOOD_PALE.darkened(0.04 * (i % 3)), Vector3(sx, 0, 0))
			b.pop()
		_stack(b, Vector3(0.14, 0, 0.2), -0.1, Vector3(0.11, 0.008, 0.022), 1, 5, 3, WOOD_PALE.lightened(0.12), 0.003)


## Flaschenofen: bauchiger Brennofen aus Ziegellagen mit Glut und Rauch; s = Größe.
static func _kiln(root: Leben, b: Bau, k: Vector3, s: float, mouths: Array) -> void:
	var kc := Color("#c8754f")
	var dark := BRICK.darkened(0.22)
	b.push_t(Transform3D(Basis().scaled(Vector3.ONE * s), k))
	var prof := [[0.0, 0.114], [0.1, 0.106], [0.235, 0.05], [0.29, 0.044]]
	var courses := 12
	for i in courses:
		var y0 := 0.29 * float(i) / courses
		var y1 := 0.29 * float(i + 1) / courses
		var r0 := 0.0
		var r1 := 0.0
		for j in 3:
			if y0 >= prof[j][0] - 0.0001 and y0 <= prof[j + 1][0]:
				r0 = lerpf(prof[j][1], prof[j + 1][1], (y0 - prof[j][0]) / (prof[j + 1][0] - prof[j][0]))
			if y1 >= prof[j][0] and y1 <= prof[j + 1][0] + 0.0001:
				r1 = lerpf(prof[j][1], prof[j + 1][1], (y1 - prof[j][0]) / (prof[j + 1][0] - prof[j][0]))
		var cc := kc.lightened(0.14) if i % 2 == 0 else kc.darkened(0.04)
		b.cyl(r0, r1, y1 - y0, 10, cc, Vector3(0, y0, 0), Vector3.ZERO, null, cc.darkened(0.08), 0.5)
	b.cyl(0.054, 0.054, 0.014, 10, dark, Vector3(0, 0.285, 0), Vector3.ZERO, HOLE, null, 0.5)
	b.cyl(0.118, 0.118, 0.014, 10, STONE_DARK, Vector3.ZERO, Vector3.ZERO, null, null, 0.5)
	for a: float in mouths:
		var d := Vector3(cos(a), 0, sin(a))
		var yaw := atan2(d.x, d.z)
		b.push(d * 0.094, yaw)
		b.box(Vector3(0.058, 0.062, 0.03), STONE_PALE, Vector3.ZERO, Vector3.ZERO, Vector2(0.7, 1.0))
		b.box(Vector3(0.04, 0.046, 0.034), HOLE, Vector3.ZERO, Vector3.ZERO, Vector2(0.7, 1.0))
		b.pop()
		var g := Bau.new()
		g.push_t(Transform3D(Basis().scaled(Vector3.ONE * s), k))
		g.push(d * 0.1, yaw)
		g.box(Vector3(0.032, 0.03, 0.03), FIRE, Vector3.ZERO, Vector3.ZERO, Vector2(0.6, 1.0))
		_glow(root, g)
	b.pop()
	_smoke(root, k + Vector3(0, 0.3 * s, 0), 0.22 * s, 1.25 * s)


static func _ziegelei(root: Leben, b: Bau, level: int, color: Color) -> void:
	_kiln(root, b, Vector3(-0.065, 0, -0.03), 0.84 if level == 1 else 1.0, [PI * 0.5, PI * 0.5 - 1.15])
	_house(b, Vector3(0.105, 0, -0.075), 0.0, 0.11, 0.1, 0.085, 0.06, BRICK.lightened(0.22), color, {"door": 0.0})
	# Formtisch mit nassen Rohlingen.
	b.box(Vector3(0.09, 0.008, 0.04), WOOD, Vector3(-0.1, 0.03, 0.125))
	for sx: float in [-0.036, 0.036]:
		b.box(Vector3(0.01, 0.03, 0.034), WOOD_DARK, Vector3(-0.1 + sx, 0, 0.125))
	_stack(b, Vector3(-0.1, 0.038, 0.125), 0.0, Vector3(0.022, 0.012, 0.016), 3, 1, 2, CLAY.darkened(0.18))
	if level < 3:
		_stack(b, Vector3(0.12, 0, 0.065), 0.15, Vector3(0.03, 0.016, 0.02), 3 if level == 2 else 2, 4 if level == 2 else 3, 2, BRICK)
	if level == 2:
		_stack(b, Vector3(0.065, 0, 0.125), -0.2, Vector3(0.03, 0.016, 0.02), 2, 2, 2, BRICK.lightened(0.08))
	if level >= 3:
		# Zweiter, kleinerer Ofen und ein hoher Ziegelstapel.
		_kiln(root, b, Vector3(0.1, 0, 0.085), 0.62, [PI * 0.5])
		_stack(b, Vector3(-0.005, 0, 0.15), 0.1, Vector3(0.03, 0.016, 0.02), 3, 5, 2, BRICK)
		_stack(b, Vector3(0.19, 0, 0.0), 0.3, Vector3(0.03, 0.016, 0.02), 1, 4, 2, BRICK.lightened(0.08))


## Stoffbahn an der Leine als schwingendes Teil; hängt an pos, Breite entlang dir.
static func _cloth(root: Leben, pos: Vector3, dir: Vector3, w: float, h: float, col: Color, phase: float, stripe = null) -> void:
	var c := Bau.new()
	var x := dir.normalized()
	c.push_t(Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3.ZERO))
	var hw := w * 0.5
	# Die Bahnen hängen schräg nach vorn gespannt (wie auf einem Trockengestell): von oben sieht man ihre Fläche.
	var mid := Vector3(0, -h * 0.5, h * 0.3)
	var low := Vector3(0, -h * 0.92, h * 0.62)
	var dz := Vector3(0, 0, 0.005)
	var dx := Vector3(hw, 0, 0)
	c.solid([-dx - dz, dx - dz, dx + dz, -dx + dz, mid - dx - dz, mid + dx - dz, mid + dx + dz, mid - dx + dz], HEXA, col)
	c.solid([mid - dx - dz, mid + dx - dz, mid + dx + dz, mid - dx + dz, low - dx - dz, low + dx - dz, low + dx + dz, low - dx + dz], HEXA, col.darkened(0.06) if stripe == null else stripe)
	c.pop()
	var n := _part(root, c, pos)
	root.sway(n, x, 0.1, 1.7, phase)


static func _weberei(root: Leben, b: Bau, level: int, color: Color) -> void:
	_house(b, Vector3(-0.055, 0, -0.07), 0.0, 0.18, 0.115, 0.1, 0.07, PLASTER, color, {"timber": true, "door": -0.045, "windows": [0.04]})
	# Wäschepfähle mit Leinen voller Stoffbahnen: je Stufe eine Leine mehr.
	var poles := [Vector3(-0.175, 0, 0.085), Vector3(-0.03, 0, 0.15), Vector3(0.16, 0, 0.11), Vector3(0.2, 0, -0.085)].slice(0, level + 1)
	var ph := 0.21
	for p: Vector3 in poles:
		b.box(Vector3(0.014, ph, 0.014), WOOD_DARK, p)
		b.box(Vector3(0.05, 0.01, 0.01), WOOD_DARK, p + Vector3(0, ph - 0.012, 0), Vector3(0, 0.6, 0))
		b.cyl(0.02, 0.014, 0.012, 6, STONE, p)
	var cols := [SAFFRON, LINEN, SAGE, RUST, LINEN, SAFFRON, SAGE, RUST, SAFFRON]
	var stripes = [null, SAGE, null, null, RUST, null, null, LINEN, null]
	var idx := 0
	for i in poles.size() - 1:
		var a: Vector3 = poles[i] + Vector3(0, ph - 0.012, 0)
		var c: Vector3 = poles[i + 1] + Vector3(0, ph - 0.012, 0)
		b.beam(a, c, 0.005, WOOD_DARK)
		var cnt := 3
		for j in cnt:
			var t := (float(j) + 0.5) / cnt
			var hh := 0.135 + 0.03 * ((idx * 7) % 3) * 0.5
			_cloth(root, a.lerp(c, t) - Vector3(0, 0.003, 0), c - a, (c - a).length() / cnt * 0.82, hh, cols[idx], idx * 1.3, stripes[idx])
			idx += 1
	b.cyl(0.03, 0.034, 0.036, 8, WOOD, Vector3(-0.12, 0, 0.005), Vector3.ZERO, SAGE.darkened(0.1))
	if level >= 2:
		# Webstuhl: hoher Rahmen mit Kettfäden und halb gewebtem Tuch.
		var lp := Vector3(0.105, 0, -0.01)
		var lw := 0.1
		var lh := 0.135
		for sx: float in [-1.0, 1.0]:
			b.box(Vector3(0.014, lh, 0.014), WOOD, lp + Vector3(sx * lw * 0.5, 0, 0))
			b.box(Vector3(0.014, 0.012, 0.07), WOOD_DARK, lp + Vector3(sx * lw * 0.5, 0, 0))
		b.box(Vector3(lw + 0.03, 0.014, 0.016), WOOD, lp + Vector3(0, lh, 0))
		b.box(Vector3(lw, 0.012, 0.014), WOOD_DARK, lp + Vector3(0, 0.03, 0))
		for i in 6:
			b.box(Vector3(0.004, lh - 0.03, 0.004), WOOL, lp + Vector3(-lw * 0.5 + 0.014 + i * (lw - 0.028) / 5.0, 0.036, 0))
		b.box(Vector3(lw - 0.02, 0.05, 0.007), SAGE, lp + Vector3(0, 0.04, 0.001))
		b.box(Vector3(lw - 0.02, 0.012, 0.008), SAFFRON, lp + Vector3(0, 0.062, 0.001))
		for i in 3:
			var rp := Vector3(0.06, 0.016 + 0.026 * (i / 2), 0.045 + 0.03 * (i % 2) + 0.015 * (i / 2))
			b.rod(rp, rp + Vector3(0.075, 0, 0), 0.015, 0.015, 6, [SAFFRON, SAGE, RUST][i], LINEN)
	if level >= 3:
		# Zweiter Färbebottich und Tuchballen.
		b.cyl(0.03, 0.034, 0.036, 8, WOOD, Vector3(-0.185, 0, -0.03), Vector3.ZERO, RUST)
		for i in 3:
			b.box(Vector3(0.05, 0.022, 0.04), [LINEN, SAFFRON, SAGE][i], Vector3(-0.1, 0.022 * i, 0.07), Vector3(0, 0.2 * i, 0))


## Runder Steinofen mit Glut, Schornstein und Rauch; s = Größe.
static func _oven(root: Leben, b: Bau, o: Vector3, s: float) -> void:
	var oven := Color("#efe6d2")
	var t := Transform3D(Basis().scaled(Vector3.ONE * s), o)
	b.push_t(t)
	b.cyl(0.118, 0.112, 0.04, 9, STONE, Vector3.ZERO, Vector3.ZERO, null, null, 0.25)
	b.dome(Vector3(0.105, 0.105, 0.105), 9, 3, oven, Vector3(0, 0.04, 0), 0.25)
	# Große Öffnung, nach oben geneigt: die Glut sieht man auch aus Spielhöhe.
	b.push(Vector3(0, 0.04, 0.08))
	b.box(Vector3(0.1, 0.078, 0.05), STONE_PALE, Vector3.ZERO, Vector3(-0.45, 0, 0), Vector2(0.62, 1.0))
	b.box(Vector3(0.074, 0.06, 0.054), HOLE, Vector3.ZERO, Vector3(-0.45, 0, 0), Vector2(0.62, 1.0))
	b.pop()
	# Kein hoher Schornstein (das ist die Ziegelei): nur ein niedriger Abzug.
	var ch := Vector3(0.0, 0.125, -0.05)
	b.box(Vector3(0.04, 0.03, 0.04), STONE, ch, Vector3.ZERO, Vector2(0.85, 0.85))
	b.pop()
	var g := Bau.new()
	g.push_t(t)
	g.box(Vector3(0.064, 0.046, 0.03), FIRE, Vector3(0, 0.046, 0.095), Vector3(-0.45, 0, 0), Vector2(0.6, 1.0))
	_glow(root, g, 2.6)
	_smoke(root, o + (ch + Vector3(0, 0.04, 0)) * s, 0.14 * s, s * 0.7, 3)


static func _backhaus(root: Leben, b: Bau, level: int, color: Color) -> void:
	_house(b, Vector3(-0.07, 0, -0.075), 0.0, 0.15, 0.105, 0.095, 0.065, PLASTER.darkened(0.03), color, {"timber": true, "door": 0.02})
	_oven(root, b, Vector3(0.075, 0, 0.02), 0.86 if level == 1 else 1.0)
	# Tisch mit Broten, Brotschieber, Mehlsäcke, Brennholz.
	var tp := Vector3(-0.1, 0, 0.1) if level < 3 else Vector3(-0.005, 0, 0.175)
	b.box(Vector3(0.12, 0.01, 0.055), WOOD_PALE.darkened(0.08), tp + Vector3(0, 0.036, 0))
	for sx: float in [-0.05, 0.05]:
		b.box(Vector3(0.012, 0.036, 0.045), WOOD_DARK, tp + Vector3(sx, 0, 0))
	for i in (2 if level == 1 else 4):
		b.blob(Vector3(0.022, 0.014, 0.014), BREAD if i % 2 == 0 else BREAD.lightened(0.12), tp + Vector3(-0.036 + 0.036 * (i % 3), 0.058 + 0.02 * (i / 3), 0.004 * (i % 2)), 40 + i, 0.08, 6, 3)
	_sack(b, Vector3(-0.165, 0, -0.01), 3, 1.0, WOOL)
	# Ladenschild: ein großes Brot auf einem Pfahl, zur Kamera geneigt.
	var sp := Vector3(-0.012, 0, 0.125) if level < 3 else Vector3(0.19, 0, 0.13)
	var sh: float = 0.15 + 0.02 * level
	b.box(Vector3(0.016, sh, 0.016), WOOD_DARK, sp)
	b.push_t(Transform3D(Basis.from_euler(Vector3(-0.6, 0.25, 0)), sp + Vector3(0, sh + 0.03, 0.01)))
	b.blob(Vector3(0.075, 0.03, 0.045), BREAD, Vector3.ZERO, 77, 0.05, 8, 3)
	for i in 3:
		b.box(Vector3(0.012, 0.008, 0.05), BREAD.lightened(0.35), Vector3(-0.036 + 0.036 * i, 0.024, 0), Vector3(0, 0.5, 0))
	b.pop()
	if level >= 2:
		b.beam(Vector3(0.18, 0, 0.11), Vector3(0.16, 0.15, 0.06), 0.008, WOOD_PALE.darkened(0.15))
		b.box(Vector3(0.036, 0.006, 0.046), WOOD_PALE.darkened(0.1), Vector3(0.18, 0.002, 0.115), Vector3(0.3, 0, 0))
		_sack(b, Vector3(-0.15, 0, 0.03), 6, 0.9, WOOL)
		_stack(b, Vector3(0.17, 0, -0.08), 0.0, Vector3(0.02, 0.016, 0.05), 2, 2, 1, BARK.lightened(0.15), 0.003)
	if level >= 3:
		# Zweiter, kleinerer Ofen.
		_oven(root, b, Vector3(-0.105, 0, 0.095), 0.62)


static func _steinmetz(root: Leben, b: Bau, level: int, color: Color) -> void:
	_house(b, Vector3(-0.085, 0, -0.075), 0.0, 0.135, 0.105, 0.1, 0.06, STONE, color, {"door": 0.0, "base_col": STONE_DARK})
	for sx: float in [-1.0, 1.0]:
		for i in 3:
			b.box(Vector3(0.024, 0.024, 0.024), STONE_PALE, Vector3(-0.085 + sx * 0.062, 0.018 + 0.033 * i, -0.075 + 0.047))
	# Kranbock: zwei Böcke, Querbalken, Quader am Seil.
	var gz := 0.04
	var x0 := -0.02
	var x1 := 0.13 if level == 1 else 0.17
	var gh := 0.25 if level == 1 else 0.29
	for x: float in [x0, x1]:
		b.beam(Vector3(x, 0, gz - 0.075), Vector3(x, gh, gz - 0.006), 0.018, WOOD)
		b.beam(Vector3(x, 0, gz + 0.075), Vector3(x, gh, gz + 0.006), 0.018, WOOD)
		b.beam(Vector3(x, gh * 0.42, gz - 0.045), Vector3(x, gh * 0.42, gz + 0.045), 0.012, WOOD_DARK)
		var inner := 0.055 if x == x0 else -0.055
		b.beam(Vector3(x, gh * 0.72, gz), Vector3(x + inner, gh, gz), 0.012, WOOD_DARK)
	b.box(Vector3(x1 - x0 + 0.06, 0.024, 0.026), WOOD_DARK, Vector3((x0 + x1) * 0.5, gh - 0.004, gz))
	b.cyl(0.018, 0.018, 0.016, 6, IRON, Vector3((x0 + x1) * 0.5, gh - 0.03, gz - 0.008), Vector3(PI * 0.5, 0, 0))
	var load := Bau.new()
	load.beam(Vector3.ZERO, Vector3(0, -0.1, 0), 0.006, HOLE)
	load.box(Vector3(0.078, 0.06, 0.06), STONE_PALE, Vector3(0, -0.16, 0))
	load.box(Vector3(0.082, 0.008, 0.012), WOOD_DARK, Vector3(0, -0.1, 0))
	load.box(Vector3(0.01, 0.064, 0.064), WOOD_DARK, Vector3(-0.026, -0.162, 0))
	load.box(Vector3(0.01, 0.064, 0.064), WOOD_DARK, Vector3(0.026, -0.162, 0))
	var ln := _part(root, load, Vector3((x0 + x1) * 0.5, gh - 0.03, gz))
	root.sway(ln, Vector3(0, 0, 1), 0.09, 1.2)
	# Quader in Stufen: je Stufe eine Lage mehr.
	var qp := Vector3(0.095, 0, 0.135)
	var bottom := 2 if level == 1 else 3
	for i in bottom:
		b.box(Vector3(0.056, 0.036, 0.042), STONE_PALE if i != 1 else STONE_PALE.darkened(0.07), qp + Vector3(-0.058 + 0.058 * i, 0, 0))
	if level >= 2:
		for i in 2:
			b.box(Vector3(0.056, 0.036, 0.042), STONE_PALE.lightened(0.05), qp + Vector3(-0.03 + 0.058 * i, 0.037, 0.002))
	for i in level:
		b.cyl(0.024, 0.024, 0.026, 8, STONE_PALE, Vector3(-0.06, 0.027 * i, 0.135), Vector3.ZERO, STONE_PALE.lightened(0.08))
	if level < 3:
		b.blob(Vector3(0.045, 0.05, 0.04), STONE, Vector3(-0.13, 0, 0.09), 14, 0.2, 5, 3, true)
	else:
		# Fertiger Obelisk auf einem Sockel.
		var op := Vector3(-0.145, 0, 0.085)
		b.box(Vector3(0.07, 0.022, 0.07), STONE, op)
		b.box(Vector3(0.046, 0.2, 0.046), STONE_PALE, op + Vector3(0, 0.022, 0), Vector3(0, 0.3, 0), Vector2(0.6, 0.6))
		b.cyl(0.02, 0.001, 0.03, 4, STONE_PALE.lightened(0.08), op + Vector3(0, 0.222, 0), Vector3(0, 0.3 + PI * 0.25, 0))
		b.box(Vector3(0.056, 0.036, 0.042), STONE_PALE.lightened(0.08), qp + Vector3(0.0, 0.074, 0.003))


# ---------------------------------------------------------------- Hafen, Handelsposten


## Hafen: Steg ins Meer (nach +z) mit Lagerschuppen, Ladekran, Boot und Fässern.
static func hafen(color: Color) -> Node3D:
	color = _folk(color)
	var root := Leben.new()
	var b := Bau.new()
	var deck := 0.05
	for i in 9:
		b.box(Vector3(0.14, 0.016, 0.052), WOOD.lightened(0.04 * (i % 3)), Vector3(0.004 * sin(i * 2.0), deck - 0.016, 0.03 + 0.056 * i), Vector3(0, 0.03 * sin(i * 3.1), 0))
	for i in 3:
		b.box(Vector3(0.4, 0.016, 0.056), WOOD.lightened(0.04 * (i % 2)), Vector3(0, deck - 0.016, 0.47 + 0.058 * i))
	for z: float in [0.06, 0.24, 0.4]:
		for sx: float in [-1.0, 1.0]:
			b.cyl(0.016, 0.014, 0.16, 6, WOOD_DARK, Vector3(sx * 0.07, -0.08, z), Vector3.ZERO, WOOD)
	for sx: float in [-1.0, 1.0]:
		for z: float in [0.46, 0.6]:
			b.cyl(0.02, 0.017, 0.2, 6, WOOD_DARK, Vector3(sx * 0.195, -0.08, z), Vector3.ZERO, WOOD_PALE.darkened(0.2))
	# Lagerschuppen mit Dach in Volksfarbe.
	_house(b, Vector3(-0.1, deck, 0.525), 0.0, 0.15, 0.11, 0.085, 0.065, WOOD.lightened(0.1), color, {"planks": true, "door": 0.02, "base": false})
	# Ladekran mit Kiste.
	var base := Vector3(0.13, deck, 0.5)
	var tip := Vector3(0.27, deck + 0.27, 0.61)
	_crane(b, base, 0.23, tip, true)
	var crate := Bau.new()
	crate.beam(Vector3.ZERO, Vector3(0, -0.12, 0), 0.006, HOLE)
	crate.box(Vector3(0.056, 0.046, 0.05), WOOD_PALE.darkened(0.1), Vector3(0, -0.166, 0))
	crate.box(Vector3(0.06, 0.008, 0.054), WOOD_DARK, Vector3(0, -0.15, 0))
	var cn := _part(root, crate, tip)
	root.sway(cn, Vector3(1, 0, -1), 0.08, 1.1)
	# Fässer, Kisten, Laterne.
	_barrel(b, Vector3(0.04, deck, 0.57))
	_barrel(b, Vector3(0.035, deck, 0.2), 0.9)
	b.box(Vector3(0.045, 0.04, 0.045), WOOD_PALE.darkened(0.12), Vector3(-0.03, deck, 0.33), Vector3(0, 0.3, 0))
	b.box(Vector3(0.012, 0.15, 0.012), WOOD_DARK, Vector3(-0.058, deck, 0.03))
	b.box(Vector3(0.03, 0.006, 0.03), IRON, Vector3(-0.058, deck + 0.172, 0.03))
	var lamp := Bau.new()
	lamp.box(Vector3(0.022, 0.024, 0.022), FIRE, Vector3(-0.058, deck + 0.148, 0.03))
	_glow(root, lamp, 1.6, 0.5)
	# Ruderboot am Steg.
	var boat := Bau.new()
	boat.box(Vector3(0.062, 0.03, 0.15), WOOD, Vector3.ZERO, Vector3.ZERO, Vector2(1.35, 1.12))
	boat.box(Vector3(0.062, 0.006, 0.13), WOOD_DARK, Vector3(0, 0.022, 0))
	boat.box(Vector3(0.07, 0.008, 0.02), WOOD_PALE.darkened(0.15), Vector3(0, 0.026, 0.01))
	boat.beam(Vector3(-0.05, 0.03, -0.04), Vector3(0.06, 0.036, 0.05), 0.006, WOOD_PALE.darkened(0.2))
	var bn := _part(root, boat, Vector3(-0.135, -0.02, 0.25))
	root.bob(bn, Vector3(0, 0.007, 0), 1.4)
	_finish(root, b)
	return root


## Handelsposten: rundes Marktzelt mit gestreiftem Dach in Volksfarbe, Waage und Waren.
static func posten(color: Color) -> Node3D:
	color = _folk(color)
	var root := Leben.new()
	var b := Bau.new()
	b.cyl(0.13, 0.135, 0.014, 8, WOOD, Vector3.ZERO, Vector3.ZERO, WOOD.lightened(0.1), null, 0.5)
	var cream := Color("#efe2c0")
	# Helle Volksfarbe (Elfenbein): kräftiger brauner Gegenstreifen statt Creme.
	if color.get_luminance() > 0.55:
		cream = Color("#8a5e3c")
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		b.box(Vector3(0.012, 0.15, 0.012), WOOD_DARK, Vector3(cos(a) * 0.105, 0.014, sin(a) * 0.105))
	# Zeltdach: Kegel mit acht Streifen, darunter ein Saum.
	b.cyl(0.16, 0.022, 0.105, 8, color, Vector3(0, 0.158, 0), Vector3.ZERO, null, cream, 0.5)
	b.cyl(0.16, 0.16, 0.024, 8, cream, Vector3(0, 0.134, 0), Vector3.ZERO, null, color, 0.5)
	b.cyl(0.022, 0.012, 0.03, 6, WOOD_DARK, Vector3(0, 0.26, 0))
	b.cyl(0.014, 0.014, 0.014, 6, Color("#cfae62"), Vector3(0, 0.29, 0))
	# Theke mit Waren und Waage.
	b.box(Vector3(0.15, 0.05, 0.045), WOOD, Vector3(0, 0.014, 0.075))
	b.box(Vector3(0.165, 0.008, 0.055), WOOD_PALE.darkened(0.1), Vector3(0, 0.064, 0.075))
	b.box(Vector3(0.008, 0.045, 0.008), IRON, Vector3(0.0, 0.072, 0.075))
	b.box(Vector3(0.07, 0.006, 0.006), IRON, Vector3(0.0, 0.114, 0.075))
	for sx: float in [-1.0, 1.0]:
		b.cyl(0.014, 0.01, 0.006, 6, Color("#cfae62"), Vector3(sx * 0.032, 0.09, 0.075))
	b.box(Vector3(0.03, 0.022, 0.03), SAFFRON, Vector3(-0.055, 0.072, 0.075))
	b.box(Vector3(0.03, 0.022, 0.03), RUST, Vector3(0.055, 0.072, 0.075))
	# Kisten, Fass, Amphore vor dem Zelt.
	b.box(Vector3(0.05, 0.042, 0.045), WOOD_PALE.darkened(0.12), Vector3(-0.14, 0, 0.09), Vector3(0, 0.4, 0))
	b.box(Vector3(0.04, 0.034, 0.038), WOOD_PALE.darkened(0.2), Vector3(-0.135, 0.042, 0.088), Vector3(0, 0.1, 0))
	_barrel(b, Vector3(0.145, 0, 0.085), 1.05)
	_sack(b, Vector3(0.12, 0, 0.135), 4)
	_finish(root, b)
	return root
