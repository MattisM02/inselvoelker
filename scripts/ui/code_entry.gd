extends PanelContainer
## „Online beitreten“: Einladungscode eingeben. Mit Controller (Steuerkreuz + A), Maus und echter Tastatur
## (tippen, Rücktaste, Strg+V einfügen, Enter). Der Code hat 6 Zeichen ("K7P-2QX"; der lange Ersatzcode 15).
## Es gibt keine verwechselbaren Zeichen (kein 0/O, 1/I/L, U): 30 Tasten reichen.
## Der Besitzer leitet Befehle weiter: handle(cmd), hover(pos) -> Befehl für einen Klick.
## Signale: done(code) mit geprüftem Code, closed.

signal done(code: String)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const NetCode = preload("res://scripts/net/net_code.gd")

const KEY_ROWS: Array = [
	["2", "3", "4", "5", "6", "7", "8", "9"],
	["A", "B", "C", "D", "E", "F", "G", "H"],
	["J", "K", "M", "N", "P", "Q", "R", "S"],
	["T", "V", "W", "X", "Y", "Z"],
	["⌫", "Einfügen", "Verbinden"],
]
const KEY_PX := Vector2(60, 52)
const NOT_IN_CODE := "0, 1, I, L, O und U kommen in Codes nie vor."
## Zeichen, die es im Code nicht gibt (verwechselbar), mit Meldung statt stummem Ignorieren.
const CONFUSABLE := "01ILOU"

var text := ""
var row := 0
var col := 0
var _text_l: Label
var _note: Label
var _rows: Array = []


func _ready() -> void:
	text = NetCode.normalize(text)
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	box.add_child(UITheme.title_label("Online beitreten", 28))
	var intro := UITheme.label("Einladungscode vom Host eingeben:", "small", UITheme.PARCHMENT_DIM)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(intro)
	# Fehlende Tasten sind Absicht: Ohne diesen Satz wirkt die Tastatur unvollständig.
	var missing := UITheme.label(NOT_IN_CODE, "small", UITheme.PARCHMENT_DIM)
	missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missing.add_theme_font_size_override("font_size", 16)
	box.add_child(missing)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UITheme.plaque_box())
	box.add_child(field)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.add_theme_font_size_override("font_size", 30)
	_text_l.custom_minimum_size = Vector2(560, 48)
	_text_l.clip_text = true
	field.add_child(_text_l)
	for r in KEY_ROWS.size():
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 6)
		box.add_child(line)
		var keys: Array = []
		for k in KEY_ROWS[r]:
			var b := PanelContainer.new()
			var l := Label.new()
			l.text = str(k)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", UITheme.font_bold())
			l.add_theme_font_size_override("font_size", 24)
			b.custom_minimum_size = Vector2(KEY_PX.x * (1.2 if k == "⌫" else 2.9), KEY_PX.y) if r == KEY_ROWS.size() - 1 else KEY_PX
			b.add_child(l)
			line.add_child(b)
			keys.append(b)
		_rows.append(keys)
	# Feste Höhe für die Meldung: Die Tasten darüber verschieben sich nie.
	_note = UITheme.label("", "small", UITheme.WARN)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(560, 50)
	box.add_child(_note)
	_render()


func _render() -> void:
	if _text_l == null:
		return
	var shown := NetCode.pretty(text)
	var open := text.length() < NetCode.SHORT_LENGTH or (text.length() > NetCode.SHORT_LENGTH and text.length() < NetCode.LONG_LENGTH)
	_text_l.text = (shown if shown != "" else "___-___") + ("▏" if open else "")
	_text_l.add_theme_color_override("font_color", UITheme.PARCHMENT if text != "" else UITheme.PARCHMENT_DIM)
	for r in _rows.size():
		for c in _rows[r].size():
			var sel: bool = r == row and c == col
			var b: PanelContainer = _rows[r][c]
			b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if sel else "normal", 8))
			b.get_child(0).add_theme_color_override("font_color", UITheme.FOCUS_TEXT if sel else UITheme.PARCHMENT)


## Meldung unter den Tasten (z. B. warum die Verbindung nicht klappt).
func set_note(t: String, warn := true) -> void:
	if _note != null:
		_note.text = t
		_note.add_theme_color_override("font_color", UITheme.WARN if warn else UITheme.PARCHMENT_DIM)


func handle(cmd: StringName) -> void:
	match cmd:
		&"up", &"down":
			var old_w: float = maxf(KEY_ROWS[row].size() - 1, 1)
			var frac := float(col) / old_w
			row = posmod(row + (1 if cmd == &"down" else -1), KEY_ROWS.size())
			col = clampi(roundi(frac * maxf(KEY_ROWS[row].size() - 1, 1)), 0, KEY_ROWS[row].size() - 1)
		&"left", &"right":
			col = posmod(col + (1 if cmd == &"right" else -1), KEY_ROWS[row].size())
		&"accept":
			press(str(KEY_ROWS[row][col]))
			return
		&"back":
			if text == "":
				_sound("ui_back", -6.0)
				closed.emit()
				return
			_backspace()
		&"x":
			_backspace()
		&"y":
			paste()
			return
		&"start":
			finish()
			return
		_:
			return
	_sound("ui_move", -8.0)
	_render()


func press(k: String) -> void:
	match k:
		"⌫":
			_backspace()
		"Einfügen":
			paste()
		"Verbinden":
			finish()
		_:
			type(k)


## Zeichen anhängen (auch mehrere, z. B. aus der Zwischenablage); alles außer Code-Zeichen fällt weg.
func type(s: String) -> void:
	var add := NetCode.normalize(s)
	if add == "" or text.length() >= NetCode.LONG_LENGTH:
		_sound("trade_no", -12.0)
		return
	text = (text + add).left(NetCode.LONG_LENGTH)
	set_note("")
	_sound("ui_move", -6.0, 1.1)
	# Code vollständig: gleich auf „Verbinden“ springen.
	if text.length() == NetCode.SHORT_LENGTH or text.length() == NetCode.LONG_LENGTH:
		row = KEY_ROWS.size() - 1
		col = KEY_ROWS[row].size() - 1
	_render()


func paste() -> void:
	var clip := DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""
	var found := NetCode.find_in(clip)
	if found == "":
		set_note("In der Zwischenablage ist kein Code.")
		_sound("trade_no", -10.0)
		return
	text = ""
	type(found)


func _backspace() -> void:
	if text == "":
		return
	text = text.left(text.length() - 1)
	set_note("")
	_sound("ui_back", -10.0)
	_render()


func finish() -> void:
	var d: Dictionary = NetCode.decode(text)
	if not d.ok:
		set_note(str(d.err))
		_sound("trade_no", -8.0)
		return
	_sound("ready", -6.0)
	done.emit(NetCode.pretty(text))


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


## Echte Tastatur: Zeichen tippen, Rücktaste löscht, Strg+V fügt ein, Enter verbindet. Pfeile steuern weiter.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or not is_visible_in_tree():
		return
	var k: InputEventKey = event
	match k.keycode:
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_ESCAPE:
			return
		KEY_BACKSPACE:
			_backspace()
		KEY_ENTER, KEY_KP_ENTER:
			if not k.echo:
				finish()
		KEY_V when k.ctrl_pressed or k.meta_pressed:
			if not k.echo:
				paste()
		_:
			var ch := char(k.unicode) if k.unicode > 0 else ""
			if ch == "-" or ch == " ":
				pass
			elif ch != "" and CONFUSABLE.contains(ch.to_upper()):
				set_note(NOT_IN_CODE)
				_sound("trade_no", -12.0)
			elif ch == "" or NetCode.normalize(ch) == "":
				return
			else:
				type(ch)
	get_viewport().set_input_as_handled()


func _sound(name: String, db := 0.0, pitch := 1.0) -> void:
	var a := get_node_or_null("/root/Audio") if is_inside_tree() else null
	if a != null:
		a.play(name, db, pitch)
