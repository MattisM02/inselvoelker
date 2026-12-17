extends CanvasLayer
## Bildschirmtastatur für einen Spielernamen: große Tasten, mit Controller (Steuerkreuz + A), Maus (Zeiger +
## Klick) und echter Tastatur (tippen, Rücktaste, Enter) bedienbar. Oben die Schnellauswahl: Vorschlag
## („Spieler N“) und die zuletzt benutzten Namen.
## Der Besitzer leitet Befehle weiter: handle(cmd), hover(pos) -> Befehl für einen Klick. Echte Tasten liest
## die Tafel selbst (_input) und verschluckt sie, damit Buchstaben wie W/A/S/D nicht steuern.
## Signale: done(name) mit bereinigtem Namen (nie leer), cancelled.

signal done(name: String)
signal cancelled

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const HINTS := "A: Taste · B: löschen · Y: Leerzeichen · +: fertig"

const KEY_ROWS: Array = [
	["Q", "W", "E", "R", "T", "Z", "U", "I", "O", "P", "Ü"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L", "Ö", "Ä"],
	["Y", "X", "C", "V", "B", "N", "M", "ß", "-", "1", "2"],
	["⇧", "Leer", "⌫", "Fertig"],
]
const KEY_PX := Vector2(64, 60)

var text := ""
var suggestion := "Spieler 1"
## Schnellauswahl: Vorschlag + zuletzt benutzte Namen.
var quick: Array = []
## Großschreibung für den nächsten Buchstaben (am Wortanfang automatisch an).
var shift := true
## Gewählte Taste: [Zeile, Spalte]; Zeile 0 = Schnellauswahl (falls vorhanden), dann KEY_ROWS.
var row := 1
var col := 0
var _title := ""
## Controller-Typ für die Tastenbilder der Hinweiszeile (InputRouter.device_kind); "" = allgemein.
var kind := ""
var _text_l: Label
var _rows_box: VBoxContainer
var _rows: Array = []  # je Zeile: Array der Knöpfe (PanelContainer)
var _note: Label


## title z. B. „Name für Spieler 2 – Bergvolk“; current = bisheriger Name (leer = Vorschlag zeigen).
func setup(title: String, current: String, default_name: String) -> void:
	_title = title
	suggestion = default_name
	text = "" if current == default_name else current
	quick = [default_name]
	for n in PlayerNames.recent():
		if not quick.has(n):
			quick.append(n)
	row = 1 if not quick.is_empty() else 1
	shift = text == ""


func _ready() -> void:
	layer = 60
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme = UITheme.make_theme()
	UITheme.menu_panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UITheme.title_label(_title, 28))
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UITheme.plaque_box())
	box.add_child(field)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.add_theme_font_size_override("font_size", UITheme.fs(38))
	_text_l.custom_minimum_size = Vector2(520, 54)
	field.add_child(_text_l)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	box.add_child(_rows_box)
	_note = UITheme.label("", "small", UITheme.PARCHMENT_DIM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note)
	var hints := KeyHints.make(kind if kind != "" else "generic", HINTS, 26.0, 18)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(hints)
	_build_rows()
	_render()


## Alle Zeilen der Tafel: Schnellauswahl (Index 0), dann die Tastenreihen.
func all_rows() -> Array:
	return [quick] + KEY_ROWS


func _build_rows() -> void:
	_rows.clear()
	for r in all_rows().size():
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 6)
		_rows_box.add_child(line)
		var keys: Array = []
		for k in all_rows()[r]:
			var b := PanelContainer.new()
			var l := Label.new()
			l.text = str(k)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", UITheme.font_bold())
			l.add_theme_font_size_override("font_size", 24 if r == 0 else 28)
			if r == 0:
				b.custom_minimum_size = Vector2(0, 46)
			elif str(k).length() > 1:
				b.custom_minimum_size = Vector2(KEY_PX.x * (3.2 if k == "Leer" else 2.2), KEY_PX.y)
			else:
				b.custom_minimum_size = KEY_PX
			b.add_child(l)
			line.add_child(b)
			keys.append(b)
		_rows.append(keys)


func _render() -> void:
	if _text_l == null:
		return
	var shown := text if text != "" else suggestion
	_text_l.text = shown + "▏"
	_text_l.add_theme_color_override("font_color", UITheme.PARCHMENT if text != "" else UITheme.PARCHMENT_DIM)
	for r in _rows.size():
		for c in _rows[r].size():
			var sel: bool = r == row and c == col
			var b: PanelContainer = _rows[r][c]
			b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if sel else "normal", 8))
			var l: Label = b.get_child(0)
			var k := str(all_rows()[r][c])
			if r > 0 and k.length() == 1 and k != "ß":
				l.text = k if shift else k.to_lower()
			l.add_theme_color_override("font_color", UITheme.GOLD if sel else UITheme.PARCHMENT)
	_rows_box.get_child(0).visible = true


## Befehl vom Gerät des Besitzers.
func handle(cmd: StringName) -> void:
	match cmd:
		&"up", &"down":
			var rows := all_rows()
			var old_w: float = maxf(rows[row].size() - 1, 1)
			var frac := float(col) / old_w
			row = posmod(row + (1 if cmd == &"down" else -1), rows.size())
			col = clampi(roundi(frac * maxf(rows[row].size() - 1, 1)), 0, rows[row].size() - 1)
		&"left", &"right":
			col = posmod(col + (1 if cmd == &"right" else -1), all_rows()[row].size())
		&"accept":
			press(str(all_rows()[row][col]), row == 0)
			return
		&"back":
			if text == "":
				_sound("ui_back", -6.0)
				cancelled.emit()
				return
			_backspace()
		&"x":
			_backspace()
		&"y":
			_type(" ")
		&"start":
			finish()
			return
		_:
			return
	_sound("ui_move", -8.0)
	_render()


## Taste k auslösen (quick = Name aus der Schnellauswahl).
func press(k: String, is_quick := false) -> void:
	if is_quick:
		text = "" if k == suggestion else k
		finish()
		return
	match k:
		"⇧":
			shift = not shift
		"Leer":
			_type(" ")
			return
		"⌫":
			_backspace()
			return
		"Fertig":
			finish()
			return
		_:
			_type(k if shift else k.to_lower())
			return
	_sound("ui_move", -6.0)
	_render()


func _type(s: String) -> void:
	if text.length() >= PlayerNames.MAX_LEN or (s == " " and (text == "" or text.ends_with(" "))):
		_sound("trade_no", -12.0)
		return
	text += s
	# Nach dem ersten Buchstaben klein weiter, nach Leerzeichen/Bindestrich wieder groß.
	shift = s == " " or s == "-"
	_set_note("")
	_sound("ui_move", -6.0, 1.1)
	_render()


func _backspace() -> void:
	if text == "":
		return
	text = text.left(text.length() - 1)
	shift = text == "" or text.ends_with(" ") or text.ends_with("-")
	_sound("ui_back", -10.0)
	_render()


## Übernehmen: leer = Vorschlag. Reservierte Namen werden abgelehnt.
func finish() -> void:
	var name := PlayerNames.clean(text) if text != "" else suggestion
	if name == "":
		_set_note("Dieser Name ist für Computergegner reserviert.")
		_sound("trade_no", -8.0)
		return
	PlayerNames.remember(name)
	_sound("ready", -6.0)
	done.emit(name)


## Maus: Taste unter dem Zeiger wählen; Klick = A.
func hover(pos: Vector2) -> StringName:
	for r in _rows.size():
		for c in _rows[r].size():
			if Pointer.over(_rows[r][c], pos):
				if r != row or c != col:
					row = r
					col = c
					_render()
				return &"accept"
	return &""


## Echte Tastatur: Zeichen tippen, Rücktaste löscht, Enter übernimmt, Esc bricht ab. Pfeile steuern weiter.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var k: InputEventKey = event
	match k.keycode:
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB:
			return
		KEY_BACKSPACE:
			_backspace()
		KEY_ENTER, KEY_KP_ENTER:
			if not k.echo:
				finish()
		KEY_ESCAPE:
			if not k.echo:
				cancelled.emit()
		_:
			var ch := char(k.unicode) if k.unicode > 0 else ""
			if ch == "" or not (ch == " " or ch == "-" or ch == "'" or ch.to_upper() != ch.to_lower() or ch.is_valid_int()):
				return
			_type(ch)
	get_viewport().set_input_as_handled()


## Ton über die Tonausgabe (Autoload Audio), falls vorhanden (im reinen Skriptlauf der Tests fehlt sie).
func _sound(name: String, db := 0.0, pitch := 1.0) -> void:
	var a := get_node_or_null("/root/Audio") if is_inside_tree() else null
	if a != null:
		a.play(name, db, pitch)


func _set_note(t: String) -> void:
	if _note != null:
		_note.text = t
