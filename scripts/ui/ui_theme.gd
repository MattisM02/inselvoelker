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
## Text auf einer gewählten Fläche (Fokus-Knopf, gewählte Zeile): helles, warmes Gold. Gewähltes muss am besten
## lesbar sein (6,7:1 auf der Fokusfläche; GOLD käme dort nur auf 3,7:1).
const FOCUS_TEXT := Color("#ffeeb8")
const INK := Color("#1b120b")
const WARN := Color("#d98c63")
const OK := Color("#97b980")
## Warmes Laternenlicht (docs/stil.md: Umgebungslicht).
const LANTERN := Color("#ffe2c0")
## Rot im Spiel, überall derselbe Ton (gedecktes Ziegelrot): fehlender Rohstoff, Minus, Verfallenes, volles Lager.
## Nie für Text auf Holz (dafür WARN, heller).
const RED := Color("#b8402f")
## Grün für „Plus“ auf Pergament (dunkler als OK, das auf Holz steht).
const GREEN := Color("#6f9e57")
## Papier der Karten und Zettel (Warenkarte, Werkbank): etwas dunkler als PARCHMENT, damit Karten auf Tafeln stehen.
const PAPER := Color("#e8d3a4")
## Glanzlicht auf Gold (Ring „Fähigkeit bereit“, Stern): heller als GOLD, nie für Text.
const GOLD_BRIGHT := Color("#ffd873")
const GOLD_GLINT := Color("#fff3c4")
## Abdunkelung hinter Tafeln, die über dem Spiel liegen (Pause, Angebot, Zugwechsel, Werkbank).
const SCRIM := Color(0.05, 0.035, 0.02, 0.8)
## Leichte Abdunkelung hinter Tafeln, die man nur ansieht und sofort wieder schließt (Verlauf, Volkskarte,
## Namenseingabe): derselbe warme Ton, das Brett bleibt erkennbar.
const SCRIM_LIGHT := Color(0.05, 0.035, 0.02, 0.58)
## Druck: Knopf, Zeile oder Kachel wird im selben Bild so abgedunkelt (modulate), dann in T_FAST wieder hell.
const PRESS_SHADE := Color(0.8, 0.76, 0.72)
## Nicht verfügbar (leerer Vorrat, gesperrte Karte): Bild so einfärben; Deckkraft je Stelle.
const OFF_TINT := Color(0.5, 0.47, 0.44)
## Leere Münze in der Rohstoffspalte („0“): ein Grau für alle fünf Rohstoffe, 2,4:1 auf dunklem Holz. Aus der
## Eigenfarbe gerechnet war Holz kaum zu sehen (1,3:1), Wolle und Getreide deutlich (2,6:1).
const COIN_EMPTY := Color("#5c544c")
## Schrift einer gesperrten Zeile auf Holz.
const TEXT_OFF := Color(0.6, 0.58, 0.55)
## Stoff der Meldungs-Bänder: gedämpftes Ziegelrot für Fehler („✗ …“), Holzbraun sonst.
const CLOTH_ERROR := Color("#8a4630")
const CLOTH_INFO := Color("#7a5a32")
## Ablagen im Handel: „Du gibst“ (warm) und „Du bekommst“ (grünlich).
const TRAY_GIVE := Color("#6b4630")
const TRAY_GET := Color("#55603f")

# --- Bewegung -----------------------------------------------------------------------
# Drei Dauern für alles, was die Oberfläche selbst bewegt (Sekunden). Kurve: TRANS_QUAD + EASE_OUT, außer eine
# Bewegung läuft über eine Strecke hin und zurück (TRANS_SINE + EASE_IN_OUT). Einstellung „Bewegung reduzieren“
# blendet nur. Eigene Dauern haben nur Abläufe mit Dramaturgie (Band, Klau-Minispiel, Werkbank, Siegtafel).
## Druck, Loslassen, Aufblitzen eines Zustands.
const T_FAST := 0.12
## Ein- und Ausblenden, Seitenwechsel, Karte blättern.
const T_STD := 0.2
## Bewegung über eine Strecke (Flug zur Tafel, Hinweis-Wippen).
const T_SLOW := 0.45
## Aufleuchten nach einer Änderung (Rohstoffzahl, Fähigkeit bereit): klingt so lange ab.
const T_FLASH := 0.9

# --- Maße ---------------------------------------------------------------------------
## Ecken: klein (Karten, Kacheln), mittel (Knöpfe, Rahmen, Zeilen), groß (Tafeln, Menüknöpfe).
## Winzig: Marken und Schildchen unter 24 Pixel Höhe.
const R_XS := 5
const R_S := 8
const R_M := 10
const R_L := 12
## Abstände (Pixel bei 720 Zeilen): Raster 2 · 4 · 6 · 8 · 12 · 16 · 24. Zwischen Zeilen 6, zwischen Teilen einer
## Zeile 8, zwischen Gruppen 12 oder 16, um Tafeln 24.
const GAP_XS := 4
const GAP_S := 6
const GAP_M := 8
const GAP_L := 12
const GAP_XL := 16
const GAP_XXL := 24
## Tastenhinweise: Tastenbild und Schrift. Standard überall; KLEIN nur in engen Tafeln im Spiel (Handel, Auswahl).
const KEY_GLYPH := 26.0
## Vollbild-Tafeln vom Sofa aus (Hauptmenü, Lobby, Platzwahl, Abdeckbild, Angebot).
const KEY_GLYPH_LARGE := 30.0
const KEY_GLYPH_SMALL := 22.0

const FONT_SIZE := 20
## Kleinste Schriftgröße (bei 1280 × 720/800): vom Sofa aus 3 m und auf dem 7-Zoll-Bildschirm des Steam Deck
## noch lesbar. Nichts im Spiel steht kleiner da (Mattis 20.12.: 16 statt 14).
const MIN_FONT := 16
## Option „Schriftgröße“ (Barrierefreiheit): Faktor für alle Texte der Oberfläche; gilt ab dem nächsten Aufbau.
static var text_scale := 1.0


## Schriftgröße für die Oberfläche: Grundgröße mal Schriftgrößen-Faktor, nie unter MIN_FONT.
static func fs(n: int) -> int:
	return maxi(MIN_FONT, roundi(n * text_scale))
const FONT_SIZE_SMALL := 18
const FONT_SIZE_TITLE := 46

## Schriften (SIL OFL, Lizenzen in assets/fonts/): Alegreya für Text, Cinzel Decorative für Titel.
## Die Titelschrift ist Cinzel Decorative ohne Ziffern (tools/make_title_font.py): Deren 1 sieht aus wie ein I
## („I + I = 2“); Ziffern kommen deshalb aus dem ersten Rückfall font_bold().
const FONT_BODY_PATH := "res://assets/fonts/Alegreya-Variable.ttf"
const FONT_TITLE_PATH := "res://assets/fonts/InselTitel-Bold.ttf"
## Symbole, die Alegreya nicht hat (z. B. die Stick-Pfeile ⯇ ⯈), kommen aus Noto Sans Symbols 2.
const FONT_SYMBOLS_PATH := "res://assets/fonts/NotoSansSymbols2-Regular.ttf"
## Stick-Pfeile für Texte („⯇ Normal ⯈“). Nicht ◀ ▶: Die hat Alegreya selbst, aber winzig.
const ARROW_L := "⯇"
const ARROW_R := "⯈"
const ARROW_U := "⯅"
const ARROW_D := "⯆"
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
		# Die Ziffern kommen aus dem Rückfall; dessen eigene Merkmale gelten dort nicht, darum hier Versalziffern.
		var tst := TextServerManager.get_primary_interface()
		fv.opentype_features = {tst.name_to_tag("lnum"): 1}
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
	t.default_font_size = fs(FONT_SIZE)

	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_font_size("normal_font_size", "RichTextLabel", fs(FONT_SIZE_SMALL))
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

## Randbreiten: in Ruhe 2, im Fokus oder als Akzent 3, festgelegt (gewählte Kachel, Spieler bereit) 4.
const BORDER := 2
const BORDER_FOCUS := 3
const BORDER_SET := 4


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


## Schrift in Volksfarbe auf Holz: mischt mindestens `start` Pergament dazu und so viel mehr, bis der Text
## lesbar ist (Kontrast `min_ratio`). Helle Farben (Handelsliga, Seefahrerbund) bleiben wie bisher, dunkle
## (Bergvolk, Waldläufer) werden heller statt im Holz zu versinken.
static func people_text(col: Color, bg: Color = WOOD, start := 0.3, min_ratio := 4.5) -> Color:
	var t := start
	var c := col.lerp(PARCHMENT, t)
	while contrast(c, bg) < min_ratio and t < 1.0:
		t = minf(t + 0.05, 1.0)
		c = col.lerp(PARCHMENT, t)
	return c


## Zeilenabstand für selbst gezeichneten Fließtext: Die Textschrift ist oben und unten gekürzt (LINE_TRIM_*), ohne
## Zugabe stehen mehrzeilige Sätze Zeile auf Zeile (16 Pixel Schrift in 16 Pixel Zeilen). Labels bringen 3 selbst mit.
const LINE_GAP := 3.0


## Absatz für _draw(): Text in Breite width umbrochen, mit Zeilenabstand LINE_GAP. Höhe: para(...).get_size().y,
## zeichnen: para(...).draw(get_canvas_item(), Ecke oben links, Farbe).
static func para(text: String, width: float, font_size: int, font: Font = null) -> TextParagraph:
	var tp := TextParagraph.new()
	tp.width = width
	tp.line_spacing = LINE_GAP
	tp.add_string(text, font if font != null else font_body(), font_size)
	return tp


## Kontrastverhältnis zweier Farben nach WCAG (1 bis 21; Text gut lesbar ab 4,5).
static func contrast(a: Color, b: Color) -> float:
	var la := _rel_luminance(a)
	var lb := _rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_luminance(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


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


## Die Pixelschleife läuft nur einmal je Form (Deckkraft, Randbreite, Lasur); jede weitere Randfarbe wird
## über eine Maske eingesetzt (unter 1 ms statt rund 16 ms, sonst Ruckler beim Banner jedes Volks).
static func _wood_image(border: Color, opacity: float, bw: int, tint: Color) -> Image:
	var shape := "shape|%.2f|%d|%s" % [opacity, bw, tint.to_html()]
	if not _wood_shapes.has(shape):
		_wood_shapes[shape] = _wood_shape(opacity, bw, tint)
	var img: Image = _wood_shapes[shape][0].duplicate()
	var edge := Image.create(WOOD_TEX, WOOD_TEX, false, Image.FORMAT_RGBA8)
	edge.fill(Color(border, 1.0))
	img.blit_rect_mask(edge, _wood_shapes[shape][1], Rect2i(0, 0, WOOD_TEX, WOOD_TEX), Vector2i.ZERO)
	return img


## Formen der Holztafel: Schlüssel -> [Bild ohne Randfarbe, Maske des Rands].
static var _wood_shapes := {}


static func _wood_shape(opacity: float, bw: int, tint: Color) -> Array:
	var n := WOOD_TEX
	_wood_base()
	var d_arr: PackedFloat32Array = _wood_cache.d
	var g_arr: PackedFloat32Array = _wood_cache.g
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var mask := PackedByteArray()
	mask.resize(n * n * 4)
	var tint_rgb := Color(tint.r, tint.g, tint.b)
	for i in n * n:
		var d: float = d_arr[i]
		if d <= -0.5:
			continue  # bleibt durchsichtig (Bytes sind 0)
		var k := i * 4
		if d >= OUTLINE and d < OUTLINE + bw:
			mask[k + 3] = 255
			continue
		# Flaches Holz, nur ein Hauch Maserung (lange waagrechte Fasern).
		var col := WOOD.lerp(WOOD_DARK, 0.35 + 0.12 * g_arr[i]).lerp(tint_rgb, tint.a)
		col.a = opacity
		col = _outline(col, d)
		bytes[k] = col.r8
		bytes[k + 1] = col.g8
		bytes[k + 2] = col.b8
		bytes[k + 3] = col.a8
	return [Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes), Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, mask)]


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


# --- UI-Kit: Rahmen, Plaketten, Knöpfe -------------------------------------------------
# Gemeinsame Bausteine für HUD, Dialoge und Menüs (fertiges Spiel statt Prototyp): verzierte Rahmen aus
# dunklem Holz mit Messingkante, runde Plaketten mit Zahlen, Knöpfe in fünf Zuständen. Alles als
# StyleBoxFlat (kein Pixelmalen, kostet keine Ladezeit) und zwischengespeichert.

## Messing für Rahmenkanten, Beschläge und Plaketten (Designkonzept: Eckbeschläge #b08d4a).
const BRASS := Color("#b08d4a")
const BRASS_LIGHT := Color("#d9b978")
const BRASS_DARK := Color("#6e5427")

## Schrift-Hierarchie (Pixel bei 720 Zeilen; 1080p skaliert das Fenster mit). Es gibt nur diese sieben Größen
## (DESIGN.md, „Typography“); Aufruf immer als fs(FS_…), damit die Option „Schriftgröße“ wirkt. Ausnahme: Schrift,
## die in ein festes Feld eingepasst wird (fit_text, Zahlen auf Münzen), darf dazwischen liegen, nie unter MIN_FONT.
## Großer Titel: FONT_SIZE_TITLE (46).
const FS_DISPLAY := 36
const FS_HEADING := 30
## Knopftext, große Zahlen, Namen auf Tafeln.
const FS_LEAD := 26
const FS_SUBHEAD := 22
const FS_BODY := 19
const FS_SMALL := 16
## Zahlen auf Karten und Plaketten (fett).
const FS_NUMBER := 22

static var _boxes := {}


## Verzierter Rahmen: dunkles Holz, doppelte Kante (außen Messing, innen dunkles Messing über den Schatten),
## runde Ecken, weicher brauner Schlagschatten. accent färbt die Außenkante (z. B. Volksfarbe, Gold).
static func frame_box(accent: Color = BRASS, fill: Color = WOOD, width := 3, radius := R_M, margin := Vector2(14, 10)) -> StyleBoxFlat:
	var key := "frame|%s|%s|%d|%d|%s" % [accent.to_html(), fill.to_html(), width, radius, margin]
	if _boxes.has(key):
		return _boxes[key]
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = accent
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	s.shadow_color = Color(0.1, 0.05, 0.02, 0.55)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	_boxes[key] = s
	return s


## Plakette (z. B. Siegpunkte, Kartenzahl): kleines rundes Schild mit Messingrand.
static func plaque_box(fill: Color = WOOD_DARK, border: Color = BRASS, radius := R_L) -> StyleBoxFlat:
	var key := "plaque|%s|%s|%d" % [fill.to_html(), border.to_html(), radius]
	if _boxes.has(key):
		return _boxes[key]
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 6
	s.content_margin_right = 7
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	s.anti_aliasing = true
	_boxes[key] = s
	return s


## Knopf im Kit: state = "normal", "hover", "focus", "pressed" oder "disabled".
## Normal Holz mit Messingkante, Fokus/Hover Goldkante und hellere Fläche, gedrückt dunkler und flacher,
## gesperrt matt ohne Schatten.
static func button_box(state := "normal", radius := R_M) -> StyleBoxFlat:
	var key := "btn|%s|%d" % [state, radius]
	if _boxes.has(key):
		return _boxes[key]
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color(0.1, 0.05, 0.02, 0.5)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	match state:
		"hover", "focus":
			s.bg_color = Color("#6b4a2c")
			s.border_color = GOLD
			s.set_border_width_all(3)
			s.shadow_color = Color(GOLD, 0.35)
			s.shadow_size = 8
			s.shadow_offset = Vector2.ZERO
		"pressed":
			s.bg_color = WOOD_DARK
			s.border_color = GOLD
			s.set_border_width_all(3)
			s.shadow_size = 1
			s.shadow_offset = Vector2(0, 1)
		"disabled":
			s.bg_color = Color(WOOD_DARK, 0.92)
			s.border_color = Color(BRASS_DARK, 0.7)
			s.set_border_width_all(2)
			s.shadow_size = 0
		_:
			s.bg_color = WOOD_LIGHT.lerp(WOOD, 0.35)
			s.border_color = BRASS
			s.set_border_width_all(2)
	_boxes[key] = s
	return s


## Ausgewogener Umbruch für Titel: Passt text nicht in width, bricht er an dem Leerzeichen um, das die längere Zeile
## am kürzesten macht (statt „AM ZUG“ allein in Zeile 2). Passt es in einer Zeile oder hat es schon Umbrüche, bleibt es.
static func balanced_lines(text: String, font: Font, size: int, width: float) -> String:
	if font == null or "\n" in text or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	var best := text
	var best_w := INF
	var i := text.find(" ")
	while i > 0:
		var a := text.left(i)
		var b := text.substr(i + 1)
		var w := maxf(font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x,
			font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		# „Computer – Volk“: nie am Gedankenstrich umbrechen.
		if w < best_w and not a.ends_with("–") and not b.begins_with("–") and w <= width:
			best_w = w
			best = a + "\n" + b
		i = text.find(" ", i + 1)
	return best


## Feste Knöpfe (Regel, docs/stil.md): Text darf einen Knopf nie größer machen oder verschieben. Das Label
## meldet keine Mindestbreite mehr (clip), die Schrift wird bis min_size verkleinert, bis der Text passt,
## sonst mit „…“ gekürzt. Nach jeder Textänderung fit_text_now() aufrufen (oder set_fit_text benutzen).
## Hülle, die panel nur dann als Ganzes verkleinert, wenn es nicht in max_size passt (z. B. UI-Größe 125 % =
## 1024×576); sonst bleibt es unverändert. Nach außen meldet sie höchstens max_size. Siehe scripts/ui/fit_box.gd.
static func fit_box(panel: Control, max_size: Vector2) -> Container:
	var box: Container = load("res://scripts/ui/fit_box.gd").new()
	box.name = "Einpassen"  # i18n: aus
	box.max_size = max_size
	box.size_flags_horizontal = panel.size_flags_horizontal
	box.size_flags_vertical = panel.size_flags_vertical
	box.add_child(panel)
	return box


static func fit_text(l: Label, max_size: int, min_size := -1) -> void:
	l.set_meta("fit_max", max_size)
	# Nie unter der Mindestschrift (Sofa-Regel): Was dann nicht passt, wird mit „…“ gekürzt.
	l.set_meta("fit_min", mini(max_size, maxi(MIN_FONT, min_size if min_size > 0 else int(round(max_size * 0.7)))))
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Höhe der vollen Schriftgröße reservieren: kleinere Schrift ändert die Zeilenhöhe nicht.
	var font := l.get_theme_font("font")
	if font != null:
		l.custom_minimum_size.y = maxf(l.custom_minimum_size.y, ceilf(font.get_height(max_size)))
	if not l.resized.is_connected(fit_text_now.bind(l)):
		l.resized.connect(fit_text_now.bind(l))
	fit_text_now(l)


static func fit_text_now(l: Label) -> void:
	if not l.has_meta("fit_max"):
		return
	var hi: int = l.get_meta("fit_max")
	var lo: int = l.get_meta("fit_min")
	var font := l.get_theme_font("font")
	var w := l.size.x
	var fs := hi
	# Gemessen wird der angezeigte Text: Labels übersetzen ihn selbst (z. B. Volksnamen), atr() tut dasselbe.
	var shown := l.atr(l.text)
	if font != null and w > 1.0:
		while fs > lo and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 1
	l.add_theme_font_size_override("font_size", fs)


## Überschrift in einer Zeile: die größte Stufe aus steps (FS_*-Werte, über fs()), bei der der Text in die Breite
## des Labels passt. Nie abgeschnitten: Passt er nicht einmal in der kleinsten Stufe, bricht er dort um. Die Höhe
## der größten Stufe bleibt reserviert, damit nichts darunter verrutscht. fit_line_off nimmt es zurück.
const LINE_STEPS := [FS_HEADING, FS_LEAD, FS_SUBHEAD, FS_BODY]


static func fit_line(l: Label, steps: Array = LINE_STEPS) -> void:
	l.text = l.text.replace("\n", " ")
	l.set_meta("line_steps", steps)
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var font := l.get_theme_font("font")
	if font != null:
		l.custom_minimum_size.y = ceilf(font.get_height(fs(int(steps[0]))))
	if not l.resized.is_connected(fit_line_now.bind(l)):
		l.resized.connect(fit_line_now.bind(l))
	fit_line_now(l)


static func fit_line_now(l: Label) -> void:
	if not l.has_meta("line_steps"):
		return
	var steps: Array = l.get_meta("line_steps")
	var font := l.get_theme_font("font")
	var shown := l.atr(l.text)
	# Gemessen wird gegen die Breite, die der Rest der Tafel vorgibt (clip_text: der Text selbst verbreitert nichts).
	l.clip_text = true
	for s in steps:
		var px := fs(int(s))
		if font == null or l.size.x <= 1.0 or font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= l.size.x:
			l.add_theme_font_size_override("font_size", px)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			return
	l.add_theme_font_size_override("font_size", fs(int(steps[-1])))
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func fit_line_off(l: Label) -> void:
	if not l.has_meta("line_steps"):
		return
	l.remove_meta("line_steps")
	if l.resized.is_connected(fit_line_now.bind(l)):
		l.resized.disconnect(fit_line_now.bind(l))
	l.clip_text = false
	l.custom_minimum_size.y = 0.0


## Wechselnder Hinweistext in fester Höhe: reserviert so viele Zeilen, wie der längste der möglichen Texte
## bei Breite width braucht (höchstens max_lines; längere werden mit „…“ gekürzt). So wächst die Tafel nicht,
## wenn die Auswahl wechselt, und nichts darunter oder daneben verrutscht.
static func reserve_lines(l: Label, texts: Array, width: float, max_lines := 3) -> void:
	if not l.is_inside_tree():
		# Schrift aus dem Thema erst im Baum bekannt: dann nachrechnen (sonst falsche Zeilenhöhe).
		var again := reserve_lines.bind(l, texts, width, max_lines)
		if not l.tree_entered.is_connected(again):
			l.tree_entered.connect(again, CONNECT_ONE_SHOT)
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lines := 0
	if font != null:
		for t in texts:
			var s := str(t)
			if s == "":
				continue
			var h := font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y
			lines = maxi(lines, ceili(h / font.get_height(fs) - 0.01))
	lines = mini(lines, max_lines)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = maxi(lines, 1)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var line_h := (font.get_height(fs) if font != null else float(fs) * 1.3) + float(l.get_theme_constant("line_spacing"))
	var target: Control = l
	if l.get_parent() is Control and not (l.get_parent() is Container):
		target = l.get_parent()  # fester Platzhalter (fixed_slot)
	target.custom_minimum_size.y = ceilf(line_h * lines) + 2.0
	target.visible = lines > 0


## Fester Platzhalter: ein schlichtes Control (gibt die Mindestgröße seines Inhalts nicht weiter) mit fester
## Höhe; child füllt ihn. Für Zeilen mit wechselndem Inhalt (Hinweise, Tastenzeilen), die nichts verschieben dürfen.
static func fixed_slot(child: Control, height: float) -> Control:
	var slot := Control.new()
	slot.name = "Fest_" + str(child.name)
	slot.custom_minimum_size.y = height
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.add_child(child)
	return slot


## Feste Zeilenhöhe für Listenzeilen (Menüs, Optionen, Testpartie): Symbole aus Ersatzschriften oder
## Medaillons ändern die Höhe einer Zeile nicht.
const ROW_H := 42.0
const ROW_H_ICON := 50.0


## Text setzen und sofort einpassen.
static func set_fit_text(l: Label, text: String) -> void:
	l.text = text
	fit_text_now(l)


## Hervorgehobener Hauptknopf (z. B. „Zug beenden“): Messingfläche, Tintenschrift.
static func primary_box(state := "normal", radius := R_M) -> StyleBoxFlat:
	var key := "prim|%s|%d" % [state, radius]
	if _boxes.has(key):
		return _boxes[key]
	var s: StyleBoxFlat = button_box(state, radius).duplicate()
	match state:
		"hover", "focus":
			s.bg_color = BRASS_LIGHT
			s.border_color = PARCHMENT
		"pressed":
			s.bg_color = BRASS.darkened(0.15)
		"disabled":
			s.bg_color = Color(BRASS_DARK, 0.6)
		_:
			s.bg_color = BRASS
			s.border_color = BRASS_LIGHT
	_boxes[key] = s
	return s


## Messing-Beschläge an den vier Ecken eines Rahmens (Aufruf aus _draw eines Panels).
static func draw_corner_studs(ci: CanvasItem, rect: Rect2, inset := 7.0, r := 3.2) -> void:
	for p in [rect.position + Vector2(inset, inset), Vector2(rect.end.x - inset, rect.position.y + inset),
			Vector2(rect.position.x + inset, rect.end.y - inset), rect.end - Vector2(inset, inset)]:
		ci.draw_circle(p + Vector2(0, 1), r + 0.8, Color(0, 0, 0, 0.35))
		ci.draw_circle(p, r, BRASS)
		ci.draw_circle(p - Vector2(r, r) * 0.3, r * 0.4, BRASS_LIGHT)


## Menü-Tafel im Kit (Hauptmenü, Optionen, Pause, Testpartie): Rahmen mit Goldkante und Messing-Beschlägen.
## Setzt den Rahmen auf panel und hängt die Beschläge an sein Zeichnen.
static func menu_panel(panel: Control, accent: Color = GOLD, margin := Vector2(26, 18)) -> void:
	panel.add_theme_stylebox_override("panel", frame_box(accent, WOOD, 3, R_L, margin))
	studs(panel)


## Messing-Beschläge an den Ecken von panel (einmal je Panel).
static func studs(panel: Control) -> void:
	if panel.has_meta("studs"):
		return
	panel.set_meta("studs", true)
	panel.draw.connect(func(): draw_corner_studs(panel, Rect2(Vector2.ZERO, panel.size)))


## Zeile einer Liste (Optionen, Testpartie): gewählt wie ein fokussierter Knopf, sonst dezent.
static func row_box(selected: bool) -> StyleBoxFlat:
	var key := "row|%s" % selected
	if _boxes.has(key):
		return _boxes[key]
	var s: StyleBoxFlat
	if selected:
		s = button_box("focus").duplicate()
	else:
		s = StyleBoxFlat.new()
		s.bg_color = Color(WOOD_LIGHT, 0.35)
		s.border_color = Color(BRASS_DARK, 0.6)
		s.set_border_width_all(1)
		s.set_corner_radius_all(10)
		s.anti_aliasing = true
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	_boxes[key] = s
	return s


## Zeile, die die Tafel abschließt und weiterführt („Weiter“): sieht auch ungewählt wie ein Knopf aus, damit der
## Hauptschritt nicht die blasseste Zeile ist. Gleiche Innenabstände wie row_box, also gleiche Zeilenhöhe.
static func row_button_box(selected: bool) -> StyleBoxFlat:
	if selected:
		return row_box(true)
	if _boxes.has("rowbtn"):
		return _boxes["rowbtn"]
	var s: StyleBoxFlat = button_box("normal").duplicate()
	s.shadow_size = 0
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	_boxes["rowbtn"] = s
	return s


## Textfarbe in einer Listenzeile (gewählt helles Gold, sonst Pergament).
static func row_text_color(selected: bool) -> Color:
	return FOCUS_TEXT if selected else PARCHMENT


## Label im Kit: Größe, Farbe und Schrift nach Hierarchie (kind = "heading", "subhead", "body", "small", "number").
static func label(text: String, kind := "body", color: Color = PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	match kind:
		"heading":
			l.add_theme_font_override("font", font_title())
			l.add_theme_font_size_override("font_size", fs(FS_HEADING))
		"subhead":
			l.add_theme_font_override("font", font_title())
			l.add_theme_font_size_override("font_size", fs(FS_SUBHEAD))
		"number":
			l.add_theme_font_override("font", font_bold())
			l.add_theme_font_size_override("font_size", fs(FS_NUMBER))
		"small":
			l.add_theme_font_size_override("font_size", fs(FS_SMALL))
		_:
			l.add_theme_font_size_override("font_size", fs(FS_BODY))
	return l


## „1 Karte“, „3 Karten“ – Kartenzahl mit passender Einzahl/Mehrzahl.
static func cards(n: int) -> String:
	return "%d Karte" % n if n == 1 else "%d Karten" % n


## Weicher Verlauf aus dunklem Holz am unteren Bildrand (alpha unten, oben durchsichtig): Schrift, die frei über
## dem Brett steht (Tastenzeile im Spiel), bleibt über hellem Sand und Wasser lesbar. Kein Kasten, feste Lage.
static func bottom_shade(height: float, alpha: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(WOOD_DARK, alpha))
	g.set_color(1, Color(WOOD_DARK, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 64
	t.fill_from = Vector2(0, 1)
	t.fill_to = Vector2(0, 0)
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	r.offset_top = -height
	return r


## Breitestes Seitenverhältnis der Spieloberfläche (Tafeln, Leiste, Protokoll). Auf breiteren Bildschirmen (21:9,
## 32:9) steht sie mittig in einem 16:9-Bereich, links und rechts liegt nur das Meer: Spielertafeln und Protokoll
## stehen dann nicht am äußersten Rand, die Insel bleibt in der Mitte.
const HUD_MAX_ASPECT := 16.0 / 9.0


## Schmalste eingerückte Oberfläche (logisch): Aktionsleiste und Hand brauchen 1280 nebeneinander; schmaler wird
## sie nur, wenn das ganze Bild schmaler ist (UI-Größe 125 % bei 16:9).
const HUD_MIN_W := 1280.0


## Abstand der Spieloberfläche zum linken und rechten Bildrand bei Bildgröße view (0 bis 16:9).
static func hud_inset(view: Vector2) -> float:
	return floorf(maxf(0.0, (view.x - maxf(view.y * HUD_MAX_ASPECT, HUD_MIN_W)) * 0.5))


## Seitenwechsel in Menüs (Hauptmenü und Pause gleich): die neue Tafel blendet in T_STD ein, ohne Lage oder
## Größe zu ändern (auch bei „Bewegung reduzieren“ passend). Liefert den Tween (null außerhalb des Baums).
static func fade_in(w: Control, seconds := T_STD) -> Tween:
	if not w.is_inside_tree():
		return null
	w.modulate.a = 0.0
	var t := w.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(w, "modulate:a", 1.0, seconds)
	return t


## Gegenstück zu fade_in beim Schließen: node (Fenster oder CanvasLayer) nimmt ab sofort keine Eingabe mehr an
## (ruht), seen (das sichtbare Control, Standard node selbst) blendet in seconds aus, dann wird node freigegeben.
## Lage und Größe bleiben fest. Außerhalb des Baums sofort frei.
static func fade_out_free(node: Node, seen: CanvasItem = null, seconds := T_FAST) -> void:
	if seen == null:
		seen = node as CanvasItem
	if not node.is_inside_tree() or seen == null:
		node.queue_free()
		return
	node.process_mode = Node.PROCESS_MODE_DISABLED
	node.set_meta("fading_out", true)
	if seen is Control:
		(seen as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Eigener Takt, damit der Tween trotz ruhendem Knoten läuft; endet mit dem Knoten, falls ihn vorher jemand freigibt.
	var t := node.get_tree().create_tween().bind_node(node).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(seen, "modulate:a", 0.0, seconds * seen.modulate.a)
	t.tween_callback(node.queue_free)
