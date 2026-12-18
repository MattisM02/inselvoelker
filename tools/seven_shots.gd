extends Node
## Screenshots: Protokoll bei einer 7 (wer wie viele Karten abwirft, wer verschont bleibt und warum).
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 res://tools/seven_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--lang=en]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--lang="):
			_lang = v
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("seven_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	# Eigener, leerer Speicherordner: sonst fragt der Start bei 4 belegten Plätzen, welcher weg soll.
	_main.saves_dir = OS.get_user_data_dir().path_join("seven_shots_saves")
	_clear_dir(_main.saves_dir)
	add_child(_main)
	get_window().size = Vector2i(1920, 1080)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 5 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget":
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover", "yielding", "start_wait", "summary", "bot_show":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	var g = gs.game
	gs._clear_interaction()
	# Handkarten so legen, dass jeder Fall vorkommt: abwerfen, genau 7, Volksschwelle.
	var hands := [9, 7, 8, 9]
	for p in g.players.size():
		for r in Res.COUNT:
			g.bank[r] += g.players[p].res[r]
			g.players[p].res[r] = 0
		for k in hands[p]:
			g.players[p].res[k % Res.COUNT] += 1
			g.bank[k % Res.COUNT] -= 1
	g.phase = Game.Phase.ROLL
	g.roll(7)
	await _frames(90)
	await _shot("protokoll")
	gs.hud.open_history(gs._kind_for())
	await _frames(30)
	await _shot("verlauf")
	_clear_dir(_main.saves_dir)
	get_tree().quit(0)


func _clear_dir(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for f in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(f))


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("sieben_%s_%s.png" % [_lang if _lang != "" else "de", name])
	img.save_png(path)
	print("seven_shots: ", path)
