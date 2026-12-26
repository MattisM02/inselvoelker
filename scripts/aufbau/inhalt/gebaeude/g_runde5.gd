extends RefCounted
## Aufbau-Inhalt, Gebäude, Runde 5 (Handwerk): Köhlerei, Weberei, Töpferei, Imkerei, Gerberei, Steinmetzhütte,
## Sägewerk, Brauerei und Räucherhaus. Gleiche Bauweise wie g_runde4.gd: Kit, Volksfarben aus b.s, Eingang nach
## +Z, Beiwerk erst am fertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const KRAUT := Color("#7f9f6a")
const LAVENDEL := Color("#a99bc4")
const BLUETE := Color("#f1e7cf")
const KOHLE := Color("#4a4340")
const KUPFER := Color("#c58c62")
const HONIG := Color("#e0b05a")
const FELL := Color("#9a6a44")
const FELL_HELL := Color("#c9b08a")
const LOHE := Color("#7d5a3c")
const SCHINKEN := Color("#b0604a")
const SPAENE := Color("#e2cda0")


## Tontopf oder Krug: bauchiger Körper mit Hals.
static func _topf(b: Kit, x: float, y: float, z: float, r: float, col: Color) -> void:
	b.walze(r, r * 0.7, r * 1.3, x, y + r * 0.65, z, col, 6)
	b.walze(r * 0.6, r, r * 0.5, x, y + r * 1.55, z, col.darkened(0.06), 6)
	b.walze(r * 0.7, r * 0.6, r * 0.2, x, y + r * 1.9, z, col.lightened(0.1), 6)


## Bienenkorb aus Stroh mit Flugloch nach +Z.
static func _korb(b: Kit, x: float, y: float, z: float) -> void:
	b.walze(0.17, 0.24, 0.2, x, y + 0.1, z, Kit.STROH, 6)
	b.walze(0.09, 0.18, 0.16, x, y + 0.28, z, Kit.STROH.darkened(0.08), 6)
	b.kugel(0.09, x, y + 0.36, z, Kit.STROH.darkened(0.14), Vector3.ONE, 5, 2)
	b.kasten(Vector3(0.07, 0.05, 0.03), x, y + 0.07, z + 0.22, Kit.DUNKEL)


## Spannrahmen mit Haut, an etwas gelehnt (dreh um die Hochachse).
static func _rahmen(b: Kit, x: float, z: float, dreh: float, haut: Color) -> void:
	b.auf(Kit.at(x, 0, z, Vector3(-0.28, dreh, 0)))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 1.4, 0.06), sx * 0.48, 0.7, 0, Kit.HOLZ_HELL)
		b.kasten(Vector3(1.02, 0.06, 0.06), 0, 0.7 + sx * 0.65, 0, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.66, 0.92, 0.03), 0, 0.7, 0, haut)
	b.kasten(Vector3(0.84, 0.2, 0.03), 0, 1.02, 0, haut)
	b.kasten(Vector3(0.84, 0.2, 0.03), 0, 0.4, 0, haut)
	b.zu()


## Köhlerei: rauchender Erdmeiler, ein zweiter im Aufbau aus Scheiten, Köhlerzelt, Kohlehaufen und Säcke.
static func koehlerei(b: Kit) -> void:
	b.platz(4.6, 4.2, 2.0, 0.6, false)
	# Der Meiler: Erdkuppel mit Grassoden, Zuglöchern und offenem Scheitel.
	b.kugel(1.25, -0.8, 0.5, -0.5, Kit.ERDE.darkened(0.12), Vector3(1, 1.2, 1))
	if b.fertig():
		for k in 6:
			var a := k * TAU / 6.0 + 0.3
			b.kugel(0.34, -0.8 + sin(a) * 0.85, 1.25 + 0.2 * (k % 2), -0.5 + cos(a) * 0.85, Kit.WIESE.darkened(0.12 + 0.05 * (k % 3)), Vector3(1, 0.5, 1), 5, 2)
			b.kasten(Vector3(0.14, 0.1, 0.14), -0.8 + sin(a + 0.5) * 1.22, 0.32, -0.5 + cos(a + 0.5) * 1.22, Kit.GLUT)
		b.walze(0.26, 0.3, 0.12, -0.8, 2.0, -0.5, KOHLE, 6)
		# Stützhölzer rund um den Fuß.
		for k in 9:
			var a := k * TAU / 9.0
			b.kasten(Vector3(0.09, 0.7, 0.09), -0.8 + sin(a) * 1.3, 0.3, -0.5 + cos(a) * 1.3, Kit.STAMM.darkened(0.1 * (k % 2)), Vector3(-cos(a) * 0.5, 0, sin(a) * 0.5))
	# Zweiter Meiler im Aufbau: stehende Scheite um den Quandelschacht.
	b.walze(0.2, 0.85, 1.2, 1.3, 0.6, -1.0, Kit.STAMM.lightened(0.06), 8)
	if b.fertig():
		for k in 8:
			var a := k * TAU / 8.0
			b.kasten(Vector3(0.1, 1.25, 0.1), 1.3 + sin(a) * 0.5, 0.62, -1.0 + cos(a) * 0.5, Kit.STAMM.darkened(0.14), Vector3(-cos(a) * 0.52, 0, sin(a) * 0.52))
		b.walze(0.16, 0.16, 0.3, 1.3, 1.3, -1.0, Kit.STAMM.lightened(0.3), 6)
	# Köhlerzelt: Stangen mit Rinde gedeckt, Öffnung nach vorn.
	b.keil(Vector3(1.7, 1.5, 1.6), 1.3, 0.75, 0.75, Kit.STAMM.darkened(0.1))
	b.deko = true
	b.keil(Vector3(0.8, 0.9, 0.06), 1.3, 0.45, 1.54, Kit.DUNKEL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, 1.95, 0.09), 1.3 + sx * 0.44, 0.8, 1.56, b.s.holz, Vector3(0, 0, sx * 0.51))
	b.kasten(Vector3(0.3, 0.2, 0.05), 1.3, 1.7, 1.58, b.s.akzent)
	# Kohlehaufen, Säcke, Rechen.
	for k in 6:
		b.kugel(0.2 - 0.02 * (k % 3), -0.4 + 0.24 * (k % 3), 0.1 + 0.16 * (k / 3), 1.45 + 0.2 * (k % 2), KOHLE.lightened(0.05 * (k % 2)), Vector3(1, 0.8, 1), 5, 2)
	b.sack(0.35, 1.7)
	b.sack(-1.6, 1.3)
	b.kasten(Vector3(0.05, 1.7, 0.05), -1.95, 0.85, 0.9, Kit.HOLZ_HELL, Vector3(0.2, 0, 0.1))
	b.kasten(Vector3(0.4, 0.05, 0.05), -2.03, 1.68, 1.07, Kit.EISEN)
	for k in 4:
		b.stamm(0.11, 0.8, 0.2, 0.11 + 0.2 * (k / 2), -1.75 + 0.24 * (k % 2), Kit.STAMM.lightened(0.05 * k))
	b.deko = false


## Weberei: Fachwerkhaus, davor das Trockengerüst mit gefärbten Tuchbahnen, Färbebottiche, Spinnrad und Wollkörbe.
static func weberei(b: Kit) -> void:
	b.platz(4.8, 3.8, 3.8)
	var akzent: Color = b.s.akzent
	b.auf(Kit.at(-0.75, 0, -0.4))
	b.haus(2.8, 2.4, 1.9, 1.4, {"tuer": -0.65, "fenster": [0.6], "fachwerk": true, "kamin": Vector2(0.8, -0.45), "ueber": 0.28})
	if b.fertig():
		# Tuchballen auf einem Bord an der Giebelwand als Zunftzeichen.
		b.kasten(Vector3(0.24, 0.07, 0.9), 1.5, 1.5, 0, b.s.holz)
		for k in 3:
			b.walze(0.13, 0.13, 0.3, 1.52, 1.67, -0.28 + 0.28 * k, [akzent, Kit.WOLLE, akzent.darkened(0.2)][k], 6, Vector3(0, 0, PI * 0.5))
	b.zu()
	b.deko = true
	# Trockengerüst rechts: zwei Böcke, zwei Stangen, Tuchbahnen.
	for sz in [-1.5, 0.9]:
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.08, 2.2, 0.08), 1.65 + sx * 0.36, 1.05, sz, b.s.holz, Vector3(0, 0, sx * 0.2))
	var tuch: Array[Color] = [akzent, Kit.WOLLE, akzent.lerp(Kit.WOLLE, 0.5), akzent.darkened(0.18), Kit.WOLLE.darkened(0.06)]
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 0.07, 2.6), 1.65 + sx * 0.18, 2.05, -0.3, Kit.HOLZ_HELL)
	for k in 5:
		var z := -1.25 + 0.47 * k
		var l := 1.25 + 0.2 * (k % 2)
		b.kasten(Vector3(0.44, 0.05, 0.4), 1.65, 2.1, z, tuch[k])
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.04, l, 0.4), 1.65 + sx * 0.22, 2.1 - l * 0.5, z, tuch[k].darkened(0.04 * (sx + 1.0)))
	# Färbebottiche mit Rührholz.
	var k3 := 0
	for p in [Vector2(0.75, 1.3), Vector2(1.5, 1.5)]:
		b.walze(0.36, 0.32, 0.5, p.x, 0.25, p.y, Kit.STAMM, 7)
		b.walze(0.37, 0.37, 0.06, p.x, 0.38, p.y, Kit.EISEN, 7)
		b.walze(0.3, 0.3, 0.03, p.x, 0.5, p.y, akzent.darkened(0.25) if k3 == 0 else Color("#5f7fa0"), 7)
		b.kasten(Vector3(0.05, 0.9, 0.05), p.x + 0.1, 0.7, p.y, Kit.HOLZ_HELL, Vector3(0.2, 0, -0.25))
		k3 += 1
	# Spinnrad und Wollkorb vor dem Fenster.
	b.auf(Kit.at(-0.2, 0, 1.25))
	b.walze(0.34, 0.34, 0.04, 0, 0.62, 0, b.s.holz, 8, Vector3(PI * 0.5, 0, 0))
	b.walze(0.27, 0.27, 0.05, 0, 0.62, 0, Kit.HOLZ_HELL, 8, Vector3(PI * 0.5, 0, 0))
	b.kasten(Vector3(0.9, 0.07, 0.2), 0.2, 0.3, 0, Kit.HOLZ_HELL, Vector3(0, 0, 0.12))
	for sx in [-0.2, 0.6]:
		b.kasten(Vector3(0.06, 0.34, 0.06), sx, 0.15, 0, b.s.holz)
	b.kasten(Vector3(0.05, 0.5, 0.05), 0.55, 0.6, 0, b.s.holz)
	b.kugel(0.09, 0.55, 0.88, 0, Kit.WOLLE, Vector3(1, 1.4, 1), 5, 2)
	b.zu()
	b.walze(0.26, 0.2, 0.26, -2.0, 0.13, 1.2, Kit.STROH.darkened(0.1), 7)
	b.kugel(0.23, -2.0, 0.3, 1.2, Kit.WOLLE, Vector3(1, 0.7, 1), 5, 2)
	b.deko = false


## Töpferei: bauchiger Brennofen mit kurzem Schlot, offene Werkstatt mit Drehscheibe und Regal voller Krüge.
static func toepferei(b: Kit) -> void:
	b.platz(4.4, 3.6, 2.6, 0.5)
	var glasur: Color = b.s.akzent
	# Brennofen links.
	b.auf(Kit.at(-1.15, 0, -0.5))
	b.walze(1.0, 1.06, 0.2, 0, 0.1, 0, b.s.stein.darkened(0.1), 8)
	b.walze(0.72, 0.95, 1.1, 0, 0.75, 0, Kit.LEHM.lightened(0.1), 8)
	b.kugel(0.72, 0, 1.3, 0, Kit.LEHM.lightened(0.16), Vector3(1, 0.85, 1))
	b.walze(0.24, 0.32, 0.5, 0, 2.05, 0, Kit.ZIEGEL, 7)
	b.walze(0.3, 0.3, 0.1, 0, 2.32, 0, Kit.ZIEGEL.darkened(0.2), 7)
	b.walze(0.2, 0.2, 0.03, 0, 2.38, 0, Kit.DUNKEL, 7)
	if b.fertig():
		b.kasten(Vector3(0.6, 0.6, 0.2), 0, 0.5, 0.9, b.s.stein)
		b.kasten(Vector3(0.4, 0.42, 0.22), 0, 0.45, 0.92, Kit.DUNKEL)
		b.kasten(Vector3(0.3, 0.12, 0.23), 0, 0.3, 0.93, Kit.GLUT)
		b.walze(0.76, 0.78, 0.07, 0, 1.3, 0, Kit.EISEN, 8)
	b.zu()
	# Werkstatt rechts.
	b.auf(Kit.at(0.95, 0, -0.5))
	b.schuppen(2.1, 2.2, 1.9, 0.55, {"rueckwand": b.s.planke, "ueber": 0.22})
	b.deko = true
	# Regal an der Rückwand mit Krügen.
	for k in 2:
		b.kasten(Vector3(1.7, 0.05, 0.3), 0, 0.75 + 0.5 * k, -0.85, Kit.HOLZ_HELL)
		for j in 4:
			_topf(b, -0.6 + 0.4 * j, 0.78 + 0.5 * k, -0.85, 0.1 + 0.02 * ((j + k) % 2), [Kit.LEHM, glasur, Kit.ZIEGEL, Kit.LEHM.lightened(0.2)][(j + k) % 4])
	# Drehscheibe mit Krug, Schemel.
	b.walze(0.1, 0.14, 0.6, 0.1, 0.3, 0.1, b.s.holz, 6)
	b.walze(0.36, 0.36, 0.07, 0.1, 0.63, 0.1, Kit.STEIN.darkened(0.1), 8)
	_topf(b, 0.1, 0.67, 0.1, 0.15, Kit.LEHM.lightened(0.22))
	b.walze(0.18, 0.18, 0.06, -0.5, 0.4, 0.25, Kit.HOLZ_HELL, 6)
	b.kasten(Vector3(0.08, 0.4, 0.08), -0.5, 0.2, 0.25, b.s.holz)
	b.zu()
	# Große Krüge und Schalen vorn, Lehmklumpen.
	_topf(b, -0.15, 0, 1.2, 0.26, Kit.LEHM)
	_topf(b, 0.45, 0, 1.4, 0.2, glasur)
	_topf(b, 0.95, 0, 1.25, 0.3, Kit.ZIEGEL.lightened(0.06))
	_topf(b, 1.6, 0, 1.4, 0.17, Kit.LEHM.lightened(0.2))
	b.kugel(0.3, -1.7, 0.12, 1.2, Kit.LEHM.darkened(0.1), Vector3(1, 0.6, 1), 5, 2)
	b.kugel(0.2, -1.35, 0.1, 1.4, Kit.LEHM.darkened(0.16), Vector3(1, 0.6, 1), 5, 2)
	b.deko = false


## Imkerei: Bretterhütte, überdachter Bienenstand mit Strohkörben, Blumenwiese und Honigtöpfe.
static func imkerei(b: Kit) -> void:
	b.platz(4.2, 3.8, 2.7, 0.5)
	b.auf(Kit.at(-1.0, 0, -0.75))
	b.haus(1.8, 1.7, 1.5, 0.9, {"sockel": 0.2, "wand": b.s.planke, "giebel": b.s.planke.darkened(0.08), "tuer": 0.0, "tor": 0.75, "ueber": 0.24})
	if b.fertig():
		for k in 3:
			b.kasten(Vector3(0.04, 1.5, 1.74), -0.6 + 0.6 * k, 0.95, 0, b.s.planke.darkened(0.16))
		b.kasten(Vector3(1.84, 0.1, 1.74), 0, 1.6, 0, b.s.akzent)
	b.zu()
	# Bienenstand rechts: zwei Borde unter einem Pultdach aus Stroh.
	b.auf(Kit.at(1.0, 0, -0.95))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 1.9, 0.1), sx * 0.95, 0.95, -0.3, b.s.holz)
		b.kasten(Vector3(0.1, 1.6, 0.1), sx * 0.95, 0.8, 0.35, b.s.holz)
	b.kasten(Vector3(2.0, 0.06, 0.7), 0, 0.45, 0.02, Kit.HOLZ_HELL)
	b.kasten(Vector3(2.0, 0.06, 0.7), 0, 1.1, 0.02, Kit.HOLZ_HELL)
	b.deko = true
	b.kasten(Vector3(2.3, 0.1, 1.05), 0, 1.82, 0.05, Kit.STROH, Vector3(0.42, 0, 0))
	b.kasten(Vector3(2.34, 0.06, 0.2), 0, 1.6, 0.52, Kit.STROH.darkened(0.14), Vector3(0.42, 0, 0))
	for k in 2:
		for j in 3:
			_korb(b, -0.62 + 0.62 * j, 0.48 + 0.65 * k, 0.0)
	b.zu()
	# Blumenwiese vorn: Lavendel, weiße Blüten, Blumen in Volksfarbe.
	var bl: Array[Color] = [LAVENDEL, BLUETE, b.s.akzent, LAVENDEL.lightened(0.12)]
	for k in 9:
		var x := -0.3 + 0.27 * k + 0.1 * (k % 2)
		var z := 1.0 + 0.36 * (k % 3)
		b.kugel(0.17, x, 0.1, z, KRAUT.darkened(0.05 * (k % 3)), Vector3(1, 0.8, 1), 5, 2)
		b.kugel(0.08, x, 0.26, z, bl[k % 4], Vector3.ONE, 5, 2)
		b.kugel(0.06, x + 0.1, 0.2, z + 0.08, bl[(k + 1) % 4], Vector3.ONE, 5, 2)
	# Ein Korb auf dem Baumstumpf, Tisch mit Honigtöpfen.
	b.walze(0.26, 0.3, 0.4, -0.75, 0.2, 1.35, Kit.STAMM, 7)
	_korb(b, -0.75, 0.4, 1.35)
	b.kasten(Vector3(0.8, 0.06, 0.4), -1.6, 0.6, 0.55, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 0.58, 0.3), -1.6 + sx * 0.32, 0.29, 0.55, b.s.holz)
	for k in 3:
		b.walze(0.08, 0.09, 0.16, -1.85 + 0.25 * k, 0.71, 0.55, HONIG.darkened(0.05 * k), 6)
		b.walze(0.09, 0.09, 0.03, -1.85 + 0.25 * k, 0.8, 0.55, BLUETE, 6)
	b.deko = false


## Gerberei: offener Schuppen mit Schabebaum, drei gemauerte Lohgruben, Spannrahmen mit Häuten, Rindenhaufen.
static func gerberei(b: Kit) -> void:
	b.platz(4.8, 4.4, 3.1, 0.5)
	b.auf(Kit.at(0, 0, -1.0))
	b.schuppen(3.8, 2.0, 2.1, 0.75, {"rueckwand": b.s.planke})
	b.deko = true
	# Schabebaum: schräger Stamm auf einem Bock, eine Haut darüber.
	b.walze(0.16, 0.16, 1.7, -0.9, 0.62, 0.1, Kit.STAMM.lightened(0.12), 6, Vector3(1.0, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 1.0, 0.07), -0.9 + sx * 0.22, 0.48, -0.42, b.s.holz, Vector3(0, 0, sx * 0.22))
	b.kasten(Vector3(0.5, 0.05, 0.9), -0.9, 0.86, -0.15, FELL_HELL, Vector3(1.0 - PI * 0.5, 0, 0))
	# Häute hängen unter dem Dach.
	b.kasten(Vector3(2.2, 0.06, 0.06), 0.6, 1.75, -0.2, Kit.HOLZ_HELL)
	var haeute: Array[Color] = [FELL, FELL_HELL, FELL.darkened(0.16), FELL_HELL.darkened(0.08)]
	for k in 4:
		b.kasten(Vector3(0.36, 0.8, 0.04), -0.2 + 0.52 * k, 1.34, -0.2, haeute[k])
		b.kasten(Vector3(0.5, 0.2, 0.04), -0.2 + 0.52 * k, 1.6, -0.2, haeute[k])
	b.zu()
	# Lohgruben vorn: Steinring, Brühe in drei Tönen.
	var bruehe: Array[Color] = [LOHE, LOHE.lightened(0.16), Color("#a39468")]
	for k in 3:
		var x := -1.35 + 1.2 * k
		b.walze(0.58, 0.62, 0.3, x, 0.15, 1.05, b.s.stein.darkened(0.06 * (k % 2)), 8)
		b.walze(0.46, 0.46, 0.04, x, 0.29, 1.05, bruehe[k], 8)
	b.kasten(Vector3(0.05, 1.5, 0.05), -1.25, 0.7, 1.1, Kit.HOLZ_HELL, Vector3(0.3, 0, 0.3))
	_rahmen(b, 1.95, 0.9, -PI * 0.5, FELL_HELL)
	_rahmen(b, -2.0, 0.2, PI * 0.5, FELL)
	# Eichenrinde (Lohe) und Fass.
	for k in 5:
		b.kasten(Vector3(0.6, 0.06, 0.24), 1.1 + 0.05 * (k % 2), 0.05 + 0.07 * k, 1.9, LOHE.darkened(0.06 * (k % 3)), Vector3(0, 0.3 * k, 0))
	b.fass(-0.75, 1.9, 0.26, 0.66)
	b.deko = false


## Steinmetzhütte: offene Hütte mit Werkbank, Dreibein-Kran mit hängendem Quader, Säulentrommeln und Rohblöcke.
static func steinmetz(b: Kit) -> void:
	b.platz(4.6, 4.0, 3.0, 0.5)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-1.0, 0, -0.8))
	b.schuppen(2.3, 2.0, 2.0, 0.7, {"rueckwand": b.s.planke, "ueber": 0.24})
	b.deko = true
	# Werkbank mit halb behauenem Quader, Klüpfel und Eisen.
	b.kasten(Vector3(1.4, 0.1, 0.6), 0, 0.75, -0.3, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 0.7, 0.5), sx * 0.58, 0.35, -0.3, b.s.holz)
	b.kasten(Vector3(0.6, 0.4, 0.4), -0.2, 1.0, -0.3, stein.lightened(0.05))
	b.walze(0.09, 0.09, 0.16, 0.4, 0.88, -0.3, Kit.HOLZ_HELL, 6)
	b.kasten(Vector3(0.04, 0.04, 0.3), 0.45, 0.82, -0.1, Kit.EISEN)
	b.zu()
	# Dreibein-Kran rechts.
	b.auf(Kit.at(1.15, 0, -0.5))
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		b.kasten(Vector3(0.1, 3.1, 0.1), sin(a) * 0.5, 1.4, cos(a) * 0.5, b.s.holz, Vector3(-cos(a) * 0.36, 0, sin(a) * 0.36))
	b.deko = true
	b.kasten(Vector3(0.2, 0.14, 0.2), 0, 2.8, 0, Kit.EISEN)
	b.kasten(Vector3(0.04, 1.5, 0.04), 0, 2.05, 0, Kit.DUNKEL)
	b.kasten(Vector3(0.7, 0.5, 0.5), 0, 1.05, 0, stein)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.04, 0.6, 0.52), sx * 0.2, 1.1, 0, Kit.DUNKEL)
	b.zu()
	# Säule im Werden: drei Trommeln, daneben das fertige Kapitell.
	for k in 3:
		b.walze(0.3, 0.32, 0.5, 0.2, 0.25 + 0.52 * k, 1.2, stein.lightened(0.04 * k), 8)
		b.walze(0.33, 0.33, 0.05, 0.2, 0.5 + 0.52 * k, 1.2, stein.darkened(0.12), 8)
	b.kasten(Vector3(0.7, 0.14, 0.7), 1.0, 0.07, 1.45, stein.darkened(0.08))
	b.walze(0.34, 0.24, 0.3, 1.0, 0.29, 1.45, stein.lightened(0.06), 8)
	b.kasten(Vector3(0.74, 0.12, 0.74), 1.0, 0.5, 1.45, stein)
	# Rohblöcke und Bruch.
	b.kasten(Vector3(0.9, 0.6, 0.7), -1.4, 0.3, 1.15, stein.darkened(0.06), Vector3(0, 0.25, 0))
	b.kasten(Vector3(0.7, 0.45, 0.55), -1.3, 0.82, 1.1, stein.lightened(0.04), Vector3(0, -0.2, 0))
	b.kasten(Vector3(0.8, 0.5, 0.6), 1.8, 0.25, 0.75, stein.darkened(0.1), Vector3(0, -0.3, 0))
	for k in 5:
		b.kugel(0.13 + 0.03 * (k % 2), -0.55 + 0.2 * k, 0.07, 1.75 + 0.1 * (k % 2), Kit.FELS.lightened(0.08 * (k % 3)), Vector3(1, 0.7, 1), 5, 2)
	b.deko = false


## Sägewerk: langer offener Schuppen, Stamm auf Böcken unter der Gattersäge, Bretterstapel, Stammholz, Sägespäne.
static func saegewerk(b: Kit) -> void:
	b.platz(5.4, 4.2, 3.2, 0.5)
	b.auf(Kit.at(0, 0, -0.8))
	b.schuppen(4.4, 2.2, 2.2, 0.8, {"mitte": true})
	# Böcke und der Stamm, halb aufgesägt.
	for x in [-1.3, 0.0, 1.3]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.95, 0.1), x, 0.43, sz * 0.28, b.s.holz, Vector3(sz * 0.3, 0, 0))
		b.kasten(Vector3(0.12, 0.1, 0.9), x, 0.78, 0, b.s.holz)
	b.deko = true
	b.stamm(0.3, 2.0, -0.9, 1.12, 0, Kit.STAMM)
	for k in 4:
		b.kasten(Vector3(1.6, 0.52 - 0.1 * absf(k - 1.5), 0.1), 1.0, 1.12, -0.2 + 0.13 * k, Kit.HOLZ_HELL.lightened(0.08 * (k % 2)))
	# Gattersäge: Rahmen am Dachbalken, Blatt im Schnitt.
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 1.5, 0.08), 0.15 + sx * 0.0, 1.45, sx * 0.5, b.s.holz)
	b.kasten(Vector3(0.08, 0.08, 1.1), 0.15, 2.15, 0, b.s.holz)
	b.kasten(Vector3(0.08, 0.08, 1.1), 0.15, 0.74, 0, b.s.holz)
	b.kasten(Vector3(0.03, 1.4, 0.12), 0.15, 1.45, 0, Kit.EISEN.lightened(0.15))
	b.zu()
	# Bretterstapel mit Stapelleisten.
	for k in 4:
		b.kasten(Vector3(1.7, 0.09, 0.8), 1.5, 0.14 + 0.2 * k, 1.2, Kit.HOLZ_HELL.lightened(0.04 * (k % 3)))
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.08, 0.09, 0.86), 1.5 + sx * 0.6, 0.045 + 0.2 * k, 1.2, b.s.holz)
	# Stammholz links, Sägespäne, Axt im Hackklotz.
	for k in 6:
		var reihe := 0 if k < 3 else (1 if k < 5 else 2)
		var i := k if k < 3 else (k - 3 if k < 5 else 0)
		b.stamm(0.2, 1.9, -1.55, 0.2 + 0.35 * reihe, 0.95 + 0.42 * i + 0.21 * reihe, Kit.STAMM.lightened(0.05 * (k % 3)))
	b.kugel(0.5, 0.2, 0.02, 0.95, SPAENE, Vector3(1, 0.4, 0.8), 6, 2)
	b.kugel(0.3, -0.25, 0.02, 1.3, SPAENE.darkened(0.06), Vector3(1, 0.4, 1), 5, 2)
	b.walze(0.24, 0.27, 0.4, 0.35, 0.2, 1.75, Kit.STAMM, 7)
	b.kasten(Vector3(0.05, 0.6, 0.05), 0.35, 0.66, 1.75, Kit.HOLZ_HELL, Vector3(0, 0, 0.5))
	b.kasten(Vector3(0.2, 0.14, 0.04), 0.4, 0.44, 1.75, Kit.EISEN)
	b.deko = false


## Brauerei: Fachwerkhaus, Sudhaus aus Stein mit kupfernem Kessel und Dunstrohr, Fassstapel und Hopfenstangen.
static func brauerei(b: Kit) -> void:
	b.platz(5.0, 4.0, 4.1)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.85, 0, -0.45))
	b.haus(2.9, 2.6, 2.1, 1.5, {"tuer": -0.7, "fenster": [0.6], "fachwerk": true, "ueber": 0.28})
	if b.fertig():
		# Zunftzeichen: Fass am Ausleger.
		b.kasten(Vector3(0.06, 0.06, 0.7), -1.25, 2.15, 1.6, Kit.EISEN)
		b.walze(0.16, 0.16, 0.36, -1.25, 1.88, 1.85, Kit.STAMM, 7, Vector3(0, 0, PI * 0.5))
		b.walze(0.17, 0.17, 0.06, -1.25, 1.88, 1.85, b.s.akzent, 7, Vector3(0, 0, PI * 0.5))
	b.zu()
	# Sudhaus rechts: Steinsockel mit Feuerloch, Kupferkessel, Haube und Dunstrohr.
	b.auf(Kit.at(1.4, 0, -0.5))
	b.kasten(Vector3(1.9, 1.3, 1.9), 0, 0.65, 0, stein)
	b.kugel(0.8, 0, 1.45, 0, KUPFER, Vector3(1, 0.8, 1))
	b.walze(0.22, 0.5, 0.6, 0, 2.3, 0, KUPFER.darkened(0.08), 8)
	b.walze(0.17, 0.2, 1.1, 0, 3.1, 0, KUPFER.darkened(0.14), 7)
	b.walze(0.26, 0.26, 0.08, 0, 3.68, 0, KUPFER.darkened(0.25), 7)
	if b.fertig():
		b.kasten(Vector3(1.96, 0.1, 1.96), 0, 1.3, 0, stein.darkened(0.14))
		b.kasten(Vector3(0.6, 0.56, 0.12), 0, 0.42, 0.95, Kit.DUNKEL)
		b.kasten(Vector3(0.44, 0.16, 0.14), 0, 0.28, 0.96, Kit.GLUT)
		b.kasten(Vector3(0.84, 0.14, 0.18), 0, 0.78, 0.96, stein.darkened(0.1))
		b.walze(0.82, 0.82, 0.06, 0, 1.5, 0, KUPFER.darkened(0.22), 8)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.26, 1.3, 0.26), sx * 0.86, 0.65, sz * 0.86, stein.darkened(0.08))
	b.zu()
	b.deko = true
	# Liegende Fässer als Stapel, eines steht.
	for k in 3:
		var x := 0.25 + 0.66 * (k % 2) + (0.33 if k == 2 else 0.0)
		var y := 0.33 + (0.56 if k == 2 else 0.0)
		b.walze(0.3, 0.3, 0.8, x, y, 1.45, Kit.STAMM, 7, Vector3(PI * 0.5, 0, 0))
		b.walze(0.33, 0.33, 0.4, x, y, 1.45, Kit.STAMM.lightened(0.08), 7, Vector3(PI * 0.5, 0, 0))
		for t in [-0.28, 0.28]:
			b.walze(0.335, 0.335, 0.06, x, y, 1.45 + t, Kit.EISEN, 7, Vector3(PI * 0.5, 0, 0))
	b.fass(-2.15, 1.3)
	# Hopfenstangen rechts vorn.
	for k in 3:
		var x := 1.5 + 0.42 * k
		b.kasten(Vector3(0.06, 2.6, 0.06), x, 1.3, 1.35 + 0.2 * (k % 2), Kit.HOLZ_HELL)
		for j in 5:
			b.kugel(0.15 - 0.012 * j, x + 0.05 * ((j + k) % 2), 0.45 + 0.45 * j, 1.35 + 0.2 * (k % 2), KRAUT.darkened(0.06 * (j % 2)), Vector3(1, 1.3, 1), 5, 2)
	b.deko = false


## Räucherhaus: hoher, schmaler Bretterturm mit Dachreiter, aus dem der Rauch zieht; Schinken am Gestell, Erlenholz.
static func raeucherhaus(b: Kit) -> void:
	b.platz(3.2, 3.2, 4.7, 0.45)
	var planke: Color = b.s.planke.darkened(0.12)
	b.auf(Kit.at(-0.3, 0, -0.35))
	b.giebelhaus(1.6, 1.6, 3.0, 1.2, {"sockel": 0.35, "wand": planke, "giebel": planke.darkened(0.08), "ueber": 0.2})
	if b.fertig():
		for k in 2:
			b.kasten(Vector3(0.04, 3.0, 1.64), -0.27 + 0.54 * k, 1.85, 0, planke.darkened(0.2))
		b.kasten(Vector3(1.64, 0.12, 1.64), 0, 3.0, 0, b.s.akzent)
		b.tuer(0, 0.35, 0.82, 0.7, 1.6, 2.4)
		# Rauchschlitze unter der Traufe, geschwärzt.
		for k in 3:
			b.kasten(Vector3(0.5, 0.05, 0.06), 0, 3.6 + 0.16 * k, 0.82, Kit.DUNKEL)
			b.kasten(Vector3(0.5, 0.05, 0.06), 0, 3.6 + 0.16 * k, -0.82, Kit.DUNKEL)
		# Dachreiter: offenes Türmchen auf dem First.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.07, 0.4, 0.07), sx * 0.2, 4.75, sz * 0.24, b.s.holz)
		b.kasten(Vector3(0.4, 0.3, 0.5), 0, 4.62, 0, Kit.DUNKEL)
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5, 0)))
		b.satteldach(0.6, 0.5, 4.95, 0.22, b.s.dach, 0.1, 0.07)
		b.zu()
	b.zu()
	b.deko = true
	# Gestell mit Schinken und Würsten.
	for sz in [-0.9, 0.5]:
		b.kasten(Vector3(0.08, 1.8, 0.08), 1.25, 0.9, sz, b.s.holz)
	b.kasten(Vector3(0.07, 0.07, 1.7), 1.25, 1.75, -0.2, Kit.HOLZ_HELL)
	for k in 4:
		var z := -0.7 + 0.34 * k
		b.kasten(Vector3(0.02, 0.2, 0.02), 1.25, 1.62, z, Kit.DUNKEL)
		if k % 2 == 0:
			b.kugel(0.15, 1.25, 1.36, z, SCHINKEN.darkened(0.06 * k), Vector3(0.8, 1.5, 1), 5, 3)
		else:
			b.walze(0.05, 0.05, 0.5, 1.25, 1.3, z, SCHINKEN.darkened(0.2), 5)
	# Erlenholz, Hackklotz, Fass mit Salz.
	for k in 5:
		b.stamm(0.1, 0.7, -0.15 + 0.22 * (k % 3) - 0.1 * (k / 3), 0.1 + 0.19 * (k / 3), 1.25, Kit.STAMM.lightened(0.1 * (k % 2)), true)
	b.fass(-1.3, 0.9, 0.26, 0.62)
	b.kugel(0.2, -1.3, 0.62, 0.9, Color("#ece4d0"), Vector3(1, 0.4, 1), 5, 2)
	b.deko = false
