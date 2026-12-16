extends RefCounted
## Gemeinsames UI-Theme im Brettspiel-Look: mittelalterlich und gemütlich, Holz und Pergament im
## Laternenlicht (Palette und Grundsätze: docs/stil.md).
## Nutzung: const UITheme := preload("res://scripts/ui/ui_theme.gd")
##          theme = UITheme.make_theme()
## Holz- und Pergamentflächen entstehen im Code (keine Bilddateien) und werden einmal erzeugt.

const WOOD_DARK := Color("#24170f")
const WOOD := Color("#3b2718")
const WOOD_LIGHT := Color("#5a3d26")
const PANEL_BG := Color(0.13, 0.085, 0.055, 0.88)
const PANEL_BORDER := Color("#8a6a3f")
const PARCHMENT := Color("#f1e4c6")
const PARCHMENT_DIM := Color("#cdb991")
const GOLD := Color("#cfae62")
const INK := Color("#1b120b")
const WARN := Color("#d98c63")
const OK := Color("#97b980")
## Warmes Laternenlicht (docs/stil.md: Umgebungslicht).
const LANTERN := Color("#ffe2c0")

const FONT_SIZE := 20
const FONT_SIZE_SMALL := 18
const FONT_SIZE_TITLE := 46

## Schriften (SIL OFL, Lizenzen in assets/fonts/): Alegreya für Text, Cinzel Decorative für Titel.
const FONT_BODY_PATH := "res://assets/fonts/Alegreya-Variable.ttf"
const FONT_TITLE_PATH := "res://assets/fonts/CinzelDecorative-Bold.ttf"
## Symbole, die Alegreya nicht hat (z. B. die Stick-Pfeile ⯇ ⯈), kommen aus Noto Sans Symbols 2.
const FONT_SYMBOLS_PATH := "res://assets/fonts/NotoSansSymbols2-Regular.ttf"
## Stick-Pfeile für Texte („⯇ Normal ⯈“). Nicht ◀ ▶: Die hat Alegreya selbst, aber winzig.
const ARROW_L := "⯇"
const ARROW_R := "⯈"
## Gewichte der variablen Alegreya: etwas kräftiger als normal, damit sie auf dem Fernseher gut lesbar ist.
const BODY_WEIGHT := 560
const BOLD_WEIGHT := 760
## Zeilenhöhe der Alegreya kürzen (Pixel oben/unten), damit Panels so hoch bleiben wie bisher.
const LINE_TRIM_TOP := -4
const LINE_TRIM_BOTTOM := -3

## Holzpaneel-Textur: Kantenlänge und 9-Patch-Rand (Kontur, Rand und runde Ecken bleiben unverzerrt).
const WOOD_TEX := 192
const WOOD_MARGIN := 22
## Comicstil: runde Ecken und eine klare dunkle Kontur (Tinte) um Flächen und Kacheln.
const CORNER := 12
const OUTLINE := 3

static var _fonts := {}
static var _textures := {}


# --- Schriften --------------------------------------------------------------------

## Fließtext (Alegreya, mittleres Gewicht).
static func font_body() -> Font:
	return _font("body")


## Hervorhebungen (Alegreya, fett).
static func font_bold() -> Font:
	return _font("bold")


## Titel und Überschriften (Cinzel Decorative).
static func font_title() -> Font:
	return _font("title")


static func _font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var fv := FontVariation.new()
	if kind == "title":
		fv.base_font = load(FONT_TITLE_PATH)
		fv.fallbacks = [font_bold(), load(FONT_SYMBOLS_PATH), ThemeDB.fallback_font]
	else:
		fv.base_font = load(FONT_BODY_PATH)
		var ts := TextServerManager.get_primary_interface()
		fv.variation_opentype = {ts.name_to_tag("wght"): BOLD_WEIGHT if kind == "bold" else BODY_WEIGHT}
		# Versalziffern statt Mediävalziffern: „0“ und „1“ sonst wie „o“ und „ı“ (Kartenzahlen, Würfel).
		fv.opentype_features = {ts.name_to_tag("lnum"): 1}
		# Alegreya hat viel Ober- und Unterlänge; Zeilenhöhe an die bisherige Schrift angleichen.
		fv.spacing_top = LINE_TRIM_TOP
		fv.spacing_bottom = LINE_TRIM_BOTTOM
		# Zeichen, die Alegreya nicht hat (z. B. ⯇ ⯈), kommen aus der Symbolschrift.
		fv.fallbacks = [load(FONT_SYMBOLS_PATH), ThemeDB.fallback_font]
	_fonts[kind] = fv
	return fv


# --- Theme ------------------------------------------------------------------------

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_body()
	t.default_font_size = FONT_SIZE

	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_font_size("normal_font_size", "RichTextLabel", FONT_SIZE_SMALL)
	t.set_font("normal_font", "RichTextLabel", font_body())
	t.set_font("bold_font", "RichTextLabel", font_bold())
	t.set_constant("line_separation", "RichTextLabel", 5)

	var panel := wood_panel()
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)

	var sep := StyleBoxLine.new()
	sep.color = Color(PANEL_BORDER, 0.6)
	sep.thickness = 2
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 8)

	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 8)

	# Knöpfe (werden nur angezeigt, nicht per Fokus bedient)
	var btn := panel_style(WOOD_LIGHT, PANEL_BORDER, 2, 8)
	var btn_hi := panel_style(Color("#7a5534"), GOLD, 3, 8)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_hi)
	t.set_stylebox("pressed", "Button", btn_hi)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", panel_style(Color(WOOD, 0.6), Color(PANEL_BORDER, 0.4), 2, 8))
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(PARCHMENT, 0.4))
	return t


## Titelzeile in Cinzel Decorative: Gold mit Tintenumriss.
static func title_label(text: String, font_size: int = FONT_SIZE_TITLE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_title())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(6, font_size / 6))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


# --- Flächen ----------------------------------------------------------------------

## Schlichtes Panel mit Rand und Innenabstand (flach, ohne Maserung).
static func panel_style(color: Color, border: Color = PANEL_BORDER, border_width: int = 2, radius: int = CORNER) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s


## Rohstoff-Kachel (Hand, Handel, Auswahl), Comicstil: kräftige flache Rohstofffarbe, klare dunkle Kontur,
## runde Ecken. Die Fläche ist leicht abgedunkelt, damit heller Text mit Tintenumriss lesbar bleibt.
## selected: dicker Goldrand, Fläche unverändert (Textkontrast). Die dunkle Normalkontur sorgt dafür, dass Gold auch neben
## Getreide eindeutig ist). Überall gleich, damit derselbe Rohstoff überall gleich aussieht (docs/stil.md).
## muted: zurückgenommen (keine Karte, nicht wählbar) – deckend abgedunkelt statt durchsichtig, damit der
## Text darauf lesbar bleibt (kein modulate auf der Kachel).
static func res_tile(color: Color, selected := false, margin := 4, muted := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = res_tile_bg(color, muted)
	s.border_color = GOLD if selected else INK
	s.set_border_width_all(4 if selected else OUTLINE)
	s.set_corner_radius_all(8)
	s.content_margin_left = margin + 2
	s.content_margin_right = margin + 2
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	s.anti_aliasing = true
	return s


## Deckende Flächenfarbe einer Rohstoff-Kachel (muted: Richtung dunkles Holz zurückgenommen).
static func res_tile_bg(color: Color, muted := false) -> Color:
	var bg := color.darkened(0.3)
	return bg.lerp(WOOD_DARK, 0.6) if muted else bg


## Textfarbe auf einer Rohstoff-Kachel: Tinte auf hellen Farben (Wolle, Getreide), Pergament auf dunklen –
## jeweils die mit dem höheren Kontrast. Auf zurückgenommenen Kacheln mattes Pergament, solange es lesbar ist.
static func res_text_color(color: Color, muted := false) -> Color:
	var bg := res_tile_bg(color, muted)
	if muted and contrast(PARCHMENT_DIM, bg) >= 4.5:
		return PARCHMENT_DIM
	return INK if contrast(INK, bg) >= contrast(PARCHMENT, bg) else PARCHMENT


## Kontrastverhältnis zweier Farben nach WCAG (1 bis 21; Text gut lesbar ab 4,5).
static func contrast(a: Color, b: Color) -> float:
	var la := _rel_luminance(a)
	var lb := _rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_luminance(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## Text auf einer Rohstoff-Kachel der Farbe color: kontrastreiche Farbe (res_text_color), ohne Schatten.
static func res_text(l: Label, font_size: int, color: Color, muted := false) -> void:
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", res_text_color(color, muted))
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))


## Holzpaneel im Comicstil: flache Holzfläche mit kaum sichtbarer Maserung, klare dunkle Außenkontur,
## farbiger Rand, runde Ecken, keine Verzierungen. border: Randfarbe (z. B. Volksfarbe), opacity: Deckkraft
## der Holzfläche, tint: Lasur (Farbe, Stärke = Alpha), z. B. ein Hauch Volksfarbe.
static func wood_panel(border: Color = PANEL_BORDER, opacity := 0.96, border_width := 3, tint := Color(0, 0, 0, 0)) -> StyleBoxTexture:
	var key := "wood|%s|%.2f|%d|%s" % [border.to_html(), opacity, border_width, tint.to_html()]
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(_wood_image(border, opacity, border_width, tint))
	return _texture_box(_textures[key], 16, 12)


## Pergamentfläche im Comicstil: flaches Creme, klare Tintenkontur, runde Ecken. Text darauf in INK.
static func parchment_panel() -> StyleBoxTexture:
	if not _textures.has("parchment"):
		_textures["parchment"] = ImageTexture.create_from_image(_parchment_image())
	return _texture_box(_textures["parchment"], 18, 10)


static func _texture_box(tex: Texture2D, margin_x: int, margin_y: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = WOOD_MARGIN
	s.texture_margin_right = WOOD_MARGIN
	s.texture_margin_top = WOOD_MARGIN
	s.texture_margin_bottom = WOOD_MARGIN
	s.content_margin_left = margin_x
	s.content_margin_right = margin_x
	s.content_margin_top = margin_y
	s.content_margin_bottom = margin_y
	return s


## Abstand eines Punkts zum Rand eines abgerundeten Quadrats (Kantenlänge n, Eckradius r); > 0 innen.
static func _inside_dist(x: float, y: float, n: float, r: float) -> float:
	var h := n * 0.5
	var qx := absf(x - h) - (h - r)
	var qy := absf(y - h) - (h - r)
	return -(Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - r)


## Gemeinsamer Rand für Holz und Pergament: außen die Tintenkontur (OUTLINE), weich gegen den Hintergrund.
static func _outline(col: Color, d: float) -> Color:
	if d < OUTLINE:
		col = Color(INK, 1.0)
	if d < 0.5:
		col.a *= maxf(d + 0.5, 0.0)
	return col


static func _wood_image(border: Color, opacity: float, bw: int, tint: Color) -> Image:
	var n := WOOD_TEX
	_wood_base()
	var d_arr: PackedFloat32Array = _wood_cache.d
	var g_arr: PackedFloat32Array = _wood_cache.g
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var tint_rgb := Color(tint.r, tint.g, tint.b)
	var edge := Color(border, 1.0)
	for i in n * n:
		var d: float = d_arr[i]
		if d <= -0.5:
			continue  # bleibt durchsichtig (Bytes sind 0)
		var col: Color
		if d < OUTLINE + bw:
			col = edge
		else:
			# Flaches Holz, nur ein Hauch Maserung (lange waagrechte Fasern).
			col = WOOD.lerp(WOOD_DARK, 0.35 + 0.12 * g_arr[i]).lerp(tint_rgb, tint.a)
			col.a = opacity
		col = _outline(col, d)
		var k := i * 4
		bytes[k] = col.r8
		bytes[k + 1] = col.g8
		bytes[k + 2] = col.b8
		bytes[k + 3] = col.a8
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)


## Randabstand und Maserung je Pixel, einmal berechnet und von allen Holztafeln geteilt.
static var _wood_cache := {}


static func _wood_base() -> void:
	if not _wood_cache.is_empty():
		return
	var n := WOOD_TEX
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.05
	var d_arr := PackedFloat32Array()
	var g_arr := PackedFloat32Array()
	d_arr.resize(n * n)
	g_arr.resize(n * n)
	for y in n:
		for x in n:
			var i := y * n + x
			d_arr[i] = _inside_dist(x + 0.5, y + 0.5, n, CORNER)
			g_arr[i] = noise.get_noise_2d(x * 0.18, y * 2.4) if d_arr[i] > -0.5 else 0.0
	_wood_cache = {"d": d_arr, "g": g_arr}


static func _parchment_image() -> Image:
	var n := WOOD_TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := _inside_dist(x + 0.5, y + 0.5, n, CORNER)
			if d <= -0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			img.set_pixel(x, y, _outline(PARCHMENT, d))
	return img


## Tischplatte aus Holzdielen im Laternenlicht als Hintergrund (Lobby, Menüs). Aufruf aus _draw().
static func draw_table(ci: CanvasItem, size: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), WOOD_DARK)
	ci.draw_texture_rect(_table_texture(), Rect2(Vector2.ZERO, size), true)
	ci.draw_texture_rect(_lantern_texture(), Rect2(Vector2.ZERO, size), false)


## Dielen mit Maserung, nahtlos kachelbar (Stoßfuge am Kachelrand verdeckt die Naht).
static func _table_texture() -> Texture2D:
	if _textures.has("table"):
		return _textures["table"]
	var w := 512
	var plank := 64
	var h := plank * 4
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.03
	for y in h:
		var row := y / plank
		var in_plank := y % plank
		var joint := (row * 197) % w  # Stoßfuge je Diele versetzt
		for x in w:
			var g := noise.get_noise_2d(x * 0.12 + row * 900.0, y * 1.8)
			var ring := sin((in_plank + g * 18.0) * 0.45) * 0.5 + 0.5
			var shade := 0.06 * float((row * 7) % 3)
			var col := WOOD.lerp(WOOD_DARK, 0.3 + shade + 0.25 * g).lerp(WOOD_LIGHT, 0.12 * ring)
			if in_plank >= plank - 2:
				col = col.darkened(0.55)  # Fuge zwischen den Dielen
			elif x == 0 or x == joint or x == joint + 1:
				col = col.darkened(0.4)
			img.set_pixel(x, y, col)
	_textures["table"] = ImageTexture.create_from_image(img)
	return _textures["table"]


## Warmer Lichtschein in der Mitte, dunklere Ecken.
static func _lantern_texture() -> Texture2D:
	if _textures.has("lantern"):
		return _textures["lantern"]
	var grad := Gradient.new()
	grad.set_color(0, Color(LANTERN, 0.16))
	grad.set_color(1, Color(0, 0, 0, 0.5))
	grad.add_point(0.55, Color(LANTERN, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.42)
	tex.fill_to = Vector2(1.15, 1.1)
	tex.width = 256
	tex.height = 144
	_textures["lantern"] = tex
	return tex


## „1 Karte“, „3 Karten“ – Kartenzahl mit passender Einzahl/Mehrzahl.
static func cards(n: int) -> String:
	return "%d Karte" % n if n == 1 else "%d Karten" % n
