extends RefCounted
## Vier Speicherplätze unter user://saves/slot_1..4.json.
## Datei: JSON mit {format, version, saved_at, meta (für die Karten im Menü), state (SaveGame, var_to_str)}.
## Schreiben ist atomar: erst slot_N.json.tmp, die alte Datei wird zu slot_N.json.bak, dann umbenennen.

const SaveGame = preload("res://scripts/core/save_game.gd")

const SLOTS := 4
const FORMAT := "inselvoelker-save"
const DEFAULT_DIR := "user://saves"

## Ordner der Spielstände; "" = Speichern abgeschaltet (Tests).
static var dir := DEFAULT_DIR


static func enabled() -> bool:
	return dir != ""


static func path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


## Schreibt einen Platz. data = {meta, state, seats, options}. Liefert "" oder eine Fehlermeldung.
static func write(slot: int, data: Dictionary) -> String:
	if not enabled() or slot < 1 or slot > SLOTS:
		return "Speichern nicht möglich."
	DirAccess.make_dir_recursive_absolute(dir)
	var doc := {
		"format": FORMAT,
		"version": SaveGame.VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"meta": data.get("meta", {}),
		"payload": SaveGame.encode({"state": data.get("state", {}), "seats": data.get("seats", []),
			"options": data.get("options", {}), "extra": data.get("extra", {})}),
	}
	var p := path(slot)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Datei lässt sich nicht schreiben."
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	if FileAccess.file_exists(p):
		var bak := p + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(p, bak)
	var err := DirAccess.rename_absolute(tmp, p)
	if err != OK:
		return "Datei lässt sich nicht umbenennen."
	return ""


## Liest einen Platz: {status: "empty" | "ok" | "broken", slot, saved_at, meta, data, err}.
## data (nur bei ok) = {state, seats, options, extra}.
static func read(slot: int) -> Dictionary:
	var out := {"status": "empty", "slot": slot, "saved_at": 0, "meta": {}, "data": {}, "err": ""}
	if not enabled() or not FileAccess.file_exists(path(slot)):
		return out
	out.status = "broken"
	var text := FileAccess.get_file_as_string(path(slot))
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur ein beschädigter Platz.
	var doc = json.data if json.parse(text) == OK else null
	if not doc is Dictionary or doc.get("format") != FORMAT:
		out.err = "Datei unlesbar."
		return out
	if int(doc.get("version", -1)) != SaveGame.VERSION:
		out.err = "Alte oder unbekannte Version."
		return out
	var payload := SaveGame.decode(str(doc.get("payload", "")))
	if not payload.get("state") is Dictionary or not payload.get("seats") is Array:
		out.err = "Spielstand unvollständig."
		return out
	out.status = "ok"
	out.saved_at = int(doc.get("saved_at", 0))
	out.meta = doc.get("meta", {}) if doc.get("meta") is Dictionary else {}
	out.data = payload
	return out


static func read_all() -> Array:
	var out: Array = []
	for s in range(1, SLOTS + 1):
		out.append(read(s))
	return out


## Erster freier Platz (1..4), 0 = alle belegt.
static func next_free() -> int:
	if not enabled():
		return 0
	for s in range(1, SLOTS + 1):
		if not FileAccess.file_exists(path(s)):
			return s
	return 0


## Platz mit dem jüngsten lesbaren Stand (für „Fortsetzen“), 0 = keiner.
static func latest() -> int:
	var best := 0
	var best_t := -1
	for info in read_all():
		if info.status == "ok" and int(info.saved_at) > best_t:
			best_t = int(info.saved_at)
			best = int(info.slot)
	return best


static func any() -> bool:
	if not enabled():
		return false
	for s in range(1, SLOTS + 1):
		if FileAccess.file_exists(path(s)):
			return true
	return false


## Platz löschen (mit Backup und Zwischendatei).
static func delete(slot: int) -> void:
	if not enabled():
		return
	for suffix in ["", ".bak", ".tmp"]:
		var p: String = path(slot) + str(suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Kartendaten für das Menü aus einer laufenden Partie.
static func make_meta(g, seats: Array) -> Dictionary:
	var pl: Array = []
	for p in g.players:
		pl.append({"people": p.people_id, "name": p.display_name(), "player": p.short_name() if not p.is_computer() else "Computer", "vp": g.public_vp(p.index),
			"bot": bool(seats[p.index].get("bot", false)) if p.index < seats.size() else false})
	var tiles: Array = []
	for h in g.board.hexes:
		if h.land:
			tiles.append([h.coord.x, h.coord.y, str(h.terrain)])
	return {"players": pl, "turn": int(g.turn_number), "active": int(g.active), "radius": int(g.board.radius), "tiles": tiles}
