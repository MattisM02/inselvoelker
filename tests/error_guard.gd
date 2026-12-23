extends RefCounted
## Skriptfehler zählen als Fehlschlag: Bricht ein Testschritt mit SCRIPT ERROR ab (auch eine Datei, die nicht
## kompiliert), meldete eine Testreihe sonst trotzdem „0 fehlgeschlagen“ und Exit 0. Jede Reihe ruft zu Beginn
## install() und beendet sich mit quit(ErrorGuard.code(alles_bestanden)). run_tests.gd hat einen eigenen Zähler.


class Counter extends Logger:
	var count := 0
	var first := ""
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		count += 1
		if first == "":
			first = "%s (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function]
		_mutex.unlock()


static var _counter: Counter


static func install() -> void:
	if _counter == null:
		_counter = Counter.new()
		OS.add_logger(_counter)


## Exit-Code der Reihe: 0 nur, wenn alles bestanden hat und kein Skriptfehler im Log steht.
## Meldet den Logger wieder ab (sonst bleibt er über das Aufräumen beim Beenden hinaus bestehen: Leck-Warnung).
static func code(passed: bool) -> int:
	var errors := 0
	if _counter != null:
		errors = _counter.count
		if errors > 0:
			print("FEHLER: %d Skriptfehler im Log, zuerst: %s" % [errors, _counter.first])
		OS.remove_logger(_counter)
		_counter = null
	return 0 if passed and errors == 0 else 1
