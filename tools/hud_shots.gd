extends Node
## Screenshots des Spiel-HUDs (Paket „hud“, Mattis 18.12.): Aufbau mit Hinweisband, Spielzug mit leerer Hand
## (gestrichelte Kartenplätze), Meldung, Ereignis-Bänder (Sturm, Längster Handelsweg), Volksfähigkeit,
## Sturm-Tafel bei der 7.
## Aufruf (mit Fenster): godot --path . --resolution 1280x720 res://tools/hud_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--prefix=hud] [--size=1280x720]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _out := ""
var _prefix := "hud"
var _size := Vector2i.ZERO
var _main: Node
var _lang := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("hud_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_apply_size()
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	_apply_size()
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	var setup_shot := false
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if not setup_shot and g.phase == Game.Phase.SETUP_SETTLEMENT and g.active == 0 and gs.mode == "board":
			await _frames(40)
			await _shot("aufbau_hinweis")
			setup_shot = true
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
	var g = gs.game
	g.players[0].dev_cards.clear()
	gs._advance()
	await _frames(90)
	await _shot("spiel_leere_hand")
	g.players[0].dev_cards.append({"type": "guard", "turn": 0})
	gs._advance()
	await _frames(20)
	await _shot("spiel_eine_karte")
	gs.hud.toast("Nichts zum Zurücknehmen.")
	await _frames(40)
	await _shot("meldung")
	gs.hud.toast("✗ Stadt geht gerade nicht: alle Siedlungen sind schon Städte")
	await _frames(40)
	await _shot("meldung_fehler")
	gs.hud.cue("Versetze den Sturm.", 0)
	await _frames(40)
	await _shot("hinweis_sturm")
	gs.fx._show_banner("Sturm! Eine 7", "Niemand muss abwerfen.", Color("#5d7396"), 0.24, 1.5, "sturm")
	await _frames(10)
	await _shot("banner_sturm_einflug")
	await _frames(30)
	await _shot("banner_sturm")
	await _frames(90)
	gs.fx._on_event("longest_road", {"player": 1, "length": 6})
	await _frames(40)
	await _shot("banner_handelsweg")
	await _frames(150)
	gs.fx.showcase(0, "ability", str(g.players[0].ability().get("name", "")), "", str(g.players[0].ability().get("id", "")))
	# Nach Zeit statt nach Bildern: Bei schneller Anzeige wartet die Einblendung sonst noch hinter der vorigen.
	for i in 600:
		if gs.fx.showcase_title() != "" and gs.fx._show_t > 0.8:
			break
		await get_tree().process_frame
	await _shot("faehigkeit")
	await _frames(150)
	g.players[1].res = [3, 2, 1, 2, 1]
	g.players[2].res = [2, 3, 2, 2, 2]
	gs.fx.stage.show_storm_table({1: 4, 2: 5}, "keyboard", -1.0)
	await _frames(40)
	await _shot("sturm_tafel")
	gs.fx.stage.hide_table()
	# Auswahlliste in der Partie (Fähigkeit nutzen oder Stufe kaufen).
	gs._ability_flow(0)
	await _frames(40)
	await _shot("faehigkeit_menue")
	# Karte „Fund“: ein Rohstoff gewählt, einer in der Bank knapp.
	g.bank[4] = 1
	gs._on_dev_chosen("discovery")
	gs._widget.restore([1, 0, 0, 0, 0], 0)
	await _frames(40)
	await _shot("fund")
	# Fähigkeit „Markttag“: abgeben, dann nehmen (ein Rohstoff in der Bank leer).
	g.bank[4] = 0
	var people: Dictionary = g.players[0].people
	for q in g.players:
		if str(q.ability().get("id", "")) == "market_day":
			g.players[0].people = q.people
	gs._use_ability_flow(0)
	await _frames(40)
	await _shot("markttag_geben")
	gs._on_market_give(2)
	await _frames(40)
	await _shot("markttag_nehmen")
	g.players[0].people = people
	get_tree().quit()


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


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s_%dx%d.png" % [_prefix, name, img.get_width(), img.get_height()])
	img.save_png(path)
	print("hud_shots: ", path)
