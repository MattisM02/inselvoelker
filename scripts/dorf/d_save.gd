extends RefCounted
## Spielstand des Dorfs (Aufbau NEU): eine Datei für das laufende Dorf am eigenen Gerät, in einem eigenen Ordner,
## getrennt von den Speicherplätzen des klassischen Spiels, vom Archipel und vom alten Brett-Aufbau.
## Inhalt: der ganze Stand des Regelkerns (DGame.to_dict), dazu Plätze, Optionen und der Blick der Kamera.
## Geschrieben wird absturzsicher über SafeFile (Zwischendatei, Sicherung). Eine beschädigte Datei baut kein Dorf.

const DGame = preload("res://scripts/dorf/d_game.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

const FORMAT := "inselvoelker-dorf"  # i18n: aus
const VERSION := 1
const FILE := "dorf.json"  # i18n: aus

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""


static func enabled() -> bool:
	return dir != ""


static func path() -> String:
	return dir.path_join(FILE)


static func exists() -> bool:
	if not enabled():
		return false
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path() + suffix):
			return true
	return false


## Schreibt den Spielstand; liefert "" oder eine Fehlermeldung. Bei einem Fehler bleibt der bisherige Stand erhalten.
static func write(g: DGame, seats: Array, options: Dictionary, view: Dictionary) -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	var doc := {"format": FORMAT, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system()),
		"seats": seats, "options": options, "view": view, "game": g.to_dict()}
	var err := SafeFile.write_text(path(), JSON.stringify(doc), func(t: String): return not _parse(t).is_empty())
	if err == ERR_CANT_OPEN:
		return "Datei lässt sich nicht schreiben"
	if err != OK:
		return "Datei unvollständig geschrieben. Ist der Datenträger voll?"
	return ""


## Liest den Spielstand: {} wenn keiner da ist oder er nicht ladbar ist (dann gilt die Sicherung, falls sie passt).
static func read() -> Dictionary:
	if not enabled():
		return {}
	var text := SafeFile.read_text(path(), func(t: String): return not _parse(t).is_empty())
	return _parse(text) if text != "" else {}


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
		SafeFile.delete(path())


## Geprüfter Inhalt einer Datei ({} = unlesbar, fremd, neuer oder nicht aufbaubar).
static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur kein Spielstand.
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var doc: Dictionary = json.data
	if str(doc.get("format", "")) != FORMAT or int(doc.get("version", 0)) != VERSION:
		return {}
	if not (doc.get("seats") is Array) or not (doc.get("options", {}) is Dictionary) or not (doc.get("view", {}) is Dictionary):
		return {}
	var g := build(doc)
	if g == null or g.phase != "run":
		return {}
	return doc
