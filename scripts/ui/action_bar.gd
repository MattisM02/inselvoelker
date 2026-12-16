extends PanelContainer
## Schmale Aktionsleiste am unteren Bildrand: alle Aktionen des Zugs nebeneinander, bedient nur über
## handle(cmd) mit links/rechts + A (kein Godot-Fokus, weil mehrere Controller).
## Einträge: {id, text, enabled := true, hint := "", reason := ""}. Über der Leiste steht zum gewählten
## Eintrag der Hinweis (z. B. Kosten) oder bei gesperrten Einträgen der Grund.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

signal confirmed(id)
signal cancelled

var cancellable := false
var _items: Array = []
var _index := 0
var _title: Label
var _row: HBoxContainer
var _hint: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	box.add_child(top)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", UITheme.GOLD)
	top.add_child(_title)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_hint)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)


func setup(title: String, items: Array, cancel := false) -> void:
	_title.text = title
	_title.visible = title != ""
	_items = items
	cancellable = cancel
	_index = 0
	for i in _items.size():
		if _items[i].get("enabled", true):
			_index = i
			break
	_render()


## Nur Auswahl umfärben und Hinweis setzen, ohne die Kacheln neu zu bauen: so bleiben sie angeordnet und
## ein Klick im selben Frame trifft noch (Maus). Ohne passende Kacheln: vollständig neu aufbauen.
func _restyle() -> void:
	if _row.get_child_count() != _items.size():
		_render()
		return
	for i in _items.size():
		var enabled: bool = _items[i].get("enabled", true)
		var cell: PanelContainer = _row.get_child(i)
		cell.add_theme_stylebox_override("panel", tile_style(enabled, i == _index))
		(cell.get_child(0) as Label).add_theme_color_override("font_color", text_color(enabled, i == _index))
	_update_hint()


func _render() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for i in _items.size():
		var it: Dictionary = _items[i]
		var enabled: bool = it.get("enabled", true)
		var selected := i == _index
		var cell := PanelContainer.new()
		cell.add_theme_stylebox_override("panel", tile_style(enabled, selected))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := Label.new()
		l.text = str(it.get("text", ""))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 17)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.add_theme_color_override("font_color", text_color(enabled, selected))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		cell.add_child(l)
		_row.add_child(cell)
	_update_hint()


func _update_hint() -> void:
	var cur := current()
	var hint := ""
	if not cur.is_empty():
		hint = str(cur.get("hint", ""))
		if not cur.get("enabled", true) and str(cur.get("reason", "")) != "":
			hint = "Nicht möglich: " + str(cur.reason) + ("" if hint == "" else " · " + hint)
	_hint.text = hint
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT if cur.get("enabled", true) else UITheme.WARN)


## Kachel einer Aktion: gewählt Gold mit Tintenkontur, gesperrt matt, sonst Holz hell.
static func tile_style(enabled: bool, selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(8)
	s.content_margin_left = 3
	s.content_margin_right = 3
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.border_color = UITheme.INK
	s.set_border_width_all(UITheme.OUTLINE)
	if selected:
		s.bg_color = UITheme.GOLD if enabled else UITheme.PARCHMENT_DIM
	else:
		s.bg_color = UITheme.WOOD_LIGHT if enabled else UITheme.WOOD_DARK
	s.anti_aliasing = true
	return s


## Schriftfarbe einer Aktion: Tinte auf Gold/Pergament, sonst Pergament (gesperrt matt).
static func text_color(enabled: bool, selected: bool) -> Color:
	if selected:
		return UITheme.INK
	return UITheme.PARCHMENT if enabled else UITheme.PARCHMENT_DIM.darkened(0.25)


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
		&"left", &"up":
			_move(-1)
		&"right", &"down":
			_move(1)
		&"accept":
			var cur := current()
			if not cur.is_empty() and cur.get("enabled", true):
				confirmed.emit(cur.get("id"))
		&"back":
			if cancellable:
				cancelled.emit()


## Maus: markiert die Aktion unter dem Zeiger; ein Klick führt sie aus, wenn sie möglich ist.
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_row, pos)
	if i < 0 or i >= _items.size():
		return &""
	if i != _index:
		_index = i
		_restyle()
	if not _items[i].get("enabled", true):
		return &""
	return &"accept"


func _move(d: int) -> void:
	if _items.is_empty():
		return
	_index = wrapi(_index + d, 0, _items.size())
	_render()
