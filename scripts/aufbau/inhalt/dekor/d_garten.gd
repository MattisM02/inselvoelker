extends RefCounted
## Aufbau-Inhalt, Dekor: Garten, Hof und Markt. Hecken, Bäume, Beete, Rankwerk, Wäsche, Karren, Fässer, Sitzplätze.
## Alles Kategorie "deko", Stufe 1–3. Abschnitte (Hecke, Heckenbogen, Wäscheleine: 4 lang; Spalier: 2 lang)
## laufen entlang X und enden bündig an der Kante. Bringt seine Einträge selbst mit (arten()) und baut über bau().

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

const ROSE := Color("#d98a8f")
const APFEL := Color("#cf6257")

## Typ -> Name, Radius am Boden, Stufe des Rathauses (1–5); „lang“ = Länge eines Abschnitts entlang X.
const ARTEN := {
	"hecke": {"name": "Hecke", "r": 2.0, "lang": 4.0, "stufe": 1},  # i18n: aus
	"heckenbogen": {"name": "Heckenbogen", "r": 2.0, "lang": 4.0, "stufe": 2},  # i18n: aus
	"spalier": {"name": "Spalier", "r": 1.0, "lang": 2.0, "stufe": 2},  # i18n: aus
	"waescheleine": {"name": "Wäscheleine", "r": 2.0, "lang": 4.0, "stufe": 1},  # i18n: aus
	"obstbaum": {"name": "Obstbaum", "r": 1.5, "stufe": 1},  # i18n: aus
	"zierbaum": {"name": "Zierbaum", "r": 0.9, "stufe": 2},  # i18n: aus
	"rosenbeet": {"name": "Rosenbeet", "r": 1.3, "stufe": 1},  # i18n: aus
	"blumentreppe": {"name": "Blumentreppe", "r": 1.0, "stufe": 1},  # i18n: aus
	"pergola": {"name": "Pergola", "r": 2.0, "stufe": 3},  # i18n: aus
	"sonnensegel": {"name": "Sonnensegel", "r": 2.0, "stufe": 2},  # i18n: aus
	"heuballen": {"name": "Heuballen", "r": 1.2, "stufe": 1},  # i18n: aus
	"handkarren": {"name": "Handkarren", "r": 1.5, "stufe": 1},  # i18n: aus
	"fassstapel": {"name": "Fassstapel", "r": 1.2, "stufe": 1},  # i18n: aus
	"vogelhaus": {"name": "Vogelhaus", "r": 0.7, "stufe": 1},  # i18n: aus
	"steinbank": {"name": "Steinbank", "r": 1.1, "stufe": 2},  # i18n: aus
	"feuerschale": {"name": "Feuerschale", "r": 0.7, "stufe": 2},  # i18n: aus
	"grenzstein": {"name": "Grenzstein", "r": 0.6, "stufe": 1},  # i18n: aus
}

## Lichtpunkte (wie dekor.gd, LICHT).
const LICHT := {
	"feuerschale": {"pos": Vector3(0, 1.35, 0), "farbe": Color("#ffab5c"), "energie": 1.9, "weite": 8.0},
}


static func arten() -> Dictionary:
	var out := {}
	for typ in ARTEN:
		var e: Dictionary = (ARTEN[typ] as Dictionary).duplicate()
		e["gruppe"] = "garten"
		e["kategorie"] = "deko"
		out[typ] = e
	return out


static func bau(b: K, typ: String) -> void:
	b.saat(typ)
	match typ:
		"hecke":
			hecke(b)
		"heckenbogen":
			heckenbogen(b)
		"spalier":
			spalier(b)
		"waescheleine":
			waescheleine(b)
		"obstbaum":
			obstbaum(b)
		"zierbaum":
			zierbaum(b)
		"rosenbeet":
			rosenbeet(b)
		"blumentreppe":
			blumentreppe(b)
		"pergola":
			pergola(b)
		"sonnensegel":
			sonnensegel(b)
		"heuballen":
			heuballen(b)
		"handkarren":
			handkarren(b)
		"fassstapel":
			fassstapel(b)
		"vogelhaus":
			vogelhaus(b)
		"steinbank":
			steinbank(b)
		"feuerschale":
			feuerschale(b)
		"grenzstein":
			grenzstein(b)


## Kleine Blüte ohne Stiel.
static func _bluete(b: K, x: float, y: float, z: float, col: Color, g := 0.075) -> void:
	b.kugel(g, x, y, z, col, Vector3(1, 0.8, 1), 5, 2)


## Geschnittene Hecke von x0 bis x1: Stücke in leicht wechselnder Höhe, oben eine hellere Kappe.
static func _heckenstueck(b: K, x0: float, x1: float, h: float) -> void:
	var n := int(round((x1 - x0) / 0.8))
	var w := (x1 - x0) / n
	for i in n:
		var x := x0 + (i + 0.5) * w
		var hh := h * b.zufall(0.92, 1.0)
		var col := b.ton(K.LAUB.darkened(0.1), 0.05)
		b.kasten(Vector3(w, hh, 0.78), x, hh * 0.5 + 0.08, 0, col)
		b.kasten(Vector3(w * 0.84, 0.13, 0.56), x, hh + 0.14, 0, col.lightened(0.08))
		b.kasten(Vector3(0.1, 0.16, 0.1), x, 0.08, 0, K.STAMM)
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 0.16, 0.05), x + b.zufall(-0.2, 0.2), b.zufall(0.4, hh - 0.1), sz * 0.4, col.lightened(0.14))


## Hecke, 4 lang entlang X.
static func hecke(b: K) -> void:
	_heckenstueck(b, -2.0, 2.0, 1.15)


## Heckenbogen, 4 lang: Hecke mit einem Durchgang (1,4 breit) unter einem Laubbogen mit Blüten.
static func heckenbogen(b: K) -> void:
	_heckenstueck(b, -2.0, -0.8, 1.15)
	_heckenstueck(b, 0.8, 2.0, 1.15)
	var laub := K.LAUB.darkened(0.06)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.5, 2.0, 0.72), sx * 0.95, 1.06, 0, laub)
	for k in 5:
		var w := PI * (k + 0.5) / 5.0
		b.kasten(Vector3(0.74, 0.5, 0.72), cos(w) * 0.95, 2.06 + sin(w) * 0.62, 0, b.ton(laub, 0.04), Vector3(0, 0, w - PI * 0.5))
	for k in 7:
		var w := PI * (k + 0.5) / 7.0
		for sz in [-1.0, 1.0]:
			_bluete(b, cos(w) * 1.0 + b.zufall(-0.1, 0.1), 2.06 + sin(w) * 0.68 + b.zufall(-0.12, 0.12), sz * 0.38, b.s.akzent if k % 2 == 0 else K.CREME)


## Spalier, 2 lang: Rautengitter zwischen zwei Pfosten, daran eine Ranke mit Blüten.
static func spalier(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 2.25, 0.1), sx * 0.93, 1.125, 0, b.s.holz)
	for y in [0.25, 2.07]:
		b.kasten(Vector3(1.8, 0.07, 0.07), 0, y, 0, b.s.holz)
	for d in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		var t0 := maxf(0.0, -d)
		var t1 := minf(1.76, 1.8 - d)
		for sx in [-1.0, 1.0]:
			b.balken(Vector3(sx * (-0.88 + t0), 0.26 + t0 + d, 0), Vector3(sx * (-0.88 + t1), 0.26 + t1 + d, 0), 0.04, K.HOLZ_HELL)
	# Ranke: im Zickzack nach oben, Blätter und Blüten.
	var davor := Vector3(-0.5, 0.05, 0.06)
	for k in 7:
		var p := Vector3(-0.5 + 0.16 * k + (0.22 if k % 2 == 0 else -0.22), 0.36 + k * 0.26, 0.06)
		b.balken(davor, p, 0.04, K.LAUB.darkened(0.25))
		b.kasten(Vector3(0.22, 0.14, 0.04), p.x + 0.12, p.y + 0.02, 0.07, b.ton(K.LAUB, 0.08), Vector3(0, 0, 0.5))
		b.kasten(Vector3(0.2, 0.13, 0.04), p.x - 0.13, p.y - 0.08, -0.07, b.ton(K.LAUB, 0.08), Vector3(0, 0, -0.5))
		if k % 2 == 1:
			_bluete(b, p.x, p.y + 0.1, 0.1, ROSE if k % 4 == 1 else b.s.akzent)
		davor = p


## Wäscheleine, 4 lang: zwei Pfähle mit Querholz, zwei durchhängende Leinen, Wäsche, Korb.
static func waescheleine(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 2.0, 0.1), sx * 1.93, 1.0, 0, b.s.holz)
		b.kasten(Vector3(0.08, 0.08, 0.72), sx * 1.93, 1.94, 0, b.s.holz)
	for sz in [-0.28, 0.28]:
		var davor := Vector3(-1.93, 1.94, sz)
		for k in range(1, 7):
			var x := -1.93 + k * 3.86 / 6.0
			var p := Vector3(x, 1.94 - 0.22 * (1.0 - (x / 1.93) * (x / 1.93)), sz)
			b.balken(davor, p, 0.025, K.SEIL)
			davor = p
	# Vorn: Laken, Hemd in Volksfarbe, Tuch.
	b.kasten(Vector3(0.95, 0.85, 0.03), -1.0, 1.32, 0.28, K.CREME)
	b.kasten(Vector3(0.46, 0.55, 0.03), 0.2, 1.44, 0.28, b.s.akzent)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.2, 0.3, 0.03), 0.2 + sx * 0.3, 1.56, 0.28, b.s.akzent, Vector3(0, 0, sx * 0.5))
	b.kasten(Vector3(0.4, 0.62, 0.03), 1.15, 1.45, 0.28, b.s.dach2)
	# Hinten: lange Bahn mit Streifen, Socken.
	b.kasten(Vector3(1.3, 0.6, 0.03), 0.5, 1.42, -0.28, K.WOLLE)
	b.kasten(Vector3(1.3, 0.1, 0.035), 0.5, 1.3, -0.28, b.s.akzent)
	for k in 3:
		b.kasten(Vector3(0.1, 0.3, 0.03), -1.3 + k * 0.28, 1.62, -0.28, K.HEIDE if k % 2 == 0 else K.CREME)
	# Wäschekorb.
	b.walze(0.32, 0.25, 0.26, -0.5, 0.13, 0.75, K.SEIL.darkened(0.12), 7)
	b.kugel(0.24, -0.5, 0.27, 0.75, K.CREME, Vector3(1, 0.5, 1), 5, 2)


## Obstbaum: krummer Stamm, Krone aus vier Kugeln, rote Äpfel, Fallobst.
static func obstbaum(b: K) -> void:
	b.walze(0.13, 0.2, 1.5, 0, 0.75, 0, K.STAMM, 6)
	b.balken(Vector3(0, 1.3, 0), Vector3(0.6, 2.0, 0.2), 0.11, K.STAMM)
	b.balken(Vector3(0, 1.35, 0), Vector3(-0.55, 2.05, -0.2), 0.1, K.STAMM)
	b.kugel(0.85, 0.1, 2.55, 0, K.LAUB)
	b.kugel(0.62, -0.62, 2.25, 0.28, K.LAUB.darkened(0.07))
	b.kugel(0.6, 0.68, 2.2, -0.26, K.LAUB.lightened(0.05))
	b.kugel(0.5, 0.0, 3.1, -0.1, K.LAUB.lightened(0.09))
	for k in 9:
		var w := TAU * k / 9.0 + b.zufall(-0.2, 0.2)
		var h := b.zufall(-0.45, 0.3)
		var r := sqrt(maxf(0.1, 0.88 * 0.88 - h * h))
		b.kugel(0.09, 0.1 + cos(w) * r, 2.55 + h, sin(w) * r, APFEL, Vector3.ONE, 5, 2)
	for k in 3:
		var w := b.zufall(0.0, TAU)
		b.kugel(0.09, cos(w) * b.zufall(0.6, 1.1), 0.07, sin(w) * b.zufall(0.6, 1.1), APFEL.darkened(0.08), Vector3.ONE, 5, 2)
	b.gras(0.4, 0.3, 0.26)
	b.gras(-0.45, -0.25, 0.24)


## Zierbaum im Kübel: zwei geschnittene Kugeln übereinander, Band in Volksfarbe.
static func zierbaum(b: K) -> void:
	b.walze(0.5, 0.42, 0.44, 0, 0.22, 0, b.s.planke, 8)
	b.walze(0.5, 0.5, 0.08, 0, 0.32, 0, b.s.akzent, 8)
	b.walze(0.45, 0.45, 0.04, 0, 0.45, 0, K.ERDE.darkened(0.2), 8)
	b.walze(0.06, 0.09, 1.9, 0, 1.4, 0, K.STAMM, 5)
	b.kugel(0.62, 0, 1.7, 0, K.LAUB.darkened(0.06), Vector3(1, 0.88, 1))
	b.kugel(0.4, 0, 2.6, 0, K.LAUB.lightened(0.04), Vector3(1, 0.9, 1))


## Rosenbeet: Hochbeet im Holzrahmen, fünf Rosenbüsche in Rosa, Creme und Volksfarbe.
static func rosenbeet(b: K) -> void:
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(2.0, 0.34, 0.09), 0, 0.17, sz * 0.6, b.ton(b.s.planke, 0.06))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, 0.34, 1.2), sx * 0.96, 0.17, 0, b.ton(b.s.planke, 0.06))
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.13, 0.44, 0.13), sx * 0.97, 0.22, sz * 0.61, b.s.holz)
	b.kasten(Vector3(1.86, 0.28, 1.12), 0, 0.14, 0, K.ERDE.darkened(0.25))
	var farben := [ROSE, K.CREME, b.s.akzent, ROSE.lightened(0.15), b.s.akzent.lerp(K.CREME, 0.4)]
	for i in 5:
		var x := -0.7 + i * 0.35
		var z := 0.2 if i % 2 == 0 else -0.22
		b.busch(x, z, 0.21, b.ton(K.LAUB.darkened(0.12), 0.05), 0.26)
		for k in 3:
			var w := TAU * k / 3.0 + i
			_bluete(b, x + cos(w) * 0.17, 0.5 + 0.06 * k, z + sin(w) * 0.17, farben[i])


## Blumentreppe: drei Blumenkästen auf einem Stufengestell.
static func blumentreppe(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.balken(Vector3(sx * 0.72, 0, 0.55), Vector3(sx * 0.72, 1.15, -0.45), 0.08, b.s.holz)
		b.kasten(Vector3(0.08, 1.15, 0.08), sx * 0.72, 0.575, -0.45, b.s.holz)
	for k in 3:
		var y := 0.3 + k * 0.36
		var z := 0.32 - k * 0.3
		b.kasten(Vector3(1.56, 0.05, 0.3), 0, y - 0.03, z, b.s.holz)
		b.kasten(Vector3(1.34, 0.2, 0.26), 0, y + 0.1, z, b.s.planke if k != 1 else b.s.akzent.lerp(b.s.planke, 0.35))
		b.kasten(Vector3(1.26, 0.04, 0.2), 0, y + 0.2, z, K.ERDE.darkened(0.25))
		for i in 4:
			b.blume(-0.48 + i * 0.32, z, [b.s.akzent, K.CREME, ROSE, K.HEIDE][(i + k) % 4], 0.2 + 0.04 * ((i + k) % 2), y + 0.2)


## Pergola: vier Pfosten auf Steinfüßen, Längsbalken, sechs Sparren, darüber Laub, darunter hängende Blüten.
static func pergola(b: K) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.3, 0.16, 0.3), sx * 1.3, 0.08, sz * 0.9, b.s.stein.darkened(0.1))
			b.kasten(Vector3(0.16, 2.3, 0.16), sx * 1.3, 1.15, sz * 0.9, b.s.holz)
			b.balken(Vector3(sx * 1.3, 1.85, sz * 0.9), Vector3(sx * 0.9, 2.28, sz * 0.9), 0.08, b.s.holz)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(3.4, 0.14, 0.12), 0, 2.37, sz * 0.9, b.s.holz)
	for i in 6:
		b.kasten(Vector3(0.09, 0.12, 2.5), -1.5 + i * 0.6, 2.5, 0, K.HOLZ_HELL)
	for k in 8:
		var x := b.zufall(-1.4, 1.4)
		var z := b.zufall(-0.9, 0.9)
		b.kugel(b.zufall(0.26, 0.4), x, 2.6, z, b.ton(K.LAUB, 0.07), Vector3(1.2, 0.38, 1.0), 5, 2)
	for k in 7:
		var x := -1.35 + k * 0.45
		var z := b.zufall(-0.8, 0.8)
		var l := b.zufall(0.14, 0.34)
		b.kasten(Vector3(0.025, l, 0.025), x, 2.44 - l * 0.5, z, K.LAUB.darkened(0.2))
		_bluete(b, x, 2.42 - l, z, K.HEIDE if k % 2 == 0 else b.s.akzent.lerp(K.CREME, 0.3), 0.085)
	# Rebe an einem Pfosten.
	b.balken(Vector3(1.18, 0, 1.02), Vector3(1.42, 1.2, 0.8), 0.05, K.LAUB.darkened(0.3))
	b.balken(Vector3(1.42, 1.2, 0.8), Vector3(1.2, 2.4, 1.0), 0.05, K.LAUB.darkened(0.3))
	for k in 4:
		b.kasten(Vector3(0.2, 0.14, 0.04), 1.3 + (0.14 if k % 2 == 0 else -0.14), 0.5 + k * 0.5, 0.92, b.ton(K.LAUB, 0.08), Vector3(0, 0.6, 0.4))


## Sonnensegel: vier Pfosten, gestreiftes Tuch in Volksfarbe, nach vorn (+Z) geneigt, Zackenkante. Darunter
## ist Platz für Tische und Bänke.
static func sonnensegel(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.12, 2.15, 0.12), sx * 1.5, 1.075, 1.1, b.s.holz)
		b.kasten(Vector3(0.12, 2.65, 0.12), sx * 1.5, 1.325, -1.1, b.s.holz)
		b.kasten(Vector3(0.28, 0.12, 0.28), sx * 1.5, 0.06, 1.1, b.s.stein.darkened(0.1))
		b.kasten(Vector3(0.28, 0.12, 0.28), sx * 1.5, 0.06, -1.1, b.s.stein.darkened(0.1))
	b.kasten(Vector3(3.1, 0.08, 0.08), 0, 2.12, 1.1, b.s.holz)
	b.kasten(Vector3(3.1, 0.08, 0.08), 0, 2.62, -1.1, b.s.holz)
	var neig := atan2(0.5, 2.2)
	var lang := sqrt(2.2 * 2.2 + 0.5 * 0.5) + 0.3
	for i in 6:
		var col: Color = b.s.akzent if i % 2 == 0 else K.CREME
		var x := -1.375 + i * 0.55
		b.kasten(Vector3(0.55, 0.04, lang), x, 2.43, 0, col, Vector3(neig, 0, 0))
		b.keil(Vector3(0.5, 0.26, 0.03), x, 2.0, 1.27, col, Vector3(0, 0, PI))


## Ein runder Ballen, liegend entlang X, um dreh gedreht.
static func _ballen(b: K, x: float, z: float, dreh: float) -> void:
	b.auf(K.at(x, 0, z, Vector3(0, dreh, 0)))
	b.walze(0.5, 0.5, 0.9, 0, 0.5, 0, b.ton(K.STROH, 0.05), 8, Vector3(0, 0, PI * 0.5))
	b.walze(0.38, 0.38, 0.93, 0, 0.5, 0, K.STROH.lightened(0.16), 8, Vector3(0, 0, PI * 0.5))
	for sx in [-0.24, 0.24]:
		b.walze(0.512, 0.512, 0.05, sx, 0.5, 0, K.SEIL.darkened(0.15), 8, Vector3(0, 0, PI * 0.5))
	b.zu()


## Heuballen: zwei runde Ballen liegend, einer stehend, loses Stroh.
static func heuballen(b: K) -> void:
	_ballen(b, -0.5, 0.2, 0.2)
	_ballen(b, 0.5, -0.35, 1.4)
	b.walze(0.46, 0.46, 0.8, 0.45, 0.4, 0.62, b.ton(K.STROH, 0.05), 8)
	b.walze(0.36, 0.36, 0.82, 0.45, 0.41, 0.62, K.STROH.lightened(0.16), 8)
	b.walze(0.472, 0.472, 0.05, 0.45, 0.4, 0.62, K.SEIL.darkened(0.15), 8)
	for k in 4:
		b.gras(b.zufall(-0.9, 0.9), b.zufall(-0.8, 0.9), 0.2, K.STROH.darkened(0.08))


## Speichenrad in der X/Y-Ebene (Achse entlang Z).
static func _rad(b: K, x: float, z: float, r: float) -> void:
	b.walze(r, r, 0.07, x, r, z, K.STAMM.darkened(0.15), 8, Vector3(PI * 0.5, 0, 0))
	b.walze(r * 0.8, r * 0.8, 0.075, x, r, z, K.HOLZ_HELL.lightened(0.1), 8, Vector3(PI * 0.5, 0, 0))
	for k in 2:
		b.kasten(Vector3(r * 1.6, 0.06, 0.085), x, r, z, K.STAMM.darkened(0.15), Vector3(0, 0, PI * 0.25 + k * PI * 0.5))
	b.walze(0.08, 0.08, 0.12, x, r, z, K.EISEN, 6, Vector3(PI * 0.5, 0, 0))


## Handkarren (Blick nach +X): zwei Räder, Pritsche mit Bordwänden, zwei Deichseln mit Griff, beladen.
static func handkarren(b: K) -> void:
	_rad(b, 0.15, 0.58, 0.42)
	_rad(b, 0.15, -0.58, 0.42)
	b.walze(0.05, 0.05, 1.1, 0.15, 0.42, 0, K.EISEN, 5, Vector3(PI * 0.5, 0, 0))
	b.kasten(Vector3(1.6, 0.08, 0.94), 0.1, 0.62, 0, b.s.planke)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(1.6, 0.28, 0.05), 0.1, 0.8, sz * 0.46, b.ton(b.s.planke, 0.06))
		b.balken(Vector3(-0.7, 0.62, sz * 0.4), Vector3(-1.62, 0.8, sz * 0.4), 0.07, b.s.holz)
	b.kasten(Vector3(0.05, 0.28, 0.94), 0.88, 0.8, 0, b.ton(b.s.planke, 0.06))
	b.kasten(Vector3(0.07, 0.07, 0.9), -1.6, 0.8, 0, b.s.holz)
	b.kasten(Vector3(0.08, 0.6, 0.08), -0.6, 0.3, 0, b.s.holz)
	b.sack(0.5, 0.12, 0.62)
	b.kiste(-0.2, -0.1, 0.5, 0.66, 0.3)
	b.kasten(Vector3(0.5, 0.06, 0.4), -0.2, 1.19, -0.1, b.s.akzent, Vector3(0, 0.3, 0))


## Liegendes Fass, Achse entlang Z.
static func _liegefass(b: K, x: float, y: float) -> void:
	var quer := Vector3(PI * 0.5, 0, 0)
	b.walze(0.3, 0.3, 0.92, x, y, 0, K.STAMM, 5, quer)
	b.walze(0.335, 0.335, 0.5, x, y, 0, K.STAMM.lightened(0.07), 5, quer)
	b.walze(0.25, 0.25, 0.94, x, y, 0, K.STAMM.lightened(0.24), 5, quer)
	for sz in [-0.33, 0.33]:
		b.walze(0.325, 0.325, 0.06, x, y, sz, K.EISEN, 5, quer)


## Fassstapel: drei liegende Fässer auf Lagerhölzern, zwei obenauf, ein Zapfhahn.
static func fassstapel(b: K) -> void:
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(2.2, 0.1, 0.13), 0, 0.05, sz * 0.3, b.s.holz)
	for sx in [-1.0, 1.0]:
		b.keil(Vector3(0.3, 0.22, 0.6), sx * 1.02, 0.21, 0, b.s.holz)
	for i in 3:
		_liegefass(b, (i - 1) * 0.67, 0.43)
	for i in 2:
		_liegefass(b, (i - 0.5) * 0.67, 1.0)
	b.kasten(Vector3(0.05, 0.05, 0.16), 0, 0.3, 0.53, K.EISEN)
	b.kasten(Vector3(0.14, 0.04, 0.04), 0, 0.34, 0.6, K.GOLD.darkened(0.1))


## Vogelhaus auf dem Pfahl: Brett, Häuschen mit Einflugloch und Satteldach, ein Vogel auf dem First.
static func vogelhaus(b: K) -> void:
	b.pfosten(0, 0, 1.72, 0.07)
	b.balken(Vector3(0, 1.4, 0), Vector3(0.24, 1.7, 0), 0.05, b.s.holz)
	b.balken(Vector3(0, 1.4, 0), Vector3(-0.24, 1.7, 0), 0.05, b.s.holz)
	b.kasten(Vector3(0.66, 0.05, 0.56), 0, 1.74, 0, b.s.planke)
	b.kasten(Vector3(0.4, 0.32, 0.34), 0, 1.92, -0.04, K.CREME.darkened(0.04))
	b.walze(0.07, 0.07, 0.03, 0, 1.95, 0.135, K.DUNKEL, 6, Vector3(PI * 0.5, 0, 0))
	b.kasten(Vector3(0.04, 0.04, 0.16), 0, 1.84, 0.2, b.s.holz)
	b.auf(K.at(0, 0, -0.04))
	b.satteldach(0.42, 0.36, 2.08, 0.2, b.s.dach, 0.09, 0.04)
	b.zu()
	# Vogel.
	b.kugel(0.075, 0.08, 2.37, -0.04, Color("#8d7460"), Vector3(1.25, 1, 1), 5, 2)
	b.kugel(0.05, 0.17, 2.43, -0.04, Color("#8d7460").lightened(0.1), Vector3.ONE, 5, 2)
	b.keil(Vector3(0.04, 0.06, 0.03), 0.235, 2.43, -0.04, K.GOLD, Vector3(0, 0, -PI * 0.5))
	b.kasten(Vector3(0.1, 0.02, 0.05), -0.03, 2.38, -0.04, Color("#8d7460").darkened(0.15), Vector3(0, 0, 0.4))
	b.stein(Vector3(0.22, 0.12, 0.18), 0.2, 0.12, b.ton(K.FELS.lightened(0.15), 0.08), 0.5)
	b.gras(-0.2, 0.1, 0.24)


## Steinbank: Sitzplatte auf zwei Wangen, niedrige Lehne mit Kugelköpfen, Decke in Volksfarbe.
static func steinbank(b: K) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.28, 0.44, 0.5), sx * 0.66, 0.22, 0.02, b.s.stein.darkened(0.14))
		b.kugel(0.11, sx * 0.84, 1.0, -0.24, b.s.stein.lightened(0.04), Vector3.ONE, 5, 3)
		b.kasten(Vector3(0.16, 0.5, 0.16), sx * 0.84, 0.69, -0.24, b.s.stein.darkened(0.1))
	b.kasten(Vector3(1.84, 0.13, 0.56), 0, 0.5, 0.02, b.s.stein)
	b.kasten(Vector3(1.6, 0.34, 0.1), 0, 0.74, -0.24, b.s.stein.darkened(0.06))
	b.kasten(Vector3(1.66, 0.07, 0.14), 0, 0.94, -0.24, b.s.stein.darkened(0.16))
	b.kasten(Vector3(0.6, 0.05, 0.5), -0.36, 0.59, 0.04, b.s.akzent)
	b.kasten(Vector3(0.6, 0.3, 0.04), -0.36, 0.44, 0.31, b.s.akzent.darkened(0.06))


## Feuerschale: Eisenschale auf drei Beinen, Glut, Scheite, Flamme. Lichtpunkt: LICHT.
static func feuerschale(b: K) -> void:
	for i in 3:
		var w := TAU * i / 3.0 + 0.5
		b.balken(Vector3(cos(w) * 0.48, 0, sin(w) * 0.48), Vector3(cos(w) * 0.16, 0.8, sin(w) * 0.16), 0.06, K.EISEN.darkened(0.1))
	b.walze(0.24, 0.24, 0.03, 0, 0.4, 0, K.EISEN.darkened(0.1), 6)
	b.walze(0.5, 0.2, 0.26, 0, 0.9, 0, K.EISEN, 8)
	b.walze(0.53, 0.53, 0.05, 0, 1.03, 0, K.EISEN.darkened(0.14), 8)
	b.walze(0.43, 0.43, 0.04, 0, 1.03, 0, K.glut(K.GLUT), 8)
	for i in 3:
		var w := TAU * i / 3.0
		b.balken(Vector3(cos(w) * 0.34, 1.04, sin(w) * 0.34), Vector3(-cos(w) * 0.08, 1.24, -sin(w) * 0.08), 0.08, K.STAMM.darkened(0.2))
	b.flamme(0, 1.08, 0, 1.2)
	b.flamme(0.14, 1.06, 0.08, 0.7)


## Grenzstein: gesetzter Stein mit Spitze, Band in Volksfarbe und Symbol, kleine Steine und Gras am Fuß.
static func grenzstein(b: K) -> void:
	b.auf(K.at(0, 0, 0, Vector3(0, 0.15, 0.05)))
	b.kasten(Vector3(0.36, 0.84, 0.28), 0, 0.42, 0, b.s.stein.darkened(0.06))
	b.walze(0.0, 0.25, 0.2, 0, 0.94, 0, b.s.stein.darkened(0.14), 4, Vector3(0, PI * 0.25, 0))
	b.kasten(Vector3(0.38, 0.1, 0.3), 0, 0.68, 0, b.s.akzent)
	b.symbol(0, 0.42, 0.15, 0.2, b.s.stein.darkened(0.3))
	b.zu()
	b.stein(Vector3(0.2, 0.12, 0.16), 0.3, 0.14, b.ton(K.FELS.lightened(0.12), 0.08), 0.4)
	b.stein(Vector3(0.15, 0.09, 0.13), -0.28, -0.1, b.ton(K.FELS.lightened(0.12), 0.08), 1.2)
	b.gras(-0.26, 0.2, 0.26)
	b.gras(0.2, -0.24, 0.22)
