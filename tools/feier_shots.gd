extends Node
## Bildfolgen der Inszenierungen: Hauptmenü mit Insel, Kameraflug in die Partie und Siegfeier.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy res://tools/feier_shots.tscn --
##   --out=<ordner> [--size=1920x1080] [--only=menu,flug,sieg]

const KB := -1

var _out := ""
var _size := Vector2i(1280, 720)
var _only: Array = ["menu", "flug", "sieg"]
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			_size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a.begins_with("--only="):
			_only = Array(a.get_slice("=", 1).split(","))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("feier_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.game_seed = 11
	add_child(_main)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = _size
	await _wait(0.8)
	if "menu" in _only:
		await _shot("menu_1_haupt")
		InputRouter.pressed.emit(KB, &"accept")
		await _wait(0.6)
		await _shot("menu_2_neues_spiel")
		InputRouter.pressed.emit(KB, &"back")
		InputRouter.pressed.emit(KB, &"up")
		InputRouter.pressed.emit(KB, &"accept")
		await _wait(0.2)
		await _shot("menu_3_uebergang")
		await _wait(0.6)
		await _shot("menu_4_optionen")
		_main._show_menu()
		await _wait(0.6)
	print("feier_shots fertig: ", _out)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%dx%d.png" % [n, _size.x, _size.y]))
