extends RefCounted
## Skripte, die das Hauptmenü nicht braucht (Lobby, Partie, Archipel, Anleitung, Online), werden erst nach seinem
## ersten Bild übersetzt: nacheinander im Hintergrund, damit das Menü schneller erscheint (Messung: tools/ladezeit.gd).
## script() holt ein Skript ab; läuft es gerade im Hintergrund, wartet es darauf, sonst lädt es sofort.
## Godot 4.7/4.8 meldet für im Hintergrund übersetzte Skripte beim Beenden einige „ObjectDB instances leaked“
## (Engine-Fehler seit 4.7 beim Laden im Hintergrund, ohne Folgen im Spiel). Ohne Fenster (Tests, Werkzeuge) darum kein
## Hintergrund: Dort übersetzt script() bei Bedarf wie früher, das Log bleibt sauber.

const LOBBY := "res://scripts/ui/lobby.gd"
const NEW_GAME := "res://scripts/ui/new_game_setup.gd"
const GAME_SCREEN := "res://scripts/game/game_screen.gd"
const A_SCREEN := "res://scripts/archipel/a_screen.gd"
const TUTORIAL := "res://scripts/game/tutorial.gd"
const ONLINE := "res://scripts/net/online_session.gd"
const ONLINE_BANNER := "res://scripts/ui/online_banner.gd"
## Reihenfolge: was ein Spieler zuerst braucht (Neues Spiel -> Lobby -> Partie), zuerst.
const ORDER: Array = [NEW_GAME, LOBBY, GAME_SCREEN, A_SCREEN, TUTORIAL, ONLINE, ONLINE_BANNER]

static var _queue: Array = []
static var _running := ""
## Pfad -> Script. Hält die Skripte fest, sonst gibt Godot sie frei und übersetzt sie beim nächsten Mal neu.
static var _done := {}


## Nach dem ersten Bild des Menüs aufrufen: übersetzt die übrigen Skripte nacheinander im Hintergrund.
static func start() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_queue = ORDER.filter(func(p: String): return not _done.has(p) and p != _running)
	if _running == "":
		_next()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_poll):
		tree.process_frame.connect(_poll)


## Das Skript zum Pfad (fertig übersetzt).
static func script(path: String) -> Script:
	if _done.has(path):
		return _done[path]
	if path == _running:
		_fetch()
		_next()
	else:
		_queue.erase(path)
		_done[path] = load(path)
	return _done[path]


## Nichts mehr zu tun (alles übersetzt)?
static func idle() -> bool:
	return _running == "" and _queue.is_empty()


## Beim Beenden (static_caches.gd): laufenden Auftrag abholen, alles loslassen.
static func clear() -> void:
	if _running != "":
		_fetch()
	_queue.clear()
	_done.clear()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_poll):
		tree.process_frame.disconnect(_poll)


static func _next() -> void:
	while not _queue.is_empty():
		var p: String = _queue.pop_front()
		if _done.has(p):
			continue
		if ResourceLoader.load_threaded_request(p) == OK:
			_running = p
			return
		_done[p] = load(p)


static func _poll() -> void:
	if _running == "":
		if _queue.is_empty():
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null and tree.process_frame.is_connected(_poll):
				tree.process_frame.disconnect(_poll)
		return
	if ResourceLoader.load_threaded_get_status(_running) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_fetch()
	_next()


static func _fetch() -> void:
	var p := _running
	_running = ""
	var s = ResourceLoader.load_threaded_get(p)
	_done[p] = s if s != null else load(p)
