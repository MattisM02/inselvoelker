extends Node
## Bilder für „Klein“ und „Sehr klein“ (klassisch): die Menüzeile „Neues Spiel“ mit allen fünf Brettgrößen und
## je ein Spielbild der beiden neuen Bretter. Aufruf (mit Fenster, Dell):
##   godot --path . --audio-driver Dummy --screen 1 res://tools/klein_shots.tscn -- --out=<ordner> [--size=1920x1080]

const TextFit = preload("res://tools/text_fit.gd")

var _out := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("klein_shots_saves")
	add_child(_main)
	var size: Vector2i = load("res://tools/shot_size.gd").wanted()
	load("res://tools/shot_size.gd").apply(get_window(), size)
	await _frames(45)
	var menu = _main.get("_menu_layer").get_child(0)
	menu._on_main_choice("new")
	await _frames(30)
	var t = menu._widget
	while t.current_row() != "board":
		t.handle(&"up")
	# Reihenfolge der Menüzeile: Sehr klein, Klein, Normal, Groß, Sehr groß (von Normal aus herum).
	for k in 3:
		t.handle(&"left")
	for i in 5:
		await _frames(8)
		await _shot("zeile_%d_%s" % [i, str(t.values.board)])
		t.handle(&"right")
	# Je ein Spielbild: Testpartie auf dem Brett, dann schnell vorspulen.
	for preset in ["sehr_klein", "klein"]:
		_main.start_test_game(-1, {"mode": "bots", "opponents": 2, "people": "", "board": preset, "speed": "very_fast"})
		await _frames(60)
		InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
		InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
		await _frames(240)
		await _shot("brett_" + preset)
		_main._show_menu()
		await _frames(30)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d.png" % [name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("klein_shots: ", path)
