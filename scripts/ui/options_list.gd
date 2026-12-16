extends PanelContainer
## Optionen: Lautstärke Musik/Effekte, Karten nur beim Halten zeigen, Brettgröße-Vorgabe.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A schaltet um,
## B oder „Zurück“ schließt. Beim Schließen wird gespeichert (closed liefert die Werte).

signal closed(settings: Dictionary)
## Nur mit show_quit: „Spiel beenden“ gewählt (Optionen sind dann schon gespeichert).
signal quit_requested(settings: Dictionary)

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

const ROWS: Array = ["music", "sfx", "hold_to_show", "board", "back"]
const LABELS := {
	"music": "Musik",
	"sfx": "Effekte",
	"hold_to_show": "Karten nur beim Halten zeigen",
	"board": "Brettgröße (Vorgabe)",
	"back": "Zurück",
	"quit": "Spiel beenden",
}
const HINTS := {
	"music": "⯇ ⯈: leiser / lauter",
	"sfx": "⯇ ⯈: leiser / lauter",
	"hold_to_show": "Eigene Karten nur sichtbar, solange Y gehalten wird. A oder ⯇ ⯈: an / aus",
	"board": "Vorauswahl in der Lobby, dort weiter änderbar. ⯇ ⯈: wechseln",
	"back": "A: speichern und zurück",
	"quit": "A: Inselvölker beenden",
}

var values: Dictionary = Settings.defaults()
## Pfad zum Speichern; leer = nicht speichern (Tests).
var save_path := Settings.PATH
var _index := 0
## Zeilen dieser Liste; mit show_quit kommt „Spiel beenden“ dazu (Hauptmenü).
var rows: Array = ROWS.duplicate()
var show_quit := false:
	set(v):
		show_quit = v
		rows = ROWS.duplicate()
		if v:
			rows.append("quit")
var _list: VBoxContainer
var _hint: Label


func _init() -> void:
	custom_minimum_size = Vector2(620, 0)
	add_theme_stylebox_override("panel", UITheme.wood_panel(UITheme.GOLD))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := UITheme.title_label("Optionen", 32)
	box.add_child(title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	box.add_child(_list)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(_hint)


func setup(current: Dictionary) -> void:
	values = Settings.sanitize(current)
	_index = 0
	_render()


func current_row() -> String:
	return rows[_index]


func handle(cmd: StringName) -> void:
	match cmd:
		&"up":
			_index = wrapi(_index - 1, 0, rows.size())
		&"down":
			_index = wrapi(_index + 1, 0, rows.size())
		&"left":
			_change(-1)
		&"right":
			_change(1)
		&"accept":
			if current_row() == "back":
				_close()
				return
			if current_row() == "quit":
				_save()
				quit_requested.emit(values.duplicate())
				return
			_change(1)
		&"back":
			_close()
			return
		_:
			return
	_render()


## Maus: markiert die Zeile unter dem Zeiger. Klick auf die linke Hälfte des Werts (⯇) verringert,
## sonst wie A (erhöhen, umschalten, Zurück/Beenden).
## Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_list, pos)
	if i < 0 or i >= rows.size():
		return &""
	if i != _index:
		_index = i
		_render()
	var cmd: StringName = &"accept"
	var row: Control = _list.get_child(i) if i < _list.get_child_count() else null
	if row != null and row.get_child_count() > 0 and row.get_child(0).get_child_count() > 1:
		var val: Control = row.get_child(0).get_child(1)
		if value_text(rows[i]) != "" and Pointer.over(val, pos):
			var mid := val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.5, 0)
			if pos.x < mid.x:
				cmd = &"left"
	return cmd


func _change(step: int) -> void:
	match current_row():
		"music", "sfx":
			var key := current_row()
			values[key] = clampi(int(values[key]) + step, 0, Settings.VOLUME_MAX)
			Settings.apply_audio(values)
		"hold_to_show":
			values.hold_to_show = not values.hold_to_show
		"board":
			var i := posmod(Settings.board_index(values.board) + step, Settings.BOARD_SIZES.size())
			values.board = Settings.BOARD_SIZES[i][0]


func _close() -> void:
	_save()
	closed.emit(values.duplicate())


func _save() -> void:
	if save_path != "":
		var err := Settings.save_settings(values, save_path)
		if err != OK:
			push_warning("Optionen nicht gespeichert (%s)" % error_string(err))


func value_text(key: String) -> String:
	match key:
		"music", "sfx":
			var v := int(values[key])
			return "⯇ %s ⯈" % ("aus" if v == 0 else "%d / %d" % [v, Settings.VOLUME_MAX])
		"hold_to_show":
			return "⯇ %s ⯈" % ("an" if values.hold_to_show else "aus")
		"board":
			return "⯇ %s ⯈" % Settings.board_name(values.board)
	return ""


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in rows.size():
		var key: String = rows[i]
		var row := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.bg_color = Color(0.95, 0.75, 0.35, 0.95) if i == _index else Color(0, 0, 0, 0.18)
		row.add_theme_stylebox_override("panel", sb)
		var line := HBoxContainer.new()
		row.add_child(line)
		var name_l := Label.new()
		name_l.text = LABELS[key]
		name_l.add_theme_font_size_override("font_size", 22)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val_l := Label.new()
		val_l.text = value_text(key)
		val_l.add_theme_font_size_override("font_size", 22)
		if i == _index:
			name_l.add_theme_color_override("font_color", UITheme.INK)
			val_l.add_theme_color_override("font_color", UITheme.INK)
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
	_hint.text = HINTS[current_row()] + "\nHoch/Runter: wählen · B: speichern und zurück"
