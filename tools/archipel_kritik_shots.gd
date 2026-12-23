extends Node
## Archipel-Kritik (Nachtschicht 23.12.): die Stellen, die die anderen Bild-Werkzeuge nicht zeigen. Eigener Zug mit
## vollem Lager: Leiste mit einer Kachel mit vier Kosten, Bauplatzwahl mit zwei verschiedenen Plätzen, Erklärung (I),
## Handel. Braucht ein Fenster:
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/archipel_kritik_shots.tscn -- --out=entwuerfe/x [--size=1920x1080]

const ShotSize = preload("res://tools/shot_size.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const PictureTile = preload("res://scripts/archipel/a_picture_tile.gd")

var _out := "entwuerfe/archipel_kritik"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("archipel_kritik_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	await _to_main(screen)
	# Volles Lager, damit fast alles bezahlbar ist; eine Ware fehlt, damit Rot zu sehen ist.
	screen.game.players[0].stock = [6, 6, 6, 6, 6, 2, 0, 1, 1, 1]
	screen._refresh()
	screen.show_main()
	await _frames(20)
	var four := ""
	for it in screen.bar.items:
		if PictureTile.cost_marks(it).size() > PictureTile.COST_ROW:
			four = str(it.id)
	print("Kachel mit vier Kosten: ", four)
	if four != "":
		screen.bar.select(four)
	await _frames(10)
	await _shot("01_leiste_vier_kosten")
	# Bauplatzwahl: erste Kachel (Werkstatt) wählen, dann einen zweiten Platz.
	screen.bar.select(str(screen.bar.items[0].id))
	_press(&"accept")
	await _frames(90)
	print("Modus: ", screen.mode)
	await _shot("02_bauplatz_a")
	_press(&"right")
	await _frames(40)
	await _shot("03_bauplatz_b")
	for i in 3:
		if screen.mode != "main":
			_press(&"back")
			await _frames(30)
	# Erklärung mit I.
	InputRouter.last_key = KEY_I
	_press(&"info")
	await _frames(30)
	await _shot("04_erklaerung")
	_press(&"info")
	await _frames(10)
	print("Fertig: ", _out)
	get_tree().quit()


func _to_main(screen) -> void:
	screen.bot_delay = 0.0
	for i in 6000:
		if not screen.is_bot(screen.game.current):
			if screen.mode == "main":
				break
			if ["roll", "pick", "yield", "summary"].has(screen.mode):
				_press(&"accept")
			elif screen.mode == "list":
				_press(&"back")
		await get_tree().process_frame
	screen.bot_delay = 1.0


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		for i in 3:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s.png" % shot_name)
	img.save_png(path)
	print("Bild: ", path)
