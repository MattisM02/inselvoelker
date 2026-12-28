extends HBoxContainer
## Wer sitzt woran? Je Gerät ein Feld mit Controller und seinen Spielfiguren, dahinter die Zahl der Computer.
## Steht in „Neues Spiel“ (new_game_setup.gd) statt eines Satzes. Bei ungerader Verteilung ist es ein Beispiel: Wer
## sich welches Gerät teilt, wählt man in der Lobby. Maße zum Feinjustieren in den Konstanten.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")

const PAD_PX := 30.0
const FIGURE_PX := 26.0
const FIGURE_GAP := 0
const GROUP_GAP := 10
const GROUP_MARGIN := Vector2(10, 6)


## Spieler je Gerät, möglichst gleich verteilt: 3 Spieler an 2 Geräten = [2, 1].
static func groups(devices: int, players: int) -> Array:
	var out: Array = []
	for d in devices:
		out.append((players + devices - 1 - d) / devices)
	return out


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", GROUP_GAP)


func show_seats(devices: int, players: int, computers: int) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for n in groups(devices, players):
		var field := PanelContainer.new()
		field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		field.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.PANEL_BORDER, UITheme.WOOD_DARK, UITheme.BORDER, UITheme.R_M, GROUP_MARGIN))
		add_child(field)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", FIGURE_GAP)
		field.add_child(line)
		line.add_child(SymbolIcon.make("controller", PAD_PX))
		for i in int(n):
			line.add_child(SymbolIcon.make("figur", FIGURE_PX))
	if computers > 0:
		var l := UITheme.label(tr("+ %d Computer") % computers, "body", UITheme.LINEN)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(l)
