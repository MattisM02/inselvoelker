extends Node
## Bilder der Randfälle beim Bauen: Aktionsleiste ohne Figuren und eingebaut (ausgegraut mit Grund), Ertragstafel
## bei knapper Bank, Kartenansicht mit gesperrtem Wegebau.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/rand_bauen_shots.tscn --
##   --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("rand_bauen_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	load("res://scripts/ui/main_menu.gd").force_dev = true
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 8 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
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
	var pl = g.players[0]
	# 1) Keine Figuren mehr, volle Hand: alle drei Bauknöpfe ausgegraut mit „alle gebaut“.
	pl.res = [3, 3, 3, 3, 4]
	var keep := [pl.roads_left, pl.settlements_left, pl.cities_left]
	pl.roads_left = 0
	pl.settlements_left = 0
	pl.cities_left = 0
	gs._advance()
	await _frames(60)
	await _shot("figuren_aus")
	# Grund der gewählten Kachel im Schild: Straße ansteuern.
	_press(&"left")
	await _frames(20)
	await _shot("figuren_aus_strasse")
	# 2) Kartenansicht: Wegebau ohne Straßen ausgegraut, mit Grund.
	pl.dev_cards = [{"type": "road_building", "turn": 0}, {"type": "guard", "turn": 0}]
	pl.dev_played_this_turn = false
	gs._play_dev_flow(0)
	await _frames(20)
	_press(&"right")
	await _frames(30)
	await _shot("wegebau_gesperrt")
	_press(&"back")
	await _frames(20)
	pl.roads_left = keep[0]
	pl.settlements_left = keep[1]
	pl.cities_left = keep[2]
	gs._advance()
	await _frames(20)
	# 3) Ertragstafel bei knapper Bank: Spieler 1 bekommt den Rest, Spieler 2 hätte 2 bekommen.
	var ys = gs.fx.yield_seq
	ys.scale = 1.0
	ys.table_mode = "storm"  # Standard: Tafel nur bei Sturm – und jetzt auch, wenn einem Menschen Karten entgehen
	ys.start({"sum": 6, "dice": [2, 4], "player": 0})
	ys.set_gains([[0, 0, 0, 1, 0], [0, 1, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]],
		[[0, 0, 0, 1, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]])
	for i in 900:
		await get_tree().process_frame
		if ys._phase == "table":
			break
	await _frames(8)
	await _shot("engpass_rest")
	ys.finish()
	await _frames(10)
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
	var path := _out.path_join("rand_bauen_%s.png" % name)
	img.save_png(path)
	print("rand_bauen_shots: ", path)
