extends PanelContainer
## Testpartie (Hauptmenü): Ein Gerät spielt allein gegen Computergegner, zu zweit (zwei Menschen am selben
## Gerät) gegen Computergegner oder bedient reihum alle Plätze.
## Bedienung nur über handle(cmd): Hoch/Runter wählt, Links/Rechts ändert, A startet, B schließt.
## build() setzt daraus Plätze und Optionen im Format von Lobby.start_requested zusammen
## (auch für den F9-Schnellstart aus der Lobby).

signal start_requested(values: Dictionary)
signal closed

const Settings = preload("res://scripts/core/settings.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Pointer = preload("res://scripts/ui/pointer.gd")
const ValueCell = preload("res://scripts/ui/value_cell.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const NameEntry = preload("res://scripts/ui/name_entry.gd")
const BOT_DEVICE := -10
const BALANCE_PATH := "res://data/balance.json"

const ROWS: Array = ["mode", "opponents", "name", "people", "name2", "people2", "speed", "board", "start"]
const LABELS := {
	"mode": "Modus",
	"name": "Dein Name",
	"name2": "Name Spieler 2",
	"opponents": "Gegner",
	"people": "Dein Volk",
	"people2": "Volk Spieler 2",
	"speed": "Spielgeschwindigkeit",
	"board": "Brettgröße",
	"start": "Testpartie starten",
}
## Aufbau (kind = "dorf"): eigene, kürzere Tafel – Nachbarn (0–3 Computer-Dörfer), ihre Stufe, Volk, Tempo.
## „Spieler“: 1 oder 2 Menschen an diesem Rechner (zu zweit mit geteiltem Bildschirm, d_screen.gd).
## „Landkarte“: Welt der Partie (data/dorf_karten.json, d_game.gd maps), Lichtung vorgewählt.
const DORF_ROWS: Array = ["resume", "humans", "opponents", "level", "map", "fight", "wild", "goal", "people", "speed", "start"]
const DORF_LABELS := {"resume": "Dorf fortsetzen", "humans": "Spieler", "opponents": "Nachbarn", "level": "Stufe der Nachbarn", "map": "Landkarte", "fight": "Kampf", "wild": "Räuber", "goal": "Ziel", "start": "Neues Dorf gründen"}
const DGameScript = preload("res://scripts/dorf/d_game.gd")
## Räuberlager im Aufbau (d_game.gd wild).
const WILDS: Array = [["aus", "Keine"], ["leicht", "Leicht"], ["mittel", "Mittel"], ["schwer", "Schwer"]]
## Kampf-Schalter im Aufbau (d_game.gd fight): friedlich, nur Räuber, Räuber und Nachbarn.
const FIGHTS: Array = [["friedlich", "Friedlich"], ["raeuber", "Räuber"], ["alle", "Räuber und Nachbarn"]]
## Siegziel im Aufbau (d_game.gd goal), mit Schwelle hinter dem Doppelpunkt. Weitere Ziele kommen hier dazu.
const GOALS: Array = [["frei", "Frei"], ["wahrzeichen", "Wahrzeichen"], ["dorf:20", "Großes Dorf"], ["dorf:30", "Großes Dorf"],
	["dorf:40", "Großes Dorf"], ["reich:100", "Reiches Dorf"], ["reich:150", "Reiches Dorf"], ["reich:200", "Reiches Dorf"],
	["raeuber", "Räuber vertrieben"]]
const LEVELS: Array = [["easy", "Leicht"], ["medium", "Mittel"], ["hard", "Schwer"]]
## Aufbau: vier Stufen (scripts/dorf/d_bot.gd LEVELS). Leicht greift nie an; Brutal sagt seinen Ertragsvorteil offen an
## (bot.yield_bonus.brutal in dorf.json).
const DORF_LEVELS: Array = [["easy", "Leicht"], ["medium", "Mittel"], ["hard", "Schwer"], ["brutal", "Brutal (+20 % Ertrag)"]]
const MODES: Array = [["bots", "Gegen Computer"], ["duo", "Zu zweit an einem Controller"], ["hotseat", "Ein Controller für alle"]]
## Feste, kompakte Zeilenhöhe: auch mit allen Zeilen (Modus „zu zweit“) passt die Tafel auf den Bildschirm.
const ROW_H := UITheme.ROW_H
const ROW_FONT := UITheme.FS_SUBHEAD
const SPEEDS: Array = Settings.BOT_SPEEDS

## {mode, opponents, people ("" = Zufall), people2 (zweiter Mensch bei „duo“), speed, board}
var values := {"mode": "bots", "opponents": 2, "name": "", "people": "", "name2": "", "people2": "", "speed": "normal", "board": "standard"}
var people_ids: Array = []
## "" = Testpartie, "dorf" = Aufbau. can_resume: Es liegt ein Dorf im Spielstand (Zeile „Dorf fortsetzen“).
var kind := ""
var can_resume := false
var _head: Label
var people_names: Dictionary = {}
var _index := 0
var _list: VBoxContainer
## Offene Namenstafel (für „name“ oder „name2“), sonst null.
var _editor = null


func _init() -> void:
	custom_minimum_size = Vector2(640, 0)
	UITheme.menu_panel(self)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var head := UITheme.title_label("Testpartie", UITheme.FS_HEADING)
	head.draw.connect(UITheme.draw_head_divider.bind(head))
	box.add_child(head)
	_head = head
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	box.add_child(_list)
	var peoples := load_peoples()
	people_ids = peoples.keys()
	for id in peoples:
		people_names[id] = str(peoples[id].get("name", id))


## Werte übernehmen (z. B. die zuletzt benutzten) und anzeigen; Fokus auf „starten“.
func setup(current: Dictionary) -> void:
	if kind == "dorf":
		values["level"] = "medium"
		values["wild"] = "mittel"
		values["goal"] = "frei"
		values["fight"] = "raeuber"
		values["opponents"] = 1
		values["humans"] = 1
		values["karte"] = DGameScript.MAP_DEFAULT
		_head.text = "Aufbau (Vorschau)"
	for k in current:
		if values.has(k):
			values[k] = current[k]
	if kind == "dorf":
		values.mode = "dorf"
		values.opponents = clampi(int(values.opponents), 0, 3)
		values.humans = clampi(int(values.get("humans", 1)), 1, 2)
		if not DGameScript.has_map(str(values.karte)):
			values.karte = DGameScript.MAP_DEFAULT
	_index = rows().find("resume" if kind == "dorf" and can_resume else "start")
	_render()


## Sichtbare Zeilen: Name und Volk von Spieler 2 nur im Modus „Zu zweit“; „Ein Controller für alle“ ohne Namen
## (alle Plätze heißen „Spieler 1..4“).
func rows() -> Array:
	if kind == "dorf":
		return DORF_ROWS.filter(func(r): return r != "resume" or can_resume)
	match str(values.mode):
		"duo":
			return ROWS
		"hotseat":
			return ROWS.filter(func(r): return r not in ["name", "name2", "people2"])
	return ROWS.filter(func(r): return r not in ["name2", "people2"])


## Angezeigter Name für die Zeile key („name“/„name2“): gewählt oder Vorschlag.
func name_for(key: String) -> String:
	var n := str(values.get(key, ""))
	return n if n != "" else PlayerNames.default_name(1 if key == "name2" else 0)


func is_naming() -> bool:
	return _editor != null


func _open_name(key: String) -> void:
	_editor = NameEntry.new()
	var idx := 1 if key == "name2" else 0
	_editor.setup("Name für Spieler %d" % (idx + 1), str(values.get(key, "")), PlayerNames.default_name(idx))
	_editor.done.connect(func(n: String):
		values[key] = "" if n == PlayerNames.default_name(idx) else n
		_close_name())
	_editor.cancelled.connect(_close_name)
	# Eigene Ebene: Die Tafel ist selbst ein Behälter und würde die Eingabe in sich einpassen.
	var over := CanvasLayer.new()
	over.layer = 60
	over.add_child(_editor)
	add_child(over)


func _close_name() -> void:
	if _editor != null and is_instance_valid(_editor):
		_editor.get_parent().queue_free()
	_editor = null
	_render()


func current_row() -> String:
	return rows()[clampi(_index, 0, rows().size() - 1)]


func handle(cmd: StringName) -> void:
	if _editor != null:
		_editor.handle(cmd)
		return
	match cmd:
		&"up":
			_index = wrapi(_index - 1, 0, rows().size())
		&"down":
			_index = wrapi(_index + 1, 0, rows().size())
		&"left":
			_change(-1)
		&"right":
			_change(1)
		&"accept", &"start":
			if current_row() in ["start", "resume"]:
				var out := values.duplicate()
				if kind == "dorf":
					out["fresh"] = current_row() == "start"
				start_requested.emit(out)
				return
			if current_row() in ["name", "name2"]:
				_open_name(current_row())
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
	if _editor != null:
		return _editor.hover(pos)
	var i := Pointer.index_at(_list, pos)
	if i < 0 or i >= rows().size():
		return &""
	if i != _index:
		_index = i
		_render()
	return Pointer.value_row_cmd(_list.get_child(i), pos)


func _change(step: int) -> void:
	match current_row():
		"mode":
			values.mode = _next(MODES, values.mode, step)
			values.opponents = clampi(int(values.opponents), 1, 2) if values.mode == "duo" else clampi(int(values.opponents), 2, 3)
		"opponents":
			if kind == "dorf":
				values.opponents = posmod(int(values.opponents) + step, 4)
				return
			# Allein: 2 oder 3 Gegner; zu zweit: 1 oder 2 Computer (immer 3–4 Plätze).
			var lo := 1 if values.mode == "duo" else 2
			values.opponents = lo + 1 if int(values.opponents) == lo else lo
		"level":
			values.level = _next(DORF_LEVELS if kind == "dorf" else LEVELS, str(values.level), step)
		"wild":
			values.wild = _next(WILDS, str(values.get("wild", "mittel")), step)
		"goal":
			values.goal = _next(GOALS, str(values.get("goal", "frei")), step)
		"fight":
			values.fight = _next(FIGHTS, str(values.get("fight", "raeuber")), step)
		"map":
			values.karte = _next(map_choices(), str(values.get("karte", DGameScript.MAP_DEFAULT)), step)
		"humans":
			values.humans = 3 - clampi(int(values.humans), 1, 2)
		"name", "name2":
			pass
		"people", "people2":
			var key := current_row()
			var opts: Array = [""] + people_ids
			var other := str(values.people2 if key == "people" else values.people)
			var v := str(values[key])
			for k in opts.size():
				v = opts[posmod(opts.find(v) + step, opts.size())]
				if v == "" or v != other or str(values.mode) != "duo":
					break
			values[key] = v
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
			return ("⯇ %d Computer ⯈" if values.mode == "duo" else "⯇ %d ⯈") % int(values.opponents)
		"level":
			return "⯇ %s ⯈" % tr(_name_of(DORF_LEVELS if kind == "dorf" else LEVELS, str(values.level)))
		"wild":
			return "⯇ %s ⯈" % tr(_name_of(WILDS, str(values.get("wild", "mittel"))))
		"fight":
			return "⯇ %s ⯈" % tr(_name_of(FIGHTS, str(values.get("fight", "raeuber"))))
		"map":
			return "⯇ %s ⯈" % tr(_name_of(map_choices(), str(values.get("karte", DGameScript.MAP_DEFAULT))))
		"goal":
			var g := str(values.get("goal", "frei"))
			var shown := tr(_name_of(GOALS, g))
			if ":" in g:
				shown += " " + g.get_slice(":", 1)
			return "⯇ %s ⯈" % shown
		"humans":
			return "⯇ %d ⯈" % int(values.get("humans", 1))
		"name", "name2":
			return "%s  ✎" % name_for(key)
		"people":
			return "⯇ %s ⯈" % ("Zufall" if values.people == "" else people_names.get(values.people, values.people))
		"people2":
			return "⯇ %s ⯈" % ("Zufall" if values.people2 == "" else people_names.get(values.people2, values.people2))
		"speed":
			return "⯇ %s ⯈" % _name_of(SPEEDS, values.speed)
		"board":
			return "⯇ %s ⯈" % Settings.board_name(values.board)
	return ""


func _render() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var shown := rows()
	_index = clampi(_index, 0, shown.size() - 1)
	for i in shown.size():
		var key: String = shown[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.row_box(i == _index))
		var line := HBoxContainer.new()
		# Inhalt in festem Platzhalter: Schriftzeichen aus Ersatzschriften (⯇ ✎) ändern die Zeilenhöhe nicht.
		row.add_child(UITheme.fixed_slot(line, ROW_H - 8.0))
		var name_l := Label.new()
		name_l.text = DORF_LABELS.get(key, LABELS.get(key, "")) if kind == "dorf" else LABELS[key]
		if str(values.mode) == "duo" and key in ["people", "name"]:
			name_l.text = "Volk Spieler 1" if key == "people" else "Name Spieler 1"
		name_l.add_theme_font_size_override("font_size", ROW_FONT)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_color_override("font_color", UITheme.row_text_color(i == _index))
		var val_l := ValueCell.make(value_text(key), ROW_FONT, UITheme.row_text_color(i == _index), i == _index, ValueCell.WIDTH_WIDE)
		line.add_child(name_l)
		line.add_child(val_l)
		_list.add_child(row)
	# Feste Tafel: Platz für die meisten Zeilen (Modus „zu zweit“), damit der Moduswechsel nichts verschiebt.
	var most := DORF_ROWS.size() if kind == "dorf" else ROWS.size()
	if shown.size() < most:
		var pad := Control.new()
		var sep := float(_list.get_theme_constant("separation"))
		pad.custom_minimum_size.y = (most - shown.size()) * (ROW_H + sep) - sep  # der Platzhalter bringt eine Lücke selbst mit
		_list.add_child(pad)


## Karten zur Wahl wie die übrigen Schalter: [[Name, Anzeige], …] in der Reihenfolge der Kartendatei.
static func map_choices() -> Array:
	var out: Array = []
	var all: Dictionary = DGameScript.maps()
	for k in all.reihe:
		out.append([k, str((all.karten[k] as Dictionary).get("name", k))])
	return out


# --- Plätze zusammenstellen ------------------------------------------------------

static func load_peoples() -> Dictionary:
	if not FileAccess.file_exists(BALANCE_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_PATH))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("peoples")) != TYPE_DICTIONARY:
		return {}
	return data["peoples"]


## Plätze und Optionen für eine Testpartie: [seats, options].
## device spielt Platz 1 (bei „duo“ Platz 1 und 2, bei „hotseat“ alle Plätze); „opponents“ zählt die
## übrigen Plätze. Jedes Volk höchstens einmal, Rest zufällig. Mindestens 3 Plätze.
static func build(device: int, v: Dictionary, rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var ids: Array = load_peoples().keys()
	var mode := str(v.get("mode", "bots"))
	var humans := 2 if mode == "duo" else 1
	if mode == "dorf":
		humans = clampi(int(v.get("humans", 1)), 1, 2)
	var n: int = clampi(int(v.get("opponents", 2)) + humans, 3, maxi(3, ids.size()))
	if mode == "dorf":
		# Aufbau: allein oder mit bis zu drei Computer-Dörfern.
		n = clampi(int(v.get("opponents", 0)) + humans, 1, mini(4, ids.size()))
	elif str(v.get("board", "")) == "sehr_klein":
		# Sehr kleines Brett (7 Felder): höchstens 3 Plätze (siehe Lobby.max_seats).
		n = mini(n, 3)
	var own := str(v.get("people", ""))
	var own2 := str(v.get("people2", "")) if mode == "duo" else ""
	var pool: Array = ids.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	if own2 != "" and own2 != own and pool.has(own2):
		pool.erase(own2)
		pool.insert(0, own2)
	if own != "" and pool.has(own):
		pool.erase(own)
		pool.push_front(own)
	var hotseat: bool = mode == "hotseat"
	var seats: Array = []
	for i in mini(n, pool.size()):
		var bot := i >= humans and not hotseat
		var name := ""
		if not bot and not hotseat and i < 2:
			name = str(v.get("name" if i == 0 else "name2", ""))
		seats.append({"device": BOT_DEVICE if bot else device, "people": pool[i], "bot": bot,
			"name": "" if bot else (name if name != "" else PlayerNames.default_name(i))})
		if bot and mode == "dorf":
			seats[i]["level"] = str(v.get("level", "medium"))
	var options := {
		# Zu zweit ist eine echte Partie: ohne Testhilfen, zurück geht es trotzdem ins Hauptmenü.
		"test": mode != "duo",
		"menu_return": true,
		"hold_to_show": false,
		"board": str(v.get("board", "standard")),
		"speed": str(v.get("speed", "normal")),
	}
	if mode == "dorf":
		options["wild"] = str(v.get("wild", "mittel"))
		options["goal"] = str(v.get("goal", "frei"))
		options["fight"] = str(v.get("fight", "raeuber"))
		options["karte"] = str(v.get("karte", DGameScript.MAP_DEFAULT))
	return [seats, options]
