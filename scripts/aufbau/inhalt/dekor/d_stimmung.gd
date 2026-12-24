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
		"fels":
			# Geröll mit einem Brocken Erz.
			for p in [Vector3(0, 0, 0.42), Vector3(0.55, 0.2, 0.26), Vector3(-0.5, -0.25, 0.3), Vector3(0.2, -0.55, 0.18), Vector3(-0.3, 0.5, 0.16)]:
				b.kugel(p.z, p.x, p.z * 0.5, p.y, b.ton(K.FELS, 0.1), Vector3(1.1, 0.8, 0.95), 5, 2, Vector3(0, b.zufall(0.0, 3.0), 0))
			b.kugel(0.15, 0.2, 0.42, 0.12, Color("#a86b4f"), Vector3(1, 0.7, 1), 5, 2)
		"lehm":
			# Dürrer Busch, zwei Krüge und eine Scherbe.
			for i in 6:
				var w := TAU * i / 6.0
				b.balken(Vector3(-0.3, 0, 0), Vector3(-0.3 + cos(w) * 0.4, b.zufall(0.4, 0.75), sin(w) * 0.4), 0.035, K.STAMM.lightened(0.12))
			b.walze(0.16, 0.2, 0.36, 0.45, 0.18, 0.2, K.LEHM, 7)
			b.walze(0.1, 0.16, 0.1, 0.45, 0.41, 0.2, K.LEHM.darkened(0.1), 7)
			b.walze(0.12, 0.15, 0.26, 0.72, 0.1, -0.15, K.LEHM.lightened(0.08), 7, Vector3(0, 0, 1.2))
			b.kasten(Vector3(0.16, 0.03, 0.12), 0.25, 0.015, -0.4, K.ZIEGEL, Vector3(0, 0.6, 0))
		"korn":
			# Drei Garben, aneinandergelehnt.
			for i in 3:
				var w := TAU * i / 3.0
				b.auf(K.at(cos(w) * 0.3, 0, sin(w) * 0.3, Vector3(sin(w) * -0.22, 0, cos(w) * 0.22)))
				b.walze(0.1, 0.24, 0.7, 0, 0.35, 0, K.STROH, 6)
				b.walze(0.26, 0.1, 0.4, 0, 0.9, 0, K.GOLD.darkened(0.04), 6)
				b.walze(0.12, 0.12, 0.06, 0, 0.68, 0, K.STROH.darkened(0.25), 6)
				b.zu()
		"heide":
			# Heidekraut um einen Findling.
			b.kugel(0.4, 0.1, 0.2, -0.1, K.FELS.lightened(0.15), Vector3(1.2, 0.8, 1), 5, 2)
			for p in [Vector2(-0.5, 0.2), Vector2(0.55, 0.4), Vector2(0.0, 0.6), Vector2(-0.3, -0.55), Vector2(0.7, -0.3)]:
				b.kugel(0.24, p.x, 0.1, p.y, K.LAUB.darkened(0.08), Vector3(1, 0.6, 1), 5, 2)
				b.kugel(0.19, p.x, 0.2, p.y, b.ton(K.HEIDE, 0.08), Vector3(1, 0.7, 1), 5, 2)
		_:
			# Wiese: Grasbüschel, Blumen, ein Stein.
			for i in 4:
				b.gras(b.zufall(-0.6, 0.6), b.zufall(-0.6, 0.6), b.zufall(0.26, 0.4))
			for i in 6:
				b.blume(b.zufall(-0.7, 0.7), b.zufall(-0.7, 0.7), BLUETEN[i % 4], b.zufall(0.2, 0.34))
			b.kugel(0.16, 0.4, 0.06, -0.3, K.FELS.lightened(0.2), Vector3(1.2, 0.7, 1), 5, 2)
