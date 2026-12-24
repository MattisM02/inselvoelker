extends RefCounted
## Aufbau-Inhalt, Dekor: Zäune, Mauern, Tore und Vorräte. Abschnitte sind 4 lang entlang X (wie die Palisade der
## Gebäude) und lassen sich aneinanderreihen. Vorräte: Heu, Holz, Fässer, Kisten, Säcke und die sichtbare
## Lager-Füllung je Rohstoff in drei Stufen.

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

const LANG := 4.0
## Plätze auf der Palette: unten 3 × 2, darauf 2.
const PLAETZE: Array[Vector3] = [
	Vector3(-0.66, 0, -0.36), Vector3(0, 0, 0.36), Vector3(0.66, 0, -0.36), Vector3(-0.66, 0, 0.36), Vector3(0.66, 0, 0.36),
	Vector3(0, 0, -0.36), Vector3(-0.33, 1, 0), Vector3(0.33, 1, 0),
]
const MENGE: Array[int] = [2, 5, 8]


## Zaunpfosten mit dunkler, spitzer Kappe. Endpfosten (fest = true) sind in jedem Abschnitt gleich, damit sich
## aneinandergereihte Abschnitte decken; der mittlere steht leicht schief.
static func _zaunpfosten(b: K, x: float, fest: bool) -> void:
	var h := 1.12 if fest else 1.12 + b.zufall(-0.07, 0.08)
	b.auf(K.at(x, 0, 0, Vector3.ZERO if fest else Vector3(b.zufall(-0.05, 0.05), b.zufall(0.0, 1.5), b.zufall(-0.05, 0.05))))
	b.pfosten(0, 0, h, 0.115)
	b.walze(0.0, 0.1, 0.11, 0, h + 0.055, 0, b.s.holz.darkened(0.12), 5)
	b.zu()


## Riegel: kräftiges Spaltholz, leicht verdreht und nie ganz gerade.
static func _riegel(b: K, l: float, x: float, y: float) -> void:
	b.kasten(Vector3(l, 0.13, 0.075), x, y + b.zufall(-0.03, 0.03), 0.07, b.ton(K.HOLZ_HELL, 0.08), Vector3(b.zufall(-0.1, 0.1), 0, b.zufall(-0.025, 0.025)))


## Holzzaun: drei kräftige Pfosten mit Kappe, zwei Riegel aus Spaltholz, Gras am Fuß.
static func holzzaun(b: K) -> void:
	b.saat("holzzaun")
	for x in [-2.0, 0.0, 2.0]:
		_zaunpfosten(b, x, x != 0.0)
	for sx in [-1.0, 1.0]:
		for y in [0.4, 0.82]:
			_riegel(b, 2.1, sx, y)
	b.gras(-1.8, 0.17, 0.24)
	b.gras(0.22, -0.15, 0.2)


## Gatter im Holzzaun: Durchgang 1,8 breit, zwei Flügel leicht geöffnet, Band in Volksfarbe.
static func zauntor(b: K) -> void:
	b.saat("zauntor")
	for sx in [-1.0, 1.0]:
		_zaunpfosten(b, sx * 2.0, true)
		b.pfosten(sx * 0.95, 0, 1.6, 0.125)
		b.walze(0.0, 0.11, 0.12, sx * 0.95, 1.66, 0, b.s.holz.darkened(0.12), 5)
		b.kasten(Vector3(0.28, 0.1, 0.28), sx * 0.95, 1.42, 0, b.s.akzent)
		for y in [0.4, 0.82]:
			_riegel(b, 1.08, sx * 1.475, y)
		# Flügel: am Torpfosten angeschlagen, nach vorn (+Z) aufgeschwenkt.
		b.auf(K.at(sx * 0.9, 0, 0.06, Vector3(0, sx * 0.5, 0)))
		for y in [0.3, 0.62, 0.94]:
			b.kasten(Vector3(0.86, 0.11, 0.06), -sx * 0.43, y, 0, K.HOLZ_HELL.lightened(0.05))
		b.kasten(Vector3(0.09, 0.88, 0.06), -sx * 0.82, 0.6, 0, b.s.holz)
		b.balken(Vector3(-sx * 0.04, 0.28, 0.035), Vector3(-sx * 0.8, 0.94, 0.035), 0.07, b.s.holz)
		b.zu()


## Feldbegrenzung: niedriger Flechtzaun aus Ruten.
static func flechtzaun(b: K) -> void:
	b.saat("flechtzaun")
	var n := 9
	for k in n:
		b.pfosten(-2.0 + k * LANG / (n - 1.0), 0, 0.78, 0.045, K.STAMM)
	for j in 4:
		for k in n - 1:
			var x := -2.0 + (k + 0.5) * LANG / (n - 1.0)
			var vorn := 1.0 if (j + k) % 2 == 0 else -1.0
			b.kasten(Vector3(LANG / (n - 1.0) * 1.08, 0.12, 0.035), x, 0.14 + j * 0.15, vorn * 0.045, b.ton(K.STROH.darkened(0.22), 0.07))


## Feldbegrenzung: Reihe aus Lesesteinen, große und kleine gemischt, einzelne bemoost, Gras dazwischen.
static func lesesteine(b: K) -> void:
	b.saat("lesesteine")
	var x := -1.95
	while x < 1.75:
		var r := b.zufall(0.2, 0.36)
		var grund: Color = K.FELS.lightened(0.16)
		if b.zufall(0.0, 1.0) < 0.3:
			grund = K.FELS.lightened(0.1).lerp(K.LAUB, 0.35)
		b.kugel(r, x + r, r * 0.42, b.zufall(-0.1, 0.1), b.ton(grund, 0.1), Vector3(1.15, 0.72, 0.95), 5, 3, Vector3(b.zufall(-0.2, 0.2), b.zufall(0.0, 3.0), 0))
		if r > 0.29:
			b.kugel(r * 0.45, x + r * 1.5, r * 0.18, 0.3, b.ton(K.FELS.lightened(0.2), 0.1), Vector3(1.1, 0.7, 1.0), 4, 2, Vector3(0, b.zufall(0.0, 3.0), 0))
		x += r * 1.75
	for k in 4:
		b.gras(-1.6 + k * 1.05, 0.3 if k % 2 == 0 else -0.28, 0.24)


## Trockenmauer: drei Lagen Bruchstein im Verband, Decksteine obenauf.
static func steinmauer(b: K) -> void:
	b.saat("steinmauer")
	for j in 3:
		var n := 5 if j % 2 == 0 else 4
		var start := -2.0 if j % 2 == 0 else -1.6
		var sw := (LANG if j % 2 == 0 else 3.2) / n
		for i in n:
			b.kasten(Vector3(sw * 0.97, 0.34, b.zufall(0.5, 0.58)), start + (i + 0.5) * sw, 0.17 + j * 0.34, 0, b.ton(b.s.stein, 0.09))
		if j % 2 == 1:
			for sx in [-1.0, 1.0]:
				b.kasten(Vector3(0.39, 0.34, 0.52), sx * 1.8, 0.17 + j * 0.34, 0, b.ton(b.s.stein.darkened(0.05), 0.06))
	for i in 4:
		b.kasten(Vector3(0.98, 0.12, 0.66), -1.5 + i, 1.08, 0, b.ton(b.s.stein.darkened(0.12), 0.05))


## Mauerpfeiler für Ecken und Enden, mit Deckplatte und Kopf in Volksfarbe.
static func mauerpfeiler(b: K) -> void:
	b.kasten(Vector3(0.8, 1.5, 0.8), 0, 0.75, 0, b.s.stein.darkened(0.04))
	b.kasten(Vector3(0.9, 0.2, 0.9), 0, 0.1, 0, b.s.stein.darkened(0.14))
	b.kasten(Vector3(0.96, 0.14, 0.96), 0, 1.57, 0, b.s.stein.darkened(0.16))
	b.walze(0.0, 0.5, 0.36, 0, 1.82, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))


## Tor in der Steinmauer: zwei Pfeiler, Sturz mit Giebel, Wappentuch mit Symbol, Durchgang 1,8 breit.
static func mauertor(b: K) -> void:
	b.saat("mauertor")
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.75, 2.5, 0.8), sx * 1.3, 1.25, 0, b.s.stein.darkened(0.04))
		b.kasten(Vector3(0.86, 0.2, 0.9), sx * 1.3, 0.1, 0, b.s.stein.darkened(0.14))
		b.kasten(Vector3(0.36, 1.1, 0.56), sx * 1.84, 0.55, 0, b.ton(b.s.stein, 0.06))
	b.kasten(Vector3(3.6, 0.36, 0.9), 0, 2.68, 0, b.s.holz)
	b.keil(Vector3(3.9, 0.7, 1.0), 0, 3.21, 0, b.s.dach)
	b.kasten(Vector3(0.7, 0.8, 0.05), 0, 2.12, 0.47, b.s.akzent)
	b.symbol(0, 2.16, 0.51, 0.4, K.CREME)


static func heuhaufen(b: K) -> void:
	b.kugel(1.0, 0, 0.55, 0, K.STROH, Vector3(1, 0.85, 1), 7, 3)
	b.kugel(0.62, 0.05, 1.25, 0, K.STROH.lightened(0.08), Vector3(1, 0.9, 1), 6, 3)
	b.walze(0.0, 0.2, 0.34, 0.05, 1.86, 0, K.STROH.darkened(0.1), 5)
	# Heugabel lehnt daran.
	b.balken(Vector3(1.05, 0, 0.5), Vector3(0.55, 1.55, 0.25), 0.05, K.HOLZ_HELL)
	for dz in [-0.08, 0.0, 0.08]:
		b.balken(Vector3(0.55, 1.55, 0.25 + dz), Vector3(0.44, 1.86, 0.2 + dz * 1.4), 0.03, K.EISEN)


## Holzstapel: Scheite zwischen zwei Stützen, Schnittflächen nach vorn.
static func holzstapel(b: K, lagen := 3) -> void:
	b.saat("holzstapel")
	for sx in [-1.0, 1.0]:
		b.pfosten(sx * 0.98, 0, 0.5 + lagen * 0.3, 0.06)
	for j in lagen:
		var n := 5 - (j % 2)
		for i in n:
			b.stamm(0.16, 1.5 + b.zufall(-0.08, 0.08), (i - (n - 1) * 0.5) * 0.36, 0.17 + j * 0.3, 0, b.ton(K.STAMM, 0.08), true)


static func faesser(b: K) -> void:
	b.fass(-0.42, 0.05)
	b.fass(0.4, -0.12, 0.34, 0.86)
	b.fass(0.02, 0.66, 0.3, 0.74)
	b.auf(K.at(0.0, 0.8, -0.05, Vector3(0, 0.5, 0)))
	b.fass(0, 0, 0.3, 0.72)
	b.zu()


static func kisten(b: K) -> void:
	b.kiste(-0.4, 0.0, 0.7)
	b.kiste(0.42, -0.1, 0.62, 0.0, 0.2)
	b.kiste(0.1, 0.68, 0.56, 0.0, -0.3)
	b.kiste(-0.3, 0.02, 0.52, 0.7, 0.4)


static func sackstapel(b: K) -> void:
	for p in [Vector2(-0.4, 0.0), Vector2(0.36, -0.1), Vector2(0.0, 0.56)]:
		b.sack(p.x, p.y)
	b.sack(0.0, 0.12, 0.6)
	# Ein Sack liegt offen davor: Korn schaut heraus.
	b.kugel(0.32, 0.78, 0.2, 0.45, Color("#d8c9a2"), Vector3(1.25, 0.6, 0.9), 5, 3)
	b.walze(0.17, 0.2, 0.06, 1.12, 0.22, 0.45, K.STROH, 6, Vector3(0, 0, -PI * 0.42))


## Sichtbare Lager-Füllung: ware holz, lehm, getreide, wolle oder erz; stufe 1 (wenig) bis 3 (voll).
static func lager(b: K, ware: String, stufe: int) -> void:
	b.saat("lager" + ware)
	# Palette aus Bohlen.
	for sz in [-0.5, 0.0, 0.5]:
		b.kasten(Vector3(2.1, 0.08, 0.12), 0, 0.04, sz, b.s.holz)
	for i in 6:
		b.kasten(Vector3(0.3, 0.05, 1.4), -0.875 + i * 0.35, 0.105, 0, b.ton(b.s.planke, 0.06))
	var n: int = MENGE[clampi(stufe, 1, 3) - 1]
	for i in n:
		var p := PLAETZE[i]
		match ware:
			"holz":
				var y := 0.13 + p.y * 0.56
				for j in 3:
					var col := b.ton(K.STAMM, 0.08)
					var lx: float = p.x + (j - 1) * 0.2
					var ly: float = y + (0.14 if j != 1 else 0.38)
					b.walze(0.14, 0.14, 0.62, lx, ly, p.z, col, 5, Vector3(PI * 0.5, 0, 0))
					b.kasten(Vector3(0.17, 0.17, 0.02), lx, ly, p.z + 0.315, col.lightened(0.38), Vector3(0, 0, PI * 0.25))
			"lehm":
				# Ziegel in ordentlichen Stößen.
				var y := 0.13 + p.y * 0.48
				for j in 3:
					for sx in [-0.14, 0.14]:
						b.kasten(Vector3(0.26, 0.14, 0.5), p.x + sx, y + 0.07 + j * 0.16, p.z, b.ton(K.ZIEGEL, 0.08), Vector3(0, PI * 0.5 * (j % 2), 0))
			"getreide":
				b.auf(K.at(p.x, 0.13 + p.y * 0.62, p.z, Vector3.ZERO, Vector3(0.86, 0.86, 0.86)))
				b.sack(0, 0)
				b.kasten(Vector3(0.36, 0.05, 0.05), 0, 0.62, 0, K.STROH.darkened(0.15))
				b.zu()
			"wolle":
				var y := 0.13 + p.y * 0.5
				b.kugel(0.3, p.x, y + 0.26, p.z, K.WOLLE, Vector3(1.0, 0.85, 1.1), 6, 3)
				b.kasten(Vector3(0.62, 0.05, 0.06), p.x, y + 0.3, p.z, b.s.akzent)
				b.kasten(Vector3(0.06, 0.05, 0.68), p.x, y + 0.3, p.z, b.s.akzent)
			_:
				# Erz: offene Kiste mit dunklen Brocken, einige mit rostroter Ader.
				var y := 0.13 + p.y * 0.5
				b.kasten(Vector3(0.56, 0.4, 0.56), p.x, y + 0.2, p.z, K.HOLZ_HELL.darkened(0.06))
				b.kasten(Vector3(0.6, 0.07, 0.6), p.x, y + 0.2, p.z, K.EISEN)
				for j in 3:
					var w := TAU * j / 3.0 + i
					b.kugel(0.16, p.x + cos(w) * 0.12, y + 0.44, p.z + sin(w) * 0.12, K.FELS.darkened(0.25) if j > 0 else Color("#a86b4f"), Vector3(1, 0.8, 1), 5, 2, Vector3(0, w, 0))
