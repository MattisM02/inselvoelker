extends RefCounted
## Spielernamen: Standardnamen, Bereinigung und die zuletzt benutzten Namen (Schnellauswahl, in user://).

const PlayerState = preload("res://scripts/core/player_state.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

const MAX_LEN := 12
const MAX_RECENT := 6
## Unsichtbare Zeichen, die clean entfernt (Breite null, Richtungssteuerung, Silbentrennung, Wortverbinder, BOM).
const INVISIBLE: Array[int] = [0xad, 0x200b, 0x200c, 0x200d, 0x200e, 0x200f, 0x202a, 0x202b, 0x202c, 0x202d, 0x202e,
	0x2060, 0x2066, 0x2067, 0x2068, 0x2069, 0xfeff]
const DEFAULT_PATH := "user://spielernamen.json"
## Datei der zuletzt benutzten Namen; "" = nichts lesen oder schreiben (Tests).
static var path := DEFAULT_PATH


## Vorschlag für Platz i (0-basiert): „Spieler 1..4“.
static func default_name(i: int) -> String:
	return "Spieler %d" % (i + 1)


## Name bereinigt: Ränder weg, Mehrfach-Leerzeichen zusammen, höchstens MAX_LEN Zeichen.
## Leer oder der für Computer reservierte Name ergibt "".
static func clean(name: String) -> String:
	# Steuerzeichen und unsichtbare Zeichen (Zeilenumbruch, Tab, Richtungswechsel, Breite null) gehören nicht in
	# einen Namen: Sie verschieben Zeilen oder verstecken ihn. Umbrüche und Tabs werden zum Leerzeichen.
	var s := ""
	for ch in name:
		var u := ch.unicode_at(0)
		if u == 9 or u == 10 or u == 13 or u == 0x3000 or u == 0x2028 or u == 0x2029:
			s += " "
		elif u >= 32 and not (u >= 127 and u < 160) and not u in INVISIBLE:
			s += ch
	s = s.strip_edges()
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
	if path == "":
		return []
	var j := JSON.new()
	if j.parse(SafeFile.read_text(path, _readable)) != OK or not j.data is Dictionary:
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
	SafeFile.write_text(path, JSON.stringify({"recent": list.slice(0, MAX_RECENT)}), _readable)


static func _readable(text: String) -> bool:
	var j := JSON.new()
	return j.parse(text) == OK and j.data is Dictionary
