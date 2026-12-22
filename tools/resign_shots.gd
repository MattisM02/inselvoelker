extends Node
## Screenshots: Aufgeben im Pausemenü (K-06), zu zweit an einem Gerät: Pausemenü, Auswahl, Sicherheitsfrage, danach.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/resign_shots.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("resign_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = OS.get_user_data_dir().path_join("resign_shots_saves")
	add_child(main)
	get_window().size = Vector2i(1280, 720)
	await _frames(30)
	main.start_test_game(InputRouter.KEYBOARD, {"mode": "duo", "opponents": 2, "speed": "normal", "intro": false})
	await _frames(30)
	var gs = main.get("_game")
	for i in 600:
		if gs.mode != "intro":
			break
		InputRouter.pressed.emit(gs.intro_device(), &"accept")
		InputRouter.released.emit(gs.intro_device(), &"accept")
		await _frames(5)
	var g = gs.game
	var me := Bot.new(3)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	gs.fx.start_seq.clear() if gs.fx.start_seq.has_method("clear") else null
	g.phase = Game.Phase.MAIN
	g.active = 1
	gs.revealed_for = 1
	gs._advance()
	await _frames(40)
	gs.open_pause(InputRouter.KEYBOARD)
	gs.pause_menu._widget.select("resign")
	await _frames(20)
	await _shot("01_pausemenue")
	gs.pause_menu._on_main_choice("resign")
	gs.pause_menu.handle(&"down")
	await _frames(20)
	await _shot("02_wer_gibt_auf")
	gs.pause_menu.handle(&"accept")
	await _frames(20)
	await _shot("03_sicherheitsfrage")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	await _frames(30)
	await _shot("04_computer_spielt_weiter")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
