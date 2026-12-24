extends RefCounted
## Aufbau-Inhalt, Biome: alle Props als einzelne Low-Poly-Meshes aus Code.
##
## Rohstoff-Props haben drei Abbaustufen: VOLL (0), HALB (1), LEER (2).
##   tree  (Wald):  Baum steht  -> gefällt: Stumpf und liegender Stamm -> nur Stumpf
##   rock  (Fels):  Felsgruppe mit Erzadern -> angebrochen mit Geröll -> Geröllrest
##   clay  (Lehm):  Lehmhügel -> halb ausgestochene Grube -> leere Grube
##   grain (Korn):  reifes Korn -> halb gemäht mit Garbe -> Stoppeln
##   schaf (Heide): volle Wolle -> halb geschoren -> geschoren
## Deko hat nur Varianten (Stufe wird übergangen).
##
## Aufruf: BiProps.mesh("tree", BiProps.VOLL, 1). Ein Material (BiMesh.material()), Vertexfarben,
## Ursprung unten in der Mitte, Blick nach +Z, 1 Einheit = etwa 1 m. Jedes Mesh höchstens 1.500 Flächen.
##
## Gestaltung: Jedes Teil trägt einen Farbverlauf von unten (dunkler) nach oben (heller) und hellt Flächen
## auf, die zum Himmel zeigen. So wirken Kronen und Felsen auch im Schatten räumlich. Bäume neigen sich
## leicht (im MultiMesh dreht jede Instanz anders, das bricht den Klon-Wald).

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

const VOLL := 0
const HALB := 1
const LEER := 2
const STUFEN := 3

## Rohstoff-Arten und ihre Zahl an Varianten.
const ROHSTOFFE := {"tree": 8, "rock": 2, "clay": 2, "grain": 2, "schaf": 2}
## Deko-Arten und ihre Zahl an Varianten. "saat" ist wachsendes Korn (Variante = Wuchsphase 0..2).
const DEKO := {"busch": 3, "blume": 3, "stein": 4, "heidekraut": 3, "gras": 2, "farn": 1, "stumpf": 1,
	"stamm": 1, "garbe": 1, "holzstapel": 1, "schlot": 1, "saat": 3}

const RINDE := Color("#6a4a33")
const RINDE_HELL := Color("#735238")
const RINDE_DUNKEL := Color("#5b4433")
const RINDE_KIEFER := Color("#a36a43")
const BIRKE := Color("#d9d2c0")
const BIRKE_BAND := Color("#5a5048")
const SCHNITT := Color("#d7b98a")
const SCHNITT_KERN := Color("#b98f5e")
const TANNE: Array = [Color("#4f6f45"), Color("#587a4b"), Color("#648853"), Color("#6f935b")]
const FICHTE: Array = [Color("#42604a"), Color("#4c6c50"), Color("#587a57"), Color("#63865d")]
const LAUB: Array = [Color("#7d9a56"), Color("#8caa62"), Color("#6f8c4c")]
const BIRKENLAUB: Array = [Color("#a3b86c"), Color("#b2c47a"), Color("#94aa60")]
## Kronen als Verlauf: [unten, oben].
const KRONE_LAUB: Array = [Color("#668647"), Color("#93ad62")]
const KRONE_BIRKE: Array = [Color("#93aa5e"), Color("#bccb80")]
const KRONE_KIEFER: Array = [Color("#4a6b4a"), Color("#74955f")]
const KRONE_EICHE: Array = [Color("#587642"), Color("#86a058")]
const KRONE_AHORN: Array = [Color("#86964f"), Color("#aab45f")]
const STEIN: Array = [Color("#96958f"), Color("#a8a6a0"), Color("#818186")]
const MOOS := Color("#7c8f5a")
const ERZ := Color("#a86c4e")
const ERZ_DUNKEL := Color("#565860")
const LEHM: Array = [Color("#ad6d57"), Color("#ba7a62"), Color("#9a5e4b"), Color("#84503f"), Color("#6f4335")]
const HALM := Color("#dcbb66")
const AEHRE := Color("#edce83")
const STOPPEL := Color("#c9a65e")
const SAATGRUEN := Color("#8fae5c")
const WOLLE := Color("#efe6d0")
const GESCHOREN := Color("#e3cdb6")
const FELL_DUNKEL := Color("#5a4a40")
const FELL_HELL := Color("#d8c6ae")
const HEIDE: Array = [Color("#96768a"), Color("#80647a"), Color("#a98c9b")]
const BLUETE: Array = [Color("#f1ead6"), Color("#e3c56a"), Color("#d99a8f")]

## Baumarten: Stammhöhe bis zur Krone, Stammradius, Gesamthöhe, Rindenfarbe, Länge des liegenden Stamms.
const BAUM: Array = [
	{"stamm": 2.0, "r": 0.22, "hoch": 6.4, "rinde": RINDE, "liegt": 3.9},         # 0 Tanne
	{"stamm": 1.9, "r": 0.27, "hoch": 5.2, "rinde": RINDE_HELL, "liegt": 3.8},    # 1 Laubbaum
	{"stamm": 3.1, "r": 0.15, "hoch": 5.9, "rinde": BIRKE, "liegt": 5.0},         # 2 Birke
	{"stamm": 0.8, "r": 0.12, "hoch": 3.0, "rinde": RINDE, "liegt": 1.7},         # 3 junge Tanne
	{"stamm": 3.6, "r": 0.2, "hoch": 6.5, "rinde": RINDE_KIEFER, "liegt": 4.8},   # 4 Kiefer
	{"stamm": 1.6, "r": 0.36, "hoch": 5.0, "rinde": RINDE_DUNKEL, "liegt": 3.4},  # 5 Eiche
	{"stamm": 1.2, "r": 0.18, "hoch": 7.2, "rinde": RINDE, "liegt": 4.6},         # 6 Fichte, schlank
	{"stamm": 1.7, "r": 0.23, "hoch": 4.7, "rinde": RINDE_HELL, "liegt": 3.5},    # 7 Ahorn, goldgrün
]

static var _cache := {}


static func ist_rohstoff(art: String) -> bool:
	return ROHSTOFFE.has(art)


static func varianten(art: String) -> int:
	return int(ROHSTOFFE.get(art, DEKO.get(art, 0)))


## Alle Arten (erst Rohstoffe, dann Deko).
static func arten() -> Array:
	return ROHSTOFFE.keys() + DEKO.keys()


## Höhe des vollen Props (für Effekte und Fallwege).
static func hoehe(art: String, variante := 0) -> float:
	match art:
		"tree":
			return BAUM[posmod(variante, BAUM.size())].hoch
		"rock":
			return 1.8
		"clay":
			return 0.75
		"grain":
			return 1.15
		"schaf":
			return 1.05
	return 1.0


## Wo der Rauch aus dem Schlot kommt (im Raum des Props).
static func schlot_muendung() -> Vector3:
	return Vector3(0.0, 2.75, -0.25)


static func mesh(art: String, stufe := VOLL, variante := 0) -> ArrayMesh:
	var n := varianten(art)
	if n == 0:
		return null
	variante = posmod(variante, n)
	stufe = clampi(stufe, VOLL, LEER) if ist_rohstoff(art) else VOLL
	var key := "%s/%d/%d" % [art, stufe, variante]
	if _cache.has(key):
		return _cache[key]
	var st := M.begin()
	match art:
		"tree":
			_tree(st, variante, stufe)
		"rock":
			_rock(st, variante, stufe)
		"clay":
			_clay(st, variante, stufe)
		"grain":
			_grain(st, variante, stufe)
		"schaf":
			_schaf(st, variante, stufe)
		"busch":
			_busch(st, variante)
		"blume":
			_blume(st, variante)
		"stein":
			_stein(st, variante)
		"heidekraut":
			_heidekraut(st, variante)
		"gras":
			_gras(st, variante)
		"farn":
			_farn(st)
		"stumpf":
			_stumpf(st, 0.24, RINDE, 0)
		"stamm":
			_stamm(st, 0.0, 2.6, 0.2, RINDE, 5)
		"garbe":
			_garbe(st, 0.0, 0.0)
		"holzstapel":
			_holzstapel(st)
		"schlot":
			_schlot(st)
		"saat":
			_saat(st, variante)
	var m := M.end(st)
	m.resource_name = key
	_cache[key] = m
	return m


# --- Werkzeug -----------------------------------------------------------------------------------

static func _mal(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0))


## Rohr ohne Deckel (spart Flächen, wo man Ober- und Unterseite nie sieht).
static func _rohr(top: float, bottom: float, h: float, seg := 5) -> CylinderMesh:
	var c := M.cyl(top, bottom, h, seg)
	c.cap_top = false
	c.cap_bottom = false
	return c


## Ein Dreieck mit eigener Farbe je Ecke; die Vorderseite zeigt von `innen` weg.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, innen: Vector3, sway := 0.0) -> void:
	if Plane(a, b, c).normal.dot((a + b + c) / 3.0 - innen) < 0.0:
		var t := b
		b = c
		c = t
		var tc := cb
		cb = cc
		cc = tc
	st.set_smooth_group(-1)
	st.set_color(ca)
	st.set_uv(Vector2(maxf(0.0, a.y) * sway, 0.0))
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(Vector2(maxf(0.0, b.y) * sway, 0.0))
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(Vector2(maxf(0.0, c.y) * sway, 0.0))
	st.add_vertex(c)


## Hängt ein Grundmesh mit Farbverlauf an: unten `unten`, oben `oben` (nach der Höhe im Teil). Flächen, die
## nach oben zeigen, werden um `licht` heller, Unterseiten dunkler. knitter und ton wie bei BiMesh.add.
static func _teil(st: SurfaceTool, mesh: Mesh, xf: Transform3D, unten: Color, oben: Color, sway := 0.0, knitter := 0.0, ton := 0.05, salz := 0, licht := 0.1) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var pts := PackedVector3Array()
	pts.resize(verts.size())
	var y0 := INF
	var y1 := -INF
	var mitte := Vector3.ZERO
	for i in verts.size():
		var v: Vector3 = verts[i]
		if knitter > 0.0:
			v += (Vector3(M.rausch(v, salz), M.rausch(v, salz + 7), M.rausch(v, salz + 13)) - Vector3(0.5, 0.5, 0.5)) * 2.0 * knitter
		v = xf * v
		pts[i] = v
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
		mitte += v
	mitte /= maxf(1.0, float(verts.size()))
	var spanne := maxf(0.001, y1 - y0)
	st.set_smooth_group(-1)
	var i := 0
	while i + 2 < idx.size():
		var a: Vector3 = pts[idx[i]]
		var b: Vector3 = pts[idx[i + 1]]
		var c: Vector3 = pts[idx[i + 2]]
		i += 3
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized()
		var m := (a + b + c) / 3.0
		if n.dot(m - mitte) < 0.0:
			n = -n
		var f := 1.0 + n.y * licht
		if ton > 0.0:
			f += (M.rausch(m, salz + 3) - 0.5) * 2.0 * ton
		st.set_color(_mal(unten.lerp(oben, clampf((m.y - y0) / spanne, 0.0, 1.0)), f))
		st.set_uv(Vector2(maxf(0.0, a.y) * sway, 0.0))
		st.add_vertex(a)
		st.set_uv(Vector2(maxf(0.0, b.y) * sway, 0.0))
		st.add_vertex(b)
		st.set_uv(Vector2(maxf(0.0, c.y) * sway, 0.0))
		st.add_vertex(c)


## Ast oder Stammstück von `von` nach `nach` (Radius unten r0, oben r1).
static func _ast(st: SurfaceTool, von: Vector3, nach: Vector3, r0: float, r1: float, c_unten: Color, c_oben: Color, sway := 0.0, seg := 4, salz := 0) -> void:
	var y := (nach - von).normalized()
	var x := y.cross(Vector3(0.31, 0.17, 0.93)).normalized()
	var xf := Transform3D(Basis(x, y, x.cross(y)), (von + nach) / 2.0)
	_teil(st, _rohr(r1, r0, von.distance_to(nach), seg), xf, c_unten, c_oben, sway, 0.0, 0.05, salz, 0.06)


## Spitzes Blatt, Halm oder Wurzelansatz: dreiseitige Pyramide ohne Boden von `fuss` nach `spitze`.
static func _spitz(st: SurfaceTool, fuss: Vector3, spitze: Vector3, r: float, c_fuss: Color, c_spitze: Color, sway := 0.0, dreh := 0.0) -> void:
	var y := (spitze - fuss).normalized()
	var x := y.cross(Vector3(0.31, 0.17, 0.93)).normalized()
	var z := x.cross(y)
	var ecken: Array = []
	for k in 3:
		var a := dreh + k * TAU / 3.0
		ecken.append(fuss + (x * cos(a) + z * sin(a)) * r)
	for k in 3:
		var f := 1.0 + (k - 1) * 0.07
		_tri(st, ecken[k], ecken[(k + 1) % 3], spitze, _mal(c_fuss, f), _mal(c_fuss, f), _mal(c_spitze, f), fuss, sway)


## Flache Scheibe (Fächer) in der XZ-Ebene von xf, Vorderseite nach +Y von xf: Schnittflächen.
static func _scheibe(st: SurfaceTool, xf: Transform3D, r: float, seg: int, c_mitte: Color, c_rand: Color, dreh := 0.0) -> void:
	var mitte := xf * Vector3.ZERO
	var innen := xf * Vector3(0, -1, 0)
	for k in seg:
		var a := dreh + k * TAU / seg
		var b := dreh + (k + 1) * TAU / seg
		var f := 1.0 + ((k % 2) * 2 - 1) * 0.03
		_tri(st, mitte, xf * Vector3(cos(a) * r, 0, sin(a) * r), xf * Vector3(cos(b) * r, 0, sin(b) * r), c_mitte, _mal(c_rand, f), _mal(c_rand, f), innen)


# --- Bäume --------------------------------------------------------------------------------------

## Tannenschürze: Spitze, Schulterring und ein gezackter Saum, dessen lange Zweige leicht durchhängen.
## Die Zweigspitzen sind heller, die Kehlen dunkler.
static func _schuerze(st: SurfaceTool, B: Transform3D, mitte: Vector3, r: float, h: float, zacken: int, dreh: float, c: Color, sway: float, salz: int, haenge := 0.14) -> void:
	var spitze := B * (mitte + Vector3((M.rausch(Vector3(salz, 1, 0), 31) - 0.5) * 0.16 * r, h, (M.rausch(Vector3(salz, 2, 0), 32) - 0.5) * 0.16 * r))
	var innen := B * (mitte - Vector3(0, h, 0))
	var schulter: Array = []
	var lang: Array = []
	var kurz: Array = []
	for k in zacken:
		var a := dreh + k * TAU / zacken
		var j := 0.84 + 0.32 * M.rausch(Vector3(k, salz, 4), 21)
		schulter.append(B * (mitte + Vector3(cos(a) * r * 0.5, h * 0.46, sin(a) * r * 0.5)))
		lang.append(B * (mitte + Vector3(cos(a) * r * j, -haenge * h * j, sin(a) * r * j)))
		var a2 := a + PI / zacken
		kurz.append(B * (mitte + Vector3(cos(a2) * r * 0.66, h * 0.07, sin(a2) * r * 0.66)))
	var tief := _mal(c, 0.84)
	var hell := _mal(c, 1.13)
	for k in zacken:
		var n := (k + 1) % zacken
		var f := 1.0 + (M.rausch(Vector3(k, salz, 6), 22) - 0.5) * 0.12
		_tri(st, spitze, schulter[k], schulter[n], _mal(c, f * 1.04), _mal(c, f), _mal(c, f), innen, sway)
		_tri(st, schulter[k], lang[k], kurz[k], _mal(c, f), _mal(hell, f), _mal(tief, f), innen, sway)
		_tri(st, schulter[k], kurz[k], schulter[n], _mal(c, f * 0.97), _mal(tief, f), _mal(c, f * 0.97), innen, sway)
		_tri(st, schulter[n], kurz[k], lang[n], _mal(c, f * 0.94), _mal(tief, f), _mal(hell, f * 0.97), innen, sway)


## Nadelbaum aus gestaffelten Schürzen. r0: Radius der untersten Schürze, ab: Höhe ihres Saums.
static func _nadelbaum(st: SurfaceTool, B: Transform3D, b: Dictionary, stufen: int, r0: float, ab: float, farben: Array, zacken: int, salz: int, haenge := 0.14) -> void:
	var sway := 0.028
	var tr: float = b.r
	var hoch: float = b.hoch
	_teil(st, _rohr(tr * 0.5, tr * 1.15, ab + hoch * 0.2, 5), B * M.at(0, (ab + hoch * 0.2) / 2.0, 0), _mal(b.rinde, 0.86), b.rinde, sway, 0.0, 0.05, salz, 0.05)
	var hs: Array = []
	var summe := 0.0
	for k in stufen:
		var t := float(k) / maxf(1.0, stufen - 1.0)
		hs.append(lerpf(1.0, 0.66, t))
		summe += hs[k] * (0.54 if k < stufen - 1 else 1.0)
	var skal := (hoch - ab) / summe
	var y := ab
	for k in stufen:
		var t := float(k) / maxf(1.0, stufen - 1.0)
		var h: float = hs[k] * skal
		var r := r0 * lerpf(1.0, 0.3, pow(t, 0.9))
		var c: Color = farben[mini(farben.size() - 1, int(t * farben.size()))]
		var versatz := Vector3(M.rausch(Vector3(k, salz, 8), 23) - 0.5, 0, M.rausch(Vector3(k, salz, 9), 24) - 0.5) * 0.14 * r
		_schuerze(st, B, Vector3(versatz.x, y, versatz.z), r, h, zacken if k < stufen - 1 else maxi(4, zacken - 1), k * 0.83 + salz, c, sway, salz * 11 + k, haenge)
		y += h * 0.54


## Laubkrone aus Ballen. Jeder Eintrag: [x, y, z, Radius, Höhenfaktor, Segmente, Ringe]. Jeder Ballen hat unten
## die dunkle, oben die helle Farbe und ist insgesamt leicht anders getönt.
static func _krone(st: SurfaceTool, B: Transform3D, ballen: Array, farben: Array, sway: float, salz: int) -> void:
	for k in ballen.size():
		var e: Array = ballen[k]
		var r: float = e[3]
		var drift := 1.0 + (M.rausch(Vector3(k, salz, 5), 41) - 0.5) * 0.14
		var xf := B * M.at(e[0], e[1], e[2], Vector3(0, k * 1.3 + salz, 0), Vector3(1.0, e[4], 1.0))
		_teil(st, M.ball(r, e[5], e[6]), xf, _mal(farben[0], drift), _mal(farben[1], drift), sway, r * 0.13, 0.05, salz * 7 + k, 0.15)


static func _tree(st: SurfaceTool, v: int, stufe: int) -> void:
	var b: Dictionary = BAUM[v]
	var th: float = b.stamm
	var tr: float = b.r
	var rinde: Color = b.rinde
	if stufe != VOLL:
		_stumpf(st, tr, rinde if v != 4 else RINDE_DUNKEL, v)
		if stufe == HALB:
			_stamm(st, 0.55, b.liegt, tr * 0.92, rinde if v != 4 else RINDE_DUNKEL.lerp(RINDE_KIEFER, 0.45), v)
			if v == 2:
				for k in 3:
					M.add(st, _rohr(tr * 0.93, tr * 0.93, 0.07, 5), M.at(1.3 + k * 1.1, tr * 0.92, 0, Vector3(0, 0, -PI / 2)), BIRKE_BAND, 0.0, 0.0, 0.0)
		return
	var sway := 0.028
	var dunkel := _mal(rinde, 0.84)
	match v:
		0:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.025, 0, -0.03)), b, 5, 1.62, th * 0.78, TANNE, 6, 0)
		3:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(-0.04, 0, 0.03)), b, 4, 0.78, th * 0.7, TANNE.slice(1), 5, 3)
		6:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.02, 0, 0.035)), b, 7, 1.12, th, FICHTE, 5, 6, 0.3)
		1:
			var B := M.at(0, 0, 0, Vector3(0.03, 0, 0.04))
			_teil(st, _rohr(tr * 0.62, tr * 1.2, th + 0.7, 6), B * M.at(0, (th + 0.7) / 2.0, 0), dunkel, rinde, sway, 0.0, 0.05, 1, 0.05)
			_ast(st, B * Vector3(0.05, th + 0.1, 0), B * Vector3(0.75, th + 1.2, 0.25), 0.12, 0.05, rinde, rinde, sway)
			_ast(st, B * Vector3(-0.05, th - 0.05, 0), B * Vector3(-0.7, th + 1.0, -0.35), 0.11, 0.05, rinde, rinde, sway)
			_krone(st, B, [
				[0.0, th + 1.45, 0.0, 1.4, 0.9, 7, 4],
				[0.95, th + 1.9, 0.3, 0.95, 0.95, 6, 3],
				[-0.9, th + 1.65, -0.45, 0.92, 0.9, 6, 3],
				[0.15, th + 0.95, 0.98, 0.72, 0.9, 6, 3],
				[-0.3, th + 2.5, 0.15, 0.8, 0.9, 6, 3],
				[0.45, th + 0.9, -0.9, 0.62, 0.9, 5, 3],
			], KRONE_LAUB, sway, 1)
		2:
			var B2 := M.at(0, 0, 0, Vector3(-0.03, 0, 0.04))
			var l := th + 2.0
			_teil(st, _rohr(tr * 0.4, tr * 1.05, l, 5), B2 * M.at(0, l / 2.0, 0), BIRKE, _mal(BIRKE, 1.05), sway, 0.0, 0.03, 2, 0.03)
			M.add(st, _rohr(tr * 1.02, tr * 1.3, 0.34, 5), B2 * M.at(0, 0.17, 0), BIRKE_BAND, 0.0, 0.01, 0.06, 2)
			for k in 5:
				var yb := 0.62 + k * 0.62 + (k % 2) * 0.12
				var rb: float = lerpf(tr * 1.05, tr * 0.4, yb / l) + 0.006
				M.add(st, _rohr(rb, rb, 0.05 + (k % 3) * 0.025, 5), B2 * M.at(0, yb, 0, Vector3(0.0, k * 0.9, (k % 2) * 0.08 - 0.04)), BIRKE_BAND, sway, 0.0, 0.0)
			_krone(st, B2, [
				[0.1, th + 1.0, 0.0, 0.9, 1.2, 6, 3],
				[-0.5, th + 1.9, 0.2, 0.68, 1.1, 5, 3],
				[0.5, th + 0.25, -0.3, 0.58, 1.15, 5, 3],
				[-0.5, th + 0.3, 0.45, 0.5, 1.2, 5, 3],
				[0.35, th + 2.1, -0.15, 0.5, 1.1, 5, 3],
				[0.6, th + 1.1, 0.5, 0.46, 1.2, 5, 3],
				[-0.25, th - 0.35, -0.4, 0.36, 1.3, 5, 2],
			], KRONE_BIRKE, sway, 2)
		4:
			# Kiefer: hoher, leicht geknickter Stamm, oben rostwarm, flache Schirme als Krone.
			var B4 := M.at(0, 0, 0, Vector3(0.0, 0, 0.04))
			_teil(st, _rohr(tr * 0.82, tr * 1.2, 2.3, 5), B4 * M.at(0, 1.15, 0), _mal(RINDE_DUNKEL, 0.9), RINDE_DUNKEL, sway, 0.0, 0.06, 4, 0.05)
			_ast(st, B4 * Vector3(0, 2.25, 0), B4 * Vector3(0.36, 5.0, 0.05), tr * 0.82, tr * 0.42, RINDE_DUNKEL.lerp(RINDE_KIEFER, 0.6), RINDE_KIEFER, sway, 5, 4)
			_ast(st, B4 * Vector3(0.2, 3.45, 0.02), B4 * Vector3(1.15, 3.95, 0.35), 0.08, 0.04, RINDE_KIEFER, RINDE_KIEFER, sway)
			_ast(st, B4 * Vector3(0.1, 2.9, 0), B4 * Vector3(-0.5, 3.15, -0.2), 0.05, 0.02, RINDE_DUNKEL, RINDE_DUNKEL, sway)
			_krone(st, B4, [
				[0.4, 5.35, 0.0, 1.35, 0.5, 7, 3],
				[-0.55, 4.8, 0.45, 0.95, 0.5, 6, 3],
				[1.05, 4.7, -0.5, 0.85, 0.5, 6, 3],
				[0.3, 6.0, 0.1, 0.78, 0.62, 6, 3],
				[1.3, 4.05, 0.4, 0.55, 0.55, 5, 2],
			], KRONE_KIEFER, sway, 4)
		5:
			# Eiche: dicker, kurzer Stamm mit Wurzelanlauf, drei Äste, breite Krone.
			var B5 := M.at(0, 0, 0, Vector3(-0.02, 0, -0.03))
			_teil(st, _rohr(tr * 0.72, tr * 1.05, th + 0.5, 6), B5 * M.at(0, (th + 0.5) / 2.0, 0), dunkel, rinde, sway, 0.0, 0.06, 5, 0.05)
			for k in 4:
				var a := k * TAU / 4.0 + 0.6
				_spitz(st, Vector3(cos(a) * tr * 0.62, 0.3, sin(a) * tr * 0.62), Vector3(cos(a) * tr * 1.8, 0.0, sin(a) * tr * 1.8), tr * 0.6, rinde, dunkel)
			_ast(st, B5 * Vector3(0.1, th + 0.2, 0), B5 * Vector3(1.15, th + 1.15, 0.25), 0.16, 0.07, rinde, rinde, sway)
			_ast(st, B5 * Vector3(-0.1, th + 0.1, 0), B5 * Vector3(-1.1, th + 1.2, -0.2), 0.15, 0.07, rinde, rinde, sway)
			_ast(st, B5 * Vector3(0, th + 0.2, 0.1), B5 * Vector3(0.15, th + 1.0, 1.0), 0.13, 0.06, rinde, rinde, sway)
			_krone(st, B5, [
				[0.0, th + 1.55, 0.0, 1.5, 0.8, 7, 4],
				[1.4, th + 1.25, 0.3, 1.0, 0.82, 6, 3],
				[-1.35, th + 1.35, -0.2, 1.05, 0.82, 6, 3],
				[0.2, th + 1.1, 1.25, 0.9, 0.82, 6, 3],
				[-0.1, th + 1.2, -1.3, 0.92, 0.82, 6, 3],
				[0.35, th + 2.5, -0.1, 0.98, 0.8, 6, 3],
			], KRONE_EICHE, sway, 5)
		7:
			# Ahorn: runde, goldgrüne Kuppel mit einem Kranz kleiner Ballen.
			var B7 := M.at(0, 0, 0, Vector3(0.04, 0, -0.02))
			_teil(st, _rohr(tr * 0.6, tr * 1.15, th + 0.6, 5), B7 * M.at(0, (th + 0.6) / 2.0, 0), dunkel, rinde, sway, 0.0, 0.05, 7, 0.05)
			_ast(st, B7 * Vector3(0, th, 0), B7 * Vector3(0.7, th + 0.9, -0.3), 0.1, 0.04, rinde, rinde, sway)
			_krone(st, B7, [
				[0.0, th + 1.6, 0.0, 1.3, 1.0, 7, 4],
				[0.95, th + 1.0, 0.25, 0.7, 0.9, 6, 3],
				[-0.85, th + 1.05, 0.4, 0.72, 0.9, 6, 3],
				[-0.3, th + 0.95, -0.9, 0.68, 0.9, 5, 3],
				[0.55, th + 1.05, -0.8, 0.6, 0.9, 5, 3],
				[0.1, th + 0.85, 0.95, 0.56, 0.9, 5, 3],
			], KRONE_AHORN, sway, 7)


## Baumstumpf: heller Schnitt mit dunklerem Kern, Wurzelansätze und ein paar Späne.
static func _stumpf(st: SurfaceTool, r: float, rinde: Color, salz: int) -> void:
	_teil(st, _rohr(r, r * 1.38, 0.38, 6), M.at(0, 0.19, 0), _mal(rinde, 0.82), rinde, 0.0, 0.02, 0.06, salz, 0.04)
	var oben := M.at(0, 0.385, 0, Vector3(0.06, salz, 0.05))
	_scheibe(st, oben, r * 1.0, 6, SCHNITT_KERN, SCHNITT, salz)
	for k in 4:
		var a := k * TAU / 4.0 + 0.5 + salz
		_spitz(st, Vector3(cos(a) * r * 0.8, 0.17, sin(a) * r * 0.8), Vector3(cos(a) * r * 1.95, 0.0, sin(a) * r * 1.95), r * 0.62, rinde, _mal(rinde, 0.8))
	for k in 4:
		var a2 := k * 1.7 + 0.9 + salz
		var p := Vector3(cos(a2) * (r + 0.42), 0.015, sin(a2) * (r + 0.42))
		var d := Vector3(cos(a2 * 2.0), 0, sin(a2 * 2.0)) * 0.07
		M.tri_oben(st, p - d, p + d, p + Vector3(d.z, 0.0, -d.x) * 0.6, SCHNITT)


## Liegender Stamm längs +X, ab x0, dünnes Ende vorn; mit Schnittflächen und Aststummeln.
static func _stamm(st: SurfaceTool, x0: float, l: float, r: float, rinde: Color, salz: int) -> void:
	var quer := Vector3(0, 0, -PI / 2)
	_teil(st, _rohr(r * 0.62, r, l, 6), M.at(x0 + l / 2.0, r, 0, quer), _mal(rinde, 0.84), _mal(rinde, 1.04), 0.0, 0.015, 0.06, salz, 0.08)
	_scheibe(st, M.at(x0, r, 0, Vector3(0, 0, PI / 2)), r, 6, SCHNITT_KERN, SCHNITT, salz)
	_scheibe(st, M.at(x0 + l, r, 0, quer), r * 0.62, 6, SCHNITT_KERN, SCHNITT, salz)
	for k in 3:
		var x := x0 + l * (0.35 + k * 0.2)
		var seite := 1.0 if k % 2 == 0 else -1.0
		_ast(st, Vector3(x, r * 1.2, seite * r * 0.5), Vector3(x + 0.09, r * 1.9, seite * (r * 0.5 + 0.2)), 0.05, 0.03, rinde, rinde)


# --- Fels und Erz -------------------------------------------------------------------------------

## Kantiger Felsbrocken: eine Kugel, von der zufällige Ebenen Stücke abschlagen (ebene Bruchflächen).
## Unten dunkler, oben heller. ader = {"n": Richtung, "d": Lage -1..1, "w": halbe Breite, "c": Farbe} zieht ein
## Erzband quer durch den Stein. moos: Anteil der Flächen, die oben Moos tragen.
static func _fels(st: SurfaceTool, r: float, pos: Vector3, rot: Vector3, scale: Vector3, col: Color, salz: int, schnitte := 3, seg := 6, rings := 3, ader := {}, moos := 0.0) -> void:
	var arrays := M.ball(1.0, seg, rings).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ebenen: Array = []
	for k in schnitte:
		var d := Vector3(M.rausch(Vector3(k, salz, 0), 51) - 0.5, M.rausch(Vector3(k, salz, 1), 52) * 0.9 - 0.2, M.rausch(Vector3(k, salz, 2), 53) - 0.5)
		if d.length() < 0.05:
			d = Vector3(0.6, 0.6, 0.3)
		ebenen.append([d.normalized(), 0.52 + 0.3 * M.rausch(Vector3(k, salz, 3), 54)])
	var xf := M.at(pos.x, pos.y, pos.z, rot, scale * r)
	var lokal := PackedVector3Array()
	var welt := PackedVector3Array()
	lokal.resize(verts.size())
	welt.resize(verts.size())
	var y0 := INF
	var y1 := -INF
	var mitte := Vector3.ZERO
	for i in verts.size():
		var v: Vector3 = verts[i]
		v += (Vector3(M.rausch(v, salz), M.rausch(v, salz + 7), M.rausch(v, salz + 13)) - Vector3(0.5, 0.5, 0.5)) * (0.2 if seg > 4 else 0.1)
		for e in ebenen:
			var ueber: float = v.dot(e[0]) - float(e[1])
			if ueber > 0.0:
				v -= e[0] * ueber
		lokal[i] = v
		var w := xf * v
		w.y = maxf(w.y, -0.08)
		welt[i] = w
		y0 = minf(y0, w.y)
		y1 = maxf(y1, w.y)
		mitte += w
	mitte /= maxf(1.0, float(verts.size()))
	var spanne := maxf(0.001, y1 - y0)
	var unten := _mal(col, 0.84)
	var oben := col
	var hat_ader := not ader.is_empty()
	st.set_smooth_group(-1)
	var i := 0
	while i + 2 < idx.size():
		var a: Vector3 = welt[idx[i]]
		var b: Vector3 = welt[idx[i + 1]]
		var c: Vector3 = welt[idx[i + 2]]
		var ml: Vector3 = (lokal[idx[i]] + lokal[idx[i + 1]] + lokal[idx[i + 2]]) / 3.0
		i += 3
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized()
		var m := (a + b + c) / 3.0
		if n.dot(m - mitte) < 0.0:
			n = -n
		var f := 1.0 + n.y * 0.08 + (M.rausch(m, salz + 3) - 0.5) * 0.08
		var farbe := unten.lerp(oben, clampf((m.y - y0) / spanne, 0.0, 1.0))
		if hat_ader and absf(ml.dot(ader.n) - float(ader.d)) < float(ader.w):
			farbe = ader.c
			f = 1.0 + n.y * 0.08 + (M.rausch(m, salz + 5) - 0.5) * 0.12
		elif moos > 0.0 and n.y > 0.55 and M.rausch(m, salz + 9) < moos:
			farbe = farbe.lerp(MOOS, 0.55)
		st.set_color(_mal(farbe, f))
		st.set_uv(Vector2.ZERO)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


static func _ader(richtung: Vector3, lage: float, breite: float, col: Color) -> Dictionary:
	return {"n": richtung.normalized(), "d": lage, "w": breite, "c": col}


## Loses Geröll im Kreis; jeder `erz`-te Brocken ist ein Erzstück.
static func _geroell(st: SurfaceTool, n: int, radius: float, salz: int, erz := 0, erzfarbe := ERZ) -> void:
	for k in n:
		var a := k * 2.4 + salz * 1.3
		var d := radius * (0.4 + 0.6 * M.rausch(Vector3(k, salz, 1), 5))
		var r := 0.13 + 0.15 * M.rausch(Vector3(k, salz, 2), 6)
		var col: Color = erzfarbe if (erz > 0 and k % erz == 1) else STEIN[k % 3]
		_fels(st, r, Vector3(cos(a) * d, r * 0.5, sin(a) * d), Vector3(a, a * 0.7, 0), Vector3(1.2, 0.8, 1.0), col, salz + k, 1, 5, 2)


static func _rock(st: SurfaceTool, v: int, stufe: int) -> void:
	var s := v * 20
	var erz_a := ERZ if v == 0 else ERZ_DUNKEL
	var erz_b := ERZ_DUNKEL if v == 0 else ERZ
	match stufe:
		VOLL:
			if v == 0:
				# Breite Gruppe: ein Hauptblock, drei Begleiter, ein Aufsatz.
				_fels(st, 1.0, Vector3(0, 0.72, 0), Vector3(0.1, 0.4, 0.05), Vector3(1.18, 1.02, 1.0), STEIN[0], s + 1, 4, 7, 4, _ader(Vector3(0.45, 0.75, 0.5), 0.12, 0.17, erz_a), 0.25)
				_fels(st, 0.8, Vector3(1.08, 0.5, 0.38), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.92, 0.95), STEIN[1], s + 2, 3, 6, 3, _ader(Vector3(-0.3, 0.8, 0.5), -0.05, 0.14, erz_b))
				_fels(st, 0.68, Vector3(-1.02, 0.4, 0.48), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.85, 1.0), STEIN[2], s + 3, 3, 6, 3, _ader(Vector3(0.6, 0.5, -0.4), 0.2, 0.15, erz_a))
				_fels(st, 0.6, Vector3(-0.28, 0.32, -0.95), Vector3(0.1, 0.8, 0.2), Vector3(1.2, 0.8, 1.0), STEIN[1], s + 4, 3, 5, 3, {}, 0.3)
				_fels(st, 0.44, Vector3(0.28, 1.5, -0.12), Vector3(0.5, 0.3, 0.2), Vector3(1.05, 0.8, 0.95), STEIN[1], s + 5, 3, 5, 3)
			else:
				# Aufragende Platten: zwei schräge Schollen lehnen aneinander.
				_fels(st, 1.0, Vector3(-0.2, 0.85, 0), Vector3(0.0, 0.7, 0.22), Vector3(0.82, 1.25, 1.05), STEIN[2], s + 1, 4, 7, 4, _ader(Vector3(0.75, 0.45, 0.3), 0.1, 0.16, erz_a))
				_fels(st, 0.85, Vector3(0.8, 0.62, 0.2), Vector3(0.0, 0.3, -0.3), Vector3(0.85, 1.1, 1.0), STEIN[0], s + 2, 4, 6, 3, _ader(Vector3(0.7, 0.55, -0.2), -0.1, 0.15, erz_a), 0.2)
				_fels(st, 0.66, Vector3(-1.05, 0.38, 0.55), Vector3(0.2, 1.4, 0), Vector3(1.15, 0.8, 1.0), STEIN[1], s + 3, 3, 6, 3, _ader(Vector3(0.2, 0.8, 0.6), 0.15, 0.14, erz_b))
				_fels(st, 0.58, Vector3(0.35, 0.3, -0.95), Vector3(0.1, 0.5, 0.2), Vector3(1.2, 0.8, 1.0), STEIN[1], s + 4, 3, 5, 3)
				_fels(st, 0.5, Vector3(0.9, 0.28, 0.95), Vector3(0.4, 0.2, 0.1), Vector3(1.1, 0.75, 1.0), STEIN[2], s + 5, 3, 5, 3, {}, 0.3)
			# Erzbrocken am Fuß zeigen die Farbe des Erzes klar.
			_fels(st, 0.22, Vector3(0.38, 0.13, 1.18), Vector3(0.3, 0.2, 0), Vector3(1.2, 0.8, 1.0), erz_a, s + 6, 2, 4, 2)
			_fels(st, 0.17, Vector3(-0.5, 0.1, 1.22), Vector3(0.1, 1.2, 0.3), Vector3(1.1, 0.8, 1.0), erz_a, s + 7, 2, 4, 2)
			_fels(st, 0.19, Vector3(1.5, 0.11, 0.95), Vector3(0.2, 0.9, 0.3), Vector3(1.1, 0.8, 1.0), erz_b, s + 8, 2, 4, 2)
			_geroell(st, 4, 1.95, s)
		HALB:
			# Angebrochen: der Hauptblock ist halb weg, das Erzband liegt offen, viel Geröll.
			_fels(st, 0.82, Vector3(-0.15, 0.45, -0.1), Vector3(0.2, 0.4 + v, 0.1), Vector3(1.15, 0.9, 1.0), STEIN[0], s + 1, 5, 7, 4, _ader(Vector3(0.45, 0.75, 0.5), 0.1, 0.22, erz_a))
			_fels(st, 0.55, Vector3(0.82, 0.3, 0.4), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.85, 1.0), STEIN[1], s + 2, 3, 6, 3, _ader(Vector3(-0.3, 0.8, 0.5), 0.0, 0.16, erz_b))
			_fels(st, 0.45, Vector3(-0.92, 0.25, 0.5), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.8, 1.0), STEIN[2], s + 3, 3, 5, 3)
			_geroell(st, 9, 1.8, s, 3, erz_a)
		LEER:
			_fels(st, 1.1, Vector3(0, 0.0, 0), Vector3(0, s, 0), Vector3(1.1, 0.06, 1.0), _mal(STEIN[2], 0.94), s, 0, 7, 2)
			_geroell(st, 9, 1.45, s + 3, 4, erz_a)


## Lesestein: 0 einzeln, 1 zwei, 2 drei, 3 bemooster Findling.
static func _stein(st: SurfaceTool, v: int) -> void:
	if v == 3:
		_fels(st, 0.42, Vector3(0, 0.24, 0), Vector3(0.2, 0.7, 0), Vector3(1.2, 0.8, 1.0), STEIN[0], 69, 3, 6, 3, {}, 0.7)
		_fels(st, 0.15, Vector3(0.48, 0.08, 0.2), Vector3(1, 0.4, 0), Vector3(1.1, 0.75, 1.0), STEIN[2], 70, 2, 4, 2)
		return
	_fels(st, 0.26, Vector3(0, 0.14, 0), Vector3(v, v * 2.0, 0), Vector3(1.25, 0.75, 1.0), STEIN[v % 3], 60 + v, 3, 5, 3)
	if v >= 1:
		_fels(st, 0.15, Vector3(0.33, 0.08, 0.14), Vector3(1, v, 0), Vector3(1.1, 0.75, 1.0), STEIN[(v + 1) % 3], 63 + v, 2, 4, 2)
	if v == 2:
		_fels(st, 0.38, Vector3(-0.42, 0.2, -0.1), Vector3(0.4, 1, 0.2), Vector3(1.0, 0.8, 1.15), STEIN[1], 66, 3, 5, 3, {}, 0.2)


# --- Lehm ---------------------------------------------------------------------------------------

## Ringwall mit Mulde: außen Hang (r_aussen am Boden bis r_kamm in Höhe h), innen Hang hinab zum Grubenboden.
static func _grube(st: SurfaceTool, r_aussen: float, r_kamm: float, r_innen: float, h: float, boden_y: float, seg: int, salz: int, c_hang: Color, c_innen: Color, c_boden: Color) -> void:
	var aussen: Array = []
	var kamm: Array = []
	var innen: Array = []
	for k in seg:
		var a := k * TAU / seg + salz * 0.37
		var j := 0.82 + 0.36 * M.rausch(Vector3(k, salz, 0), 11)
		var jh := 0.8 + 0.4 * M.rausch(Vector3(k, salz, 1), 12)
		var dir := Vector3(cos(a), 0, sin(a))
		aussen.append(dir * r_aussen * j)
		kamm.append(dir * r_kamm * (0.9 + 0.2 * j) + Vector3(0, h * jh, 0))
		innen.append(dir * r_innen * (0.9 + 0.2 * j) + Vector3(0, boden_y, 0))
	var mitte := Vector3(0, boden_y, 0)
	for k in seg:
		var n := (k + 1) % seg
		var f := 1.0 + (M.rausch(Vector3(k, salz, 2), 13) - 0.5) * 0.14
		var ch := M.heller(c_hang, f - 1.0)
		var ci := M.heller(c_innen, f - 1.0)
		M.tri_oben(st, aussen[k], aussen[n], kamm[k], ch)
		M.tri_oben(st, aussen[n], kamm[n], kamm[k], M.heller(ch, 0.05))
		M.tri_oben(st, kamm[k], kamm[n], innen[k], ci)
		M.tri_oben(st, kamm[n], innen[n], innen[k], M.heller(ci, -0.05))
		M.tri_oben(st, innen[k], innen[n], mitte, M.heller(c_boden, (f - 1.0) * 0.6))


static func _klumpen(st: SurfaceTool, n: int, radius: float, salz: int) -> void:
	for k in n:
		var a := k * 2.1 + salz * 0.9 + 0.4
		var r := 0.14 + 0.1 * M.rausch(Vector3(k, salz, 3), 14)
		M.add(st, M.ball(r, 4, 2), M.at(cos(a) * radius, r * 0.6, sin(a) * radius, Vector3(a, 0, a * 0.5), Vector3(1.2, 0.8, 1.0)), LEHM[k % 3], 0.0, r * 0.25, 0.07, salz + k)


static func _clay(st: SurfaceTool, v: int, stufe: int) -> void:
	var s := v * 9 + 2
	var g := 1.0 if v == 0 else 0.86
	match stufe:
		VOLL:
			_grube(st, 1.85 * g, 1.0 * g, 0.7 * g, 0.75, 0.55, 8, s, LEHM[0], LEHM[1], LEHM[2])
			_klumpen(st, 5, 1.95 * g, s)
		HALB:
			_grube(st, 1.85 * g, 1.3 * g, 1.0 * g, 0.48, 0.14, 8, s, LEHM[0], LEHM[2], LEHM[3])
			_klumpen(st, 3, 1.95 * g, s)
		LEER:
			_grube(st, 1.8 * g, 1.5 * g, 1.2 * g, 0.17, 0.03, 8, s, LEHM[2], LEHM[3], LEHM[4])
			_klumpen(st, 1, 1.9 * g, s)
			for k in 3:
				M.add(st, M.box(Vector3(0.7 * g, 0.012, 0.04)), M.at(-0.2 + k * 0.25, 0.042, -0.3 + k * 0.3, Vector3(0, k * 1.1 + v, 0)), M.heller(LEHM[4], -0.18), 0.0, 0.0, 0.0)


# --- Korn ---------------------------------------------------------------------------------------

## Feste Plätze der Halme eines Büschels (x, z, Zufall).
static func _plaetze(n: int, radius: float, salz: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 + salz * 97
	var out: Array = []
	for k in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * radius
		out.append(Vector3(cos(a) * d, rng.randf(), sin(a) * d))
	return out


static func _halm(st: SurfaceTool, x: float, z: float, zufall: float, h: float, c_halm: Color, c_aehre: Color, aehre: float) -> void:
	var neig := Vector3((zufall - 0.5) * 0.3, zufall * TAU, (0.5 - zufall) * 0.24)
	var sway := 0.2
	M.add(st, M.cyl(0.012, 0.03, h, 3), M.at(x, h / 2.0, z, neig), c_halm, sway, 0.0, 0.06)
	if aehre > 0.0:
		M.add(st, M.ball(0.062 * aehre, 4, 2), M.at(x + neig.z * -h * 0.5, h + 0.07 * aehre, z + neig.x * h * 0.5, neig, Vector3(1, 2.5, 1)), c_aehre, sway, 0.0, 0.06)


static func _stoppel(st: SurfaceTool, x: float, z: float, zufall: float) -> void:
	M.add(st, M.cyl(0.02, 0.032, 0.11 + zufall * 0.05, 3), M.at(x, 0.06, z, Vector3(0, zufall * TAU, 0)), STOPPEL, 0.0, 0.0, 0.08)


## Garbe: gebundenes Bündel, steht.
static func _garbe(st: SurfaceTool, x: float, z: float) -> void:
	M.add(st, M.cyl(0.2, 0.3, 0.75, 6), M.at(x, 0.375, z), HALM, 0.0, 0.03, 0.07, 3)
	M.add(st, M.cyl(0.31, 0.2, 0.3, 6), M.at(x, 0.88, z), AEHRE, 0.0, 0.04, 0.07, 4)
	M.add(st, M.cyl(0.215, 0.215, 0.06, 6), M.at(x, 0.66, z), Color("#a47a50"), 0.0, 0.0, 0.03)


static func _grain(st: SurfaceTool, v: int, stufe: int) -> void:
	var pl := _plaetze(24, 0.85, v)
	for p in pl:
		var gemaeht: bool = stufe == LEER or (stufe == HALB and p.x > -0.05)
		if gemaeht:
			_stoppel(st, p.x, p.z, p.y)
		else:
			_halm(st, p.x, p.z, p.y, 0.92 + p.y * 0.22, M.heller(HALM, (p.y - 0.5) * 0.1), AEHRE, 1.0)
	if stufe == HALB:
		_garbe(st, 0.5, 0.15)


## Wachsendes Korn: 0 Keimling, 1 halbhoch und grün, 2 fast reif.
static func _saat(st: SurfaceTool, phase: int) -> void:
	var pl := _plaetze(24, 0.85, 0)
	var h: float = [0.2, 0.55, 0.88][phase]
	var c: Color = [SAATGRUEN, SAATGRUEN.lerp(HALM, 0.25), SAATGRUEN.lerp(HALM, 0.65)][phase]
	for p in pl:
		_halm(st, p.x, p.z, p.y, h * (0.85 + p.y * 0.3), c, c.lerp(AEHRE, 0.5), [0.0, 0.0, 0.8][phase])


# --- Schaf --------------------------------------------------------------------------------------

static func _schaf(st: SurfaceTool, v: int, stufe: int) -> void:
	var fell := FELL_DUNKEL if v == 0 else FELL_HELL
	var bein := Color("#4b3d34") if v == 0 else Color("#bfae98")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			M.add(st, M.cyl(0.045, 0.04, 0.42, 4), M.at(sx * 0.19, 0.21, sz * 0.3), bein, 0.0, 0.0, 0.04)
	# Rumpf: geschoren schlank, mit Wolle rund.
	if stufe != VOLL:
		M.add(st, M.ball(0.33, 6, 3), M.at(0, 0.6, 0, Vector3.ZERO, Vector3(0.82, 0.8, 1.45)), GESCHOREN, 0.0, 0.015, 0.04, v)
	if stufe == VOLL:
		M.add(st, M.ball(0.45, 6, 3), M.at(0, 0.66, -0.02, Vector3.ZERO, Vector3(0.88, 0.84, 1.22)), WOLLE, 0.0, 0.06, 0.06, v + 1)
		M.add(st, M.ball(0.15, 5, 2), M.at(0, 1.0, 0.5), WOLLE, 0.0, 0.03, 0.05, v + 2)
	elif stufe == HALB:
		M.add(st, M.ball(0.42, 6, 3), M.at(0, 0.66, -0.24, Vector3.ZERO, Vector3(0.88, 0.84, 0.72)), WOLLE, 0.0, 0.06, 0.06, v + 1)
	# Kopf, Ohren, Schwanz.
	M.add(st, M.ball(0.17, 5, 3), M.at(0, 0.84, 0.6, Vector3(0.35, 0, 0), Vector3(0.85, 0.95, 1.3)), fell, 0.0, 0.01, 0.04, v + 3)
	for sx in [-1.0, 1.0]:
		M.add(st, M.box(Vector3(0.14, 0.035, 0.07)), M.at(sx * 0.17, 0.9, 0.5, Vector3(0, 0, sx * -0.45)), fell, 0.0, 0.0, 0.0)
	M.add(st, M.ball(0.08, 4, 2), M.at(0, 0.68, -0.52 if stufe != LEER else -0.47), WOLLE if stufe != LEER else GESCHOREN, 0.0, 0.01, 0.04)


# --- Deko ---------------------------------------------------------------------------------------

static func _busch(st: SurfaceTool, v: int) -> void:
	var c: Array = [LAUB, TANNE, BIRKENLAUB][v]
	var g := [1.0, 0.85, 0.7][v] as float
	M.add(st, M.ball(0.55 * g, 6, 3), M.at(0, 0.38 * g, 0, Vector3.ZERO, Vector3(1.15, 0.85, 1.0)), c[0], 0.03, 0.09 * g, 0.07, v)
	M.add(st, M.ball(0.4 * g, 5, 3), M.at(0.45 * g, 0.3 * g, 0.2 * g), c[1], 0.03, 0.07 * g, 0.07, v + 1)
	M.add(st, M.ball(0.34 * g, 5, 2), M.at(-0.42 * g, 0.26 * g, -0.15 * g), c[2], 0.03, 0.06 * g, 0.07, v + 2)


static func _blume(st: SurfaceTool, v: int) -> void:
	var pl := _plaetze(6, 0.32, 40 + v)
	for p in pl:
		var h: float = 0.26 + p.y * 0.16
		M.add(st, M.cyl(0.01, 0.014, h, 3), M.at(p.x, h / 2.0, p.z), Color("#7f9a58"), 0.18, 0.0, 0.0)
		M.add(st, M.ball(0.055, 4, 2), M.at(p.x, h + 0.02, p.z, Vector3(p.y, p.y * 3.0, 0), Vector3(1.25, 0.6, 1.25)), BLUETE[v], 0.18, 0.0, 0.05)
		M.add(st, M.ball(0.022, 4, 2), M.at(p.x, h + 0.05, p.z), Color("#c9a24e") if v != 1 else Color("#8a6a3a"), 0.18, 0.0, 0.0)


## Heidekraut: flaches dunkles Polster mit vielen kleinen Blütenkerzen in gedämpftem Lila.
static func _heidekraut(st: SurfaceTool, v: int) -> void:
	var g := [1.0, 0.8, 1.2][v] as float
	M.add(st, M.ball(0.44 * g, 6, 3), M.at(0, 0.2 * g, 0, Vector3.ZERO, Vector3(1.2, 0.5, 1.0)), Color("#667650"), 0.0, 0.05 * g, 0.07, 70 + v)
	M.add(st, M.ball(0.36 * g, 6, 3), M.at(0.03, 0.3 * g, -0.02, Vector3(0, v, 0), Vector3(1.15, 0.45, 0.95)), HEIDE[(v + 1) % 3], 0.0, 0.05 * g, 0.08, 73 + v)
	var pl := _plaetze(13, 0.4 * g, 50 + v)
	for k in pl.size():
		var p: Vector3 = pl[k]
		var h: float = 0.24 + p.y * 0.2
		M.add(st, M.cyl(0.0, 0.06, h, 4), M.at(p.x, 0.26 * g + h / 2.0, p.z, Vector3((p.y - 0.5) * 0.5, p.y * 5.0, (0.5 - p.y) * 0.4)), HEIDE[(k + v) % 3], 0.1, 0.0, 0.06)


static func _gras(st: SurfaceTool, v: int) -> void:
	var pl := _plaetze(6 + v * 2, 0.16 + v * 0.05, 80 + v)
	var c := Color("#84a05e") if v == 0 else Color("#a6ab6a")
	for p in pl:
		var h: float = 0.22 + p.y * 0.2 + v * 0.1
		M.add(st, M.cyl(0.0, 0.03, h, 3), M.at(p.x, h / 2.0, p.z, Vector3((p.y - 0.5) * 0.7, p.y * 6.0, (0.5 - p.y) * 0.6)), M.heller(c, (p.y - 0.5) * 0.16), 0.22, 0.0, 0.0)


static func _farn(st: SurfaceTool) -> void:
	for k in 7:
		var a := k * TAU / 7.0
		var l := 0.5 + 0.12 * (k % 3)
		var xf := Transform3D(Basis.from_euler(Vector3(0, -a, 0)) * Basis.from_euler(Vector3(0, 0, -1.05)), Vector3.ZERO)
		xf = xf * M.at(0, l / 2.0, 0, Vector3.ZERO, Vector3(1.0, 1.0, 0.28))
		M.add(st, M.cyl(0.0, 0.11, l, 4), xf, TANNE[1 + k % 3], 0.12, 0.0, 0.05)


static func _holzstapel(st: SurfaceTool) -> void:
	var lagen: Array = [[-0.26, 0.0, 0.26], [-0.13, 0.13], [0.0]]
	for j in lagen.size():
		for z in lagen[j]:
			var y: float = 0.13 + j * 0.225
			M.add(st, M.cyl(0.125, 0.13, 1.3, 6), M.at(0, y, z, Vector3(0, 0, -PI / 2)), RINDE if (j + int(z * 10.0)) % 2 == 0 else RINDE_HELL, 0.0, 0.01, 0.05, j)
			for sx in [-1.0, 1.0]:
				M.add(st, M.cyl(0.11, 0.11, 0.02, 6), M.at(sx * 0.66, y, z, Vector3(0, 0, -PI / 2)), SCHNITT, 0.0, 0.0, 0.03)


## Kleiner Brennofen aus Lehmziegeln mit Schlot (für den Rauch im Lehmland). Öffnung nach +Z.
static func _schlot(st: SurfaceTool) -> void:
	M.add(st, M.cyl(0.85, 1.1, 1.3, 7), M.at(0, 0.65, 0), Color("#b9836a"), 0.0, 0.04, 0.07, 90)
	M.add(st, M.cyl(0.35, 0.86, 0.5, 7), M.at(0, 1.55, 0), Color("#a9735c"), 0.0, 0.03, 0.07, 91)
	M.add(st, M.cyl(0.2, 0.26, 1.15, 5), M.at(0, 2.2, -0.25), Color("#9a6652"), 0.0, 0.01, 0.06, 92)
	M.add(st, M.cyl(0.25, 0.25, 0.1, 5), M.at(0, 2.75, -0.25), Color("#84503f"), 0.0, 0.0, 0.04)
	M.add(st, M.box(Vector3(0.5, 0.6, 0.12)), M.at(0, 0.32, 1.0, Vector3(-0.12, 0, 0)), Color("#3f302a"), 0.0, 0.0, 0.0)
	M.add(st, M.box(Vector3(0.7, 0.12, 0.2)), M.at(0, 0.68, 0.98, Vector3(-0.12, 0, 0)), Color("#84503f"), 0.0, 0.0, 0.03)
	for k in 3:
		M.add(st, M.box(Vector3(0.5, 0.2, 0.28)), M.at(1.35 + (0.12 if k == 2 else 0.0), 0.1 + (0.2 if k == 2 else 0.0), -0.2 + (k % 2) * 0.34), M.heller(Color("#b9684d"), 0.06 * k), 0.0, 0.0, 0.03)
