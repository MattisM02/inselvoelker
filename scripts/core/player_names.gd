extends RefCounted
## Spielernamen: Standardnamen, Bereinigung und die zuletzt benutzten Namen (Schnellauswahl, in user://).

const PlayerState = preload("res://scripts/core/player_state.gd")

const MAX_LEN := 12
const MAX_RECENT := 6
const DEFAULT_PATH := "user://spielernamen.json"
## Datei der zuletzt benutzten Namen; "" = nichts lesen oder schreiben (Tests).
static var path := DEFAULT_PATH


## Vorschlag für Platz i (0-basiert): „Spieler 1..4“.
static func default_name(i: int) -> String:
	return "Spieler %d" % (i + 1)


## Name bereinigt: Ränder weg, Mehrfach-Leerzeichen zusammen, höchstens MAX_LEN Zeichen.
## Leer oder der für Computer reservierte Name ergibt "".
static func clean(name: String) -> String:
	var s := name.strip_edges()
	while s.contains("  "):
		s = s.replace("  ", " ")
	s = s.left(MAX_LEN).strip_edges()
	if s.to_lower() == PlayerState.BOT_NAME.to_lower():
		return ""
	return s


## Ist der Name ein Standardname („Spieler 3“)? Die kommen nicht in die Schnellauswahl.
static func is_default(name: String) -> bool:
	return name.begins_with("Spieler ") and name.trim_prefix("Spieler ").is_valid_int()


## Zuletzt benutzte Namen, neuester zuerst.
static func recent() -> Array:
	if path == "" or not FileAccess.file_exists(path):
		return []
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary:
		return []
	var out: Array = []
	for n in j.data.get("recent", []):
		var c := clean(str(n))
		if c != "" and not out.has(c):
			out.append(c)
	return out.slice(0, MAX_RECENT)


## Namen vorn in die Schnellauswahl setzen (Standardnamen nicht).
static func remember(name: String) -> void:
	var c := clean(name)
	if path == "" or c == "" or is_default(c):
		return
	var list := recent()
	list.erase(c)
	list.push_front(c)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"recent": list.slice(0, MAX_RECENT)}))
	f.close()
