extends Node
## Screenshots der Testpartie (nicht headless): Einstellungsseite, Lobby mit Computergegnern und
## eine laufende Testpartie während eines Bot-Zugs; dazu „Zu zweit an einem Controller“ (Tafel, Lobby mit
## zwei Menschen an einem Gerät, Abdeckbild, Angebot an den zweiten Menschen).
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
	var me := Bot.new(3)
	# Ein paar Runden spielen, dann während eines Bot-Zugs nach dem Würfeln anhalten.
	for i in 6000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 14 and gs.mode == "bot" and g.phase == Game.Phase.MAIN:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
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
	await _duo_shots()
	get_tree().quit()


func _duo_shots() -> void:
	_main._show_menu()
	await _frames(30)
	_press(&"up")
	_press(&"accept")
	await _frames(30)
	_shot("zu_zweit_menue.png")
	_press(&"back")
	await _frames(5)
	_press(&"down")  # von „Zu zweit“ nach „Spielen“
	_press(&"accept")
	await _frames(20)
	_press(&"accept")  # beitreten
	_press(&"accept")  # bereit
	_press(&"up")      # zweiter Mensch am selben Gerät
	_press(&"right")
	_press(&"accept")
	_press(&"x")
	await _frames(30)
	var lobby = _main.get("_lobby_layer").get_child(0)
	lobby.auto_cancelled = true
	lobby._refresh()
	await _frames(10)
	_shot("zu_zweit_lobby.png")
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "duo", "opponents": 2, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.05
	var me := Bot.new(5)
	var cover_done := false
	for i in 8000:
		await get_tree().process_frame
		var g = gs.game
		match gs.mode:
			"cover":
				if not cover_done and not g.is_setup():
					cover_done = true
					await _frames(20)
					_shot("zu_zweit_abdeckbild.png")
				_press(&"accept")
			"board", "rolling":
				_press(&"accept")
			"offer":
				await _frames(20)
				_shot("zu_zweit_angebot.png")
				return
			"widget":
				if cover_done and g.phase == Game.Phase.MAIN and g.active in [0, 1]:
					var other := 1 - int(g.active)
					var give := [0, 0, 0, 0, 0]
					var want := [0, 0, 0, 0, 0]
					for r in 5:
						if g.players[g.active].res[r] > 0 and give.max() == 0:
							give[r] = 1
					for r in 5:
						if g.players[other].res[r] > 0 and give[r] == 0 and want.max() == 0:
							want[r] = 1
					if give.max() > 0 and want.max() > 0:
						gs._do(g.propose_trade(other, give, want))
						continue
				me.step(g)
				gs._advance()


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
