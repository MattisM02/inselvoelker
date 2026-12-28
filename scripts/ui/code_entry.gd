extends PanelContainer
## „Online beitreten“: Einladungscode eingeben. Mit Controller (Steuerkreuz + A), Maus und echter Tastatur
## (tippen, Rücktaste, Strg+V einfügen, Enter). Der Code hat 6 Zeichen ("K7P-2QX"; der lange Ersatzcode 15).
## Die Tastatur ist vollständig (alle Ziffern, alle Buchstaben, Strich), damit niemand Tasten vermisst.
## Verwechselbare Zeichen (0, 1, I, L, O, U) kommen im Code nie vor: Ihre Tasten sind grau und geben einen Hinweis.
## Die Tafel passt sich der Bildschirmgröße an (UI-Größe, Textgröße, kleine Fenster): nie abgeschnitten.
## Der kurze Code steht in sechs Feldern (drei, Strich, drei): getippte Zeichen auf Papier, das nächste Feld mit
## Goldrand. „Verbinden“ ist erst mit vollständigem Code der Hauptknopf (Messing), vorher grau wie die toten Tasten.
## Der Besitzer leitet Befehle weiter: handle(cmd), hover(pos) -> Befehl für einen Klick.
## Signale: done(code) mit geprüftem Code, closed.

signal done(code: String)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")

const KEY_ROWS: Array = [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["Q", "W", "E", "R", "T", "Z", "U", "I", "O", "P"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L", "-"],
	["Y", "X", "C", "V", "B", "N", "M"],
	["⌫", "Einfügen", "Verbinden"],
]
## Mit Finger: nur Tasten, die im Code vorkommen (ohne die grauen und den Strich), damit vier Reihen reichen und jede
## Taste mindestens 44 Punkte trifft (Handy quer). Löschen, Einfügen und Verbinden stehen am Ende der Reihen.
const FINGER_ROWS: Array = [
	["2", "3", "4", "5", "6", "7", "8", "9", "⌫"],
	["Q", "W", "E", "R", "T", "Z", "P"],
	["A", "S", "D", "F", "G", "H", "J", "K", "Einfügen"],
	["Y", "X", "C", "V", "B", "N", "M", "Verbinden"],
]
## Breite der Sondertasten in Tastenbreiten (mit Finger).
const FINGER_WIDE := {"⌫": 1.6, "Einfügen": 2.4, "Verbinden": 2.4}
## Tasten ohne Code-Zeichen (grau): Druck gibt nur einen Hinweis.
const DEAD_KEYS := ["0", "1", "I", "L", "O", "U"]
const KEY_PX := Vector2(60, 52)
## Mit Finger: breitere, höhere Tasten (Platz in der Breite ist am Handy quer genug), damit kein Fehlgriff passiert.
const TOUCH_KEY_PX := Vector2(100, 62)
const DEAD_NOTE := "0, O, 1, I, L und U kommen im Code nicht vor."
const INTRO := "Code vom Host"
## Tastenbilder auf den Sondertasten: [Controller, Tastatur]. Die Löschtaste ist auf der Tastatur schon ihr Zeichen.
const KEY_CMDS := {"⌫": [&"x", &""], "Einfügen": [&"y", &"paste"], "Verbinden": [&"start", &"enter"]}
## Platz, den Rahmen, Ränder und Tastenhinweise des Menüs unter- und neben der Tafel brauchen.
const RESERVED := Vector2(128, 150)
## Ein Feld des Codes und die ganze Zeile (feste Größe: nichts verschiebt sich beim Tippen).
const SLOT_PX := Vector2(44, 50)
const FIELD_PX := Vector2(620, 50)

var text := ""
## text ist nur ein Vorschlag (der Code vom letzten Mal): Verbinden nimmt ihn, das erste getippte Zeichen oder
## Löschen ersetzt ihn ganz.
var suggested := false
## Erste Code-Taste („2“), nicht die graue „1“.
var row := 0
var col := 1
## Größe der Tafel (1 = normal); kleiner, wenn sie sonst nicht ins Bild passt.
var fit := 1.0
## Fingerform (beim Öffnen festgelegt): große Tasten, Einleitung entfällt (der Hinweis steht in der Meldungszeile).
var finger := false
## Gerät für die Tastenbilder auf den Sondertasten (set_kind).
var kind := "keyboard"
var _text_l: Label
## Sechs Felder des kurzen Codes und das eine Feld für den langen Ersatzcode (liegt an derselben Stelle).
var _slots: Array = []
var _slot_row: HBoxContainer
var _long: PanelContainer
var _note: Label
var _note_text := ""
var _note_warn := true
var _rows: Array = []
## Tastenreihen dieser Tafel: KEY_ROWS, mit Finger FINGER_ROWS.
var key_rows: Array = KEY_ROWS


func _ready() -> void:
	text = NetCode.normalize(text)
	finger = TouchScale.finger()
	key_rows = FINGER_ROWS if finger else KEY_ROWS
	if finger and row == 0 and col == 1:
		col = 0  # „2“ steht mit Finger ganz links.
	if suggested and (text.length() == NetCode.SHORT_LENGTH or text.length() == NetCode.LONG_LENGTH):
		row = key_rows.size() - 1
		col = key_rows[row].size() - 1
	else:
		suggested = false
	UITheme.menu_panel(self)
	_build(1.0)
	_fit.call_deferred()
	get_viewport().size_changed.connect(_fit)


## Tafel so groß wie möglich, aber ganz im Bild (inkl. Tastenhinweisen darunter).
func _fit() -> void:
	if not is_inside_tree():
		return
	# Mit Finger ist die Tastenzeile darunter flacher (Knöpfe ohne Tastenbilder): weniger Rand.
	var reserved := Vector2(RESERVED.x, 112.0) if finger else RESERVED
	var room := get_viewport().get_visible_rect().size - reserved * Vector2(1.0, UITheme.text_scale)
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
	var head := UITheme.title_label("Online beitreten", roundi(28 * k))
	head.draw.connect(UITheme.draw_head_divider.bind(head))
	box.add_child(head)
	if not finger:
		var intro := UITheme.label(INTRO, "small", UITheme.PARCHMENT_DIM)
		_shrink(intro, k)
		intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(intro)
	var field := Control.new()
	field.custom_minimum_size = (FIELD_PX * k).round()
	box.add_child(field)
	_slot_row = HBoxContainer.new()
	_slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_slot_row.add_theme_constant_override("separation", roundi(UITheme.GAP_M * k))
	_slot_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.add_child(_slot_row)
	_slots = []
	for i in NetCode.SHORT_LENGTH:
		if i == NetCode.SHORT_LENGTH >> 1:
			var dash := UITheme.label("–", "body", UITheme.PARCHMENT_DIM)
			dash.add_theme_font_override("font", UITheme.font_bold())
			dash.add_theme_font_size_override("font_size", roundi(UITheme.FS_HEADING * k))
			dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dash.custom_minimum_size.x = roundi(UITheme.GAP_XXL * k)
			_slot_row.add_child(dash)
		var slot := PanelContainer.new()
		slot.custom_minimum_size = (SLOT_PX * k).round()
		var ch := Label.new()
		ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ch.add_theme_font_override("font", UITheme.font_bold())
		ch.add_theme_font_size_override("font_size", roundi(UITheme.FS_HEADING * k))
		ch.add_theme_color_override("font_color", UITheme.INK)
		slot.add_child(ch)
		_slot_row.add_child(slot)
		_slots.append(slot)
	_long = PanelContainer.new()
	_long.add_theme_stylebox_override("panel", UITheme.plaque_box())
	_long.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.add_child(_long)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.add_theme_font_size_override("font_size", roundi(UITheme.FS_HEADING * k))
	_text_l.add_theme_color_override("font_color", UITheme.PARCHMENT)
	_text_l.clip_text = true
	_long.add_child(_text_l)
	for r in key_rows.size():
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", roundi(6 * k))
		box.add_child(line)
		var keys: Array = []
		for key in key_rows[r]:
			var b := PanelContainer.new()
			var l := Label.new()
			l.text = str(key)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", UITheme.font_bold())
			l.add_theme_font_size_override("font_size", roundi(UITheme.FS_LEAD * k))
			var kp := TOUCH_KEY_PX if finger else KEY_PX
			var px := Vector2(kp.x * (1.6 if key == "⌫" else 3.6), kp.y) if r == KEY_ROWS.size() - 1 else kp
			if finger:
				px = Vector2(kp.x * float(FINGER_WIDE.get(key, 1.0)), kp.y)
			b.custom_minimum_size = (px * k).round()
			b.set_meta("label", l)
			if KEY_CMDS.has(key):
				var h := HBoxContainer.new()
				h.alignment = BoxContainer.ALIGNMENT_CENTER
				h.add_theme_constant_override("separation", roundi(UITheme.GAP_M * k))
				h.add_child(l)
				b.add_child(h)
			else:
				b.add_child(l)
			line.add_child(b)
			keys.append(b)
		_rows.append(keys)
	# Feste Höhe für die Meldung: Die Tasten darüber verschieben sich nie.
	_note = UITheme.label("", "small", UITheme.WARN)
	_shrink(_note, k)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(620, 36 if finger else 50) * k
	box.add_child(_note)
	set_note(_note_text, _note_warn)
	set_kind(kind)
	_render()


## Tastenbilder des zuletzt benutzten Geräts auf Löschen, Einfügen und Verbinden (mit Finger keine).
func set_kind(k: String) -> void:
	kind = k
	for r in _rows.size():
		for c in _rows[r].size():
			var cmds: Array = KEY_CMDS.get(str(key_rows[r][c]), [])
			if cmds.is_empty():
				continue
			var h: Control = _rows[r][c].get_child(0)
			if h.get_child_count() > 1:
				var old := h.get_child(0)
				h.remove_child(old)
				old.queue_free()
			var cmd: StringName = cmds[1 if kind == "keyboard" else 0]
			if cmd == &"" or finger or ControllerType.eff(kind) == "touch":
				continue
			var g := ButtonGlyph.make(kind, cmd, UITheme.KEY_GLYPH_SMALL * fit)
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(g)
			h.move_child(g, 0)


static func _shrink(l: Label, k: float) -> void:
	if k < 1.0:
		l.add_theme_font_size_override("font_size", maxi(10, roundi(l.get_theme_font_size("font_size") * k)))


func _render() -> void:
	if _text_l == null:
		return
	# Kurzer Code: sechs Felder. Der lange Ersatzcode (ab dem siebten Zeichen) steht in einer Zeile an derselben Stelle.
	var long_code := text.length() > NetCode.SHORT_LENGTH
	_text_l.text = NetCode.pretty(text)
	UITheme.set_caret(_text_l, long_code and text.length() < NetCode.LONG_LENGTH)
	_long.visible = long_code
	_slot_row.visible = not long_code
	for i in _slots.size():
		var filled := i < text.length()
		var slot: PanelContainer = _slots[i]
		slot.add_theme_stylebox_override("panel", UITheme.plaque_box(UITheme.PAPER, UITheme.BRASS, UITheme.R_S) if filled
			else UITheme.plaque_box(UITheme.WOOD_DARK, UITheme.GOLD if i == text.length() else UITheme.BRASS_DARK, UITheme.R_S))
		slot.get_child(0).text = text[i] if filled else ""
	var full := complete()
	for r in _rows.size():
		for c in _rows[r].size():
			var sel: bool = r == row and c == col
			var b: PanelContainer = _rows[r][c]
			var key := str(key_rows[r][c])
			var go := key == "Verbinden"
			# Grau: Tasten ohne Code-Zeichen und „Verbinden“, solange der Code unvollständig ist.
			var dead: bool = key in DEAD_KEYS or (go and not full)
			if go and full:
				b.add_theme_stylebox_override("panel", UITheme.primary_box("focus" if sel else "normal", UITheme.R_S))
				b.get_meta("label").add_theme_color_override("font_color", UITheme.INK)
			else:
				b.add_theme_stylebox_override("panel", UITheme.button_box("focus" if sel else "normal", UITheme.R_S))
				b.get_meta("label").add_theme_color_override("font_color", UITheme.PARCHMENT_DIM if dead else (UITheme.FOCUS_TEXT if sel else UITheme.PARCHMENT))
			b.modulate.a = 0.45 if dead and not sel else 1.0


## Vollständig getippt (kurzer Code oder langer Ersatzcode)? Erst dann ist „Verbinden“ der Hauptknopf.
func complete() -> bool:
	return text.length() == NetCode.SHORT_LENGTH or text.length() == NetCode.LONG_LENGTH


## Meldung unter den Tasten (z. B. warum die Verbindung nicht klappt); leer = nichts (mit Finger INTRO).
func set_note(t: String, warn := true) -> void:
	_note_text = t
	_note_warn = warn
	if _note != null:
		_note.text = t if t != "" else (INTRO if finger else "")
		_note.add_theme_color_override("font_color", UITheme.WARN if warn and t != "" else UITheme.PARCHMENT_DIM)


func handle(cmd: StringName) -> void:
	match cmd:
		&"up", &"down":
			var old_w: float = maxf(key_rows[row].size() - 1, 1)
			var frac := float(col) / old_w
			row = posmod(row + (1 if cmd == &"down" else -1), key_rows.size())
			col = clampi(roundi(frac * maxf(key_rows[row].size() - 1, 1)), 0, key_rows[row].size() - 1)
		&"left", &"right":
			col = posmod(col + (1 if cmd == &"right" else -1), key_rows[row].size())
		&"accept":
			press(str(key_rows[row][col]))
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
	if suggested and add != "":
		text = ""
	suggested = false
	if add == "" or text.length() >= NetCode.LONG_LENGTH:
		_sound("trade_no", -12.0)
		return
	text = (text + add).left(NetCode.LONG_LENGTH)
	set_note("")
	_sound("ui_move", -6.0, 1.1)
	# Code vollständig: gleich auf „Verbinden“ springen.
	if text.length() == NetCode.SHORT_LENGTH or text.length() == NetCode.LONG_LENGTH:
		row = key_rows.size() - 1
		col = key_rows[row].size() - 1
	_render()


## Nur für Tests ohne Fenster: Der Headless-Treiber hat keine Zwischenablage (clipboard_set verpufft).
static var test_clipboard = null


## Einladungscode in der Zwischenablage ("" = keiner).
static func clipboard_code() -> String:
	var clip: String = str(test_clipboard) if test_clipboard != null else (DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else "")
	return NetCode.find_in(clip)


func paste() -> void:
	var found := clipboard_code()
	if found == "":
		set_note("In der Zwischenablage ist kein Code.")
		_sound("trade_no", -10.0)
		return
	text = ""
	type(found)


func _backspace() -> void:
	if text == "":
		return
	text = "" if suggested else text.left(text.length() - 1)
	suggested = false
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
