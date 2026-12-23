extends PanelContainer
## „Online beitreten“: Einladungscode eingeben. Mit Controller (Steuerkreuz + A), Maus und echter Tastatur
## (tippen, Rücktaste, Strg+V einfügen, Enter). Der Code hat 6 Zeichen ("K7P-2QX"; der lange Ersatzcode 15).
## Die Tastatur ist vollständig (alle Ziffern, alle Buchstaben, Strich), damit niemand Tasten vermisst.
## Verwechselbare Zeichen (0, 1, I, L, O, U) kommen im Code nie vor: Ihre Tasten sind grau und geben einen Hinweis.
## Die Tafel passt sich der Bildschirmgröße an (UI-Größe, Textgröße, kleine Fenster): nie abgeschnitten.
## Der Besitzer leitet Befehle weiter: handle(cmd), hover(pos) -> Befehl für einen Klick.
## Signale: done(code) mit geprüftem Code, closed.

signal done(code: String)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const NetCode = preload("res://scripts/net/net_code.gd")

const KEY_ROWS: Array = [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["Q", "W", "E", "R", "T", "Z", "U", "I", "O", "P"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L", "-"],
	["Y", "X", "C", "V", "B", "N", "M"],
	["⌫", "Einfügen", "Verbinden"],
]
## Tasten ohne Code-Zeichen (grau): Druck gibt nur einen Hinweis.
const DEAD_KEYS := ["0", "1", "I", "L", "O", "U"]
const KEY_PX := Vector2(60, 52)
const DEAD_NOTE := "0, O, 1, I, L und U kommen im Code nicht vor."
const HINT := "Graue Tasten: Diese Zeichen kommen in Codes nie vor."
## Platz, den Rahmen, Ränder und Tastenhinweise des Menüs unter- und neben der Tafel brauchen.
const RESERVED := Vector2(128, 150)

var text := ""
## Erste Code-Taste („2“), nicht die graue „1“.
var row := 0
var col := 1
## Größe der Tafel (1 = normal); kleiner, wenn sie sonst nicht ins Bild passt.
var fit := 1.0
var _text_l: Label
var _note: Label
var _note_text := ""
var _note_warn := true
var _rows: Array = []


func _ready() -> void:
	text = NetCode.normalize(text)
	UITheme.menu_panel(self)
	_build(1.0)
	_fit.call_deferred()
	get_viewport().size_changed.connect(_fit)


## Tafel so groß wie möglich, aber ganz im Bild (inkl. Tastenhinweisen darunter).
func _fit() -> void:
	if not is_inside_tree():
		return
	var room := get_viewport().get_visible_rect().size - RESERVED * Vector2(1.0, UITheme.text_scale)
	_build(1.0)
	var need := get_combined_minimum_size()
	var k := clampf(minf(room.x / need.x, room.y / need.y), 0.4, 1.0)
	if not is_equal_approx(k, fit):
		_build(k)


func _build(k: float) -> void:
	fit = k
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows = []
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(10 * k))
	add_child(box)
	box.add_child(UITheme.title_label("Online beitreten", roundi(28 * k)))
	var intro := UITheme.label("Einladungscode vom Host eingeben:", "small", UITheme.PARCHMENT_DIM)
	_shrink(intro, k)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(intro)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UITheme.plaque_box())
	box.add_child(field)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.add_theme_font_size_override("font_size", roundi(UITheme.FS_HEADING * k))
	_text_l.custom_minimum_size = Vector2(620, 48) * k
	_text_l.clip_text = true
	field.add_child(_text_l)
	for r in KEY_ROWS.size():
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", roundi(6 * k))
		box.add_child(line)
		var keys: Array = []
		for key in KEY_ROWS[r]:
			var b := PanelContainer.new()
			var l := Label.new()
			l.text = str(key)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", UITheme.font_bold())
			l.add_theme_font_size_override("font_size", roundi(UITheme.FS_LEAD * k))
			var px := Vector2(KEY_PX.x * (1.6 if key == "⌫" else 3.6), KEY_PX.y) if r == KEY_ROWS.size() - 1 else KEY_PX
			b.custom_minimum_size = (px * k).round()
			b.add_child(l)
			line.add_child(b)
			keys.append(b)
		_rows.append(keys)
	# Feste Höhe für die Meldung: Die Tasten darüber verschieben sich nie.
	_note = UITheme.label("", "small", UITheme.WARN)
	_shrink(_note, k)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(620, 50) * k
	box.add_child(_note)
	set_note(_note_text, _note_warn)
	_render()


static func _shrink(l: Label, k: float) -> void:
	if k < 1.0:
		l.add_theme_font_size_override("font_size", maxi(10, roundi(l.get_theme_font_size("font_size") * k)))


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
			var dead: bool = KEY_ROWS[r][c] in DEAD_KEYS
			b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if sel else "normal", UITheme.R_S))
			b.get_child(0).add_theme_color_override("font_color", UITheme.FOCUS_TEXT if sel else (UITheme.PARCHMENT_DIM if dead else UITheme.PARCHMENT))
			b.modulate.a = 0.45 if dead and not sel else 1.0


## Meldung unter den Tasten (z. B. warum die Verbindung nicht klappt); leer = Hinweis zu den grauen Tasten.
func set_note(t: String, warn := true) -> void:
	_note_text = t
	_note_warn = warn
	if _note != null:
		_note.text = t if t != "" else HINT
		_note.add_theme_color_override("font_color", UITheme.WARN if warn and t != "" else UITheme.PARCHMENT_DIM)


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
		"-":
			set_note("Den Strich setzt das Spiel von selbst.", false)
		_:
			if k in DEAD_KEYS:
				set_note(DEAD_NOTE, false)
				_sound("trade_no", -12.0)
			else:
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


## Nur für Tests ohne Fenster: Der Headless-Treiber hat keine Zwischenablage (clipboard_set verpufft).
static var test_clipboard = null


func paste() -> void:
	var clip: String = str(test_clipboard) if test_clipboard != null else (DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else "")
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
			if ch == "" or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
				return
			if ch == "-" or ch == " " or ch == "_" or ch == "/" or ch == ".":
				pass  # Trennzeichen: nur Anzeige, werden nie Teil des Codes
			elif NetCode.normalize(ch) != "":
				type(ch)
			elif "0O1IL".contains(ch.to_upper()) or ch.to_upper() == "U":
				# Verwechselbare Zeichen gibt es im Code nicht: Hinweis statt Befehl (I wäre sonst „Infos“).
				set_note(DEAD_NOTE, false)
			elif ch.to_upper() == ch.to_lower() and not ch.is_valid_int():
				return
			else:
				set_note("Dieses Zeichen kommt im Code nicht vor.", false)
	get_viewport().set_input_as_handled()


func _sound(name: String, db := 0.0, pitch := 1.0) -> void:
	var a := get_node_or_null("/root/Audio") if is_inside_tree() else null
	if a != null:
		a.play(name, db, pitch)
