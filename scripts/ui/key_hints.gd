extends RefCounted
## Tastenhinweise als Bildzeile: aus einem Hinweis in der Grundschreibweise („A: setzen · LB/RB: Zoom ·
## +: Pause“) werden Tastenbilder (ButtonGlyph, je Controller-Typ) mit kurzem Text. Für HUD, Dialoge,
## Menülisten und Überblendungen – überall dieselbe Darstellung.

const ControllerType = preload("res://scripts/ui/controller_type.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")


## Füllt row (vorher geleert) mit Tastenbildern und Texten zu base.
static func fill(row: HBoxContainer, kind: String, base: String, glyph := 26.0, font := 18, outline := false) -> void:
	# Sofort freigeben: Zeilen außerhalb des Baums (z. B. in Tests) bekämen sonst kein queue_free mehr.
	for c in row.get_children():
		row.remove_child(c)
		c.free()
	var pairs: Array = ControllerType.hint_pairs(base)
	for i in pairs.size():
		var pair: Dictionary = pairs[i]
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(16, 0)
			row.add_child(gap)
		for k in pair.keys.size():
			if k > 0:
				row.add_child(_label("/", font, true, outline))
			row.add_child(ButtonGlyph.make(kind, pair.keys[k], glyph))
		row.add_child(_label(pair.text, font, pair.keys.is_empty(), outline))


## Neue, zentrierte Zeile.
static func make(kind: String, base: String, glyph := 26.0, font := 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill(row, kind, base, glyph, font)
	return row


static func _label(text: String, font: int, dim: bool, outline: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM if dim else UITheme.PARCHMENT)
	if outline:
		l.add_theme_color_override("font_outline_color", UITheme.WOOD_DARK)
		l.add_theme_constant_override("outline_size", 6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l
