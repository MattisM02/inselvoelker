extends RefCounted
## Aufbau-Inhalt, Gebäude: Steinbauten der Verteidigung (Mauer, Tor, Türme) und Dorfbauten (Markt, Brunnen,
## Werkstatt, Taverne). Gleiche Bauweise wie g_militaer.gd / g_zivil.gd: Kit, Volksfarben aus b.s, Eingang +Z.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")


## Steinlagen von x0 bis x1: je Lage drei Blöcke in leicht anderem Ton, Fugen versetzt.
static func _lagen(b: Kit, x0: float, x1: float, tiefe: float, y0: float, n: int, lage_h := 0.6) -> void:
	var w := (x1 - x0) / 3.0
	for k in n:
		for i in 3:
			var x := x0 + (i + 0.5) * w
			var ton := 0.04 * ((k * 2 + i * 3) % 4)
			b.kasten(Vector3(w * 0.985, lage_h * 0.97, tiefe - 0.04 * k), x, y0 + (k + 0.5) * lage_h, 0, b.s.stein.darkened(ton))


## Zinnen auf beiden Mauerseiten von x0 bis x1 in der Höhe y.
static func _zinnen(b: Kit, x0: float, x1: float, tiefe: float, y: float) -> void:
	var n := maxi(2, int(round((x1 - x0) / 0.8)))
	for k in n:
		var x := x0 + (k + 0.5) * (x1 - x0) / n
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3((x1 - x0) / n * 0.55, 0.5, 0.2), x, y, sz * (tiefe * 0.5 - 0.1), b.s.stein.darkened(0.06))


## Steinmauer: ein Abschnitt von 4 Einheiten entlang X, lückenlos aneinanderzusetzen. Wehrgang mit Zinnen.
static func steinmauer(b: Kit) -> void:
	b.platz(4.0, 1.1, 3.3, 0.55, false)
	b.kasten(Vector3(4.0, 0.3, 1.2), 0, 0.15, 0, b.s.stein.darkened(0.16))
	_lagen(b, -2.0, 2.0, 1.0, 0.3, 4)
	b.kasten(Vector3(4.0, 0.14, 1.12), 0, 2.72, 0, b.s.stein.darkened(0.2))
	b.kasten(Vector3(4.0, 0.12, 1.14), 0, 2.84, 0, b.s.akzent)
	b.deko = true
	_zinnen(b, -2.0, 2.0, 1.0, 3.15)
	b.deko = false


## Steinmauertor: zwei Mauerstücke, Durchgang mit Sturz und Torhaus-Wehrgang, offene Torflügel aus Planken.
static func steinmauertor(b: Kit) -> void:
	b.platz(4.0, 1.3, 4.4, 0.6, false)
	b.kasten(Vector3(4.0, 0.3, 1.4), 0, 0.15, 0, b.s.stein.darkened(0.16))
	for sx in [-1.0, 1.0]:
		var x0 := 1.0 if sx > 0.0 else -2.0
		_lagen(b, x0, x0 + 1.0, 1.2, 0.3, 5)
		b.kasten(Vector3(1.0, 0.14, 1.32), x0 + 0.5, 3.37, 0, b.s.stein.darkened(0.2))
	# Sturz über dem Durchgang und Wehrgang darüber.
	b.kasten(Vector3(2.2, 0.8, 1.2), 0, 3.0, 0, b.s.stein.darkened(0.1))
	b.kasten(Vector3(2.2, 0.2, 1.2), 0, 2.5, 0.02, b.s.holz)
	b.kasten(Vector3(4.0, 0.14, 1.32), 0, 3.5, 0, b.s.stein.darkened(0.2))
	b.kasten(Vector3(4.0, 0.12, 1.34), 0, 3.62, 0, b.s.akzent)
	# Torflügel stehen offen, leicht nach innen gedreht.
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(sx * 0.95, 0, -0.45, Vector3(0, sx * 1.15, 0)))
		b.kasten(Vector3(0.9, 2.3, 0.1), sx * -0.45, 1.15, 0, b.s.planke)
		b.kasten(Vector3(0.9, 0.12, 0.14), sx * -0.45, 0.6, 0, Kit.EISEN)
		b.kasten(Vector3(0.9, 0.12, 0.14), sx * -0.45, 1.7, 0, Kit.EISEN)
		b.zu()
	b.deko = true
	_zinnen(b, -2.0, 2.0, 1.2, 3.95)
	b.fahne(0, 4.0, 0, 1.2)
	b.deko = false


## Steinwachturm: breiter Schaft aus Steinlagen, vorkragende Plattform mit Zinnen, Kegeldach, Fahne, Tür.
static func steinturm(b: Kit) -> void:
	b.platz(2.9, 2.9, 9.0, 0.5)
	b.kasten(Vector3(3.2, 0.4, 3.2), 0, 0.2, 0, b.s.stein.darkened(0.18))
	for k in 6:
		var br := 2.7 - 0.06 * k
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(br * 0.5, 0.84, br), sx * br * 0.25, 0.8 + k * 0.85, 0, b.s.stein.darkened(0.04 * ((k + int(sx)) % 3 + 1)))
	b.kasten(Vector3(0.8, 1.3, 0.14), 0, 0.85, 1.38, b.s.holz.darkened(0.28))
	b.kasten(Vector3(0.28, 0.5, 0.14), 0, 3.2, 1.3, Kit.DUNKEL)
	b.kasten(Vector3(0.28, 0.5, 0.14), 0, 5.0, 1.27, Kit.DUNKEL)
	b.kasten(Vector3(3.6, 0.5, 3.6), 0, 6.1, 0, b.s.stein.darkened(0.2))
	b.kasten(Vector3(3.64, 0.14, 3.64), 0, 5.8, 0, b.s.akzent)
	b.kasten(Vector3(3.5, 0.2, 3.5), 0, 6.45, 0, b.s.holz)
	b.deko = true
	for sd in [-1.0, 1.0]:
		for k in 4:
			var o := -1.35 + k * 0.9
			b.kasten(Vector3(0.5, 0.55, 0.22), o, 6.8, sd * 1.65, b.s.stein.darkened(0.06))
			b.kasten(Vector3(0.22, 0.55, 0.5), sd * 1.65, 6.8, o, b.s.stein.darkened(0.06))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 1.5, 0.2), sx * 1.0, 7.5, sz * 1.0, b.s.holz)
	b.walze(0.0, 2.0, 1.5, 0, 8.4, 0, b.s.dach, 8)
	b.fahne(0, 9.1, 0, 1.2)
	b.deko = false


## Eckbastion: kräftiger runder Turm, Mauerstümpfe nach +X und -Z, Zinnenkranz, flaches Kegeldach.
static func eckturm(b: Kit) -> void:
	b.platz(3.6, 3.6, 7.2, 0.5)
	b.walze(1.8, 1.95, 0.4, 0, 0.2, 0, b.s.stein.darkened(0.18), 8)
	for k in 5:
		b.walze(1.6 - 0.04 * k, 1.64 - 0.04 * k, 0.82, 0, 0.8 + k * 0.82, 0, b.s.stein.darkened(0.04 * (k % 3)), 8, Vector3(0, PI / 8.0 * (k % 2), 0))
	b.walze(1.85, 1.65, 0.5, 0, 5.1, 0, b.s.stein.darkened(0.2), 8)
	b.walze(1.86, 1.86, 0.12, 0, 4.82, 0, b.s.akzent, 8)
	b.kasten(Vector3(0.3, 0.7, 0.14), 0, 2.6, 1.6, Kit.DUNKEL, Vector3(0, 0, 0))
	b.kasten(Vector3(0.7, 1.2, 0.12), 0, 0.7, 1.58, b.s.holz.darkened(0.28))
	b.deko = true
	for k in 8:
		var a := k * TAU / 8.0
		b.kasten(Vector3(0.5, 0.5, 0.5), sin(a) * 1.6, 5.6, cos(a) * 1.6, b.s.stein.darkened(0.06), Vector3(0, a, 0))
	b.walze(0.0, 1.5, 1.7, 0, 6.6, 0, b.s.dach, 8)
	b.fahne(0, 7.3, 0, 1.3)
	b.deko = false


## Markt: Pflaster, vier Stände mit gestreiften Tüchern in Volksfarbe, Waren darunter, Fass und Kisten.
static func markt(b: Kit) -> void:
	b.platz(5.4, 4.8, 3.2, 0.5, false)
	b.kasten(Vector3(5.4, 0.12, 4.8), 0, 0.06, 0, b.s.stein.darkened(0.1))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * 1.4
			var z: float = sz * 1.1
			b.kasten(Vector3(1.6, 0.7, 0.8), x, 0.55, z, b.s.planke)
			for px in [-0.75, 0.75]:
				for pz in [-0.38, 0.38]:
					b.kasten(Vector3(0.1, 2.3, 0.1), x + px, 1.15, z + pz, b.s.holz)
			b.kasten(Vector3(1.9, 0.1, 1.2), x, 2.35, z, b.s.akzent if (sx * sz) > 0.0 else b.s.putz, Vector3(0.18 * sz, 0, 0))
			b.kasten(Vector3(1.9, 0.08, 0.4), x, 2.22, z + sz * 0.5, b.s.putz if (sx * sz) > 0.0 else b.s.akzent, Vector3(0.18 * sz, 0, 0))
	b.deko = true
	for sx in [-1.0, 1.0]:
		b.kugel(0.2, sx * 1.4 - 0.4, 1.0, -1.1, Kit.GLUT, Vector3.ONE, 5, 3)
		b.kugel(0.2, sx * 1.4 + 0.1, 1.0, -1.1, Kit.WIESE, Vector3.ONE, 5, 3)
		b.kugel(0.2, sx * 1.4 + 0.5, 1.0, -1.1, Kit.GOLD, Vector3.ONE, 5, 3)
		b.sack(sx * 1.4 - 0.4, 1.1, 0.0)
		b.sack(sx * 1.4 + 0.3, 1.1, 0.0)
	b.fass(0, 0.3, 0.34, 0.9)
	b.kiste(0.9, -0.3, 0.6)
	b.kiste(-0.9, 0.3, 0.55, 0.0, 0.4)
	b.fahne(0, 2.4, -1.9, 1.0)
	b.deko = false


## Brunnen: Rundmauer aus Stein, Wasserfläche, zwei Pfosten mit Dach, Seilrolle und Eimer.
static func brunnen(b: Kit) -> void:
	b.platz(2.6, 2.6, 3.2, 0.5, false)
	b.walze(1.15, 1.25, 0.9, 0, 0.45, 0, b.s.stein, 8)
	b.walze(1.2, 1.2, 0.14, 0, 0.95, 0, b.s.stein.darkened(0.14), 8)
	b.walze(0.9, 0.9, 0.06, 0, 0.78, 0, Color("#7fa5b4"), 8)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.14, 2.0, 0.14), sx * 0.95, 1.95, 0, b.s.holz)
	b.kasten(Vector3(2.1, 0.1, 0.14), 0, 2.9, 0, b.s.holz.darkened(0.1))
	b.deko = true
	b.keil(Vector3(2.3, 0.5, 1.5), 0, 3.15, 0, b.s.dach, Vector3(0, 0, 0))
	b.stamm(0.1, 1.9, 0, 2.3, 0, b.s.holz.lightened(0.1))
	b.kasten(Vector3(0.03, 0.8, 0.03), 0.2, 1.8, 0, Kit.HOLZ_HELL)
	b.walze(0.16, 0.2, 0.3, 0.2, 1.3, 0, b.s.holz, 6)
	b.deko = false


## Werkstatt: Haus mit Werkbank vor der Tür, Sägebock, Holzstapel, Esse-Schornstein.
static func werkstatt(b: Kit) -> void:
	b.platz(4.0, 3.2, 4.2, 0.6)
	b.haus(3.4, 2.6, 2.3, 1.4, {"sockel": 0.3, "fachwerk": true, "tuer": 0.6, "tor": 1.0, "fenster": [-1.0], "fenster_y": 1.6, "kamin": Vector2(-0.9, -0.3)})
	b.deko = true
	b.kasten(Vector3(1.4, 0.12, 0.6), -0.7, 0.85, 1.7, b.s.planke)
	for sx in [-0.55, 0.55]:
		b.kasten(Vector3(0.1, 0.8, 0.5), -0.7 + sx, 0.4, 1.7, b.s.holz)
	b.kasten(Vector3(0.7, 0.05, 0.1), -0.9, 0.93, 1.7, Kit.EISEN)
	# Sägebock mit Brett und Holzstapel an der Seite.
	for sd in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.9, 0.08), 1.55 + sd * 0.2, 0.4, 1.5, b.s.holz, Vector3(0, 0, sd * 0.3))
	b.kasten(Vector3(0.9, 0.1, 0.22), 1.55, 0.75, 1.5, b.s.planke)
	for k in 3:
		b.stamm(0.13, 1.3, -1.5 - 0.0, 0.14 + k * 0.22, 1.5 - 0.3 * (k % 2), Kit.HOLZ_HELL.darkened(0.06 * k), true)
	b.deko = false


## Taverne: breites Haus mit Obergeschoss-Vorbau, Schild über der Tür, Bänke und Fässer, Laterne.
static func taverne(b: Kit) -> void:
	b.platz(4.8, 3.6, 5.2, 0.55)
	b.haus(4.4, 3.0, 2.7, 1.6, {"sockel": 0.3, "fachwerk": true, "tuer": 0.0, "tor": 1.1, "fenster": [-1.5, 1.5], "fenster_y": 1.7})
	b.deko = true
	b.kasten(Vector3(1.4, 0.7, 1.0), 0, 3.0, 1.1, b.s.putz, Vector3.ZERO)
	b.keil(Vector3(1.8, 0.7, 1.2), 0, 3.7, 1.1, b.s.dach)
	b.kasten(Vector3(0.4, 0.4, 0.05), 0, 3.0, 1.62, Kit.FENSTER)
	# Wirtshausschild an einem Ausleger.
	b.kasten(Vector3(0.9, 0.08, 0.08), 1.0, 2.5, 1.65, b.s.holz)
	b.kasten(Vector3(0.05, 0.4, 0.05), 1.3, 2.3, 1.65, Kit.HOLZ_HELL)
	b.walze(0.34, 0.34, 0.06, 1.3, 1.95, 1.65, b.s.akzent, 8, Vector3(PI * 0.5, 0, 0))
	b.fass(-2.0, 1.9, 0.34, 0.85)
	b.fass(-1.55, 2.0, 0.3, 0.75)
	b.kasten(Vector3(1.3, 0.1, 0.4), 1.3, 0.5, 2.0, b.s.planke)
	b.kasten(Vector3(0.1, 0.5, 0.35), 0.8, 0.25, 2.0, b.s.holz)
	b.kasten(Vector3(0.1, 0.5, 0.35), 1.8, 0.25, 2.0, b.s.holz)
	b.kasten(Vector3(0.9, 0.08, 0.4), 1.3, 0.72, 2.2, b.s.putz)
	b.deko = false
