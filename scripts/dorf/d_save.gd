extends RefCounted
## Spielstand des Dorfs (Aufbau NEU): eine Datei für das laufende Dorf am eigenen Gerät, in einem eigenen Ordner,
## getrennt von den Speicherplätzen des klassischen Spiels, vom Archipel und vom alten Brett-Aufbau.
## Inhalt: der ganze Stand des Regelkerns (DGame.to_dict), dazu Plätze, Optionen und der Blick der Kamera.
## Geschrieben wird absturzsicher über SafeFile (Zwischendatei, Sicherung). Eine beschädigte Datei baut kein Dorf.

const DGame = preload("res://scripts/dorf/d_game.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

const FORMAT := "inselvoelker-dorf"  # i18n: aus
## Fassung der Datei. Ältere Dateien laden weiter (DGame._migrate hebt den Stand an), neuere auch, soweit ihre Inhalte
## bekannt sind (DGame.from_dict überspringt Unbekanntes). Nur fremde oder kaputte Dateien laden nicht.
const VERSION := 2
const FILE := "dorf.json"  # i18n: aus

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""
## Warum die Datei zuletzt nicht geladen wurde ("" = geladen oder keine da); für eine Meldung statt eines Absturzes.
static var problem := ""
## Laufendes automatisches Speichern (write_later): Aufgabe im Nebenfaden oder die restlichen Schritte.
static var _task := -1
static var _steps: Array[Callable] = []
## false: in Schritten statt im Nebenfaden (Browser, Tests).
static var threaded := OS.has_feature("threads")


static func enabled() -> bool:
	return dir != ""


static func path() -> String:
	return dir.path_join(FILE)


static func exists() -> bool:
	if not enabled():
		return false
	finish()
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path() + suffix):
			return true
	return false


## Schreibt den Spielstand sofort; liefert "" oder eine Fehlermeldung. Bei einem Fehler bleibt der bisherige Stand.
static func write(g: DGame, seats: Array, options: Dictionary, view: Dictionary) -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	finish()
	var job := _job(g, seats, options, view)
	for step: Callable in _steps_of(job):
		step.call()
	if job.err == ERR_CANT_OPEN:
		return "Datei lässt sich nicht schreiben"
	if job.err != OK:
		return "Datei unvollständig geschrieben. Ist der Datenträger voll?"
	return ""


## Automatisches Speichern, ohne das laufende Spiel anzuhalten: Sofort entsteht nur eine Kopie des Stands, der Rest
## läuft im Nebenfaden, ohne Nebenfäden (Browser) ein Schritt je advance(). Läuft schon eins, geschieht nichts.
static func write_later(g: DGame, seats: Array, options: Dictionary, view: Dictionary) -> void:
	if not enabled() or busy():
		return
	_steps = _steps_of(_job(g, seats, options, view))
	if threaded:
		var steps := _steps
		_steps = []
		_task = WorkerThreadPool.add_task(func():
			for step: Callable in steps:
				step.call())


static func busy() -> bool:
	return _task >= 0 or not _steps.is_empty()


## Einmal je Bild.
static func advance() -> void:
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			finish()
	elif not _steps.is_empty():
		(_steps.pop_front() as Callable).call()


## Bringt ein laufendes automatisches Speichern zu Ende (vor jedem anderen Zugriff auf die Datei und beim Verlassen).
static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	while not _steps.is_empty():
		(_steps.pop_front() as Callable).call()


## to_dict() kopiert alles: Das Spiel darf weiterlaufen, während die Schritte rechnen.
static func _job(g: DGame, seats: Array, options: Dictionary, view: Dictionary) -> Dictionary:
	return {"path": path(), "err": OK, "doc": {"format": FORMAT, "version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()), "seats": seats, "options": options, "view": view,
		"game": g.to_dict()}}


## Dieselbe Reihenfolge wie SafeFile.write_text(): Zwischendatei, bisherigen Stand prüfen, tauschen.
static func _steps_of(job: Dictionary) -> Array[Callable]:
	return [
		func():
			job.text = JSON.stringify(job.doc)
			job.doc = {},  # gleich hier freigeben: Das dauert bei großen Dörfern mehrere ms
		func():
			DirAccess.make_dir_recursive_absolute((job.path as String).get_base_dir())
			job.err = SafeFile.write_tmp(job.path + ".tmp", (job.text as String).to_utf8_buffer()),
		func(): job.old = _read_doc(SafeFile.text_of(job.path)) if job.err == OK else {},
		func():
			job.old_ok = not job.old.is_empty() and _fits(job.old)
			job.old = {},
		func():
			if job.err == OK:
				job.err = SafeFile.commit(job.path + ".tmp", job.path, job.old_ok),
	]


## Liest den Spielstand: {} wenn keiner da ist oder er nicht ladbar ist (dann gilt die Sicherung, falls sie passt).
static func read() -> Dictionary:
	if not enabled():
		return {}
	finish()
	problem = ""
	var text := SafeFile.read_text(path(), func(t: String): return not _parse(t).is_empty())
	if text == "":
		if exists():
			problem = "Spielstand ließ sich nicht laden"
		return {}
	return _parse(text)


## Dorf aus einem gelesenen Spielstand: die Partie oder null, wenn der Stand nicht passt.
static func build(doc: Dictionary) -> DGame:
	if not (doc.get("game") is Dictionary):
		return null
	var g := DGame.new()
	var cfg := DGame.load_config()
	if cfg.is_empty() or not g.from_dict(cfg, doc.game):
		return null
	return g


static func delete() -> void:
	if enabled():
		finish()
		SafeFile.delete(path())


## Geprüfter Inhalt einer Datei ({} = unlesbar, fremd, neuer oder nicht aufbaubar).
static func _parse(text: String) -> Dictionary:
	var doc := _read_doc(text)
	return doc if not doc.is_empty() and _fits(doc) else {}


## Inhalt einer Datei, nur die Hülle geprüft ({} = unlesbar oder fremd).
static func _read_doc(text: String) -> Dictionary:
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur kein Spielstand.
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var doc: Dictionary = json.data
	if str(doc.get("format", "")) != FORMAT or int(doc.get("version", 0)) < 1:
		return {}
	if not (doc.get("seats") is Array) or not (doc.get("options", {}) is Dictionary) or not (doc.get("view", {}) is Dictionary):
		return {}
	return doc if doc.get("game") is Dictionary else {}


## Passt der Stand? Nur lesen und prüfen: Das Dorf ganz aufzubauen dauert rund 0,6 s.
static func _fits(doc: Dictionary) -> bool:
	var cfg := DGame.load_config()
	var g := DGame.new()
	return not cfg.is_empty() and g.read_state(cfg, doc.game) and g.phase == "run"
