extends PanelContainer
## Auswahlliste, die nur über handle(cmd) bedient wird (kein Godot-Fokus, weil mehrere Controller).
## Einträge: {id, text, enabled := true, hint := "", keys := "" (Tastenhinweis in Grundschreibweise, als
## Tastenbilder nach kind), icon := "" (Symbol), people := "" (Volks-ID: Medaillon),
## color := Volksfarbe, cards := -1 (Kartenrücken mit Zahl), vp := -1 (Siegpunkt-Plakette),
## role := "neutral" | "nein" (gefährliche Wahl, Siegellack) | "ja" (Bestätigen, Moos),
## group := false (true: mit dieser Zeile beginnt eine neue Gruppe – etwas Abstand und eine feine Linie davor)}
## Aussehen wie die Optionen im Hauptmenü: Titel mittig in Titelschrift, Zeilen in 22 pt.

signal confirmed(id)
signal cancelled

const Pointer = preload("res://scripts/ui/pointer.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const PressFlash = preload("res://scripts/ui/press_flash.gd")

## Controller-Typ für Tastenbilder in „keys“.
var kind := "generic"
var _keys: HBoxContainer

## Text der Zeilen mittig wie auf den Knöpfen des Hauptmenüs (reine Textlisten, etwa die Pause).
var centered := false
var cancellable := true
## Zeilenhöhe am PC (mit Finger nie unter 44 Punkten). Lange Textlisten mit Gruppen (Pause) nehmen ROW_H_TEXT,
## damit die Tafel durch die Abstände nicht höher wird.
var row_h := UITheme.ROW_H_ICON
const ROW_H_TEXT := 46.0
## Abstand vor einer neuen Gruppe (zusätzlich zum Zeilenabstand).
const GROUP_GAP := 10
var _items: Array = []
var _index := 0
var _title: Label
## Folge einer Frage („Die Partie wird gespeichert.“), ruhig unter dem Kopf; Abstand darüber und darunter.
var _note: Label
const NOTE_GAP := 4
var _list: VBoxContainer
var _hint: Label


func _init() -> void:
	custom_minimum_size = Vector2(380, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_override("font", UITheme.font_title())
	_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	_title.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	_title.uppercase = true
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Kopf einer Tafel (Kartentisch): Cinzel-Versalien, darunter ein Trenner. Er liegt im Abstand zur ersten
	# Zeile (Versalien haben keine Unterlängen), die Zeilen bleiben an ihrem Platz.
	_title.draw.connect(UITheme.draw_head_divider.bind(_title))
	box.add_child(_title)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_note.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	_note.visible = false
	var note_box := MarginContainer.new()
	note_box.add_theme_constant_override("margin_top", NOTE_GAP)
	note_box.add_theme_constant_override("margin_bottom", NOTE_GAP)
	note_box.add_child(_note)
	note_box.visible = false
	box.add_child(note_box)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(UITheme.fixed_slot(_hint, 0))
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 6)
	box.add_child(UITheme.fixed_slot(_keys, 30))


## Breite der Menütafeln (Hauptmenü-Seiten, Pause, Sicherheitsfragen): überall gleich.
const DIALOG_W := 480.0
## Linke Menüspalte (Pixel bei 720p): Hauptmenü-Seiten und Pause stehen gleich darin (main_menu.gd, pause_menu.gd).
const SIDE_LEFT := 48.0
const SIDE_W := 624.0


## Menütafel wie überall in Hauptmenü und Pause: feste Breite, Zeilen mittig, Holztafel mit Goldrand.
static func dialog(kind_name := "generic"):
	var m = load("res://scripts/ui/menu_list.gd").new()
	m.custom_minimum_size = Vector2(DIALOG_W, 0)
	m.kind = kind_name
	m.centered = true
	UITheme.menu_panel(m)
	return m


## Frage und Folge trennen: „Spiel beenden? Die Partie wird gespeichert.“ → [„Spiel beenden?“, „Die Partie …“].
static func split_question(text: String) -> PackedStringArray:
	var at := text.find("?")
	if at < 0 or text.substr(at + 1).strip_edges() == "":
		return [text, ""]
	return [text.substr(0, at + 1), text.substr(at + 1).strip_edges()]


## title: Kopf der Tafel. Was hinter einem Fragezeichen steht, wird zur kleinen Zeile darunter (split_question).
func setup(title: String, items: Array, cancel := true) -> void:
	# Erst übersetzen, dann trennen: In der Übersetzungstabelle steht der ganze Satz.
	var parts := split_question(_title.atr(title))
	if parts[1] != "":
		title = parts[0]
	_note.text = parts[1]
	_note.visible = parts[1] != ""
	(_note.get_parent() as Control).visible = _note.visible
	_title.text = title
	_title.visible = title != ""
	# Versalien nur, wenn der Kopf so in eine Zeile passt; lange Fragen bleiben in normaler Schreibung (sonst
	# würden sie eine Zeile höher und die Tafel wüchse).
	var font := _title.get_theme_font("font")
	var room := custom_minimum_size.x - 60.0
	_title.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
	_title.uppercase = font.get_string_size(_title.atr(title).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _title.get_theme_font_size("font_size")).x <= room
	_items = items
	cancellable = cancel
	_index = 0
	for i in _items.size():
		if _items[i].get("enabled", true):
			_index = i
			break
	_render()


## Kopf in einer Zeile halten (Pause mit Name und Volk): Passt er knapp nicht, wird er bis 70 % kleiner statt
## umzubrechen, sonst schiebt die zweite Zeile die Liste aus dem Bild (Englisch, Schrift 130 %). Nach setup() aufrufen.
func fit_title() -> void:
	var font := _title.get_theme_font("font")
	var room := custom_minimum_size.x - 60.0
	var px := UITheme.fs(UITheme.FS_SUBHEAD)
	var shown: String = _title.atr(_title.text).to_upper() if _title.uppercase else _title.atr(_title.text)
	var fit := px
	while fit > maxi(UITheme.MIN_FONT, roundi(px * 0.7)) and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x > room:
		fit -= 1
	if font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x <= room:
		_title.add_theme_font_size_override("font_size", fit)


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in _items.size():
		var it: Dictionary = _items[i]
		var row := PanelContainer.new()
		# Mit Finger auf kleinem Bild trifft jede Zeile mindestens 44 Punkte (am PC ROW_H_ICON).
		var touch_px: float = TouchScale.pitch_px((Engine.get_main_loop() as SceneTree).root)
		row.custom_minimum_size.y = maxf(row_h, touch_px - float(_list.get_theme_constant("separation")))
		var enabled: bool = it.get("enabled", true)
		# role "nein" (Gefahr, Siegellack) bzw. "ja" (Bestätigen, Moos): Zeile wie ein Knopf dieser Rolle.
		var role := str(it.get("role", "neutral"))
		var sb: StyleBox = UITheme.button_box("focus" if i == _index else "normal", UITheme.R_M, role).duplicate()
		if i != _index:
			if role == "neutral":
				sb.bg_color = Color(UITheme.WOOD_LIGHT, 0.45)
				sb.border_color = Color(UITheme.BRASS_DARK, 0.8)
			sb.shadow_size = 0
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		row.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var people := str(it.get("people", ""))
		if people != "":
			h.add_child(Medallion.make(people, it.get("color", UITheme.BRASS), 34))
		elif str(it.get("dev", "")) != "":
			# Entwicklungskarte als kleines Kartenbild (so hoch wie ein Medaillon: Zeilenhöhe bleibt).
			var dc = GameCard.dev_card(str(it.dev), 0, false, Vector2(24, 33))
			dc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dc.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.45)
			h.add_child(dc)
		elif str(it.get("icon", "")) != "":
			h.add_child(SymbolIcon.make(str(it.icon), 30, not enabled))
		var l := Label.new()
		l.text = str(it.get("text", ""))
		l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SUBHEAD))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if centered:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if role != "neutral" and enabled:
			l.add_theme_color_override("font_color", UITheme.button_text("focus" if i == _index else "normal", role))
		elif i == _index:
			l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if enabled else UITheme.PARCHMENT_DIM)
		elif not enabled:
			l.add_theme_color_override("font_color", UITheme.TEXT_OFF)
		h.add_child(l)
		if int(it.get("vp", -1)) >= 0:
			var vp := HBoxContainer.new()
			vp.add_theme_constant_override("separation", 2)
			vp.add_child(SymbolIcon.make("stern", 20))
			vp.add_child(UITheme.label(str(it.vp), "number", UITheme.GOLD))
			h.add_child(vp)
		if int(it.get("cards", -1)) >= 0:
			var cb = GameCard.back(it.get("color", UITheme.BRASS), int(it.cards), Vector2(24, 32))
			cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(cb)
		row.add_child(h)
		if i > 0 and bool(it.get("group", false)):
			# Neue Gruppe: Die Zeile sitzt in einer Hülle mit Abstand oben; darin eine feine Linie. Die Hülle zählt als
			# die Zeile (Zeiger, Druck-Aufblitzen), der Abstand gehört also zum Treffer der Zeile darunter.
			var wrap := MarginContainer.new()
			wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			wrap.add_theme_constant_override("margin_top", GROUP_GAP)
			wrap.add_child(row)
			wrap.draw.connect(_draw_group_rule.bind(wrap))
			_list.add_child(wrap)
		else:
			_list.add_child(row)
	var cur := current()
	# Feste Höhe für Hinweis und Tastenzeile (Platz für den längsten Eintrag): die Tafel wächst nicht beim Wechseln.
	UITheme.reserve_lines(_hint, _items.map(func(it): return str(it.get("hint", ""))), custom_minimum_size.x - 40.0)
	_hint.text = str(cur.get("hint", "")) if not cur.is_empty() else ""
	var keys := str(cur.get("keys", "")) if not cur.is_empty() else ""
	var any_keys := _items.any(func(it): return str(it.get("keys", "")) != "")
	if keys != "":
		KeyHints.fill(_keys, kind, keys)
	else:
		KeyHints.fill(_keys, kind, "")
	_keys.get_parent().visible = any_keys


## Markiert den Eintrag mit dieser id (falls vorhanden).
func select(id) -> void:
	for i in _items.size():
		if _items[i].get("id") == id:
			_index = i
			_render()
			return


func current() -> Dictionary:
	return _items[_index] if _index >= 0 and _index < _items.size() else {}


func handle(cmd: StringName) -> void:
	match cmd:
		&"up":
			_move(-1)
		&"down":
			_move(1)
		&"accept":
			var cur := current()
			if not cur.is_empty() and cur.get("enabled", true):
				PressFlash.row(_list, _index)
				confirmed.emit(cur.get("id"))
		&"back":
			if cancellable:
				cancelled.emit()


## Maus: markiert die Zeile unter dem Zeiger; ein Klick bestätigt sie, wenn sie wählbar ist.
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_list, pos)
	if i < 0 or i >= _items.size():
		return &""
	if i != _index:
		_index = i
		_render()
	if not _items[i].get("enabled", true):
		return &""
	return &"accept"


## Feine Linie mit kleiner Raute mittig im Abstand vor einer Gruppe (wie der Trenner unter dem Kopf, nur leiser).
func _draw_group_rule(wrap: Control) -> void:
	var y := (GROUP_GAP - float(_list.get_theme_constant("separation"))) * 0.5
	var w := wrap.size.x
	var col := Color(UITheme.GOLD_SHADE, 0.8)
	wrap.draw_line(Vector2(w * 0.3, y), Vector2(w * 0.5 - 7.0, y), col, 1.0)
	wrap.draw_line(Vector2(w * 0.5 + 7.0, y), Vector2(w * 0.7, y), col, 1.0)
	var c := Vector2(w * 0.5, y)
	wrap.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3)]), col)


func _move(d: int) -> void:
	if _items.is_empty():
		return
	_index = wrapi(_index + d, 0, _items.size())
	_render()
