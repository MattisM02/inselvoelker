extends Node
## Archipel-Feinschliff: eine ganze Partie gegen Computer mit 2, 3 oder 4 Spielern, Bilder an festen Stellen
## (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/archipel_nacht_shots.tscn -- --out=entwuerfe/x --players=3 [--lang=en]

## Echte 1080er Bilder: nach „--“ zusätzlich --size=1920x1080 (siehe tools/shot_size.gd).
const ShotSize = preload("res://tools/shot_size.gd")

const AGame = preload("res://scripts/archipel/a_game.gd")

const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _out := "entwuerfe/archipel_nacht"
var _players := 4
var _seed := 7
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--players="):
			_players = clampi(int(a.trim_prefix("--players=")), 2, 4)
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	# Eigener, neuer Speicherordner je Lauf (user:// teilen sich alle Worker; volle Plätze halten sonst an).
	_main.saves_dir = OS.get_user_data_dir().path_join("archipel_nacht_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": PEOPLE[0], "bot": false, "name": "Mattis"}]
	for i in range(1, _players):
		seats.append({"device": -10, "people": PEOPLE[i], "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	await _shot("01_start")
	# Erster eigener Zug: würfeln, Ertrag, dann beenden; das Zugband des nächsten Spielers festhalten.
	await _to_main(screen)
	await _frames(30)
	await _shot("02_ertrag")
	screen._do_action("end")
	for f in [6, 14, 30]:
		await _frames(f)
		await _shot("03_zugwechsel_%02d" % f)
	await _play_rounds(screen, 8)
	await _to_main(screen)
	await _frames(40)
	await _shot("04_runde_8")
	screen._do_action("trade")
	await _frames(20)
	await _shot("05_handel")
	_press(&"right")
	await _frames(6)
	_press(&"accept")
	await _frames(10)
	await _shot("06_handel_karte")
	for i in 4:
		_press(&"back")
		await _frames(8)
	await _play_rounds(screen, 16)
	await _to_main(screen)
	await _frames(40)
	await _shot("07_runde_16")
	_press(&"lb")
	_press(&"lb")
	await _frames(60)
	await _shot("08_runde_16_nah")
	_press(&"rb")
	_press(&"rb")
	_press(&"rb")
	_press(&"rb")
	await _frames(60)
	await _shot("09_runde_16_weit")
	await _play_end(screen)
	await _frames(20)
	await _shot("10_ende")
	print("Fertig: ", _out)
	get_tree().quit()


## Bis der Mensch im Hauptmodus seines Zugs ist (würfeln, Sturm, Ertrag bestätigen).
func _to_main(screen) -> void:
	screen.bot_delay = 0.0
	for i in 6000:
		if screen.game.phase == AGame.Phase.GAME_OVER:
			return
		if not screen.is_bot(screen.game.current):
			if screen.mode == "main":
				break
			if ["roll", "pick", "yield"].has(screen.mode):
				_press(&"accept")
			elif screen.mode == "list":
				_press(&"back")
		await get_tree().process_frame
	screen.bot_delay = 1.0


func _play_rounds(screen, rounds: int) -> void:
	screen.bot_delay = 0.0
	var guard := 0
	while screen.game.round_no < rounds and screen.game.phase != AGame.Phase.GAME_OVER and guard < 8000:
		guard += 1
		_human_step(screen, true)
		await get_tree().process_frame
	screen.bot_delay = 1.0


func _play_end(screen) -> void:
	var guard := 0
	while screen.game.phase != AGame.Phase.GAME_OVER and guard < 12000:
		guard += 1
		var top := 0
		for pl in screen.game.players:
			top = maxi(top, int(pl.monument))
		screen.bot_delay = 0.02 if top >= 2 else 0.0
		_human_step(screen, true)
		await get_tree().process_frame


func _human_step(screen, end_turn: bool) -> void:
	if screen.is_bot(screen.game.current):
		return
	if screen.mode == "main" and end_turn:
		screen._do_action("end")
	elif screen.mode == "list":
		_press(&"back")
	elif ["roll", "yield", "pick"].has(screen.mode):
		_press(&"accept")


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
	var path := _out.path_join("%dp_%s.png" % [_players, shot_name])
	img.save_png(path)
	print("Bild: ", path)
