extends PanelContainer
## Optionen: Lautstärke Musik/Effekte, Karten nur beim Halten zeigen, Brettgröße-Vorgabe, Tempo der Computer.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A schaltet um,
## B oder „Zurück“ schließt. Beim Schließen wird gespeichert (closed liefert die Werte).

signal closed(settings: Dictionary)
## Nur mit show_quit: „Spiel beenden“ gewählt (Optionen sind dann schon gespeichert).
signal quit_requested(settings: Dictionary)

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

const ROWS: Array = ["music", "sfx", "open_res", "hold_to_show", "board", "bot_speed", "back"]
const LABELS := {
	"music": "Musik",
	"sfx": "Effekte",
	"open_res": "Rohstoffe offen",
	"hold_to_show": "Entwicklungskarten nur beim Halten zeigen",
	"board": "Brettgröße (Vorgabe)",
	"bot_speed": "Tempo der Computer",
	"back": "Zurück",
	"quit": "Spiel beenden",
}
## Je Zeile: Erklärung (darf leer sein) und Tastenhinweis in der Grundschreibweise (als Tastenbilder).
## Hoch/Runter und Zurück stehen schon in der Fußzeile des Hauptmenüs.
const HINTS := {
	"music": ["", "Links/Rechts: leiser / lauter"],
	"sfx": ["", "Links/Rechts: leiser / lauter"],
	"open_res": ["Rohstoffkarten aller Spieler offen neben ihren Tafeln. Aus: klassisch verdeckt.", "A oder Links/Rechts: an / aus"],
	"hold_to_show": ["Eigene Entwicklungskarten nur sichtbar, solange Y gehalten wird.", "A oder Links/Rechts: an / aus"],
	"board": ["Vorauswahl in der Lobby, dort weiter änderbar.", "Links/Rechts: wechseln"],
	"bot_speed": ["Langsam: mehr Zeit zum Zusehen. Schnell: etwa doppelt so flott.", "Links/Rechts: langsamer / schneller"],
	"back": ["", "A: speichern und zurück"],
	"quit": ["", "A: Inselvölker beenden"],
}
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

## Controller-Typ für die Tastenbilder.
var kind := "generic"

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
var _keys: HBoxContainer


func _init() -> void:
	custom_minimum_size = Vector2(620, 0)
	UITheme.menu_panel(self)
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
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(UITheme.fixed_slot(_hint, 0))
	_keys = HBoxContainer.new()
	_keys.name = "Tasten"
	_keys.alignment = BoxContainer.ALIGNMENT_CENTER
	_keys.add_theme_constant_override("separation", 6)
	box.add_child(UITheme.fixed_slot(_keys, 30))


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
	return Pointer.value_row_cmd(_list.get_child(i), pos)


func _change(step: int) -> void:
	match current_row():
		"music", "sfx":
			var key := current_row()
			values[key] = clampi(int(values[key]) + step, 0, Settings.VOLUME_MAX)
			Settings.apply_audio(values)
		"hold_to_show", "open_res":
			values[current_row()] = not values.get(current_row(), false)
		"board":
			var i := posmod(Settings.board_index(values.board) + step, Settings.BOARD_SIZES.size())
			values.board = Settings.BOARD_SIZES[i][0]
		"bot_speed":
			var k := posmod(Settings.speed_index(values.bot_speed) + step, Settings.BOT_SPEEDS.size())
			values.bot_speed = Settings.BOT_SPEEDS[k][0]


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
		"hold_to_show", "open_res":
			return "⯇ %s ⯈" % ("an" if values.get(key, false) else "aus")
		"board":
			return "⯇ %s ⯈" % Settings.board_name(values.board)
		"bot_speed":
			return "⯇ %s ⯈" % Settings.speed_name(values.bot_speed)
	return ""


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in rows.size():
		var key: String = rows[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_box(i == _index))
		var line := HBoxContainer.new()
		# Inhalt in festem Platzhalter: Schriftzeichen aus Ersatzschriften (⯇ ✎) ändern die Zeilenhöhe nicht.
		row.add_child(UITheme.fixed_slot(line, UITheme.ROW_H - 8.0))
		var name_l := Label.new()
		name_l.text = LABELS[key]
		name_l.add_theme_font_size_override("font_size", 21)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val_l := Label.new()
		val_l.text = value_text(key)
		val_l.add_theme_font_size_override("font_size", 21)
		val_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		val_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
	var h: Array = HINTS[current_row()]
	UITheme.reserve_lines(_hint, HINTS.values().map(func(x): return x[0]), custom_minimum_size.x - 60.0)
	_hint.text = ControllerType.hint_text(kind, h[0])

	KeyHints.fill(_keys, kind, h[1], 24.0, 18)
