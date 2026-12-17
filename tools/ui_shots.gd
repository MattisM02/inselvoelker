extends Node
## Screenshots der Spiel-UI für Vorher/Nachher-Vergleiche: Hauptmenü, Optionen, Testpartie-Seite, Lobby,
## Spiel (Aktionsleiste), Pause, Handel (Rohstoffwahl), Abwerfen bei einer 7, Zugwechsel, Angebot, Sieg.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 res://tools/ui_shots.tscn --audio-driver Dummy --
##   --out=<ordner> [--prefix=ui_fertig_vorher] [--size=1280x720] [--lang=en]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _prefix := "ui"
var _size := Vector2i.ZERO
var _lang := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--prefix="):
			_prefix = v
		elif a.begins_with("--lang="):
			_lang = v
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("ui_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _size != Vector2i.ZERO:
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = _size
		get_window().content_scale_size = Vector2i.ZERO
	InputRouter._kinds[0] = "joycon_r"
	InputRouter._kinds[1] = "xbox"
	InputRouter._kinds[2] = "playstation"
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	add_child(_main)
	if _lang != "":
		preload("res://scripts/core/i18n.gd").apply(_lang)
	await _frames(45)
	await _shot("hauptmenue")
	# Optionen (dritter Eintrag), dann Testpartie-Seite (vierter), zurück auf „Spielen“.
	_press(&"down")
	_press(&"down")
	_press(&"accept")
	await _frames(30)
	await _shot("optionen")
	_press(&"back")
	await _frames(20)
	_press(&"down")
	_press(&"accept")
	await _frames(30)
	await _shot("testpartie")
	_press(&"back")
	await _frames(20)
	_press(&"down")
	await _frames(10)
	# Lobby: Joy-Con bereit, Xbox wählt, PlayStation tritt bei.
	InputRouter.pressed.emit(1, &"accept")
	await _frames(30)
	InputRouter.pressed.emit(0, &"y")
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(1, &"x")
	InputRouter.pressed.emit(1, &"right")
	InputRouter.any_button.emit(2)
	await _frames(30)
	await _shot("lobby")
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	await _frames(30)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(3)
	for i in 20000:
		await get_tree().process_frame
		var g = gs.game
		if g.turn_number >= 12 and g.active == 0 and g.phase == Game.Phase.MAIN and gs.mode == "widget" and gs._widget_bar:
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
	# Etwas Hand, damit Karten und Kosten sichtbar sind.
	for r in Res.COUNT:
		g.players[0].res[r] = maxi(g.players[0].res[r], 2)
	if g.dev_deck.size() > 2:
		g.players[0].dev_cards.append({"type": "guard", "turn": 0})
		g.players[0].dev_cards.append({"type": "victory_point", "turn": 0})
	gs._advance()
	await _frames(150)
	await _shot("spiel")
	# Ertrag: „+N“-Schilder an der Spielerspalte (yield_fx aus #41), von Hand angestoßen.
	var ys = gs.fx.yield_seq
	ys.scale = 1.0
	ys.start({"sum": 6, "dice": [2, 4], "player": 0})
	ys.set_gains([[0, 1, 0, 2, 0], [1, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 1, 0, 1]])
	for i in 600:
		await get_tree().process_frame
		if (ys._signs.size() >= 3 and ys._phase != "sum") or ys._phase == "table":
			break
	await _frames(40)
	await _shot("ertrag")
	ys.finish()
	await _frames(10)
	# QA2 S4: Würfelsumme mit Einsen („1 + 1 = 2“, nicht mehr „I + I“).
	ys.start({"sum": 2, "dice": [1, 1], "player": 0})
	ys.set_gains([[0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]])
	await _frames(45)
	await _shot("summe_eins")
	ys.finish()
	await _frames(10)
	# QA2 S2: „Seit deinem Zug“ mit Textzeile unter den Symbolen.
	gs._since_reset(0)
	var rec: Dictionary = gs._since[0]
	rec.acts = {1: {"city": 1, "road": 2}, 2: {"trade": 1, "stole_you": 1}, 3: {"settlement": 1, "dev_bought": 1}}
	rec.vp[1] = int(rec.vp[1]) - 1
	rec.vp[3] = int(rec.vp[3]) - 1
	gs.fx.bot_stage.show_summary(0, gs.since_rows(0), gs._kind_for(0))
	await _frames(20)
	await _shot("seit_deinem_zug")
	gs.fx.bot_stage.hide_summary()
	gs._since_reset(0)
	await _frames(10)
	# QA2 S5: „+1 SP“ auf der Tafel des Spielers (hier Spieler 2), mitten im Aufsteigen.
	gs.fx._cheer(1, 1)
	await _frames(25)
	await _shot("punkt")
	await _frames(150)
	# Kosten: Siedlung bezahlbar, Stadt und Karte nicht (fehlende Rohstoffe rot markiert), Stadt gewählt.
	var keep: Array = g.players[0].res.duplicate()
	g.players[0].res = [1, 1, 0, 1, 1]
	gs._advance()
	await _frames(10)
	_press(&"right")
	_press(&"right")
	await _frames(30)
	await _shot("kosten")
	g.players[0].res = keep
	gs._advance()
	await _frames(20)
	# Kartenbilder: Menü „Welche Karte?“ und Einblendung beim Ausspielen.
	g.players[0].dev_cards = [{"type": "guard", "turn": 0}, {"type": "road_building", "turn": 0},
		{"type": "discovery", "turn": 0}, {"type": "monopoly", "turn": 0}, {"type": "victory_point", "turn": 0}]
	gs._advance()
	await _frames(10)
	gs._play_dev_flow(0)
	await _frames(20)
	await _shot("karten_menue")
	_press(&"back")
	await _frames(10)
	gs.fx.showcase(0, "card", "Wächter", "Der Wächter vertreibt den Sturm.", "guard")
	await _frames(40)
	await _shot("karte_ausgespielt")
	await _frames(200)
	# Pausemenü.
	_press(&"start")
	await _frames(30)
	await _shot("pause")
	_press(&"start")
	await _frames(20)
	# Handel mit Spieler: Partner wählen, dann Rohstoffe geben.
	gs._on_main_choice("trade")
	await _frames(5)
	_press(&"accept")
	await _frames(5)
	_press(&"right")
	_press(&"accept")
	_press(&"right")
	_press(&"accept")
	await _frames(20)
	await _shot("handel")
	_press(&"back")
	_press(&"back")
	_press(&"back")
	await _frames(5)
	# Abwerfen bei einer 7.
	for r in Res.COUNT:
		g.players[0].res[r] = 3
	g.discard_queue = [0]
	g.discard_needed = {0: 7}
	g.return_phase = Game.Phase.MAIN
	g.phase = Game.Phase.DISCARD
	gs.revealed_for = 0
	gs._advance()
	await _frames(5)
	_press(&"accept")
	_press(&"up")
	_press(&"up")
	_press(&"right")
	_press(&"up")
	await _frames(20)
	await _shot("abwurf")
	# Überblendungen: Zugwechsel, Handelsangebot, Sieg (nur Anzeige). Abwurf-Leiste vorher schließen.
	gs._clear_interaction()
	var p0 = g.players[0]
	var p1 = g.players[1]
	gs.hud.show_overlay("%s ist am Zug" % p1.display_name(), "", "", p1.color(), p1.people_id)
	gs.hud.overlay_keys(gs._kind_for(), "A: weiter")
	await _frames(30)
	await _shot("zugwechsel")
	# Angebot an p1: bezahlbar (Annehmen frei), Maus über Ablehnen; dann nicht bezahlbar.
	var keep1: Array = p1.res.duplicate()
	p1.res = [0, 1, 2, 3, 1]
	gs.hud.show_offer(p0, p1, [1, 1, 0, 0, 0], [0, 0, 0, 2, 0], true, "keyboard")
	await _frames(36)
	await _shot("angebot_gleiten")
	await _frames(80)
	await _shot("angebot")
	var back_btn: Control = gs.hud._offer_buttons[&"back"]
	gs.hud.offer_hover(back_btn.get_global_rect().get_center())
	await _frames(10)
	await _shot("angebot_maus")
	p1.res = [0, 1, 2, 1, 0]
	gs.hud.show_offer(p0, p1, [0, 0, 0, 0, 2], [0, 0, 1, 2, 1], false, "xbox")
	await _frames(90)
	await _shot("angebot_knapp")
	p1.res = keep1
	gs.hud.show_victory(g, 0, "")
	gs.hud.overlay_keys(gs._kind_for(), "A: zurück zur Auswahl")
	await _frames(30)
	await _shot("sieg")
	get_tree().quit()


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
	print("ui_shots: ", path)
