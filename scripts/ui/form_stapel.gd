extends RefCounted
## Viele kleine, geglättete Formen in einem einzigen Zeichenaufruf. Godot fasst draw_circle, draw_arc und Vielecke
## nicht zusammen: Jede Form ist ein eigener Aufruf, mit Glättung sogar zwei. Hier sammeln sie sich als Dreiecke mit
## Eckfarben (in der Reihenfolge des Aufrufs, spätere liegen oben) und gehen mit male() auf einmal hinaus.
##     var s := FormStapel.new()
##     s.kreis(mitte, 8.0, UITheme.INK)
##     s.bogen(mitte, 20.0, 0.0, TAU, 48, UITheme.BRASS, 3.0)
##     s.male(self)                      # in _draw()
## Das Sammeln läuft im Skript und ist langsamer als draw_circle: Was sich jedes Bild neu zeichnet, behält seinen
## Stapel und füllt ihn nur nach einer Änderung (siehe ability_mark.gd).

## Weicher Rand wie bei der Glättung von Godot: Breite und der Anteil, der innerhalb der Form liegt (gemessen am
## Bild von draw_circle und draw_arc).
const SAUM := 1.25
const SAUM_INNEN := 0.25
const KREIS_ECKEN := 48

var punkte := PackedVector2Array()
var farben := PackedColorArray()
var ecken := PackedInt32Array()


## Gefüllter Kreis wie draw_circle(…, true, -1, true).
func kreis(mitte: Vector2, radius: float, farbe: Color) -> void:
	if radius <= 0.0:
		return
	var form := PackedVector2Array()
	for k in KREIS_ECKEN:
		form.append(Vector2.from_angle(k * TAU / KREIS_ECKEN))
	var a := punkte.size()
	for v in form:
		_ecke(mitte + v * maxf(0.0, radius - SAUM * SAUM_INNEN), farbe)
	for v in form:
		_ecke(mitte + v * (radius + SAUM * (1.0 - SAUM_INNEN)), Color(farbe, 0.0))
	for k in range(1, KREIS_ECKEN - 1):
		ecken.append_array([a, a + k, a + k + 1])
	for k in KREIS_ECKEN:
		_viereck(a + k, a + (k + 1) % KREIS_ECKEN, a + KREIS_ECKEN + k, a + KREIS_ECKEN + (k + 1) % KREIS_ECKEN)


## Bogen wie draw_arc(…, true): teile Punkte von … bis (Bogenmaß).
func bogen(mitte: Vector2, radius: float, von: float, bis: float, teile: int, farbe: Color, breite: float) -> void:
	var innen := maxf(0.0, breite * 0.5 - SAUM * SAUM_INNEN)
	var aussen := breite * 0.5 + SAUM * (1.0 - SAUM_INNEN)
	var leer := Color(farbe, 0.0)
	var a := punkte.size()
	for k in teile:
		var v := Vector2.from_angle(lerpf(von, bis, float(k) / (teile - 1)))
		_ecke(mitte + v * maxf(0.0, radius - aussen), leer)
		_ecke(mitte + v * maxf(0.0, radius - innen), farbe)
		_ecke(mitte + v * (radius + innen), farbe)
		_ecke(mitte + v * (radius + aussen), leer)
	for k in teile - 1:
		var i := a + k * 4
		for j in 3:
			_viereck(i + j, i + j + 4, i + j + 1, i + j + 5)
	# Weicher Abschluss an beiden Enden (ein voller Kreis hat keine).
	if absf(bis - von) > TAU - 0.001:
		return
	for ende in [[von, a, -1.0], [bis, a + (teile - 1) * 4, 1.0]]:
		var weg: Vector2 = Vector2.from_angle(ende[0]).orthogonal() * -float(ende[2]) * SAUM
		var i := punkte.size()
		for j in 4:
			_ecke(punkte[int(ende[1]) + j] + weg, leer)
		for j in 3:
			_viereck(int(ende[1]) + j, i + j, int(ende[1]) + j + 1, i + j + 1)


## Vieleck, das von der Mitte aus ganz zu sehen ist (auch ein Stern).
func vieleck(mitte: Vector2, rand: PackedVector2Array, farbe: Color) -> void:
	var a := punkte.size()
	_ecke(mitte, farbe)
	for v in rand:
		_ecke(v, farbe)
	for k in rand.size():
		ecken.append_array([a, a + 1 + k, a + 1 + (k + 1) % rand.size()])


func rechteck(r: Rect2, farbe: Color) -> void:
	var a := punkte.size()
	for v in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		_ecke(v, farbe)
	_viereck(a, a + 1, a + 2, a + 3)


## Zeichnet alles Gesammelte auf ci (in dessen _draw). Der Stapel bleibt gefüllt und lässt sich wieder zeichnen.
func male(ci: CanvasItem) -> void:
	if ecken.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), ecken, punkte, farben)


func _ecke(p: Vector2, farbe: Color) -> void:
	punkte.append(p)
	farben.append(farbe)


func _viereck(a: int, b: int, c: int, d: int) -> void:
	ecken.append_array([a, b, c, b, d, c])
