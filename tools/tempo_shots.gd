extends Node
## Bilder der Zeile „Spielgeschwindigkeit“ (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/tempo_shots.tscn --audio-driver Dummy -- --out=<ordner> [--lang=en]

const I18n = preload("res://scripts/core/i18n.gd")

var _out := "entwuerfe/tempo"
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://tempo_shots_saves"
	add_child(_main)
	if _lang != "":
		I18n.apply(_lang)
	await _frames(60)
	var menu = _main.get("_menu_layer").get_child(0)
	menu._index = menu._items.find_custom(func(it): return it.id == "options")
	_press(&"accept")
	await _row(menu._widget)
	await _shot("optionen")
	_press(&"back")
	_main._plan = {"mode": "local", "controllers": 1, "players": 1, "device": InputRouter.KEYBOARD}
	_main._show_lobby()
	await _frames(40)
	await _shot("lobby")
	for mode in ["klassisch", "archipel"]:
		var seats := [{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Anna"}]
		for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
			seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
		_main._start_game(seats, {"mode": "archipel", "test": true} if mode == "archipel" else {"test": true, "intro": false})
		await _frames(120)
		var gs = _main._game
		gs.open_pause(InputRouter.KEYBOARD)
		gs.pause_menu._widget.select("options")
		_press(&"accept")
		await _row(gs.pause_menu._widget)
		await _shot("pause_" + mode)
		gs.close_pause()
	get_tree().quit()


## Auf die Zeile gehen und eine Stufe schneller stellen.
func _row(o) -> void:
	await _frames(4)
	while o.current_row() != "bot_speed":
		_press(&"down")
	_press(&"right")
	await _frames(20)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(n + (("_" + _lang) if _lang != "" else "") + ".png"))
	print(n)
