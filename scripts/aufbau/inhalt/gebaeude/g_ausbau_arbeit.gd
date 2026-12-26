extends RefCounted
## Aufbau-Inhalt, Gebäude: Ausbau-Stufen der Arbeits- und Waffengebäude – Kornmühle (Typ „acker“), Schafstall
## („pferch“), Schmiede, Schildmacherei und Göpelmühle, je Stufe 2 und 3 (Stufe 1 steht in g_zivil.gd,
## g_militaer.gd, g_runde6.gd, g_runde7.gd). Jede Stufe ist größer und zeigt mehr Betrieb: mehr Tiere, mehr
## Vorrat, mehr Stein. Jede Funktion gibt die Stelle des Rauchs zurück (Vector3.ZERO = kein Rauch).

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const T = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau_teile.gd")

const ESEL := Color("#948d85")
const SEGEL := Color("#efe6cf")
const WASSER := Color("#7fa3b5")


# --- Kornmühle --------------------------------------------------------------------

static func kornmuehle(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_muehle_3(b)
	else:
		_muehle_2(b)
	return Vector3.ZERO


## Vier Flügel an einer Nabe bei (0, y, z): Latte, Segel und zwei Querhölzer, l = Länge.
static func _fluegel(b: Kit, y: float, z: float, l: float) -> void:
	for k in 4:
		b.auf(Kit.at(0, y, z, Vector3(0, 0, PI * 0.5 * k + 0.4)))
		b.kasten(Vector3(0.1, l, 0.06), 0, l * 0.5, 0, b.s.holz)
		b.kasten(Vector3(0.52, l * 0.74, 0.04), 0.3, l * 0.61, 0, SEGEL)
		for t in [0.4, 0.8]:
			b.kasten(Vector3(0.56, 0.05, 0.07), 0.3, l * t, 0, b.s.holz)
		b.zu()


## Umlaufende Galerie am Radius r auf der Höhe y: Bohlenring, Streben, Pfosten und Handlauf.
static func _galerie(b: Kit, r: float, y: float, innen: float) -> void:
	b.walze(r, r, 0.12, 0, y + 0.06, 0, b.s.holz, 8)
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		var m := (k + 1.0) * TAU / 8.0
		b.kasten(Vector3(0.09, 0.8, 0.09), sin(a) * (innen + 0.3), y - 0.3, cos(a) * (innen + 0.3), b.s.holz, Vector3(0.75, a, 0))
		b.kasten(Vector3(0.08, 0.62, 0.08), sin(a) * (r - 0.08), y + 0.43, cos(a) * (r - 0.08), b.s.holz)
		b.kasten(Vector3(2.0 * (r - 0.08) * sin(TAU / 16.0) + 0.06, 0.07, 0.07), sin(m) * (r - 0.08) * cos(TAU / 16.0), y + 0.74, cos(m) * (r - 0.08) * cos(TAU / 16.0), b.s.holz.lightened(0.08), Vector3(0, m, 0))


## Stufe 2: höhere Mühle in drei Absätzen mit umlaufender Galerie, längere Flügel, größerer Speicher, Wimpel.
static func _muehle_2(b: Kit) -> void:
	b.platz(5.2, 3.8, 8.8, 0.38)
	b.auf(Kit.at(-0.45, 0, -0.3))
	b.walze(1.4, 1.55, 0.6, 0, 0.3, 0, b.s.stein, 8)
	b.walze(1.12, 1.3, 2.7, 0, 1.95, 0, b.s.putz, 8)
	b.walze(0.95, 1.12, 1.9, 0, 4.25, 0, b.s.putz.darkened(0.04), 8)
	b.walze(0.85, 0.95, 1.2, 0, 5.8, 0, b.s.putz, 8)
	b.walze(1.0, 1.0, 0.12, 0, 5.2, 0, b.s.holz, 8)
	_galerie(b, 1.62, 3.3, 1.14)
	b.kegeldach(1.1, 1.3, 0, 7.05, 0, b.s.dach, 8)
	T.knauf(b, 0, 7.76, 0, 0.1)
	T.wimpel(b, 0, 7.66, 0, 0.9)
	b.kasten(Vector3(0.75, 1.6, 0.16), 0, 1.4, 1.22, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.95, 0.12, 0.2), 0, 2.26, 1.2, b.s.holz.lightened(0.08))
	b.kasten(Vector3(0.5, 0.9, 0.12), 0, 3.95, 1.06, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.36, 0.42, 0.12), 0, 5.75, 0.86, Kit.FENSTER)
	b.kasten(Vector3(0.22, 0.22, 1.2), 0, 5.9, 1.4, b.s.holz)
	_fluegel(b, 5.9, 1.98, 2.5)
	b.zu()
	# Speicher rechts: Bretterschuppen mit Ladeluke im Giebel.
	b.auf(Kit.at(1.95, 0, -0.5))
	T.giebelhaus(b, 1.9, 2.6, 1.7, 1.0, {"sockel": 0.45, "wand": b.s.planke, "ueber": 0.2, "giebel": b.s.planke})
	b.tuer(0, 0.45, 1.32, 1.0, 1.5, 2.15)
	b.kasten(Vector3(0.5, 0.5, 0.08), 0, 2.55, 1.32, b.s.holz.darkened(0.25))
	b.kasten(Vector3(1.94, 0.14, 2.64), 0, 1.3, 0, b.s.akzent)
	b.zu()
	b.deko = true
	for k in 4:
		b.sack(0.75 + 0.42 * (k % 3), 1.35 + 0.08 * (k % 2), 0.5 if k == 3 else 0.0)
	for k in 3:
		b.walze(0.1, 0.32, 0.9, -2.2 + 0.5 * k, 0.45, 1.55, Color("#dcbb66").darkened(0.05 * k), 6)
	b.deko = false


## Stufe 3: große Steinmühle – gemauerter Unterbau, Galerie hoch über dem Speicher, hoher Mühlenturm, lange
## Flügel, Fahne; daneben ein gemauerter Speicher mit Kranbalken.
static func _muehle_3(b: Kit) -> void:
	b.platz(5.6, 4.4, 10.8, 0.4)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.35, 0, -0.2))
	b.walze(1.5, 1.66, 3.6, 0, 1.8, 0, stein, 8)
	for k in 2:
		b.walze(1.61 - 0.06 * k, 1.63 - 0.06 * k, 0.04, 0, 1.0 + 1.2 * k, 0, stein.darkened(0.16), 8)
	b.walze(1.54, 1.54, 0.12, 0, 3.4, 0, b.s.akzent, 8)
	_galerie(b, 1.85, 3.6, 1.5)
	b.walze(1.0, 1.3, 2.6, 0, 5.04, 0, b.s.putz, 8)
	b.walze(0.88, 1.0, 1.3, 0, 6.99, 0, b.s.putz.darkened(0.04), 8)
	b.walze(1.05, 1.05, 0.12, 0, 6.34, 0, b.s.holz, 8)
	b.kegeldach(1.15, 1.5, 0, 8.4, 0, b.s.dach, 8)
	T.knauf(b, 0, 9.22, 0, 0.12)
	T.fahne(b, 0, 9.05, 0, 1.4, 1.2)
	T.bogen(b, 0, 0, 1.62, 0.9, 1.9, b.s.holz.darkened(0.28))
	T.scharte(b, 0, 2.7, 1.56, 0.5)
	b.kasten(Vector3(0.5, 1.0, 0.12), 0, 4.3, 1.2, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.36, 0.42, 0.12), 0, 6.9, 0.9, Kit.FENSTER)
	b.kasten(Vector3(0.24, 0.24, 1.3), 0, 6.95, 1.55, b.s.holz)
	_fluegel(b, 6.95, 2.18, 2.75)
	b.zu()
	# Speicher rechts: Steinsockel, Bretterwände, Kranbalken mit Sack.
	b.auf(Kit.at(1.95, 0, -0.55))
	T.giebelhaus(b, 1.9, 2.8, 2.1, 1.1, {"sockel": 0.6, "wand": b.s.planke, "ueber": 0.2, "giebel": b.s.planke, "balken": false})
	b.tuer(0, 0.6, 1.42, 1.0, 1.5, 2.7)
	b.kasten(Vector3(0.5, 0.55, 0.08), 0, 3.05, 1.42, b.s.holz.darkened(0.25))
	b.kasten(Vector3(0.12, 0.12, 0.8), 0, 3.5, 1.7, b.s.holz)
	b.kasten(Vector3(0.04, 0.7, 0.04), 0, 3.12, 2.0, Kit.DUNKEL)
	b.kugel(0.24, 0, 2.6, 2.0, Color("#d8c9a2"), Vector3(1, 1.15, 0.9), 5, 3)
	b.kasten(Vector3(1.94, 0.14, 2.84), 0, 1.6, 0, b.s.akzent)
	b.zu()
	b.deko = true
	for k in 3:
		b.sack(0.85 + 0.42 * (k % 2) + 0.2 * (k / 2), 1.75 + 0.1 * (k % 2), 0.5 if k == 2 else 0.0)
	for k in 3:
		b.walze(0.1, 0.32, 0.9, -2.3 + 0.5 * k, 0.45, 1.9, Color("#dcbb66").darkened(0.05 * k), 6)
	T.fass(b, -2.4, 0.9, 0.28, 0.7)
	b.deko = false


# --- Schafstall -------------------------------------------------------------------

static func schafstall(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_stall_3(b)
	else:
		_stall_2(b)
	return Vector3.ZERO


## Wollballen: verschnürtes Paket.
static func _ballen(b: Kit, x: float, y: float, z: float, dreh := 0.0) -> void:
	b.kasten(Vector3(0.6, 0.42, 0.42), x, y + 0.21, z, Kit.WOLLE, Vector3(0, dreh, 0))
	b.kasten(Vector3(0.07, 0.44, 0.44), x, y + 0.21, z, b.s.akzent, Vector3(0, dreh, 0))


## Trog mit Wasser.
static func _trog(b: Kit, x: float, z: float) -> void:
	b.kasten(Vector3(1.0, 0.3, 0.42), x, 0.2, z, Kit.HOLZ_HELL.darkened(0.1))
	b.kasten(Vector3(0.9, 0.08, 0.32), x, 0.34, z, WASSER)


## Stufe 2: höherer Stall auf Steinsockel mit Heuboden und Kranbalken, größerer Pferch, fünf Schafe, Wollballen.
static func _stall_2(b: Kit) -> void:
	b.platz(5.2, 4.2, 4.8)
	b.auf(Kit.at(-0.95, 0, -0.65))
	T.haus(b, 3.0, 2.6, 2.1, 1.6, {"sockel": 0.45, "wand": b.s.planke, "dach": Kit.STROH, "tuer": 0.0, "tor": 1.2, "giebel": b.s.planke.darkened(0.08)})
	b.kasten(Vector3(3.04, 0.14, 2.64), 0, 1.75, 0, b.s.akzent)
	for k in 7:
		b.kasten(Vector3(0.04, 2.1, 2.63), -1.5 + 0.5 * k, 1.5, 0, b.s.planke.darkened(0.17))
	b.walze(0.19, 0.19, 3.6, 0, 4.25, 0, Kit.STROH.darkened(0.14), 6, Vector3(0, 0, PI * 0.5))
	# Heuluke und Kranbalken am rechten Giebel.
	b.kasten(Vector3(0.08, 0.7, 0.7), 1.52, 3.0, 0, Kit.DUNKEL)
	b.kasten(Vector3(0.7, 0.12, 0.12), 1.8, 3.75, 0, b.s.holz)
	b.kasten(Vector3(0.04, 0.6, 0.04), 2.05, 3.4, 0, Kit.DUNKEL)
	b.kugel(0.3, 2.05, 2.95, 0, Kit.STROH.lightened(0.08), Vector3(1, 0.9, 1), 6, 3)
	b.zu()
	b.deko = true
	var ecken: Array = [Vector2(0.75, -1.85), Vector2(2.7, -1.85), Vector2(2.7, 2.0), Vector2(-2.5, 2.0), Vector2(-2.5, 0.8)]
	for k in ecken.size() - 1:
		if k == 2:
			b.zaun(ecken[k], (ecken[k] as Vector2).lerp(ecken[k + 1], 0.5), 1.0)
			b.zaun((ecken[k] as Vector2).lerp(ecken[k + 1], 0.72), ecken[k + 1], 1.0)
		else:
			b.zaun(ecken[k], ecken[k + 1], 1.0)
	T.wimpel(b, 0.1, 1.0, 2.0, 0.7)
	b.schaf(1.5, 0.3, 0.6)
	b.schaf(1.0, 1.3, 2.6)
	b.schaf(-1.4, 1.45, 4.4)
	b.schaf(2.0, -0.9, 3.6)
	b.schaf(-0.3, 1.5, 1.2)
	_trog(b, 1.85, -1.4)
	_ballen(b, 1.2, 0.0, -0.9, 0.3)
	_ballen(b, 1.25, 0.42, -0.9, -0.2)
	b.kugel(0.45, -2.0, 0.3, 1.5, Kit.STROH.lightened(0.08), Vector3(1.2, 0.8, 1), 6, 3)
	b.deko = false


## Stufe 3: Schäferei – gemauerter Stall mit Bretter-Heuboden unter Schindeln, Scherschuppen mit Wollballen und
## Vliesen, gemauerter Pferch mit Torpfeilern, sieben Schafe.
static func _stall_3(b: Kit) -> void:
	b.platz(5.6, 4.6, 6.4, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(-1.0, 0, -0.75))
	b.kasten(Vector3(3.5, 0.3, 3.0), 0, 0.15, 0, stein.darkened(0.12))
	b.kasten(Vector3(3.2, 2.0, 2.7), 0, 1.3, 0, stein)
	T.fugen(b, 3.2, 2.7, 0.8, 3, 0.5, stein.darkened(0.15))
	T.ecksteine(b, 1.6, 1.35, 0.55, 4, 0.5, stein.lightened(0.07), 0.28)
	T.bogen(b, 0, 0.3, 1.37, 1.3, 1.8, b.s.holz.darkened(0.28))
	for sx in [-1.0, 1.0]:
		T.licht(b, sx * 1.15, 1.5, 1.37, 0.3, 0.44)
	b.auf(Kit.at(0, 2.3, 0))
	T.haus(b, 3.3, 2.8, 1.1, 1.8, {"sockel": 0.14, "stein": b.s.holz, "wand": b.s.planke, "giebel": b.s.planke.darkened(0.08), "ueber": 0.3})
	for k in 7:
		b.kasten(Vector3(0.04, 1.1, 2.83), -1.5 + 0.5 * k, 0.69, 0, b.s.planke.darkened(0.17))
	b.kasten(Vector3(3.34, 0.12, 2.84), 0, 0.3, 0, b.s.akzent)
	b.zu()
	# Ladegaube mit Kranbalken und Heuballen.
	b.kasten(Vector3(0.9, 0.9, 0.9), 0, 3.95, 1.05, b.s.planke)
	b.kasten(Vector3(0.6, 0.66, 0.08), 0, 3.9, 1.5, Kit.DUNKEL)
	b.keil(Vector3(1.2, 0.5, 1.15), 0, 4.65, 1.0, b.s.dach2)
	b.kasten(Vector3(0.12, 0.12, 0.8), 0, 4.45, 1.75, b.s.holz)
	b.kasten(Vector3(0.04, 0.5, 0.04), 0, 4.15, 2.05, Kit.DUNKEL)
	b.kugel(0.26, 0, 3.75, 2.05, Kit.STROH.lightened(0.08), Vector3(1, 0.9, 1), 6, 3)
	T.wimpel(b, 0, 5.5, 0, 0.9)
	b.zu()
	# Scherschuppen rechts hinten mit Wollballen und Vliesen an der Stange.
	b.auf(Kit.at(1.85, 0, -1.25))
	b.schuppen(1.9, 1.7, 1.8, 0.8, {"dach": Kit.STROH, "rueckwand": b.s.planke, "mitte": false})
	b.zu()
	b.deko = true
	_ballen(b, 1.5, 0.0, -1.4, 0.2)
	_ballen(b, 2.15, 0.0, -1.35, -0.3)
	_ballen(b, 1.8, 0.42, -1.4, 0.1)
	b.kasten(Vector3(1.5, 0.06, 0.06), 1.85, 1.35, -0.5, b.s.holz)
	for k in 3:
		b.kasten(Vector3(0.36, 0.5, 0.05), 1.35 + 0.5 * k, 1.08, -0.5, Kit.WOLLE.darkened(0.04 * k))
	# Gemauerter Pferch mit Torpfeilern.
	for seg in [[Vector2(2.7, 0.0), Vector2(2.7, 2.1)], [Vector2(2.7, 2.1), Vector2(0.75, 2.1)], [Vector2(-0.35, 2.1), Vector2(-2.6, 2.1)], [Vector2(-2.6, 2.1), Vector2(-2.6, 0.8)]]:
		var a: Vector2 = seg[0]
		var e: Vector2 = seg[1]
		var mid := (a + e) * 0.5
		var lang := a.distance_to(e)
		var quer := absf(a.x - e.x) < 0.01
		b.kasten(Vector3(0.3 if quer else lang, 0.6, lang if quer else 0.3), mid.x, 0.3, mid.y, stein.darkened(0.04))
		b.kasten(Vector3(0.36 if quer else lang + 0.04, 0.08, lang + 0.04 if quer else 0.36), mid.x, 0.63, mid.y, stein.darkened(0.18))
	for x in [-0.35, 0.75]:
		b.kasten(Vector3(0.36, 1.1, 0.36), x, 0.55, 2.1, stein)
		b.kasten(Vector3(0.44, 0.1, 0.44), x, 1.14, 2.1, stein.darkened(0.18))
		T.knauf(b, x, 1.3, 2.1, 0.1)
	b.schaf(1.6, 0.5, 0.6)
	b.schaf(1.1, 1.4, 2.6)
	b.schaf(-1.5, 1.5, 4.4)
	b.schaf(2.1, 1.3, 3.6)
	b.schaf(-0.4, 1.45, 1.2)
	for p in [Vector3(0.5, 0.8, 1.9)]:
		b.auf(Kit.at(p.x, 0, p.y, Vector3.ZERO, Vector3.ONE * 0.62))
		b.schaf(0, 0, p.z)
		b.zu()
	_trog(b, 1.9, 0.0)
	b.deko = false


# --- Schmiede ---------------------------------------------------------------------

static func schmiede(b: Kit, stufe: int) -> Vector3:
	return _schmiede_3(b) if stufe >= 3 else _schmiede_2(b)


static func _speer(b: Kit, x: float, z: float, l := 1.7) -> void:
	b.kasten(Vector3(0.05, l, 0.05), x, l * 0.5, z, Kit.HOLZ_HELL)
	b.walze(0.0, 0.07, 0.24, x, l + 0.1, z, Kit.EISEN, 4)


## Amboss auf dem Klotz mit Hammer.
static func _amboss(b: Kit, x: float, z: float) -> void:
	b.walze(0.26, 0.3, 0.5, x, 0.25, z, Kit.STAMM, 7)
	b.kasten(Vector3(0.5, 0.16, 0.2), x, 0.72, z, Kit.EISEN.darkened(0.15))
	b.kasten(Vector3(0.22, 0.14, 0.16), x, 0.57, z, Kit.EISEN.darkened(0.25))
	b.keil(Vector3(0.18, 0.3, 0.2), x + 0.32, 0.72, z, Kit.EISEN.darkened(0.15), Vector3(0, 0, -PI * 0.5))
	b.kasten(Vector3(0.05, 0.05, 0.4), x - 0.05, 0.84, z + 0.02, Kit.HOLZ_HELL, Vector3(0, 0.5, 0))
	b.kasten(Vector3(0.16, 0.1, 0.1), x - 0.15, 0.86, z - 0.13, Kit.EISEN)


## Esse: breiter Kaminfuß mit glühender Öffnung, darüber der Schlot bis „oben“.
static func _esse(b: Kit, x: float, z: float, oben: float, breit := 0.7) -> void:
	var stein: Color = b.s.stein
	b.kasten(Vector3(1.0, 2.4, 0.9), x, 1.2, z + 0.1, stein.darkened(0.16))
	b.kasten(Vector3(breit, oben - 2.4, 0.66), x, (oben + 2.4) * 0.5, z, stein.darkened(0.2))
	T.fugen(b, breit, 0.66, 3.0, int((oben - 2.9) / 0.6), 0.6, stein.darkened(0.3), x, z)
	b.kasten(Vector3(breit + 0.14, 0.16, 0.8), x, oben + 0.08, z, stein.darkened(0.3))
	b.kasten(Vector3(0.66, 0.56, 0.2), x, 1.0, z + 0.47, Kit.DUNKEL)
	b.kasten(Vector3(0.5, 0.2, 0.22), x, 0.86, z + 0.48, Kit.GLUT)


## Schindel-Vordach auf zwei Steinpfeilern: Breite w, Tiefe t ab der Wand bei z, Traufhöhe y.
static func _vordach(b: Kit, w: float, z: float, t: float, y: float) -> void:
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.3, y, 0.3), sx * (w * 0.5 - 0.15), y * 0.5, z + t - 0.15, b.s.stein.darkened(0.06))
		b.kasten(Vector3(0.38, 0.1, 0.38), sx * (w * 0.5 - 0.15), y + 0.05, z + t - 0.15, b.s.stein.darkened(0.2))
	b.kasten(Vector3(w, 0.14, 0.14), 0, y + 0.17, z + t - 0.15, b.s.holz)
	for k in 3:
		b.kasten(Vector3(w + 0.2, 0.09, t * 0.42), 0, y + 0.72 - 0.19 * k, z + t * (0.18 + 0.33 * k), b.s.dach2.darkened(0.05 * (k % 2)), Vector3(0.42, 0, 0))


## Stufe 2: größeres Steinhaus, mächtige Esse mit hohem Schlot, Schindel-Vordach auf Steinpfeilern, Schleifstein,
## voller Waffenständer.
static func _schmiede_2(b: Kit) -> Vector3:
	b.platz(4.0, 3.6, 6.2)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.65))
	T.haus(b, 3.3, 2.1, 2.5, 1.5, {"sockel": 0.25, "wand": stein.darkened(0.05), "tuer": 1.0, "giebel": b.s.planke})
	T.fugen(b, 3.3, 2.1, 0.8, 4, 0.5, stein.darkened(0.18))
	b.zu()
	_esse(b, -0.95, 0.0, 5.7)
	_vordach(b, 3.5, 0.4, 1.4, 2.1)
	b.deko = true
	_amboss(b, 0.1, 1.1)
	b.kasten(Vector3(0.9, 0.36, 0.42), -0.95, 0.18, 1.35, Kit.HOLZ_HELL.darkened(0.1))
	b.kasten(Vector3(0.8, 0.06, 0.32), -0.95, 0.35, 1.35, WASSER)
	# Schleifstein im Bock.
	b.walze(0.3, 0.3, 0.1, 1.2, 0.6, 2.05, Kit.FELS.lightened(0.16), 8, Vector3(0, 0, PI * 0.5))
	for sz in [-1.0, 1.0]:
		b.kasten(Vector3(0.08, 0.7, 0.08), 1.2, 0.33, 2.05 + sz * 0.26, b.s.holz, Vector3(sz * 0.3, 0, 0))
	# Waffenständer: Speere und Schilde.
	b.kasten(Vector3(0.08, 0.08, 1.0), 1.95, 1.1, 0.7, b.s.holz)
	for k in 4:
		_speer(b, 1.98, 0.3 + 0.27 * k)
	T.schild(b, -1.95, 0.5, 1.2, 0.28, b.s.akzent)
	T.schild(b, -1.85, 0.42, 1.55, 0.24, Kit.WOLLE)
	b.deko = false
	return Vector3(-0.95, 6.05, 0.0)


## Stufe 3: Meisterschmiede – Steingeschoss mit Fachwerk-Obergeschoss, Doppelschlot, großes Vordach,
## Rüstungsständer, goldenes Zunftzeichen, Banner.
static func _schmiede_3(b: Kit) -> Vector3:
	b.platz(4.2, 3.8, 8.2, 0.45)
	var stein: Color = b.s.stein
	b.auf(Kit.at(0, 0, -0.75))
	b.kasten(Vector3(3.7, 0.25, 2.5), 0, 0.125, 0, stein.darkened(0.12))
	b.kasten(Vector3(3.4, 2.2, 2.2), 0, 1.35, 0, stein.darkened(0.03))
	T.fugen(b, 3.4, 2.2, 0.75, 4, 0.5, stein.darkened(0.17))
	T.ecksteine(b, 1.7, 1.1, 0.5, 4, 0.55, stein.lightened(0.07), 0.28)
	b.tuer(1.05, 0.25, 1.12, 0.85, 1.7, 2.45)
	for k in 5:
		b.kasten(Vector3(0.14, 0.16, 2.5), -1.7 + 0.85 * k, 2.47, 0, b.s.holz)
	b.auf(Kit.at(0, 2.45, 0))
	T.haus(b, 3.6, 2.4, 1.5, 1.6, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [0.3, 1.25], "laeden": false, "ueber": 0.26, "giebel": b.s.planke})
	b.zu()
	T.banner(b, 1.72, 3.9, 1.23, 1.1, 0.4)
	b.zu()
	# Doppelschlot über der Esse.
	_esse(b, -1.25, 0.0, 7.4, 0.5)
	b.kasten(Vector3(0.5, 5.0, 0.66), -0.66, 4.9, 0.0, stein.darkened(0.24))
	b.kasten(Vector3(0.64, 0.16, 0.8), -0.66, 7.48, 0.0, stein.darkened(0.3))
	b.kasten(Vector3(1.2, 0.2, 0.74), -0.95, 6.5, 0.0, stein.darkened(0.12))
	_vordach(b, 3.8, 0.35, 1.6, 2.15)
	# Goldenes Zunftzeichen (Amboss) am Vordach.
	b.kasten(Vector3(0.05, 0.3, 0.05), 1.2, 2.0, 1.85, Kit.EISEN)
	b.kasten(Vector3(0.46, 0.16, 0.06), 1.2, 1.78, 1.85, Kit.GOLD)
	b.kasten(Vector3(0.2, 0.14, 0.06), 1.2, 1.64, 1.85, Kit.GOLD.darkened(0.1))
	b.deko = true
	_amboss(b, 0.1, 1.15)
	b.kasten(Vector3(0.9, 0.36, 0.42), -1.0, 0.18, 1.45, Kit.HOLZ_HELL.darkened(0.1))
	b.kasten(Vector3(0.8, 0.06, 0.32), -1.0, 0.35, 1.45, WASSER)
	# Rüstungsständer: Brustpanzer und Helm auf einem Kreuz.
	b.kasten(Vector3(0.07, 1.5, 0.07), 1.0, 0.75, 2.1, b.s.holz)
	b.kasten(Vector3(0.7, 0.06, 0.06), 1.0, 1.25, 2.1, b.s.holz)
	b.kugel(0.26, 1.0, 1.05, 2.1, Kit.EISEN.lightened(0.12), Vector3(1, 1.25, 0.7), 6, 3)
	b.kugel(0.16, 1.0, 1.62, 2.1, Kit.EISEN.lightened(0.18), Vector3(1, 1.1, 1), 6, 2)
	b.kasten(Vector3(0.4, 0.08, 0.06), 1.0, 0.86, 2.1, b.s.akzent)
	b.kasten(Vector3(0.08, 0.08, 1.0), 2.02, 1.1, 0.7, b.s.holz)
	for k in 4:
		_speer(b, 2.04, 0.3 + 0.27 * k)
	T.schild(b, -2.0, 0.5, 1.3, 0.28, b.s.akzent)
	T.schild(b, -1.9, 0.42, 1.65, 0.24, Kit.WOLLE)
	T.fass(b, -1.95, 0.6, 0.26, 0.66)
	b.kugel(0.4, 2.0, 0.12, -0.6, Kit.DUNKEL.lightened(0.05), Vector3(1.2, 0.7, 1), 6, 3)
	b.deko = false
	return Vector3(-0.95, 7.8, 0.0)


# --- Schildmacherei ---------------------------------------------------------------

static func schildmacherei(b: Kit, stufe: int) -> Vector3:
	return _schildmacher_3(b) if stufe >= 3 else _schildmacher_2(b)


static func _spitzschild(b: Kit, x: float, y: float, z: float, g: float, farbe: Color) -> void:
	b.kasten(Vector3(g, g * 0.7, 0.05), x, y + g * 0.35, z, farbe)
	b.keil(Vector3(g, g * 0.8, 0.05), x, y - g * 0.4, z, farbe, Vector3(0, 0, PI))
	b.kasten(Vector3(g * 0.22, g * 1.2, 0.07), x, y + g * 0.05, z, Kit.WOLLE)
	b.kugel(g * 0.17, x, y + g * 0.3, z + 0.04, Kit.GOLD, Vector3(1, 1, 0.6), 5, 2)


## Werkbank mit einem Schild in Arbeit und Farbtöpfen.
static func _werkbank(b: Kit, x: float, z: float) -> void:
	var akzent: Color = b.s.akzent
	b.kasten(Vector3(1.3, 0.09, 0.6), x, 0.78, z, Kit.HOLZ_HELL)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.09, 0.74, 0.5), x + sx * 0.54, 0.37, z, b.s.holz)
	b.walze(0.36, 0.36, 0.05, x - 0.15, 0.86, z, Kit.HOLZ_HELL.lightened(0.14), 8)
	b.kasten(Vector3(0.2, 0.056, 0.68), x - 0.15, 0.862, z, akzent)
	b.kugel(0.09, x - 0.15, 0.9, z, Kit.GOLD, Vector3(1, 0.6, 1), 5, 2)
	for k in 3:
		b.walze(0.07, 0.08, 0.14, x + 0.38 + 0.08 * (k % 2), 0.9, z - 0.2 + 0.17 * k, [akzent, Kit.WOLLE, Kit.GOLD][k], 6)


## Stufe 2: Fachwerkhaus mit Obergeschoss, großes Wappenschild zwischen den Fenstern, gestreiftes Vordach über der
## Werkbank, mehr Schilde.
static func _schildmacher_2(b: Kit) -> Vector3:
	b.platz(4.4, 4.0, 5.4)
	var akzent: Color = b.s.akzent
	b.auf(Kit.at(-0.4, 0, -0.65))
	T.haus(b, 3.3, 2.4, 2.9, 1.5, {"tuer": -1.0, "fachwerk": true, "kamin": Vector2(1.1, -0.45), "ueber": 0.28})
	for sx in [-1.0, 1.0]:
		T.fenster(b, sx * 0.95, 2.5, 1.22, 1.0, true)
	T.schild(b, 0, 2.5, 1.25, 0.42, akzent)
	T.schild(b, 0.2, 1.1, 1.25, 0.36, akzent.darkened(0.2))
	_spitzschild(b, 1.05, 1.05, 1.25, 0.5, akzent)
	T.schild(b, 0.6, 0.55, 1.25, 0.22, Kit.WOLLE)
	b.auf(Kit.at(1.67, 0, 0, Vector3(0, PI * 0.5, 0)))
	T.schild(b, 0, 3.6, 0, 0.42, akzent)
	T.fenster(b, 0, 1.5, 0, 1.0, false)
	b.zu()
	# Gestreiftes Vordach auf zwei Pfosten.
	for k in 4:
		b.kasten(Vector3(0.5, 0.05, 1.2), 0.0 + 0.5 * k, 1.98, 1.75, akzent if k % 2 == 0 else Kit.WOLLE, Vector3(0.28, 0, 0))
	for x in [-0.2, 1.7]:
		b.kasten(Vector3(0.1, 1.8, 0.1), x, 0.9, 2.28, b.s.holz)
	b.zu()
	b.deko = true
	_werkbank(b, 0.6, 1.3)
	for k in 5:
		b.kasten(Vector3(0.24, 1.5, 0.05), -2.2 + 0.04 * k, 0.75, 0.6 + 0.09 * k, Kit.HOLZ_HELL.lightened(0.05 * (k % 3)), Vector3(-0.2, 0, 0))
	for k in 4:
		b.walze(0.34, 0.34, 0.07, 1.95, 0.04 + 0.08 * k, 0.4, akzent.darkened(0.1 * (k % 3)) if k != 1 else Kit.WOLLE, 8)
	T.fass(b, 1.95, -0.5, 0.26, 0.66)
	b.deko = false
	return Vector3(0.7, 5.4, -1.1)


## Stufe 3: Schildmacher-Werkstatt – steinernes Erdgeschoss, vorkragendes Fachwerkgeschoss mit Gaube,
## vergoldetes Wappenschild, Schauwand mit vier Schilden, Banner am Giebel.
static func _schildmacher_3(b: Kit) -> Vector3:
	b.platz(4.6, 4.2, 7.0, 0.45)
	var akzent: Color = b.s.akzent
	var stein: Color = b.s.stein
	b.auf(Kit.at(-0.45, 0, -0.7))
	b.kasten(Vector3(3.6, 0.25, 2.7), 0, 0.125, 0, stein.darkened(0.12))
	b.kasten(Vector3(3.3, 2.1, 2.4), 0, 1.3, 0, stein)
	T.fugen(b, 3.3, 2.4, 0.75, 3, 0.5, stein.darkened(0.15))
	T.ecksteine(b, 1.65, 1.2, 0.5, 4, 0.5, stein.lightened(0.07), 0.28)
	b.tuer(-1.0, 0.25, 1.22, 0.9, 1.65, 2.35)
	T.schild(b, 0.2, 1.35, 1.25, 0.4, akzent.darkened(0.2))
	_spitzschild(b, 1.1, 1.3, 1.25, 0.55, akzent)
	for k in 5:
		b.kasten(Vector3(0.14, 0.16, 2.7), -1.65 + 0.82 * k, 2.37, 0, b.s.holz)
	b.auf(Kit.at(0, 2.35, 0))
	T.haus(b, 3.6, 2.7, 1.6, 1.7, {"sockel": 0.14, "stein": b.s.holz, "fachwerk": true, "fenster": [-1.05, 1.05], "kamin": Vector2(1.15, -0.5), "ueber": 0.28})
	b.zu()
	# Vergoldetes Wappenschild zwischen den Fenstern, Gaube darüber.
	b.walze(0.52, 0.52, 0.05, 0, 3.4, 1.38, Kit.GOLD.darkened(0.06), 8, Vector3(PI * 0.5, 0, 0))
	T.schild(b, 0, 3.4, 1.4, 0.44, akzent)
	T.gaube(b, 0, 4.5, 1.0, 0.8, 0.8)
	b.auf(Kit.at(1.82, 0, 0, Vector3(0, PI * 0.5, 0)))
	for sx in [-1.0, 1.0]:
		T.banner(b, sx * 0.75, 3.9, 0, 1.3, 0.44)
	T.schild(b, 0, 4.9, 0, 0.4, akzent)
	T.fenster(b, 0, 3.3, 0, 1.0, false)
	b.zu()
	b.zu()
	# Schauwand rechts vorn: vier Schilde unter einem kleinen Dach.
	b.auf(Kit.at(1.95, 0, 1.25))
	b.kasten(Vector3(1.3, 1.7, 0.1), 0, 0.95, 0, b.s.planke)
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.12, 2.0, 0.12), sx * 0.66, 1.0, 0, b.s.holz)
	b.kasten(Vector3(1.6, 0.08, 0.5), 0, 2.02, 0.1, b.s.dach2, Vector3(0.35, 0, 0))
	T.schild(b, -0.32, 1.45, 0.07, 0.26, akzent)
	T.schild(b, 0.32, 1.45, 0.07, 0.26, Kit.WOLLE)
	T.schild(b, -0.32, 0.8, 0.07, 0.26, Kit.GOLD.darkened(0.05))
	T.schild(b, 0.32, 0.8, 0.07, 0.26, akzent.darkened(0.2))
	b.zu()
	b.deko = true
	_werkbank(b, 0.3, 1.45)
	for k in 5:
		b.kasten(Vector3(0.24, 1.5, 0.05), -2.3 + 0.04 * k, 0.75, 0.6 + 0.09 * k, Kit.HOLZ_HELL.lightened(0.05 * (k % 3)), Vector3(-0.2, 0, 0))
	T.fass(b, 2.0, -0.6, 0.26, 0.66)
	b.deko = false
	return Vector3(0.7, 6.54, -1.2)


# --- Göpelmühle -------------------------------------------------------------------

static func goepel(b: Kit, stufe: int) -> Vector3:
	if stufe >= 3:
		_goepel_3(b)
	else:
		_goepel_2(b)
	return Vector3.ZERO


## Esel am Göpelbalken, mit Decke in Volksfarbe.
static func _esel(b: Kit, x: float, z: float, dreh: float) -> void:
	b.auf(Kit.at(x, 0, z, Vector3(0, dreh, 0)))
	b.kasten(Vector3(0.4, 0.42, 0.9), 0, 0.82, 0, ESEL)
	b.kasten(Vector3(0.22, 0.5, 0.26), 0, 1.12, 0.5, ESEL, Vector3(0.6, 0, 0))
	b.kasten(Vector3(0.2, 0.22, 0.44), 0, 1.3, 0.78, ESEL.lightened(0.06), Vector3(0.3, 0, 0))
	for sx in [-1.0, 1.0]:
		b.kasten(Vector3(0.06, 0.3, 0.07), sx * 0.08, 1.56, 0.62, ESEL.darkened(0.15), Vector3(-0.2, 0, sx * 0.2))
		for sz in [-1.0, 1.0]:
			b.kasten(Vector3(0.1, 0.62, 0.1), sx * 0.13, 0.31, sz * 0.33, ESEL.darkened(0.12))
	b.kasten(Vector3(0.44, 0.1, 0.4), 0, 1.04, 0.0, b.s.akzent)
	b.zu()


## Mahlgang: Bodenstein, Läuferstein und Trichter auf einem Holzring.
static func _mahlgang(b: Kit, x: float, z: float) -> void:
	b.walze(0.6, 0.62, 0.3, x, 0.15, z, Kit.STAMM, 6)
	b.walze(0.55, 0.58, 0.3, x, 0.45, z, Kit.FELS.lightened(0.14), 6)
	b.walze(0.5, 0.5, 0.26, x, 0.75, z, Kit.FELS.lightened(0.22), 6)
	b.walze(0.34, 0.1, 0.4, x, 1.2, z, Kit.HOLZ_HELL, 4, Vector3(0, PI * 0.25, 0))


## Niedrige Steinbrüstung in den hinteren Feldern zwischen den acht Stützen (vorn bleibt offen).
static func _bruestung(b: Kit, r: float) -> void:
	for k in range(2, 7):
		var m := k * TAU / 8.0
		b.kasten(Vector3(1.5, 0.8, 0.3), sin(m) * r, 0.4, cos(m) * r, b.s.stein.darkened(0.04 * (k % 2)), Vector3(0, m, 0))
		b.kasten(Vector3(1.56, 0.08, 0.36), sin(m) * r, 0.83, cos(m) * r, b.s.stein.darkened(0.18), Vector3(0, m, 0))


## Stufe 2: Steinbrüstung, gepflasterter Boden, weiteres Dach mit Dachlaterne und Wimpel, zwei Esel, zwei
## Mahlgänge.
static func _goepel_2(b: Kit) -> void:
	b.platz(5.2, 5.2, 6.4, 0.5)
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		var m := (k + 1.0) * TAU / 8.0
		b.kasten(Vector3(0.2, 2.5, 0.2), sin(a) * 2.2, 1.25, cos(a) * 2.2, b.s.holz, Vector3(0, a, 0))
		b.kasten(Vector3(0.4, 0.16, 0.4), sin(a) * 2.2, 0.08, cos(a) * 2.2, b.s.stein.darkened(0.1), Vector3(0, a, 0))
		b.kasten(Vector3(1.74, 0.14, 0.14), sin(m) * 2.03, 2.45, cos(m) * 2.03, b.s.holz, Vector3(0, m, 0))
		b.kasten(Vector3(1.6, 0.1, 0.16), sin(m) * 2.05, 2.28, cos(m) * 2.05, b.s.akzent, Vector3(0, m, 0))
	b.walze(2.05, 2.05, 0.08, 0, 0.04, 0, b.s.stein.lightened(0.04), 8)
	_bruestung(b, 2.05)
	b.walze(0.16, 0.18, 3.6, 0, 1.8, 0, b.s.holz, 7)
	b.kegeldach(2.75, 2.2, 0, 3.6, 0, b.s.dach, 8)
	b.walze(1.0, 1.0, 0.1, 0, 2.6, 0, Kit.HOLZ_HELL, 8)
	# Dachlaterne.
	b.walze(0.6, 0.66, 0.8, 0, 4.85, 0, b.s.putz, 8)
	for k in 4:
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5 * k, 0)))
		b.kasten(Vector3(0.3, 0.4, 0.06), 0, 4.9, 0.6, Kit.FENSTER)
		b.zu()
	b.walze(0.0, 0.86, 1.0, 0, 5.75, 0, b.s.dach2, 8)
	T.knauf(b, 0, 6.3, 0, 0.1)
	T.wimpel(b, 0, 6.2, 0, 0.8)
	b.kasten(Vector3(3.2, 0.12, 0.12), 0.0, 1.0, 0, Kit.HOLZ_HELL, Vector3(0, 0.5, 0))
	b.deko = true
	_esel(b, 1.2, -0.75, 0.5 + PI * 0.5)
	_esel(b, -1.2, 0.75, 0.5 - PI * 0.5)
	_mahlgang(b, -0.9, -0.95)
	_mahlgang(b, 0.75, 1.0)
	b.sack(-0.3, 1.6)
	b.sack(0.1, 1.45, 0.0)
	b.sack(-0.1, 1.55, 0.5)
	b.deko = false


## Stufe 3: gemauerte Göpelmühle – Steinpfeiler mit Sturzring, Obergeschoss mit Fenstern unter einem zweiten
## Kegeldach, Fahne, Banner an den Pfeilern.
static func _goepel_3(b: Kit) -> void:
	b.platz(5.6, 5.6, 9.0, 0.5)
	var stein: Color = b.s.stein
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		var m := (k + 1.0) * TAU / 8.0
		b.walze(0.2, 0.24, 2.7, sin(a) * 2.25, 1.35, cos(a) * 2.25, stein.lightened(0.04), 6)
		b.kasten(Vector3(0.52, 0.16, 0.52), sin(a) * 2.25, 0.08, cos(a) * 2.25, stein.darkened(0.12), Vector3(0, a, 0))
		b.kasten(Vector3(1.86, 0.42, 0.42), sin(m) * 2.08, 3.0, cos(m) * 2.08, stein.darkened(0.05 * (k % 2)), Vector3(0, m, 0))
		b.kasten(Vector3(1.9, 0.1, 0.46), sin(m) * 2.08, 3.25, cos(m) * 2.08, b.s.akzent, Vector3(0, m, 0))
	b.walze(2.1, 2.1, 0.08, 0, 0.04, 0, stein.lightened(0.04), 8)
	_bruestung(b, 2.1)
	b.walze(0.18, 0.2, 4.6, 0, 2.3, 0, b.s.holz, 7)
	# Unteres Dach in zwei Schindellagen, darüber das Obergeschoss.
	b.walze(2.2, 2.9, 0.68, 0, 3.64, 0, b.s.dach, 8)
	b.walze(1.5, 2.28, 0.66, 0, 4.3, 0, b.s.dach.darkened(0.05), 8)
	b.walze(1.4, 1.4, 1.1, 0, 5.3, 0, b.s.putz, 8)
	for k in 8:
		var a := (k + 0.5) * TAU / 8.0
		b.kasten(Vector3(0.12, 1.1, 0.1), sin(a) * 1.4, 5.3, cos(a) * 1.4, b.s.holz, Vector3(0, a, 0))
	for k in 4:
		b.auf(Kit.at(0, 0, 0, Vector3(0, PI * 0.5 * k, 0)))
		T.licht(b, 0, 5.35, 1.4, 0.36, 0.5)
		b.zu()
	b.walze(1.5, 1.5, 0.14, 0, 5.9, 0, b.s.holz, 8)
	b.kegeldach(1.85, 2.0, 0, 6.97, 0, b.s.dach, 8)
	T.knauf(b, 0, 8.06, 0, 0.12)
	T.fahne(b, 0, 7.9, 0, 1.3, 1.1)
	for sx in [-1.0, 1.0]:
		b.auf(Kit.at(0, 0, 0, Vector3(0, sx * PI * 0.25, 0)))
		T.banner(b, 0, 2.75, 2.3, 1.2, 0.56)
		b.zu()
	b.kasten(Vector3(3.3, 0.12, 0.12), 0.0, 1.0, 0, Kit.HOLZ_HELL, Vector3(0, 0.5, 0))
	b.deko = true
	_esel(b, 1.25, -0.75, 0.5 + PI * 0.5)
	_esel(b, -1.25, 0.75, 0.5 - PI * 0.5)
	_mahlgang(b, -0.95, -1.0)
	_mahlgang(b, 0.8, 1.05)
	b.sack(-0.3, 1.65)
	b.sack(0.1, 1.5, 0.0)
	b.kiste(-1.5, 0.3, 0.55)
	b.deko = false
