extends PanelContainer
## „Neues Spiel“ (Mattis 18.12.2026): erste Tafel vor der Lobby. Hier steht, wie viele Geräte mitspielen
## (Controller; die Tastatur zählt als eins) und wie viele Menschen. Spieler ≥ Controller: mehrere Spieler
## dürfen sich einen Controller teilen (ersetzt den alten Modus „Zu zweit an einem Controller“).
## Freie Plätze bis 3 (Archipel: bis 2) füllen in der Lobby wie bisher Computergegner auf.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A auf „Weiter“ öffnet die Lobby,
## B schließt. Alles mit einem Gerät bedienbar.

signal start_requested(values: Dictionary)
signal closed

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")

const MAX_PLAYERS := 4
const Lobby = preload("res://scripts/ui/lobby.gd")
const ROWS: Array = ["mode", "controllers", "players", "start"]
const MODES: Array = ["classic", "archipel"]
const MODE_NAMES := {"classic": "Klassisch", "archipel": "Archipel (Test)", "archipel_load": "Archipel fortsetzen",
	"archipel_online_load": "Online-Archipel fortsetzen"}
const LABELS := {
	"mode": "Modus",
	"controllers": "Controller",
	"players": "Spieler",
	"start": "Weiter",
}
const ROW_H := 46.0
const ROW_FONT := 22

## {controllers, players}
var values := {"controllers": 1, "players": 1}
## Zuletzt gewählte Werte (bleiben bis zum Beenden erhalten).
static var last_values: Dictionary = {}
## Spielmodus: "classic" (heutiges Spiel) oder "archipel" (Testmodus Inselvölker 2.0). Steht bewusst
## nicht in values; start_requested bekommt ihn nur im Archipel-Modus als Schlüssel "mode" mit.
var mode := "classic"
static var last_mode := "classic"
var _index := 0
var _list: VBoxContainer
var _note: Label


func _init() -> void:
	custom_minimum_size = Vector2(620, 0)
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	box.add_child(UITheme.title_label("Neues Spiel", 32))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", UITheme.fs(19))
	_note.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	# Fester Platz für zwei Zeilen: wechselnder Text verschiebt nichts.
	box.add_child(UITheme.fixed_slot(_note, 56))


## Vorbelegung: zuletzt gewählte Werte, sonst so viele Controller wie angeschlossen (mindestens 1) und je
## Controller ein Spieler. Fokus auf „Weiter“: ein Gerät allein startet mit einem Druck.
func setup(connected_pads: int) -> void:
	var c := clampi(connected_pads, 1, MAX_PLAYERS)
	values = {"controllers": c, "players": c}
	if not last_values.is_empty():
		values.controllers = clampi(int(last_values.get("controllers", c)), 1, MAX_PLAYERS)
		values.players = clampi(int(last_values.get("players", c)), values.controllers, MAX_PLAYERS)
	mode = last_mode if MODES.has(last_mode) else "classic"
	_index = ROWS.find("start")
	_render()


func current_row() -> String:
	return ROWS[clampi(_index, 0, ROWS.size() - 1)]


func handle(cmd: StringName) -> void:
	match cmd:
		&"up":
			_index = wrapi(_index - 1, 0, ROWS.size())
		&"down":
			_index = wrapi(_index + 1, 0, ROWS.size())
		&"left":
			_change(-1)
		&"right":
			_change(1)
		&"accept", &"start":
			if cmd == &"start" or current_row() == "start":
				last_values = values.duplicate()
				last_mode = "archipel" if mode in ["archipel_load", "archipel_online_load"] else mode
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
	if i < 0 or i >= ROWS.size():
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
			var modes: Array = MODES + (["archipel_load"] if ASave.exists() else []) + (["archipel_online_load"] if ASave.exists(true) else [])
			mode = modes[posmod(modes.find(mode) + step, modes.size())]
		"controllers":
			values.controllers = posmod(int(values.controllers) - 1 + step, MAX_PLAYERS) + 1
			values.players = maxi(int(values.players), int(values.controllers))
		"players":
			var lo := int(values.controllers)
			var span := MAX_PLAYERS - lo + 1
			values.players = lo + posmod(int(values.players) - lo + step, span)


func value_text(key: String) -> String:
	match key:
		"mode":
			return "⯇ %s ⯈" % MODE_NAMES.get(mode, "Klassisch")
		"controllers", "players":
			return "⯇ %d ⯈" % int(values[key])
	return ""


## Erklärung unter der Tafel: wer teilt sich ein Gerät, wie viele Computer füllen auf.
## Jeder Teil wird vor dem Einsetzen der Zahlen übersetzt; der fertige Satz steht so nicht in der Übersetzungstabelle.
func note_text() -> String:
	var c := int(values.controllers)
	var p := int(values.players)
	var parts: Array = []
	if mode in ["archipel_load", "archipel_online_load"] and ASave.outdated(mode == "archipel_online_load"):
		return tr("Dieser Spielstand passt nicht mehr zu den neuen Regeln. Weiter startet eine neue Partie.")
	if mode == "archipel_load":
		return tr("Setzt die gespeicherte Archipel-Partie fort. Alle Spieler nutzen dieses Gerät.")
	if mode == "archipel_online_load":
		return tr("Setzt die gespeicherte Online-Partie fort. Alle Spieler nutzen dieses Gerät.")
	if mode == "archipel" and current_row() == "mode":
		return tr("Testmodus: eigene Heimatinsel, Seewege und ein Monument als Ziel. Eine Partie dauert etwa 40 Minuten.")
	if p > c:
		if c == 1:
			parts.append(tr("Alle %d Spieler teilen sich einen Controller.") % p)
		else:
			parts.append(tr("%d Spieler teilen sich %d Controller.") % [p, c])
	else:
		parts.append(tr("Jeder Spieler hat einen eigenen Controller. Die Tastatur zählt als einer."))
	var least := Lobby.MIN_SEATS_ARCHIPEL if mode == "archipel" else Lobby.MIN_SEATS
	if p < least:
		parts.append(tr("Computergegner füllen auf %d Plätze auf.") % least)
	return " ".join(parts)


func _render() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for i in ROWS.size():
		var key: String = ROWS[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_button_box(i == _index) if key == "start" else UITheme.row_box(i == _index))
		var line := HBoxContainer.new()
		row.add_child(UITheme.fixed_slot(line, ROW_H - 8.0))
		var name_l := Label.new()
		name_l.text = LABELS[key]
		name_l.add_theme_font_size_override("font_size", ROW_FONT)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == "start":
			name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_l.add_theme_font_override("font", UITheme.font_bold())
		var val_l := Label.new()
		val_l.text = value_text(key)
		val_l.add_theme_font_size_override("font_size", ROW_FONT)
		val_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		val_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
	_note.text = note_text()
