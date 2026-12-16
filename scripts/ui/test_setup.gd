extends PanelContainer
## Testpartie (Hauptmenü): Ein Gerät spielt allein gegen Computergegner oder bedient reihum alle Plätze.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A startet, B schließt.
## build() setzt daraus Plätze und Optionen im Format von Lobby.start_requested zusammen
## (auch für den F9-Schnellstart aus der Lobby).

signal start_requested(values: Dictionary)
signal closed

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const BOT_DEVICE := -10
const BALANCE_PATH := "res://data/balance.json"

const ROWS: Array = ["mode", "opponents", "people", "speed", "board", "start"]
const LABELS := {
	"mode": "Modus",
	"opponents": "Gegner",
	"people": "Dein Volk",
	"speed": "Tempo der Computer",
	"board": "Brettgröße",
	"start": "Testpartie starten",
}
const HINTS := {
	"mode": "Gegen Computer: du spielst Platz 1, Bots den Rest. Ein Controller für alle: du bedienst jeden Platz.",
	"opponents": "⯇ ⯈: 2 oder 3 Gegner",
	"people": "⯇ ⯈: Volk für Platz 1; die übrigen werden zufällig verteilt",
	"speed": "⯇ ⯈: Pause zwischen den Zügen der Computer",
	"board": "⯇ ⯈: Brettgröße",
	"start": "A: los geht's · in der Partie: X oder F8 öffnet die Testhilfen",
}
const MODES: Array = [["bots", "Gegen Computer"], ["hotseat", "Ein Controller für alle"]]
const SPEEDS: Array = [["normal", "Normal"], ["fast", "Schnell"]]

## {mode, opponents, people ("" = Zufall), speed, board}
var values := {"mode": "bots", "opponents": 2, "people": "", "speed": "normal", "board": "standard"}
var people_ids: Array = []
var people_names: Dictionary = {}
var _index := 0
var _list: VBoxContainer
var _hint: Label


func _init() -> void:
	custom_minimum_size = Vector2(640, 0)
	add_theme_stylebox_override("panel", UITheme.wood_panel(UITheme.GOLD))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UITheme.title_label("Testpartie", 28))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	box.add_child(_list)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", UITheme.PARCHMENT_DIM)
	box.add_child(_hint)
	var peoples := load_peoples()
	people_ids = peoples.keys()
	for id in peoples:
		people_names[id] = str(peoples[id].get("name", id))


## Werte übernehmen (z. B. die zuletzt benutzten) und anzeigen; Fokus auf „starten“.
func setup(current: Dictionary) -> void:
	for k in current:
		if values.has(k):
			values[k] = current[k]
	_index = ROWS.find("start")
	_render()


func current_row() -> String:
	return ROWS[_index]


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
			if current_row() == "start":
				start_requested.emit(values.duplicate())
				return
			_change(1)
		&"back":
			closed.emit()
			return
		_:
			return
	_render()


## Maus: markiert die Zeile unter dem Zeiger. Klick auf die linke Hälfte des Werts (⯇) verringert,
## sonst wie A. Liefert den Befehl, den ein Linksklick dort auslöst (&"" = keiner).
func hover(pos: Vector2) -> StringName:
	var i := Pointer.index_at(_list, pos)
	if i < 0 or i >= ROWS.size():
		return &""
	if i != _index:
		_index = i
		_render()
	return Pointer.value_row_cmd(_list.get_child(i), pos)


func _change(step: int) -> void:
	match current_row():
		"mode":
			values.mode = _next(MODES, values.mode, step)
		"opponents":
			values.opponents = 3 if int(values.opponents) == 2 else 2
		"people":
			var opts: Array = [""] + people_ids
			values.people = opts[posmod(opts.find(values.people) + step, opts.size())]
		"speed":
			values.speed = _next(SPEEDS, values.speed, step)
		"board":
			values.board = _next(Settings.BOARD_SIZES, values.board, step)


static func _next(list: Array, cur: String, step: int) -> String:
	var i := 0
	for k in list.size():
		if list[k][0] == cur:
			i = k
	return list[posmod(i + step, list.size())][0]


static func _name_of(list: Array, cur: String) -> String:
	for e in list:
		if e[0] == cur:
			return e[1]
	return cur


func value_text(key: String) -> String:
	match key:
		"mode":
			return "⯇ %s ⯈" % _name_of(MODES, values.mode)
		"opponents":
			return "⯇ %d ⯈" % int(values.opponents)
		"people":
			return "⯇ %s ⯈" % ("Zufall" if values.people == "" else people_names.get(values.people, values.people))
		"speed":
			return "⯇ %s ⯈" % _name_of(SPEEDS, values.speed)
		"board":
			return "⯇ %s ⯈" % Settings.board_name(values.board)
	return ""


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in ROWS.size():
		var key: String = ROWS[i]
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
	_hint.text = HINTS[current_row()]


# --- Plätze zusammenstellen ------------------------------------------------------

static func load_peoples() -> Dictionary:
	if not FileAccess.file_exists(BALANCE_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_PATH))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("peoples")) != TYPE_DICTIONARY:
		return {}
	return data["peoples"]


## Plätze und Optionen für eine Testpartie: [seats, options].
## device spielt Platz 1 (bei „hotseat“ alle Plätze); jedes Volk höchstens einmal, Rest zufällig.
static func build(device: int, v: Dictionary, rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var ids: Array = load_peoples().keys()
	var n: int = clampi(int(v.get("opponents", 2)), 1, maxi(1, ids.size() - 1)) + 1
	var own := str(v.get("people", ""))
	var pool: Array = ids.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	if own != "" and pool.has(own):
		pool.erase(own)
		pool.push_front(own)
	var hotseat: bool = str(v.get("mode", "bots")) == "hotseat"
	var seats: Array = []
	for i in mini(n, pool.size()):
		var bot := i > 0 and not hotseat
		seats.append({"device": BOT_DEVICE if bot else device, "people": pool[i], "bot": bot})
	var options := {
		"test": true,
		"hold_to_show": false,
		"board": str(v.get("board", "standard")),
		"speed": str(v.get("speed", "normal")),
	}
	return [seats, options]
