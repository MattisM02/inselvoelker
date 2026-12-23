extends HFlowContainer
## Bildtafel für Erklärungen (Tutorial): eine Reihe Kacheln aus Bildsymbol, großem Wert und kurzer
## Unterschrift – Bilder statt Erklärtext. Nur Anzeige, nicht wählbar. Bricht in die nächste Zeile um,
## wenn der Platz nicht reicht (nie breiter als das Menü daneben).
## Nutzung: PictureRow.make([{"icon": "siedlung", "big": "1", "text": "Siedlung"}, …])

const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

const TILE_W := 78.0
const ICON_PX := 38.0


static func make(tiles: Array) -> Control:
	var row = load("res://scripts/ui/picture_row.gd").new()
	row.setup(tiles)
	return row


func _init() -> void:
	alignment = FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(tiles: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for t in tiles:
		add_child(_tile(t))


func _tile(t: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(TILE_W, 0)
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := SymbolIcon.make(str(t.get("icon", "")), ICON_PX)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	if str(t.get("big", "")) != "":
		var big := Label.new()
		big.text = str(t.big)
		big.add_theme_font_override("font", UITheme.font_bold())
		big.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		big.add_theme_color_override("font_color", UITheme.GOLD)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(big)
	var cap := Label.new()
	cap.text = str(t.get("text", ""))
	cap.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	cap.add_theme_color_override("font_color", UITheme.PARCHMENT)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size = Vector2(TILE_W, 0)
	box.add_child(cap)
	return box
