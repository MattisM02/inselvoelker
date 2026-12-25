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

static var _paths := {}
static var _tex := {}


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


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var rs := RenderingServer
	var ci := to_canvas_item
	var at := Transform2D(0.0, rect.position)
	var o := border_width * 0.5
	if shadow_size > 0.0 and not pressed and draw_center and minf(rect.size.x, rect.size.y) >= 20.0:
		var m := 16.0
		var grow := shadow_size * 1.6
		rs.canvas_item_add_nine_patch(ci, Rect2(rect.position + shadow_offset, rect.size).grow(grow), Rect2(0, 0, 48, 48),
			_shadow_tex().get_rid(), Vector2(m, m), Vector2(m, m), RenderingServer.NINE_PATCH_STRETCH,
			RenderingServer.NINE_PATCH_STRETCH, true, shadow_color)
	if focus or glow:
		rs.canvas_item_add_nine_patch(ci, rect.grow(9.0), Rect2(0, 0, 48, 48), _glow_tex().get_rid(), Vector2(18, 18),
			Vector2(18, 18), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true,
			Color(focus_color, glow_alpha))
	var line := at * path(rect.size, corner, step, o)
	if draw_center:
		_fill(ci, rect, line)
		if emboss > 0.0:
			_emboss_lines(ci, rect)
	if border_width > 0.0 and border_color.a > 0.0:
		rs.canvas_item_add_polyline(ci, line, PackedColorArray([border_color]), border_width, true)
	if inner_gap > 0.0 and minf(rect.size.x, rect.size.y) > inner_gap * 2.0 + corner * 2.0 + 2.0:
		rs.canvas_item_add_polyline(ci, at * path(rect.size, corner, step, inner_gap), PackedColorArray([inner_color]),
			inner_width, true)
	if focus:
		rs.canvas_item_add_polyline(ci, at * path(rect.size, corner + 2.0, step, -_FOCUS_OUT),
			PackedColorArray([focus_color]), 1.6, true)
		for x in [rect.position.x - _FOCUS_OUT, rect.end.x + _FOCUS_OUT]:
			var c := Vector2(x, rect.get_center().y)
			var d := PackedVector2Array([c - Vector2(0, _DIAMOND.y), c + Vector2(_DIAMOND.x, 0), c + Vector2(0, _DIAMOND.y),
				c - Vector2(_DIAMOND.x, 0)])
			rs.canvas_item_add_polygon(ci, d, PackedColorArray([focus_color]))
			d.append(d[0])
			rs.canvas_item_add_polyline(ci, d, PackedColorArray([Color("#1b150e")]), 1.0, true)


## Fläche: Rand-Ton, darüber der Mitten-Ton mit runder Maske (ergibt den Verlauf), Korn, Druckschatten.
func _fill(ci: RID, rect: Rect2, line: PackedVector2Array) -> void:
	var rs := RenderingServer
	var n := line.size() - 1
	var pts := PackedVector2Array()
	pts.resize(n + 1)
	var uv := PackedVector2Array()
	uv.resize(n + 1)
	var uv_grain := PackedVector2Array()
	uv_grain.resize(n + 1)
	var idx := PackedInt32Array()
	idx.resize(n * 3)
	pts[0] = rect.get_center()
	uv[0] = Vector2(0.5, 0.5)
	uv_grain[0] = pts[0] / _GRAIN_PX
	for i in n:
		pts[i + 1] = line[i]
		uv[i + 1] = (line[i] - rect.position) / rect.size
		uv_grain[i + 1] = line[i] / _GRAIN_PX
		idx[i * 3] = 0
		idx[i * 3 + 1] = i + 1
		idx[i * 3 + 2] = 1 + (i + 1) % n
	var edge := _edge()
	var none_b := PackedInt32Array()
	var none_w := PackedFloat32Array()
	rs.canvas_item_add_triangle_array(ci, idx, pts, _colors(edge, n + 1))
	rs.canvas_item_add_triangle_array(ci, idx, pts, _colors(Color(bg_color, bg_color.a), n + 1), uv, none_b, none_w,
		_radial_tex().get_rid())
	if grain > 0.0:
		rs.canvas_item_add_triangle_array(ci, idx, pts, _colors(Color(1, 1, 1, grain * bg_color.a), n + 1), uv_grain,
			none_b, none_w, _grain_tex().get_rid())
	if emboss > 0.0 and not pressed:
		rs.canvas_item_add_triangle_array(ci, idx, pts, _colors(Color(1, 1, 1, emboss * bg_color.a), n + 1), uv, none_b,
			none_w, _emboss_tex().get_rid())
	if pressed:
		rs.canvas_item_add_triangle_array(ci, idx, pts, _colors(Color(0, 0, 0, 0.45), n + 1), uv, none_b, none_w,
			_press_tex().get_rid())


## Haarlinien der Prägung auf den geraden Kanten oben und unten, gleich hinter der Außenlinie: oben Licht, unten
## Schatten; gedrückt nur ein leises Licht an der Unterkante (die Fläche liegt tiefer).
func _emboss_lines(ci: RID, rect: Rect2) -> void:
	var inset := border_width + _EMBOSS_INSET
	if minf(rect.size.x, rect.size.y) < inset * 2.0 + 8.0:
		return
	var p := path(rect.size, maxf(corner - _EMBOSS_INSET, 0.0), step, inset)
	var n := p.size() - 1
	var half := n >> 1
	# Der Umriss beginnt am rechten Ende der Oberkante und läuft im Uhrzeigersinn; die Unterkante liegt in der Mitte.
	var top_a := rect.position + p[n - 1]
	var top_b := rect.position + p[0]
	var bot_a := rect.position + p[half - 1]
	var bot_b := rect.position + p[half]
	if n == 4:
		# Ohne Ecke ist der Umriss ein Rechteck ab links oben.
		top_a = rect.position + p[0]
		top_b = rect.position + p[1]
		bot_a = rect.position + p[2]
		bot_b = rect.position + p[3]
	var rs := RenderingServer
	if pressed:
		rs.canvas_item_add_line(ci, bot_a, bot_b, Color(1, 1, 1, _EMBOSS_LIGHT * 0.5 * emboss), 1.0, true)
		return
	rs.canvas_item_add_line(ci, top_a, top_b, Color(1, 1, 1, _EMBOSS_LIGHT * emboss), 1.0, true)
	rs.canvas_item_add_line(ci, bot_a, bot_b, Color(0, 0, 0, _EMBOSS_DARK * emboss), 1.0, true)


static func _colors(c: Color, n: int) -> PackedColorArray:
	var a := PackedColorArray()
	a.resize(n)
	a.fill(c)
	return a


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(12.0)


# --- Gemeinsame Texturen (einmal erzeugt) ---------------------------------------------

## Kachelgröße des Korns in Pixeln bei 720 Zeilen (Textur 256: bei 1080 Zeilen 1:1).
const _GRAIN_PX := 170.0


## Maske des Verlaufs: weiß, in der Mitte (50 % / 38 %) deckend, bis 80 % der Größe auslaufend.
static func _radial_tex() -> Texture2D:
	if not _tex.has("radial"):
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.38).length() / 0.8
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
		_tex["radial"] = ImageTexture.create_from_image(img)
	return _tex["radial"]


## Gedrückt: oben dunkel, bis 35 % der Höhe auslaufend.
static func _press_tex() -> Texture2D:
	if not _tex.has("press"):
		var img := Image.create(2, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			var a := clampf(1.0 - (y + 0.5) / 32.0 / 0.35, 0.0, 1.0)
			img.set_pixel(0, y, Color(1, 1, 1, a))
			img.set_pixel(1, y, Color(1, 1, 1, a))
		_tex["press"] = ImageTexture.create_from_image(img)
	return _tex["press"]


## Prägung: oben Licht (weiß, bis 46 % der Höhe auslaufend), unten Schatten (schwarz, ab 58 %).
static func _emboss_tex() -> Texture2D:
	if not _tex.has("emboss"):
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
		_tex["emboss"] = ImageTexture.create_from_image(img)
	return _tex["emboss"]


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


## Weicher Schatten als 9-Teile-Bild (48 × 48, Rand 16).
static func _shadow_tex() -> Texture2D:
	if not _tex.has("shadow"):
		_tex["shadow"] = _soft_box(48, 16.0, false)
	return _tex["shadow"]


## Schein um das Gewählte: nur ein weicher Ring.
static func _glow_tex() -> Texture2D:
	if not _tex.has("glow"):
		_tex["glow"] = _soft_box(48, 18.0, true)
	return _tex["glow"]


static func _soft_box(n: int, m: float, ring: bool) -> Texture2D:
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
	return ImageTexture.create_from_image(img)
