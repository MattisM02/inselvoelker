extends RefCounted
## Aufbau-Inhalt, Gebäude, Runde 6 (Militär): Übungsplatz, Bogenschützenturm, Schildmacherei, Waffenkammer,
## Signalturm, Reiterstall und Zeughaus. Gleiche Bauweise wie g_runde4.gd: Kit, Volksfarben aus b.s, Eingang nach
## +Z, Beiwerk erst am fertigen Bau.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const SAND := Color("#d9c79c")
const FUCHS := Color("#8a5d3a")
const FALBE := Color("#cdb48a")
const HEU := Color("#dcbb66")


## Rundschild an einer Wand mit Blick nach +Z: Scheibe in farbe, Rand und Buckel.
static func _rundschild(b: Kit, x: float, y: float, z: float, r: float, farbe: Color) -> void:
	b.walze(r, r, 0.05, x, y, z, Kit.HOLZ_HELL.darkened(0.2), 8, Vector3(PI * 0.5, 0, 0))
	b.walze(r * 0.86, r * 0.86, 0.07, x, y, z, farbe, 8, Vector3(PI * 0.5, 0, 0))
	b.kugel(r * 0.26, x, y, z + 0.04, Kit.GOLD, Vector3(1, 1, 0.6), 5, 2)


## Spitzschild an einer Wand mit Blick nach +Z.
static func _spitzschild(b: Kit, x: float, y: float, z: float, g: float, farbe: Color) -> void:
	b.kasten(Vector3(g, g * 0.7, 0.05), x, y + g * 0.35, z, farbe)
	b.keil(Vector3(g, g * 0.8, 0.05), x, y - g * 0.4, z, farbe, Vector3(0, 0, PI))
	b.kasten(Vector3(g * 0.22, g * 1.2, 0.07), x, y + g * 0.05, z, Kit.WOLLE)
	b.kugel(g * 0.17, x, y + g * 0.3, z + 0.04, Kit.GOLD, Vector3(1, 1, 0.6), 5, 2)


## Zielscheibe auf einem Dreibein, Blick nach +Z, gedreht um dreh.
static func _scheibe(b: Kit, x: float, z: float, dreh: float) -> void:
	b.auf(Kit.at(x, 0, z, Vector3(0, dreh, 0)))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 1.5, 0.06), sx * 0.3, 0.7, -0.05, Kit.HOLZ_HELL, Vector3(0.12, 0, sx * 0.2))
	b.kasten(Vector3(0.06, 1.5, 0.06), 0, 0.68, -0.42, Kit.HOLZ_HELL, Vector3(-0.45, 0, 0))
	b.walze(0.46, 0.46, 0.12, 0, 1.0, 0, Kit.STROH, 8, Vector3(PI * 0.5 - 0.12, 0, 0))
	b.walze(0.34, 0.34, 0.13, 0, 1.0, 0.012, Kit.WOLLE, 8, Vector3(PI * 0.5 - 0.12, 0, 0))
	b.walze(0.2, 0.2, 0.14, 0, 1.0, 0.024, b.s.akzent, 8, Vector3(PI * 0.5 - 0.12, 0, 0))
	b.walze(0.07, 0.07, 0.15, 0, 1.0, 0.036, Kit.GOLD, 6, Vector3(PI * 0.5 - 0.12, 0, 0))
	b.kasten(Vector3(0.025, 0.025, 0.5), 0.12, 1.12, 0.3, Kit.HOLZ_HELL)
	b.zu()


## Speer oder Hellebarde, senkrecht an ein Gestell gelehnt.
static func _speer(b: Kit, x: float, z: float, l: float, axt: bool) -> void:
	b.kasten(Vector3(0.045, l, 0.045), x, l * 0.5, z, Kit.HOLZ_HELL)
	b.walze(0.0, 0.06, 0.24, x, l + 0.1, z, Kit.EISEN.lightened(0.15), 4)
	if axt:
		b.kasten(Vector3(0.22, 0.2, 0.03), x + 0.1, l - 0.12, z, Kit.EISEN.lightened(0.1))


## Pferdekopf, der aus einer Stalltür nach +Z schaut.
static func _pferdekopf(b: Kit, x: float, y: float, z: float, fell: Color) -> void:
	b.kasten(Vector3(0.26, 0.66, 0.3), x, y, z + 0.1, fell, Vector3(0.7, 0, 0))
	b.kasten(Vector3(0.08, 0.56, 0.1), x, y + 0.12, z - 0.02, fell.darkened(0.4), Vector3(0.7, 0, 0))
	b.kasten(Vector3(0.22, 0.25, 0.5), x, y + 0.2, z + 0.48, fell, Vector3(0.4, 0, 0))
	b.kasten(Vector3(0.18, 0.17, 0.16), x, y + 0.08, z + 0.72, fell.darkened(0.25), Vector3(0.4, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 0.14, 0.06), x + sx * 0.08, y + 0.44, z + 0.3, fell.darkened(0.15))


## Übungsplatz: eingezäunter Sandplatz mit Strohpuppen, Zielscheibe, Gestell mit Übungswaffen und Fahne.
static func uebungsplatz(b: Kit) -> void:
	b.platz(4.6, 4.0, 2.9, 0.6, false)
	b.kasten(Vector3(4.5, 0.06, 3.9), 0, 0.03, 0, SAND)
	for sx in [-1.0, 1.0]:
		b.zaun(Vector2(sx * 2.25, -1.95), Vector2(sx * 2.25, 0.0), 1.0)
		b.zaun(Vector2(sx * 2.25, 0.0), Vector2(sx * 2.25, 1.95), 1.0)
		b.zaun(Vector2(sx * 2.25, 1.95), Vector2(sx * 0.8, 1.95), 1.0)
		b.zaun(Vector2(sx * 2.25, -1.95), Vector2(0, -1.95), 1.0)
	b.fahne(-2.25, 0.0, 1.95, 2.9)
	b.deko = true
	# Zwei Strohpuppen: Pfahl, Leib aus Stroh, Querholz als Arme; eine trägt Topfhelm und Schild.
	for k in 2:
		var x := -1.1 + 1.5 * k
		var z := -0.7 + 0.5 * k
		b.kasten(Vector3(0.1, 1.9, 0.1), x, 0.95, z, b.s.holz)
		b.walze(0.24, 0.3, 0.75, x, 1.15, z, Kit.STROH.darkened(0.05 * k), 7)
		b.kugel(0.19, x, 1.72, z, Kit.STROH.lightened(0.06))
		b.kasten(Vector3(1.0, 0.08, 0.08), x, 1.42, z, b.s.holz)
		for t in [0.9, 1.3]:
			b.walze(0.27, 0.27, 0.04, x, t, z, Kit.STAMM.darkened(0.1), 7)
		if k == 1:
			b.walze(0.2, 0.22, 0.2, x, 1.82, z, Kit.EISEN, 7)
			_rundschild(b, x - 0.45, 1.25, z + 0.12, 0.3, b.s.akzent)
	_scheibe(b, 1.55, -1.3, -0.5)
	# Gestell mit Übungsschwertern und Speeren.
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 1.2, 0.08), -1.5 + sx * 0.5, 0.6, -1.6, b.s.holz)
	b.kasten(Vector3(1.2, 0.07, 0.07), -1.5, 1.1, -1.6, Kit.HOLZ_HELL)
	b.kasten(Vector3(1.2, 0.07, 0.07), -1.5, 0.45, -1.6, Kit.HOLZ_HELL)
	for k in 4:
		var x := -1.9 + 0.27 * k
		if k < 2:
			_speer(b, x, -1.52, 1.9, false)
		else:
			b.kasten(Vector3(0.06, 1.0, 0.03), x, 0.75, -1.52, Kit.HOLZ_HELL.lightened(0.12))
			b.kasten(Vector3(0.24, 0.05, 0.04), x, 0.5, -1.52, b.s.holz)
	# Bank und Wassereimer.
	b.kasten(Vector3(1.1, 0.07, 0.3), 1.5, 0.42, 1.35, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.4, 0.26), 1.5 + sx * 0.42, 0.2, 1.35, b.s.holz)
	b.walze(0.16, 0.13, 0.26, 0.7, 0.13, 1.45, Kit.STAMM, 6)
	b.deko = false


## Bogenschützenturm: offenes Balkengerüst mit Kreuzstreben, oben eine Wehrkammer mit Schießluken unter dem Zeltdach.
static func bogenturm(b: Kit) -> void:
	b.platz(2.6, 2.6, 6.0, 0.5)
	var holz: Color = b.s.holz
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.34, 0.2, 0.34), sx * 0.9, 0.1, sz * 0.9, b.s.stein.darkened(0.1))
			b.kasten(Vector3(0.18, 3.5, 0.18), sx * 0.86, 1.75, sz * 0.86, holz, Vector3(-sz * 0.03, 0, sx * 0.03))
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(1.9, 0.12, 0.12), 0, 1.75, sz * 0.86, holz)
		b.kasten(Vector3(0.12, 0.12, 1.9), sz * 0.86, 1.75, 0, holz)
	if b.fertig():
		# Kreuzstreben auf drei Seiten, vorn bleibt die Leiter frei.
		for k in 2:
			for sx in [-1.0, 1.0]:
				b.kasten(Vector3(0.09, 2.2, 0.09), 0, 0.9 + 1.7 * k, -0.86, holz.lightened(0.08), Vector3(0, 0, sx * 0.82))
				for sz in [-1.0, 1.0]:
					b.kasten(Vector3(0.09, 2.2, 0.09), sz * 0.86, 0.9 + 1.7 * k, 0, holz.lightened(0.08), Vector3(sx * 0.82, 0, 0))
		# Leiter.
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.06, 3.7, 0.06), sx * 0.22, 1.8, 1.1, holz, Vector3(-0.13, 0, 0))
		for k in 9:
			b.kasten(Vector3(0.44, 0.05, 0.05), 0, 0.3 + 0.38 * k, 1.3 - 0.05 * k, Kit.HOLZ_HELL)
	# Wehrkammer: vorkragender Boden, Bretterwände mit Luken, Eckpfosten.
	b.kasten(Vector3(2.5, 0.16, 2.5), 0, 3.55, 0, holz)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.14, 1.5, 0.14), sx * 1.16, 4.35, sz * 1.16, holz)
			b.kasten(Vector3(0.1, 0.7, 0.1), sx * 1.0, 3.25, sz * 1.0, holz, Vector3(-sz * 0.6, 0, sx * 0.6))
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(2.4, 0.95, 0.1), 0, 4.1, sz * 1.18, b.s.planke)
		b.kasten(Vector3(0.1, 0.95, 2.4), sz * 1.18, 4.1, 0, b.s.planke.darkened(0.06))
	if b.fertig():
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(2.44, 0.14, 0.12), 0, 4.5, sz * 1.19, b.s.akzent)
			b.kasten(Vector3(0.12, 0.14, 2.44), sz * 1.19, 4.5, 0, b.s.akzent)
			for x in [-0.6, 0.0, 0.6]:
				b.kasten(Vector3(0.08, 0.5, 0.12), x, 4.0, sz * 1.19, Kit.DUNKEL)
				b.kasten(Vector3(0.12, 0.5, 0.08), sz * 1.19, 4.0, x, Kit.DUNKEL)
	b.kegeldach(1.9, 1.3, 0, 5.75, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	b.kugel(0.09, 0, 6.45, 0, Kit.GOLD, Vector3.ONE, 5, 2)
	b.deko = true
	_scheibe(b, 1.45, 1.4, -0.6)
	# Köcher mit Pfeilen und ein Bündel am Pfosten.
	b.walze(0.13, 0.11, 0.5, -1.3, 0.25, 1.2, FUCHS, 6)
	for k in 4:
		b.kasten(Vector3(0.025, 0.5, 0.025), -1.34 + 0.03 * k, 0.6, 1.18 + 0.03 * (k % 2), Kit.HOLZ_HELL)
		b.kasten(Vector3(0.05, 0.1, 0.02), -1.34 + 0.03 * k, 0.82, 1.18 + 0.03 * (k % 2), b.s.akzent)
	b.deko = false


## Schildmacherei: Fachwerkwerkstatt, an der Wand hängen bemalte Schilde, davor Werkbank, Farbtöpfe und Bretter.
static func schildmacherei(b: Kit) -> void:
	b.platz(4.2, 3.8, 3.7)
	var akzent: Color = b.s.akzent
	b.auf(Kit.at(-0.4, 0, -0.55))
	b.haus(3.0, 2.3, 1.95, 1.35, {"tuer": -0.9, "fachwerk": true, "kamin": Vector2(1.0, -0.4), "ueber": 0.28})
	if b.fertig():
		# Schilde an der Vorderwand, ein großer im Giebel.
		_rundschild(b, 0.15, 1.45, 1.2, 0.36, akzent)
		_spitzschild(b, 0.95, 1.4, 1.2, 0.5, akzent.darkened(0.2))
		_rundschild(b, 0.55, 0.75, 1.2, 0.26, Kit.WOLLE)
		b.auf(Kit.at(1.52, 0, 0, Vector3(0, PI * 0.5, 0)))
		_rundschild(b, 0, 2.75, 0, 0.42, akzent)
		b.fenster(0, 1.4, 0, 1.0, false)
		b.zu()
	b.zu()
	b.deko = true
	# Werkbank mit einem Schild in Arbeit, Farbtöpfe.
	b.kasten(Vector3(1.3, 0.09, 0.6), 0.6, 0.78, 1.35, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, 0.74, 0.5), 0.6 + sx * 0.54, 0.37, 1.35, b.s.holz)
	b.walze(0.36, 0.36, 0.05, 0.45, 0.86, 1.35, Kit.HOLZ_HELL.lightened(0.14), 8)
	b.kasten(Vector3(0.2, 0.056, 0.68), 0.45, 0.862, 1.35, akzent)
	b.kugel(0.09, 0.45, 0.9, 1.35, Kit.GOLD, Vector3(1, 0.6, 1), 5, 2)
	for k in 3:
		b.walze(0.07, 0.08, 0.14, 0.98 + 0.08 * (k % 2), 0.9, 1.15 + 0.17 * k, [akzent, Kit.WOLLE, Kit.GOLD][k], 6)
	# Bretter und gespannte Häute für den Bezug, fertige Schilde gestapelt.
	for k in 5:
		b.kasten(Vector3(0.24, 1.5, 0.05), -2.0 + 0.04 * k, 0.75, 0.5 + 0.09 * k, Kit.HOLZ_HELL.lightened(0.05 * (k % 3)), Vector3(-0.2, 0, 0))
	for k in 3:
		b.walze(0.34, 0.34, 0.07, 1.75, 0.04 + 0.08 * k, 0.75, akzent.darkened(0.1 * k) if k != 1 else Kit.WOLLE, 8)
	b.kugel(0.09, 1.75, 0.3, 0.75, Kit.GOLD, Vector3(1, 0.6, 1), 5, 2)
	b.fass(1.75, -0.3, 0.26, 0.66)
	b.deko = false


## Waffenkammer: gedrungener Steinbau mit Strebepfeilern, eisenbeschlagenem Tor und vergitterten Luken, Speergestell.
static func waffenkammer(b: Kit) -> void:
	b.platz(4.4, 3.6, 3.3, 0.5)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.3, 0, -0.4))
	b.haus(3.2, 2.5, 2.0, 0.95, {"sockel": 0.3, "wand": stein, "giebel": stein.darkened(0.06), "tuer": 0.0, "tor": 1.15, "ueber": 0.2, "laeden": false})
	if b.fertig():
		# Steinlagen, Strebepfeiler vorn, Eisenbänder am Tor, vergitterte Luken.
		for k in 4:
			b.kasten(Vector3(3.24, 0.04, 2.54), 0, 0.7 + 0.4 * k, 0, stein.darkened(0.16))
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.4, 1.5, 0.5), sx * 1.4, 0.75, 1.35, stein.darkened(0.08))
			b.keil(Vector3(0.5, 0.5, 0.4), sx * 1.4, 1.75, 1.35, stein.darkened(0.12), Vector3(0, PI * 0.5, 0))
			b.kasten(Vector3(0.5, 0.4, 0.1), sx * 0.98, 1.85, 1.27, Kit.DUNKEL)
			for k in 3:
				b.kasten(Vector3(0.04, 0.4, 0.12), sx * 0.98 - 0.15 + 0.15 * k, 1.85, 1.27, Kit.EISEN)
			b.kasten(Vector3(0.62, 0.08, 0.14), sx * 0.98, 1.62, 1.28, stein.lightened(0.06))
		for t in [0.5, 1.1, 1.7]:
			b.kasten(Vector3(1.2, 0.08, 0.18), 0, 0.3 + t, 1.27, Kit.EISEN.darkened(0.1))
		b.kasten(Vector3(3.24, 0.14, 2.54), 0, 2.22, 0, b.s.akzent)
		for sx in [-1.0, 1.0]:
			b.auf(Kit.at(sx * 1.63, 0, 0, Vector3(0, sx * PI * 0.5, 0)))
			_spitzschild(b, 0, 2.6, 0, 0.5, b.s.akzent)
			b.zu()
	b.zu()
	b.deko = true
	# Speergestell rechts.
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, 1.5, 0.09), 1.85, 0.75, -0.3 + sz * 0.75, b.s.holz)
	b.kasten(Vector3(0.07, 0.07, 1.7), 1.85, 1.4, -0.3, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.07, 0.07, 1.7), 1.85, 0.4, -0.3, Kit.HOLZ_HELL)
	for k in 5:
		_speer(b, 1.95, -0.9 + 0.3 * k, 2.1 + 0.15 * (k % 2), k % 2 == 1)
	# Pfeilfass, Kiste mit Helmen.
	b.fass(1.2, 1.4, 0.28, 0.7)
	for k in 5:
		b.kasten(Vector3(0.025, 0.4, 0.025), 1.1 + 0.05 * k, 0.9, 1.36 + 0.04 * (k % 2), Kit.HOLZ_HELL)
		b.kasten(Vector3(0.05, 0.09, 0.02), 1.1 + 0.05 * k, 1.08, 1.36 + 0.04 * (k % 2), b.s.akzent)
	b.kiste(-1.55, 1.4, 0.6)
	b.kugel(0.2, -1.55, 0.66, 1.4, Kit.EISEN.lightened(0.1), Vector3(1, 0.9, 1), 6, 3)
	b.deko = false


## Signalturm: schlanker Steinturm, Kragkranz mit Zinnen, obenauf der eiserne Feuerkorb mit dem Leuchtfeuer.
static func signalturm(b: Kit) -> void:
	b.platz(2.6, 2.6, 5.8, 0.5)
	var stein: Color = b.s.stein
	b.walze(1.02, 1.15, 0.5, 0, 0.25, 0, stein.darkened(0.12), 8)
	b.walze(0.86, 0.96, 2.3, 0, 1.65, 0, stein, 8)
	b.walze(0.78, 0.86, 2.0, 0, 3.8, 0, stein.lightened(0.03), 8)
	b.walze(1.16, 0.8, 0.4, 0, 4.95, 0, stein.darkened(0.08), 8)
	b.walze(1.2, 1.2, 0.14, 0, 5.2, 0, stein.darkened(0.14), 8)
	for k in 8:
		var a := k * TAU / 8.0
		b.kasten(Vector3(0.42, 0.5, 0.2), sin(a) * 1.08, 5.5, cos(a) * 1.08, stein.lightened(0.04 * (k % 2)), Vector3(0, a, 0))
	if b.fertig():
		for k in 4:
			b.walze(0.9 - 0.035 * k, 0.9 - 0.035 * k, 0.04, 0, 1.1 + 0.9 * k, 0, stein.darkened(0.18), 8)
		b.tuer(0, 0.5, 0.92, 0.75, 1.5, 2.6)
		for k in 3:
			var a := 0.9 + k * 2.1
			b.auf(Kit.at(0, 0, 0, Vector3(0, a, 0)))
			b.kasten(Vector3(0.14, 0.5, 0.1), 0, 2.6 + 0.8 * k, 0.86 - 0.03 * k, Kit.DUNKEL)
			b.kasten(Vector3(0.3, 0.07, 0.14), 0, 2.32 + 0.8 * k, 0.87 - 0.03 * k, stein.lightened(0.08))
			b.zu()
		b.walze(1.0, 1.0, 0.12, 0, 4.7, 0, b.s.akzent, 8)
		# Feuerkorb auf drei Beinen, Scheite, Glut und Flamme.
		for k in 3:
			var a := k * TAU / 3.0
			b.kasten(Vector3(0.06, 0.55, 0.06), sin(a) * 0.3, 5.5, cos(a) * 0.3, Kit.EISEN, Vector3(cos(a) * 0.3, 0, -sin(a) * 0.3))
		b.walze(0.44, 0.3, 0.3, 0, 5.9, 0, Kit.EISEN.darkened(0.1), 8)
		b.walze(0.46, 0.46, 0.05, 0, 6.05, 0, Kit.EISEN, 8)
		b.stamm(0.07, 0.7, 0, 6.08, 0, Kit.STAMM.darkened(0.3))
		b.stamm(0.07, 0.7, 0, 6.12, 0, Kit.STAMM.darkened(0.2), true)
		b.kugel(0.3, 0, 6.15, 0, Kit.GLUT, Vector3(1, 0.7, 1), 6, 2)
		b.walze(0.0, 0.2, 0.5, 0, 6.5, 0, Kit.GOLD.lerp(Kit.GLUT, 0.4), 5)
		b.walze(0.0, 0.11, 0.3, 0.14, 6.4, 0.08, Kit.GLUT, 5)
	b.deko = true
	for k in 5:
		b.stamm(0.11, 0.7, 1.25, 0.11 + 0.2 * (k / 3), 0.75 + 0.24 * (k % 3) - 0.1 * (k / 3), Kit.STAMM.lightened(0.05 * (k % 3)))
	# Signalhorn am Haken neben der Tür.
	b.walze(0.05, 0.12, 0.45, -0.7, 1.5, 0.82, Kit.GOLD.darkened(0.1), 6, Vector3(0, 0, 0.7))
	b.deko = false


## Reiterstall: langer Bretterstall mit drei Halbtüren, aus zweien schauen Pferde; Heuluke, Tränke, Sattelbock.
static func reiterstall(b: Kit) -> void:
	b.platz(5.8, 4.2, 3.8)
	var planke: Color = b.s.planke
	b.auf(Kit.at(0, 0, -0.6))
	b.haus(5.0, 2.6, 2.0, 1.3, {"wand": planke, "giebel": planke.darkened(0.08), "tuer": null, "ueber": 0.3})
	if b.fertig():
		for k in 9:
			b.kasten(Vector3(0.04, 2.0, 2.64), -2.0 + 0.5 * k, 1.25, 0, planke.darkened(0.16))
		b.kasten(Vector3(5.04, 0.14, 2.64), 0, 2.1, 0, b.s.akzent)
		var k2 := 0
		for x in [-1.65, 0.0, 1.65]:
			# Halbtür: oben offen, unten ein Türblatt mit Kreuzstrebe.
			b.kasten(Vector3(1.2, 1.8, 0.08), x, 1.15, 1.3, b.s.holz)
			b.kasten(Vector3(1.0, 1.65, 0.1), x, 1.12, 1.3, Kit.DUNKEL)
			b.kasten(Vector3(1.0, 0.8, 0.12), x, 0.68, 1.32, planke.lightened(0.06))
			for sz in [-1.0, 1.0]:
				b.kasten(Vector3(0.08, 1.15, 0.14), x, 0.68, 1.32, b.s.holz, Vector3(0, 0, sz * 0.9))
			b.kasten(Vector3(1.04, 0.08, 0.16), x, 1.1, 1.32, b.s.holz)
			if k2 != 1:
				_pferdekopf(b, x + 0.1 * (k2 - 1), 1.42, 1.2, FUCHS if k2 == 0 else FALBE)
			k2 += 1
		# Heuluke im rechten Giebel mit Kranbalken.
		b.auf(Kit.at(2.52, 0, 0, Vector3(0, PI * 0.5, 0)))
		b.kasten(Vector3(0.8, 0.7, 0.08), 0, 2.75, 0, b.s.holz)
		b.kugel(0.36, 0, 2.7, 0.02, HEU, Vector3(1, 0.85, 0.4), 6, 2)
		b.kasten(Vector3(0.12, 0.12, 0.6), 0, 3.25, 0.25, b.s.holz)
		b.zu()
	b.zu()
	b.deko = true
	# Tränke, Anbindebalken mit Sattel und Decke, Heuballen, Mistgabel.
	b.kasten(Vector3(1.5, 0.4, 0.5), -1.5, 0.25, 1.55, Kit.STAMM)
	b.kasten(Vector3(1.36, 0.06, 0.38), -1.5, 0.44, 1.55, Color("#8fb0c0"))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 1.05, 0.1), 1.2 + sx * 0.8, 0.52, 1.7, b.s.holz)
	b.kasten(Vector3(1.9, 0.09, 0.09), 1.2, 1.0, 1.7, Kit.HOLZ_HELL)
	b.kasten(Vector3(0.5, 0.32, 0.5), 1.0, 1.0, 1.7, b.s.akzent)
	b.kugel(0.2, 1.0, 1.16, 1.7, FUCHS.darkened(0.2), Vector3(1.1, 0.6, 1), 5, 2)
	for k in 3:
		b.kasten(Vector3(0.7, 0.42, 0.45), 2.3, 0.21 + (0.42 if k == 2 else 0.0), 0.95 + (0.5 * k if k < 2 else 0.25), HEU.darkened(0.05 * k))
	b.kasten(Vector3(0.05, 1.6, 0.05), -2.6, 0.8, 0.85, Kit.HOLZ_HELL, Vector3(-0.15, 0, 0))
	b.deko = false


## Zeughaus: großes steinernes Arsenal mit Treppengiebeln, zwei Ecktürmchen, hohem Tor zwischen Bannern; davor
## eine Balliste und Steinkugeln.
static func zeughaus(b: Kit) -> void:
	b.platz(6.0, 4.8, 5.4, 0.45)
	var stein: Color = b.s.stein
	var akzent: Color = b.s.akzent
	b.auf(Kit.at(0, 0, -0.7))
	b.haus(4.6, 3.0, 2.9, 1.6, {"sockel": 0.35, "wand": stein, "giebel": stein, "tuer": 0.0, "tor": 1.6, "ueber": 0.0, "laeden": false})
	# Treppengiebel an beiden Schmalseiten.
	for sx in [-1.0, 1.0]:
		for k in 4:
			b.kasten(Vector3(0.34, 0.52, 3.2 - 0.78 * k), sx * 2.36, 3.45 + 0.5 * k, 0, stein.darkened(0.04 * (k % 2)))
	if b.fertig():
		for k in 5:
			b.kasten(Vector3(4.64, 0.04, 3.04), 0, 0.8 + 0.5 * k, 0, stein.darkened(0.16))
		b.kasten(Vector3(4.66, 0.16, 3.06), 0, 3.2, 0, stein.darkened(0.1))
		# Torbogen, Banner zu beiden Seiten, Luken darüber.
		b.kasten(Vector3(2.1, 0.3, 0.2), 0, 2.35, 1.5, stein.lightened(0.06))
		b.keil(Vector3(2.1, 0.4, 0.2), 0, 2.7, 1.5, stein.lightened(0.06))
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(0.3, 2.2, 0.24), sx * 1.05, 1.3, 1.5, stein.darkened(0.06))
			b.kasten(Vector3(0.5, 1.5, 0.04), sx * 1.65, 2.2, 1.54, akzent)
			b.keil(Vector3(0.5, 0.3, 0.04), sx * 1.65, 1.3, 1.54, akzent, Vector3(0, 0, PI))
			b.kasten(Vector3(0.62, 0.07, 0.08), sx * 1.65, 2.98, 1.56, b.s.holz)
			b.kugel(0.09, sx * 1.65, 2.5, 1.57, Kit.GOLD, Vector3(1, 1, 0.5), 5, 2)
		for t in [0.45, 1.05, 1.6]:
			b.kasten(Vector3(1.64, 0.09, 0.2), 0, 0.35 + t, 1.52, Kit.EISEN.darkened(0.1))
		b.fahne(0, 4.95, 0, 1.3)
	b.zu()
	# Ecktürmchen vorn.
	for sx in [-1.0, 1.0]:
		b.walze(0.5, 0.56, 2.4, sx * 2.3, 1.2, 0.8, stein.darkened(0.05), 8)
		b.walze(0.5, 0.5, 1.6, sx * 2.3, 3.2, 0.8, stein, 8)
		b.walze(0.6, 0.5, 0.2, sx * 2.3, 4.0, 0.8, stein.darkened(0.12), 8)
		b.kegeldach(0.72, 1.1, sx * 2.3, 4.65, 0.8, b.s.dach, 8)
		if b.fertig():
			b.kasten(Vector3(0.12, 0.4, 0.1), sx * 2.3, 3.2, 1.3, Kit.DUNKEL)
			b.kugel(0.07, sx * 2.3, 5.25, 0.8, Kit.GOLD, Vector3.ONE, 5, 2)
	b.deko = true
	# Balliste: Lafette, Bogenarme, Sehne, Bolzen.
	b.auf(Kit.at(-1.4, 0, 1.75, Vector3(0, 0.35, 0)))
	b.kasten(Vector3(0.24, 0.16, 1.6), 0, 0.6, 0, b.s.holz, Vector3(-0.14, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 0.7, 0.1), sx * 0.3, 0.33, -0.3, b.s.holz, Vector3(0, 0, sx * 0.25))
		b.kasten(Vector3(0.1, 0.5, 0.1), sx * 0.25, 0.24, 0.5, b.s.holz, Vector3(0, 0, sx * 0.25))
		b.kasten(Vector3(0.9, 0.08, 0.1), sx * 0.45, 0.76, 0.55, Kit.HOLZ_HELL, Vector3(0, sx * 0.35, 0))
		b.kasten(Vector3(0.02, 0.02, 1.0), sx * 0.42, 0.72, 0.05, Kit.WOLLE, Vector3(0, -sx * 0.75, 0))
	b.kasten(Vector3(0.05, 0.05, 1.3), 0, 0.74, 0.2, Kit.HOLZ_HELL, Vector3(-0.14, 0, 0))
	b.walze(0.0, 0.06, 0.2, 0, 0.83, 0.92, Kit.EISEN.lightened(0.1), 4, Vector3(PI * 0.5 - 0.14, 0, 0))
	b.zu()
	# Steinkugeln als Pyramide, Fass und Kisten.
	for k in 4:
		b.kugel(0.2, 1.2 + 0.38 * (k % 2) + (0.19 if k == 3 else 0.0), 0.2 + (0.3 if k == 3 else 0.0), 1.7 + (0.36 if k == 2 else 0.0) + (0.12 if k == 3 else 0.0), Kit.FELS.lightened(0.08 * (k % 2)))
	b.fass(2.2, 1.9)
	b.kiste(0.35, 2.1, 0.55, 0.0, 0.3)
	b.deko = false
