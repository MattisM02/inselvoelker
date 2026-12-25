extends RefCounted
## Aufbau-Inhalt, Gebäude, Runde 3: Kornspeicher, Jägerhütte, Ziegelei und Heilerhaus. Gleiche Bauweise wie
## g_zivil.gd / g_neu.gd: Kit, Volksfarben aus b.s, Eingang nach +Z, Beiwerk erst am fertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const FELL := Color("#9a6a44")
const FELL_HELL := Color("#c9b08a")
const FELL_GRAU := Color("#7d6f62")
const GEWEIH := Color("#e9dfc6")
const KRAUT := Color("#7f9f6a")
const SALBEI := Color("#a8b89a")
const LAVENDEL := Color("#a99bc4")
const BLUETE := Color("#f1e7cf")


## Kornspeicher: großer Bretterspeicher auf Pilzsteinen (trocken, mäusesicher), steiles Strohdach, Tor im Giebel
## mit Rampe, Ladeluke und Kranbalken darüber, Säcke und Garben davor.
static func kornspeicher(b: Kit) -> void:
	b.platz(4.0, 4.4, 5.0, 0.42)
	var y0 := 0.54
	for sx in [-1.0, 1.0]:
		for k in 3:
			var z := -1.5 + 1.5 * k
			b.walze(0.17, 0.25, 0.42, sx * 1.45, 0.21, z, b.s.stein.darkened(0.1), 6)
			b.walze(0.36, 0.3, 0.12, sx * 1.45, 0.48, z, b.s.stein, 6)
	# Der First läuft nach vorn: Haus um 90° gedreht, der Giebel zeigt zum Eingang.
	b.auf(Kit.at(0, y0, 0, Vector3(0, PI * 0.5, 0)))
	b.haus(3.6, 3.4, 1.7, 2.2, {"sockel": 0.16, "stein": b.s.holz, "wand": b.s.planke, "dach": Kit.STROH, "tuer": null, "giebel": b.s.planke.darkened(0.08), "ueber": 0.3})
	b.zu()
	var wand := y0 + 0.16
	if b.fertig():
		# Bretterfugen an beiden Giebeln, Band in Volksfarbe unter der Traufe.
		for k in 4:
			b.kasten(Vector3(0.04, 1.7, 3.64), -1.02 + 0.68 * k, wand + 0.85, 0, b.s.planke.darkened(0.16))
		b.kasten(Vector3(3.44, 0.2, 3.64), 0, wand + 1.45, 0, b.s.akzent)
		# Tor mit Kreuzstreben.
		b.kasten(Vector3(1.5, 1.4, 0.1), 0, wand + 0.7, 1.83, b.s.holz)
		b.kasten(Vector3(1.3, 1.3, 0.14), 0, wand + 0.65, 1.83, b.s.holz.darkened(0.28))
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.09, 1.6, 0.17), 0, wand + 0.65, 1.83, b.s.planke, Vector3(0, 0, sz * 0.78))
		# Ladeluke mit Läden in Volksfarbe, Kranbalken, Seil und Sack.
		b.kasten(Vector3(0.62, 0.62, 0.1), 0, 3.2, 1.83, b.s.holz.darkened(0.3))
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.3, 0.6, 0.06), sx * 0.47, 3.2, 1.87, b.s.akzent)
		b.kasten(Vector3(0.14, 0.14, 1.0), 0, 3.85, 2.2, b.s.holz)
		b.kasten(Vector3(0.04, 0.7, 0.04), 0, 3.46, 2.6, Kit.DUNKEL)
		b.kugel(0.26, 0, 2.92, 2.6, Color("#d8c9a2"), Vector3(1, 1.2, 0.9), 5, 3)
		# Lüftungsschlitze im hinteren Giebel.
		for k in 3:
			b.kasten(Vector3(0.6, 0.06, 0.1), 0, 3.0 + 0.16 * k, -1.83, b.s.holz.darkened(0.3))
		# First: Strohwulst, von gekreuzten Hölzern gehalten.
		b.walze(0.2, 0.2, 4.3, 0, 4.82, 0, Kit.STROH.darkened(0.14), 6, Vector3(PI * 0.5, 0, 0))
		for k in 4:
			for sx in [-1.0, 1.0]:
				b.kasten(Vector3(0.74, 0.06, 0.06), 0, 4.82, -1.65 + 1.1 * k, b.s.holz, Vector3(0, 0, sx * 0.95))
	# Rampe zum Tor.
	b.kasten(Vector3(1.3, 0.08, 1.36), 0, 0.36, 2.44, b.s.planke, Vector3(0.53, 0, 0))
	b.deko = true
	for k in 3:
		b.kasten(Vector3(1.3, 0.05, 0.07), 0, 0.6 - 0.2 * k, 2.1 + 0.34 * k, b.s.holz, Vector3(0.53, 0, 0))
	b.sack(1.25, 2.3)
	b.sack(1.5, 2.75)
	b.sack(1.3, 2.5, 0.52)
	for k in 3:
		b.walze(0.1, 0.3, 0.9, -1.2 - 0.3 * (k % 2), 0.45, 2.25 + 0.3 * k, Color("#dcbb66").darkened(0.05 * k), 6)
	# Heugabel an der Wand.
	b.kasten(Vector3(0.05, 1.6, 0.05), -1.0, 1.3, 1.92, Kit.HOLZ_HELL, Vector3(0.1, 0, 0.12))
	for k in 3:
		b.kasten(Vector3(0.03, 0.3, 0.03), -1.2 + 0.08 * k, 2.2, 1.84, Kit.EISEN, Vector3(0.1, 0, 0.12))
	b.deko = false


## Jägerhütte: kleines Blockhaus, Geweih am Giebel, Trockengestell mit Fellen, Spannrahmen, Feuerstelle.
static func jaegerhuette(b: Kit) -> void:
	b.platz(3.8, 3.4, 3.9)
	var block: Color = Kit.STAMM.darkened(0.06)
	b.auf(Kit.at(-0.55, 0, -0.4))
	b.haus(2.4, 2.0, 1.7, 1.3, {"sockel": 0.15, "wand": block, "tuer": -0.4, "fenster": [0.6], "giebel": block.darkened(0.1), "kamin": Vector2(0.7, -0.45), "ueber": 0.28})
	if b.fertig():
		# Blockbohlen mit Fugen und Balkenköpfen.
		for k in 4:
			b.kasten(Vector3(2.44, 0.05, 2.04), 0, 0.45 + 0.38 * k, 0, block.darkened(0.22))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					b.kasten(Vector3(0.2, 0.22, 0.2), sx * 1.24, 0.34 + 0.38 * k, sz * 1.04, block.lightened(0.25))
		b.kasten(Vector3(2.44, 0.14, 2.04), 0, 1.72, 0, b.s.akzent)
		# Geweih am rechten Giebel, über dem Trockengestell.
		b.kasten(Vector3(0.08, 0.22, 0.24), 1.24, 2.3, 0, Kit.HOLZ_HELL)
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.05, 0.5, 0.05), 1.28, 2.52, sz * 0.2, GEWEIH, Vector3(sz * 0.6, 0, 0))
			b.kasten(Vector3(0.04, 0.22, 0.04), 1.28, 2.7, sz * 0.3, GEWEIH, Vector3(-sz * 0.25, 0, 0))
			b.kasten(Vector3(0.04, 0.2, 0.04), 1.28, 2.64, sz * 0.14, GEWEIH, Vector3(-sz * 0.2, 0, 0))
		# Fell als Vorhang neben dem Fenster.
		b.kasten(Vector3(0.36, 0.6, 0.05), 1.0, 0.75, 1.04, FELL_GRAU)
	b.zu()
	b.deko = true
	# Trockengestell rechts: zwei Böcke, Stange, vier Felle.
	for sz in [-1.25, 0.45]:
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.08, 1.9, 0.08), 1.45 + sx * 0.22, 0.9, sz, b.s.holz, Vector3(0, 0, sx * 0.24))
	b.kasten(Vector3(0.08, 0.08, 2.0), 1.45, 1.78, -0.4, Kit.HOLZ_HELL)
	var felle: Array[Color] = [FELL, FELL_HELL, FELL_GRAU, FELL.darkened(0.15)]
	for k in 4:
		var z := -1.05 + 0.43 * k
		b.kasten(Vector3(0.05, 0.78, 0.34), 1.45, 1.36, z, felle[k])
		b.kasten(Vector3(0.05, 0.2, 0.5), 1.45, 1.62, z, felle[k])
		b.kasten(Vector3(0.05, 0.2, 0.46), 1.45, 1.08, z, felle[k])
		b.kasten(Vector3(0.05, 0.16, 0.12), 1.45, 0.9, z, felle[k].darkened(0.1))
	# Spannrahmen mit Fell, an die Hütte gelehnt.
	b.auf(Kit.at(0.95, 0, 0.95, Vector3(-0.3, 0.35, 0)))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 1.3, 0.06), sx * 0.45, 0.65, 0, Kit.HOLZ_HELL)
		b.kasten(Vector3(0.96, 0.06, 0.06), 0, 0.65 + sx * 0.6, 0, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.62, 0.86, 0.03), 0, 0.65, 0, FELL_HELL)
	b.kasten(Vector3(0.78, 0.2, 0.03), 0, 0.95, 0, FELL_HELL)
	b.kasten(Vector3(0.78, 0.2, 0.03), 0, 0.38, 0, FELL_HELL)
	b.zu()
	# Feuerstelle: Steinkranz, gekreuzte Scheite, Glut, Spieß auf zwei Astgabeln.
	for k in 7:
		var a := k * TAU / 7.0
		b.kugel(0.14, -0.2 + sin(a) * 0.42, 0.08, 1.3 + cos(a) * 0.3, Kit.FELS.lightened(0.05 * (k % 3)), Vector3(1, 0.7, 1), 5, 2)
	b.stamm(0.07, 0.6, -0.2, 0.1, 1.3, Kit.STAMM.darkened(0.2))
	b.stamm(0.07, 0.5, -0.2, 0.14, 1.3, Kit.STAMM.darkened(0.3), true)
	b.kugel(0.14, -0.2, 0.16, 1.3, Kit.GLUT, Vector3(1, 0.6, 1), 5, 2)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.05, 0.7, 0.05), -0.2 + sx * 0.55, 0.35, 1.3, b.s.holz)
	b.kasten(Vector3(1.25, 0.04, 0.04), -0.2, 0.68, 1.3, Kit.HOLZ_HELL)
	# Holzstapel an der linken Wand.
	for k in 5:
		b.stamm(0.12, 0.8, -2.05 - 0.0, 0.12 + 0.22 * (k / 3), 0.55 + 0.25 * (k % 3) - 0.12 * (k / 3), Kit.STAMM.lightened(0.05 * (k % 3)))
	b.deko = false


## Ziegelei: gemauerter Brennofen mit Feuerloch und rundem Schlot, offener Trockenschuppen mit Ziegelreihen,
## Ziegelstapel, Streichtisch, Lehmgrube und Schubkarre.
static func ziegelei(b: Kit) -> void:
	b.platz(4.8, 4.0, 4.9, 0.46)
	# Brennofen links.
	b.auf(Kit.at(-1.15, 0, -0.5))
	b.kasten(Vector3(2.5, 0.25, 2.5), 0, 0.125, 0, b.s.stein.darkened(0.12))
	b.kasten(Vector3(2.2, 1.9, 2.2), 0, 1.2, 0, Kit.ZIEGEL)
	if b.fertig():
		for k in 4:
			b.kasten(Vector3(2.24, 0.04, 2.24), 0, 0.25 + 0.38 * (k + 1), 0, Kit.ZIEGEL.darkened(0.22))
		b.kasten(Vector3(2.28, 0.1, 2.28), 0, 2.0, 0, Kit.EISEN)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.26, 1.9, 0.26), sx * 1.02, 1.2, sz * 1.02, Kit.ZIEGEL.darkened(0.1))
	# Feuerloch mit Sturz und Glut.
	b.kasten(Vector3(0.8, 0.78, 0.12), 0, 0.64, 1.06, Kit.DUNKEL)
	b.kasten(Vector3(0.56, 0.3, 0.14), 0, 0.42, 1.06, Kit.GLUT)
	b.kasten(Vector3(1.1, 0.18, 0.2), 0, 1.12, 1.08, b.s.stein)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 0.8, 0.18), sx * 0.47, 0.65, 1.08, b.s.stein.darkened(0.08))
	# Schulter (vom Viereck zum Rund) und Schlot.
	b.walze(0.62, 1.5, 0.8, 0, 2.55, 0, Kit.ZIEGEL.darkened(0.06), 4, Vector3(0, PI * 0.25, 0))
	b.walze(0.42, 0.58, 1.8, 0, 3.85, 0, Kit.ZIEGEL.lightened(0.04), 8)
	b.walze(0.5, 0.5, 0.16, 0, 4.75, 0, Kit.ZIEGEL.darkened(0.2), 8)
	b.walze(0.36, 0.36, 0.05, 0, 4.84, 0, Kit.DUNKEL, 8)
	b.walze(0.5, 0.52, 0.1, 0, 3.6, 0, Kit.EISEN, 8)
	b.zu()
	# Trockenschuppen rechts: vier Pfosten, Dach in Volksfarbe, zwei Gestelle voller Ziegel.
	b.auf(Kit.at(1.35, 0, -0.6))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.14, 1.85, 0.14), sx * 0.8, 0.925, sz * 1.1, b.s.holz)
	b.deko = true
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.12, 0.12, 2.4), sx * 0.8, 1.84, 0, b.s.holz)
	b.satteldach(1.7, 2.3, 1.85, 0.55, b.s.dach, 0.25, 0.1)
	b.kasten(Vector3(1.74, 0.1, 0.1), 0, 1.6, 1.1, b.s.akzent)
	for sz in [-0.6, 0.55]:
		for e in 2:
			var y := 0.5 + 0.62 * e
			b.kasten(Vector3(1.5, 0.06, 0.5), 0, y, sz, b.s.planke)
			for i in 5:
				b.kasten(Vector3(0.2, 0.13, 0.42), -0.6 + 0.3 * i, y + 0.1, sz, Kit.ZIEGEL.lightened(0.04 * ((i + e) % 3)))
			for i in 4:
				b.kasten(Vector3(0.2, 0.13, 0.42), -0.45 + 0.3 * i, y + 0.24, sz, Kit.ZIEGEL.darkened(0.04 * ((i + e) % 3)))
	b.zu()
	# Ziegelstapel vorn rechts.
	for k in 18:
		var lage := k / 6
		var i := k % 6
		b.kasten(Vector3(0.4, 0.16, 0.2), 0.75 + 0.43 * (i % 2) + 0.06 * (lage % 2), 0.09 + 0.17 * lage, 1.15 + 0.23 * (i / 2), Kit.ZIEGEL.lightened(0.05 * ((k * 5) % 3)))
	# Streichtisch mit Form und frischen Ziegeln aus Lehm.
	b.kasten(Vector3(1.1, 0.08, 0.55), -0.35, 0.74, 1.5, b.s.planke)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.7, 0.5), -0.35 + sx * 0.45, 0.35, 1.5, b.s.holz)
	for i in 3:
		b.kasten(Vector3(0.2, 0.1, 0.36), -0.7 + 0.26 * i, 0.83, 1.5, Kit.LEHM.lightened(0.04 * i))
	b.kasten(Vector3(0.26, 0.12, 0.42), 0.05, 0.84, 1.5, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.18, 0.13, 0.34), 0.05, 0.85, 1.5, Kit.LEHM.darkened(0.08))
	# Lehmgrube mit Klumpen und Spaten.
	b.walze(0.55, 0.66, 0.1, -1.75, 0.05, 1.45, Kit.LEHM.darkened(0.14), 7)
	b.kugel(0.26, -1.85, 0.14, 1.35, Kit.LEHM, Vector3(1.2, 0.6, 1), 5, 2)
	b.kasten(Vector3(0.05, 0.9, 0.05), -1.45, 0.5, 1.6, Kit.HOLZ_HELL, Vector3(0.2, 0, -0.15))
	# Schubkarre.
	b.auf(Kit.at(2.0, 0, 1.45, Vector3(0, -0.5, 0)))
	b.kasten(Vector3(0.5, 0.26, 0.7), 0, 0.42, 0, b.s.planke, Vector3(-0.12, 0, 0))
	b.walze(0.2, 0.2, 0.08, 0, 0.2, 0.42, b.s.holz.darkened(0.15), 7, Vector3(0, 0, PI * 0.5))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.05, 0.05, 1.3), sx * 0.24, 0.36, -0.1, Kit.HOLZ_HELL, Vector3(-0.12, 0, 0))
		b.kasten(Vector3(0.05, 0.3, 0.05), sx * 0.24, 0.15, -0.35, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.36, 0.12, 0.5), 0, 0.58, 0, Kit.ZIEGEL)
	b.zu()
	b.deko = false


## Heilerhaus: ruhiges Fachwerkhaus, Kräuterbündel an der Giebelwand, Zeichen mit Blatt, Kräutergarten in drei
## Hochbeeten hinter einem niedrigen Zaun, Bank, Krüge und ein Bienenkorb.
static func heilerhaus(b: Kit) -> void:
	b.platz(4.6, 3.8, 4.5)
	b.auf(Kit.at(-0.75, 0, -0.45))
	b.haus(2.8, 2.4, 2.0, 1.6, {"sockel": 0.3, "fachwerk": true, "tuer": -0.55, "fenster": [0.8], "kamin": Vector2(-0.8, -0.5), "giebel": b.s.putz})
	if b.fertig():
		# Zeichen neben der Tür: helle Scheibe mit Blatt, Rand in Volksfarbe.
		b.walze(0.25, 0.25, 0.05, 0.14, 1.3, 1.24, b.s.akzent, 8, Vector3(PI * 0.5, 0, 0))
		b.walze(0.2, 0.2, 0.07, 0.14, 1.3, 1.24, BLUETE, 8, Vector3(PI * 0.5, 0, 0))
		b.kugel(0.13, 0.14, 1.3, 1.27, KRAUT, Vector3(0.6, 1.1, 0.3), 5, 3, Vector3(0, 0, 0.5))
		# Fensterladen in Volksfarbe.
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 0.66, 0.06), 0.8 + sx * 0.44, 1.54, 1.24, b.s.akzent)
		# Trockenstange an der rechten Giebelwand mit Kräuterbündeln.
		b.kasten(Vector3(0.06, 0.06, 1.9), 1.52, 2.0, 0, b.s.holz)
		var buendel: Array[Color] = [KRAUT, LAVENDEL, SALBEI, Kit.GOLD, KRAUT.darkened(0.1), LAVENDEL.lightened(0.1)]
		for k in 6:
			b.walze(0.03, 0.11, 0.36, 1.52, 1.8, -0.75 + 0.3 * k, buendel[k], 5)
	b.zu()
	b.deko = true
	# Kräutergarten rechts: drei Hochbeete.
	var bluete: Array[Color] = [LAVENDEL, Kit.GOLD, BLUETE]
	var gruen: Array[Color] = [SALBEI, KRAUT, Kit.WIESE.darkened(0.12)]
	for k in 3:
		var z := -1.05 + 1.05 * k
		b.kasten(Vector3(1.0, 0.24, 0.72), 1.6, 0.12, z, b.s.planke)
		b.kasten(Vector3(0.86, 0.06, 0.58), 1.6, 0.25, z, Kit.ERDE.darkened(0.12))
		for i in 6:
			var px := 1.32 + 0.28 * (i % 3)
			var pz := z - 0.14 + 0.28 * (i / 3)
			b.kugel(0.13, px, 0.36, pz, gruen[(k + i) % 3], Vector3(1, 0.9, 1), 5, 2)
			if (i + k) % 2 == 0:
				b.kugel(0.055, px + 0.02, 0.5, pz, bluete[k], Vector3.ONE, 4, 2)
	var ecken: Array = [Vector2(1.0, -1.72), Vector2(2.28, -1.72), Vector2(2.28, 1.72), Vector2(1.0, 1.72)]
	for k in 3:
		b.zaun(ecken[k], ecken[k + 1], 0.55)
	# Bank unter dem Fenster mit Mörser.
	b.kasten(Vector3(0.9, 0.08, 0.32), 0.05, 0.44, 1.05, b.s.planke)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.4, 0.28), 0.05 + sx * 0.36, 0.2, 1.05, b.s.holz)
	b.walze(0.1, 0.07, 0.13, 0.25, 0.55, 1.05, b.s.stein, 6)
	b.kasten(Vector3(0.03, 0.2, 0.03), 0.28, 0.66, 1.05, Kit.HOLZ_HELL, Vector3(0, 0, -0.4))
	# Krüge links neben der Tür.
	b.walze(0.13, 0.2, 0.42, -2.05, 0.21, 1.0, Kit.LEHM, 7)
	b.walze(0.15, 0.13, 0.08, -2.05, 0.46, 1.0, Kit.LEHM.darkened(0.12), 7)
	b.walze(0.1, 0.15, 0.3, -1.75, 0.15, 1.2, Kit.LEHM.lightened(0.08), 7)
	# Bienenkorb auf einem Schemel.
	b.kasten(Vector3(0.5, 0.36, 0.5), -1.95, 0.18, 1.6, b.s.holz)
	b.kugel(0.28, -1.95, 0.6, 1.6, Kit.STROH, Vector3(1, 1.25, 1), 7, 4)
	for k in 3:
		b.walze(0.26 - 0.05 * k, 0.29 - 0.04 * k, 0.04, -1.95, 0.52 + 0.14 * k, 1.6, Kit.STROH.darkened(0.16), 7)
	b.kasten(Vector3(0.1, 0.08, 0.06), -1.95, 0.44, 1.87, Kit.DUNKEL)
	b.deko = false
