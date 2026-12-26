extends RefCounted
## Aufbau-Inhalt, Gebäude: Ausbau-Stufen der Wohnhäuser – Wohnhaus (Typ „huette“), Bauernkate, Reihenhaus,
## Rundhaus, Stadthaus und Herrenhaus, je Stufe 2 und 3 (Stufe 1 steht in g_zivil.gd / g_runde4.gd). Jede Stufe
## ist höher, hat ein Geschoss mehr und edlere Baustoffe (Stein statt Holz, Schindeln, Gold); alle bleiben auf dem
## Bauplatz ihres Typs. Jede Funktion gibt die Stelle des Rauchs zurück (über dem Kaminkopf).

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const T = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_teile.gd")

const KRAUT := Color("#7f9f6a")
const KOHL := Color("#9fbf86")


## Steinernes Geschoss auf einem Sockel (Mitte im Bezug): w × d, von y0 bis y1, mit Lagerfugen und Ecksteinen.
static func _stein(b: Kit, w: float, d: float, y0: float, y1: float) -> void:
	var stein: Color = b.s.stein
	b.kasten(Vector3(w + 0.3, y0, d + 0.3), 0, y0 * 0.5, 0, stein.darkened(0.12))
	b.kasten(Vector3(w, y1 - y0, d), 0, (y0 + y1) * 0.5, 0, stein)
	T.fugen(b, w, d, y0 + 0.5, int((y1 - y0 - 0.2) / 0.5), 0.5, stein.darkened(0.15))
	T.ecksteine(b, w * 0.5, d * 0.5, y0 + 0.25, int((y1 - y0) / 0.5), 0.5, stein.lightened(0.07), 0.28)


## Fachwerkgeschoss ohne Dach, Unterkante im Bezug bei 0: Schwelle, Putzwand, Eckpfosten, Rähm, Riegel, Ständer.
static func _fachwerk(b: Kit, w: float, d: float, h: float, wand: Color) -> void:
	var holz: Color = b.s.holz
	var mitte := 0.14 + h * 0.5
	var vorn := d * 0.5 + 0.02
	b.kasten(Vector3(w + 0.14, 0.14, d + 0.14), 0, 0.07, 0, holz)
	b.kasten(Vector3(w, h, d), 0, mitte, 0, wand)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.18, h, 0.18), sx * (w * 0.5 - 0.03), mitte, sz * (d * 0.5 - 0.03), holz)
		b.kasten(Vector3(0.1, 0.12, d), sx * (w * 0.5 + 0.01), mitte, 0, holz)
		b.kasten(Vector3(0.1, 0.62, 0.1), sx * (w * 0.5 - 0.3), 0.14 + h - 0.3, vorn - 0.03, holz, Vector3(0, 0, sx * 0.78))
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(w + 0.14, 0.14, 0.18), 0, 0.14 + h - 0.07, sz * (d * 0.5 - 0.03), holz)
	b.kasten(Vector3(w, 0.12, 0.1), 0, mitte, vorn - 0.03, holz)
	var n := maxi(2, int(round(w / 1.2)))
	for k in range(1, n):
		b.kasten(Vector3(0.13, h, 0.1), -w * 0.5 + w * k / n, mitte, vorn - 0.03, holz)


## Kragbalken unter einem vorkragenden Geschoss: n Balken der Länge l (entlang Z) auf der Höhe y, über die Breite w.
static func _kragbalken(b: Kit, n: int, w: float, l: float, y: float) -> void:
	for k in n:
		b.kasten(Vector3(0.14, 0.16, l), -w * 0.5 + w * k / (n - 1.0), y, 0, b.s.holz)


# --- Wohnhaus (huette) ------------------------------------------------------------

static func huette(b: Kit, stufe: int) -> Vector3:
	return _huette_3(b) if stufe >= 3 else _huette_2(b)


## Stufe 2: Fachwerkhaus mit ausgebautem Dachgeschoss, Gaube, Läden und Blumenkästen.
static func _huette_2(b: Kit) -> Vector3:
	b.platz(3.6, 3.0, 5.8)
	b.auf(Kit.at(0, 0, -0.15))
	T.haus(b, 3.2, 2.5, 2.9, 1.7, {"sockel": 0.3, "fachwerk": true, "tuer": -0.8, "fenster": [0.7], "fenster_y": 1.25, "kamin": Vector2(0.95, -0.55), "giebel": b.s.planke})
	for sx in [-1.0, 1.0]:
		T.fenster(b, sx * 0.78, 2.55, 1.27, 1.0, true)
		T.blumen(b, sx * 0.78, 2.07, 1.4, b.s.akzent)
	T.gaube(b, 0, 3.5, 1.08, 0.8, 0.8)
	b.zu()
	b.deko = true
	b.kasten(Vector3(0.9, 0.08, 0.3), 0.75, 0.42, 1.3, Kit.HOLZ_HELL)
	for sx in [0.4, 1.1]:
		b.kasten(Vector3(0.1, 0.4, 0.26), sx, 0.2, 1.3, b.s.holz)
	for k in 5:
		b.stamm(0.13, 0.8, 1.95, 0.13 + 0.24 * (k / 3), 0.2 - 0.27 * (k % 3) + 0.13 * (k / 3), Kit.STAMM.lightened(0.05 * (k % 3)), true)
	b.deko = false
	return Vector3(0.95, 5.65, -0.7)


## Stufe 3: Bürgerhaus – steinernes Erdgeschoss, vorkragendes Fachwerkgeschoss, Zwerchgiebel über dem Eingang,
## zwei Kamine, Laterne.
static func _huette_3(b: Kit) -> Vector3:
	b.platz(4.0, 3.5, 7.4, 0.45)
	b.auf(Kit.at(0, 0, -0.25))
	_stein(b, 3.2, 2.6, 0.3, 2.3)
	b.tuer(-0.85, 0.3, 1.32, 0.9, 1.7, 2.3)
	T.fenster(b, 0.75, 1.4, 1.32, 1.0, true)
	T.fenster(b, 0.0, 1.4, -1.32, -1.0, false)
	_kragbalken(b, 5, 3.1, 3.0, 2.33)
	b.auf(Kit.at(0, 2.3, 0))
	T.haus(b, 3.5, 2.9, 1.8, 1.9, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-1.2, 1.2], "laeden": false, "ueber": 0.26, "giebel": b.s.planke})
	b.zu()
	# Zwerchgiebel: Vorbau mit eigenem Dach, First nach vorn.
	b.auf(Kit.at(0, 2.3, 1.05, Vector3(0, PI * 0.5, 0)))
	T.haus(b, 1.2, 1.5, 1.95, 0.95, {"sockel": 0.14, "stein": b.s.holz, "ueber": 0.16, "dach": b.s.dach2})
	b.zu()
	T.fenster(b, 0, 3.55, 1.67, 1.0, true)
	T.blumen(b, 0, 3.07, 1.79, b.s.akzent)
	b.kasten(Vector3(0.28, 0.28, 0.06), 0, 4.75, 1.67, Kit.FENSTER)
	var rauch := T.kamin(b, 1.2, -0.75, 4.6, 6.6)
	T.kamin(b, -1.2, -0.75, 4.6, 6.6)
	b.zu()
	b.deko = true
	T.laterne(b, -1.75, 1.35, 1.7)
	T.fass(b, 1.75, 1.3, 0.28, 0.7)
	b.deko = false
	return rauch + Vector3(0, 0, -0.25)


# --- Bauernkate -------------------------------------------------------------------

static func bauernkate(b: Kit, stufe: int) -> Vector3:
	return _bauernkate_3(b) if stufe >= 3 else _bauernkate_2(b)


## Strohwulst auf dem First mit gekreuzten Hölzern.
static func _strohfirst(b: Kit, l: float, y: float) -> void:
	b.walze(0.2, 0.2, l, 0, y, 0, Kit.STROH.darkened(0.14), 6, Vector3(0, 0, PI * 0.5))
	var n := int(l)
	for k in n:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.06, 0.06, 0.74), -l * 0.5 + (k + 0.5) * l / n, y, 0, b.s.holz, Vector3(sz * 0.95, 0, 0))


## Bauerngarten vor dem Haus: Kohlbeet, Blumenbeet, niedriger Zaun mit Lücke am Weg.
static func _garten(b: Kit, z: float, breite: float) -> void:
	b.kasten(Vector3(1.5, 0.1, 0.62), 1.0, 0.05, z - 0.45, Kit.ERDE)
	for k in 4:
		b.kugel(0.15, 0.42 + 0.38 * k, 0.16, z - 0.45, KOHL.darkened(0.06 * (k % 2)), Vector3(1, 0.8, 1), 5, 2)
	b.zaun(Vector2(0.1, z), Vector2(breite, z), 0.6)
	b.zaun(Vector2(breite, z), Vector2(breite, z - 1.0), 0.6)


## Stufe 2: größere Kate mit höheren Wänden, hohem Strohdach und Gaube, Garten mit Bienenkorb.
static func _bauernkate_2(b: Kit) -> Vector3:
	b.platz(4.3, 4.2, 5.0)
	b.auf(Kit.at(0, 0, -0.5))
	T.haus(b, 3.5, 2.6, 2.0, 2.1, {"sockel": 0.3, "dach": Kit.STROH, "tuer": -0.85, "fenster": [0.8], "fenster_y": 1.4, "kamin": Vector2(1.1, -0.45), "ueber": 0.36, "fachwerk": true})
	_strohfirst(b, 4.2, 4.5)
	b.kasten(Vector3(3.54, 0.1, 2.64), 0, 2.16, 0, b.s.akzent)
	# Gaube unter Stroh.
	b.kasten(Vector3(0.9, 0.6, 0.8), 0.1, 3.15, 0.62, b.s.putz)
	b.kasten(Vector3(0.42, 0.36, 0.08), 0.1, 3.15, 1.03, Kit.FENSTER)
	b.kasten(Vector3(0.04, 0.36, 0.1), 0.1, 3.15, 1.03, b.s.holz)
	b.keil(Vector3(1.3, 0.55, 1.05), 0.1, 3.7, 0.6, Kit.STROH.darkened(0.06))
	T.blumen(b, 0.8, 0.93, 1.45, b.s.akzent)
	b.zu()
	b.deko = true
	b.kasten(Vector3(1.0, 0.07, 0.3), 0.8, 0.42, 1.05, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.4, 0.26), 0.8 + sx * 0.4, 0.2, 1.05, b.s.holz)
	_garten(b, 2.3, 2.05)
	T.fass(b, -1.95, 0.5)
	# Bienenkorb auf einem Bänkchen.
	b.kasten(Vector3(0.6, 0.08, 0.5), -1.7, 0.5, 1.7, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.5, 0.4), -1.7 + sx * 0.22, 0.25, 1.7, b.s.holz)
	b.kugel(0.26, -1.7, 0.74, 1.7, Kit.STROH, Vector3(1, 1.15, 1), 6, 3)
	b.deko = false
	return Vector3(1.1, 5.15, -0.95)


## Stufe 3: Bauernhof – steinernes Erdgeschoss, Fachwerk-Obergeschoss unter hohem Strohdach, zwei Kamine,
## Taubenschlag, Garten.
static func _bauernkate_3(b: Kit) -> Vector3:
	b.platz(4.6, 4.6, 6.8, 0.45)
	b.auf(Kit.at(0, 0, -0.6))
	_stein(b, 3.6, 2.7, 0.3, 2.2)
	b.tuer(-0.9, 0.3, 1.37, 0.9, 1.65, 2.2)
	T.fenster(b, 0.8, 1.35, 1.37, 1.0, true)
	T.fenster(b, 0.0, 1.35, -1.37, -1.0, false)
	T.blumen(b, 0.8, 0.88, 1.5, b.s.akzent)
	_kragbalken(b, 5, 3.5, 3.0, 2.23)
	b.auf(Kit.at(0, 2.2, 0))
	T.haus(b, 3.8, 2.9, 1.5, 2.3, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "dach": Kit.STROH, "fenster": [-1.05, 1.05], "ueber": 0.3})
	_strohfirst(b, 4.4, 4.06)
	b.kasten(Vector3(3.84, 0.1, 2.94), 0, 1.52, 0, b.s.akzent)
	b.zu()
	var rauch := T.kamin(b, 1.35, -0.6, 4.6, 6.6)
	T.kamin(b, -1.35, -0.6, 4.6, 6.6)
	b.zu()
	b.deko = true
	_garten(b, 2.3, 2.1)
	# Taubenschlag auf einem Pfahl.
	b.kasten(Vector3(0.12, 2.5, 0.12), -1.8, 1.25, 1.75, b.s.holz)
	b.kasten(Vector3(0.6, 0.08, 0.6), -1.8, 2.5, 1.75, b.s.holz)
	b.kasten(Vector3(0.5, 0.45, 0.5), -1.8, 2.76, 1.75, b.s.putz)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 0.14, 0.04), -1.8 + sx * 0.12, 2.76, 2.01, Kit.DUNKEL)
	b.walze(0.0, 0.5, 0.5, -1.8, 3.24, 1.75, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	T.fass(b, -2.0, 0.4)
	b.kugel(0.42, 1.95, 0.3, 0.3, Kit.STROH.lightened(0.08), Vector3(1.1, 0.8, 1), 6, 3)
	b.deko = false
	return rauch + Vector3(0, 0, -0.6)


# --- Fachwerk-Reihenhaus ----------------------------------------------------------

static func reihenhaus(b: Kit, stufe: int) -> Vector3:
	var drei := stufe >= 3
	var hoch: Array[float] = [3.8, 4.4, 3.5]
	if drei:
		hoch = [5.0, 5.9, 4.7]
	b.platz(5.4, 3.6, hoch[1] + 2.4, 0.45)
	var putz: Color = b.s.putz
	var akzent: Color = b.s.akzent
	var waende: Array[Color] = [putz, putz.lerp(akzent, 0.16), putz.darkened(0.07)]
	var rauch := Vector3.ZERO
	for k in 3:
		var h := hoch[k]
		var vorn := 1.52
		var tx := -0.38 if k != 1 else 0.38
		b.auf(Kit.at(-1.8 + 1.8 * k, 0, -0.2))
		var o := {"wand": waende[k], "ueber": 0.12}
		if k != 2:
			o["kamin"] = Vector2(0.7, 0.4 if k == 1 else -0.4)
		if k == 1:
			o["balken"] = false
		T.giebelhaus(b, 1.76, 3.0, h, 1.3, o)
		if k == 1:
			rauch = Vector3(0.4, 0.25 + h + 1.3 + 0.75, -0.9)
		# Geschosse: Schwellen, Ständer im Giebel.
		var schwellen: Array[float] = [1.9]
		if drei:
			schwellen = [1.95, 3.4]
		for y in schwellen:
			b.kasten(Vector3(1.84, 0.14, 0.14), 0, y, vorn - 0.02, b.s.holz)
		b.kasten(Vector3(1.5, 0.1, 0.1), 0, 0.25 + h + 0.05, vorn - 0.03, b.s.holz)
		b.kasten(Vector3(0.1, 1.1, 0.1), 0, 0.25 + h + 0.6, vorn - 0.03, b.s.holz)
		b.kasten(Vector3(0.3, 0.3, 0.08), 0, 0.25 + h + 0.55, vorn, Kit.FENSTER)
		if drei:
			# Steinernes Erdgeschoss mit Rundbogentür.
			b.kasten(Vector3(1.8, 1.65, 3.06), 0, 1.075, 0, b.s.stein.darkened(0.03 * k))
			T.fugen(b, 1.8, 3.06, 0.75, 2, 0.5, b.s.stein.darkened(0.16))
			T.bogen(b, tx, 0.25, vorn + 0.03, 0.74, 1.55, b.s.holz.darkened(0.28))
			b.kasten(Vector3(0.9, 0.12, 0.4), tx, 0.19, vorn + 0.24, b.s.stein.darkened(0.1))
			T.luke(b, -tx * 1.25, 1.15, vorn + 0.03, 0.36, 0.5)
		else:
			b.tuer(tx, 0.25, vorn, 0.72, 1.45, 1.95)
			T.luke(b, -tx * 1.25, 1.1, vorn, 0.36, 0.5)
		# Obergeschosse: Fenster mit Läden, darunter Blumen; im mittleren Haus ein Erker.
		var f1 := 2.7 if drei else 2.6
		if k == 1:
			T.erker(b, 0, f1 - 0.6, vorn, 0.9, 1.05, 0.4)
		else:
			T.fenster(b, 0.0, f1, vorn, 1.0, true)
			T.blumen(b, 0.0, f1 - 0.5, vorn + 0.12, akzent)
		T.luke(b, 0.0, f1, -vorn, 0.5, 0.54)
		var f2 := 0.25 + h - 0.6
		if drei or k != 2:
			T.luke(b, -0.36, f2, vorn, 0.3, 0.5)
			T.luke(b, 0.36, f2, vorn, 0.3, 0.5)
		if drei and k == 1:
			# Schaugiebel aus Stein mit Stufen, Banner und goldenem Knauf.
			b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5, 0)))
			T.treppengiebel(b, -vorn + 0.1, 0.25 + h, 1.76, 1.3, b.s.stein, 4, 0.24)
			b.zu()
			T.knauf(b, 0, 0.25 + h + 1.85, vorn - 0.1, 0.12)
			T.banner(b, 0, 4.9, vorn + 0.03, 1.0, 0.5)
		if drei and k == 2:
			# Kranbalken mit Ballen am Giebel.
			b.kasten(Vector3(0.12, 0.12, 0.8), 0, 0.25 + h + 0.95, vorn + 0.3, b.s.holz)
			b.kasten(Vector3(0.04, 0.9, 0.04), 0, 0.25 + h + 0.5, vorn + 0.6, Kit.DUNKEL)
			b.kasten(Vector3(0.36, 0.36, 0.36), 0, 0.25 + h - 0.1, vorn + 0.6, Color("#d8c9a2"))
		b.zu()
	b.deko = true
	# Aushängeschild am linken Haus.
	b.kasten(Vector3(0.06, 0.06, 0.6), -2.5, 2.3, 1.6, Kit.EISEN)
	b.walze(0.2, 0.2, 0.05, -2.5, 2.0, 1.8, Kit.GOLD, 8, Vector3(0, 0, PI * 0.5))
	T.fass(b, -2.45, 1.75, 0.26, 0.66)
	b.kiste(2.4, 1.75, 0.5)
	b.kasten(Vector3(0.8, 0.07, 0.28), 0.42 - 1.0, 0.4, 1.56, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 0.38, 0.24), 0.42 - 1.0 + sx * 0.32, 0.19, 1.56, b.s.holz)
	b.deko = false
	return rauch + Vector3(0, 0, -0.2)


# --- Rundhaus ---------------------------------------------------------------------

static func rundhaus(b: Kit, stufe: int) -> Vector3:
	return _rundhaus_3(b) if stufe >= 3 else _rundhaus_2(b)


## Ständer eines runden Fachwerkgeschosses: acht Hölzer am Radius r.
static func _rundstaender(b: Kit, r: float, y: float, h: float, versatz := 0.5) -> void:
	for k in 8:
		var a := (k + versatz) * TAU / 8.0
		b.kasten(Vector3(0.12, h, 0.1), sin(a) * r, y, cos(a) * r, b.s.holz, Vector3(0, a, 0))


## Stufe 2: ein drittes, vorkragendes Fachwerkgeschoss, weites Kegeldach mit Wimpel, höherer Kamin.
static func _rundhaus_2(b: Kit) -> Vector3:
	b.platz(3.6, 3.6, 7.6, 0.5)
	var stein: Color = b.s.stein
	b.walze(1.5, 1.6, 0.4, 0, 0.2, 0, stein.darkened(0.1), 8)
	b.walze(1.42, 1.42, 1.8, 0, 1.3, 0, stein, 8)
	b.walze(1.42, 1.42, 1.4, 0, 2.9, 0, b.s.putz, 8)
	for k in 2:
		b.walze(1.435, 1.435, 0.04, 0, 0.95 + 0.6 * k, 0, stein.darkened(0.16), 8)
	b.walze(1.48, 1.48, 0.14, 0, 2.2, 0, b.s.holz, 8)
	_rundstaender(b, 1.41, 2.9, 1.3)
	b.walze(1.62, 1.62, 0.18, 0, 3.66, 0, b.s.holz, 8)
	b.walze(1.56, 1.56, 1.35, 0, 4.42, 0, b.s.putz.lightened(0.03), 8)
	_rundstaender(b, 1.55, 4.42, 1.3, 0.0)
	b.walze(1.6, 1.6, 0.12, 0, 5.04, 0, b.s.akzent, 8)
	# Kamin außen an der Rückwand.
	b.kasten(Vector3(0.5, 2.4, 0.5), -1.2, 1.2, -1.0, stein.darkened(0.14))
	b.kasten(Vector3(0.46, 4.0, 0.46), -1.2, 4.4, -1.0, stein.darkened(0.14))
	T.kaminkopf(b, -1.2, 6.4, -1.0)
	b.tuer(0, 0.4, 1.4, 0.85, 1.6, 2.2)
	T.fenster_um(b, 0.0, 2.92, 1.4, true)
	for a in [-1.75, 1.75, PI]:
		T.fenster_um(b, a, 2.92, 1.4)
	for k in 4:
		T.fenster_um(b, PI * 0.25 + PI * 0.5 * k, 4.45, 1.55, k == 0 or k == 3)
	b.auf(Kit.at(0, 0, 1.62))
	T.satteldach(b, 1.2, 0.5, 2.12, 0.3, b.s.dach, 0.08, 0.08)
	b.zu()
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.5, 0.08), sx * 0.58, 1.95, 1.62, b.s.holz, Vector3(-0.6, 0, 0))
	b.kegeldach(2.05, 2.5, 0, 6.35, 0, b.s.dach, 8)
	T.knauf(b, 0, 7.66, 0, 0.11)
	T.wimpel(b, 0, 7.55, 0, 0.9)
	b.deko = true
	for k in 3:
		b.stamm(0.11, 0.7, 1.8, 0.11 + 0.2 * (k / 2), 0.5 + 0.24 * (k % 2) + 0.12 * (k / 2), Kit.STAMM.lightened(0.05 * k))
	T.fass(b, -1.2, 1.5, 0.28, 0.7)
	b.deko = false
	return Vector3(-1.2, 6.7, -1.0)


## Stufe 3: Wohnturm – zwei Steingeschosse, hölzerner Umgang, zwei Fachwerkgeschosse, Treppenturm mit eigenem
## Helm, hohes Kegeldach mit Fahne, Banner über dem Rundbogentor.
static func _rundhaus_3(b: Kit) -> Vector3:
	b.platz(3.8, 3.8, 9.6, 0.5)
	var stein: Color = b.s.stein
	b.walze(1.55, 1.65, 0.4, 0, 0.2, 0, stein.darkened(0.1), 8)
	b.walze(1.45, 1.45, 3.4, 0, 2.1, 0, stein, 8)
	for k in 2:
		b.walze(1.465, 1.465, 0.04, 0, 1.3 + 1.1 * k, 0, stein.darkened(0.16), 8)
	# Umgang auf Streben mit Brüstung und Band in Volksfarbe.
	b.walze(1.95, 1.95, 0.14, 0, 3.87, 0, b.s.holz, 8)
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		b.kasten(Vector3(0.1, 0.7, 0.1), sin(a) * 1.62, 3.52, cos(a) * 1.62, b.s.holz, Vector3(0.7, a, 0))
	b.walze(1.92, 1.92, 0.46, 0, 4.17, 0, b.s.planke, 8)
	b.walze(1.94, 1.94, 0.1, 0, 4.42, 0, b.s.akzent, 8)
	b.walze(1.45, 1.45, 1.5, 0, 4.69, 0, b.s.putz, 8)
	_rundstaender(b, 1.44, 4.95, 1.0)
	b.walze(1.62, 1.62, 0.18, 0, 5.52, 0, b.s.holz, 8)
	b.walze(1.56, 1.56, 1.4, 0, 6.3, 0, b.s.putz.lightened(0.03), 8)
	_rundstaender(b, 1.55, 6.3, 1.36, 0.0)
	# Treppenturm an der Seite, Kamin hinten.
	b.walze(0.6, 0.62, 7.4, 1.35, 3.7, -1.2, stein.darkened(0.05), 8)
	b.walze(0.0, 0.76, 1.6, 1.35, 8.2, -1.2, b.s.dach2, 8)
	T.knauf(b, 1.35, 9.04, -1.2, 0.09)
	b.auf(Kit.at(1.35, 0, -1.2, Vector3(0, 0.9, 0)))
	for y in [2.4, 5.4]:
		T.scharte(b, 0, y, 0.6, 0.5)
	b.zu()
	b.kasten(Vector3(0.5, 2.4, 0.5), -1.2, 1.2, -1.0, stein.darkened(0.14))
	b.kasten(Vector3(0.46, 5.7, 0.46), -1.2, 5.25, -1.0, stein.darkened(0.14))
	T.kaminkopf(b, -1.2, 8.1, -1.0)
	T.bogen(b, 0, 0.4, 1.46, 0.9, 1.9, b.s.holz.darkened(0.28))
	b.kasten(Vector3(1.2, 0.12, 0.5), 0, 0.3, 1.6, stein.darkened(0.08))
	T.banner(b, 0, 3.5, 1.47, 0.9, 0.5)
	for a in [-1.3, 1.3]:
		T.fenster_um(b, a, 1.5, 1.43)
		T.fenster_um(b, a * 0.6, 4.8, 1.43)
	for k in 4:
		T.fenster_um(b, PI * 0.25 + PI * 0.5 * k, 6.35, 1.55, k == 0 or k == 3)
	b.kegeldach(2.05, 2.7, 0, 8.36, 0, b.s.dach, 8)
	T.knauf(b, 0, 9.78, 0, 0.12)
	T.fahne(b, 0, 9.6, 0, 1.3, 1.1)
	b.deko = true
	for k in 2:
		b.stamm(0.11, 0.7, -1.9, 0.11, 0.6 + 0.24 * k, Kit.STAMM.lightened(0.05 * k))
	T.fass(b, 1.3, 1.6, 0.28, 0.7)
	b.deko = false
	return Vector3(-1.2, 8.4, -1.0)


# --- Stadthaus --------------------------------------------------------------------

static func stadthaus(b: Kit, stufe: int) -> Vector3:
	return _stadthaus_3(b) if stufe >= 3 else _stadthaus_2(b)


## Aushängeschild: Eisenarm mit goldener Scheibe, hängt nach vorn.
static func _schild_aushang(b: Kit, x: float, y: float, z: float) -> void:
	b.kasten(Vector3(0.05, 0.05, 0.6), x, y, z + 0.3, Kit.EISEN)
	b.walze(0.2, 0.2, 0.05, x, y - 0.3, z + 0.5, Kit.GOLD, 8, Vector3(0, 0, PI * 0.5))


## Stufe 2: ein zweites, weiter vorkragendes Fachwerkgeschoss, Erker, zwei Kamine, Aushängeschild.
static func _stadthaus_2(b: Kit) -> Vector3:
	b.platz(4.0, 3.8, 8.0, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.2))
	b.kasten(Vector3(3.0, 0.25, 2.8), 0, 0.125, 0, stein.darkened(0.12))
	b.kasten(Vector3(2.8, 1.9, 2.6), 0, 1.2, 0, stein)
	T.ecksteine(b, 1.4, 1.3, 0.5, 4, 0.45, stein.darkened(0.12), 0.3)
	b.tuer(-0.62, 0.25, 1.32, 0.85, 1.6, 2.2)
	T.fenster(b, 0.62, 1.3, 1.32, 1.0, false)
	b.kasten(Vector3(0.9, 0.06, 0.4), 0.62, 0.9, 1.52, b.s.planke)
	for sx in [-1.0, 1.0]:
		b.walze(0.07, 0.1, 0.2, 0.62 + sx * 0.2, 1.03, 1.55, Kit.LEHM.lightened(0.1 * (sx + 1.0)), 6)
	T.fenster(b, 0.0, 1.3, -1.32, -1.0, false)
	_kragbalken(b, 5, 2.8, 3.1, 2.2)
	b.auf(Kit.at(0, 2.28, 0))
	_fachwerk(b, 3.2, 3.0, 1.6, b.s.putz)
	for sx in [-1.0, 1.0]:
		T.licht(b, sx * 1.1, 1.0, 1.52, 0.36, 0.6)
	T.fenster(b, 0.0, 1.0, -1.52, -1.0, false)
	b.zu()
	T.erker(b, 0, 2.55, 1.5, 1.0, 1.2, 0.42)
	_kragbalken(b, 5, 3.1, 3.4, 4.06)
	b.auf(Kit.at(0, 4.1, 0))
	T.haus(b, 3.5, 3.3, 1.5, 1.85, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-0.85, 0.85], "kamin": Vector2(1.1, -0.6), "ueber": 0.26})
	b.zu()
	for sx in [-1.0, 1.0]:
		T.blumen(b, sx * 0.85, 4.72, 1.8, b.s.akzent)
	T.kamin(b, -1.1, -0.6, 6.5, 8.04)
	_schild_aushang(b, -1.5, 2.1, 1.3)
	b.zu()
	b.deko = true
	T.fass(b, 1.8, 0.75)
	b.kiste(1.75, 1.5, 0.5, 0.0, 0.3)
	b.sack(-1.75, 0.9)
	b.deko = false
	return Vector3(1.1, 8.34, -0.8)


## Stufe 3: Patrizierhaus – zwei Steingeschosse, Fachwerkgeschoss, Schaugiebel zur Straße mit Kranbalken,
## runder Eckerker mit Helm, Ladenfenster mit Markise.
static func _stadthaus_3(b: Kit) -> Vector3:
	b.platz(4.2, 4.0, 10.0, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.2))
	b.kasten(Vector3(3.1, 0.25, 2.9), 0, 0.125, 0, stein.darkened(0.12))
	b.kasten(Vector3(2.9, 3.7, 2.7), 0, 2.1, 0, stein)
	T.fugen(b, 2.9, 2.7, 0.8, 6, 0.55, stein.darkened(0.15))
	T.ecksteine(b, 1.45, 1.35, 0.5, 4, 0.95, stein.lightened(0.07), 0.3)
	b.kasten(Vector3(3.0, 0.12, 2.8), 0, 2.12, 0, stein.darkened(0.2))
	T.bogen(b, -0.7, 0.25, 1.37, 0.86, 1.75, b.s.holz.darkened(0.28))
	b.kasten(Vector3(1.1, 0.12, 0.45), -0.7, 0.19, 1.55, stein.darkened(0.1))
	# Ladenfenster mit Auslage und Markise in Volksfarbe.
	T.licht(b, 0.65, 1.25, 1.37, 0.8, 0.7)
	b.kasten(Vector3(1.0, 0.06, 0.4), 0.65, 0.8, 1.55, b.s.planke)
	b.kasten(Vector3(1.1, 0.05, 0.6), 0.65, 1.85, 1.62, b.s.akzent, Vector3(0.4, 0, 0))
	for sx in [-1.0, 1.0]:
		b.walze(0.07, 0.1, 0.2, 0.65 + sx * 0.22, 0.93, 1.57, Kit.LEHM.lightened(0.1 * (sx + 1.0)), 6)
		T.fenster(b, sx * 0.7, 3.05, 1.37, 1.0, true)
	T.fenster(b, 0.0, 1.3, -1.37, -1.0, false)
	T.fenster(b, 0.0, 3.05, -1.37, -1.0, false)
	_kragbalken(b, 5, 2.9, 3.2, 3.98)
	b.auf(Kit.at(0, 4.02, 0))
	_fachwerk(b, 3.3, 3.1, 1.55, b.s.putz)
	for sx in [-1.0, 1.0]:
		T.licht(b, sx * 0.82, 0.98, 1.57, 0.4, 0.6)
		T.blumen(b, sx * 0.82, 0.5, 1.68, b.s.akzent)
	T.fenster(b, 0.0, 1.0, -1.57, -1.0, false)
	b.zu()
	_kragbalken(b, 5, 3.2, 3.5, 5.75)
	# Dachgeschoss mit dem Giebel zur Straße.
	b.auf(Kit.at(0, 5.79, 0))
	T.giebelhaus(b, 3.5, 3.3, 1.2, 2.0, {"sockel": 0.14, "stein": b.s.holz, "ueber": 0.22, "kamin": Vector2(0.7, 1.2)})
	b.kasten(Vector3(3.5, 0.12, 0.1), 0, 1.3, 1.65, b.s.holz)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.12, 1.2, 0.1), sx * 0.75, 0.74, 1.65, b.s.holz)
		b.kasten(Vector3(0.1, 1.5, 0.1), sx * 0.6, 2.0, 1.65, b.s.holz, Vector3(0, 0, sx * 0.72))
	T.fenster(b, 0, 0.78, 1.67, 1.0, true)
	b.kasten(Vector3(0.3, 0.3, 0.08), 0, 2.3, 1.67, Kit.FENSTER)
	b.kasten(Vector3(0.12, 0.12, 0.9), 0, 2.95, 1.9, b.s.holz)
	b.kasten(Vector3(0.04, 0.7, 0.04), 0, 2.6, 2.3, Kit.DUNKEL)
	T.knauf(b, 0, 3.62, 1.7, 0.12)
	b.zu()
	# Runder Eckerker mit Helm.
	b.walze(0.52, 0.1, 0.6, -1.45, 2.42, 1.35, stein.darkened(0.1), 6)
	b.walze(0.52, 0.52, 3.2, -1.45, 4.3, 1.35, b.s.putz, 6)
	b.walze(0.56, 0.56, 0.1, -1.45, 5.86, 1.35, b.s.akzent, 6)
	b.walze(0.0, 0.66, 1.4, -1.45, 6.6, 1.35, b.s.dach2, 6)
	T.knauf(b, -1.45, 7.34, 1.35, 0.09)
	b.auf(Kit.at(-1.45, 0, 1.35, Vector3(0, -0.5, 0)))
	for y in [3.3, 4.95]:
		T.licht(b, 0, y, 0.5, 0.3, 0.6)
	b.zu()
	b.zu()
	b.deko = true
	T.fass(b, 1.85, 0.75)
	b.kiste(1.8, 1.5, 0.5, 0.0, 0.3)
	b.sack(-1.8, 0.2)
	b.deko = false
	return Vector3(1.2, 9.88, -0.9)


# --- Herrenhaus -------------------------------------------------------------------

static func herrenhaus(b: Kit, stufe: int) -> Vector3:
	return _herrenhaus_3(b) if stufe >= 3 else _herrenhaus_2(b)


## Buchskugel im Tonkübel.
static func _kuebel(b: Kit, x: float, z: float) -> void:
	b.walze(0.26, 0.2, 0.4, x, 0.2, z, Kit.ZIEGEL.lightened(0.08), 7)
	b.kugel(0.34, x, 0.66, z, KRAUT.darkened(0.08), Vector3(1, 1.1, 1), 4, 2)


## Rundfenster mit Goldreif im Giebel.
static func _rundfenster(b: Kit, x: float, y: float, z: float, r := 0.24) -> void:
	b.kasten(Vector3(r * 2.0 + 0.16, r * 2.0 + 0.16, 0.06), x, y, z, Kit.GOLD.darkened(0.08), Vector3(0, 0, PI * 0.25))
	b.walze(r, r, 0.08, x, y, z, Kit.FENSTER, 6, Vector3(PI * 0.5, 0, 0))


## Stufe 2: ein Geschoss höher, Balkon auf dem Säulenvorbau, Gauben, drei Kamine, Rundfenster in den Giebeln.
static func _herrenhaus_2(b: Kit) -> Vector3:
	b.platz(6.6, 5.0, 8.4, 0.48)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.6))
	T.haus(b, 5.0, 2.8, 3.9, 1.8, {"sockel": 0.4, "tuer": 0.0, "tor": 1.1, "kamin": Vector2(-1.3, -0.5)})
	T.kamin(b, 1.3, -0.5, 5.2, 6.55)
	b.kasten(Vector3(5.04, 0.12, 2.84), 0, 2.4, 0, stein.darkened(0.1))
	for x in [-1.5, 0.0, 1.5]:
		T.luke(b, x, 3.35, -1.42, 0.5, 0.54)
	# Vorbau: zwei Säulen tragen einen Balkon mit Geländer, dahinter die Balkontür.
	for sx in [-1.0, 1.0]:
		T.saeule(b, sx * 0.86, 2.1, 0.4, 2.1, 0.15)
		b.kasten(Vector3(0.1, 0.6, 0.1), sx * 1.0, 2.96, 2.24, stein.lightened(0.04))
		T.gaube(b, sx * 0.6, 4.75, 0.95, 0.7, 0.8)
	b.kasten(Vector3(2.2, 0.16, 1.0), 0, 2.58, 1.85, stein)
	b.kasten(Vector3(2.1, 0.08, 0.1), 0, 3.28, 2.24, stein.darkened(0.12))
	b.kasten(Vector3(1.6, 0.44, 0.05), 0, 2.94, 2.26, b.s.akzent)
	T.bogen(b, 0, 2.66, 1.42, 0.7, 1.4)
	b.kasten(Vector3(1.9, 0.14, 1.1), 0, 0.33, 1.9, stein.darkened(0.06))
	T.fahne(b, 0, 6.2, 0, 1.4, 1.2)
	b.zu()
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(sx * 2.05, 0, -0.1))
		T.giebelhaus(b, 1.9, 3.6, 3.9, 1.4, {"sockel": 0.4, "ueber": 0.2})
		T.fenster(b, 0, 1.4, 1.82, 1.0, true)
		T.fenster(b, 0, 3.35, 1.82, 1.0, true)
		b.kasten(Vector3(1.94, 0.12, 0.1), 0, 2.4, 1.8, stein.darkened(0.1))
		b.kasten(Vector3(1.9, 0.12, 0.1), 0, 4.3, 1.8, b.s.holz)
		_rundfenster(b, 0, 4.95, 1.82)
		T.knauf(b, 0, 6.0, 1.9, 0.1)
		# Fenster an der Außenwand des Flügels.
		b.auf(Kit.at(0, 0, 0, Vector3(0, sx * PI * 0.5, 0)))
		for fy in [1.4, 3.35]:
			T.luke(b, -sx * 0.7, fy, 0.97, 0.5, 0.54)
		T.luke(b, sx * 0.9, 3.35, 0.97, 0.5, 0.54)
		b.zu()
		b.zu()
	b.deko = true
	for sx in [-1.0, 1.0]:
		_kuebel(b, sx * 1.5, 2.1)
	b.deko = false
	return Vector3(-1.3, 6.85, -1.1)


## Stufe 3: Schloss – höherer Mittelbau mit steinernem Mittelrisalit, Säulenportal, Balkon und Wappengiebel,
## Dachreiter mit Fahne, runde Ecktürme an den Flügeln, Freitreppe.
static func _herrenhaus_3(b: Kit) -> Vector3:
	b.platz(7.4, 5.8, 11.4, 0.48)
	var stein: Color = b.s.stein
	var hell: Color = stein.lightened(0.05)
	b.auf(Kit.at(0, 0, -0.75))
	T.haus(b, 5.0, 3.0, 4.6, 2.0, {"sockel": 0.5, "kamin": Vector2(-1.5, -0.5), "balken": false})
	b.kasten(Vector3(5.04, 0.12, 3.04), 0, 2.75, 0, stein.darkened(0.1))
	for x in [-1.5, 0.0, 1.5]:
		T.luke(b, x, 3.85, -1.52, 0.5, 0.54)
	# Mittelrisalit mit Portal, Balkon und Wappengiebel.
	b.kasten(Vector3(2.1, 4.6, 0.8), 0, 2.8, 1.75, hell)
	T.fugen(b, 2.1, 0.8, 1.1, 3, 0.55, hell.darkened(0.13), 0, 1.75)
	b.kasten(Vector3(2.3, 0.14, 0.92), 0, 5.14, 1.78, Kit.GOLD.darkened(0.08))
	b.keil(Vector3(2.4, 0.95, 0.95), 0, 5.68, 1.78, b.s.dach)
	b.kasten(Vector3(0.4, 0.4, 0.06), 0, 5.55, 2.27, b.s.akzent, Vector3(0, 0, PI * 0.25))
	T.knauf(b, 0, 5.55, 2.31, 0.08)
	T.bogen(b, 0, 0.5, 2.16, 1.0, 2.0, b.s.holz.darkened(0.3))
	for sx in [-1.0, 1.0]:
		T.saeule(b, sx * 0.8, 2.5, 0.5, 2.3, 0.14)
		b.kasten(Vector3(0.1, 0.6, 0.1), sx * 0.98, 3.26, 2.72, Kit.GOLD.darkened(0.08))
	b.kasten(Vector3(2.1, 0.16, 0.8), 0, 2.88, 2.4, stein.darkened(0.08))
	b.kasten(Vector3(2.06, 0.08, 0.1), 0, 3.58, 2.72, Kit.GOLD.darkened(0.08))
	b.kasten(Vector3(1.7, 0.44, 0.05), 0, 3.24, 2.74, b.s.akzent)
	T.bogen(b, 0, 2.96, 2.16, 0.7, 1.4)
	T.freitreppe(b, 0, 2.16, 2.3, 3, 0.16, 0.3)
	# Dachreiter mit Fahne.
	b.kasten(Vector3(0.9, 1.1, 0.9), 0, 7.5, 0, b.s.putz)
	for k in 4:
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5 * k, 0)))
		b.kasten(Vector3(0.4, 0.6, 0.06), 0, 7.6, 0.45, Kit.DUNKEL)
		b.zu()
	b.kasten(Vector3(1.04, 0.12, 1.04), 0, 8.1, 0, b.s.akzent)
	b.kegeldach(0.95, 1.9, 0, 9.1, 0, b.s.dach2, 4, Vector3(0, PI * 0.25, 0))
	T.knauf(b, 0, 10.1, 0, 0.12)
	T.fahne(b, 0, 9.95, 0, 1.5, 1.4)
	b.zu()
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(sx * 2.05, 0, -0.2))
		T.giebelhaus(b, 1.9, 3.8, 4.6, 1.5, {"sockel": 0.5, "ueber": 0.2, "balken": false})
		T.fenster(b, -sx * 0.2, 1.6, 1.92, 1.0, false)
		T.fenster(b, -sx * 0.2, 3.85, 1.92, 1.0, true)
		b.kasten(Vector3(1.94, 0.12, 0.1), 0, 2.75, 1.9, stein.darkened(0.1))
		_rundfenster(b, 0, 5.7, 1.92)
		b.auf(Kit.at(0, 0, 0, Vector3(0, sx * PI * 0.5, 0)))
		for fy in [1.6, 3.85]:
			T.luke(b, sx * 0.3, fy, 0.97, 0.5, 0.54)
		b.zu()
		# Runder Eckturm.
		b.walze(0.7, 0.74, 7.0, sx * 0.85, 3.5, 1.85, hell, 6)
		b.walze(0.78, 0.78, 0.16, sx * 0.85, 6.9, 1.85, b.s.akzent, 6)
		b.walze(0.0, 0.84, 2.2, sx * 0.85, 8.1, 1.85, b.s.dach2, 6)
		T.knauf(b, sx * 0.85, 9.26, 1.85, 0.1)
		T.wimpel(b, sx * 0.85, 9.16, 1.85, 0.8)
		for y in [2.0, 4.6]:
			T.luke(b, sx * 0.85, y, 2.57, 0.26, 0.56)
		b.zu()
	b.deko = true
	for sx in [-1.0, 1.0]:
		_kuebel(b, sx * 1.45, 2.75)
	b.deko = false
	return Vector3(-1.5, 7.85, -1.25)
