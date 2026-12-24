extends RefCounted
## Aufbau-Inhalt, Dekor: Markt und Dorfleben. Stände und Tische mit Waren, Banner, Fahnen und Wimpel in der
## Farbe des Volks, Fackel, Laterne und Lagerfeuer (leuchten abends), Trockenbrunnen, Bank, Pflanzkübel und
## Wegweiser mit Symbol statt Text. Blick jeweils nach +Z.

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")


## Waren auf einer Fläche der Breite w in Höhe y: korn (Brot, Korb), wolle (Tuchrollen), ton (Krüge), erz (Barren).
static func _waren(b: K, art: String, w: float, y: float, z: float) -> void:
	var n := maxi(2, int(w / 0.5))
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		match art:
			"korn":
				if i % 3 == 2:
					b.walze(0.2, 0.15, 0.16, x, y + 0.08, z, K.STROH.darkened(0.2), 7)
					b.kugel(0.16, x, y + 0.17, z, K.BROT.lightened(0.1), Vector3(1, 0.5, 1), 6, 2)
				else:
					b.kugel(0.15, x, y + 0.08, z + 0.05 * (i % 2), b.ton(K.BROT, 0.08), Vector3(1.5, 0.75, 1.0), 6, 3, Vector3(0, 0.5 * i, 0))
			"wolle":
				var farben: Array = [b.s.akzent, K.WOLLE, b.s.dach2, Color("#c9b98a")]
				if i % 3 == 1:
					for j in 3:
						b.kasten(Vector3(0.36, 0.06, 0.3), x, y + 0.03 + j * 0.065, z, farben[(i + j) % 4])
				else:
					b.walze(0.09, 0.09, 0.44, x, y + 0.09, z, farben[i % 4], 6, Vector3(PI * 0.5, 0, 0))
					b.walze(0.04, 0.04, 0.48, x, y + 0.09, z, K.HOLZ_HELL, 5, Vector3(PI * 0.5, 0, 0))
			"ton":
				var h := 0.2 + 0.08 * (i % 3)
				b.walze(0.1, 0.13, h, x, y + h * 0.5, z, b.ton(K.LEHM, 0.1), 7)
				b.walze(0.07, 0.1, 0.06, x, y + h + 0.03, z, K.LEHM.darkened(0.1), 7)
				if i % 2 == 0:
					b.kasten(Vector3(0.04, 0.12, 0.04), x + 0.14, y + h * 0.6, z, K.LEHM.darkened(0.12))
			_:
				if i % 3 == 2:
					# Hammer.
					b.kasten(Vector3(0.05, 0.05, 0.4), x, y + 0.03, z, K.HOLZ_HELL)
					b.kasten(Vector3(0.2, 0.1, 0.1), x, y + 0.05, z - 0.17, K.EISEN)
				else:
					for j in 3:
						b.kasten(Vector3(0.14, 0.07, 0.3), x + (j - 1) * 0.08 * (1.0 if j != 1 else 0.0), y + (0.035 if j != 1 else 0.105), z, K.EISEN.lightened(0.08 * (j % 2)))


## Marktstand, 3 breit: Tresen vorn, gestreiftes Tuchdach in Volksfarbe mit Zackenkante.
static func marktstand(b: K, ware := "korn", ware2 := "ton") -> void:
	b.saat("marktstand" + ware)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.11, 2.15, 0.11), sx * 1.45, 1.075, 0.8, b.s.holz)
		b.kasten(Vector3(0.11, 2.6, 0.11), sx * 1.45, 1.3, -0.8, b.s.holz)
		b.kasten(Vector3(0.07, 0.07, 1.6), sx * 1.45, 0.5, 0, K.HOLZ_HELL)
	# Tresen und Rückbord.
	b.kasten(Vector3(3.0, 0.09, 0.85), 0, 0.95, 0.5, b.s.planke)
	b.kasten(Vector3(2.9, 0.8, 0.07), 0, 0.5, 0.86, b.s.planke.darkened(0.12))
	b.kasten(Vector3(2.9, 0.08, 0.4), 0, 1.3, -0.62, b.s.planke.darkened(0.06))
	b.kasten(Vector3(2.9, 0.07, 0.07), 0, 0.5, -0.8, K.HOLZ_HELL)
	# Tuchdach: sechs Bahnen im Wechsel, nach vorn geneigt.
	var neig := atan2(0.45, 1.6)
	for i in 6:
		var col: Color = b.s.akzent if i % 2 == 0 else K.CREME
		var x := -1.375 + i * 0.55
		b.kasten(Vector3(0.55, 0.05, 2.1), x, 2.42, 0, col, Vector3(neig, 0, 0))
		b.keil(Vector3(0.55, 0.26, 0.04), x, 1.99, 1.03, col.darkened(0.05), Vector3(0, 0, PI))
	_waren(b, ware, 2.7, 0.995, 0.52)
	_waren(b, ware2, 2.5, 1.34, -0.62)
	# Vorrat neben dem Stand.
	b.kiste(-1.05, -0.2, 0.5)
	b.sack(1.0, -0.15)


## Verkaufstisch, 1,8 breit, mit Läufer in Volksfarbe und Waren.
static func verkaufstisch(b: K, ware: String) -> void:
	b.saat("tisch" + ware)
	b.kasten(Vector3(1.8, 0.08, 0.8), 0, 0.84, 0, b.s.planke)
	for sx in [-1.0, 1.0]:
		b.balken(Vector3(sx * 0.75, 0, -0.3), Vector3(sx * 0.75, 0.8, 0.3), 0.08, b.s.holz)
		b.balken(Vector3(sx * 0.75, 0, 0.3), Vector3(sx * 0.75, 0.8, -0.3), 0.08, b.s.holz)
	b.kasten(Vector3(0.07, 0.07, 1.5), 0, 0.4, 0, K.HOLZ_HELL, Vector3(0, PI * 0.5, 0))
	b.kasten(Vector3(1.5, 0.02, 0.84), 0, 0.89, 0, b.s.akzent)
	b.kasten(Vector3(1.5, 0.22, 0.02), 0, 0.79, 0.42, b.s.akzent)
	_waren(b, ware, 1.4, 0.9, 0.0)


## Stehendes Banner: Stange mit Querholz, langes Tuch in Volksfarbe mit Symbol und Schwalbenschwanz.
static func banner(b: K) -> void:
	b.walze(0.26, 0.32, 0.16, 0, 0.08, 0, b.s.stein.darkened(0.1), 6)
	b.pfosten(0, 0, 3.3, 0.07)
	b.kasten(Vector3(0.95, 0.07, 0.07), 0, 3.12, 0.06, b.s.holz)
	b.kugel(0.1, 0, 3.36, 0, K.GOLD, Vector3.ONE, 5, 3)
	b.kasten(Vector3(0.8, 1.45, 0.04), 0, 2.36, 0.1, b.s.akzent)
	for sx in [-1.0, 1.0]:
		b.keil(Vector3(0.4, 0.42, 0.04), sx * 0.2, 1.42, 0.1, b.s.akzent, Vector3(0, 0, PI))
	b.kasten(Vector3(0.8, 0.1, 0.05), 0, 2.98, 0.1, b.s.dach2)
	b.symbol(0, 2.4, 0.13, 0.44, K.CREME)
	b.symbol(0, 2.4, 0.07, 0.44, K.CREME)


## Fahnenmast: hoher Mast im Steinsockel, große Fahne nach +X.
static func fahne(b: K) -> void:
	b.walze(0.34, 0.42, 0.3, 0, 0.15, 0, b.s.stein.darkened(0.08), 6)
	b.pfosten(0, 0, 4.6, 0.08)
	b.kugel(0.11, 0, 4.66, 0, K.GOLD, Vector3.ONE, 5, 3)
	b.kasten(Vector3(1.2, 0.72, 0.04), 0.66, 4.1, 0, b.s.akzent)
	b.kasten(Vector3(1.2, 0.16, 0.05), 0.66, 4.1, 0, K.CREME)
	b.keil(Vector3(0.72, 0.42, 0.04), 1.47, 4.1, 0, b.s.akzent, Vector3(0, 0, -PI * 0.5))


## Wimpel: kurze Stange mit Dreieckstuch.
static func wimpel(b: K) -> void:
	b.pfosten(0, 0, 2.3, 0.055)
	b.keil(Vector3(0.44, 0.8, 0.04), 0.44, 2.04, 0, b.s.akzent, Vector3(0, 0, -PI * 0.5))
	b.kasten(Vector3(0.1, 0.44, 0.05), 0.07, 2.04, 0, K.CREME)


## Wimpelkette, 4 lang entlang X: zwei Stangen, durchhängendes Seil, Wimpel im Farbwechsel.
static func wimpelkette(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.pfosten(sx * 2.0, 0, 2.7, 0.06)
	var n := 8
	var davor := Vector3(-2.0, 2.6, 0)
	for k in range(1, n + 1):
		var x := -2.0 + k * 4.0 / n
		var p := Vector3(x, 2.6 - 0.45 * (1.0 - (x * 0.5) * (x * 0.5)), 0)
		b.balken(davor, p, 0.03, K.SEIL)
		var m := (davor + p) * 0.5
		var col: Color = [b.s.akzent, K.CREME, b.s.dach2][k % 3]
		b.keil(Vector3(0.3, 0.4, 0.03), m.x, m.y - 0.21, 0, col, Vector3(0, 0, PI))
		davor = p


## Fackel am Pfahl: Eisenkorb, Flamme. Lichtpunkt: dekor.gd, LICHT.
static func fackel(b: K) -> void:
	b.pfosten(0, 0, 1.55, 0.06)
	b.walze(0.13, 0.07, 0.2, 0, 1.6, 0, K.EISEN, 6)
	b.walze(0.11, 0.11, 0.05, 0, 1.7, 0, K.glut(K.GLUT), 6)
	b.flamme(0, 1.7, 0, 0.9)


## Laterne: Pfosten mit Arm, daran das Gehäuse mit leuchtendem Glas.
static func laterne(b: K) -> void:
	b.kasten(Vector3(0.3, 0.14, 0.3), 0, 0.07, 0, b.s.stein.darkened(0.1))
	b.kasten(Vector3(0.12, 2.6, 0.12), 0, 1.3, 0, b.s.holz)
	b.kasten(Vector3(0.7, 0.09, 0.09), 0.3, 2.5, 0, b.s.holz)
	b.balken(Vector3(0.06, 2.1, 0), Vector3(0.5, 2.46, 0), 0.06, b.s.holz)
	b.kasten(Vector3(0.025, 0.18, 0.025), 0.55, 2.37, 0, K.EISEN)
	_lampe(b, 0.55, 1.9, 0)
	b.kasten(Vector3(0.16, 0.07, 0.16), 0, 2.64, 0, b.s.akzent)


## Laternengehäuse: Boden, vier Stäbe, leuchtendes Glas, Dach. y = Unterkante.
static func _lampe(b: K, x: float, y: float, z: float) -> void:
	b.kasten(Vector3(0.26, 0.04, 0.26), x, y + 0.02, z, K.EISEN)
	b.kasten(Vector3(0.19, 0.3, 0.19), x, y + 0.19, z, K.glut(K.FENSTER))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.03, 0.32, 0.03), x + sx * 0.105, y + 0.19, z + sz * 0.105, K.EISEN)
	b.walze(0.0, 0.21, 0.14, x, y + 0.41, z, K.EISEN.darkened(0.1), 4, Vector3(0, PI * 0.25, 0))


## Lagerfeuer: Steinkranz, Scheite, Flammen, zwei Sitzstämme.
static func lagerfeuer(b: K) -> void:
	b.saat("lagerfeuer")
	b.walze(0.6, 0.6, 0.04, 0, 0.02, 0, K.DUNKEL.lightened(0.12), 8)
	for i in 8:
		var w := TAU * i / 8.0
		b.stein(Vector3(0.3, b.zufall(0.16, 0.22), 0.22), cos(w) * 0.68, sin(w) * 0.68, b.ton(K.FELS.lightened(0.12), 0.1), -w + PI * 0.5)
	for i in 4:
		var w := TAU * i / 4.0 + 0.4
		b.balken(Vector3(cos(w) * 0.42, 0.05, sin(w) * 0.42), Vector3(-cos(w) * 0.05, 0.5, -sin(w) * 0.05), 0.1, K.STAMM.darkened(0.15))
	b.walze(0.26, 0.3, 0.08, 0, 0.08, 0, K.glut(K.GLUT), 6)
	b.flamme(0, 0.1, 0, 1.5)
	b.flamme(0.15, 0.08, 0.1, 0.9)
	b.flamme(-0.14, 0.08, -0.08, 1.0)
	b.stamm(0.2, 1.3, 0, 0.2, 1.45, K.STAMM)
	b.auf(K.at(-1.35, 0, 0.3, Vector3(0, 1.1, 0)))
	b.stamm(0.2, 1.2, 0, 0.2, 0, K.STAMM)
	b.zu()


## Trockenbrunnen: Zisternenrand aus Stein, mit Bohlen abgedeckt, Dächlein, Kurbel und Eimer. Kein Wasser.
static func brunnen(b: K) -> void:
	b.saat("brunnen")
	b.walze(1.2, 1.25, 0.1, 0, 0.05, 0, b.s.stein.darkened(0.16), 8)
	for i in 8:
		var w := TAU * i / 8.0
		b.stein(Vector3(0.72, 0.72, 0.3), cos(w) * 0.82, sin(w) * 0.82, b.ton(b.s.stein, 0.07), -w + PI * 0.5, 0.08)
	# Deckel aus Bohlen: Der Brunnen ist trocken und abgedeckt.
	for i in 5:
		var x := -0.6 + i * 0.3
		var l := 2.0 * sqrt(maxf(0.05, 0.72 * 0.72 - x * x))
		b.kasten(Vector3(0.28, 0.06, l), x, 0.72, 0, b.ton(b.s.planke, 0.07))
	b.kasten(Vector3(1.3, 0.05, 0.1), 0, 0.77, 0.3, b.s.holz)
	b.kasten(Vector3(1.3, 0.05, 0.1), 0, 0.77, -0.3, b.s.holz)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.13, 2.3, 0.13), sx * 1.0, 1.15, 0, b.s.holz)
	b.walze(0.07, 0.07, 2.2, 0, 1.75, 0, K.HOLZ_HELL, 6, Vector3(0, 0, PI * 0.5))
	b.kasten(Vector3(0.05, 0.3, 0.05), 1.15, 1.6, 0, K.EISEN)
	b.kasten(Vector3(0.05, 0.05, 0.25), 1.15, 1.47, 0.1, K.EISEN)
	b.satteldach(2.3, 1.1, 2.3, 0.5, b.s.dach, 0.15, 0.09)
	# Eimer auf dem Rand, Seil zur Welle.
	b.walze(0.16, 0.12, 0.26, 0.45, 0.93, 0.62, K.HOLZ_HELL.lightened(0.06), 7)
	b.walze(0.165, 0.165, 0.04, 0.45, 0.98, 0.62, K.EISEN, 7)
	b.balken(Vector3(0.3, 1.75, 0), Vector3(0.45, 1.08, 0.6), 0.03, K.SEIL)


static func bank(b: K) -> void:
	b.kasten(Vector3(1.7, 0.08, 0.42), 0, 0.46, 0.04, b.s.planke)
	b.kasten(Vector3(1.7, 0.3, 0.07), 0, 0.86, -0.19, b.s.planke.darkened(0.06), Vector3(-0.12, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 0.44, 0.4), sx * 0.7, 0.22, 0.04, b.s.holz)
		b.kasten(Vector3(0.08, 0.6, 0.08), sx * 0.7, 0.74, -0.2, b.s.holz, Vector3(-0.12, 0, 0))


## Pflanzkübel: Holzbottich mit Busch und Blumen in Volksfarbe.
static func pflanzkuebel(b: K) -> void:
	b.walze(0.44, 0.36, 0.5, 0, 0.25, 0, b.s.planke, 8)
	b.walze(0.455, 0.455, 0.06, 0, 0.42, 0, K.EISEN, 8)
	b.walze(0.39, 0.39, 0.04, 0, 0.5, 0, K.ERDE.darkened(0.2), 8)
	b.busch(-0.05, -0.05, 0.3, K.LAUB, 0.42)
	for i in 5:
		var w := TAU * i / 5.0
		b.blume(cos(w) * 0.27, sin(w) * 0.27, b.s.akzent if i % 2 == 0 else K.CREME, 0.26, 0.5)


## Zeichen für ein Ziel, flach am Brett: wald Tanne · fels Brocken · lehm Ziegel · korn Ähre · heide Wolle ·
## wiese (Dorf) Haus.
static func zeichen(b: K, ziel: String, x: float, y: float, z: float) -> void:
	match ziel:
		"wald":
			b.keil(Vector3(0.2, 0.2, 0.03), x, y + 0.02, z, K.TANNE)
			b.kasten(Vector3(0.04, 0.07, 0.03), x, y - 0.1, z, K.STAMM)
		"fels":
			b.kugel(0.09, x, y, z, K.FELS.darkened(0.15), Vector3(1.1, 0.85, 0.3), 5, 2)
			b.kugel(0.035, x + 0.03, y + 0.02, z + 0.02, Color("#a86b4f"), Vector3(1, 1, 0.5), 4, 2)
		"lehm":
			b.kasten(Vector3(0.2, 0.09, 0.03), x, y - 0.05, z, K.ZIEGEL)
			b.kasten(Vector3(0.2, 0.09, 0.03), x + 0.03, y + 0.05, z, K.ZIEGEL.lightened(0.1))
		"korn":
			b.kasten(Vector3(0.025, 0.22, 0.03), x, y - 0.02, z, K.STROH.darkened(0.2))
			b.kugel(0.06, x, y + 0.06, z, K.GOLD, Vector3(0.8, 1.6, 0.3), 5, 2)
		"heide":
			b.kugel(0.095, x, y, z, K.WOLLE, Vector3(1.15, 0.9, 0.3), 6, 2)
		_:
			b.kasten(Vector3(0.17, 0.11, 0.03), x, y - 0.045, z, K.CREME)
			b.keil(Vector3(0.23, 0.11, 0.03), x, y + 0.065, z, b.s.akzent)


## Ein Arm des Wegweisers in Höhe y, um dreh gedreht (0 zeigt nach +X), Zeichen auf beiden Seiten.
static func _arm(b: K, ziel: String, y: float, dreh: float) -> void:
	b.auf(K.at(0, y, 0, Vector3(0, dreh, 0)))
	b.kasten(Vector3(0.8, 0.3, 0.05), 0.42, 0, 0, b.s.planke.lightened(0.08))
	b.keil(Vector3(0.3, 0.2, 0.05), 0.92, 0, 0, b.s.planke.lightened(0.08), Vector3(0, 0, -PI * 0.5))
	zeichen(b, ziel, 0.45, 0, 0.035)
	zeichen(b, ziel, 0.45, 0, -0.035)
	b.zu()


## Wegweiser ohne Text. ziel leer: drei Arme (Wald, Felsland, Dorf); sonst ein Arm nach +X.
static func wegweiser(b: K, ziel := "") -> void:
	b.kasten(Vector3(0.36, 0.14, 0.36), 0, 0.07, 0, b.s.stein.darkened(0.1))
	b.pfosten(0, 0, 2.2, 0.07)
	b.kasten(Vector3(0.18, 0.06, 0.18), 0, 2.22, 0, b.s.akzent)
	if ziel != "":
		_arm(b, ziel, 1.9, 0.0)
		return
	_arm(b, "wald", 1.95, 0.25)
	_arm(b, "fels", 1.6, PI - 0.3)
	_arm(b, "wiese", 1.25, -0.5)
