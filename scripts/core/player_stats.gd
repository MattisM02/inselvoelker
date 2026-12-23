extends RefCounted
## Statistik je Volk über alle fertigen Partien: Partien, Siege, schnellster Sieg (Runden). Gezählt wird jedes
## Volk, das ein Mensch geführt hat; Partien mit Testhilfen zählen nicht (achievements.gd, Tracker).

const SafeFile = preload("res://scripts/core/safe_file.gd")

const LOCAL_PATH := "user://statistik.cfg"

## Pfad der Datei; leer = nichts speichern. main.gd setzt LOCAL_PATH, Tests lassen ihn leer.
static var path := ""
## Volk -> {games, wins, fastest}; fastest = 0: noch kein Sieg.
static var _data: Dictionary = {}
static var _loaded := false


static func of(people: String) -> Dictionary:
	_load()
	return _data.get(people, {"games": 0, "wins": 0, "fastest": 0}).duplicate()


## Fertige Partie eintragen. humans = Völker der Menschen, winner = Volk des Siegers.
static func record(humans: Array, winner: String, rounds: int) -> void:
	if humans.is_empty():
		return
	_load()
	for people in humans:
		var s := of(people)
		s.games += 1
		if people == winner:
			s.wins += 1
			if rounds > 0 and (s.fastest == 0 or rounds < s.fastest):
				s.fastest = rounds
		_data[people] = s
	_save()


## Alles vergessen und beim nächsten Zugriff neu laden (nach Ändern von path, Tests).
static func reset() -> void:
	_data = {}
	_loaded = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if path == "" or SafeFile.load_config(cf, path) != OK:
		return
	for people in cf.get_sections():
		var s := {}
		for k in ["games", "wins", "fastest"]:
			var v = cf.get_value(people, k, 0)
			s[k] = maxi(0, int(v)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
		_data[people] = s


static func _save() -> void:
	if path == "":
		return
	var cf := ConfigFile.new()
	for people in _data:
		for k in _data[people]:
			cf.set_value(people, k, _data[people][k])
	var err := SafeFile.save_config(cf, path)
	if err != OK:
		push_warning("Statistik nicht gespeichert (%s)" % error_string(err))
