extends Control
## Anzeige über dem Brett: Spielerleiste, Hinweis, Protokoll, eigene Hand, Aktionsbereich und Überblendungen.
## Zeigt nur, was game_screen.gd freigibt; verdeckte Karten anderer Spieler erscheinen nur als Anzahl.

## Für Effekte (scripts/view/fx.gd): die Abdeckung „… ist am Zug“ wurde gezeigt.
signal overlay_shown(overlay: Control, panel: Control, color: Color)

const Res = preload("res://scripts/core/res.gd")
const VolkSymbol = preload("res://scripts/ui/volk_symbol.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

const ACCENT := Color(0.81, 0.68, 0.38)  # gedeckt (docs/stil.md)
## Ränder (links, oben, rechts, unten), in die die Insel gesetzt wird (board_view.fit_margins): links die
## Spalte mit Hinweis und Protokoll (12+330+8), oben die Spielerleiste (10+92+8), unten Handkarten,
## Aktionsleiste und Tastenhinweis (siehe Positionen unten). Rechts ist frei.
## Auswahlfenster rechts (Handel, Abwerfen …) liegen in der Partie über dem Meer bzw. dem Inselrand, damit
## die Kamera nicht bei jedem Fenster springt.
const BOARD_MARGINS: Array = [350.0, 126.0, 12.0, 116.0]
## Tutorial: rechts steht immer ein Menü (Aktionsbereich 372+8 breit).
const BOARD_MARGINS_TUTORIAL: Array = [350.0, 126.0, 380.0, 116.0]
## Ruheplatz der Würfel (board_view.dice_rest) neben der Insel, damit Würfel und Summe nie Felder verdecken:
## in der Partie links unter dem Protokoll, im Tutorial rechts (links steht dort der Erklärtext).
const DICE_REST := Vector2(150.0, 138.0)
const DICE_REST_TUTORIAL := Vector2(-170.0, 160.0)
## Unterer Rand, eine Zeile: links Handkarten (12..352), rechts daneben die Aktionsleiste (-108..-40),
## darunter der Tastenhinweis (-30..-4).
const BAR_TOP := -108.0
const BAR_BOTTOM := -40.0
const HAND_W := 340.0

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
var _bar_area: MarginContainer
var _hint: Label
var _toast: Label
var _toast_timer := 0.0
## Große Augensumme nach dem Würfeln (1 s, bei 7 rot umrandet).
var _roll_sum: Label
## „A: Würfeln“ groß unter den schwebenden Würfeln (show_dice_call).
var _dice_call: Label
var _dice_call_anchor := Callable()
var _roll_timer := 0.0
## Liefert die Würfelposition im Bild; die Summe folgt ihr, solange sie sichtbar ist.
var _roll_anchor := Callable()
var _overlay: ColorRect
var _overlay_panel: PanelContainer
var _overlay_symbol
var _overlay_title: Label
var _overlay_text: Label


## Holzpaneel (ui_theme) mit den knappen HUD-Innenrändern, damit die Leisten so hoch bleiben wie bisher
## (BOARD_MARGINS). Kopie, weil wood_panel() Styleboxen zwischenspeichert und teilt.
static func wood(border := ACCENT, width := 2, opacity := 0.94, tint := Color(0, 0, 0, 0), margin_x := 12, margin_y := 8) -> StyleBoxTexture:
	var sb: StyleBoxTexture = UITheme.wood_panel(border, opacity, width, tint).duplicate()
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
	log_panel.add_theme_stylebox_override("panel", wood(UITheme.PANEL_BORDER, 2, 0.72))
	_log = Label.new()
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.custom_minimum_size = Vector2(306, 0)
	_log.add_theme_font_size_override("font_size", 17)
	log_panel.add_child(_log)
	left.add_child(log_panel)

	_action_area = VBoxContainer.new()
	_action_area.anchor_left = 1.0
	_action_area.anchor_right = 1.0
	_action_area.offset_left = -372
	_action_area.offset_right = -12
	_action_area.offset_top = 112
	add_child(_action_area)

	# Handkarten links unten neben der Aktionsleiste: fünf Rohstoffe mit Anzahl, darunter Entwicklungskarten.
	_hand_panel = PanelContainer.new()
	_hand_panel.anchor_top = 1.0
	_hand_panel.anchor_bottom = 1.0
	_hand_panel.offset_left = 12
	_hand_panel.offset_right = 12 + HAND_W
	_hand_panel.offset_top = BAR_TOP
	_hand_panel.offset_bottom = BAR_BOTTOM
	_hand_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hand_panel.add_theme_stylebox_override("panel", wood(ACCENT, 2, 0.94, Color(0, 0, 0, 0), 8, 5))
	var hand_box := VBoxContainer.new()
	hand_box.add_theme_constant_override("separation", 3)
	_hand_title = Label.new()
	_hand_title.visible = false  # wer am Zug ist, zeigt die Spielerleiste oben
	hand_box.add_child(_hand_title)
	_hand_res = HBoxContainer.new()
	_hand_res.add_theme_constant_override("separation", 4)
	hand_box.add_child(_hand_res)
	_hand_dev = Label.new()
	_hand_dev.add_theme_font_size_override("font_size", 15)
	# Vollständige Liste: bricht um, das Feld wächst nach oben (auch mit Controller ganz lesbar).
	_hand_dev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hand_dev.custom_minimum_size = Vector2(HAND_W - 20, 0)
	hand_box.add_child(_hand_dev)
	_hand_panel.add_child(hand_box)
	add_child(_hand_panel)

	# Aktionsleiste (ActionBar) über die ganze Breite unten.
	_bar_area = MarginContainer.new()
	_bar_area.anchor_top = 1.0
	_bar_area.anchor_bottom = 1.0
	_bar_area.anchor_right = 1.0
	_bar_area.offset_left = 20 + HAND_W
	_bar_area.offset_right = -12
	_bar_area.offset_top = BAR_TOP
	_bar_area.offset_bottom = BAR_BOTTOM
	_bar_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_area)

	_hint = Label.new()
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.anchor_right = 1.0
	_hint.offset_left = 12
	_hint.offset_top = -30
	_hint.offset_right = -12
	_hint.offset_bottom = -4
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	_toast.offset_top = BAR_TOP - 62
	_toast.offset_bottom = BAR_TOP - 12
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	# Ereignis-Hinweis: Holz mit roter Lasur und warmem Rand, damit er sich vom Rest abhebt.
	_toast.add_theme_stylebox_override("normal", wood(UITheme.WARN, 3, 0.97, Color(0.75, 0.12, 0.05, 0.35), 18, 8))
	_toast.visible = false
	add_child(_toast)

	_roll_sum = Label.new()
	_roll_sum.name = "RollSum"
	# Steht über den Würfeln (show_roll); 48 px bei 720 = 72 px bei 1080.
	_roll_sum.size = Vector2(110, 76)
	_roll_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll_sum.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_roll_sum.add_theme_font_override("font", UITheme.font_bold())
	_roll_sum.add_theme_font_size_override("font_size", 48)
	_roll_sum.visible = false
	add_child(_roll_sum)

	_dice_call = Label.new()
	_dice_call.name = "DiceCall"
	_dice_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_call.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dice_call.add_theme_font_override("font", UITheme.font_bold())
	_dice_call.add_theme_font_size_override("font_size", 30)
	_dice_call.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_dice_call.add_theme_stylebox_override("normal", wood(UITheme.GOLD, 3, 0.97, Color(0, 0, 0, 0), 18, 6))
	_dice_call.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dice_call.visible = false
	add_child(_dice_call)

	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.05, 0.04, 0.03, 0.82)
	_overlay.visible = false
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.add_theme_stylebox_override("panel", wood(UITheme.GOLD, 3, 0.97, Color(0, 0, 0, 0), 28, 20))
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
	if _dice_call.visible:
		_place_dice_call()
		# Sanftes Pulsieren (heller/dunkler, immer deckend): lädt zum Würfeln ein.
		var v := 0.9 + 0.1 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
		_dice_call.modulate = Color(v, v, v, 1.0)
	if _roll_timer > 0.0:
		_roll_timer -= delta
		_place_roll_sum()
		if _roll_timer <= 0.0:
			_roll_sum.visible = false


# --- Spielerleiste -------------------------------------------------------------

## Beim Partiestart (Ladezeit): Holztafeln in den Volksfarben einmal erzeugen. Jede neue Farbe wird
## Pixel für Pixel gemalt (25–50 ms); ohne Vorwärmen ruckelt sonst der erste Zug jedes Volks.
func prewarm(game) -> void:
	var clear := Color(0, 0, 0, 0)
	for p in game.players:
		UITheme.wood_panel(p.color(), 0.92, 4, Color(p.color(), 0.14))  # Banner am Zug
		UITheme.wood_panel(p.color(), 0.97, 4)  # Effekt-Banner (Handelsweg, Wache)
	UITheme.wood_panel(Color("#b3261e"), 0.97, 5, clear)  # Würfelsumme 7
	UITheme.wood_panel(Color("#8fa3c9"), 0.97, 4)  # Sturm-Banner
	UITheme.wood_panel(UITheme.PANEL_BORDER, 0.92, 2, clear)  # Banner, nicht am Zug
	UITheme.wood_panel(ACCENT, 0.95, 2, clear)  # Aktionsleiste


func update_players(game) -> void:
	for c in _players_row.get_children():
		c.queue_free()
	var w := clampf((get_viewport_rect().size.x - 24 - 8 * (game.players.size() - 1)) / game.players.size(), 220, 320)
	for p in game.players:
		var is_active: bool = p.index == game.active
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(w, 92)
		# Am Zug: Rand in Volksfarbe und ein Hauch Volksfarbe im Holz (wie die Lobby-Karten).
		panel.add_theme_stylebox_override("panel", wood(p.color() if is_active else UITheme.PANEL_BORDER, 4 if is_active else 2, 0.92, Color(p.color(), 0.14) if is_active else Color(0, 0, 0, 0)))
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
	_hand_title.text = "Karten %s:" % pl.display_name()
	for c in _hand_res.get_children():
		c.queue_free()
	for r in Res.COUNT:
		# Keine Karte dieser Sorte: Kachel deckend zurücknehmen (Text bleibt lesbar), Symbol blasser.
		var empty: bool = pl.res[r] == 0
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", UITheme.res_tile(Res.COLORS[r], false, 3, empty))
		cell.custom_minimum_size = Vector2(62, 0)
		cell.tooltip_text = Res.NAMES[r]
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		var icon := _res_icon(r, 26)
		if empty:
			icon.modulate = Color(1, 1, 1, 0.5)
		row.add_child(icon)
		var l := Label.new()
		l.text = str(pl.res[r])
		UITheme.res_text(l, 22, Res.COLORS[r], empty)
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
	_hand_dev.text = "Entwicklung: " + (", ".join(parts) if not parts.is_empty() else "keine")
	_hand_dev.tooltip_text = _hand_dev.text


func hide_hand() -> void:
	_hand_panel.visible = false


# --- Texte -----------------------------------------------------------------------

func set_prompt(text: String) -> void:
	_prompt.text = text


func set_hint(text: String) -> void:
	_hint.text = text


func add_log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > 5:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


func clear_log() -> void:
	_log_lines.clear()
	_log.text = ""


func hide_toast() -> void:
	_toast.visible = false
	_toast_timer = 0.0


## Zeigt die gewürfelte Summe groß über den Würfeln; eine 7 (Sturm) bekommt einen roten Rahmen.
## storm: eine 7 rot hervorheben (aus beim Startwurf, dort ist die 7 nur eine Zahl).
func show_roll(sum: int, anchor := Callable(), seconds := 1.0, storm := true) -> void:
	_roll_anchor = anchor
	_place_roll_sum()
	_roll_sum.text = str(sum)
	var red := Color("#b3261e")
	var seven := sum == 7 and storm
	_roll_sum.add_theme_stylebox_override("normal", wood(red if seven else UITheme.GOLD, 5 if seven else 3, 0.97, Color(0, 0, 0, 0), 10, 2))
	_roll_sum.add_theme_color_override("font_color", Color("#ffd9d4") if seven else UITheme.PARCHMENT)
	_roll_sum.visible = true
	_roll_timer = seconds


## Hinweis zum Würfeln groß unter den schwebenden Würfeln; anchor liefert den Bildpunkt (BoardView.dice_call_pos).
func show_dice_call(text: String, anchor := Callable()) -> void:
	_dice_call.text = text
	_dice_call.size = Vector2.ZERO
	_dice_call_anchor = anchor
	_dice_call.visible = true
	_place_dice_call()


func hide_dice_call() -> void:
	_dice_call.visible = false


func dice_call_text() -> String:
	return _dice_call.text if _dice_call.visible else ""


func _place_dice_call() -> void:
	var vp := get_viewport_rect().size
	var at: Vector2 = _dice_call_anchor.call() if _dice_call_anchor.is_valid() else Vector2.INF
	if at == Vector2.INF:
		at = vp * 0.5 + Vector2(0, 90)
	var sz := _dice_call.get_combined_minimum_size()
	_dice_call.size = sz
	_dice_call.position = (at - Vector2(sz.x * 0.5, 0)).clamp(Vector2.ZERO, (vp - sz).max(Vector2.ZERO))


func _place_roll_sum() -> void:
	var at: Vector2 = _roll_anchor.call() if _roll_anchor.is_valid() else Vector2.INF
	if at == Vector2.INF:
		at = get_viewport_rect().size - Vector2(140, 170)
	var pos := at - Vector2(_roll_sum.size.x * 0.5, _roll_sum.size.y + 56)
	var vp := get_viewport_rect().size
	_roll_sum.position = pos.clamp(Vector2.ZERO, (vp - _roll_sum.size).max(Vector2.ZERO))


func toast(text: String, seconds := 2.5) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer = seconds


# --- Aktionsbereich ------------------------------------------------------------

## Zeigt ein Auswahlfenster rechts (Handel, Abwerfen …) oder – bar = true – eine Aktionsleiste unten.
## null räumt beide Plätze. Gibt zurück, ob rechts ein Fenster offen ist.
func set_action(widget: Control, bar := false) -> bool:
	for area in [_action_area, _bar_area]:
		for c in area.get_children():
			area.remove_child(c)
			c.queue_free()
	if widget == null:
		return false
	if widget is PanelContainer:
		widget.add_theme_stylebox_override("panel", wood(ACCENT, 2, 0.95, Color(0, 0, 0, 0), 10, 6) if bar else wood(ACCENT, 2))
	(_bar_area if bar else _action_area).add_child(widget)
	return not bar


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
	overlay_shown.emit(_overlay, _overlay_panel, symbol_color)


func hide_overlay() -> void:
	_overlay.visible = false


func overlay_visible() -> bool:
	return _overlay.visible


## Für Effekte: Bildschirmrechteck des Banners von Spieler i (leer, solange es nicht angeordnet ist).
func player_rect(i: int) -> Rect2:
	if _players_row == null:
		return Rect2()
	# Aus der Leiste berechnet: frisch neu aufgebaute Banner sind im selben Frame noch nicht angeordnet.
	var k := 0
	for c in _players_row.get_children():
		if c.is_queued_for_deletion():
			continue
		if k == i:
			var w: float = (c as Control).custom_minimum_size.x
			var sep := _players_row.get_theme_constant("separation")
			var h: float = (c as Control).custom_minimum_size.y
			return Rect2(_players_row.global_position + Vector2(i * (w + sep), 0), Vector2(w, h))
		k += 1
	return Rect2()


## Für Effekte: Bildschirmrechteck der eigenen Hand (leer, wenn sie verborgen ist).
func hand_rect() -> Rect2:
	return _hand_panel.get_global_rect() if _hand_panel != null and _hand_panel.visible else Rect2()
