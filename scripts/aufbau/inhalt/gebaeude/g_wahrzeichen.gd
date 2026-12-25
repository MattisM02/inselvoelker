extends RefCounted
## Aufbau-Inhalt, Gebäude: je Volk ein Wahrzeichen in seiner Bauart. Ausgangspunkt sind die Wahrzeichen des
## früheren Aufbaus auf dem Brett (Zweig aufbau-p4-felder, b_sites.gd), hier im Maßstab des Dorfs:
## Handelsliga – Kontor mit Glockenturm und Markise · Bergvolk – Bergfried mit Zinnen auf dem Fels ·
## Waldläufer – Hüterbaum mit Baumhaus · Seefahrerbund – Leuchtfeuer mit Wärterhaus.
## Nur Dach, Fahne, Markise und Band tragen die Volksfarbe; Holz, Stein und Putz bleiben natürlich.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const LAMPE := Color("#ffd98a")
const GROESSE := {"handelsliga": 13.0, "bergvolk": 11.0, "waldlaeufer": 11.0, "seefahrerbund": 12.0}


static func bauen(b: Kit, volk: String) -> void:
	var g: float = GROESSE.get(volk, 12.0)
	var col: Color = b.s.dach
	var hell: Color = b.s.akzent.lightened(0.18)
	var putz: Color = b.s.putz
	var holz: Color = b.s.holz
	var stein: Color = b.s.stein
	match volk:
		"handelsliga":
			b.platz(5.2, 5.0, 9.4, 0.36)
		"bergvolk":
			b.platz(5.2, 5.0, 10.9, 0.4)
		"waldlaeufer":
			b.platz(4.6, 4.6, 11.2, 0.4)
		_:
			b.platz(5.6, 4.8, 9.3, 0.4)
	b.auf(Transform3D(Basis().scaled(Vector3.ONE * g), Vector3.ZERO))
	match volk:
		"handelsliga":
			# Kontor: Steinsockel, Fachwerkhalle mit steilem Dach, Glockenturm mit goldener Kugel, Markise mit Kisten.
			b.kasten(Vector3(0.36, 0.04, 0.28), 0, 0.02, 0, stein.darkened(0.1))
			b.kasten(Vector3(0.3, 0.17, 0.22), 0, 0.125, 0, putz)
			for x in [-0.146, -0.05, 0.05, 0.146]:
				b.kasten(Vector3(0.012, 0.17, 0.008), x, 0.125, 0.111, holz)
			b.kasten(Vector3(0.3, 0.012, 0.008), 0, 0.15, 0.111, holz)
			b.kasten(Vector3(0.05, 0.085, 0.01), -0.098, 0.083, 0.112, holz.darkened(0.25))
			b.kasten(Vector3(0.036, 0.04, 0.01), 0.0, 0.1, 0.112, Kit.FENSTER)
			b.keil(Vector3(0.22, 0.15, 0.3), 0, 0.285, 0, b.s.planke, Vector3(0, PI * 0.5, 0))
			b.satteldach(0.3, 0.22, 0.21, 0.15, col, 0.03, 0.012)
			if b.fertig():
				# Zweite Fensterreihe mit Läden, Riegel und Streben des Fachwerks, Sturz und Bänder am Tor.
				for x in [-0.098, 0.0, 0.098]:
					b.kasten(Vector3(0.034, 0.036, 0.01), x, 0.178, 0.112, Kit.FENSTER)
					b.kasten(Vector3(0.004, 0.036, 0.012), x, 0.178, 0.112, holz)
					for sx in [-1.0, 1.0]:
						b.kasten(Vector3(0.012, 0.038, 0.009), x + sx * 0.024, 0.178, 0.112, hell.darkened(0.12))
				b.kasten(Vector3(0.3, 0.01, 0.008), 0, 0.2, 0.111, holz)
				for sx in [-1.0, 1.0]:
					b.kasten(Vector3(0.008, 0.06, 0.008), sx * 0.125, 0.07, 0.111, holz, Vector3(0, 0, sx * 0.7))
					b.kasten(Vector3(0.012, 0.042, 0.009), sx * 0.026, 0.1, 0.112, hell.darkened(0.12))
				b.kasten(Vector3(0.064, 0.01, 0.014), -0.098, 0.13, 0.112, holz.lightened(0.1))
				for t in [0.06, 0.105]:
					b.kasten(Vector3(0.046, 0.005, 0.012), -0.098, t, 0.112, Kit.EISEN.darkened(0.12))
				b.kasten(Vector3(0.004, 0.08, 0.012), -0.098, 0.083, 0.112, holz.darkened(0.44))
				# Turm: Gesims, Eckleisten und Schallläden.
				b.kasten(Vector3(0.124, 0.014, 0.124), 0.085, 0.3, -0.045, stein.darkened(0.1))
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						b.kasten(Vector3(0.012, 0.5, 0.012), 0.085 + sx * 0.053, 0.29, -0.045 + sz * 0.053, holz)
				for k in 3:
					b.kasten(Vector3(0.066, 0.006, 0.118), 0.085, 0.465 + 0.02 * k, -0.045, holz)
					b.kasten(Vector3(0.118, 0.006, 0.066), 0.085, 0.465 + 0.02 * k, -0.045, holz)
				b.kasten(Vector3(0.03, 0.05, 0.004), 0.085, 0.36, 0.011, Kit.FENSTER)
			b.kasten(Vector3(0.11, 0.25, 0.11), 0.085, 0.165, -0.045, putz.darkened(0.07))
			b.kasten(Vector3(0.11, 0.25, 0.11), 0.085, 0.415, -0.045, putz.darkened(0.07))
			b.kasten(Vector3(0.112, 0.012, 0.112), 0.085, 0.43, -0.045, holz)
			b.kasten(Vector3(0.062, 0.07, 0.114), 0.085, 0.485, -0.045, holz.darkened(0.3))
			b.kasten(Vector3(0.114, 0.07, 0.062), 0.085, 0.485, -0.045, holz.darkened(0.3))
			b.kugel(0.022, 0.085, 0.482, -0.045, Kit.GOLD, Vector3.ONE, 5, 2)
			b.kegeldach(0.098, 0.15, 0.085, 0.615, -0.045, b.s.dach2, 4, Vector3(0, PI * 0.25, 0))
			b.kugel(0.018, 0.085, 0.7, -0.045, Kit.GOLD, Vector3.ONE, 5, 2)
			b.deko = true
			b.kasten(Vector3(0.2, 0.008, 0.085), 0.035, 0.115, 0.158, hell, Vector3(0.38, 0, 0))
			b.kasten(Vector3(0.05, 0.009, 0.087), 0.035, 0.116, 0.158, putz, Vector3(0.38, 0, 0))
			for x in [-0.06, 0.13]:
				b.kasten(Vector3(0.01, 0.1, 0.01), x, 0.05, 0.19, holz)
			b.kasten(Vector3(0.05, 0.04, 0.04), 0.06, 0.06, 0.17, Kit.HOLZ_HELL)
			b.kasten(Vector3(0.04, 0.035, 0.04), 0.01, 0.057, 0.175, Kit.STAMM, Vector3(0, 0.3, 0))
		"bergvolk":
			# Bergfried: Fels, runder Turm mit Zinnenkranz, Wachturm mit Kegeldach und Fahne, Tor, Nebenturm.
			b.kugel(0.21, 0, 0.03, 0, Kit.FELS, Vector3(1.0, 0.34, 0.9))
			b.kugel(0.09, -0.17, 0.03, 0.1, Kit.FELS.darkened(0.1), Vector3(1.0, 0.6, 1.0), 5, 2)
			b.walze(0.142, 0.155, 0.22, 0, 0.18, 0, stein.darkened(0.12), 8)
			b.walze(0.13, 0.142, 0.22, 0, 0.4, 0, stein.darkened(0.1), 8)
			b.walze(0.158, 0.15, 0.03, 0, 0.5, 0, stein.darkened(0.25), 8)
			b.walze(0.165, 0.158, 0.05, 0, 0.54, 0, stein.darkened(0.08), 8)
			for k in 8:
				var a := TAU * k / 8.0
				b.kasten(Vector3(0.05, 0.05, 0.034), sin(a) * 0.148, 0.59, cos(a) * 0.148, stein.darkened(0.04), Vector3(0, a, 0))
			b.walze(0.075, 0.085, 0.17, 0, 0.65, 0, stein.darkened(0.15), 6)
			b.kegeldach(0.108, 0.17, 0, 0.82, 0, col, 6)
			b.kasten(Vector3(0.008, 0.1, 0.008), 0, 0.945, 0, holz)
			b.kasten(Vector3(0.085, 0.05, 0.006), 0.046, 0.965, 0, hell)
			b.kasten(Vector3(0.07, 0.11, 0.02), 0, 0.13, 0.15, holz.darkened(0.3))
			b.kasten(Vector3(0.09, 0.02, 0.03), 0, 0.195, 0.15, stein.darkened(0.3))
			b.kasten(Vector3(0.022, 0.05, 0.012), 0.06, 0.36, 0.125, LAMPE, Vector3(0, 0.45, 0))
			b.kasten(Vector3(0.022, 0.05, 0.012), -0.06, 0.36, 0.125, LAMPE, Vector3(0, -0.45, 0))
			b.walze(0.055, 0.065, 0.3, 0.175, 0.2, 0.03, stein.darkened(0.18), 6)
			b.kegeldach(0.075, 0.12, 0.175, 0.41, 0.03, b.s.dach2, 6)
		"waldlaeufer":
			# Hüterbaum: Wurzeln, Stamm, Plattform mit Baumhaus und Leiter, darüber die Krone in drei Stufen, Laternen.
			b.walze(0.075, 0.13, 0.07, 0, 0.035, 0, holz, 6)
			b.walze(0.062, 0.075, 0.28, 0, 0.19, 0, holz.lightened(0.08), 6)
			b.walze(0.052, 0.062, 0.28, 0, 0.47, 0, holz.lightened(0.08), 6)
			b.walze(0.185, 0.17, 0.02, 0, 0.3, 0, Kit.HOLZ_HELL, 6)
			for k in 6:
				var a := TAU * (k + 0.5) / 6.0
				b.kasten(Vector3(0.012, 0.05, 0.012), sin(a) * 0.165, 0.335, cos(a) * 0.165, Kit.STAMM)
			b.kasten(Vector3(0.13, 0.1, 0.11), 0.075, 0.36, 0.04, Kit.STAMM.lightened(0.1))
			b.kasten(Vector3(0.035, 0.06, 0.006), 0.075, 0.345, 0.097, holz.darkened(0.3))
			b.kegeldach(0.115, 0.1, 0.075, 0.46, 0.04, col, 4, Vector3(0, PI * 0.25, 0))
			b.kasten(Vector3(0.05, 0.31, 0.008), -0.1, 0.15, 0.13, Kit.HOLZ_HELL.darkened(0.1), Vector3(-0.28, 0.5, 0))
			b.walze(0.03, 0.29, 0.2, 0, 0.64, 0, Color("#4f6f3a"), 7)
			b.walze(0.02, 0.225, 0.19, 0, 0.78, 0, Color("#5d7d44"), 7, Vector3(0, 0.4, 0))
			b.walze(0.0, 0.15, 0.19, 0, 0.915, 0, Color("#6c8c4f"), 7, Vector3(0, 0.8, 0))
			b.kasten(Vector3(0.006, 0.07, 0.006), -0.13, 0.5, 0.06, holz)
			b.kasten(Vector3(0.026, 0.032, 0.026), -0.13, 0.455, 0.06, LAMPE)
			b.kasten(Vector3(0.006, 0.07, 0.006), 0.12, 0.5, -0.1, holz)
			b.kasten(Vector3(0.026, 0.032, 0.026), 0.12, 0.455, -0.1, LAMPE)
			b.kasten(Vector3(0.07, 0.04, 0.006), 0.15, 0.43, 0.04, hell)
		_:
			# Leuchtfeuer: Fels und Sockel, Turm in drei Bändern (das mittlere in Volksfarbe), Umgang, Laterne, Haube,
			# daneben das Wärterhaus.
			b.kugel(0.2, 0, 0.02, 0, Kit.FELS, Vector3(1.0, 0.3, 0.9))
			b.walze(0.15, 0.17, 0.05, 0, 0.065, 0, stein.darkened(0.15), 8)
			b.walze(0.108, 0.128, 0.17, 0, 0.175, 0, putz, 8)
			b.walze(0.092, 0.108, 0.14, 0, 0.33, 0, col, 8)
			b.walze(0.08, 0.092, 0.14, 0, 0.47, 0, putz, 8)
			b.walze(0.122, 0.108, 0.022, 0, 0.551, 0, holz, 8)
			for k in 8:
				var a := TAU * k / 8.0
				b.kasten(Vector3(0.008, 0.034, 0.008), sin(a) * 0.112, 0.578, cos(a) * 0.112, holz.lightened(0.15))
			b.walze(0.058, 0.058, 0.09, 0, 0.607, 0, LAMPE, 6)
			b.walze(0.075, 0.07, 0.012, 0, 0.657, 0, holz, 6)
			b.kegeldach(0.088, 0.085, 0, 0.705, 0, b.s.dach2, 6)
			b.kugel(0.014, 0, 0.755, 0, Kit.GOLD, Vector3.ONE, 5, 2)
			b.kasten(Vector3(0.04, 0.075, 0.012), 0, 0.128, 0.124, holz.darkened(0.3))
			b.kasten(Vector3(0.022, 0.034, 0.01), 0, 0.34, 0.1, holz.darkened(0.3))
			b.kasten(Vector3(0.13, 0.09, 0.11), 0.165, 0.085, 0.03, putz.darkened(0.05))
			b.keil(Vector3(0.11, 0.07, 0.13), 0.165, 0.165, 0.03, putz.darkened(0.05), Vector3(0, PI * 0.5, 0))
			b.auf(Kit.at(0.165, 0, 0.03))
			b.satteldach(0.13, 0.11, 0.13, 0.07, hell, 0.012, 0.01)
			b.zu()
			b.kasten(Vector3(0.03, 0.03, 0.006), 0.165, 0.09, 0.087, Kit.FENSTER)
	b.zu()
