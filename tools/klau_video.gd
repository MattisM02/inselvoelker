extends Node
## Nimmt das Klau-Minispiel (K-05) Bild für Bild auf (nur für Bilder und Videos, nicht im Spiel). Braucht ein Fenster:
##   godot --path . res://tools/klau_video.tscn --screen 1 --audio-driver Dummy --fixed-fps 30 -- --out=ORDNER [--reduced]
## Ablauf: Brett → eine 7, zwei Gegner zur Wahl → Karten wählen, Gegner wechseln, ziehen → Karte dreht sich um und
## fliegt zur Hand → zweiter Diebstahl bei nur einem Gegner. Schreibt ORDNER/f_0000.png … (1920 x 1080).

const KB := -1
const SIZE := Vector2i(1920, 1080)
const FPS := 30
const SECONDS := 14.0

var _out := ""
var _reduced := false
var _main: Node
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a == "--reduced":
			_reduced = true
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(KB, cmd)
	InputRouter.released.emit(KB, cmd)


func _steal(victims: Array) -> void:
	var g = _gs.game
	g.active = 0
	g.return_phase = g.Phase.MAIN
	g.steal_candidates = victims
	g.phase = g.Phase.STEAL
	_gs._advance()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = "user://klau_video_%d" % int(Time.get_unix_time_from_system())
	_main.game_seed = 11
	add_child(_main)
	await _frames(10)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_position(DisplayServer.screen_get_position(DisplayServer.window_get_current_screen()))
	await _frames(10)
	_main.fly_in = 0
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis"})
	_gs = _main._game
	if _gs.intro != null:
		_gs.intro.queue_free()
		_gs.intro = null
	_gs.settings["reduce_motion"] = _reduced
	_gs.bot_delay = 1000.0
	var g = _gs.game
	while g.phase == g.Phase.SETUP_SETTLEMENT or g.phase == g.Phase.SETUP_ROAD:
		if g.phase == g.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	g.players[0].res = [1, 1, 0, 1, 0]
	g.players[1].res = [2, 1, 3, 0, 1]
	g.players[2].res = [1, 0, 1, 2, 0]
	g.players[3].res = [0, 2, 0, 1, 1]
	g.active = 0
	g.turn_number = 5
	g.phase = g.Phase.MAIN
	_gs.view.sync(g)
	_gs._advance()
	await _frames(60)
	# Zeitplan in Bildern (30 je Sekunde).
	var plan := {
		24: func(): _steal([1, 2]),
		60: func(): _press(&"right"),
		78: func(): _press(&"right"),
		102: func(): _press(&"down"),
		132: func(): _press(&"left"),
		156: func(): _press(&"accept"),
		252: func(): _steal([3]),
		294: func(): _press(&"left"),
		318: func(): _press(&"accept"),
	}
	var n := int(SECONDS * FPS)
	for i in n:
		if plan.has(i):
			plan[i].call()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join("f_%04d.png" % i))
	print("FERTIG")
	get_tree().quit()
