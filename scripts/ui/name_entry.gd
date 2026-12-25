extends Control
## Bildschirmtastatur für einen Spielernamen: große Tasten, mit Controller (Steuerkreuz + A), Maus (Zeiger +
## Klick) und echter Tastatur (tippen, Rücktaste, Enter) bedienbar. Oben die Schnellauswahl: Vorschlag
## („Spieler N“) und die zuletzt benutzten Namen.
## Der Besitzer leitet Befehle weiter: handle(cmd), hover(pos) -> Befehl für einen Klick. Echte Tasten liest
## die Tafel selbst (_input) und verschluckt sie, damit Buchstaben wie W/A/S/D nicht steuern; gehört die Tafel
## einem Controller (typing = false), gehen echte Tasten an ihr vorbei.
## Zwei Formen: compact füllt die Karte eines Spielers (Lobby, Platzwahl beim Laden; mehrere gleichzeitig möglich),
## sonst steht die Tafel groß und allein in der Bildmitte (Testpartie).
## Signale: done(name) mit bereinigtem Namen (nie leer), cancelled.

signal done(name: String)
signal cancelled

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const HINTS := "A: Taste · B: löschen · Y: Leerzeichen · +: fertig"
## Wer tippt, braucht nur Enter und Esc (Buchstaben, Leertaste und Rücktaste tun, was draufsteht).
const HINTS_TYPING := "A: fertig · B: abbrechen"

const KEY_ROWS: Array = [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "ß"],
	["Q", "W", "E", "R", "T", "Z", "U", "I", "O", "P", "Ü"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L", "Ö", "Ä"],
	["Y", "X", "C", "V", "B", "N", "M", "-"],
	["⇧", "Leer", "⌫", "Fertig"],
]
## Schmale Form für eine Karte: alphabetisch, sieben Tasten je Reihe.
const COMPACT_ROWS: Array = [
	["A", "B", "C", "D", "E", "F", "G"],
	["H", "I", "J", "K", "L", "M", "N"],
	["O", "P", "Q", "R", "S", "T", "U"],
	["V", "W", "X", "Y", "Z", "Ä", "Ö"],
	["Ü", "ß", "-", "0", "1", "2", "3"],
	["4", "5", "6", "7", "8", "9", "⌫"],
	["⇧", "Leer", "Fertig"],
]
const KEY_PX := Vector2(64, 60)
## Große Tafel mit Finger (Handy quer): breitere Tasten wie bei einer Handy-Tastatur quer.
const FINGER_KEY_PX := Vector2(78, 64)
## Mindesthöhe jeder Taste in der kompakten Tafel (Lobby-Karte).
const KEY_MIN_H := 28.0
## Schmale Form: so viele Namen der Schnellauswahl, zwei je Zeile.
const COMPACT_QUICK := 4

var text := ""
var suggestion := "Spieler 1"
## Schnellauswahl: Vorschlag + zuletzt benutzte Namen.
var quick: Array = []
## Großschreibung für den nächsten Buchstaben (am Wortanfang automatisch an).
var shift := true
## In der Karte eines Spielers statt groß in der Bildmitte. Vor setup() setzen.
var compact := false
## Echte Tastatur tippt in diese Tafel (nur beim Besitzer der Tastatur).
var typing := true
## Fingerform der großen Tafel: breitere Tasten, ohne Tastenhinweise (Leer, ⌫ und Fertig sind selbst Tasten).
var finger := false
## Gewählte Taste: [Zeile, Spalte]; zuerst die Zeilen der Schnellauswahl (quick_rows), dann die Tasten.
var row := 1
var col := 0
var _title := ""
## Controller-Typ für die Tastenbilder der Hinweiszeile (InputRouter.device_kind); "" = allgemein.
var kind := ""
var _text_l: Label
var _rows_box: VBoxContainer
var _rows: Array = []  # je Zeile: Array der Knöpfe (PanelContainer)
var _note: Label
var _hints: Control


## title z. B. „Name für Spieler 2 – Bergvolk“; current = bisheriger Name (leer = Vorschlag zeigen).
func setup(title: String, current: String, default_name: String) -> void:
	_title = title
	suggestion = default_name
	text = "" if current == default_name else current
	quick = [default_name]
	for n in PlayerNames.recent():
		if not quick.has(n):
			quick.append(n)
	if compact:
		quick = quick.slice(0, COMPACT_QUICK)
	row = quick_rows().size() + (0 if compact else 1)  # große Tafel: auf Q, nicht auf den Ziffern
	shift = text == ""


## Vorschlag ändern (der Platz ist auf eine andere Nummer gerückt); Getipptes bleibt.
func suggest(default_name: String) -> void:
	if default_name == suggestion:
		return
	quick[0] = default_name
	suggestion = default_name
	if not _rows.is_empty():
		_rows[0][0].get_child(0).text = default_name
	_render()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact:
		_build_compact()
	else:
		_build_wide()
	_build_rows()
	_render()


## Füllt die Karte, ohne ihr eine Mindestgröße zu geben: Die Karte ändert ihre Größe nie.
func _build_compact() -> void:
	clip_contents = true
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.BRASS_DARK, UITheme.WOOD_DARK, 2, UITheme.R_S, Vector2.ZERO))
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UITheme.plaque_box())
	box.add_child(field)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.clip_text = true
	UITheme.fit_text(_text_l, UITheme.FS_LEAD)
	field.add_child(_text_l)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 3)
	_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_rows_box)
	# Tastenbilder und Meldung teilen sich einen festen Platz: Nichts darüber verschiebt sich.
	var foot := Control.new()
	foot.custom_minimum_size.y = 54
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(foot)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", UITheme.GAP_L)
	flow.add_theme_constant_override("v_separation", 2)
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for part in tr(HINTS_TYPING if typing else HINTS).split(" · ", false):
		flow.add_child(KeyHints.make(kind if kind != "" else "generic", part, UITheme.KEY_GLYPH_SMALL, UITheme.FS_SMALL))
	foot.add_child(flow)
	_hints = flow
	_note = UITheme.label("", "small", UITheme.WARN)
	_note.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_SMALL))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.add_child(_note)


func _build_wide() -> void:
	var dim := ColorRect.new()
	dim.color = UITheme.SCRIM_LIGHT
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
	# Ganz im Bild, auch bei 576 Zeilen (Handy mit Finger, UI-Größe 125 %): sonst als Ganzes kleiner.
	var room := get_viewport_rect().size - Vector2(24, 16) if is_inside_tree() else Vector2.ZERO
	center.add_child(UITheme.fit_box(panel, room))
	var box := VBoxContainer.new()
	# Mit Finger enger um die Tasten: mehr Höhe für die Tastenreihen (jede trifft 44 Punkte, Handy quer).
	box.add_theme_constant_override("separation", UITheme.GAP_XS if finger else UITheme.GAP_L)
	panel.add_child(box)
	var head := UITheme.title_label(_title, UITheme.FS_HEADING)
	head.draw.connect(UITheme.draw_head_divider.bind(head))
	box.add_child(head)
	var field := PanelContainer.new()
	field.add_theme_stylebox_override("panel", UITheme.plaque_box())
	box.add_child(field)
	_text_l = Label.new()
	_text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_l.add_theme_font_override("font", UITheme.font_bold())
	_text_l.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_DISPLAY))
	_text_l.custom_minimum_size = Vector2(520, 46 if finger else 54)
	field.add_child(_text_l)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	box.add_child(_rows_box)
	_note = UITheme.label("", "small", UITheme.PARCHMENT_DIM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note)
	if finger:
		return
	var hints := KeyHints.make(kind if kind != "" else "generic", HINTS)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(hints)


## Schnellauswahl als Zeilen: groß alles in einer, in der Karte zwei Namen je Zeile.
func quick_rows() -> Array:
	if not compact:
		return [quick]
	var out: Array = []
	for i in range(0, quick.size(), 2):
		out.append(quick.slice(i, i + 2))
	return out


## Alle Zeilen der Tafel: Schnellauswahl, dann die Tastenreihen.
func all_rows() -> Array:
	return quick_rows() + (COMPACT_ROWS if compact else KEY_ROWS)


func _build_rows() -> void:
	_rows.clear()
	var quick_n := quick_rows().size()
	for r in all_rows().size():
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 3 if compact else 6)
		if compact:
			line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_rows_box.add_child(line)
		var keys: Array = []
		for k in all_rows()[r]:
			var b := PanelContainer.new()
			var l := Label.new()
			l.text = str(k)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", UITheme.font_bold())
			l.add_theme_font_size_override("font_size", UITheme.FS_SUBHEAD if r < quick_n else UITheme.FS_LEAD)
			if compact:
				# Alle Tasten einer Zeile gleich breit; Text macht sie nie breiter.
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if r < quick_n else TextServer.OVERRUN_NO_TRIMMING
				l.add_theme_font_size_override("font_size", UITheme.FS_SMALL if r < quick_n else mini(UITheme.fs(UITheme.FS_BODY), 24))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.size_flags_vertical = Control.SIZE_FILL
				b.clip_contents = true
				# Kurzwahl-Tasten nie flacher als 28 px, auch wenn große Schrift die Buchstabenreihen höher macht.
				b.custom_minimum_size.y = KEY_MIN_H
			elif r < quick_n:
				b.custom_minimum_size = Vector2(0, 56 if finger else 46)
			elif str(k).length() > 1:
				var kp := FINGER_KEY_PX if finger else KEY_PX
				b.custom_minimum_size = Vector2(kp.x * (3.2 if k == "Leer" else 2.2), kp.y)
			else:
				b.custom_minimum_size = FINGER_KEY_PX if finger else KEY_PX
			b.add_child(l)
			line.add_child(b)
			keys.append(b)
		_rows.append(keys)


func _render() -> void:
	if _text_l == null:
		return
	var shown := text if text != "" else suggestion
	if compact:
		UITheme.set_fit_text(_text_l, shown)
	else:
		_text_l.text = shown
	UITheme.set_caret(_text_l, true)
	_text_l.add_theme_color_override("font_color", UITheme.PARCHMENT if text != "" else UITheme.PARCHMENT_DIM)
	var quick_n := quick_rows().size()
	for r in _rows.size():
		for c in _rows[r].size():
			var sel: bool = r == row and c == col
			var b: PanelContainer = _rows[r][c]
			var sb := UITheme.button_box("focus" if sel else "normal", UITheme.R_S)
			if compact:
				sb.set_content_margin_all(2)
			b.add_theme_stylebox_override("panel", sb)
			var l: Label = b.get_child(0)
			var k := str(all_rows()[r][c])
			if r >= quick_n and k.length() == 1 and k != "ß":
				l.text = k if shift else k.to_lower()
			l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if sel else UITheme.PARCHMENT)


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
			press(str(all_rows()[row][col]), row < quick_rows().size())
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


## Echte Tastatur: Zeichen tippen, Rücktaste löscht, Enter übernimmt, Esc bricht ab. Pfeile und Tab steuern weiter;
## jede andere Taste bleibt hier und löst nirgends ein Kürzel aus.
func _input(event: InputEvent) -> void:
	if not typing or not (event is InputEventKey) or not event.pressed or is_queued_for_deletion():
		return
	var k: InputEventKey = event
	match k.keycode:
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_F11:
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
			if ch == " " or ch == "-" or ch == "'" or ch.to_upper() != ch.to_lower() or ch.is_valid_int():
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
	if _hints != null:
		_hints.visible = t == ""
