extends RefCounted
## Eine einzige Warteschlange für alles, was beim Start im Hintergrund lädt: die Figurenmodelle (BoardView), die
## Kartenbilder (GameCard), die Skripte, die das Hauptmenü nicht braucht (Lobby, Partie, Archipel, Anleitung,
## Online), ab Partiestart auch die übrigen Musikstücke (Audio.prefetch_music). Immer nur EIN Ladevorgang im
## Hintergrund zur Zeit: Godot 4.8 stürzt selten ab oder hängt, wenn mehrere Fäden gleichzeitig laden, besonders wenn
## sie dieselben Unterressourcen oder Skripte berühren (Godot-Issues #118085, #118824, #111202, #122539, #125989).
## Messung: tools/ladereihe.gd (Programmstart), tools/musikreihe.gd (Partiestart).
## Ablauf: begin() (main._ready) lädt die bis dahin angemeldeten Modelle in einem Ladefaden der Reihe nach,
## während der Hauptfaden das Menü aufbaut. start() (nach dem ersten Menübild) stellt die Skripte nach vorn; danach
## lädt jeweils ein load_threaded_request nach dem anderen.
## fetch() holt eine Ressource ab: fertig aus dem Speicher; gehört sie zum laufenden Auftrag, wartet es genau darauf;
## sonst wartet es, bis der Hintergrund still ist, und lädt dann selbst, damit nie zwei Ladevorgänge zugleich laufen.
## Ohne Fenster (Tests, Werkzeuge) gibt es keinen Hintergrund: fetch() lädt bei Bedarf. Godot 4.7/4.8 meldet für im
## Hintergrund übersetzte Skripte beim Beenden sonst einige „ObjectDB instances leaked“ (ohne Folgen im Spiel).

const LOBBY := "res://scripts/ui/lobby.gd"
const NEW_GAME := "res://scripts/ui/new_game_setup.gd"
const GAME_SCREEN := "res://scripts/game/game_screen.gd"
const A_SCREEN := "res://scripts/archipel/a_screen.gd"
const TUTORIAL := "res://scripts/game/tutorial.gd"
const ONLINE := "res://scripts/net/online_session.gd"
const ONLINE_BANNER := "res://scripts/ui/online_banner.gd"
## Reihenfolge nach start(): was ein Spieler zuerst braucht (Neues Spiel -> Lobby -> Partie), dann alles mit want()
## Angemeldete (Modelle, Kartenbilder), dann die übrigen Skripte.
const FIRST: Array = [NEW_GAME, LOBBY, GAME_SCREEN]
const ORDER: Array = [NEW_GAME, LOBBY, GAME_SCREEN, A_SCREEN, TUTORIAL, ONLINE, ONLINE_BANNER]

static var _wanted: Array = []
static var _queue: Array = []
static var _started := false
## Laufender load_threaded_request ("" = keiner).
static var _running := ""
## Ladefaden aus begin() (null = keiner), seine Liste und was er schon geladen hat (_batch_got unter _mutex).
## Ein eigener Thread, keine WorkerThreadPool-Aufgabe: Aus einer Pool-Aufgabe geladen, meldet Godot 4.8 je Modell
## ein „ObjectDB instance leaked“ beim Beenden (gemessen: 44 statt 8).
static var _thread: Thread
static var _batch: Array = []
static var _batch_got := {}
static var _batch_stop := false
static var _mutex := Mutex.new()
## Pfad -> Resource (null, wenn es die Datei nicht gibt). Hält alles fest, sonst gibt Godot es frei und lädt es neu.
static var _done := {}


## Ressourcen zum Laden im Hintergrund anmelden (vor oder nach begin/start); ohne Fenster nichts.
static func want(paths: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for p in paths:
		if not _done.has(p) and p != _running and not _batch.has(p) and not _wanted.has(p) and not _queue.has(p):
			if _started:
				_queue.append(p)
			else:
				_wanted.append(p)
	if _started:
		_next()
		_watch()


## Beim Programmstart (main._ready, vor dem Menü): die schon angemeldeten Ressourcen (Figurenmodelle) lädt ab sofort
## ein Ladefaden, eine nach der anderen, während der Hauptfaden das Menü aufbaut. Skripte erst mit start().
static func begin() -> void:
	if DisplayServer.get_name() == "headless" or _started:
		return
	_started = true
	_batch = _wanted.duplicate()
	_wanted.clear()
	if not _batch.is_empty() and OS.has_feature("nothreads"):
		# Web ohne Fäden: Ein Thread liefe dort nie los, das Warten auf ihn hinge für immer. Die Modelle kommen
		# stattdessen vorn in die Reihe und laden eines je Bild (_poll).
		_queue = _batch + _queue
		_batch = []
		_next()
	elif not _batch.is_empty():
		var list := _batch.duplicate()
		_thread = Thread.new()
		_thread.start(func(): _load_batch(list))
	_watch()


## Nach dem ersten Bild des Menüs aufrufen: die Skripte für Neues Spiel, Lobby und Partie kommen vor alles, was noch
## wartet; danach der Rest. Alles nacheinander im Hintergrund.
static func start() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_started = true
	var all: Array = FIRST + _queue + _wanted + ORDER
	_wanted.clear()
	_queue.clear()
	for p in all:
		if not _done.has(p) and p != _running and not _batch.has(p) and not _queue.has(p):
			_queue.append(p)
	_next()
	_watch()


## Die Ressource zum Pfad (fertig geladen) oder null, wenn es sie nicht gibt.
static func fetch(path: String) -> Resource:
	if _done.has(path):
		return _done[path]
	if _thread != null and _batch.has(path):
		_wait_batch_item(path)
		return _done[path]
	if path == _running:
		_fetch()
	else:
		# Erst den Hintergrund still werden lassen: Laden im Hauptfaden parallel zu einem Faden ist dasselbe Risiko.
		_quiet()
		if not _done.has(path):
			_queue.erase(path)
			_wanted.erase(path)
			_done[path] = load(path) if ResourceLoader.exists(path) else null
	if _started:
		_next()
	return _done[path]


## Kennt die Reihe path (geladen, wartend oder gerade im Hintergrund)?
static func has(path: String) -> bool:
	return _done.has(path) or path == _running or _batch.has(path) or _queue.has(path) or _wanted.has(path)


## Das Skript zum Pfad (fertig übersetzt).
static func script(path: String) -> Script:
	return fetch(path) as Script


## Nichts mehr zu tun (alles geladen)?
static func idle() -> bool:
	return _running == "" and _thread == null and _queue.is_empty()


## Beim Beenden (static_caches.gd): Hintergrund anhalten und abholen, alles loslassen.
static func clear() -> void:
	_mutex.lock()
	_batch_stop = true
	_mutex.unlock()
	_quiet()
	_batch_stop = false
	_queue.clear()
	_wanted.clear()
	_done.clear()
	_started = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_poll):
		tree.process_frame.disconnect(_poll)


## Läuft im Ladefaden: lädt die Liste der Reihe nach (nur ResourceLoader, keine Szene, kein Baum).
static func _load_batch(list: Array) -> void:
	for p in list:
		_mutex.lock()
		var stop := _batch_stop
		_mutex.unlock()
		if stop:
			return
		var r: Resource = ResourceLoader.load(p) if ResourceLoader.exists(p) else null
		_mutex.lock()
		_batch_got[p] = r
		_mutex.unlock()


## Wartet, bis der Ladefaden path geladen hat (er lädt der Reihe nach, das Warten endet also bald).
static func _wait_batch_item(path: String) -> void:
	while true:
		_mutex.lock()
		var have := _batch_got.has(path)
		if have:
			_done[path] = _batch_got[path]
			_batch_got.erase(path)
		_mutex.unlock()
		if have:
			return
		if not _thread.is_alive():
			_finish_batch()
			if not _done.has(path):  # abgebrochen: selbst laden
				_done[path] = load(path) if ResourceLoader.exists(path) else null
			return
		OS.delay_usec(100)


static func _finish_batch() -> void:
	if _thread == null:
		return
	_thread.wait_to_finish()
	_thread = null
	_mutex.lock()
	for p in _batch_got:
		_done[p] = _batch_got[p]
	_batch_got.clear()
	_mutex.unlock()
	_batch.clear()


## Wartet, bis im Hintergrund nichts mehr lädt (Ladefaden und laufender Auftrag abgeholt).
static func _quiet() -> void:
	_finish_batch()
	if _running != "":
		_fetch()


static func _watch() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_poll):
		tree.process_frame.connect(_poll)


static func _next() -> void:
	if _thread != null:
		return  # erst wenn der Ladefaden fertig ist (_poll)
	while _running == "" and not _queue.is_empty():
		var p: String = _queue.pop_front()
		if _done.has(p):
			continue
		if not ResourceLoader.exists(p):
			_done[p] = null
			continue
		# Ohne Unterfäden (use_sub_threads = false): Abhängigkeiten lädt derselbe Faden nacheinander.
		if ResourceLoader.load_threaded_request(p, "", false) == OK:
			_running = p
			return
		_done[p] = load(p)


static func _poll() -> void:
	if _thread != null:
		if _thread.is_alive():
			return
		_finish_batch()
		_next()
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
