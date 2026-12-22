class_name BauwagenMesh
extends RefCounted
## Osterei-Bauwagen (designkonzept.md, Abschnitt 8) als Low-Poly-Mesh aus dem Code, nach Mattis' Foto (22.12.):
## Kasten aus senkrechten, leicht verwitterten weißen Brettern, flach gewölbtes blaugraues Dach mit abblätternder
## Farbe (helle und rostbraune Flecken), rot-weiße Warnstreifen an beiden Kanten der Fotoseite, links ein waagerechtes
## Fenster, in der Mitte ein großes Wandfeld (Doppeltür), rechts eine schmale Brettertür unter einem Fenster,
## Ofenrohr an der Stirnseite rechts mit Kappe, flaches Fahrgestell mit kleinen Rädern (graue Felge), Deichsel vorn.
## Eine Fläche mit Vertexfarben (Material wie die Felsen, _code_prop). Fotoseite zeigt nach +z, Deichsel nach +x,
## Boden bei y = 0. Maße unten in Wagenlängen (L = 1), das Mesh ist auf LEN Modelleinheiten skaliert.

const LEN := 0.26  # Kastenlänge in Modelleinheiten
const D := 0.56  # Tiefe
const H := 0.78  # Wandhöhe
const Y0 := 0.21  # Unterkante der Wand
const T := Y0 + H  # Oberkante der Wand
const RISE := 0.13  # Wölbung des Dachs
const OVER := 0.03  # Dachüberstand
const PIPE := Vector3(0.565, 0.0, -0.13)  # Ofenrohr (x, -, z)
const PIPE_TOP := T + RISE + 0.3
const E := 0.004  # Abstand aufgesetzter Teile von der Wand

const WHITE_A := Color("#ece7da")
const WHITE_B := Color("#e2dccd")
const GRIME := Color("#cfc7b3")
const FRAME := Color("#cbc3b0")
const STREAK := Color("#a39a89")  # dunkle Verwitterungsstreifen unten
const TRIM := Color("#f1ede3")
const GLASS := Color("#2e3438")
const ROOF_A := Color("#4a6d98")
const ROOF_B := Color("#5c80ab")
const ROOF_EDGE := Color("#3f5b7c")
const PEEL := Color("#ddd4b2")
const RUST := Color("#9a5c3e")
const RED := Color("#c4372e")
const STRIPE_W := Color("#f3f0e8")
const METAL := Color("#b2b7bc")
const METAL_D := Color("#868b91")
const CHASSIS := Color("#33373a")
const TIRE := Color("#29292b")
const RIM := Color("#babec2")
const DRAWBAR := Color("#b2443a")


static func mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_walls(st)
	_streaks(st)
	_front_details(st)
	_stripes(st)
	_roof(st)
	_pipe(st)
	_chassis(st)
	return st.commit()


## Rauchpunkt über der Ofenrohr-Kappe (Modelleinheiten).
static func smoke_point() -> Vector3:
	return Vector3(PIPE.x, PIPE_TOP + 0.06, PIPE.z) * LEN


# --- Teile ---------------------------------------------------------------------------------

## Wände aus senkrechten Brettern (zwei Weißtöne), unten etwas angegraut; Stirnseiten mit Giebel bis ans Dach.
static func _walls(st: SurfaceTool) -> void:
	const BOARD := 1.0 / 22.0
	var low := Y0 + 0.15
	# Längsseiten (Foto vorn +z, hinten -z).
	for side in [1.0, -1.0]:
		var z: float = side * D * 0.5
		var n := Vector3(0, 0, side)
		var k := 0
		var x := -0.5
		while x < 0.5 - 0.001:
			var x1 := minf(x + BOARD, 0.5)
			var col := _board_col(k, side)
			_quad(st, Vector3(x, low, z), Vector3(x1, low, z), Vector3(x1, T, z), Vector3(x, T, z), n, col)
			_quad(st, Vector3(x, Y0, z), Vector3(x1, Y0, z), Vector3(x1, low, z), Vector3(x, low, z), n, col.lerp(GRIME, 0.55))
			x = x1
			k += 1
	# Stirnseiten (±x) mit Giebel unter dem gewölbten Dach.
	for side in [1.0, -1.0]:
		var x: float = side * 0.5
		var n := Vector3(side, 0, 0)
		var k := 0
		var z := -D * 0.5
		while z < D * 0.5 - 0.001:
			var z1 := minf(z + BOARD, D * 0.5)
			var col := _board_col(k + 7, side)
			_quad(st, Vector3(x, low, z), Vector3(x, low, z1), Vector3(x, _roof_y(z1, D * 0.5), z1), Vector3(x, _roof_y(z, D * 0.5), z), n, col)
			_quad(st, Vector3(x, Y0, z), Vector3(x, Y0, z1), Vector3(x, low, z1), Vector3(x, low, z), n, col.lerp(GRIME, 0.55))
			z = z1
			k += 1


## Dunklere Verwitterungsstreifen unten an einzelnen Brettern (Fotoseite und Stirnseiten), unterschiedlich hoch.
static func _streaks(st: SurfaceTool) -> void:
	for k in 22:
		var h := _hash(k, 11)
		if h < 0.55:
			continue
		var x := -0.5 + (k + 0.3 + 0.4 * _hash(k, 5)) / 22.0
		var top := Y0 + 0.08 + 0.22 * _hash(k, 17)
		_quad(st, Vector3(x, Y0, D * 0.5 + E * 0.5), Vector3(x + 0.012, Y0, D * 0.5 + E * 0.5),
			Vector3(x + 0.012, top, D * 0.5 + E * 0.5), Vector3(x, top, D * 0.5 + E * 0.5), Vector3(0, 0, 1), STREAK)
	for side in [-1.0, 1.0]:
		for k in 12:
			if _hash(k, int(side) + 30) < 0.6:
				continue
			var z := -D * 0.5 + (k + 0.4) * D / 12.0
			var top := Y0 + 0.08 + 0.18 * _hash(k, 23)
			var x: float = side * (0.5 + E * 0.5)
			_quad(st, Vector3(x, Y0, z), Vector3(x, Y0, z + 0.012), Vector3(x, top, z + 0.012), Vector3(x, top, z), Vector3(side, 0, 0), STREAK)


static func _board_col(k: int, side: float) -> Color:
	var c := WHITE_A if k % 2 == 0 else WHITE_B
	var h := _hash(k, int(side * 3.0))
	if h > 0.82:
		c = c.lerp(GRIME, 0.35)  # einzelne verwitterte Bretter
	return c


## Fotoseite: Fenster, großes Wandfeld (Doppeltür), Tür rechts mit Fenster darüber, Leisten oben und unten.
static func _front_details(st: SurfaceTool) -> void:
	var z := D * 0.5
	# Leiste unter dem Dach und Fußleiste.
	_panel(st, -0.5, T - 0.018, 0.5, T, z, TRIM, 0.006)
	_panel(st, -0.5, Y0, 0.5, Y0 + 0.022, z, FRAME, 0.006)
	# Fenster links (waagerecht).
	_frame(st, -0.43, T - 0.105, -0.25, T - 0.03, z, 0.014)
	_panel(st, -0.43, T - 0.105, -0.25, T - 0.03, z, GLASS, 0.002)
	# Großes Wandfeld in der Mitte, als Doppeltür geteilt.
	_frame(st, -0.155, Y0 + 0.03, 0.115, T - 0.03, z, 0.012)
	_panel(st, -0.026, Y0 + 0.03, -0.014, T - 0.03, z, FRAME, 0.007)
	_panel(st, -0.155, T - 0.47, 0.115, T - 0.458, z, FRAME, 0.007)
	# Tür rechts mit Fenster darüber.
	_frame(st, 0.215, T - 0.135, 0.435, T - 0.045, z, 0.014)
	_panel(st, 0.215, T - 0.135, 0.435, T - 0.045, z, GLASS, 0.002)
	_frame(st, 0.215, Y0 + 0.022, 0.435, T - 0.15, z, 0.012)
	_panel(st, 0.3, Y0 + 0.022, 0.312, T - 0.15, z, FRAME, 0.007)  # Bretterfuge der Tür
	_box(st, Vector3(0.39, T - 0.39, z), Vector3(0.405, T - 0.355, z + 0.018), CHASSIS)  # Türgriff


## Rot-weiße Warnstreifen an beiden senkrechten Kanten der Fotoseite (vorn und seitlich um die Kante).
static func _stripes(st: SurfaceTool) -> void:
	const W := 0.04
	const SEG := 0.066
	var z := D * 0.5 + E
	for side in [-1.0, 1.0]:
		var xo: float = side * (0.5 + E)
		var xi: float = side * (0.5 - W)
		var y := T - 0.02
		var k := 0
		while y > Y0 + 0.09:
			var y0 := maxf(y - SEG, Y0 + 0.09)
			var col := RED if k % 2 == 0 else STRIPE_W
			_quad(st, Vector3(xi, y0, z), Vector3(xo, y0, z), Vector3(xo, y, z), Vector3(xi, y, z), Vector3(0, 0, 1), col)
			_quad(st, Vector3(xo, y0, z - W), Vector3(xo, y0, z), Vector3(xo, y, z), Vector3(xo, y, z - W), Vector3(side, 0, 0), col)
			y = y0
			k += 1


## Höhe des gewölbten Dachs bei z (Halbbreite hw): flacher Bogen über die Tiefe.
static func _roof_y(z: float, hw: float) -> float:
	var t := z / hw
	return T + RISE * (1.0 - t * t)


## Dach: flacher Bogen über die Tiefe, blaugrau mit abblätternder Farbe (Flecken hell und rostbraun), dunkle Kante.
static func _roof(st: SurfaceTool) -> void:
	const NZ := 7
	const NX := 11
	const TH := 0.022
	var hw := D * 0.5 + OVER
	var x0 := -0.5 - OVER
	var x1 := 0.5 + OVER
	var lift := 0.008
	for i in NX:
		var xa := lerpf(x0, x1, float(i) / NX)
		var xb := lerpf(x0, x1, float(i + 1) / NX)
		for j in NZ:
			var za := lerpf(-hw, hw, float(j) / NZ)
			var zb := lerpf(-hw, hw, float(j + 1) / NZ)
			var ya := _roof_y(za, hw) + lift
			var yb := _roof_y(zb, hw) + lift
			var n := Vector3(0, zb - za, -(yb - ya)).normalized()
			if n.y < 0.0:
				n = -n
			_quad(st, Vector3(xa, ya, za), Vector3(xb, ya, za), Vector3(xb, yb, zb), Vector3(xa, yb, zb), n, _roof_col(i, j))
	# Dachkante: Längskanten und Bogen an den Stirnseiten.
	for side in [-1.0, 1.0]:
		var z: float = side * hw
		var y := _roof_y(z, hw) + lift
		_quad(st, Vector3(x0, y - TH, z), Vector3(x1, y - TH, z), Vector3(x1, y, z), Vector3(x0, y, z), Vector3(0, 0, side), ROOF_EDGE)
	for side in [-1.0, 1.0]:
		var x: float = x0 if side < 0.0 else x1
		for j in NZ:
			var za := lerpf(-hw, hw, float(j) / NZ)
			var zb := lerpf(-hw, hw, float(j + 1) / NZ)
			var ya := _roof_y(za, hw) + lift
			var yb := _roof_y(zb, hw) + lift
			_quad(st, Vector3(x, ya - TH, za), Vector3(x, yb - TH, zb), Vector3(x, yb, zb), Vector3(x, ya, za), Vector3(side, 0, 0), ROOF_EDGE)


static func _roof_col(i: int, j: int) -> Color:
	var h := _hash(i, j)
	if h < 0.46:
		return ROOF_A
	if h < 0.68:
		return ROOF_B
	if h < 0.89:
		return PEEL.lerp(ROOF_B, 0.15 * _hash(j, i))
	return RUST


## Ofenrohr: kommt rechts hinten aus der Stirnwand, Knie nach oben, hoch über das Dach, oben Kappe.
static func _pipe(st: SurfaceTool) -> void:
	const R := 0.022
	var yk := T - 0.07
	_cyl(st, Vector3(0.5, yk, PIPE.z), Vector3(PIPE.x, yk, PIPE.z), R, METAL_D)
	_cyl(st, Vector3(PIPE.x, yk - R, PIPE.z), Vector3(PIPE.x, PIPE_TOP, PIPE.z), R, METAL)
	_cyl(st, Vector3(PIPE.x, yk - R - 0.012, PIPE.z), Vector3(PIPE.x, yk + R, PIPE.z), R * 1.25, METAL_D)  # Knie
	_cyl(st, Vector3(PIPE.x, PIPE_TOP + 0.012, PIPE.z), Vector3(PIPE.x, PIPE_TOP + 0.026, PIPE.z), R * 1.9, METAL_D)  # Kappe
	_cone(st, Vector3(PIPE.x, PIPE_TOP + 0.026, PIPE.z), 0.03, R * 1.9, METAL)
	_cyl(st, Vector3(PIPE.x, PIPE_TOP, PIPE.z), Vector3(PIPE.x, PIPE_TOP + 0.012, PIPE.z), R * 0.5, METAL_D)  # Halter


## Flaches Fahrgestell, eine Achse mit kleinen Rädern (graue Felge), Stützen hinten, Deichsel mit Stützfuß vorn.
static func _chassis(st: SurfaceTool) -> void:
	var hz := D * 0.5
	_box(st, Vector3(-0.46, Y0 - 0.05, -hz + 0.06), Vector3(0.46, Y0, hz - 0.06), CHASSIS)
	const WR := 0.105
	const AX := -0.04
	_cyl(st, Vector3(AX, WR, -hz + 0.04), Vector3(AX, WR, hz - 0.04), 0.014, CHASSIS)
	for side in [-1.0, 1.0]:
		var zi: float = side * (hz - 0.095)
		var zo: float = side * (hz - 0.045)
		_cyl(st, Vector3(AX, WR, zi), Vector3(AX, WR, zo), WR, TIRE, 10)
		_cyl(st, Vector3(AX, WR, zo), Vector3(AX, WR, zo + side * 0.006), WR * 0.6, RIM, 10)
		_cyl(st, Vector3(AX, WR, zo + side * 0.006), Vector3(AX, WR, zo + side * 0.012), WR * 0.18, METAL_D, 6)
		# Kurbelstützen hinten.
		_box(st, Vector3(-0.45, 0.0, side * (hz - 0.1) - 0.012), Vector3(-0.426, Y0 - 0.05, side * (hz - 0.1) + 0.012), CHASSIS)
	# Deichsel: zwei Holme zur Spitze, Querholm, Kupplung, Stützfuß.
	var tip := Vector3(0.74, 0.1, 0.0)
	for side in [-1.0, 1.0]:
		_beam(st, Vector3(0.44, 0.1, side * 0.17), tip, 0.014, DRAWBAR)
	_box(st, Vector3(0.43, 0.086, -0.19), Vector3(0.46, 0.114, 0.19), DRAWBAR)
	_box(st, Vector3(0.73, 0.085, -0.02), Vector3(0.78, 0.115, 0.02), CHASSIS)
	_box(st, Vector3(0.64, 0.0, -0.012), Vector3(0.664, 0.1, 0.012), CHASSIS)
	_box(st, Vector3(0.625, 0.0, -0.03), Vector3(0.68, 0.012, 0.03), CHASSIS)


# --- Bausteine (Maße in Wagenlängen, Ausgabe in Modelleinheiten) ---------------------------

static func _hash(a: int, b: int) -> float:
	var v := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return v - floorf(v)


## Dreieck mit Außennormale n; die Reihenfolge wird so gedreht, dass die Fläche nach außen zeigt.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	var lc := col.srgb_to_linear()  # Vertexfarben sind linear
	for v in [a, b, c]:
		st.set_color(lc)
		st.set_normal(n)
		st.add_vertex(v * LEN)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(st, a, b, c, n, col)
	_tri(st, a, c, d, n, col)


## Flache Tafel auf der Fotoseite (z), um off nach vorn gesetzt.
static func _panel(st: SurfaceTool, x0: float, y0: float, x1: float, y1: float, z: float, col: Color, off: float) -> void:
	var zz := z + off
	_quad(st, Vector3(x0, y0, zz), Vector3(x1, y0, zz), Vector3(x1, y1, zz), Vector3(x0, y1, zz), Vector3(0, 0, 1), col)


## Rahmen aus vier Leisten (Breite w) um ein Rechteck auf der Fotoseite.
static func _frame(st: SurfaceTool, x0: float, y0: float, x1: float, y1: float, z: float, w: float) -> void:
	_box(st, Vector3(x0 - w, y0 - w, z), Vector3(x1 + w, y0, z + 0.008), FRAME)
	_box(st, Vector3(x0 - w, y1, z), Vector3(x1 + w, y1 + w, z + 0.008), FRAME)
	_box(st, Vector3(x0 - w, y0, z), Vector3(x0, y1, z + 0.008), FRAME)
	_box(st, Vector3(x1, y0, z), Vector3(x1 + w, y1, z + 0.008), FRAME)


static func _box(st: SurfaceTool, lo: Vector3, hi: Vector3, col: Color) -> void:
	var p := func(x: int, y: int, z: int) -> Vector3:
		return Vector3(hi.x if x else lo.x, hi.y if y else lo.y, hi.z if z else lo.z)
	_quad(st, p.call(1, 0, 0), p.call(1, 1, 0), p.call(1, 1, 1), p.call(1, 0, 1), Vector3.RIGHT, col)
	_quad(st, p.call(0, 0, 0), p.call(0, 0, 1), p.call(0, 1, 1), p.call(0, 1, 0), Vector3.LEFT, col)
	_quad(st, p.call(0, 1, 0), p.call(0, 1, 1), p.call(1, 1, 1), p.call(1, 1, 0), Vector3.UP, col.lightened(0.04))
	_quad(st, p.call(0, 0, 0), p.call(1, 0, 0), p.call(1, 0, 1), p.call(0, 0, 1), Vector3.DOWN, col)
	_quad(st, p.call(0, 0, 1), p.call(1, 0, 1), p.call(1, 1, 1), p.call(0, 1, 1), Vector3.BACK, col)
	_quad(st, p.call(0, 0, 0), p.call(0, 1, 0), p.call(1, 1, 0), p.call(1, 0, 0), Vector3.FORWARD, col)


## Achteckiger (seg) Zylinder von a nach b mit Deckeln.
static func _cyl(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg := 8) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var d0 := (u * cos(a0) + w * sin(a0)) * r
		var d1 := (u * cos(a1) + w * sin(a1)) * r
		var n := (u * cos((a0 + a1) * 0.5) + w * sin((a0 + a1) * 0.5)).normalized()
		_quad(st, a + d0, a + d1, b + d1, b + d0, n, col)
		_tri(st, b, b + d0, b + d1, ax, col)
		_tri(st, a, a + d1, a + d0, -ax, col)


static func _cone(st: SurfaceTool, base: Vector3, h: float, r: float, col: Color, seg := 8) -> void:
	var tip := base + Vector3(0, h, 0)
	for k in seg:
		var d0 := Vector3(cos(TAU * k / seg), 0, sin(TAU * k / seg)) * r
		var d1 := Vector3(cos(TAU * (k + 1) / seg), 0, sin(TAU * (k + 1) / seg)) * r
		var n := ((d0 + d1) * 0.5).normalized() * h + Vector3(0, r, 0)
		_tri(st, base + d0, base + d1, tip, n.normalized(), col)


## Vierkant-Holm (Kantenlänge 2·r) von a nach b.
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	_cyl(st, a, b, r * 1.41, col, 4)
