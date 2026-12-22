extends Node
## Screenshots der klassischen Aktionsleiste und der Spielertafeln in immer derselben Lage (fester Spielstand, von
## Computern vorgespielt): zum Vergleichen vor und nach einer Änderung. Je Lage der Volksfähigkeit ein Bild.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/klassik_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--size=2560x1440] [--lang=en] [--text=130] [--people=handelsliga] [--only=bereit,gesperrt,laedt,stufe]
##   [--stufen=2,1,3,1] (Stufe der Volksfähigkeit je Platz). „stufe“: wie bereit, dazu die Auswahl Nutzen / Stufe kaufen.

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const I18n = preload("res://scripts/core/i18n.gd")

var _arg := {"out": "", "size": "1280x720", "lang": "", "text": "100", "people": "handelsliga", "only": "bereit,gesperrt,laedt", "stufen": ""}
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and _arg.has(kv[0]):
			_arg[kv[0]] = kv[1]
	if _arg.out == "" or DisplayServer.get_name() == "headless":
		push_error("klassik_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_arg.out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("klassik_shots_saves")
	add_child(_main)
	var w := get_window()
	var wh: PackedStringArray = _arg.size.split("x")
	w.mode = Window.MODE_WINDOWED
	w.borderless = true
	w.size = Vector2i(int(wh[0]), int(wh[1]))
	UITheme.text_scale = float(_arg.text) / 100.0
	if _arg.lang != "":
		I18n.apply(_arg.lang)
	var peoples: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	peoples.erase(_arg.people)
	peoples.push_front(_arg.people)
	var g := _play(peoples)
	var seats: Array = []
	for i in 4:
		seats.append({"device": InputRouter.KEYBOARD if i == 0 else -1, "people": peoples[i], "bot": i > 0, "name": "Spieler 1" if i == 0 else ""})
	for state in _arg.only.split(","):
		var cd: int = g.ability_cooldown(0)
		g.players[0].res.assign([0, 0, 0, 0, 0] if state == "gesperrt" else [2, 1, 1, 2, 1])
		g.players[0].ability_used_this_turn = false
		g.players[0].ability_charge = 1 if state == "laedt" else cd
		if _arg.stufen != "":
			var lv: PackedStringArray = _arg.stufen.split(",")
			for i in mini(4, lv.size()):
				g.players[i].ability_bought = int(lv[i]) - 1
			cd = g.ability_cooldown(0)
			g.players[0].ability_charge = 1 if state == "laedt" else cd
		if state == "stufe":
			g.players[0].res.assign([2, 2, 2, 2, 2])
		for i in [1, 2, 3]:
			g.players[i].ability_charge = [0, g.ability_cooldown(i), 2, g.ability_cooldown(i) - 1][i]
		_main._start_loaded(seats, {"state": SaveGame.to_dict(g).duplicate(true), "options": {"board": "", "open_res": true}, "extra": {}}, 0)
		await _wait(60)
		for k in 8:
			if _main.get("_game").mode == "widget":
				break
			InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
			InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
			await _wait(30)
		await _wait(240)
		if state == "stufe":
			_main.get("_game")._on_main_choice("ability")
			await _wait(60)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_arg.out, state])
		print("Bild ", state)
	get_tree().quit()


## Dieselbe Partie bei jedem Lauf: Computer spielen bis zum eigenen Zug nach dem Würfeln ab Zug 24.
func _play(peoples: Array) -> Game:
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json"), peoples, 7)
	var bot := Bot.new(7, Bot.load_weights())
	for i in 20000:
		if g.turn_number >= 24 and g.active == 0 and g.phase == Game.Phase.MAIN:
			break
		bot.step(g)
	return g


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame
