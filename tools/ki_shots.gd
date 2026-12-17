extends Node
## Screenshots für die Computergegner: Hauptmenü mit „Schnelles Spiel“, Lobby allein (Start füllt auf)
## und Lobby mit Computern verschiedener Stufen, einer davon wird gerade eingestellt.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/ki_shots.tscn -- --out=<ordner>
## Mit --saves: vorher zwei Spielstände anlegen (Menü mit „Fortsetzen“ und „Spiel laden“), nur Menübild.

const SaveSlots = preload("res://scripts/core/save_slots.gd")
var _saves := false

var _out := ""
var _main: Node
var _frame := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		_saves = _saves or a == "--saves"
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("ki_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _saves:
		SaveSlots.dir = "user://ki_shots_saves"
		DirAccess.make_dir_recursive_absolute(SaveSlots.dir)
		# Ein echter Spielstand (frisch aufgebaute Partie), damit „Fortsetzen“ erscheint.
		var Game = load("res://scripts/core/game.gd")
		var SaveGame = load("res://scripts/core/save_game.gd")
		var g = Game.new()
		g.setup(Game.load_config(), ["handelsliga", "bergvolk", "waldlaeufer"], 7)
		var seats := [{"people": "handelsliga", "bot": false, "name": "Spieler 1"},
			{"people": "bergvolk", "bot": true, "level": "hard", "name": ""},
			{"people": "waldlaeufer", "bot": true, "level": "easy", "name": ""}]
		SaveSlots.write(1, {"meta": SaveSlots.make_meta(g, seats), "state": SaveGame.to_dict(g),
			"seats": seats, "options": {"board": "standard"}, "extra": {}})
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	if _saves:
		_main.saves_dir = SaveSlots.dir
	add_child(_main)
	InputRouter._kinds[1] = "xbox"


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		40:
			_shot("menue_mit_spielstand" if _saves else "menue")
			if _saves:
				for sl in [1, 2]:
					SaveSlots.delete(sl)
				get_tree().quit()
				return
			InputRouter.pressed.emit(1, &"accept")
		70:
			# Ein Mensch tritt bei und ist bereit: Start füllt mit Computern auf.
			InputRouter.pressed.emit(1, &"accept")
			InputRouter.pressed.emit(1, &"accept")
		100:
			_shot("lobby_allein")
			# Computer 1: Schwer, Computer 2: Leicht, Computer 3 wird gerade eingestellt (Mittel).
			InputRouter.pressed.emit(1, &"x")
			InputRouter.pressed.emit(1, &"up")
			InputRouter.pressed.emit(1, &"x")
			InputRouter.pressed.emit(1, &"down")
			InputRouter.pressed.emit(1, &"x")
			InputRouter.pressed.emit(1, &"right")
		130:
			_shot("lobby_computer")
			InputRouter.pressed.emit(1, &"accept")
		160:
			_shot("lobby_bereit")
			get_tree().quit()


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d.png" % [name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("ki_shots: ", path)
