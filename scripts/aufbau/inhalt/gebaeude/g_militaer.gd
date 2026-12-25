extends RefCounted
## Aufbau-Inhalt, Gebäude: Militär – Schmiede (Waffen), Kaserne (Einheiten), Wachturm, Palisade und Tor.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")


## Speer an einer Wand oder im Ständer: Schaft mit Eisenspitze, Fuß bei (x, y, z).
static func _speer(b: Kit, x: float, y: float, z: float, neig := 0.0) -> void:
	b.auf(Kit.at(x, y, z, Vector3(neig, 0, 0)))
	b.kasten(Vector3(0.05, 1.7, 0.05), 0, 0.85, 0, Kit.HOLZ_HELL)
	b.walze(0.0, 0.07, 0.24, 0, 1.8, 0, Kit.EISEN, 4)
	b.zu()


## Rundschild in Volksfarbe, flach an einer Fläche mit Blick nach +Z.
static func _schild(b: Kit, x: float, y: float, z: float) -> void:
	b.walze(0.28, 0.28, 0.06, x, y, z, b.s.akzent, 8, Vector3(PI * 0.5, 0, 0))
	b.walze(0.09, 0.09, 0.1, x, y, z, Kit.EISEN, 6, Vector3(PI * 0.5, 0, 0))


## Schmiede: Steinhaus mit großem Kamin, offenes Vordach mit Esse und Amboss, Waffenständer.
static func schmiede(b: Kit) -> void:
	b.platz(3.6, 3.2, 4.8)
	b.auf(Kit.at(0, 0, -0.5))
	b.haus(3.0, 1.9, 2.0, 1.4, {"sockel": 0.2, "wand": b.s.stein.darkened(0.05), "tuer": 0.9, "kamin": null, "giebel": b.s.planke})
	b.zu()
	# Kamin der Esse: breit, bis über den First.
	b.kasten(Vector3(0.9, 2.2, 0.8), -0.85, 1.1, 0.2, b.s.stein.darkened(0.16))
	b.kasten(Vector3(0.6, 2.3, 0.6), -0.85, 3.3, 0.1, b.s.stein.darkened(0.2))
	b.kasten(Vector3(0.72, 0.14, 0.72), -0.85, 4.5, 0.1, b.s.stein.darkened(0.3))
	b.kasten(Vector3(0.6, 0.5, 0.2), -0.85, 0.95, 0.56, Kit.DUNKEL)
	b.kasten(Vector3(0.46, 0.18, 0.22), -0.85, 0.82, 0.57, Kit.GLUT)
	if b.fertig():
		# Vordach auf zwei Pfosten.
		for sx in [-1.45, 1.45]:
			b.kasten(Vector3(0.16, 2.0, 0.16), sx, 1.0, 1.4, b.s.holz)
		b.kasten(Vector3(3.3, 0.12, 1.3), 0, 2.2, 0.95, b.s.dach2, Vector3(0.22, 0, 0))
		b.kasten(Vector3(3.1, 0.14, 0.14), 0, 2.0, 1.4, b.s.holz)
	b.deko = true
	# Amboss auf dem Klotz, Hammer, Wassertrog.
	b.walze(0.26, 0.3, 0.5, 0.1, 0.25, 1.0, Kit.STAMM, 7)
	b.kasten(Vector3(0.5, 0.16, 0.2), 0.1, 0.72, 1.0, Kit.EISEN.darkened(0.15))
	b.kasten(Vector3(0.22, 0.14, 0.16), 0.1, 0.57, 1.0, Kit.EISEN.darkened(0.25))
	b.keil(Vector3(0.18, 0.3, 0.2), 0.42, 0.72, 1.0, Kit.EISEN.darkened(0.15), Vector3(0, 0, -PI * 0.5))
	b.kasten(Vector3(0.05, 0.05, 0.4), 0.05, 0.84, 1.02, Kit.HOLZ_HELL, Vector3(0, 0.5, 0))
	b.kasten(Vector3(0.16, 0.1, 0.1), -0.05, 0.86, 0.87, Kit.EISEN)
	b.kasten(Vector3(0.9, 0.36, 0.42), -0.9, 0.18, 1.25, Kit.HOLZ_HELL.darkened(0.1))
	b.kasten(Vector3(0.8, 0.06, 0.32), -0.9, 0.35, 1.25, Color("#7fa3b5"))
	# Waffenständer rechts: Speere und Schild.
	b.kasten(Vector3(0.9, 0.08, 0.08), 1.35, 1.1, 1.05, b.s.holz, Vector3(0, PI * 0.5, 0))
	for k in 3:
		_speer(b, 1.4, 0.0, 0.7 + 0.3 * k, 0.0)
	_schild(b, 1.2, 0.5, 1.5)


## Kaserne: lange Halle (unten Stein, oben Putz), Eckturm mit Fahne, Banner, Übungspuppe und Waffenständer.
static func kaserne(b: Kit) -> void:
	b.platz(4.6, 3.4, 7.4, 0.36)
	b.auf(Kit.at(-0.4, 0, -0.4))
	b.haus(3.6, 2.3, 2.7, 1.5, {"sockel": 0.3, "fachwerk": true, "tuer": -0.3, "tor": 1.2, "fenster": [-1.3, 0.9], "fenster_y": 2.45})
	if b.fertig():
		b.kasten(Vector3(3.64, 1.3, 2.34), 0, 0.95, 0, b.s.stein.darkened(0.05))
		# Banner in Volksfarbe neben dem Tor.
		for sx in [-1.25, 0.65]:
			b.kasten(Vector3(0.4, 0.9, 0.05), sx, 1.25, 1.2, b.s.akzent)
			b.keil(Vector3(0.4, 0.25, 0.05), sx, 0.68, 1.2, b.s.akzent, Vector3(0, 0, PI))
	b.zu()
	# Eckturm rechts hinten.
	b.kasten(Vector3(1.5, 0.3, 1.5), 1.5, 0.15, -0.9, b.s.stein)
	b.kasten(Vector3(1.3, 2.2, 1.3), 1.5, 1.4, -0.9, b.s.stein.darkened(0.08))
	b.kasten(Vector3(1.3, 1.9, 1.3), 1.5, 3.45, -0.9, b.s.stein.darkened(0.12))
	b.kasten(Vector3(1.55, 0.3, 1.55), 1.5, 4.5, -0.9, b.s.stein.darkened(0.2))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.4, 0.4, 0.4), 1.5 + sx * 0.58, 4.85, -0.9 + sz * 0.58, b.s.stein.darkened(0.06))
	b.kegeldach(0.85, 1.0, 1.5, 5.2, -0.9, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	b.fahne(1.5, 5.5, -0.9, 1.5)
	b.kasten(Vector3(0.3, 0.5, 0.1), 1.5, 3.4, -0.24, Kit.DUNKEL)
	b.deko = true
	# Übungspuppe und Waffenständer vor dem Turm.
	b.kasten(Vector3(0.1, 1.5, 0.1), 1.6, 0.75, 1.0, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.9, 0.1, 0.1), 1.6, 1.2, 1.0, Kit.HOLZ_HELL)
	b.kugel(0.3, 1.6, 1.0, 1.0, Kit.STROH, Vector3(1, 1.3, 0.8), 5, 3)
	b.kugel(0.18, 1.6, 1.62, 1.0, Kit.STROH.lightened(0.08), Vector3.ONE, 5, 2)
	_schild(b, 1.6, 1.0, 1.26)
	_speer(b, 1.0, 0.0, 0.35, -0.2)
	_speer(b, 1.25, 0.0, 0.35, -0.2)


## Wachturm: Steinsockel, Holzschaft, vorkragende Plattform mit Brüstung, Zeltdach, Fahne und Leiter.
static func wachturm(b: Kit) -> void:
	b.platz(2.2, 2.2, 7.6, 0.42)
	b.kasten(Vector3(2.0, 1.4, 2.0), 0, 0.7, 0, b.s.stein.darkened(0.06))
	b.kasten(Vector3(2.1, 0.16, 2.1), 0, 1.45, 0, b.s.stein.darkened(0.2))
	b.kasten(Vector3(1.6, 1.3, 1.6), 0, 2.15, 0, b.s.planke)
	b.kasten(Vector3(1.6, 1.3, 1.6), 0, 3.45, 0, b.s.planke.darkened(0.05))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.18, 1.3, 0.18), sx * 0.76, 2.15, sz * 0.76, b.s.holz)
			b.kasten(Vector3(0.18, 1.3, 0.18), sx * 0.76, 3.45, sz * 0.76, b.s.holz)
			# Streben unter der Plattform.
			b.kasten(Vector3(0.12, 0.8, 0.12), sx * 0.95, 3.85, sz * 0.95, b.s.holz, Vector3(sz * 0.6, 0, -sx * 0.6))
	b.kasten(Vector3(0.7, 1.2, 0.1), 0, 0.6, 1.0, b.s.holz.darkened(0.28))
	b.kasten(Vector3(0.3, 0.45, 0.1), 0, 2.9, 0.8, Kit.DUNKEL)
	if b.fertig():
		# Steinlagen und hellere Ecksteine am Sockel, Türrahmen mit Bändern, Bretterfugen am Schaft, Fensterrahmen.
		for k in 3:
			b.kasten(Vector3(2.03, 0.04, 2.03), 0, 0.36 + 0.35 * k, 0, b.s.stein.darkened(0.2))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				for k in 2:
					b.kasten(Vector3(0.34, 0.3, 0.34), sx * 0.86, 0.2 + 0.7 * k, sz * 0.86, b.s.stein.lightened(0.08))
			b.kasten(Vector3(0.1, 1.3, 0.12), sx * 0.4, 0.65, 1.0, b.s.holz)
			b.kasten(Vector3(0.06, 0.55, 0.12), sx * 0.18, 2.9, 0.8, b.s.holz)
		b.kasten(Vector3(0.9, 0.12, 0.14), 0, 1.3, 1.0, b.s.holz.lightened(0.08))
		for t in [0.35, 0.9]:
			b.kasten(Vector3(0.66, 0.06, 0.12), 0, t, 1.0, Kit.EISEN.darkened(0.12))
		b.kasten(Vector3(0.46, 0.06, 0.14), 0, 2.64, 0.8, b.s.holz.lightened(0.14))
		for k in 5:
			var o := -0.54 + 0.27 * k
			b.kasten(Vector3(0.03, 2.56, 1.63), o, 2.8, 0, b.s.planke.darkened(0.18))
			b.kasten(Vector3(1.63, 2.56, 0.03), 0, 2.8, o, b.s.planke.darkened(0.18))
		b.kasten(Vector3(1.66, 0.1, 1.66), 0, 2.8, 0, b.s.holz)
	b.kasten(Vector3(2.5, 0.16, 2.5), 0, 4.2, 0, b.s.holz)
	# Brüstung aus Brettern rundum, Band in Volksfarbe.
	for sd in [-1.0, 1.0]:
		b.kasten(Vector3(2.5, 0.55, 0.12), 0, 4.55, sd * 1.19, b.s.planke.lightened(0.05))
		b.kasten(Vector3(0.12, 0.55, 2.5), sd * 1.19, 4.55, 0, b.s.planke)
	b.kasten(Vector3(2.56, 0.12, 2.56), 0, 4.34, 0, b.s.akzent)
	if b.fertig():
		# Handlauf und Brettfugen der Brüstung, Balkenköpfe unter der Plattform.
		for sd in [-1.0, 1.0]:
			b.kasten(Vector3(2.62, 0.07, 0.2), 0, 4.86, sd * 1.19, b.s.holz)
			b.kasten(Vector3(0.2, 0.07, 2.62), sd * 1.19, 4.86, 0, b.s.holz)
			for k in 7:
				var o := -0.96 + 0.32 * k
				b.kasten(Vector3(0.03, 0.5, 0.14), o, 4.56, sd * 1.19, b.s.planke.darkened(0.2))
				b.kasten(Vector3(0.14, 0.5, 0.03), sd * 1.19, 4.56, o, b.s.planke.darkened(0.2))
			for k in 4:
				b.kasten(Vector3(0.12, 0.12, 0.3), -0.9 + 0.6 * k, 4.08, sd * 1.2, b.s.holz.lightened(0.1))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.14, 1.6, 0.14), sx * 1.05, 5.4, sz * 1.05, b.s.holz)
	b.kegeldach(1.9, 1.4, 0, 6.6, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	b.fahne(0, 7.0, 0, 1.2)
	b.deko = true
	# Leiter an der linken Seite bis zur Plattform.
	b.auf(Kit.at(-1.25, 0, 0, Vector3(0, 0, -0.08)))
	for sz in [-0.2, 0.2]:
		b.kasten(Vector3(0.06, 4.2, 0.06), 0, 2.1, sz, b.s.holz)
	for k in 10:
		b.kasten(Vector3(0.05, 0.05, 0.4), 0, 0.3 + k * 0.4, 0, Kit.HOLZ_HELL)
	b.zu()


## Pfahlreihe von x0 bis x1 (Spitzen oben), dazu ein Querholz innen.
static func _pfaehle(b: Kit, x0: float, x1: float) -> void:
	var n := int(round((x1 - x0) / 0.4))
	for k in n:
		if b.stufe == 1 and k * 5 >= n * 3:
			break  # halbfertig: die Reihe ist erst zu drei Fünfteln gesetzt
		var x := x0 + (k + 0.5) * (x1 - x0) / n
		var h := 2.3 + 0.18 * ((k * 7) % 3)
		var col: Color = Kit.STAMM.lightened(0.05 * ((k * 5) % 4))
		b.walze(0.19, 0.21, h, x, h * 0.5, 0, col, 6)
		b.walze(0.0, 0.19, 0.45, x, h + 0.22, 0, col.lightened(0.22), 6)
	if b.fertig():
		b.kasten(Vector3(x1 - x0, 0.14, 0.1), (x0 + x1) * 0.5, 1.5, -0.22, b.s.holz)
	var x2 := x1 if b.fertig() else x0 + (x1 - x0) * 0.6
	b.kasten(Vector3(x2 - x0, 0.14, 0.1), (x0 + x2) * 0.5, 0.6, -0.22, b.s.holz)


## Palisade: ein Abschnitt von 4 Einheiten entlang X; Abschnitte lassen sich lückenlos aneinandersetzen.
static func palisade(b: Kit) -> void:
	b.platz(4.0, 0.8, 3.0, 1.0, false)
	_pfaehle(b, -2.0, 2.0)


## Palisadentor: zwei Pfahlstücke, Torpfosten mit Sturz und Wehrgang, zwei Torflügel mit Band in Volksfarbe.
static func palisadentor(b: Kit) -> void:
	b.platz(4.0, 0.8, 4.4, 0.6, false)
	_pfaehle(b, -2.0, -1.2)
	_pfaehle(b, 1.2, 2.0)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.34, 3.4, 0.4), sx * 1.05, 1.7, 0, b.s.holz)
		b.kasten(Vector3(0.82, 2.2, 0.12), sx * 0.44, 1.15, 0.05, b.s.planke)
		b.kasten(Vector3(0.82, 0.14, 0.16), sx * 0.44, 1.7, 0.05, Kit.EISEN)
		b.kasten(Vector3(0.82, 0.14, 0.16), sx * 0.44, 0.6, 0.05, Kit.EISEN)
		if b.fertig():
			b.kasten(Vector3(0.08, 1.2, 0.14), sx * 0.44, 1.15, 0.06, b.s.planke.darkened(0.2), Vector3(0, 0, sx * 0.62))
			for k in 3:
				b.kasten(Vector3(0.02, 2.2, 0.13), sx * (0.2 + 0.2 * k), 1.15, 0.05, b.s.planke.darkened(0.25))
			b.kugel(0.06, sx * 0.14, 1.2, 0.15, Kit.EISEN.darkened(0.2), Vector3.ONE, 5, 2)
			# Kopfband zwischen Pfosten und Sturz.
			b.kasten(Vector3(0.16, 0.7, 0.3), sx * 0.75, 3.0, 0, b.s.holz.lightened(0.06), Vector3(0, 0, sx * 0.78))
	b.kasten(Vector3(2.7, 0.3, 0.5), 0, 3.4, 0, b.s.holz)
	b.kasten(Vector3(2.9, 0.12, 1.0), 0, 3.6, -0.1, b.s.planke.darkened(0.08))
	b.kasten(Vector3(2.9, 0.5, 0.1), 0, 3.9, 0.36, b.s.planke)
	b.kasten(Vector3(2.9, 0.14, 0.12), 0, 3.9, 0.37, b.s.akzent)
	b.fahne(1.3, 3.6, 0.3, 0.9)
