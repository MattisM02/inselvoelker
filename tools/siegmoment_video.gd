extends Node
## Nimmt den Siegmoment Bild für Bild auf (nur für Bilder und Videos, nicht im Spiel). Braucht ein Fenster:
##   godot --path . res://tools/siegmoment_video.tscn --screen 1 --audio-driver Dummy --fixed-fps 30 -- --out=ORDNER --case=fest|laternen|archipel_fest|archipel_laternen [--seconds=6] [--reduced]
## Schreibt ORDNER/f_0000.png … (1920 x 1080); ffmpeg macht daraus das Video. Keine Higgsfield-Credits.

const MenuBackdrop = preload("res://scripts/ui/menu_backdrop.gd")
const KB := -1
const SIZE := Vector2i(1920, 1080)

var _out := ""
var _case := "fest"
var _seconds := 6.0
var _reduced := false
## --measure: keine Bilder, nur Bildzeiten (ohne --fixed-fps starten).
var _measure := false
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--case="):
			_case = a.get_slice("=", 1)
		elif a.begins_with("--seconds="):
			_seconds = float(a.get_slice("=", 1))
		elif a == "--reduced":
			_reduced = true
		elif a == "--measure":
			_measure = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://siegmoment_video_%d" % int(Time.get_unix_time_from_system())
	_main.game_seed = 11
	add_child(_main)
	await _frames(10)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))
	await _frames(10)
	if _case.begins_with("archipel"):
		await _archipel(_case.ends_with("laternen"))
	else:
		await _classic(_case == "laternen")
	if _measure:
		var times: Array = []
		var last := Time.get_ticks_usec()
		var end := last + int(_seconds * 1e6)
		while Time.get_ticks_usec() < end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		var slow: Array = []
		var t := 0.0
		for i in times.size():
			t += times[i]
			if times[i] > 20.0:
				slow.append("%.2fs:%.0fms" % [t / 1000.0, times[i]])
		print("LANGSAM ", slow)
		times.sort()
		print("BILDZEIT ms median %.1f p95 %.1f max %.1f Bilder %d" % [times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], times.size()])
		get_tree().quit()
		return
	var n := int(_seconds * 30.0)
	for i in n:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join("f_%04d.png" % i))
	print("FERTIG")
	get_tree().quit()


func _classic(bot_wins: bool) -> void:
	_main.fly_in = 0
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis"})
	var gs = _main._game
	if gs.intro != null:
		gs.intro.queue_free()
		gs.intro = null
	if _reduced:
		gs.settings["reduce_motion"] = true
	var g = gs.game
	for v in MenuBackdrop.BUILDINGS:
		g.buildings[v] = {"player": int(MenuBackdrop.BUILDINGS[v][0]), "city": MenuBackdrop.BUILDINGS[v][1] == 1}
	for e in MenuBackdrop.ROADS:
		g.roads[e] = int(MenuBackdrop.ROADS[e])
	gs.view.sync(g)
	await _frames(30)
	g.winner = 1 if bot_wins else 0
	g.phase = g.Phase.GAME_OVER
	gs._show_game_over()


func _archipel(bot_wins: bool) -> void:
	_main._show_menu()
	await _frames(30)
	var seats: Array = []
	for id in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": id, "bot": true, "name": "", "level": "medium"})
	_main.game_seed = 7
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	if _reduced:
		screen.settings["reduce_motion"] = true
	var guard := 0
	while screen.game.round_no < 14 and screen.mode != "over" and guard < 30000:
		guard += 1
		screen.bot_delay = 0.02
		await get_tree().process_frame
	screen.bot_delay = 1000.0
	screen.game.players[1].monument = 3
	screen.extras.sync()
	await _frames(30)
	if not bot_wins:
		# Der Sieger soll wie ein Mensch gefeiert werden: Platz 1 wird nachträglich ein Mensch.
		screen.seats[1]["bot"] = false
		screen.seats[1]["name"] = "Mattis"
		for ps in [screen.game.players[1], screen.vm.players[1]]:
			if "player_name" in ps:
				ps.player_name = "Mattis"
	screen.game.winner = 1
	screen._show_over()
