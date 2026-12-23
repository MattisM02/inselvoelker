extends Node
## Sofa-Mehrspieler (mehrere Menschen an einem PC, gemischte Geräte): echte Partie klassisch und Archipel mit
## Tastatur (zwei Menschen teilen sie), Xbox- und PlayStation-Controller (nachgestellt). Bilder der Momente, in
## denen mehrere Menschen gefragt sind: Vorstellung, Zugwechsel, eigener Zug, Abwerfen bei 7, Angebot an einen
## Menschen an einem anderen Gerät.
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . --resolution 1920x1080
##   res://tools/sofa_nacht.tscn -- --out=<ordner>

const Bot = preload("res://scripts/ai/bot.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

const SAVES := "user://sofa_nacht_saves"
const KB := -1

var _out := ""
var _main: Node
var _shot_n := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("sofa_nacht: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	# Nachgestellte Controller: 0 = Xbox, 1 = PlayStation.
	InputRouter._kinds[0] = "xbox"
	InputRouter._kinds[1] = "playstation"
	_run.call_deferred()


func _run() -> void:
	seed(11)
	await _classic()
	await _archipel()
	get_tree().quit()


func _seats(archipel: bool) -> Array:
	var s := [
		{"device": KB, "people": "handelsliga", "bot": false, "name": "Anna"},
		{"device": KB, "people": "bergvolk", "bot": false, "name": "Ben"},
		{"device": 0, "people": "waldlaeufer", "bot": false, "name": "Cem"},
		{"device": 1, "people": "seefahrerbund", "bot": false, "name": "Dora"},
	]
	return s


func _new_main() -> void:
	if _main != null:
		_main.queue_free()
		await _frames(10)
	DirAccess.make_dir_recursive_absolute(SAVES)
	for f in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(f))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 11
	_main.settings_path = ""
	_main.saves_dir = SAVES
	add_child(_main)
	await _frames(30)


func _classic() -> void:
	await _new_main()
	var seats := _seats(false)
	var ids: Array = load("res://scripts/ui/test_setup.gd").load_peoples().keys()
	for s in seats:
		if not ids.has(s.people):
			s.people = ids[seats.find(s) % ids.size()]
	_main._start_game(seats, {"speed": "very_fast"})
	await _frames(60)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var me := Bot.new(4)
	var shots := {}
	var did_seven := false
	var did_offer := false
	for i in 40000:
		await get_tree().process_frame
		var g = gs.game
		if i % 600 == 0:
			print("sofa_nacht: klassik Bild %d Modus %s Phase %d Zug %d Platz %d" % [i, gs.mode, g.phase, g.turn_number, gs.mode_player])
		if g.phase == Game.Phase.GAME_OVER or shots.size() >= 7:
			break
		match gs.mode:
			"intro":
				if not shots.has("intro"):
					shots.intro = true
					await _frames(40)
					await _shot("klassik_vorstellung")
				_press(gs.intro_device(), &"accept")
			"cover":
				var p: int = gs.mode_player
				var key := "cover_%d_%d" % [p, g.phase]
				if g.turn_number > 4 and not shots.has(key) and p in [2, 3]:
					shots[key] = true
					await _frames(30)
					await _shot("klassik_abdeckbild_%s_%s" % [gs._name(p), "abwurf" if g.phase == Game.Phase.DISCARD else ("angebot" if g.phase == Game.Phase.TRADE_PENDING else "zug")])
				_press(_dev(gs, p), &"accept")
			"board":
				if gs._board_sel >= 0:
					_press(_dev(gs, gs.mode_player), &"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling":
				if not did_seven and g.turn_number > 6 and g.active == 2:
					did_seven = true
					for h in 4:
						while g.players[h].card_count() <= g.discard_limit(h):
							g.debug_give(h, 1)
					gs.forced_roll = 7
				_press(_dev(gs, gs.mode_player), &"accept")
			"offer":
				if not shots.has("offer"):
					shots.offer = true
					await _frames(40)
					await _shot("klassik_angebot_an_%s" % gs._name(gs.mode_player))
				_press(_dev(gs, gs.mode_player), &"back")
			"summary":
				_press(_dev(gs, gs.mode_player), &"accept")
			"widget":
				if g.phase == Game.Phase.DISCARD and not shots.has("discard_%d" % gs.mode_player):
					shots["discard_%d" % gs.mode_player] = true
					await _frames(40)
					await _shot("klassik_abwurf_%s" % gs._name(gs.mode_player))
				if g.phase == Game.Phase.MAIN and g.turn_number > 6 and g.active == 3 and not shots.has("main_dora"):
					shots.main_dora = true
					await _frames(40)
					await _shot("klassik_zug_Dora")
				if g.phase == Game.Phase.MAIN and g.turn_number > 6 and g.active == 2 and not did_offer:
					var give := Res.empty()
					var want := Res.empty()
					for r in Res.COUNT:
						if g.players[2].res[r] > 0 and give.max() == 0:
							give[r] = 1
					for r in Res.COUNT:
						if g.players[3].res[r] > 0 and give[r] == 0 and want.max() == 0:
							want[r] = 1
					if give.max() > 0 and want.max() > 0:
						did_offer = true
						gs._do(g.propose_trade(3, give, want))
						continue
				me.step(g)
				gs._advance()
	print("sofa_nacht: klassik fertig, Bilder ", shots.keys())


func _archipel() -> void:
	await _new_main()
	_main._start_game(_seats(true), {"mode": "archipel", "speed": "very_fast"})
	await _frames(240)
	var s = _main._game
	if s.hud.help_open():
		s.hud.hide_help()
	s.bot_delay = 0.0
	var shots := {}
	for i in 30000:
		await get_tree().process_frame
		if i % 600 == 0:
			print("sofa_nacht: archipel Bild %d Modus %s Runde %d" % [i, s.mode, s.game.round_no])
		if s.mode == "over" or shots.size() >= 2:
			break
		var p: int = s._acting()
		var dev := int(s.seats[p].device)
		if s.pause_menu != null:
			s.close_pause()
		match s.mode:
			"cover":
				if s.game.round_no >= 2 and p >= 2 and not shots.has("cover_%d" % p):
					shots["cover_%d" % p] = true
					await _frames(30)
					await _shot("archipel_abdeckbild_%s" % s.shown_name(p))
				_press(dev, &"accept")
			"main":
				if s.game.round_no >= 2 and p == 2 and not shots.has("main"):
					shots.main = true
					await _frames(40)
					await _shot("archipel_zug_%s" % s.shown_name(p))
				s._do_action("end")
			"list":
				_press(dev, &"back")
			"offer":
				if not shots.has("offer"):
					shots.offer = true
					await _frames(40)
					await _shot("archipel_angebot_an_%s" % s.shown_name(p))
				_press(dev, &"back")
			"roll":
				if s.game.round_no >= 2 and p == 0 and not shots.has("roll"):
					shots.roll = true
					await _frames(40)
					await _shot("archipel_wuerfeln_%s" % s.shown_name(p))
				if i % 10 == 0:
					_press(dev, &"accept")
			"yield", "pick", "arrive", "slot", "summary", "help":
				if i % 10 == 0:
					_press(dev, &"accept")
	print("sofa_nacht: archipel fertig, Bilder ", shots.keys())


func _dev(gs, p: int) -> int:
	return int(gs.seats[p].device)


func _press(device: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_shot_n += 1
	var path := _out.path_join("%02d_%s.png" % [_shot_n, shot_name])
	img.save_png(path)
	print("sofa_nacht: ", path)
