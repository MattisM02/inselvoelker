extends RefCounted
## Vier Speicherplätze unter user://saves/slot_1..4.json.
## Datei: JSON mit {format, version, saved_at, meta (für die Karten im Menü), state (SaveGame, var_to_str)}.
## Schreiben ist atomar: erst slot_N.json.tmp, die alte Datei wird zu slot_N.json.bak (eine unlesbare zu
## slot_N.json.broken), dann umbenennen.
## Ist slot_N.json kaputt oder fehlt sie, lädt read() den letzten vollständigen Stand aus .tmp bzw. .bak.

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
## Bei jedem Fehler bleibt der bisherige Stand erhalten.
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
	var bak := p + ".bak"
	var text := JSON.stringify(doc, "\t")
	var f := FileAccess.open(tmp, FileAccess.WRITE_READ)
	if f == null:
		return "Datei lässt sich nicht schreiben."
	# Zurücklesen: erkennt eine volle Platte, bevor der alte Stand angefasst wird. Über dieselbe geöffnete
	# Datei, denn neu öffnen kostet durch den Virenscanner rund 7 ms.
	var bytes := text.to_utf8_buffer()
	f.store_buffer(bytes)
	f.flush()
	f.seek(0)
	var complete := f.get_buffer(bytes.size()) == bytes
	f.close()
	if not complete:
		DirAccess.remove_absolute(tmp)
		return "Datei unvollständig geschrieben. Ist der Datenträger voll?"
	if FileAccess.file_exists(p):
		# Eine unlesbare Datei (beschädigt, neuere Spielversion) darf die gute Sicherung nicht verdrängen; sie wird
		# auch nicht gelöscht, sondern als slot_N.json.broken beiseitegelegt.
		var aside := bak if _read_file(p).status == "ok" else p + ".broken"
		if FileAccess.file_exists(aside):
			DirAccess.remove_absolute(aside)
		if DirAccess.rename_absolute(p, aside) != OK:
			return "Datei lässt sich nicht umbenennen."
	if DirAccess.rename_absolute(tmp, p) != OK:
		return "Datei lässt sich nicht umbenennen."
	return ""


## Liest einen Platz: {status: "empty" | "ok" | "broken" | "newer", slot, saved_at, meta, data, err, recovered}.
## data (nur bei ok) = {state, seats, options, extra}, state immer in der aktuellen Version; "newer" = von
## einer neueren Spielversion geschrieben. Ist slot_N.json kaputt oder fehlt sie (Absturz beim
## Speichern), gilt die Zwischendatei bzw. die Sicherung; recovered = true, wenn es die Sicherung war.
static func read(slot: int) -> Dictionary:
	var out := _result("empty")
	out.slot = slot
	if not enabled():
		return out
	var p := path(slot)
	if FileAccess.file_exists(p):
		out = _read_file(p)
	else:
		# Absturz zwischen den beiden Umbenennungen: Die Zwischendatei ist der neueste vollständige Stand.
		var tmp := _read_file(p + ".tmp")
		if tmp.status in ["ok", "newer"]:
			out = tmp
	if out.status in ["empty", "broken"] and FileAccess.file_exists(p + ".bak"):
		var bak := _read_file(p + ".bak")
		if bak.status == "ok" or out.status == "empty":
			out = bak
			out.recovered = true
	out.slot = slot
	return out


static func _result(status: String, err := "") -> Dictionary:
	return {"status": status, "slot": 0, "saved_at": 0, "meta": {}, "data": {}, "err": err, "recovered": false}


static func _read_file(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return _result("empty")
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur ein beschädigter Platz.
	var doc = json.data if json.parse(FileAccess.get_file_as_string(file)) == OK else null
	if not doc is Dictionary or doc.get("format") != FORMAT:
		return _result("broken", "Datei unlesbar.")
	if int(doc.get("version", -1)) > SaveGame.VERSION:
		return _result("newer", "Bitte das Spiel aktualisieren.")
	var payload := SaveGame.decode(str(doc.get("payload", "")))
	if not payload.get("state") is Dictionary or not payload.get("seats") is Array:
		return _result("broken", "Spielstand unvollständig.")
	payload.state = SaveGame.upgrade(payload.state)
	if payload.state.is_empty():
		return _result("broken", "Unbekannte Version des Spielstands.")
	var out := _result("ok")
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
		if read(s).status == "empty":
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
		if read(s).status != "empty":
			return true
	return false


## Platz löschen. Der Stand selbst zuletzt: Nach einem Absturz mittendrin taucht keine alte Sicherung auf.
static func delete(slot: int) -> void:
	if not enabled():
		return
	for suffix in [".tmp", ".bak", ".broken", ""]:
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
