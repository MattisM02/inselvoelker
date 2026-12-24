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

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

const VOLL := 0
const HALB := 1
const LEER := 2
const STUFEN := 3

## Rohstoff-Arten und ihre Zahl an Varianten.
const ROHSTOFFE := {"tree": 4, "rock": 2, "clay": 2, "grain": 2, "schaf": 2}
## Deko-Arten und ihre Zahl an Varianten. "saat" ist wachsendes Korn (Variante = Wuchsphase 0..2).
const DEKO := {"busch": 3, "blume": 3, "stein": 3, "heidekraut": 3, "gras": 2, "farn": 1, "stumpf": 1,
	"stamm": 1, "garbe": 1, "holzstapel": 1, "schlot": 1, "saat": 3}

const RINDE := Color("#6a4a33")
const RINDE_HELL := Color("#735238")
const BIRKE := Color("#d9d2c0")
const BIRKE_BAND := Color("#5a5048")
const SCHNITT := Color("#d7b98a")
const TANNE: Array = [Color("#4f6f45"), Color("#587a4b"), Color("#648853"), Color("#6f935b")]
const LAUB: Array = [Color("#7d9a56"), Color("#8caa62"), Color("#6f8c4c")]
const BIRKENLAUB: Array = [Color("#a3b86c"), Color("#b2c47a"), Color("#94aa60")]
const STEIN: Array = [Color("#96958f"), Color("#a8a6a0"), Color("#818186")]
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
const HEIDE: Array = [Color("#a07a9c"), Color("#8c6a8f"), Color("#b792ac")]
const BLUETE: Array = [Color("#f1ead6"), Color("#e3c56a"), Color("#d99a8f")]

## Baumarten: Stammhöhe bis zur Krone, Stammradius, Gesamthöhe, Rindenfarbe.
const BAUM: Array = [
	{"stamm": 2.0, "r": 0.22, "hoch": 6.4, "rinde": RINDE},       # Tanne
	{"stamm": 1.9, "r": 0.27, "hoch": 4.9, "rinde": RINDE_HELL},  # Laubbaum
	{"stamm": 3.1, "r": 0.15, "hoch": 5.8, "rinde": BIRKE},       # Birke
	{"stamm": 0.8, "r": 0.12, "hoch": 3.0, "rinde": RINDE},       # junge Tanne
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


# --- Bäume --------------------------------------------------------------------------------------

static func _tree(st: SurfaceTool, v: int, stufe: int) -> void:
	var b: Dictionary = BAUM[v]
	var th: float = b.stamm
	var tr: float = b.r
	var rinde: Color = b.rinde
	if stufe != VOLL:
		_stumpf(st, tr, rinde, v)
		if stufe == HALB:
			_stamm(st, 0.55, th + (1.9 if v != 3 else 0.9), tr * 0.92, rinde, v)
			if v == 2:
				for k in 3:
					M.add(st, M.cyl(tr * 0.9, tr * 0.9, 0.06, 5), M.at(1.3 + k * 1.1, tr * 0.92, 0, Vector3(0, 0, -PI / 2)), BIRKE_BAND, 0.0, 0.0, 0.0)
		return
	var sway := 0.028
	match v:
		0, 3:
			var f := 1.0 if v == 0 else 0.46
			M.add(st, M.cyl(tr * 0.55, tr * 1.1, th + 0.5 * f, 5), M.at(0, (th + 0.5 * f) / 2.0, 0), rinde, sway)
			var y := th
			for k in 4:
				var r := (1.55 - k * 0.33) * f
				var h := (1.75 - k * 0.12) * f
				M.add(st, M.cyl(0.0, r, h, 6), M.at(0, y + h / 2.0, 0, Vector3(0, k * 0.7 + v, 0)), TANNE[k], sway, 0.07 * f, 0.07, v * 10 + k)
				y += h * 0.6
		1:
			M.add(st, M.cyl(tr * 0.6, tr * 1.15, th + 0.6, 5), M.at(0, (th + 0.6) / 2.0, 0), rinde, sway)
			M.add(st, M.cyl(0.05, 0.11, 1.0, 4), M.at(0.42, th + 0.25, 0.1, Vector3(0, 0, -0.9)), rinde, sway)
			M.add(st, M.ball(1.45, 7, 4), M.at(0, th + 1.35, 0, Vector3.ZERO, Vector3(1, 0.88, 1)), LAUB[0], sway, 0.2, 0.07, 1)
			M.add(st, M.ball(1.0, 6, 3), M.at(0.85, th + 2.0, 0.35), LAUB[1], sway, 0.15, 0.07, 2)
			M.add(st, M.ball(0.9, 6, 3), M.at(-0.8, th + 1.75, -0.4), LAUB[2], sway, 0.14, 0.07, 3)
			M.add(st, M.ball(0.7, 5, 3), M.at(0.1, th + 0.95, 0.95), LAUB[1], sway, 0.1, 0.07, 4)
		2:
			M.add(st, M.cyl(tr * 0.45, tr, th + 1.6, 5), M.at(0, (th + 1.6) / 2.0, 0), rinde, sway, 0.0, 0.03)
			for k in 4:
				var yb := 0.5 + k * 0.75
				var rb: float = lerpf(tr, tr * 0.45, yb / (th + 1.6)) + 0.008
				M.add(st, M.cyl(rb, rb, 0.07, 5), M.at(0, yb, 0, Vector3(0, k * 0.4, 0)), BIRKE_BAND, sway, 0.0, 0.0)
			M.add(st, M.ball(0.95, 6, 3), M.at(0.1, th + 0.9, 0, Vector3.ZERO, Vector3(1, 1.25, 1)), BIRKENLAUB[0], sway, 0.16, 0.07, 5)
			M.add(st, M.ball(0.72, 5, 3), M.at(-0.45, th + 1.85, 0.2), BIRKENLAUB[1], sway, 0.12, 0.07, 6)
			M.add(st, M.ball(0.6, 5, 3), M.at(0.55, th + 0.2, -0.3), BIRKENLAUB[2], sway, 0.1, 0.07, 7)
			M.add(st, M.ball(0.5, 5, 2), M.at(-0.5, th + 0.35, 0.45), BIRKENLAUB[1], sway, 0.09, 0.07, 8)


## Baumstumpf mit hellem Schnitt, drei Wurzelansätzen und Spänen.
static func _stumpf(st: SurfaceTool, r: float, rinde: Color, salz: int) -> void:
	M.add(st, M.cyl(r * 1.0, r * 1.35, 0.36, 6), M.at(0, 0.18, 0), rinde, 0.0, 0.02, 0.06, salz)
	M.add(st, M.cyl(r * 0.94, r * 0.94, 0.02, 6), M.at(0, 0.37, 0), SCHNITT, 0.0, 0.0, 0.03)
	for k in 3:
		var a := k * TAU / 3.0 + 0.5 + salz
		M.add(st, M.box(Vector3(r * 0.9, 0.14, r * 0.55)), M.at(cos(a) * r * 1.35, 0.06, sin(a) * r * 1.35, Vector3(0, -a, -0.35)), rinde)
	for k in 4:
		var a2 := k * 1.7 + 0.9 + salz
		M.add(st, M.box(Vector3(0.1, 0.02, 0.05)), M.at(cos(a2) * (r + 0.42), 0.012, sin(a2) * (r + 0.42), Vector3(0, a2 * 2.0, 0)), SCHNITT, 0.0, 0.0, 0.0)


## Liegender Stamm längs +X, ab x0, dünnes Ende vorn; mit Schnittflächen und Aststummeln.
static func _stamm(st: SurfaceTool, x0: float, l: float, r: float, rinde: Color, salz: int) -> void:
	var quer := Vector3(0, 0, -PI / 2)
	M.add(st, M.cyl(r * 0.62, r, l, 6), M.at(x0 + l / 2.0, r, 0, quer), rinde, 0.0, 0.015, 0.06, salz)
	M.add(st, M.cyl(r * 0.92, r * 0.92, 0.02, 6), M.at(x0 - 0.011, r, 0, quer), SCHNITT, 0.0, 0.0, 0.03)
	M.add(st, M.cyl(r * 0.56, r * 0.56, 0.02, 6), M.at(x0 + l + 0.011, r, 0, quer), SCHNITT, 0.0, 0.0, 0.03)
	for k in 3:
		var x := x0 + l * (0.35 + k * 0.2)
		var seite := 1.0 if k % 2 == 0 else -1.0
		M.add(st, M.cyl(0.03, 0.05, 0.3, 4), M.at(x, r * 1.5, seite * r * 0.7, Vector3(seite * 0.9, 0, -0.3)), rinde)


# --- Fels und Erz -------------------------------------------------------------------------------

static func _brocken(st: SurfaceTool, r: float, pos: Vector3, rot: Vector3, scale: Vector3, col: Color, salz: int) -> void:
	M.add(st, M.ball(r, 5, 3), M.at(pos.x, pos.y, pos.z, rot, scale), col, 0.0, r * 0.2, 0.07, salz)


## Erzader: flaches, kantiges Band, das aus dem Fels tritt (rostwarm oder dunkel, kein Kristall, kein Glanz).
static func _ader(st: SurfaceTool, pos: Vector3, rot: Vector3, l: float, col: Color, salz: int) -> void:
	M.add(st, M.ball(0.3, 4, 2), M.at(pos.x, pos.y, pos.z, rot, Vector3(l / 0.5, 0.6, 0.85)), col, 0.0, 0.05, 0.08, salz)


static func _geroell(st: SurfaceTool, n: int, radius: float, salz: int) -> void:
	for k in n:
		var a := k * 2.4 + salz * 1.3
		var d := radius * (0.35 + 0.65 * M.rausch(Vector3(k, salz, 1), 5))
		var r := 0.12 + 0.14 * M.rausch(Vector3(k, salz, 2), 6)
		_brocken(st, r, Vector3(cos(a) * d, r * 0.55, sin(a) * d), Vector3(a, a * 0.7, 0), Vector3(1.2, 0.75, 1.0), STEIN[k % 3], salz + k)


static func _rock(st: SurfaceTool, v: int, stufe: int) -> void:
	var s := v * 20
	var erz_a := ERZ if v == 0 else ERZ_DUNKEL
	var erz_b := ERZ_DUNKEL if v == 0 else ERZ
	match stufe:
		VOLL:
			_brocken(st, 1.15, Vector3(0, 0.7, 0), Vector3(0.2, 0.4 + v, 0.1), Vector3(1.1, 0.95, 0.95), STEIN[0], s + 1)
			_brocken(st, 0.85, Vector3(1.05, 0.5, 0.45), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.9, 1.0), STEIN[1], s + 2)
			_brocken(st, 0.7, Vector3(-1.0, 0.4, 0.5), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.85, 1.0), STEIN[2], s + 3)
			_brocken(st, 0.6, Vector3(-0.25, 0.3, -0.95), Vector3(0.1, 0.8, 0.2), Vector3(1.2, 0.8, 1.0), STEIN[1], s + 4)
			_brocken(st, 0.5, Vector3(0.3, 1.45, -0.1), Vector3(0.5, 0.3, 0.2), Vector3(1.0, 0.8, 0.9), STEIN[1], s + 5)
			_ader(st, Vector3(0.55, 1.2, 0.62), Vector3(0.5, 0.6, 0.5), 0.75, erz_a, s + 6)
			_ader(st, Vector3(-0.5, 1.12, 0.66), Vector3(0.3, -0.5, -0.6), 0.6, erz_a, s + 7)
			_ader(st, Vector3(1.3, 0.75, 0.95), Vector3(0.2, 0.9, 0.3), 0.5, erz_b, s + 8)
			_ader(st, Vector3(-1.15, 0.62, 0.98), Vector3(0.1, -0.4, 0.4), 0.45, erz_a, s + 9)
			_ader(st, Vector3(0.1, 0.55, 1.0), Vector3(0.0, 0.1, -0.2), 0.55, erz_b, s + 10)
			_geroell(st, 3, 1.9, s)
		HALB:
			_brocken(st, 0.8, Vector3(-0.15, 0.45, -0.1), Vector3(0.2, 0.4 + v, 0.1), Vector3(1.15, 0.85, 1.0), STEIN[0], s + 1)
			_brocken(st, 0.55, Vector3(0.8, 0.3, 0.4), Vector3(0, 1.0, 0.3), Vector3(1.0, 0.8, 1.0), STEIN[1], s + 2)
			_brocken(st, 0.45, Vector3(-0.9, 0.25, 0.5), Vector3(0.3, 0.2, 0), Vector3(1.1, 0.8, 1.0), STEIN[2], s + 3)
			_ader(st, Vector3(0.15, 0.85, 0.5), Vector3(0.5, 0.6, 0.5), 0.6, erz_a, s + 6)
			_ader(st, Vector3(-0.55, 0.6, 0.6), Vector3(0.3, -0.5, -0.6), 0.45, erz_b, s + 7)
			_geroell(st, 8, 1.8, s)
		LEER:
			_geroell(st, 9, 1.5, s + 3)
			M.add(st, M.cyl(1.1, 1.35, 0.06, 7), M.at(0, 0.03, 0), M.heller(STEIN[2], -0.08), 0.0, 0.05, 0.06, s)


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


static func _stein(st: SurfaceTool, v: int) -> void:
	_brocken(st, 0.26, Vector3(0, 0.14, 0), Vector3(v, v * 2.0, 0), Vector3(1.25, 0.7, 1.0), STEIN[v % 3], 60 + v)
	if v >= 1:
		_brocken(st, 0.15, Vector3(0.33, 0.08, 0.14), Vector3(1, v, 0), Vector3(1.1, 0.7, 1.0), STEIN[(v + 1) % 3], 63 + v)
	if v == 2:
		_brocken(st, 0.38, Vector3(-0.42, 0.2, -0.1), Vector3(0.4, 1, 0.2), Vector3(1.0, 0.75, 1.15), STEIN[1], 66)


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
