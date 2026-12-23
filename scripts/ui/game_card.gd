extends Control
## Spielkarte als Bild statt Text: Rückseite (Kartenzahl eines Spielers), Rohstoffkarte (Symbol + Zahl) oder
## Entwicklungskarte (Bild + Anzahl). Bilder: Low-Poly-Karten aus assets/cards/ (tools/make_cards.py); Zahlen,
## Auswahl und „neu“ zeichnet der Code darüber. Fehlt ein Bild, zeichnet der Code die Karte wie früher selbst.
## face = "back" | "res" | "dev".

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Res = preload("res://scripts/core/res.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const LateLoad = preload("res://scripts/core/late_load.gd")

var face := "back"
## Volksfarbe (Rückseite) bzw. wird aus dem Rohstoff genommen.
var color := UITheme.BRASS
var res := 0
var dev_type := ""
## Zahl auf der Karte (Rückseite: Kartenzahl, Rohstoff: Anzahl, Entwicklung: Anzahl ab 2).
var count := 0
## Keine Karte dieser Art / gesperrt: blass.
var dim := false
## Gewählt (Dialoge): Goldrand, leicht angehoben.
var selected := false
## Text statt der Zahl auf Rohstoffkarten (z. B. "4:1"); leer = Zahl. "-" = gar nichts (nur Symbol).
var caption := ""
## Neu gekaufte Entwicklungskarte (erst nächsten Zug spielbar): kleiner Stern-Hinweis.
var fresh := false

const CARD_DIR := "res://assets/cards/"
static var _tex := {}


## Kartenbild (res_wood, dev_guard, back …) oder null.
static func texture(key: String) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = LateLoad.fetch(CARD_DIR + key + ".webp") as Texture2D  # vorgeladen (warm_up) oder jetzt
	return _tex[key]


## Alle Kartenbilder im Hintergrund laden (Hauptmenü, über die Warteschlange in late_load.gd), damit die erste
## Karte, Münze oder Ertragstafel in der Partie nicht 10–17 ms auf das Entpacken wartet.
static func warm_up() -> void:
	var paths: Array = []
	for f in ResourceLoader.list_directory(CARD_DIR):
		if f.ends_with(".webp") and not _tex.has(f.get_basename()):
			paths.append(CARD_DIR + f)
	LateLoad.want(paths)


static func res_texture(r: int) -> Texture2D:
	return texture("res_" + Res.KEYS[r])


## Münzbild: Symbol im Ring der Rohstoffkarte (coin_wood …).
static func coin_texture(r: int) -> Texture2D:
	return texture("coin_" + Res.KEYS[r])


## Rohstoffkarte des Kartentischs in rect: Pergamentkarte mit eingezogenen Ecken und der gestochenen Münze.
## off: ausgegraut (nichts davon da, gesperrt); focused: gewählt (zweite Linie in Goldlicht, Rauten).
static func draw_res_card(ci: CanvasItem, rect: Rect2, r: int, off := false, focused := false, alpha := 1.0) -> void:
	var box: StyleBox = UITheme.kt("karteperg").duplicate()
	box.shadow_size = 2.0
	box.shadow_offset = Vector2(0, 1.5)
	if focused:
		box.border_color = UITheme.GOLD_LIGHT
		box.focus = true
	if off:
		box.bg_color = UITheme.ASH
		box.border_color = UITheme.BRASS_DARK
		box.inner_color = Color(UITheme.BRASS_DARK, 0.6)
	if alpha < 1.0:
		# Ein- und Ausblenden (Flug beim Stehlen): alle Farben des Rahmens mit derselben Deckkraft.
		var edge: Color = box.bg_edge  # bg_color setzt den Rand zurück: merken und wieder setzen
		box.bg_color = Color(box.bg_color, box.bg_color.a * alpha)
		box.bg_edge = edge
		box.border_color.a *= alpha
		box.inner_color.a *= alpha
		box.shadow_color.a *= alpha
	ci.draw_style_box(box, rect)
	var side := minf(rect.size.x * 0.74, rect.size.y * 0.56)
	ci.draw_texture_rect(Res.icon(r), Rect2(Vector2(rect.get_center().x - side * 0.5, rect.position.y + rect.size.y * 0.42 - side * 0.5), Vector2(side, side)), false,
		Color(1, 1, 1, (UITheme.COIN_EMPTY_ALPHA if off else 1.0) * alpha))


## Symbol eines Guts: Rohstoffe (0–4) und Waren des Archipels (ab 5), Waren aus ihrer zentralen Zeichenfunktion.
static func draw_good(ci: CanvasItem, rect: Rect2, good: int, faded := false) -> void:
	if good < Res.COUNT:
		ci.draw_texture_rect(Res.icon(good), rect, false, Color(1, 1, 1, 0.35) if faded else Color.WHITE)
	else:
		load("res://scripts/archipel/a_hud.gd").draw_good(ci, rect, good, faded)


## Warenkarte: Pergament mit Namen und Symbol (für Waren gibt es keine Kartenbilder).
static func draw_ware(ci: CanvasItem, rect: Rect2, good: int, title: String, tint := Color.WHITE) -> void:
	# Kartentisch: Pergamentkarte mit eingezogenen Ecken wie die Rohstoffkarte.
	var b: StyleBox = UITheme.kt("karteperg").duplicate()
	b.shadow_size = 0.0
	var edge: Color = b.bg_edge  # bg_color setzt den Rand zurück: merken und wieder setzen
	b.bg_color = b.bg_color * tint
	if edge.a > 0.0:
		b.bg_edge = edge * tint
	b.border_color = b.border_color * tint
	b.inner_color = b.inner_color * tint
	ci.draw_style_box(b, rect)
	var f := UITheme.font_bold()
	var word := ci.tr(title)
	var fs := UITheme.FS_SMALL
	var room := rect.size.x - 6
	while fs > UITheme.MIN_FONT and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	# Passt das Wort auch in der kleinsten Schrift nicht („Quader“, „Bretter“), wird es leicht schmaler gesetzt statt
	# abgeschnitten.
	var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var squeeze := minf(1.0, room / maxf(w, 1.0))
	var mid := rect.position.x + rect.size.x * 0.5
	# Grundlinie aus der Oberlänge der Schrift: Das Wort steht ganz innerhalb der Karte, nicht auf dem Rand.
	var base := rect.position.y + 3.0 + f.get_ascent(fs)
	ci.draw_set_transform(Vector2(mid * (1.0 - squeeze), 0), 0.0, Vector2(squeeze, 1.0))
	ci.draw_string(f, Vector2(mid - w * 0.5, base), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UITheme.INK, tint.a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var s := minf(rect.size.x * 0.8, rect.end.y - base - 4.0)
	draw_good(ci, Rect2(Vector2(mid - s * 0.5, base + 2.0), Vector2(s, s)), good, tint.a < 1.0)


static func back(col: Color, n: int, px := Vector2(30, 40)) -> Control:
	var c = load("res://scripts/ui/game_card.gd").new()
	c.face = "back"
	c.color = col
	c.count = n
	c.custom_minimum_size = px
	return c


static func res_card(r: int, n: int, px := Vector2(48, 66)) -> Control:
	var c = load("res://scripts/ui/game_card.gd").new()
	c.face = "res"
	c.res = r
	c.count = n
	c.dim = n == 0
	c.custom_minimum_size = px
	return c


static func dev_card(t: String, n: int, is_new := false, px := Vector2(40, 56)) -> Control:
	var c = load("res://scripts/ui/game_card.gd").new()
	c.face = "dev"
	c.dev_type = t
	c.count = n
	c.fresh = is_new
	c.custom_minimum_size = px
	return c


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Bilder sind 240x332 mit Mipmaps: klein (40x56) ohne Flimmern.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if selected:
		rect.position.y -= 4
	var rad := int(clampf(size.x * 0.14, 3, 8))
	if face == "res" and res < Res.COUNT:
		# Kartentisch: Rohstoffkarte als Pergamentkarte mit der gestochenen Münze; Rahmen und Schatten zeichnet KtBox.
		_draw_res(rect, rad)
		return
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.35)
	shadow.set_corner_radius_all(rad)
	draw_style_box(shadow, Rect2(rect.position + Vector2(1, 2), rect.size))
	match face:
		"res":
			_draw_res(rect, rad)
		"dev":
			_draw_dev(rect, rad)
		_:
			_draw_back(rect, rad)
	if selected:
		var sel := StyleBoxFlat.new()
		sel.draw_center = false
		sel.border_color = UITheme.GOLD
		sel.set_border_width_all(3)
		sel.set_corner_radius_all(rad + 2)
		sel.expand_margin_left = 2
		sel.expand_margin_right = 2
		sel.expand_margin_top = 2
		sel.expand_margin_bottom = 2
		sel.anti_aliasing = true
		draw_style_box(sel, rect)


func _box(fill: Color, border: Color, rad: int, bw := 2) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(bw)
	b.set_corner_radius_all(rad)
	b.anti_aliasing = true
	return b


## Rückseite: Holz mit Rahmen in Volksfarbe, Rautenmuster, in der Mitte die Kartenzahl auf Pergament.
func _draw_back(rect: Rect2, rad: int) -> void:
	var tex := texture("back")
	if tex != null:
		draw_texture_rect(tex, rect, false)
		# Rahmen in Volksfarbe: wessen Karten das sind (Spielertafel).
		if color != UITheme.BRASS:
			draw_style_box(_box(Color(0, 0, 0, 0), Color(color, 0.95), rad, maxi(2, int(rect.size.x / 14.0))), rect)
		if count >= 0:
			_draw_number(rect.get_center(), count, minf(rect.size.x * 0.62, 22.0), true)
		return
	draw_style_box(_box(UITheme.WOOD.lerp(color, 0.28), UITheme.BRASS, rad), rect)
	var inner := rect.grow(-3.5)
	draw_style_box(_box(Color(0, 0, 0, 0), Color(color, 0.95), maxi(rad - 2, 2), 2), inner)
	# Rautenmuster (Insel-Motiv): kleine Rauten im Raster.
	var step := maxf(6.0, rect.size.x / 4.0)
	var y := inner.position.y + step * 0.5
	var row := 0
	while y < inner.end.y - 2:
		var x := inner.position.x + step * (0.5 if row % 2 == 0 else 1.0)
		while x < inner.end.x - 2:
			var d := step * 0.22
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y), Vector2(x, y + d), Vector2(x - d, y)]), Color(color.lightened(0.2), 0.35))
			x += step
		y += step * 0.7
		row += 1
	_draw_number(rect.get_center(), count, minf(rect.size.x * 0.62, 22.0), true)


## Rohstoffkarte: Pergament, oben Band in Rohstofffarbe mit Symbol, unten groß die Anzahl.
func _draw_res(rect: Rect2, rad: int) -> void:
	if res >= Res.COUNT:
		draw_ware(self, rect, res, load("res://scripts/archipel/a_game.gd").NAMES[res], Color(1, 1, 1, 0.5) if dim else Color.WHITE)
		_draw_tag(Vector2(rect.get_center().x, rect.end.y - rect.size.y * 0.1), str(count), rect.size.y * 0.22, dim)
		return
	var tex := Res.icon(res)
	if tex != null:
		var box: StyleBox = UITheme.kt("karteperg").duplicate()
		box.shadow_size = 2.0
		box.shadow_offset = Vector2(0, 1.5)
		if selected:
			box.border_color = UITheme.GOLD_LIGHT
			box.focus = true
		if dim:
			box.bg_color = UITheme.ASH
			box.border_color = UITheme.BRASS_DARK
			box.inner_color = Color(UITheme.BRASS_DARK, 0.6)
		draw_style_box(box, rect)
		# Münze oben mittig; darunter bleibt Platz für die Zahl.
		var side := minf(rect.size.x * 0.74, rect.size.y * 0.56)
		var cy := rect.position.y + (rect.size.y * 0.5 if caption == "-" else rect.size.y * 0.1 + side * 0.5)
		draw_texture_rect(tex, Rect2(Vector2(rect.get_center().x - side * 0.5, cy - side * 0.5), Vector2(side, side)), false,
			Color(1, 1, 1, UITheme.COIN_EMPTY_ALPHA) if dim else Color.WHITE)
		if caption == "-":
			return
		# Zahl (oder „4:1“) unten auf einer Plakette, unter dem Ring.
		_draw_tag(Vector2(rect.get_center().x, rect.end.y - rect.size.y * 0.13), str(count) if caption == "" else caption,
			rect.size.y * 0.24, dim)
		return
	var col: Color = Res.COLORS[res]
	var a := 0.55 if dim else 1.0
	draw_style_box(_box(Color(UITheme.PARCHMENT.lerp(col, 0.12), a) if not dim else UITheme.WOOD.lerp(UITheme.WOOD_LIGHT, 0.5), UITheme.BRASS if not dim else UITheme.BRASS_DARK, rad), rect)
	var band := Rect2(rect.position + Vector2(3, 3), Vector2(rect.size.x - 6, rect.size.y * 0.58))
	var bb := _box(col.darkened(0.15) if not dim else col.darkened(0.6), Color(0, 0, 0, 0), maxi(rad - 2, 2), 0)
	draw_style_box(bb, band)
	var ic := minf(band.size.x, band.size.y) * 0.86
	draw_texture_rect(Res.icon(res), Rect2(band.get_center() - Vector2(ic, ic) * 0.5, Vector2(ic, ic)), false, Color(1, 1, 1, a))
	if caption == "-":
		return
	var txt := str(count) if caption == "" else tr(caption)
	var fs := int(rect.size.y * (0.32 if txt.length() <= 2 else 0.24))
	var f := UITheme.font_bold()
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := band.end.y + (rect.end.y - band.end.y) * 0.5 + fs * 0.36
	draw_string(f, Vector2(rect.get_center().x - tw * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		UITheme.INK if not dim else UITheme.PARCHMENT_DIM)


## Entwicklungskarte: Pergamentfläche mit Messingrahmen, mittig das Bild, Anzahl als Plakette oben rechts.
func _draw_dev(rect: Rect2, rad: int) -> void:
	var tex := texture("dev_" + dev_type)
	if tex != null:
		draw_texture_rect(tex, rect, false, Color(1, 1, 1, 0.55) if fresh else Color.WHITE)
		if fresh:
			draw_circle(Vector2(rect.position.x + 6, rect.position.y + 6), 5, UITheme.WARN)
		if count > 1:
			_draw_number(Vector2(rect.end.x - 4, rect.position.y + 5), count, 13.0, false)
		return
	draw_style_box(_box(UITheme.WOOD_LIGHT, UITheme.BRASS, rad), rect)
	var face_r := rect.grow(-3)
	draw_style_box(_box(UITheme.PARCHMENT.darkened(0.04), Color(0, 0, 0, 0), maxi(rad - 2, 2), 0), face_r)
	var s := minf(face_r.size.x, face_r.size.y) * 0.9
	SymbolIcon.draw_symbol(self, SymbolIcon.DEV.get(dev_type, ""), Rect2(face_r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)),
		Color(1, 1, 1, 0.5) if fresh else Color.WHITE)
	if fresh:
		draw_circle(Vector2(rect.position.x + 6, rect.position.y + 6), 5, UITheme.WARN)
	if count > 1:
		_draw_number(Vector2(rect.end.x - 4, rect.position.y + 5), count, 13.0, false)


## Zahl auf rundem Pergamentschild (big: mittig groß auf der Rückseite) oder als kleine Plakette.
func _draw_number(c: Vector2, n: int, px: float, big: bool) -> void:
	var f := UITheme.font_bold()
	var fs := int(px * (0.8 if big else 0.85))
	var txt := str(n)
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var rr := maxf(px * 0.5, tw * 0.5 + 3.0)
	draw_circle(c + Vector2(0, 1), rr + 1.5, Color(0, 0, 0, 0.35))
	draw_circle(c, rr + 1.2, UITheme.BRASS)
	draw_circle(c, rr - 0.5, UITheme.PARCHMENT)
	draw_string(f, c + Vector2(-tw * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK)


## Text auf heller Plakette mit Messingrand (Anzahl oder Kurs wie „4:1“ auf Rohstoffkarten).
func _draw_tag(c: Vector2, txt: String, px: float, faded := false) -> void:
	txt = tr(txt)
	var f := UITheme.font_bold()
	var fs := maxi(UITheme.MIN_FONT, int(px))  # Sofa-Regel: auch auf kleinen Karten nie unter 16
	var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var r := Rect2(c - Vector2(ts.x * 0.5 + fs * 0.35, fs * 0.55), Vector2(ts.x + fs * 0.7, fs * 1.1))
	var b := _box(UITheme.PARCHMENT if not faded else UITheme.PARCHMENT_DIM, UITheme.BRASS if not faded else UITheme.BRASS_DARK,
		int(r.size.y * 0.5), 1)
	draw_style_box(b, r)
	draw_string(f, Vector2(r.position.x + fs * 0.35, c.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK)
