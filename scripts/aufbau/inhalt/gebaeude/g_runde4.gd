extends RefCounted
## Aufbau-Inhalt, Gebäude, Runde 4 (Wohnen und Dorfleben): Bauernkate, Fachwerk-Reihenhaus, Stadthaus,
## Rundhaus, Herrenhaus, Speicherhaus und Backhaus. Gleiche Bauweise wie g_runde3.gd: Kit, Volksfarben aus b.s,
## Eingang nach +Z, Beiwerk erst am fertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const KRAUT := Color("#7f9f6a")
const KOHL := Color("#9fbf86")
const BLUETE := Color("#f1e7cf")
const BROT := Color("#d6a465")
const MEHL := Color("#ece4d0")


## Blumenkasten unter einem Fenster: Brettkasten mit drei Blüten.
static func _blumen(b: Kit, x: float, y: float, z: float, farbe: Color) -> void:
	b.kasten(Vector3(0.7, 0.14, 0.2), x, y, z, b.s.holz.lightened(0.1))
	for k in 3:
		b.kugel(0.09, x - 0.22 + 0.22 * k, y + 0.13, z, farbe if k != 1 else BLUETE, Vector3.ONE, 5, 2)
		b.kugel(0.08, x - 0.11 + 0.22 * (k % 2), y + 0.09, z + 0.03, KRAUT, Vector3.ONE, 5, 2)


## Bauernkate: niedrige Fachwerkkate unter tiefem Strohdach, Bank, Kohlbeet hinter dem Flechtzaun, Regenfass.
static func bauernkate(b: Kit) -> void:
	b.platz(3.8, 3.8, 3.4)
	b.auf(Kit.at(0, 0, -0.35))
	b.haus(3.0, 2.4, 1.55, 1.7, {"sockel": 0.2, "dach": Kit.STROH, "tuer": -0.65, "fenster": [0.7], "fenster_y": 1.12, "kamin": Vector2(0.95, -0.4), "ueber": 0.36, "fachwerk": true})
	if b.fertig():
		# Strohwulst auf dem First, von gekreuzten Hölzern gehalten; Band in Volksfarbe unter der Traufe.
		b.walze(0.19, 0.19, 3.7, 0, 3.6, 0, Kit.STROH.darkened(0.14), 6, Vector3(0, 0, PI * 0.5))
		for k in 4:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.06, 0.06, 0.72), -1.5 + 1.0 * k, 3.6, 0, b.s.holz, Vector3(sz * 0.95, 0, 0))
		b.kasten(Vector3(3.04, 0.1, 2.44), 0, 1.66, 0, b.s.akzent)
	b.zu()
	b.deko = true
	# Bank an der Hauswand.
	b.kasten(Vector3(1.0, 0.07, 0.3), 0.75, 0.42, 1.08, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.4, 0.26), 0.75 + sx * 0.4, 0.2, 1.08, b.s.holz)
	# Kohlbeet hinter einem niedrigen Zaun.
	b.kasten(Vector3(1.5, 0.1, 0.62), 1.0, 0.05, 1.75, Kit.ERDE)
	for k in 4:
		b.kugel(0.15, 0.42 + 0.38 * k, 0.16, 1.75, KOHL.darkened(0.06 * (k % 2)), Vector3(1, 0.8, 1), 5, 2)
	b.zaun(Vector2(0.15, 2.2), Vector2(1.9, 2.2), 0.6)
	b.zaun(Vector2(1.9, 2.2), Vector2(1.9, 1.3), 0.6)
	b.fass(-1.75, 0.55)
	# Reisigbündel an der linken Wand.
	for k in 3:
		b.stamm(0.1, 0.9, -1.75, 0.1 + 0.19 * k, -0.6 + 0.1 * k, Kit.STAMM.lightened(0.06 * k), true)
	b.deko = false


## Fachwerk-Reihenhaus: drei schmale Giebelhäuser Wand an Wand, jedes anders hoch und anders getüncht.
static func reihenhaus(b: Kit) -> void:
	b.platz(5.4, 3.6, 4.6)
	var putz: Color = b.s.putz
	var akzent: Color = b.s.akzent
	var hoch: Array[float] = [2.5, 2.9, 2.3]
	var waende: Array[Color] = [putz, putz.lerp(akzent, 0.16), putz.darkened(0.07)]
	for k in 3:
		var h := hoch[k]
		b.auf(Kit.at(-1.8 + 1.8 * k, 0, -0.2))
		var o := {"wand": waende[k], "ueber": 0.12}
		if k == 1:
			o["kamin"] = Vector2(0.7, 0.4)
		b.giebelhaus(1.76, 3.0, h, 1.25, o)
		if b.fertig():
			var vorn := 1.52
			var tx := -0.38 if k != 1 else 0.38
			# Schwelle zwischen den Geschossen, Mittelständer oben, Streben im Giebel.
			b.kasten(Vector3(1.76, 0.14, 0.1), 0, 1.85, vorn - 0.03, b.s.holz)
			b.kasten(Vector3(1.5, 0.1, 0.1), 0, 0.25 + h + 0.05, vorn - 0.03, b.s.holz)
			b.kasten(Vector3(0.1, 1.1, 0.1), 0, 0.25 + h + 0.6, vorn - 0.03, b.s.holz)
			b.tuer(tx, 0.25, vorn, 0.72, 1.45, 1.95)
			b.fenster(-tx * 1.2, 1.08, vorn, 1.0, false)
			var fy := 0.25 + (1.6 + h) * 0.5 + 0.05
			b.fenster(0.0, fy, vorn, 1.0, true)
			_blumen(b, 0.0, fy - 0.5, vorn + 0.12, akzent)
			b.fenster(0.0, fy, -vorn, -1.0, false)
			b.kasten(Vector3(0.3, 0.3, 0.08), 0, 0.25 + h + 0.55, vorn, Kit.FENSTER)
		b.zu()
	b.deko = true
	b.fass(-2.45, 1.75, 0.26, 0.66)
	b.kiste(2.4, 1.75, 0.5)
	b.kasten(Vector3(0.8, 0.07, 0.28), 0.42, 0.4, 1.56, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 0.38, 0.24), 0.42 + sx * 0.32, 0.19, 1.56, b.s.holz)
	b.deko = false


## Stadthaus: steinernes Erdgeschoss mit Ladenfenster, darüber ein vorkragendes Fachwerkgeschoss auf Knaggen.
static func stadthaus(b: Kit) -> void:
	b.platz(3.8, 3.6, 5.6, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.2))
	b.kasten(Vector3(3.0, 0.25, 2.8), 0, 0.125, 0, stein.darkened(0.12))
	b.kasten(Vector3(2.8, 1.9, 2.6), 0, 1.2, 0, stein)
	if b.fertig():
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				for k in 4:
					b.kasten(Vector3(0.3, 0.24, 0.3), sx * 1.28, 0.5 + 0.45 * k, sz * 1.18, stein.darkened(0.1 + 0.04 * (k % 2)))
		b.tuer(-0.62, 0.25, 1.32, 0.85, 1.6, 2.2)
		b.fenster(0.62, 1.3, 1.32, 1.0, false)
		# Ladenfenster: heruntergeklappter Laden als Auslage mit zwei Krügen.
		b.kasten(Vector3(0.9, 0.06, 0.4), 0.62, 0.9, 1.52, b.s.planke)
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.05, 0.4, 0.05), 0.62 + sx * 0.38, 0.72, 1.58, b.s.holz, Vector3(-0.5, 0, 0))
			b.walze(0.07, 0.1, 0.2, 0.62 + sx * 0.2, 1.03, 1.55, Kit.LEHM.lightened(0.1 * (sx + 1.0)), 6)
		b.fenster(0.0, 1.3, -1.32, -1.0, false)
	# Kragbalken tragen das Obergeschoss.
	for k in 5:
		b.kasten(Vector3(0.14, 0.16, 3.3), -1.4 + 0.7 * k, 2.2, 0, b.s.holz)
	b.auf(Kit.at(0, 2.28, 0))
	b.haus(3.3, 3.1, 1.6, 1.75, {"sockel": 0.12, "stein": b.s.holz, "tuer": null, "fenster": [-0.8, 0.8], "fachwerk": true, "kamin": Vector2(1.0, -0.6), "ueber": 0.26})
	b.zu()
	if b.fertig():
		for k in 3:
			b.kasten(Vector3(0.12, 0.52, 0.12), -1.3 + 1.3 * k, 2.0, 1.44, b.s.holz, Vector3(0.75, 0, 0))
			b.kasten(Vector3(0.12, 0.52, 0.12), -1.3 + 1.3 * k, 2.0, -1.44, b.s.holz, Vector3(-0.75, 0, 0))
		for sx in [-1.0, 1.0]:
			_blumen(b, sx * 0.8, 2.9, 1.7, b.s.akzent)
		# Laterne am Eck.
		b.kasten(Vector3(0.05, 0.05, 0.4), -1.5, 2.05, 1.5, Kit.EISEN)
		b.kasten(Vector3(0.16, 0.22, 0.16), -1.5, 1.86, 1.66, Kit.FENSTER)
		b.kasten(Vector3(0.2, 0.05, 0.2), -1.5, 1.99, 1.66, Kit.EISEN)
	b.zu()
	b.deko = true
	b.fass(1.8, 0.75)
	b.kiste(1.75, 1.5, 0.5, 0.0, 0.3)
	b.sack(-1.75, 0.9)
	b.deko = false


## Rundhaus: gemauerter Rundturm zum Wohnen, Fachwerkring im Obergeschoss, spitzes Kegeldach, Kamin an der Wand.
static func rundhaus(b: Kit) -> void:
	b.platz(3.4, 3.4, 5.4, 0.5)
	b.walze(1.5, 1.6, 0.4, 0, 0.2, 0, b.s.stein.darkened(0.1), 8)
	b.walze(1.42, 1.42, 1.8, 0, 1.3, 0, b.s.stein, 8)
	b.walze(1.42, 1.42, 1.4, 0, 2.9, 0, b.s.putz, 8)
	# Kamin außen an der Rückwand.
	b.kasten(Vector3(0.5, 2.4, 0.5), -1.2, 1.2, -1.0, b.s.stein.darkened(0.14))
	b.kasten(Vector3(0.46, 2.3, 0.46), -1.2, 3.55, -1.0, b.s.stein.darkened(0.14))
	b.kaminkopf(-1.2, 4.7, -1.0)
	if b.fertig():
		b.walze(1.48, 1.48, 0.14, 0, 2.2, 0, b.s.holz, 8)
		b.walze(1.5, 1.5, 0.16, 0, 3.56, 0, b.s.holz, 8)
		for k in 8:
			var a := (k + 0.5) * TAU / 8.0
			b.kasten(Vector3(0.12, 1.3, 0.1), sin(a) * 1.41, 2.9, cos(a) * 1.41, b.s.holz, Vector3(0, a, 0))
		# Steinlagen im Erdgeschoss.
		for k in 3:
			b.walze(1.435, 1.435, 0.04, 0, 0.85 + 0.42 * k, 0, b.s.stein.darkened(0.16), 8)
		b.tuer(0, 0.4, 1.4, 0.85, 1.6, 2.2)
		b.fenster_um(0.0, 2.92, 1.4, true)
		for a in [-1.75, 1.75, PI]:
			b.fenster_um(a, 2.92, 1.4, false)
		for a in [-1.3, 1.3]:
			b.fenster_um(a, 1.45, 1.4, false)
		# Vordach über der Tür.
		b.auf(Kit.at(0, 0, 1.62))
		b.satteldach(1.2, 0.5, 2.12, 0.3, b.s.dach, 0.08, 0.08)
		b.zu()
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.08, 0.5, 0.08), sx * 0.58, 1.95, 1.62, b.s.holz, Vector3(-0.6, 0, 0))
	b.kegeldach(1.85, 2.0, 0, 4.6, 0, b.s.dach, 8)
	b.kugel(0.1, 0, 5.66, 0, Kit.GOLD, Vector3.ONE, 5, 2)
	b.deko = true
	for k in 5:
		b.stamm(0.11, 0.7, 1.75, 0.11 + 0.2 * (k / 3), 0.5 + 0.24 * (k % 3) - 0.1 * (k / 3), Kit.STAMM.lightened(0.05 * (k % 3)))
	b.fass(-1.2, 1.5, 0.28, 0.7)
	b.deko = false


## Herrenhaus: breiter Mittelbau zwischen zwei vorspringenden Giebelflügeln, Säulenvorbau, zwei Kamine, Fahne.
static func herrenhaus(b: Kit) -> void:
	b.platz(6.4, 4.8, 5.4, 0.48)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.6))
	b.haus(5.0, 2.8, 2.7, 1.7, {"sockel": 0.4, "tuer": 0.0, "tor": 1.1, "kamin": Vector2(-1.3, -0.5)})
	b.kasten(Vector3(0.48, 2.15, 0.48), 1.3, 4.175, -0.5, stein.darkened(0.14))
	b.kaminkopf(1.3, 5.25, -0.5)
	if b.fertig():
		for x in [-1.5, 0.0, 1.5]:
			b.fenster(x, 1.4, -1.42, -1.0, false)
			b.fenster(x, 2.55, -1.42, -1.0, false)
		# Vorbau: zwei Säulen tragen einen kleinen Giebel mit Wappenkugel.
		for sx in [-1.0, 1.0]:
			b.walze(0.13, 0.15, 2.0, sx * 0.86, 1.4, 2.1, stein.lightened(0.06), 7)
			b.kasten(Vector3(0.36, 0.1, 0.36), sx * 0.86, 0.45, 2.1, stein.darkened(0.1))
			b.kasten(Vector3(0.34, 0.1, 0.34), sx * 0.86, 2.4, 2.1, stein.darkened(0.1))
		b.kasten(Vector3(2.1, 0.14, 0.9), 0, 2.52, 1.8, stein)
		b.keil(Vector3(2.1, 0.5, 0.9), 0, 2.84, 1.8, b.s.dach)
		b.kasten(Vector3(2.16, 0.07, 0.96), 0, 2.61, 1.8, b.s.holz)
		b.kugel(0.15, 0, 2.82, 2.27, Kit.GOLD, Vector3(1, 1, 0.5), 6, 2)
		b.kasten(Vector3(1.9, 0.14, 1.1), 0, 0.33, 1.9, stein.darkened(0.06))
		b.fahne(0, 4.85, 0, 1.25)
	b.zu()
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(sx * 2.05, 0, -0.1))
		b.giebelhaus(1.9, 3.6, 2.7, 1.3, {"sockel": 0.4, "ueber": 0.2})
		if b.fertig():
			b.fenster(0, 1.4, 1.82, 1.0, true)
			b.fenster(0, 2.55, 1.82, 1.0, true)
			b.kasten(Vector3(0.3, 0.3, 0.08), 0, 3.6, 1.82, b.s.akzent, Vector3(0, 0, PI * 0.25))
			b.kasten(Vector3(1.9, 0.12, 0.1), 0, 3.1, 1.8, b.s.holz)
			# Fenster an der Außenwand des Flügels.
			for fx in [-0.9, 0.7]:
				b.fenster_um(sx * PI * 0.5, 1.4, 0.97, false, -sx * fx)
				b.fenster_um(sx * PI * 0.5, 2.55, 0.97, false, -sx * fx)
		b.zu()
	b.deko = true
	for sx in [-1.0, 1.0]:
		b.walze(0.26, 0.2, 0.4, sx * 1.5, 0.2, 2.1, Kit.ZIEGEL.lightened(0.08), 7)
		b.kugel(0.34, sx * 1.5, 0.66, 2.1, KRAUT.darkened(0.08), Vector3(1, 1.1, 1))
	b.deko = false


## Speicherhaus: hoher, schmaler Warenspeicher auf Steinsockel, drei Ladeluken übereinander, Kranbalken mit Kiste.
static func speicherhaus(b: Kit) -> void:
	b.platz(3.8, 3.8, 6.4, 0.45)
	var planke: Color = b.s.planke
	b.auf(Kit.at(0, 0, -0.2))
	b.giebelhaus(3.0, 3.0, 3.3, 1.9, {"sockel": 1.5, "wand": planke, "giebel": planke.darkened(0.08), "ueber": 0.26})
	if b.fertig():
		for k in 4:
			b.kasten(Vector3(0.04, 3.3, 3.04), -0.9 + 0.6 * k, 3.15, 0, planke.darkened(0.16))
		b.kasten(Vector3(3.06, 0.13, 3.06), 0, 3.15, 0, b.s.holz)
		b.kasten(Vector3(3.04, 0.2, 3.04), 0, 4.5, 0, b.s.akzent)
		b.tuer(0, 0.0, 1.67, 1.3, 1.25, 1.5)
		# Ladeluken mit offenen Läden in Volksfarbe.
		var k2 := 0
		for y in [2.35, 3.75, 5.3]:
			var g := 0.8 if k2 < 2 else 0.5
			b.kasten(Vector3(g + 0.14, g + 0.14, 0.08), 0, y, 1.52, b.s.holz)
			b.kasten(Vector3(g, g, 0.1), 0, y, 1.52, Kit.DUNKEL)
			for sx in [-1.0, 1.0]:
				b.kasten(Vector3(g * 0.5, g, 0.05), sx * (g * 0.75 + 0.08), y, 1.55, b.s.akzent.darkened(0.05))
			k2 += 1
		# Kranbalken, Seil und Kiste am Haken.
		b.kasten(Vector3(0.14, 0.14, 1.2), 0, 5.95, 1.95, b.s.holz)
		b.kasten(Vector3(0.1, 0.4, 0.1), 0, 5.75, 1.6, b.s.holz, Vector3(0.6, 0, 0))
		b.kasten(Vector3(0.04, 2.9, 0.04), 0, 4.45, 2.4, Kit.DUNKEL)
		b.kiste(0, 2.4, 0.5, 2.55, 0.3)
	b.zu()
	b.deko = true
	b.fass(-1.25, 1.85)
	b.fass(-1.75, 1.4, 0.26, 0.66)
	b.sack(1.2, 1.8)
	b.sack(1.55, 2.1)
	b.kiste(1.45, 1.35, 0.55, 0.0, 0.2)
	b.deko = false


## Backhaus: Fachwerkhaus mit gemauertem Kuppelofen an der Seite, Brottisch unter einem Vordach, Mehlsäcke.
static func backhaus(b: Kit) -> void:
	b.platz(4.4, 3.6, 3.9)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.75, 0, -0.3))
	b.haus(2.6, 2.4, 1.9, 1.4, {"tuer": -0.55, "fenster": [0.62], "fachwerk": true, "ueber": 0.28})
	b.zu()
	# Backofen rechts: Sockel, Lehmkuppel, Ofenmund mit Glut, Schlot dahinter.
	b.auf(Kit.at(1.4, 0, -0.1))
	b.kasten(Vector3(1.7, 0.8, 1.9), 0, 0.4, 0, stein.darkened(0.06))
	b.kugel(0.85, 0, 0.85, -0.05, Kit.LEHM.lightened(0.14), Vector3(1, 0.95, 1.08))
	b.kasten(Vector3(0.66, 0.54, 0.2), 0, 1.07, 0.86, stein)
	b.kasten(Vector3(0.46, 0.36, 0.22), 0, 1.02, 0.88, Kit.DUNKEL)
	b.kasten(Vector3(0.36, 0.12, 0.23), 0, 0.92, 0.89, Kit.GLUT)
	b.kasten(Vector3(0.5, 2.8, 0.5), 0, 2.2, -0.75, stein.darkened(0.14))
	b.kaminkopf(0, 3.6, -0.75)
	if b.fertig():
		b.kasten(Vector3(1.74, 0.08, 1.94), 0, 0.8, 0, stein.darkened(0.18))
		b.walze(0.5, 0.5, 0.1, 0, 3.0, -0.75, Kit.EISEN, 4, Vector3(0, PI * 0.25, 0))
	b.zu()
	b.deko = true
	# Brottisch unter einem Vordach in Volksfarbe.
	b.kasten(Vector3(1.0, 0.07, 0.5), -0.1, 0.8, 1.35, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.07, 0.78, 0.07), -0.1 + sx * 0.44, 0.39, 1.52, b.s.holz)
		b.kasten(Vector3(0.06, 1.9, 0.06), -0.1 + sx * 0.56, 0.95, 1.62, b.s.holz)
	b.kasten(Vector3(1.3, 0.05, 0.8), -0.1, 1.98, 1.3, b.s.akzent, Vector3(0.3, 0, 0))
	for k in 3:
		b.kugel(0.13, -0.42 + 0.3 * k, 0.9, 1.35, BROT.darkened(0.06 * (k % 2)), Vector3(1.25, 0.7, 0.85), 5, 2)
	# Mehlsäcke, Brotschieber und Brennholz am Ofen.
	b.sack(0.85, 1.25)
	b.kugel(0.3, 1.15, 0.3, 1.5, MEHL, Vector3(1, 1.1, 0.9), 5, 3)
	b.kasten(Vector3(0.05, 1.9, 0.05), 2.05, 0.95, 0.95, Kit.HOLZ_HELL, Vector3(-0.12, 0, 0.1))
	b.kasten(Vector3(0.3, 0.36, 0.03), 2.15, 1.95, 0.84, Kit.HOLZ_HELL, Vector3(-0.12, 0, 0.1))
	for k in 5:
		b.stamm(0.1, 0.7, 1.8, 0.1 + 0.19 * (k / 3), 1.3 + 0.22 * (k % 3) - 0.1 * (k / 3), Kit.STAMM.lightened(0.05 * (k % 3)), true)
	b.deko = false
