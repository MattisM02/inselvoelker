extends Control
## Ereignis-Band (Mattis 18.12.: „keine Box mehr, sondern ein Design wie ein poliertes Indie-Game“):
## ein Stoffband im Low-Poly-Stil (zwei Facetten, Schwalbenschwanz-Enden mit Falte, Ziernaht) mit rundem
## Medaillon (Wappen oder Symbol) am linken Ende, großer Titelschrift und darunter einer schmalen Holzleiste
## mit dem Kurztext. Darüber optional eine kleine Zeile (kicker, z. B. „Anna spielt aus“) und links ein Bild
## (picture, z. B. die ausgespielte Karte). Keine schwarzen Konturen: Tiefe nur durch Facetten und weiche braune
## Schatten (docs/stil.md).
## Bewegung: Band entrollt sich mit leichtem Überschwingen, Medaillon ploppt auf, ein Glanz läuft darüber,
## kleine Funken stieben; zum Schluss blendet es aus und hebt sich leicht. „Weniger Bewegung“: nur Ein-/Ausblenden.
## Zeitsteuerung durch den Besitzer: play(hold, t_in, t_out), dann jedes Bild step(delta) (false = fertig, dann
## unsichtbar). place_center(punkt) setzt die Mitte. Variante small: einzeilig (Meldungen, Hinweise).

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const GROUP := &"event_ribbons"
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

## Bandhöhe und Leistenhöhe (Bildpunkte bei 720 Zeilen), groß bzw. klein.
const BAND_H := 60.0
const BAND_H_SMALL := 42.0
const PLANK_H := 32.0
const TAIL := 34.0
const MAX_W := 860.0
const MIN_W := 300.0
## Zeit, in der sich das Band entrollt (läuft unabhängig von t_in weiter, nur Optik).
const UNFURL := 0.42
const GLINT_AT := 0.32
const GLINT_SECONDS := 0.55
const SPARKS := 14

## Titel (im Band) und Kurztext (Holzleiste; in der kleinen Variante leer). text heißt wie bei Label,
## damit Aufrufer und Tests wie bisher lesen können.
var title := "":
	set(v):
		title = v
		_layout()
var text := "":
	set(v):
		text = v
		_layout()
var kicker := "":
	set(v):
		kicker = v
		_layout()
## Grundfarbe des Stoffs (Volks- oder Ereignisfarbe); helle Farben werden zum Lesen abgedunkelt.
var accent := UITheme.GOLD
var emblem: Texture2D = null
var emblem_symbol := ""
var picture: Control = null
var small := false:
	set(v):
		small = v
		_layout()
## Ohne Medaillon: Titel genau in der Mitte des Bands.
var centered := false:
	set(v):
		centered = v
		_layout()
var reduced := false
## Breitestes Band ohne die Enden; der Archipel setzt es auf die Lücke zwischen Waren und Protokoll.
var max_w := MAX_W

var _t := -1.0
var _in := 0.2
var _hold := 2.0
var _out := 0.2
var _open := 1.0
var _pop := 1.0
var _glint := -1.0
var _rise := 0.0
var _sparks: Array = []
## Zustand beim letzten Zeichnen (_redraw_if_moved); leer = beim nächsten Mal sicher zeichnen.
var _drawn_key: Array = []
var _title_l: Label
var _text_l: Label
var _kick_l: Label
var _band := Rect2()
var _plank := Rect2()
var _title_fs := UITheme.FS_DISPLAY
var _sym: Control = null
var _kick_rect := Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Alle Bänder in einer Gruppe: Die Erfolgsmeldung wartet, solange oben schon eins läuft (achievement_toast.gd).
	add_to_group(GROUP)
	_kick_l = _label(UITheme.font_bold(), UITheme.fs(UITheme.FS_SMALL), UITheme.PARCHMENT)
	_title_l = _label(UITheme.font_title(), UITheme.fs(UITheme.FS_DISPLAY), UITheme.PARCHMENT)
	_text_l = _label(UITheme.font_body(), UITheme.fs(UITheme.FS_BODY), UITheme.PARCHMENT)


func _label(font: Font, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	# Weicher brauner Schlagschatten statt Kontur.
	l.add_theme_color_override("font_shadow_color", Color(UITheme.WOOD_DARK, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("outline_size", 0)
	add_child(l)
	return l


## Text im Band: der Titel; in der kleinen Variante ohne Titel der Text (eine Zeile).
func band_text() -> String:
	return text if small and title == "" else title


## Stofffarbe: Akzent gedämpft; sehr helle Akzente (Handelsliga-Elfenbein) dunkler, damit Pergament-Schrift lesbar bleibt.
func cloth() -> Color:
	var c := accent
	if c.get_luminance() > 0.55:
		# Helles Elfenbein (Handelsliga) wird zu warmem Messingstoff, sonst wäre es graubraun und die Schrift blass.
		return UITheme.BRASS.darkened(0.32)
	return c.lerp(UITheme.WOOD, 0.28)


func _text_w(l: Label, s: String) -> float:
	var f: Font = l.get_theme_font("font")
	return f.get_string_size(tr(s), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


## Größen und Lage aller Teile aus Titel, Text und Variante.
func _layout() -> void:
	if _title_l == null:
		return
	var band_h := BAND_H_SMALL if small else BAND_H
	var emb_r := band_h * (0.56 if small else 0.62)
	var has_emb := emblem != null or emblem_symbol != ""
	# Titel einpassen: Schrift wird kleiner, bis er ins breiteste Band passt.
	_title_fs = UITheme.fs(UITheme.FS_BODY if small else UITheme.FS_DISPLAY)
	_title_l.add_theme_font_size_override("font_size", _title_fs)
	var pad := 30.0 + (emb_r * 1.6 if has_emb else 0.0)
	var band_str := band_text()
	var tw := _text_w(_title_l, band_str)
	var least := UITheme.fs(UITheme.FS_SMALL) if max_w >= MAX_W else UITheme.MIN_FONT
	while tw + pad + 30.0 > max_w and _title_fs > least:
		_title_fs -= 1
		_title_l.add_theme_font_size_override("font_size", _title_fs)
		tw = _text_w(_title_l, band_str)
	var w := clampf(tw + pad + 30.0, MIN_W * (0.8 if small else 1.0), max_w)
	var show_text := text != "" and not small
	var xw := _text_w(_text_l, text) + 56.0 if show_text else 0.0
	w = clampf(maxf(w, xw + 40.0), MIN_W, max_w) if show_text else w
	# Ohne Kurztext trägt die Kopfzeile die Breite mit, sonst ragt sie bei kurzen Titeln über das Band hinaus.
	if not show_text and kicker != "":
		w = minf(maxf(w, _text_w(_kick_l, kicker) + 50.0), max_w)
	var kick_h := 24.0 if kicker != "" else 0.0
	var top := kick_h + (emb_r - band_h * 0.5 if has_emb else 0.0) + 4.0
	var pic_w := 0.0
	if picture != null:
		pic_w = picture.custom_minimum_size.x * 0.75
	_band = Rect2(TAIL + pic_w, top, w, band_h)
	_plank = Rect2()
	if show_text:
		var pw := minf(xw, w - 24.0)
		_plank = Rect2(_band.position.x + (w - pw) * 0.5, _band.end.y - 2.0, pw, PLANK_H)
	var bottom := maxf(_band.end.y + (emb_r - band_h * 0.5 if has_emb else 0.0), _plank.end.y) + 8.0
	if picture != null:
		bottom = maxf(bottom, picture.custom_minimum_size.y + 8.0)
	size = Vector2(_band.end.x + TAIL, bottom)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	var title_x := _band.position.x + (emb_r * 1.6 if has_emb else 0.0)
	_title_l.text = band_str
	# Kleine Meldungen in der Textschrift (lange Sätze), Titel in der Zierschrift.
	_title_l.add_theme_font_override("font", UITheme.font_bold() if small else UITheme.font_title())
	_title_l.position = Vector2(title_x, _band.position.y)
	_title_l.size = Vector2(_band.end.x - title_x - (0.0 if centered else 12.0), band_h - 4.0)
	_text_l.text = text
	_text_l.visible = show_text
	_text_l.position = _plank.position + Vector2(8, 0)
	_text_l.size = _plank.size - Vector2(16, 2)
	_text_l.clip_text = true
	_text_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_kick_l.text = kicker
	_kick_l.visible = kicker != ""
	_kick_l.position = Vector2(_band.position.x, 0)
	_kick_l.size = Vector2(_band.size.x, kick_h)
	var kw := minf(_text_w(_kick_l, kicker) + 30.0, _band.size.x - 20.0) if kicker != "" else 0.0
	_kick_rect = Rect2(_band.get_center().x - kw * 0.5, 1.0, kw, kick_h + 6.0)
	if _sym != null and (emblem_symbol == "" or _sym.symbol != emblem_symbol):
		remove_child(_sym)
		_sym.queue_free()
		_sym = null
	if emblem_symbol != "" and emblem == null and _sym == null:
		var ir := band_h * (0.56 if small else 0.62) * 0.62
		_sym = SymbolIcon.make(emblem_symbol, ir * 2.0)
		_sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sym)
	if picture != null:
		if picture.get_parent() != self:
			if picture.get_parent() != null:
				picture.get_parent().remove_child(picture)
			add_child(picture)
			move_child(picture, 0)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size = picture.custom_minimum_size
		picture.position = Vector2(4, (size.y - picture.size.y) * 0.5)
		picture.pivot_offset = picture.size * 0.5
		picture.rotation = -0.07
	_drawn_key = []
	queue_redraw()


## Mittelpunkt setzen (Bildschirm-/Elternkoordinaten), dabei im Rahmen bleiben.
func place_center(at: Vector2, bounds := Vector2.ZERO) -> void:
	var p := at - size * 0.5
	if bounds != Vector2.ZERO:
		p = p.clamp(Vector2.ZERO, (bounds - size).max(Vector2.ZERO))
	position = p


func playing() -> bool:
	return _t >= 0.0


func play(hold := 2.0, t_in := 0.2, t_out := 0.2) -> void:
	_layout()
	_hold = hold
	_in = maxf(t_in, 0.01)
	_out = maxf(t_out, 0.01)
	_t = 0.0
	_sparks.clear()
	_drawn_key = []
	visible = true
	_pose()


func stop() -> void:
	_t = -1.0
	visible = false


## Zeit voranstellen; false, sobald das Band ausgeblendet ist.
func step(delta: float) -> bool:
	if _t < 0.0:
		return false
	_t += delta
	if _t >= _in + _hold + _out:
		stop()
		return false
	for s in _sparks:
		s.age += delta
		s.pos += s.vel * delta
		s.vel *= 0.92
		s.vel.y += 40.0 * delta
	_pose()
	return true


func _pose() -> void:
	var t := _t
	var end_hold := _in + _hold
	if t < end_hold:
		modulate.a = minf(1.0, t / _in) if t < _in else 1.0
		_rise = 0.0
	else:
		var k := (t - end_hold) / _out
		modulate.a = 1.0 - k
		_rise = -12.0 * k if not reduced else 0.0
	if reduced:
		_open = 1.0
		_pop = 1.0
		_glint = -1.0
		_set_label_alpha(1.0)
		_redraw_if_moved()
		return
	var u := clampf(t / UNFURL, 0.0, 1.0)
	_open = _back_out(u)
	_pop = _back_out(clampf((t - 0.08) / 0.34, 0.0, 1.0), 2.6)
	_glint = (t - GLINT_AT) / GLINT_SECONDS if t >= GLINT_AT and t < GLINT_AT + GLINT_SECONDS else -1.0
	_set_label_alpha(clampf((u - 0.45) / 0.4, 0.0, 1.0))
	if _sparks.is_empty() and u >= 0.55:
		_burst()
	_redraw_if_moved()


## Neu zeichnen nur, wenn sich Form, Glanz oder Funken ändern. Steht das Band still, ändert sich nur die
## Deckkraft (modulate), dafür muss nichts neu gezeichnet werden.
func _redraw_if_moved() -> void:
	var live := false
	for s in _sparks:
		if s.age < s.life:
			live = true
			break
	var key := [_open, _pop, _glint, _rise, _band, _plank, _kick_rect]
	if live or key != _drawn_key:
		_drawn_key = key
		queue_redraw()


func _set_label_alpha(a: float) -> void:
	for l in [_title_l, _text_l, _kick_l]:
		l.modulate.a = a
	_title_l.position = Vector2(_title_l.position.x, _band.position.y + _rise)
	_text_l.position = Vector2(_text_l.position.x, _plank.position.y + _rise)
	_kick_l.position = Vector2(_kick_l.position.x, _rise)
	if _sym != null:
		var ir := _band.size.y * (0.56 if small else 0.62) * 0.62
		_sym.size = Vector2(ir, ir) * 2.0
		_sym.pivot_offset = _sym.size * 0.5
		_sym.position = _emblem_center() - _sym.size * 0.5
		_sym.scale = Vector2.ONE * maxf(_pop, 0.01)


static func _back_out(x: float, s := 1.7) -> float:
	var y := x - 1.0
	return 1.0 + y * y * ((s + 1.0) * y + s)


## Funken vom Medaillon bzw. von der Bandmitte aus.
func _burst() -> void:
	var origin := _emblem_center() if _has_emblem() else _band.get_center()
	for i in SPARKS:
		var a := TAU * float(i) / SPARKS + randf_range(-0.2, 0.2)
		var sp := randf_range(70.0, 170.0)
		_sparks.append({"pos": origin + Vector2(cos(a), sin(a)) * 8.0, "vel": Vector2(cos(a), sin(a) * 0.6) * sp,
			"age": 0.0, "life": randf_range(0.45, 0.8), "r": randf_range(2.0, 3.6),
			"col": UITheme.LANTERN if i % 3 == 0 else UITheme.GOLD})


func _has_emblem() -> bool:
	return emblem != null or emblem_symbol != ""


func _emblem_center() -> Vector2:
	return Vector2(_band.position.x + _band.size.y * 0.42, _band.get_center().y + _rise)


func _draw() -> void:
	if _band.size.x <= 0.0:
		return
	var cloth_c := cloth()
	var c := _band.get_center() + Vector2(0, _rise)
	# Entrollen: alles Bandförmige um die Mitte in x gestaucht.
	draw_set_transform(c, 0.0, Vector2(maxf(_open, 0.02), 1.0))
	var b := Rect2(_band.position - _band.get_center(), _band.size)
	var x0 := b.position.x
	var x1 := b.end.x
	var y0 := b.position.y
	var y1 := b.end.y
	var h := b.size.y
	var drop := h * 0.2
	# Weicher Schatten (braun, nie schwarz).
	var shadow := Color(UITheme.WOOD_DARK, 0.32)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - TAIL + 6, y0 + drop + 7), Vector2(x1 + TAIL - 6, y0 + drop + 7),
		Vector2(x1 + TAIL - 6, y1 + drop + 7), Vector2(x0 - TAIL + 6, y1 + drop + 7)]), shadow)
	# Schwalbenschwanz-Enden hinter dem Band, eine Stufe tiefer, mit Falte.
	var tail_c := cloth_c.darkened(0.3)
	var fold_c := cloth_c.darkened(0.55)
	for side in [-1.0, 1.0]:
		var e: float = x0 if side < 0.0 else x1
		var inner: float = e - side * 18.0
		var outer: float = e + side * TAIL
		draw_colored_polygon(PackedVector2Array([Vector2(inner, y0 + drop), Vector2(outer, y0 + drop),
			Vector2(outer - side * 13.0, y0 + drop + h * 0.5), Vector2(outer, y1 + drop), Vector2(inner, y1 + drop)]), tail_c)
		# Untere Facette des Endes etwas dunkler (Low-Poly).
		draw_colored_polygon(PackedVector2Array([Vector2(inner, y0 + drop + h * 0.55), Vector2(outer - side * 13.0, y0 + drop + h * 0.5),
			Vector2(outer, y1 + drop), Vector2(inner, y1 + drop)]), tail_c.darkened(0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(e, y1), Vector2(e - side * 18.0, y1), Vector2(e - side * 18.0, y1 + drop)]), fold_c)
	# Band: obere Facette heller, untere Grundton, schräge Trennlinie.
	draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + h * 0.44), Vector2(x0, y0 + h * 0.56)]),
		cloth_c.lightened(0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(x0, y0 + h * 0.56), Vector2(x1, y0 + h * 0.44), Vector2(x1, y1), Vector2(x0, y1)]), cloth_c)
	# Messingkanten oben und unten, dazu eine Ziernaht aus Pergament-Stichen.
	var brass := UITheme.BRASS.lerp(cloth_c, 0.25)
	draw_rect(Rect2(x0, y0, x1 - x0, 3.0), brass)
	draw_rect(Rect2(x0, y1 - 3.0, x1 - x0, 3.0), brass.darkened(0.2))
	var stitch := Color(UITheme.PARCHMENT, 0.32)
	for yy in [y0 + 7.0, y1 - 7.0]:
		var x := x0 + 8.0
		while x < x1 - 12.0:
			draw_line(Vector2(x, yy), Vector2(x + 6.0, yy), stitch, 1.2)
			x += 11.0
	# Glanz: heller Streifen läuft einmal über das Band (nur innerhalb des Bands).
	if _glint >= 0.0:
		var gx := lerpf(x0 - 60.0, x1 + 60.0, _glint)
		var gw := 38.0
		var sk := h * 0.5
		var l := clampf(gx - gw, x0, x1)
		var r := clampf(gx, x0, x1)
		var lb := clampf(gx - gw - sk, x0, x1)
		var rb := clampf(gx - sk, x0, x1)
		if r - l > 1.0 or rb - lb > 1.0:
			draw_colored_polygon(PackedVector2Array([Vector2(l, y0 + 3), Vector2(r, y0 + 3), Vector2(rb, y1 - 3), Vector2(lb, y1 - 3)]),
				Color(UITheme.LANTERN, 0.22 * sin(_glint * PI)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Kleines Holzschild hinter der Kopfzeile (kicker), damit sie auf jedem Untergrund lesbar ist.
	if _kick_rect.size.x > 0.0 and _open > 0.6:
		var q := Rect2(_kick_rect.position + Vector2(0, _rise), _kick_rect.size)
		draw_colored_polygon(PackedVector2Array([q.position + Vector2(6, 0), Vector2(q.end.x - 6, q.position.y), q.end,
			Vector2(q.position.x, q.end.y)]), UITheme.WOOD.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([q.position + Vector2(6, 0), Vector2(q.end.x - 6, q.position.y),
			Vector2(q.end.x - 3, q.position.y + q.size.y * 0.5), Vector2(q.position.x + 3, q.position.y + q.size.y * 0.5)]), UITheme.WOOD)
	# Holzleiste mit dem Kurztext (hängt unter dem Band, leicht trapezförmig).
	if _plank.size.x > 0.0 and _open > 0.6:
		var p := Rect2(_plank.position + Vector2(0, _rise), _plank.size)
		var wood := UITheme.WOOD
		draw_colored_polygon(PackedVector2Array([p.position + Vector2(0, 4), p.position + Vector2(p.size.x, 4),
			p.end + Vector2(-8, 4), Vector2(p.position.x + 8, p.end.y + 4)]), Color(UITheme.WOOD_DARK, 0.3))
		draw_colored_polygon(PackedVector2Array([p.position, p.position + Vector2(p.size.x, 0),
			p.end - Vector2(8, 0), Vector2(p.position.x + 8, p.end.y)]), wood)
		draw_colored_polygon(PackedVector2Array([p.position + Vector2(0, p.size.y * 0.5), p.position + Vector2(p.size.x, p.size.y * 0.5),
			p.end - Vector2(8, 0), Vector2(p.position.x + 8, p.end.y)]), wood.darkened(0.15))
		draw_line(p.position + Vector2(10, p.size.y - 3), p.end - Vector2(14, 3), Color(UITheme.BRASS_DARK, 0.7), 1.5)
	# Medaillon: zwölfeckig (Low-Poly), Messingring, Stoff innen, Wappen/Symbol darin; ploppt auf.
	if _has_emblem():
		var ec := _emblem_center()
		var r0 := _band.size.y * (0.56 if small else 0.62) * maxf(_pop, 0.0)
		if r0 > 1.0:
			draw_colored_polygon(_ngon(ec + Vector2(0, 4), r0 + 1.0, 12), Color(UITheme.WOOD_DARK, 0.35))
			draw_colored_polygon(_ngon(ec, r0, 12), UITheme.BRASS)
			draw_colored_polygon(_half_ngon(ec, r0, 12), UITheme.BRASS_LIGHT)
			draw_colored_polygon(_ngon(ec, r0 * 0.84, 12), cloth_c.darkened(0.25))
			var ir := r0 * 0.66
			if emblem != null:
				draw_texture_rect(emblem, Rect2(ec - Vector2(ir, ir), Vector2(ir, ir) * 2.0), false)
	# Funken: kleine vierzackige Sterne, verblassen.
	for s in _sparks:
		var k: float = s.age / s.life
		if k >= 1.0:
			continue
		var col: Color = s.col
		col.a = 1.0 - k
		var rr: float = s.r * (1.0 - 0.4 * k)
		var at: Vector2 = s.pos + Vector2(0, _rise)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -rr * 1.8), at + Vector2(rr * 0.5, 0), at + Vector2(0, rr * 1.8),
			at + Vector2(-rr * 0.5, 0)]), col)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-rr * 1.8, 0), at + Vector2(0, rr * 0.5), at + Vector2(rr * 1.8, 0),
			at + Vector2(0, -rr * 0.5)]), col)


static func _ngon(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


## Obere Hälfte als hellere Facette.
static func _half_ngon(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n / 2, n + 1):
		var a := TAU * (float(i) + 0.5) / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts
