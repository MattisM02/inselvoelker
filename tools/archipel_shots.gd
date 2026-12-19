extends Node
## Screenshots des Testmodus Archipel (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/archipel_shots.tscn --audio-driver Dummy -- --out=../entwuerfe/archipel_1812 [--lang=en]
## Startet das echte Spiel (Hauptmenü, Neues Spiel, Lobby) und lässt Computer eine Weile spielen.

const I18n = preload("res://scripts/core/i18n.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")

var _out := "entwuerfe/archipel_1812"
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
	DirAccess.make_dir_recursive_absolute(_out)
	# Ohne Bildbremse: die Computer spielen sonst nur einen Schritt je Bildschirm-Takt.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://archipel_shots_saves"
	add_child(_main)
	if _lang != "":
		I18n.apply(_lang)
	await _frames(40)
	# Neues Spiel: Modus-Zeile auf Archipel stellen.
	var menu = _main._menu_layer.get_child(0)
	menu._on_main_choice("new")
	await _frames(10)
	for cmd in [&"down", &"right"]:
		_press(cmd)
		await _frames(4)
	await _shot("01_neues_spiel")
	var panel = menu._widget
	panel._index = panel.ROWS.find("start")
	_press(&"accept")
	await _frames(30)
	await _shot("02_lobby")
	# Partie direkt starten: ein Mensch (Tastatur) und drei Computer.
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(60)
	var screen = _main._game
	await _shot("03_start")
	# Würfeln, bis es Ertrag gibt (eine Sieben verlangt erst die Sturm-Auswahl).
	_press(&"accept")
	for i in 600:
		if screen.mode == "pick":
			await _frames(20)
			await _shot("04b_sturm")
			_press(&"accept")
		if screen.mode == "yield" or screen.mode == "main":
			break
		await get_tree().process_frame
	await _frames(25)
	await _shot("04_ertrag")
	await _frames(5)
	# Verlauf (V) und Pausemenü, wie im klassischen Spiel.
	screen.toggle_history(InputRouter.KEYBOARD)
	await _frames(25)
	await _shot("17_verlauf")
	screen.close_history()
	screen.open_pause(InputRouter.KEYBOARD)
	await _frames(25)
	await _shot("18_pause")
	screen.close_pause()
	await _frames(5)
	# Bauen: Bauliste, Feldwahl, Feld-Ansicht mit Bauplätzen, Werkstatt-Wahl.
	if screen.mode == "main":
		screen.bar.select("prod")
		await _frames(5)
		await _shot("07_knopfleiste")
		_press(&"accept")
		await _frames(50)
		await _shot("09_feldwahl")
		_press(&"accept")
		await _frames(70)
		await _shot("10_feld_ansicht")
		_press(&"accept")
		await _frames(40)
	# Zugwechsel zu einem Computer: Farbband quer übers Bild.
	for i in 3:
		if screen.mode != "main":
			_press(&"back")
			await _frames(12)
	if screen.mode == "main":
		screen._do_action("end")
		await _frames(25)
		await _shot("11_zugwechsel")
	# Computer spielen einige Runden; der Mensch würfelt und beendet nur.
	await _play_rounds(screen, 12)
	await _frames(30)
	await _shot("05_runde_12")
	# Tafel „Seit deinem Zug“ (dieselbe wie im klassischen Spiel) mit dem, was seit dem letzten Zugende geschah.
	for p in screen._since:
		var data: Dictionary = screen._since[p].board(screen.game)
		if not data.is_empty():
			screen.hud.base.show_summary(data, "keyboard", AHud.good_icon)
			await _frames(60)
			await _shot("19_seit_deinem_zug")
			screen.hud.base.hide_summary()
			await _frames(5)
		break
	_press(&"lb")
	_press(&"lb")
	_press(&"lb")
	await _frames(60)
	await _shot("06_nah")
	# Handel zeigen, dann die Computer zu Ende spielen lassen: Siegfeier und Siegtafel.
	for i in 3000:
		if screen.mode == "main" and not screen.is_bot(screen.game.current):
			break
		if not screen.is_bot(screen.game.current) and ["roll", "pick", "yield"].has(screen.mode):
			_press(&"accept")
		await get_tree().process_frame
	if screen.mode == "main":
		screen._do_action("trade")
		await _frames(10)
		await _shot("13_handel")
		_press(&"back")
	screen.bot_delay = 0.0
	var guard := 0
	while screen.game.phase != AGame.Phase.GAME_OVER and guard < 20000:
		guard += 1
		var top := 0
		for pl in screen.game.players:
			top = maxi(top, int(pl.monument))
		screen.bot_delay = 0.02 if top >= 2 else 0.0
		if not screen.is_bot(screen.game.current) and ["roll", "pick", "yield", "main"].has(screen.mode):
			if screen.mode == "main":
				screen._do_action("end")
			else:
				_press(&"accept")
		elif screen.mode == "list":
			_press(&"back")
		await get_tree().process_frame
	await _frames(20)
	await _shot("14_monumente")
	await _wait_mode(screen, "over", 600)
	await _frames(120)
	await _shot("15_siegfeier")
	# A öffnet die Siegtafel sofort (sonst nach der Feier von selbst).
	_press(&"accept")
	await _frames(90)
	await _shot("16_siegtafel")
	print("Fertig: ", _out)
	get_tree().quit()


func _play_rounds(screen, rounds: int) -> void:
	screen.bot_delay = 0.0
	var guard := 0
	while screen.game.round_no < rounds and screen.game.phase != AGame.Phase.GAME_OVER and guard < 4000:
		guard += 1
		if not screen.is_bot(screen.game.current):
			if screen.mode == "main":
				screen._do_action("end")
			elif screen.mode == "list":
				_press(&"back")
			elif ["roll", "yield", "pick"].has(screen.mode):
				_press(&"accept")
		await get_tree().process_frame
	screen.bot_delay = 1.0


func _wait_mode(screen, mode: String, max_frames: int) -> void:
	for i in max_frames:
		if screen.mode == mode:
			return
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("archipel_%s%s.png" % [shot_name, "" if _lang == "" else "_" + _lang])
	img.save_png(path)
	print("Bild: ", path)
