extends RefCounted
## Aufbau NEU („Dorf“): alle Modelle aus dem Code, Low Poly mit flachen Flächen und Farbe je Fläche (keine Texturen,
## keine Konturen). Maße in Welteinheiten (ein Insulaner ist etwa 1,3 hoch), Ursprung am Boden, Vorderseite +Z.

const Grundform = preload("res://scripts/aufbau/inhalt/grundform.gd")
const Res = preload("res://scripts/core/res.gd")

const SKIN := Color("#d9a583")
const TUNIC := Color("#efe4c8")
const TROUSERS := Color("#5d4a3a")
const BOOT := Color("#3f3026")
const LOAD_COLORS: Array = [Color("#8a5d3a"), Color("#a9573a"), Color("#f1ead6"), Color("#dcb45e"), Color("#7b838c")]
const STONE := Color("#cfc6b4")
const WALL := Color("#eadcbd")
const BEAM := Color("#6b4d34")
const WOOD_LIGHT := Color("#a47a50")
const STRAW := Color("#cfa860")
const SOIL := Color("#8b6a49")
const FIGURE := 9.0

## Bewegt Arme und Beine der Figur. UV.x: 0 Rumpf, 1/2 Bein, 3/4 Arm; UV.y: Höhe des Gelenks.
## INSTANCE_CUSTOM: x Schrittphase, y Art (0 steht, 1 geht, 2 arbeitet, 3 trägt).
## Insulaner bewegen sich im Vertex-Shader. UV.x = Körperteil (0 Rumpf, 1/2 Beine, 3 linker, 4 rechter Arm; Werkzeug
## zählt als rechter Arm), UV.y = Höhe des Gelenks. INSTANCE_CUSTOM: x Takt, y Tätigkeit, z Eigenart (0..1), w geht (0/1).
## Tätigkeiten: 0 warten, 1 gehen, 2 Axt, 3 tragen, 4 Hacke, 5 Spaten, 6 Sichel, 7 Schere, 8 Hammer,
## 9 Wache stehen, 10 marschieren, 11 mit dem Speer üben.
const MODE_IDLE := 0.0
## Unterwegs ohne Last: leichter Laufschritt (FigPosen.LAUFEN, 18); Gehen (1) wirkt bei 2,6 m/s zu hastig.
const MODE_WALK := 18.0
const MODE_CHOP := 2.0
const MODE_CARRY := 3.0
const MODE_MINE := 4.0
const MODE_DIG := 5.0
const MODE_REAP := 6.0
const MODE_SHEAR := 7.0
const MODE_HAMMER := 8.0
const MODE_GUARD := 9.0
const MODE_MARCH := 10.0
const MODE_DRILL := 11.0
const HIP := 0.06
const FIGURE_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
varying vec3 tint;
vec3 turn(vec3 v, float a, float pivot) {
	v.y -= pivot;
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, v.y * c - v.z * s + pivot, v.y * s + v.z * c);
}
void vertex() {
	float part = UV.x;
	float ph = INSTANCE_CUSTOM.x;
	float mode = floor(INSTANCE_CUSTOM.y + 0.5);
	float own = INSTANCE_CUSTOM.z;
	float walks = INSTANCE_CUSTOM.w;
	float leg = 0.0;
	float arm_l = 0.0;
	float arm_r = 0.0;
	float lean = 0.0;
	float bob = 0.0;
	float s = sin(ph);
	if (mode == 0.0) {
		// Warten: atmen, ab und zu winken oder sich strecken.
		bob = sin(ph * 0.3) * 0.0012;
		float cyc = fract(ph * 0.012 + own);
		if (cyc > 0.84) {
			arm_r = -2.6 + sin(ph * 1.1) * 0.4;
		} else if (cyc > 0.5 && cyc < 0.6) {
			float up = sin((cyc - 0.5) * 31.4159);
			arm_l = -2.9 * up;
			arm_r = -2.9 * up;
			lean = -0.14 * up;
		} else {
			arm_l = sin(ph * 0.3) * 0.06;
			arm_r = -arm_l;
		}
	} else if (mode == 1.0) {
		leg = s * 0.8;
		arm_l = s * 0.7;
		arm_r = -s * 0.7;
		bob = abs(cos(ph)) * 0.005;
		lean = 0.08;
	} else if (mode == 2.0) {
		// Axt: weit ausholen, in den Stamm schlagen.
		float t = fract(ph / 6.2832);
		float a = t < 0.6 ? mix(-0.9, -2.5, smoothstep(0.0, 0.6, t)) : mix(-2.5, -0.9, smoothstep(0.6, 0.78, t));
		arm_l = a;
		arm_r = a;
		lean = 0.3 + (a + 2.5) * 0.16;
	} else if (mode == 3.0) {
		leg = s * 0.65 * walks;
		arm_l = -2.5;
		arm_r = -2.5;
		bob = abs(cos(ph)) * 0.004 * walks;
	} else if (mode == 4.0) {
		// Hacke: langsam über den Kopf, schnell hinunter.
		float t = fract(ph / 6.2832);
		float a = t < 0.7 ? mix(-0.5, -2.9, smoothstep(0.0, 0.7, t)) : mix(-2.9, -0.5, smoothstep(0.7, 0.82, t));
		arm_l = a;
		arm_r = a;
		lean = 0.05 + (a + 2.9) * 0.2;
		bob = (a + 2.9) * -0.002;
	} else if (mode == 5.0) {
		// Spaten: gebückt stechen und anheben.
		arm_l = -0.55 + s * 0.3;
		arm_r = -0.75 + s * 0.45;
		lean = 0.5 + s * 0.22;
		bob = -0.004 + s * 0.003;
	} else if (mode == 6.0) {
		// Sichel: tief gebückt, der rechte Arm mäht.
		arm_l = -0.5;
		arm_r = -0.9 + s * 0.75;
		lean = 0.7 + sin(ph * 0.5) * 0.08;
		bob = -0.006;
	} else if (mode == 7.0) {
		// Schere: gebückt, kurze schnelle Griffe.
		arm_l = -0.8 + cos(ph * 2.0) * 0.2;
		arm_r = -0.9 + sin(ph * 2.0) * 0.28;
		lean = 0.8;
		bob = -0.008;
	} else if (mode == 9.0) {
		// Wache: Speer aufrecht, Schild vor dem Leib, ruhig atmen.
		arm_r = -1.5708;
		arm_l = -0.55;
		bob = sin(ph * 0.3) * 0.001;
	} else if (mode == 10.0) {
		// Marsch: fester Schritt, Speer aufrecht.
		leg = s * 0.7;
		arm_r = -1.5708;
		arm_l = -0.55;
		bob = abs(cos(ph)) * 0.005;
	} else if (mode == 11.0) {
		// Üben: Speer senken und zustoßen, wieder aufrichten.
		float t = fract(ph / 6.2832);
		float a = t < 0.5 ? mix(-1.5708, -0.15, smoothstep(0.25, 0.5, t)) : mix(-0.15, -1.5708, smoothstep(0.6, 0.9, t));
		arm_r = a;
		arm_l = -0.7;
		lean = (a + 1.5708) * 0.22;
		leg = (a + 1.5708) * 0.3;
	} else {
		// Hammer: kurze Schläge mit rechts, links hält.
		arm_l = -0.9;
		arm_r = -1.9 + abs(s) * 1.1;
		lean = 0.12;
	}
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (part > 2.5) {
		float a = part > 3.5 ? arm_r : arm_l;
		v = turn(v, a, UV.y);
		n = turn(n, a, 0.0);
	} else if (part > 0.5) {
		float a = part < 1.5 ? leg : -leg;
		v = turn(v, a, UV.y);
		n = turn(n, a, 0.0);
	}
	if (part < 0.5 || part > 2.5) {
		v = turn(v, lean, 0.06);
		n = turn(n, lean, 0.0);
	}
	v.y += bob;
	VERTEX = v;
	NORMAL = n;
	vec3 c3 = COLOR.rgb;
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""

## Wind: Bäume, Halme und Blumen wiegen sich; je höher der Punkt, desto weiter. `amp` 0 = still (Bewegung reduzieren).
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
uniform float amp = 1.0;
uniform float bend = 0.004;
varying vec3 tint;
void vertex() {
	vec3 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float w = sin(TIME * 1.1 + home.x * 0.19 + home.z * 0.13) + 0.45 * sin(TIME * 2.7 + home.x * 0.47 + home.z * 0.31);
	VERTEX.x += w * h * h * bend * amp;
	VERTEX.z += w * h * h * bend * amp * 0.6;
	vec3 c3 = COLOR.rgb;
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""

## Vögel: Die Flügel (weit von der Mitte) schlagen.
## Vögel: Farbe aus dem Mesh (warmes Graubraun), Flügelschlag im Vertex-Shader. UV.x = Anteil Flügel (0 Rumpf,
## 1 Spitze). INSTANCE_CUSTOM: x Takt-Versatz, y Ausschlag, z Schläge je Sekunde, w Gleiten (0 schlägt immer, 1 gleitet
## meist und schlägt nur ab und zu).
const BIRD_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
varying vec3 tint;
void vertex() {
	float beat = sin(TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.x);
	float glide = mix(1.0, smoothstep(0.55, 1.0, sin(TIME * 0.35 + INSTANCE_CUSTOM.x * 0.7)), INSTANCE_CUSTOM.w);
	VERTEX.y += UV.x * abs(VERTEX.x) * beat * INSTANCE_CUSTOM.y * glide + UV.x * abs(VERTEX.x) * 0.08;
	tint = COLOR.rgb;
}
void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) rechnet im sRGB-Raum: Farbe wie gemalt, nicht schwarz.
	ALBEDO = tint;
#else
	ALBEDO = pow(tint, vec3(2.2));
#endif
	ROUGHNESS = 1.0;
}
"""

## Vogelarten über dem Dorf: Farben (Rücken, Flügel, Spitzen, Bauch) und Form. Gedeckt, warm, keine reinen Schwarztöne.
const BIRD_KINDS := {
	"milan": {"back": Color("#7a5f4b"), "wing": Color("#6a5444"), "tip": Color("#4a3e35"), "belly": Color("#a88a6c"),
		"span": 1.0, "tail": "gabel"},
	"kraehe": {"back": Color("#55504b"), "wing": Color("#4b4642"), "tip": Color("#3f3b37"), "belly": Color("#5f5954"),
		"span": 0.8, "tail": "faecher"},
	"schwalbe": {"back": Color("#4a4c58"), "wing": Color("#45464f"), "tip": Color("#3b3c44"), "belly": Color("#d6cab6"),
		"span": 0.85, "tail": "schwalbe"},
}

static var _cache := {}


static func add(st: SurfaceTool, mesh: Mesh, xf: Transform3D, col: Color, part := 0.0, pivot := 0.0) -> void:
	var arrays := Grundform.arrays(mesh)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_smooth_group(-1)
	st.set_color(col)
	st.set_uv(Vector2(part, pivot))
	for i in idx:
		st.add_vertex(xf * verts[i])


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


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _end(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


## Satteldach: dreiseitiges Prisma, First längs X. w Breite (Z), h Höhe, l Länge (X).
static func _roof(st: SurfaceTool, y: float, w: float, h: float, l: float, col: Color, x := 0.0, z := 0.0, yaw := 0.0) -> void:
	# Ein dreiseitiger Zylinder mit Achse entlang X; die Spitze zeigt nach oben.
	var prism := cyl(1.0, 1.0, 1.0, 3)
	var basis := Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_euler(Vector3(0, PI, 0))
	basis = basis.scaled_local(Vector3(h / 1.5, l, w / 1.732))
	add(st, prism, Transform3D(basis, Vector3(x, y + h / 3.0, z)), col)


# --- Figur und Last ---------------------------------------------------------------

## Der Insulaner: Stiefel und Hose, Kittel mit Schärpe, Arme, Kopf, Hut in Form und Farbe des Volks.
static func figure(col: Color, shape: String) -> ArrayMesh:
	var st := _begin()
	var dark := col.darkened(0.25)
	for side in [-1.0, 1.0]:
		var part := 1.0 if side < 0.0 else 2.0
		add(st, box(Vector3(0.024, 0.04, 0.026)), at(side * 0.017, 0.04, 0.0), TROUSERS, part, 0.06)
		add(st, box(Vector3(0.027, 0.02, 0.036)), at(side * 0.017, 0.01, 0.004), BOOT, part, 0.06)
		var arm := 3.0 if side < 0.0 else 4.0
		add(st, box(Vector3(0.016, 0.046, 0.018)), at(side * 0.043, 0.104, 0.0), TUNIC.darkened(0.06), arm, 0.126)
		add(st, box(Vector3(0.015, 0.014, 0.016)), at(side * 0.043, 0.075, 0.0), SKIN, arm, 0.126)
	add(st, cyl(0.027, 0.041, 0.075), at(0, 0.094, 0), TUNIC)
	add(st, cyl(0.0375, 0.041, 0.016), at(0, 0.072, 0), col)
	add(st, cyl(0.014, 0.018, 0.012), at(0, 0.136, 0), SKIN.darkened(0.12))
	add(st, ball(0.029), at(0, 0.164, 0), SKIN)
	add(st, box(Vector3(0.008, 0.008, 0.01)), at(0, 0.162, 0.029), SKIN.darkened(0.1))
	match shape:
		"circle":
			add(st, cyl(0.046, 0.048, 0.008, 8), at(0, 0.187, 0), col)
			add(st, cyl(0.02, 0.026, 0.024, 8), at(0, 0.202, 0), dark)
		"triangle":
			add(st, cyl(0.0, 0.043, 0.066, 5), at(0, 0.217, 0), col)
			add(st, cyl(0.044, 0.044, 0.006, 5), at(0, 0.185, 0), dark)
		"diamond":
			add(st, cyl(0.0, 0.041, 0.044, 4), at(0, 0.214, 0, Vector3(0, PI * 0.25, 0)), col)
			add(st, cyl(0.041, 0.02, 0.018, 4), at(0, 0.184, 0, Vector3(0, PI * 0.25, 0)), dark)
		_:
			add(st, box(Vector3(0.07, 0.012, 0.07)), at(0, 0.188, 0), dark)
			add(st, box(Vector3(0.05, 0.03, 0.05)), at(0, 0.208, 0), col)
	return _end(st)


## Werkzeug in der rechten Hand: zählt im Shader als rechter Arm (Teil 4, Schultergelenk) und schwingt mit.
## Der Stiel zeigt vom Körper weg nach vorn.
static func tool(kind: String) -> ArrayMesh:
	var st := _begin()
	var wood := Color("#8a6a48")
	var iron := Color("#8b9097")
	var hx := 0.043
	var hy := 0.072
	var arm := 4.0
	var sh := 0.126
	match kind:
		"axe":
			add(st, box(Vector3(0.007, 0.007, 0.085)), at(hx, hy, 0.035), wood, arm, sh)
			add(st, box(Vector3(0.008, 0.036, 0.022)), at(hx, hy - 0.012, 0.07), iron, arm, sh)
		"pick":
			add(st, box(Vector3(0.007, 0.007, 0.09)), at(hx, hy, 0.038), wood, arm, sh)
			add(st, box(Vector3(0.009, 0.07, 0.011)), at(hx, hy, 0.08), iron, arm, sh)
		"spade":
			add(st, box(Vector3(0.007, 0.007, 0.085)), at(hx, hy, 0.035), wood, arm, sh)
			add(st, box(Vector3(0.03, 0.006, 0.036)), at(hx, hy, 0.092), iron, arm, sh)
		"sickle":
			add(st, box(Vector3(0.007, 0.007, 0.03)), at(hx, hy, 0.012), wood, arm, sh)
			add(st, box(Vector3(0.034, 0.005, 0.009)), at(hx - 0.014, hy, 0.03), iron.lightened(0.2), arm, sh)
			add(st, box(Vector3(0.009, 0.005, 0.03)), at(hx - 0.03, hy, 0.042), iron.lightened(0.2), arm, sh)
		"shears":
			add(st, box(Vector3(0.005, 0.005, 0.045)), at(hx - 0.004, hy, 0.02, Vector3(0, 0.25, 0)), iron.lightened(0.2), arm, sh)
			add(st, box(Vector3(0.005, 0.005, 0.045)), at(hx + 0.004, hy, 0.02, Vector3(0, -0.25, 0)), iron.lightened(0.2), arm, sh)
		_:
			add(st, box(Vector3(0.007, 0.007, 0.065)), at(hx, hy, 0.026), wood, arm, sh)
			add(st, box(Vector3(0.02, 0.02, 0.03)), at(hx, hy, 0.062), iron.darkened(0.15), arm, sh)
	return _end(st)


## Rüstzeug eines Wächters: Speer in der rechten Hand, Schild in Volksfarbe am linken Arm, Helm.
static func gear(col: Color) -> ArrayMesh:
	var st := _begin()
	var sh := 0.126
	add(st, box(Vector3(0.006, 0.006, 0.21)), at(0.043, 0.072, 0.07), Color("#8a6a48"), 4.0, sh)
	add(st, cyl(0.0, 0.011, 0.03, 4), at(0.043, 0.072, 0.188, Vector3(PI * 0.5, 0, 0)), Color("#c9ced4"), 4.0, sh)
	add(st, cyl(0.036, 0.036, 0.008, 8), at(-0.055, 0.082, 0.004, Vector3(0, 0, PI * 0.5)), col, 3.0, sh)
	add(st, cyl(0.012, 0.012, 0.012, 6), at(-0.06, 0.082, 0.004, Vector3(0, 0, PI * 0.5)), Color("#d9c27a"), 3.0, sh)
	add(st, ball(0.033, 6, 3), at(0, 0.172, 0, Vector3.ZERO, Vector3(1, 0.8, 1)), Color("#9aa0a8"))
	return _end(st)


## Vogel: Rumpf und zwei flache Flügel (schlagen im Shader).
## Flache Flügelfläche (beidseitig, der Shader schneidet nichts weg): Viereck von der Wurzel (x0, Tiefe c0, vorne z0)
## zur Spitze (x1, Tiefe c1, vorne z1); u = Anteil Flügel für den Flügelschlag (Wurzel u0, Spitze u1).
static func _panel(st: SurfaceTool, x0: float, z0: float, c0: float, x1: float, z1: float, c1: float, y: float, col: Color, u0: float, u1: float) -> void:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z1)
	var c := Vector3(x1, y, z1 - c1)
	var d := Vector3(x0, y, z0 - c0)
	st.set_smooth_group(-1)
	st.set_color(col)
	for v in [[a, u0], [b, u1], [c, u1], [a, u0], [c, u1], [d, u0]]:
		st.set_uv(Vector2(float(v[1]), 0.0))
		st.add_vertex(v[0])


## Low-Poly-Vogel, Kopf nach +Z, etwa 1,5 Einheiten Spannweite (die Welt skaliert je Art). Flügel aus flachen, nach
## außen schmaler werdenden Flächen mit gespreizten Schwungfedern an der Spitze; Schwanz je Art.
static func bird(kind := "kraehe") -> ArrayMesh:
	var k: Dictionary = BIRD_KINDS.get(kind, BIRD_KINDS.kraehe)
	var st := _begin()
	# Rumpf: spitz zulaufende Spindel, heller Bauch, Kopf mit kurzem Schnabel.
	add(st, cyl(0.04, 0.075, 0.44, 6), at(0, 0, -0.02, Vector3(PI * 0.5, 0, 0)), k.back)
	add(st, cyl(0.06, 0.045, 0.28, 6), at(0, -0.022, 0.0, Vector3(PI * 0.5, 0, 0)), k.belly)
	add(st, ball(0.068, 6, 3), at(0, 0.022, 0.24), k.back)
	add(st, cyl(0.0, 0.024, 0.09, 4), at(0, 0.012, 0.32, Vector3(PI * 0.5, 0, 0)), Color("#a08a68") if kind != "kraehe" else Color("#57514b"))
	for side in [-1.0, 1.0]:
		var sx: float = side
		match kind:
			"milan":
				# Lang und gleichmäßig breit, an der Spitze fünf gespreizte Finger.
				_panel(st, sx * 0.04, 0.12, 0.26, sx * 0.48, 0.1, 0.24, 0.0, k.wing, 0.0, 0.55)
				_panel(st, sx * 0.48, 0.1, 0.24, sx * 0.8, 0.06, 0.2, 0.0, k.wing, 0.55, 0.9)
				for f in 5:
					var z := 0.06 - f * 0.04
					_panel(st, sx * 0.8, z, 0.045, sx * (0.93 - f * 0.02), z - 0.03 - f * 0.015, 0.035, 0.0, k.tip, 0.9, 1.0)
			"schwalbe":
				# Schmale Sichel, stark nach hinten gepfeilt.
				_panel(st, sx * 0.04, 0.1, 0.16, sx * 0.4, 0.02, 0.11, 0.0, k.wing, 0.0, 0.6)
				_panel(st, sx * 0.4, 0.02, 0.11, sx * 0.82, -0.24, 0.03, 0.0, k.tip, 0.6, 1.0)
			_:
				# Krähe: breit und gerundet, vier Finger.
				_panel(st, sx * 0.04, 0.13, 0.28, sx * 0.42, 0.11, 0.27, 0.0, k.wing, 0.0, 0.55)
				_panel(st, sx * 0.42, 0.11, 0.27, sx * 0.62, 0.08, 0.2, 0.0, k.wing, 0.55, 0.85)
				for f in 4:
					var z := 0.08 - f * 0.05
					_panel(st, sx * 0.62, z, 0.055, sx * (0.74 - f * 0.025), z - 0.02 - f * 0.015, 0.045, 0.0, k.tip, 0.85, 1.0)
	# Schwanz: je Seite eine Fläche von der Mittellinie nach außen (Mitte kürzer = Gabel).
	var tail: Array = {"gabel": [0.2, 0.1, 0.3], "schwalbe": [0.08, 0.07, 0.4]}.get(str(k.tail), [0.24, 0.09, 0.22])
	for sx in [-1.0, 1.0]:
		_panel(st, 0.0, -0.18, float(tail[0]), sx * float(tail[1]), -0.19, float(tail[2]), 0.0, k.tip if str(k.tail) == "schwalbe" else k.wing, 0.0, 0.0)
	return _end(st)


## Was ein Insulaner trägt (über dem Kopf): Stamm, Ziegel, Wollballen, Garbe, Erzbrocken.
static func load_mesh(r: int) -> ArrayMesh:
	var st := _begin()
	var c: Color = LOAD_COLORS[r]
	match r:
		Res.WOOD:
			add(st, cyl(0.017, 0.017, 0.12, 6), at(0, 0.017, 0, Vector3(0, 0, PI * 0.5)), c)
			add(st, cyl(0.0175, 0.0175, 0.004, 6), at(0.06, 0.017, 0, Vector3(0, 0, PI * 0.5)), c.lightened(0.35))
			add(st, cyl(0.0175, 0.0175, 0.004, 6), at(-0.06, 0.017, 0, Vector3(0, 0, PI * 0.5)), c.lightened(0.35))
		Res.BRICK:
			add(st, box(Vector3(0.06, 0.022, 0.034)), at(0, 0.011, 0), c)
			add(st, box(Vector3(0.06, 0.022, 0.034)), at(0.006, 0.034, 0, Vector3(0, 0.3, 0)), c.lightened(0.08))
		Res.WOOL:
			add(st, ball(0.03, 6, 3), at(0, 0.026, 0), c)
			add(st, ball(0.022, 5, 3), at(0.028, 0.02, 0.004), c.darkened(0.05))
			add(st, ball(0.02, 5, 3), at(-0.026, 0.018, -0.004), c.darkened(0.03))
		Res.GRAIN:
			add(st, cyl(0.03, 0.014, 0.07, 6), at(0, 0.035, 0), c)
			add(st, cyl(0.016, 0.016, 0.01, 6), at(0, 0.022, 0), Color("#8a5d3a"))
		_:
			add(st, ball(0.03, 5, 2), at(0, 0.024, 0), c)
			add(st, ball(0.018, 4, 2), at(0.022, 0.016, 0.01), c.lightened(0.12))
	return _end(st)


# --- Landschaft -------------------------------------------------------------------

static func pine() -> ArrayMesh:
	var st := _begin()
	# Hoher Stamm: Wer am Baum arbeitet, bleibt unter der Krone sichtbar.
	add(st, cyl(0.16, 0.26, 2.2, 5), at(0, 1.1, 0), Color("#6a4a33"))
	var greens: Array = [Color("#4f6f45"), Color("#587a4b"), Color("#648853")]
	for k in 3:
		add(st, cyl(0.0, 1.3 - k * 0.33, 1.8 - k * 0.2, 6), at(0, 2.7 + k * 1.0, 0, Vector3(0, k * 0.5, 0)), greens[k])
	return _end(st)


static func leafy() -> ArrayMesh:
	var st := _begin()
	add(st, cyl(0.18, 0.28, 1.7, 5), at(0, 0.85, 0), Color("#735238"))
	add(st, ball(1.35, 6, 3), at(0, 2.7, 0, Vector3.ZERO, Vector3(1, 0.85, 1)), Color("#7d9a56"))
	add(st, ball(0.95, 5, 3), at(0.75, 3.3, 0.3), Color("#8caa62"))
	add(st, ball(0.85, 5, 3), at(-0.7, 3.05, -0.35), Color("#6f8c4c"))
	return _end(st)


static func stump() -> ArrayMesh:
	var st := _begin()
	add(st, cyl(0.24, 0.3, 0.32, 6), at(0, 0.16, 0), Color("#6a4a33"))
	add(st, cyl(0.235, 0.235, 0.02, 6), at(0, 0.33, 0), Color("#d7b98a"))
	return _end(st)


## Felsgruppe mit Erzadern (grau, wenige warme Flecken; keine Kristalle).
static func rock() -> ArrayMesh:
	var st := _begin()
	var greys: Array = [Color("#6f7379"), Color("#80848a"), Color("#5f6368")]
	add(st, ball(1.25, 5, 3), at(0, 0.55, 0, Vector3(0.2, 0.4, 0.1), Vector3(1.1, 0.9, 0.95)), greys[0])
	add(st, ball(0.85, 5, 2), at(1.0, 0.4, 0.55, Vector3(0, 1.0, 0.3)), greys[1])
	add(st, ball(0.7, 4, 2), at(-0.95, 0.3, 0.6, Vector3(0.3, 0.2, 0)), greys[2])
	add(st, ball(0.5, 4, 2), at(0.2, 0.2, 1.15), greys[1])
	# Erzadern: warme Brocken im dunklen Stein, daran erkennt man den Fels, der etwas hergibt.
	add(st, box(Vector3(0.5, 0.36, 0.4)), at(0.55, 1.1, 0.5, Vector3(0.5, 0.6, 0.2)), Color("#c08a66"))
	add(st, box(Vector3(0.42, 0.34, 0.36)), at(-0.55, 1.0, 0.4, Vector3(0.2, 0.3, 0.6)), Color("#c08a66"))
	add(st, box(Vector3(0.36, 0.3, 0.3)), at(0.1, 1.45, -0.2, Vector3(0.4, 0.9, 0.1)), Color("#cf9a72"))
	add(st, box(Vector3(0.3, 0.26, 0.26)), at(1.15, 0.75, 0.7, Vector3(0.1, 0.2, 0.5)), Color("#c08a66"))
	return _end(st)


## Lehmgrube: flacher roter Wall mit Mulde, ein Stapel Ziegel.
static func clay() -> ArrayMesh:
	var st := _begin()
	add(st, cyl(1.25, 1.7, 0.3, 7), at(0, 0.13, 0), Color("#ad6d57"))
	add(st, cyl(0.95, 0.75, 0.1, 7), at(0, 0.3, 0), Color("#8f5644"))
	for k in 3:
		add(st, box(Vector3(0.5, 0.2, 0.28)), at(1.25 + (0.12 if k == 2 else 0.0), 0.1 + (0.2 if k == 2 else 0.0), -0.3 + (k % 2) * 0.34), Color("#b9684d").lightened(0.06 * k))
	return _end(st)


## Wildkorn: ein Büschel goldener Halme.
static func grain() -> ArrayMesh:
	var st := _begin()
	for k in 7:
		var a := k * 0.9
		var r := 0.15 + 0.1 * (k % 3)
		add(st, cyl(0.02, 0.09, 0.9, 4), at(cos(a) * r * 2.2, 0.45, sin(a) * r * 2.2, Vector3(sin(a) * 0.25, 0, cos(a) * 0.25)), Color("#dcbb66").darkened(0.05 * (k % 3)))
		add(st, ball(0.11, 4, 2), at(cos(a) * r * 2.8, 0.95, sin(a) * r * 2.8, Vector3.ZERO, Vector3(1, 1.7, 1)), Color("#edce83"))
	return _end(st)


static func sheep(st: SurfaceTool, x: float, z: float, yaw: float) -> void:
	var xf := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3(x, 0, z))
	add(st, ball(0.36, 6, 3), xf * at(0, 0.5, 0, Vector3.ZERO, Vector3(0.9, 0.85, 1.25)), Color("#f1ead6"))
	add(st, ball(0.17, 5, 2), xf * at(0, 0.62, 0.48), Color("#4a3d33"))
	for sx in [-0.16, 0.16]:
		for sz in [-0.22, 0.22]:
			add(st, box(Vector3(0.08, 0.3, 0.08)), xf * at(sx, 0.15, sz), Color("#4a3d33"))


## Wildes Schaf auf der Heide (Quelle für Wolle).
static func wild_sheep() -> ArrayMesh:
	var st := _begin()
	sheep(st, 0.0, 0.0, 0.0)
	return _end(st)


static func pebbles() -> ArrayMesh:
	var st := _begin()
	add(st, ball(0.42, 5, 2), at(0, 0.12, 0, Vector3(0.3, 0.5, 0), Vector3(1, 0.6, 0.9)), Color("#8f8d87"))
	add(st, ball(0.26, 4, 2), at(0.55, 0.08, 0.2, Vector3(0, 1.1, 0.2), Vector3(1, 0.6, 1)), Color("#a7a59e"))
	add(st, ball(0.2, 4, 2), at(-0.4, 0.06, 0.45, Vector3.ZERO, Vector3(1, 0.6, 1)), Color("#7f7d78"))
	return _end(st)


static func dry_bush() -> ArrayMesh:
	var st := _begin()
	add(st, ball(0.4, 5, 2), at(0, 0.24, 0, Vector3.ZERO, Vector3(1, 0.7, 1)), Color("#a98f5c"))
	add(st, ball(0.26, 4, 2), at(0.36, 0.17, 0.12), Color("#b89a63"))
	add(st, box(Vector3(0.36, 0.14, 0.22)), at(-0.5, 0.07, 0.3, Vector3(0, 0.6, 0)), Color("#b9684d"))
	return _end(st)


static func grass_tuft() -> ArrayMesh:
	var st := _begin()
	for k in 5:
		var a := k * 1.26
		add(st, cyl(0.0, 0.09, 0.55 + 0.12 * (k % 2), 3), at(cos(a) * 0.2, 0.27, sin(a) * 0.2, Vector3(sin(a) * 0.3, 0, cos(a) * 0.3)), Color("#e3c872").darkened(0.06 * (k % 3)))
	return _end(st)


## Heidekraut: flache malvenfarbene Polster.
static func heather() -> ArrayMesh:
	var st := _begin()
	add(st, ball(0.42, 5, 2), at(0, 0.14, 0, Vector3.ZERO, Vector3(1, 0.55, 1)), Color("#a98aa6"))
	add(st, ball(0.3, 4, 2), at(0.4, 0.11, 0.18, Vector3.ZERO, Vector3(1, 0.55, 1)), Color("#bb9db4"))
	add(st, ball(0.24, 4, 2), at(-0.3, 0.1, 0.34, Vector3.ZERO, Vector3(1, 0.6, 1)), Color("#8fa367"))
	return _end(st)


static func flowers() -> ArrayMesh:
	var st := _begin()
	var cols: Array = [Color("#f3ead2"), Color("#f0d38a"), Color("#e9b9c4")]
	for k in 3:
		var a := k * 2.1
		add(st, cyl(0.02, 0.02, 0.3, 3), at(cos(a) * 0.22, 0.15, sin(a) * 0.22), Color("#7d9a56"))
		add(st, ball(0.09, 4, 2), at(cos(a) * 0.22, 0.33, sin(a) * 0.22, Vector3.ZERO, Vector3(1, 0.6, 1)), cols[k])
	return _end(st)


# --- Gebäude ----------------------------------------------------------------------

static func building(type: String, col: Color) -> ArrayMesh:
	var key := "%s|%s" % [type, col.to_html()]
	if not _cache.has(key):
		var st := _begin()
		match type:
			"dorfplatz":
				_hall(st, col)
			"huette":
				_hut(st, col)
			"lager":
				_store(st, col)
			"acker":
				_field(st)
			"schmiede":
				_smithy(st, col)
			"kaserne":
				_barracks(st, col)
			"banner":
				_banner(st, col)
			_:
				_pen(st)
		_cache[key] = _end(st)
	return _cache[key]


## Schmiede: gemauert und dunkel, großer Schlot, offene Esse mit Amboss davor.
static func _smithy(st: SurfaceTool, col: Color) -> void:
	var dark := STONE.darkened(0.28)
	add(st, box(Vector3(3.3, 0.3, 2.9)), at(0, 0.15, 0), STONE.darkened(0.1))
	add(st, box(Vector3(2.9, 1.5, 2.3)), at(0, 1.05, -0.2), dark)
	add(st, box(Vector3(1.0, 1.0, 0.12)), at(-0.6, 0.85, 0.96), Color("#2e2622"))
	add(st, box(Vector3(0.5, 0.3, 0.1)), at(-0.6, 0.55, 1.0), Color("#f0a24a"))
	_roof(st, 1.8, 3.5, 1.2, 3.0, col, 0.0, -0.2)
	add(st, box(Vector3(0.75, 2.6, 0.75)), at(0.95, 2.1, -0.75), dark.darkened(0.12))
	add(st, box(Vector3(0.95, 0.18, 0.95)), at(0.95, 3.45, -0.75), dark)
	add(st, cyl(0.22, 0.3, 0.5, 6), at(0.9, 0.55, 1.25), BEAM)
	add(st, box(Vector3(0.6, 0.2, 0.28)), at(0.9, 0.9, 1.25), Color("#5b6068"))
	add(st, cyl(0.3, 0.26, 0.45, 8), at(-1.35, 0.52, 1.2), Color("#7b5a3c"))


## Kaserne: lange Halle hinter Palisadenpfählen, Waffenständer, Fahne in Volksfarbe.
static func _barracks(st: SurfaceTool, col: Color) -> void:
	add(st, box(Vector3(4.4, 0.3, 3.2)), at(0, 0.15, -0.3), STONE)
	add(st, box(Vector3(4.0, 1.5, 2.6)), at(0, 1.05, -0.3), WALL.darkened(0.08))
	_frame(st, 4.0, 2.6, 1.5, 0.3)
	add(st, box(Vector3(0.9, 1.2, 0.1)), at(0, 0.9, 1.01), BEAM.darkened(0.2))
	_roof(st, 1.8, 4.7, 1.3, 3.4, col, 0.0, -0.3)
	for k in 7:
		if k == 3:
			continue
		add(st, cyl(0.0, 0.13, 1.5, 5), at(-2.1 + k * 0.7, 0.75, 1.75), BEAM.lightened(0.08))
	add(st, box(Vector3(1.1, 0.08, 0.08)), at(1.5, 0.95, 1.2), BEAM)
	for k in 3:
		add(st, box(Vector3(0.05, 1.3, 0.05)), at(1.15 + k * 0.35, 0.75, 1.2, Vector3(0.12, 0, 0)), Color("#9aa0a8"))
	add(st, cyl(0.05, 0.05, 3.4, 5), at(-1.9, 2.0, -1.3), BEAM)
	add(st, box(Vector3(0.9, 0.55, 0.05)), at(-1.42, 3.35, -1.3), col)


## Sammelbanner der Wächter: Stange mit langem Wimpel in Volksfarbe.
static func _banner(st: SurfaceTool, col: Color) -> void:
	add(st, cyl(0.3, 0.38, 0.2, 6), at(0, 0.1, 0), STONE)
	add(st, cyl(0.05, 0.06, 3.6, 5), at(0, 1.9, 0), BEAM)
	add(st, box(Vector3(1.0, 0.1, 0.06)), at(0.42, 3.55, 0), BEAM)
	add(st, box(Vector3(0.8, 1.3, 0.04)), at(0.5, 2.85, 0), col)
	add(st, box(Vector3(0.8, 0.16, 0.05)), at(0.5, 2.85, 0), Color("#e7d49a"))
	add(st, ball(0.1, 5, 2), at(0, 3.75, 0), Color("#d9c27a"))


static func _frame(st: SurfaceTool, w: float, d: float, h: float, y: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add(st, box(Vector3(0.16, h, 0.16)), at(sx * w * 0.5, y + h * 0.5, sz * d * 0.5), BEAM)
	for sz in [-1.0, 1.0]:
		add(st, box(Vector3(w + 0.16, 0.14, 0.16)), at(0, y + h - 0.07, sz * d * 0.5), BEAM)


static func _hut(st: SurfaceTool, col: Color) -> void:
	add(st, box(Vector3(2.9, 0.3, 2.5)), at(0, 0.15, 0), STONE)
	add(st, box(Vector3(2.5, 1.35, 2.1)), at(0, 0.97, 0), WALL)
	_frame(st, 2.5, 2.1, 1.35, 0.3)
	add(st, box(Vector3(0.7, 1.05, 0.1)), at(-0.35, 0.83, 1.06), BEAM.darkened(0.15))
	add(st, box(Vector3(0.5, 0.45, 0.08)), at(0.65, 1.1, 1.06), Color("#f3d79a"))
	_roof(st, 1.62, 3.2, 1.5, 3.1, col)
	add(st, box(Vector3(0.4, 1.0, 0.4)), at(0.8, 2.4, -0.5), STONE.darkened(0.12))


static func _hall(st: SurfaceTool, col: Color) -> void:
	add(st, box(Vector3(5.4, 0.4, 4.2)), at(0, 0.2, 0), STONE)
	add(st, box(Vector3(1.6, 0.2, 0.9)), at(0, 0.1, 2.4), STONE.darkened(0.06))
	add(st, box(Vector3(4.8, 1.9, 3.5)), at(0, 1.35, 0), WALL)
	_frame(st, 4.8, 3.5, 1.9, 0.4)
	add(st, box(Vector3(0.16, 1.9, 0.12)), at(-1.2, 1.35, 1.76), BEAM)
	add(st, box(Vector3(0.16, 1.9, 0.12)), at(1.2, 1.35, 1.76), BEAM)
	add(st, box(Vector3(1.1, 1.5, 0.12)), at(0, 1.15, 1.77), BEAM.darkened(0.2))
	for sx in [-1.9, 1.9]:
		add(st, box(Vector3(0.55, 0.6, 0.08)), at(sx, 1.55, 1.77), Color("#f3d79a"))
	_roof(st, 2.3, 5.0, 2.1, 5.6, col)
	# Glockentürmchen mit spitzem Dach und Fahne.
	add(st, box(Vector3(1.0, 1.5, 1.0)), at(0, 4.1, 0), WALL.darkened(0.04))
	add(st, cyl(0.0, 1.0, 1.3, 4), at(0, 5.5, 0, Vector3(0, PI * 0.25, 0)), col.darkened(0.12))
	add(st, box(Vector3(0.07, 1.5, 0.07)), at(0, 6.8, 0), BEAM)
	add(st, box(Vector3(0.9, 0.5, 0.04)), at(0.48, 7.2, 0), col.lightened(0.1))
	# Vorrat neben dem Tor: Kisten und Fass.
	add(st, box(Vector3(0.7, 0.7, 0.7)), at(-2.2, 0.75, 2.2, Vector3(0, 0.3, 0)), WOOD_LIGHT)
	add(st, box(Vector3(0.55, 0.55, 0.55)), at(-2.25, 1.37, 2.15, Vector3(0, 0.7, 0)), WOOD_LIGHT.lightened(0.1))
	add(st, cyl(0.32, 0.32, 0.8, 7), at(2.2, 0.8, 2.2), Color("#8a6444"))


static func _store(st: SurfaceTool, col: Color) -> void:
	add(st, box(Vector3(3.2, 0.14, 2.8)), at(0, 0.07, 0), Color("#b9a98a"))
	for sx in [-1.4, 1.4]:
		for sz in [-1.2, 1.2]:
			add(st, box(Vector3(0.2, 2.1 if sz < 0 else 1.6, 0.2)), at(sx, 1.05 if sz < 0 else 0.8, sz), BEAM)
	add(st, box(Vector3(3.5, 0.16, 3.2)), at(0, 2.02, 0, Vector3(0.2, 0, 0)), STRAW)
	add(st, box(Vector3(3.5, 0.1, 0.3)), at(0, 1.73, 1.56, Vector3(0.2, 0, 0)), col)
	for k in 3:
		add(st, cyl(0.24, 0.24, 2.0, 6), at(-0.3 + k * 0.5, 0.38, -0.5, Vector3(PI * 0.5, 0, 0)), Color("#8a5d3a").lightened(0.06 * k))
	for k in 2:
		add(st, cyl(0.24, 0.24, 2.0, 6), at(-0.05 + k * 0.5, 0.8, -0.5, Vector3(PI * 0.5, 0, 0)), Color("#96684a"))
	add(st, box(Vector3(0.7, 0.6, 0.7)), at(-0.85, 0.44, 0.65), WOOD_LIGHT)
	add(st, ball(0.36, 5, 3), at(0.95, 0.42, 0.7, Vector3.ZERO, Vector3(1, 1.2, 1)), Color("#d8c9a2"))


static func _field(st: SurfaceTool) -> void:
	add(st, box(Vector3(4.6, 0.12, 4.0)), at(0, 0.06, 0), SOIL)
	for k in 6:
		var z := -1.6 + k * 0.64
		add(st, box(Vector3(4.2, 0.12, 0.3)), at(0, 0.16, z), SOIL.darkened(0.12))
		add(st, box(Vector3(4.1, 0.62, 0.2)), at(0, 0.5, z), Color("#dcbb66") if k % 2 == 0 else Color("#e6c777"))
	for sx in [-2.3, 2.3]:
		for sz in [-2.0, 2.0]:
			add(st, box(Vector3(0.14, 0.7, 0.14)), at(sx, 0.35, sz), BEAM)
	# Vogelscheuche.
	add(st, box(Vector3(0.1, 1.7, 0.1)), at(1.7, 0.85, -1.5), BEAM)
	add(st, box(Vector3(1.0, 0.1, 0.1)), at(1.7, 1.3, -1.5), BEAM)
	add(st, box(Vector3(0.5, 0.55, 0.2)), at(1.7, 1.15, -1.5), Color("#b9684d"))
	add(st, ball(0.2, 5, 3), at(1.7, 1.72, -1.5), STRAW)
	add(st, cyl(0.0, 0.3, 0.26, 6), at(1.7, 1.98, -1.5), STRAW.darkened(0.2))


static func _pen(st: SurfaceTool) -> void:
	add(st, cyl(2.5, 2.6, 0.1, 10), at(0, 0.05, 0), Color("#a9bf7c"))
	var n := 10
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		var p := Vector3(cos(a) * 2.4, 0, sin(a) * 2.4)
		var q := Vector3(cos(b) * 2.4, 0, sin(b) * 2.4)
		add(st, box(Vector3(0.14, 0.85, 0.14)), at(p.x, 0.42, p.z), BEAM)
		if k == 2:
			continue  # Tor
		var mid := (p + q) * 0.5
		var yaw := atan2(-(q.z - p.z), q.x - p.x)
		for y in [0.35, 0.65]:
			add(st, box(Vector3(p.distance_to(q), 0.08, 0.06)), at(mid.x, y, mid.z, Vector3(0, yaw, 0)), WOOD_LIGHT)
	sheep(st, -0.7, 0.3, 0.6)
	sheep(st, 0.8, -0.6, 2.4)
	sheep(st, 0.3, 1.1, 4.0)
	add(st, box(Vector3(1.0, 0.26, 0.4)), at(-1.0, 0.18, -1.2, Vector3(0, 0.5, 0)), WOOD_LIGHT.darkened(0.1))


## Baugerüst: Grundriss aus Steinen, vier Stangen, Querholz. r = Radius des Gebäudes.
static func scaffold(r: float) -> ArrayMesh:
	var key := "scaffold|%.2f" % r
	if not _cache.has(key):
		var st := _begin()
		var s := r * 0.72
		for k in 8:
			var a := TAU * k / 8.0
			add(st, box(Vector3(0.42, 0.2, 0.3)), at(cos(a) * s * 1.15, 0.1, sin(a) * s * 1.15, Vector3(0, -a, 0)), STONE.darkened(0.05 * (k % 3)))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				add(st, cyl(0.07, 0.09, 2.6, 5), at(sx * s, 1.3, sz * s), WOOD_LIGHT)
		for sz in [-1.0, 1.0]:
			add(st, box(Vector3(s * 2.0 + 0.3, 0.08, 0.16)), at(0, 1.7, sz * s), WOOD_LIGHT.lightened(0.1))
		add(st, box(Vector3(0.16, 0.08, s * 2.0 + 0.3)), at(-s, 2.3, 0), WOOD_LIGHT.lightened(0.1))
		_cache[key] = _end(st)
	return _cache[key]


## Flacher Ring am Boden (Zeiger auf ein Ziel, Grundriss beim Bauen).
static func ring(r: float, width: float, seg := 28) -> ArrayMesh:
	var st := _begin()
	for k in seg:
		var a := TAU * k / seg
		var b := TAU * (k + 1) / seg
		var p0 := Vector3(cos(a) * r, 0, sin(a) * r)
		var p1 := Vector3(cos(b) * r, 0, sin(b) * r)
		var q0 := Vector3(cos(a) * (r + width), 0, sin(a) * (r + width))
		var q1 := Vector3(cos(b) * (r + width), 0, sin(b) * (r + width))
		st.set_color(Color.WHITE)
		for v in [p0, q1, q0, p0, p1, q1]:
			st.add_vertex(v)
	return _end(st)


# --- Räuberlager --------------------------------------------------------------------

const CANVAS: Array = [Color("#a2968a"), Color("#8e877e"), Color("#b0a28c")]

## Räuberlager: festgetretener Boden, drei Spitzzelte aus grauem Tuch, Feuerstelle mit Steinen, Holzbank, Beutesäcke.
## Die Flamme zeichnet die Welt selbst (sie flackert).
static func camp() -> ArrayMesh:
	var st := _begin()
	add(st, cyl(4.2, 4.4, 0.06, 9), at(0, 0.02, 0), Color("#a88f6e"))
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var x := cos(a) * 2.6
		var z := sin(a) * 2.6
		add(st, cyl(0.0, 1.25, 1.9, 4), at(x, 0.95, z, Vector3(0, a, 0)), CANVAS[k])
		add(st, cyl(0.04, 0.04, 0.5, 4), at(x, 2.05, z), BEAM)
		add(st, box(Vector3(0.05, 0.9, 0.5)), at(x - cos(a) * 0.9, 0.45, z - sin(a) * 0.9, Vector3(0, a, 0)), (CANVAS[k] as Color).darkened(0.35))
	for k in 7:
		var a2 := TAU * k / 7.0
		add(st, ball(0.17, 5, 2), at(cos(a2) * 0.55, 0.08, sin(a2) * 0.55), STONE.darkened(0.1))
	for k in 3:
		add(st, cyl(0.07, 0.07, 0.8, 5), at(0, 0.12, 0, Vector3(PI * 0.5, TAU * k / 3.0, 0)), BEAM.darkened(0.25))
	add(st, cyl(0.16, 0.16, 1.4, 6), at(1.5, 0.2, -0.9, Vector3(0, 0.5, PI * 0.5)), BEAM)
	add(st, ball(0.32, 5, 3), at(-1.3, 0.25, 1.4, Vector3.ZERO, Vector3(1.0, 0.8, 1.0)), Color("#c9b48a"))
	add(st, ball(0.26, 5, 3), at(-1.0, 0.2, 1.75, Vector3.ZERO, Vector3(1.0, 0.8, 1.0)), Color("#b9a27a"))
	add(st, box(Vector3(0.55, 0.45, 0.45)), at(-1.75, 0.22, 1.0, Vector3(0, 0.3, 0)), BEAM.lightened(0.1))
	return _end(st)


## Geräumtes Lager: nur die kalte Feuerstelle und ein umgestürztes Zelt.
static func camp_ruin() -> ArrayMesh:
	var st := _begin()
	add(st, cyl(1.0, 1.1, 0.05, 8), at(0, 0.02, 0), Color("#6f655c"))
	for k in 7:
		var a2 := TAU * k / 7.0
		add(st, ball(0.17, 5, 2), at(cos(a2) * 0.55, 0.08, sin(a2) * 0.55), STONE.darkened(0.15))
	add(st, box(Vector3(1.8, 0.08, 1.3)), at(2.3, 0.05, 0.8, Vector3(0, 0.6, 0.06)), (CANVAS[0] as Color).darkened(0.15))
	return _end(st)


## Räuber: grauer Kapuzenmantel bis unters Knie, Kapuze über dem Kopf, Knüppel in der rechten Hand. Gebaut aus den
## Bausteinen der Figuren-Bibliothek (gleiches Gerüst, gleiche Posen wie die Wächter).
static func bandit() -> ArrayMesh:
	const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
	const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
	var grey := Color("#7f7a74")
	var st := N._begin()
	N._beine(st, Color("#4f4a45"), N.BOOT)
	N.teil(st, N.cyl(0.21, 0.34, 0.72, 7), at(0, 0.72, 0), grey, P.R, N.MASKE_STOFF)
	N.teil(st, N.cyl(0.2, 0.23, 0.22, 7), at(0, 1.0, 0), grey.darkened(0.08), P.R)
	N.teil(st, N.cyl(0.26, 0.27, 0.06, 7), at(0, 0.7, 0), Color("#5b4636"), P.R)
	N._arme(st, grey.darkened(0.05))
	N._kopf(st, false)
	N.teil(st, N.cyl(0.04, 0.25, 0.42, 6), at(0, 1.5, -0.04), grey.darkened(0.12), P.K)
	N.teil(st, N.box(0.42, 0.2, 0.12), at(0, 1.18, -0.16), grey.darkened(0.18), P.K)
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	var quer := Vector3(PI * 0.5, 0, 0)
	N.teil(st, N.cyl(0.05, 0.03, 0.7, 5), at(h.x, h.y, 0.3, quer), N.WOOD.darkened(0.15), P.HR)
	return N._end(st, AABB(Vector3(-1.5, -0.6, -1.5), Vector3(3.0, 3.4, 3.0)))
