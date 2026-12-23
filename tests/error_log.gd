extends Logger
## Fängt jede Fehlermeldung und Warnung der Engine mit (Skriptfehler, push_error, push_warning), damit lange
## Testläufe sie als Befund zählen statt sie nur ins Log zu schreiben. Einhängen mit OS.add_logger(ErrorLog.new()),
## abholen mit take(). Die Engine ruft _log_error auch aus anderen Threads auf, darum mit Sperre.

var lines: Array = []
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
	_lock.lock()
	lines.append("%s: %s (%s:%d %s)" % [kind, rationale if rationale != "" else code, file, line, function])
	_lock.unlock()


## Alle seit dem letzten Aufruf gesammelten Meldungen; danach ist die Liste leer.
func take() -> Array:
	_lock.lock()
	var out := lines.duplicate()
	lines.clear()
	_lock.unlock()
	return out
