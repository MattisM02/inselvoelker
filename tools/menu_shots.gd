extends Node
## Screenshots von Hauptmenü und Beitrittsansicht (Lobby) mit nachgestellten Controllern
## verschiedener Art (Joy-Con, Xbox, PlayStation, Tastatur), zum Ansehen ohne echte Geräte.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 res://tools/menu_shots.tscn -- --out=<ordner>

var _out := ""
var _main: Node
var _frame := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("menu_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	add_child(_main)
	# Nachgestellte Geräte: 0 = Joy-Con (R), 1 = Xbox, 2 = PlayStation; Tastatur ist -1.
	InputRouter._kinds[0] = "joycon_r"
	InputRouter._kinds[1] = "xbox"
	InputRouter._kinds[2] = "playstation"


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		40:
			_shot("menue")
			InputRouter.pressed.emit(1, &"accept")
		70:
			# Lobby: Joy-Con tritt bei und ist bereit, Xbox wählt noch, PlayStation tritt gerade bei.
			InputRouter.pressed.emit(0, &"y")
			InputRouter.pressed.emit(0, &"accept")
			InputRouter.pressed.emit(1, &"x")
			InputRouter.pressed.emit(1, &"right")
			InputRouter.any_button.emit(2)
		100:
			_shot("beitritt")
			get_tree().quit()


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d.png" % [name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("menu_shots: ", path)
