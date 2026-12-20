extends Node
## Ganze Spielansicht beider Spiele mit vier Spielern und festen Vorräten: Vergleichsbilder für die Lesbarkeit vom
## Sofa aus (Rohstoffzahlen neben den Tafeln, kleinste Schriften). Im Archipel im echten Ablauf: würfeln, dann
## Handel und Werkbank öffnen; gibt aus, ob die Aufforderung „Würfeln“ dabei noch zu sehen ist.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/sofa_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--size=1280x720] [--scale=1.3]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const I18n = preload("res://scripts/core/i18n.gd")

const SAVES := "user://sofa_shots_saves"
const RES := [[3, 0, 2, 1, 0], [0, 4, 0, 2, 1], [12, 0, 1, 0, 3], [0, 0, 0, 5, 2]]
const STOCK := [[5, 2, 4, 0, 1, 2, 0, 1, 0, 0], [1, 0, 11, 3, 0, 0, 1, 0, 0, 2], [0, 3, 0, 2, 6, 0, 0, 2, 0, 0], [2, 0, 0, 0, 1, 0, 0, 0, 3, 0]]

var _out := ""
var _size := Vector2i.ZERO
var _scale := 1.0
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			_size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--scale="):
			_scale = float(a.trim_prefix("--scale="))
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("sofa_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	seed(7)
	await _classic()
	await _archipel()
	get_tree().quit()


func _new_main() -> void:
	if _main != null:
		_main.queue_free()
		await _frames(10)
	DirAccess.make_dir_recursive_absolute(SAVES)
	for f in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(f))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = SAVES
	add_child(_main)
	_apply_size()
	await _frames(30)
	UITheme.text_scale = _scale
	if _lang != "":
		I18n.apply(_lang)


func _classic() -> void:
	await _new_main()
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 6 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
			break
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g)
					gs._advance()
				else:
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	for i in gs.game.players.size():
		gs.game.players[i].res = RES[i].duplicate()
	gs._advance()
	await _frames(120)
	await _shot("klassik")
	print("sofa_shots: klassik Würfeln sichtbar=", gs.hud._dice_call.visible)
	# Protokoll mit einem vollen Ertrag (alle vier bekommen etwas): Bildzeile, nie „…“.
	gs.hud.clear_log()
	gs.hud.add_log("%s würfelt 5 + 3 = 8." % gs._name(0), 0, 6)
	var got: Array = []
	var parts: Array = []
	var gains := [[1, 0, 2, 0, 0], [0, 1, 0, 0, 0], [2, 0, 0, 1, 0], [0, 0, 1, 0, 1]]
	for i in gains.size():
		got.append({"player": i, "amounts": gains[i]})
		parts.append("%s: %s" % [gs._name(i), gs.Res.describe(gains[i])])
	gs.hud.add_log("Ertrag: " + "; ".join(parts), -1, 6, "", {"head": "Ertrag: ", "gains": got})
	gs.hud.add_log("%s tauscht 3 Wolle gegen 1 Holz." % gs._name(1), 1, 6)
	await _frames(30)
	await _shot("klassik_protokoll")
	_press(&"lt")
	await _frames(60)
	await _shot("klassik_handel")
	print("sofa_shots: klassik_handel Würfeln sichtbar=", gs.hud._dice_call.visible, " mode=", gs.mode)


func _archipel() -> void:
	await _new_main()
	var seats := [{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"}]
	for p in ["handelsliga", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(240)
	var screen = _main._game
	if screen.hud.help_open():
		screen.hud.hide_help()
	screen.bot_delay = 0.0
	# Echter Ablauf: bis zum eigenen Zug in Runde 3, dann würfeln, bis die Aktionsleiste da ist.
	var guard := 0
	while guard < 6000:
		guard += 1
		await get_tree().process_frame
		var mine: bool = not screen.is_bot(screen.game.current)
		if mine and screen.mode == "main":
			if screen.game.round_no >= 3:
				break
			screen._do_action("end")
		elif mine and screen.mode == "list":
			_press(&"back")
		elif mine and ["roll", "yield", "pick", "arrive", "slot"].has(screen.mode) and guard % 20 == 0:
			_press(&"accept")
	screen.bot_delay = 99.0
	print("sofa_shots: archipel Runde=", screen.game.round_no, " mode=", screen.mode)
	for i in screen.game.players.size():
		screen.game.players[i].stock = STOCK[i].duplicate()
	screen._refresh()
	await _frames(120)
	await _shot("archipel")
	print("sofa_shots: archipel Würfeln sichtbar=", screen.hud.base._dice_call.visible)
	var base = screen.hud.base
	base.clear_log()
	var rows: Array = []
	for i in 4:
		rows.append({"player": i, "amounts": [[2, 0, 1, 0, 0, 0, 0, 0, 0, 0], [0, 2, 0, 0, 0, 0, 0, 0, 0, 0], [1, 0, 0, 0, 1, 0, 0, 0, 0, 0], [0, 0, 0, 3, 0, 0, 0, 0, 0, 0]][i]})
	base.add_log("Ertrag: …", -1, 9, "yield", {"head": "Ertrag: ", "gains": rows})
	base.add_log("Wartet im Hafen: …", -1, 9, "yield", {"head": "Wartet im Hafen: ", "gains": [{"player": 3, "amounts": [0, 2, 0, 0, 0, 0, 0, 1, 0, 0]}]})
	base.add_log(I18n.fill("%s entdeckt den Handelshafen der Hauptinsel (%s).", [screen.shown_name(2), "2:1"]), 2, 9)
	await _frames(30)
	await _shot("archipel_protokoll")
	# Extremfall: vier Spieler bekommen je vier verschiedene Güter; niemand darf wegfallen.
	base.clear_log()
	rows = []
	for i in 4:
		rows.append({"player": i, "amounts": [[2, 1, 1, 3, 0, 0, 0, 0, 0, 0], [0, 2, 1, 1, 4, 0, 0, 0, 0, 0], [1, 0, 2, 0, 1, 1, 0, 0, 0, 0], [0, 12, 0, 3, 1, 0, 0, 2, 0, 0]][i]})
	base.add_log("Ertrag: …", -1, 9, "yield", {"head": "Ertrag: ", "gains": rows})
	await _frames(30)
	await _shot("archipel_protokoll_extrem")
	rows = []
	for i in 4:
		rows.append({"player": i, "amounts": [3, 12, 2, 4, 1, 2, 1, 3, 1, 2]})
	base.clear_log()
	base.add_log("Ertrag: …", -1, 9, "yield", {"head": "Ertrag: ", "gains": rows})
	await _frames(30)
	await _shot("archipel_protokoll_extrem2")
	screen._do_action("trade")
	await _frames(60)
	await _shot("archipel_handel")
	print("sofa_shots: archipel_handel Würfeln sichtbar=", screen.hud.base._dice_call.visible, " mode=", screen.mode)
	_press(&"back")
	await _frames(30)
	screen._do_action("craft")
	await _frames(90)
	await _shot("archipel_werkbank")
	print("sofa_shots: archipel_werkbank Würfeln sichtbar=", screen.hud.base._dice_call.visible, " mode=", screen.mode)


func _apply_size() -> void:
	if _size == Vector2i.ZERO:
		return
	var w := get_window()
	w.mode = Window.MODE_WINDOWED
	w.borderless = true
	w.max_size = Vector2i.ZERO
	w.size = _size
	w.position = Vector2i.ZERO


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%dx%d_%d%s.png" % [shot_name, img.get_width(), img.get_height(), roundi(_scale * 100), "_" + _lang if _lang != "" else ""])
	img.save_png(path)
	print("sofa_shots: ", path)
