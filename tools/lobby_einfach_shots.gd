extends Node
## Bilder der Lobby: leer, ein Spieler, zwei an einem Controller mit Computer.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/lobby_einfach_shots.tscn -- --out=<ordner>
var _out := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	await _f(30)
	_main._show_lobby()
	await _f(30)
	await _shot("1_leer")
	InputRouter.pressed.emit(0, &"accept")
	await _f(10)
	await _shot("2_ein_spieler")
	InputRouter.pressed.emit(0, &"rb")
	InputRouter.pressed.emit(0, &"x")
	await _f(20)
	await _shot("3_zwei_an_einem_controller_und_computer")
	InputRouter.pressed.emit(-1, &"slot:3:bot")
	await _f(20)
	await _shot("4_maus_computer_dazu")
	get_tree().quit(0)


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(n + ".png"))
