extends RefCounted
## Spielstand des Testmodus Archipel: eine einzige Datei in einem eigenen Ordner, getrennt von den
## Speicherplätzen des heutigen Spiels (die bleiben unberührt und ladbar).

const FORMAT := "inselvoelker-archipel"
const VERSION := 1
const FILE := "partie.json"

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""


static func enabled() -> bool:
	return dir != ""


static func path() -> String:
	return dir.path_join(FILE)


static func exists() -> bool:
	return enabled() and FileAccess.file_exists(path())


## Schreibt den Spielstand; liefert "" oder eine Fehlermeldung.
static func write(state: Dictionary, seats: Array, options: Dictionary, bot_seed: int, stats := {}) -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	DirAccess.make_dir_recursive_absolute(dir)
	var doc := {"format": FORMAT, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system()),
		"state": state, "seats": seats, "options": options, "bot_seed": bot_seed, "stats": stats}
	var tmp := path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Datei lässt sich nicht schreiben"
	f.store_string(JSON.stringify(doc))
	f.close()
	if DirAccess.rename_absolute(tmp, path()) != OK:
		return "Datei lässt sich nicht schreiben"
	return ""


## Liest den Spielstand: {} wenn keiner da ist oder er nicht passt.
static func read() -> Dictionary:
	if not exists():
		return {}
	var f := FileAccess.open(path(), FileAccess.READ)
	if f == null:
		return {}
	var doc = JSON.parse_string(f.get_as_text())
	if not (doc is Dictionary) or str(doc.get("format", "")) != FORMAT or int(doc.get("version", 0)) != VERSION:
		return {}
	if not (doc.get("state") is Dictionary) or not (doc.get("seats") is Array):
		return {}
	return doc


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(path())
