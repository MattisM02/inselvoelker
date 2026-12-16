extends Node
## Testpartie und Computergegner mit der echten Hauptszene, ohne Controller (headless):
## Hauptmenü → Testpartie → 1 Mensch (Tastatur) + 2 Bots spielen bis zum Sieg, Testhilfen,
## Rückkehr ins Hauptmenü; dazu Bots in der normalen Lobby und der Modus „Ein Controller für alle“.
## Den Menschen spielt hier ein eigener Bot über die Spiellogik; Brett, Würfeln, Testhilfen und
## Handelsangebote gehen über echte Tastendrücke.
## Aufruf: godot --headless --path . res://tests/testpartie_test.tscn

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const Res = preload("res://scripts/core/res.gd")
const LobbyScript = preload("res://scripts/ui/lobby.gd")
const KB := -1
const FRAME_CAP := 60000

var passed := 0
var failed := 0
var _main: Node


func _ready() -> void:
	test_build_seats()
	test_lobby_bots()
	await test_full_game()
	await test_debug_win_and_hotseat()
	await test_storm_ui()
	await test_trade_only_payable()
	print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER: ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func press(cmd: StringName, device := KB) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait_screen(name: String) -> bool:
	for i in 300:
		if _main.screen() == name:
			return true
		await get_tree().process_frame
	return false


func _new_main() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await frames(2)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 4242
	_main.settings_path = ""
	add_child(_main)
	await frames(2)


# --- Plätze --------------------------------------------------------------------

func test_build_seats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var b: Array = TestSetup.build(3, {"mode": "bots", "opponents": 3, "people": "bergvolk"}, rng)
	var seats: Array = b[0]
	eq(seats.size(), 4, "3 Gegner = 4 Plätze")
	eq(seats[0].people, "bergvolk", "gewähltes Volk auf Platz 1")
	eq(seats[0].device, 3, "Platz 1 gehört dem Gerät")
	check(not seats[0].bot and seats[1].bot and seats[2].bot and seats[3].bot, "übrige Plätze sind Bots")
	var ids := {}
	for s in seats:
		ids[s.people] = true
	eq(ids.size(), 4, "jedes Volk höchstens einmal")
	check(b[1].test, "Option test gesetzt")
	var h: Array = TestSetup.build(0, {"mode": "hotseat", "opponents": 2}, rng)
	eq(h[0].size(), 3, "Ein Controller für alle: 3 Plätze")
	var all_human := true
	for s in h[0]:
		all_human = all_human and not s.bot and s.device == 0
	check(all_human, "Ein Controller für alle: alle Plätze am selben Gerät, keine Bots")


func test_lobby_bots() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	lobby.start_requested.connect(func(seats, opts): started.append(seats))
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"accept")
	eq(lobby._seats.size(), 1, "ein Mensch beigetreten und bereit")
	InputRouter.pressed.emit(0, &"x")
	InputRouter.pressed.emit(0, &"x")
	eq(lobby._seats.size(), 3, "X fügt Computergegner hinzu")
	check(lobby.all_ready(), "1 Mensch + 2 Bots reichen für den Start")
	var ids := {}
	for s in lobby._seats:
		ids[s.idx] = true
	eq(ids.size(), 3, "Bots wählen freie Völker")
	var before: int = lobby._seats[2].idx
	InputRouter.pressed.emit(0, &"rb")
	check(lobby._seats[2].idx != before and lobby._seats[2].idx != lobby._seats[0].idx and lobby._seats[2].idx != lobby._seats[1].idx,
		"RB wechselt das Volk des letzten Bots auf ein freies")
	InputRouter.pressed.emit(0, &"lb")
	eq(lobby._seats.size(), 2, "LB entfernt den letzten Bot")
	check(not lobby.all_ready(), "zu wenige Plätze nach dem Entfernen")
	InputRouter.pressed.emit(0, &"x")
	InputRouter.pressed.emit(0, &"start")
	eq(started.size(), 1, "Start mit Bots")
	if started.size() == 1:
		var bots := 0
		for s in started[0]:
			if s.bot:
				bots += 1
		eq(bots, 2, "start_requested meldet die Bots")
	# Nur Bots ohne Menschen: kein Start.
	lobby.reset()
	lobby.add_bot()
	lobby.add_bot()
	lobby.add_bot()
	check(not lobby.all_ready(), "ohne Menschen startet keine Partie")
	lobby.queue_free()


# --- Komplette Testpartie ----------------------------------------------------------------

func test_full_game() -> void:
	await _new_main()
	if not check(await wait_screen("menu"), "Hauptmenü erreicht"):
		return
	# Hauptmenü: Testpartie ist der letzte Eintrag (hoch = von Spielen aus umbrechen).
	press(&"up")
	press(&"accept")
	var menu = _main.get("_menu_layer").get_child(0)
	eq(menu.page, "test", "Testpartie-Seite offen")
	press(&"accept")  # Fokus steht auf „Testpartie starten“
	if not check(await wait_screen("game"), "Testpartie startet aus dem Hauptmenü"):
		return
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	# Würfelflug im Zeitraffer (wie ui_fuzz).
	Engine.time_scale = 4.0
	eq(gs.seats.size(), 3, "Standard: 2 Gegner")
	eq(gs.single_human(), 0, "Platz 1 ist der Mensch")
	check(gs.is_bot(1) and gs.is_bot(2), "Plätze 2 und 3 sind Bots")
	check(gs.is_test(), "Testhilfen aktiv")

	var me := Bot.new(99)
	var saw_bot_mode := false
	var saw_human_main := false
	var debug_res_done := false
	var debug_roll_done := false
	var offers := 0
	var bot_turns := {}
	gs.game.event.connect(func(kind, d):
		if kind == "turn" and gs.is_bot(int(d.player)):
			bot_turns[int(d.player)] = true)
	var frame := 0
	while gs.game.phase != Game.Phase.GAME_OVER and frame < FRAME_CAP:
		frame += 1
		await get_tree().process_frame
		var g = gs.game
		match gs.mode:
			"bot":
				saw_bot_mode = true
				check(gs.revealed_for == 0 or gs.revealed_for == -1, "Bots decken keine fremden Karten auf")
			"cover":
				check(false, "Abdeckbild in der Testpartie mit einem Menschen")
				press(&"accept")
			"board":
				if gs._board_sel >= 0:
					press(&"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling":
				press(&"accept")
			"offer":
				offers += 1
				press(&"back")
			"widget":
				if g.phase == Game.Phase.MAIN and g.active == 0:
					saw_human_main = true
					if not debug_res_done:
						debug_res_done = true
						var before: int = g.players[0].card_count()
						press(&"x")
						eq(gs.mode, "debug", "X öffnet die Testhilfen")
						press(&"accept")
						check(g.players[0].card_count() > before, "Testhilfe: +Rohstoffe")
						continue
					if not debug_roll_done:
						debug_roll_done = true
						press(&"x")
						press(&"down")
						press(&"accept")
						for k in 6:
							press(&"down")  # Zufall, 2, 3, 4, 5, 6, 7
						press(&"accept")
						eq(gs.forced_roll, 7, "Testhilfe: nächster Wurf 7")
						var rolled := []
						var cb := func(kind, d):
							if kind == "rolled":
								rolled.append(d.sum)
						g.event.connect(cb)
						var turn: int = g.turn_number
						for k in 1500:
							if g.turn_number != turn and not rolled.is_empty():
								break
							await get_tree().process_frame
							if gs.mode == "widget" and g.active == 0 and g.phase == Game.Phase.MAIN:
								gs._do(g.end_turn())
						g.event.disconnect(cb)
						if check(not rolled.is_empty(), "nach erzwungenem Wurf wurde gewürfelt"):
							eq(rolled[0], 7, "erzwungener Wurf trifft")
						continue
				# Übrige Entscheidungen des Menschen trifft ein eigener Bot über die Spiellogik.
				me.step(g)
				gs._advance()
	Engine.time_scale = 1.0
	eq(gs.game.phase, Game.Phase.GAME_OVER, "Testpartie läuft bis zum Sieg (%d Frames)" % frame)
	check(saw_bot_mode, "Bots haben sichtbar gespielt")
	eq(bot_turns.size(), 2, "beide Bots waren am Zug")
	check(saw_human_main, "Mensch war am Zug")
	print("TESTPARTIE Sieger: %s nach %d Zügen, %d Angebote an den Menschen" % [gs.game.players[gs.game.winner].display_name(), gs.game.turn_number, offers])
	await frames(2)
	press(&"accept")
	check(await wait_screen("menu"), "nach der Testpartie zurück ins Hauptmenü")


func test_debug_win_and_hotseat() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "speed": "fast"})
	if not check(await wait_screen("game"), "Testpartie direkt gestartet"):
		return
	var gs = _main.get("_game")
	eq(gs.seats.size(), 4, "3 Gegner")
	eq(gs.bot_delay, 0.25, "Tempo schnell")
	gs.open_debug(KB)
	press(&"down")
	press(&"down")
	press(&"accept")
	eq(gs.game.phase, Game.Phase.GAME_OVER, "Testhilfe: Sieg auslösen")
	eq(gs.game.winner, 0, "Sieger ist der Mensch")
	eq(gs.mode, "gameover", "Spielende angezeigt")

	# Normale Partie: keine Testhilfen.
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": 1, "people": "bergvolk"}, {"device": 2, "people": "waldlaeufer"}], {})
	gs = _main.get("_game")
	check(not gs.is_test(), "normale Partie ist keine Testpartie")
	gs.open_debug(KB)
	check(gs.mode != "debug", "keine Testhilfen in der normalen Partie")

	# Ein Controller für alle: Abdeckbilder bleiben, ein Gerät bestätigt jeden Platz.
	await _new_main()
	_main.start_test_game(KB, {"mode": "hotseat", "opponents": 2})
	gs = _main.get("_game")
	eq(gs.single_human(), -1, "Hot-Seat: kein Einzelmensch")
	eq(gs.mode, "cover", "Hot-Seat zeigt Abdeckbild")
	var start_p: int = gs.mode_player
	press(&"accept")
	eq(gs.mode, "board", "Tastatur bestätigt den Platz")
	press(&"accept")  # Siedlung
	press(&"accept")  # Straße
	eq(gs.mode, "cover", "nächster Platz wieder mit Abdeckbild")
	check(gs.mode_player != start_p, "Platz gewechselt")
	press(&"accept")
	eq(gs.mode, "board", "dasselbe Gerät bedient auch den nächsten Platz")
	_main.queue_free()
	await frames(2)


# --- Sturm versetzen (Regel: bei einer 7 auf ein ANDERES Feld, ohne Überspringen) -------------

func test_storm_ui() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": KB, "people": "bergvolk"}, {"device": KB, "people": "waldlaeufer"}], {})
	await frames(2)  # Hauptmenü erst abbauen lassen, sonst reagiert es noch auf A
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.pending_dice = []
	ok_roll(g)
	gs._advance()
	if gs.mode == "cover":
		press(&"accept")
	await frames(3)
	if not eq(gs.mode, "board", "Sturm versetzen auf dem Brett"):
		return
	var storm: int = g.storm_hex
	check(not gs._board_ids.has(storm), "aktuelles Sturmfeld ist nicht wählbar")
	check(not gs.view._target_ids.has(storm), "aktuelles Sturmfeld ist nicht markiert")
	check(gs._board_sel != storm, "Startauswahl ist nicht das Sturmfeld")
	# Mit Stick/Kreuz kreuz und quer: nie das Sturmfeld.
	var seen_storm := false
	for cmd in [&"up", &"left", &"down", &"right", &"up", &"up", &"right", &"down", &"left", &"left", &"down", &"down", &"right", &"up"]:
		press(cmd)
		if gs._board_sel == storm:
			seen_storm = true
	check(not seen_storm, "Auswahl springt nie auf das Sturmfeld")
	# Maus direkt auf dem Sturmfeld: kein Ziel.
	await frames(2)
	check(gs.view.target_at(gs.view.screen_pos("hex", storm)) != storm, "Maus kann das Sturmfeld nicht wählen")
	# Zurück und Rechtsklick brechen nicht ab.
	press(&"back")
	eq(g.phase, Game.Phase.MOVE_STORM, "Zurück überspringt das Versetzen nicht")
	eq(gs.mode, "board", "weiter auf dem Brett")
	# Bestätigen: Sturm steht woanders.
	press(&"accept")
	check(g.storm_hex != storm, "Sturm wurde auf ein anderes Feld versetzt")
	check(g.phase != Game.Phase.MOVE_STORM, "Versetzen abgeschlossen")
	# Tutorial: dieselben Ziele ohne Sturmfeld.
	await _new_main()
	_main._start_tutorial()
	await frames(3)
	var tut = _main.get("_tutorial")
	if check(tut != null and tut.game != null, "Tutorial gestartet"):
		check(not tut._storm_targets().has(tut.game.storm_hex), "Tutorial: Sturmfeld ist kein Ziel")
	_main.queue_free()
	await frames(2)


## Würfelt eine 7 für den aktiven Spieler (ohne Würfelflug) und wirft ggf. per Bot ab.
func ok_roll(g) -> void:
	g.phase = Game.Phase.ROLL
	g.roll(7)
	var me := Bot.new(8)
	while g.phase == Game.Phase.DISCARD:
		me.step(g)


# --- Spielerhandel nur an zahlungsfähige Mitspieler ------------------------------------------

func test_trade_only_payable() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": KB, "people": "bergvolk"}, {"device": KB, "people": "waldlaeufer"}], {})
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.MAIN
	var p: int = g.active
	var a: int = (p + 1) % 3
	var b: int = (p + 2) % 3
	for i in 3:
		for r in Res.COUNT:
			g.bank[r] += g.players[i].res[r]
			g.players[i].res[r] = 0
	g.players[p].res[0] = 2
	g.bank[0] -= 2
	g.players[a].res[4] = 1  # nur a hat Erz
	g.bank[4] -= 1
	var want := Res.empty()
	want[4] = 1
	var give := Res.empty()
	give[0] = 1
	gs._trade_partner(p, give, want)
	var m = gs._widget
	if check(m != null and m.get("_items") != null, "Partnerwahl offen"):
		var en := {}
		for it in m._items:
			en[it.id] = it.get("enabled", true)
		eq(en.get(a), true, "zahlungsfähiger Partner wählbar")
		eq(en.get(b), false, "zahlungsunfähiger Partner ausgegraut")
		m.select(b)
		press(&"accept")
		eq(g.phase, Game.Phase.MAIN, "ausgegrauter Partner nimmt kein Angebot an")
	# Niemand kann zahlen: kein Abschicken, zurück zur Wunschauswahl.
	g.players[a].res[4] = 0
	g.bank[4] += 1
	gs._trade_partner(p, give, want)
	check(gs._widget != null and gs._widget.get("_items") == null, "zurück zur Wunschauswahl statt Partnerwahl")
	eq(g.phase, Game.Phase.MAIN, "kein Angebot verschickt")
	_main.queue_free()
	await frames(2)
