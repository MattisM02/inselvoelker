extends RefCounted
## Aufbau-Inhalt, Gebäude: Ausbau-Stufen der Türme – Wachturm, Steinwachturm und Bogenschützenturm, je Stufe 2
## und 3 (Stufe 1 ist das Modell aus g_militaer.gd / g_neu.gd / g_runde6.gd). Jede Stufe ist höher und wehrhafter;
## der Fuß bleibt in allen Stufen gleich breit, damit Mauern weiter bündig anschließen.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const T = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_teile.gd")


# --- Wachturm ---------------------------------------------------------------------

## Fuß des Wachturms wie in Stufe 1: Steinsockel 2 × 2 mit Lagen, Ecksteinen und beschlagener Tür.
static func _wachturm_fuss(b: Kit) -> void:
	var stein: Color = b.s.stein
	b.kasten(Vector3(2.0, 1.4, 2.0), 0, 0.7, 0, stein.darkened(0.06))
	b.kasten(Vector3(2.1, 0.16, 2.1), 0, 1.45, 0, stein.darkened(0.2))
	T.fugen(b, 2.0, 2.0, 0.36, 3, 0.35, stein.darkened(0.2))
	T.ecksteine(b, 1.0, 1.0, 0.2, 2, 0.7, stein.lightened(0.08))
	b.kasten(Vector3(0.7, 1.2, 0.1), 0, 0.6, 1.0, b.s.holz.darkened(0.28))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.1, 1.3, 0.12), sx * 0.4, 0.65, 1.0, b.s.holz)
	b.kasten(Vector3(0.9, 0.12, 0.14), 0, 1.3, 1.0, b.s.holz.lightened(0.08))
	for t in [0.35, 0.9]:
		b.kasten(Vector3(0.66, 0.06, 0.12), 0, t, 1.0, Kit.EISEN.darkened(0.12))


static func wachturm(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_wachturm_3(b)
	else:
		_wachturm_2(b)
	return Vector3.ZERO


## Stufe 2: ein Steingeschoss mehr, darüber der Bretterschaft, breiter Wehrgang mit Zinnen aus Bohlen, Schilde.
static func _wachturm_2(b: Kit) -> void:
	b.platz(2.2, 2.2, 10.6, 0.42)
	var stein: Color = b.s.stein
	var holz: Color = b.s.holz
	_wachturm_fuss(b)
	b.kasten(Vector3(1.8, 1.9, 1.8), 0, 2.45, 0, stein)
	T.fugen(b, 1.8, 1.8, 1.95, 3, 0.48, stein.darkened(0.18))
	T.ecksteine(b, 0.9, 0.9, 1.8, 3, 0.6, stein.lightened(0.08), 0.3)
	b.kasten(Vector3(1.9, 0.14, 1.9), 0, 3.45, 0, stein.darkened(0.2))
	T.scharte(b, 0, 2.5, 0.9)
	# Bretterschaft mit Eckpfosten und Fugen.
	b.kasten(Vector3(1.6, 2.4, 1.6), 0, 4.7, 0, b.s.planke)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.18, 2.4, 0.18), sx * 0.76, 4.7, sz * 0.76, holz)
			b.kasten(Vector3(0.12, 0.9, 0.12), sx * 1.0, 5.62, sz * 1.0, holz, Vector3(sz * 0.6, 0, -sx * 0.6))
	for k in 5:
		var o := -0.54 + 0.27 * k
		b.kasten(Vector3(0.03, 2.36, 1.63), o, 4.7, 0, b.s.planke.darkened(0.18))
		b.kasten(Vector3(1.63, 2.36, 0.03), 0, 4.7, o, b.s.planke.darkened(0.18))
	b.kasten(Vector3(1.66, 0.1, 1.66), 0, 4.6, 0, holz)
	T.licht(b, 0, 5.2, 0.81, 0.3, 0.45)
	# Wehrgang: breite Plattform, Brüstung mit Zinnen aus Bohlen, Band in Volksfarbe, Schilde.
	b.kasten(Vector3(2.9, 0.18, 2.9), 0, 6.0, 0, holz)
	b.kasten(Vector3(2.96, 0.12, 2.96), 0, 6.16, 0, b.s.akzent)
	for sd in [-1.0, 1.0]:
		b.kasten(Vector3(2.9, 0.5, 0.12), 0, 6.46, sd * 1.39, b.s.planke.lightened(0.05))
		b.kasten(Vector3(0.12, 0.5, 2.9), sd * 1.39, 6.46, 0, b.s.planke)
		for k in 5:
			b.kasten(Vector3(0.12, 0.12, 0.3), -1.1 + 0.55 * k, 5.86, sd * 1.4, holz.lightened(0.1))
	T.zinnen(b, 1.39, 1.39, 6.71, 4, 4, b.s.planke.darkened(0.06), 0.42, 0.14, false)
	for x in [-0.8, 0.0, 0.8]:
		T.schild(b, x, 6.46, 1.47, 0.24, b.s.akzent if x != 0.0 else Kit.WOLLE)
	# Dach auf vier Pfosten.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.16, 1.9, 0.16), sx * 1.12, 7.15, sz * 1.12, holz)
	b.kasten(Vector3(2.5, 0.12, 2.5), 0, 8.08, 0, holz)
	b.kegeldach(2.15, 1.9, 0, 9.07, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	T.fahne(b, 0, 9.8, 0, 1.5, 1.2)
	b.deko = true
	T.laterne(b, 0.85, 1.25, 1.5)


## Stufe 3: Bergfried – Steinschaft bis oben, Erker, vorkragender Zinnenkranz aus Stein, Aufsatz mit Spitzdach,
## große Fahne, Banner an den Flanken.
static func _wachturm_3(b: Kit) -> void:
	b.platz(2.2, 2.2, 14.8, 0.45)
	var stein: Color = b.s.stein
	_wachturm_fuss(b)
	b.kasten(Vector3(1.9, 5.8, 1.9), 0, 4.4, 0, stein)
	T.fugen(b, 1.9, 1.9, 1.95, 12, 0.46, stein.darkened(0.17))
	T.ecksteine(b, 0.95, 0.95, 1.85, 5, 1.15, stein.lightened(0.08), 0.32)
	T.scharte(b, 0, 2.55, 0.95)
	T.scharte(b, 0, 6.35, 0.95)
	T.erker(b, 0, 3.75, 0.95, 1.0, 1.15, 0.5)
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(0, 0, 0, Vector3(0, sx * PI * 0.5, 0)))
		T.scharte(b, 0, 4.6, 0.95)
		T.banner(b, 0, 7.0, 0.96, 1.5, 0.56)
		b.zu()
	# Zinnenkranz auf Kragsteinen.
	T.kragsteine(b, 0.95, 7.12, 3, stein.darkened(0.14), 0.32)
	b.kasten(Vector3(3.1, 0.4, 3.1), 0, 7.5, 0, stein.darkened(0.12))
	b.kasten(Vector3(3.16, 0.12, 3.16), 0, 7.32, 0, b.s.akzent)
	T.zinnen(b, 1.42, 1.42, 7.7, 4, 4, stein.darkened(0.04), 0.55, 0.26, true)
	# Aufsatz: Turmstube mit Fenstern, darüber das Spitzdach.
	b.kasten(Vector3(1.7, 2.2, 1.7), 0, 8.8, 0, b.s.putz)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.16, 2.2, 0.16), sx * 0.8, 8.8, sz * 0.8, b.s.holz)
	b.kasten(Vector3(1.78, 0.12, 1.78), 0, 8.2, 0, b.s.holz)
	for k in 4:
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5 * k, 0)))
		T.licht(b, 0, 9.1, 0.86, 0.36, 0.6)
		b.zu()
	b.kasten(Vector3(1.96, 0.16, 1.96), 0, 9.96, 0, b.s.holz)
	b.kegeldach(1.6, 3.1, 0, 11.6, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	T.knauf(b, 0, 13.2, 0, 0.14)
	T.fahne(b, 0, 13.0, 0, 1.8, 1.5)
	for sx in [-1.0, 1.0]:
		T.wimpel(b, sx * 1.4, 8.25, 1.4, 0.9)
	b.deko = true
	T.laterne(b, 0.85, 1.25, 1.5)


# --- Steinwachturm ----------------------------------------------------------------

## Schaft des Steinwachturms wie in Stufe 1: Sockelplatte, Steinlagen (unten 2,7 breit), Ecksteine, Tür mit
## Gewände. Gibt die Höhe der Oberkante und die Breite dort zurück.
static func _steinturm_schaft(b: Kit, lagen: int) -> Vector2:
	var stein: Color = b.s.stein
	b.kasten(Vector3(3.2, 0.4, 3.2), 0, 0.2, 0, stein.darkened(0.18))
	var br := 2.7
	for k in lagen:
		br = 2.7 - 0.3 * k / maxf(5.0, lagen - 1.0)
		for sx in [-1.0, 1.0]:
			b.kasten(Vector3(br * 0.5, 0.84, br), sx * br * 0.25, 0.8 + k * 0.85, 0, stein.darkened(0.04 * ((k + int(sx)) % 3 + 1)))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				if (k + int((sx * sz + 1.0) * 0.5)) % 2 == 0:
					b.kasten(Vector3(0.36, 0.4, 0.36), sx * (br * 0.5 - 0.15), 0.8 + k * 0.85, sz * (br * 0.5 - 0.15), stein.lightened(0.07))
	b.kasten(Vector3(0.8, 1.3, 0.14), 0, 0.85, 1.38, b.s.holz.darkened(0.28))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.16, 1.4, 0.2), sx * 0.48, 0.9, 1.38, stein.darkened(0.16))
	b.kasten(Vector3(1.16, 0.2, 0.22), 0, 1.66, 1.38, stein.darkened(0.1))
	for t in [0.6, 1.2]:
		b.kasten(Vector3(0.76, 0.07, 0.16), 0, t, 1.38, Kit.EISEN.darkened(0.12))
	return Vector2(0.38 + lagen * 0.85, br)


static func steinturm(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_steinturm_3(b)
	else:
		_steinturm_2(b)
	return Vector3.ZERO


## Stufe 2: zwei Lagen höher, Wehrplatte auf Kragsteinen, Zinnen mit Abdeckung, steiles Kegeldach, zwei Banner.
static func _steinturm_2(b: Kit) -> void:
	b.platz(2.9, 2.9, 13.4, 0.5)
	var stein: Color = b.s.stein
	var top := _steinturm_schaft(b, 8)
	var y := top.x
	var vorn := top.y * 0.5 + 0.01
	for sy in [3.2, 5.0]:
		T.scharte(b, 0, sy, vorn + 0.08)
	for sx in [-1.0, 1.0]:
		T.banner(b, sx * 0.72, y - 0.35, vorn + 0.02, 1.6, 0.5)
	T.kragsteine(b, top.y * 0.5, y - 0.1, 4, stein.darkened(0.14), 0.34)
	b.kasten(Vector3(3.7, 0.5, 3.7), 0, y + 0.3, 0, stein.darkened(0.2))
	b.kasten(Vector3(3.74, 0.14, 3.74), 0, y + 0.05, 0, b.s.akzent)
	b.kasten(Vector3(3.6, 0.2, 3.6), 0, y + 0.62, 0, b.s.holz)
	b.deko = true
	T.zinnen(b, 1.7, 1.7, y + 0.72, 4, 4, stein.darkened(0.06), 0.6, 0.26, true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 1.8, 0.2), sx * 1.05, y + 1.6, sz * 1.05, b.s.holz)
	b.walze(1.5, 1.5, 0.14, 0, y + 2.5, 0, b.s.holz, 8)
	b.kegeldach(2.1, 2.4, 0, y + 3.75, 0, b.s.dach, 8)
	T.knauf(b, 0, y + 5.0, 0, 0.13)
	T.fahne(b, 0, y + 4.8, 0, 1.6, 1.3)
	b.deko = false


## Stufe 3: Bergfried – noch höher, Erker, Wehrplatte mit vier Ecktürmchen, runder Aufsatz mit Spitzhelm, große
## Fahne, Banner an den Flanken.
static func _steinturm_3(b: Kit) -> void:
	b.platz(2.9, 2.9, 16.6, 0.5)
	var stein: Color = b.s.stein
	var top := _steinturm_schaft(b, 9)
	var y := top.x
	var vorn := top.y * 0.5 + 0.01
	T.scharte(b, 0, 3.2, vorn + 0.1)
	T.erker(b, 0, 4.7, vorn + 0.02, 1.1, 1.2, 0.55)
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(0, 0, 0, Vector3(0, sx * PI * 0.5, 0)))
		T.scharte(b, 0, 5.0, vorn + 0.06)
		T.banner(b, 0, y - 0.4, vorn + 0.02, 2.0, 0.6)
		b.zu()
	T.kragsteine(b, top.y * 0.5, y - 0.1, 4, stein.darkened(0.14), 0.34)
	b.kasten(Vector3(3.7, 0.5, 3.7), 0, y + 0.3, 0, stein.darkened(0.2))
	b.kasten(Vector3(3.74, 0.14, 3.74), 0, y + 0.05, 0, b.s.akzent)
	b.deko = true
	# Vier Ecktürmchen, dazwischen Zinnen.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.walze(0.5, 0.5, 2.1, sx * 1.6, y + 0.95, sz * 1.6, stein.darkened(0.03), 6)
			b.walze(0.56, 0.56, 0.1, sx * 1.6, y + 1.5, sz * 1.6, b.s.akzent, 6)
			b.walze(0.0, 0.6, 1.1, sx * 1.6, y + 2.55, sz * 1.6, b.s.dach2, 6)
			T.knauf(b, sx * 1.6, y + 3.14, sz * 1.6, 0.08)
	for sd in [-1.0, 1.0]:
		for k in 3:
			var o := -0.66 + 0.66 * k
			b.kasten(Vector3(0.36, 0.55, 0.24), o, y + 0.82, sd * 1.72, stein.darkened(0.06))
			b.kasten(Vector3(0.24, 0.55, 0.36), sd * 1.72, y + 0.82, o, stein.darkened(0.09))
	# Runder Aufsatz mit Fenstern und Spitzhelm.
	b.walze(1.1, 1.16, 2.5, 0, y + 1.8, 0, stein.lightened(0.04), 8)
	b.walze(1.2, 1.2, 0.12, 0, y + 2.2, 0, b.s.akzent, 8)
	for k in 4:
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.25 + PI * 0.5 * k, 0)))
		T.licht(b, 0, y + 1.5, 1.12, 0.34, 0.6)
		b.zu()
	b.walze(1.3, 1.16, 0.2, 0, y + 3.14, 0, stein.darkened(0.16), 8)
	b.kegeldach(1.5, 3.3, 0, y + 4.9, 0, b.s.dach, 8)
	T.knauf(b, 0, y + 6.6, 0, 0.15)
	T.fahne(b, 0, y + 6.4, 0, 1.9, 1.6)
	b.deko = false


# --- Bogenschützenturm ------------------------------------------------------------

static func bogenturm(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_bogenturm_3(b)
	else:
		_bogenturm_2(b)
	return Vector3.ZERO


## Balkengerüst: vier Pfosten auf Steinen von y0 bis y1, Riegel in der Mitte und Kreuzstreben auf drei Seiten.
static func _geruest(b: Kit, y0: float, y1: float, vorn_frei := true) -> void:
	var holz: Color = b.s.holz
	var h := y1 - y0
	var mitte := (y0 + y1) * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, h, 0.2), sx * 0.86, mitte, sz * 0.86, holz)
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(1.9, 0.12, 0.12), 0, mitte, sz * 0.86, holz)
		b.kasten(Vector3(0.12, 0.12, 1.9), sz * 0.86, mitte, 0, holz)
	var l := sqrt(1.72 * 1.72 + h * h) * 0.96
	var neig := atan2(1.72, h)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, l, 0.09), 0, mitte, -0.86, holz.lightened(0.08), Vector3(0, 0, sx * neig))
		if not vorn_frei:
			b.kasten(Vector3(0.09, l, 0.09), 0, mitte, 0.86, holz.lightened(0.08), Vector3(0, 0, sx * neig))
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.09, l, 0.09), sz * 0.86, mitte, 0, holz.lightened(0.08), Vector3(sx * neig, 0, 0))


## Wehrkammer: vorkragender Boden auf Streben, Bretterwände mit Schießluken, Eckpfosten, Band in Volksfarbe.
## y = Unterkante des Bodens, g = Seitenlänge, h = Höhe der Kammer.
static func _kammer(b: Kit, y: float, g: float, h: float) -> void:
	var holz: Color = b.s.holz
	var r := g * 0.5
	b.kasten(Vector3(g + 0.1, 0.16, g + 0.1), 0, y + 0.08, 0, holz)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.14, h, 0.14), sx * (r - 0.04), y + 0.16 + h * 0.5, sz * (r - 0.04), holz)
			b.kasten(Vector3(0.1, 0.7, 0.1), sx * (r - 0.2), y - 0.25, sz * (r - 0.2), holz, Vector3(sz * 0.6, 0, -sx * 0.6))
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(g - 0.1, h * 0.66, 0.1), 0, y + 0.16 + h * 0.33, sz * (r - 0.02), b.s.planke)
		b.kasten(Vector3(0.1, h * 0.66, g - 0.1), sz * (r - 0.02), y + 0.16 + h * 0.33, 0, b.s.planke.darkened(0.06))
		b.kasten(Vector3(g - 0.06, 0.14, 0.12), 0, y + 0.16 + h * 0.66, sz * (r - 0.01), b.s.akzent)
		b.kasten(Vector3(0.12, 0.14, g - 0.06), sz * (r - 0.01), y + 0.16 + h * 0.66, 0, b.s.akzent)
		for x in [-g * 0.25, 0.0, g * 0.25]:
			b.kasten(Vector3(0.08, h * 0.34, 0.12), x, y + 0.16 + h * 0.36, sz * (r - 0.01), Kit.DUNKEL)
			b.kasten(Vector3(0.12, h * 0.34, 0.08), sz * (r - 0.01), y + 0.16 + h * 0.36, x, Kit.DUNKEL)


## Leiter an der Vorderseite, um x versetzt.
static func _leiter(b: Kit, x: float, h: float, z := 1.1) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, h + 0.2, 0.06), x + sx * 0.22, h * 0.5, z, b.s.holz, Vector3(-0.1, 0, 0))
	var n := int(h / 0.4)
	for k in n:
		b.kasten(Vector3(0.44, 0.05, 0.05), x, 0.3 + 0.4 * k, z + 0.1 * h * 0.5 - 0.1 * (0.3 + 0.4 * k), Kit.HOLZ_HELL)


## Stufe 2: höheres Gerüst in zwei Lagen, unten mit Brettern verschlagen (Vorratskammer mit Tür), größere
## Wehrkammer mit Schilden, steileres Dach mit Wimpel.
static func _bogenturm_2(b: Kit) -> void:
	b.platz(2.6, 2.6, 9.6, 0.5)
	var holz: Color = b.s.holz
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.34, 0.2, 0.34), sx * 0.9, 0.1, sz * 0.9, b.s.stein.darkened(0.1))
	# Untere Lage: verschlagen, mit Tür.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.2, 2.5, 0.2), sx * 0.86, 1.25, sz * 0.86, holz)
	b.kasten(Vector3(1.66, 2.3, 1.66), 0, 1.25, 0, b.s.planke.darkened(0.04))
	for k in 5:
		var o := -0.56 + 0.28 * k
		b.kasten(Vector3(0.03, 2.26, 1.69), o, 1.25, 0, b.s.planke.darkened(0.2))
		b.kasten(Vector3(1.69, 2.26, 0.03), 0, 1.25, o, b.s.planke.darkened(0.2))
	b.kasten(Vector3(0.62, 1.5, 0.08), 0.38, 0.85, 0.85, holz.darkened(0.28))
	b.kasten(Vector3(0.74, 0.1, 0.1), 0.38, 1.65, 0.85, holz.lightened(0.08))
	b.kasten(Vector3(1.96, 0.14, 1.96), 0, 2.5, 0, b.s.akzent)
	_geruest(b, 2.57, 5.0)
	_leiter(b, -0.42, 5.0)
	_kammer(b, 5.0, 2.6, 1.6)
	for x in [-0.66, 0.66]:
		T.schild(b, x, 5.55, 1.36, 0.25, b.s.akzent)
	b.kegeldach(2.05, 1.9, 0, 7.75, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	T.knauf(b, 0, 8.76, 0, 0.1)
	T.wimpel(b, 0, 8.6, 0, 1.0)
	b.deko = true
	b.walze(0.13, 0.11, 0.5, -1.3, 0.25, 1.2, Kit.STAMM, 6)
	for k in 4:
		b.kasten(Vector3(0.025, 0.5, 0.025), -1.34 + 0.03 * k, 0.6, 1.18 + 0.03 * (k % 2), Kit.HOLZ_HELL)
	T.fass(b, 1.4, 1.3, 0.24, 0.6)
	b.deko = false


## Stufe 3: gemauertes Untergeschoss, Gerüst, Wehrkammer und darüber ein breiter offener Schützengang unter einem
## steilen Dach, Fahne, Schildreihe und Banner.
static func _bogenturm_3(b: Kit) -> void:
	b.platz(2.6, 2.6, 12.6, 0.5)
	var holz: Color = b.s.holz
	var stein: Color = b.s.stein
	b.kasten(Vector3(2.1, 0.3, 2.1), 0, 0.15, 0, stein.darkened(0.16))
	b.kasten(Vector3(1.9, 2.4, 1.9), 0, 1.5, 0, stein)
	T.fugen(b, 1.9, 1.9, 0.75, 4, 0.5, stein.darkened(0.17))
	T.ecksteine(b, 0.95, 0.95, 0.5, 4, 0.6, stein.lightened(0.08), 0.32)
	b.kasten(Vector3(2.0, 0.14, 2.0), 0, 2.74, 0, stein.darkened(0.2))
	b.kasten(Vector3(0.7, 1.5, 0.14), 0, 1.05, 0.96, holz.darkened(0.28))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.14, 1.6, 0.16), sx * 0.42, 1.1, 1.0, stein.darkened(0.14))
	b.kasten(Vector3(1.0, 0.18, 0.18), 0, 1.94, 1.0, stein.darkened(0.08))
	for t in [0.65, 1.4]:
		b.kasten(Vector3(0.66, 0.06, 0.12), 0, t, 1.0, Kit.EISEN.darkened(0.12))
	_geruest(b, 2.8, 5.4, false)
	T.banner(b, 0, 5.2, 0.9, 1.5, 0.56)
	_kammer(b, 5.4, 2.6, 1.5)
	# Schützengang: breiter Boden, Brüstung, acht Pfosten, Schilde ringsum.
	b.kasten(Vector3(3.1, 0.16, 3.1), 0, 7.14, 0, holz)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.6, 0.1), sx * 1.36, 6.86, sz * 1.36, holz, Vector3(sz * 0.6, 0, -sx * 0.6))
			b.kasten(Vector3(0.14, 1.5, 0.14), sx * 1.46, 7.97, sz * 1.46, holz)
	for sd in [-1.0, 1.0]:
		b.kasten(Vector3(3.0, 0.5, 0.1), 0, 7.47, sd * 1.5, b.s.planke.lightened(0.04))
		b.kasten(Vector3(0.1, 0.5, 3.0), sd * 1.5, 7.47, 0, b.s.planke)
		b.kasten(Vector3(3.06, 0.1, 0.14), 0, 7.74, sd * 1.5, b.s.akzent)
		b.kasten(Vector3(0.14, 0.1, 3.06), sd * 1.5, 7.74, 0, b.s.akzent)
		b.kasten(Vector3(0.12, 1.0, 0.12), 0, 8.22, sd * 1.46, holz)
		b.kasten(Vector3(0.12, 1.0, 0.12), sd * 1.46, 8.22, 0, holz)
	for x in [-1.05, -0.35, 0.35, 1.05]:
		T.schild(b, x, 7.45, 1.57, 0.22, b.s.akzent if absf(x) > 0.5 else Kit.WOLLE)
	b.kasten(Vector3(3.1, 0.12, 3.1), 0, 8.74, 0, holz)
	b.kegeldach(2.35, 2.6, 0, 10.1, 0, b.s.dach, 4, Vector3(0, PI * 0.25, 0))
	T.knauf(b, 0, 11.46, 0, 0.12)
	T.fahne(b, 0, 11.3, 0, 1.6, 1.3)
	b.deko = true
	b.walze(0.13, 0.11, 0.5, -1.3, 0.25, 1.2, Kit.STAMM, 6)
	for k in 4:
		b.kasten(Vector3(0.025, 0.5, 0.025), -1.34 + 0.03 * k, 0.6, 1.18 + 0.03 * (k % 2), Kit.HOLZ_HELL)
	T.fass(b, 1.4, 1.3, 0.24, 0.6)
	b.deko = false
