extends StyleBox
## Rahmen im Stil „Kartentisch“ (DESIGN.md): dunkles Papier oder Pergament mit Verlauf und feinem Korn, eingezogene
## Ecken (Viertelkreis nach innen), Doppellinie in Gold, weicher warmer Schatten. Gezeichnet als Vektor
## (StyleBox._draw), also in jeder Größe und Auflösung scharf; StyleBoxFlat kann keine eingezogenen Ecken.
## Maße in Pixeln bei 720 Zeilen. Erzeugt wird er über die Helfer in ui_theme.gd (frame_box, button_box, kt …).
## Die Namen bg_color, border_color, shadow_* und die set_*_all-Methoden entsprechen StyleBoxFlat, damit bestehender
## Code, der eine Kopie anpasst, weiter läuft.

## Fläche in der Mitte. Setzen stellt den Rand auf „aus der Mitte gerechnet“ zurück: erst bg_color, dann bg_edge.
@export var bg_color := Color("#30261a"):
	set(v):
		bg_color = v
		bg_edge = Color(0, 0, 0, 0)
		emit_changed()
## Fläche am Rand (Deckkraft immer die von bg_color). Alpha 0: aus bg_color um edge_shade abgedunkelt.
@export var bg_edge := Color(0, 0, 0, 0)
@export var edge_shade := 0.29
## Außenlinie.
@export var border_color := Color("#b8975a"):
	set(v):
		border_color = v
		emit_changed()
@export var border_width := 1.33
## Zweite Linie innen im Abstand inner_gap (0: keine).
@export var inner_gap := 0.0
@export var inner_color := Color("#8f7340")
@export var inner_width := 0.8
## Radius der eingezogenen Ecke und Stufe davor (Karten).
@export var corner := 6.0
@export var step := 0.0
## Weicher Schatten nach unten (0: keiner).
@export var shadow_size := 4.7
@export var shadow_color := Color(0.04, 0.027, 0.012, 0.5)
@export var shadow_offset := Vector2(0, 3.3)
## Gewählt (Controller, Tastatur): zweite Außenlinie, Rauten links und rechts, Schein.
@export var focus := false
## Nur der Schein (gewählte Karte).
@export var glow := false
## Deckkraft des Scheins: gewählt kräftig, Maus darüber nur ein Hauch.
@export var glow_alpha := 0.34
## Prägung (Knöpfe, Plaketten; 0: flach): Licht von oben auf der Fläche, dunklerer Fuß, dazu eine helle Haarlinie
## unter der Oberkante und eine dunkle über der Unterkante. Gedrückt kehrt sie sich um (Licht an der Unterkante).
## Ändert weder Lage noch Größe.
@export var emboss := 0.0
@export var focus_color := Color("#ecd08f")
## Gedrückt: Schatten von oben nach innen.
@export var pressed := false
## Stärke des Papierkorns (0: keins).
@export var grain := 0.5
@export var draw_center := true
## Ohne Wirkung, nur für Code, der StyleBoxFlat erwartet.
@export var anti_aliasing := true

const _FOCUS_OUT := 4.0
## Prägung: Abstand der Haarlinien von der Außenlinie, Deckkraft von Licht und Schatten bei emboss = 1.
const _EMBOSS_INSET := 1.0
const _EMBOSS_LIGHT := 0.3
const _EMBOSS_DARK := 0.42
const _DIAMOND := Vector2(4.7, 6.0)

## Weicher Rand der Linien. Netz.linie rechnet wie die Glättung von Godot (canvas_item_add_polyline): Bis zur doppelten
## Saumbreite wird die Linie halb so breit gezeichnet und der Saum außen angesetzt; unter 1 schrumpft er mit.
const _SAUM := 1.25

static var _paths := {}
static var _tex := {}
## Fertige Netze je Aussehen und Größe (_netz): Gleiche Rahmen werden nur einmal gerechnet.
static var _netze := {}
const _NETZE_MAX := 400


## Dreiecke mit Eckfarben und Bildstellen aus dem Sammelbild (_atlas); gehen in einem Zeichenaufruf hinaus,
## spätere liegen oben.
class Netz extends RefCounted:
	var punkte := PackedVector2Array()
	var farben := PackedColorArray()
	var uv := PackedVector2Array()
	var ecken := PackedInt32Array()

	## Platz für n weitere Ecken mit gleicher Farbe und Bildstelle; gibt die erste zurück. Feld für Feld gefüllt ist das
	## im Skript viel schneller als einzelnes Anhängen.
	func platz(n: int, farbe: Color, bild: Vector2) -> int:
		var a := punkte.size()
		punkte.resize(a + n)
		var f := PackedColorArray()
		f.resize(n)
		f.fill(farbe)
		farben.append_array(f)
		var u := PackedVector2Array()
		u.resize(n)
		u.fill(bild)
		uv.append_array(u)
		return a

	func ecke(p: Vector2, farbe: Color, bild: Vector2) -> void:
		punkte.append(p)
		farben.append(farbe)
		uv.append(bild)

	func viereck(a: int, b: int, c: int, d: int) -> void:
		ecken.append_array([a, b, c, b, d, c])

	## Umriss (geschlossen, letzter Punkt = erster) um die Mitte gefüllt; das Bild feld liegt über der Größe size.
	func faecher(line: PackedVector2Array, size: Vector2, farbe: Color, feld: Rect2) -> void:
		var n := line.size() - 1
		var a := platz(n + 1, farbe, feld.get_center())
		var e := ecken.size()
		ecken.resize(e + n * 3)
		punkte[a] = size * 0.5
		var mass := feld.size / size
		for i in n:
			punkte[a + i + 1] = line[i]
			uv[a + i + 1] = feld.position + line[i] * mass
			ecken[e + i * 3] = a
			ecken[e + i * 3 + 1] = a + i + 1
			ecken[e + i * 3 + 2] = a + 1 + (i + 1) % n

	## Bild feld (48 × 48) als 9-Teile-Bild mit Rand m über rect.
	func neunteile(rect: Rect2, m: float, farbe: Color, feld: Rect2) -> void:
		var xs := _teile(rect.size.x, m, feld.size.x)
		var ys := _teile(rect.size.y, m, feld.size.y)
		for y in ys:
			for x in xs:
				var a := punkte.size()
				for k in 4:
					var e := Vector2(x[k & 1], y[k >> 1])
					ecke(rect.position + e, farbe, feld.position + Vector2(x[2 + (k & 1)], y[2 + (k >> 1)]))
				viereck(a, a + 1, a + 2, a + 3)

	## Abschnitte [von, bis, Bild von, Bild bis]; ist kein Platz für beide Ränder, geht der erste vor.
	func _teile(l: float, m: float, bild: float) -> Array:
		var rechts := maxf(m, l - m)
		var out := [[0.0, minf(m, l), 0.0, minf(m, l)]]
		if rechts > m:
			out.append([m, rechts, m, bild - m])
		if l > rechts:
			out.append([rechts, l, bild - (l - rechts), bild])
		return out

	## Geglättete Linie (höchstens 2 × _SAUM breit), geschlossen, wenn der letzte Punkt der erste ist.
	func linie(line: PackedVector2Array, farbe: Color, breite: float, weiss: Vector2) -> void:
		var n := line.size()
		var zu := n > 2 and line[0].is_equal_approx(line[n - 1])
		var halb := breite * 0.25
		var saum := _SAUM * minf(1.0, breite * 0.5)
		var leer := Color(farbe, 0.0)
		# Richtung vor und nach jedem Punkt; doppelte Punkte behalten die letzte Richtung.
		var weg := PackedVector2Array()
		weg.resize(n - 1)
		for i in n - 1:
			var d := (line[i + 1] - line[i]).normalized()
			weg[i] = d if d != Vector2.ZERO or i == 0 else weg[i - 1]
		var a := platz(n * 4, farbe, weiss)
		for i in n:
			var vor := weg[i - 1] if i > 0 else (weg[n - 2] if zu else weg[0])
			var nach := weg[i] if i < n - 1 else (weg[0] if zu else weg[n - 2])
			var q := nach.orthogonal()
			var mitte := (vor.orthogonal() + q).normalized()
			if mitte != Vector2.ZERO:
				q = mitte / maxf(mitte.dot(q), 1.0 / 3.0)  # Gehrung: auch in der Ecke gleich breit
			var p := line[i]
			var k := a + i * 4
			punkte[k] = p - q * (halb + saum)
			punkte[k + 1] = p - q * halb
			punkte[k + 2] = p + q * halb
			punkte[k + 3] = p + q * (halb + saum)
			farben[k] = leer
			farben[k + 3] = leer
		var e := ecken.size()
		ecken.resize(e + (n - 1) * 18)
		for i in n - 1:
			for k in range(a + i * 4, a + i * 4 + 3):
				ecken[e] = k
				ecken[e + 1] = k + 4
				ecken[e + 2] = k + 1
				ecken[e + 3] = k + 4
				ecken[e + 4] = k + 5
				ecken[e + 5] = k + 1
				e += 6
		if zu:
			return
		# Weicher Abschluss an beiden Enden.
		for ende in [[a, -weg[0]], [a + (n - 1) * 4, weg[n - 2]]]:
			var b: int = ende[0]
			var c := punkte.size()
			for j in 4:
				ecke(punkte[b + j] + ende[1] * saum, leer, weiss)
			for j in 3:
				viereck(b + j, c + j, b + j + 1, c + j + 1)


## Wie StyleBoxFlat: frühere Randbreiten (2 Ruhe, 3 Akzent, 4 festgelegt) werden zu feinen Linien.
func set_border_width_all(w: float) -> void:
	if w >= 2.0:
		border_width = 1.07 if w < 3.0 else (1.33 if w < 4.0 else 1.73)
	else:
		border_width = w
	emit_changed()


func set_corner_radius_all(r: float) -> void:
	corner = r


## Punkte des Umrisses (geschlossen, im Uhrzeigersinn) für Größe size, Eckradius r, Stufe s und Einzug o.
static func path(size: Vector2, r: float, s: float, o: float) -> PackedVector2Array:
	var key := "%.1f|%.1f|%.2f|%.2f|%.2f" % [size.x, size.y, r, s, o]
	if _paths.has(key):
		return _paths[key]
	if _paths.size() > 600:
		_paths.clear()
	var x0 := o
	var y0 := o
	var x1 := size.x - o
	var y1 := size.y - o
	var room := minf(x1 - x0, y1 - y0) * 0.5 - 0.5
	s = clampf(s, 0.0, maxf(room * 0.4, 0.0))
	r = clampf(r, 0.0, maxf(room - s, 0.0))
	var pts := PackedVector2Array()
	if r < 0.5:
		pts = PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0, y0)])
		_paths[key] = pts
		return pts
	var n := clampi(ceili(r * 0.9), 4, 14)
	# Je Ecke: Mittelpunkt des Bogens, Startwinkel (läuft um 90° rückwärts), Punkt davor und danach bei einer Stufe.
	var corners := [
		[Vector2(x1 - s, y0 + s), PI, Vector2(x1 - r - s, y0), Vector2(x1, y0 + s + r)],
		[Vector2(x1 - s, y1 - s), PI * 1.5, Vector2(x1, y1 - s - r), Vector2(x1 - s - r, y1)],
		[Vector2(x0 + s, y1 - s), TAU, Vector2(x0 + r + s, y1), Vector2(x0, y1 - s - r)],
		[Vector2(x0 + s, y0 + s), PI * 0.5, Vector2(x0, y0 + s + r), Vector2(x0 + s + r, y0)],
	]
	for c in corners:
		if s > 0.0:
			pts.append(c[2])
		for i in n + 1:
			var a: float = c[1] - PI * 0.5 * float(i) / float(n)
			pts.append(c[0] + Vector2(cos(a), sin(a)) * r)
		if s > 0.0:
			pts.append(c[3])
	pts.append(pts[0])
	_paths[key] = pts
	return pts


func _edge() -> Color:
	return Color(bg_edge if bg_edge.a > 0.0 else bg_color.darkened(edge_shade), bg_color.a)


## Höchstens drei Zeichenaufrufe je Rahmen: Schatten und Fläche, Korn, Prägung und Linien.
func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var key := [rect.size, bg_color, bg_edge, edge_shade, border_color, border_width, inner_gap, inner_color, inner_width,
		corner, step, shadow_size, shadow_color, shadow_offset, focus, glow, glow_alpha, emboss, focus_color, pressed,
		grain, draw_center]
	var netze: Array = _netze.get(key, [])
	if netze.is_empty():
		if _netze.size() >= _NETZE_MAX:
			_netze.clear()
		netze = [_netz_unten(rect.size), _netz_korn(rect.size), _netz_oben(rect.size)]
		_netze[key] = netze
	var at := Transform2D(0.0, rect.position)
	_male(to_canvas_item, netze[0], at, _atlas())
	# Das Korn hängt am Ort, nicht am Rahmen: Nachbarn zeigen verschiedene Stellen.
	netze[1].uv = Transform2D(0.0, Vector2.ONE / _GRAIN_PX, 0.0, rect.position / _GRAIN_PX) * netze[1].punkte
	_male(to_canvas_item, netze[1], at, _grain_tex())
	_male(to_canvas_item, netze[2], at, _atlas())


static func _male(ci: RID, netz: Netz, at: Transform2D, tex: Texture2D) -> void:
	if not netz.ecken.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci, netz.ecken, at * netz.punkte, netz.farben, netz.uv,
			PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## Schatten, Schein und Fläche: Rand-Ton, darüber der Mitten-Ton mit runder Maske (ergibt den Verlauf).
func _netz_unten(size: Vector2) -> Netz:
	var s := Netz.new()
	if shadow_size > 0.0 and not pressed and draw_center and minf(size.x, size.y) >= 20.0:
		s.neunteile(Rect2(shadow_offset, size).grow(shadow_size * 1.6), 16.0, shadow_color, _FELD.shadow)
	if focus or glow:
		s.neunteile(Rect2(Vector2.ZERO, size).grow(9.0), 18.0, Color(focus_color, glow_alpha), _FELD.glow)
	if draw_center:
		var line := path(size, corner, step, border_width * 0.5)
		s.faecher(line, size, _edge(), _FELD.weiss)
		s.faecher(line, size, bg_color, _FELD.radial)
	return _fertig(s)


func _netz_korn(size: Vector2) -> Netz:
	var s := Netz.new()
	if draw_center and grain > 0.0:
		s.faecher(path(size, corner, step, border_width * 0.5), size, Color(1, 1, 1, grain * bg_color.a), _FELD.weiss)
	return s


## Prägung oder Druckschatten, dann alle Linien.
func _netz_oben(size: Vector2) -> Netz:
	var s := Netz.new()
	var weiss: Vector2 = _FELD.weiss.get_center()
	var line := path(size, corner, step, border_width * 0.5)
	if draw_center:
		if pressed:
			s.faecher(line, size, Color(0, 0, 0, 0.45), _FELD.press)
		elif emboss > 0.0:
			s.faecher(line, size, Color(1, 1, 1, emboss * bg_color.a), _FELD.emboss)
		if emboss > 0.0:
			_emboss_lines(s, size)
	if border_width > 0.0 and border_color.a > 0.0:
		s.linie(line, border_color, border_width, weiss)
	if inner_gap > 0.0 and minf(size.x, size.y) > inner_gap * 2.0 + corner * 2.0 + 2.0:
		s.linie(path(size, corner, step, inner_gap), inner_color, inner_width, weiss)
	if focus:
		s.linie(path(size, corner + 2.0, step, -_FOCUS_OUT), focus_color, 1.6, weiss)
		for x in [-_FOCUS_OUT, size.x + _FOCUS_OUT]:
			var c := Vector2(x, size.y * 0.5)
			var d := PackedVector2Array([c - Vector2(0, _DIAMOND.y), c + Vector2(_DIAMOND.x, 0), c + Vector2(0, _DIAMOND.y),
				c - Vector2(_DIAMOND.x, 0), c - Vector2(0, _DIAMOND.y)])
			var a := s.punkte.size()
			for k in 4:
				s.ecke(d[k], focus_color, weiss)
			s.ecken.append_array([a, a + 1, a + 2, a, a + 2, a + 3])
			s.linie(d, Color("#1b150e"), 1.0, weiss)
	return _fertig(s)


## Bildstellen von Pixeln des Sammelbilds auf 0..1 bringen.
static func _fertig(s: Netz) -> Netz:
	s.uv = Transform2D(0.0, Vector2.ZERO).scaled(Vector2.ONE / Vector2(_ATLAS)) * s.uv
	return s


## Haarlinien der Prägung auf den geraden Kanten oben und unten, gleich hinter der Außenlinie: oben Licht, unten
## Schatten; gedrückt nur ein leises Licht an der Unterkante (die Fläche liegt tiefer).
func _emboss_lines(s: Netz, size: Vector2) -> void:
	var inset := border_width + _EMBOSS_INSET
	if minf(size.x, size.y) < inset * 2.0 + 8.0:
		return
	var p := path(size, maxf(corner - _EMBOSS_INSET, 0.0), step, inset)
	var n := p.size() - 1
	var half := n >> 1
	# Der Umriss beginnt am rechten Ende der Oberkante und läuft im Uhrzeigersinn; die Unterkante liegt in der Mitte.
	var top := PackedVector2Array([p[n - 1], p[0]])
	var bot := PackedVector2Array([p[half - 1], p[half]])
	if n == 4:
		# Ohne Ecke ist der Umriss ein Rechteck ab links oben.
		top = PackedVector2Array([p[0], p[1]])
		bot = PackedVector2Array([p[2], p[3]])
	var weiss: Vector2 = _FELD.weiss.get_center()
	if pressed:
		s.linie(bot, Color(1, 1, 1, _EMBOSS_LIGHT * 0.5 * emboss), 1.0, weiss)
		return
	s.linie(top, Color(1, 1, 1, _EMBOSS_LIGHT * emboss), 1.0, weiss)
	s.linie(bot, Color(0, 0, 0, _EMBOSS_DARK * emboss), 1.0, weiss)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(12.0)


# --- Gemeinsame Texturen (einmal erzeugt) ---------------------------------------------

## Kachelgröße des Korns in Pixeln bei 720 Zeilen (Textur 256: bei 1080 Zeilen 1:1).
const _GRAIN_PX := 170.0


## Sammelbild: alle kleinen Bilder nebeneinander, damit Schatten, Fläche und Linien in einen Zeichenaufruf passen.
## Jedes hat ringsum zwei Pixel seiner eigenen Randfarbe, damit beim Filtern nichts vom Nachbarn hineinläuft.
const _ATLAS := Vector2i(208, 68)
const _FELD := {
	"radial": Rect2(2, 2, 64, 64), "shadow": Rect2(70, 2, 48, 48), "glow": Rect2(122, 2, 48, 48),
	"emboss": Rect2(174, 2, 2, 64), "press": Rect2(180, 2, 2, 32), "weiss": Rect2(187, 3, 0, 0),
}


static func _atlas() -> Texture2D:
	if not _tex.has("atlas"):
		var img := Image.create(_ATLAS.x, _ATLAS.y, false, Image.FORMAT_RGBA8)
		img.fill_rect(Rect2i(184, 0, 6, 6), Color.WHITE)
		for feld in [["radial", _radial_img()], ["shadow", _soft_box(48, 16.0, false)], ["glow", _soft_box(48, 18.0, true)],
				["emboss", _emboss_img()], ["press", _press_img()]]:
			var bild: Image = feld[1]
			var ort := Vector2i(_FELD[feld[0]].position)
			for y in range(-2, bild.get_height() + 2):
				for x in range(-2, bild.get_width() + 2):
					img.set_pixel(ort.x + x, ort.y + y,
						bild.get_pixel(clampi(x, 0, bild.get_width() - 1), clampi(y, 0, bild.get_height() - 1)))
		_tex["atlas"] = ImageTexture.create_from_image(img)
	return _tex["atlas"]


## Maske des Verlaufs: weiß, in der Mitte (50 % / 38 %) deckend, bis 80 % der Größe auslaufend.
static func _radial_img() -> Image:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.38).length() / 0.8
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	return img


## Gedrückt: oben dunkel, bis 35 % der Höhe auslaufend.
static func _press_img() -> Image:
	var img := Image.create(2, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var a := clampf(1.0 - (y + 0.5) / 32.0 / 0.35, 0.0, 1.0)
		img.set_pixel(0, y, Color(1, 1, 1, a))
		img.set_pixel(1, y, Color(1, 1, 1, a))
	return img


## Prägung: oben Licht (weiß, bis 46 % der Höhe auslaufend), unten Schatten (schwarz, ab 58 %).
static func _emboss_img() -> Image:
	var n := 64
	var img := Image.create(2, n, false, Image.FORMAT_RGBA8)
	for y in n:
		var v := (y + 0.5) / n
		var c := Color(1, 1, 1, 0.0)
		if v < 0.46:
			c = Color(1, 1, 1, 0.2 * pow(1.0 - v / 0.46, 1.6))
		elif v > 0.58:
			c = Color(0, 0, 0, 0.3 * pow((v - 0.58) / 0.42, 1.4))
		img.set_pixel(0, y, c)
		img.set_pixel(1, y, c)
	return img


## Papierkorn: feine dunkle Körner und wenige große Flecken, nahtlos kachelbar.
static func _grain_tex() -> Texture2D:
	if not _tex.has("grain"):
		var n := 256
		var fine := FastNoiseLite.new()
		fine.seed = 7
		fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fine.frequency = 0.45
		var blot := FastNoiseLite.new()
		blot.seed = 3
		blot.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		blot.frequency = 0.012
		blot.fractal_octaves = 3
		var a := fine.get_seamless_image(n, n, false, false, 0.2, false)
		var b := blot.get_seamless_image(n, n, false, false, 0.2, false)
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var f := clampf(0.55 * a.get_pixel(x, y).r - 0.2, 0.0, 1.0)
				var g := clampf(0.9 * b.get_pixel(x, y).r - 0.33, 0.0, 1.0)
				img.set_pixel(x, y, Color(0, 0, 0, clampf(f + g * 0.6, 0.0, 1.0) * 0.55))
		var ct := CanvasTexture.new()
		ct.diffuse_texture = ImageTexture.create_from_image(img)
		ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_tex["grain"] = ct
	return _tex["grain"]


static func grain_texture() -> Texture2D:
	return _grain_tex()


## Weicher Schatten (ring = false) oder nur ein weicher Ring als Schein, als 9-Teile-Bild (n × n, Rand m).
static func _soft_box(n: int, m: float, ring: bool) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := n * 0.5
	for y in n:
		for x in n:
			var q := Vector2(absf(x + 0.5 - half), absf(y + 0.5 - half)) - Vector2(half - m, half - m)
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0)
			var a: float
			if ring:
				a = clampf(1.0 - absf(d - m * 0.5) / (m * 0.5), 0.0, 1.0)
			else:
				a = clampf(1.0 - d / m, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return img
