extends Node
## Was beim Start gleichzeitig im Hintergrund lädt: startet main.tscn wie beim Spieler und zählt jedes Bild, wie viele
## Hintergrund-Ladeaufträge (Figurenmodelle, Kartenbilder, Skripte aus LateLoad) gleichzeitig laufen.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://tools/ladereihe.tscn [-- --quit=<ms>]
##   --quit=<ms>: so viele ms nach dem ersten Menübild beenden, auch wenn noch geladen wird (Absturz beim Beenden).
##   Ohne --quit: beenden, sobald alles geladen ist (höchstens 15 s).
##   --vorab: ausgeben, was schon vor dem ersten Menübild geladen war (im Hauptfaden, vor LateLoad.start).
## Ausgabe eine Zeile: LADEREIHE|menu=..|parallel=..|fertig=..|worst=..|slow=..
##   menu: Programmstart bis erstes Menübild; parallel: höchste Zahl gleichzeitig laufender Aufträge;
##   fertig: ms nach dem ersten Menübild, bis nichts mehr lädt; worst/slow: längstes Bild, Bilder über 33 ms.
## Schreibt keine Dateien.

const LateLoad = preload("res://scripts/core/late_load.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const GameCard = preload("res://scripts/ui/game_card.gd")

var _paths: Array = []


func _ready() -> void:
	var quit_ms := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quit="):
			quit_ms = int(a.get_slice("=", 1))
	for f in ResourceLoader.list_directory(BoardView.MODEL_DIR):
		if f.ends_with(".glb"):
			_paths.append(BoardView.MODEL_DIR + f)
	for f in ResourceLoader.list_directory(GameCard.CARD_DIR):
		if f.ends_with(".webp"):
			_paths.append(GameCard.CARD_DIR + f)
	_paths.append_array(LateLoad.ORDER)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 11
	main.settings_path = ""
	main.saves_dir = ""
	main.fly_in = 0
	main.settings.vsync = false
	var most := _running()
	add_child(main)
	most = maxi(most, _running())
	await _frame()
	var menu_ms := Time.get_ticks_msec()
	if "--vorab" in OS.get_cmdline_user_args():
		print("VORAB ", LateLoad._done.keys())  # i18n: aus
	var t := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var worst := 0.0
	var slow := 0
	var done := -1
	while true:
		await _frame()
		var dt := (Time.get_ticks_usec() - last) / 1000.0
		last = Time.get_ticks_usec()
		worst = maxf(worst, dt)
		slow += 1 if dt > 33.4 else 0
		var n := _running()
		most = maxi(most, n)
		var el := Time.get_ticks_msec() - t
		if done < 0 and n == 0 and LateLoad.idle():
			done = el
		if quit_ms >= 0 and el >= quit_ms:
			break
		if quit_ms < 0 and (done >= 0 or el > 15000):
			break
	print("LADEREIHE|menu=%d|parallel=%d|fertig=%d|worst=%d|slow=%d" % [menu_ms, most, done, worst, slow])  # i18n: aus
	get_tree().quit()


## Ein Bild abwarten (ohne Fenster gibt es kein frame_post_draw).
func _frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


## Laufende Hintergrund-Ladevorgänge: angefragte load_threaded_request plus der Ladefaden aus LateLoad.begin.
func _running() -> int:
	var n := 1 if LateLoad._thread != null else 0
	for p in _paths:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			n += 1
	return n
