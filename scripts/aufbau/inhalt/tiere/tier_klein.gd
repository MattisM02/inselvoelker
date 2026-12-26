extends RefCounted
## Kleintiere der Tier-Bibliothek: Hase, Feldhase, Kaninchen, Eichhörnchen, Murmeltier, Maus, Igel, Wiesel, Frosch, Marder, Biber, Otter, Kröte.
## Ein Körperbau (Hoppler), ein Satz Tätigkeiten; jede Art ist eine Zeile Maße und Farben (ARTEN).
## Vorzeichen: Rumpf x < 0 = aufrichten, Kopf x > 0 = senken, Vorderpfoten x < 0 = nach vorn,
## Hinterläufe x > 0 = nach hinten strecken, Ohren x < 0 = anlegen, Schwanz x > 0 = heben.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")

const NAMEN: Array = ["sitzen", "hoppeln", "fressen", "maennchen", "fliehen"]
const SITZEN := 0
const HOPPELN := 1
const FRESSEN := 2
const MAENNCHEN := 3
const FLIEHEN := 4
const TEMPO: Array = [1.6, 7.0, 1.8, 0.9, 14.0]
const RUHE: Array = [SITZEN, FRESSEN, FRESSEN, MAENNCHEN]
const GANG := HOPPELN
const FLUCHT := FLIEHEN
const WACH := MAENNCHEN
const LUFT := false

const RUMPF := 1
const KOPF := 2
const OHREN := 3
const VORDER := 4
const HINTER := 5
const SCHWANZ := 6

const AUGE := Color("#2a211c")
const WEISS := Color("#f3ecdc")

## lang = Körperlänge, dick = Körperradius, kopf = Kopfradius (0 = aus dick), ohr = Länge und Breite,
## ohr_w = seitliche Neigung, satz = Weg je Hopser, sprung = Höhe des Hopsers, halter = frisst aufgerichtet
## mit den Pfoten am Maul.
const GRUND := {
	"lang": 0.42, "dick": 0.11, "kopf": 0.0, "ohr": Vector2(0.13, 0.055), "ohr_w": 0.16, "ohr_spitze": null,
	"schwanz": "blume", "schwanz_l": 0.1, "fell": Color("#7d6650"), "bauch": Color("#cdbfa8"), "schwanz_f": null,
	"satz": 0.5, "sprung": 0.12, "takt": 1.0, "halter": false, "scheu": 6.0, "zahm": false,
	# stacheln = Stachelkleid in dieser Farbe (Igel), schwanz_spitze = Farbe der Schwanzspitze,
	# glupsch = Augen oben auf dem Kopf (Frosch).
	"stacheln": null, "schwanz_spitze": null, "glupsch": false,
}

const ARTEN := {
	"hase": {},
	"feldhase": {
		"lang": 0.5, "dick": 0.115, "ohr": Vector2(0.17, 0.06), "ohr_spitze": Color("#3a2e27"), "fell": Color("#b8935f"),
		"bauch": Color("#efe4cc"), "satz": 0.65, "sprung": 0.15, "scheu": 8.0,
	},
	"kaninchen": {
		"lang": 0.32, "dick": 0.1, "ohr": Vector2(0.09, 0.04), "fell": Color("#9a9186"), "bauch": Color("#d8d2c6"),
		"satz": 0.3, "sprung": 0.08, "takt": 1.15, "scheu": 5.0,
	},
	"eichhoernchen": {
		"lang": 0.2, "dick": 0.055, "ohr": Vector2(0.04, 0.02), "ohr_spitze": Color("#7c3a1c"), "schwanz": "busch",
		"schwanz_l": 0.2, "fell": Color("#b5582a"), "bauch": Color("#f0e6d2"), "satz": 0.35, "sprung": 0.09,
		"takt": 1.5, "halter": true, "scheu": 5.0,
	},
	"murmeltier": {
		"lang": 0.46, "dick": 0.15, "kopf": 0.09, "ohr": Vector2(0.03, 0.04), "ohr_w": 1.0, "schwanz": "stummel",
		"schwanz_l": 0.14, "fell": Color("#9b8563"), "bauch": Color("#c9b182"), "schwanz_f": Color("#5a4a38"),
		"satz": 0.3, "sprung": 0.05, "takt": 0.9, "halter": true, "scheu": 7.0,
	},
	"igel": {
		"lang": 0.24, "dick": 0.085, "kopf": 0.05, "ohr": Vector2(0.018, 0.022), "ohr_w": 0.8, "schwanz": "kein",
		"fell": Color("#b59a74"), "bauch": Color("#d9c7a3"), "stacheln": Color("#6a5744"), "satz": 0.1,
		"sprung": 0.008, "takt": 1.5, "scheu": 3.0,
	},
	"wiesel": {
		"lang": 0.3, "dick": 0.036, "kopf": 0.032, "ohr": Vector2(0.016, 0.02), "ohr_w": 0.7, "schwanz": "faden",
		"schwanz_l": 0.13, "fell": Color("#a8683a"), "bauch": Color("#f3ecdc"), "schwanz_f": Color("#a8683a"),
		"schwanz_spitze": Color("#2f2520"), "satz": 0.3, "sprung": 0.05, "takt": 1.7, "halter": true, "scheu": 5.0,
	},
	"frosch": {
		"lang": 0.1, "dick": 0.04, "kopf": 0.034, "ohr": Vector2(0.005, 0.005), "schwanz": "kein",
		"fell": Color("#7fa35a"), "bauch": Color("#dfe0b0"), "glupsch": true, "satz": 0.32, "sprung": 0.13,
		"takt": 0.75, "scheu": 2.5,
	},
	"maus": {
		"lang": 0.1, "dick": 0.03, "ohr": Vector2(0.024, 0.026), "ohr_w": 0.9, "schwanz": "faden", "schwanz_l": 0.1,
		"fell": Color("#8c7b6c"), "bauch": Color("#d9cfc0"), "schwanz_f": Color("#c9a79a"), "satz": 0.13,
		"sprung": 0.012, "takt": 1.9, "halter": true, "scheu": 3.0,
	},
	# Runde 3: Marder, Biber, Otter (Schwanz "rute" = dick und waagerecht, "kelle" = platt), Kröte.
	"marder": {
		"lang": 0.42, "dick": 0.052, "kopf": 0.045, "ohr": Vector2(0.03, 0.032), "ohr_w": 0.6, "schwanz": "rute",
		"schwanz_l": 0.24, "fell": Color("#6f4f38"), "bauch": Color("#ecd9a8"), "schwanz_f": Color("#5a3f2d"),
		"satz": 0.35, "sprung": 0.07, "takt": 1.5, "halter": true, "scheu": 7.0,
	},
	"biber": {
		"lang": 0.58, "dick": 0.15, "kopf": 0.088, "ohr": Vector2(0.025, 0.03), "ohr_w": 1.0, "schwanz": "kelle",
		"schwanz_l": 0.26, "fell": Color("#735640"), "bauch": Color("#a58a6a"), "schwanz_f": Color("#4a3d34"),
		"satz": 0.25, "sprung": 0.03, "takt": 0.9, "halter": true, "scheu": 6.0,
	},
	"otter": {
		"lang": 0.6, "dick": 0.085, "kopf": 0.066, "ohr": Vector2(0.018, 0.022), "ohr_w": 1.0, "schwanz": "rute",
		"schwanz_l": 0.32, "fell": Color("#7d7062"), "bauch": Color("#e2d8c2"), "schwanz_f": Color("#6a5e52"),
		"satz": 0.38, "sprung": 0.06, "takt": 1.3, "halter": true, "scheu": 7.0,
	},
	"kroete": {
		"lang": 0.12, "dick": 0.055, "kopf": 0.04, "ohr": Vector2(0.005, 0.005), "schwanz": "kein",
		"fell": Color("#8a7450"), "bauch": Color("#d6c9a0"), "glupsch": true, "satz": 0.12, "sprung": 0.035,
		"takt": 0.8, "scheu": 2.0,
	},
}

static var _arten := {}
static var _netze := {}


static func art(name: String) -> Dictionary:
	if _arten.has(name):
		return _arten[name]
	var a := GRUND.duplicate()
	a.merge(ARTEN[name], true)
	a["name"] = name
	if float(a.kopf) <= 0.0:
		a.kopf = float(a.dick) * 0.74
	_arten[name] = a
	return a


static func rig(name: String) -> Dictionary:
	var a := art(name)
	return FigRig.neu("tier_" + name, gelenke(a), NAMEN, pose.bind(a))


static func tempo(name: String, nr: int) -> float:
	return float(TEMPO[nr]) * float(art(name).takt)


static func schritt(name: String, nr: int) -> float:
	var a := art(name)
	if nr == HOPPELN:
		return float(a.satz)
	if nr == FLIEHEN:
		return float(a.satz) * 3.0
	return 0.0


static func hoehe(name: String) -> float:
	var a := art(name)
	return float(a.dick) * 1.55 + float(a.kopf)


static func laenge(name: String) -> float:
	var a := art(name)
	return float(a.lang) * 1.25 + float(a.kopf)


static func v(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


static func _kopf_mitte(a: Dictionary) -> Vector3:
	return Vector3(0, float(a.dick) * 1.5, float(a.lang) * 0.42)


static func gelenke(a: Dictionary) -> Array:
	var l: float = a.lang
	var d: float = a.dick
	var km := _kopf_mitte(a)
	return [
		["wurzel", -1, Vector3.ZERO],
		["rumpf", 0, Vector3(0, d * 0.7, -l * 0.28)],
		["kopf", RUMPF, Vector3(0, d * 1.3, l * 0.3)],
		["ohren", KOPF, km + Vector3(0, float(a.kopf) * 0.7, -float(a.kopf) * 0.2)],
		["vorder", RUMPF, Vector3(0, d * 0.85, l * 0.28)],
		["hinter", 0, Vector3(0, d * 0.7, -l * 0.25)],
		["schwanz", RUMPF, Vector3(0, d * 1.0, -l * 0.48)],
	]


# --- Tätigkeiten --------------------------------------------------------------------

static func pose(nr: int, t: float, p: FigRig.Pose, a: Dictionary) -> void:
	var s := FigRig.s(t)
	var k := FigRig.c(t)
	var hoch := maxf(0.0, s)
	var unten := maxf(0.0, -s)
	var zuck := FigRig.s(t * 5.0) * FigRig.puls(t, 0.3, 0.38, 0.5)
	var mummel := FigRig.s(t * 8.0)
	match nr:
		SITZEN:
			# Sieht sich um, putzt sich kurz mit den Vorderpfoten das Gesicht, die Ohren drehen sich einzeln nach,
			# die Blume zuckt.
			var putz := FigRig.puls(t, 0.56, 0.64, 0.86)
			p.d[RUMPF].x = 0.012 * s - 0.22 * putz
			p.d[KOPF] = v(0.3 * putz + 0.07 * mummel * putz, 0.45 * FigRig.puls(t, 0.1, 0.22, 0.45))
			p.d[VORDER].x = (-0.85 + 0.12 * FigRig.s(t * 10.0)) * putz
			p.d[OHREN] = v(-0.25 * putz, 0.3 * FigRig.puls(t, 0.14, 0.24, 0.5), 0.25 * zuck)
			p.d[SCHWANZ].x = 0.35 * FigRig.s(t * 6.0) * FigRig.puls(t, 0.9, 0.93, 0.99)
		HOPPELN:
			p.ort.y = float(a.sprung) * hoch
			p.d[RUMPF].x = -0.34 * k * hoch
			p.d[KOPF].x = 0.2 * k * hoch
			p.d[VORDER].x = -0.7 * hoch + 0.15 * unten
			p.d[HINTER].x = 0.95 * hoch - 0.25 * unten
			p.d[OHREN].x = -0.35 * hoch
			p.d[SCHWANZ].x = 0.3 * hoch
		FRESSEN:
			# Mümmeln, dazwischen kurz aufsehen.
			var pause := FigRig.puls(t, 0.68, 0.76, 0.95)
			if a.halter:
				p.d[RUMPF].x = -0.7
				p.d[KOPF] = v(0.8 + 0.06 * mummel - 0.25 * pause, 0.4 * pause)
				p.d[VORDER].x = -0.95 + 0.04 * mummel
				p.d[SCHWANZ].x = 0.5
			else:
				p.d[RUMPF].x = 0.1
				p.d[KOPF] = v((0.6 + 0.07 * mummel) * (1.0 - 0.85 * pause), 0.35 * pause)
				p.d[OHREN] = v(-0.4 * (1.0 - pause), 0, 0.2 * zuck)
		MAENNCHEN:
			# Richtet sich auf, schaut nach links und rechts, sinkt wieder.
			var auf := FigRig.puls(t, 0.03, 0.14, 0.95)
			var blick := FigRig.puls(t, 0.24, 0.32, 0.5) - FigRig.puls(t, 0.55, 0.63, 0.82)
			p.d[RUMPF].x = -1.12 * auf
			p.d[KOPF] = v(1.0 * auf, 0.75 * blick)
			p.d[VORDER].x = 0.7 * auf
			p.d[OHREN] = v(0.1 * auf, 0, 0.2 * zuck)
			p.d[SCHWANZ].x = 0.6 * auf
		FLIEHEN:
			p.ort.y = float(a.sprung) * 0.9 * hoch
			p.d[RUMPF].x = -0.22 * k * hoch - 0.04
			p.d[KOPF].x = 0.15 * k * hoch - 0.1
			p.d[VORDER].x = -0.95 * hoch + 0.35 * unten
			p.d[HINTER].x = 1.25 * hoch - 0.5 * unten
			p.d[OHREN].x = -1.15
			p.d[SCHWANZ].x = 0.5


# --- Mesh ---------------------------------------------------------------------------

static func netz(name: String) -> ArrayMesh:
	if _netze.has(name):
		return _netze[name]
	var a := art(name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l: float = a.lang
	var d: float = a.dick
	var kr: float = a.kopf
	var fell: Color = a.fell
	var bauch: Color = a.bauch
	var st3 := N.MASKE_STOFF
	# Rumpf: Brust vorn, runde Keulen hinten, heller Bauch
	N.teil(st, N.ball(1.0, 7, 4), N.at(0, d * 1.05, 0, Vector3.ZERO, Vector3(d * 0.9, d, l * 0.5)), fell, RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, d * 1.12, -l * 0.2, Vector3.ZERO, Vector3(d * 1.0, d * 1.06, l * 0.3)), fell.darkened(0.05), RUMPF, st3)
	N.teil(st, N.ball(1.0, 6, 3), N.at(0, d * 0.8, l * 0.02, Vector3.ZERO, Vector3(d * 0.8, d * 0.78, l * 0.45)), bauch, RUMPF)
	if a.stacheln != null:
		# Stachelkleid: eine dunkle Kuppel über Rücken und Flanken, darauf Reihen kurzer Stacheln.
		var sta: Color = a.stacheln
		N.teil(st, N.ball(1.0, 7, 4), N.at(0, d * 1.2, -l * 0.04, Vector3.ZERO, Vector3(d * 1.16, d * 1.2, l * 0.56)), sta, RUMPF, st3)
		for i in 5:
			var fz := -0.82 + 0.36 * i
			for j in 5:
				var w := -1.1 + 0.55 * j
				var breit := sqrt(maxf(0.05, 1.0 - fz * fz))
				var fuss := Vector3(sin(w) * d * 1.14 * breit, d * 1.2 + cos(w) * d * 1.18 * breit, -l * 0.04 + fz * l * 0.54)
				N.teil(st, N.cyl(0.0, d * 0.15, d * 0.5, 3), N.at(fuss.x, fuss.y, fuss.z, Vector3(-0.5, 0, -w)), sta.lightened(0.3 if (i + j) % 2 == 0 else 0.12), RUMPF)
	# Kopf
	var km := _kopf_mitte(a)
	N.teil(st, N.ball(1.0, 6, 3), N.at(km.x, km.y, km.z, Vector3.ZERO, Vector3(kr * 0.92, kr * 0.95, kr * 1.15)), fell.lightened(0.04), KOPF, st3)
	N.teil(st, N.box(kr * 0.8, kr * 0.62, kr * 0.6), N.at(0, km.y - kr * 0.28, km.z + kr * 0.95), bauch, KOPF)
	N.teil(st, N.box(kr * 0.3, kr * 0.22, kr * 0.12), N.at(0, km.y - kr * 0.06, km.z + kr * 1.27), AUGE.lightened(0.25), KOPF)
	var ohr: Vector2 = a.ohr
	var ow: float = a.ohr_w
	for side in [1.0, -1.0]:
		var s: float = side
		if a.glupsch:
			N.teil(st, N.ball(kr * 0.34, 5, 3), N.at(s * kr * 0.55, km.y + kr * 0.78, km.z + kr * 0.2), fell.lightened(0.1), KOPF)
			N.teil(st, N.box(kr * 0.14, kr * 0.26, kr * 0.26), N.at(s * kr * 0.84, km.y + kr * 0.82, km.z + kr * 0.24), AUGE, KOPF)
		else:
			N.teil(st, N.ball(1.0, 5, 2), N.at(s * kr * 0.82, km.y + kr * 0.18, km.z + kr * 0.42, Vector3.ZERO, Vector3(kr * 0.1, kr * 0.19, kr * 0.19)), AUGE, KOPF)
			N.teil(st, N.box(kr * 0.04, kr * 0.09, kr * 0.09), N.at(s * kr * 0.9, km.y + kr * 0.25, km.z + kr * 0.48), WEISS, KOPF)
		var ox := s * (kr * 0.42 + sin(ow) * ohr.x * 0.5)
		var oy := km.y + kr * 0.62 + cos(ow) * ohr.x * 0.5
		# Löffel: unten schmal, oben rund auslaufend, innen heller.
		var oxf := N.at(ox, oy, km.z - kr * 0.25, Vector3(-0.2, 0, -ow * s))
		N.ohne_deckel = true
		N.teil(st, N.cyl(ohr.y * 0.6, ohr.y * 0.34, ohr.x * 0.6, 4), oxf * N.at(0, -ohr.x * 0.2, 0, Vector3.ZERO, Vector3(1.0, 1.0, 0.45)), fell.darkened(0.1), OHREN, st3)
		N.teil(st, N.cyl(ohr.y * 0.16, ohr.y * 0.6, ohr.x * 0.4, 4), oxf * N.at(0, ohr.x * 0.3, 0, Vector3.ZERO, Vector3(1.0, 1.0, 0.45)), fell.darkened(0.1), OHREN, st3)
		N.ohne_deckel = false
		N.teil(st, N.box(ohr.y * 0.4, ohr.x * 0.62, ohr.y * 0.06), N.at(0, 0, 0, Vector3(-0.2, 0, -ow * s)).translated(Vector3(ox, oy, km.z - kr * 0.25) + Basis.from_euler(Vector3(-0.2, 0, -ow * s)) * Vector3(0, 0, ohr.y * 0.22)), bauch.lerp(Color("#d9a79a"), 0.5), OHREN)
		if a.ohr_spitze != null:
			var hx := s * (kr * 0.42 + sin(ow) * ohr.x * 0.92)
			var hy := km.y + kr * 0.62 + cos(ow) * ohr.x * 0.92
			N.teil(st, N.box(ohr.y * 1.04, ohr.x * 0.2, ohr.y * 0.44), N.at(hx, hy, km.z - kr * 0.25 - ohr.x * 0.09, Vector3(-0.2, 0, -ow * s)), a.ohr_spitze, OHREN)
		# Vorderpfoten und Hinterläufe mit langen Füßen
		N.teil(st, N.box(d * 0.32, d * 0.85, d * 0.34), N.at(s * d * 0.45, d * 0.43, l * 0.28), fell.darkened(0.08), VORDER, st3)
		N.teil(st, N.box(d * 0.36, d * 0.16, d * 0.5), N.at(s * d * 0.45, d * 0.08, l * 0.3 + d * 0.1), bauch.darkened(0.06), VORDER)
		N.teil(st, N.ball(1.0, 5, 3), N.at(s * d * 0.72, d * 0.68, -l * 0.2, Vector3.ZERO, Vector3(d * 0.42, d * 0.62, l * 0.22)), fell.darkened(0.07), HINTER, st3)
		N.teil(st, N.box(d * 0.36, d * 0.22, l * 0.36), N.at(s * d * 0.74, d * 0.11, -l * 0.08), bauch.darkened(0.08), HINTER)
	_schwanz(st, a)
	st.generate_normals()
	var mesh := st.commit()
	var weit := maxf(l * 2.2, 0.3)
	mesh.custom_aabb = AABB(Vector3(-weit, -0.2, -weit), Vector3(weit * 2.0, weit * 2.0 + 0.3, weit * 2.0))
	_netze[name] = mesh
	return mesh


static func _schwanz(st: SurfaceTool, a: Dictionary) -> void:
	var l: float = a.lang
	var d: float = a.dick
	var sl: float = a.schwanz_l
	var fell: Color = a.fell
	var farbe: Color = a.schwanz_f if a.schwanz_f != null else fell.darkened(0.1)
	var fuss := Vector3(0, d * 1.0, -l * 0.48)
	match str(a.schwanz):
		"blume":
			N.teil(st, N.ball(d * 0.42, 5, 3), N.at(fuss.x, fuss.y + d * 0.1, fuss.z - d * 0.12), WEISS, SCHWANZ)
		"stummel":
			N.teil(st, N.box(d * 0.4, d * 0.3, sl), N.at(fuss.x, fuss.y - d * 0.45, fuss.z - sl * 0.3, Vector3(-0.4, 0, 0)), farbe, SCHWANZ)
		"faden":
			# Hoch genug, dass auch ein langer Schwanz nicht in den Boden taucht.
			var fy := maxf(d * 0.4, sl * 0.36)
			N.teil(st, N.box(d * 0.16, d * 0.16, sl), N.at(fuss.x, fy, fuss.z - sl * 0.45, Vector3(-0.3, 0, 0)), farbe, SCHWANZ)
			if a.schwanz_spitze != null:
				var ende := Basis.from_euler(Vector3(-0.3, 0, 0)) * Vector3(0, 0, -sl * 0.42)
				N.teil(st, N.box(d * 0.2, d * 0.2, sl * 0.3), N.at(fuss.x, fy + ende.y, fuss.z - sl * 0.45 + ende.z, Vector3(-0.3, 0, 0)), a.schwanz_spitze, SCHWANZ)
		"rute":
			# Dicker Fellschwanz, fast waagerecht nach hinten (Marder, Otter).
			var ry := maxf(d * 0.7, sl * 0.2)
			N.teil(st, N.box(d * 0.5, d * 0.45, sl), N.at(fuss.x, ry, fuss.z - sl * 0.42, Vector3(-0.2, 0, 0)), farbe, SCHWANZ, N.MASKE_STOFF)
		"kelle":
			# Platte, breite Kelle flach über dem Boden (Biber).
			N.teil(st, N.box(d * 0.9, d * 0.16, sl), N.at(fuss.x, d * 0.25, fuss.z - sl * 0.42), farbe, SCHWANZ)
		"busch":
			# Hoch über den Rücken, oben nach vorn gebogen.
			N.teil(st, N.cyl(d * 1.0, d * 0.5, sl * 0.8, 6), N.at(fuss.x, fuss.y + sl * 0.36, fuss.z - d * 0.5, Vector3(-0.22, 0, 0)), fell.lightened(0.06), SCHWANZ, N.MASKE_STOFF)
			N.teil(st, N.ball(1.0, 6, 3), N.at(fuss.x, fuss.y + sl * 0.84, fuss.z - d * 0.55, Vector3(0.5, 0, 0), Vector3(d * 0.95, sl * 0.26, d * 1.05)), fell.lightened(0.12), SCHWANZ, N.MASKE_STOFF)
