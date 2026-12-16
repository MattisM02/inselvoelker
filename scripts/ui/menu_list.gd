extends PanelContainer
## Auswahlliste, die nur über handle(cmd) bedient wird (kein Godot-Fokus, weil mehrere Controller).
## Einträge: {id, text, enabled := true, hint := ""}

signal confirmed(id)
signal cancelled

const Pointer = preload("res://scripts/ui/pointer.gd")

var cancellable := true
var _items: Array = []
var _index := 0
var _title: Label
var _list: VBoxContainer
var _hint: Label


func _init() -> void:
	custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	box.add_child(_list)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.modulate = Color(1, 0.92, 0.75)
	box.add_child(_hint)


func setup(title: String, items: Array, cancel := true) -> void:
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


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in _items.size():
		var it: Dictionary = _items[i]
		var row := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		sb.bg_color = Color(0.95, 0.75, 0.35, 0.95) if i == _index else Color(0, 0, 0, 0)
		row.add_theme_stylebox_override("panel", sb)
		var l := Label.new()
		l.text = str(it.get("text", ""))
		l.add_theme_font_size_override("font_size", 20)
		var enabled: bool = it.get("enabled", true)
		if i == _index:
			l.add_theme_color_override("font_color", Color(0.15, 0.1, 0.05) if enabled else Color(0.35, 0.3, 0.25))
		elif not enabled:
			l.add_theme_color_override("font_color", Color(0.6, 0.58, 0.55))
		row.add_child(l)
		_list.add_child(row)
	var cur := current()
	_hint.text = str(cur.get("hint", "")) if not cur.is_empty() else ""
	_hint.visible = _hint.text != ""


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


func _move(d: int) -> void:
	if _items.is_empty():
		return
	_index = wrapi(_index + d, 0, _items.size())
	_render()
