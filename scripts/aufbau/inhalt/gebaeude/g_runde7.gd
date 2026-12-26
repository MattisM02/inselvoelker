extends RefCounted
## Aufbau-Inhalt, Gebäude, Runde 7 (Bürger, Prunk und Zier): Kapelle, Gildenhalle, Zunfthaus, Badehaus,
## Göpelmühle, Theaterbühne, Denkmal, Torbogen, Marktsäule und Kräutergarten. Gleiche Bauweise wie g_runde4.gd:
## Kit, Volksfarben aus b.s, Eingang nach +Z, Beiwerk erst am fertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const KRAUT := Color("#7f9f6a")
const SALBEI := Color("#a8b89a")
const LAVENDEL := Color("#a99bc4")
const BLUETE := Color("#f1e7cf")
const PATINA := Color("#8fb3a2")
const WASSER := Color("#9fc0cc")
const ESEL := Color("#948d85")


## Banner an einer Wand mit Blick nach +Z: Stange, Tuch in Volksfarbe mit Spitze, goldener Knopf.
static func _banner(b: Kit, x: float, y: float, z: float, l: float) -> void:
	b.kasten(Vector3(0.62, 0.07, 0.08), x, y, z + 0.02, b.s.holz)
	b.kasten(Vector3(0.5, l, 0.04), x, y - l * 0.5 - 0.02, z, b.s.akzent)
	b.keil(Vector3(0.5, 0.3, 0.04), x, y - l - 0.17, z, b.s.akzent, Vector3(0, 0, PI))
	b.kugel(0.09, x, y - l * 0.4, z + 0.03, Kit.GOLD, Vector3(1, 1, 0.5), 5, 2)


## Laterne auf einem Pfahl.
static func _laterne(b: Kit, x: float, z: float, h := 1.9) -> void:
	b.kasten(Vector3(0.08, h, 0.08), x, h * 0.5, z, b.s.holz)
	b.kasten(Vector3(0.2, 0.26, 0.2), x, h + 0.13, z, Kit.FENSTER)
	b.walze(0.0, 0.2, 0.16, x, h + 0.34, z, Kit.EISEN, 4, Vector3(0, PI * 0.25, 0))


## Bank mit Blick nach +Z (dreh um die Hochachse).
static func _bank(b: Kit, x: float, z: float, dreh := 0.0, l := 1.2) -> void:
	b.auf(Kit.at(x, 0, z, Vector3(0, dreh, 0)))
	b.kasten(Vector3(l, 0.07, 0.32), 0, 0.42, 0, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.4, 0.28), sx * (l * 0.5 - 0.12), 0.2, 0, b.s.holz)
	b.zu()


## Kapelle: schlichtes Langhaus mit runder Apsis, Rundfenster im Giebel und offenem Glockentürmchen auf dem First.
static func kapelle(b: Kit) -> void:
	b.platz(3.6, 4.6, 5.6, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, 0.1))
	b.giebelhaus(2.4, 3.4, 2.4, 1.7, {"sockel": 0.35, "ueber": 0.22})
	b.walze(1.0, 1.06, 0.35, 0, 0.175, -1.7, stein, 8)
	b.walze(0.95, 0.95, 2.3, 0, 1.3, -1.7, b.s.putz, 8)
	b.kegeldach(1.1, 0.9, 0, 2.9, -1.7, b.s.dach, 8)
	if b.fertig():
		var vorn := 1.72
		var quer := Vector3(PI * 0.5, 0, 0)
		b.tuer(0, 0.35, vorn, 0.9, 1.7, 2.75)
		b.keil(Vector3(1.3, 0.36, 0.14), 0, 2.42, vorn, stein)
		b.walze(0.38, 0.38, 0.08, 0, 3.45, vorn, b.s.holz, 8, quer)
		b.walze(0.3, 0.3, 0.1, 0, 3.45, vorn, Kit.FENSTER, 8, quer)
		b.kasten(Vector3(0.05, 0.6, 0.12), 0, 3.45, vorn, b.s.holz)
		b.kasten(Vector3(0.6, 0.05, 0.12), 0, 3.45, vorn, b.s.holz)
		b.kasten(Vector3(2.44, 0.12, 3.44), 0, 2.68, 0, b.s.akzent)
		# Schmale, hohe Fenster an den Langseiten und in der Apsis.
		for sx in [-1.0, 1.0]:
			for z in [-0.8, 0.5]:
				b.kasten(Vector3(0.1, 1.15, 0.36), sx * 1.2, 1.7, z, b.s.holz)
				b.kasten(Vector3(0.12, 1.0, 0.22), sx * 1.2, 1.7, z, Kit.FENSTER)
				b.kasten(Vector3(0.16, 0.07, 0.46), sx * 1.2, 1.1, z, stein.lightened(0.06))
			b.kasten(Vector3(0.36, 1.0, 0.1), sx * 0.66, 1.6, -2.38, Kit.FENSTER, Vector3(0, -sx * 0.75, 0))
		# Glockentürmchen: vier Pfosten, Glocke, Zeltdach, goldene Kugel.
		b.kasten(Vector3(0.72, 0.4, 0.72), 0, 4.45, 1.0, b.s.holz)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.1, 0.85, 0.1), sx * 0.28, 5.05, 1.0 + sz * 0.28, b.s.holz)
		b.walze(0.11, 0.21, 0.3, 0, 5.1, 1.0, Kit.GOLD, 7)
		b.kugel(0.06, 0, 4.92, 1.0, Kit.EISEN, Vector3.ONE, 5, 2)
		b.kegeldach(0.62, 0.95, 0, 5.95, 1.0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
		b.kugel(0.09, 0, 6.5, 1.0, Kit.GOLD, Vector3.ONE, 5, 2)
	b.zu()
	b.deko = true
	_laterne(b, -1.3, 2.3, 1.5)
	for sx in [-1.0, 1.0]:
		b.walze(0.0, 0.34, 1.3, sx * 1.6, 0.65, 1.2 if sx > 0.0 else -0.6, KRAUT.darkened(0.18), 6)
	b.kasten(Vector3(1.0, 0.14, 0.36), 1.25, 0.38, 2.4, stein.darkened(0.06))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 0.32, 0.3), 1.25 + sx * 0.36, 0.16, 2.4, stein.darkened(0.14))
	b.deko = false


## Gildenhalle: steinernes Erdgeschoss mit Laubengang, darüber der breite Fachwerksaal, Dachreiter und Banner.
static func gildenhalle(b: Kit) -> void:
	b.platz(6.6, 5.0, 6.2, 0.4)
	var stein: Color = b.s.stein
	b.kasten(Vector3(5.7, 0.3, 4.4), 0, 0.15, 0, stein.darkened(0.12))
	b.kasten(Vector3(5.4, 2.0, 3.0), 0, 1.3, -0.6, stein)
	# Laubengang: fünf Pfeiler tragen das Obergeschoss.
	for k in 5:
		var x := -2.5 + 1.25 * k
		b.kasten(Vector3(0.4, 2.0, 0.4), x, 1.3, 1.8, stein.lightened(0.03))
		if b.fertig():
			b.kasten(Vector3(0.52, 0.14, 0.52), x, 0.4, 1.8, stein.darkened(0.1))
			b.kasten(Vector3(0.52, 0.14, 0.52), x, 2.2, 1.8, stein.darkened(0.1))
			if k < 4:
				# Bogenzwickel zwischen den Pfeilern.
				for sx in [-1.0, 1.0]:
					b.keil(Vector3(0.36, 0.5, 0.36), x + 0.625 + sx * 0.3, 2.02, 1.8, stein.darkened(0.05), Vector3(0, 0, sx * PI * 0.75))
	if b.fertig():
		b.tuer(0, 0.3, 0.92, 1.3, 1.7, 2.3)
		for x in [-1.9, 1.9]:
			b.fenster(x, 1.35, 0.92, 1.0, false)
		for x in [-1.8, 0.0, 1.8]:
			b.fenster(x, 1.35, -2.12, -1.0, false)
	for k in 6:
		b.kasten(Vector3(0.16, 0.18, 4.4), -2.75 + 1.1 * k, 2.4, 0, b.s.holz)
	b.auf(Kit.at(0, 2.49, 0))
	b.haus(5.8, 4.3, 1.8, 2.0, {"sockel": 0.12, "stein": b.s.holz, "tuer": null, "fenster": [-2.1, -0.7, 0.7, 2.1], "fachwerk": true, "kamin": Vector2(-2.0, -0.9), "ueber": 0.28})
	b.zu()
	if b.fertig():
		# Banner zwischen den Fenstern, Dachreiter mit Spitze.
		for x in [-1.4, 0.0, 1.4]:
			_banner(b, x, 3.5, 2.24, 0.75)
		b.kasten(Vector3(0.8, 0.7, 0.8), 0, 6.5, 0, b.s.putz)
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.7, 0.84), sx * 0.4, 6.5, 0, b.s.holz)
			b.kasten(Vector3(0.3, 0.36, 0.86), sx * 0.0, 6.52, 0, Kit.FENSTER)
		b.kegeldach(0.75, 1.3, 0, 7.5, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
		b.kugel(0.1, 0, 8.22, 0, Kit.GOLD, Vector3.ONE, 5, 2)
	b.deko = true
	b.fass(2.3, 1.2)
	b.kiste(-2.2, 1.2, 0.6)
	b.kiste(-2.15, 1.2, 0.45, 0.6, 0.4)
	_bank(b, 1.0, 1.2, 0.0, 1.3)
	b.deko = false


## Zunfthaus: hohes Giebelhaus mit Treppengiebel, Zunftzeichen am Ausleger, Fensterreihen mit Läden.
static func zunfthaus(b: Kit) -> void:
	b.platz(4.0, 4.0, 6.0, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.2))
	b.giebelhaus(3.0, 3.2, 3.7, 1.7, {"sockel": 0.3, "ueber": 0.0})
	for sz in [-1.0, 1.0]:
		for k in 4:
			b.kasten(Vector3(3.3 - 0.8 * k, 0.56, 0.3), 0, 4.25 + 0.5 * k, sz * 1.62, b.s.putz.darkened(0.03 * (k % 2)))
	if b.fertig():
		var vorn := 1.79
		b.kasten(Vector3(0.14, 0.5, 0.14), 0, 6.3, 1.62, stein)
		b.kugel(0.1, 0, 6.62, 1.62, Kit.GOLD, Vector3.ONE, 5, 2)
		for k in 4:
			b.kasten(Vector3(3.36 - 0.8 * k, 0.07, 0.36), 0, 4.55 + 0.5 * k, 1.62, stein.darkened(0.08))
		b.tuer(0, 0.3, vorn, 1.1, 1.7, 2.4)
		b.keil(Vector3(1.5, 0.34, 0.12), 0, 2.36, vorn, stein)
		for sx in [-1.0, 1.0]:
			b.fenster(sx * 0.72, 3.1, vorn, 1.0, true)
			b.fenster(sx * 1.0, 1.35, vorn, 1.0, false)
			b.fenster(sx * 0.72, 3.1, -vorn + 0.34, -1.0, false)
		b.kasten(Vector3(0.36, 0.5, 0.08), 0, 4.6, vorn, Kit.FENSTER)
		b.kasten(Vector3(0.5, 0.07, 0.12), 0, 4.32, vorn, b.s.holz)
		b.kasten(Vector3(3.04, 0.14, 0.1), 0, 2.5, vorn - 0.13, b.s.akzent)
		# Zunftzeichen: schmiedeeiserner Ausleger, goldener Ring mit Hammer.
		b.kasten(Vector3(0.05, 0.05, 0.9), -1.3, 3.0, vorn + 0.4, Kit.EISEN)
		b.kasten(Vector3(0.05, 0.5, 0.05), -1.3, 2.78, vorn + 0.1, Kit.EISEN, Vector3(0.9, 0, 0))
		b.walze(0.24, 0.24, 0.05, -1.3, 2.62, vorn + 0.7, Kit.GOLD, 8, Vector3(0, 0, PI * 0.5))
		b.walze(0.17, 0.17, 0.06, -1.3, 2.62, vorn + 0.7, b.s.akzent, 8, Vector3(0, 0, PI * 0.5))
		b.kasten(Vector3(0.07, 0.3, 0.04), -1.3, 2.6, vorn + 0.7, Kit.GOLD)
		b.kasten(Vector3(0.07, 0.1, 0.18), -1.3, 2.72, vorn + 0.7, Kit.GOLD)
	b.zu()
	b.deko = true
	b.fass(1.55, 1.75)
	b.sack(1.2, 2.15)
	_laterne(b, 1.6, 2.2, 1.6)
	b.deko = false


## Badehaus: Steinbau mit grüner Kuppel, Säulenvorbau unter gestreiftem Tuch, Kesselhaus mit Schlot, Zuber im Hof.
static func badehaus(b: Kit) -> void:
	b.platz(5.0, 4.0, 3.9, 0.5)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.6, 0, -0.5))
	b.kasten(Vector3(3.5, 0.3, 2.9), 0, 0.15, 0, stein.darkened(0.12))
	b.kasten(Vector3(3.2, 2.0, 2.6), 0, 1.3, 0, b.s.putz)
	b.kasten(Vector3(3.4, 0.22, 2.8), 0, 2.4, 0, stein)
	b.walze(1.15, 1.2, 0.3, 0, 2.65, 0, stein.darkened(0.06), 8)
	b.kugel(1.1, 0, 2.75, 0, PATINA, Vector3(1, 0.85, 1))
	b.walze(0.16, 0.2, 0.3, 0, 3.78, 0, PATINA.darkened(0.12), 6)
	b.kugel(0.1, 0, 4.0, 0, Kit.GOLD, Vector3.ONE, 5, 2)
	if b.fertig():
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.26, 2.0, 0.26), sx * 1.52, 1.3, sz * 1.22, stein.darkened(0.04))
			b.fenster(sx * 1.0, 1.5, 1.32, 1.0, false)
		b.tuer(0, 0.3, 1.32, 0.9, 1.7, 2.3)
		b.fenster(0, 1.5, -1.32, -1.0, false)
		b.walze(1.12, 1.12, 0.07, 0, 2.82, 0, PATINA.darkened(0.16), 8)
		# Vorbau: zwei Säulen, gestreiftes Tuch in Volksfarbe.
		for sx in [-1.0, 1.0]:
			b.walze(0.1, 0.12, 1.9, sx * 0.8, 1.25, 2.15, stein.lightened(0.05), 7)
		for k in 5:
			b.kasten(Vector3(0.38, 0.05, 1.0), -0.76 + 0.38 * k, 2.2, 1.75, b.s.akzent if k % 2 == 0 else Kit.WOLLE, Vector3(0.22, 0, 0))
	b.zu()
	# Kesselhaus rechts: gemauerter Ofen mit Kupferkessel und Schlot.
	b.auf(Kit.at(1.75, 0, -0.9))
	b.kasten(Vector3(1.3, 1.4, 1.4), 0, 0.7, 0, Kit.ZIEGEL.lightened(0.06))
	b.walze(0.46, 0.5, 0.36, 0, 1.55, 0.12, Color("#c58c62"), 8)
	b.kasten(Vector3(0.46, 2.0, 0.46), 0, 2.4, -0.42, Kit.ZIEGEL.darkened(0.08))
	b.kaminkopf(0, 3.4, -0.42)
	if b.fertig():
		b.kasten(Vector3(0.5, 0.46, 0.1), 0, 0.4, 0.71, Kit.DUNKEL)
		b.kasten(Vector3(0.36, 0.14, 0.12), 0, 0.28, 0.72, Kit.GLUT)
		b.kasten(Vector3(1.36, 0.08, 1.46), 0, 1.4, 0, stein.darkened(0.1))
	b.zu()
	b.deko = true
	# Zuber im Hof, Eimer, Handtücher an der Leine.
	b.walze(0.6, 0.54, 0.6, 1.5, 0.3, 1.2, Kit.STAMM.lightened(0.1), 8)
	b.walze(0.62, 0.62, 0.06, 1.5, 0.45, 1.2, Kit.EISEN, 8)
	b.walze(0.52, 0.52, 0.03, 1.5, 0.56, 1.2, WASSER, 8)
	b.walze(0.14, 0.11, 0.22, 0.65, 0.11, 1.6, Kit.STAMM, 6)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 1.6, 0.07), 1.5 + sx * 0.85, 0.8, 0.25, b.s.holz)
	b.kasten(Vector3(1.7, 0.03, 0.03), 1.5, 1.52, 0.25, Kit.DUNKEL)
	for k in 3:
		b.kasten(Vector3(0.36, 0.56, 0.04), 1.0 + 0.5 * k, 1.24, 0.25, [Kit.WOLLE, b.s.akzent, Kit.WOLLE.darkened(0.06)][k])
	for k in 4:
		b.stamm(0.1, 0.6, 2.2, 0.1 + 0.19 * (k / 2), 0.2 + 0.22 * (k % 2), Kit.STAMM.lightened(0.06 * k), true)
	b.deko = false


## Göpelmühle: rundes, offenes Mühlenhaus unter einem weiten Kegeldach; ein Esel dreht den Göpel, daneben Mahlsteine.
static func goepel(b: Kit) -> void:
	b.platz(5.0, 5.0, 4.4, 0.5)
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		b.kasten(Vector3(0.18, 2.2, 0.18), sin(a) * 2.15, 1.1, cos(a) * 2.15, b.s.holz, Vector3(0, a, 0))
		b.kasten(Vector3(0.36, 0.14, 0.36), sin(a) * 2.15, 0.07, cos(a) * 2.15, b.s.stein.darkened(0.1), Vector3(0, a, 0))
		if b.fertig():
			var m := (k + 1.0) * TAU / 8.0
			b.kasten(Vector3(1.7, 0.14, 0.14), sin(m) * 1.99, 2.15, cos(m) * 1.99, b.s.holz, Vector3(0, m, 0))
	b.walze(2.0, 2.0, 0.06, 0, 0.03, 0, Kit.ERDE.lightened(0.2), 8)
	# Königswelle mit Kammrad, Göpelbalken.
	b.walze(0.14, 0.16, 3.0, 0, 1.5, 0, b.s.holz, 7)
	b.kegeldach(2.6, 1.9, 0, 3.15, 0, b.s.dach, 8)
	if b.fertig():
		b.walze(0.9, 0.9, 0.1, 0, 2.5, 0, Kit.HOLZ_HELL, 8)
		for k in 8:
			var a := k * TAU / 8.0
			b.kasten(Vector3(0.08, 0.2, 0.08), sin(a) * 0.86, 2.38, cos(a) * 0.86, b.s.holz)
		b.walze(0.16, 0.5, 0.4, 0, 4.25, 0, b.s.dach.darkened(0.12), 8)
		b.kugel(0.1, 0, 4.55, 0, Kit.GOLD, Vector3.ONE, 5, 2)
		b.kasten(Vector3(2.9, 0.12, 0.12), 0.05, 1.0, 0, Kit.HOLZ_HELL, Vector3(0, 0.5, 0))
	b.deko = true
	# Der Esel am Göpelbalken.
	b.auf(Kit.at(1.15, 0, -0.75, Vector3(0, 0.5 + PI * 0.5, 0)))
	b.kasten(Vector3(0.4, 0.42, 0.9), 0, 0.82, 0, ESEL)
	b.kasten(Vector3(0.22, 0.5, 0.26), 0, 1.12, 0.5, ESEL, Vector3(0.6, 0, 0))
	b.kasten(Vector3(0.2, 0.22, 0.44), 0, 1.3, 0.78, ESEL.lightened(0.06), Vector3(0.3, 0, 0))
	b.kasten(Vector3(0.17, 0.15, 0.14), 0, 1.22, 1.02, Kit.WOLLE.darkened(0.08), Vector3(0.3, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 0.3, 0.07), sx * 0.08, 1.56, 0.62, ESEL.darkened(0.15), Vector3(-0.2, 0, sx * 0.2))
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.62, 0.1), sx * 0.13, 0.31, sz * 0.33, ESEL.darkened(0.12))
	b.kasten(Vector3(0.05, 0.4, 0.05), 0, 0.72, -0.5, ESEL.darkened(0.3), Vector3(-0.5, 0, 0))
	b.kasten(Vector3(0.44, 0.1, 0.3), 0, 1.04, 0.0, b.s.akzent)
	b.zu()
	# Mahlgang: Bodenstein, Läuferstein, Trichter; Säcke und Mehlkiste.
	b.auf(Kit.at(-1.0, 0, 0.75))
	b.walze(0.55, 0.58, 0.3, 0, 0.45, 0, Kit.FELS.lightened(0.14), 8)
	b.walze(0.5, 0.5, 0.26, 0, 0.75, 0, Kit.FELS.lightened(0.22), 8)
	b.walze(0.6, 0.62, 0.3, 0, 0.15, 0, Kit.STAMM, 8)
	b.walze(0.34, 0.1, 0.4, 0, 1.2, 0, Kit.HOLZ_HELL, 4, Vector3(0, PI * 0.25, 0))
	b.zu()
	b.sack(-0.2, 1.55)
	b.sack(0.25, 1.4)
	b.sack(0.0, 1.5, 0.5)
	b.walze(0.5, 0.5, 0.26, 1.2, 0.13, 1.3, Kit.FELS.lightened(0.1), 8, Vector3(0.12, 0, 0))
	b.deko = false


## Theaterbühne: Bretterpodest mit Kulissenwand, Vorhänge in Volksfarbe, Laternen an der Rampe, Bänke davor.
static func buehne(b: Kit) -> void:
	b.platz(4.8, 4.6, 3.6, 0.5, false)
	var akzent: Color = b.s.akzent
	b.auf(Kit.at(0, 0, -0.9))
	b.kasten(Vector3(4.2, 0.12, 2.4), 0, 0.7, 0, b.s.planke)
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.16, 0.66, 0.16), sx * 1.95, 0.33, sz * 1.05, b.s.holz)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 3.2, 0.16), sx * 1.95, 1.7, -1.05, b.s.holz)
		b.kasten(Vector3(0.16, 3.2, 0.16), sx * 1.95, 1.7, 0.6, b.s.holz)
	if b.fertig():
		for k in 7:
			b.kasten(Vector3(0.03, 0.13, 2.4), -1.8 + 0.6 * k, 0.7, 0, b.s.planke.darkened(0.18))
		b.kasten(Vector3(4.2, 0.5, 0.06), 0, 0.4, 1.2, akzent.darkened(0.12))
		# Kulisse: gemalter Himmel mit Sonne und Hügeln.
		b.kasten(Vector3(3.8, 2.3, 0.08), 0, 1.95, -1.05, Color("#cfe0e4"))
		b.walze(0.4, 0.4, 0.1, 0.9, 2.5, -1.03, Kit.GOLD, 8, Vector3(PI * 0.5, 0, 0))
		for k in 3:
			b.kugel(0.9 - 0.15 * k, -1.2 + 1.2 * k, 0.8, -1.02, KRAUT.lightened(0.1 * k), Vector3(1.3, 0.9, 0.08), 6, 3)
		# Balken, Schabracke und Seitenvorhänge.
		b.kasten(Vector3(4.2, 0.16, 0.16), 0, 3.3, 0.6, b.s.holz)
		b.kasten(Vector3(4.2, 0.16, 0.16), 0, 3.3, -1.05, b.s.holz)
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.14, 0.14, 1.8), sx * 1.95, 3.3, -0.22, b.s.holz)
			b.kasten(Vector3(0.6, 2.4, 0.08), sx * 1.6, 2.0, 0.62, akzent)
			b.kasten(Vector3(0.3, 1.2, 0.1), sx * 1.72, 1.4, 0.64, akzent.darkened(0.1))
			b.kasten(Vector3(0.66, 0.08, 0.12), sx * 1.6, 1.5, 0.63, Kit.GOLD)
		for k in 7:
			b.keil(Vector3(0.58, 0.4, 0.08), -1.74 + 0.58 * k, 3.02, 0.62, akzent.darkened(0.06 * (k % 2)), Vector3(0, 0, PI))
		b.kasten(Vector3(4.5, 0.08, 2.1), 0, 3.5, -0.22, b.s.dach, Vector3(0.1, 0, 0))
		# Rampenlichter.
		for k in 4:
			b.kasten(Vector3(0.14, 0.18, 0.14), -1.5 + 1.0 * k, 0.86, 1.08, Kit.FENSTER)
			b.kasten(Vector3(0.18, 0.04, 0.18), -1.5 + 1.0 * k, 0.97, 1.08, Kit.EISEN)
	# Treppe an der Seite.
	for k in 3:
		b.kasten(Vector3(0.7, 0.2, 0.36), 2.45, 0.1 + 0.2 * k, 0.75 - 0.36 * k, b.s.planke.darkened(0.06))
	b.zu()
	b.deko = true
	_bank(b, -0.9, 1.25, PI, 1.6)
	_bank(b, 0.9, 1.25, PI, 1.6)
	_bank(b, 0.0, 2.0, PI, 1.8)
	# Requisiten: Truhe mit Krone, Trommel.
	b.kiste(-1.5, -0.6, 0.5, 0.76)
	b.walze(0.16, 0.14, 0.1, -1.5, 1.3, -0.6, Kit.GOLD, 6)
	b.walze(0.24, 0.24, 0.34, 2.0, 0.17, 1.7, akzent, 7)
	b.walze(0.25, 0.25, 0.04, 2.0, 0.35, 1.7, Kit.WOLLE, 7)
	b.deko = false


## Denkmal: achteckiger Stufensockel, Postament mit Tafel, darauf ein Insulaner mit erhobenem Banner, Kranz am Fuß.
static func denkmal(b: Kit) -> void:
	b.platz(2.8, 2.8, 4.0, 0.5, false)
	var stein: Color = b.s.stein
	for k in 3:
		b.walze(1.35 - 0.3 * k, 1.4 - 0.3 * k, 0.22, 0, 0.11 + 0.22 * k, 0, stein.darkened(0.1 - 0.04 * k), 8)
	b.kasten(Vector3(1.0, 1.3, 1.0), 0, 1.31, 0, stein.lightened(0.04))
	b.kasten(Vector3(1.16, 0.14, 1.16), 0, 0.73, 0, stein.darkened(0.08))
	b.kasten(Vector3(1.16, 0.14, 1.16), 0, 1.98, 0, stein.darkened(0.08))
	if b.fertig():
		b.kasten(Vector3(0.6, 0.5, 0.05), 0, 1.4, 0.51, b.s.akzent)
		b.kasten(Vector3(0.7, 0.6, 0.03), 0, 1.4, 0.505, Kit.GOLD)
		for k in 2:
			b.kasten(Vector3(0.4, 0.04, 0.06), 0, 1.48 - 0.14 * k, 0.52, Kit.GOLD)
	# Die Figur: Beine, Rock, Kopf, spitzer Hut; ein Arm hebt das Banner.
	b.kasten(Vector3(0.5, 0.1, 0.5), 0, 2.1, 0, PATINA.darkened(0.15))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 0.5, 0.18), sx * 0.11, 2.4, 0, PATINA.darkened(0.1))
	b.walze(0.19, 0.3, 0.6, 0, 2.9, 0, PATINA, 6)
	b.kugel(0.19, 0, 3.32, 0, PATINA.lightened(0.06))
	b.walze(0.0, 0.28, 0.26, 0, 3.58, 0, PATINA.darkened(0.06), 6)
	b.kasten(Vector3(0.09, 0.46, 0.09), 0.26, 3.12, 0.05, PATINA, Vector3(0, 0, -0.6))
	b.kasten(Vector3(0.09, 0.4, 0.09), -0.24, 2.86, 0.05, PATINA, Vector3(0, 0, 0.35))
	b.kasten(Vector3(0.05, 1.9, 0.05), 0.4, 3.2, 0.05, Kit.GOLD.darkened(0.1))
	b.kasten(Vector3(0.6, 0.4, 0.03), 0.72, 3.9, 0.05, b.s.akzent)
	b.keil(Vector3(0.4, 0.26, 0.03), 1.15, 3.9, 0.05, b.s.akzent, Vector3(0, 0, -PI * 0.5))
	b.deko = true
	# Kranz und Blumen auf den Stufen, vier Poller.
	for k in 8:
		var a := k * TAU / 8.0
		b.kugel(0.1, sin(a) * 0.26, 0.74 + cos(a) * 0.26 * 0.5, 0.86 + cos(a) * 0.05, KRAUT.darkened(0.05 * (k % 2)), Vector3.ONE, 5, 2)
	b.kugel(0.07, 0.0, 0.64, 0.9, b.s.akzent, Vector3.ONE, 5, 2)
	for k in 4:
		var a := (k + 0.5) * TAU / 4.0
		b.walze(0.1, 0.13, 0.6, sin(a) * 1.75, 0.3, cos(a) * 1.75, stein.darkened(0.1), 6)
		b.kugel(0.12, sin(a) * 1.75, 0.64, cos(a) * 1.75, stein, Vector3.ONE, 5, 2)
	b.deko = false


## Torbogen: zwei Steinpfeiler, ein gemauerter Bogen mit Schlussstein, Ziegelkrone, Banner und Laternen.
static func torbogen(b: Kit) -> void:
	b.platz(4.0, 1.8, 4.6, 0.5, false)
	var stein: Color = b.s.stein
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(1.0, 0.3, 1.1), sx * 1.4, 0.15, 0, stein.darkened(0.12))
		b.kasten(Vector3(0.8, 2.6, 0.9), sx * 1.4, 1.6, 0, stein)
		b.kasten(Vector3(0.8, 1.3, 0.9), sx * 1.4, 3.55, 0, stein.lightened(0.02))
		if b.fertig():
			for k in 5:
				b.kasten(Vector3(0.84, 0.04, 0.94), sx * 1.4, 0.75 + 0.5 * k, 0, stein.darkened(0.16))
			b.kasten(Vector3(0.92, 0.14, 1.02), sx * 1.4, 2.9, 0, stein.darkened(0.08))
	# Der Bogen aus Keilsteinen, darüber die Mauerkrone mit kleinem Dach.
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		b.kasten(Vector3(0.44, 0.4, 0.84), cos(a) * 1.08, 2.9 + sin(a) * 1.08, 0, stein.darkened(0.05 * (k % 2)) if k != 4 else b.s.akzent, Vector3(0, 0, a - PI * 0.5))
	b.kasten(Vector3(2.0, 0.5, 0.8), 0, 4.0, 0, stein.lightened(0.02))
	b.kasten(Vector3(3.7, 0.14, 1.0), 0, 4.27, 0, stein.darkened(0.1))
	b.satteldach(3.6, 0.9, 4.34, 0.4, b.s.dach, 0.12, 0.1)
	b.deko = true
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if sz > 0.0:
				_banner(b, sx * 1.4, 2.7, 0.47, 1.0)
			else:
				b.auf(Kit.at(0, 0, 0, Vector3(0, PI, 0)))
				_banner(b, sx * 1.4, 2.7, 0.47, 1.0)
				b.zu()
		b.walze(0.3, 0.24, 0.36, sx * 2.0, 0.18, 0.55, Kit.ZIEGEL.lightened(0.08), 7)
		b.kugel(0.3, sx * 2.0, 0.52, 0.55, KRAUT, Vector3(1, 0.8, 1), 5, 2)
		for k in 3:
			b.kugel(0.08, sx * 2.0 - 0.15 + 0.15 * k, 0.72, 0.55 + 0.08 * (k % 2), b.s.akzent if k != 1 else BLUETE, Vector3.ONE, 5, 2)
		b.kasten(Vector3(0.05, 0.05, 0.4), sx * 1.02, 2.5, 0.6, Kit.EISEN)
		b.kasten(Vector3(0.16, 0.22, 0.16), sx * 1.02, 2.33, 0.76, Kit.FENSTER)
	b.deko = false


## Marktsäule: runde Stufen, schlanke Säule, obenauf ein Laternenhäuschen mit Spitzdach; Banner und Aushangbrett.
static func marktsaeule(b: Kit) -> void:
	b.platz(2.4, 2.4, 4.4, 0.5, false)
	var stein: Color = b.s.stein
	for k in 3:
		b.walze(1.15 - 0.26 * k, 1.2 - 0.26 * k, 0.2, 0, 0.1 + 0.2 * k, 0, stein.darkened(0.1 - 0.04 * k), 8)
	b.walze(0.32, 0.36, 0.4, 0, 0.8, 0, stein.darkened(0.05), 8)
	b.walze(0.2, 0.25, 1.3, 0, 1.65, 0, stein.lightened(0.04), 8)
	b.walze(0.18, 0.2, 1.1, 0, 2.85, 0, stein.lightened(0.04), 8)
	b.walze(0.4, 0.2, 0.26, 0, 3.5, 0, stein.darkened(0.06), 8)
	b.kasten(Vector3(0.8, 0.1, 0.8), 0, 3.68, 0, stein.darkened(0.1))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.09, 0.6, 0.09), sx * 0.3, 4.03, sz * 0.3, stein)
	b.kasten(Vector3(0.36, 0.44, 0.36), 0, 3.97, 0, Kit.FENSTER)
	b.kegeldach(0.62, 0.8, 0, 4.73, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	b.kugel(0.08, 0, 5.2, 0, Kit.GOLD, Vector3.ONE, 5, 2)
	if b.fertig():
		b.walze(0.26, 0.26, 0.1, 0, 2.3, 0, b.s.akzent, 8)
		# Querholz mit zwei Bannern.
		b.kasten(Vector3(1.3, 0.07, 0.07), 0, 3.05, 0, b.s.holz)
		for sx in [-1.0, 1.0]:
			_banner(b, sx * 0.42, 3.0, 0.05, 0.6)
	b.deko = true
	# Aushangbrett an der Säule.
	b.kasten(Vector3(0.6, 0.46, 0.05), 0, 1.5, 0.27, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.24, 0.3, 0.06), -0.13, 1.5, 0.28, BLUETE)
	b.kasten(Vector3(0.2, 0.2, 0.06), 0.15, 1.56, 0.28, BLUETE.darkened(0.08))
	b.deko = false


## Kräutergarten: Flechtzaun mit Rosenbogen, vier Hochbeete voller Kräuter, Vogeltränke, Vogelscheuche, Bank.
static func kraeutergarten(b: Kit) -> void:
	b.platz(4.2, 3.8, 2.4, 0.6, false)
	var beete: Array[Color] = [KRAUT, SALBEI, LAVENDEL, KRAUT.lightened(0.14)]
	for sx in [-1.0, 1.0]:
		b.zaun(Vector2(sx * 2.05, -1.85), Vector2(sx * 2.05, 0.0), 0.9)
		b.zaun(Vector2(sx * 2.05, 0.0), Vector2(sx * 2.05, 1.85), 0.9)
		b.zaun(Vector2(sx * 2.05, 1.85), Vector2(sx * 0.6, 1.85), 0.9)
		b.zaun(Vector2(sx * 2.05, -1.85), Vector2(0, -1.85), 0.9)
		# Rosenbogen am Eingang.
		b.kasten(Vector3(0.1, 2.1, 0.1), sx * 0.6, 1.05, 1.85, b.s.holz)
	b.kasten(Vector3(1.5, 0.1, 0.1), 0, 2.1, 1.85, b.s.holz)
	# Hochbeete: Bretterrahmen mit Erde.
	var i := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * 1.15
			var z: float = sz * 0.8 - 0.1
			b.kasten(Vector3(1.3, 0.34, 1.0), x, 0.17, z, b.s.planke)
			b.kasten(Vector3(1.16, 0.06, 0.86), x, 0.34, z, Kit.ERDE)
			b.deko = true
			for k in 6:
				var kx := x - 0.4 + 0.4 * (k % 3)
				var kz := z - 0.2 + 0.4 * (k / 3)
				b.kugel(0.17, kx, 0.46, kz, beete[i].darkened(0.06 * (k % 2)), Vector3(1, 0.9 + 0.3 * (i % 2), 1), 5, 2)
				if i >= 2 or k % 2 == 0:
					b.kugel(0.07, kx + 0.04, 0.66 + 0.06 * (i % 2), kz, [BLUETE, b.s.akzent, LAVENDEL.lightened(0.1), BLUETE][i], Vector3.ONE, 5, 2)
			b.deko = false
			i += 1
	b.deko = true
	# Rosen am Bogen.
	for k in 9:
		var a := PI * k / 8.0
		b.kugel(0.15, cos(a) * 0.68, 1.1 + sin(a) * 1.08, 1.85, KRAUT.darkened(0.1), Vector3.ONE, 5, 2)
		if k % 2 == 0:
			b.kugel(0.08, cos(a) * 0.68, 1.16 + sin(a) * 1.08, 1.96, b.s.akzent, Vector3.ONE, 5, 2)
	# Vogeltränke in der Mitte.
	b.walze(0.12, 0.2, 0.7, 0, 0.35, -0.1, b.s.stein, 6)
	b.walze(0.36, 0.16, 0.16, 0, 0.76, -0.1, b.s.stein.lightened(0.05), 8)
	b.walze(0.3, 0.3, 0.02, 0, 0.84, -0.1, WASSER, 8)
	# Vogelscheuche hinten, Bank, Gießkanne.
	b.kasten(Vector3(0.08, 1.8, 0.08), 0, 0.9, -1.55, b.s.holz)
	b.kasten(Vector3(1.1, 0.07, 0.07), 0, 1.4, -1.55, b.s.holz)
	b.walze(0.16, 0.3, 0.7, 0, 1.2, -1.55, Kit.WOLLE.darkened(0.1), 6)
	b.kugel(0.17, 0, 1.72, -1.55, Kit.STROH)
	b.walze(0.0, 0.3, 0.3, 0, 1.98, -1.55, b.s.akzent, 6)
	b.walze(0.34, 0.34, 0.03, 0, 1.85, -1.55, b.s.akzent.darkened(0.1), 6)
	b.walze(0.13, 0.11, 0.24, 1.7, 0.12, 1.5, Kit.EISEN.lightened(0.2), 6)
	b.kasten(Vector3(0.04, 0.04, 0.3), 1.7, 0.22, 1.68, Kit.EISEN.lightened(0.2), Vector3(-0.5, 0, 0))
	b.deko = false
