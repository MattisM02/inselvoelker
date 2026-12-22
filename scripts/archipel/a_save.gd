extends RefCounted
## Spielstand des Testmodus Archipel: eine Datei für die Partie am Tisch und eine eigene für die Online-Partie
## (online = true), beide in einem eigenen Ordner, getrennt von den Speicherplätzen des heutigen Spiels (die bleiben
## unberührt und ladbar). Eine Online-Partie überschreibt so nie die Partie vom Tisch.

const AGame = preload("res://scripts/archipel/a_game.gd")

const FORMAT := "inselvoelker-archipel"
const VERSION := 1
const FILE := "partie.json"
const FILE_ONLINE := "partie_online.json"

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""


static func enabled() -> bool:
	return dir != ""


static func path(online := false) -> String:
	return dir.path_join(FILE_ONLINE if online else FILE)


static func exists(online := false) -> bool:
	return enabled() and FileAccess.file_exists(path(online))


## Schreibt den Spielstand; liefert "" oder eine Fehlermeldung.
static func write(state: Dictionary, seats: Array, options: Dictionary, bot_seed: int, stats := {}, online := false) -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	DirAccess.make_dir_recursive_absolute(dir)
	var doc := {"format": FORMAT, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system()),
		"state": state, "seats": seats, "options": options, "bot_seed": bot_seed, "stats": stats}
	var tmp := path(online) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Datei lässt sich nicht schreiben"
	f.store_string(JSON.stringify(doc))
	f.close()
	if DirAccess.rename_absolute(tmp, path(online)) != OK:
		return "Datei lässt sich nicht schreiben"
	return ""


## Liest den Spielstand: {} wenn keiner da ist oder er nicht passt.
static func read(online := false) -> Dictionary:
	if not exists(online):
		return {}
	var f := FileAccess.open(path(online), FileAccess.READ)
	if f == null:
		return {}
	var doc = JSON.parse_string(f.get_as_text())
	if not (doc is Dictionary) or str(doc.get("format", "")) != FORMAT or int(doc.get("version", 0)) != VERSION:
		return {}
	if not (doc.get("state") is Dictionary) or not (doc.get("seats") is Array):
		return {}
	return doc


## Liegt ein Spielstand aus einer älteren Fassung der Regeln vor? Er lässt sich nicht mehr fortsetzen.
static func outdated(online := false) -> bool:
	var doc := read(online)
	return not doc.is_empty() and int((doc.state as Dictionary).get("version", 1)) != AGame.SAVE_VERSION


static func delete(online := false) -> void:
	if exists(online):
		DirAccess.remove_absolute(path(online))
