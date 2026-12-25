extends RefCounted
## Truppen des Aufbaus (Fassung 3): Bogenschütze, Speerträger, Späher. Dasselbe Gerüst, dasselbe Material und
## dieselben INSTANCE_CUSTOM-Werte wie Insulaner und Wächter (fig_rig.gd, fig_posen.gd); gebaut aus den Bausteinen
## von fig_netz.gd. Der Kern wählt die Erscheinung über den Schlüssel:
##
##   mm.mesh = FigTruppen.mesh("bogenschuetze", farbe, form)      # form: circle, triangle, diamond, square
##   mi.material_override = FigRig.material(P.rig())
##   mm.set_instance_custom_data(i, Color(takt, FigTruppen.TAETIGKEIT["bogenschuetze"].angriff, keim, 0.0))

const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

## Die Schlüssel der Truppen, fest mit dem Kern abgestimmt.
const KEYS: Array = ["bogenschuetze", "speertraeger", "spaeher"]
## Anzeigenamen (Deutsch) für Vorschau und Werkzeuge.
const NAMEN := {"bogenschuetze": "Bogenschütze", "speertraeger": "Speerträger", "spaeher": "Späher"}  # i18n: aus

## Welche Tätigkeit (Nummer aus fig_posen.gd) zu welchem Anlass passt. „ruhe“ ist eine Folge zum Abwechseln,
## „sonder“ die Bewegung, die nur diese Truppe hat.
const TAETIGKEIT := {
	"bogenschuetze": {
		"stehen": P.WARTEN, "ruhe": [P.WARTEN, P.UMSEHEN, P.WARTEN, P.REDEN], "gehen": P.GEHEN, "laufen": P.LAUFEN,
		"angriff": P.BOGEN, "jubel": P.JUBELN, "sonder": P.BOGEN,
	},
	"speertraeger": {
		"stehen": P.WACHE, "ruhe": [P.WACHE], "gehen": P.MARSCH, "laufen": P.WAFFE_TRAGEN,
		"angriff": P.ANGRIFF, "abwehr": P.BLOCK, "ueben": P.UEBEN, "jubel": P.JUBELN, "sonder": P.BLOCK,
	},
	"spaeher": {
		"stehen": P.UMSEHEN, "ruhe": [P.UMSEHEN, P.SPAEHEN, P.WARTEN], "gehen": P.GEHEN, "laufen": P.LAUFEN,
		"angriff": P.HORN, "jubel": P.WINKEN, "sonder": P.SPAEHEN, "signal": P.HORN,
	},
}

const KNOCHEN := Color("#e6d9bd")
const SEHNE := Color("#efe6d0")

static var _cache := {}


## Mesh einer Truppe in Farbe und Form des Volks (gemerkt). Unbekannter Schlüssel: null.
static func mesh(key: String, col: Color, form: String) -> ArrayMesh:
	if key not in KEYS:
		return null
	var name := "%s_%s_%s" % [key, col.to_html(false), form]
	if _cache.has(name):
		return _cache[name]
	var st := FigNetz._begin()
	var rand := AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.8, 4.4))
	match key:
		"bogenschuetze":
			_bogenschuetze(st, col, form)
		"speertraeger":
			_speertraeger(st, col, form)
			rand = AABB(Vector3(-2.6, -0.6, -2.6), Vector3(5.2, 4.2, 5.2))
		_:
			_spaeher(st, col, form)
	var m := FigNetz._end(st, rand)
	_cache[name] = m
	return m


## Der fliegende Pfeil als eigenes kleines Mesh: Nocke im Ursprung, Spitze nach +Z, Farbe je Ecke.
## Start im Raum der Welt: figur_xf * FigTruppen.abflug().
static func pfeil() -> ArrayMesh:
	if _cache.has("pfeil"):
		return _cache["pfeil"]
	var st := FigNetz._begin()
	_pfeil(st, Vector3.ZERO, P.W, 0)
	var m := FigNetz._end(st, AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, P.PFEIL_LANG + 0.2)))
	_cache["pfeil"] = m
	return m


## Lage des Pfeils im Augenblick des Schusses (P.BOGEN_SCHUSS) im Raum der Figur: Ursprung an der Nocke,
## +Z in Flugrichtung.
static func abflug() -> Transform3D:
	var xf := FigRig.gelenk_xf(P.rig(), P.BOGEN, P.BOGEN_SCHUSS - 1.0 / P.PROBEN, P.HR)
	return Transform3D(xf.basis.orthonormalized(), xf * P.PFEIL_NOCKE)


# --- Bausteine ----------------------------------------------------------------------

static func _t(st: SurfaceTool, m: Mesh, xf: Transform3D, col: Color, gelenk: int, maske := 0.0, zeig := 0) -> void:
	FigNetz.teil(st, m, xf, col, gelenk, maske, zeig)


## Lage eines Zylinders, der von a nach b reicht (seine Achse +Y zeigt zu b).
static func _von_bis(a: Vector3, b: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var hilf := Vector3(1, 0, 0) if absf(y.x) < 0.9 else Vector3(0, 0, 1)
	var x := y.cross(hilf).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)


## Stab von a nach b mit Halbmesser ra (bei a) und rb (bei b), ohne Deckel.
static func _stab(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, seg: int, col: Color, gelenk: int, zeig := 0, deckel := false) -> void:
	FigNetz.ohne_deckel = not deckel
	_t(st, FigNetz.cyl(rb, ra, a.distance_to(b), seg), _von_bis(a, b), col, gelenk, 0.0, zeig)
	FigNetz.ohne_deckel = false


## Pfeil mit der Nocke bei n, Schaft nach +Z.
static func _pfeil(st: SurfaceTool, n: Vector3, gelenk: int, zeig: int) -> void:
	var quer := Vector3(PI * 0.5, 0, 0)
	var lang := P.PFEIL_LANG
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.009, 0.009, lang, 4), FigNetz.at(n.x, n.y, n.z + lang * 0.5, quer), FigNetz.WOOD.lightened(0.25), gelenk, 0.0, zeig)
	FigNetz.ohne_deckel = false
	_t(st, FigNetz.cyl(0.0, 0.024, 0.08, 4), FigNetz.at(n.x, n.y, n.z + lang + 0.03, quer), FigNetz.STEEL, gelenk, 0.0, zeig)
	_t(st, FigNetz.box(0.06, 0.006, 0.11), FigNetz.at(n.x, n.y, n.z + 0.075), FigNetz.LEINEN, gelenk, 0.0, zeig)
	_t(st, FigNetz.box(0.006, 0.06, 0.11), FigNetz.at(n.x, n.y, n.z + 0.075), FigNetz.LEINEN.darkened(0.08), gelenk, 0.0, zeig)


## Langbogen in der linken Hand: Wurfarme in drei Stücken, ruhende Sehne (verschwindet im vollen Auszug) und
## gespannte Sehne bis zur Nocke (nur im vollen Auszug).
static func _bogen(st: SurfaceTool, col: Color) -> void:
	var g := P.BOGEN_GRIFF
	var s := P.bogen_sehne()
	var holz := FigNetz.WOOD.lightened(0.1)
	_stab(st, g + Vector3(0, 0, -0.075), g + Vector3(0, 0, 0.075), 0.027, 0.027, 6, FigNetz.LEATHER.darkened(0.25), P.HL, 0, true)
	var z := [0.07, 0.24, 0.42, P.BOGEN_HALB]
	var ab := [0.0, 0.022, 0.075, P.BOGEN_SEHNE]
	var r := [0.024, 0.021, 0.016, 0.011]
	for seite in [1.0, -1.0]:
		for i in 3:
			var a: Vector3 = g + s * float(ab[i]) + Vector3(0, 0, float(z[i]) * seite)
			var b: Vector3 = g + s * float(ab[i + 1]) + Vector3(0, 0, float(z[i + 1]) * seite)
			_stab(st, a, b, r[i], r[i + 1], 5, holz.darkened(0.05 * i), P.HL, 0, i == 2)
		var spitze: Vector3 = g + s * P.BOGEN_SEHNE + Vector3(0, 0, P.BOGEN_HALB * seite)
		_t(st, FigNetz.ball(0.018, 4, 2), Transform3D(Basis.IDENTITY, spitze), col, P.HL)
		# Gespannt: von der Spitze zur Nocke.
		_stab(st, spitze, g + s * P.BOGEN_AUSZUG, 0.006, 0.006, 3, SEHNE, P.HL, P.WZ_ZUG)
	_stab(st, g + s * P.BOGEN_SEHNE + Vector3(0, 0, -P.BOGEN_HALB), g + s * P.BOGEN_SEHNE + Vector3(0, 0, P.BOGEN_HALB), 0.006, 0.006, 3, SEHNE, P.HL, P.WZ_NICHT + P.WZ_ZUG)


## Zeichen des Volks auf der Brust (wächst mit dem Körperbau der Brust).
static func _brustzeichen(st: SurfaceTool, form: String, farbe: Color, x: float, y: float, z: float, groesse := 0.075) -> void:
	FigNetz.gruppe = FigNetz.G_BRUST
	FigNetz._form(st, Vector3(x, y, z), Vector3(0, 0, 1), groesse, form, farbe, P.R)
	FigNetz.gruppe = 0


# --- Bogenschütze -------------------------------------------------------------------

## Schlank und leicht: Leinenkittel, kurzes Wams in der Volksfarbe, Jagdhut mit Feder, Armschutz am Bogenarm,
## Köcher über der rechten Schulter. Bogen in der Linken, der Pfeil erscheint mit dem Schuss.
static func _bogenschuetze(st: SurfaceTool, col: Color, form: String) -> void:
	var t := FigNetz._tracht(col, form)
	var leder := FigNetz.LEATHER
	var wams := col.darkened(0.1)
	FigNetz._beine2(st, t.hose, leder.darkened(0.3), leder.lightened(0.05))
	FigNetz._rumpf(st, t.hose, t.kittel, leder.darkened(0.35), -0.04)
	# Wams über der Brust, vorn geschnürt.
	FigNetz.gruppe = FigNetz.G_BRUST
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.221, 0.204, 0.21, 8), FigNetz._oval(0, 0.965, 0.0, 0.8), wams, P.R, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	for i in 3:
		_t(st, FigNetz.box(0.06, 0.012, 0.012), FigNetz.at(0, 0.9 + i * 0.055, 0.172, Vector3(0, 0, 0.5 * (1 - 2 * (i % 2)))), FigNetz.LEINEN, P.R)
	FigNetz.gruppe = FigNetz.G_BAUCH
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.204, 0.214, 0.06, 8), FigNetz._oval(0, 0.83, 0.0, 0.81), wams.darkened(0.12), P.R, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	FigNetz.gruppe = 0
	_brustzeichen(st, form, FigNetz.LEINEN, 0.105, 1.0, 0.158, 0.07)
	# Köchergurt quer über die Brust (von der rechten Schulter zur linken Hüfte).
	_t(st, FigNetz.box(0.05, 0.6, 0.02), FigNetz.at(-0.02, 0.9, 0.178, Vector3(-0.05, 0, 0.62)), leder.darkened(0.1), P.R)
	FigNetz._arme2(st, t.aermel, leder.darkened(0.2))
	# Armschutz am Bogenarm, Fingerleder an der Zughand.
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.068, 0.058, 0.14, 6), FigNetz.at(P.SCHULTER, 0.69, 0.0), leder.darkened(0.15), P.UL)
	_t(st, FigNetz.cyl(0.07, 0.07, 0.02, 6), FigNetz.at(P.SCHULTER, 0.745, 0.0), leder.darkened(0.4), P.UL)
	FigNetz.ohne_deckel = false
	_t(st, FigNetz.box(0.075, 0.03, 0.09), FigNetz.at(-P.SCHULTER, 0.585, 0.0), leder.darkened(0.3), P.HR)
	FigNetz._kopf2(st)
	FigNetz._haare(st)
	FigNetz._bart(st)
	# Jagdhut: runde Kappe, vorn spitz ausgezogen, hinten aufgeschlagen, Feder.
	FigNetz.ohne_boden = true
	_t(st, FigNetz.cyl(0.12, 0.212, 0.17, 8), FigNetz.at(0, 1.535, -0.015), col, P.K)
	FigNetz.ohne_boden = false
	_t(st, FigNetz.cyl(0.0, 0.215, 0.4, 4), FigNetz.at(0, 1.462, 0.1, Vector3(PI * 0.5 - 0.12, 0, 0), Vector3(1.0, 1.0, 0.16)), col.darkened(0.2), P.K)
	_t(st, FigNetz.box(0.4, 0.07, 0.17), FigNetz.at(0, 1.49, -0.17, Vector3(-0.45, 0, 0)), col.darkened(0.2), P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.035, 0.065, 0.3), FigNetz.at(side * 0.205, 1.475, -0.04, Vector3(0.12, 0, 0)), col.darkened(0.2), P.K)
	var kiel := Vector3(-0.2, 1.5, 0.02)
	var fahne := Vector3(-0.25, 1.73, -0.2)
	_t(st, FigNetz.box(0.07, kiel.distance_to(fahne), 0.02), _von_bis(kiel, fahne), FigNetz.LEINEN, P.K)
	_t(st, FigNetz.box(0.055, 0.09, 0.024), _von_bis(fahne - (fahne - kiel).normalized() * 0.05, fahne + (fahne - kiel).normalized() * 0.04), wams.lightened(0.25), P.K)
	# Köcher auf dem Rücken; die Öffnung liegt hinter der rechten Schulter (dort greift die Hand im Schuss hin).
	var unten := Vector3(0.05, 0.7, -0.23)
	var oben := Vector3(-0.19, 1.16, -0.21)
	_stab(st, unten, oben, 0.06, 0.078, 6, leder.darkened(0.12), P.R, 0, true)
	var rand := unten.lerp(oben, 0.93)
	_stab(st, rand, oben + (oben - unten).normalized() * 0.012, 0.083, 0.083, 6, col.darkened(0.15), P.R)
	var achse := (oben - unten).normalized()
	for i in 4:
		var w := TAU * i / 4.0 + 0.4
		var ab := Vector3(cos(w), 0, sin(w)) * 0.035
		var fuss := oben + ab
		_stab(st, fuss - achse * 0.02, fuss + achse * 0.13, 0.007, 0.007, 3, FigNetz.WOOD.lightened(0.25), P.R)
		_t(st, FigNetz.box(0.045, 0.1, 0.008), Transform3D(_von_bis(fuss, fuss + achse).basis * Basis(Vector3.UP, w), fuss + achse * 0.1), FigNetz.LEINEN if i % 2 == 0 else col.lightened(0.2), P.R)
	# Gürteltasche und Jagdmesser.
	_t(st, FigNetz.box(0.1, 0.11, 0.06), FigNetz.at(0.17, 0.66, 0.13, Vector3(0, 0.5, 0)), leder.darkened(0.05), P.R)
	_t(st, FigNetz.box(0.105, 0.035, 0.065), FigNetz.at(0.17, 0.705, 0.13, Vector3(0, 0.5, 0)), leder.darkened(0.3), P.R)
	_t(st, FigNetz.box(0.04, 0.17, 0.05), FigNetz.at(-0.2, 0.63, 0.07, Vector3(0, 0, 0.15)), leder.darkened(0.25), P.R)
	_t(st, FigNetz.box(0.03, 0.055, 0.04), FigNetz.at(-0.207, 0.745, 0.07), FigNetz.WOOD.darkened(0.2), P.R)
	_bogen(st, col)
	for zeig in [P.WZ_PFEIL, P.WZ_ZUG]:
		_pfeil(st, P.PFEIL_NOCKE, P.HR, zeig)


# --- Speerträger --------------------------------------------------------------------

## Zäh und breit: gestepptes Wams, Polster auf den Schultern, Wickelgamaschen, Hirnhaube über der Bundhaube,
## kleiner Rundschild mit dem Zeichen des Volks, langer Speer mit Flügeln und Wimpel.
static func _speertraeger(st: SurfaceTool, col: Color, form: String) -> void:
	var t := FigNetz._tracht(col, form)
	var leder := FigNetz.LEATHER
	var stahl := FigNetz.STEEL
	var wams := Color("#c7b189").lerp(col, 0.16)
	var naht := wams.darkened(0.16)
	var w := 1.1
	FigNetz._beine2(st, t.hose.darkened(0.06), FigNetz.BOOT, FigNetz.LEINEN.darkened(0.18))
	# Wickelgamaschen: zwei Bänder um jedes Schienbein.
	FigNetz.ohne_deckel = true
	for side in [1.0, -1.0]:
		var schien := P.SL if side > 0.0 else P.SR
		for y in [0.2, 0.25]:
			_t(st, FigNetz.cyl(0.07, 0.068, 0.026, 6), FigNetz._oval(side * 0.11, y, 0.0, 0.95), FigNetz.LEINEN.darkened(0.3), schien)
	FigNetz.ohne_deckel = false
	FigNetz._rumpf(st, t.hose, wams, leder.darkened(0.38), w - 1.0)
	# Steppnähte rund um Brust und Bauch, breiter Gurt in der Volksfarbe über dem Ledergürtel.
	FigNetz.ohne_deckel = true
	FigNetz.gruppe = FigNetz.G_BRUST
	for y in [0.905, 0.965, 1.025]:
		var r := lerpf(0.205, 0.222, (y - 0.865) / 0.2) * w + 0.004
		_t(st, FigNetz.cyl(r, r, 0.014, 8), FigNetz._oval(0, y, 0.0, 0.78), naht, P.R, FigNetz.MASKE_STOFF)
	FigNetz.gruppe = FigNetz.G_BAUCH
	for y in [0.585, 0.645]:
		var r := lerpf(0.255, 0.218, (y - 0.53) / 0.2) * w + 0.004
		_t(st, FigNetz.cyl(r, r, 0.014, 8), FigNetz._oval(0, y, 0.005, 0.8), naht, P.R, FigNetz.MASKE_STOFF)
	_t(st, FigNetz.cyl(0.213 * w, 0.218 * w, 0.05, 8), FigNetz._oval(0, 0.795, 0.0, 0.82), col, P.R)
	FigNetz.gruppe = 0
	# Stehkragen
	_t(st, FigNetz.cyl(0.105, 0.125, 0.07, 8), FigNetz.at(0, 1.135, -0.005), wams.darkened(0.08), P.R, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	_brustzeichen(st, form, col, 0.0, 0.975, 0.196, 0.09)
	FigNetz._arme2(st, wams.lightened(0.03), leder.darkened(0.25))
	for side in [1.0, -1.0]:
		var ober := P.OL if side > 0.0 else P.OR
		var unter := P.UL if side > 0.0 else P.UR
		# Schulterpolster in zwei Wülsten, Naht am Oberarm, lederne Armschiene.
		_t(st, FigNetz.ball(0.118, 7, 3), FigNetz.at(side * (P.SCHULTER - 0.005), 1.025, 0, Vector3.ZERO, Vector3(1.0, 0.62, 1.05)), wams.darkened(0.06), ober, FigNetz.MASKE_STOFF)
		FigNetz.ohne_deckel = true
		_t(st, FigNetz.cyl(0.092, 0.084, 0.05, 7), FigNetz.at(side * P.SCHULTER, 0.955, 0), naht, ober, FigNetz.MASKE_STOFF)
		_t(st, FigNetz.cyl(0.066, 0.056, 0.13, 6), FigNetz.at(side * P.SCHULTER, 0.69, 0), leder.darkened(0.12), unter)
		FigNetz.ohne_deckel = false
	FigNetz._kopf2(st)
	FigNetz._bart(st)
	# Bundhaube (gepolstert, unter dem Kinn gebunden) und darüber die eiserne Hirnhaube mit Rand.
	var haube := FigNetz.LEINEN.darkened(0.14)
	_t(st, FigNetz.ball(0.212, 8, 4), FigNetz.at(0, 1.325, -0.045, Vector3.ZERO, Vector3(1.0, 1.02, 0.9)), haube, P.K)
	for side in [1.0, -1.0]:
		_t(st, FigNetz.box(0.03, 0.2, 0.1), FigNetz.at(side * 0.185, 1.25, 0.03, Vector3(0, 0, side * 0.1)), haube.darkened(0.06), P.K)
	_t(st, FigNetz.box(0.2, 0.03, 0.08), FigNetz.at(0, 1.155, 0.07), haube.darkened(0.1), P.K)
	_t(st, FigNetz.ball(0.218, 8, 3), FigNetz.at(0, 1.4, -0.03, Vector3.ZERO, Vector3(1.0, 0.72, 0.98)), stahl, P.K)
	_t(st, FigNetz.cyl(0.222, 0.228, 0.032, 8), FigNetz.at(0, 1.405, -0.03), stahl.darkened(0.22), P.K)
	_t(st, FigNetz.cyl(0.224, 0.224, 0.016, 8), FigNetz.at(0, 1.43, -0.03), col, P.K)
	_t(st, FigNetz.box(0.03, 0.05, 0.03), FigNetz.at(0, 1.555, -0.03), stahl.lightened(0.1), P.K)
	# Kleiner Rundschild am linken Unterarm.
	var hoch := Vector3(0, 0, PI * 0.5)
	var sx := P.SCHULTER + 0.082
	_t(st, FigNetz.cyl(0.225, 0.225, 0.036, 10), FigNetz.at(sx, 0.69, 0, hoch), col.darkened(0.3), P.UL)
	_t(st, FigNetz.cyl(0.19, 0.19, 0.03, 10), FigNetz.at(sx + 0.012, 0.69, 0, hoch), col, P.UL)
	FigNetz._form(st, Vector3(sx + 0.03, 0.69, 0), Vector3(1, 0, 0), 0.17, form, FigNetz.LEINEN.darkened(0.05), P.UL)
	_t(st, FigNetz.ball(0.05, 6, 2), FigNetz.at(sx + 0.036, 0.69, 0), stahl, P.UL)
	# Langer Speer in der Rechten (Fuß wie beim Wächter bei -0,76, damit er in der Wache am Boden steht).
	var h := Vector3(-P.SCHULTER, 0.56, 0)
	var quer := Vector3(PI * 0.5, 0, 0)
	_t(st, FigNetz.cyl(0.02, 0.025, 2.3, 6), FigNetz.at(h.x, h.y, 0.39, quer), FigNetz.WOOD.darkened(0.05), P.HR)
	_t(st, FigNetz.cyl(0.0, 0.055, 0.3, 4), FigNetz.at(h.x, h.y, 1.69, quer, Vector3(1.0, 1.0, 0.45)), stahl, P.HR)
	_t(st, FigNetz.cyl(0.03, 0.036, 0.09, 6), FigNetz.at(h.x, h.y, 1.5, quer), stahl.darkened(0.2), P.HR)
	_t(st, FigNetz.box(0.19, 0.022, 0.035), FigNetz.at(h.x, h.y, 1.47), stahl.darkened(0.1), P.HR)
	_t(st, FigNetz.cyl(0.03, 0.022, 0.06, 6), FigNetz.at(h.x, h.y, -0.735, quer), stahl.darkened(0.2), P.HR)
	_t(st, FigNetz.cyl(0.032, 0.032, 0.2, 6), FigNetz.at(h.x, h.y, 0.02, quer), leder.darkened(0.3), P.HR)
	# Wimpel unter der Tülle: zwei Zipfel in der Volksfarbe.
	_t(st, FigNetz.box(0.012, 0.15, 0.13), FigNetz.at(h.x, h.y - 0.09, 1.36), col, P.HR, FigNetz.MASKE_STOFF)
	_t(st, FigNetz.box(0.012, 0.09, 0.1), FigNetz.at(h.x, h.y - 0.19, 1.3, Vector3(0.5, 0, 0)), col.lightened(0.15), P.HR, FigNetz.MASKE_STOFF)


# --- Späher -------------------------------------------------------------------------

## Leicht und flink: kurzer Kittel, Umhang bis zum Knie, Kapuze auf dem Kopf, weiche Stiefel, Signalhorn am Gurt
## (in der Tätigkeit „horn“ in der Hand am Mund), Dolch und Umhängetasche.
static func _spaeher(st: SurfaceTool, col: Color, form: String) -> void:
	var t := FigNetz._tracht(col, form)
	var leder := FigNetz.LEATHER
	var mantel := col.darkened(0.28).lerp(Color("#6b6a55"), 0.3)
	var futter := col.lightened(0.12)
	FigNetz._beine2(st, t.hose.darkened(0.08), leder.darkened(0.3), leder.lightened(0.08))
	FigNetz._rumpf(st, t.hose, t.kittel.darkened(0.1), leder.darkened(0.35), -0.05)
	FigNetz._arme2(st, t.aermel.darkened(0.1), leder.darkened(0.2))
	FigNetz._kopf2(st)
	FigNetz._bart(st)
	# Umhang: Schulterkragen, Rückenbahn in zwei Stücken (fällt nach hinten aus), Saum in der Volksfarbe, Spange.
	_t(st, FigNetz.cyl(0.13, 0.305, 0.16, 8), FigNetz._oval(0, 1.045, -0.005, 0.86), mantel, P.R, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.308, 0.308, 0.028, 8), FigNetz._oval(0, 0.972, -0.005, 0.86), mantel.darkened(0.16), P.R, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	_t(st, FigNetz.box(0.32, 0.34, 0.03), FigNetz.at(0, 0.84, -0.2, Vector3(0.05, 0, 0)), mantel, P.R, FigNetz.MASKE_STOFF)
	_t(st, FigNetz.box(0.34, 0.3, 0.03), FigNetz.at(0, 0.545, -0.232, Vector3(0.16, 0, 0)), mantel.darkened(0.04), P.R, FigNetz.MASKE_STOFF)
	_t(st, FigNetz.box(0.345, 0.03, 0.036), FigNetz.at(0, 0.4, -0.256, Vector3(0.16, 0, 0)), futter, P.R)
	for side in [1.0, -1.0]:
		# Seitenbahnen legen sich um die Schultern nach vorn.
		_t(st, FigNetz.box(0.2, 0.6, 0.03), FigNetz.at(side * 0.235, 0.72, -0.155, Vector3(0.09, side * -0.75, 0)), mantel.darkened(0.09), P.R, FigNetz.MASKE_STOFF)
		_t(st, FigNetz.box(0.205, 0.03, 0.036), FigNetz.at(side * 0.238, 0.425, -0.185, Vector3(0.09, side * -0.75, 0)), futter.darkened(0.06), P.R)
	_brustzeichen(st, form, Color("#d9b65a"), 0.0, 1.035, 0.262, 0.07)
	# Kapuze auf dem Kopf: Haube, Rand um das Gesicht, Zipfel nach hinten.
	_t(st, FigNetz.ball(0.236, 8, 4), FigNetz.at(0, 1.335, -0.075, Vector3.ZERO, Vector3(1.0, 1.03, 0.82)), mantel, P.K, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.212, 0.226, 0.07, 8), FigNetz.at(0, 1.32, 0.075, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 1.06)), mantel.darkened(0.14), P.K, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	FigNetz.ohne_deckel = true
	_t(st, FigNetz.cyl(0.0, 0.1, 0.22, 5), _von_bis(Vector3(0, 1.46, -0.2), Vector3(0, 1.36, -0.4)), mantel.darkened(0.06), P.K, FigNetz.MASKE_STOFF)
	FigNetz.ohne_deckel = false
	_t(st, FigNetz.cyl(0.12, 0.17, 0.09, 7), FigNetz.at(0, 1.13, -0.09, Vector3(-0.35, 0, 0)), mantel.darkened(0.08), P.R, FigNetz.MASKE_STOFF)
	# Gurt quer über die Brust (linke Schulter zur rechten Hüfte), daran die Tasche; Dolch rechts am Gürtel.
	_t(st, FigNetz.box(0.045, 0.56, 0.02), FigNetz.at(0.02, 0.86, 0.176, Vector3(-0.05, 0, -0.62)), leder.darkened(0.1), P.R)
	_t(st, FigNetz.box(0.07, 0.15, 0.17), FigNetz.at(-0.235, 0.62, -0.04), leder.lightened(0.05), P.R)
	_t(st, FigNetz.box(0.075, 0.06, 0.175), FigNetz.at(-0.237, 0.68, -0.04), leder.darkened(0.25), P.R)
	_t(st, FigNetz.box(0.035, 0.16, 0.045), FigNetz.at(-0.17, 0.63, 0.13, Vector3(0, 0, 0.2)), leder.darkened(0.3), P.R)
	_t(st, FigNetz.box(0.03, 0.05, 0.035), FigNetz.at(-0.185, 0.735, 0.13), FigNetz.STEEL.darkened(0.1), P.R)
	# Signalhorn an der linken Hüfte (verschwindet, solange es geblasen wird) …
	_horn(st, [Vector3(0.235, 0.76, 0.0), Vector3(0.25, 0.69, 0.035), Vector3(0.262, 0.61, 0.09), Vector3(0.268, 0.55, 0.18)], col, P.R, P.WZ_NICHT + P.WZ_HORN)
	# … und in der rechten Hand: Mundstück hinter der Faust, der Trichter nach +Z, gebogen nach -Y.
	var m := P.HORN_MUND
	_horn(st, [m, m + Vector3(0, -0.005, 0.15), m + Vector3(0, -0.05, 0.27), m + Vector3(0, -0.13, 0.36)], col, P.HR, P.WZ_HORN)


## Horn aus drei sich weitenden Stücken entlang der Punkte, mit Zierring in der Volksfarbe am Trichter.
static func _horn(st: SurfaceTool, punkte: Array, col: Color, gelenk: int, zeig: int) -> void:
	var r := [0.012, 0.022, 0.034, 0.052]
	for i in 3:
		_stab(st, punkte[i], punkte[i + 1], r[i], r[i + 1], 6, KNOCHEN.darkened(0.06 * (2 - i)), gelenk, zeig, i == 0)
	var a: Vector3 = punkte[2]
	var b: Vector3 = punkte[3]
	_stab(st, a.lerp(b, 0.86), b + (b - a).normalized() * 0.004, 0.052, 0.056, 6, col, gelenk, zeig)
	_stab(st, a.lerp(b, 0.05), a.lerp(b, 0.2), 0.037, 0.04, 6, FigNetz.LEATHER.darkened(0.3), gelenk, zeig)
