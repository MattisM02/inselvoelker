extends "res://scripts/aufbau/inhalt/gebaeude/g_kit.gd"
## Aufbau-Inhalt, Dekor: der Baukasten. Erbt Kasten, Walze, Kugel und Keil der Gebäude (g_kit.gd) und ergänzt,
## was nur das Dekor braucht: festen Zufall je Teil, leuchtende Farben für Flammen und Laternen, Volkssymbole,
## Blumen und Gras. Gleiche Regeln wie bei den Gebäuden: Farbe je Ecke, EIN Material, 1 Einheit = etwa 1 m.

const PFLASTER := Color("#c3baa8")
const KIES := Color("#a3977f")
const PFAD := Color("#b89d74")
const LAUB := Color("#7f9a58")
const TANNE := Color("#5d7a48")
const FLAMME := Color("#f6b25a")
const CREME := Color("#efe4c8")
const BROT := Color("#c99a5b")
const HEIDE := Color("#b295ac")
const SEIL := Color("#cdbb94")
## Ecken mit diesem Alpha-Wert leuchten im Abend-Material (dekor.gd, material_abend). Das normale Material ist
## deckend und beachtet den Wert nicht.
const LICHT_MARKE := 0.5

var rng := RandomNumberGenerator.new()


## Fester Zufall je Teil: gleiches Teil, gleiches Aussehen.
func saat(text: String) -> void:
	rng.seed = text.hash()


func zufall(a: float, b: float) -> float:
	return rng.randf_range(a, b)


## Leicht andere Helligkeit, damit Steine und Bretter nicht wie gestempelt wirken.
func ton(col: Color, weite := 0.08) -> Color:
	var d := zufall(-weite, weite)
	return col.lightened(d) if d > 0.0 else col.darkened(-d)


## Dieselbe Farbe, abends leuchtend (Flamme, Laternenglas, Glut).
static func glut(col: Color) -> Color:
	return Color(col.r, col.g, col.b, LICHT_MARKE)


## Stein, der auf der Höhe y aufliegt.
func stein(gr: Vector3, x: float, z: float, col: Color, dreh := 0.0, y := 0.0) -> void:
	kasten(gr, x, y + gr.y * 0.5, z, col, Vector3(0, dreh, 0))


func pfosten(x: float, z: float, h: float, dicke := 0.07, col := Color(0, 0, 0, 0)) -> void:
	walze(dicke * 0.8, dicke, h, x, h * 0.5, z, s.holz if col.a == 0.0 else col, 5)


## Flamme: zwei Kegel, außen warm, innen hell. g = Größe.
func flamme(x: float, y: float, z: float, g := 1.0) -> void:
	walze(0.0, 0.15 * g, 0.42 * g, x, y + 0.21 * g, z, glut(FLAMME), 5)
	walze(0.0, 0.085 * g, 0.26 * g, x, y + 0.15 * g, z + 0.02 * g, glut(Color("#fbe29a")), 4)


## Symbol des Volks (wie im Spiel: Kreis, Dreieck, Raute, Quadrat), flach, Blick nach +Z.
func symbol(x: float, y: float, z: float, g: float, col: Color, liegend := false) -> void:
	auf(at(x, y, z, Vector3(-PI * 0.5, 0, 0) if liegend else Vector3.ZERO))
	match str(s.get("volk", "")):
		"handelsliga":
			walze(g * 0.5, g * 0.5, 0.04, 0, 0, 0, col, 8, Vector3(PI * 0.5, 0, 0))
		"bergvolk":
			keil(Vector3(g, g * 0.9, 0.04), 0, 0, 0, col)
		"waldlaeufer":
			kasten(Vector3(g * 0.72, g * 0.72, 0.04), 0, 0, 0, col, Vector3(0, 0, PI * 0.25))
		_:
			kasten(Vector3(g * 0.85, g * 0.85, 0.04), 0, 0, 0, col)
	zu()


func blume(x: float, z: float, col: Color, h := 0.3, y := 0.0) -> void:
	kasten(Vector3(0.03, h, 0.03), x, y + h * 0.5, z, LAUB.darkened(0.1))
	kugel(0.07, x, y + h, z, col, Vector3(1, 0.7, 1), 5, 2)
	kugel(0.03, x, y + h + 0.03, z, Color("#f0d27a"), Vector3.ONE, 4, 2)


func gras(x: float, z: float, h := 0.3, col := Color("#8fa862")) -> void:
	for k in 3:
		var w := TAU * k / 3.0 + x
		keil(Vector3(0.11, h * (0.8 + 0.2 * k), 0.03), x + cos(w) * 0.06, h * (0.4 + 0.1 * k), z + sin(w) * 0.06, col.darkened(0.06 * k), Vector3(0, w, 0.25 * (k - 1)))


## Runder Busch aus zwei Kugeln.
func busch(x: float, z: float, r: float, col: Color, y := 0.0) -> void:
	kugel(r, x, y + r * 0.7, z, col, Vector3(1, 0.8, 1), 6, 3)
	kugel(r * 0.62, x + r * 0.5, y + r * 0.95, z + r * 0.2, col.lightened(0.07), Vector3(1, 0.85, 1), 5, 3)


## Balken von a nach b (freie Punkte), z. B. Geländer, Seil, Strebe.
func balken(a: Vector3, e: Vector3, dicke: float, col: Color) -> void:
	var d := e - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var hilf := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD
	var x := hilf.cross(y).normalized()
	var basis := Basis(x, y, x.cross(y)).scaled_local(Vector3(dicke, l, dicke))
	_put("k", Transform3D(basis, (a + e) * 0.5), col)
