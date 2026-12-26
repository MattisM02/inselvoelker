extends RefCounted
## Aufbau-Inhalt, Dekor: Prunk und Fest. Standbild, Denkmal, Säule, Ehrenbogen, Fahnen, Girlande, Festbaum –
## Schmuck für ein Dorf, das es zu etwas gebracht hat. Alles Kategorie "deko", Stufe 2–5. Abschnitte (Girlande,
## Fahnenreihe, Festläufer, Ehrenbogen: 4 lang) laufen entlang X. Bringt seine Einträge selbst mit (arten()).

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

const BRONZE := Color("#b08a52")
const ROSE := Color("#d98a8f")

## Typ -> Name, Radius am Boden, Stufe des Rathauses (1–5); „lang“ = Länge eines Abschnitts entlang X.
const ARTEN := {
	"girlande": {"name": "Girlande", "r": 2.0, "lang": 4.0, "stufe": 2},  # i18n: aus
	"festbaum": {"name": "Festbaum", "r": 1.1, "stufe": 2},  # i18n: aus
	"festlaeufer": {"name": "Festläufer", "r": 2.0, "lang": 4.0, "stufe": 3},  # i18n: aus
	"fahnenreihe": {"name": "Fahnenreihe", "r": 2.0, "lang": 4.0, "stufe": 3},  # i18n: aus
	"prunkfahne": {"name": "Prunkfahne", "r": 2.0, "stufe": 3},  # i18n: aus
	"wappenschild": {"name": "Wappenschild", "r": 0.9, "stufe": 3},  # i18n: aus
	"sonnenuhr": {"name": "Sonnenuhr", "r": 0.8, "stufe": 3},  # i18n: aus
	"ziersaeule": {"name": "Ziersäule", "r": 0.7, "stufe": 3},  # i18n: aus
	"glockenstuhl": {"name": "Glockenstuhl", "r": 1.1, "stufe": 3},  # i18n: aus
	"denkmalsockel": {"name": "Denkmalsockel", "r": 1.0, "stufe": 3},  # i18n: aus
	"kandelaber": {"name": "Kandelaber", "r": 0.8, "stufe": 4},  # i18n: aus
	"blumenschale": {"name": "Blumenschale", "r": 1.2, "stufe": 4},  # i18n: aus
	"standbild": {"name": "Standbild", "r": 1.0, "stufe": 4},  # i18n: aus
	"denkmal": {"name": "Denkmal", "r": 1.2, "stufe": 5},  # i18n: aus
	"ehrenbogen": {"name": "Ehrenbogen", "r": 2.0, "lang": 4.0, "stufe": 5},  # i18n: aus
}

## Lichtpunkte (wie dekor.gd, LICHT).
const LICHT := {
	"kandelaber": {"pos": Vector3(0, 2.95, 0), "farbe": Color("#ffd9a0"), "energie": 1.7, "weite": 9.0},
}


static func arten() -> Dictionary:
	var out := {}
	for typ in ARTEN:
		var e: Dictionary = (ARTEN[typ] as Dictionary).duplicate()
		e["gruppe"] = "prunk"
		e["kategorie"] = "deko"
		out[typ] = e
	return out


static func bau(b: K, typ: String) -> void:
	b.saat(typ)
	match typ:
		"girlande":
			girlande(b)
		"festbaum":
			festbaum(b)
		"festlaeufer":
			festlaeufer(b)
		"fahnenreihe":
			fahnenreihe(b)
		"prunkfahne":
			prunkfahne(b)
		"wappenschild":
			wappenschild(b)
		"sonnenuhr":
			sonnenuhr(b)
		"ziersaeule":
			ziersaeule(b)
		"glockenstuhl":
			glockenstuhl(b)
		"denkmalsockel":
			denkmalsockel(b)
		"kandelaber":
			kandelaber(b)
		"blumenschale":
			blumenschale(b)
		"standbild":
			standbild(b)
		"denkmal":
			denkmal(b)
		"ehrenbogen":
			ehrenbogen(b)


static func _bluete(b: K, x: float, y: float, z: float, col: Color, g := 0.075) -> void:
	b.kugel(g, x, y, z, col, Vector3(1, 0.8, 1), 5, 2)


## Stufensockel: zwei Stufen, Block, Gesims. Gibt die Oberkante zurück.
static func _sockel(b: K, breit: float, hoch: float) -> float:
	b.kasten(Vector3(breit * 1.75, 0.16, breit * 1.75), 0, 0.08, 0, b.s.stein.darkened(0.18))
	b.kasten(Vector3(breit * 1.35, 0.16, breit * 1.35), 0, 0.24, 0, b.s.stein.darkened(0.1))
	b.kasten(Vector3(breit, hoch, breit), 0, 0.32 + hoch * 0.5, 0, b.s.stein)
	b.kasten(Vector3(breit * 1.14, 0.1, breit * 1.14), 0, 0.37 + hoch, 0, b.s.stein.darkened(0.12))
	return 0.42 + hoch


## Girlande, 4 lang: zwei geschmückte Stangen, dazwischen ein durchhängendes Laubgewinde mit Blüten.
static func girlande(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.pfosten(sx * 1.93, 0, 2.6, 0.065, K.CREME.darkened(0.06))
		for k in 3:
			b.walze(0.066, 0.066, 0.1, sx * 1.93, 0.6 + k * 0.7, 0, b.s.akzent, 5)
		b.kugel(0.1, sx * 1.93, 2.66, 0, K.GOLD, Vector3.ONE, 5, 3)
		for k in 2:
			b.keil(Vector3(0.2, 0.5, 0.03), sx * 1.86, 2.18, 0.05, b.s.akzent, Vector3(0, 0, PI + (k - 0.5) * 0.7))
	var n := 11
	for k in n:
		var x := -1.75 + k * 3.5 / (n - 1)
		var y := 2.5 - 0.62 * (1.0 - (x / 1.9) * (x / 1.9))
		b.kugel(0.17, x, y, 0, b.ton(K.LAUB.darkened(0.05), 0.07), Vector3(1.15, 0.8, 0.9), 5, 2)
		if k % 2 == 1:
			_bluete(b, x, y - 0.12, 0.1, b.s.akzent if k % 4 == 1 else K.CREME, 0.09)


## Festbaum: hoher heller Stamm mit Bändern, Laubkranz mit flatternden Bändern in Volksfarbe, Tannenspitze.
static func festbaum(b: K) -> void:
	b.walze(0.5, 0.56, 0.2, 0, 0.1, 0, b.s.stein.darkened(0.12), 8)
	b.walze(0.07, 0.12, 4.3, 0, 2.15, 0, K.CREME.darkened(0.05), 6)
	for k in 6:
		b.walze(0.115 - k * 0.007, 0.12 - k * 0.007, 0.12, 0, 0.5 + k * 0.48, 0, b.s.akzent, 6)
	var kranz := 3.35
	for i in 10:
		var w := TAU * i / 10.0
		b.kugel(0.16, cos(w) * 0.66, kranz, sin(w) * 0.66, b.ton(K.LAUB.darkened(0.04), 0.07), Vector3(1, 0.85, 1), 5, 2)
	for i in 3:
		var w := TAU * i / 3.0 + 0.3
		b.balken(Vector3(cos(w) * 0.64, kranz + 0.06, sin(w) * 0.64), Vector3(0, 4.1, 0), 0.025, K.SEIL)
	for i in 6:
		var w := TAU * i / 6.0 + 0.5
		var lang := b.zufall(0.7, 1.05)
		b.auf(K.at(cos(w) * 0.68, kranz - 0.08, sin(w) * 0.68, Vector3(0, -w, 0)))
		b.kasten(Vector3(0.03, lang, 0.09), 0.06, -lang * 0.5, 0, b.s.akzent if i % 2 == 0 else K.CREME, Vector3(0, 0, 0.12))
		b.zu()
	b.walze(0.0, 0.3, 0.42, 0, 4.42, 0, K.TANNE, 6)
	b.walze(0.0, 0.2, 0.3, 0, 4.68, 0, K.TANNE.lightened(0.06), 6)


## Festläufer, 4 lang: Teppich in Volksfarbe mit goldenem Rand und hellen Rauten; liegt flach, reihbar.
static func festlaeufer(b: K) -> void:
	b.kasten(Vector3(4.0, 0.05, 1.6), 0, 0.025, 0, b.s.akzent)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(4.0, 0.058, 0.1), 0, 0.029, sz * 0.66, K.GOLD)
		b.kasten(Vector3(4.0, 0.056, 0.05), 0, 0.028, sz * 0.5, K.CREME)
	for i in 4:
		b.stein(Vector3(0.44, 0.058, 0.44), -1.5 + i, 0, K.CREME, PI * 0.25)
		b.stein(Vector3(0.2, 0.062, 0.2), -1.5 + i, 0, K.GOLD, PI * 0.25)
	for i in 3:
		b.stein(Vector3(0.14, 0.058, 0.14), -1.0 + i, 0, b.s.akzent.darkened(0.2), PI * 0.25)


## Fahnenreihe, 4 lang: drei Fahnen auf einer Steinschwelle, die mittlere höher.
static func fahnenreihe(b: K) -> void:
	b.kasten(Vector3(4.0, 0.2, 0.56), 0, 0.1, 0, b.s.stein.darkened(0.14))
	b.kasten(Vector3(3.8, 0.08, 0.44), 0, 0.24, 0, b.s.stein.darkened(0.04))
	for i in 3:
		var x := -1.6 + i * 1.3
		var h := 3.3 if i == 1 else 2.7
		var col: Color = [b.s.akzent, K.CREME, b.s.dach2][i]
		b.walze(0.13, 0.16, 0.14, x, 0.35, 0, b.s.stein.darkened(0.2), 6)
		b.pfosten(x, 0, h, 0.06)
		b.kugel(0.085, x, h + 0.05, 0, K.GOLD, Vector3.ONE, 5, 3)
		b.kasten(Vector3(0.8, 0.52, 0.04), x + 0.45, h - 0.34, 0, col)
		b.keil(Vector3(0.52, 0.22, 0.04), x + 0.96, h - 0.34, 0, col, Vector3(0, 0, -PI * 0.5))
		b.kasten(Vector3(0.8, 0.1, 0.05), x + 0.45, h - 0.34, 0, b.s.akzent if i == 1 else K.CREME)


## Prunkfahne: hoher Mast auf rundem Stufensockel, lange Fahne mit Schwalbenschwanz und Symbol nach +X.
static func prunkfahne(b: K) -> void:
	b.walze(0.72, 0.8, 0.18, 0, 0.09, 0, b.s.stein.darkened(0.16), 8)
	b.walze(0.5, 0.56, 0.18, 0, 0.27, 0, b.s.stein.darkened(0.06), 8)
	b.walze(0.3, 0.3, 0.08, 0, 0.4, 0, b.s.akzent, 8)
	b.pfosten(0, 0, 4.7, 0.09)
	b.kugel(0.13, 0, 4.78, 0, K.GOLD, Vector3.ONE, 5, 3)
	b.kasten(Vector3(1.5, 0.95, 0.04), 0.83, 4.08, 0, b.s.akzent)
	for sy in [-1.0, 1.0]:
		b.kasten(Vector3(1.5, 0.12, 0.05), 0.83, 4.08 + sy * 0.36, 0, K.CREME)
		b.keil(Vector3(0.475, 0.5, 0.04), 1.83, 4.08 + sy * 0.2375, 0, b.s.akzent, Vector3(0, 0, -PI * 0.5))
	for sz in [-1.0, 1.0]:
		b.symbol(0.8, 4.08, sz * 0.035, 0.44, K.CREME)
	b.balken(Vector3(0.07, 0.9, 0.07), Vector3(0.07, 4.5, 0.07), 0.025, K.SEIL)
	b.kasten(Vector3(0.14, 0.05, 0.05), 0.06, 0.95, 0.07, K.EISEN)


## Wappenschild: großer Schild mit dem Symbol des Volks auf einem Steinfuß, dahinter zwei gekreuzte Speere.
static func wappenschild(b: K) -> void:
	b.kasten(Vector3(1.0, 0.2, 0.6), 0, 0.1, 0, b.s.stein.darkened(0.14))
	b.kasten(Vector3(0.14, 1.5, 0.14), 0, 0.95, -0.12, b.s.holz)
	for sx in [-1.0, 1.0]:
		b.balken(Vector3(sx * 0.7, 0.2, -0.2), Vector3(-sx * 0.62, 2.45, -0.2), 0.05, K.HOLZ_HELL)
		b.walze(0.0, 0.07, 0.24, -sx * 0.66, 2.55, -0.2, K.EISEN, 4, Vector3(0, 0, sx * 0.52))
	b.kasten(Vector3(0.96, 0.8, 0.06), 0, 1.62, 0.02, K.CREME)
	b.keil(Vector3(0.96, 0.56, 0.06), 0, 0.94, 0.02, K.CREME, Vector3(0, 0, PI))
	b.kasten(Vector3(0.96, 0.24, 0.07), 0, 1.9, 0.03, b.s.akzent)
	b.keil(Vector3(0.5, 0.3, 0.07), 0, 0.82, 0.03, b.s.akzent, Vector3(0, 0, PI))
	b.kasten(Vector3(1.0, 0.06, 0.08), 0, 2.04, 0.03, K.GOLD)
	b.symbol(0, 1.42, 0.07, 0.42, b.s.akzent.darkened(0.05))
	for sx in [-1.0, 1.0]:
		b.kugel(0.05, sx * 0.4, 1.9, 0.07, K.GOLD, Vector3.ONE, 4, 2)


## Sonnenuhr: runde Säule, geneigte Scheibe mit Stundenmarken und goldenem Zeiger.
static func sonnenuhr(b: K) -> void:
	b.walze(0.6, 0.66, 0.14, 0, 0.07, 0, b.s.stein.darkened(0.16), 8)
	b.walze(0.2, 0.27, 0.8, 0, 0.54, 0, b.s.stein, 8)
	b.walze(0.42, 0.22, 0.14, 0, 1.01, 0, b.s.stein.darkened(0.08), 8)
	b.auf(K.at(0, 1.14, 0, Vector3(0.38, 0, 0)))
	b.walze(0.52, 0.52, 0.05, 0, 0, 0, b.s.akzent, 8)
	b.walze(0.47, 0.47, 0.06, 0, 0.012, 0, K.CREME.darkened(0.04), 8)
	for i in 12:
		var w := TAU * i / 12.0
		b.kasten(Vector3(0.035, 0.014, 0.11 if i % 3 == 0 else 0.07), sin(w) * 0.37, 0.046, cos(w) * 0.37, K.DUNKEL.lightened(0.15), Vector3(0, w, 0))
	b.keil(Vector3(0.36, 0.3, 0.03), 0, 0.19, -0.02, K.GOLD, Vector3(0, PI * 0.5, 0))
	b.zu()


## Ziersäule: Fuß, schlanker Schaft, Kapitell, goldene Kugel; ein Band in Volksfarbe und etwas Efeu.
static func ziersaeule(b: K) -> void:
	b.kasten(Vector3(0.84, 0.2, 0.84), 0, 0.1, 0, b.s.stein.darkened(0.16))
	b.walze(0.32, 0.38, 0.14, 0, 0.27, 0, b.s.stein.darkened(0.06), 8)
	b.walze(0.22, 0.27, 2.2, 0, 1.44, 0, b.s.stein.lightened(0.05), 8)
	b.walze(0.4, 0.24, 0.2, 0, 2.64, 0, b.s.stein.darkened(0.06), 8)
	b.kasten(Vector3(0.78, 0.1, 0.78), 0, 2.79, 0, b.s.stein.darkened(0.14))
	b.kugel(0.22, 0, 3.05, 0, K.GOLD)
	b.walze(0.245, 0.25, 0.09, 0, 2.3, 0, b.s.akzent, 8)
	for k in 7:
		var w := k * 1.1
		var r := 0.3 - k * 0.006
		b.kasten(Vector3(0.2, 0.15, 0.05), cos(w) * r, 0.42 + k * 0.24, sin(w) * r, b.ton(K.LAUB.darkened(0.1), 0.08), Vector3(0, -w + PI * 0.5, 0.4))


## Glockenstuhl: zwei Böcke, Firstbalken mit Dächlein, daran die Glocke mit Klöppel und Seil.
static func glockenstuhl(b: K) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.balken(Vector3(sx * 0.72, 0, sz * 0.5), Vector3(sx * 0.72, 2.1, 0), 0.11, b.s.holz)
			b.stein(Vector3(0.24, 0.1, 0.24), sx * 0.72, sz * 0.5, b.s.stein.darkened(0.14))
		b.kasten(Vector3(0.08, 0.08, 0.56), sx * 0.72, 0.9, 0, b.s.holz)
	b.kasten(Vector3(1.7, 0.13, 0.13), 0, 2.1, 0, b.s.holz)
	b.satteldach(1.8, 0.8, 2.2, 0.34, b.s.dach, 0.1, 0.06)
	b.kasten(Vector3(0.12, 0.2, 0.1), 0, 1.98, 0, K.EISEN)
	b.walze(0.13, 0.3, 0.4, 0, 1.7, 0, BRONZE, 8)
	b.walze(0.34, 0.34, 0.06, 0, 1.49, 0, BRONZE.darkened(0.1), 8)
	b.walze(0.14, 0.14, 0.03, 0, 1.76, 0, b.s.akzent, 8)
	b.kugel(0.07, 0, 1.43, 0, K.EISEN, Vector3.ONE, 5, 2)
	b.balken(Vector3(0, 1.44, 0), Vector3(0.22, 0.7, 0.26), 0.03, K.SEIL)
	b.kugel(0.05, 0.22, 0.68, 0.26, K.SEIL.darkened(0.1), Vector3.ONE, 4, 2)


## Denkmalsockel: Stufen, Block mit Goldtafel, obenauf ein Laubkranz – wartet noch auf sein Standbild.
static func denkmalsockel(b: K) -> void:
	var oben := _sockel(b, 0.95, 0.9)
	b.kasten(Vector3(0.56, 0.34, 0.03), 0, 0.8, 0.48, K.GOLD.darkened(0.08))
	b.symbol(0, 0.8, 0.5, 0.2, b.s.stein.darkened(0.3))
	for i in 8:
		var w := TAU * i / 8.0
		b.kugel(0.13, cos(w) * 0.26, oben + 0.07, sin(w) * 0.26, b.ton(K.LAUB.darkened(0.06), 0.07), Vector3(1, 0.7, 1), 5, 2)
	_bluete(b, 0.26, oben + 0.16, 0.05, b.s.akzent, 0.08)
	_bluete(b, -0.2, oben + 0.16, -0.16, K.CREME, 0.07)
	for sx in [-1.0, 1.0]:
		b.walze(0.16, 0.11, 0.16, sx * 0.62, 0.4, 0.62, b.s.stein.darkened(0.06), 6)
		_bluete(b, sx * 0.62, 0.52, 0.62, b.s.akzent, 0.1)
		b.kugel(0.1, sx * 0.62 + 0.06, 0.5, 0.56, K.LAUB, Vector3(1, 0.8, 1), 5, 2)


## Laternengehäuse mit leuchtendem Glas, y = Unterkante.
static func _lampe(b: K, x: float, y: float) -> void:
	b.kasten(Vector3(0.28, 0.04, 0.28), x, y + 0.02, 0, K.EISEN)
	b.kasten(Vector3(0.2, 0.32, 0.2), x, y + 0.2, 0, K.glut(K.FENSTER))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.03, 0.34, 0.03), x + sx * 0.11, y + 0.2, sz * 0.11, K.EISEN)
	b.walze(0.0, 0.23, 0.16, x, y + 0.44, 0, K.EISEN.darkened(0.1), 4, Vector3(0, PI * 0.25, 0))


## Kandelaber: Eisenmast auf Steinfuß, zwei geschwungene Arme mit Laternen. Lichtpunkt: LICHT.
static func kandelaber(b: K) -> void:
	b.kasten(Vector3(0.56, 0.2, 0.56), 0, 0.1, 0, b.s.stein.darkened(0.12))
	b.walze(0.14, 0.22, 0.3, 0, 0.35, 0, K.EISEN, 6)
	b.walze(0.055, 0.08, 2.5, 0, 1.75, 0, K.EISEN, 6)
	b.walze(0.1, 0.1, 0.08, 0, 1.2, 0, b.s.akzent, 6)
	for sx in [-1.0, 1.0]:
		b.balken(Vector3(0, 2.2, 0), Vector3(sx * 0.34, 2.56, 0), 0.05, K.EISEN)
		b.balken(Vector3(sx * 0.34, 2.56, 0), Vector3(sx * 0.6, 2.62, 0), 0.05, K.EISEN)
		b.balken(Vector3(0, 2.75, 0), Vector3(sx * 0.6, 2.66, 0), 0.04, K.EISEN)
		_lampe(b, sx * 0.6, 2.66)
	b.walze(0.0, 0.1, 0.34, 0, 3.17, 0, K.EISEN.darkened(0.1), 5)
	b.kugel(0.06, 0, 3.36, 0, K.GOLD, Vector3.ONE, 4, 2)


## Blumenschale: zwei Steinschalen übereinander, bepflanzt, mit hängenden Ranken. Kein Wasser.
static func blumenschale(b: K) -> void:
	b.walze(0.5, 0.62, 0.16, 0, 0.08, 0, b.s.stein.darkened(0.16), 8)
	b.walze(0.16, 0.28, 0.6, 0, 0.46, 0, b.s.stein, 6)
	b.walze(1.0, 0.3, 0.36, 0, 0.94, 0, b.s.stein.lightened(0.03), 6)
	b.walze(1.04, 1.04, 0.07, 0, 1.13, 0, b.s.stein.darkened(0.12), 6)
	b.walze(0.93, 0.93, 0.04, 0, 1.16, 0, K.ERDE.darkened(0.25), 6)
	b.walze(0.1, 0.15, 0.5, 0, 1.42, 0, b.s.stein, 6)
	b.walze(0.5, 0.16, 0.22, 0, 1.78, 0, b.s.stein.lightened(0.03), 8)
	b.walze(0.53, 0.53, 0.05, 0, 1.9, 0, b.s.stein.darkened(0.12), 8)
	b.busch(0, 0, 0.3, K.LAUB, 1.86)
	for i in 4:
		var w := TAU * i / 4.0 + 0.4
		_bluete(b, cos(w) * 0.36, 2.04, sin(w) * 0.36, b.s.akzent if i % 2 == 0 else K.CREME, 0.09)
	for i in 7:
		var w := TAU * i / 7.0
		var h := 0.26 + 0.05 * (i % 2)
		b.kasten(Vector3(0.03, h, 0.03), cos(w) * 0.62, 1.16 + h * 0.5, sin(w) * 0.62, K.LAUB.darkened(0.1))
		_bluete(b, cos(w) * 0.62, 1.16 + h, sin(w) * 0.62, [ROSE, K.CREME, b.s.akzent][i % 3], 0.09)
		var l := b.zufall(0.25, 0.5)
		b.kasten(Vector3(0.05, l, 0.05), cos(w + 0.4) * 1.05, 1.14 - l * 0.5, sin(w + 0.4) * 1.05, b.ton(K.LAUB.darkened(0.08), 0.06))
		if i % 2 == 0:
			b.kasten(Vector3(0.16, 0.1, 0.05), cos(w + 0.4) * 1.07, 1.14 - l, sin(w + 0.4) * 1.07, K.LAUB, Vector3(0, -w, 0))


## Standbild: Insulaner aus hellem Stein auf dem Stufensockel, Stab mit dem goldenen Symbol des Volks, Schärpe.
static func standbild(b: K) -> void:
	var oben := _sockel(b, 0.85, 0.8)
	b.kasten(Vector3(0.5, 0.3, 0.03), 0, 0.74, 0.43, K.GOLD.darkened(0.08))
	var f: Color = b.s.stein.lightened(0.12)
	b.walze(0.16, 0.3, 1.0, 0, oben + 0.5, 0, f, 6)
	b.kasten(Vector3(0.52, 0.16, 0.26), 0, oben + 1.06, 0, f)
	b.kugel(0.17, 0, oben + 1.32, 0, f)
	b.walze(0.2, 0.2, 0.05, 0, oben + 1.44, 0, f.darkened(0.08), 6)
	b.balken(Vector3(0.22, oben + 1.06, 0), Vector3(0.45, oben + 1.5, 0.1), 0.1, f)
	b.balken(Vector3(-0.22, oben + 1.04, 0), Vector3(-0.3, oben + 0.6, 0.16), 0.1, f)
	b.balken(Vector3(0.45, oben + 0.02, 0.12), Vector3(0.45, oben + 2.0, 0.12), 0.05, f.darkened(0.12))
	b.symbol(0.45, oben + 2.16, 0.12, 0.3, K.GOLD)
	b.kasten(Vector3(0.11, 0.95, 0.05), -0.02, oben + 0.72, 0.21, b.s.akzent, Vector3(0.1, 0, 0.3))


## Denkmal: Obelisk auf drei Stufen, goldene Spitze, Band in Volksfarbe, Symbol und Laubkranz.
static func denkmal(b: K) -> void:
	b.kasten(Vector3(2.0, 0.16, 2.0), 0, 0.08, 0, b.s.stein.darkened(0.18))
	b.kasten(Vector3(1.5, 0.16, 1.5), 0, 0.24, 0, b.s.stein.darkened(0.1))
	b.kasten(Vector3(1.0, 0.5, 1.0), 0, 0.57, 0, b.s.stein)
	b.kasten(Vector3(1.12, 0.08, 1.12), 0, 0.86, 0, b.s.stein.darkened(0.12))
	var quer := Vector3(0, PI * 0.25, 0)
	b.walze(0.2, 0.4, 3.0, 0, 2.4, 0, b.s.stein.lightened(0.06), 4, quer)
	b.walze(0.0, 0.2, 0.3, 0, 4.05, 0, K.GOLD, 4, quer)
	b.walze(0.39, 0.4, 0.12, 0, 1.5, 0, b.s.akzent, 4, quer)
	b.symbol(0, 2.0, 0.24, 0.26, K.GOLD)
	for i in 8:
		var w := TAU * i / 8.0
		b.kugel(0.14, cos(w) * 0.42, 0.96, sin(w) * 0.42, b.ton(K.LAUB.darkened(0.06), 0.07), Vector3(1, 0.7, 1), 5, 2)
	_bluete(b, 0.3, 1.04, 0.32, b.s.akzent, 0.08)
	_bluete(b, -0.34, 1.04, 0.28, K.CREME, 0.08)


## Ehrenbogen, 4 lang: zwei Pfeiler mit Gesims, Bogen aus Keilsteinen (Durchgang 2,3 breit), goldener
## Schlussstein mit Symbol, Tücher in Volksfarbe an den Pfeilern.
static func ehrenbogen(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.9, 0.3, 1.0), sx * 1.55, 0.15, 0, b.s.stein.darkened(0.18))
		b.kasten(Vector3(0.8, 2.4, 0.9), sx * 1.55, 1.5, 0, b.s.stein)
		b.kasten(Vector3(0.9, 0.14, 1.0), sx * 1.55, 2.77, 0, b.s.stein.darkened(0.14))
		b.kugel(0.16, sx * 1.72, 3.0, 0, K.GOLD, Vector3.ONE, 5, 3)
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.46, 1.3, 0.04), sx * 1.55, 1.85, sz * 0.47, b.s.akzent)
			b.keil(Vector3(0.46, 0.3, 0.04), sx * 1.55, 1.05, sz * 0.47, b.s.akzent, Vector3(0, 0, PI))
			b.kasten(Vector3(0.46, 0.1, 0.05), sx * 1.55, 2.4, sz * 0.47, K.CREME)
	for k in 7:
		var w := PI * (k + 0.5) / 7.0
		var mitte := k == 3
		b.kasten(Vector3(0.66, 0.5 if mitte else 0.42, 0.96 if mitte else 0.86), cos(w) * 1.36, 2.84 + sin(w) * 1.36, 0, K.GOLD.lerp(b.s.stein, 0.35) if mitte else b.ton(b.s.stein.darkened(0.05), 0.05), Vector3(0, 0, w - PI * 0.5))
	for sz in [-1.0, 1.0]:
		b.symbol(0, 4.2, sz * 0.5, 0.3, b.s.akzent)
