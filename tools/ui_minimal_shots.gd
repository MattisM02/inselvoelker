extends Node
## Vorher/Nachher-Bilder einzelner Oberflächen für entwuerfe/ui_minimal/, ohne eine Partie zu spielen. Meldet
## dabei Text, der über Rahmen oder Nachbarn ragt (tools/text_fit.gd).
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy --screen 1 res://tools/ui_minimal_shots.tscn --
##   --out=<ordner> --tag=nachher [--size=1280x720] [--lang=en] [--text=1.3] [--kurz | --archipel]

const ShotSize = preload("res://tools/shot_size.gd")
const TextFit = preload("res://tools/text_fit.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const Game = preload("res://scripts/core/game.gd")

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	if not _args.has("out") or DisplayServer.get_name() == "headless":
		push_error("ui_minimal_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_args.out)
	_run.call_deferred()


func _run() -> void:
	ShotSize.apply(get_window(), ShotSize.wanted())
	I18n.apply(_args.get("lang", "de"))
	UITheme.text_scale = float(_args.get("text", "1.0"))
	TextFit.german_check = _args.get("lang", "de") == "en"
	var pm = load("res://scripts/ui/pause_menu.gd").new()
	add_child(pm)
	var pm_cfg := Game.load_config("res://data/balance.json", "")
	pm.cfg = pm_cfg
	pm.show_rules()
	await _shot("pause_regeln", pm)
	# Optionen: eine Zeile mit Wert, eine mit der längsten Erklärung, die Tastenbelegung.
	pm.settings_path = ""
	pm.show_options()
	for row in ["music", "hold_to_show", "yield_table", "quality"]:
		pm._widget._index = pm._widget.rows.find(row)
		pm._widget._render()
		await _shot("optionen_" + row, pm)
	pm._widget.show_keys()
	pm._widget._index = pm._widget.rows.find("key_x")
	pm._widget._render()
	await _shot("optionen_tasten", pm)
	pm.queue_free()
	# Neues Spiel: Plätze allein, geteilt, voll, dann Archipel auf der Zeile „Modus“.
	var ng = load("res://scripts/ui/new_game_setup.gd").new()
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.theme = UITheme.make_theme()
	add_child(mid)
	mid.add_child(ng)
	ng.setup(1)
	for v in [[1, 1], [2, 3], [4, 4], [1, 4]]:
		ng.values.controllers = v[0]
		ng.values.players = v[1]
		ng._render()
		await _shot("neues_spiel_%d_%d" % v, mid)
	ng._index = 0
	ng.handle(&"right")
	await _shot("neues_spiel_archipel", mid)
	ng.queue_free()
	# Entwicklungskarten: spielbar, dann eine neue und der Siegpunkt („ausspielen“ blass).
	var cards = load("res://scripts/ui/dev_cards_view.gd").new()
	mid.add_child(cards)
	cards.kind = "keyboard"
	cards.setup([{"type": "guard", "turn": 2}, {"type": "monopoly", "turn": 5}, {"type": "victory_point", "turn": 1}], 5, ["guard"])
	for id in ["spielbar", "neu", "siegpunkt"]:
		await _shot("karte_" + id, mid)
		cards.handle(&"right")
	cards.queue_free()
	# „Seit deinem Zug“: drei Rohstoffe geändert, zwei nicht.
	var g := Game.new()
	g.setup(pm_cfg, ["bergvolk", "waldlaeufer", "seefahrerbund"], 7)
	g.players[0].res = [2, 2, 2, 2, 2]
	var rec = load("res://scripts/game/recap.gd").new()
	rec.begin(g, 0, true)
	g.last_roll = [3, 5]
	g.players[0].res = [3, 2, 4, 2, 1]
	rec.note("produced", {"gains": [[1, 0, 2, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]}, g)
	rec.note("stolen", {"player": 2, "victim": 0, "count": 1, "cards": [4]}, g)
	rec.note("built", {"player": 1, "kind": "road", "edge": 0}, g)
	var board = load("res://scripts/ui/recap_board.gd").new()
	mid.add_child(board)
	board.setup(g, rec.board(g), func(p): return g.players[p].display_name())
	await _shot("seit_deinem_zug", mid)
	mid.queue_free()
	if _args.has("kurz"):
		get_tree().quit()
		return
	# Archipel: dieselbe Seite, geöffnet aus einer echten Partie.
	var a = load("res://scripts/archipel/a_screen.gd").new()
	add_child(a)
	a.start([{"device": -1, "people": "bergvolk"}, {"bot": 1, "people": "waldlaeufer"}], {}, 5)
	a.open_pause(-1)
	a.pause_menu.show_rules()
	await _shot("pause_regeln_archipel", a.pause_menu)
	a.close_pause()
	a.hud.base.hide_dice_call()
	a.mode = "main"
	a._on_pressed(InputRouter.KEYBOARD, &"info")
	await _shot("hilfe_archipel", a.hud)
	a._on_pressed(InputRouter.KEYBOARD, &"info")
	# Aktionsleiste im Hauptzug, mit wenig im Lager und auf verschiedenen Kacheln.
	a.game.players[0].stock[0] = 3
	a.game.players[0].stock[1] = 2
	a.game.round_no = 5
	a.show_main()
	for id in ["road", "village", "monument", "end"]:
		a.bar.select(id)
		await _shot("leiste_archipel_" + id, a.hud)
	if _args.has("archipel"):
		get_tree().quit()
		return
	a.queue_free()
	var d = load("res://scripts/dorf/d_screen.gd").new()
	d.settings = {"bot_speed": "normal"}
	add_child(d)
	d.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Spieler 1"}], {"test": true}, 7)
	for i in 150:
		await get_tree().process_frame  # Die Bilder der Bauleiste entstehen nach und nach.
	d.open_pause(-1)
	d.pause_menu.show_rules()
	await _shot("pause_regeln_aufbau", d.pause_menu)
	get_tree().quit()


func _shot(name_: String, root: Node) -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var file := "%s_%s.png" % [name_, _args.get("tag", "nachher")]
	get_viewport().get_texture().get_image().save_png(str(_args.out).path_join(file))
	print("BILD ", file, "  Textfehler: ", TextFit.check(root))
