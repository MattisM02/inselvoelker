extends RefCounted
## Lässt den Computer im Hintergrund nachdenken, damit das Bild nie stehen bleibt (Schwer auf dem sehr großen
## Brett rechnet bis zu 75 ms für einen Schritt). Der Bot rechnet auf einer Kopie des Spiels in einem
## Arbeitsthread; die Kopie merkt sich nur, welche Aktion er wählt (Name, Argumente, Stand des Zufalls). Der
## Hauptthread führt genau diese Aktion danach am echten Spiel aus: gleiche Regeln, gleiche Ereignisse, gleiches
## Ergebnis wie ein direkter Aufruf von bot.step.

const Game = preload("res://scripts/core/game.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")

## Aktionen, die der Bot am Spiel aufruft (scripts/ai/bot.gd). Nur der äußerste Aufruf wird gemerkt.
const ACTIONS: Array[String] = [
	"place_setup_settlement", "place_setup_road", "roll", "discard", "move_storm", "steal", "build_free_road",
	"finish_free_roads", "respond_trade", "end_turn", "play_dev", "use_ability", "propose_trade", "buy_dev",
	"build_settlement", "build_road", "build_city", "buy_ability_level", "bank_trade",
]

static var _script: GDScript

var _task := -1
var _copy
## Ergebnis von bot.step auf der Kopie: [Rückgabe]; als Kasten, damit der Arbeitsthread nur ihn anfasst.
var _box: Array = []
var _game
var _stale := false
## Schon auf den Thread gewartet (hold), Ergebnis aber noch offen.
var _held := false


## Startet das Nachdenken. Solange es läuft, darf niemand sonst den Bot benutzen.
func start(bot, g) -> void:
	cancel()
	_copy = _copy_of(g, _copy)
	_copy.rec.clear()
	_box = [{}]
	_stale = false
	_held = false
	_game = g
	g.event.connect(_on_event)
	_task = WorkerThreadPool.add_task(_job(bot, _copy, _box))


func busy() -> bool:
	return _task >= 0


func done() -> bool:
	return _task >= 0 and (_held or WorkerThreadPool.is_task_completed(_task))


## Vor einer Änderung am Bot (z. B. Stufen nach Trennung): auf den Thread warten, damit er nichts halb
## Geändertes liest, und den Schritt neu denken lassen.
func hold() -> void:
	if _task < 0:
		return
	if not _held:
		WorkerThreadPool.wait_for_task_completion(_task)
		_held = true
	_stale = true


## Hat sich das echte Spiel seit dem Start geändert (z. B. ein Online-Gast hat abgeworfen)? Dann gilt der
## gedachte Schritt nicht mehr: neu starten statt ausführen.
func stale() -> bool:
	return _stale


## Wartet (falls nötig) auf den Arbeitsthread und führt die gewählten Aktionen am echten Spiel aus.
## Rückgabe wie bot.step.
func finish(g) -> Dictionary:
	if _task < 0:
		return {"ok": false, "err": "Bot: kein Schritt offen"}  # i18n: aus
	_wait()
	var r: Dictionary = {"ok": false, "err": "Bot: nichts zu tun"}  # i18n: aus
	for a in _copy.rec:
		g.rng.state = int(a[2])
		r = g.callv(a[0], a[1])
	if _copy.rec.is_empty() and not (_box[0] as Dictionary).is_empty():
		r = _box[0]
	return r


## Wird der Denker freigegeben, während der Faden noch rechnet (Ansicht ohne _exit_tree verworfen), dort abholen:
## Eine offene Aufgabe hielte Bot und Kopie bis zum Abbau der Engine fest.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0 and not _held:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Verwirft ein laufendes Nachdenken (Partie beendet, Zug abgebrochen).
func cancel() -> void:
	if _task >= 0:
		_wait()


func _wait() -> void:
	if not _held:
		WorkerThreadPool.wait_for_task_completion(_task)
	_held = false
	_task = -1
	if _game != null and _game.event.is_connected(_on_event):
		_game.event.disconnect(_on_event)
	_game = null


## Arbeit für den Thread ohne Bezug auf dieses Objekt: Bot, Kopie und Kasten bleiben so am Leben.
static func _job(bot, copy, box: Array) -> Callable:
	return func(): box[0] = bot.step(copy)


## Tiefe Kopie des Spielzustands in eine aufzeichnende Spiel-Instanz (wird wiederverwendet). Kopiert werden alle
## Variablen von game.gd und player_state.gd (auch künftige, z. B. hidden_hands), nicht nur die des Spielstands.
## Brett, Einstellungen und Volksdaten ändern sich in der Partie nicht und werden nur gelesen: geteilt.
static func _copy_of(g, into):
	var c = into if into != null else recorder_script().new()
	c.cfg = g.cfg
	c.board = g.board
	for f in _vars(Game, GAME_SHARED):
		c.set(f, Game._deep(g.get(f)))
	c.rng.state = g.rng.state
	c.undo_enabled = false
	c.undo_stack.clear()
	if c.players.size() != g.players.size():
		c.players.clear()
		for i in g.players.size():
			c.players.append(PlayerState.new())
	for i in g.players.size():
		var p = g.players[i]
		var q = c.players[i]
		q.people = p.people
		for f in _vars(PlayerState, ["people"]):
			q.set(f, Game._deep(p.get(f)))
	return c


## Nicht (tief) kopiert: geteilt, eigens behandelt oder nur für Rückgängig.
const GAME_SHARED: Array[String] = ["cfg", "rng", "board", "players", "undo_stack", "undo_enabled"]
static var _var_names := {}


static func _vars(script: Script, skip: Array) -> Array:
	var key := script.resource_path
	if not _var_names.has(key):
		var out: Array = []
		for prop in script.get_script_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop.name in skip:
				out.append(prop.name)
		_var_names[key] = out
	return _var_names[key]


## Unterklasse des Regelkerns, die jede Bot-Aktion vor der Ausführung mitschreibt.
static func recorder_script() -> GDScript:
	if _script != null:
		return _script
	var names := {TYPE_INT: "int", TYPE_BOOL: "bool", TYPE_ARRAY: "Array", TYPE_DICTIONARY: "Dictionary", TYPE_STRING: "String", TYPE_FLOAT: "float"}  # i18n: aus
	var src := "extends \"res://scripts/core/game.gd\"\nvar rec: Array = []\nvar _depth := 0\n"  # i18n: aus
	var methods := {}
	var base: Script = load("res://scripts/core/game.gd")
	for m in base.get_script_method_list():
		methods[m.name] = m
	for n in ACTIONS:
		var m: Dictionary = methods[n]
		var args: Array = m.args
		var defaults: Array = m.default_args
		var need := args.size() - defaults.size()
		var parts: Array = []
		var use: Array = []
		for i in args.size():
			var part: String = args[i].name
			if names.has(args[i].type):
				part += ": " + str(names[args[i].type])  # i18n: aus
			if i >= need:
				# Nicht konstante Vorgaben wie {} meldet Godot als null: dann der leere Wert des Typs.
				var d = defaults[i - need]
				if d == null:
					d = type_convert(null, args[i].type)
				part += " = " + var_to_str(d)  # i18n: aus
			parts.append(part)
			use.append(args[i].name)
		var ret: int = m["return"].type
		var tail: String = (" -> " + str(names[ret])) if names.has(ret) else ""  # i18n: aus
		src += "func %s(%s)%s:\n" % [n, ", ".join(parts), tail]  # i18n: aus
		src += "\tif _depth == 0:\n\t\trec.append([\"%s\", [%s], rng.state])\n" % [n, ", ".join(use)]  # i18n: aus
		src += "\t_depth += 1\n\tvar r = super(%s)\n\t_depth -= 1\n\treturn r\n" % ", ".join(use)  # i18n: aus
	_script = GDScript.new()
	_script.source_code = src
	_script.reload()
	return _script


## Methode statt Lambda in einer Variablen: Ein Lambda, das self benutzt, hält dieses RefCounted fest (Ring
## Denker → Lambda → Denker), dann blieb jeder Denker samt Spielkopie nach der Partie im Speicher.
func _on_event(_k, _d) -> void:
	_stale = true
