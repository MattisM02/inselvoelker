extends RefCounted
## Gemeinsames UI-Theme im Brettspiel-Look (Holz und Pergament).
## Nutzung: const UITheme := preload("res://scripts/ui/ui_theme.gd")
##          theme = UITheme.make_theme()

const WOOD_DARK := Color("#24170f")
const WOOD := Color("#3b2718")
const WOOD_LIGHT := Color("#5a3d26")
const PANEL_BG := Color(0.13, 0.085, 0.055, 0.88)
const PANEL_BORDER := Color("#8a6a3f")
const PARCHMENT := Color("#f1e4c6")
const PARCHMENT_DIM := Color("#cdb991")
const GOLD := Color("#e9c46a")
const INK := Color("#1b120b")
const WARN := Color("#ff9f6b")
const OK := Color("#9fd98b")

const FONT_SIZE := 20
const FONT_SIZE_SMALL := 18
const FONT_SIZE_TITLE := 46


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE

	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_font_size("normal_font_size", "RichTextLabel", FONT_SIZE_SMALL)

	var panel := panel_style(PANEL_BG)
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


## Abgerundetes Panel mit Rand und Innenabstand.
static func panel_style(color: Color, border: Color = PANEL_BORDER, border_width: int = 2, radius: int = 12) -> StyleBoxFlat:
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


## Tischplatte aus Holzdielen als Hintergrund (Lobby, Menüs). Aufruf aus _draw().
static func draw_table(ci: CanvasItem, size: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), WOOD_DARK)
	var plank := 64.0
	var y := 0.0
	var i := 0
	while y < size.y:
		var shade := 0.03 * float((i * 7) % 3)
		var col := WOOD.lerp(WOOD_DARK, 0.35 + shade)
		ci.draw_rect(Rect2(0, y, size.x, plank - 2), col)
		ci.draw_rect(Rect2(0, y + plank - 2, size.x, 2), Color(0, 0, 0, 0.35))
		# versetzte Stoßfugen
		var x := fmod(float(i * 397), 520.0) - 520.0
		while x < size.x:
			ci.draw_rect(Rect2(x, y, 2, plank - 2), Color(0, 0, 0, 0.22))
			x += 520.0
		y += plank
		i += 1
	# Vignette
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.18))


## „1 Karte“, „3 Karten“ – Kartenzahl mit passender Einzahl/Mehrzahl.
static func cards(n: int) -> String:
	return "%d Karte" % n if n == 1 else "%d Karten" % n
