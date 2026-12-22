extends Node
## Screenshots: Eine 7 zu zweit an einem Gerät (K-01/K-08): Abwerfen des anderen Menschen, eines Computers und
## zurück beim Werfer. Ein Bild je neuem Zustand.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/seven_duo_shots.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("seven_duo_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("seven_duo_shots_saves")
	add_child(_main)
	get_window().size = Vector2i(1920, 1080)
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "duo", "opponents": 2, "speed": "normal"})
	await _frames(30)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(3)
	for i in 600:
		if gs.mode != "intro":
			break
		InputRouter.pressed.emit(gs.intro_device(), &"accept")
		InputRouter.released.emit(gs.intro_device(), &"accept")
		await _frames(5)
	gs.hud.hide_overlay()
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	for i in g.players.size():
		g.players[i].res = [3, 3, 2, 2, 2]
	g.players[0].res = [1, 1, 1, 0, 0]
	g.phase = Game.Phase.ROLL
	g.active = 0
	gs.revealed_for = -1
	gs.forced_roll = 7
	gs._advance()
	var last := ""
	var n := 0
	for i in 6000:
		var st := "%s|%d|%d" % [gs.mode, gs.mode_player, g.phase]
		if st != last:
			last = st
			await _frames(40)
			n += 1
			await _shot("%02d_%s_p%d" % [n, gs.mode, gs.mode_player + 1])
		if g.phase == Game.Phase.MAIN and gs.mode == "widget":
			break
		match gs.mode:
			"cover", "rolling", "yielding", "summary", "board", "bot_show":
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
			"widget":
				if g.phase == Game.Phase.DISCARD:
					gs._do(gs._discard(g.discarding_player(), [2, 2, 1, 1, 0]))
				elif g.phase == Game.Phase.STEAL:
					gs._do(g.steal(g.steal_candidates[0]))
		await _frames(1)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
