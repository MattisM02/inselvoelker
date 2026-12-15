extends Control
## Anzeige über dem Brett: Spielerleiste, Hinweis, Protokoll, eigene Hand, Aktionsbereich und Überblendungen.
## Zeigt nur, was game_screen.gd freigibt; verdeckte Karten anderer Spieler erscheinen nur als Anzahl.

const Res = preload("res://scripts/core/res.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

const PANEL_BG := Color(0.13, 0.09, 0.06, 0.88)
const ACCENT := Color(0.95, 0.75, 0.35)
## Ränder (links, oben, rechts, unten), die Spielerleiste, linke Spalte, Aktionsbereich und Handkarten
## belegen – das Brett wird in den Rest gesetzt (board_view.fit_margins). Bei Änderungen an den
## Positionen unten mitziehen: links 12+330+8, oben 10+92+8, rechts 372+8, unten 150+8.
const BOARD_MARGINS: Array = [350.0, 110.0, 380.0, 158.0]

var _players_row: HBoxContainer
var _player_cards: Array = []
var _prompt: Label
var _log: Label
var _log_lines: Array = []
var _hand_panel: PanelContainer
var _hand_title: Label
var _hand_res: HBoxContainer
var _hand_dev: Label
var _action_area: VBoxContainer
var _hint: Label
var _toast: Label
var _toast_timer := 0.0
var _overlay: ColorRect
var _overlay_panel: PanelContainer
var _overlay_symbol
var _overlay_title: Label
var _overlay_text: Label


static func panel_style(bg := PANEL_BG, border := Color(0, 0, 0, 0), width := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if width > 0:
		sb.border_color = border
		sb.set_border_width_all(width)
	return sb


## Holzpaneel (ui_theme) mit den knappen HUD-Innenrändern, damit die Leisten so hoch bleiben wie bisher
## (BOARD_MARGINS). Kopie, weil wood_panel() Styleboxen zwischenspeichert und teilt.
static func wood(border := ACCENT, width := 2, opacity := 0.94, nails := true, tint := Color(0, 0, 0, 0), margin_x := 12, margin_y := 8) -> StyleBoxTexture:
	var sb: StyleBoxTexture = UITheme.wood_panel(border, opacity, width, nails, tint).duplicate()
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_players_row = HBoxContainer.new()
	_players_row.position = Vector2(12, 10)
	_players_row.add_theme_constant_override("separation", 8)
	add_child(_players_row)

	var left := VBoxContainer.new()
	left.position = Vector2(12, 112)
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	var prompt_panel := PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", wood(ACCENT, 2))
	_prompt = Label.new()
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.custom_minimum_size = Vector2(306, 0)
	_prompt.add_theme_font_size_override("font_size", 21)
	prompt_panel.add_child(_prompt)
	left.add_child(prompt_panel)
	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", wood(UITheme.PANEL_BORDER, 2, 0.78, false))
	_log = Label.new()
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.custom_minimum_size = Vector2(306, 0)
	_log.add_theme_font_size_override("font_size", 18)
	_log.modulate = Color(1, 1, 1, 0.92)
	log_panel.add_child(_log)
	left.add_child(log_panel)

	_action_area = VBoxContainer.new()
	_action_area.anchor_left = 1.0
	_action_area.anchor_right = 1.0
	_action_area.offset_left = -372
	_action_area.offset_right = -12
	_action_area.offset_top = 112
	add_child(_action_area)

	_hand_panel = PanelContainer.new()
	_hand_panel.anchor_top = 1.0
	_hand_panel.anchor_bottom = 1.0
	_hand_panel.offset_left = 12
	_hand_panel.offset_top = -150
	_hand_panel.offset_bottom = -40
	_hand_panel.add_theme_stylebox_override("panel", wood(ACCENT, 2))
	var hand_box := VBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 4)
	_hand_title = Label.new()
	_hand_title.add_theme_font_size_override("font_size", 18)
	hand_box.add_child(_hand_title)
	_hand_res = HBoxContainer.new()
	_hand_res.add_theme_constant_override("separation", 6)
	hand_box.add_child(_hand_res)
	_hand_dev = Label.new()
	_hand_dev.add_theme_font_size_override("font_size", 18)
	hand_box.add_child(_hand_dev)
	_hand_panel.add_child(hand_box)
	add_child(_hand_panel)

	_hint = Label.new()
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.anchor_right = 1.0
	_hint.offset_left = 12
	_hint.offset_top = -34
	_hint.offset_right = -12
	_hint.offset_bottom = -6
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	add_child(_hint)

	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -330
	_toast.offset_right = 330
	_toast.offset_top = -210
	_toast.offset_bottom = -160
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	# Ereignis-Hinweis: Holz mit roter Lasur und warmem Rand, damit er sich vom Rest abhebt.
	_toast.add_theme_stylebox_override("normal", wood(UITheme.WARN, 3, 0.97, true, Color(0.75, 0.12, 0.05, 0.35), 18, 8))
	_toast.visible = false
	add_child(_toast)

	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.05, 0.04, 0.03, 0.82)
	_overlay.visible = false
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.add_theme_stylebox_override("panel", wood(UITheme.GOLD, 3, 0.97, true, Color(0, 0, 0, 0), 28, 20))
	center.add_child(_overlay_panel)
	var ob := VBoxContainer.new()
	ob.alignment = BoxContainer.ALIGNMENT_CENTER
	ob.add_theme_constant_override("separation", 12)
	ob.custom_minimum_size = Vector2(560, 0)
	_overlay_panel.add_child(ob)
	_overlay_symbol = VolkSymbol.new()
	_overlay_symbol.custom_minimum_size = Vector2(64, 64)
	_overlay_symbol.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ob.add_child(_overlay_symbol)
	_overlay_title = Label.new()
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_title.add_theme_font_size_override("font_size", 34)
	_overlay_title.add_theme_font_override("font", UITheme.font_title())
	_overlay_title.add_theme_color_override("font_color", UITheme.GOLD)
	_overlay_title.add_theme_color_override("font_outline_color", UITheme.INK)
	_overlay_title.add_theme_constant_override("outline_size", 6)
	ob.add_child(_overlay_title)
	_overlay_text = Label.new()
	_overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_text.add_theme_font_size_override("font_size", 22)
	ob.add_child(_overlay_text)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.visible = false


# --- Spielerleiste -------------------------------------------------------------

func update_players(game) -> void:
	for c in _players_row.get_children():
		c.queue_free()
	var w := clampf((get_viewport_rect().size.x - 24 - 8 * (game.players.size() - 1)) / game.players.size(), 220, 320)
	for p in game.players:
		var is_active: bool = p.index == game.active
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(w, 92)
		# Am Zug: Rand in Volksfarbe und ein Hauch Volksfarbe im Holz (wie die Lobby-Karten).
		panel.add_theme_stylebox_override("panel", wood(p.color() if is_active else UITheme.PANEL_BORDER, 4 if is_active else 2, 0.92, is_active, Color(p.color(), 0.14) if is_active else Color(0, 0, 0, 0)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var sym = VolkSymbol.new()
		sym.shape = str(p.people.get("symbol", "circle"))
		sym.color = p.color()
		sym.custom_minimum_size = Vector2(36, 36)
		sym.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sym)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		var name_l := Label.new()
		name_l.text = "%s   %d SP" % [p.display_name(), game.public_vp(p.index)]
		name_l.add_theme_font_size_override("font_size", 20)
		col.add_child(name_l)
		var line2 := Label.new()
		line2.text = "Karten %d · Entw. %d · Wächter %d" % [p.card_count(), p.dev_cards.size(), p.played_guards]
		line2.add_theme_font_size_override("font_size", 16)
		col.add_child(line2)
		var extras: Array[String] = []
		if game.longest_road_holder == p.index:
			extras.append("Handelsweg")
		if game.largest_army_holder == p.index:
			extras.append("Wache")
		var cd: int = game.ability_cooldown(p.index)
		if cd > 0:
			var left: int = cd - int(p.ability_charge)
			extras.append("%s: %s" % [p.ability().get("name", ""), "bereit" if left <= 0 else "in %d" % left])
		var line3 := Label.new()
		line3.text = " · ".join(extras)
		line3.add_theme_font_size_override("font_size", 16)
		line3.modulate = Color(1, 0.88, 0.6)
		col.add_child(line3)
		row.add_child(col)
		panel.add_child(row)
		_players_row.add_child(panel)


# --- Hand ------------------------------------------------------------------------

static func _res_icon(r: int, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Res.icon(r)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func show_hand(game, p: int) -> void:
	if p < 0:
		_hand_panel.visible = false
		return
	_hand_panel.visible = true
	var pl = game.players[p]
	_hand_title.text = "Deine Karten – %s" % pl.display_name()
	for c in _hand_res.get_children():
		c.queue_free()
	for r in Res.COUNT:
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", panel_style(Res.COLORS[r].darkened(0.3)))
		cell.custom_minimum_size = Vector2(108, 0)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		row.add_child(_res_icon(r, 28))
		var l := Label.new()
		l.text = "%s  %d" % [Res.NAMES[r], pl.res[r]]
		l.add_theme_font_size_override("font_size", 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(l)
		cell.add_child(row)
		_hand_res.add_child(cell)
	var counts := {}
	for c in pl.dev_cards:
		var key: String = c.type
		if int(c.turn) >= game.turn_number and c.type != "victory_point":
			key += "*"
		counts[key] = counts.get(key, 0) + 1
	var parts: Array[String] = []
	for k in counts:
		var t: String = k.trim_suffix("*")
		parts.append("%dx %s%s" % [counts[k], Res.DEV_NAMES[t], " (neu)" if k.ends_with("*") else ""])
	_hand_dev.text = "Entwicklungskarten: " + (", ".join(parts) if not parts.is_empty() else "keine")


func hide_hand() -> void:
	_hand_panel.visible = false


# --- Texte -----------------------------------------------------------------------

func set_prompt(text: String) -> void:
	_prompt.text = text


func set_hint(text: String) -> void:
	_hint.text = text


func add_log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > 7:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.text = ""


func hide_toast() -> void:
	_toast.visible = false
	_toast_timer = 0.0


func toast(text: String, seconds := 2.5) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer = seconds


# --- Aktionsbereich ------------------------------------------------------------

func set_action(widget: Control) -> void:
	for c in _action_area.get_children():
		_action_area.remove_child(c)
		c.queue_free()
	if widget:
		if widget is PanelContainer:
			widget.add_theme_stylebox_override("panel", wood(ACCENT, 2))
		_action_area.add_child(widget)


# --- Überblendungen ---------------------------------------------------------------

## Vollbild-Abdeckung, z. B. "Handelsliga ist am Zug – A drücken".
func show_overlay(title: String, text: String, symbol_shape := "", symbol_color := Color.WHITE) -> void:
	_overlay.visible = true
	_overlay_title.text = title
	_overlay_text.text = text
	_overlay_symbol.visible = symbol_shape != ""
	if symbol_shape != "":
		_overlay_symbol.shape = symbol_shape
		_overlay_symbol.color = symbol_color


func hide_overlay() -> void:
	_overlay.visible = false


func overlay_visible() -> bool:
	return _overlay.visible
