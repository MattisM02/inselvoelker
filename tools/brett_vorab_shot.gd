extends Node
## Aufnahme (mit Fenster): Tafel „Neues Spiel“ mit der Zeile Brett (Normal / Groß / Sehr groß), die Tafel
## „Online hosten“ (Modus, Brett, Weiter) und die Lobby, die die gewählte Größe nur noch anzeigt.
## Aufruf: godot --path . --resolution 1920x1080 --audio-driver Dummy --screen 1 res://tools/brett_vorab_shot.tscn -- --out=<ordner>

var _out := "user://brett_vorab_shot"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(30)
	var menu = main.get("_menu_layer").get_child(0)
	menu._show_new()
	await _frames(20)
	var t = menu._widget
	_press(&"up")
	_press(&"right")
	await _frames(20)
	await _shot("neues_spiel_brett_gross")
	_press(&"up")
	_press(&"up")
	_press(&"up")
	_press(&"right")
	_press(&"down")
	_press(&"down")
	_press(&"down")
	await _frames(20)
	await _shot("neues_spiel_archipel")
	_press(&"up")
	_press(&"up")
	_press(&"up")
	_press(&"left")
	menu._show_host()
	await _frames(20)
	_press(&"up")
	await _frames(20)
	await _shot("online_hosten")
	menu._show_new()
	await _frames(10)
	t = menu._widget
	t.values.board = "gross"
	t._index = t.rows.find("start")
	_press(&"accept")
	await _frames(60)
	_press(&"accept")
	await _frames(30)
	await _shot("lobby_zeigt_brett")
	print("BRETT_VORAB_SHOT fertig: ", _out)
	Audio.quit_game(0)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
