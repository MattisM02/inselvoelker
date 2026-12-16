extends Node
## Screenshots der Testpartie (nicht headless): Einstellungsseite, Lobby mit Computergegnern und
## eine laufende Testpartie während eines Bot-Zugs.
## Aufruf: godot --path . res://tools/testpartie_shots.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := "user://"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	await _frames(30)
	_press(&"up")
	_press(&"accept")
	await _frames(30)
	_shot("testpartie_menue.png")
	_press(&"back")
	_press(&"up")
	_press(&"up")
	_press(&"up")
	_press(&"accept")  # Spielen
	await _frames(20)
	_press(&"accept")
	_press(&"accept")
	_press(&"x")
	_press(&"x")
	await _frames(30)
	var lobby = _main.get("_lobby_layer").get_child(0)
	lobby.auto_cancelled = true
	lobby._refresh()
	await _frames(10)
	_shot("testpartie_lobby.png")
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 2, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.05
	gs.roll_seconds = 0.05
	var me := Bot.new(3)
	# Ein paar Runden spielen, dann während eines Bot-Zugs nach dem Würfeln anhalten.
	for i in 6000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 14 and gs.mode == "bot" and g.phase == Game.Phase.MAIN:
			break
		match gs.mode:
			"board", "rolling":
				_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	gs.bot_delay = 100.0
	gs._schedule_bot()
	await _frames(40)
	_shot("testpartie.png")
	get_tree().quit()


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(name)
	img.save_png(path)
	print("Screenshot: ", path)
