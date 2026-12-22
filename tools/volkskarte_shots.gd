extends Node
## Bilder der Volkskarte (braucht ein Fenster):
##   godot --path . --audio-driver Dummy --screen 1 res://tools/volkskarte_shots.tscn -- --out=<ordner> [--lang=en] [--text=130]
## tafel.png: alle vier Völker klassisch (oben) und im Archipel (unten), 1920×1080.
## spiel_klassisch.png / spiel_archipel.png: echte Spielansicht mit offener Karte, 1920×1080.

const I18n = preload("res://scripts/core/i18n.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const VolkCard = preload("res://scripts/ui/volk_card.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")

const PEOPLE: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _out := "entwuerfe/volkskarte"
var _lang := ""
var _text := 1.0
var _only := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
		elif a.begins_with("--text="):
			_text = float(a.trim_prefix("--text=")) / 100.0
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1920, 1080)
	_run.call_deferred()


static func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _run() -> void:
	I18n.setup()
	I18n.apply(_lang if _lang != "" else "de")
	if _only in ["", "tafel"]:
		await _sheet()
	if _only in ["", "klassisch"]:
		await _classic()
	if _only in ["", "archipel"]:
		await _archipel()
	if _only in ["", "lobby"]:
		await _lobby(false)
		await _lobby(true)
	print("FERTIG")
	get_tree().quit()


func _sheet() -> void:
	UITheme.text_scale = 1.0
	var bal := _json("res://data/balance.json")
	var arc := _json("res://data/archipel.json")
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.draw.connect(func(): UITheme.draw_table(root, root.size))
	add_child(root)
	var title := Label.new()
	title.text = "Volkskarte – Entwurf (oben klassisch, unten Archipel)"
	title.add_theme_font_override("font", UITheme.font_title())
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.GOLD)
	title.position = Vector2(24, 8)
	root.add_child(title)
	var f := 0.595
	var x := 24.0
	var tallest := 0.0
	var cards: Array = []
	for id in PEOPLE:
		var p := Game.people_for(bal, id, 4)
		var c := VolkCard.new()
		c.content = VolkCard.classic(p, bal, id, 2 if id == "bergvolk" else -1)
		c.scale = Vector2(f, f)
		c.position = Vector2(x, 52)
		root.add_child(c)
		cards.append(c)
		x += c.size.x * f + 14.0
		tallest = maxf(tallest, c.size.y * f)
	x = 24.0
	for id in PEOPLE:
		var c := VolkCard.new()
		c.content = VolkCard.archipel(bal.peoples[id], arc.peoples[id], arc.rules, arc.monuments[id], id, 1 if id == "waldlaeufer" else 0)
		c.scale = Vector2(f, f)
		c.position = Vector2(x, 52 + tallest + 16.0)
		root.add_child(c)
		x += c.size.x * f + 14.0
	await _shot("tafel")
	root.queue_free()
	await get_tree().process_frame


func _classic() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://volkskarte_shots_%d" % Time.get_ticks_usec()
	add_child(main)
	await _frames(30)
	UITheme.text_scale = _text
	main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	var gs = null
	for i in 600:
		await get_tree().process_frame
		gs = main.get("_game")
		if gs != null and gs.get("game") != null:
			break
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
					InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
					InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
			"offer":
				InputRouter.pressed.emit(InputRouter.KEYBOARD, &"back")
				InputRouter.released.emit(InputRouter.KEYBOARD, &"back")
			"widget":
				me.step(g)
				gs._advance()
	await _frames(60)
	var g = gs.game
	var pl = g.players[0]
	var bal := _json("res://data/balance.json")
	InputRouter.pressed.emit(InputRouter.KEYBOARD, &"volk")
	await _shot("spiel_klassisch")
	main.queue_free()
	await _frames(10)


func _archipel() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 7
	main.settings_path = ""
	main.saves_dir = "user://volkskarte_shots_%d" % Time.get_ticks_usec()
	add_child(main)
	await _frames(30)
	UITheme.text_scale = _text
	var seats := [{"device": InputRouter.KEYBOARD, "people": "seefahrerbund", "bot": false, "name": "Mattis"}]
	for p in ["bergvolk", "waldlaeufer", "handelsliga"]:
		seats.append({"device": -10, "people": p, "bot": true, "name": "", "level": "medium"})
	main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _wait(1.0)
	var s = main._game
	var g = s.game
	g.roll_with(2, 3)
	s.view.set_dice(2, 3)
	s.hud.base.hide_dice_call()
	s._token += 1
	s.show_main()
	await _wait(2.5)
	var bal := _json("res://data/balance.json")
	var id := str(g.players[0].people)
	s._on_pressed(InputRouter.KEYBOARD, &"volk")
	await _shot("spiel_archipel")
	main.queue_free()
	await _frames(10)


func _lobby(arch: bool) -> void:
	UITheme.text_scale = _text
	var bg := Control.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.draw.connect(func(): UITheme.draw_table(bg, bg.size))
	add_child(bg)
	var lobby = load("res://scripts/ui/lobby.gd").new()
	add_child(lobby)
	await _frames(3)
	if arch:
		lobby.set("archipel", true)
	for d in [0, 1, 2]:
		lobby.handle_pressed(d, &"accept")
	lobby.handle_pressed(1, &"accept")
	lobby.handle_pressed(0, &"volk")
	lobby.handle_pressed(2, &"y")
	lobby.handle_pressed(2, &"right")
	await _frames(10)
	await _shot("lobby_archipel" if arch else "lobby_klassisch")
	lobby.queue_free()
	bg.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(shot_name: String) -> void:
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1920, 1080)
	await _frames(10)
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
