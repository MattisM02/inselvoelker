extends Node
## Screenshots: Lobby mit drei Spielern an einem Controller (K-02/K-03): Start, ⯆ zum zweiten Platz, freier Platz.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/lobby_seat_shots.tscn -- --out=<ordner>

var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("lobby_seat_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	get_window().size = Vector2i(1280, 720)
	var main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	add_child(main)
	await _frames(20)
	main._show_lobby()
	await _frames(20)
	var lobby = main.get("_lobby_layer").get_child(0)
	lobby.apply_plan(1, 3, InputRouter.KEYBOARD)
	await _frames(40)
	await _shot("01_start")
	for step in [["down", "02_platz2"], ["down", "03_platz3"], ["down", "04_freier_platz"]]:
		InputRouter.pressed.emit(InputRouter.KEYBOARD, StringName(step[0]))
		InputRouter.released.emit(InputRouter.KEYBOARD, StringName(step[0]))
		await _frames(40)
		await _shot(step[1])
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
