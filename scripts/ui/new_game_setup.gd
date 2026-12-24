extends PanelContainer
## „Neues Spiel“ (Mattis 18.12.2026): erste Tafel vor der Lobby. Hier steht, wie viele Geräte mitspielen
## (Controller; die Tastatur zählt als eins) und wie viele Menschen. Spieler ≥ Controller: mehrere Spieler
## dürfen sich einen Controller teilen (ersetzt den alten Modus „Zu zweit an einem Controller“).
## Freie Plätze bis 3 (Archipel: bis 2) füllen in der Lobby wie bisher Computergegner auf.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A auf „Weiter“ öffnet die Lobby,
## B schließt. Alles mit einem Gerät bedienbar.
## Brettgröße (Mattis 22.12.2026): wird hier gewählt, nicht mehr in der Lobby (values.board, Preset aus
## Lobby.BOARD_SIZES). Online hosten (online = true) zeigt nur Modus, Brett und Weiter: Online spielt jeder an
## seinem eigenen Rechner. Archipel spielt auf seiner eigenen Inselwelt; die Zeile zeigt das nur an.
## Siegpunkte (Mattis 23.12.2026): ebenfalls hier statt in der Lobby (values.win, Lobby.WIN_MIN bis zum
## Höchstwert des Bretts). Jeder Wechsel der Brettgröße setzt den Wert auf deren Vorgabe, danach frei verstellbar.

signal start_requested(values: Dictionary)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const ValueCell = preload("res://scripts/ui/value_cell.gd")

const MAX_PLAYERS := 4
const Lobby = preload("res://scripts/ui/lobby.gd")
const ROWS_LOCAL: Array = ["mode", "controllers", "players", "board", "win", "start"]
const ROWS_ONLINE: Array = ["mode", "board", "win", "start"]
const MODES: Array = ["classic", "archipel"]
const MODE_NAMES := {"classic": "Klassisch", "archipel": "Archipel", "aufbau": "Aufbau (Vorschau)", "archipel_load": "Archipel fortsetzen",
	"archipel_online_load": "Online-Archipel fortsetzen"}
const LABELS := {
	"mode": "Modus",
	"controllers": "Controller",
	"players": "Spieler",
	"board": "Brettgröße",
	"win": "Siegpunkte",
	"start": "Weiter",
}
const ROW_H := UITheme.ROW_H
const TouchScale = preload("res://scripts/ui/touch_scale.gd")
const ROW_FONT := UITheme.FS_SUBHEAD

## {controllers, players, board, win}
var values := {"controllers": 1, "players": 1, "board": "standard", "win": 10}
## Siegpunkte von Hand verändert? Dann bleiben sie beim erneuten Öffnen der Tafel (ein Brettwechsel setzt zurück).
var win_touched := false
static var last_win_touched := false
## Zuletzt gewählte Werte (bleiben bis zum Beenden erhalten).
static var last_values: Dictionary = {}
## Spielmodus: "classic" (heutiges Spiel) oder "archipel" (Testmodus Inselvölker 2.0). Steht bewusst
## nicht in values; start_requested bekommt ihn nur im Archipel-Modus als Schlüssel "mode" mit.
var mode := "classic"
static var last_mode := "classic"
## Die gemerkten Werte stammen aus der Optionsdatei (recall): Die Geräte können seitdem andere sein.
static var _recalled := false
var _index := 0
## Tafel für „Online hosten“ (vor setup() setzen): nur Modus, Brett, Weiter.
var online := false
## Der dritte Modus „Aufbau“ steht zur Wahl (Vorschau: nur mit --dev, main_menu.gd).
var aufbau_choice := false
## Zeilen dieser Tafel (ROWS_LOCAL oder ROWS_ONLINE).
var rows: Array = ROWS_LOCAL
## Je Brettgröße {fields, harbors, win_points} oder leer (ungültig: wird übersprungen).
var _boards: Array = []
var _list: VBoxContainer
var _note: Label
var _note_slot: Control
const NOTE_H := 56.0
var _title: Label


func _init() -> void:
	custom_minimum_size = Vector2(620, 0)
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.GAP_L)
	add_child(box)
	_title = UITheme.title_label("Neues Spiel", UITheme.FS_HEADING)
	_title.draw.connect(UITheme.draw_head_divider.bind(_title))
	box.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", UITheme.fs(UITheme.FS_BODY))
	_note.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	# Fester Platz für zwei Zeilen: wechselnder Text verschiebt nichts.
	_note_slot = UITheme.fixed_slot(_note, NOTE_H)
	box.add_child(_note_slot)
	_note.resized.connect(_fit_note)


## Vorbelegung: zuletzt gewählte Werte, sonst so viele Controller wie angeschlossen (mindestens 1) und je
## Controller ein Spieler. Fokus auf „Weiter“: ein Gerät allein startet mit einem Druck.
## board = Brettgröße aus den Einstellungen (gilt, solange hier noch nichts gewählt wurde).
func setup(connected_pads: int, board := "standard") -> void:
	rows = ROWS_ONLINE if online else ROWS_LOCAL
	_title.text = "Online hosten" if online else "Neues Spiel"
	_boards = Lobby.board_infos()
	var c := clampi(connected_pads, 1, MAX_PLAYERS)
	values = {"controllers": c, "players": c, "board": board, "win": 10}
	win_touched = last_win_touched and last_values.has("win")
	if not last_values.is_empty():
		values.controllers = clampi(int(last_values.get("controllers", c)), 1, MAX_PLAYERS)
		if _recalled:
			# Vom letzten Mal: nie mehr Geräte vorschlagen, als jetzt da sind (Controller plus Tastatur).
			values.controllers = mini(values.controllers, clampi(connected_pads + 1, 1, MAX_PLAYERS))
		values.players = clampi(int(last_values.get("players", c)), values.controllers, MAX_PLAYERS)
		values.board = str(last_values.get("board", board))
	if online:
		values.controllers = 1
		values.players = 1
	if not _board_ok(_board_index()):
		values.board = _first_board()
	values.win = int(last_values.get("win", 0)) if win_touched else _board_win()
	_fit_win()
	mode = last_mode if MODES.has(last_mode) else "classic"
	_fit_players()
	_index = rows.find("start")
	_render()


## Zuletzt gewählte Werte für die Optionsdatei (Settings "last_game").
static func remembered() -> Dictionary:
	var out := last_values.duplicate()
	out["mode"] = last_mode
	out["win_touched"] = last_win_touched
	return out


## Werte vom letzten Spielstart aus der Optionsdatei übernehmen, solange in dieser Sitzung noch nichts gewählt wurde.
static func recall(saved: Dictionary) -> void:
	if not last_values.is_empty() or saved.is_empty():
		return
	for key in ["controllers", "players", "board", "win"]:
		if saved.has(key):
			last_values[key] = saved[key]
	last_win_touched = bool(saved.get("win_touched", false)) and last_values.has("win")
	if MODES.has(str(saved.get("mode", ""))):
		last_mode = str(saved.mode)
	_recalled = not last_values.is_empty()


func current_row() -> String:
	return rows[clampi(_index, 0, rows.size() - 1)]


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
		&"accept", &"start":
			if cmd == &"start" or current_row() == "start":
				if online:
					last_values["board"] = values.board
					last_values["win"] = values.win
				else:
					last_values = values.duplicate()
				last_win_touched = win_touched
				last_mode = "archipel" if mode in ["archipel_load", "archipel_online_load"] else mode
				_recalled = false
				var out := values.duplicate()
				if mode != "classic":
					out["mode"] = mode
				start_requested.emit(out)
				return
			_change(1)
		&"back":
			closed.emit()
			return
		_:
			return
	_render()


## Maus: markiert die Zeile unter dem Zeiger; Klick auf die linke Hälfte des Werts (⯇) verringert, sonst wie A.
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_list, pos)
	if i < 0 or i >= rows.size():
		return &""
	if i != _index:
		_index = i
		_render()
	return Pointer.value_row_cmd(_list.get_child(i), pos)


## Links/Rechts: Controller 1–4 (Spieler wachsen mit), Spieler von der Controllerzahl bis 4 (umlaufend).
func _change(step: int) -> void:
	match current_row():
		"mode":
			# Liegt eine gespeicherte Archipel-Partie vor, gibt es als weitere Wahl „Archipel fortsetzen“; die Partie,
			# die der Host online gespeichert hat, liegt auf einem eigenen Platz („Online-Archipel fortsetzen“).
			var base: Array = MODES + (["aufbau"] if aufbau_choice else [])
			var modes: Array = base + (["archipel_load"] if ASave.exists() else []) + (["archipel_online_load"] if ASave.exists(true) else [])
			if online:
				modes = base
			mode = modes[posmod(modes.find(mode) + step, modes.size())]
			_fit_players()
		"controllers":
			values.controllers = posmod(int(values.controllers) - 1 + step, max_players()) + 1
			values.players = maxi(int(values.players), int(values.controllers))
		"players":
			var lo := int(values.controllers)
			var span := max_players() - lo + 1
			values.players = lo + posmod(int(values.players) - lo + step, span)
		"board":
			if _archipel():
				return
			var n := Lobby.BOARD_SIZES.size()
			var idx := _board_index()
			for k in n:
				idx = posmod(idx + step, n)
				if _board_ok(idx):
					values.board = Lobby.BOARD_SIZES[idx][0]
					# Mattis 23.12.2026: Jeder Wechsel der Brettgröße springt auf deren Vorgabe, auch nach Verstellen.
					values.win = _board_win()
					win_touched = false
					_fit_win()
					_fit_players()
					return
		"win":
			if _archipel():
				return
			# Wie bisher in der Lobby: am Rand bleibt der Wert stehen.
			var w := clampi(int(values.win) + step, Lobby.WIN_MIN, win_max())
			if w != int(values.win):
				values.win = w
				win_touched = true


## Archipel (neu oder fortgesetzt): eigene Inselwelt, die Brettgröße gilt dort nicht.
func _archipel() -> bool:
	return mode != "classic" and mode != "aufbau"


func _board_index() -> int:
	for i in Lobby.BOARD_SIZES.size():
		if Lobby.BOARD_SIZES[i][0] == str(values.get("board", "")):
			return i
	return -1


## Höchstes Siegpunkt-Ziel der gewählten Brettgröße (mit allen Gebäuden und beiden Titeln erreichbar).
func win_max() -> int:
	var i := _board_index()
	var info: Dictionary = _boards[i] if _board_ok(i) else {}
	return clampi(int(info.get("win_max", Lobby.WIN_MAX)), Lobby.WIN_MIN, Lobby.WIN_MAX)


## Vorgabe der gewählten Brettgröße (balance.json).
func _board_win() -> int:
	var i := _board_index()
	var info: Dictionary = _boards[i] if _board_ok(i) else {}
	return clampi(int(info.get("win_points", 10)), Lobby.WIN_MIN, win_max())


## Höchstzahl Spieler: auf dem Brett „Sehr klein“ nur 3 (siehe Lobby.max_seats), sonst 4.
func max_players() -> int:
	return Lobby.SEATS_SEHR_KLEIN if str(values.get("board", "")) == "sehr_klein" and not _archipel() else MAX_PLAYERS


func _fit_players() -> void:
	values.controllers = mini(int(values.controllers), max_players())
	values.players = clampi(int(values.players), int(values.controllers), max_players())


func _fit_win() -> void:
	values.win = clampi(int(values.win), Lobby.WIN_MIN, win_max())


func _board_ok(idx: int) -> bool:
	return idx >= 0 and idx < _boards.size() and not _boards[idx].is_empty()


func _first_board() -> String:
	for i in Lobby.BOARD_SIZES.size():
		if _board_ok(i):
			return Lobby.BOARD_SIZES[i][0]
	return "standard"


func value_text(key: String) -> String:
	match key:
		"mode":
			return "⯇ %s ⯈" % MODE_NAMES.get(mode, "Klassisch")
		"controllers", "players":
			return "⯇ %d ⯈" % int(values[key])
		"board":
			if _archipel():
				return tr("Inselwelt")
			var i := _board_index()
			return "⯇ %s ⯈" % tr(Lobby.BOARD_SIZES[i][1] if i >= 0 else "Normal")
		"win":
			# Archipel: Ziel ist das Monument, die Zeile bleibt (ausgegraut) stehen, damit nichts rutscht.
			if _archipel():
				return "–"
			return "⯇ %d ⯈" % int(values.win)
	return ""


## Erklärung unter der Tafel: wer teilt sich ein Gerät, wie viele Computer füllen auf.
## Jeder Teil wird vor dem Einsetzen der Zahlen übersetzt; der fertige Satz steht so nicht in der Übersetzungstabelle.
func note_text() -> String:
	var c := int(values.controllers)
	var p := int(values.players)
	var parts: Array = []
	# Beschädigt, aus einer neueren Version oder nach alten Regeln: Weiter startet eine neue Partie (die Datei bleibt).
	if mode in ["archipel_load", "archipel_online_load"] and ASave.message(mode == "archipel_online_load") != "":
		return tr(ASave.message(mode == "archipel_online_load"))
	if mode == "archipel_load":
		return tr("Setzt die gespeicherte Archipel-Partie fort. Alle Spieler nutzen dieses Gerät.")
	if mode == "archipel_online_load":
		return tr("Setzt die gespeicherte Online-Partie fort. Alle Spieler nutzen dieses Gerät.")
	if mode == "aufbau" and current_row() == "mode":
		return tr("Aufbau: Insulaner ernten in Echtzeit, alle bauen gleichzeitig. Eine Partie dauert etwa 20 Minuten.")
	if mode == "archipel" and current_row() == "mode":
		return tr("Archipel: eigene Heimatinsel, Seewege und ein Monument als Ziel. Eine Partie dauert etwa 40 Minuten.")
	if current_row() == "board":
		if _archipel():
			return tr("Archipel spielt auf seiner eigenen Inselwelt; die Brettgröße gilt nur im klassischen Spiel.")
		var i := _board_index()
		var info: Dictionary = _boards[i] if _board_ok(i) else {}
		if not info.is_empty():
			return tr("%d Felder · %d Häfen · Ziel %d Punkte.") % [int(info.fields), int(info.harbors), int(values.win)]
	if online:
		return tr("Gäste treten mit dem Einladungscode bei. Freie Plätze füllen Computergegner auf.")
	if p > c:
		if c == 1:
			parts.append(tr("Alle %d Spieler teilen sich einen Controller.") % p)
		else:
			parts.append(tr("%d Spieler teilen sich %d Controller.") % [p, c])
	else:
		parts.append(tr("Jeder Spieler hat einen eigenen Controller. Die Tastatur zählt als einer."))
	var least := Lobby.MIN_SEATS_ARCHIPEL if mode in ["archipel", "aufbau"] else Lobby.MIN_SEATS
	if p < least:
		parts.append(tr("Computergegner füllen auf %d Plätze auf.") % least)
	return " ".join(parts)


## Zeilenhöhe: mit Finger auf kleinem Bild so hoch, dass jede Zeile mindestens 44 Punkte trifft (am PC ROW_H).
## Platz der Tafel (Hauptmenü): Mit Finger auf kleinem Bild fällt der Hinweis unter der Liste weg, wenn die Tafel
## sonst verkleinert würde (die Zeilen blieben unter 44 Punkten). Am PC unverändert.
func fit_room(room: Vector2) -> void:
	_room = room
	_fit_note_room.call_deferred()


var _room := Vector2.ZERO


## Nach jedem Aufbau der Zeilen (deren Höhe hängt am Finger) und bei neuem Platz.
func _fit_note_room() -> void:
	if _note_slot == null:
		return
	if not TouchScale.finger() or _room.y <= 0.0:
		_note_slot.visible = true
		return
	var sep := float((_note_slot.get_parent() as BoxContainer).get_theme_constant("separation"))
	var need := get_combined_minimum_size().y + (0.0 if _note_slot.visible else NOTE_H + sep)
	_note_slot.visible = need <= _room.y


func row_h() -> float:
	var px: float = TouchScale.pitch_px((Engine.get_main_loop() as SceneTree).root)
	return maxf(ROW_H, px - float(_list.get_theme_constant("separation")))


func _render() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for i in rows.size():
		var key: String = rows[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_button_box(i == _index) if key == "start" else UITheme.row_box(i == _index))
		var line := HBoxContainer.new()
		row.add_child(UITheme.fixed_slot(line, row_h() - 8.0))
		var name_l := Label.new()
		name_l.text = LABELS[key]
		name_l.add_theme_font_size_override("font_size", ROW_FONT)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == "start":
			name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_l.add_theme_font_override("font", UITheme.font_bold())
		name_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		var val_col := UITheme.PARCHMENT_DIM if key in ["board", "win"] and _archipel() else UITheme.row_text_color(i == _index)
		var val_l := ValueCell.make(value_text(key), ROW_FONT, val_col, i == _index)
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
	_note.text = note_text()
	_fit_note()
	_fit_note_room.call_deferred()


## Hinweis in seinen festen Platz einpassen: Schrift kleiner (nie unter UITheme.MIN_FONT), bis er in die
## Höhe passt; bei großer Schrift (130 %) liefe er sonst in die dritte Zeile über die Tafel hinaus.
func _fit_note() -> void:
	var font: Font = _note.get_theme_font("font")
	var w := _note.size.x
	if font == null or w < 10.0 or _note.text == "":
		return
	var fs := UITheme.fs(UITheme.FS_BODY)
	while fs > UITheme.MIN_FONT and font.get_multiline_string_size(tr(_note.text), HORIZONTAL_ALIGNMENT_LEFT, w, fs).y > NOTE_H + 0.5:
		fs -= 1
	if _note.get_theme_font_size("font_size") != fs:
		_note.add_theme_font_size_override("font_size", fs)
