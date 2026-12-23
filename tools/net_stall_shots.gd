extends Node
## Bilder der Meldungen bei einem Aussetzer der Verbindung (Gast und Host), im echten Spielbildschirm.
## Aufruf (mit Fenster): godot --path . --screen 1 --audio-driver Dummy res://tools/net_stall_shots.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")

var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("net_stall_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _run() -> void:
	seed(7)
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	add_child(main)
	await _frames(20)
	main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 6 and g.active == 0 and gs.mode == "widget":
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "widget":
				me.step(g)
				gs._advance()
			"rolling", "cover", "summary":
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
			"offer":
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"back")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"back")
	await _frames(60)
	gs.net_stalled(true)
	await _frames(40)
	await _shot("gast_verbindung_hakt")
	gs.net_stalled(false)
	await _frames(20)
	await _shot("gast_verbindung_wieder_da")
	await _frames(120)
	gs.net_seat_stalled(1, true, gs.game.players[1].short_name())
	await _frames(40)
	await _shot("host_verbindung_zu_spieler_hakt")
	get_tree().quit(0)
