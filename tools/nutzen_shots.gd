extends Node
## Bilder für die Frage „Wofür ist dieses Gut?“ im Archipel (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 res://tools/nutzen_shots.tscn --screen 1 --audio-driver Dummy -- --out=ordner
##     [--stages] (statt Runden: alle drei Stufen, dazu bezahlbar und das Aufleuchten der Kacheln)
##     [--people=bergvolk,…] [--players=4] [--rounds=1,6,12,20] [--text=130] [--lang=en] [--extra]
## Je Volk eine echte Partie: Ein Computer spielt den Platz des Menschen; in den genannten Runden hält sie in seinem
## Zug an. --extra: dazu Werkbank und Anleitung.

const I18n = preload("res://scripts/core/i18n.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const PEOPLES: Array = ["bergvolk", "waldlaeufer", "handelsliga", "seefahrerbund"]

var _arg := {"out": "entwuerfe/nutzen", "people": ",".join(PEOPLES), "players": "4", "rounds": "1,6,12,20", "text": "100", "lang": ""}
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(_arg.out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	for people in str(_arg.people).split(","):
		_main = load("res://scenes/main.tscn").instantiate()
		_main.game_seed = 7
		_main.settings_path = ""
		_main.saves_dir = "user://nutzen_shots_saves"
		add_child(_main)
		if _arg.lang != "":
			I18n.apply(_arg.lang)
		UITheme.text_scale = float(_arg.text) / 100.0
		await _frames(20)
		await _play(people)
		_main.queue_free()
		await _frames(5)
	print("Fertig: ", _arg.out)
	get_tree().quit()


func _play(people: String) -> void:
	var seats: Array = [{"device": InputRouter.KEYBOARD, "people": people, "bot": false, "name": "Mattis"}]
	for other in PEOPLES:
		if other != people and seats.size() < int(_arg.players):
			seats.append({"device": -10, "people": other, "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "test": true})
	await _frames(40)
	var s = _main._game
	if _arg.has("stages"):
		await _stages(s, people)
		return
	for r in str(_arg.rounds).split(","):
		await _to_round(s, int(r))
		if s.game.phase == AGame.Phase.GAME_OVER:
			return
		await _wait(2.5)
		await _shot("%s_r%02d" % [people, int(r)])
		if _arg.has("extra"):
			if not s.game.workshops_of(0).is_empty():
				s.open_workbench()
				await _wait(0.4)
				await _shot("%s_r%02d_werkbank" % [people, int(r)])
				s.workbench.close()
			if int(r) == int(str(_arg.rounds).split(",")[0]):
				_press(&"info")
				await _wait(0.4)
				await _shot("%s_anleitung" % people)
				_press(&"accept")


## Alle Stufen mit halbem Vorrat, dann die letzte bezahlbar: Dabei leuchten die neu bezahlbaren Kacheln auf.
func _stages(s, people: String) -> void:
	await _to_round(s, 3)
	await _wait(1.0)
	var pl: Dictionary = s.game.players[0]
	for stage in 3:
		pl.monument = stage
		var cost: Array = s.game.monument_cost(0)
		for i in AGame.GOODS:
			pl.stock[i] = cost[i] if i % 2 == 0 else int(cost[i]) / 2
		s.show_main()
		await _wait(1.6)
		await _shot("%s_stufe%d" % [people, stage + 1])
	s.game.merchant_left = 2
	s._on_event("merchant", {"player": 0, "trades": 2})
	await _wait(0.6)
	await _shot("%s_haendler" % people)
	# Handelsfenster mit dem Angebot des Händlers (Pergament), danach wieder zu.
	s._do_action("trade")
	await _wait(0.6)
	await _shot("%s_haendler_handel" % people)
	_press(&"back")
	await _wait(0.4)
	s.hud._drop_trader()
	s.hud.base.cue("%s: Versetze den Sturm auf ein anderes Feld." % s.player_name(0), 0)
	s.hud.base.banner("Sturm! Eine 7", "", s.Fx.STORM_CLOTH, "sturm", -1, 3.0, 0.24)
	await _wait(0.7)
	await _shot("%s_sturm" % people)
	s.hud.base.banner(tr(s.game.monument_name(0)), s.player_name(0), s.color_of(0), "", 0)
	await _wait(0.7)
	await _shot("%s_monument" % people)
	s.hud.base.hide_cue()
	s.hud.base._banner.stop()
	s.hud.base.show_turn(1, 3.0)
	await _wait(0.7)
	await _shot("%s_zug" % people)
	s.hud.base.hide_turn()
	s.game.merchant_left = 0
	pl.monument = 0
	pl.stock = AGame.empty()
	s.show_main()
	pl.stock = s.game.monument_cost(0)
	pl.stock[0] = 4
	pl.stock[1] = 4
	s.show_main()
	await _wait(0.5)
	await _shot("%s_bezahlbar" % people)


## Spielt bis zum eigenen Zug (Platz 0) der Runde; eigene Züge davor macht der Computer.
func _to_round(s, r: int) -> void:
	s.bot_delay = 0.0
	for guard in 60000:
		if s.game.phase == AGame.Phase.GAME_OVER:
			return
		if s.game.current == 0:
			match s.mode:
				"main":
					if s.game.round_no >= r:
						s.bot_delay = 1.0
						s.show_main()
						return
					for n in 60:
						if ["end", "over"].has(s.bot.step(s.game)):
							break
					s._advance()
				"pick", "roll", "yield", "summary":
					_press(&"accept")
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = str(_arg.out).path_join(shot_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("Bild: ", path)
