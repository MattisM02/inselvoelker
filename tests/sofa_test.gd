extends Node
## Sofa-Mehrspieler: vier Menschen an einem Rechner mit gemischten Geräten (zwei teilen sich die Tastatur, dazu
## zwei Controller), je eine ganze Partie klassisch und Archipel mit den echten Spielbildschirmen (ohne Fenster).
## Geprüft wird bei jedem Halt, an dem ein Mensch gefragt ist (Abdeckbild, Würfeln, Leiste, Brett, Abwerfen,
## Angebot): Tasten aller anderen Geräte (auch eines fremden, nie beigetretenen Controllers) ändern nichts;
## sichtbar sind höchstens die Karten des Gefragten; das Wappen vor der Tastenzeile gehört dem Gefragten;
## Angebote nennen den Empfänger beim Namen. Mit nur einem Menschen gibt es weder Wappen noch Namen statt „Du“.
##   godot --headless --audio-driver Dummy --path . res://tests/sofa_test.tscn

const GameScreen = preload("res://scripts/game/game_screen.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const Res = preload("res://scripts/core/res.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KB := -1
## Ein Controller, der nie beigetreten ist (liegt auf dem Tisch, jemand drückt drauf).
const STRAY := 7
const DEVICES := [KB, 0, 1, STRAY]
const FOREIGN_CMDS: Array[StringName] = [&"accept", &"back", &"left", &"right", &"up", &"down", &"lt", &"rt", &"x", &"y", &"lb", &"rb"]
const FRAME_CAP := 60000

var passed := 0
var failed := 0
var _script_log = preload("res://tests/error_log.gd").new()


func _ready() -> void:
	preload("res://tests/error_log.gd").add(_script_log)
	_run.call_deferred()


func _run() -> void:
	var saves := TestSaves.isolate("sofa_test_saves")
	await test_classic()
	await test_archipel()
	await test_single_human()
	Engine.time_scale = 1.0
	TestSaves.clear(saves)
	var errs: Array = _script_log.take().filter(func(l: String) -> bool: return l.begins_with("SCRIPT ERROR"))
	check(errs.is_empty(), "kein SCRIPT ERROR (%s)" % str(errs.slice(0, 3)))
	print("SOFA_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	preload("res://tests/error_log.gd").release_all()
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FEHLER: ", msg)
	return cond


func press(device: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seats(peoples: Array) -> Array:
	return [{"device": KB, "people": peoples[0], "bot": false, "name": "Anna"},
		{"device": KB, "people": peoples[1], "bot": false, "name": "Ben"},
		{"device": 0, "people": peoples[2], "bot": false, "name": "Cem"},
		{"device": 1, "people": peoples[3], "bot": false, "name": "Dora"}]


# ---------------------------------------------------------------- klassisch

## Fremde Geräte am klassischen Bildschirm: nichts darf sich ändern (Spielstand, Ansicht, aufgedeckte Karten).
## Zurück vom Gerät des Anbieters zieht ein Angebot zurück (gewollt), deshalb dort ausgenommen.
func _foreign_classic(gs, bad: Array) -> int:
	var owner := int(gs.seats[gs.mode_player].device)
	var n := 0
	for dev in DEVICES:
		if dev == owner:
			continue
		for cmd in FOREIGN_CMDS:
			if gs.mode == "offer" and cmd == &"back" and gs._can_withdraw_offer(dev):
				continue
			var before := var_to_str(gs.game.snapshot())
			var mode_before: String = gs.mode
			var shown: int = gs.revealed_for
			press(dev, cmd)
			n += 1
			if gs.is_paused():
				gs.close_pause()
			if var_to_str(gs.game.snapshot()) != before or gs.mode != mode_before or gs.revealed_for != shown:
				bad.append("Gerät %d %s in %s (Platz %d)" % [dev, cmd, mode_before, gs.mode_player])
				return n
	return n


func test_classic() -> void:
	var ids: Array = load("res://scripts/ui/test_setup.gd").load_peoples().keys()
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(_seats(ids.slice(0, 4)), {"speed": "very_fast"}, 31)
	await frames(3)
	check(gs.sofa(), "klassisch: vier Menschen sind ein Sofa")
	Engine.time_scale = 4.0
	var me := Bot.new(41)
	var bad: Array = []
	var peek: Array = []
	var owner_bad: Array = []
	var stops := {}
	var foreign := 0
	var did_seven := false
	var did_offer := false
	var offer_named := false
	var discarders := {}
	var last := ""
	var frame := 0
	while gs.game.phase != Game.Phase.GAME_OVER and frame < FRAME_CAP:
		frame += 1
		await get_tree().process_frame
		var g = gs.game
		var p: int = gs.mode_player
		# Nur die Karten des gerade Gefragten dürfen offen liegen.
		if gs.revealed_for >= 0 and gs.mode in ["widget", "board", "rolling", "offer", "summary"] and gs.revealed_for != p:
			peek.append("%s: offen %d, gefragt %d" % [gs.mode, gs.revealed_for, p])
		var stop := "%d|%d|%s|%d|%d" % [g.turn_number, g.phase, gs.mode, p, g.players.map(func(x): return x.card_count()).hash()]
		if gs.mode in ["cover", "rolling", "widget", "board", "offer", "summary"] and stop != last and not gs.is_paused():
			last = stop
			stops[gs.mode] = int(stops.get(gs.mode, 0)) + 1
			foreign += _foreign_classic(gs, bad)
			if gs.mode in ["widget", "board", "rolling"] and gs.hud.hint_owner() != "" and gs.hud.hint_owner() != g.players[p].people_id:
				owner_bad.append("%s: Wappen %s, gefragt %s" % [gs.mode, gs.hud.hint_owner(), g.players[p].people_id])
			if gs.mode in ["widget", "board", "rolling"] and gs.hud.hint_owner() == "" and gs.hud._hint_base != "":
				owner_bad.append("%s: kein Wappen bei Platz %d" % [gs.mode, p])
		var dev := int(gs.seats[maxi(p, 0)].device)
		match gs.mode:
			"intro":
				# Ein fremder Controller bestätigt niemanden.
				var open_before: int = gs.intro.next_open() if gs.intro != null else -1
				press(STRAY, &"accept")
				if gs.intro != null and gs.intro.next_open() != open_before:
					bad.append("fremder Controller bestätigt die Vorstellung")
				press(gs.intro_device(), &"accept")
			"cover":
				press(dev, &"accept")
			"board":
				if gs._board_sel >= 0:
					press(dev, &"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling":
				if not did_seven and g.turn_number > 6 and int(g.active) == 2:
					did_seven = true
					for h in 4:
						while g.players[h].card_count() <= g.discard_limit(h):
							g.debug_give(h, 1)
					gs.forced_roll = 7
				press(dev, &"accept")
			"offer":
				offer_named = offer_named or _offer_says(gs.hud, g.players[int(g.pending_trade.to)].short_name())
				press(dev, &"accept" if g.trade_target_can_pay() else &"back")
			"summary":
				press(dev, &"accept")
			"widget":
				if g.phase == Game.Phase.DISCARD:
					discarders[p] = true
				if g.phase == Game.Phase.MAIN and g.turn_number > 8 and int(g.active) == 2 and not did_offer:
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
	Engine.time_scale = 1.0
	check(gs.game.phase == Game.Phase.GAME_OVER, "klassisch: Sofa-Partie bis zum Sieg (%d Bilder, Zug %d)" % [frame, gs.game.turn_number])
	check(bad.is_empty(), "klassisch: fremde Geräte bewirken nichts (%d Tasten): %s" % [foreign, str(bad.slice(0, 3))])
	check(foreign > 1000, "klassisch: genug fremde Tasten geprüft (%d, Halte %s)" % [foreign, str(stops)])
	check(peek.is_empty(), "klassisch: nur die Karten des Gefragten offen: %s" % str(peek.slice(0, 3)))
	check(owner_bad.is_empty(), "klassisch: Wappen vor den Tasten gehört dem Gefragten: %s" % str(owner_bad.slice(0, 3)))
	check(did_seven and discarders.size() == 4, "klassisch: bei der 7 werfen alle vier nacheinander ab, jeder mit seinem Gerät (%s)" % str(discarders.keys()))
	check(did_offer and offer_named, "klassisch: Angebot an Dora nennt sie beim Namen statt „Du“")
	print("  Sofa klassisch: Sieger %s nach %d Zügen, Halte %s, fremde Tasten %d" % [gs.game.players[gs.game.winner].short_name(), gs.game.turn_number, str(stops), foreign])
	gs.queue_free()
	await frames(2)


func _offer_says(hud, name: String) -> bool:
	var card = hud._offer
	if not is_instance_valid(card):
		return false
	return _has_text(card, name) and not _has_text(card, "Du")


func _has_text(n: Node, text: String) -> bool:
	if n is Label and n.text == text:
		return true
	for c in n.get_children():
		if _has_text(c, text):
			return true
	return false


# ---------------------------------------------------------------- Archipel

func _foreign_archipel(s, bad: Array) -> int:
	var owner := int(s.seats[s._acting()].device)
	var n := 0
	for dev in DEVICES:
		if dev == owner:
			continue
		for cmd in FOREIGN_CMDS:
			if s.mode == "offer" and cmd == &"back" and s.trade.can_withdraw(dev):
				continue
			var before := var_to_str(s.game.to_dict())
			var mode_before: String = s.mode
			press(dev, cmd)
			n += 1
			if s.pause_menu != null:
				s.close_pause()
			if s.hud.base.is_history_open():
				s.close_history()
			if var_to_str(s.game.to_dict()) != before or s.mode != mode_before:
				bad.append("Gerät %d %s in %s (Platz %d)" % [dev, cmd, mode_before, s._acting()])
				return n
	return n


func test_archipel() -> void:
	var ids: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/archipel.json")) as Dictionary).get("peoples", {}).keys()
	if ids.size() < 4:
		ids = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	var seats := _seats(ids.slice(0, 4))
	# Zwei Menschen und zwei Computer: Die Menschen beenden ihre Züge, die Computer spielen auf Sieg.
	seats[1].bot = true
	seats[1].device = -10
	seats[1].name = ""
	seats[3].bot = true
	seats[3].device = -10
	seats[3].name = ""
	seats[2].device = 0
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(seats, {"mode": "archipel", "speed": "very_fast"}, 33)
	await frames(3)
	if s.hud.help_open():
		s.hud.hide_help()
	check(s.sofa(), "Archipel: zwei Menschen sind ein Sofa")
	Engine.time_scale = 4.0
	var bad: Array = []
	var owner_bad: Array = []
	var stops := {}
	var foreign := 0
	var offers := 0
	var offer_named := false
	var last := ""
	var frame := 0
	while s.mode != "over" and frame < FRAME_CAP:
		frame += 1
		await get_tree().process_frame
		if s.pause_menu != null:
			s.close_pause()
		var p: int = s._acting()
		var human: bool = s._is_local(p)
		var stop := "%d|%d|%s|%d" % [s.game.turn, s.game.phase, s.mode, p]
		if human and s.mode in ["cover", "roll", "main", "offer", "summary"] and stop != last:
			last = stop
			stops[s.mode] = int(stops.get(s.mode, 0)) + 1
			foreign += _foreign_archipel(s, bad)
			if s.mode in ["roll", "main"] and s.hud.base.hint_owner() != str(s.vm.players[p].people_id):
				owner_bad.append("%s: Wappen „%s“, gefragt %s" % [s.mode, s.hud.base.hint_owner(), s.vm.players[p].people_id])
		if not human:
			continue
		var dev := int(s.seats[p].device)
		match s.mode:
			"cover", "summary", "yield", "help":
				press(dev, &"accept")
			"roll":
				press(dev, &"accept")
			"main":
				# Ab und zu ein Angebot an den anderen Menschen, sonst Zug beenden.
				if offers < 3 and s.game.turn > 3 and frame % 3 == 0:
					offers += 1
					s._do_action("trade")
				else:
					s._do_action("end")
			"pick", "slot":
				press(dev, &"accept")
			"trade", "list", "craft":
				press(dev, &"back")
			"offer":
				offer_named = offer_named or _offer_says(s.hud, s.vm.players[p].short_name())
				press(dev, &"back")
	Engine.time_scale = 1.0
	check(s.mode == "over", "Archipel: Sofa-Partie bis zum Sieg (%d Bilder, Runde %d, Ansicht %s)" % [frame, s.game.round_no, s.mode])
	check(bad.is_empty(), "Archipel: fremde Geräte bewirken nichts (%d Tasten): %s" % [foreign, str(bad.slice(0, 3))])
	check(foreign > 1000, "Archipel: genug fremde Tasten geprüft (%d, Halte %s)" % [foreign, str(stops)])
	check(owner_bad.is_empty(), "Archipel: Wappen vor den Tasten gehört dem Gefragten: %s" % str(owner_bad.slice(0, 3)))
	if stops.has("offer"):
		check(offer_named, "Archipel: Angebot an einen Menschen nennt ihn beim Namen")
	# Angebotstafel an Cem (Mensch am Controller): mit Namen statt „Du“.
	var none: Array = AGame.empty()
	s.hud.show_offer(s.vm.players[0], s.vm.players[2], s.game.players[2].stock, none, none, true, "xbox", s.sofa())
	check(_offer_says(s.hud, s.vm.players[2].short_name()), "Archipel: Angebotstafel nennt den Empfänger beim Namen")
	s.hud.hide_offer()
	print("  Sofa Archipel: Runde %d, Halte %s, fremde Tasten %d" % [s.game.round_no, str(stops), foreign])
	s.queue_free()
	await frames(2)


# ---------------------------------------------------------------- ein Mensch

## Ein Mensch gegen Computer: kein Wappen vor den Tasten, das Angebot sagt „Du“.
func test_single_human() -> void:
	var ids: Array = load("res://scripts/ui/test_setup.gd").load_peoples().keys()
	var seats := [{"device": 0, "people": ids[0], "bot": false, "name": "Anna"},
		{"device": -10, "people": ids[1], "bot": true}, {"device": -10, "people": ids[2], "bot": true}]
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(seats, {}, 5)
	await frames(3)
	check(not gs.sofa(), "klassisch allein: kein Sofa")
	var seen := 0
	for f in 4000:
		await get_tree().process_frame
		if gs.mode in ["rolling", "widget"] and gs.mode_player == 0:
			seen += 1
			check(gs.hud.hint_owner() == "", "klassisch allein: kein Wappen vor den Tasten (%s)" % gs.mode)
			break
		match gs.mode:
			"intro":
				press(gs.intro_device(), &"accept")
			"board":
				if gs._board_sel >= 0:
					press(0, &"accept")
				else:
					Bot.new(1).step(gs.game)
					gs._advance()
			"cover", "summary":
				press(0, &"accept")
	check(seen > 0, "klassisch allein: eigener Zug erreicht")
	# Angebot eines Computers an den Menschen: „Du“.
	var g = gs.game
	gs.hud.show_offer(g.players[1], g.players[0], Res.empty(), Res.empty(), true, "xbox", gs.sofa())
	check(_has_text(gs.hud._offer, "Du"), "klassisch allein: Angebot sagt „Du“")
	gs.hud.hide_overlay()
	gs.queue_free()
	await frames(2)
