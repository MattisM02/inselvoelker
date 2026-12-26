extends RefCounted
## Aufbau-Inhalt, Gebäude: gemeinsame Bauteile der Ausbau-Stufen (g_ausbau_*.gd) – Banner, Fahnen, Zinnen,
## Steinfugen, Ecksteine, Erker, Gauben, Bögen, Uhr. Alles aus dem Baukasten (g_kit.gd): flache Flächen, Farbe je
## Ecke, keine Texturen. Wände blicken nach +Z; für andere Seiten dreht der Aufrufer den Bezug (b.auf).

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")


## Wandbanner: kurze Stange, Tuch in Volksfarbe mit Spitze und Goldborte. y = Oberkante, l = Länge des Tuchs.
static func banner(b: Kit, x: float, y: float, z: float, l: float, w := 0.5) -> void:
	b.kasten(Vector3(w + 0.14, 0.07, 0.08), x, y, z + 0.03, b.s.holz)
	b.kasten(Vector3(w, l, 0.04), x, y - l * 0.5 - 0.02, z + 0.01, b.s.akzent)
	b.keil(Vector3(w, 0.3, 0.04), x, y - l - 0.17, z + 0.01, b.s.akzent, Vector3(0, 0, PI))
	b.kasten(Vector3(w, 0.07, 0.05), x, y - l * 0.78, z + 0.012, Kit.GOLD)


## Fahne in Volksfarbe mit Goldstreifen: Stange ab Höhe y, Tuch zeigt nach +X. g = Größe des Tuchs (1 = Kit.fahne).
static func fahne(b: Kit, x: float, y: float, z: float, h := 1.8, g := 1.4) -> void:
	b.kasten(Vector3(0.08, h, 0.08), x, y + h * 0.5, z, b.s.holz)
	b.kasten(Vector3(0.8 * g, 0.45 * g, 0.04), x + 0.03 + 0.4 * g, y + h - 0.26 * g, z, b.s.akzent)
	b.keil(Vector3(0.45 * g, 0.3 * g, 0.04), x + 0.03 + 0.95 * g, y + h - 0.26 * g, z, b.s.akzent, Vector3(0, 0, -PI * 0.5))
	b.kasten(Vector3(0.8 * g, 0.07 * g, 0.05), x + 0.03 + 0.4 * g, y + h - 0.26 * g, z, Kit.GOLD)
	b.kugel(0.09, x, y + h + 0.06, z, Kit.GOLD, Vector3.ONE, 5, 2)


## Wimpel: dünne Stange mit dreieckigem Tuch nach +X und Goldknopf.
static func wimpel(b: Kit, x: float, y: float, z: float, h := 0.9) -> void:
	b.kasten(Vector3(0.05, h, 0.05), x, y + h * 0.5, z, b.s.holz)
	b.keil(Vector3(0.3, 0.6, 0.03), x + 0.32, y + h - 0.17, z, b.s.akzent, Vector3(0, 0, -PI * 0.5))
	b.kugel(0.06, x, y + h + 0.04, z, Kit.GOLD, Vector3.ONE, 5, 2)


## Goldener Knauf auf einer Dachspitze.
static func knauf(b: Kit, x: float, y: float, z: float, r := 0.12) -> void:
	b.kugel(r, x, y, z, Kit.GOLD, Vector3.ONE, 5, 2)


## Rundschild an einer Wand: Scheibe in farbe, Holzrand und goldener Buckel.
static func schild(b: Kit, x: float, y: float, z: float, r: float, farbe: Color) -> void:
	b.walze(r, r, 0.05, x, y, z, Kit.HOLZ_HELL.darkened(0.2), 8, Vector3(PI * 0.5, 0, 0))
	b.walze(r * 0.86, r * 0.86, 0.07, x, y, z, farbe, 8, Vector3(PI * 0.5, 0, 0))
	b.kugel(r * 0.26, x, y, z + 0.04, Kit.GOLD, Vector3(1, 1, 0.6), 5, 2)


## Lagerfugen: n dünne, dunklere Bänder um einen Kasten (w × d) mit Mitte (x, z); das erste bei y0, Abstand dy.
static func fugen(b: Kit, w: float, d: float, y0: float, n: int, dy: float, col: Color, x := 0.0, z := 0.0) -> void:
	for k in n:
		b.kasten(Vector3(w + 0.03, 0.04, d + 0.03), x, y0 + dy * k, z, col)


## Ecksteine an den vier Ecken eines Kastens (halbe Breite hx, halbe Tiefe hz): n je Ecke ab y0 im Abstand dy.
## vorn = true setzt sie nur an die beiden vorderen Ecken (+Z).
static func ecksteine(b: Kit, hx: float, hz: float, y0: float, n: int, dy: float, col: Color, g := 0.34, x := 0.0, z := 0.0, vorn := false) -> void:
	for sx in [-1.0, 1.0]:
		for sz in ([1.0] if vorn else [-1.0, 1.0]):
			for k in n:
				b.kasten(Vector3(g, minf(0.32, dy * 0.45), g), x + sx * (hx - g * 0.5 + 0.03), y0 + dy * k, z + sz * (hz - g * 0.5 + 0.03), col)


## Zinnenkranz auf einem Rechteck (halbe Breite hx, halbe Tiefe hz, Mitte der Zinnen): nx Zinnen je Längsseite
## (mit den Ecken), nz je Querseite (ohne die Ecken gezählt werden nz - 2 gesetzt). y = Unterkante.
static func zinnen(b: Kit, hx: float, hz: float, y: float, nx: int, nz: int, col: Color, h := 0.55, t := 0.24, kappe := true, x0 := 0.0, z0 := 0.0) -> void:
	var bx := 2.0 * hx / (2.0 * nx - 1.0)
	var bz := 2.0 * hz / (2.0 * nz - 1.0)
	for sd in [-1.0, 1.0]:
		for k in nx:
			var x := -hx + bx * 0.5 + k * (2.0 * hx - bx) / maxf(1.0, nx - 1.0)
			b.kasten(Vector3(bx, h, t), x0 + x, y + h * 0.5, z0 + sd * hz, col)
			if kappe:
				b.kasten(Vector3(bx + 0.07, 0.07, t + 0.07), x0 + x, y + h + 0.03, z0 + sd * hz, col.darkened(0.16))
		for k in range(1, nz - 1):
			var z := -hz + bz * 0.5 + k * (2.0 * hz - bz) / maxf(1.0, nz - 1.0)
			b.kasten(Vector3(t, h, bz), x0 + sd * hx, y + h * 0.5, z0 + z, col.darkened(0.04))
			if kappe:
				b.kasten(Vector3(t + 0.07, 0.07, bz + 0.07), x0 + sd * hx, y + h + 0.03, z0 + z, col.darkened(0.18))


## Kragsteine unter einer vorkragenden Platte: n je Seite rund um ein Quadrat (hw = halbe Breite der Wand).
static func kragsteine(b: Kit, hw: float, y: float, n: int, col: Color, aus := 0.3, x0 := 0.0, z0 := 0.0) -> void:
	for sd in [-1.0, 1.0]:
		for k in n:
			var o := -hw + (k + 0.5) * 2.0 * hw / n
			b.kasten(Vector3(0.24, 0.3, aus), x0 + o, y, z0 + sd * (hw + aus * 0.5), col)
			b.kasten(Vector3(aus, 0.3, 0.24), x0 + sd * (hw + aus * 0.5), y, z0 + o, col)


## Schießscharte: dunkler Schlitz mit hellem Sturz und Sims.
static func scharte(b: Kit, x: float, y: float, z: float, h := 0.6) -> void:
	b.kasten(Vector3(0.16, h, 0.1), x, y, z, Kit.DUNKEL)
	b.kasten(Vector3(0.36, 0.08, 0.14), x, y - h * 0.5 - 0.04, z, b.s.stein.lightened(0.07))
	b.kasten(Vector3(0.36, 0.08, 0.14), x, y + h * 0.5 + 0.04, z, b.s.stein.lightened(0.07))


## Schlichtes Lichtfenster (zwei Bauteile weniger als Kit.fenster): Rahmen, warme Scheibe, Mittelsprosse, Sims.
static func licht(b: Kit, x: float, y: float, z: float, w := 0.4, h := 0.6) -> void:
	b.kasten(Vector3(w + 0.14, h + 0.14, 0.07), x, y, z, b.s.holz)
	b.kasten(Vector3(w, h, 0.09), x, y, z, Kit.FENSTER)
	b.kasten(Vector3(0.04, h, 0.11), x, y, z, b.s.holz)
	b.kasten(Vector3(w + 0.26, 0.06, 0.16), x, y - h * 0.5 - 0.1, z + 0.02, b.s.holz.lightened(0.14))


## Rundbogen: dunkle Öffnung (oder Torblatt in col) mit rundem Kopf, heller Schlussstein. y0 = Unterkante,
## w Breite, h Höhe bis zum Scheitel.
static func bogen(b: Kit, x: float, y0: float, z: float, w: float, h: float, col := Kit.DUNKEL) -> void:
	var r := w * 0.5
	b.kasten(Vector3(w, h - r, 0.1), x, y0 + (h - r) * 0.5, z, col)
	b.walze(r, r, 0.1, x, y0 + h - r, z, col, 6, Vector3(PI * 0.5, 0, 0))
	b.kasten(Vector3(0.2, 0.24, 0.14), x, y0 + h + 0.06, z, b.s.stein.lightened(0.1))


## Erker auf zwei Knaggen: Fachwerkkasten mit Fenster und kleinem Giebeldach. y = Unterkante, t = Ausladung.
static func erker(b: Kit, x: float, y: float, z: float, w := 1.0, h := 1.1, t := 0.5) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.12, 0.55, 0.12), x + sx * (w * 0.5 - 0.1), y - 0.16, z + t * 0.42, b.s.holz, Vector3(0.7, 0, 0))
		b.kasten(Vector3(0.1, h, 0.1), x + sx * (w * 0.5 - 0.03), y + 0.1 + h * 0.5, z + t - 0.03, b.s.holz)
	b.kasten(Vector3(w + 0.1, 0.1, t + 0.06), x, y + 0.05, z + t * 0.5, b.s.holz)
	b.kasten(Vector3(w, h, t), x, y + 0.1 + h * 0.5, z + t * 0.5, b.s.putz)
	licht(b, x, y + 0.1 + h * 0.56, z + t + 0.01, w * 0.42, h * 0.46)
	b.keil(Vector3(w + 0.26, 0.5, t + 0.2), x, y + 0.1 + h + 0.25, z + t * 0.5 + 0.04, b.s.dach2)
	b.kasten(Vector3(w + 0.2, 0.06, t + 0.14), x, y + 0.13 + h, z + t * 0.5 + 0.03, b.s.holz)


## Gaube auf einem Dach, Fenster nach +Z: y = Unterkante, z = Vorderkante.
static func gaube(b: Kit, x: float, y: float, z: float, w := 0.8, tiefe := 0.8) -> void:
	b.kasten(Vector3(w, 0.6, tiefe), x, y + 0.3, z - tiefe * 0.5, b.s.putz)
	b.kasten(Vector3(w * 0.5, 0.36, 0.08), x, y + 0.3, z + 0.01, Kit.FENSTER)
	b.kasten(Vector3(0.04, 0.36, 0.1), x, y + 0.3, z + 0.01, b.s.holz)
	b.keil(Vector3(w + 0.3, 0.45, tiefe + 0.2), x, y + 0.82, z - tiefe * 0.5 + 0.03, b.s.dach2)


## Uhr an einer Wand: goldener Reif, helles Blatt, zwei Zeiger.
static func uhr(b: Kit, x: float, y: float, z: float, r := 0.42) -> void:
	b.walze(r, r, 0.06, x, y, z, Kit.GOLD.darkened(0.1), 6, Vector3(PI * 0.5, 0, 0))
	b.walze(r * 0.8, r * 0.8, 0.08, x, y, z, Kit.WOLLE, 6, Vector3(PI * 0.5, 0, 0))
	b.kasten(Vector3(0.06, r * 0.6, 0.03), x, y + r * 0.26, z + 0.05, Kit.DUNKEL)
	b.kasten(Vector3(r * 0.42, 0.06, 0.03), x + r * 0.18, y, z + 0.05, Kit.DUNKEL)


## Treppengiebel an einer Giebelwand quer zu X (bei x): d = Tiefe des Hauses entlang Z, y = Traufhöhe, hr = Höhe
## des Firsts darüber. Die Stufen stehen etwas über die Dachfläche hinaus.
static func treppengiebel(b: Kit, x: float, y: float, d: float, hr: float, col: Color, n := 4, dicke := 0.3, z := 0.0) -> void:
	for k in n:
		var br := (d + 0.7) * (1.0 - float(k) / n)
		b.kasten(Vector3(dicke, hr / n + 0.3, br), x, y + hr * (k + 0.5) / n + 0.15, z, col.darkened(0.03 * (k % 2)))
		b.kasten(Vector3(dicke + 0.08, 0.07, br + 0.08), x, y + hr * (k + 1.0) / n + 0.33, z, col.darkened(0.2))


## Freitreppe: n Stufen der Breite w, die von der Wand bei z nach +Z hinunterlaufen. y0 = Höhe des Bodens.
static func freitreppe(b: Kit, x: float, z: float, w: float, n: int, stufe_h := 0.15, tritt := 0.3, y0 := 0.0) -> void:
	for k in n:
		var h := stufe_h * (n - k)
		b.kasten(Vector3(w, h, tritt), x, y0 + h * 0.5, z + tritt * (k + 0.5), b.s.stein.darkened(0.05 + 0.05 * (k % 2)))


## Steinsäule mit Fuß und Kopf.
static func saeule(b: Kit, x: float, z: float, y0: float, h: float, r := 0.14) -> void:
	b.kasten(Vector3(r * 2.8, 0.12, r * 2.8), x, y0 + 0.06, z, b.s.stein.darkened(0.1))
	b.walze(r * 0.88, r, h - 0.24, x, y0 + h * 0.5, z, b.s.stein.lightened(0.06), 7)
	b.kasten(Vector3(r * 2.6, 0.12, r * 2.6), x, y0 + h - 0.06, z, b.s.stein.darkened(0.1))


## Laterne auf einem Pfahl.
static func laterne(b: Kit, x: float, z: float, h := 1.9) -> void:
	b.kasten(Vector3(0.08, h, 0.08), x, h * 0.5, z, b.s.holz)
	b.kasten(Vector3(0.2, 0.26, 0.2), x, h + 0.13, z, Kit.FENSTER)
	b.walze(0.0, 0.2, 0.16, x, h + 0.34, z, Kit.EISEN, 4, Vector3(0, PI * 0.25, 0))


## Blumenkasten unter einem Fenster: Brettkasten mit drei Blüten.
static func blumen(b: Kit, x: float, y: float, z: float, farbe: Color) -> void:
	b.kasten(Vector3(0.7, 0.14, 0.2), x, y, z, b.s.holz.lightened(0.1))
	for k in 3:
		b.kugel(0.09, x - 0.22 + 0.22 * k, y + 0.13, z, farbe if k != 1 else Color("#f1e7cf"), Vector3.ONE, 5, 2)


## Gemauerter Kamin von unten bis oben mit Kopf (Kit.kaminkopf); gibt die Stelle des Rauchs zurück.
static func kamin(b: Kit, x: float, z: float, unten: float, oben: float, g := 0.48) -> Vector3:
	b.kasten(Vector3(g, oben - unten, g), x, (oben + unten) * 0.5, z, b.s.stein.darkened(0.14))
	kaminkopf(b, x, oben, z)
	return Vector3(x, oben + 0.3, z)


# --- Sparsame Bauteile ------------------------------------------------------------
# Die Ausbau-Stufen sind größer als die Grundmodelle und tragen mehr Schmuck. Damit sie im Dreiecks-Budget
# bleiben, haben Dach, Haus und Fenster hier schlankere Fassungen: gleiche Maße und Farben wie im Baukasten, aber
# ohne die Kleinteile, die man aus der Spielkamera nicht sieht (Sparrenköpfe, Schwelle, Quersprosse, Ladenleisten).

## Fenster wie Kit.fenster, aber aus vier statt sechs Bauteilen (mit Läden sechs statt zwölf).
static func fenster(b: Kit, x: float, y: float, z: float, seite := 1.0, laeden := false) -> void:
	var holz: Color = b.s.holz
	b.kasten(Vector3(0.66, 0.7, 0.08), x, y, z, holz)
	b.kasten(Vector3(0.5, 0.54, 0.1), x, y, z, Kit.FENSTER)
	b.kasten(Vector3(0.05, 0.54, 0.12), x, y, z, holz)
	b.kasten(Vector3(0.8, 0.07, 0.2), x, y - 0.385, z + seite * 0.03, holz.lightened(0.14))
	if laeden:
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 0.68, 0.06), x + sx * 0.44, y, z + seite * 0.01, b.s.akzent.darkened(0.06))


## Sparsames Fenster an einer runden Wand: um die Mitte gedreht (winkel 0 = vorn), abstand = Radius der Wand.
static func fenster_um(b: Kit, winkel: float, y: float, abstand: float, laeden := false) -> void:
	b.auf(Kit.at(0, 0, 0, Vector3(0, winkel, 0)))
	fenster(b, 0, y, abstand, 1.0, laeden)
	b.zu()


## Kleines Fenster aus zwei Bauteilen (Rahmen, warme Scheibe) für Rückwände, Türmchen und Laternen.
static func luke(b: Kit, x: float, y: float, z: float, w := 0.34, h := 0.56) -> void:
	b.kasten(Vector3(w + 0.14, h + 0.14, 0.07), x, y, z, b.s.holz)
	b.kasten(Vector3(w, h, 0.09), x, y, z, Kit.FENSTER)


## Satteldach (First entlang X) wie Kit.satteldach, aber mit höchstens fünf Schindelreihen je Seite und ohne
## Sparrenköpfe.
static func satteldach(b: Kit, w: float, d: float, y: float, hr: float, col: Color, ueber := 0.3, dicke := 0.14) -> void:
	var halb := d * 0.5 + ueber
	var steig := hr / (d * 0.5)
	var ang := atan(steig)
	var lang := halb / cos(ang)
	var breit := w + ueber * 2.0
	var n := clampi(int(round(lang / 0.55)), 3, 5)
	for sz in [-1.0, 1.0]:
		var c: Color = col if sz > 0.0 else col.darkened(0.06)
		b.kasten(Vector3(breit - 0.06, dicke * 0.6, lang - 0.04), 0, y + hr - steig * halb * 0.5 + dicke * 0.3, sz * halb * 0.5, c.darkened(0.14), Vector3(sz * ang, 0, 0))
		for k in n:
			var t := (k + 0.5) / n
			b.kasten(Vector3(breit, dicke * 0.55, lang / n * 1.1), 0, y + hr - steig * halb * t + dicke * 0.66, sz * halb * t, c.darkened(0.05 * (k % 2)), Vector3(sz * (ang - 0.13), 0, 0))
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.07, 0.2, lang + 0.06), sx * (breit * 0.5 + 0.02), y + hr - steig * halb * 0.5 + 0.02, sz * halb * 0.5, b.s.holz, Vector3(sz * ang, 0, 0))
	b.walze(0.13, 0.13, breit + 0.1, 0, y + hr + dicke * 0.72, 0, col.darkened(0.16), 6, Vector3(0, 0, PI * 0.5))


## Haus wie Kit.haus (First entlang X, Tür und Fenster vorn bei +Z), mit sparsamem Dach und sparsamen Fenstern.
## Optionen wie Kit.haus: sockel, wand, dach, giebel, ueber, fachwerk, tuer, tor, fenster[], fenster_y, kamin,
## stein, laeden; dazu balken (false: keine Eckpfosten und kein Rähm, für gemauerte Geschosse).
static func haus(b: Kit, w: float, d: float, h: float, hr: float, o := {}) -> void:
	var sk: float = o.get("sockel", 0.25)
	var wand: Color = o.get("wand", b.s.putz)
	var holz: Color = b.s.holz
	var stein: Color = o.get("stein", b.s.stein)
	b.kasten(Vector3(w + 0.3, sk, d + 0.3), 0, sk * 0.5, 0, stein)
	if o.get("balken", true):
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.18, h, 0.18), sx * (w * 0.5 - 0.03), sk + h * 0.5, sz * (d * 0.5 - 0.03), holz)
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(w + 0.14, 0.16, 0.18), 0, sk + h - 0.08, sz * (d * 0.5 - 0.03), holz)
	b.kasten(Vector3(w, h, d), 0, sk + h * 0.5, 0, wand)
	b.keil(Vector3(d, hr, w), 0, sk + h + hr * 0.5, 0, o.get("giebel", wand), Vector3(0, PI * 0.5, 0))
	satteldach(b, w, d, sk + h, hr, o.get("dach", b.s.dach), o.get("ueber", 0.3))
	var vorn := d * 0.5 + 0.02
	if o.get("fachwerk", false):
		b.kasten(Vector3(w, 0.12, 0.1), 0, sk + h * 0.5, vorn - 0.03, holz)
		var n := maxi(2, int(round(w / 1.2)))
		for k in range(1, n):
			b.kasten(Vector3(0.13, h, 0.1), -w * 0.5 + w * k / n, sk + h * 0.5, vorn - 0.03, holz)
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.12, d), sx * (w * 0.5 + 0.01), sk + h * 0.5, 0, holz)
			b.kasten(Vector3(0.1, hr * 0.9, 0.13), sx * (w * 0.5 + 0.01), sk + h + hr * 0.45, 0, holz)
			b.kasten(Vector3(0.1, 0.62, 0.1), sx * (w * 0.5 - 0.3), sk + h - 0.3, vorn - 0.03, holz, Vector3(0, 0, sx * 0.78))
	if o.get("tuer") != null:
		b.tuer(o.tuer, sk, vorn, o.get("tor", 0.85), minf(1.75, h - 0.15), sk + h)
	var laeden: bool = o.get("laeden", wand == b.s.putz)
	var fy: float = o.get("fenster_y", sk + h * 0.62)
	var erstes := true
	for fx in o.get("fenster", []):
		fenster(b, fx, fy, vorn, 1.0, laeden)
		if erstes:
			luke(b, -fx, fy, -vorn, 0.5, 0.54)
			erstes = false
	if o.get("kamin") != null:
		var kp: Vector2 = o.kamin
		var oben := sk + h + hr + 0.45
		b.kasten(Vector3(0.48, oben - sk - h, 0.48), kp.x, (oben + sk + h) * 0.5, kp.y, b.s.stein.darkened(0.14))
		kaminkopf(b, kp.x, oben, kp.y)


## Haus mit dem Giebel nach vorn (First entlang Z) wie Kit.giebelhaus: Tür und Fenster setzt man selbst an die
## Giebelwand. kamin steht im Bezug des gedrehten Hauses: Vector2(a, b) landet bei x = b, z = -a.
static func giebelhaus(b: Kit, w: float, d: float, h: float, hr: float, o := {}) -> void:
	var p := o.duplicate()
	p["tuer"] = null
	p.erase("fenster")
	b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5, 0)))
	haus(b, d, w, h, hr, p)
	b.zu()


## Spitzhelm oder Kegeldach in zwei Lagen (Kit.kegeldach hat drei und einen Traufring); Mitte bei (x, y, z).
static func helm(b: Kit, r: float, h: float, x: float, y: float, z: float, col: Color, seg := 8, rot := Vector3.ZERO) -> void:
	b.walze(r * 0.5, r, h * 0.5, x, y - h * 0.25, z, col, seg, rot)
	b.walze(0.0, r * 0.57, h * 0.5, x, y + h * 0.25, z, col.darkened(0.06), seg, rot)


## Kaminkopf wie Kit.kaminkopf (Deckplatte und zwei Tonrohre), ohne Kragen und Rohröffnungen.
static func kaminkopf(b: Kit, x: float, oben: float, z: float) -> void:
	b.kasten(Vector3(0.62, 0.14, 0.62), x, oben - 0.01, z, b.s.stein.darkened(0.24))
	for sx in [-1.0, 1.0]:
		b.walze(0.07, 0.09, 0.24, x + sx * 0.13, oben + 0.18, z, Kit.ZIEGEL.darkened(0.08), 6)


## Fass wie Kit.fass aus drei statt fünf Walzen: Leib und zwei Eisenreifen.
static func fass(b: Kit, x: float, z: float, r := 0.32, h := 0.8) -> void:
	b.walze(r * 0.9, r * 0.96, h, x, h * 0.5, z, Kit.STAMM.lightened(0.05), 6)
	for t in [0.24, 0.76]:
		b.walze(r, r, 0.07, x, h * t, z, Kit.EISEN, 6)
