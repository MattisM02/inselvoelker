extends Node
## Screenshots der Handels-Randfälle: Angebot wartet (Anbieter kann zurückziehen), nach dem Zurückziehen,
## Verschenken abgelehnt. Aufruf (mit Fenster):
##   godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 res://tools/handel_rand_shots.tscn -- --out=<ordner> [--lang=en]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--lang="):
			_lang = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("handel_rand_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	InputRouter._kinds[1] = "xbox"
	_run.call_deferred()


func _run() -> void:
	seed(7)
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	get_window().size = Vector2i(1280, 720)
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
		var g0 = gs.game
		if g0.turn_number >= 4 and g0.active == 0 and g0.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g0)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g0)
				gs._advance()
	var g = gs.game
	# Platz 1 wird ein Mensch am eigenen Controller (Xbox), der nicht antwortet.
	gs.seats[1]["bot"] = false
	gs.seats[1]["device"] = 1
	g.players[0].res = [2, 1, 0, 0, 0]
	g.players[1].res = [0, 0, 1, 2, 1]
	gs._clear_interaction()
	g.propose_trade(1, [1, 1, 0, 0, 0], [0, 0, 0, 1, 0])
	gs._advance()
	await _frames(90)
	await _shot("angebot_wartet")
	# Anbieter (Tastatur) zieht mit B zurück.
	_press(&"back")
	await _frames(40)
	await _shot("nach_rueckzug")
	# Handelsfenster: nur geben, nichts wünschen (vorher das Abdeckbild des Anbieters bestätigen).
	if gs.mode == "cover":
		_press(&"accept")
		await _frames(20)
	gs._on_main_choice("trade")
	await _frames(20)
	var tp = gs._widget
	tp.net = [-1, 0, 0, 0, 0]
	tp._update()
	await _frames(20)
	await _shot("verschenken")
	get_tree().quit(0)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("handel_%s%s_%dx%d.png" % [name, "_" + _lang if _lang != "" else "", img.get_width(), img.get_height()])
	img.save_png(path)
	print("handel_rand_shots: ", path)
