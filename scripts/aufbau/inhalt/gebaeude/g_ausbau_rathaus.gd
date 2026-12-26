extends RefCounted
## Aufbau-Inhalt, Gebäude: Ausbau-Stufen des Rathauses (Typ „dorfplatz“), Stufe 2 bis 5. Stufe 1 ist die Halle mit
## Glockentürmchen aus g_zivil.gd. Das Leitgebäude des Fortschritts: Jede Stufe ist größer, höher und steinerner –
## Fachwerkhalle → Rathaus mit Obergeschoss → Laubengang und Uhrturm → Treppengiebel, Balkon und Spitzhelm →
## Prachtbau auf einer Terrasse mit Freitreppe, Ecktürmen, Laterne und Gold.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const T = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_teile.gd")


static func rathaus(b: Kit, stufe: int) -> Vector3:
	match stufe:
		2:
			_stufe_2(b)
		3:
			_stufe_3(b)
		4:
			_stufe_4(b)
		_:
			_stufe_5(b)
	return Vector3.ZERO


## Vorrat neben dem Tor, wie am Dorfplatz der Stufe 1.
static func _vorrat(b: Kit, x: float, z: float) -> void:
	b.deko = true
	b.kiste(-x, z, 0.7, 0.0, 0.3)
	T.fass(b, x, z)
	b.sack(x - 0.7, z + 0.05)
	b.deko = false


## Steinernes Erdgeschoss: Kasten w × d von y0 bis y1 mit Lagerfugen, auf Wunsch Ecksteine an den vorderen Ecken.
static func _steingeschoss(b: Kit, w: float, d: float, y0: float, y1: float, col: Color, ecken := true) -> void:
	b.kasten(Vector3(w, y1 - y0, d), 0, (y0 + y1) * 0.5, 0, col)
	T.fugen(b, w, d, y0 + 0.5, int((y1 - y0 - 0.3) / 0.5), 0.5, col.darkened(0.14))
	if ecken:
		T.ecksteine(b, w * 0.5, d * 0.5, y0 + 0.25, int((y1 - y0) / 0.5), 0.5, col.lightened(0.07), 0.3, 0, 0, true)


## Laubengang: Rundbögen mit hellem Schlussstein an der Vorderwand bei den x-Stellen.
static func _arkaden(b: Kit, xs: Array, y0: float, z: float, w: float, h: float) -> void:
	for x in xs:
		T.bogen(b, x, y0, z, w, h)


## Stufe 2: steinernes Erdgeschoss, vorkragendes Fachwerk-Obergeschoss, Vorbau über dem Tor, größeres
## Glockentürmchen, zwei Banner.
static func _stufe_2(b: Kit) -> void:
	b.platz(6.3, 4.7, 10.6, 0.3)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.35))
	b.kasten(Vector3(5.7, 0.4, 4.0), 0, 0.2, 0, stein.darkened(0.12))
	_steingeschoss(b, 5.4, 3.7, 0.4, 2.4, stein)
	b.tuer(0, 0.4, 1.87, 1.4, 1.75, 2.6)
	for sx in [-1.0, 1.0]:
		T.fenster(b, sx * 1.8, 1.5, 1.87, 1.0, false)
		T.luke(b, sx * 1.5, 1.5, -1.87, 0.5, 0.54)
	for k in 7:
		b.kasten(Vector3(0.14, 0.16, 4.1), -2.7 + 0.9 * k, 2.42, 0, b.s.holz)
	b.auf(Kit.at(0, 2.4, 0))
	T.haus(b, 5.7, 4.0, 1.7, 2.1, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-1.9, 0.0, 1.9], "ueber": 0.3})
	b.zu()
	for sx in [-1.0, 1.0]:
		T.banner(b, sx * 0.95, 4.12, 2.06, 1.0, 0.44)
	# Vorbau: Giebeldach auf zwei Pfosten.
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 2.1, 0.16), sx * 0.95, 1.45, 2.75, b.s.holz)
		b.kasten(Vector3(0.3, 0.4, 0.3), sx * 0.95, 0.2, 2.75, stein.darkened(0.1))
		b.kasten(Vector3(0.12, 0.12, 0.9), sx * 0.95, 2.45, 2.32, b.s.holz)
	b.auf(Kit.at(0, 0, 2.35, Vector3(0, PI * 0.5, 0)))
	T.satteldach(b, 1.0, 1.9, 2.5, 0.75, b.s.dach2, 0.14, 0.1)
	b.zu()
	b.keil(Vector3(1.9, 0.75, 0.08), 0, 2.88, 2.82, b.s.putz)
	T.schild(b, 0, 2.82, 2.87, 0.2, b.s.akzent)
	# Glockentürmchen auf dem First.
	b.kasten(Vector3(1.3, 1.8, 1.3), 0, 6.8, 0, b.s.putz.darkened(0.04))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.14, 1.8, 1.36), sx * 0.62, 6.8, 0, b.s.holz)
	b.kasten(Vector3(0.62, 0.75, 1.34), 0, 7.05, 0, Kit.DUNKEL)
	b.kugel(0.22, 0, 7.0, 0.6, Kit.GOLD, Vector3(1, 1.1, 1), 5, 2)
	b.kasten(Vector3(1.44, 0.12, 1.44), 0, 7.7, 0, b.s.akzent)
	b.kegeldach(1.3, 1.9, 0, 8.7, 0, b.s.dach2, 4, Vector3(0, PI * 0.25, 0))
	T.fahne(b, 0, 9.4, 0, 1.5, 1.2)
	b.zu()
	_vorrat(b, 2.3, 2.0)


## Uhrturm vorn in der Mitte des Rathauses (Stufe 3 und 4): Schaft g × g bis hoehe, Uhr, Glockenstube, Zelthelm.
## z = Mitte des Turms, y0 = Höhe des Bodens vor dem Tor. Gibt die Höhe der Helmspitze zurück.
static func _turm(b: Kit, g: float, z: float, y0: float, hoehe: float, helm: float, uhr_r: float) -> float:
	var stein: Color = b.s.stein.lightened(0.03)
	var vorn := z + g * 0.5 + 0.01
	b.kasten(Vector3(g + 0.2, 0.45, g + 0.2), 0, y0 + 0.225, z, stein.darkened(0.14))
	b.kasten(Vector3(g, hoehe - y0, g), 0, (hoehe + y0) * 0.5, z, stein)
	T.fugen(b, g, g, y0 + 1.0, int((hoehe - y0 - 1.2) / 0.9), 0.9, stein.darkened(0.14), 0, z)
	T.ecksteine(b, g * 0.5, g * 0.5, y0 + 0.6, int((hoehe - y0) / 1.35), 1.35, stein.lightened(0.07), 0.3, 0, z, true)
	T.uhr(b, 0, hoehe - 1.0, vorn + 0.02, uhr_r)
	# Glockenstube: vier Eckpfeiler, goldene Glocke, Gesims und Band in Volksfarbe.
	b.kasten(Vector3(g + 0.16, 0.16, g + 0.16), 0, hoehe + 0.08, z, stein.darkened(0.2))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.34, 1.3, 0.34), sx * (g * 0.5 - 0.17), hoehe + 0.8, z + sz * (g * 0.5 - 0.17), stein)
	b.kasten(Vector3(g - 0.3, 0.3, g - 0.3), 0, hoehe + 1.3, z, stein.darkened(0.05))
	b.walze(0.12, 0.32, 0.46, 0, hoehe + 0.82, z, Kit.GOLD, 6)
	b.kasten(Vector3(g + 0.1, 0.12, g + 0.1), 0, hoehe + 1.5, z, b.s.akzent)
	b.kasten(Vector3(g + 0.3, 0.14, g + 0.3), 0, hoehe + 1.63, z, stein.darkened(0.2))
	b.kegeldach(g * 0.82, helm, 0, hoehe + 1.7 + helm * 0.5, z, b.s.dach2, 4, Vector3(0, PI * 0.25, 0))
	T.knauf(b, 0, hoehe + 1.78 + helm, z, 0.14)
	return hoehe + 1.7 + helm


## Stufe 3: Steingeschoss mit Laubengang, Fachwerk-Obergeschoss, Uhrturm mit Glockenstube vor der Mitte.
static func _stufe_3(b: Kit) -> void:
	b.platz(6.7, 5.4, 12.6, 0.3)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.6))
	b.kasten(Vector3(6.1, 0.45, 4.2), 0, 0.225, 0, stein.darkened(0.12))
	_steingeschoss(b, 5.8, 3.9, 0.45, 2.65, stein)
	_arkaden(b, [-2.3, -1.3, 1.3, 2.3], 0.45, 1.96, 0.74, 1.75)
	for x in [-1.8, 0.0, 1.8]:
		T.luke(b, x, 1.6, -1.97, 0.5, 0.54)
	for k in 8:
		b.kasten(Vector3(0.14, 0.16, 4.3), -2.87 + 0.82 * k, 2.67, 0, b.s.holz)
	b.auf(Kit.at(0, 2.65, 0))
	T.haus(b, 6.1, 4.2, 1.9, 2.3, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-2.25, -1.3, 1.3, 2.25], "ueber": 0.3})
	b.zu()
	var spitze := _turm(b, 1.8, 2.2, 0.0, 7.6, 2.3, 0.5)
	b.tuer(0, 0.45, 3.12, 1.2, 1.8, 2.9)
	T.licht(b, 0, 3.5, 3.12, 0.4, 0.7)
	T.banner(b, 0, 5.6, 3.12, 1.2, 0.6)
	T.fahne(b, 0, spitze - 0.1, 2.2, 1.5, 1.3)
	b.zu()
	_vorrat(b, 2.5, 2.0)


## Stufe 4: drei Geschosse (Laubengang, Putz, Fachwerk) zwischen steinernen Treppengiebeln, höherer Uhrturm mit
## Balkon und Spitzhelm, Gauben, Banner.
static func _stufe_4(b: Kit) -> void:
	b.platz(7.3, 5.8, 15.2, 0.3)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.7))
	b.kasten(Vector3(6.7, 0.5, 4.4), 0, 0.25, 0, stein.darkened(0.12))
	_steingeschoss(b, 6.4, 4.1, 0.5, 2.7, stein)
	_arkaden(b, [-2.55, -1.5, 1.5, 2.55], 0.5, 2.06, 0.76, 1.8)
	b.kasten(Vector3(6.5, 0.14, 4.2), 0, 2.72, 0, stein.darkened(0.2))
	b.kasten(Vector3(6.4, 1.85, 4.1), 0, 3.7, 0, b.s.putz)
	for x in [-2.55, -1.5, 1.5, 2.55]:
		T.fenster(b, x, 3.7, 2.07, 1.0, true)
	for x in [-1.6, 1.6]:
		T.luke(b, x, 3.7, -2.07, 0.5, 0.54)
	b.auf(Kit.at(0, 4.6, 0))
	T.haus(b, 6.5, 4.4, 1.6, 2.3, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-2.55, -1.5, 1.5, 2.55], "laeden": false, "ueber": 0.1, "balken": false})
	b.zu()
	# Steinerne Giebelwände mit Treppen und goldenen Knäufen.
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.3, 1.76, 4.5), sx * 3.42, 5.48, 0, stein)
		T.treppengiebel(b, sx * 3.42, 6.34, 4.4, 2.3, stein, 4, 0.3)
		T.knauf(b, sx * 3.42, 9.14, 0, 0.13)
		T.gaube(b, sx * 2.1, 6.85, 1.75, 0.8, 0.9)
		T.banner(b, sx * 2.02, 4.5, 2.1, 1.1, 0.36)
	# Uhrturm mit Balkon.
	var spitze := _turm(b, 2.0, 2.2, 0.0, 9.4, 3.3, 0.55)
	b.tuer(0, 0.5, 3.22, 1.3, 1.9, 3.0)
	b.kasten(Vector3(2.4, 0.14, 0.7), 0, 3.25, 3.5, stein.darkened(0.1))
	b.kasten(Vector3(2.4, 0.08, 0.1), 0, 3.92, 3.78, b.s.holz)
	b.kasten(Vector3(2.3, 0.5, 0.05), 0, 3.57, 3.8, b.s.akzent)
	T.bogen(b, 0, 3.32, 3.22, 0.7, 1.4)
	T.luke(b, 0, 6.3, 3.22, 0.44, 0.8)
	T.fahne(b, 0, spitze - 0.1, 2.2, 1.8, 1.5)
	b.zu()


## Runder Eckturm des Prachtbaus bei (x, z): Schaft bis „hoch“, Band in Volksfarbe, Kegelhelm mit Goldknauf.
static func _eckturm(b: Kit, x: float, z: float, hoch: float, col: Color) -> void:
	b.walze(0.72, 0.76, hoch - 0.6, x, (hoch + 0.6) * 0.5, z, col, 6)
	b.walze(0.8, 0.8, 0.16, x, hoch - 0.2, z, b.s.akzent, 6)
	b.walze(0.0, 0.86, 2.3, x, hoch + 1.15, z, b.s.dach2, 6)
	T.knauf(b, x, hoch + 2.36, z, 0.12)
	T.luke(b, x, 6.4, z + 0.74, 0.26, 0.6)
	T.scharte(b, x, 4.0, z + 0.75, 0.5)


## Stufe 5: Prachtbau – Terrasse mit Freitreppe, drei steinerne Geschosse mit Goldgesims, Treppengiebel, zwei
## runde Ecktürme, hoher Uhrturm mit Säulenportal, Balkon, Umgang, Laterne und Spitzhelm, große Fahne.
static func _stufe_5(b: Kit) -> void:
	b.platz(7.6, 7.3, 17.2, 0.3)
	var stein: Color = b.s.stein
	var hell: Color = stein.lightened(0.05)
	b.auf(Kit.at(0, 0, -0.85))
	# Terrasse und Freitreppe.
	b.kasten(Vector3(7.1, 0.6, 5.7), 0, 0.3, 0.55, stein.darkened(0.14))
	T.freitreppe(b, 0, 3.4, 2.8, 4, 0.15, 0.28)
	_steingeschoss(b, 6.6, 4.2, 0.6, 2.9, stein, false)
	_arkaden(b, [-2.05, -1.2, 1.2, 2.05], 0.6, 2.11, 0.66, 1.8)
	b.kasten(Vector3(6.7, 0.1, 4.3), 0, 2.93, 0, Kit.GOLD.darkened(0.06))
	b.kasten(Vector3(6.6, 1.9, 4.2), 0, 3.93, 0, hell)
	b.kasten(Vector3(6.7, 0.14, 4.3), 0, 4.92, 0, stein.darkened(0.2))
	for x in [-2.05, -1.2, 1.2, 2.05]:
		T.fenster(b, x, 3.95, 2.12, 1.0, false)
	for x in [-2.0, 0.0, 2.0]:
		T.luke(b, x, 3.95, -2.12, 0.5, 0.54)
	b.auf(Kit.at(0, 4.9, 0))
	T.haus(b, 6.6, 4.2, 1.8, 2.5, {"sockel": 0.1, "stein": stein.darkened(0.2), "wand": b.s.putz, "ueber": 0.1, "balken": false})
	for x in [-2.05, -1.2, 1.2, 2.05]:
		T.luke(b, x, 1.15, 2.12, 0.46, 0.6)
	b.zu()
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.3, 1.9, 4.3), sx * 3.42, 5.85, 0, stein)
		T.treppengiebel(b, sx * 3.42, 6.8, 4.2, 2.5, stein, 4, 0.3)
		T.knauf(b, sx * 3.42, 9.82, 0, 0.14)
		_eckturm(b, sx * 2.95, 2.1, 9.0, hell)
	# Uhrturm: Säulenportal mit Balkon, Umgang, Laterne.
	var hoch := 10.6
	var tz := 2.3
	b.kasten(Vector3(2.2, hoch - 0.6, 2.2), 0, (hoch + 0.6) * 0.5, tz, hell)
	T.fugen(b, 2.2, 2.2, 4.8, 4, 1.3, hell.darkened(0.14), 0, tz)
	T.bogen(b, 0, 0.6, 3.42, 1.3, 2.3, b.s.holz.darkened(0.3))
	for sx in [-1.0, 1.0]:
		T.saeule(b, sx * 0.95, 3.8, 0.6, 2.5, 0.15)
		T.banner(b, sx * 0.72, 8.6, 3.42, 2.3, 0.44)
	b.kasten(Vector3(2.6, 0.16, 0.9), 0, 3.14, 3.72, stein.darkened(0.1))
	b.kasten(Vector3(2.5, 0.08, 0.1), 0, 3.84, 4.05, Kit.GOLD.darkened(0.08))
	b.kasten(Vector3(2.4, 0.5, 0.05), 0, 3.5, 4.07, b.s.akzent)
	T.bogen(b, 0, 3.22, 3.42, 0.76, 1.5)
	T.luke(b, 0, 6.2, 3.42, 0.46, 0.9)
	T.uhr(b, 0, hoch - 1.0, 3.44, 0.62)
	# Umgang mit goldenem Geländer.
	b.kasten(Vector3(2.9, 0.2, 2.9), 0, hoch + 0.1, tz, stein.darkened(0.14))
	for sd in [-1.0, 1.0]:
		b.kasten(Vector3(2.9, 0.5, 0.08), 0, hoch + 0.45, tz + sd * 1.41, Kit.GOLD.darkened(0.08))
		b.kasten(Vector3(0.08, 0.5, 2.9), sd * 1.41, hoch + 0.45, tz, Kit.GOLD.darkened(0.12))
	# Laterne: achteckige Stube mit Fenstern, Band, Spitzhelm.
	b.walze(0.84, 0.88, 1.5, 0, hoch + 0.95, tz, b.s.putz, 8)
	for k in 4:
		b.auf(Kit.at(0, 0, tz, Vector3(0, PI * 0.5 * k, 0)))
		T.luke(b, 0, hoch + 1.05, 0.84, 0.34, 0.7)
		b.zu()
	b.walze(0.88, 0.88, 0.14, 0, hoch + 1.72, tz, b.s.akzent, 8)
	T.helm(b, 1.1, 3.1, 0, hoch + 3.34, tz, b.s.dach2, 6)
	T.knauf(b, 0, hoch + 4.96, tz, 0.18)
	T.fahne(b, 0, hoch + 4.8, tz, 1.9, 1.7)
	b.zu()
