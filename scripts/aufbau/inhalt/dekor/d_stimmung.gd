extends RefCounted
## Aufbau-Inhalt, Dekor: Stimmung. Blumenbeet, Laub, Vogelscheuche und je Landschaft ein kleines Beiwerk
## (wiese, wald, fels, lehm, korn, heide), das man lose verstreut.

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

const BLUETEN: Array[Color] = [Color("#f2e6c4"), Color("#f0d27a"), Color("#e9b0b8"), Color("#c9b6dc")]
const HERBST: Array[Color] = [Color("#c98a4a"), Color("#d9a95a"), Color("#b9684d"), Color("#a9853e")]


## Blumenbeet, 2 × 1: Steinkante, dunkle Erde, Blumen in Volksfarbe und Pastell.
static func blumenbeet(b: K) -> void:
	b.saat("blumenbeet")
	b.kasten(Vector3(1.9, 0.12, 0.9), 0, 0.06, 0, K.ERDE.darkened(0.22))
	for i in 5:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(0.36, 0.17, 0.14), -0.8 + i * 0.4, sz * 0.5, b.ton(K.STEIN, 0.08))
	for sx in [-1.0, 1.0]:
		for j in 2:
			b.stein(Vector3(0.14, 0.17, 0.4), sx * 1.0, -0.22 + j * 0.44, b.ton(K.STEIN, 0.08))
	for i in 12:
		var col: Color = b.s.akzent if i % 3 == 0 else BLUETEN[i % 4]
		b.blume(-0.78 + (i % 6) * 0.31 + b.zufall(-0.05, 0.05), -0.2 + (i / 6) * 0.4 + b.zufall(-0.06, 0.06), col, b.zufall(0.24, 0.36), 0.12)
	b.busch(0.0, 0.0, 0.16, K.LAUB, 0.1)


## Laubhaufen in Herbsttönen mit ein paar losen Blättern.
static func laubhaufen(b: K) -> void:
	b.saat("laub")
	b.kugel(0.7, 0, 0.12, 0, HERBST[0], Vector3(1, 0.5, 1), 7, 3)
	b.kugel(0.45, 0.3, 0.3, 0.15, HERBST[1], Vector3(1, 0.55, 1), 6, 3)
	b.kugel(0.38, -0.3, 0.27, -0.12, HERBST[2], Vector3(1, 0.55, 1), 6, 3)
	for i in 9:
		var w := b.zufall(0.0, TAU)
		var r := b.zufall(0.75, 1.15)
		b.kasten(Vector3(0.14, 0.02, 0.1), cos(w) * r, 0.012, sin(w) * r, HERBST[i % 4], Vector3(0, w, 0))


## Vogelscheuche: Kreuz aus Stangen, verblichener Kittel in Volksfarbe, Sackkopf, Strohhut.
static func vogelscheuche(b: K) -> void:
	b.pfosten(0, 0, 1.9, 0.06, K.HOLZ_HELL)
	b.kasten(Vector3(1.5, 0.07, 0.07), 0, 1.45, 0, K.HOLZ_HELL)
	var kittel: Color = (b.s.akzent as Color).lerp(K.CREME, 0.4)
	b.walze(0.2, 0.36, 0.85, 0, 1.12, 0, kittel, 6)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.5, 0.2, 0.16), sx * 0.42, 1.45, 0, kittel.darkened(0.06))
		b.kugel(0.09, sx * 0.76, 1.44, 0, K.STROH, Vector3(1.3, 0.9, 0.9), 5, 2)
	b.kugel(0.2, 0, 1.78, 0, Color("#d8c9a2"), Vector3.ONE, 6, 3)
	b.walze(0.36, 0.36, 0.04, 0, 1.93, 0, K.STROH, 8)
	b.walze(0.0, 0.2, 0.26, 0, 2.07, 0, K.STROH.darkened(0.08), 6)
	b.kasten(Vector3(0.3, 0.05, 0.05), 0, 1.6, 0.14, b.s.akzent)


## Hackklotz: Klotz mit eingeschlagener Axt, ringsum gespaltene Scheite und helle Späne.
static func hackklotz(b: K) -> void:
	b.saat("hackklotz")
	b.walze(0.33, 0.4, 0.5, 0, 0.25, 0, K.STAMM, 8)
	b.walze(0.3, 0.3, 0.03, 0, 0.51, 0, K.STAMM.lightened(0.38), 8)
	for i in 4:
		var w := TAU * i / 4.0 + 0.4
		b.keil(Vector3(0.22, 0.2, 0.16), cos(w) * 0.42, 0.1, sin(w) * 0.42, K.STAMM.darkened(0.08), Vector3(0, -w + PI * 0.5, 0))
	b.balken(Vector3(0.04, 0.56, 0.0), Vector3(0.52, 1.12, 0.12), 0.05, K.HOLZ_HELL)
	b.kasten(Vector3(0.08, 0.22, 0.26), 0.07, 0.62, 0.0, K.EISEN, Vector3(0, 0.2, -0.72))
	b.kasten(Vector3(0.03, 0.06, 0.26), 0.0, 0.54, -0.02, K.EISEN.lightened(0.3), Vector3(0, 0.2, -0.72))
	for i in 6:
		var w := b.zufall(0.0, TAU)
		var r := b.zufall(0.62, 0.95)
		var hell: Color = b.ton(K.STAMM.lightened(0.36), 0.06)
		b.kasten(Vector3(0.42, 0.11, 0.13), cos(w) * r, 0.06 + (0.11 if i == 5 else 0.0), sin(w) * r, hell, Vector3(0, b.zufall(0.0, PI), b.zufall(-0.08, 0.08)))
		b.kasten(Vector3(0.42, 0.03, 0.14), cos(w) * r, 0.015, sin(w) * r, K.STAMM, Vector3(0, b.zufall(0.0, PI), 0))
	for i in 8:
		var w := b.zufall(0.0, TAU)
		var r := b.zufall(0.45, 1.05)
		b.kasten(Vector3(0.09, 0.015, 0.04), cos(w) * r, 0.01, sin(w) * r, K.STAMM.lightened(0.5), Vector3(0, w * 2.0, 0))


## Schubkarre mit Heu: Brettermulde, ein Rad vorn, zwei Holme und zwei Stützen. Blick nach +X.
static func schubkarre(b: K) -> void:
	b.saat("schubkarre")
	b.auf(K.at(0, 0, 0, Vector3(0, 0, 0.1)))
	b.kasten(Vector3(0.95, 0.06, 0.62), 0.0, 0.42, 0, b.s.holz)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(0.98, 0.26, 0.05), 0.0, 0.56, sz * 0.31, b.ton(K.HOLZ_HELL, 0.06), Vector3(sz * -0.18, 0, 0))
		b.balken(Vector3(0.5, 0.36, sz * 0.2), Vector3(-1.05, 0.5, sz * 0.36), 0.05, K.HOLZ_HELL.darkened(0.1))
		b.balken(Vector3(-0.32, 0.4, sz * 0.27), Vector3(-0.4, 0.0, sz * 0.3), 0.05, K.HOLZ_HELL.darkened(0.14))
	b.kasten(Vector3(0.05, 0.3, 0.6), 0.48, 0.56, 0, b.ton(K.HOLZ_HELL, 0.06), Vector3(0, 0, -0.25))
	b.kasten(Vector3(0.05, 0.24, 0.6), -0.47, 0.55, 0, b.ton(K.HOLZ_HELL, 0.06))
	b.kugel(0.36, 0.0, 0.66, 0, K.STROH, Vector3(1.15, 0.6, 0.78), 7, 3)
	b.kugel(0.24, 0.2, 0.8, 0.05, K.STROH.lightened(0.08), Vector3(1.1, 0.6, 0.9), 6, 3)
	b.zu()
	b.walze(0.24, 0.24, 0.07, 0.72, 0.24, 0, K.HOLZ_HELL.darkened(0.18), 9, Vector3(PI * 0.5, 0, 0))
	b.walze(0.06, 0.06, 0.2, 0.72, 0.24, 0, K.EISEN, 6, Vector3(PI * 0.5, 0, 0))
	for sz in [-1.0, 1.0]:
		b.balken(Vector3(0.72, 0.24, sz * 0.09), Vector3(0.38, 0.46, sz * 0.2), 0.045, K.HOLZ_HELL.darkened(0.1))
	for i in 5:
		b.kasten(Vector3(0.16, 0.012, 0.03), b.zufall(-0.5, 0.5), 0.008, b.zufall(0.45, 0.7) * (1.0 if i % 2 == 0 else -1.0), K.STROH, Vector3(0, b.zufall(0.0, PI), 0))


## Bienenstand: drei geflochtene Strohkörbe auf einer Bank unter einem kleinen Bretterdach in Volksfarbe.
static func bienenstand(b: K) -> void:
	b.saat("bienenstand")
	b.kasten(Vector3(1.9, 0.07, 0.6), 0, 0.5, 0, b.s.holz)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.pfosten(sx * 0.82, sz * 0.22, 0.5, 0.06)
		b.pfosten(sx * 0.9, -0.26, 1.55, 0.06)
	for i in 3:
		var x := -0.6 + i * 0.6
		var stroh: Color = b.ton(K.STROH, 0.06)
		b.walze(0.2, 0.23, 0.16, x, 0.615, 0.02, stroh.darkened(0.06), 8)
		b.walze(0.16, 0.2, 0.15, x, 0.77, 0.02, stroh, 8)
		b.walze(0.09, 0.16, 0.13, x, 0.91, 0.02, stroh.lightened(0.05), 8)
		b.kugel(0.09, x, 0.97, 0.02, stroh.lightened(0.1), Vector3(1, 0.6, 1), 6, 2)
		b.kasten(Vector3(0.1, 0.05, 0.03), x, 0.59, 0.245, K.DUNKEL)
	b.kasten(Vector3(2.1, 0.05, 0.85), 0, 1.5, 0.08, b.s.akzent, Vector3(0.28, 0, 0))
	b.kasten(Vector3(2.14, 0.04, 0.1), 0, 1.4, 0.5, (b.s.akzent as Color).darkened(0.14), Vector3(0.28, 0, 0))
	for i in 4:
		b.blume(-0.9 + i * 0.6 + b.zufall(-0.08, 0.08), 0.62 + b.zufall(-0.06, 0.06), BLUETEN[i % 4], b.zufall(0.22, 0.32))


## Steinmann: aufgeschichtete flache Steine als Wegzeichen, oben ein Stein mit Band in Volksfarbe.
static func steinmann(b: K) -> void:
	b.saat("steinmann")
	var y := 0.0
	for i in 6:
		var r := lerpf(0.4, 0.13, i / 5.0)
		var h := r * 0.62
		b.kugel(r, b.zufall(-0.04, 0.04), y + h * 0.5, b.zufall(-0.04, 0.04), b.ton(K.FELS.lightened(0.12), 0.09), Vector3(1.15, 0.42, 1.0), 7, 3, Vector3(b.zufall(-0.07, 0.07), b.zufall(0.0, TAU), 0))
		y += h * 0.62
	b.walze(0.14, 0.15, 0.05, 0, y - 0.12, 0, b.s.akzent, 7)
	for i in 5:
		var w := TAU * i / 5.0 + 0.3
		b.kugel(b.zufall(0.08, 0.14), cos(w) * 0.55, 0.04, sin(w) * 0.5, b.ton(K.FELS, 0.1), Vector3(1.2, 0.6, 1.0), 5, 2, Vector3(0, w, 0))
	b.gras(0.42, 0.25, 0.3)
	b.gras(-0.4, -0.3, 0.26)


## Futterraufe: Trog auf Kreuzbeinen, mit Heu gefüllt, ein Büschel hängt über den Rand.
static func futterraufe(b: K) -> void:
	b.saat("futterraufe")
	for sx in [-1.0, 1.0]:
		b.balken(Vector3(sx * 0.75, 0.0, -0.3), Vector3(sx * 0.75, 0.62, 0.26), 0.07, K.HOLZ_HELL.darkened(0.12))
		b.balken(Vector3(sx * 0.75, 0.0, 0.3), Vector3(sx * 0.75, 0.62, -0.26), 0.07, K.HOLZ_HELL.darkened(0.12))
	b.kasten(Vector3(1.8, 0.06, 0.34), 0, 0.4, 0, b.s.holz)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(1.8, 0.3, 0.05), 0, 0.56, sz * 0.24, b.ton(K.HOLZ_HELL, 0.06), Vector3(sz * -0.3, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.05, 0.28, 0.44), sx * 0.9, 0.56, 0, K.HOLZ_HELL.darkened(0.06))
	for i in 4:
		b.kugel(0.24, -0.6 + i * 0.4, 0.62 + (i % 2) * 0.04, b.zufall(-0.03, 0.03), b.ton(K.STROH, 0.07), Vector3(1.1, 0.6, 1.0), 6, 3, Vector3(0, i * 1.3, 0))
	b.kugel(0.15, 0.3, 0.52, 0.32, K.STROH.lightened(0.06), Vector3(1.0, 1.1, 0.6), 5, 2)
	for i in 5:
		b.kasten(Vector3(0.18, 0.012, 0.03), b.zufall(-0.8, 0.8), 0.008, b.zufall(0.4, 0.62), K.STROH, Vector3(0, b.zufall(0.0, PI), 0))


## Kürbisbeet: dunkle Erde, vier Kürbisse in warmen Tönen, Ranken und breite Blätter.
static func kuerbisbeet(b: K) -> void:
	b.saat("kuerbisbeet")
	b.kasten(Vector3(2.0, 0.1, 1.4), 0, 0.05, 0, K.ERDE.darkened(0.2))
	for i in 3:
		b.kasten(Vector3(1.9, 0.06, 0.22), 0, 0.11, -0.46 + i * 0.46, K.ERDE.darkened(0.12))
	var orte: Array = [Vector3(-0.6, 0.3, 0.3), Vector3(0.1, -0.3, 0.24), Vector3(0.62, 0.32, 0.2), Vector3(-0.25, -0.42, 0.15)]
	var farben: Array = [Color("#d99a5a"), Color("#e0b06a"), Color("#c9824e"), Color("#cfc27a")]
	for i in orte.size():
		var o: Vector3 = orte[i]
		b.kugel(o.z, o.x, 0.12 + o.z * 0.62, o.y, farben[i], Vector3(1.0, 0.72, 1.0), 8, 4, Vector3(0, i * 0.9, 0))
		b.kasten(Vector3(0.04, 0.1, 0.04), o.x, 0.12 + o.z * 1.32, o.y, K.TANNE, Vector3(0.2, i, 0.15))
		b.balken(Vector3(o.x, 0.13, o.y), Vector3(o.x + cos(i * 1.7) * 0.5, 0.13, o.y + sin(i * 1.7) * 0.45), 0.03, K.TANNE.lightened(0.1))
	for i in 9:
		var x := b.zufall(-0.85, 0.85)
		var z := b.zufall(-0.58, 0.58)
		b.kugel(b.zufall(0.12, 0.17), x, 0.15, z, b.ton(K.LAUB, 0.08), Vector3(1.0, 0.16, 0.8), 6, 2, Vector3(b.zufall(-0.25, 0.25), b.zufall(0.0, TAU), 0))


## Beiwerk je Landschaft.
static func biom(b: K, landschaft: String) -> void:
	b.saat("biom" + landschaft)
	match landschaft:
		"wald":
			# Baumstumpf mit Pilzen und Farn.
			b.walze(0.3, 0.38, 0.4, 0, 0.2, 0, K.STAMM, 7)
			b.walze(0.26, 0.26, 0.03, 0, 0.41, 0, K.STAMM.lightened(0.35), 7)
			for p in [Vector2(0.5, 0.2), Vector2(0.62, -0.05), Vector2(-0.45, 0.35)]:
				b.walze(0.035, 0.045, 0.16, p.x, 0.08, p.y, K.CREME, 5)
				b.walze(0.02, 0.11, 0.08, p.x, 0.19, p.y, Color("#b9684d"), 6)
			for i in 5:
				var w := TAU * i / 5.0
				b.keil(Vector3(0.2, 0.55, 0.03), -0.55 + cos(w) * 0.16, 0.2, -0.45 + sin(w) * 0.16, K.TANNE.lightened(0.08 * (i % 2)), Vector3(0.5, w, 0))
			# Wurzelanläufe, Moospolster auf dem Schnitt, ein abgebrochener Ast und ein bemooster Stein.
			for i in 4:
				var w := TAU * i / 4.0 + 0.5
				b.keil(Vector3(0.2, 0.2, 0.14), cos(w) * 0.4, 0.1, sin(w) * 0.4, K.STAMM.darkened(0.1), Vector3(0, -w + PI * 0.5, 0))
			b.kugel(0.14, -0.1, 0.42, 0.08, K.LAUB.darkened(0.12), Vector3(1.2, 0.35, 1.0), 6, 2)
			b.balken(Vector3(0.25, 0.05, -0.6), Vector3(0.85, 0.09, -0.35), 0.06, K.STAMM.darkened(0.12))
			b.balken(Vector3(0.6, 0.07, -0.45), Vector3(0.72, 0.2, -0.7), 0.035, K.STAMM.darkened(0.12))
			b.kugel(0.17, -0.2, 0.08, 0.7, K.FELS, Vector3(1.2, 0.7, 1.0), 6, 3)
			b.kugel(0.12, -0.22, 0.17, 0.7, K.LAUB.darkened(0.12), Vector3(1.2, 0.3, 1.0), 5, 2)
		"fels":
			# Geröll mit einem Brocken Erz.
			for p in [Vector3(0, 0, 0.42), Vector3(0.55, 0.2, 0.26), Vector3(-0.5, -0.25, 0.3), Vector3(0.2, -0.55, 0.18), Vector3(-0.3, 0.5, 0.16)]:
				b.kugel(p.z, p.x, p.z * 0.5, p.y, b.ton(K.FELS, 0.1), Vector3(1.1, 0.8, 0.95), 5, 2, Vector3(0, b.zufall(0.0, 3.0), 0))
			b.kugel(0.15, 0.2, 0.42, 0.12, Color("#a86b4f"), Vector3(1, 0.7, 1), 5, 2)
			# Kiesel, eine flache Platte und karges Gras in den Fugen.
			for i in 6:
				var w := TAU * i / 6.0 + 0.7
				b.kugel(b.zufall(0.05, 0.09), cos(w) * b.zufall(0.7, 0.95), 0.03, sin(w) * b.zufall(0.7, 0.95), b.ton(K.FELS.lightened(0.1), 0.1), Vector3(1.2, 0.6, 1.0), 5, 2)
			b.kugel(0.3, -0.75, 0.05, 0.3, K.FELS.lightened(0.14), Vector3(1.2, 0.25, 0.9), 6, 2, Vector3(0, 0.6, 0))
			b.gras(0.42, 0.55, 0.24, Color("#9aa46c"))
			b.gras(-0.25, -0.62, 0.2, Color("#9aa46c"))
		"lehm":
			# Dürrer Busch, zwei Krüge und eine Scherbe.
			for i in 6:
				var w := TAU * i / 6.0
				b.balken(Vector3(-0.3, 0, 0), Vector3(-0.3 + cos(w) * 0.4, b.zufall(0.4, 0.75), sin(w) * 0.4), 0.035, K.STAMM.lightened(0.12))
			b.walze(0.16, 0.2, 0.36, 0.45, 0.18, 0.2, K.LEHM, 7)
			b.walze(0.1, 0.16, 0.1, 0.45, 0.41, 0.2, K.LEHM.darkened(0.1), 7)
			b.walze(0.12, 0.15, 0.26, 0.72, 0.1, -0.15, K.LEHM.lightened(0.08), 7, Vector3(0, 0, 1.2))
			b.kasten(Vector3(0.16, 0.03, 0.12), 0.25, 0.015, -0.4, K.ZIEGEL, Vector3(0, 0.6, 0))
			# Rissige Lehmschollen, noch zwei Scherben und ein Lehmklumpen.
			for i in 5:
				var w := TAU * i / 5.0 + 0.2
				b.kasten(Vector3(b.zufall(0.26, 0.4), 0.025, b.zufall(0.2, 0.3)), cos(w) * 0.62, 0.012, sin(w) * 0.6, b.ton(K.LEHM.darkened(0.08), 0.07), Vector3(0, w * 1.7, 0))
			b.kasten(Vector3(0.1, 0.03, 0.09), 0.6, 0.02, 0.55, K.LEHM.lightened(0.1), Vector3(0.2, 1.1, 0))
			b.kasten(Vector3(0.12, 0.03, 0.07), 0.05, 0.02, 0.62, K.ZIEGEL.lightened(0.06), Vector3(0, 2.0, 0.2))
			b.kugel(0.13, -0.7, 0.07, -0.25, K.LEHM.darkened(0.12), Vector3(1.2, 0.7, 1.0), 5, 2)
		"korn":
			# Drei Garben, aneinandergelehnt.
			for i in 3:
				var w := TAU * i / 3.0
				b.auf(K.at(cos(w) * 0.3, 0, sin(w) * 0.3, Vector3(sin(w) * -0.22, 0, cos(w) * 0.22)))
				b.walze(0.1, 0.24, 0.7, 0, 0.35, 0, K.STROH, 6)
				b.walze(0.26, 0.1, 0.4, 0, 0.9, 0, K.GOLD.darkened(0.04), 6)
				b.walze(0.12, 0.12, 0.06, 0, 0.68, 0, K.STROH.darkened(0.25), 6)
				b.zu()
			# Liegengebliebene Halme, Stoppeln und zwei Mohnblumen am Rand.
			for i in 7:
				b.kasten(Vector3(0.3, 0.015, 0.03), b.zufall(-0.8, 0.8), 0.01, b.zufall(-0.8, 0.8), b.ton(K.STROH, 0.08), Vector3(0, b.zufall(0.0, PI), 0))
			for i in 8:
				var w := TAU * i / 8.0
				b.kasten(Vector3(0.03, 0.1, 0.03), cos(w) * 0.78, 0.05, sin(w) * 0.74, K.STROH.darkened(0.1))
			b.blume(0.72, 0.42, Color("#c4685a"), 0.34)
			b.blume(-0.66, 0.55, Color("#c4685a"), 0.28)
		"heide":
			# Heidekraut um einen Findling.
			b.kugel(0.4, 0.1, 0.2, -0.1, K.FELS.lightened(0.15), Vector3(1.2, 0.8, 1), 5, 2)
			for p in [Vector2(-0.5, 0.2), Vector2(0.55, 0.4), Vector2(0.0, 0.6), Vector2(-0.3, -0.55), Vector2(0.7, -0.3)]:
				b.kugel(0.24, p.x, 0.1, p.y, K.LAUB.darkened(0.08), Vector3(1, 0.6, 1), 5, 2)
				b.kugel(0.19, p.x, 0.2, p.y, b.ton(K.HEIDE, 0.08), Vector3(1, 0.7, 1), 5, 2)
				# Blütenkerzen auf jedem Polster.
				for i in 4:
					var w: float = TAU * i / 4.0 + float(p.x) * 3.0
					b.walze(0.0, 0.035, b.zufall(0.14, 0.22), p.x + cos(w) * 0.12, 0.36, p.y + sin(w) * 0.12, b.ton(K.HEIDE.lightened(0.12), 0.08), 4, Vector3(cos(w) * 0.2, 0, sin(w) * -0.2))
			b.kugel(0.13, 0.12, 0.42, -0.12, K.LAUB.darkened(0.1), Vector3(1.3, 0.3, 1.0), 5, 2)
			b.gras(-0.75, -0.2, 0.28, Color("#a3a06c"))
		_:
			# Wiese: Grasbüschel, Blumen, ein Stein.
			for i in 4:
				b.gras(b.zufall(-0.6, 0.6), b.zufall(-0.6, 0.6), b.zufall(0.26, 0.4))
			for i in 6:
				b.blume(b.zufall(-0.7, 0.7), b.zufall(-0.7, 0.7), BLUETEN[i % 4], b.zufall(0.2, 0.34))
			b.kugel(0.16, 0.4, 0.06, -0.3, K.FELS.lightened(0.2), Vector3(1.2, 0.7, 1), 5, 2)
			# Kleepolster, noch ein paar Blüten und ein Maulwurfshügel.
			for i in 3:
				b.kugel(b.zufall(0.16, 0.22), b.zufall(-0.6, 0.6), 0.03, b.zufall(-0.6, 0.6), b.ton(K.LAUB.lightened(0.06), 0.06), Vector3(1.2, 0.22, 1.0), 6, 2)
			for i in 4:
				b.blume(b.zufall(-0.75, 0.75), b.zufall(-0.75, 0.75), BLUETEN[(i + 2) % 4], b.zufall(0.16, 0.26))
			b.kugel(0.2, -0.55, 0.03, 0.5, K.ERDE, Vector3(1.0, 0.55, 1.0), 6, 2)
