extends RefCounted
## Archipel-Computer denkt im Hintergrund, wie im klassischen Spiel (scripts/ai/bot_thinker.gd): bot.step rechnet
## auf einer Kopie des Spiels in einem Arbeitsthread (Handwerk, Zugende und Handel brauchten bis zu 13 ms im
## Hauptthread). Die Kopie merkt sich nur die Aktionen, die der Bot am Spiel aufruft (Name, Argumente, Stand des
## Zufalls); der Hauptthread führt genau diese danach am echten Spiel aus: gleiche Regeln, Ereignisse, Ergebnisse.

const AGame = preload("res://scripts/archipel/a_game.gd")

## Aktionen, die der Bot am Spiel aufruft (scripts/archipel/a_bot.gd). Nur der äußerste Aufruf wird gemerkt.
const ACTIONS: Array[String] = [
	"roll", "move_storm", "build_monument", "extra_build", "bank_trade", "end_turn", "craft", "upgrade",
	"build_sealane", "build_workshop", "build_village", "build_road", "build_post", "build_harbor",
]
## Nicht kopiert: Einstellungen und Brett ändern sich in der Partie nicht und werden nur gelesen; Zufall eigens.
const SHARED: Array[String] = ["cfg", "rules", "board", "rng"]

static var _script: GDScript
static var _var_names: Array = []

var _task := -1
var _copy
var _box: Array = []
var _game
var _stale := false


## Startet das Nachdenken. Solange es läuft, darf niemand sonst den Bot benutzen.
func start(bot, g) -> void:
	cancel()
	_copy = _copy_of(g, _copy)
	_copy.rec.clear()
	_box = [""]
	_stale = false
	_game = g
	g.event.connect(_on_event)
	_task = WorkerThreadPool.add_task(_job(bot, _copy, _box))


func busy() -> bool:
	return _task >= 0


func done() -> bool:
	return _task >= 0 and WorkerThreadPool.is_task_completed(_task)


## Hat sich das echte Spiel seit dem Start geändert? Dann gilt der gedachte Schritt nicht mehr.
func stale() -> bool:
	return _stale


## Wartet (falls nötig) und führt die gewählten Aktionen am echten Spiel aus. Rückgabe wie bot.step (Art).
func finish(g) -> String:
	if _task < 0:
		return "over"
	_wait()
	for a in _copy.rec:
		g.rng.state = int(a[2])
		g.callv(a[0], a[1])
	return str(_box[0])


## Wird der Denker freigegeben, während der Faden noch rechnet (Ansicht ohne _exit_tree verworfen), dort abholen:
## Eine offene Aufgabe hielte Bot und Kopie bis zum Abbau der Engine fest.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Verwirft ein laufendes Nachdenken (Partie beendet, Ansicht geschlossen).
func cancel() -> void:
	if _task >= 0:
		_wait()


func _wait() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _game != null and _game.event.is_connected(_on_event):
		_game.event.disconnect(_on_event)
	_game = null


static func _job(bot, copy, box: Array) -> Callable:
	return func(): box[0] = bot.step(copy)


## Tiefe Kopie des Spielstands in eine aufzeichnende Spiel-Instanz (wird wiederverwendet). Kopiert werden alle
## Variablen von a_game.gd (auch künftige), geteilt nur, was SHARED nennt.
static func _copy_of(g, into):
	var c = into if into != null else recorder_script().new()
	c.cfg = g.cfg
	c.rules = g.rules
	c.board = g.board
	c.rng.state = g.rng.state
	if _var_names.is_empty():
		for prop in (AGame as Script).get_script_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop.name in SHARED:
				_var_names.append(prop.name)
	for f in _var_names:
		var v = g.get(f)
		c.set(f, v.duplicate(true) if v is Array or v is Dictionary else v)
	return c


## Unterklasse des Archipel-Spiels, die jede Bot-Aktion vor der Ausführung mitschreibt.
static func recorder_script() -> GDScript:
	if _script != null:
		return _script
	var names := {TYPE_INT: "int", TYPE_BOOL: "bool", TYPE_ARRAY: "Array", TYPE_DICTIONARY: "Dictionary", TYPE_STRING: "String", TYPE_FLOAT: "float"}  # i18n: aus
	var src := "extends \"res://scripts/archipel/a_game.gd\"\nvar rec: Array = []\nvar _depth := 0\n"  # i18n: aus
	var methods := {}
	for m in (AGame as Script).get_script_method_list():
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
