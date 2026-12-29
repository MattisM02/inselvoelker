extends RefCounted
## Gemeinsames UI-Theme „Kartentisch“ (DESIGN.md): Die Insel liegt auf dem Tisch eines Kartenzeichners. Was man
## bedient, ist dunkles, gealtertes Papier mit feinen Goldlinien; was man liest, ist Pergament mit Tusche.
## Nutzung: const UITheme := preload("res://scripts/ui/ui_theme.gd")
##          theme = UITheme.make_theme()
## Rahmen mit eingezogenen Ecken zeichnet scripts/ui/kt_box.gd als Vektor (keine Bilddateien).
## Die Namen WOOD…, BRASS… stammen aus dem früheren Holz-Stil und bleiben als Rollen erhalten:
## WOOD = Tafel (Nachtpapier), WOOD_DARK = Tafelrand, WOOD_LIGHT = Leder (Feld, neutraler Knopf), BRASS = Rahmenlinie.

const KtBox := preload("res://scripts/ui/kt_box.gd")
const KtArt := preload("res://scripts/ui/kt_art.gd")

# --- Palette Kartentisch (DESIGN.md) ---------------------------------------------------
## Tinte: Kopf- und Fußband, Hintergrund der Menüs.
const INK_BAND := Color("#1b150e")
## Nachtpapier: Tafel in der Mitte und am Rand.
const NIGHT := Color("#30261a")
const NIGHT_EDGE := Color("#221a11")
## Mulde: Vertiefung (Reiterbett, Balkenbett, Siegel).
const HOLLOW := Color("#16110b")
## Leder: Feld in der Tafel, neutraler Knopf.
const LEATHER := Color("#40331f")
const LEATHER_EDGE := Color("#2f2618")
## Altgold (Linien, Marken, Ornamente), Goldlicht (Zahlen, Gewähltes, Titel), Goldschatten (leise Linien).
const OLD_GOLD := Color("#c9a45c")
const GOLD_LIGHT := Color("#ecd08f")
const GOLD_SHADE := Color("#8f7340")
## Blattgold: Fläche der einen Hauptaktion; Schrift darauf INK_ON_GOLD.
const LEAF_GOLD := Color("#e0bf78")
const LEAF_GOLD_EDGE := Color("#bd974e")
const INK_ON_GOLD := Color("#2a1c08")
## Nebentext auf dunkel.
const LINEN := Color("#c4b494")
## Lesefläche Pergament (Mitte, Rand); Text darauf TUSCHE, Nebentext SEPIA.
const PARCH := Color("#f3e9cd")
const PARCH_EDGE := Color("#d8c594")
const TUSCHE := Color("#2a1f14")
const SEPIA := Color("#4a3826")
## Bestätigen (Moos) und Abbrechen/Gefahr (Siegellack): Fläche, Rand, Linie.
const MOSS := Color("#4a5e32")
const MOSS_EDGE := Color("#3a4a27")
const MOSS_LINE := Color("#a3b578")
const LACQUER := Color("#923827")
const LACQUER_EDGE := Color("#72281c")
const LACQUER_LINE := Color("#dc9a84")
## „Du bekommst“.
const MOSS_FIELD := Color("#38452c")
## Gesperrt: Fläche und Schrift.
const ASH := Color("#332d24")
const ASH_TEXT := Color("#b3a58a")
## Auskunft, Wasser (Reserve).
const GREY_BLUE := Color("#6b8a92")

const WOOD_DARK := NIGHT_EDGE
const WOOD := NIGHT
const WOOD_LIGHT := LEATHER
const PANEL_BG := Color(0.133, 0.102, 0.067, 0.9)
const PANEL_BORDER := GOLD_SHADE
const PARCHMENT := Color("#f1e6c8")
const PARCHMENT_DIM := LINEN
const GOLD := OLD_GOLD
## Text auf einer gewählten Fläche (Fokus-Knopf, gewählte Zeile): helles, warmes Gold. Gewähltes muss am besten
## lesbar sein (6,7:1 auf der Fokusfläche; GOLD käme dort nur auf 3,7:1).
const FOCUS_TEXT := GOLD_LIGHT
const INK := TUSCHE
const WARN := LACQUER_LINE
const OK := MOSS_LINE
## Warmes Laternenlicht (docs/stil.md: Umgebungslicht).
const LANTERN := Color("#ffe2c0")
## Rot im Spiel, überall derselbe Ton (gedecktes Ziegelrot): fehlender Rohstoff, Minus, Verfallenes, volles Lager.
## Nie für Text auf Holz (dafür WARN, heller).
const RED := Color("#b8402f")
## Grün für „Plus“ auf Pergament (dunkler als OK, das auf Holz steht).
const GREEN := Color("#6f9e57")
## Papier der Karten und Zettel (Warenkarte, Werkbank): etwas dunkler als PARCHMENT, damit Karten auf Tafeln stehen.
const PAPER := Color("#e6d6ae")
## Glanzlicht auf Gold (Ring „Fähigkeit bereit“, Stern): heller als GOLD, nie für Text.
const GOLD_BRIGHT := Color("#f2d999")
const GOLD_GLINT := Color("#f8ecc6")
## Abdunkelung hinter Tafeln, die über dem Spiel liegen (Pause, Angebot, Zugwechsel, Werkbank).
const SCRIM := Color(0.086, 0.067, 0.043, 0.78)
## Leichte Abdunkelung hinter Tafeln, die man nur ansieht und sofort wieder schließt (Verlauf, Volkskarte,
## Namenseingabe): derselbe warme Ton, das Brett bleibt erkennbar.
const SCRIM_LIGHT := Color(0.086, 0.067, 0.043, 0.58)
## Druck: Knopf, Zeile oder Kachel wird im selben Bild so abgedunkelt (modulate), dann in T_FAST wieder hell.
const PRESS_SHADE := Color(0.8, 0.76, 0.72)
## Nicht verfügbar (leerer Vorrat, gesperrte Karte): Bild so einfärben; Deckkraft je Stelle.
const OFF_TINT := Color(0.5, 0.47, 0.44)
## Leere Münze in der Rohstoffspalte („0“): ein Grau für alle fünf Rohstoffe, 2,4:1 auf dunklem Holz. Aus der
## Eigenfarbe gerechnet war Holz kaum zu sehen (1,3:1), Wolle und Getreide deutlich (2,6:1).
const COIN_EMPTY := Color("#5c544c")
## Deckkraft einer leeren Münze (Anzahl 0).
const COIN_EMPTY_ALPHA := 0.5
## Tastenhinweis, der gerade nichts bewirkt (Kartenansicht: Karte nicht spielbar)
const KEY_IDLE_ALPHA := 0.35
## Schrift einer gesperrten Zeile auf Holz.
const TEXT_OFF := ASH_TEXT
## Stoff der Meldungs-Bänder: gedämpftes Ziegelrot für Fehler („✗ …“), Holzbraun sonst.
const CLOTH_ERROR := LACQUER
const CLOTH_INFO := LEATHER
## Ablagen im Handel: „Du gibst“ (warm) und „Du bekommst“ (grünlich).
const TRAY_GIVE := Color("#3a2f20")
const TRAY_GET := MOSS_FIELD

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
const R_XS := 3
const R_S := 5
const R_M := 6
const R_L := 13
## Feld in der Tafel und große Tafel.
const R_FIELD := 7
const R_XL := 17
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

## Schriften (SIL OFL, Lizenzen in assets/fonts/): Alegreya für Text, Knöpfe und Zahlen, Cinzel für Titel,
## Überschriften, Marken und Namen (nur Versalien, gesperrt), Alegreya kursiv für Kartennotizen.
const FONT_BODY_PATH := "res://assets/fonts/Alegreya-Variable.ttf"
const FONT_TITLE_PATH := "res://assets/fonts/Cinzel-Variable.ttf"
const FONT_ITALIC_PATH := "res://assets/fonts/Alegreya-Italic-Variable.ttf"
## Gewicht der Titelschrift (Cinzel variabel 400–900) und Sperrung in Pixeln.
const TITLE_WEIGHT := 750
const TITLE_SPACING := 1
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

## Ecke einer Tafel und Kontur der Rohstoff-Kacheln.
const CORNER := 13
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


## Titel, Überschriften, Marken, Namen (Cinzel; immer in Versalien setzen, siehe title_label und label).
static func font_title() -> Font:
	return _font("title")


## Kartennotiz (Alegreya kursiv), z. B. „Ertrag“.
static func font_italic() -> Font:
	return _font("italic")


static func _font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var fv := FontVariation.new()
	if kind == "title":
		fv.base_font = load(FONT_TITLE_PATH)
		# Cinzel hat kein ẞ und keine Pfeile: Die kommen aus Alegreya fett bzw. der Symbolschrift.
		fv.fallbacks = [font_bold(), load(FONT_SYMBOLS_PATH), ThemeDB.fallback_font]
		var tst := TextServerManager.get_primary_interface()
		fv.variation_opentype = {tst.name_to_tag("wght"): TITLE_WEIGHT}
		fv.opentype_features = {tst.name_to_tag("lnum"): 1}
		fv.spacing_glyph = TITLE_SPACING
	elif kind == "italic":
		fv.base_font = load(FONT_ITALIC_PATH)
		var tsi := TextServerManager.get_primary_interface()
		fv.variation_opentype = {tsi.name_to_tag("wght"): BODY_WEIGHT}
		fv.opentype_features = {tsi.name_to_tag("lnum"): 1}
		fv.spacing_top = LINE_TRIM_TOP
		fv.spacing_bottom = LINE_TRIM_BOTTOM
		fv.fallbacks = [font_body()]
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
	t.set_color("font_outline_color", "Label", INK_BAND)
	t.set_constant("outline_size", "Label", 0)
	t.set_color("font_shadow_color", "Label", Color(0.06, 0.04, 0.02, 0.4))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_font_size("normal_font_size", "RichTextLabel", fs(FONT_SIZE_SMALL))
	t.set_font("normal_font", "RichTextLabel", font_body())
	t.set_font("bold_font", "RichTextLabel", font_bold())
	t.set_font("italics_font", "RichTextLabel", font_italic())
	t.set_constant("line_separation", "RichTextLabel", 5)

	var panel := wood_panel()
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)

	var sep := StyleBoxLine.new()
	sep.color = Color(GOLD_SHADE, 0.7)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 8)

	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 8)

	# Knöpfe (werden nur angezeigt, nicht per Fokus bedient)
	t.set_stylebox("normal", "Button", button_box("normal"))
	t.set_stylebox("hover", "Button", button_box("hover"))
	t.set_stylebox("pressed", "Button", button_box("pressed"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", button_box("disabled"))
	t.set_font("font", "Button", font_bold())
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", PARCHMENT)
	t.set_color("font_pressed_color", "Button", PARCHMENT)
	t.set_color("font_disabled_color", "Button", ASH_TEXT)

	# Tooltip (Name und Sperrgrund an Knöpfen, Münzen, Karten): kleine Plakette statt des grauen Standardkastens.
	t.set_stylebox("panel", "TooltipPanel", tooltip_box())
	t.set_font("font", "TooltipLabel", font_body())
	t.set_font_size("font_size", "TooltipLabel", fs(FS_SMALL))
	t.set_color("font_color", "TooltipLabel", PARCHMENT)
	t.set_color("font_shadow_color", "TooltipLabel", Color(0.06, 0.04, 0.02, 0.4))
	t.set_constant("shadow_offset_x", "TooltipLabel", 0)
	t.set_constant("shadow_offset_y", "TooltipLabel", 1)
	return t


## Tooltip: Plakette ohne Schatten und Prägung (das Fenster des Tooltips schneidet alles außerhalb ab).
static func tooltip_box() -> StyleBox:
	if not _boxes.has("tooltip"):
		var s: KtBox = kt("plakette").duplicate()
		s.shadow_size = 0.0
		s.emboss = 0.0
		s.inner_gap = 0.0
		s.border_color = OLD_GOLD
		s.border_width = line_width(BORDER_FOCUS)
		s.content_margin_left = GAP_L
		s.content_margin_right = GAP_L
		s.content_margin_top = GAP_S
		s.content_margin_bottom = GAP_S
		_boxes["tooltip"] = s
	return _boxes["tooltip"]


## Titelzeile in Cinzel: Goldlicht, Versalien, dunkler Schatten statt Umriss (steht auch frei über dem Brett).
static func title_label(text: String, font_size: int = FONT_SIZE_TITLE) -> Label:
	var l := Label.new()
	l.text = text
	l.uppercase = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_title())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", GOLD_LIGHT)
	l.add_theme_color_override("font_outline_color", Color(INK_BAND, 0.9))
	l.add_theme_constant_override("outline_size", maxi(3, font_size / 10))
	l.add_theme_color_override("font_shadow_color", Color(INK_BAND, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", maxi(6, font_size / 5))
	return l


# --- Flächen ----------------------------------------------------------------------

## Randbreiten: in Ruhe 2, im Fokus oder als Akzent 3, festgelegt (gewählte Kachel, Spieler bereit) 4.
const BORDER := 2
const BORDER_FOCUS := 3
const BORDER_SET := 4


## Schlichte Fläche mit einer Linie und Innenabstand (Feld, Kärtchen): eingezogene Ecken, keine Innenlinie.
static func panel_style(color: Color, border: Color = PANEL_BORDER, border_width: int = 2, radius: int = CORNER) -> StyleBox:
	var s := KtBox.new()
	s.bg_color = color
	s.edge_shade = 0.2
	s.border_color = border
	s.border_width = line_width(border_width)
	s.corner = minf(radius, R_L)
	s.grain = 0.4
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


## Linienstärke aus der früheren Randbreite (2 Ruhe, 3 Akzent, 4 festgelegt): 1,1 · 1,3 · 1,7 Pixel bei 720 Zeilen.
static func line_width(border_width: int) -> float:
	if border_width <= 0:
		return 0.0
	if border_width <= 2:
		return 1.07
	return 1.33 if border_width == 3 else 1.73


## Rohstoff-Kachel (Hand, Handel, Auswahl), Comicstil: kräftige flache Rohstofffarbe, klare dunkle Kontur,
## runde Ecken. Die Fläche ist leicht abgedunkelt, damit heller Text mit Tintenumriss lesbar bleibt.
## selected: dicker Goldrand, Fläche unverändert (Textkontrast). Die dunkle Normalkontur sorgt dafür, dass Gold auch neben
## Getreide eindeutig ist). Überall gleich, damit derselbe Rohstoff überall gleich aussieht (docs/stil.md).
## muted: zurückgenommen (keine Karte, nicht wählbar) – deckend abgedunkelt statt durchsichtig, damit der
## Text darauf lesbar bleibt (kein modulate auf der Kachel).
static func res_tile(color: Color, selected := false, margin := 4, muted := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = res_tile_bg(color, muted)
	s.border_color = GOLD if selected else INK_BAND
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
	return INK_BAND if contrast(INK_BAND, bg) >= contrast(PARCHMENT, bg) else PARCHMENT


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


## Tafel: Nachtpapier mit Doppellinie. border: Linienfarbe (z. B. aufgehellte Volksfarbe), opacity: Deckkraft der
## Fläche, tint: Lasur (Farbe, Stärke = Alpha), z. B. ein Hauch Volksfarbe.
static func wood_panel(border: Color = PANEL_BORDER, opacity := 0.96, border_width := 3, tint := Color(0, 0, 0, 0)) -> StyleBox:
	var key := "wood|%s|%.2f|%d|%s" % [border.to_html(), opacity, border_width, tint.to_html()]
	if not _boxes.has(key):
		var s: KtBox = kt("tafel").duplicate()
		var line := BRASS if border == PANEL_BORDER else border
		var tint_rgb := Color(tint.r, tint.g, tint.b)
		s.bg_color = Color(NIGHT.lerp(tint_rgb, tint.a), opacity)
		s.bg_edge = Color(NIGHT_EDGE.lerp(tint_rgb, tint.a), opacity)
		s.border_color = line
		s.border_width = line_width(border_width)
		s.inner_color = line.lerp(NIGHT_EDGE, 0.42)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 12
		s.content_margin_bottom = 12
		_boxes[key] = s
	return _boxes[key]


## Lesefläche: Pergament mit Tuschelinien. Text darauf in INK (Tusche), Nebentext in SEPIA.
static func parchment_panel() -> StyleBox:
	if not _boxes.has("parchment"):
		var s: KtBox = kt("perg").duplicate()
		s.content_margin_left = 18
		s.content_margin_right = 18
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		_boxes["parchment"] = s
	return _boxes["parchment"]


## Tisch des Kartenzeichners als Hintergrund (Lobby, Menüs): Tinte mit Papierkorn, in der Mitte ein warmer
## Lichtschein, zum Rand dunkler. Aufruf aus _draw().
static func draw_table(ci: CanvasItem, size: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), NIGHT_EDGE)
	ci.draw_texture_rect(KtBox.grain_texture(), Rect2(Vector2.ZERO, size), true, Color(1, 1, 1, 0.6))
	ci.draw_texture_rect(_lantern_texture(), Rect2(Vector2.ZERO, size), false)


## Warmer Lichtschein in der Mitte, dunklere Ecken.
static func _lantern_texture() -> Texture2D:
	if _textures.has("lantern"):
		return _textures["lantern"]
	var grad := Gradient.new()
	grad.set_color(0, Color(LANTERN, 0.09))
	grad.set_color(1, Color(0.04, 0.03, 0.015, 0.55))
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
# Gemeinsame Bausteine für HUD, Dialoge und Menüs: Rahmen aus dunklem Papier mit Doppellinie in Gold und
# eingezogenen Ecken, Plaketten, Knöpfe in vier Rollen und fünf Zuständen. Alles als KtBox (Vektor, kostet keine
# Ladezeit) und zwischengespeichert.

## Linienfarben der Rahmen: Tafel (BRASS), hell = Goldlicht, leise (BRASS_DARK).
const BRASS := Color("#b8975a")
const BRASS_LIGHT := GOLD_LIGHT
const BRASS_DARK := Color("#7d6539")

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

## Deckkraft des Scheins um einen Knopf unter der Maus (gewählt: KtBox.glow_alpha, kräftiger).
const HOVER_GLOW := 0.16


## Vorlagen der Rahmen (Maße bei 720 Zeilen): a/b Fläche Mitte/Rand, r Ecke, s Stufe, line/lw Außenlinie,
## inner/il/ilw Innenlinie, sh Schatten, korn, deck Deckkraft, praeg Prägung (KtBox.emboss; Knöpfe 1, Plakette leiser).
const KT := {
	"tafel": {"a": "#30261a", "b": "#221a11", "r": 13.3, "line": "#b8975a", "lw": 1.33, "inner": 5.33, "il": "#8f7340", "ilw": 0.8, "sh": true, "korn": 0.55},
	"still": {"a": "#2c2318", "b": "#211a11", "r": 10.7, "line": "#7d6539", "lw": 1.07, "sh": true, "korn": 0.5, "deck": 0.93},
	"aktiv": {"a": "#382c1b", "b": "#261d12", "r": 10.7, "line": "#ecd08f", "lw": 1.6, "inner": 4.67, "il": "#b8975a", "ilw": 0.8, "sh": true, "korn": 0.5},
	"mulde": {"a": "#15100a", "b": "#1a140d", "r": 5.3, "line": "#5d4c2e", "lw": 0.93, "korn": 0.3},
	"feld": {"a": "#3a2f20", "b": "#2e2519", "r": 6.7, "line": "#7d6539", "lw": 1.0, "korn": 0.4},
	"perg": {"a": "#f3e9cd", "b": "#d8c594", "r": 10.7, "line": "#4a3826", "lw": 1.33, "inner": 4.67, "il": "#8a7350", "ilw": 0.73, "sh": true, "korn": 0.42},
	"pergfeld": {"a": "#efe3c2", "b": "#dccb9f", "r": 6.7, "line": "#6b563a", "lw": 1.0, "korn": 0.36},
	"karte": {"a": "#352a1c", "b": "#231b12", "r": 14.7, "s": 6.0, "line": "#b8975a", "lw": 1.33, "inner": 5.33, "il": "#8f7340", "ilw": 0.8, "sh": true, "korn": 0.55},
	"kartewahl": {"a": "#44351f", "b": "#2a2014", "r": 14.7, "s": 6.0, "line": "#ecd08f", "lw": 1.73, "inner": 5.33, "il": "#c9a45c", "ilw": 0.87, "sh": true, "korn": 0.5, "schein": true},
	"karteperg": {"a": "#f3e9cd", "b": "#d8c594", "r": 9.3, "s": 4.0, "line": "#4a3826", "lw": 1.2, "inner": 4.0, "il": "#8a7350", "ilw": 0.67, "sh": true, "korn": 0.42},
	"plakette": {"a": "#33281a", "b": "#1f180f", "r": 6.0, "line": "#ecd08f", "lw": 1.73, "inner": 4.0, "il": "#8f7340", "ilw": 0.8, "sh": true, "korn": 0.5, "praeg": 0.55},
	"neutral": {"a": "#40331f", "b": "#2f2618", "r": 6.0, "line": "#a08350", "lw": 1.2, "inner": 3.33, "il": "#6a5632", "ilw": 0.67, "sh": true, "korn": 0.45, "praeg": 1.0},
	"haupt": {"a": "#e0bf78", "b": "#bd974e", "r": 6.0, "line": "#5f4819", "lw": 1.2, "inner": 3.33, "il": "#8a6a2c", "ilw": 0.67, "sh": true, "korn": 0.5, "praeg": 1.0},
	"ja": {"a": "#4a5e32", "b": "#3a4a27", "r": 6.0, "line": "#a3b578", "lw": 1.2, "inner": 3.33, "il": "#73875a", "ilw": 0.67, "sh": true, "korn": 0.45, "praeg": 1.0},
	"nein": {"a": "#923827", "b": "#72281c", "r": 6.0, "line": "#dc9a84", "lw": 1.2, "inner": 3.33, "il": "#b0604c", "ilw": 0.67, "sh": true, "korn": 0.45, "praeg": 1.0},
	"reiteran": {"a": "#e0bf78", "b": "#c29c53", "r": 4.7, "line": "#5f4819", "lw": 1.07, "korn": 0.45, "praeg": 0.8},
	"feldmoos": {"a": "#38452c", "b": "#2b3522", "r": 6.7, "line": "#73875a", "lw": 1.0, "korn": 0.4},
}


## Rahmen aus einer Vorlage (KT) in einem Zustand: "" / "normal", "hover", "focus", "pressed", "disabled",
## "selected" (festgelegt: helle Linie). Geteilt und zwischengespeichert: zum Anpassen duplicate() nehmen.
static func kt(preset: String, state := "") -> KtBox:
	var key := "kt|%s|%s" % [preset, state]
	if _boxes.has(key):
		return _boxes[key]
	var p: Dictionary = KT.get(preset, KT["tafel"])
	var s := KtBox.new()
	var a := Color(str(p.a))
	var b := Color(str(p.b))
	var line := Color(str(p.line))
	var il := Color(str(p.get("il", "#000000")))
	var shadow: bool = p.get("sh", false)
	var emboss: float = p.get("praeg", 0.0)
	match state:
		"hover":
			# Moos bleibt etwas dunkler, damit heller Text darauf bei 4,5 : 1 und mehr steht.
			var up := 0.07 if preset == "ja" else 0.10
			a = a.lightened(up)
			b = b.lightened(up)
			line = line.lightened(0.25)
			# Sanfter Schein nur an Geprägtem (Knöpfe): Die Maus hebt den Knopf, ohne ihn zu bewegen.
			if emboss > 0.0:
				s.glow = true
				s.glow_alpha = HOVER_GLOW
		"focus":
			a = a.lightened(0.06)
			s.focus = true
		"pressed":
			# Blattgold wird weniger abgedunkelt: Die dunkle Schrift darauf bleibt lesbar (5 : 1).
			var a0 := a
			a = b.darkened(0.10 if preset == "haupt" else 0.22)
			b = a0.darkened(0.20 if preset == "haupt" else 0.30)
			s.pressed = true
			shadow = false
		"disabled":
			a = ASH
			b = Color("#2c271f")
			line = Color("#665c4a")
			il = Color("#4a4336")
			shadow = false
			emboss = 0.0
		"selected":
			line = GOLD_LIGHT
			a = a.lightened(0.05)
	var deck: float = p.get("deck", 1.0)
	s.bg_color = Color(a, deck)
	s.bg_edge = Color(b, deck)
	s.border_color = line
	s.border_width = maxf(float(p.lw), 1.73) if state == "selected" else float(p.lw)
	s.inner_gap = p.get("inner", 0.0)
	s.inner_color = il
	s.inner_width = p.get("ilw", 0.8)
	s.corner = p.r
	s.step = p.get("s", 0.0)
	s.glow = s.glow or p.get("schein", false)
	s.emboss = emboss
	s.grain = p.get("korn", 0.5)
	if not shadow:
		s.shadow_size = 0.0
	_boxes[key] = s
	return s


## Rahmen einer Tafel oder eines Felds: Fläche fill (zum Rand dunkler), Außenlinie accent (z. B. aufgehellte
## Volksfarbe, Gold), eingezogene Ecken, weicher warmer Schatten. width 3 und mehr: zweite Linie innen.
static func frame_box(accent: Color = BRASS, fill: Color = WOOD, width := 3, radius := R_M, margin := Vector2(14, 10)) -> StyleBox:
	var key := "frame|%s|%s|%d|%d|%s" % [accent.to_html(), fill.to_html(), width, radius, margin]
	if _boxes.has(key):
		return _boxes[key]
	var s := KtBox.new()
	s.bg_color = fill
	s.border_color = accent
	s.border_width = line_width(width)
	s.corner = minf(radius, R_XL)
	if width >= 3:
		s.inner_gap = 5.33 if radius >= R_L else 4.0
		s.inner_color = Color(accent.lerp(NIGHT_EDGE, 0.42), accent.a)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	_boxes[key] = s
	return s


## Plakette (z. B. Kartenzahl, Marke): kleines dunkles Schild mit einer Linie.
static func plaque_box(fill: Color = WOOD_DARK, border: Color = BRASS, radius := R_L) -> StyleBox:
	var key := "plaque|%s|%s|%d" % [fill.to_html(), border.to_html(), radius]
	if _boxes.has(key):
		return _boxes[key]
	var s := KtBox.new()
	s.bg_color = fill
	s.edge_shade = 0.15
	s.border_color = border
	s.border_width = 1.07
	s.corner = minf(radius, 4.0)
	s.grain = 0.3
	s.shadow_size = 2.0
	s.shadow_offset = Vector2(0, 1.5)
	s.content_margin_left = 6
	s.content_margin_right = 7
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	_boxes[key] = s
	return s


## Knopf im Kit: state = "normal", "hover", "focus", "pressed" oder "disabled"; role = "neutral", "haupt"
## (die eine Hauptaktion, Schrift INK_ON_GOLD), "ja" (Bestätigen) oder "nein" (Abbrechen, Gefahr).
## Lage und Größe sind in jedem Zustand gleich: Zustände ändern nur Farbe und Linien; die Linien des gewählten
## Zustands liegen außerhalb der Fläche.
static func button_box(state := "normal", radius := R_M, role := "neutral") -> StyleBox:
	var key := "btn|%s|%d|%s" % [state, radius, role]
	if _boxes.has(key):
		return _boxes[key]
	var s: KtBox = kt(role, state).duplicate()
	s.corner = minf(radius, R_M)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	_boxes[key] = s
	return s


## Textfarbe eines Knopfs je Rolle und Zustand.
static func button_text(state := "normal", role := "neutral") -> Color:
	if state == "disabled":
		return ASH_TEXT
	return INK_ON_GOLD if role == "haupt" else PARCHMENT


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
		# „Computer – Volk“: nie am Gedankenstrich umbrechen; „Spieler 1“: nie vor einer Zahl (Name bleibt ganz).
		if w < best_w and not a.ends_with("–") and not b.begins_with("–") and not b.left(1).is_valid_int() \
				and w <= width:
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


## Siegpunkte: Siegel (KtArt.seal) mit der Zahl in Goldlicht, feste Größe px. Überall dasselbe Zeichen statt „SP“.
static func seal_badge(num: String, px: float) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pc.custom_minimum_size = Vector2(px, px)
	pc.add_child(KtArt.rect(KtArt.seal(px), Vector2(px, px)))
	var n := Label.new()
	n.text = num
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.add_theme_font_override("font", font_bold())
	n.add_theme_font_size_override("font_size", FS_SMALL)
	n.add_theme_color_override("font_color", GOLD_LIGHT)
	n.add_theme_constant_override("line_spacing", 0)
	pc.add_child(n)
	return pc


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
	if l.uppercase:
		shown = TextServerManager.get_primary_interface().string_to_upper(shown, TranslationServer.get_locale())
	if font != null and w > 1.0:
		while fs > lo and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 1
	l.add_theme_font_size_override("font_size", fs)


## Selbst gezeichneter Text (draw_string) in einer Zeile: die größte Schrift von size bis min_size (Vorgabe 80 %), in der
## s in width passt; passt es auch dann nicht, mit „…“ gekürzt. -> [Text, Schriftgröße]
static func fit_draw(font: Font, s: String, width: float, size: int, min_size := -1) -> Array:
	var lo := mini(size, min_size if min_size > 0 else int(ceil(size * 0.8)))
	var px := size
	while px > lo and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	if font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
		return [s, px]
	var cut := s
	while cut != "" and font.get_string_size(cut + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		cut = cut.left(-1).strip_edges(false, true)
	return [cut + "…", px]


## Wie fit_draw für umbrochenen Text: die größte Schrift, in der s ganz in area passt; sonst an der letzten Wortgrenze mit
## „…“ gekürzt. -> [Text, Schriftgröße, Höhe]
static func fit_draw_lines(font: Font, s: String, area: Vector2, size: int, min_size := -1) -> Array:
	var lo := mini(size, min_size if min_size > 0 else int(ceil(size * 0.8)))
	var px := size
	var h := font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, area.x, px).y
	while px > lo and h > area.y:
		px -= 1
		h = font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, area.x, px).y
	var cut := s
	while h > area.y and " " in cut:
		cut = cut.substr(0, cut.rfind(" "))
		h = font.get_multiline_string_size(cut + " …", HORIZONTAL_ALIGNMENT_LEFT, area.x, px).y
	return [s if cut == s else cut + " …", px, h]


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


## Schreibmarke hinter dem Text eines Labels (Eingabefelder): ein gezeichneter Strich in Schriftfarbe statt
## eines angehängten Zeichens. Die Spielschrift hat kein Zeichen dafür, sonst erschiene ein Ersatzkästchen.
static func set_caret(l: Label, on: bool) -> void:
	l.set_meta("caret", on)
	var cb := _draw_caret.bind(l)
	if not l.draw.is_connected(cb):
		l.draw.connect(cb)
	l.queue_redraw()


static func _draw_caret(l: Label) -> void:
	if not l.get_meta("caret", false):
		return
	var font := l.get_theme_font("font")
	if font == null:
		return
	var fs := l.get_theme_font_size("font_size")
	var shown := l.atr(l.text)
	if l.uppercase:
		shown = TextServerManager.get_primary_interface().string_to_upper(shown, TranslationServer.get_locale())
	var area := Rect2(Vector2.ZERO, l.size)
	var sb := l.get_theme_stylebox("normal")
	if sb != null:
		area = area.grow_individual(-sb.get_margin(SIDE_LEFT), -sb.get_margin(SIDE_TOP), -sb.get_margin(SIDE_RIGHT), -sb.get_margin(SIDE_BOTTOM))
	var w := minf(font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, area.size.x)
	var cw := maxf(2.0, roundf(fs * 0.07))
	var gap := roundf(fs * 0.08)
	var x := area.position.x + gap
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += floorf((area.size.x - w) * 0.5) + w
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += area.size.x
		_:
			x += w
	x = minf(x, area.end.x - cw)
	var h := font.get_height(fs)
	var top := area.position.y
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			top += floorf((area.size.y - h) * 0.5)
		VERTICAL_ALIGNMENT_BOTTOM:
			top += area.size.y - h
	var asc := font.get_ascent(fs)
	var y0 := top + asc * 0.12
	var y1 := top + asc + font.get_descent(fs) * 0.45
	l.draw_rect(Rect2(roundf(x), roundf(y0), cw, roundf(y1 - y0)), l.get_theme_color("font_color"))


## Die eine Hauptaktion (z. B. „Zug beenden“): Blattgold, Schrift INK_ON_GOLD.
static func primary_box(state := "normal", radius := R_M) -> StyleBox:
	return button_box(state, radius, "haupt")


## Früher Messing-Beschläge an den Ecken; der Kartentisch hat keine Nieten. Bleibt als leerer Aufruf bestehen.
static func draw_corner_studs(_ci: CanvasItem, _rect: Rect2, _inset := 7.0, _r := 3.2) -> void:
	pass


## Menü-Tafel im Kit (Hauptmenü, Optionen, Pause, Testpartie): Tafel mit Doppellinie.
static func menu_panel(panel: Control, accent: Color = GOLD, margin := Vector2(26, 18)) -> void:
	panel.add_theme_stylebox_override("panel", frame_box(BRASS if accent == GOLD else accent, WOOD, 3, R_L, margin))


## Früher Beschläge an den Ecken von panel; ohne Wirkung (siehe draw_corner_studs).
static func studs(_panel: Control) -> void:
	pass


## Zeile einer Liste (Optionen, Testpartie): gewählt wie ein gewählter Knopf, sonst ein leises Feld.
static func row_box(selected: bool) -> StyleBox:
	var key := "row|%s" % selected
	if _boxes.has(key):
		return _boxes[key]
	var s: KtBox
	if selected:
		s = button_box("focus").duplicate()
	else:
		s = KtBox.new()
		s.bg_color = Color(LEATHER, 0.35)
		s.edge_shade = 0.0
		s.border_color = Color(BRASS_DARK, 0.6)
		s.border_width = 0.8
		s.corner = R_M
		s.shadow_size = 0.0
		s.grain = 0.0
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	_boxes[key] = s
	return s


## Zeile, die die Tafel abschließt und weiterführt („Weiter“): sieht auch ungewählt wie ein Knopf aus, damit der
## Hauptschritt nicht die blasseste Zeile ist. Gleiche Innenabstände wie row_box, also gleiche Zeilenhöhe.
static func row_button_box(selected: bool) -> StyleBox:
	if selected:
		return row_box(true)
	if _boxes.has("rowbtn"):
		return _boxes["rowbtn"]
	var s: KtBox = button_box("normal").duplicate()
	s.shadow_size = 0.0
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	_boxes["rowbtn"] = s
	return s


## Textfarbe in einer Listenzeile (gewählt helles Gold, sonst Pergament).
static func row_text_color(selected: bool) -> Color:
	return FOCUS_TEXT if selected else PARCHMENT


## Label im Kit: Größe, Farbe und Schrift nach Hierarchie (kind = "heading", "subhead", "mark", "body", "small",
## "number", "note"). Überschriften und Marken stehen in Cinzel-Versalien, Notizen in Alegreya kursiv.
static func label(text: String, kind := "body", color: Color = PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	match kind:
		"heading":
			l.uppercase = true
			l.add_theme_font_override("font", font_title())
			l.add_theme_font_size_override("font_size", fs(FS_HEADING))
		"subhead":
			l.uppercase = true
			l.add_theme_font_override("font", font_title())
			l.add_theme_font_size_override("font_size", fs(FS_SUBHEAD))
		"mark":
			l.uppercase = true
			l.add_theme_font_override("font", font_title())
			l.add_theme_font_size_override("font_size", fs(FS_SMALL))
		"number":
			l.add_theme_font_override("font", font_bold())
			l.add_theme_font_size_override("font_size", fs(FS_NUMBER))
		"note":
			l.add_theme_font_override("font", font_italic())
			l.add_theme_font_size_override("font_size", fs(FS_SMALL))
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
## Höhe von Kopf- und Fußband im Spiel (Kartentisch: 66 und 56 bei 1080 Zeilen; hier etwas knapper, damit die
## Spielertafeln auch bei UI 125 % über der Leiste bleiben).
const HEAD_BAND_H := 38.0
const FOOT_BAND_H := 34.0
const BAND_ALPHA := 0.9
## Zweite, leise Linie im Band (Abstand zur Haarlinie, Deckkraft) und weicher Schatten vom Band aufs Spielbild
## (Höhe, Deckkraft): Das Band liegt wie eine Leiste über dem Brett, statt hart abzuschneiden.
const BAND_INNER_GAP := 3.0
const BAND_INNER_ALPHA := 0.45
const BAND_SHADE_H := 7.0
const BAND_SHADE_ALPHA := 0.34


## Kopf- (top) oder Fußband: Tinte mit 90 % Deckkraft, zur Bildmitte hin eine goldene Haarlinie, davor eine leise
## zweite Linie (Doppellinie wie an den Tafeln) und ein weicher Schatten aufs Spielbild; über die ganze Breite.
static func band(top: bool, height: float) -> Panel:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK_BAND, BAND_ALPHA)
	sb.border_color = GOLD_SHADE
	if top:
		sb.border_width_bottom = 1
	else:
		sb.border_width_top = 1
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
	if top:
		p.offset_bottom = height
	else:
		p.offset_top = -height
	p.draw.connect(func(): _draw_band(p, top))
	return p


## Zierde des Bands: leise zweite Linie innen, weicher Schatten außen (zeichnet außerhalb der Fläche, ohne Layout).
static func _draw_band(p: Panel, top: bool) -> void:
	var w := p.size.x
	var edge := p.size.y if top else 0.0
	var inward := -1.0 if top else 1.0
	var y := edge + inward * (BAND_INNER_GAP + 0.5)
	p.draw_line(Vector2(0, y), Vector2(w, y), Color(GOLD_SHADE, BAND_INNER_ALPHA), 1.0)
	# Negative Höhe spiegelt den Verlauf: unter dem Kopfband nach unten, über dem Fußband nach oben auslaufend.
	p.draw_texture_rect(_band_shade_texture(), Rect2(0, edge, w, -inward * BAND_SHADE_H), false, Color(1, 1, 1, BAND_SHADE_ALPHA))


## Vertiefung: weicher Schatten von der Oberkante nach innen (depth Pixel, Deckkraft alpha) über rect. Für Bilder
## und Anzeigen, die in einer geprägten Fläche liegen: Erhabenes bedient man, Vertieftes sieht man an.
static func draw_inset_shade(ci: CanvasItem, rect: Rect2, depth: float, alpha: float) -> void:
	ci.draw_texture_rect(_band_shade_texture(), Rect2(rect.position, Vector2(rect.size.x, minf(depth, rect.size.y))), false, Color(1, 1, 1, alpha))


## Senkrechter Verlauf in Tinte: oben deckend, nach unten weich auslaufend.
static func _band_shade_texture() -> Texture2D:
	if not _textures.has("band_shade"):
		var g := Gradient.new()
		g.set_color(0, Color(INK_BAND, 1.0))
		g.set_color(1, Color(INK_BAND, 0.0))
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 16
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
		_textures["band_shade"] = t
	return _textures["band_shade"]


## Deckkraft des Kartenrands in den Bildecken (Kartentisch: Spielwelt leicht gedämpft).
const VIGNETTE_ALPHA := 0.3


## Kartenrand: weiche dunkle Vignette in Tinte über dem Spielbild, in der Mitte klar. Ein Bild, kein Shader.
static func vignette() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(INK_BAND, 0.0), Color(INK_BAND, 0.0), Color(INK_BAND, VIGNETTE_ALPHA)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 1.0)
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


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


## Text in Versalien für Cinzel, die selbst gezeichnet wird (_draw): nach Sprache, ß wird SS (Cinzel hat kein ẞ).
static func caps(text: String) -> String:
	return TextServerManager.get_primary_interface().string_to_upper(text, TranslationServer.get_locale()).replace("ß", "SS").replace("ẞ", "SS")  # i18n: aus


## Trenner (KtArt.divider) unter dem Kopf einer Tafel: aus dem draw-Signal eines Labels in Cinzel-Versalien.
## Er steht mittig unter der letzten Zeile, im Raum der fehlenden Unterlängen, und ändert keine Größe.
static func draw_head_divider(l: Label) -> void:
	# Mehrzeilige Köpfe (lange Fragen) bekommen keinen Trenner: unter der letzten Zeile ist kein freier Raum.
	if l.text == "" or not l.visible or l.get_line_count() > 1:
		return
	var font := l.get_theme_font("font")
	var fsz := l.get_theme_font_size("font_size")
	var shown := l.atr(l.text)
	var tw := font.get_string_size(shown.to_upper() if l.uppercase else shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var w := roundf(clampf(tw + 48.0, 160.0, l.size.x))
	var tex: Texture2D = load("res://scripts/ui/kt_art.gd").divider(w)
	# Abstand zur Schrift: Die Raute darf keinen Buchstaben berühren (Füße von R und S reichen unter die Grundlinie).
	var y := l.size.y - font.get_descent(fsz) + 1.0 + maxf(2.5, roundf(fsz * 0.1))
	l.draw_texture_rect(tex, Rect2((l.size.x - w) * 0.5, y, w, 13.33), false)


## Volksfarben als Tusche auf Pergament (Punkteverlauf der Siegtafel): Blau und Orange abgedunkelt, damit sie auf
## dem hellen Grund stehen; dazu je Volk ein eigenes Strichmuster (Strich, Lücke, … in Pixeln bei 720 Zeilen; leer =
## durchgezogen), damit die Linien auch ohne Farbe unterscheidbar sind (Designkonzept 2).
const PEOPLE_INK := {"handelsliga": Color("#b5540f"), "bergvolk": Color("#76132F"), "waldlaeufer": Color("#A8365F"), "seefahrerbund": Color("#2A5AA0")}  # i18n: aus
const PEOPLE_DASH := {"handelsliga": [8.0, 2.7, 2.0, 2.7], "bergvolk": [6.0, 2.7], "waldlaeufer": [], "seefahrerbund": [2.0, 2.7]}  # i18n: aus
