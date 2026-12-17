extends Node
## Screenshots von Hauptmenü, Tafel „Neues Spiel“, Lobby und Optionen mit nachgestellten Controllern
## verschiedener Art (Joy-Con, Xbox, PlayStation, Tastatur), zum Ansehen ohne echte Geräte.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/menu_shots.tscn -- --out=<ordner>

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
	var err := DirAccess.make_dir_recursive_absolute(_out)
	if err != OK:
		push_error("menu_shots: Ordner %s nicht anlegbar (%s)" % [_out, error_string(err)])
		get_tree().quit(1)
		return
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
			if not _shot("hauptmenue"):
				return
			InputRouter.pressed.emit(1, &"accept")  # Neues Spiel
		55:
			# Neues Spiel: 1 Controller, 2 Spieler (teilen sich den Xbox-Controller).
			InputRouter.pressed.emit(1, &"up")
			InputRouter.pressed.emit(1, &"right")
		75:
			if not _shot("neues_spiel"):
				return
			InputRouter.pressed.emit(1, &"down")
			InputRouter.pressed.emit(1, &"accept")  # Weiter -> Lobby (Xbox gleich mit 2 Plätzen)
		95:
			# Lobby: Xbox-Platz 1 bereit, Platz 2 wählt noch; Joy-Con tritt bei.
			InputRouter.pressed.emit(1, &"accept")
			InputRouter.pressed.emit(1, &"right")
			InputRouter.any_button.emit(0)
		120:
			if not _shot("lobby"):
				return
			# Völker-Infos: Joy-Con öffnet die Tafel und blättert zum Seefahrerbund.
			InputRouter.pressed.emit(0, &"y")
			InputRouter.pressed.emit(0, &"left")
			InputRouter.pressed.emit(0, &"left")
		140:
			if not _shot("lobby_voelker_infos"):
				return
			_main._show_menu()
		160:
			InputRouter.pressed.emit(1, &"up")
			InputRouter.pressed.emit(1, &"accept")  # Optionen
		185:
			if _shot("optionen"):
				get_tree().quit()


## Speichert einen Screenshot; bei Fehler Abbruch mit Status 1. Liefert, ob es geklappt hat.
func _shot(name: String) -> bool:
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d.png" % [name, img.get_width(), img.get_height()])
	var err := img.save_png(path)
	if err != OK:
		push_error("menu_shots: %s nicht gespeichert (%s)" % [path, error_string(err)])
		set_process(false)
		get_tree().quit(1)
		return false
	print("menu_shots: ", path)
	return true
