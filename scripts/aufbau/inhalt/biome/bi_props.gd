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
## Die Flächen sitzen dort, wo man sie sieht: Laubkronen (gestaffelte Ballen mit Laubpolstern), gewachsene Stämme
## und Felskanten. Was zu Tausenden steht (Tanne, Bodendecker), bleibt sparsam; für ferne Kulissen gibt es
## BiProps.fern("tree", variante) mit etwa einem Drittel der Flächen. Messen: tools/aufbau_props_mass.gd.
##
## Gestaltung: Jedes Teil trägt einen Farbverlauf von unten (dunkler) nach oben (heller) und hellt Flächen
## auf, die zum Himmel zeigen. So wirken Kronen und Felsen auch im Schatten räumlich. Bäume neigen sich
## leicht (im MultiMesh dreht jede Instanz anders, das bricht den Klon-Wald).

const Grundform = preload("res://scripts/aufbau/inhalt/grundform.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

const VOLL := 0
const HALB := 1
const LEER := 2
const STUFEN := 3

## Rohstoff-Arten und ihre Zahl an Varianten.
const ROHSTOFFE := {"tree": 12, "rock": 4, "clay": 2, "grain": 2, "schaf": 2}
## Deko-Arten und ihre Zahl an Varianten. "saat" ist wachsendes Korn (Variante = Wuchsphase 0..2).
const DEKO := {"busch": 8, "blume": 8, "stein": 8, "heidekraut": 5, "gras": 7, "farn": 4, "stumpf": 3,
	"stamm": 1, "garbe": 1, "holzstapel": 1, "schlot": 1, "saat": 3, "pilz": 4, "findling": 4, "totholz": 3,
	"jungbaum": 3, "wurzel": 2, "moos": 2, "geroell": 2, "scholle": 2,
	"schilf": 3, "blumeninsel": 2, "rain": 3}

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
const KRONE_PAPPEL: Array = [Color("#5e7f4a"), Color("#93b066")]
const KRONE_WEIDE: Array = [Color("#6b8a5a"), Color("#98b274")]
const KRONE_BUCHE: Array = [Color("#5d7a44"), Color("#90a65a")]
const RINDE_BUCHE := Color("#857a6c")
const ALTHOLZ := Color("#5e4a3a")
const MOOS_HELL := Color("#8a9f5e")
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
const BLAUBLUETE := Color("#8f8cb4")
const MOHN := Color("#c4685a")
const BEERE := Color("#a8504a")
const KORNBLUME := Color("#7d86b8")
const GINSTER := Color("#dcc05e")
const SCHILF: Array = [Color("#7f9158"), Color("#a9b070"), Color("#c9bd86")]
const KOLBEN := Color("#6a4a33")
const DISTEL := Color("#8a7396")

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
	{"stamm": 1.3, "r": 0.2, "hoch": 7.6, "rinde": RINDE_HELL, "liegt": 4.8},     # 8 Pappel, schmale Säule
	{"stamm": 1.7, "r": 0.3, "hoch": 4.9, "rinde": RINDE_DUNKEL, "liegt": 3.4},   # 9 Weide, hängende Strähnen
	{"stamm": 2.2, "r": 0.2, "hoch": 4.5, "rinde": RINDE_KIEFER, "liegt": 3.6},   # 10 Windflüchter, krumme Kiefer
	{"stamm": 1.5, "r": 0.3, "hoch": 5.4, "rinde": RINDE_BUCHE, "liegt": 3.6},    # 11 Zwiesel-Buche, zwei Stämme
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
			_farn(st, variante)
		"stumpf":
			_stumpf_art(st, variante)
		"wurzel":
			_wurzel(st, variante)
		"moos":
			_moos(st, variante)
		"geroell":
			_geroell_art(st, variante)
		"scholle":
			_scholle(st, variante)
		"schilf":
			_schilf(st, variante)
		"blumeninsel":
			_blumeninsel(st, variante)
		"rain":
			_rain(st, variante)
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
		"pilz":
			_pilz(st, variante)
		"findling":
			_findling(st, variante)
		"totholz":
			_totholz(st, variante)
		"jungbaum":
			_jungbaum(st, variante)
	var m := M.end(st)
	m.resource_name = key
	_cache[key] = m
	return m


## Schlichte Fernform eines Baums für Kulissen weit hinter dem Spielfeld, wo niemand Einzelheiten sieht: etwa ein
## Drittel der Flächen bei gleichem Umriss und gleichen Farben. Andere Arten liefern ihr gewöhnliches Mesh.
static func fern(art: String, variante := 0) -> ArrayMesh:
	if art != "tree":
		return mesh(art, VOLL, variante)
	variante = posmod(variante, BAUM.size())
	var key := "~/%d" % variante
	if _cache.has(key):
		return _cache[key]
	var st := M.begin()
	var b: Dictionary = BAUM[variante]
	var th: float = b.stamm
	var sway := 0.028
	match variante:
		0:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.025, 0, -0.03)), b, 3, 1.62, th * 0.72, TANNE, 5, 0)
		3:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(-0.04, 0, 0.03)), b, 3, 0.8, th * 0.62, TANNE.slice(1), 4, 3)
		6:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.02, 0, 0.035)), b, 4, 1.12, th * 0.9, FICHTE, 5, 6, 0.3)
		_:
			var farben: Array = {1: KRONE_LAUB, 2: KRONE_BIRKE, 4: KRONE_KIEFER, 5: KRONE_EICHE, 7: KRONE_AHORN,
				8: KRONE_PAPPEL, 9: KRONE_WEIDE, 10: KRONE_KIEFER, 11: KRONE_BUCHE}[variante]
			var kh: float = float(b.hoch) - th
			# Höhenfaktor der Krone (flach < 1, schlank > 1), Breite gegenüber der Regel, Versatz der Krone nach +X.
			var flach: float = {4: 0.55, 2: 1.25, 8: 3.6, 9: 0.72, 10: 0.5}.get(variante, 0.9)
			var breit: float = {4: 0.75, 9: 0.8, 10: 0.78}.get(variante, 1.0)
			var schief: float = 1.15 if variante == 10 else 0.0
			var kr := kh * (0.5 if variante != 2 else 0.36) / flach * breit
			if schief > 0.0:
				_ast(st, Vector3(0, 0, 0), Vector3(schief, th + kh * 0.4, 0), float(b.r) * 1.2, float(b.r) * 0.6, _mal(b.rinde, 0.86), b.rinde, sway, 4, variante)
			else:
				_teil(st, _rohr(float(b.r) * 0.6, float(b.r) * 1.2, th + kh * 0.3, 4), M.at(0, (th + kh * 0.3) / 2.0, 0), _mal(b.rinde, 0.86), b.rinde, sway, 0.0, 0.05, variante, 0.05)
			# Die Pappel bleibt auch von fern eine Säule: die Nebenballen sitzen dicht am Stamm.
			var seit := 0.3 if variante == 8 else 1.0
			_krone(st, Transform3D.IDENTITY, [
				[schief, th + kh * 0.5, 0.0, kr, flach, 6, 3],
				[schief + kr * 0.7 * seit, th + kh * 0.35, kr * 0.25 * seit, kr * 0.62, flach, 5, 2],
				[schief - kr * 0.65 * seit, th + kh * 0.42, -kr * 0.3 * seit, kr * 0.6, flach, 5, 2],
			], farben, sway, variante)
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
	var arrays := Grundform.arrays(mesh)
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
static func _scheibe(st: SurfaceTool, xf: Transform3D, r: float, seg: int, c_mitte: Color, c_rand: Color, dreh := 0.0, sway := 0.0) -> void:
	var mitte := xf * Vector3.ZERO
	var innen := xf * Vector3(0, -1, 0)
	for k in seg:
		var a := dreh + k * TAU / seg
		var b := dreh + (k + 1) * TAU / seg
		var f := 1.0 + ((k % 2) * 2 - 1) * 0.03
		_tri(st, mitte, xf * Vector3(cos(a) * r, 0, sin(a) * r), xf * Vector3(cos(b) * r, 0, sin(b) * r), c_mitte, _mal(c_rand, f), _mal(c_rand, f), innen, sway)


## Laubballen: Kugel mit weichen Buckeln (einzelne Laubpolster) und flacherer Unterseite. Die Täler zwischen den
## Buckeln sind dunkler, die Kuppen heller: Die Krone wirkt belaubt statt wie ein glatter Ball. y0g/y1g: Höhen
## der ganzen Krone (unten dunkel, oben hell über alle Ballen hinweg); ohne Angabe gilt der Verlauf je Ballen.
static func _laub(st: SurfaceTool, xf: Transform3D, r: float, seg: int, rings: int, unten: Color, oben: Color, sway: float, salz: int, y0g := 0.0, y1g := 0.0, buckel := 0.24) -> void:
	var arrays := Grundform.arrays(M.ball(1.0, seg, rings))
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var richt: Array = []
	for k in 6:
		var d := Vector3(M.rausch(Vector3(k, salz, 0), 91) - 0.5, M.rausch(Vector3(k, salz, 1), 92) - 0.3, M.rausch(Vector3(k, salz, 2), 93) - 0.5)
		richt.append(d.normalized() if d.length() > 0.05 else Vector3.UP)
	var pts := PackedVector3Array()
	var hub := PackedFloat32Array()
	pts.resize(verts.size())
	hub.resize(verts.size())
	var y0 := INF
	var y1 := -INF
	var mitte := Vector3.ZERO
	for i in verts.size():
		var d: Vector3 = verts[i].normalized()
		var b := 0.0
		for e: Vector3 in richt:
			b = maxf(b, smoothstep(0.4, 0.95, d.dot(e)))
		var v := d * (1.0 - buckel * 0.45 + buckel * b + (M.rausch(verts[i], salz + 17) - 0.5) * 0.1)
		if v.y < -0.3:
			v.y = -0.3 + (v.y + 0.3) * 0.62
		hub[i] = b
		v = xf * (v * r)
		pts[i] = v
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
		mitte += v
	mitte /= maxf(1.0, float(verts.size()))
	var spanne := maxf(0.001, y1 - y0)
	var ganz := y1g - y0g > 0.01
	st.set_smooth_group(-1)
	var i := 0
	while i + 2 < idx.size():
		var ia := idx[i]
		var ib := idx[i + 1]
		var ic := idx[i + 2]
		i += 3
		var a: Vector3 = pts[ia]
		var b2: Vector3 = pts[ib]
		var c: Vector3 = pts[ic]
		var n := (b2 - a).cross(c - a)
		if n.length_squared() < 1e-10:
			continue
		n = n.normalized()
		var m := (a + b2 + c) / 3.0
		if n.dot(m - mitte) < 0.0:
			n = -n
		var hoch := clampf((m.y - y0) / spanne, 0.0, 1.0)
		if ganz:
			hoch = lerpf(hoch, clampf((m.y - y0g) / (y1g - y0g), 0.0, 1.0), 0.6)
		var kuppe := (hub[ia] + hub[ib] + hub[ic]) / 3.0
		var f := 1.0 + n.y * 0.15 + (kuppe - 0.45) * 0.2 + (M.rausch(m, salz + 3) - 0.5) * 0.08
		st.set_color(_mal(unten.lerp(oben, hoch), f))
		st.set_uv(Vector2(maxf(0.0, a.y) * sway, 0.0))
		st.add_vertex(a)
		st.set_uv(Vector2(maxf(0.0, b2.y) * sway, 0.0))
		st.add_vertex(b2)
		st.set_uv(Vector2(maxf(0.0, c.y) * sway, 0.0))
		st.add_vertex(c)


## Gewachsener Stamm oder Ast: ein Schlauch durch die Punkte `pkt` mit den Radien `rad`. Die Ringe sind leicht
## verdreht und ungleich (keine gedrechselte Säule), die Rinde trägt Längsstreifen. wurzel > 0 weitet den untersten
## Ring zu drei Wurzelanläufen. Oben offen (die Krone sitzt darauf).
static func _schlauch(st: SurfaceTool, pkt: Array, rad: Array, seg: int, c_unten: Color, c_oben: Color, sway := 0.0, salz := 0, wurzel := 0.0) -> void:
	var letzter := pkt.size() - 1
	var ringe: Array = []
	for i in pkt.size():
		var achse: Vector3 = ((pkt[mini(i + 1, letzter)] as Vector3) - (pkt[maxi(i - 1, 0)] as Vector3)).normalized()
		var x := achse.cross(Vector3(0.31, 0.17, 0.93)).normalized()
		var z := x.cross(achse)
		var ring: Array = []
		for k in seg:
			var a := k * TAU / seg + i * 0.3 + salz
			var rr: float = float(rad[i]) * (1.0 + (M.rausch(Vector3(i, k, salz), 95) - 0.5) * 0.16)
			if i == 0 and wurzel > 0.0:
				rr *= 1.0 + wurzel * (0.5 + 0.5 * cos(a * 3.0 + salz))
			ring.append((pkt[i] as Vector3) + (x * cos(a) + z * sin(a)) * rr)
		ringe.append(ring)
	for i in letzter:
		var innen: Vector3 = ((pkt[i] as Vector3) + (pkt[i + 1] as Vector3)) / 2.0
		var c0 := c_unten.lerp(c_oben, float(i) / letzter)
		var c1 := c_unten.lerp(c_oben, float(i + 1) / letzter)
		for k in seg:
			var n := (k + 1) % seg
			var f := 1.0 + ((k % 2) * 2 - 1) * 0.045 + (M.rausch(Vector3(i, k, salz), 96) - 0.5) * 0.08
			_tri(st, ringe[i][k], ringe[i][n], ringe[i + 1][k], _mal(c0, f), _mal(c0, f), _mal(c1, f), innen, sway)
			_tri(st, ringe[i][n], ringe[i + 1][n], ringe[i + 1][k], _mal(c0, f * 0.97), _mal(c1, f * 0.97), _mal(c1, f * 0.97), innen, sway)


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
## polster: so viele kleine Laubpolster sitzen zusätzlich außen auf den Ballen (gestaffelte, feinere Silhouette).
static func _krone(st: SurfaceTool, B: Transform3D, ballen: Array, farben: Array, sway: float, salz: int, polster := 0) -> void:
	var y0 := INF
	var y1 := -INF
	for e: Array in ballen:
		y0 = minf(y0, float(e[1]) - float(e[3]) * float(e[4]) * 0.6)
		y1 = maxf(y1, float(e[1]) + float(e[3]) * float(e[4]))
	y0 += B.origin.y
	y1 += B.origin.y
	for k in ballen.size():
		var e: Array = ballen[k]
		var drift := 1.0 + (M.rausch(Vector3(k, salz, 5), 41) - 0.5) * 0.12
		var xf := B * M.at(e[0], e[1], e[2], Vector3(0, k * 1.3 + salz, 0), Vector3(1.0, e[4], 1.0))
		_laub(st, xf, e[3], e[5], e[6], _mal(farben[0], drift), _mal(farben[1], drift), sway, salz * 7 + k, y0, y1)
	for k in polster:
		var e: Array = ballen[k % ballen.size()]
		var r: float = e[3]
		# Richtungen im goldenen Winkel, eher oben und seitlich als unten.
		var a := k * 2.39996 + salz * 0.7
		var hy := lerpf(-0.05, 0.85, M.rausch(Vector3(k, salz, 6), 42))
		var d := Vector3(cos(a) * sqrt(1.0 - hy * hy), hy * float(e[4]), sin(a) * sqrt(1.0 - hy * hy)) * r * 0.82
		var pr := r * lerpf(0.4, 0.56, M.rausch(Vector3(k, salz, 7), 43))
		var drift := 1.0 + (M.rausch(Vector3(k, salz, 8), 44) - 0.5) * 0.16 + 0.04
		var xf := B * M.at(float(e[0]) + d.x, float(e[1]) + d.y, float(e[2]) + d.z, Vector3(0, k * 2.1 + salz, 0), Vector3(1.0, 0.85, 1.0))
		_laub(st, xf, pr, 6, 3, _mal(farben[0], drift), _mal(farben[1], drift), sway, salz * 13 + k + 50, y0, y1, 0.18)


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
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.025, 0, -0.03)), b, 6, 1.62, th * 0.72, TANNE, 8, 0)
		3:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(-0.04, 0, 0.03)), b, 5, 0.8, th * 0.62, TANNE.slice(1), 6, 3)
		6:
			_nadelbaum(st, M.at(0, 0, 0, Vector3(0.02, 0, 0.035)), b, 9, 1.12, th * 0.9, FICHTE, 6, 6, 0.3)
		1:
			# Laubbaum: leicht geschwungener Stamm mit Wurzelanlauf, drei Äste, unregelmäßige Krone.
			var B := M.at(0, 0, 0, Vector3(0.03, 0, 0.04))
			_schlauch(st, [B * Vector3(0, -0.05, 0), B * Vector3(0.02, 0.5, 0.01), B * Vector3(0.09, th * 0.62, -0.04), B * Vector3(0.02, th + 0.75, 0.02)],
				[tr * 1.25, tr * 0.98, tr * 0.86, tr * 0.6], 7, dunkel, rinde, sway, 1, 0.5)
			_ast(st, B * Vector3(0.05, th + 0.05, 0), B * Vector3(0.78, th + 1.2, 0.25), 0.12, 0.05, rinde, rinde, sway)
			_ast(st, B * Vector3(-0.02, th - 0.15, 0), B * Vector3(-0.72, th + 1.0, -0.35), 0.11, 0.05, rinde, rinde, sway)
			_ast(st, B * Vector3(0.03, th - 0.35, 0.03), B * Vector3(0.12, th + 0.55, 0.82), 0.09, 0.04, dunkel, rinde, sway)
			_krone(st, B, [
				[0.0, th + 1.5, 0.0, 1.32, 0.9, 8, 5],
				[0.98, th + 1.85, 0.3, 0.9, 0.92, 6, 4],
				[-0.92, th + 1.6, -0.45, 0.88, 0.9, 6, 4],
				[0.15, th + 0.95, 1.0, 0.7, 0.9, 6, 4],
				[-0.3, th + 2.55, 0.15, 0.76, 0.9, 6, 4],
				[0.45, th + 0.9, -0.92, 0.6, 0.9, 6, 3],
			], KRONE_LAUB, sway, 1, 5)
		2:
			# Birke: schlanker heller Stamm mit dunklen Bändern, hohe lockere Krone, unten hängende Zweige.
			var B2 := M.at(0, 0, 0, Vector3(-0.03, 0, 0.04))
			var l := th + 2.0
			_teil(st, _rohr(tr * 0.4, tr * 1.05, l, 6), B2 * M.at(0, l / 2.0, 0), BIRKE, _mal(BIRKE, 1.05), sway, 0.0, 0.03, 2, 0.03)
			M.add(st, _rohr(tr * 1.02, tr * 1.45, 0.34, 6), B2 * M.at(0, 0.17, 0), BIRKE_BAND, 0.0, 0.01, 0.06, 2)
			for k in 5:
				var yb := 0.62 + k * 0.62 + (k % 2) * 0.12
				var rb: float = lerpf(tr * 1.05, tr * 0.4, yb / l) + 0.006
				M.add(st, _rohr(rb, rb, 0.05 + (k % 3) * 0.025, 5), B2 * M.at(0, yb, 0, Vector3(0.0, k * 0.9, (k % 2) * 0.08 - 0.04)), BIRKE_BAND, sway, 0.0, 0.0)
			_ast(st, B2 * Vector3(0, th - 0.5, 0), B2 * Vector3(0.5, th + 0.1, -0.28), 0.05, 0.025, BIRKE, BIRKE_BAND, sway)
			_ast(st, B2 * Vector3(0, th - 0.2, 0), B2 * Vector3(-0.48, th + 0.25, 0.42), 0.05, 0.025, BIRKE, BIRKE_BAND, sway)
			_krone(st, B2, [
				[0.1, th + 1.0, 0.0, 0.86, 1.2, 7, 4],
				[-0.5, th + 1.9, 0.2, 0.64, 1.1, 6, 3],
				[0.5, th + 0.25, -0.3, 0.56, 1.15, 6, 3],
				[-0.5, th + 0.3, 0.45, 0.5, 1.2, 6, 3],
				[0.35, th + 2.15, -0.15, 0.48, 1.15, 6, 3],
				[0.6, th + 1.1, 0.5, 0.46, 1.2, 5, 3],
				[-0.25, th - 0.35, -0.4, 0.36, 1.3, 5, 2],
			], KRONE_BIRKE, sway, 2, 3)
			# Hängende Laubsträhnen unter der Krone.
			for k in 3:
				var a := k * 2.1 + 0.4
				var rr := 0.6 + 0.25 * M.rausch(Vector3(k, 2, 1), 45)
				_laub(st, B2 * M.at(cos(a) * rr, th + 0.1 + (k % 2) * 0.35, sin(a) * rr, Vector3(0, k, 0), Vector3(0.8, 1.9, 0.8)), 0.24, 5, 2,
					_mal(KRONE_BIRKE[0], 0.96), KRONE_BIRKE[1], sway * 1.5, 60 + k, 0.0, 0.0, 0.15)
		4:
			# Kiefer: hoher, leicht geknickter Stamm, oben rostwarm, flache Schirme als Krone.
			var B4 := M.at(0, 0, 0, Vector3(0.0, 0, 0.04))
			_schlauch(st, [B4 * Vector3(0, -0.05, 0), B4 * Vector3(-0.03, 1.2, 0.02), B4 * Vector3(0.0, 2.3, 0.0), B4 * Vector3(0.2, 3.7, 0.04), B4 * Vector3(0.36, 5.05, 0.05)],
				[tr * 1.3, tr * 1.0, tr * 0.84, tr * 0.64, tr * 0.42], 6, _mal(RINDE_DUNKEL, 0.9), RINDE_KIEFER, sway, 4, 0.4)
			_ast(st, B4 * Vector3(0.2, 3.45, 0.02), B4 * Vector3(1.15, 3.95, 0.35), 0.08, 0.04, RINDE_KIEFER, RINDE_KIEFER, sway)
			_ast(st, B4 * Vector3(0.1, 2.9, 0), B4 * Vector3(-0.5, 3.15, -0.2), 0.05, 0.02, RINDE_DUNKEL, RINDE_DUNKEL, sway)
			_ast(st, B4 * Vector3(0.28, 4.3, 0.04), B4 * Vector3(-0.5, 4.7, 0.42), 0.06, 0.03, RINDE_KIEFER, RINDE_KIEFER, sway)
			_krone(st, B4, [
				[0.4, 5.35, 0.0, 1.32, 0.5, 8, 4],
				[-0.55, 4.8, 0.45, 0.95, 0.5, 7, 3],
				[1.05, 4.7, -0.5, 0.85, 0.5, 7, 3],
				[0.3, 6.0, 0.1, 0.78, 0.62, 6, 3],
				[1.3, 4.05, 0.4, 0.55, 0.55, 6, 3],
				[-0.3, 5.5, -0.75, 0.6, 0.5, 6, 3],
			], KRONE_KIEFER, sway, 4, 4)
		5:
			# Eiche: dicker, kurzer Stamm mit Wurzelanlauf, vier Äste, breite Krone.
			var B5 := M.at(0, 0, 0, Vector3(-0.02, 0, -0.03))
			_schlauch(st, [B5 * Vector3(0, -0.05, 0), B5 * Vector3(0.0, 0.45, 0.0), B5 * Vector3(-0.05, th * 0.7, 0.04), B5 * Vector3(0.0, th + 0.5, 0.0)],
				[tr * 1.3, tr * 1.0, tr * 0.9, tr * 0.72], 8, dunkel, rinde, sway, 5, 0.7)
			_ast(st, B5 * Vector3(0.1, th + 0.2, 0), B5 * Vector3(1.15, th + 1.15, 0.25), 0.16, 0.07, rinde, rinde, sway, 5)
			_ast(st, B5 * Vector3(-0.1, th + 0.1, 0), B5 * Vector3(-1.1, th + 1.2, -0.2), 0.15, 0.07, rinde, rinde, sway, 5)
			_ast(st, B5 * Vector3(0, th + 0.2, 0.1), B5 * Vector3(0.15, th + 1.0, 1.0), 0.13, 0.06, rinde, rinde, sway)
			_ast(st, B5 * Vector3(0, th + 0.1, -0.1), B5 * Vector3(-0.2, th + 0.95, -1.0), 0.12, 0.06, rinde, rinde, sway)
			_krone(st, B5, [
				[0.0, th + 1.55, 0.0, 1.45, 0.8, 8, 5],
				[1.4, th + 1.25, 0.3, 0.98, 0.82, 7, 4],
				[-1.35, th + 1.35, -0.2, 1.02, 0.82, 7, 4],
				[0.2, th + 1.1, 1.25, 0.9, 0.82, 6, 4],
				[-0.1, th + 1.2, -1.3, 0.92, 0.82, 6, 4],
				[0.35, th + 2.5, -0.1, 0.95, 0.8, 6, 4],
			], KRONE_EICHE, sway, 5, 6)
		7:
			# Ahorn: runde, goldgrüne Kuppel mit einem Kranz kleiner Ballen.
			var B7 := M.at(0, 0, 0, Vector3(0.04, 0, -0.02))
			_schlauch(st, [B7 * Vector3(0, -0.05, 0), B7 * Vector3(0.03, 0.6, -0.02), B7 * Vector3(0.0, th + 0.6, 0.0)],
				[tr * 1.25, tr * 0.95, tr * 0.6], 6, dunkel, rinde, sway, 7, 0.45)
			_ast(st, B7 * Vector3(0, th, 0), B7 * Vector3(0.7, th + 0.9, -0.3), 0.1, 0.04, rinde, rinde, sway)
			_ast(st, B7 * Vector3(0, th - 0.1, 0), B7 * Vector3(-0.62, th + 0.8, 0.3), 0.09, 0.04, rinde, rinde, sway)
			_krone(st, B7, [
				[0.0, th + 1.6, 0.0, 1.28, 1.0, 8, 5],
				[0.95, th + 1.0, 0.25, 0.7, 0.9, 6, 4],
				[-0.85, th + 1.05, 0.4, 0.72, 0.9, 6, 4],
				[-0.3, th + 0.95, -0.9, 0.68, 0.9, 6, 3],
				[0.55, th + 1.05, -0.8, 0.6, 0.9, 6, 3],
				[0.1, th + 0.85, 0.95, 0.56, 0.9, 6, 3],
			], KRONE_AHORN, sway, 7, 5)
		8:
			# Pappel: gerader Stamm, schmale hohe Säule aus übereinander sitzenden Ballen.
			var B8 := M.at(0, 0, 0, Vector3(0.02, 0, -0.025))
			_schlauch(st, [B8 * Vector3(0, -0.05, 0), B8 * Vector3(0.01, 0.6, 0.0), B8 * Vector3(0.0, th + 1.6, 0.0)],
				[tr * 1.25, tr * 0.95, tr * 0.6], 6, dunkel, rinde, sway, 8, 0.4)
			_ast(st, B8 * Vector3(0, th - 0.1, 0), B8 * Vector3(0.38, th + 0.7, 0.1), 0.06, 0.03, rinde, rinde, sway)
			_krone(st, B8, [
				[0.0, th + 0.75, 0.0, 0.66, 1.25, 7, 4],
				[0.1, th + 1.7, 0.06, 0.84, 1.3, 7, 4],
				[-0.08, th + 2.8, -0.05, 0.86, 1.35, 7, 4],
				[0.06, th + 3.9, 0.04, 0.74, 1.4, 7, 4],
				[-0.04, th + 4.9, -0.03, 0.56, 1.45, 6, 4],
				[0.02, th + 5.7, 0.0, 0.36, 1.6, 6, 3],
			], KRONE_PAPPEL, sway, 8, 7)
		9:
			# Weide: kurzer, dicker, schiefer Stamm, breite Kuppel, ringsum lange hängende Strähnen.
			var B9 := M.at(0, 0, 0, Vector3(0.03, 0, 0.05))
			_schlauch(st, [B9 * Vector3(0, -0.05, 0), B9 * Vector3(-0.03, 0.5, 0.02), B9 * Vector3(-0.14, th * 0.7, 0.0), B9 * Vector3(-0.05, th + 0.6, 0.0)],
				[tr * 1.35, tr * 1.0, tr * 0.9, tr * 0.7], 7, dunkel, rinde, sway, 9, 0.7)
			_ast(st, B9 * Vector3(-0.05, th + 0.1, 0), B9 * Vector3(0.95, th + 0.95, 0.2), 0.14, 0.06, rinde, rinde, sway, 5)
			_ast(st, B9 * Vector3(-0.1, th, 0), B9 * Vector3(-1.0, th + 0.9, -0.25), 0.13, 0.06, rinde, rinde, sway, 5)
			_ast(st, B9 * Vector3(-0.05, th + 0.1, 0.05), B9 * Vector3(0.0, th + 0.8, 0.95), 0.1, 0.05, rinde, rinde, sway)
			_krone(st, B9, [
				[0.0, th + 1.6, 0.0, 1.5, 0.72, 8, 5],
				[1.1, th + 1.25, 0.3, 0.9, 0.75, 6, 4],
				[-1.1, th + 1.25, -0.3, 0.92, 0.75, 6, 4],
				[0.1, th + 1.2, 1.1, 0.8, 0.75, 6, 4],
				[-0.1, th + 1.15, -1.1, 0.8, 0.75, 6, 3],
			], KRONE_WEIDE, sway, 9, 3)
			# Der Vorhang: zwei weit herabhängende, gefranste Schleier unter der Kuppel (Zweigspitzen bis fast zum Boden).
			_schuerze(st, B9, Vector3(0.0, th + 0.75, 0.0), 2.0, 1.45, 11, 0.3, KRONE_WEIDE[0].lerp(KRONE_WEIDE[1], 0.25), sway * 1.6, 91, 1.05)
			_schuerze(st, B9, Vector3(0.06, th + 1.2, -0.04), 1.55, 1.2, 8, 0.75, KRONE_WEIDE[0].lerp(KRONE_WEIDE[1], 0.6), sway * 1.6, 92, 0.8)
		10:
			# Windflüchter: krumme Kiefer, vom Wind nach +X gedrückt; flache Schirme hängen leewärts, ein toter Ast luvwärts.
			_schlauch(st, [Vector3(0, -0.05, 0), Vector3(0.05, 0.9, 0.0), Vector3(0.35, 1.9, 0.04), Vector3(0.8, 2.7, 0.08), Vector3(1.15, 3.3, 0.1)],
				[tr * 1.35, tr * 1.0, tr * 0.85, tr * 0.66, tr * 0.45], 6, _mal(RINDE_DUNKEL, 0.9), RINDE_KIEFER, sway, 10, 0.5)
			_ast(st, Vector3(0.3, 1.75, 0.03), Vector3(-0.55, 2.3, -0.12), 0.06, 0.02, RINDE_DUNKEL, _mal(RINDE_DUNKEL, 1.15), sway)
			_ast(st, Vector3(0.75, 2.6, 0.08), Vector3(1.75, 3.15, 0.35), 0.08, 0.04, RINDE_KIEFER, RINDE_KIEFER, sway)
			_krone(st, Transform3D.IDENTITY, [
				[1.2, 3.62, 0.1, 1.15, 0.42, 8, 4],
				[2.05, 3.42, 0.32, 0.78, 0.42, 7, 3],
				[0.5, 3.4, -0.42, 0.7, 0.45, 6, 3],
				[1.55, 4.08, -0.1, 0.68, 0.5, 6, 3],
			], KRONE_KIEFER, sway, 10, 3)
		11:
			# Zwiesel-Buche: der glatte graue Stamm gabelt sich knapp über dem Boden, zwei Kronen wachsen ineinander.
			var B11 := M.at(0, 0, 0, Vector3(-0.02, 0, 0.03))
			_schlauch(st, [B11 * Vector3(0, -0.05, 0), B11 * Vector3(0.0, 0.45, 0.0), B11 * Vector3(0.0, 0.95, 0.0)],
				[tr * 1.35, tr * 1.02, tr * 0.98], 8, dunkel, rinde, sway, 11, 0.6)
			_schlauch(st, [B11 * Vector3(-0.08, 0.8, 0.0), B11 * Vector3(-0.48, 1.9, 0.1), B11 * Vector3(-0.8, 3.2, 0.15)],
				[tr * 0.72, tr * 0.55, tr * 0.36], 6, rinde, _mal(rinde, 1.06), sway, 12)
			_schlauch(st, [B11 * Vector3(0.08, 0.8, 0.0), B11 * Vector3(0.52, 2.0, -0.1), B11 * Vector3(0.75, 3.4, -0.2)],
				[tr * 0.78, tr * 0.6, tr * 0.38], 6, rinde, _mal(rinde, 1.06), sway, 13)
			_krone(st, B11, [
				[-0.85, 3.7, 0.15, 1.2, 0.95, 8, 5],
				[0.8, 4.1, -0.2, 1.3, 0.95, 8, 5],
				[0.0, 3.25, 0.95, 0.8, 0.9, 6, 4],
				[0.1, 3.3, -1.05, 0.78, 0.9, 6, 4],
				[-1.75, 3.2, -0.1, 0.7, 0.9, 6, 3],
				[1.8, 3.45, 0.2, 0.72, 0.9, 6, 3],
			], KRONE_BUCHE, sway, 11, 5)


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
	var arrays := Grundform.arrays(M.ball(1.0, seg, rings))
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ebenen: Array = []
	for k in schnitte:
		var d := Vector3(M.rausch(Vector3(k, salz, 0), 51) - 0.5, M.rausch(Vector3(k, salz, 1), 52) * 0.9 - 0.2, M.rausch(Vector3(k, salz, 2), 53) - 0.5)
		if d.length() < 0.05:
			d = Vector3(0.6, 0.6, 0.3)
		# Feine Blöcke werden tiefer angeschlagen: große ebene Bruchflächen mit klaren Kanten statt runder Kiesel.
		ebenen.append([d.normalized(), (0.52 if seg < 8 else 0.44) + 0.3 * M.rausch(Vector3(k, salz, 3), 54)])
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
		v += (Vector3(M.rausch(v, salz), M.rausch(v, salz + 7), M.rausch(v, salz + 13)) - Vector3(0.5, 0.5, 0.5)) * (0.1 if seg <= 4 else (0.2 if seg < 8 else 0.12))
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
		var f := 1.0 + n.y * 0.1 + (M.rausch(m, salz + 3) - 0.5) * 0.08
		# Gesteinsschichten: leicht schräge Bänder im Stein, jede zweite Lage eine Spur dunkler; Steilwände dunkler.
		if seg > 5:
			f -= 0.045 * float(int(floor((ml.y + ml.x * 0.22 + 2.0) * 4.3 + M.rausch(Vector3(salz, 0, 0), 55))) % 2)
			f -= 0.05 * (1.0 - absf(n.y)) * float(M.rausch(m, salz + 11) < 0.35)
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
	var erz_a := ERZ if v % 2 == 0 else ERZ_DUNKEL
	var erz_b := ERZ_DUNKEL if v % 2 == 0 else ERZ
	match stufe:
		VOLL:
			if v == 0:
				# Breite Gruppe: ein Hauptblock, vier Begleiter, ein Aufsatz.
				_fels(st, 1.0, Vector3(0, 0.72, 0), Vector3(0.1, 0.4, 0.05), Vector3(1.18, 1.02, 1.0), STEIN[0], s + 1, 6, 9, 5, _ader(Vector3(0.45, 0.75, 0.5), 0.12, 0.15, erz_a), 0.25)
				_fels(st, 0.8, Vector3(1.08, 0.5, 0.38), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.92, 0.95), STEIN[1], s + 2, 5, 8, 4, _ader(Vector3(-0.3, 0.8, 0.5), -0.05, 0.12, erz_b))
				_fels(st, 0.68, Vector3(-1.02, 0.4, 0.48), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.85, 1.0), STEIN[2], s + 3, 4, 7, 4, _ader(Vector3(0.6, 0.5, -0.4), 0.2, 0.13, erz_a))
				_fels(st, 0.6, Vector3(-0.28, 0.32, -0.95), Vector3(0.1, 0.8, 0.2), Vector3(1.2, 0.8, 1.0), STEIN[1], s + 4, 4, 7, 3, {}, 0.3)
				_fels(st, 0.44, Vector3(0.28, 1.5, -0.12), Vector3(0.5, 0.3, 0.2), Vector3(1.05, 0.8, 0.95), STEIN[1], s + 5, 4, 6, 3)
				_fels(st, 0.4, Vector3(0.95, 0.24, -0.78), Vector3(0.2, 2.0, 0.1), Vector3(1.15, 0.8, 0.9), STEIN[2], s + 9, 3, 6, 3, {}, 0.35)
			elif v == 2:
				# Felsnadeln: drei schlanke Zinnen ragen auf, das Erz zieht als Band schräg hindurch.
				_fels(st, 1.0, Vector3(-0.05, 1.2, -0.05), Vector3(0.05, 0.6, 0.07), Vector3(0.62, 1.55, 0.6), STEIN[2], s + 1, 6, 9, 5, _ader(Vector3(0.5, 0.7, 0.3), 0.05, 0.13, erz_a), 0.15)
				_fels(st, 0.85, Vector3(0.78, 0.85, 0.3), Vector3(0.0, 1.2, -0.16), Vector3(0.58, 1.35, 0.6), STEIN[0], s + 2, 5, 8, 4, _ader(Vector3(-0.4, 0.75, 0.4), -0.1, 0.12, erz_b))
				_fels(st, 0.66, Vector3(-0.78, 0.6, 0.42), Vector3(0.08, 0.3, 0.18), Vector3(0.62, 1.25, 0.62), STEIN[1], s + 3, 4, 7, 4, _ader(Vector3(0.6, 0.6, -0.3), 0.15, 0.12, erz_a))
				_fels(st, 0.5, Vector3(0.15, 0.3, -0.9), Vector3(0.1, 0.8, 0.2), Vector3(1.15, 0.8, 0.95), STEIN[1], s + 4, 4, 7, 3, {}, 0.3)
				_fels(st, 0.38, Vector3(-0.25, 0.22, 0.98), Vector3(0.3, 0.2, 0.1), Vector3(1.1, 0.8, 1.0), STEIN[0], s + 5, 3, 6, 3, {}, 0.3)
				_fels(st, 0.3, Vector3(1.2, 0.18, -0.55), Vector3(0.2, 1.6, 0.1), Vector3(1.1, 0.85, 1.0), STEIN[2], s + 9, 3, 6, 3)
			elif v == 3:
				# Tafelfels: breite, flache Platten liegen gestuft übereinander, das Erz als waagrechte Lage.
				_fels(st, 1.3, Vector3(0.0, 0.38, 0.0), Vector3(0.0, 0.3, 0.03), Vector3(1.2, 0.4, 1.02), STEIN[0], s + 1, 6, 9, 5, _ader(Vector3(0.12, 1.0, 0.1), 0.1, 0.2, erz_a), 0.3)
				_fels(st, 1.0, Vector3(0.2, 0.92, -0.08), Vector3(0.0, 1.1, -0.04), Vector3(1.15, 0.38, 1.0), STEIN[1], s + 2, 5, 8, 4, _ader(Vector3(-0.1, 1.0, 0.15), -0.05, 0.2, erz_b))
				_fels(st, 0.64, Vector3(-0.15, 1.36, 0.1), Vector3(0.03, 2.0, 0.0), Vector3(1.1, 0.4, 1.0), STEIN[2], s + 3, 4, 7, 4, {}, 0.45)
				_fels(st, 0.52, Vector3(1.38, 0.3, 0.62), Vector3(0.1, 0.5, 0.1), Vector3(1.1, 0.7, 1.0), STEIN[1], s + 4, 4, 7, 3, _ader(Vector3(0.3, 0.9, 0.2), 0.1, 0.14, erz_a))
				_fels(st, 0.44, Vector3(-1.35, 0.26, -0.45), Vector3(0.2, 1.3, 0.1), Vector3(1.15, 0.7, 1.0), STEIN[2], s + 5, 4, 6, 3, {}, 0.3)
				_fels(st, 0.34, Vector3(-0.9, 0.18, 0.95), Vector3(0.3, 0.7, 0.2), Vector3(1.2, 0.7, 1.0), STEIN[0], s + 9, 3, 6, 3)
			else:
				# Aufragende Platten: zwei schräge Schollen lehnen aneinander.
				_fels(st, 1.0, Vector3(-0.2, 0.85, 0), Vector3(0.0, 0.7, 0.22), Vector3(0.82, 1.25, 1.05), STEIN[2], s + 1, 6, 9, 5, _ader(Vector3(0.75, 0.45, 0.3), 0.1, 0.14, erz_a))
				_fels(st, 0.85, Vector3(0.8, 0.62, 0.2), Vector3(0.0, 0.3, -0.3), Vector3(0.85, 1.1, 1.0), STEIN[0], s + 2, 5, 8, 4, _ader(Vector3(0.7, 0.55, -0.2), -0.1, 0.13, erz_a), 0.2)
				_fels(st, 0.66, Vector3(-1.05, 0.38, 0.55), Vector3(0.2, 1.4, 0), Vector3(1.15, 0.8, 1.0), STEIN[1], s + 3, 4, 7, 4, _ader(Vector3(0.2, 0.8, 0.6), 0.15, 0.12, erz_b))
				_fels(st, 0.58, Vector3(0.35, 0.3, -0.95), Vector3(0.1, 0.5, 0.2), Vector3(1.2, 0.8, 1.0), STEIN[1], s + 4, 4, 7, 3)
				_fels(st, 0.5, Vector3(0.9, 0.28, 0.95), Vector3(0.4, 0.2, 0.1), Vector3(1.1, 0.75, 1.0), STEIN[2], s + 5, 4, 6, 3, {}, 0.3)
				_fels(st, 0.34, Vector3(-0.85, 0.2, -0.75), Vector3(0.3, 1.1, 0.2), Vector3(1.1, 0.85, 1.0), STEIN[0], s + 9, 3, 6, 3)
			# Erzbrocken am Fuß zeigen die Farbe des Erzes klar.
			_fels(st, 0.22, Vector3(0.38, 0.13, 1.18), Vector3(0.3, 0.2, 0), Vector3(1.2, 0.8, 1.0), erz_a, s + 6, 2, 5, 2)
			_fels(st, 0.17, Vector3(-0.5, 0.1, 1.22), Vector3(0.1, 1.2, 0.3), Vector3(1.1, 0.8, 1.0), erz_a, s + 7, 2, 5, 2)
			_fels(st, 0.19, Vector3(1.5, 0.11, 0.95), Vector3(0.2, 0.9, 0.3), Vector3(1.1, 0.8, 1.0), erz_b, s + 8, 2, 5, 2)
			_geroell(st, 6, 1.95, s)
			# Karges Gras in den Fugen am Fuß.
			for k in 3:
				var a := k * 2.2 + 0.8 + v
				_bueschel(st, 5, 0.1, 0.16, 0.3, Color("#8a9462"), Color("#a6ac72"), 140 + k + v * 3, 0.16, 0.026, Vector3(cos(a) * 1.55, 0.0, sin(a) * 1.4))
		HALB:
			# Angebrochen: der Hauptblock ist halb weg, das Erzband liegt offen, viel Geröll.
			_fels(st, 0.82, Vector3(-0.15, 0.45, -0.1), Vector3(0.2, 0.4 + v, 0.1), Vector3(1.15, 0.9, 1.0), STEIN[0], s + 1, 6, 9, 5, _ader(Vector3(0.45, 0.75, 0.5), 0.1, 0.22, erz_a))
			_fels(st, 0.55, Vector3(0.82, 0.3, 0.4), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.85, 1.0), STEIN[1], s + 2, 4, 7, 4, _ader(Vector3(-0.3, 0.8, 0.5), 0.0, 0.16, erz_b))
			_fels(st, 0.45, Vector3(-0.92, 0.25, 0.5), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.8, 1.0), STEIN[2], s + 3, 3, 5, 3)
			_geroell(st, 9, 1.8, s, 3, erz_a)
		LEER:
			_fels(st, 1.1, Vector3(0, 0.0, 0), Vector3(0, s, 0), Vector3(1.1, 0.06, 1.0), _mal(STEIN[2], 0.94), s, 0, 7, 2)
			_geroell(st, 9, 1.45, s + 3, 4, erz_a)


## Lesestein: 0 einzeln, 1 zwei, 2 drei, 3 bemooster Findling, 4 geschichtete Platten, 5 Stein im Gras,
## 6 Kieselstreu (viele kleine), 7 Spitzstein (kleine aufrechte Stele mit Begleiter).
static func _stein(st: SurfaceTool, v: int) -> void:
	if v == 6:
		for k in 7:
			var a6 := k * 2.39996 + 0.7
			var d6 := 0.12 + 0.42 * sqrt((k + 0.5) / 7.0)
			var r6 := 0.06 + 0.07 * M.rausch(Vector3(k, 6, 1), 56)
			_fels(st, r6, Vector3(cos(a6) * d6, r6 * 0.45, sin(a6) * d6), Vector3(a6, a6 * 0.7, 0), Vector3(1.25, 0.7, 1.0), STEIN[k % 3], 180 + k, 1, 4, 2)
		return
	if v == 7:
		_fels(st, 0.32, Vector3(0, 0.34, 0), Vector3(0.08, 0.5, -0.1), Vector3(0.62, 1.4, 0.56), STEIN[2], 188, 4, 6, 3, {}, 0.25)
		_fels(st, 0.14, Vector3(0.3, 0.08, 0.16), Vector3(0.4, 1.2, 0), Vector3(1.2, 0.75, 1.0), STEIN[0], 189, 2, 4, 2)
		return
	if v == 4:
		_fels(st, 0.44, Vector3(0, 0.07, 0), Vector3(0.0, 0.3, 0.04), Vector3(1.25, 0.3, 1.0), STEIN[1], 75, 3, 6, 3)
		_fels(st, 0.36, Vector3(0.05, 0.2, 0.03), Vector3(0.05, 1.1, 0.0), Vector3(1.2, 0.3, 0.95), STEIN[0], 76, 3, 6, 3)
		_fels(st, 0.25, Vector3(-0.03, 0.31, -0.02), Vector3(0.0, 2.0, 0.06), Vector3(1.15, 0.32, 1.0), STEIN[2], 77, 3, 5, 3, {}, 0.5)
		_fels(st, 0.13, Vector3(0.52, 0.06, 0.24), Vector3(0.4, 0.7, 0), Vector3(1.2, 0.6, 1.0), STEIN[0], 78, 2, 4, 2)
		return
	if v == 5:
		_fels(st, 0.3, Vector3(0, 0.15, 0), Vector3(0.1, 0.9, 0.1), Vector3(1.2, 0.75, 1.0), STEIN[2], 79, 4, 6, 3, {}, 0.4)
		_bueschel(st, 7, 0.1, 0.18, 0.36, Color("#7a965a"), Color("#93b066"), 84, 0.2, 0.028, Vector3(0.34, 0, 0.1))
		_bueschel(st, 5, 0.08, 0.14, 0.26, Color("#7c9858"), Color("#9ab46a"), 85, 0.2, 0.026, Vector3(-0.3, 0, -0.16))
		return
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

## Lehmstich: Ringe von außen nach innen als [Radius, Höhe]; das Band zwischen zwei Ringen trägt die Farbe aus
## GRUBE_BAND. Erst der trockene Hang, dann der Kamm, darunter Stich, Absatz, Stich und nasser Grund: So liest sich
## die Grube als ausgestochen statt als kleiner Vulkan.
const GRUBE: Array = [
	[[1.9, 0.0], [1.5, 0.5], [1.22, 0.78], [1.06, 0.46], [0.8, 0.42], [0.68, 0.14]],
	[[1.88, 0.0], [1.62, 0.3], [1.42, 0.44], [1.28, 0.24], [1.0, 0.21], [0.9, 0.06]],
	[[1.8, 0.0], [1.68, 0.1], [1.56, 0.15], [1.44, 0.08], [1.24, 0.07], [1.1, 0.04]],
]
## Halbmesser des Grubenbodens samt Absatz: So weit muss das Gelände darunter bleiben.
const GRUBE_RADIUS := 1.25
## So tief steckt der äußere Rand im Boden, damit er auf welligem Gelände nicht schwebt.
const GRUBE_SOCKEL := -0.25
const GRUBE_BAND: Array = [Color("#a5604a"), Color("#c98a6a"), Color("#8f4a37"), Color("#a65c44"), Color("#74392c")]
## Nasser Grund; die leere Grube ist ausgetrocknet und heller.
const GRUBE_GRUND: Array = [Color("#5f3128"), Color("#683930"), Color("#7f4d3d")]
const GRUBE_SEG := 9
## Nach vorn (+X) ist der Ringwall offen: Anteil der Höhe, der dort stehen bleibt.
const GRUBE_OFFEN := 0.25
## Gestochene Lehmziegel neben der Grube, je Stufe; daran sieht man den Vorrat.
const GRUBE_ZIEGEL: Array = [6, 3, 0]
const ZIEGEL_TON: Array = [Color("#b5583c"), Color("#c46a4a")]
const ZIEGEL_MASS := Vector3(0.42, 0.18, 0.24)


static func _grube(st: SurfaceTool, stufe: int, g: float, salz: int) -> void:
	var ringe: Array = []
	for r in GRUBE[stufe].size():
		var form: Array = GRUBE[stufe][r]
		var ring: Array = []
		for k in GRUBE_SEG:
			var a := k * TAU / GRUBE_SEG
			var j := 0.88 + 0.24 * M.rausch(Vector3(k, salz, 0), 11)
			# Nach innen folgt jeder Stich seiner eigenen Linie, damit die Absätze verschieden breit ausfallen.
			j = lerpf(j, 0.9 + 0.2 * M.rausch(Vector3(k, salz, r >> 1), 15), float(r) / GRUBE[stufe].size())
			var h: float = form[1] * (0.86 + 0.28 * M.rausch(Vector3(k, salz, 1), 12))
			h *= lerpf(1.0, GRUBE_OFFEN, smoothstep(0.45, 0.95, cos(a)))
			ring.append(Vector3(cos(a) * form[0] * g * j, maxf(h, 0.03) if r > 0 else GRUBE_SOCKEL, sin(a) * form[0] * g * j))
		ringe.append(ring)
	for r in ringe.size() - 1:
		for k in GRUBE_SEG:
			var n := (k + 1) % GRUBE_SEG
			var f := (M.rausch(Vector3(k, salz, r + 2), 13) - 0.5) * 0.16
			M.tri_oben(st, ringe[r][k], ringe[r][n], ringe[r + 1][k], M.heller(GRUBE_BAND[r], f))
			M.tri_oben(st, ringe[r][n], ringe[r + 1][n], ringe[r + 1][k], M.heller(GRUBE_BAND[r], f + 0.04))
	var innen: Array = ringe.back()
	var mitte := Vector3(0, GRUBE[stufe].back()[1], 0)
	for k in GRUBE_SEG:
		M.tri_oben(st, innen[k], innen[(k + 1) % GRUBE_SEG], mitte, M.heller(GRUBE_GRUND[stufe], (k % 3) * 0.05))


## Ziegel in Lagen zu drei, zwei, einem – wie auf dem Lehm-Bild der Rohstoffe.
static func _ziegel(st: SurfaceTool, n: int, wo: Vector3, dreh: float, salz: int) -> void:
	var lage := 0
	var breit := 3 if n > 3 else 2
	var platz := Transform3D(Basis(Vector3.UP, dreh), wo)
	while n > 0 and breit > 0:
		for k in mini(n, breit):
			var x := (k - (breit - 1) * 0.5) * (ZIEGEL_MASS.x + 0.05)
			var schief := (M.rausch(Vector3(k, lage, salz), 21) - 0.5) * 0.24
			M.add(st, M.box(ZIEGEL_MASS), platz * M.at(x, (lage + 0.5) * ZIEGEL_MASS.y, 0.0, Vector3(0, schief, 0)), ZIEGEL_TON[(k + lage) % 2], 0.0, 0.0, 0.06, salz + lage * 3 + k)
		n -= breit
		breit -= 1
		lage += 1


## Spaten, der im Kamm steckt.
static func _spaten(st: SurfaceTool, wo: Vector3, dreh: float) -> void:
	var x := Transform3D(Basis.from_euler(Vector3(0.22, dreh, 0.16)), wo)
	M.add(st, M.box(Vector3(0.2, 0.26, 0.04)), x * M.at(0, 0.06, 0), STEIN[2], 0.0, 0.0, 0.05)
	M.add(st, M.cyl(0.028, 0.034, 0.78, 5), x * M.at(0, 0.56, 0), STOPPEL, 0.0, 0.0, 0.05)
	M.add(st, M.box(Vector3(0.22, 0.05, 0.06)), x * M.at(0, 0.96, 0), STOPPEL, 0.0, 0.0, 0.05)


static func _klumpen(st: SurfaceTool, n: int, radius: float, salz: int) -> void:
	for k in n:
		var a := k * 2.1 + salz * 0.9 + 0.4
		var r := 0.14 + 0.1 * M.rausch(Vector3(k, salz, 3), 14)
		M.add(st, M.ball(r, 4, 2), M.at(cos(a) * radius, r * 0.6, sin(a) * radius, Vector3(a, 0, a * 0.5), Vector3(1.2, 0.8, 1.0)), LEHM[k % 3], 0.0, r * 0.25, 0.07, salz + k)


static func _clay(st: SurfaceTool, v: int, stufe: int) -> void:
	var s := v * 9 + 2
	var g := 1.0 if v == 0 else 0.88
	_grube(st, stufe, g, s)
	_klumpen(st, [4, 3, 2][stufe], 1.9 * g, s)
	_ziegel(st, GRUBE_ZIEGEL[stufe], Vector3(1.55 * g, 0.0, 1.35 * g), 0.7 + v * 0.5, s)
	if stufe != LEER:
		var kamm: Array = GRUBE[stufe][2]
		_spaten(st, Vector3(-0.35, kamm[1] * 0.95, -kamm[0] * 0.98) * Vector3(g, 1.0, g), 0.5 + v)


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


## Halm mit nickender Ähre (aehre 0 = ohne). Wenige Flächen, damit ein Feld dicht stehen kann.
static func _halm(st: SurfaceTool, x: float, z: float, zufall: float, h: float, c_halm: Color, c_aehre: Color, aehre: float) -> void:
	var neig := Vector3((zufall - 0.5) * 0.3, 0, (M.rausch(Vector3(x, z, 1), 61) - 0.5) * 0.3)
	var fuss := Vector3(x, 0, z)
	var kopf := fuss + Vector3(neig.x * h, h, neig.z * h)
	var sway := 0.2
	_spitz(st, fuss, kopf, 0.032, _mal(c_halm, 0.88), c_halm, sway, zufall * 6.0)
	if aehre > 0.0:
		var nick := neig.normalized() if neig.length() > 0.01 else Vector3.RIGHT
		var mitte := kopf + Vector3(0, 0.05 * aehre, 0) + nick * 0.02
		_spitz(st, mitte, kopf + Vector3(0, 0.22 * aehre, 0) + nick * 0.09 * aehre, 0.066 * aehre, c_aehre, _mal(c_aehre, 1.06), sway, zufall * 3.0)
		_spitz(st, mitte, kopf - Vector3(0, 0.04, 0), 0.066 * aehre, c_aehre, c_halm, sway, zufall * 3.0)


static func _stoppel(st: SurfaceTool, x: float, z: float, zufall: float) -> void:
	_spitz(st, Vector3(x, 0, z), Vector3(x + (zufall - 0.5) * 0.05, 0.12 + zufall * 0.06, z + (0.5 - zufall) * 0.05), 0.034, _mal(STOPPEL, 0.86), STOPPEL, 0.0, zufall * 6.0)


## Garbe: gebundenes Bündel, steht; unten gespreizt, oben der Ährenschopf.
static func _garbe(st: SurfaceTool, x: float, z: float) -> void:
	_teil(st, _rohr(0.16, 0.31, 0.68, 6), M.at(x, 0.34, z), _mal(HALM, 0.86), HALM, 0.0, 0.03, 0.07, 3, 0.05)
	_teil(st, _rohr(0.33, 0.16, 0.3, 6), M.at(x, 0.83, z), HALM, AEHRE, 0.0, 0.04, 0.07, 4, 0.1)
	_scheibe(st, M.at(x, 0.98, z), 0.33, 6, _mal(AEHRE, 1.04), AEHRE, 0.3)
	M.add(st, _rohr(0.175, 0.185, 0.07, 6), M.at(x, 0.66, z), Color("#a47a50"), 0.0, 0.0, 0.03)
	for k in 5:
		var a := k * TAU / 5.0 + 0.4
		_spitz(st, Vector3(x + cos(a) * 0.2, 0.9, z + sin(a) * 0.2), Vector3(x + cos(a) * 0.3, 1.06 + (k % 2) * 0.04, z + sin(a) * 0.3), 0.06, AEHRE, _mal(AEHRE, 1.07))


static func _grain(st: SurfaceTool, v: int, stufe: int) -> void:
	var pl := _plaetze(46, 0.88, v)
	for p: Vector3 in pl:
		var gemaeht: bool = stufe == LEER or (stufe == HALB and p.x > -0.05)
		if gemaeht:
			_stoppel(st, p.x, p.z, p.y)
		else:
			_halm(st, p.x, p.z, p.y, 0.86 + p.y * 0.2, _mal(HALM, 1.0 + (p.y - 0.5) * 0.12), _mal(AEHRE, 1.0 + (0.5 - p.y) * 0.08), 1.0)
	if stufe == HALB:
		_garbe(st, 0.5, 0.15)


## Wachsendes Korn: 0 Keimling, 1 halbhoch und grün, 2 fast reif.
static func _saat(st: SurfaceTool, phase: int) -> void:
	var pl := _plaetze(46, 0.88, 0)
	var h: float = [0.2, 0.55, 0.84][phase]
	var c: Color = [SAATGRUEN, SAATGRUEN.lerp(HALM, 0.25), SAATGRUEN.lerp(HALM, 0.65)][phase]
	for p: Vector3 in pl:
		_halm(st, p.x, p.z, p.y, h * (0.85 + p.y * 0.3), _mal(c, 1.0 + (p.y - 0.5) * 0.14), c.lerp(AEHRE, 0.5), [0.0, 0.0, 0.8][phase])


# --- Schaf --------------------------------------------------------------------------------------

static func _schaf(st: SurfaceTool, v: int, stufe: int) -> void:
	var fell := FELL_DUNKEL if v == 0 else FELL_HELL
	var huf := Color("#3d322b") if v == 0 else Color("#8f7f6c")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_teil(st, _rohr(0.05, 0.038, 0.3, 4), M.at(sx * 0.18, 0.27, sz * 0.29), fell, fell, 0.0, 0.0, 0.04, 0, 0.0)
			M.add(st, M.cyl(0.04, 0.048, 0.12, 4), M.at(sx * 0.18, 0.06, sz * 0.29), huf, 0.0, 0.0, 0.03)
	var wolle_u := _mal(WOLLE, 0.84)
	# Rumpf: geschoren schlank, mit Wolle rund und in Büscheln.
	if stufe != VOLL:
		_teil(st, M.ball(0.33, 6, 3), M.at(0, 0.6, 0, Vector3.ZERO, Vector3(0.82, 0.8, 1.45)), _mal(GESCHOREN, 0.88), GESCHOREN, 0.0, 0.015, 0.04, v, 0.1)
	if stufe == VOLL:
		_teil(st, M.ball(0.44, 7, 4), M.at(0, 0.67, -0.03, Vector3.ZERO, Vector3(0.9, 0.84, 1.2)), wolle_u, WOLLE, 0.0, 0.05, 0.05, v + 1, 0.12)
		_teil(st, M.ball(0.24, 5, 3), M.at(0.0, 0.93, -0.3), wolle_u, WOLLE, 0.0, 0.03, 0.05, v + 4, 0.12)
		_teil(st, M.ball(0.22, 5, 3), M.at(0.05, 0.95, 0.18), wolle_u, WOLLE, 0.0, 0.03, 0.05, v + 5, 0.12)
		_teil(st, M.ball(0.15, 5, 2), M.at(0, 1.0, 0.5), wolle_u, WOLLE, 0.0, 0.03, 0.05, v + 2, 0.12)
	elif stufe == HALB:
		_teil(st, M.ball(0.42, 7, 4), M.at(0, 0.67, -0.24, Vector3.ZERO, Vector3(0.9, 0.84, 0.72)), wolle_u, WOLLE, 0.0, 0.05, 0.05, v + 1, 0.12)
		_teil(st, M.ball(0.22, 5, 3), M.at(0.0, 0.94, -0.36), wolle_u, WOLLE, 0.0, 0.03, 0.05, v + 4, 0.12)
	# Hals, Kopf mit Schnauze, hängende Ohren, Schwanz.
	var hals: Color = fell if stufe == VOLL else GESCHOREN
	_ast(st, Vector3(0, 0.62, 0.34), Vector3(0, 0.84, 0.56), 0.13, 0.1, _mal(hals, 0.9), hals, 0.0, 5, v)
	_teil(st, M.ball(0.17, 5, 3), M.at(0, 0.84, 0.6, Vector3(0.4, 0, 0), Vector3(0.82, 0.92, 1.3)), _mal(fell, 0.9), fell, 0.0, 0.01, 0.04, v + 3, 0.1)
	_teil(st, M.ball(0.095, 4, 2), M.at(0, 0.76, 0.78, Vector3(0.4, 0, 0), Vector3(0.9, 0.8, 1.1)), _mal(fell, 0.82), _mal(fell, 0.92), 0.0, 0.0, 0.03, v + 6, 0.06)
	for sx in [-1.0, 1.0]:
		_spitz(st, Vector3(sx * 0.11, 0.93, 0.5), Vector3(sx * 0.29, 0.83, 0.46), 0.05, fell, _mal(fell, 0.85))
	var hinten := -0.52 if stufe != LEER else -0.47
	_teil(st, M.ball(0.085, 4, 2), M.at(0, 0.7, hinten), wolle_u if stufe != LEER else _mal(GESCHOREN, 0.9), WOLLE if stufe != LEER else GESCHOREN, 0.0, 0.01, 0.04, v + 7, 0.1)


# --- Bodendecker --------------------------------------------------------------------------------

## Büschel aus spitzen Blättern, die sich nach außen neigen.
static func _bueschel(st: SurfaceTool, n: int, radius: float, h0: float, h1: float, c_fuss: Color, c_spitze: Color, salz: int, sway := 0.22, r := 0.03, mitte := Vector3.ZERO) -> void:
	for p: Vector3 in _plaetze(n, radius, salz):
		var h := lerpf(h0, h1, p.y)
		var f := 1.0 + (p.y - 0.5) * 0.22
		var fuss := mitte + Vector3(p.x, 0, p.z)
		var spitze := fuss + Vector3(p.x * 0.9 + (p.y - 0.5) * 0.14, h, p.z * 0.9 + (0.5 - p.y) * 0.14)
		_spitz(st, fuss, spitze, r, _mal(c_fuss, f), _mal(c_spitze, f), sway, p.y * 6.0)


## Busch: 0 runder Laubbusch, 1 dunkler Wacholder, 2 heller kleiner, 3 Beerenbusch, 4 dürrer Busch (Lehmland),
## 5 blühender Busch, 6 Haselstrauch (mehrere Ruten, oben belaubt, gut mannshoch), 7 Ginster (grüne Ruten,
## gelb blühend).
static func _busch(st: SurfaceTool, v: int) -> void:
	var sway := 0.03
	match v:
		7:
			for k in 10:
				var a7 := k * 2.39996 + 0.3
				var l7 := 0.75 + 0.45 * M.rausch(Vector3(k, 7, 1), 87)
				var aus := 0.2 + 0.36 * sqrt((k + 0.5) / 10.0)
				var fuss7 := Vector3(cos(a7) * 0.06, 0, sin(a7) * 0.06)
				var kopf7 := Vector3(cos(a7) * aus, l7, sin(a7) * aus)
				_spitz(st, fuss7, kopf7, 0.035, Color("#5f7a48"), Color("#7f9a58"), 0.08, k)
				for j in 3:
					var p7 := fuss7.lerp(kopf7, 0.5 + j * 0.2)
					var b7 := a7 + 1.6 + j * 2.1
					_spitz(st, p7, p7 + Vector3(cos(b7) * 0.07, 0.09, sin(b7) * 0.07), 0.04, _mal(GINSTER, 0.9), GINSTER, 0.08, j + k)
		6:
			var kugeln: Array = []
			for k in 6:
				var a6 := k * TAU / 6.0 + 0.35 + (k % 2) * 0.2
				var l6 := 1.25 + 0.4 * M.rausch(Vector3(k, 6, 1), 83)
				var kopf6 := Vector3(cos(a6) * l6 * 0.42, l6, sin(a6) * l6 * 0.42)
				_ast(st, Vector3(cos(a6) * 0.07, -0.02, sin(a6) * 0.07), kopf6, 0.04, 0.02, _mal(RINDE_HELL, 0.85), RINDE_HELL, sway, 4, k)
				kugeln.append([kopf6.x * 0.9, kopf6.y + 0.08, kopf6.z * 0.9, 0.36 + 0.1 * (k % 2), 0.9, 5, 3])
			kugeln.append([0.0, 1.45, 0.0, 0.5, 0.9, 6, 3])
			_krone(st, Transform3D.IDENTITY, kugeln, KRONE_LAUB, sway, 16, 2)
		0:
			_krone(st, Transform3D.IDENTITY, [
				[0.0, 0.42, 0.0, 0.55, 0.82, 6, 3],
				[0.47, 0.32, 0.2, 0.4, 0.85, 5, 3],
				[-0.44, 0.28, -0.15, 0.36, 0.85, 5, 3],
				[0.05, 0.26, -0.42, 0.3, 0.85, 5, 2],
			], KRONE_LAUB, sway, 11, 3)
		1:
			for k in 3:
				var a := k * TAU / 3.0 + 0.3
				var h: float = [1.05, 0.8, 0.62][k]
				var d := 0.0 if k == 0 else 0.3
				_teil(st, _rohr(0.0, 0.3 - k * 0.04, h, 5), M.at(cos(a) * d, h / 2.0, sin(a) * d, Vector3((k - 1) * 0.07, k, 0)), FICHTE[0], FICHTE[3], sway, 0.045, 0.06, 20 + k, 0.1)
		2:
			_krone(st, Transform3D.IDENTITY, [
				[0.0, 0.3, 0.0, 0.4, 0.85, 6, 3],
				[0.32, 0.22, 0.14, 0.28, 0.85, 5, 2],
				[-0.3, 0.2, -0.1, 0.24, 0.85, 5, 2],
			], KRONE_BIRKE, sway, 12, 2)
		3:
			var ballen: Array = [
				[0.0, 0.4, 0.0, 0.5, 0.85, 6, 3],
				[0.42, 0.3, 0.15, 0.36, 0.85, 5, 3],
				[-0.38, 0.3, 0.1, 0.36, 0.85, 5, 3],
			]
			_krone(st, Transform3D.IDENTITY, ballen, KRONE_EICHE, sway, 13)
			for k in 9:
				var a2 := k * 2.4 + 0.5
				var hb := 0.25 + 0.45 * M.rausch(Vector3(k, 3, 1), 71)
				var rb := 0.5 * sqrt(maxf(0.05, 1.0 - pow((hb - 0.4) / 0.5, 2.0))) + 0.12
				M.add(st, M.ball(0.05, 4, 2), M.at(cos(a2) * rb, hb, sin(a2) * rb * 0.85), BEERE, sway, 0.0, 0.06, k)
		5:
			var rund: Array = [
				[0.0, 0.44, 0.0, 0.52, 0.85, 7, 4],
				[0.44, 0.3, 0.18, 0.36, 0.85, 6, 3],
				[-0.4, 0.3, -0.12, 0.38, 0.85, 6, 3],
			]
			_krone(st, Transform3D.IDENTITY, rund, KRONE_LAUB, sway, 15, 2)
			for k in 11:
				var a5 := k * 2.39996 + 0.3
				var hy := 0.25 + 0.7 * M.rausch(Vector3(k, 5, 1), 73)
				var e: Array = rund[k % 3]
				var d := Vector3(cos(a5) * sqrt(1.0 - hy * hy), hy * 0.85, sin(a5) * sqrt(1.0 - hy * hy)) * (float(e[3]) + 0.015)
				_kopf(st, "stern", Vector3(float(e[0]) + d.x, float(e[1]) + d.y, float(e[2]) + d.z), 0.07, BLUETE[0] if k % 3 != 0 else BLUETE[2], Color("#e0b653"), sway, k * 1.7)
		4:
			for k in 7:
				var a3 := k * TAU / 7.0 + 0.2
				var l := 0.55 + 0.3 * M.rausch(Vector3(k, 4, 1), 72)
				var spitze := Vector3(cos(a3) * l * 0.62, l * 0.85, sin(a3) * l * 0.62)
				_spitz(st, Vector3(cos(a3) * 0.05, 0, sin(a3) * 0.05), spitze, 0.035, _mal(RINDE_HELL, 0.9), Color("#9a8a5c"), sway, k)
				if k % 2 == 0:
					_teil(st, M.ball(0.13, 4, 2), M.at(spitze.x * 0.85, spitze.y * 0.9, spitze.z * 0.85, Vector3(0, k, 0), Vector3(1.2, 0.7, 1.2)), Color("#8a8a55"), Color("#a9a468"), sway, 0.02, 0.06, 30 + k, 0.12)


## Blütenkopf. typ: stern (flach, helle Mitte), kelch (Mohn), kerze (Lupine), dolde (Schirm), glocke (hängt).
static func _kopf(st: SurfaceTool, typ: String, p: Vector3, r: float, c: Color, c_mitte: Color, sway: float, salz: float) -> void:
	match typ:
		"stern":
			# Fünf einzelne Blütenblätter mit Lücken um eine leicht erhabene Mitte.
			var xs := M.at(p.x, p.y, p.z, Vector3(sin(salz) * 0.35, salz, cos(salz) * 0.35))
			var mitte := xs * Vector3(0, 0.014, 0)
			var innen := xs * Vector3(0, -1, 0)
			for k in 5:
				var a := salz + k * TAU / 5.0
				var f := 1.0 + ((k % 2) * 2 - 1) * 0.04
				var spitze := xs * Vector3(cos(a) * r, -0.008, sin(a) * r)
				var li := xs * Vector3(cos(a - 0.44) * r * 0.66, 0.0, sin(a - 0.44) * r * 0.66)
				var re := xs * Vector3(cos(a + 0.44) * r * 0.66, 0.0, sin(a + 0.44) * r * 0.66)
				_tri(st, mitte, li, spitze, c_mitte, _mal(c, f), _mal(c, f * 1.05), innen, sway)
				_tri(st, mitte, spitze, re, c_mitte, _mal(c, f * 1.05), _mal(c, f * 0.95), innen, sway)
		"dolde":
			_scheibe(st, M.at(p.x, p.y, p.z, Vector3(sin(salz) * 0.2, salz, cos(salz) * 0.2)), r, 6, c, _mal(c, 0.9), salz, sway)
		"kelch":
			_teil(st, _rohr(r, r * 0.3, r * 0.9, 5), M.at(p.x, p.y + r * 0.4, p.z, Vector3(0, salz, 0)), _mal(c, 0.82), c, sway, 0.0, 0.05, int(salz * 10.0), 0.0)
			_scheibe(st, M.at(p.x, p.y + r * 0.6, p.z), r * 0.82, 5, c_mitte, _mal(c, 1.06), salz, sway)
		"kerze":
			_spitz(st, p - Vector3(0, r * 0.6, 0), p + Vector3(0, r * 3.4, 0), r * 0.6, c, _mal(c, 1.18), sway, salz)
		"glocke":
			_spitz(st, p - Vector3(sin(salz) * r, r * 1.2, cos(salz) * r), p, r * 0.75, _mal(c, 1.1), c, sway, salz)


## Blumen: 0 Margeriten, 1 Butterblumen, 2 rosa Kelche, 3 blaue Glocken und Kerzen, 4 Mohn, 5 bunte Wiesenecke,
## 6 Kornblumen mit Kamille, 7 hohe Schafgarbe (weiße Dolden).
static func _blume(st: SurfaceTool, v: int) -> void:
	var sway := 0.18
	var stiel := Color("#7f9a58")
	var n: int = [7, 8, 6, 7, 5, 9, 8, 5][v]
	var pl := _plaetze(n, 0.34 if v != 5 else 0.45, 40 + v)
	for k in pl.size():
		var p: Vector3 = pl[k]
		var h: float = [0.3, 0.24, 0.3, 0.36, 0.46, 0.34, 0.36, 0.5][v] + p.y * 0.16
		var kopf := Vector3(p.x + (p.y - 0.5) * 0.08, h, p.z + (0.5 - p.y) * 0.08)
		_spitz(st, Vector3(p.x, 0, p.z), kopf, 0.016, _mal(stiel, 0.9), stiel, sway, p.y * 6.0)
		_spitz(st, Vector3(p.x, 0.0, p.z), Vector3(p.x + cos(p.y * 9.0) * 0.12, 0.1, p.z + sin(p.y * 9.0) * 0.12), 0.03, _mal(stiel, 0.92), _mal(stiel, 1.08), sway)
		var s := p.y * 7.0 + k
		match v:
			0:
				_kopf(st, "stern", kopf, 0.085, BLUETE[0], Color("#e0b653"), sway, s)
			1:
				_kopf(st, "stern", kopf, 0.065, BLUETE[1], Color("#c9963c"), sway, s)
			2:
				_kopf(st, "kelch", kopf, 0.07, BLUETE[2], Color("#f0dcc0"), sway, s)
			3:
				_kopf(st, "kerze" if k % 3 != 0 else "glocke", kopf, 0.055 if k % 3 != 0 else 0.07, BLAUBLUETE if k % 2 == 0 else _mal(BLAUBLUETE, 1.12), Color.WHITE, sway, s)
			4:
				_kopf(st, "kelch", kopf, 0.095, MOHN, Color("#4a3a34"), sway, s)
			6:
				if k % 2 == 0:
					_kopf(st, "stern", kopf, 0.075, KORNBLUME, Color("#5a5f8c"), sway, s)
				else:
					_kopf(st, "stern", kopf, 0.06, BLUETE[0], Color("#e0b653"), sway, s)
			7:
				_kopf(st, "dolde", kopf, 0.12, Color("#efe9d8"), Color.WHITE, sway, s)
				_kopf(st, "dolde", kopf + Vector3(cos(s) * 0.09, -0.05, sin(s) * 0.09), 0.075, Color("#e6dfca"), Color.WHITE, sway, s + 1.0)
			5:
				match k % 4:
					0:
						_kopf(st, "dolde", kopf, 0.11, Color("#efe9d8"), Color.WHITE, sway, s)
					1:
						_kopf(st, "stern", kopf, 0.065, BLUETE[1], Color("#c9963c"), sway, s)
					2:
						_kopf(st, "kerze", kopf, 0.05, BLAUBLUETE, Color.WHITE, sway, s)
					3:
						_kopf(st, "stern", kopf, 0.075, BLUETE[2], Color("#f0dcc0"), sway, s)
	if v == 5:
		_bueschel(st, 8, 0.4, 0.2, 0.36, Color("#7c9858"), Color("#96b068"), 45, sway)


## Heidekraut: dunkles Polster mit vielen kleinen Blütenkerzen. 0 mittel, 1 klein, 2 groß, 3 flacher Teppich,
## 4 hoher, aufrechter Heidebusch.
static func _heidekraut(st: SurfaceTool, v: int) -> void:
	if v == 4:
		var dunkel := Color("#667650")
		_teil(st, M.ball(0.36, 6, 3), M.at(0, 0.3, 0, Vector3.ZERO, Vector3(1.0, 0.9, 0.92)), _mal(dunkel, 0.84), dunkel, 0.0, 0.05, 0.07, 75, 0.1)
		var orte := _plaetze(34, 0.3, 55)
		for k in orte.size():
			var q: Vector3 = orte[k]
			var rand := clampf(Vector2(q.x, q.z).length() / 0.3, 0.0, 1.0)
			var fuss4 := Vector3(q.x, 0.3 + 0.3 * (1.0 - rand * rand), q.z)
			var c4: Color = HEIDE[k % 3]
			if k % 7 == 3:
				c4 = c4.lerp(Color("#e6dcd2"), 0.45)
			_spitz(st, fuss4 - Vector3(0, 0.06, 0), fuss4 + Vector3(q.x * 0.4, 0.14 + q.y * 0.14, q.z * 0.4), 0.045, _mal(c4, 0.8), _mal(c4, 1.02), 0.1, q.y * 6.0)
		return
	var g := [1.0, 0.8, 1.2, 1.0][v] as float
	var flach := 0.62 if v == 3 else 1.0
	var gruen := Color("#667650")
	_teil(st, M.ball(0.44 * g, 6, 3), M.at(0, 0.2 * g * flach, 0, Vector3.ZERO, Vector3(1.2 if v != 3 else 1.6, 0.5 * flach, 1.0 if v != 3 else 1.35)), _mal(gruen, 0.86), gruen, 0.0, 0.05 * g, 0.07, 70 + v, 0.1)
	if v != 1:
		_teil(st, M.ball(0.3 * g, 5, 2), M.at(0.34 * g, 0.16 * g * flach, 0.22 * g, Vector3(0, v, 0), Vector3(1.15, 0.5 * flach, 1.0)), _mal(gruen, 0.9), _mal(gruen, 1.06), 0.0, 0.04 * g, 0.07, 73 + v, 0.1)
	var pl := _plaetze(30 if v != 1 else 20, (0.42 if v != 3 else 0.6) * g, 50 + v)
	for k in pl.size():
		var p: Vector3 = pl[k]
		var h: float = (0.2 + p.y * 0.2) * (0.8 if v == 3 else 1.0)
		var c: Color = HEIDE[(k + v) % 3]
		if k % 7 == 3:
			c = c.lerp(Color("#e6dcd2"), 0.45)
		var fuss := Vector3(p.x, 0.2 * g * flach, p.z)
		_spitz(st, fuss, fuss + Vector3((p.y - 0.5) * 0.14, h, (0.5 - p.y) * 0.14), 0.05, _mal(c, 0.86), _mal(c, 1.1), 0.1, p.y * 6.0)


## Gras: 0 kurzes frisches Büschel, 1 trockenes hohes, 2 üppiger Horst mit Rispen, 3 breiter niedriger Teppich,
## 4 Horst mit Wiesenblumen, 5 langes Gras, vom Wind zur Seite gelegt, 6 lockere Halme mit nickenden Samenständen.
static func _gras(st: SurfaceTool, v: int) -> void:
	match v:
		5:
			for p: Vector3 in _plaetze(12, 0.17, 88):
				var h5 := 0.34 + p.y * 0.24
				var f5 := 1.0 + (p.y - 0.5) * 0.2
				var fuss5 := Vector3(p.x, 0, p.z)
				_spitz(st, fuss5, fuss5 + Vector3(0.24 + p.y * 0.16, h5, p.z * 0.6 + (p.y - 0.5) * 0.1), 0.03, _mal(Color("#7c965a"), f5), _mal(Color("#a2b46c"), f5), 0.24, p.y * 6.0)
		6:
			_bueschel(st, 9, 0.2, 0.18, 0.36, Color("#84985c"), Color("#a4ae6c"), 89)
			for k in 4:
				var a6 := k * 1.7 + 0.5
				var fuss6 := Vector3(cos(a6) * 0.07, 0, sin(a6) * 0.07)
				var knick := Vector3(cos(a6) * 0.2, 0.55 + k * 0.06, sin(a6) * 0.2)
				_spitz(st, fuss6, knick, 0.013, Color("#9aa468"), Color("#b7ab72"), 0.24, k)
				_spitz(st, knick + Vector3(0, 0.02, 0), knick + Vector3(cos(a6) * 0.16, -0.07, sin(a6) * 0.16), 0.034, Color("#cdbf88"), Color("#b7a772"), 0.24, k)
		0:
			_bueschel(st, 12, 0.16, 0.2, 0.4, Color("#7a965a"), Color("#93b066"), 80)
		1:
			_bueschel(st, 14, 0.2, 0.32, 0.6, Color("#9a9a60"), Color("#b9b070"), 81)
		2:
			_bueschel(st, 16, 0.22, 0.28, 0.52, Color("#72905a"), Color("#8fae64"), 82)
			for k in 3:
				var a := k * 2.1 + 0.4
				var fuss := Vector3(cos(a) * 0.08, 0, sin(a) * 0.08)
				var kopf := Vector3(cos(a) * 0.24, 0.72 + k * 0.07, sin(a) * 0.24)
				_spitz(st, fuss, kopf, 0.014, Color("#9aa468"), Color("#b9ad74"), 0.22, k)
				_spitz(st, kopf - Vector3(0, 0.02, 0), kopf + Vector3(cos(a) * 0.05, 0.17, sin(a) * 0.05), 0.035, Color("#c9b780"), Color("#d8c690"), 0.22, k)
		3:
			_bueschel(st, 22, 0.4, 0.12, 0.26, Color("#7c9858"), Color("#9ab46a"), 83, 0.2, 0.034)
		4:
			_bueschel(st, 13, 0.2, 0.2, 0.42, Color("#76935a"), Color("#94b166"), 86)
			for k in 3:
				var a4 := k * 2.3 + 0.9
				var kopf4 := Vector3(cos(a4) * 0.17, 0.44 + k * 0.05, sin(a4) * 0.17)
				_spitz(st, Vector3(cos(a4) * 0.05, 0, sin(a4) * 0.05), kopf4, 0.013, Color("#7f9a58"), Color("#8fae5c"), 0.2, k)
				_kopf(st, "stern", kopf4, 0.06, [BLUETE[0], BLUETE[1], BLAUBLUETE][k], Color("#e0b653"), 0.2, k * 2.1)


## Farnwedel: gebogenes, spitz zulaufendes Blatt vom Ursprung nach außen (Oberseite sichtbar).
static func _wedel(st: SurfaceTool, a: float, l: float, breite: float, hub: float, c0: Color, c1: Color, sway: float, mitte := Vector3.ZERO) -> void:
	var dir := Vector3(cos(a), 0, sin(a))
	var seite := Vector3(-sin(a), 0, cos(a))
	var li: Array = []
	var re: Array = []
	var farbe: Array = []
	for t in [0.0, 0.35, 0.7, 1.0]:
		var m: Vector3 = mitte + dir * (l * t) + Vector3(0, hub * sin(t * PI * 0.8) + 0.02, 0)
		var w: float = breite * pow(sin(clampf(t, 0.06, 1.0) * PI), 0.7)
		li.append(m - seite * w)
		re.append(m + seite * w)
		farbe.append(c0.lerp(c1, t))
	for k in 3:
		var innen: Vector3 = (li[k] + re[k + 1]) / 2.0 - Vector3(0, 3.0, 0)
		_tri(st, li[k], re[k], re[k + 1], farbe[k], _mal(farbe[k], 1.06), farbe[k + 1], innen, sway)
		if k < 2:
			_tri(st, li[k], re[k + 1], li[k + 1], _mal(farbe[k], 0.94), farbe[k + 1], _mal(farbe[k + 1], 0.94), innen, sway)


## Farn: 0 ausgewachsene Rosette, 1 junger heller Farn mit eingerollten Trieben, 2 großer Farn in zwei Lagen,
## 3 Farnnest aus drei kleinen Rosetten.
static func _farn(st: SurfaceTool, v := 0) -> void:
	if v == 3:
		var nester: Array = [[0.0, 0.0, 0.46, TANNE[1]], [0.5, 0.22, 0.34, TANNE[2]], [-0.34, 0.42, 0.3, FICHTE[2]]]
		for j in nester.size():
			var e: Array = nester[j]
			for k in 5:
				_wedel(st, k * TAU / 5.0 + j * 0.9, float(e[2]) + 0.06 * (k % 2), 0.09, 0.2 + 0.04 * (k % 2), e[3], TANNE[3] if j < 2 else BIRKENLAUB[0], 0.12, Vector3(e[0], 0, e[1]))
	elif v == 2:
		for k in 7:
			_wedel(st, k * TAU / 7.0 + 0.2, 0.74 + 0.12 * (k % 3), 0.15, 0.26 + 0.05 * (k % 2), FICHTE[1], TANNE[2 + k % 2], 0.12)
		for k in 5:
			_wedel(st, k * TAU / 5.0 + 0.7, 0.42 + 0.06 * (k % 2), 0.11, 0.46, TANNE[1], TANNE[3], 0.14)
	elif v == 0:
		for k in 8:
			_wedel(st, k * TAU / 8.0 + (k % 2) * 0.15, 0.62 + 0.14 * (k % 3), 0.13, 0.3 + 0.06 * (k % 2), TANNE[0], TANNE[2 + k % 2], 0.12)
	else:
		for k in 6:
			_wedel(st, k * TAU / 6.0 + 0.4, 0.4 + 0.08 * (k % 2), 0.1, 0.22, TANNE[2], BIRKENLAUB[0], 0.12)
		for k in 2:
			var x := 0.06 - k * 0.12
			_spitz(st, Vector3(x, 0, 0.02), Vector3(x * 1.6, 0.3 + k * 0.06, 0.05), 0.018, TANNE[2], BIRKENLAUB[0], 0.12)
			M.add(st, M.ball(0.04, 4, 2), M.at(x * 1.6, 0.32 + k * 0.06, 0.05), BIRKENLAUB[1], 0.12, 0.0, 0.05, k)


## Pilze: 0 braune Röhrlinge, 1 helle Schirmlinge, 2 rote Kappen mit hellen Tupfen, 3 Hexenring aus kleinen
## hellen Pilzen (ein Platz im Kreis bleibt frei).
static func _pilz(st: SurfaceTool, v: int) -> void:
	if v == 3:
		for k in 9:
			if k == 6:
				continue
			var a3 := k * TAU / 9.0 + 0.3
			var d3 := 0.44 + 0.07 * (M.rausch(Vector3(k, 3, 1), 76) - 0.5)
			var g3 := 0.6 + 0.5 * M.rausch(Vector3(k, 3, 2), 77)
			var h3 := 0.16 * g3
			var r3 := 0.085 * g3
			var x3 := cos(a3) * d3
			var z3 := sin(a3) * d3
			_teil(st, _rohr(r3 * 0.3, r3 * 0.4, h3, 4), M.at(x3, h3 / 2.0, z3, Vector3(0.0, k, (k % 3 - 1) * 0.12)), Color("#d8ccb0"), Color("#efe6d0"), 0.0, 0.0, 0.04, k, 0.0)
			_teil(st, M.ball(r3, 5, 2), M.at(x3, h3 + r3 * 0.1, z3, Vector3((k % 3 - 1) * 0.14, k, 0), Vector3(1.0, 0.5, 1.0)), Color("#b89a6c"), Color("#e2cfa2"), 0.0, 0.0, 0.05, 97 + k, 0.14)
		return
	if v == 2:
		var rot_u := Color("#9c4a40")
		var rot_o := Color("#c4685a")
		var orte: Array = [[0.0, 0.0, 1.0], [0.22, 0.1, 0.66], [-0.12, 0.2, 0.46]]
		for k in orte.size():
			var e2: Array = orte[k]
			var g2: float = e2[2]
			var h2 := 0.3 * g2
			var r2 := 0.17 * g2
			_teil(st, _rohr(r2 * 0.26, r2 * 0.36, h2, 5), M.at(e2[0], h2 / 2.0, e2[1], Vector3(0.0, k, (k - 1) * 0.1)), Color("#d8ccb0"), Color("#efe6d0"), 0.0, 0.0, 0.04, k, 0.0)
			var hut := M.at(e2[0], h2 + r2 * 0.1, e2[1], Vector3((k - 1) * 0.12, k, 0), Vector3(1.0, 0.6, 1.0))
			_teil(st, M.ball(r2, 7, 3), hut, rot_u, rot_o, 0.0, 0.0, 0.04, 95 + k, 0.14)
			for j in 5:
				var a2 := j * 2.39996 + k
				var hy := 0.35 + 0.5 * M.rausch(Vector3(j, k, 2), 74)
				var d2 := Vector3(cos(a2) * sqrt(1.0 - hy * hy), hy, sin(a2) * sqrt(1.0 - hy * hy))
				var tupf := Transform3D(Basis(Quaternion(Vector3.UP, d2)), d2 * (r2 + 0.004))
				_scheibe(st, hut * tupf, r2 * 0.16, 4, Color("#f4eedc"), Color("#efe6d0"), j)
		return
	var hut_u := Color("#7d5238") if v == 0 else Color("#c9b48c")
	var hut_o := Color("#a8754a") if v == 0 else Color("#e6d8b4")
	var stiel := Color("#e4d8bc")
	var teile: Array = [[0.0, 0.0, 1.0], [0.2, 0.08, 0.72], [-0.14, 0.16, 0.55], [0.05, -0.2, 0.42]]
	for k in teile.size():
		var e: Array = teile[k]
		var g: float = e[2]
		var h := (0.2 if v == 0 else 0.3) * g
		var r := (0.13 if v == 0 else 0.15) * g
		_teil(st, _rohr(r * 0.3, r * (0.48 if v == 0 else 0.3), h, 5), M.at(e[0], h / 2.0, e[1], Vector3(0.0, k, (k - 1.5) * 0.08)), _mal(stiel, 0.9), stiel, 0.0, 0.0, 0.04, k, 0.0)
		_teil(st, M.ball(r, 6, 2), M.at(e[0], h + r * 0.12, e[1], Vector3((k - 1.5) * 0.1, k, 0), Vector3(1.0, 0.55 if v == 0 else 0.34, 1.0)), hut_u, hut_o, 0.0, r * 0.08, 0.05, 90 + k, 0.14)


## Findling: 0 breiter, bemooster Block mit Begleiter, 1 aufrechter Stein, 2 gespaltener Block mit Gras im Spalt,
## 3 Steinmann (aufgeschichtete Wegmarke).
static func _findling(st: SurfaceTool, v: int) -> void:
	if v == 3:
		var lagen: Array = [[0.4, 0.2, 0.0, 0.0], [0.31, 0.52, 0.04, -0.02], [0.23, 0.77, -0.03, 0.02], [0.16, 0.96, 0.02, 0.0], [0.09, 1.1, 0.0, 0.01]]
		for k in lagen.size():
			var e: Array = lagen[k]
			_fels(st, e[0], Vector3(e[2], e[1], e[3]), Vector3(0.05 * (k % 2), k * 1.3, 0.04), Vector3(1.2, 0.55, 1.02), STEIN[k % 3], 190 + k, 3, 6, 3, {}, 0.3 if k == 0 else 0.0)
		_fels(st, 0.2, Vector3(0.62, 0.1, 0.25), Vector3(0.3, 0.5, 0), Vector3(1.2, 0.7, 1.0), STEIN[1], 196, 2, 5, 2)
		_fels(st, 0.15, Vector3(-0.55, 0.08, 0.38), Vector3(0.1, 1.4, 0.2), Vector3(1.1, 0.75, 1.0), STEIN[2], 197, 2, 4, 2)
		return
	if v == 2:
		_fels(st, 0.85, Vector3(-0.5, 0.55, 0), Vector3(0.05, 0.3, 0.16), Vector3(0.7, 1.05, 1.0), STEIN[1], 107, 6, 9, 5, {}, 0.35)
		_fels(st, 0.78, Vector3(0.52, 0.46, 0.08), Vector3(0.0, 1.9, -0.2), Vector3(0.72, 0.95, 1.05), STEIN[0], 108, 6, 8, 4, {}, 0.45)
		_fels(st, 0.26, Vector3(0.1, 0.12, 0.85), Vector3(0.3, 0.6, 0.1), Vector3(1.2, 0.75, 1.0), STEIN[2], 109, 3, 5, 3)
		_bueschel(st, 8, 0.12, 0.22, 0.44, Color("#7a965a"), Color("#93b066"), 87, 0.2, 0.03, Vector3(0.02, 0, 0.1))
		return
	if v == 0:
		_fels(st, 1.0, Vector3(0, 0.55, 0), Vector3(0.1, 0.5, 0.05), Vector3(1.3, 0.85, 1.05), STEIN[0], 101, 6, 9, 5, {}, 0.55)
		_fels(st, 0.5, Vector3(1.1, 0.25, 0.5), Vector3(0.2, 1.1, 0.1), Vector3(1.1, 0.8, 1.0), STEIN[1], 102, 3, 6, 3, {}, 0.3)
		_fels(st, 0.22, Vector3(-1.2, 0.1, 0.6), Vector3(0.4, 0.3, 0), Vector3(1.2, 0.75, 1.0), STEIN[2], 103, 2, 5, 2)
	else:
		_fels(st, 1.0, Vector3(0, 0.95, 0), Vector3(0.06, 0.8, -0.08), Vector3(0.62, 1.35, 0.5), STEIN[2], 104, 6, 9, 5, {}, 0.3)
		_fels(st, 0.4, Vector3(0.6, 0.2, 0.3), Vector3(0.2, 0.4, 0.1), Vector3(1.2, 0.8, 1.0), STEIN[0], 105, 3, 5, 3, {}, 0.4)
		_fels(st, 0.25, Vector3(-0.55, 0.12, 0.4), Vector3(0.1, 1.3, 0.1), Vector3(1.1, 0.8, 1.0), STEIN[1], 106, 2, 5, 2)


## Totholz: 0 alter, bemooster Stamm mit Bruchende, einem Aststumpf und zwei Pilzen, 1 abgebrochener, stehender
## Stamm mit Wurzelanlauf, Splitterkrone und Baumpilzen, 2 Reisighaufen aus kreuz und quer liegenden Ästen.
static func _totholz(st: SurfaceTool, v := 0) -> void:
	if v == 2:
		var hoelzer: Array = [RINDE, RINDE_HELL, ALTHOLZ, Color("#6b5a4a")]
		for k in 10:
			var a2 := k * 2.39996 + 0.4
			var l2 := 0.55 + 0.45 * M.rausch(Vector3(k, 2, 1), 78)
			var m2 := Vector3((M.rausch(Vector3(k, 2, 2), 79) - 0.5) * 0.5, 0.05 + k * 0.034, (M.rausch(Vector3(k, 2, 3), 80) - 0.5) * 0.4)
			var d2 := Vector3(cos(a2), (M.rausch(Vector3(k, 2, 4), 82) - 0.35) * 0.3, sin(a2)) * l2
			var c2: Color = hoelzer[k % 4]
			_ast(st, m2 - d2, m2 + d2, 0.045 - (k % 3) * 0.007, 0.022, _mal(c2, 0.88), c2, 0.0, 3, k)
			if k % 3 == 0:
				_spitz(st, m2 + d2 * 0.5, m2 + d2 * 0.5 + Vector3(-d2.z, 0.25, d2.x) * 0.45, 0.018, c2, _mal(c2, 1.1))
		for k in 4:
			var a4 := k * 1.9 + 1.0
			var p4 := Vector3(cos(a4) * 0.3, 0.14 + k * 0.06, sin(a4) * 0.26)
			_spitz(st, p4, p4 + Vector3(cos(a4 * 2.0) * 0.16, 0.03, sin(a4 * 2.0) * 0.16), 0.045, Color("#8a7a4e"), Color("#a89a5c"))
		return
	if v == 1:
		var grau := Color("#6b5a4a")
		_schlauch(st, [Vector3(0, -0.05, 0), Vector3(0.02, 0.4, 0.0), Vector3(-0.04, 1.0, 0.03), Vector3(0.03, 1.55, 0.0)],
			[0.34, 0.24, 0.21, 0.19], 7, MOOS.lerp(grau, 0.5), grau, 0.0, 113, 0.7)
		for k in 5:
			var a1 := k * TAU / 5.0 + 0.4
			var fuss := Vector3(0.03 + cos(a1) * 0.12, 1.5, sin(a1) * 0.12)
			_spitz(st, fuss, fuss + Vector3(cos(a1) * 0.05, 0.3 + 0.25 * M.rausch(Vector3(k, 1, 1), 75), sin(a1) * 0.05), 0.09, grau, SCHNITT_KERN, 0.0, k)
		_ast(st, Vector3(0.0, 1.0, 0.0), Vector3(0.5, 1.3, 0.2), 0.07, 0.03, grau, _mal(grau, 1.1))
		for k in 3:
			var a6 := k * 1.9 + 0.5
			_teil(st, M.ball(0.14 - k * 0.025, 6, 2), M.at(cos(a6) * 0.24, 0.5 + k * 0.28, sin(a6) * 0.24, Vector3(0, -a6, 0), Vector3(1.0, 0.3, 1.0)), Color("#c9b48c"), Color("#e6d8b4"), 0.0, 0.01, 0.05, 114 + k, 0.12)
		return
	var quer := Vector3(0, 0, -PI / 2)
	var alt := Color("#5e4a3a")
	_teil(st, _rohr(0.2, 0.27, 2.4, 6), M.at(0, 0.24, 0, quer), _mal(alt, 0.82), MOOS.lerp(alt, 0.35), 0.0, 0.03, 0.07, 110, 0.12)
	_scheibe(st, M.at(-1.2, 0.24, 0, Vector3(0, 0, PI / 2)), 0.27, 6, Color("#4a3a2e"), SCHNITT_KERN, 0.2)
	for k in 4:
		var a := k * TAU / 4.0 + 0.3
		_spitz(st, Vector3(1.2, 0.24 + cos(a) * 0.12, sin(a) * 0.12), Vector3(1.42 + (k % 2) * 0.12, 0.24 + cos(a) * 0.17, sin(a) * 0.17), 0.07, alt, SCHNITT_KERN)
	_ast(st, Vector3(0.3, 0.4, 0.05), Vector3(0.45, 0.8, 0.3), 0.07, 0.04, alt, _mal(alt, 1.1))
	for k in 2:
		_teil(st, M.ball(0.11 - k * 0.03, 5, 2), M.at(-0.5 + k * 0.25, 0.5, 0.12 - k * 0.2, Vector3.ZERO, Vector3(1.0, 0.35, 1.0)), Color("#c9b48c"), Color("#e6d8b4"), 0.0, 0.01, 0.05, 111 + k, 0.12)


## Jungbaum: 0 junger Laubbaum am Stützpfahl-losen Stämmchen, 1 kleine Tanne, 2 junge Birke.
static func _jungbaum(st: SurfaceTool, v: int) -> void:
	if v == 2:
		var Bb := M.at(0, 0, 0, Vector3(-0.05, 0, 0.04))
		_teil(st, _rohr(0.025, 0.05, 1.7, 5), Bb * M.at(0, 0.85, 0), BIRKE, _mal(BIRKE, 1.05), 0.04, 0.0, 0.03, 123, 0.03)
		for k in 3:
			M.add(st, _rohr(0.05 - k * 0.006, 0.05 - k * 0.006, 0.04, 5), Bb * M.at(0, 0.3 + k * 0.4, 0, Vector3(0, k, 0.05)), BIRKE_BAND, 0.04, 0.0, 0.0)
		_krone(st, Bb, [
			[0.0, 1.75, 0.0, 0.34, 1.25, 6, 3],
			[0.2, 1.35, 0.1, 0.24, 1.2, 5, 3],
			[-0.18, 1.5, -0.12, 0.22, 1.2, 5, 2],
			[0.05, 2.1, -0.05, 0.2, 1.2, 5, 2],
		], KRONE_BIRKE, 0.04, 124)
		return
	if v == 0:
		var B := M.at(0, 0, 0, Vector3(0.04, 0, -0.05))
		_teil(st, _rohr(0.03, 0.06, 1.3, 4), B * M.at(0, 0.65, 0), _mal(RINDE_HELL, 0.88), RINDE_HELL, 0.04, 0.0, 0.05, 120, 0.04)
		_krone(st, B, [
			[0.0, 1.45, 0.0, 0.42, 1.05, 6, 3],
			[0.22, 1.12, 0.12, 0.28, 0.95, 5, 2],
			[-0.2, 1.2, -0.1, 0.26, 0.95, 5, 2],
		], KRONE_BIRKE, 0.04, 121)
	else:
		_nadelbaum(st, M.at(0, 0, 0, Vector3(-0.03, 0, 0.03)), {"r": 0.07, "hoch": 1.7, "rinde": RINDE}, 3, 0.5, 0.3, TANNE.slice(1), 5, 122)


## Baumstumpf als Deko: 0 frisch geschnitten, 1 alt und bemoost mit Baumpilzen, 2 Stockausschlag (junge Triebe).
static func _stumpf_art(st: SurfaceTool, v: int) -> void:
	match v:
		0:
			_stumpf(st, 0.24, RINDE, 0)
		1:
			var r := 0.27
			_teil(st, _rohr(r * 0.92, r * 1.45, 0.34, 7), M.at(0, 0.17, 0), _mal(ALTHOLZ, 0.84), MOOS.lerp(ALTHOLZ, 0.45), 0.0, 0.03, 0.07, 131, 0.05)
			_scheibe(st, M.at(0, 0.345, 0, Vector3(0.09, 0.4, -0.06)), r * 0.92, 7, Color("#6f5f4c"), MOOS.lerp(ALTHOLZ, 0.3), 0.4)
			for k in 4:
				var a := k * TAU / 4.0 + 1.1
				_spitz(st, Vector3(cos(a) * r * 0.9, 0.15, sin(a) * r * 0.9), Vector3(cos(a) * r * 2.1, 0.0, sin(a) * r * 2.1), r * 0.6, MOOS.lerp(ALTHOLZ, 0.5), _mal(ALTHOLZ, 0.8))
			_teil(st, M.ball(0.2, 6, 2), M.at(-0.08, 0.33, 0.06, Vector3(0, 0.6, 0), Vector3(1.15, 0.42, 0.9)), MOOS, MOOS_HELL, 0.0, 0.02, 0.06, 132, 0.14)
			_teil(st, M.ball(0.13, 5, 2), M.at(0.26, 0.1, -0.2, Vector3(0, 1.6, 0), Vector3(1.2, 0.45, 1.0)), MOOS, MOOS_HELL, 0.0, 0.015, 0.06, 133, 0.14)
			for k in 3:
				var ap := 2.2 + k * 0.5
				_teil(st, M.ball(0.12 - k * 0.02, 6, 2), M.at(cos(ap) * (r + 0.05), 0.12 + k * 0.09, sin(ap) * (r + 0.05), Vector3(0, -ap, 0), Vector3(1.0, 0.3, 1.0)), Color("#c9b48c"), Color("#e6d8b4"), 0.0, 0.01, 0.05, 134 + k, 0.12)
		_:
			_stumpf(st, 0.22, RINDE_HELL, 2)
			for k in 5:
				var a2 := k * TAU / 5.0 + 0.6
				var h := 0.5 + 0.4 * M.rausch(Vector3(k, 2, 5), 84)
				var fuss := Vector3(cos(a2) * 0.24, 0.12, sin(a2) * 0.24)
				var kopf := Vector3(cos(a2) * 0.42, h, sin(a2) * 0.42)
				_spitz(st, fuss, kopf, 0.02, RINDE_HELL, LAUB[0], 0.05, k)
				# Drei Blätter je Trieb, wechselständig.
				for j in 3:
					var t := 0.5 + j * 0.25
					var am := fuss.lerp(kopf, t)
					var ab := a2 + 1.3 + j * 2.2
					_spitz(st, am, am + Vector3(cos(ab) * 0.17, 0.1, sin(ab) * 0.17), 0.05, LAUB[2], LAUB[1], 0.05, j + k)


## Wurzelwerk: 0 Wurzelbögen, die aus dem Waldboden tauchen, 1 Wurzelteller eines gestürzten Baums mit Stammrest
## (Stamm längs -X) und der Mulde davor.
static func _wurzel(st: SurfaceTool, v: int) -> void:
	if v == 0:
		var boegen: Array = [[0.3, 1.25, 0.2, 0.085], [2.5, 0.95, 0.15, 0.07], [4.4, 1.05, 0.24, 0.075], [1.5, 0.7, 0.09, 0.05]]
		for k in boegen.size():
			var e: Array = boegen[k]
			var a: float = e[0]
			var l: float = e[1]
			var dir := Vector3(cos(a), 0, sin(a))
			var quer := Vector3(-dir.z, 0, dir.x)
			var von := dir * 0.12
			_schlauch(st, [von + Vector3(0, 0.0, 0), von + dir * l * 0.3 + Vector3(0, float(e[2]), 0) + quer * 0.06,
				von + dir * l * 0.65 + Vector3(0, float(e[2]) * 0.8, 0) - quer * 0.05, von + dir * l + Vector3(0, -0.01, 0)],
				[float(e[3]) * 1.3, float(e[3]), float(e[3]) * 0.8, float(e[3]) * 0.45], 4, _mal(RINDE_DUNKEL, 0.85), RINDE, 0.0, 140 + k)
		_teil(st, M.ball(0.17, 5, 2), M.at(0.42, 0.04, 0.3, Vector3(0, 0.8, 0), Vector3(1.3, 0.35, 1.0)), MOOS, MOOS_HELL, 0.0, 0.02, 0.06, 145, 0.14)
		_teil(st, M.ball(0.12, 5, 2), M.at(-0.5, 0.03, 0.42, Vector3(0, 2.1, 0), Vector3(1.2, 0.35, 1.0)), MOOS, MOOS_HELL, 0.0, 0.015, 0.06, 146, 0.14)
		return
	var erde := Color("#6a5240")
	# Mulde, aus der der Teller gerissen wurde, und der aufgestellte Teller aus Erde.
	_teil(st, M.ball(0.75, 7, 2), M.at(0.75, 0.02, 0.0, Vector3(0, 0.3, 0), Vector3(1.0, 0.08, 1.15)), _mal(erde, 0.8), _mal(erde, 0.95), 0.0, 0.0, 0.07, 150, 0.06)
	_teil(st, M.ball(0.72, 7, 3), M.at(0.05, 0.66, 0.0, Vector3(0.1, 0, 0.16), Vector3(0.3, 1.0, 1.15)), _mal(erde, 0.82), erde.lerp(MOOS, 0.25), 0.0, 0.09, 0.08, 151, 0.08)
	# Kurze, dicke Wurzelstümpfe, die aus dem Teller ragen und sich zum Boden krümmen.
	for k in 6:
		var a1 := k * TAU / 6.0 + 0.5
		var l1 := 0.32 + 0.22 * M.rausch(Vector3(k, 1, 6), 85)
		var fuss1 := Vector3(0.16, 0.6 + sin(a1) * 0.34, cos(a1) * 0.4)
		var knie1 := fuss1 + Vector3(0.2, sin(a1) * l1 * 0.5, cos(a1) * l1 * 0.6)
		var ende1 := knie1 + Vector3(0.12, sin(a1) * l1 * 0.4 - 0.12, cos(a1) * l1 * 0.5)
		ende1.y = maxf(ende1.y, 0.03)
		_schlauch(st, [fuss1, knie1, ende1], [0.085, 0.06, 0.025], 4, _mal(RINDE_DUNKEL, 0.9), RINDE, 0.0, 153 + k)
	# Der gestürzte Stamm dahinter, das Ende abgebrochen.
	_teil(st, _rohr(0.2, 0.27, 2.1, 6), M.at(-1.0, 0.44, 0.0, Vector3(0, 0, -PI / 2 + 0.1)), _mal(ALTHOLZ, 0.84), MOOS.lerp(ALTHOLZ, 0.5), 0.0, 0.03, 0.07, 152, 0.12)
	for k in 4:
		var a5 := k * TAU / 4.0 + 0.3
		_spitz(st, Vector3(-2.03, 0.34 + cos(a5) * 0.1, sin(a5) * 0.1), Vector3(-2.25 - (k % 2) * 0.1, 0.32 + cos(a5) * 0.14, sin(a5) * 0.14), 0.07, ALTHOLZ, SCHNITT_KERN)


## Moos: 0 dichte Polster (drei Kissen), 1 flacher Teppich mit Steinchen und hellen Sporenhälmchen.
static func _moos(st: SurfaceTool, v: int) -> void:
	if v == 0:
		var kissen: Array = [[0.0, 0.0, 0.34, 0.42], [0.4, 0.2, 0.24, 0.4], [-0.3, 0.3, 0.2, 0.45], [0.12, -0.36, 0.17, 0.4]]
		for k in kissen.size():
			var e: Array = kissen[k]
			var drift := 1.0 + (k % 2) * 0.07 - 0.03
			_teil(st, M.ball(e[2], 6, 2), M.at(e[0], float(e[2]) * float(e[3]) * 0.35, e[1], Vector3(0, k * 1.3, 0), Vector3(1.15, e[3], 1.0)), _mal(MOOS, 0.9 * drift), _mal(MOOS_HELL, drift), 0.0, float(e[2]) * 0.1, 0.07, 160 + k, 0.16)
		return
	var flecken: Array = [[0.0, 0.0, 0.42], [0.55, 0.15, 0.3], [-0.45, 0.35, 0.32], [0.2, -0.5, 0.26], [-0.4, -0.35, 0.22], [0.62, -0.38, 0.18]]
	for k in flecken.size():
		var f: Array = flecken[k]
		var drift2 := 1.0 + (k % 3) * 0.05 - 0.05
		_teil(st, M.ball(f[2], 5, 2), M.at(f[0], 0.02, f[1], Vector3(0, k * 0.9, 0), Vector3(1.2, 0.2, 1.0)), _mal(MOOS, 0.9 * drift2), _mal(MOOS_HELL, drift2), 0.0, float(f[2]) * 0.08, 0.07, 165 + k, 0.16)
	_fels(st, 0.11, Vector3(0.3, 0.06, 0.3), Vector3(0.3, 0.8, 0), Vector3(1.2, 0.8, 1.0), STEIN[2], 171, 2, 4, 2)
	_fels(st, 0.08, Vector3(-0.2, 0.05, -0.12), Vector3(0.1, 1.9, 0.2), Vector3(1.1, 0.8, 1.0), STEIN[0], 172, 2, 4, 2)
	for p: Vector3 in _plaetze(9, 0.5, 173):
		_spitz(st, Vector3(p.x, 0.05, p.z), Vector3(p.x + (p.y - 0.5) * 0.04, 0.16 + p.y * 0.08, p.z), 0.012, MOOS_HELL, Color("#c2b98a"), 0.15, p.y * 6.0)


## Geröll als Beiwerk (Saum des Felslands, Hangfuß): 0 Schuttfächer aus vielen kleinen Steinen, zum einen Ende
## (+X) gröber, 1 Blockhalde aus wenigen kantigen Brocken.
static func _geroell_art(st: SurfaceTool, v: int) -> void:
	if v == 0:
		for k in 13:
			var t := (k + 0.5) / 13.0
			var x := lerpf(-1.15, 1.15, t) + (M.rausch(Vector3(k, 0, 1), 57) - 0.5) * 0.3
			var z := (M.rausch(Vector3(k, 0, 2), 58) - 0.5) * lerpf(0.5, 1.3, t)
			var r := lerpf(0.07, 0.2, t) * (0.75 + 0.5 * M.rausch(Vector3(k, 0, 3), 59))
			_fels(st, r, Vector3(x, r * 0.45, z), Vector3(k, k * 0.7, 0), Vector3(1.2, 0.75, 1.0), STEIN[k % 3], 200 + k, 2, 5 if r > 0.13 else 4, 2)
		return
	var bloecke: Array = [[0.46, 0.0, 0.0], [0.36, 0.72, 0.25], [0.3, -0.62, 0.4], [0.26, 0.2, -0.66], [0.22, -0.5, -0.45]]
	for k in bloecke.size():
		var e: Array = bloecke[k]
		_fels(st, e[0], Vector3(e[1], float(e[0]) * 0.55, e[2]), Vector3(0.3 * k, k * 1.1, 0.2 * (k % 2)), Vector3(1.15, 0.85, 1.0), STEIN[k % 3], 215 + k, 4, 6, 3, {}, 0.3 if k == 0 else 0.0)
	_geroell(st, 5, 1.05, 221)


## Lehmland, brach: 0 aufgeworfene Erdschollen, 1 rissige Trockenplatten (aufgesprungene Lehmkruste).
static func _scholle(st: SurfaceTool, v: int) -> void:
	if v == 0:
		for k in 6:
			var a := k * 2.39996 + 0.4
			var d := 0.1 + 0.5 * sqrt((k + 0.3) / 6.0)
			var r := 0.13 + 0.12 * M.rausch(Vector3(k, 0, 4), 15)
			_fels(st, r, Vector3(cos(a) * d, r * 0.4, sin(a) * d), Vector3(0.2 * (k % 3), a, 0.15), Vector3(1.3, 0.6, 1.0), LEHM[k % 3], 225 + k, 3, 5, 2)
		return
	# Platten im losen Wabenmuster; jede kippt ein wenig, die Ränder wölben sich hoch (heller), die Fugen sind dunkel.
	var orte: Array = [[0.0, 0.0, 0.3], [0.52, 0.12, 0.26], [-0.5, 0.2, 0.25], [0.22, 0.5, 0.24], [-0.24, -0.48, 0.27], [0.36, -0.4, 0.2], [-0.3, 0.6, 0.17]]
	for k in orte.size():
		var e: Array = orte[k]
		var kipp := Vector3((M.rausch(Vector3(k, 1, 1), 16) - 0.5) * 0.2, k * 1.1, (M.rausch(Vector3(k, 1, 2), 17) - 0.5) * 0.2)
		_teil(st, M.cyl(float(e[2]) * 0.92, e[2], 0.07, 5 + k % 2), M.at(e[0], 0.035, e[1], kipp), LEHM[3], LEHM[k % 2], 0.0, 0.012, 0.07, 232 + k, 0.14)


## Schilf für feuchte Stellen und Teichränder: 0 hohes Schilf mit braunen Kolben, 1 niedrige dunkle Binsen,
## 2 Schilfsaum (ein gut zwei Meter breiter Streifen längs X).
static func _schilf(st: SurfaceTool, v: int) -> void:
	var sway := 0.1
	if v == 1:
		for p: Vector3 in _plaetze(18, 0.24, 240):
			var h1 := 0.45 + p.y * 0.4
			var fuss1 := Vector3(p.x, 0, p.z)
			var kopf1 := fuss1 + Vector3(p.x * 0.7, h1, p.z * 0.7)
			_spitz(st, fuss1, kopf1, 0.02, Color("#5f7a4e"), Color("#7f9658"), sway, p.y * 6.0)
			if p.y > 0.7:
				_spitz(st, kopf1 - Vector3(0, 0.08, 0), kopf1 + Vector3(0.02, 0.0, 0.02), 0.028, KOLBEN, _mal(KOLBEN, 1.2), sway)
		return
	var breit := 0.28 if v == 0 else 1.1
	var tief := 0.28 if v == 0 else 0.3
	var halme := _plaetze(10 if v == 0 else 17, 1.0, 241 + v)
	for k in halme.size():
		var q: Vector3 = halme[k]
		var x := q.x * breit
		var z := q.z * tief
		var h := 1.05 + q.y * 0.65
		var neig := Vector3((q.y - 0.5) * 0.3, 0, (M.rausch(Vector3(k, v, 1), 62) - 0.5) * 0.3)
		var fuss := Vector3(x, 0, z)
		var kopf := fuss + Vector3(neig.x * h, h, neig.z * h)
		_spitz(st, fuss, kopf, 0.024, SCHILF[0], SCHILF[1], sway, q.y * 6.0)
		# Ein langes Blatt, das zur Seite wegknickt.
		var am := fuss.lerp(kopf, 0.45)
		var ab := k * 2.4
		_spitz(st, am, am + Vector3(cos(ab) * 0.3, 0.22, sin(ab) * 0.3), 0.03, SCHILF[0], SCHILF[2], sway, k)
		if k % 3 == 0:
			_teil(st, _rohr(0.03, 0.036, 0.22, 4), M.at(kopf.x, kopf.y - 0.2, kopf.z, Vector3(neig.z, k, -neig.x)), _mal(KOLBEN, 0.9), KOLBEN, sway, 0.0, 0.05, k, 0.0)
		elif k % 3 == 1:
			_spitz(st, kopf - Vector3(0, 0.06, 0), kopf + Vector3(neig.x * 0.4 + 0.05, 0.2, neig.z * 0.4), 0.045, SCHILF[2], _mal(SCHILF[2], 1.08), sway, k)


## Blumeninsel: ein gut anderthalb Meter breiter Fleck dichter Wiesenblumen über niedrigem Blattwerk.
## 0 bunt (weiß, gelb, rosa, blau), 1 gelb-weiß (Butterblumen, Margeriten, Dolden).
static func _blumeninsel(st: SurfaceTool, v: int) -> void:
	var sway := 0.18
	var stiel := Color("#7f9a58")
	_bueschel(st, 14, 0.7, 0.1, 0.22, Color("#789558"), Color("#98b268"), 250 + v, 0.2, 0.04)
	var orte := _plaetze(17, 0.78, 252 + v)
	for k in orte.size():
		var p: Vector3 = orte[k]
		var h := 0.24 + p.y * 0.2
		var kopf := Vector3(p.x + (p.y - 0.5) * 0.08, h, p.z + (0.5 - p.y) * 0.08)
		_spitz(st, Vector3(p.x, 0, p.z), kopf, 0.016, _mal(stiel, 0.9), stiel, sway, p.y * 6.0)
		var s := p.y * 7.0 + k
		if v == 0:
			match k % 4:
				0:
					_kopf(st, "stern", kopf, 0.08, BLUETE[0], Color("#e0b653"), sway, s)
				1:
					_kopf(st, "stern", kopf, 0.065, BLUETE[1], Color("#c9963c"), sway, s)
				2:
					_kopf(st, "kelch", kopf, 0.065, BLUETE[2], Color("#f0dcc0"), sway, s)
				3:
					_kopf(st, "kerze", kopf, 0.05, BLAUBLUETE, Color.WHITE, sway, s)
		else:
			match k % 3:
				0:
					_kopf(st, "stern", kopf, 0.065, BLUETE[1], Color("#c9963c"), sway, s)
				1:
					_kopf(st, "stern", kopf, 0.085, BLUETE[0], Color("#e0b653"), sway, s)
				2:
					_kopf(st, "dolde", kopf, 0.1, Color("#efe9d8"), Color.WHITE, sway, s)


## Feldrain (Saum der Kornaue): 0 Mohn und Kornblumen im hohen Gras (Streifen längs X), 1 Lesesteinhaufen mit
## Grasbüscheln, 2 Disteln.
static func _rain(st: SurfaceTool, v: int) -> void:
	var sway := 0.18
	match v:
		0:
			var orte := _plaetze(22, 1.0, 260)
			for k in orte.size():
				var p: Vector3 = orte[k]
				var fuss := Vector3(p.x * 0.85, 0, p.z * 0.3)
				if k % 2 == 0:
					var h := 0.4 + p.y * 0.3
					_spitz(st, fuss, fuss + Vector3((p.y - 0.5) * 0.2, h, (0.5 - p.y) * 0.16), 0.028, Color("#8a9a5e"), Color("#b4ae70"), 0.22, p.y * 6.0)
				else:
					var hb := 0.36 + p.y * 0.2
					var kopf := fuss + Vector3((p.y - 0.5) * 0.08, hb, (0.5 - p.y) * 0.08)
					_spitz(st, fuss, kopf, 0.016, Color("#728c50"), Color("#7f9a58"), sway, p.y * 6.0)
					if k % 4 == 1:
						_kopf(st, "kelch", kopf, 0.09, MOHN, Color("#4a3a34"), sway, p.y * 7.0 + k)
					else:
						_kopf(st, "stern", kopf, 0.075, KORNBLUME, Color("#5a5f8c"), sway, p.y * 7.0 + k)
		1:
			var warm: Array = [Color("#a39c8e"), Color("#b3aa98"), Color("#958e84")]
			var steine: Array = [[0.3, 0.0, 0.14, 0.0], [0.26, 0.36, 0.12, 0.12], [0.24, -0.3, 0.11, 0.2], [0.22, 0.08, 0.1, -0.34], [0.21, 0.1, 0.34, 0.05], [0.17, -0.2, 0.3, -0.1], [0.14, 0.5, 0.06, -0.25]]
			for k in steine.size():
				var e: Array = steine[k]
				_fels(st, e[0], Vector3(e[1], e[2], e[3]), Vector3(0.2 * k, k * 1.4, 0.1), Vector3(1.15, 0.72, 1.0), warm[k % 3], 265 + k, 2, 5, 3, {}, 0.25 if k == 4 else 0.0)
			_bueschel(st, 7, 0.1, 0.2, 0.42, Color("#8a9a5e"), Color("#b4ae70"), 273, 0.2, 0.028, Vector3(0.55, 0, 0.2))
			_bueschel(st, 6, 0.09, 0.18, 0.34, Color("#7c9858"), Color("#9ab46a"), 274, 0.2, 0.026, Vector3(-0.52, 0, -0.18))
		_:
			var staengel: Array = [[0.0, 0.0, 0.85], [0.24, 0.12, 0.62], [-0.16, 0.2, 0.7]]
			var blatt := Color("#77906a")
			for k in staengel.size():
				var e2: Array = staengel[k]
				var fuss2 := Vector3(e2[0], 0, e2[1])
				var kopf2 := fuss2 + Vector3((k - 1) * 0.06, e2[2], 0.03 * k)
				_spitz(st, fuss2, kopf2, 0.024, _mal(blatt, 0.9), blatt, 0.12, k)
				for j in 5:
					var t := 0.12 + j * 0.17
					var am := fuss2.lerp(kopf2, t)
					var ab := j * 2.4 + k
					_spitz(st, am, am + Vector3(cos(ab) * 0.2 * (1.0 - t * 0.6), 0.07, sin(ab) * 0.2 * (1.0 - t * 0.6)), 0.045, blatt, _mal(blatt, 1.15), 0.12, j)
				_teil(st, M.ball(0.06, 5, 2), M.at(kopf2.x, kopf2.y + 0.02, kopf2.z), Color("#6f8560"), blatt, 0.12, 0.0, 0.05, 276 + k, 0.1)
				_spitz(st, kopf2 + Vector3(0, 0.04, 0), kopf2 + Vector3(0, 0.17, 0), 0.06, DISTEL, _mal(DISTEL, 1.15), 0.12, k)


static func _holzstapel(st: SurfaceTool) -> void:
	var lagen: Array = [[-0.26, 0.0, 0.26], [-0.13, 0.13], [0.0]]
	var quer := Vector3(0, 0, -PI / 2)
	for j in lagen.size():
		for z in lagen[j]:
			var y: float = 0.13 + j * 0.225
			var rinde := RINDE if (j + int(z * 10.0)) % 2 == 0 else RINDE_HELL
			var versatz: float = (M.rausch(Vector3(j, z, 0), 81) - 0.5) * 0.08
			_teil(st, _rohr(0.125, 0.13, 1.3, 6), M.at(versatz, y, z, quer), _mal(rinde, 0.86), _mal(rinde, 1.04), 0.0, 0.01, 0.05, j, 0.08)
			_scheibe(st, M.at(versatz - 0.65, y, z, Vector3(0, 0, PI / 2)), 0.13, 6, SCHNITT_KERN, SCHNITT, z)
			_scheibe(st, M.at(versatz + 0.65, y, z, quer), 0.125, 6, SCHNITT_KERN, SCHNITT, z)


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
