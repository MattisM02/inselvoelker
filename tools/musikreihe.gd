extends Node
## Was beim Partiestart gleichzeitig im Hintergrund lädt: startet main.tscn wie beim Spieler, beginnt eine Partie
## (3 Computergegner) und zählt jedes Bild, wie viele Hintergrund-Ladeaufträge gleichzeitig laufen (Musikstücke aus
## Audio.prefetch_music, Figurenmodelle, Kartenbilder, Skripte aus LateLoad).
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://tools/musikreihe.tscn [-- --settle=<s>] [--runs=<n>]
##   --settle=<s>: so lange nach dem ersten Menübild warten, bevor die Partie beginnt (Standard 0: sofort, also
##     mitten ins Laden des Programmstarts, der ungünstigste Fall).
##   --runs=<n>: so viele Partiestarts hintereinander im selben Programm (Absturzprobe), Standard 1.
## Erst eine Zeile MUSIKREIHE|stuecke=<Zahl der Musikdateien>. Danach je Start eine Zeile: MUSIKREIHE|lauf=..|parallel=..|musik=..|erste=..|fertig=..|worst=..|slow=..
##   parallel: höchste Zahl gleichzeitig laufender Aufträge ab dem Partiestart; musik: davon höchstens Musikstücke;
##   erste: ms vom Partiestart, bis das erste Partiestück zugewiesen ist; fertig: ms, bis alle Stücke geladen sind;
##   worst/slow: längstes Bild, Bilder über 33 ms in den 3 s nach dem Start.
## Schreibt keine Dateien.

const LateLoad = preload("res://scripts/core/late_load.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")

const WATCH_SEC := 3.0

var _paths: Array = []
var _music: Array = []


func _ready() -> void:
	var settle := 0.0
	var runs := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--settle="):
			settle = float(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
	for f in ResourceLoader.list_directory(BoardView.MODEL_DIR):
		if f.ends_with(".glb"):
			_paths.append(BoardView.MODEL_DIR + f)
	for f in ResourceLoader.list_directory(GameCard.CARD_DIR):
		if f.ends_with(".webp"):
			_paths.append(GameCard.CARD_DIR + f)
	_paths.append_array(LateLoad.ORDER)
	_music = [Audio._first_file(Audio.STORM_STING)]
	for mood in Audio.PLAYLIST:
		for p in Audio.playlist_paths(mood):
			if not _music.has(p):
				_music.append(p)
	_paths.append_array(_music)
	print("MUSIKREIHE|stuecke=%d" % _music.size())  # i18n: aus
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 11
	main.settings_path = ""
	main.saves_dir = ""
	main.fly_in = 0
	main.settings.vsync = false
	add_child(main)
	await RenderingServer.frame_post_draw
	if settle > 0.0:
		await get_tree().create_timer(settle).timeout
	for run in runs:
		var built: Array = TestSetup.build(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3})
		built[1]["intro"] = false
		var t0 := Time.get_ticks_usec()
		main._launch(built[0], built[1], 0)
		var most := _running(_paths)
		var most_music := _running(_music)
		var first := -1.0
		var done := -1.0
		var worst := 0.0
		var slow := 0
		var last := Time.get_ticks_usec()
		while true:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1000.0
			last = now
			var el := (now - t0) / 1000.0
			if el <= WATCH_SEC * 1000.0:
				worst = maxf(worst, dt)
				slow += 1 if dt > 33.4 else 0
			most = maxi(most, _running(_paths))
			most_music = maxi(most_music, _running(_music))
			if first < 0.0 and Audio.music_mood == "game" and Audio.piece_path != "":
				first = el
			if done < 0.0 and _all_music_loaded():
				done = el
			if el > WATCH_SEC * 1000.0 and done >= 0.0 or el > 30000.0:
				break
		print("MUSIKREIHE|lauf=%d|parallel=%d|musik=%d|erste=%d|fertig=%d|worst=%d|slow=%d" % [run + 1, most, most_music, first, done, worst, slow])  # i18n: aus
	Audio.quit_game()


func _all_music_loaded() -> bool:
	for p in _music:
		if not Audio._stream_cache.has(p) and not LateLoad._done.has(p) and ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_LOADED:
			return false
	return true


## Offene Hintergrund-Ladeaufträge unter paths (angefordert, noch nicht abgeholt: laufend oder fertig wartend;
## Musik lädt oft innerhalb eines Bildes), beim vollen Satz plus der Ladefaden aus LateLoad.begin.
func _running(paths: Array) -> int:
	var n := 1 if paths == _paths and LateLoad._thread != null else 0
	for p in paths:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			n += 1
	return n
