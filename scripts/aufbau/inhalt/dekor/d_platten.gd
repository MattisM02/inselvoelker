extends RefCounted
## Aufbau-Inhalt, Dekor: Bodenplatten. Flache Beläge als eigene Bodenschicht unter Gebäuden und Dekor, dazu
## Anschluss-Teile, die bündig an Mauern andocken.
##
## RASTER (einheitlich, wie die Wege): Kachel 4 × 4 Einheiten, Ursprung Boden-Mitte, Kanten bei ±2. Teiler für
## Streifen: 2 und 1 (Wehrgang 4 × 2, Bordkante 4 × 1, Eckplatte 2 × 2). Oberkante höchstens DICKE.
##
## ANKER:
##   Bodenplatte ("platte"): vier Kanten in der Reihenfolge der Wege [−X, +Z, +X, −Z]. Eine Mauer (4 lang, läuft
##   entlang ihrer X-Achse) rastet mit ihrer Mittellinie auf eine Kante, Mitte der Mauer = Mitte der Kante
##   (kanten(), mauer_an_platte()).
##   Mauer-Anschluss ("platte_mauer"): Feld „mauer“ = Stelle der Mauer-Mitte im Bezug des Teils, die Mauer läuft
##   entlang der X-Achse des Teils. (0, 0) = Teil liegt mittig unter der Mauer; (0, −Tiefe/2) = die Kante −Z liegt
##   auf der Mittellinie, das Teil liegt auf der Seite +Z (platte_an_mauer()).

const K = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")

## Kachel der Bodenplatten (gleich der Weg-Kachel) und kleinster Teiler für Streifen.
const RASTER := 4.0
const TEILER := 1.0
## Höchste Oberkante einer Platte: Was darauf steht, versinkt nicht sichtbar.
const DICKE := 0.15

const SAND := Color("#e0cf9f")
const MARMOR := Color("#ebe5da")
const RASEN := Color("#9db772")
const MOERTEL := Color("#b5a98f")
const TERRAKOTTA := Color("#cf9a78")

## Typ -> Name, Stufe des Rathauses (1–5), Grundfläche (X, Z); „mauer“ nur bei Mauer-Anschluss-Teilen.
const ARTEN := {
	"platte_kopfstein": {"name": "Kopfsteinpflaster", "stufe": 1},  # i18n: aus
	"platte_dielen": {"name": "Holzdielen", "stufe": 1},  # i18n: aus
	"platte_kies": {"name": "Kiesboden", "stufe": 1},  # i18n: aus
	"platte_sand": {"name": "Sandboden", "stufe": 1},  # i18n: aus
	"platte_rasen": {"name": "Zierrasen", "stufe": 1},  # i18n: aus
	"platte_rasenkante": {"name": "Rasenkante", "stufe": 1},  # i18n: aus
	"platte_trittsteine": {"name": "Trittsteine", "stufe": 1},  # i18n: aus
	"platte_ziegel": {"name": "Ziegelboden", "stufe": 2},  # i18n: aus
	"platte_naturstein": {"name": "Natursteinplatten", "stufe": 2},  # i18n: aus
	"platte_terrakotta": {"name": "Terrakottaboden", "stufe": 2},  # i18n: aus
	"platte_fliesen": {"name": "Fliesenboden", "stufe": 3},  # i18n: aus
	"platte_marmor": {"name": "Marmorplatz", "stufe": 4},  # i18n: aus
	"platte_mosaik": {"name": "Mosaik (Zierplatte)", "stufe": 5},  # i18n: aus
	"mauer_bordkante": {"name": "Bordkante (an der Mauer)", "stufe": 1, "mass": Vector2(4, 1), "mauer": Vector2(0, -0.5)},  # i18n: aus
	"mauer_bohlengang": {"name": "Bohlengang (an der Mauer)", "stufe": 2, "mass": Vector2(4, 2), "mauer": Vector2(0, -1)},  # i18n: aus
	"mauer_sockel": {"name": "Mauersockel (unter der Mauer)", "stufe": 2, "mass": Vector2(4, 2), "mauer": Vector2(0, 0)},  # i18n: aus
	"mauer_eckplatte": {"name": "Eckplatte (unter dem Pfeiler)", "stufe": 2, "mass": Vector2(2, 2), "mauer": Vector2(0, 0)},  # i18n: aus
	"mauer_wehrgang": {"name": "Wehrgang (an der Mauer)", "stufe": 3, "mass": Vector2(4, 2), "mauer": Vector2(0, -1)},  # i18n: aus
}


## Die Einträge für die Registry (dekor.gd), mit allen Pflichtfeldern: name, r, gruppe, lang, kategorie, stufe,
## raster, mass; bei Mauer-Anschluss-Teilen dazu mauer.
static func arten() -> Dictionary:
	var out := {}
	for typ in ARTEN:
		var e: Dictionary = (ARTEN[typ] as Dictionary).duplicate()
		var mass: Vector2 = e.get("mass", Vector2(RASTER, RASTER))
		e["mass"] = mass
		e["raster"] = RASTER
		e["lang"] = mass.x
		e["r"] = mass.x * 0.5
		e["gruppe"] = "platten"
		e["kategorie"] = "platte_mauer" if e.has("mauer") else "platte"
		out[typ] = e
	return out


# --- Anker ------------------------------------------------------------------------

## Dreht einen Punkt (X, Z) wie rotation.y eines Node3D.
static func gedreht(p: Vector2, dreh: float) -> Vector2:
	return Vector2(p.x * cos(dreh) + p.y * sin(dreh), -p.x * sin(dreh) + p.y * cos(dreh))


## Die vier Kanten einer Platte der Grundfläche mass im Bezug des Teils, Reihenfolge [−X, +Z, +X, −Z]:
## {mitte (X, Z), n (nach außen), lang, dreh (rotation.y einer Mauer, die auf der Kante steht)}.
static func kanten(mass: Vector2) -> Array:
	var hx := mass.x * 0.5
	var hz := mass.y * 0.5
	return [
		{"mitte": Vector2(-hx, 0), "n": Vector2(-1, 0), "lang": mass.y, "dreh": PI * 0.5},
		{"mitte": Vector2(0, hz), "n": Vector2(0, 1), "lang": mass.x, "dreh": 0.0},
		{"mitte": Vector2(hx, 0), "n": Vector2(1, 0), "lang": mass.y, "dreh": PI * 0.5},
		{"mitte": Vector2(0, -hz), "n": Vector2(0, -1), "lang": mass.x, "dreh": 0.0},
	]


## Nächster Rasterpunkt für die Mitte einer Platte (Welt, X/Z): Platten der Grundfläche mass liegen so, dass ihre
## Kanten auf dem Raster der Teiler liegen (4 × 4 auf Vielfachen von 4, versetzt um 2, wie die Wege-Kacheln).
static func raster_punkt(p: Vector2, mass := Vector2(RASTER, RASTER)) -> Vector2:
	return Vector2(snappedf(p.x - mass.x * 0.5, mass.x) + mass.x * 0.5, snappedf(p.y - mass.y * 0.5, mass.y) + mass.y * 0.5)


## Mauer magnetisch an die Kante einer liegenden Platte: die Kante, die punkt am nächsten liegt.
## Ergebnis {pos (Welt, Mitte der Mauer), dreh (rotation.y der Mauer), abstand (punkt zur Kantenmitte), kante 0–3}.
static func mauer_an_platte(mass: Vector2, platte_pos: Vector2, platte_dreh: float, punkt: Vector2) -> Dictionary:
	var best := {}
	var liste := kanten(mass)
	for i in liste.size():
		var pos := platte_pos + gedreht(liste[i].mitte, platte_dreh)
		var d := pos.distance_to(punkt)
		if best.is_empty() or d < float(best.abstand):
			best = {"pos": pos, "dreh": platte_dreh + float(liste[i].dreh), "abstand": d, "kante": i}
	return best


## Teil bündig an eine Mauer: anker = Stelle der Mauer-Mitte im Bezug des Teils (Feld „mauer“; bei ganzen
## Platten die Kante −Z). seite +1 legt das Teil auf die Seite +Z der Mauer, −1 auf die andere. versatz schiebt
## es von der Mittellinie weg (z. B. halbe Mauerdicke, wenn es an der Mauerfläche statt darunter enden soll).
## Ergebnis {pos (Welt, Mitte des Teils), dreh (rotation.y)}.
static func platte_an_mauer(anker: Vector2, mauer_pos: Vector2, mauer_dreh: float, seite := 1, versatz := 0.0) -> Dictionary:
	var dreh := mauer_dreh if seite >= 0 else mauer_dreh + PI
	return {"pos": mauer_pos - gedreht(anker - Vector2(0, versatz), dreh), "dreh": dreh}


# --- Bauen ------------------------------------------------------------------------

static func bau(b: K, typ: String) -> void:
	b.saat(typ)
	match typ:
		"platte_kopfstein":
			kopfstein(b)
		"platte_dielen":
			dielen(b)
		"platte_kies":
			kies(b)
		"platte_sand":
			sand(b)
		"platte_rasen":
			rasen(b)
		"platte_rasenkante":
			rasenkante(b)
		"platte_trittsteine":
			trittsteine(b)
		"platte_ziegel":
			ziegel(b)
		"platte_naturstein":
			naturstein(b)
		"platte_terrakotta":
			terrakotta(b)
		"platte_fliesen":
			fliesen(b)
		"platte_marmor":
			marmor(b)
		"platte_mosaik":
			mosaik(b)
		"mauer_bordkante":
			bordkante(b)
		"mauer_bohlengang":
			bohlengang(b)
		"mauer_sockel":
			sockel(b)
		"mauer_eckplatte":
			eckplatte(b)
		"mauer_wehrgang":
			wehrgang(b)


## Unterlage genau in der Grundfläche: Sie schließt die Fugen und reicht bis an die Kante.
static func _bett(b: K, w: float, d: float, col: Color, h := 0.05) -> void:
	b.kasten(Vector3(w, h, d), 0, h * 0.5, 0, col)


## Eine Reihe Pflastersteine entlang X im Verband (jede zweite Reihe um einen halben Stein versetzt).
static func _pflasterreihe(b: K, z: float, tief: float, versetzt: bool, col: Color) -> void:
	if not versetzt:
		for i in 8:
			b.stein(Vector3(0.44 * b.zufall(0.93, 1.0), b.zufall(0.07, 0.105), tief * b.zufall(0.93, 1.0)), -1.75 + i * 0.5, z, b.ton(col, 0.09), b.zufall(-0.05, 0.05))
		return
	for i in 7:
		b.stein(Vector3(0.44 * b.zufall(0.93, 1.0), b.zufall(0.07, 0.105), tief * b.zufall(0.93, 1.0)), -1.5 + i * 0.5, z, b.ton(col, 0.09), b.zufall(-0.05, 0.05))
	for sx in [-1.0, 1.0]:
		b.stein(Vector3(0.2, b.zufall(0.07, 0.1), tief * 0.95), sx * 1.88, z, b.ton(col.darkened(0.04), 0.07))


## Kopfsteinpflaster: kleine, leicht verdrehte Steine im Verband.
static func kopfstein(b: K) -> void:
	_bett(b, 4, 4, K.KIES.darkened(0.1))
	for j in 8:
		_pflasterreihe(b, -1.75 + j * 0.5, 0.44, j % 2 == 1, K.PFLASTER)


## Holzdielen entlang X, je Reihe ein Stoß an anderer Stelle.
static func dielen(b: K) -> void:
	_bett(b, 4, 4, K.DUNKEL.lightened(0.12))
	for j in 8:
		var z := -1.75 + j * 0.5
		var stoss := b.zufall(-1.1, 1.1)
		b.stein(Vector3(stoss + 2.0 - 0.02, b.zufall(0.08, 0.1), 0.46), (stoss - 2.0) * 0.5 + 0.01, z, b.ton(K.HOLZ_HELL, 0.1))
		b.stein(Vector3(2.0 - stoss - 0.02, b.zufall(0.08, 0.1), 0.46), (stoss + 2.0) * 0.5 - 0.01, z, b.ton(K.HOLZ_HELL, 0.1))
		# Nagelköpfe am Stoß.
		for sx in [-0.12, 0.12]:
			b.stein(Vector3(0.05, 0.104, 0.05), stoss + sx, z, K.EISEN.darkened(0.1))


## Kiesboden: flache Felder in wechselndem Ton, darauf einzelne Kiesel.
static func kies(b: K) -> void:
	_bett(b, 4, 4, K.KIES.darkened(0.08))
	for i in 4:
		for j in 4:
			var h := 0.056 + 0.006 * ((i * 2 + j) % 3)
			b.kasten(Vector3(1, h, 1), -1.5 + i, h * 0.5, -1.5 + j, b.ton(K.KIES, 0.05))
	for k in 36:
		b.stein(Vector3(b.zufall(0.08, 0.17), b.zufall(0.03, 0.05), b.zufall(0.07, 0.13)), b.zufall(-1.85, 1.85), b.zufall(-1.85, 1.85), b.ton(K.KIES.lightened(0.2), 0.14), b.zufall(0.0, 3.0), 0.055)


## Sandboden: heller Sand mit flachen Rippen, ein paar Kiesel und Muscheln.
static func sand(b: K) -> void:
	_bett(b, 4, 4, SAND.darkened(0.06), 0.06)
	for k in 9:
		var lang := b.zufall(1.0, 2.2)
		var z := -1.7 + k * 0.42
		b.kasten(Vector3(lang, 0.014, 0.17), b.zufall(-1.85 + lang * 0.5, 1.85 - lang * 0.5), 0.066, z, SAND.lightened(0.07), Vector3(0, b.zufall(-0.06, 0.06), 0))
		b.kasten(Vector3(lang * 0.6, 0.01, 0.1), b.zufall(-1.3, 1.3), 0.064, z + 0.2, SAND.darkened(0.12), Vector3(0, b.zufall(-0.06, 0.06), 0))
	for k in 7:
		b.stein(Vector3(0.11, 0.04, 0.09), b.zufall(-1.8, 1.8), b.zufall(-1.8, 1.8), b.ton(K.KIES.lightened(0.1), 0.1), b.zufall(0.0, 3.0), 0.058)
	for k in 3:
		b.kugel(0.07, b.zufall(-1.6, 1.6), 0.07, b.zufall(-1.6, 1.6), K.CREME, Vector3(1, 0.45, 0.8), 5, 2)


## Gemähter Rasen in Bahnen (entlang X).
static func _rasenbahnen(b: K, von: float, bis: float) -> void:
	var n := int(round((bis - von) / 0.5))
	for j in n:
		var tief := (bis - von) / n
		b.kasten(Vector3(4, 0.065, tief), 0, 0.0325, von + (j + 0.5) * tief, RASEN.lightened(0.05) if j % 2 == 0 else RASEN.darkened(0.03))


static func _gaenseblumen(b: K, anzahl: int, von: float) -> void:
	for k in anzahl:
		b.stein(Vector3(0.07, 0.012, 0.07), b.zufall(-1.8, 1.8), b.zufall(von + 0.2, 1.8), K.CREME, b.zufall(0.0, 1.5), 0.065)


## Zierrasen: gemähte Bahnen, ein paar Gänseblümchen.
static func rasen(b: K) -> void:
	_bett(b, 4, 4, RASEN.darkened(0.1))
	_rasenbahnen(b, -2.0, 2.0)
	_gaenseblumen(b, 9, -2.0)


## Rasenkante: Rasen mit einer Steinkante an der Kante −Z (dort schließt Pflaster oder eine Mauer an).
static func rasenkante(b: K) -> void:
	_bett(b, 4, 4, RASEN.darkened(0.1))
	_rasenbahnen(b, -1.5, 2.0)
	b.kasten(Vector3(4, 0.05, 0.14), 0, 0.025, -1.56, K.ERDE.darkened(0.2))
	for i in 5:
		b.stein(Vector3(0.76, b.zufall(0.11, 0.135), 0.34), -1.6 + i * 0.8, -1.81, b.ton(K.PFLASTER, 0.07))
	_gaenseblumen(b, 6, -1.5)


## Trittsteine im Rasen, von der Kante −X zur Kante +X (Abstand 0,8: läuft über die Kacheln weiter).
static func trittsteine(b: K) -> void:
	_bett(b, 4, 4, RASEN.darkened(0.1))
	for i in 4:
		for j in 4:
			b.kasten(Vector3(1, 0.06, 1), -1.5 + i, 0.03, -1.5 + j, b.ton(RASEN, 0.035))
	for i in 5:
		var z := b.zufall(-0.16, 0.16)
		b.walze(0.27, 0.31, 0.05, -1.6 + i * 0.8, 0.085, z, b.ton(K.PFLASTER, 0.07), 7, Vector3(0, b.zufall(0.0, 1.0), 0))
	_gaenseblumen(b, 5, -2.0)


## Ziegelboden im Flechtverband: je Feld zwei Ziegel, Feld um Feld gedreht.
static func ziegel(b: K) -> void:
	_bett(b, 4, 4, MOERTEL)
	var feld := 4.0 / 6.0
	for i in 6:
		for j in 6:
			var x := -2.0 + (i + 0.5) * feld
			var z := -2.0 + (j + 0.5) * feld
			var quer := (i + j) % 2 == 0
			for k in 2:
				var o := (k - 0.5) * feld * 0.5
				var gr := Vector3(feld - 0.05, b.zufall(0.075, 0.095), feld * 0.5 - 0.045)
				if quer:
					b.stein(gr, x, z + o, b.ton(K.ZIEGEL.lightened(0.1), 0.1))
				else:
					b.stein(Vector3(gr.z, gr.y, gr.x), x + o, z, b.ton(K.ZIEGEL.lightened(0.1), 0.1))


## Natursteinplatten: Bahnen verschiedener Tiefe, Platten verschiedener Breite, graue und warme Töne.
static func naturstein(b: K) -> void:
	_bett(b, 4, 4, K.KIES.darkened(0.14))
	var tiefen := [1.1, 0.8, 1.2, 0.9]
	var z := -2.0
	for j in 4:
		var n := 3 + (j % 2)
		var schnitte: Array[float] = [-2.0]
		for i in n - 1:
			schnitte.append(-2.0 + 4.0 * (i + 1) / n + b.zufall(-0.28, 0.28))
		schnitte.append(2.0)
		var tief: float = tiefen[j]
		for i in n:
			var w := schnitte[i + 1] - schnitte[i]
			b.stein(Vector3(w - 0.07, b.zufall(0.08, 0.11), tief - 0.07), (schnitte[i] + schnitte[i + 1]) * 0.5, z + tief * 0.5, b.ton(K.STEIN.lerp(K.FELS, b.zufall(0.0, 0.4)), 0.05))
		z += tief


## Terrakottaboden: große Platten, an den Kreuzungen kleine dunkle Einleger.
static func terrakotta(b: K) -> void:
	_bett(b, 4, 4, MOERTEL.darkened(0.06))
	for i in 4:
		for j in 4:
			b.stein(Vector3(0.94, b.zufall(0.075, 0.09), 0.94), -1.5 + i, -1.5 + j, b.ton(TERRAKOTTA, 0.07))
	for i in 3:
		for j in 3:
			b.stein(Vector3(0.27, 0.1, 0.27), -1.0 + i, -1.0 + j, K.ZIEGEL.darkened(0.2), PI * 0.25)


## Fliesenboden im Schachbrett (acht Fliesen je Kante: Das Muster läuft über die Kacheln weiter).
static func fliesen(b: K) -> void:
	_bett(b, 4, 4, MOERTEL.lightened(0.1))
	for i in 8:
		for j in 8:
			b.stein(Vector3(0.46, 0.085, 0.46), -1.75 + i * 0.5, -1.75 + j * 0.5, b.ton(K.CREME if (i + j) % 2 == 0 else TERRAKOTTA.darkened(0.08), 0.035))


## Marmorplatz: Rahmen aus rosagrauem Stein, vier große helle Platten mit Adern, in der Mitte ein Einleger in
## der Farbe des Volks.
static func marmor(b: K) -> void:
	_bett(b, 4, 4, MARMOR.darkened(0.3))
	var band := Color("#c9b7ae")
	for sz in [-1.0, 1.0]:
		for i in 4:
			b.stein(Vector3(0.96, 0.09, 0.36), -1.5 + i, sz * 1.8, b.ton(band, 0.04))
	for sx in [-1.0, 1.0]:
		for i in 3:
			b.stein(Vector3(0.36, 0.09, 1.02), sx * 1.8, (i - 1) * 1.066, b.ton(band, 0.04))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(1.55, 0.085, 1.55), sx * 0.8, sz * 0.8, b.ton(MARMOR, 0.025))
			for k in 2:
				b.kasten(Vector3(b.zufall(0.5, 1.0), 0.008, 0.035), sx * 0.8 + b.zufall(-0.25, 0.25), 0.087, sz * 0.8 + b.zufall(-0.4, 0.4), MARMOR.darkened(0.13), Vector3(0, b.zufall(-0.9, 0.9), 0))
	b.stein(Vector3(0.66, 0.1, 0.66), 0, 0, b.s.akzent.lerp(MARMOR, 0.4), PI * 0.25)
	b.walze(0.13, 0.13, 0.11, 0, 0.055, 0, K.GOLD, 8)


## Mosaik: Rand aus kleinen Steinen, Steinring, achtstrahliger Stern, in der Mitte das Symbol des Volks.
static func mosaik(b: K) -> void:
	_bett(b, 4, 4, MOERTEL.darkened(0.1))
	var farbe: Color = b.s.akzent.lerp(K.CREME, 0.3)
	var gold := K.GOLD.lerp(K.CREME, 0.25)
	var rand := [K.CREME, farbe, K.CREME, gold]
	for i in 10:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(0.36, 0.085, 0.36), -1.8 + i * 0.4, sz * 1.8, b.ton(rand[i % 4], 0.04))
	for i in 8:
		for sx in [-1.0, 1.0]:
			b.stein(Vector3(0.36, 0.085, 0.36), sx * 1.8, -1.4 + i * 0.4, b.ton(rand[(i + 1) % 4], 0.04))
	b.stein(Vector3(3.18, 0.07, 3.18), 0, 0, K.CREME.darkened(0.05))
	for i in 16:
		var w := TAU * i / 16.0
		b.stein(Vector3(0.44, 0.09, 0.26), cos(w) * 1.36, sin(w) * 1.36, b.ton(farbe.darkened(0.06) if i % 2 == 0 else K.STEIN, 0.04), -w + PI * 0.5)
	for i in 8:
		var w := TAU * i / 8.0
		b.auf(K.at(0, 0.09, 0, Vector3(0, -w - PI * 0.5, 0)))
		b.keil(Vector3(0.46, 0.84, 0.03), 0, 0, -0.66, farbe if i % 2 == 0 else gold, Vector3(-PI * 0.5, 0, 0))
		b.zu()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(0.3, 0.09, 0.3), sx * 1.3, sz * 1.3, gold, PI * 0.25)
	b.walze(0.36, 0.36, 0.1, 0, 0.05, 0, b.s.stein.lightened(0.1), 8)
	b.symbol(0, 0.118, 0, 0.36, b.s.akzent.darkened(0.08), true)


# --- Mauer-Anschluss --------------------------------------------------------------

## Bordkante, 4 × 1: Die Mauer steht auf der Kante −Z. Randsteine an der Mauer, davor eine Rinne aus Kopfsteinen.
static func bordkante(b: K) -> void:
	_bett(b, 4, 1, K.KIES.darkened(0.12))
	b.kasten(Vector3(4, 0.08, 0.42), 0, 0.04, -0.29, b.s.stein.darkened(0.24))
	for i in 5:
		b.stein(Vector3(0.77, b.zufall(0.115, 0.135), 0.36), -1.6 + i * 0.8, 0.1, b.ton(b.s.stein.darkened(0.08), 0.06))
	for i in 10:
		b.stein(Vector3(0.36, b.zufall(0.07, 0.09), 0.19), -1.8 + i * 0.4, 0.39, b.ton(K.PFLASTER, 0.08))


## Bohlengang, 4 × 2: Die Mauer steht auf der Kante −Z. Bohlen quer zur Mauer, außen ein Randbalken.
static func bohlengang(b: K) -> void:
	_bett(b, 4, 2, K.ERDE.darkened(0.3))
	for i in 10:
		b.stein(Vector3(0.37, b.zufall(0.08, 0.1), 1.74), -1.8 + i * 0.4, -0.05, b.ton(b.s.planke, 0.09), 0.0, 0.03)
	b.kasten(Vector3(4, 0.14, 0.17), 0, 0.07, 0.915, b.s.holz)
	for i in 5:
		b.stein(Vector3(0.07, 0.15, 0.07), -1.6 + i * 0.8, 0.915, K.EISEN.darkened(0.1))


## Mauersockel, 4 × 2: liegt mittig unter der Mauer und schaut auf beiden Seiten als Quaderreihe hervor.
static func sockel(b: K) -> void:
	_bett(b, 4, 2, b.s.stein.darkened(0.32))
	b.kasten(Vector3(4, 0.1, 0.8), 0, 0.05, 0, b.s.stein.darkened(0.22))
	for sz in [-1.0, 1.0]:
		for i in 5:
			b.stein(Vector3(0.77, b.zufall(0.115, 0.14), 0.6), -1.6 + i * 0.8, sz * 0.69, b.ton(b.s.stein.darkened(0.1), 0.06))


## Eckplatte, 2 × 2: liegt unter Pfeilern, Ecken und Mauerenden und deckt dort die Stöße der Streifen.
static func eckplatte(b: K) -> void:
	_bett(b, 2, 2, b.s.stein.darkened(0.32))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.stein(Vector3(0.42, 0.1, 0.42), sx * 0.78, sz * 0.78, b.ton(b.s.stein.darkened(0.12), 0.05))
	b.walze(0.9, 0.97, 0.13, 0, 0.065, 0, b.s.stein.darkened(0.06), 8)
	b.walze(0.62, 0.66, 0.018, 0, 0.139, 0, b.s.stein.darkened(0.2), 8)


## Wehrgang, 4 × 2: Die Mauer steht auf der Kante −Z. Gepflasterter Gang, außen eine Reihe Randsteine.
static func wehrgang(b: K) -> void:
	_bett(b, 4, 2, K.KIES.darkened(0.1))
	for j in 4:
		_pflasterreihe(b, -0.8 + j * 0.4, 0.36, j % 2 == 1, K.PFLASTER.darkened(0.03))
	for i in 5:
		b.stein(Vector3(0.77, b.zufall(0.12, 0.14), 0.31), -1.6 + i * 0.8, 0.82, b.ton(b.s.stein.darkened(0.12), 0.06))
