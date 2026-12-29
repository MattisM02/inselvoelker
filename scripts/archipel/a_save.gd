extends RefCounted
## Spielstand des Testmodus Archipel: eine Datei für die Partie am Tisch und eine eigene für die Online-Partie
## (online = true), beide in einem eigenen Ordner, getrennt von den Speicherplätzen des heutigen Spiels (die bleiben
## unberührt und ladbar). Eine Online-Partie überschreibt so nie die Partie vom Tisch.
## Schreiben wie bei den Speicherplätzen (save_slots.gd): erst partie.json.tmp (zurückgelesen), der bisherige gute Stand
## wird zu partie.json.bak, dann umbenennen. Eine unlesbare Datei (beschädigt, neuere Spielversion) wird nie
## überschrieben, sondern als partie.json.broken beiseitegelegt. Fehlt partie.json oder ist sie kaputt, gilt die
## Zwischendatei bzw. die Sicherung.

const AGame = preload("res://scripts/archipel/a_game.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

const FORMAT := "inselvoelker-archipel"
## Version der Datei (Hülle). Der Zustand darin hat seine eigene (AGame.SAVE_VERSION).
const VERSION := 1
const FILE := "partie.json"
const FILE_ONLINE := "partie_online.json"

## Meldungen für die Moduswahl (Deutsch, Übersetzung in locale/translations.csv).
const MSG := {
	"broken": "Dieser Spielstand ist beschädigt und lässt sich nicht laden. Weiter startet eine neue Partie; die Datei bleibt als Sicherung erhalten.",
	"newer": "Dieser Spielstand stammt aus einer neueren Spielversion. Weiter startet eine neue Partie; die Datei bleibt erhalten.",
	"outdated": "Dieser Spielstand passt nicht mehr zu den neuen Regeln. Weiter startet eine neue Partie.",
}

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""
## Ergebnis von info() je Datei, solange sie sich nicht ändert (die Moduswahl fragt bei jeder Eingabe).
static var _cache := {}
## Probelauf-Partie der letzten Karte und woraus sie gebaut ist (AGame.map_of), siehe _trial_error().
static var _trial: AGame
static var _trial_map: Array = []


static func enabled() -> bool:
	return dir != ""


static func path(online := false) -> String:
	return dir.path_join(FILE_ONLINE if online else FILE)


## Liegt ein Spielstand vor (auch ein beschädigter oder nur die Sicherung)?
static func exists(online := false) -> bool:
	if not enabled():
		return false
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path(online) + suffix):
			return true
	return false


## Schreibt den Spielstand; liefert "" oder eine Fehlermeldung. Bei jedem Fehler bleibt der bisherige Stand erhalten.
## bot_state: Zufall des Computers (als Text, 64 Bit), damit er nach dem Laden genauso weiterspielt.
static func write(state: Dictionary, seats: Array, options: Dictionary, bot_seed: int, stats := {}, online := false,
		bot_state := "") -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	DirAccess.make_dir_recursive_absolute(dir)
	var doc := {"format": FORMAT, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system()),
		"state": state, "seats": seats, "options": options, "bot_seed": bot_seed, "stats": stats}
	if bot_state != "":
		doc["bot_state"] = bot_state
	var p := path(online)
	var tmp := p + ".tmp"
	var err := SafeFile.write_tmp(tmp, JSON.stringify(doc).to_utf8_buffer())
	if err == ERR_CANT_OPEN:
		return "Datei lässt sich nicht schreiben"
	if err != OK:
		return "Datei unvollständig geschrieben. Ist der Datenträger voll?"
	# Gut: wird zur Sicherung. Unlesbar: beiseitelegen statt überschreiben, die Sicherung bleibt.
	var old_ok: bool = FileAccess.file_exists(p) and _read_file(p).status in ["ok", "outdated"]
	if SafeFile.commit(tmp, p, old_ok) != OK:
		return "Datei lässt sich nicht umbenennen"
	_cache.clear()
	return ""


## Liest den Spielstand: {} wenn keiner da ist oder er nicht ladbar ist.
static func read(online := false) -> Dictionary:
	var i := info(online)
	return i.doc if i.status == "ok" else {}


## Zustand der Datei: {status: "empty" | "ok" | "broken" | "newer" | "outdated", doc, err, recovered}.
## ok heißt: Die Partie lässt sich wirklich aufbauen (Probelauf von AGame.from_dict). recovered = aus der Sicherung.
static func info(online := false) -> Dictionary:
	var out := _result("empty")
	if not enabled():
		return out
	var p := path(online)
	var key := "%s|%s|%s|%s" % [p, _stamp(p), _stamp(p + ".tmp"), _stamp(p + ".bak")]
	if _cache.has(key):
		return _cache[key]
	if FileAccess.file_exists(p):
		out = _read_file(p)
	else:
		# Absturz zwischen den beiden Umbenennungen: Die Zwischendatei ist der neueste vollständige Stand.
		var t := _read_file(p + ".tmp")
		if t.status == "ok":
			out = t
	if out.status in ["empty", "broken"] and FileAccess.file_exists(p + ".bak"):
		var bak := _read_file(p + ".bak")
		if bak.status == "ok":
			out = bak
			out.recovered = true
	_cache.clear()
	_cache[key] = out
	return out


## Meldung zur Datei für die Moduswahl, "" wenn sie ladbar ist oder fehlt.
static func message(online := false) -> String:
	return MSG.get(str(info(online).status), "")


## Liegt ein Spielstand aus einer älteren Fassung der Regeln vor? Er lässt sich nicht mehr fortsetzen.
static func outdated(online := false) -> bool:
	return info(online).status == "outdated"


## Partie beendet: Stand, Zwischendatei und Sicherung löschen (der Stand selbst zuletzt). Beiseitegelegte unlesbare
## Dateien bleiben.
static func delete(online := false) -> void:
	if not enabled():
		return
	for suffix in [".tmp", ".bak", ""]:
		if FileAccess.file_exists(path(online) + suffix):
			DirAccess.remove_absolute(path(online) + suffix)
	_cache.clear()
	_trial = null


static func _result(status: String, err := "") -> Dictionary:
	return {"status": status, "doc": {}, "err": err, "recovered": false}


## Fingerabdruck des Inhalts (Änderungszeit allein reicht nicht: Sekundentakt).
static func _stamp(file: String) -> String:
	return FileAccess.get_md5(file) if FileAccess.file_exists(file) else "-"


## Lässt sich der Stand aufbauen? "" oder eine Fehlermeldung. Beim Speichern läuft das jeden Zug mit derselben Karte;
## sie neu zu bauen war fast die ganze Rechenzeit. Der Spielstand selbst wird jedes Mal ganz eingesetzt.
static func _trial_error(state: Dictionary) -> String:
	var err := AGame.fault_of(state)
	if err != "":
		return err
	var map := AGame.map_of(state)
	if _trial != null and map == _trial_map:
		return _trial.restore(state)
	var g := AGame.new()
	err = g.from_dict(AGame.load_config(), state)
	_trial = g if err == "" else null
	_trial_map = map
	return err


static func _read_file(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return _result("empty")
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur ein beschädigter Stand.
	var doc = json.data if json.parse(FileAccess.get_file_as_string(file)) == OK else null
	if not (doc is Dictionary) or str(doc.get("format", "")) != FORMAT:
		return _result("broken", "Datei unlesbar")
	if int(doc.get("version", 0)) > VERSION:
		return _result("newer", "Neuere Spielversion")
	if int(doc.get("version", 0)) != VERSION or not (doc.get("state") is Dictionary) or not (doc.get("seats") is Array) \
			or not (doc.get("options", {}) is Dictionary):
		return _result("broken", "Spielstand unvollständig")
	for s in doc.seats:
		if not (s is Dictionary):
			return _result("broken", "Plätze fehlerhaft")
	var sv := int((doc.state as Dictionary).get("version", 1))
	if sv > AGame.SAVE_VERSION:
		return _result("newer", "Neuere Spielversion")
	if sv != AGame.SAVE_VERSION:
		return _result("outdated", AGame.OLD_SAVE)
	# Probelauf: baut die Partie einmal auf; was hier scheitert, scheitert sonst erst beim Fortsetzen.
	var err := _trial_error(doc.state)
	if err != "":
		return _result("broken", err)
	if (doc.seats as Array).size() != (doc.state.get("players", []) as Array).size():
		return _result("broken", "Plätze passen nicht")
	var out := _result("ok")
	out.doc = doc
	return out
