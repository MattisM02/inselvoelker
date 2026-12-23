extends Node
## Bilder bei ungewöhnlichen Bildgrößen (21:9, 32:9, 4:3, 16:10, 4K, kleinstes Fenster): Hauptmenü, Lobby,
## klassische Partie (Aktionsleiste, Handel) und Archipel. Das Fenster wird zur Laufzeit umgestellt, wie beim
## Wechsel zwischen Fenster und Vollbild oder auf einen anderen Monitor.
##   godot --path . --audio-driver Dummy --screen 1 res://tools/aufloesung_shots.tscn -- --out=<ordner> [--prefix=nachher]
##     [--sizes=2560x1080,1024x768] [--ui=125]

const Game = preload("res://scripts/core/game.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const ShotSize = preload("res://tools/shot_size.gd")
const TextFit = preload("res://tools/text_fit.gd")
const KB := -1

const SIZES: Array[Vector2i] = [Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(2560, 1080), Vector2i(3440, 1440),
	Vector2i(5120, 1440), Vector2i(3840, 2160), Vector2i(1280, 800), Vector2i(1920, 1200), Vector2i(1024, 768),
	Vector2i(960, 540)]

var _out := ""
var _prefix := "shot"
var _sizes: Array[Vector2i] = SIZES
var _ui := 0
var _fit: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--ui="):
			_ui = int(v)
		elif a.begins_with("--sizes="):
			_sizes = []
			for s in v.split(","):
				_sizes.append(Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1))))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("aufloesung_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	# Hauptmenü und Lobby im echten Spiel.
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://aufloesung_shots_saves"
	add_child(main)
	await _frames(40)
	_scale()
	await _each("hauptmenue")
	var menu = main.get("_menu_layer").get_child(0)
	menu._on_main_choice("new")
	await _frames(10)
	var panel = menu._widget
	panel._index = panel.rows.find("start")
	_press(&"accept")
	await _frames(30)
	for d in [0, 1, KB]:
		InputRouter.pressed.emit(d, &"accept")
		InputRouter.released.emit(d, &"accept")
		await _frames(4)
	await _each("lobby")
	main.queue_free()
	await _frames(4)
	# Klassische Partie mitten im Zug: Aktionsleiste, dann Handel.
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"}, {"device": 2, "people": "seefahrerbund"}], {"start_roll": false}, 5)
	await _frames(4)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 3
	g.phase = Game.Phase.MAIN
	g.players[0].res = [3, 2, 1, 0, 4]
	gs.revealed_for = 0
	gs._advance()
	await _frames(20)
	await _each("spiel")
	gs._player_trade_flow(0)
	await _each("handel")
	gs.queue_free()
	await _frames(4)
	# Archipel mit drei Computern.
	main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://aufloesung_shots_saves"
	add_child(main)
	await _frames(30)
	_scale()
	main._start_game([
		{"device": KB, "people": "handelsliga", "bot": false, "name": "Spieler 1"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"}],
		{"mode": "archipel", "speed": "normal"})
	await _frames(120)
	await _each("archipel")
	# Gewürfelt: die Archipel-Leiste mit Bildkacheln (bei UI 110/125 % gemeinsam verkleinert).
	_press(&"accept")
	await _frames(400)
	await _each("archipel_leiste")
	var rep := FileAccess.open(_out.path_join("%s_textfit.txt" % _prefix), FileAccess.WRITE)
	rep.store_string("\n".join(_fit) + "\n")
	print("aufloesung_shots: fertig")
	get_tree().quit(0)


func _scale() -> void:
	if _ui > 0:
		get_tree().root.content_scale_factor = _ui / 100.0


## Dieselbe Lage in jeder Größe aufnehmen (Fenster live umgestellt).
func _each(name: String) -> void:
	for sz in _sizes:
		ShotSize.apply(get_window(), sz)
		await _frames(25)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := _out.path_join("%s_%s_%dx%d.png" % [_prefix, name, img.get_width(), img.get_height()])
		img.save_png(path)
		print("aufloesung_shots: ", path)
		for f in TextFit.check(get_tree().root):
			_fit.append("%s %dx%d | %s" % [name, sz.x, sz.y, f])


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
