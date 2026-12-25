extends RefCounted
## Aufbau-Inhalt, Gebäude: Dorfplatz, Wohnhäuser und Arbeitsgebäude. Jede Funktion beschreibt den fertigen Bau;
## der Baukasten (g_kit.gd) macht daraus Grundriss und halbfertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")


## Dorfplatz: Halle mit Glockentürmchen und Fahne, Vorrat neben dem Tor.
static func dorfplatz(b: Kit) -> void:
	b.platz(5.6, 4.2, 8.6, 0.3)
	b.haus(5.0, 3.5, 2.4, 2.1, {"sockel": 0.4, "fachwerk": true, "tuer": 0.0, "tor": 1.3, "fenster": [-1.8, 1.8], "ueber": 0.3})
	# Glockentürmchen auf dem First.
	b.kasten(Vector3(1.1, 1.5, 1.1), 0, 5.2, 0, b.s.putz.darkened(0.04))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.14, 1.5, 1.16), sx * 0.52, 5.2, 0, b.s.holz)
	b.kasten(Vector3(0.5, 0.6, 1.14), 0, 5.35, 0, Kit.DUNKEL)
	b.kugel(0.2, 0, 5.3, 0.5, Kit.GOLD, Vector3(1, 1.1, 1), 5, 2)
	b.kegeldach(1.05, 1.4, 0, 6.65, 0, b.s.dach2, 4, Vector3(0, PI * 0.25, 0))
	b.fahne(0, 7.2, 0)
	b.deko = true
	b.kiste(-2.2, 2.0, 0.7, 0.0, 0.3)
	b.kiste(-2.25, 2.0, 0.5, 0.7, 0.7)
	b.fass(2.2, 2.0)
	b.sack(1.5, 2.05)


## Wohnhaus klein: Hütte mit Tür, Fenster und Kamin.
static func wohnhaus_klein(b: Kit) -> void:
	b.platz(3.0, 2.6, 4.6)
	b.haus(2.6, 2.2, 1.9, 1.5, {"tuer": -0.45, "fenster": [0.65], "kamin": Vector2(0.7, -0.5)})
	b.deko = true
	b.kasten(Vector3(0.9, 0.1, 0.3), 0.75, 0.42, 1.3, Kit.HOLZ_HELL)
	for sx in [0.4, 1.1]:
		b.kasten(Vector3(0.1, 0.4, 0.26), sx, 0.2, 1.3, b.s.holz)


## Wohnhaus mittel: Fachwerk, zwei Fenster, Kamin, Holzstapel an der Seite.
static func wohnhaus_mittel(b: Kit) -> void:
	b.platz(4.0, 3.0, 5.2)
	b.haus(3.6, 2.6, 2.1, 1.8, {"fachwerk": true, "tuer": 0.0, "fenster": [-1.15, 1.15], "kamin": Vector2(-1.1, -0.6), "giebel": b.s.planke})
	if b.fertig():
		# Gaube über der Tür.
		b.kasten(Vector3(0.9, 0.7, 0.7), 0, 3.15, 1.0, b.s.putz)
		b.kasten(Vector3(0.45, 0.42, 0.1), 0, 3.12, 1.36, Kit.FENSTER)
		b.keil(Vector3(1.2, 0.5, 1.0), 0, 3.75, 0.95, b.s.dach2)
	b.deko = true
	for k in 3:
		b.stamm(0.14, 0.9, 1.5, 0.14 + 0.25 * (k / 2), 1.5 - 0.27 * (k % 2) + 0.13 * (k / 2), Kit.STAMM.lightened(0.05 * k))


## Wohnhaus groß: zwei Geschosse (das obere kragt vor), Quergiebel über dem Eingang, zwei Kamine.
static func wohnhaus_gross(b: Kit) -> void:
	b.platz(4.8, 3.6, 6.8, 0.42)
	b.haus(4.4, 3.0, 3.6, 2.0, {"sockel": 0.3, "fachwerk": true, "tuer": null, "fenster": [-1.6, 1.6], "fenster_y": 3.05, "kamin": Vector2(1.5, -0.7), "giebel": b.s.planke})
	if b.fertig():
		# Geschossband und Fenster unten.
		b.kasten(Vector3(4.6, 0.16, 3.2), 0, 2.1, 0, b.s.holz)
		for fx in [-1.6, 1.6]:
			b.fenster(fx, 1.3, 1.52, 1.0, true)
		b.fenster(1.6, 1.3, -1.52, -1.0, false)
		b.kasten(Vector3(0.48, 2.2, 0.48), -1.6, 5.3, -0.7, b.s.stein.darkened(0.14))
		b.kaminkopf(-1.6, 6.4, -0.7)
	# Quergiebel: Vorbau mit eigenem Dach, First nach vorn.
	b.auf(Kit.at(0, 0, 1.4, Vector3(0, PI * 0.5, 0)))
	b.haus(1.0, 1.7, 3.4, 1.1, {"sockel": 0.3, "tuer": null, "ueber": 0.2, "dach": b.s.dach2})
	b.zu()
	if b.fertig():
		b.tuer(0, 0.3, 1.93, 0.85, 1.7, 3.7)
		b.kasten(Vector3(0.62, 0.66, 0.08), 0, 3.0, 1.93, b.s.holz)
		b.kasten(Vector3(0.5, 0.54, 0.1), 0, 3.0, 1.93, Kit.FENSTER)
		b.kasten(Vector3(0.05, 0.54, 0.12), 0, 3.0, 1.93, b.s.holz)
		b.kasten(Vector3(0.5, 0.05, 0.12), 0, 3.04, 1.93, b.s.holz)
	b.deko = true
	b.fass(2.05, 1.5, 0.28, 0.7)


## Lagerhaus: Bretterwände, großes Tor, Kranbalken am Giebel, Vorrat davor.
static func lagerhaus(b: Kit) -> void:
	b.platz(3.6, 3.0, 4.6)
	b.haus(3.2, 2.5, 2.2, 1.5, {"sockel": 0.2, "wand": b.s.planke, "tuer": 0.0, "tor": 1.5, "giebel": b.s.planke.darkened(0.08)})
	if b.fertig():
		for k in 5:
			b.kasten(Vector3(0.04, 2.2, 2.54), -1.6 + 0.8 * k, 1.3, 0, b.s.planke.darkened(0.16))
		b.kasten(Vector3(3.24, 0.22, 2.56), 0, 2.05, 0, b.s.akzent)
		# Kranbalken mit Seil und Ballen am rechten Giebel.
		b.kasten(Vector3(0.8, 0.14, 0.14), 1.8, 3.3, 0, b.s.holz)
		b.kasten(Vector3(0.04, 1.3, 0.04), 2.05, 2.65, 0, Kit.DUNKEL)
		b.kasten(Vector3(0.42, 0.42, 0.42), 2.05, 1.8, 0, Color("#d8c9a2"))
		b.kasten(Vector3(0.6, 0.7, 0.08), 1.62, 3.0, 0, b.s.holz.darkened(0.25))
	b.deko = true
	b.fass(-1.45, 1.55, 0.26, 0.66)
	b.kiste(1.4, 1.6, 0.55, 0.0, 0.2)


## Holzfällerhütte: Blockhaus, Unterstand mit Stämmen, Hackklotz mit Axt, Sägebock.
static func holzfaeller(b: Kit) -> void:
	b.platz(3.8, 3.0, 4.2)
	var block: Color = Kit.STAMM.lightened(0.06)
	b.auf(Kit.at(-0.5, 0, -0.2))
	b.haus(2.6, 2.2, 1.8, 1.4, {"sockel": 0.15, "wand": block, "dach": b.s.dach, "tuer": -0.4, "fenster": [0.6], "giebel": block.darkened(0.1)})
	if b.fertig():
		# Blockbohlen: helle Fugen und vorstehende Balkenköpfe.
		for k in 4:
			b.kasten(Vector3(2.64, 0.05, 2.24), 0, 0.5 + 0.4 * k, 0, block.darkened(0.2))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					b.kasten(Vector3(0.22, 0.24, 0.22), sx * 1.34, 0.38 + 0.4 * k, sz * 1.14, block.lightened(0.25))
	b.zu()
	b.deko = true
	# Unterstand rechts mit gestapelten Stämmen.
	for sz in [-1.0, 0.6]:
		b.kasten(Vector3(0.14, 1.7, 0.14), 1.75, 0.85, sz, b.s.holz)
	b.kasten(Vector3(1.1, 0.1, 2.2), 1.35, 1.75, -0.2, Kit.STROH, Vector3(0, 0, -0.25))
	for k in 5:
		b.stamm(0.19, 1.8, 1.25 + 0.2 * (k / 3) + 0.38 * (k % 3) - 0.38, 0.19 + 0.34 * (k / 3), -0.2, Kit.STAMM.lightened(0.05 * (k % 3)), true)
	# Hackklotz mit Axt.
	b.walze(0.3, 0.34, 0.5, 0.9, 0.25, 1.15, Kit.STAMM, 7)
	b.walze(0.29, 0.29, 0.03, 0.9, 0.51, 1.15, Kit.STAMM.lightened(0.4), 7)
	b.kasten(Vector3(0.06, 0.7, 0.06), 0.95, 0.82, 1.15, Kit.HOLZ_HELL, Vector3(0, 0, -0.5))
	b.kasten(Vector3(0.26, 0.2, 0.05), 0.83, 0.62, 1.15, Kit.EISEN, Vector3(0, 0, -0.5))


## Bergwerkshaus: Steinhaus am Fels, Stollenmund mit Balken, Schienen und Lore mit Erz.
static func bergwerk(b: Kit) -> void:
	b.platz(4.4, 3.6, 4.2)
	# Fels mit Stollenmund (links).
	b.kugel(1.5, -1.0, 0.7, -0.5, Kit.FELS, Vector3(1.0, 1.25, 0.95), 6, 3, Vector3(0.1, 0.5, 0))
	b.kugel(0.9, -1.85, 0.4, 0.5, Kit.FELS.darkened(0.1), Vector3(1, 0.9, 1), 5, 2)
	b.kugel(0.8, 0.1, 0.5, -1.2, Kit.FELS.lightened(0.07), Vector3(1.2, 1.0, 1), 5, 2, Vector3(0, 1.0, 0.2))
	b.kasten(Vector3(1.0, 1.5, 0.5), -1.0, 0.75, 0.82, Kit.DUNKEL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.18, 1.7, 0.2), -1.0 + sx * 0.6, 0.85, 1.05, b.s.holz)
	b.kasten(Vector3(1.6, 0.2, 0.24), -1.0, 1.75, 1.05, b.s.holz)
	b.kasten(Vector3(0.3, 0.26, 0.24), -0.3, 1.3, 0.55, Color("#b3836a"), Vector3(0.4, 0.5, 0.2))
	# Zechenhaus rechts.
	b.auf(Kit.at(1.15, 0, -0.5))
	b.haus(1.8, 2.0, 1.8, 1.2, {"sockel": 0.2, "wand": b.s.stein.darkened(0.06), "tuer": 0.0, "kamin": Vector2(0.5, -0.5)})
	b.zu()
	b.deko = true
	# Schienen und Lore.
	for sx in [-0.22, 0.22]:
		b.kasten(Vector3(0.06, 0.06, 1.6), -1.0 + sx, 0.07, 1.0, Kit.EISEN)
	for k in 4:
		b.kasten(Vector3(0.7, 0.05, 0.12), -1.0, 0.03, 0.4 + 0.4 * k, b.s.holz)
	b.kasten(Vector3(0.6, 0.42, 0.8), -1.0, 0.4, 1.45, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.64, 0.08, 0.84), -1.0, 0.6, 1.45, Kit.EISEN)
	b.kugel(0.24, -1.0, 0.68, 1.4, Kit.FELS.darkened(0.15), Vector3(1.1, 0.7, 1.3), 5, 2)
	b.kugel(0.13, -0.9, 0.76, 1.6, Color("#b3836a"), Vector3.ONE, 4, 2)
	# Spitzhacke an der Hauswand.
	b.kasten(Vector3(0.06, 0.9, 0.06), 0.5, 0.5, 0.65, Kit.HOLZ_HELL, Vector3(0.25, 0, 0))
	b.kasten(Vector3(0.5, 0.07, 0.07), 0.5, 0.92, 0.55, Kit.EISEN)


## Lehmhütte: runder Lehmbau mit Strohkegel, Brennofen, Ziegelstapel und Lehmgrube.
static func lehmhuette(b: Kit) -> void:
	b.platz(3.8, 3.2, 3.9)
	b.walze(1.25, 1.35, 0.9, -0.6, 0.45, -0.2, Kit.LEHM, 8)
	b.walze(1.2, 1.25, 0.9, -0.6, 1.35, -0.2, Kit.LEHM.lightened(0.06), 8)
	b.walze(1.3, 1.3, 0.12, -0.6, 1.84, -0.2, b.s.holz, 8)
	b.kegeldach(1.65, 1.7, -0.6, 2.7, -0.2, Kit.STROH, 8)
	b.walze(0.0, 0.5, 0.5, -0.6, 3.6, -0.2, Kit.STROH.darkened(0.18), 8)
	b.kasten(Vector3(0.75, 1.5, 0.2), -0.6, 0.75, 1.02, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.95, 0.12, 0.24), -0.6, 1.56, 1.02, b.s.holz)
	b.kasten(Vector3(0.3, 0.3, 0.1), 0.15, 1.2, 0.8, b.s.akzent, Vector3(0, 0.75, 0))
	b.deko = true
	# Brennofen mit Glut.
	b.kugel(0.6, 1.25, 0.35, -0.6, Kit.ZIEGEL.darkened(0.1), Vector3(1, 1.2, 1), 6, 3)
	b.kasten(Vector3(0.4, 0.36, 0.2), 1.25, 0.24, -0.08, Kit.DUNKEL)
	b.kasten(Vector3(0.28, 0.14, 0.22), 1.25, 0.14, -0.08, Kit.GLUT)
	b.walze(0.12, 0.16, 0.5, 1.25, 1.15, -0.7, Kit.ZIEGEL.darkened(0.2), 5)
	# Ziegelstapel und Lehmgrube.
	for k in 6:
		b.kasten(Vector3(0.44, 0.17, 0.24), 1.1 + 0.48 * (k % 2), 0.09 + 0.18 * (k / 2), 0.95 + 0.04 * (k / 2), Kit.ZIEGEL.lightened(0.05 * (k % 3)))
	b.walze(0.5, 0.62, 0.1, 0.55, 0.05, 1.15, Kit.LEHM.darkened(0.12), 7)


## Kornspeicher mit Mühle: achteckiger Turm, Kappe und vier Flügel, daneben der Speicher mit Säcken.
static func kornmuehle(b: Kit) -> void:
	b.platz(4.6, 3.6, 6.4, 0.38)
	b.auf(Kit.at(-0.9, 0, -0.3))
	b.walze(1.3, 1.45, 0.5, 0, 0.25, 0, b.s.stein, 8)
	b.walze(1.05, 1.25, 1.9, 0, 1.45, 0, b.s.putz, 8)
	b.walze(0.85, 1.05, 1.8, 0, 3.3, 0, b.s.putz.darkened(0.04), 8)
	b.walze(1.1, 1.1, 0.12, 0, 2.4, 0, b.s.holz, 8)
	b.kegeldach(1.05, 1.1, 0, 4.75, 0, b.s.dach, 8)
	b.kasten(Vector3(0.75, 1.5, 0.16), 0, 1.2, 1.2, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.4, 0.45, 0.12), 0, 3.1, 0.98, Kit.FENSTER)
	# Flügel: Nabe vorn oben, vier Latten mit Segel.
	b.kasten(Vector3(0.2, 0.2, 0.7), 0, 4.0, 1.1, b.s.holz)
	for k in 4:
		b.auf(Kit.at(0, 4.0, 1.42, Vector3(0, 0, PI * 0.5 * k + 0.4)))
		b.kasten(Vector3(0.1, 2.3, 0.06), 0, 1.15, 0, b.s.holz)
		b.kasten(Vector3(0.52, 1.7, 0.04), 0.3, 1.4, 0, Color("#efe6cf"))
		b.zu()
	b.zu()
	# Speicher rechts: Bretterschuppen.
	b.auf(Kit.at(1.3, 0, -0.4))
	b.haus(1.7, 2.2, 1.6, 1.0, {"sockel": 0.5, "wand": b.s.planke, "tuer": 0.0, "tor": 0.9, "ueber": 0.2, "giebel": b.s.planke})
	b.zu()
	b.deko = true
	b.sack(1.0, 1.25)
	b.sack(1.6, 1.3)
	b.sack(1.3, 1.25, 0.55)
	# Garben.
	for k in 2:
		b.walze(0.1, 0.32, 0.9, -1.9 + 0.5 * k, 0.45, 1.4, Color("#dcbb66").darkened(0.05 * k), 6)


## Schafstall: niedriger Stall mit Strohdach, Pferch mit Schafen, Trog und Heu.
static func schafstall(b: Kit) -> void:
	b.platz(4.6, 3.6, 3.3)
	b.auf(Kit.at(-0.9, 0, -0.5))
	b.haus(2.6, 2.4, 1.5, 1.3, {"sockel": 0.15, "wand": b.s.planke, "dach": Kit.STROH, "tuer": 0.0, "tor": 1.1, "giebel": b.s.planke.darkened(0.08)})
	if b.fertig():
		b.kasten(Vector3(2.64, 0.14, 2.44), 0, 1.3, 0, b.s.akzent)
	b.zu()
	b.deko = true
	var ecken: Array = [Vector2(0.5, -1.6), Vector2(2.2, -1.6), Vector2(2.2, 1.7), Vector2(-2.2, 1.7), Vector2(-2.2, 0.9)]
	for k in ecken.size() - 1:
		if k == 2:
			# Gatter: halbe Länge offen.
			b.zaun(ecken[k], (ecken[k] as Vector2).lerp(ecken[k + 1], 0.55))
			b.zaun((ecken[k] as Vector2).lerp(ecken[k + 1], 0.8), ecken[k + 1])
		else:
			b.zaun(ecken[k], ecken[k + 1])
	b.schaf(1.3, 0.2, 0.6)
	b.schaf(0.9, 1.1, 2.6)
	b.schaf(-1.2, 1.25, 4.4)
	b.kasten(Vector3(1.0, 0.3, 0.42), 1.55, 0.2, -1.1, Kit.HOLZ_HELL.darkened(0.1))
	b.kasten(Vector3(0.9, 0.08, 0.32), 1.55, 0.34, -1.1, Color("#7fa3b5"))
	b.kugel(0.45, -0.3, 0.3, 1.2, Kit.STROH.lightened(0.08), Vector3(1.2, 0.8, 1), 6, 3)
