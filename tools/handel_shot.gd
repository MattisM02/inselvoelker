extends Node
## Bilder des Handelsfensters in beiden Spielmodi (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/handel_shot.tscn --audio-driver Dummy -- --out=../entwuerfe [--suffix=_x] [--scale=1.3] [--lang=en] [--only=archipel]

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

const SAVES := "user://handel_shot_saves"

var _out := "entwuerfe"
var _suffix := ""
var _only := ""
var _lang := "de"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--suffix="):
			_suffix = a.trim_prefix("--suffix=")
		elif a.begins_with("--scale="):
			UITheme.text_scale = float(a.trim_prefix("--scale="))
		elif a.begins_with("--lang="):
			_lang = a.trim_prefix("--lang=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	if _only != "archipel":
		await _classic()
	if _only != "klassisch":
		await _archipel()
	get_tree().quit()


func _new_main() -> void:
	# Nur der eigene Ordner dieses Werkzeugs: sonst fragt das Spiel nach vier Läufen, was überschrieben wird.
	for f in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(f))
	var scale := UITheme.text_scale
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = SAVES
	add_child(_main)
	await _frames(30)
	UITheme.text_scale = scale
	TranslationServer.set_locale(_lang)


func _classic() -> void:
	await _new_main()
	_main._start_game([{"device": InputRouter.KEYBOARD, "people": "handelsliga"}, {"device": -10, "people": "bergvolk", "bot": true, "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "level": "medium"}, {"device": -10, "people": "seefahrerbund", "bot": true, "level": "medium"}], {"start_roll": false, "intro": false})
	await _frames(20)
	var gs = _main._game
	gs.bot_delay = 99.0
	gs._bot_token += 1
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.active = 0
	g.turn_number = 5
	g.phase = Game.Phase.MAIN
	g.players[0].res = [5, 2, 4, 0, 1]
	for d in ["knight", "road_building", "invention", "monopoly", "vp"]:
		g.players[0].dev_cards.append({"type": d, "turn": 0})
	for i in [1, 2, 3]:
		g.players[i].res = [1, 0, 1, 2, 1] if i != 2 else [2, 1, 0, 0, 0]
	gs._clear_interaction()
	gs.revealed_for = 0
	gs._advance()
	await _frames(60)
	gs._on_main_choice("trade_menu")
	await _shot("klassisch_0_leer")
	await _press([&"right", &"right", &"right", &"up"])
	await _shot("klassisch_1_bank")
	await _press([&"rb", &"left", &"left", &"left", &"left", &"left", &"left", &"up"])
	await _shot("klassisch_2_angebot")
	var w = gs._widget
	var gv: Array = w.give()
	var wt: Array = w.want()
	w._answers[1] = {"give": gv, "want": wt, "reason": "braucht nichts davon", "counter": {}}
	w._answers[3] = {"give": gv, "want": wt, "reason": "gibt Getreide nicht her", "counter": {}}
	w._update()
	await _shot("klassisch_3_antworten")
	w._answers[3].counter = {"give": [1, 0, 1, 0, 0], "want": [0, 0, 0, 1, 0]}
	w._open_counter(-1)
	w._update()
	await _shot("klassisch_4_gegenvorschlag")
	_main.queue_free()
	await _frames(5)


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
	screen.bot_delay = 99.0
	var g = screen.game
	g.current = 0
	g.phase = g.Phase.MAIN
	g.players[0].stock = [5, 2, 4, 0, 1, 0, 0, 0, 0, 0]
	for i in [1, 2, 3]:
		g.players[i].stock = [1, 0, 1, 3, 1, 0, 0, 0, 0, 0]
	screen._refresh()
	screen.show_main()
	screen.trade.open()
	await _press([&"right", &"right", &"right", &"up"])
	await _shot("archipel_1_bank")
	g.players[0].stock = [5, 2, 4, 0, 1, 2, 0, 1, 0, 0]
	g.players[2].stock = [1, 0, 1, 3, 1, 0, 1, 0, 0, 2]
	screen._refresh()
	screen.trade._state = {"net": [-2, 0, 0, 0, 0, 0, 1, 0, 0, 0], "target": -1, "index": 16}
	screen.trade.open()
	await _shot("archipel_2_angebot")
	var w = screen.trade.panel
	w._answers[2] = {"give": w.give(), "want": w.want(), "reason": "will dafür nicht so viel hergeben", "counter": {}}
	w._update()
	await _shot("archipel_3_antworten")
	w._answers[2].counter = {"give": [2, 0, 1, 0, 0, 0, 0, 0, 0, 0], "want": [0, 0, 0, 0, 0, 0, 1, 0, 0, 0]}
	w._open_counter(-1)
	w._update()
	await _shot("archipel_4_gegenvorschlag")
	# Quelle des Bankkurses als Symbol (A-02): Dorf am Marktplatz, dann Handelsliga (Volk).
	screen.trade.close()
	var spot := -1
	for v in g.board.hexes[g.board.market_hex].vertices:
		if v >= 0 and g.village[v] < 0 and spot < 0:
			spot = v
	if spot >= 0:
		g.village[spot] = 0
	g.players[0].stock = [5, 2, 4, 0, 1, 0, 0, 0, 0, 0]
	screen._refresh()
	screen.show_main()
	screen.trade._state = {}
	screen.trade.open()
	await _shot("archipel_5_quelle_markt")
	screen.trade.close()
	if spot >= 0:
		g.village[spot] = -1
	g.current = 1
	g.players[1].stock = [5, 2, 4, 0, 1, 0, 0, 0, 0, 0]
	screen._refresh()
	screen.trade._state = {}
	screen.trade.open()
	await _shot("archipel_6_quelle_volk")
	screen.trade.close()
	g.current = 0
	# Fahrender Händler: Knopf mit Abzeichen, Fenster, ein Tausch verbraucht.
	g.players[0].stock = [5, 2, 4, 0, 1, 0, 0, 0, 0, 0]
	g.players[2].stock = [1, 0, 1, 3, 1, 0, 0, 0, 0, 0]
	g.merchant_left = 2
	screen._refresh()
	screen.show_main()
	screen._on_event("merchant", {"player": 0, "trades": 2})
	await _press([&"right"])
	await _shot("haendler_unterwegs", 60)
	await _shot("haendler_knopf", 260)
	screen.view.zoom_by(0.35 - screen.view.zoom())
	var at: Vector3 = screen.merchant._stall.position
	screen.view.set_focus(Vector3(at.x, 0, at.z))
	await _shot("haendler_nah", 120)
	screen.view.zoom_by(0.8 - screen.view.zoom())
	g.current = 1
	screen._refresh()
	screen._on_event("merchant", {"player": 1, "trades": 2})
	await _shot("haendler_beim_computer", 200)
	g.current = 0
	screen._refresh()
	await _frames(60)
	screen.trade._state = {}
	screen.trade.open()
	await _press([&"right", &"right", &"right", &"up"])
	await _shot("haendler_menue")
	await _press([&"accept"])
	await _shot("haendler_menue_2")
	# Mensch als Empfänger.
	screen.trade._offer = {"give": [2, 0, 0, 0, 0, 0, 0, 0, 0, 0], "want": [0, 0, 0, 1, 0, 0, 0, 0, 0, 0]}
	screen.trade.panel = null
	screen.hud.hide_window()
	screen.hud.show_offer(screen.vm.players[0], screen.vm.players[2], g.players[2].stock, screen.trade._offer.give, screen.trade._offer.want, true, "keyboard")
	await _shot("archipel_5_mensch_gefragt")
	_main.queue_free()


func _press(cmds: Array) -> void:
	for c in cmds:
		InputRouter.pressed.emit(InputRouter.KEYBOARD, c)
		await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String, wait := 40) -> void:
	# Die Anleitung erscheint im Archipel beim ersten Zug von selbst; sie soll nicht im Bild stehen.
	if _main._game.hud.has_method("hide_help"):
		_main._game.hud.hide_help()
	await _frames(wait)
	await RenderingServer.frame_post_draw
	var path := _out.path_join(shot_name + _suffix + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)
