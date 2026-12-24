extends RefCounted
## Spielstand des dritten Modus „Aufbau“: eine Datei für die laufende Partie am eigenen Gerät, in einem eigenen
## Ordner, getrennt von den Speicherplätzen des klassischen Spiels und vom Archipel.
## Inhalt: derselbe ganze Stand, den ein Gast beim Wiedereinstieg vom Host bekommt (net_aufbau.gd: Brett, Völker,
## Siegziel, Zustand), dazu der Zufall, die Plätze und die Optionen. Geladen wird über dieselbe Prüfung wie dort
## (NetAufbau.state_ok): Eine beschädigte oder verformte Datei baut keine Partie.
## Schreiben wie bei den Speicherplätzen (save_slots.gd, a_save.gd): erst partie.json.tmp (zurückgelesen), der
## bisherige gute Stand wird zu partie.json.bak, dann umbenennen. Eine unlesbare Datei wird nie überschrieben,
## sondern als partie.json.broken beiseitegelegt. Fehlt partie.json oder ist sie kaputt, gilt die Zwischendatei
## bzw. die Sicherung.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const NetAufbau = preload("res://scripts/net/net_aufbau.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

const FORMAT := "inselvoelker-aufbau"
## Version der Datei (Hülle). Die Regeln darin haben ihre eigene (BGame.SAVE_VERSION).
const VERSION := 1
const FILE := "partie.json"

## Ordner der Datei; "" schaltet das Speichern ab (Tests, Bildschirmfotos).
static var dir := ""
## Ergebnis von info(), solange sich die Dateien nicht ändern (das Hauptmenü fragt bei jedem Aufbau).
static var _cache := {}


static func enabled() -> bool:
	return dir != ""


static func path() -> String:
	return dir.path_join(FILE)


## Liegt ein Spielstand vor (auch ein beschädigter oder nur die Sicherung)?
static func exists() -> bool:
	if not enabled():
		return false
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path() + suffix):
			return true
	return false


## Schreibt den Spielstand; liefert "" oder eine Fehlermeldung. Bei jedem Fehler bleibt der bisherige Stand erhalten.
## seats: je Platz {people, bot, level, name}; options: Brett, Siegziel, Tempo.
static func write(g: BGame, preset: String, seats: Array, options: Dictionary) -> String:
	if not enabled():
		return "Speichern ist abgeschaltet"
	DirAccess.make_dir_recursive_absolute(dir)
	var doc := {"format": FORMAT, "version": VERSION, "rules": BGame.SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()), "seats": seats, "options": options,
		"game": NetAufbau.full_of(g, preset), "rng": str(g.rng.state)}
	var p := path()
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
static func read() -> Dictionary:
	var i := info()
	return i.doc if i.status == "ok" else {}


## Zustand der Datei: {status: "empty" | "ok" | "broken" | "newer" | "outdated", doc, err, recovered}.
## ok heißt: Die Partie lässt sich wirklich aufbauen (Probelauf von build). recovered = aus der Sicherung.
static func info() -> Dictionary:
	var out := _result("empty")
	if not enabled():
		return out
	var p := path()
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


## Partie aus einem gelesenen Spielstand: die Partie oder null, wenn der Stand nicht passt.
static func build(doc: Dictionary) -> BGame:
	if not doc.get("game") is Dictionary or not str(doc.get("rng", "")).is_valid_int():
		return null
	# JSON kennt nur Kommazahlen: ganze Zahlen wiederherstellen wie beim Stand über die Leitung. (Sonst fände z. B.
	# ein Hafen seine Ecken nicht mehr, und die geladene Partie liefe anders weiter.)
	var st = NetArchipel._typed(doc.game, 0)
	if not st is Dictionary:
		return null
	var r: Array = NetAufbau.build_from(st, false)
	if r[0] == null:
		return null
	var g: BGame = r[0]
	g.rng.state = int(str(doc.rng))
	return g


## Brettgröße des Spielstands (Name aus data/balance.json).
static func preset_of(doc: Dictionary) -> String:
	return str((doc.get("game", {}) as Dictionary).get("preset", "standard"))


## Partie beendet: Stand, Zwischendatei und Sicherung löschen (der Stand selbst zuletzt). Beiseitegelegte unlesbare
## Dateien bleiben.
static func delete() -> void:
	if not enabled():
		return
	for suffix in [".tmp", ".bak", ""]:
		if FileAccess.file_exists(path() + suffix):
			SafeFile.remove(path() + suffix)
	_cache.clear()


static func _result(status: String, err := "") -> Dictionary:
	return {"status": status, "doc": {}, "err": err, "recovered": false}


## Fingerabdruck des Inhalts (Änderungszeit allein reicht nicht: Sekundentakt).
static func _stamp(file: String) -> String:
	return FileAccess.get_md5(file) if FileAccess.file_exists(file) else "-"


static func _read_file(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return _result("empty")
	var json := JSON.new()
	# parse() statt parse_string(): eine kaputte Datei ist kein Fehler im Log, nur ein beschädigter Stand.
	var doc = json.data if json.parse(FileAccess.get_file_as_string(file)) == OK else null
	if not (doc is Dictionary) or str(doc.get("format", "")) != FORMAT:
		return _result("broken", "Datei unlesbar")
	if int(doc.get("version", 0)) > VERSION or int(doc.get("rules", 0)) > BGame.SAVE_VERSION:
		return _result("newer", "Neuere Spielversion")
	if int(doc.get("version", 0)) != VERSION or not (doc.get("seats") is Array) or not (doc.get("options", {}) is Dictionary):
		return _result("broken", "Spielstand unvollständig")
	if int(doc.get("rules", 0)) != BGame.SAVE_VERSION:
		return _result("outdated", "Ältere Regeln")
	for s in doc.seats:
		if not (s is Dictionary) or not s.get("people") is String:
			return _result("broken", "Plätze fehlerhaft")
	# Probelauf: baut die Partie einmal auf; was hier scheitert, scheitert sonst erst beim Fortsetzen.
	var g := build(doc)
	if g == null:
		return _result("broken", "Spielzustand passt nicht")
	if (doc.seats as Array).size() != g.players.size() or g.phase == "over":
		return _result("broken", "Plätze passen nicht")
	for i in g.players.size():
		if str(doc.seats[i].people) != str(g.players[i].people_id):
			return _result("broken", "Plätze passen nicht")
	var out := _result("ok")
	out.doc = doc
	return out
