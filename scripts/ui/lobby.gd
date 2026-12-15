extends Control
## Lobby: Spieler treten per Controller bei und wählen ihr Volk.
## Wird komplett per InputRouter-Signalen pro Gerät gesteuert (kein GUI-Fokus).

signal start_requested(seats: Array, options: Dictionary)

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const VolkSymbol := preload("res://scripts/ui/volk_symbol.gd")
const HexBoard := preload("res://scripts/core/hex_board.gd")

const BALANCE_PATH := "res://data/balance.json"
const MAX_SEATS := 4
const MIN_SEATS := 3
const KEYBOARD := -1  # entspricht InputRouter.KEYBOARD
const HINT_SECONDS := 3.0
## Wählbare Brettgrößen: Preset aus balance.json und Name in der Lobby. Der erste Eintrag ist Standard.
const BOARD_SIZES: Array = [["standard", "Normal"], ["gross", "Groß"], ["riesig", "Sehr groß"]]

var _peoples: Dictionary = {}
var _people_ids: Array = []
# Jeder Platz: {"device": int, "idx": int (Index in _people_ids), "locked": bool}
var _seats: Array = []
var _hold_to_show := false
var _board_idx := 0
## Je Eintrag aus BOARD_SIZES: {fields, harbors} oder leer, wenn das Preset fehlt oder fehlerhaft ist.
var _board_info: Array = []

var _cards: Array = []
var _option_label: Label
var _board_label: Label
var _ready_label: Label
var _hint_label: Label
var _controls_label: Label
var _hint_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make_theme()
	_load_peoples()
	_build_ui()
	InputRouter.pressed.connect(handle_pressed)
	InputRouter.device_connection.connect(_on_device_connection)
	_refresh()


## Leert alle Plätze und Optionen (z. B. nach einer beendeten Partie).
func reset() -> void:
	_seats.clear()
	_hold_to_show = false
	_board_idx = _first_valid_board()
	_show_hint("")
	_refresh()


## Aktuelle Plätze im Format von start_requested.
func get_seats() -> Array:
	var out: Array = []
	for s in _seats:
		out.append({"device": s.device, "people": _people_ids[s.idx]})
	return out


func get_options() -> Dictionary:
	return {"hold_to_show": _hold_to_show, "board": BOARD_SIZES[_board_idx][0]}


# --- Daten -------------------------------------------------------------------

func _load_peoples() -> void:
	var f := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if f == null:
		push_error("Lobby: %s nicht lesbar" % BALANCE_PATH)
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("peoples")) != TYPE_DICTIONARY:
		push_error("Lobby: 'peoples' fehlt in %s" % BALANCE_PATH)
		return
	_peoples = data["peoples"]
	_people_ids = _peoples.keys()
	_board_info.clear()
	for size in BOARD_SIZES:
		var bcfg := HexBoard.resolve_config(data.get("board", {}), size[0])
		if HexBoard.validate_config(bcfg) != "":
			_board_info.append({})
		else:
			_board_info.append({"fields": HexBoard.land_count(int(bcfg.radius)), "harbors": HexBoard.harbor_count(bcfg)})
	_board_idx = _first_valid_board()


# --- Eingabe -----------------------------------------------------------------

## Verarbeitet einen Befehl eines Geräts (verbunden mit InputRouter.pressed).
func handle_pressed(device: int, cmd: StringName) -> void:
	if not is_visible_in_tree() or _people_ids.is_empty():
		return
	var seat := _seat_for(device, cmd)
	match cmd:
		&"accept":
			if seat < 0:
				_join(device)
			elif not _seats[seat].locked:
				_lock(seat)
		&"back":
			if seat >= 0:
				if _seats[seat].locked:
					_seats[seat].locked = false
				else:
					_seats.remove_at(seat)
		&"left", &"right":
			if seat >= 0 and not _seats[seat].locked:
				_cycle(seat, -1 if cmd == &"left" else 1)
			elif _is_host(device):
				_cycle_board(-1 if cmd == &"left" else 1)
		&"y":
			if seat >= 0:
				_hold_to_show = not _hold_to_show
		&"start":
			if seat >= 0:
				_try_start()
		_:
			return
	_refresh()


## Welcher Platz gehört zu diesem Gerät für diesen Befehl? -1 = keiner.
func _seat_for(device: int, cmd: StringName) -> int:
	var mine: Array = []
	for i in _seats.size():
		if _seats[i].device == device:
			mine.append(i)
	if mine.is_empty():
		return -1
	if device != KEYBOARD or not OS.is_debug_build():
		return mine[0]
	# Debug: Tastatur darf mehrere Plätze belegen.
	var first_unlocked := -1
	for i in mine:
		if not _seats[i].locked:
			first_unlocked = i
			break
	match cmd:
		&"accept":
			return first_unlocked  # -1 => neuen Platz belegen
		&"back":
			return mine[-1]
		&"left", &"right":
			return first_unlocked
	return mine[0]


func _join(device: int) -> void:
	if _seats.size() >= MAX_SEATS:
		_show_hint("Alle %d Plätze sind belegt." % MAX_SEATS)
		return
	# Bevorzugt ein Volk, das noch niemand gewählt oder angesehen hat.
	var idx := -1
	for i in _people_ids.size():
		var used := false
		for s in _seats:
			if s.idx == i:
				used = true
				break
		if not used:
			idx = i
			break
	if idx < 0:
		for i in _people_ids.size():
			if not _locked_by_other(i, -1):
				idx = i
				break
	_seats.append({"device": device, "idx": max(idx, 0), "locked": false})
	Audio.play("join")


func _lock(seat: int) -> void:
	var idx: int = _seats[seat].idx
	if _locked_by_other(idx, seat):
		_show_hint("%s ist schon vergeben." % _people_name(idx))
		return
	_seats[seat].locked = true
	# Andere, die dasselbe Volk ansehen, weiterschieben.
	for i in _seats.size():
		if i != seat and not _seats[i].locked and _seats[i].idx == idx:
			_cycle(i, 1)


func _cycle(seat: int, step: int) -> void:
	var n := _people_ids.size()
	var idx: int = _seats[seat].idx
	for k in n:
		idx = posmod(idx + step, n)
		if not _locked_by_other(idx, seat):
			break
	_seats[seat].idx = idx


## Platz 1 (wer zuerst beigetreten ist) wählt die Brettgröße, sobald sein Volk bestätigt ist.
func _is_host(device: int) -> bool:
	return not _seats.is_empty() and _seats[0].device == device and _seats[0].locked


func _board_valid(idx: int) -> bool:
	return idx >= 0 and idx < _board_info.size() and not _board_info[idx].is_empty()


## Erste gültige Brettgröße (Normal, wenn vorhanden); 0, wenn keine gültig ist (Start ist dann gesperrt).
func _first_valid_board() -> int:
	for i in BOARD_SIZES.size():
		if _board_valid(i):
			return i
	return 0


## Nächste verfügbare Brettgröße; fehlende oder fehlerhafte Presets werden übersprungen.
func _cycle_board(step: int) -> void:
	var n := BOARD_SIZES.size()
	var idx := _board_idx
	for k in n:
		idx = posmod(idx + step, n)
		if _board_valid(idx):
			_board_idx = idx
			return


func _locked_by_other(idx: int, seat: int) -> bool:
	for j in _seats.size():
		if j != seat and _seats[j].locked and _seats[j].idx == idx:
			return true
	return false


func _try_start() -> void:
	if _seats.size() < MIN_SEATS:
		_show_hint("Mindestens %d Spieler nötig (%d/%d beigetreten)." % [MIN_SEATS, _seats.size(), MIN_SEATS])
		return
	for s in _seats:
		if not s.locked:
			_show_hint("Noch nicht alle haben ihr Volk mit A bestätigt.")
			return
	if not _board_valid(_board_idx):
		_show_hint("Keine gültige Brettgröße in balance.json.")
		return
	_show_hint("")
	start_requested.emit(get_seats(), get_options())


func _on_device_connection(device: int, connected: bool) -> void:
	if connected or device == KEYBOARD:
		return
	var removed := false
	for i in range(_seats.size() - 1, -1, -1):
		if _seats[i].device == device:
			_seats.remove_at(i)
			removed = true
	if removed:
		_show_hint("Controller getrennt – Platz wurde frei.")
		_refresh()


func _show_hint(text: String) -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	_hint_label.visible = text != ""
	_controls_label.visible = text == ""
	_hint_time = HINT_SECONDS if text != "" else 0.0


func _process(delta: float) -> void:
	if _hint_time > 0.0:
		_hint_time -= delta
		if _hint_time <= 0.0:
			_show_hint("")


# --- Darstellung -------------------------------------------------------------

func _people(idx: int) -> Dictionary:
	return _peoples[_people_ids[idx]]


func _people_name(idx: int) -> String:
	return str(_people(idx).get("name", _people_ids[idx]))


func _people_color(idx: int) -> Color:
	return Color.from_string(str(_people(idx).get("color", "#ffffff")), Color.WHITE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	# Tischplatte aus Holzdielen.
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.WOOD_DARK)
	var plank := 64.0
	var y := 0.0
	var i := 0
	while y < size.y:
		var shade := 0.03 * float((i * 7) % 3)
		var col := UITheme.WOOD.lerp(UITheme.WOOD_DARK, 0.35 + shade)
		draw_rect(Rect2(0, y, size.x, plank - 2), col)
		draw_rect(Rect2(0, y + plank - 2, size.x, 2), Color(0, 0, 0, 0.35))
		# versetzte Stoßfugen
		var x := fmod(float(i * 397), 520.0) - 520.0
		while x < size.x:
			draw_rect(Rect2(x, y, 2, plank - 2), Color(0, 0, 0, 0.22))
			x += 520.0
		y += plank
		i += 1
	# Vignette
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.18))


func _label(text: String, font_size: int, color: Color = UITheme.PARCHMENT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var title := _label("Inselvölker", UITheme.FONT_SIZE_TITLE, UITheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UITheme.INK)
	title.add_theme_constant_override("outline_size", 10)
	root.add_child(title)


	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	for i in MAX_SEATS:
		var card := _build_card(i)
		row.add_child(card.panel)
		_cards.append(card)

	var info := PanelContainer.new()
	var info_style := UITheme.panel_style(Color(0.1, 0.065, 0.04, 0.8), UITheme.PANEL_BORDER, 2, 10)
	info_style.content_margin_top = 6
	info_style.content_margin_bottom = 6
	info.add_theme_stylebox_override("panel", info_style)
	root.add_child(info)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 2)
	info.add_child(info_box)

	_board_label = _label("", UITheme.FONT_SIZE, UITheme.PARCHMENT)
	info_box.add_child(_board_label)

	var top_line := HBoxContainer.new()
	info_box.add_child(top_line)
	_option_label = _label("", UITheme.FONT_SIZE, UITheme.PARCHMENT)
	_option_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(_option_label)
	_ready_label = _label("", UITheme.FONT_SIZE, UITheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	top_line.add_child(_ready_label)

	_hint_label = _label("", UITheme.FONT_SIZE, UITheme.WARN, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.visible = false
	info_box.add_child(_hint_label)

	_controls_label = _label("A: Beitreten / Bestätigen    B: Zurück / Verlassen    ◀ ▶: Volk wählen (Platz 1 danach: Brettgröße)    Y: Option    +: Start", UITheme.FONT_SIZE_SMALL, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	info_box.add_child(_controls_label)
	if OS.is_debug_build():
		var kb := _label("Tastatur: Enter/Leertaste = A    Esc = B    Pfeile/WASD    Y/Z = Y    Tab = +    (Test: mehrere Plätze möglich)", UITheme.FONT_SIZE_SMALL, Color(UITheme.PARCHMENT_DIM, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		info_box.add_child(kb)


func _build_card(i: int) -> Dictionary:
	var c := {}
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	panel.custom_minimum_size.x = 200
	c.panel = panel

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	c.title = _label("Spieler %d" % (i + 1), 22, UITheme.GOLD)
	c.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(c.title)
	c.badge = _label("", UITheme.FONT_SIZE_SMALL, UITheme.INK, HORIZONTAL_ALIGNMENT_CENTER)
	c.badge.add_theme_stylebox_override("normal", _badge_style(UITheme.OK))
	c.badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	head.add_child(c.badge)

	c.device = _label("", UITheme.FONT_SIZE_SMALL, UITheme.PARCHMENT_DIM)
	c.device.clip_text = true
	c.device.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(c.device)
	box.add_child(HSeparator.new())

	# Leerer Platz
	c.empty = VBoxContainer.new()
	c.empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.empty.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(c.empty)
	var join_a := _label("A", 40, UITheme.INK, HORIZONTAL_ALIGNMENT_CENTER)
	join_a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	join_a.custom_minimum_size = Vector2(64, 64)
	var circle := StyleBoxFlat.new()
	circle.bg_color = UITheme.GOLD
	circle.set_corner_radius_all(32)
	circle.anti_aliasing = true
	join_a.add_theme_stylebox_override("normal", circle)
	join_a.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	join_a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.empty.add_child(join_a)
	var join_text := _label("drücken zum\nBeitreten", 24, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	c.empty.add_child(join_text)

	# Belegter Platz
	c.info = VBoxContainer.new()
	c.info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.info.add_theme_constant_override("separation", 6)
	box.add_child(c.info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	c.info.add_child(name_row)
	c.arrow_l = _label("◀", 22, UITheme.GOLD)
	c.arrow_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(c.arrow_l)
	c.symbol = VolkSymbol.new()
	c.symbol.custom_minimum_size = Vector2(40, 40)
	c.symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(c.symbol)
	c.name = _label("", 24, UITheme.PARCHMENT)
	c.name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.name.clip_text = true
	c.name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_row.add_child(c.name)
	c.arrow_r = _label("▶", 22, UITheme.GOLD)
	c.arrow_r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(c.arrow_r)

	c.playstyle = _label("", UITheme.FONT_SIZE_SMALL, UITheme.GOLD)
	c.playstyle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.info.add_child(c.playstyle)

	c.details = RichTextLabel.new()
	c.details.bbcode_enabled = true
	c.details.fit_content = true
	c.details.scroll_active = false
	c.details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.details.add_theme_font_size_override("normal_font_size", UITheme.FONT_SIZE_SMALL)
	c.details.add_theme_constant_override("line_separation", 0)
	c.info.add_child(c.details)

	c.status = _label("", UITheme.FONT_SIZE_SMALL, UITheme.PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	c.status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(c.status)
	return c


func _badge_style(col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(8)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	return s


func _refresh() -> void:
	if _cards.is_empty():
		return
	for i in MAX_SEATS:
		_refresh_card(i)
	_option_label.text = "Y: Karten nur sichtbar, solange Y gehalten wird: %s" % ("an" if _hold_to_show else "aus")
	_board_label.text = _board_text()
	var all_locked := _seats.size() >= MIN_SEATS
	for s in _seats:
		if not s.locked:
			all_locked = false
	_ready_label.text = "Alle bereit – + drücken zum Starten!" if all_locked else "%d/%d Spieler" % [_seats.size(), MAX_SEATS]
	_ready_label.add_theme_color_override("font_color", UITheme.OK if all_locked else UITheme.PARCHMENT_DIM)


## Zeile der Brettgröße, z. B. "Brett: ◀ Normal ▶   19 Felder · 9 Häfen   (Platz 1: ◀ ▶)".
func _board_text() -> String:
	var info: Dictionary = _board_info[_board_idx] if _board_idx < _board_info.size() else {}
	var detail := "nicht verfügbar"
	if not info.is_empty():
		detail = "%d Felder · %d Häfen" % [info.fields, info.harbors]
	var who := "Platz 1: ◀ ▶ ändern" if not _seats.is_empty() and _seats[0].locked else "Platz 1 wählt nach dem Bestätigen mit ◀ ▶"
	return "Brett: ◀ %s ▶   %s   (%s)" % [BOARD_SIZES[_board_idx][1], detail, who]


func _refresh_card(i: int) -> void:
	var c: Dictionary = _cards[i]
	if i >= _seats.size():
		c.panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.1, 0.065, 0.04, 0.55), Color(UITheme.PANEL_BORDER, 0.45), 2, 12))
		c.title.modulate = Color(1, 1, 1, 0.55)
		c.device.text = "frei"
		c.badge.visible = false
		c.empty.visible = true
		c.info.visible = false
		c.status.text = ""
		c.status.visible = false
		return
	var seat: Dictionary = _seats[i]
	var idx: int = seat.idx
	var p := _people(idx)
	var col := _people_color(idx)
	var locked: bool = seat.locked
	var taken := not locked and _locked_by_other(idx, i)

	var bg := UITheme.PANEL_BG
	if locked:
		bg = UITheme.PANEL_BG.lerp(Color(col, UITheme.PANEL_BG.a), 0.18)
	c.panel.add_theme_stylebox_override("panel", UITheme.panel_style(bg, col if locked else Color(col, 0.7), 5 if locked else 2, 12))
	c.title.modulate = Color.WHITE
	c.device.text = InputRouter.device_name(seat.device)
	c.empty.visible = false
	c.info.visible = true

	c.symbol.shape = str(p.get("symbol", "circle"))
	c.symbol.color = col
	c.name.text = _people_name(idx)
	c.name.add_theme_color_override("font_color", col.lerp(UITheme.PARCHMENT, 0.25))
	c.arrow_l.visible = not locked
	c.arrow_r.visible = not locked
	c.playstyle.text = str(p.get("playstyle", ""))

	var ab: Dictionary = p.get("ability", {})
	var gold := UITheme.GOLD.to_html(false)
	var t := ""
	t += "[color=#%s]Passiv:[/color] %s\n" % [gold, str(p.get("passive", ""))]
	t += "[color=#%s]Fähigkeit:[/color] %s (alle %d Züge): %s\n" % [gold, str(ab.get("name", "")), int(ab.get("cooldown", 0)), str(ab.get("text", ""))]
	t += "[color=#%s]Schwäche:[/color] %s" % [UITheme.WARN.to_html(false), str(p.get("weakness", ""))]
	c.details.text = t

	c.status.visible = true
	c.badge.visible = locked
	c.badge.text = "Bereit"
	if locked:
		c.status.text = "B: Auswahl ändern"
		c.status.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	elif taken:
		c.status.text = "Schon vergeben – ◀ ▶ wählen"
		c.status.add_theme_color_override("font_color", UITheme.WARN)
	else:
		c.status.text = "◀ ▶ wählen · A bestätigen"
		c.status.add_theme_color_override("font_color", UITheme.PARCHMENT)
