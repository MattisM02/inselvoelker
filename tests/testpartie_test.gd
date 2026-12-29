extends Node
## Testpartie und Computergegner mit der echten Hauptszene, ohne Controller (headless):
## Hauptmenü → Testpartie → 1 Mensch (Tastatur) + 2 Bots spielen bis zum Sieg, Testhilfen,
## Rückkehr ins Hauptmenü; dazu Bots in der normalen Lobby und der Modus „Ein Controller für alle“.
## Den Menschen spielt hier ein eigener Bot über die Spiellogik; Brett, Würfeln, Testhilfen und
## Handelsangebote gehen über echte Tastendrücke.
## Aufruf: godot --headless --path . res://tests/testpartie_test.tscn

const Tempo = preload("res://scripts/core/tempo.gd")
const IntroFlight = preload("res://scripts/view/intro_flight.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const Game = preload("res://scripts/core/game.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const LobbyScript = preload("res://scripts/ui/lobby.gd")
const Settings = preload("res://scripts/core/settings.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const KB := -1
const GameScreen = preload("res://scripts/game/game_screen.gd")
const FRAME_CAP := 60000

var passed := 0
var failed := 0
var _main: Node
## Sammelt alle Engine-Meldungen der ganzen Partie; am Ende darf kein SCRIPT ERROR dabei sein.
var _script_log = preload("res://tests/error_log.gd").new()


func _ready() -> void:
	preload("res://tests/error_log.gd").add(_script_log)
	var saves := TestSaves.isolate("testpartie_saves")
	# Testpartie steht nur mit --dev im Hauptmenü.
	load("res://scripts/ui/main_menu.gd").force_dev = true
	# Diese Prüfung zählt die Einträge des Hauptmenüs ohne „Online spielen“ (das prüft online_test).
	load("res://scripts/ui/main_menu.gd").online_enabled = false
	# Zuletzt benutzte Namen des Nutzers weder lesen noch schreiben.
	load("res://scripts/core/player_names.gd").path = ""
	if "--only-duo" in OS.get_cmdline_user_args():
		await test_duo_full_game()
		print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
		TestSaves.clear(saves)
		Audio.quit_game(0 if failed == 0 else 1)
		return
	if "--only-resign" in OS.get_cmdline_user_args():
		await test_resign()
		print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
		TestSaves.clear(saves)
		Audio.quit_game(0 if failed == 0 else 1)
		return
	if "--only-lobby" in OS.get_cmdline_user_args():
		await test_duo_build_and_lobby()
		print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
		TestSaves.clear(saves)
		Audio.quit_game(0 if failed == 0 else 1)
		return
	if "--only-seven" in OS.get_cmdline_user_args():
		await _k01_tests()
		print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
		TestSaves.clear(saves)
		Audio.quit_game(0 if failed == 0 else 1)
		return
	test_build_seats()
	test_lobby_bots()
	test_neuling_start()
	await test_full_game()
	await test_debug_win_and_hotseat()
	await test_storm_ui()
	await test_bot_stage()
	await test_trade_only_payable()
	await test_trade_panel()
	test_trade_counter_view()
	await test_build_after_trade()
	await test_undo_ui()
	await test_duo_build_and_lobby()
	await test_duo_full_game()
	await test_duo_cover_summary()
	await _k01_tests()
	await test_resign()
	await test_restart()
	await test_bar_shortcuts()
	await test_volk_card_ingame()
	await test_bot_speed_option()
	await test_new_game_flow()
	await test_intro_flight()
	await test_people_info()
	await test_tutorial_lesson2()
	await test_first_start()
	await test_tutorial_fit_and_keys()
	await test_press_flash_quiet()
	_check_no_script_errors()
	print("TESTPARTIE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	TestSaves.clear(saves)
	preload("res://tests/error_log.gd").release_all()
	Audio.quit_game(0 if failed == 0 else 1)


## Kein SCRIPT ERROR im ganzen Lauf (z. B. „Nonexistent function reduced“ aus fx.gd mit Fenster).
func _check_no_script_errors() -> void:
	var errs := _script_log.take().filter(func(l: String) -> bool: return l.begins_with("SCRIPT ERROR"))
	eq(errs, [], "kein SCRIPT ERROR im Log")


## Dauertest-Fund: Jeder erste Druck auf eine Menüzeile (z. B. im Pausemenü) schrieb „object does not have any
## 'meta' values with the key 'press_tween'“ ins Log (get_meta mit null als Vorgabe). Drücken bleibt still.
func test_press_flash_quiet() -> void:
	var log = load("res://tests/error_log.gd").new()
	OS.add_logger(log)
	var c := Control.new()
	add_child(c)
	load("res://scripts/ui/press_flash.gd").flash(c)
	check(c.modulate != Color.WHITE and c.has_meta("press_tween"), "Druck dunkelt die Zeile kurz ab")
	await frames(30)
	check(c.modulate == Color.WHITE and not c.has_meta("press_tween"), "danach wieder hell")
	load("res://scripts/ui/press_flash.gd").flash(c)
	await frames(2)
	OS.remove_logger(log)
	eq(log.take(), [], "Drücken schreibt nichts ins Fehlerprotokoll")
	c.queue_free()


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
	check(lobby.editing_bot(0) == 1, "X holt einen Computer, der Rahmen springt auf seine Karte")
	check(lobby._seats[1].locked, "Computer ist sofort bereit")
	eq(str(lobby._seats[1].level), "medium", "neuer Computer: Stufe Mittel")
	InputRouter.pressed.emit(0, &"up")
	eq(str(lobby._seats[1].level), "hard", "⯅ stellt die Stufe höher")
	var before1: int = lobby._seats[1].idx
	InputRouter.pressed.emit(0, &"right")
	check(lobby._seats[1].idx != before1 and lobby._seats[1].idx != lobby._seats[0].idx, "⯈ wechselt das Volk des Computers auf ein freies")
	InputRouter.pressed.emit(0, &"x")
	eq(lobby._seats.size(), 3, "zweites X: zweiter Computer dazu")
	check(lobby._seats[1].locked and lobby.editing_bot(0) == 2, "der Rahmen wandert auf den neuen Computer")
	check(lobby.all_ready(), "1 Mensch + 2 Computer reichen für den Start")
	var ids := {}
	for s in lobby._seats:
		ids[s.idx] = true
	eq(ids.size(), 3, "Computer wählen freie Völker")
	# ⯆ geht reihum: freier Platz, eigener Platz, erster Computer, zweiter Computer.
	InputRouter.pressed.emit(0, &"down")
	eq(lobby.editing_seat(0), -2, "⯆: freier Platz")
	InputRouter.pressed.emit(0, &"down")
	eq(lobby.editing_seat(0), 0, "⯆: eigener Platz")
	InputRouter.pressed.emit(0, &"down")
	eq(lobby.editing_bot(0), 1, "⯆: erster Computer")
	InputRouter.pressed.emit(0, &"down")
	eq(lobby.editing_bot(0), 2, "⯆: zweiter Computer")
	InputRouter.pressed.emit(0, &"back")
	eq(lobby._seats.size(), 2, "B entfernt den Computer, auf dem der Rahmen steht")
	check(not lobby.all_ready(), "zu wenige Plätze nach dem Entfernen")
	InputRouter.pressed.emit(0, &"start")
	eq(started.size(), 1, "Start füllt mit Computern auf (ein Mensch kann allein starten)")
	if started.size() == 1:
		var levels: Array = []
		for s in started[0]:
			if s.bot:
				levels.append(str(s.get("level", "")))
		eq(levels, ["hard", "medium"], "start_requested meldet die Computer mit Stufe (aufgefüllt: Mittel)")
	# Allein und bereit: Start füllt bis auf drei Plätze auf.
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"start")
	eq(started.size(), 2, "ein Mensch allein startet mit Start")
	if started.size() == 2:
		eq(started[1].size(), 3, "allein: zwei Computer dazu")
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"x")
	InputRouter.pressed.emit(0, &"back")
	eq(lobby._seats.size(), 1, "B entfernt den Computer wieder")
	# Nur Bots ohne Menschen: kein Start.
	lobby.reset()
	lobby.add_bot()
	lobby.add_bot()
	lobby.add_bot()
	check(not lobby.all_ready(), "ohne Menschen startet keine Partie")
	for s in lobby.get_seats():
		eq(str(s.get("level", "")), "medium", "add_bot ohne Gerät: bereit mit Stufe Mittel")
	_test_bots_keep_human_people(lobby)
	_test_keyboard_join_any_key(lobby)
	_test_like_last_time(lobby)
	lobby.queue_free()


## Mattis 18.12.: In der Lobby lässt jede Taste der Tastatur (außer Esc/Zurück) die Tastatur beitreten,
## genau wie beim Controller – nicht nur Enter.
func _test_keyboard_join_any_key(lobby) -> void:
	for code in [KEY_K, KEY_F, KEY_1, KEY_RIGHT, KEY_W, KEY_SPACE, KEY_H, KEY_TAB, KEY_Q, KEY_X]:
		lobby.reset()
		lobby._started = false
		_key(code)
		eq(lobby._seats.size(), 1, "Taste %s lässt die Tastatur beitreten" % OS.get_keycode_string(code))
		if lobby._seats.size() == 1:
			eq(lobby._seats[0].device, KB, "Taste %s: Platz gehört der Tastatur" % OS.get_keycode_string(code))
	lobby.reset()
	lobby._started = false
	_key(KEY_SHIFT)
	eq(lobby._seats.size(), 0, "Umschalttaste allein tritt nicht bei")
	_key(KEY_ESCAPE)
	eq(lobby._seats.size(), 0, "Esc (Zurück) tritt nicht bei")
	_key(KEY_K)
	_key(KEY_L)
	eq(lobby._seats.size(), 1, "weitere Taste belegt keinen zweiten Platz")
	lobby.reset()


## Wie zuletzt (QoL): Die Lobby schlägt das Volk der letzten Runde vor, Computer kommen mit ihrer Stufe von
## damals, und Start füllt wieder auf so viele Plätze auf wie beim letzten Mal.
func _test_like_last_time(lobby) -> void:
	var ids: Array = lobby._people_ids
	lobby.defaults["last_seats"] = [{"people": ids[2], "bot": false, "name": "Mia"}, {"people": ids[0], "bot": true, "level": "hard"},
		{"people": ids[1], "bot": true, "level": "easy"}, {"people": ids[3], "bot": true, "level": "hard"}]
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	eq(lobby._seats[0].idx, 2, "Beitritt: Volk vom letzten Mal")
	eq(lobby.seat_name(0), "Mia", "Beitritt: selbst gewählter Name vom letzten Mal")
	InputRouter.pressed.emit(0, &"accept")
	var started: Array = []
	var on_start := func(seats: Array, _o: Dictionary): started.append(seats)
	lobby.start_requested.connect(on_start)
	InputRouter.pressed.emit(0, &"start")
	lobby.start_requested.disconnect(on_start)
	if eq(started.size(), 1, "allein mit Start") and eq(started[0].size(), 4, "wie zuletzt: drei Computer statt zwei"):
		eq(started[0].slice(1).map(func(s): return s.level), ["hard", "easy", "hard"], "Computer mit den Stufen vom letzten Mal")
		eq(started[0][0].people, ids[2], "Mensch behält sein Volk")
		var all: Array = started[0].map(func(s): return s.people)
		check(all.all(func(p): return all.count(p) == 1), "jedes Volk nur einmal (%s)" % str(all))
	# Zwei Menschen statt einem: Die Runde ist eine andere, Start füllt nur auf die kleinste Runde auf.
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(1, &"accept")
	eq(lobby._seats[0].idx, 2, "erster Mensch: Volk vom letzten Mal")
	check(lobby._seats[1].idx != 2, "zweiter Mensch: ein anderes, freies Volk")
	eq(lobby.seat_name(1), "Spieler 2", "zweiter Mensch: kein fremder Name")
	eq(lobby._fill_seats(), lobby.min_seats(), "andere Zahl Menschen: kleinste Runde")
	# Volk vom letzten Mal schon vergeben: wie bisher das erste freie.
	lobby.defaults["last_seats"] = [{"people": ids[1], "bot": false}, {"people": ids[1], "bot": false}]
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(1, &"accept")
	eq(lobby._seats[0].idx, 1, "erster Mensch: sein Volk")
	check(lobby._seats[1].idx != 1, "vergebenes Volk wird nicht doppelt vorgeschlagen")
	lobby.defaults.erase("last_seats")
	lobby.reset()


## Echten Tastendruck (und Loslassen) durch InputRouter schicken.
func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		InputRouter._input(e)


## Mattis 18.12.: Computer nehmen nie das Volk eines Menschen, auch nicht, solange dieser noch nicht bereit
## ist, beim Auffüllen per Start und nachdem der Mensch sein Volk gewechselt hat.
func _test_bots_keep_human_people(lobby) -> void:
	for want in lobby._people_ids.size():
		lobby.reset()
		lobby._started = false
		InputRouter.pressed.emit(0, &"accept")  # beitreten, noch nicht bereit
		lobby._seats[0].idx = want
		lobby.add_bot()
		lobby.add_bot()
		lobby.add_bot()
		var ids: Array = lobby.get_seats().map(func(s): return s.people)
		eq(lobby._seats[0].idx, want, "Volk %d des Menschen bleibt beim Hinzufügen von Computern" % want)
		check(ids.count(ids[0]) == 1, "kein Computer bekommt das Volk des Menschen (%s)" % str(ids))
	# Mensch wechselt danach sein Volk: nie auf ein Computervolk, und Computer bleiben verschieden.
	lobby.reset()
	lobby._started = false
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"x")  # Computer holen und einstellen
	InputRouter.pressed.emit(0, &"right")  # Computervolk wechseln
	InputRouter.pressed.emit(0, &"accept")  # Computer fertig
	for k in 6:
		InputRouter.pressed.emit(0, &"right" if k % 2 == 0 else &"left")
		var ids: Array = lobby.get_seats().map(func(s): return s.people)
		check(ids[0] != ids[1], "Mensch wechselt nicht auf das Volk des Computers")
	# Auffüllen per Start, Mensch noch nicht bereit: Start füllt nicht auf, Volk bleibt.
	var mine: int = lobby._seats[0].idx
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"start")
	var ids2: Array = lobby.get_seats().map(func(s): return s.people)
	eq(lobby._seats[0].idx, mine, "Auffüllen ändert die Wahl des Menschen nicht")
	var uniq := {}
	for p in ids2:
		uniq[p] = true
	eq(uniq.size(), ids2.size(), "nach dem Auffüllen hat jedes Volk nur einen Platz: %s" % str(ids2))


# --- Komplette Testpartie ----------------------------------------------------------------

## Erster Start, allein: A meldet bereit, ein zweites A startet mit Computern; im Aufbau steht die Vorauswahl
## auf dem ertragreichsten Bauplatz.
func test_neuling_start() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	lobby.start_requested.connect(func(seats, _opts): started.append(seats))
	InputRouter.pressed.emit(0, &"accept")
	InputRouter.pressed.emit(0, &"accept")
	check(lobby._seats.size() == 1 and lobby._seats[0].locked and started.is_empty(), "Neuling: beigetreten und bereit, noch kein Start")
	InputRouter.pressed.emit(0, &"accept")
	eq(started.size(), 1, "Neuling: allein bereit, zweites A startet")
	if not started.is_empty():
		eq(started[0].size(), 3, "Neuling: mit 2 Computern aufgefüllt")
	lobby.queue_free()
	# Zwei Menschen: A startet nicht vorzeitig, solange jemand fehlen könnte.
	var duo = LobbyScript.new()
	add_child(duo)
	var duo_started := []
	duo.start_requested.connect(func(seats, _opts): duo_started.append(seats))
	for d in [0, 1]:
		InputRouter.pressed.emit(d, &"accept")
		InputRouter.pressed.emit(d, &"accept")
	InputRouter.pressed.emit(0, &"accept")
	check(duo_started.is_empty(), "zu zweit: weiteres A startet nicht (Start bleibt dafür)")
	duo.queue_free()
	var g := Game.new()
	g.setup(Game.load_config("res://data/balance.json"), ["handelsliga", "bergvolk", "waldlaeufer"], 77)
	var spots: Array = g.valid_settlement_spots(0)
	var best: int = GameScreen.best_setup_spot(g, spots)
	var top := 0
	for v in spots:
		var pips := 0
		for hi in g.board.vertices[int(v)].hexes:
			if g.board.hexes[hi].land and Res.TERRAIN_RES.has(g.board.hexes[hi].terrain):
				pips += g.board.pips(int(g.board.hexes[hi].number))
		top = maxi(top, pips)
	var mine := 0
	for hi in g.board.vertices[best].hexes:
		if g.board.hexes[hi].land and Res.TERRAIN_RES.has(g.board.hexes[hi].terrain):
			mine += g.board.pips(int(g.board.hexes[hi].number))
	check(spots.has(best) and mine >= top - 2, "Aufbau: Vorauswahl auf einem der ertragreichsten Plätze (%d von %d Punkten)" % [mine, top])


func test_full_game() -> void:
	await _new_main()
	if not check(await wait_screen("menu"), "Hauptmenü erreicht"):
		return
	# Hauptmenü: Testpartie ist der vorletzte Eintrag (hoch = von Spielen aus umbrechen).
	press(&"up")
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
	var saw_start_wait := false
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
		if (gs.mode == "rolling" or gs.mode == "throwing") and gs.is_bot(gs.mode_player):
			saw_bot_mode = true  # Bots würfeln sichtbar (auch beim Startwurf)
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"start_wait":
				saw_start_wait = true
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
	check(not gs.game.turn_order.is_empty() and gs.game.start_round >= 1, "Startwurf hat die Reihenfolge bestimmt")
	eq(bot_turns.size(), 2, "beide Bots waren am Zug")
	check(saw_human_main, "Mensch war am Zug")
	# Ab der zweiten Siedlung kommt jeder Siegpunkt mit kurzem Aufleuchten der Stern-Plakette.
	check(gs.hud.vp_pulses >= 8, "Siegpunkt-Plakette leuchtet bei Punktgewinn auf (%d×)" % gs.hud.vp_pulses)
	print("TESTPARTIE Sieger: %s nach %d Zügen, %d Angebote an den Menschen" % [gs.game.players[gs.game.winner].display_name(), gs.game.turn_number, offers])
	check(gs.in_finale() and gs._party != null and is_instance_valid(gs._party.stage), "Siegpause: Bühne des Siegmoments steht")
	await frames(3)
	check(gs._party != null and not gs.view.cam_override.is_empty(), "Siegfeier: Kamera fliegt zum Sieger")
	check(gs.hud.modulate.a == 0.0 and not gs.view._dice.visible, "Siegfeier: Spieloberfläche und Würfel weg")
	await frames(2)
	press(&"accept")  # Siegpause überspringen
	press(&"accept")
	check(gs.hud._overlay.visible and _main.get("_game") == gs, "Siegtafel: sofortiges zweites A löst noch nichts aus")
	check(gs.stats.vp.size() >= 5 and int(gs.stats.vp[-1][gs.game.winner + 1]) == gs.game.total_vp(gs.game.winner), "Punkteverlauf bis zum Sieg")
	eq(gs._victory.buttons.map(func(b): return b.id), ["rematch", "menu"], "Testpartie: Revanche und Hauptmenü")
	gs._victory_from = 0
	press(&"right")
	press(&"accept")
	check(await wait_screen("menu"), "nach der Testpartie zurück ins Hauptmenü")


func test_debug_win_and_hotseat() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "speed": "fast"})
	if not check(await wait_screen("game"), "Testpartie direkt gestartet"):
		return
	var gs = _main.get("_game")
	eq(gs.seats.size(), 4, "3 Gegner")
	check(is_equal_approx(gs.bot_delay, float(gs._pace().delay) * 0.5), "Tempo schnell: halbe Pause aus bot_pace")
	# Protokoll und Verlauf: Zeilen mit Wappen, Verlauf per Befehl „history“ (V, Klick, Pausemenü) auf und zu.
	await frames(2)
	gs.game.event.emit("dev_played", {"player": 1, "type": "guard"})
	gs.game.event.emit("ability", {"player": 2})
	check(gs.hud.history.size() >= 2, "Verlauf sammelt Ereignisse")
	eq(str(gs.hud.history[-2].people), gs.game.players[1].people_id, "Protokollzeile mit Wappen des Volks")
	check(str(gs.hud.history[-2].text).contains("Wächter"), "ausgespielte Karte im Verlauf")
	eq(gs.fx.showcase_title(), "Wächter", "ausgespielte Karte groß eingeblendet")
	eq(gs.fx._show_queue.size(), 1, "Fähigkeit wartet, bis die Karte gezeigt wurde")
	var audio = get_node("/root/Audio")
	var snd := "ability_" + str(gs.game.players[2].ability().id)
	var before := int(audio.played.get(snd, 0))
	gs.fx._next_show()
	gs.fx._update_show(0.1)
	gs.fx._update_show(0.1)
	eq(int(audio.played.get(snd, 0)) - before, 1, "Ton der Volksfähigkeit läuft im Spiel genau einmal")
	check(gs.hud.log_texts().size() <= Hud.LOG_LINES, "höchstens %d Zeilen sichtbar" % Hud.LOG_LINES)
	# Das Wappen nennt den Spieler: Sein Name am Zeilenanfang entfällt im Band, der Verlauf behält ihn.
	var anna = gs.game.players[0]
	var line := {"text": "%s würfelt 1 + 5 = 6." % anna.display_name(), "player": 0, "people": anna.people_id}
	line.short = gs.hud._short_log_text(line.text)
	eq(gs.hud._log_band_text(line), "würfelt 1 + 5 = 6.", "Band: ohne den eigenen Namen am Anfang")
	line.short = "Zug 8: %s" % anna.short_name()
	eq(gs.hud._log_band_text(line), line.short, "Band: Zugzeile behält den Namen")
	line.short = "%s zieht 1 Karte von %s." % [gs.game.players[1].people_name(), anna.short_name()]
	eq(gs.hud._log_band_text(line), line.short, "Band: Name eines anderen bleibt stehen")
	for i in 8:
		gs.hud.add_log("Zeile %d" % i, 0, 1)
	eq(gs.hud.log_texts().size(), Hud.LOG_LINES, "Band voll")
	check(not gs.hud.log_texts().has("Zeile 7"), "neue Zeile wartet die Mindestzeit ab")
	press(&"history")
	check(gs.hud.is_history_open(), "Verlauf öffnet")
	press(&"down")
	check(gs.hud.is_history_open(), "Blättern lässt den Verlauf offen")
	press(&"back")
	check(not gs.hud.is_history_open(), "B schließt den Verlauf")
	gs.open_pause(KB)
	eq(gs.pause_menu._widget._title.text, "Pause", "allein am Tisch: Kopf ohne Namen")
	eq(gs.pause_menu._widget.current().get("text"), "Weiter", "„Weiter“ ist vorgewählt")
	gs.pause_menu._widget.select("history")
	press(&"accept")
	check(not gs.is_paused() and gs.hud.is_history_open(), "Pausemenü: Verlauf")
	press(&"accept")
	check(not gs.hud.is_history_open(), "A schließt den Verlauf")
	# Esc ist überall Zurück (Mattis 23.12.); gibt es auf dem Brett nichts abzubrechen, öffnet es die Pause.
	var CT = load("res://scripts/ui/controller_type.gd")
	check(CT.on_board, "auf dem Brett")
	eq(CT.key_label(&"start"), "Tab", "Tastenbild Pause auf dem Brett: Tab")
	eq(CT.key_label(&"back"), "Esc", "Tastenbild Zurück auf dem Brett: Esc")
	check(not gs._esc_backs(KB), "nichts abzubrechen")
	InputRouter.last_key = KEY_ESCAPE
	press(&"back")
	check(gs.is_paused(), "Esc öffnet die Pause, wenn es nichts abzubrechen gibt")
	check(not CT.on_board, "in der Pause: Esc = Zurück")
	eq(CT.key_label(&"back"), "Esc", "Tastenbild Zurück in der Pause: Esc")
	press(&"back")
	check(not gs.is_paused(), "Esc in der Pause: weiter")
	check(CT.on_board, "nach der Pause wieder auf dem Brett")
	_key(KEY_BACKSPACE)
	check(not gs.is_paused(), "Rücktaste öffnet keine Pause")
	InputRouter.last_key = KEY_NONE
	# Optionen aus dem Pausemenü wirken sofort.
	var open_was: bool = gs.hud.open_res
	var hold_was := bool(gs.options.get("hold_to_show", false))
	gs.apply_settings({"open_res": not open_was, "hold_to_show": hold_was, "bot_speed": "normal"})
	eq(gs.hud.open_res, not open_was, "Pause-Optionen: Rohstoffe offen sofort umgestellt")
	gs.apply_settings({"open_res": open_was, "hold_to_show": hold_was, "bot_speed": "normal"})
	gs.open_debug(KB)
	press(&"down")
	press(&"down")
	press(&"accept")
	eq(gs.game.phase, Game.Phase.GAME_OVER, "Testhilfe: Sieg auslösen")
	eq(gs.game.winner, 0, "Sieger ist der Mensch")
	eq(gs.mode, "gameover", "Spielende angezeigt")
	# Siegpause: erst das Brett, A zeigt die Siegtafel mit Aufschlüsselung, erst das nächste A führt zurück.
	check(gs.in_finale(), "Siegpause vor der Siegtafel")
	var won := 0
	for v in gs.game.buildings:
		if int(gs.game.buildings[v].player) == gs.game.winner:
			won += 1
	eq(gs.view.highlight_count(), won, "Gebäude des Siegers hervorgehoben")
	press(&"accept")
	var sums: Array = gs._victory._rows.map(func(r): return int(r.labels[-1].text))
	eq(sums.max(), 0, "Siegtafel zählt die Punkte von 0 hoch")
	gs._victory.show_points(99.0)
	for r in gs._victory._rows:
		eq(int(r.labels[-1].text), int(r.values[-1]), "nach dem Hochzählen steht die Summe")
	check(not gs.in_finale() and gs.mode == "gameover", "A in der Siegpause zeigt die Siegtafel")
	check(gs.hud._overlay.visible and gs.hud._overlay_extra.get_child_count() >= 1, "Siegtafel mit Aufschlüsselung")
	for i in gs.game.players.size():
		eq(int(Hud.vp_breakdown(gs.game, i).total), gs.game.total_vp(i), "Aufschlüsselung ergibt die Summe (Spieler %d)" % i)

	# Revanche: gleiche Plätze und Optionen, neue Partie auf neuer Insel, ohne Vorstellungstafel.
	var old_seats: Array = gs.seats.duplicate(true)
	_main.game_seed = -1
	var old_board: Array = gs.game.board.hexes.map(func(h): return [h.terrain, h.number])
	gs._victory_from = 0
	var t0 := Time.get_ticks_msec()
	press(&"accept")
	for i in 30:
		if _main.get("_game") != gs and _main.get("_game") != null:
			break
		await get_tree().process_frame
	var re = _main.get("_game")
	print("REVANCHE: 1 Tastendruck, %d ms bis zur neuen Partie" % (Time.get_ticks_msec() - t0))
	if check(re != null and re != gs, "Revanche startet eine neue Partie"):
		eq(re.seats, old_seats, "Revanche: gleiche Plätze, Völker und Stufen")
		check(re.game.winner < 0 and re.mode != "intro", "Revanche ohne Vorstellungstafel")
		check(re.game.board.hexes.map(func(h): return [h.terrain, h.number]) != old_board, "Revanche: neue Insel")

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
	# Startwurf: reihum würfeln, ohne Abdeckbild (nichts Geheimes), dann steht die Reihenfolge fest.
	eq(gs.game.phase, Game.Phase.START_ROLL, "Hot-Seat: erst der Startwurf")
	# Vor dem Startwurf stellen sich alle vor; im Hot-Seat bestätigt die Tastatur jeden Platz einzeln.
	eq(gs.mode, "intro", "Hot-Seat: Vorstellung vor dem Startwurf")
	eq(gs.intro.entries.size(), 3, "Vorstellung zeigt alle Plätze")
	eq(str(gs.intro.entries[1].name), "Spieler 2", "Hot-Seat: Standardname")
	check(bool(gs.intro.entries[0].shared), "Hot-Seat: Plätze teilen sich das Gerät")
	eq(str(gs.intro.entries[0].device_text), "teilen sich die Tastatur", "Geteiltes Gerät deutlich genannt")
	await frames(2)  # Hauptmenü erst abbauen lassen, sonst reagiert es noch auf A
	press(&"accept")
	press(&"accept")
	eq(gs.mode, "intro", "Vorstellung: erst nach allen Bestätigungen weiter")
	press(&"accept")
	for k in 120:
		if gs.mode == "rolling":
			break
		await get_tree().process_frame
	eq(gs.mode, "rolling", "Startwurf ohne Abdeckbild")
	await frames(2)  # Hauptmenü erst abbauen lassen, sonst reagiert es noch auf A
	var rolled_by: Array = []
	gs.game.event.connect(func(k, d):
		if k == "start_rolled":
			rolled_by.append(int(d.player)))
	var n := 0
	while gs.game.phase == Game.Phase.START_ROLL and n < 3000:
		n += 1
		if gs.mode == "rolling" or gs.mode == "start_wait":
			press(&"accept")
		await get_tree().process_frame
	check(rolled_by.size() >= 3 and rolled_by.slice(0, 3) == [0, 1, 2], "Startwurf: alle würfeln reihum")
	eq(gs.game.phase, Game.Phase.SETUP_SETTLEMENT, "Startwurf entschieden")
	for k in 600:
		if gs.mode != "start_wait":
			break
		press(&"accept")
		await get_tree().process_frame
	eq(gs.game.active, int(gs.game.turn_order[0]), "Bester Wurf setzt zuerst")
	eq(gs.mode, "cover", "Hot-Seat zeigt Abdeckbild")
	var start_p: int = gs.mode_player
	press(&"accept")
	eq(gs.mode, "board", "Tastatur bestätigt den Platz")
	press(&"accept")  # Siedlung
	check(gs.hud.cue_text().contains("Straße"), "Band fordert jetzt die Straße")
	press(&"accept")  # Straße
	eq(gs.hud.cue_text(), "", "erledigte Aufforderung verschwindet sofort")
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
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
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


# --- Computerzüge mit Bühne, Tafel „Seit deinem Zug“ ------------------------------------------

func test_bot_stage() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "normal"})
	if not check(await wait_screen("game"), "Bühne: Testpartie gestartet"):
		return
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	check(gs._pace_scale() > 0.0, "Bühne: normales Tempo hat Bühnenzeiten")
	var me := Bot.new(5)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	var v: int = g.buildings.keys()[0]
	# Aktionsarten → Banner, Platz und Takt.
	var info: Dictionary = gs.bot_stage_info([["built", {"player": 1, "kind": "settlement", "vertex": v}]])
	check("baut eine Siedlung" in info.items, "Bühne: „baut eine Siedlung“")
	eq(info.target, {"kind": "vertex", "id": v}, "Bühne: Ring am Bauplatz")
	eq(info.pace, "build", "Bühne: Takt Bauen")
	eq(gs.bot_stage_info([["built", {"player": 1, "kind": "road", "edge": 3}]]).pace, "road", "Bühne: Takt Straße")
	eq(gs.bot_stage_info([["bank_trade", {"player": 1, "give": 0, "rate": 4, "get": 2}]]).pace, "bank", "Bühne: Takt Bankhandel (klein)")
	eq(gs.bot_stage_info([["dev_bought", {"player": 2}]]).pace, "dev", "Bühne: Karte kaufen")
	var st: Dictionary = gs.bot_stage_info([["storm", {"player": 2, "hex": 4}], ["stolen", {"player": 2, "victim": 0, "count": 1}]])
	eq(st.pace, "steal", "Bühne: Sturm + Stehlen zeigt den Diebstahl")
	eq(st.target, {"kind": "player", "id": 0}, "Bühne: Ring beim Bestohlenen")
	eq(gs.bot_stage_info([["dev_played", {"player": 1, "type": 0}]]).pace, "dev", "Bühne: Karte ausspielen")
	eq(gs.bot_stage_info([["turn", {"player": 0, "turn": 5}]]).actor, g.prev_in_turn(0), "Bühne: Zugende vor dem Menschen beim Vorgänger")
	# Vorgänger in Zugreihenfolge (nach dem Startwurf), nicht in Sitzreihenfolge.
	var order_saved: Array = g.turn_order.duplicate()
	g.turn_order = [0, 2, 1]
	eq(gs.bot_stage_info([["turn", {"player": 0, "turn": 5}]]).actor, 1, "Bühne: „beendet den Zug“ nennt den Vorgänger in Zugreihenfolge")
	g.turn_order = order_saved
	check(bool(gs.bot_stage_info([["turn", {"player": 2, "turn": 5}]]).get("band", false)), "Bühne: Zugwechsel zum Computer mit Farbband")
	eq(gs.bot_stage_info([["trade_offer", {"from": 1, "to": 2, "give": [1, 0, 0, 0, 0], "want": [0, 1, 0, 0, 0]}]]), {}, "Bühne: Angebot zwischen Computern unsichtbar")
	eq(gs.bot_stage_info([["trade_declined", {"from": 1, "to": 2}]]), {}, "Bühne: Ablehnung zwischen Computern unsichtbar")
	eq(gs.bot_stage_info([["trade_done", {"from": 1, "to": 2, "give": [1, 0, 0, 0, 0], "want": [0, 1, 0, 0, 0]}]]).pace, "trade_bot", "Bühne: Handel zwischen Computern kurz")
	g.event.emit("turn", {"player": 2, "turn": 6})
	check(gs.fx.bot_stage.band_text().contains("ist am Zug"), "Zugwechsel zum Computer: Farbband")
	eq(gs.bot_stage_info([]), {}, "Bühne: ohne Ereignis keine Bühne")
	# Ablauf: Banner und Ring stehen, A geht sofort weiter.
	g.phase = Game.Phase.MAIN
	g.active = 1
	gs._bot_events = [["built", {"player": 1, "kind": "settlement", "vertex": v}]]
	check(gs._stage_bot_action(), "Bühne läuft")
	eq(gs.mode, "bot_show", "Bühne: wartet die Mindestzeit")
	eq(gs.fx.bot_stage.banner_text(), "", "Bühne: kein Banner, das Protokoll oben rechts reicht")
	check(gs.fx.bot_stage.ring_visible(), "Bühne: Ring am Platz")
	check(gs._bot_show_left >= 1.0, "Bühne: Mindestdauer aus balance.json")
	check(gs.hud._prompt.text.contains(gs._name(1)), "Bühne: Hinweiszeile nennt den Handelnden (%s)" % gs.hud._prompt.text)
	press(&"accept")
	check(gs.mode != "bot_show", "A: weiter")
	# Kleine Aktionen desselben Computers bündeln: ein wachsendes Banner, kürzere Zusatzzeit.
	g.active = 1
	gs._bot_events = [["built", {"player": 1, "kind": "road", "edge": 2}]]
	gs._stage_bot_action()
	var t_road: float = gs._bot_show_left
	press(&"accept")
	gs._bot_events = [["bank_trade", {"player": 1, "give": 0, "rate": 4, "get": 2}]]
	gs._stage_bot_action()
	check(gs._bot_show_left < t_road + 0.01, "Bühne: gebündelte Aktion kürzer")
	press(&"accept")
	# Seit deinem Zug: Bauten und Diebstahl der anderen, Tafel vor dem eigenen Wurf, schließt mit A.
	g.players[0].res[0] += 1
	g.players[2].res[0] += 1
	gs._since_reset(0)
	g.event.emit("built", {"player": 1, "kind": "settlement", "vertex": v})
	g.event.emit("built", {"player": 1, "kind": "road", "edge": 2})
	g.players[0].res[0] -= 1
	g.event.emit("stolen", {"player": 2, "victim": 0, "count": 1, "cards": [0]})
	var since: Dictionary = gs.since_board(0)
	eq(since.others.map(func(r): return int(r.player)), [1], "Seit deinem Zug: Zeile für den, der gebaut hat")
	eq(since.me.diff, [-1, 0, 0, 0, 0], "Seit deinem Zug: eigene Bilanz")
	eq(since.me.reasons.map(func(e): return [e.why, e.who]), [["stolen", 2]], "Seit deinem Zug: Grund mit Dieb")
	g.phase = Game.Phase.ROLL
	g.active = 0
	gs.revealed_for = 0
	gs._advance()
	eq(gs.mode, "summary", "Tafel vor dem eigenen Wurf")
	check(gs.fx.bot_stage.summary_text().contains("Seit deinem Zug"), "Tafel: Überschrift")
	check(gs.fx.bot_stage.summary_text().contains("Gestohlen"), "Tafel: Diebstahl bei dir")
	check(gs.fx.bot_stage.summary_text().contains("−1"), "Tafel: verlorene Karte")
	check(not gs.fx.bot_stage.summary_text().contains("·"), "Tafel: Unverändertes bleibt leer")
	await frames(2)
	var head = gs.fx.bot_stage._summary_head
	check(not head._has_emblem(), "Tafel: Band ohne Medaillon")
	var mid: float = gs.fx.bot_stage._summary.get_global_rect().get_center().x
	check(absf(head._title_l.get_global_rect().get_center().x - mid) <= 1.0, "Tafel: Titel mittig über der Tafel")
	check(absf(head.global_position.x + head._band.get_center().x - mid) <= 1.0, "Tafel: Band mittig über der Tafel")
	_face_on_cards(gs.fx.bot_stage._summary, "Tafel")
	var many := {"me": since.me.duplicate(true), "others": []}
	many.me.reasons = range(12).map(func(i): return {"why": "yield", "who": 1, "sum": i, "plus": [1, 1, 0, 0, 0], "minus": [0, 0, 0, 0, 0], "hidden": 0})
	for q in [1, 2]:
		many.others.append({"player": q, "acts": {"city": 2, "settlement": 2, "road": 3, "trade": 4, "dev_bought": 2, "dev_played": 1}, "res": [1, -1, 2, -2, 3], "cards": 3, "vp": 4, "won": ["road", "army"], "lost": []})
	var board = preload("res://scripts/ui/recap_board.gd").new()
	add_child(board)
	board.setup(g, many, gs.fx.bot_stage.short_name, true)
	check(board.intro_seconds() < 0.8, "Einblenden unter 0,8 s (%.2f)" % board.intro_seconds())
	check(board.get_combined_minimum_size().x <= board.WIDTH + 40.0, "Tafel bleibt schmal (%d)" % board.get_combined_minimum_size().x)
	board.queue_free()
	gs.open_pause(KB)
	gs.close_pause()
	eq(gs.mode, "summary", "nach der Pause steht die Tafel noch da")
	press(&"accept")
	eq(gs.mode, "rolling", "A schließt die Tafel, dann wird gewürfelt")
	check(not gs.fx.bot_stage.summary_open(), "Tafel weg")
	eq(gs.since_board(0), {}, "nicht noch einmal")
	# Zugende: Die Merkliste beginnt neu.
	g.turn_order = [0, 1, 2]
	g.event.emit("turn", {"player": 1, "turn": 9})
	check(not gs._since[0].shown and gs.since_board(0).is_empty(), "nach dem eigenen Zugende neu begonnen")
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
	gs.revealed_for = p
	gs.mode_player = p
	gs._trade = {"turn": int(g.turn_number), "player": p, "state": {"net": [-1, 0, 0, 0, 1]}, "res": gs._all_res()}
	gs._player_trade_flow(p)
	var w = gs._widget
	eq([w.give(), w.want()], [give, want], "Handelsfenster zeigt das letzte Angebot")
	eq(w.recipients(), [a], "An alle: nur wer zahlen kann, wird gefragt")
	w.target = b
	press(&"accept")
	eq(g.phase, Game.Phase.MAIN, "zahlungsunfähiger Partner bekommt kein Angebot")
	check(w._msg != "", "der Grund steht im Fenster")
	# Niemand kann zahlen: kein Abschicken, das Fenster bleibt offen.
	g.players[a].res[4] = 0
	g.bank[4] += 1
	w.target = w.ALL
	press(&"accept")
	check(gs._widget == w, "Fenster bleibt offen")
	eq(g.phase, Game.Phase.MAIN, "kein Angebot verschickt")
	_main.queue_free()
	await frames(2)


## Handelsfenster gegen Computer: „An alle“ fragt reihum (wenig Siegpunkte zuerst), nach einer Absage steht das
## Angebot noch da, der Gegenvorschlag gilt sofort mit X, und nach dem Tausch ist die Aktionsleiste zurück.
func test_trade_panel() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": -10, "people": "bergvolk", "bot": true, "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "level": "medium"}], {"start_roll": false, "intro": false})
	await frames(2)
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	gs._bot_token += 1
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.active = 0
	g.turn_number = 5
	g.phase = Game.Phase.MAIN
	g.players[0].res = [2, 2, 2, 0, 0]
	g.players[1].res = [0, 0, 0, 2, 1]
	g.players[2].res = [0, 0, 0, 2, 1]
	gs._clear_interaction()
	gs.revealed_for = 0
	gs._advance()
	await frames(2)
	var asked: Array = []
	g.event.connect(func(kind, d):
		if kind == "trade_offer":
			asked.append(int(d.to)))
	# Ein Angebot, das beide ablehnen: 1 gegen 3.
	gs._trade = {"turn": 5, "player": 0, "state": {"net": [-1, 0, 0, 2, 1]}, "res": gs._all_res()}
	gs._on_main_choice("trade")
	press(&"accept")
	for k in 60:
		await frames(1)
		if gs.mode == "widget" and g.phase == Game.Phase.MAIN:
			break
	eq(asked.size(), 2, "An alle: beide Computer gefragt")
	check(gs._widget is TradePanel, "nach der Absage steht das Handelsfenster wieder da")
	if gs._widget is TradePanel:
		eq(gs._widget.state().net, [-1, 0, 0, 2, 1], "das letzte Angebot bleibt stehen")
		press(&"accept")
		eq(asked.size(), 2, "dasselbe Angebot geht nicht noch einmal raus")
		# Hört ein Computer in diesem Zug nicht mehr zu, zeigt er auch keinen Gegenvorschlag mehr.
		gs._note_answer("trade_declined", {"from": 0, "to": 2, "reason": Bot.REASON_NO_MORE})
		check(gs._trade.state.answers[2].counter.is_empty(), "„handelt nicht mehr“: kein Gegenvorschlag")
		# Gegenvorschlag: vorgegeben, damit der Test nicht an den Werten der Computer hängt.
		gs._widget._answers[1].counter = {"give": [1, 1, 0, 0, 0], "want": [0, 0, 0, 0, 1]}
		gs._widget._open_counter(-1)
		gs._widget._update()
		eq([gs._widget.target, gs._widget.give(), gs._widget.want()], [1, [1, 1, 0, 0, 0], [0, 0, 0, 0, 1]], "der Gegenvorschlag liegt auf dem Tisch")
		press(&"x")
		press(&"accept")
		eq(g.players[0].res, [2, 2, 2, 0, 0], "gerade erst erschienen: kein Tastendruck nimmt ihn an")
		gs._widget._fresh_until = 0
		press(&"x")
		await frames(3)
		eq(g.players[0].res, [1, 1, 2, 0, 1], "Gegenvorschlag mit X angenommen")
		eq(g.players[1].res, [1, 1, 0, 2, 0], "der Computer hat getauscht")
		check(gs._widget == gs._main_bar, "nach dem Tausch: Aktionsleiste")
		check(gs._trade.state.is_empty(), "nach dem Tausch ist das Angebot leer")
		# Esc schließt das Handelsfenster (wie Zurück) und öffnet dabei keine Pause.
		gs._on_main_choice("trade")
		check(gs._widget is TradePanel and gs._esc_backs(KB), "Handelsfenster offen: Esc hat ein Ziel")
		_key(KEY_ESCAPE)
		check(gs._widget == gs._main_bar and not gs.is_paused(), "Esc schließt das Handelsfenster, keine Pause")
		InputRouter.last_key = KEY_NONE
	_main.queue_free()
	await frames(2)


## Gegenvorschläge: Der neue liegt von selbst auf dem Tisch, Geändertes sticht heraus, LB/RB schaltet durch,
## eine eigene Änderung macht daraus wieder ein eigenes Angebot.
func test_trade_counter_view() -> void:
	var partners: Array = []
	for id in [1, 2, 3]:
		partners.append({"id": id, "name": "P%d" % id, "people": "bergvolk", "color": Color.RED, "cap": [3, 3, 3, 3, 3], "can_pay": func(_w): return true})
	var mine := {"give": [2, 0, 0, 0, 0], "want": [0, 1, 0, 0, 0]}
	var st := {"net": [-2, 1, 0, 0, 0], "target": TradePanel.ALL, "answers": {
		1: mine.merged({"reason": "", "counter": {"give": [2, 0, 2, 0, 0], "want": [0, 1, 0, 0, 0]}}),
		2: mine.merged({"reason": "braucht nichts davon", "counter": {}}),
		3: mine.merged({"reason": "", "counter": {"give": [2, 0, 1, 0, 0], "want": [0, 1, 0, 0, 0]}})}}
	var hand := [5, 2, 4, 0, 1]
	var w = TradePanel.new()
	w.setup(hand, partners, st.duplicate(true), {"waiting": 2})
	eq(w.target, TradePanel.ALL, "solange noch einer prüft: mein Angebot")
	w.free()
	w = TradePanel.new()
	w.setup(hand, partners, st.duplicate(true))
	var taken: Array = []
	w.counter_taken.connect(func(to, give, want): taken.append([to, give, want]))
	eq([w.target, w.give()], [3, [2, 0, 1, 0, 0]], "der billigste Gegenvorschlag liegt auf dem Tisch")
	var C = TradePanel.Card
	eq([w._give_cards[0].mark, w._give_cards[2].mark, w._give_cards[4].mark, w._want_cards[1].mark], [C.SAME, C.CHANGED, C.OUT, C.SAME], "nur die Wolle sticht heraus")
	eq([w._give_cards[2].before, w._give_cards[2].after], [4, 3], "Bestand vorher und nachher")
	check(w.tile(2).modulate.a < 1.0 and w.tile(1).modulate.a == 1.0, "wer nichts vorschlägt, tritt zurück")
	check(not w.can_offer() and w._info.text == "", "nur Annehmen ist hell, kein Satz darunter")
	# Kurs unter dem Pfeil: erst, wenn beide Seiten etwas haben.
	var was: Array = w.net.duplicate()
	var rates: Array = []
	for n in [[0, 0, 0, 0, 0], [-1, 0, 0, 0, 0], [0, 2, 0, 0, 0], [-1, 2, 0, 0, 0]]:
		w.net = n
		w._update()
		rates.append(w._rate_label.text)
	eq(rates, ["", "", "", "1 : 2"], "Kurs nur bei Geben und Bekommen")
	w.net = was
	w._update()
	w.handle(&"x")
	eq(taken, [], "im Augenblick des Erscheinens nimmt X nichts an")
	w._fresh_until = 0
	w.handle(&"accept")
	eq(taken, [], "A nimmt nie einen Gegenvorschlag an")
	w.handle(&"rb")
	w.handle(&"rb")
	eq([w.target, w.give()], [1, [2, 0, 2, 0, 0]], "durchgeschaltet: der andere Gegenvorschlag")
	w.handle(&"rb")
	eq([w.target, w.give(), w.counter()], [2, [2, 0, 0, 0, 0], {}], "bei einem ohne Gegenvorschlag: mein Angebot")
	w.handle(&"lb")
	# Wieder geöffnet (Zurück und noch einmal Handeln): derselbe liegt da, mein Angebot ist nicht verloren.
	var again: Dictionary = w.state()
	eq(again.net, [-2, 1, 0, 0, 0], "mein Angebot bleibt gemerkt")
	w.free()
	w = TradePanel.new()
	w.setup(hand, partners, again)
	w.counter_taken.connect(func(to, give, want): taken.append([to, give, want]))
	eq([w.target, w.give()], [1, [2, 0, 2, 0, 0]], "nach dem Öffnen derselbe Gegenvorschlag")
	w.handle(&"down")
	eq([w.target, w.give(), w.counter(), w.can_offer()], [1, [2, 0, 1, 0, 0], {}, true], "eigene Änderung: mein Angebot, ausgehend vom Angezeigten")
	w._pick(1)
	w._update()
	w.handle(&"x")
	eq(taken, [[1, [2, 0, 2, 0, 0], [0, 1, 0, 0, 0]]], "X nimmt genau das Angezeigte an")
	w.free()
	# Esc/Zurück (Mattis 24.12.): zuerst den Gegenvorschlag weglegen, dann schließt es das Handelsfenster.
	w = TradePanel.new()
	w.setup(hand, partners, st.duplicate(true))
	var closed := [0]
	w.cancelled.connect(func(): closed[0] += 1)
	check(not w.counter().is_empty() and w.backs(), "Gegenvorschlag liegt da, Zurück wirkt")
	w.handle(&"back")
	eq([w.give(), w.counter(), closed[0]], [[2, 0, 0, 0, 0], {}, 0], "Zurück legt den Gegenvorschlag weg: mein Angebot")
	w.handle(&"back")
	eq(closed[0], 1, "noch einmal Zurück schließt das Handelsfenster")
	w.free()


## Aktionsleiste: Zustand der Schaltfläche (enabled, reason, block).
func _bar_item(gs, id) -> Dictionary:
	var w = gs._widget
	if w == null or w.get("_items") == null:
		return {}
	for it in w._items:
		if it.id == id:
			return it
	return {}


## Fehlerbericht Mattis: „Nach dem Handeln kann man nicht die Sachen bauen, die durch den Handel möglich
## wurden“ / „Ich habe Rohstoffe, kann aber nicht bauen“. Nach Bank-, Spielerhandel, Erfindung und Monopol
## wird die Aktionsleiste neu berechnet und das Bauen klappt per A; scheitert es an etwas anderem als
## Rohstoffen (kein Platz, alle gebaut), steht das auf der Schaltfläche und A/Klick zeigt den Grund.
func test_build_after_trade() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "waldlaeufer"}, {"device": KB, "people": "bergvolk"}], {})
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.MAIN
	g.turn_number = 5
	var p: int = g.active
	var o: int = 1 - p
	for i in 2:
		for r in Res.COUNT:
			g.bank[r] += g.players[i].res[r]
			g.players[i].res[r] = 0
	# Ein freier Siedlungsplatz an eigener Straße.
	var spot := -1
	for v in g.board.vertices.size():
		if g._distance_ok(v) and not g._touches_own_road(o, v):
			spot = v
			break
	g.roads[g.board.vertices[spot].edges[0]] = p
	check(g.valid_settlement_spots(p).has(spot), "Testplatz gültig")
	var give_res := 4  # Erz
	var rate: int = g.trade_rate(p, give_res)
	g.players[p].res = [1, 1, 1, 0, rate * 2]
	gs.revealed_for = p
	gs._advance()
	await frames(2)
	var it := _bar_item(gs, "settlement")
	eq(it.get("enabled"), false, "vor dem Handel: Siedlung gesperrt (Getreide fehlt)")
	eq(str(it.get("block", "")), "", "fehlende Rohstoffe: kein Kurzgrund, die Kosten zeigen es")
	# Bankhandel über die Oberfläche: Erz abgeben, Getreide bekommen.
	gs._on_main_choice("trade_menu")
	eq(gs._widget.target, TradePanel.BANK, "Bank gewählt, wenn ein Tausch möglich ist")
	# Ohne Auswahl bleibt die Zeile unter den Karten leer, für jeden Partner, und A schickt nichts ab.
	var w = gs._widget
	await frames(2)
	var empty_rect: Rect2 = w._offer_btn.get_global_rect()
	for k in w._ids().size():
		eq([w._info.text, w.can_offer()], ["", false], "keine Aufforderung ohne Auswahl (Partner %d)" % w.target)
		press(&"rb")
	press(&"accept")
	eq([w._info.text, gs._widget == w], ["", true], "A ohne Auswahl: Fenster bleibt, kein Text")
	for k in 3:
		press(&"right")
	press(&"up")
	await frames(2)
	eq([w._info.text, w._offer_label.text], ["", "Tauschen"], "gültige Auswahl: Karten und Knopf genügen, kein Satz")
	eq(w._offer_btn.get_global_rect(), empty_rect, "Knopf springt nicht, wenn etwas gewählt ist")
	eq(gs._widget.give()[give_res], rate, "Gib-Menge passt sich dem Kurs an")
	# Mehrfachtausch: noch einmal hoch = doppelt, ein drittes Mal reicht das Erz nicht.
	press(&"up")
	eq([w.give()[give_res], w.want()[3]], [rate * 2, 2], "zweimal hoch: doppelter Tausch")
	press(&"up")
	eq([w.give()[give_res], w.want()[3]], [rate * 2, 2], "dreimal geht nicht")
	press(&"accept")
	await frames(2)
	eq(g.players[p].res, [1, 1, 1, 2, 0], "Bankhandel ausgeführt (zweifach)")
	it = _bar_item(gs, "settlement")
	eq(it.get("enabled"), true, "nach dem Bankhandel: Siedlung baubar")
	gs._widget.select("settlement")
	press(&"accept")
	eq(gs.mode, "board", "Siedlung: Platzwahl offen")
	gs._board_sel = spot
	press(&"accept")
	await frames(2)
	check(g.buildings.has(spot) and int(g.buildings[spot].player) == p, "Siedlung nach dem Bankhandel gebaut")
	# Spielerhandel: 1 Erz gegen 1 Getreide, danach ist Karte kaufen möglich.
	g.players[p].res = [0, 0, 1, 0, 1]
	g.players[o].res = [0, 0, 0, 2, 0]
	gs._advance()
	await frames(2)
	eq(_bar_item(gs, "dev").get("enabled"), false, "vor dem Spielerhandel: Karte kaufen gesperrt")
	gs._on_main_choice("trade")
	for cmd in [&"left", &"up", &"right", &"right", &"right", &"right", &"up", &"accept"]:
		press(cmd)
	for k in 8:
		if g.phase == Game.Phase.MAIN and gs.mode == "widget" and _bar_item(gs, "dev").has("id"):
			break
		await frames(2)
		press(&"accept")
	await frames(2)
	eq(g.phase, Game.Phase.MAIN, "Spielerhandel abgeschlossen")
	eq(g.players[p].res, [0, 0, 1, 1, 0], "Spielerhandel ausgeführt")
	g.players[p].res = [0, 0, 1, 1, 1]
	gs._advance()
	await frames(2)
	eq(_bar_item(gs, "dev").get("enabled"), true, "nach dem Spielerhandel: Karte kaufen möglich")
	# Erfindung und Monopol: danach ist die Stadt baubar.
	var city_cost: Array = g.cost_of(p, "city")
	g.players[p].res = [0, 0, 0, maxi(0, int(city_cost[3]) - 2), int(city_cost[4])]
	g.players[o].res = [0, 0, 0, 2, 0]
	g.players[p].dev_cards.append({"type": "monopoly", "turn": 0})
	g.players[p].dev_played_this_turn = false
	gs._do(g.play_dev("monopoly", {"res": 3}))
	await frames(2)
	if gs.mode == "cover":
		press(&"accept")
		await frames(2)
	eq(g.players[p].res[3], int(city_cost[3]), "Monopol: Getreide erhalten")
	var city_ok: bool = not g.valid_city_spots(p).is_empty() and g.players[p].cities_left > 0
	check(city_ok, "Testlage: Stadt nach Regeln baubar")
	eq(_bar_item(gs, "city").get("enabled"), city_ok, "nach dem Monopol: Stadt so baubar wie die Regeln es sagen (%s, mode %s, res %s)" % [str(_bar_item(gs, "city")), gs.mode, str(g.players[p].res)])
	# Gesperrt trotz Rohstoffen: Kurzgrund auf der Schaltfläche, A zeigt den Grund.
	g.players[p].cities_left = 0
	g.players[p].res = city_cost.duplicate()
	gs._advance()
	await frames(2)
	it = _bar_item(gs, "city")
	eq(it.get("enabled"), false, "alle Städte gebaut: Stadt gesperrt")
	eq(str(it.get("block", "")), "alle gebaut", "Kurzgrund „alle gebaut“ auf der Schaltfläche")
	check(gs._widget._row.get_child(gs._widget._items.find(it)).find_child("Block", true, false) != null, "Band „alle gebaut“ ist sichtbar")
	gs._widget.select("city")
	press(&"accept")
	check(gs.hud._toast.visible and gs.hud._toast.text.contains("alle"), "A auf gesperrte Stadt: Grund als Meldung (%s)" % gs.hud._toast.text)
	eq(gs.mode, "widget", "Aktionsleiste bleibt")
	_main.queue_free()
	await frames(2)


## Rückgängig über die Oberfläche: B (= Rechtsklick) und Knopf „Zurück“ nehmen Bauen und Bankhandel zurück,
## Brett und Zustand sind danach exakt wie vorher; der Knopf steht immer am selben Platz.
func test_undo_ui() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "waldlaeufer"}, {"device": KB, "people": "bergvolk"}], {})
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	check(g.undo_enabled, "Spielbildschirm schaltet Rückgängig ein")
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.MAIN
	g.turn_number = 5
	var p: int = g.active
	# Eine eigene Siedlung, damit Straßen Platz haben (die Aufbauphase wartet noch auf den Startwurf).
	for v in g.board.vertices.size():
		if g._distance_ok(v):
			g.buildings[v] = {"player": p, "city": false}
			break
	g.players[p].res = [4, 4, 1, 1, 0]
	gs.revealed_for = p
	gs._advance()
	await frames(2)
	var undo_it := _bar_item(gs, "undo")
	eq(undo_it.get("enabled"), false, "am Zuganfang: Zurück gesperrt")
	var idx: int = gs._widget._items.find(undo_it)
	var rect0: Rect2 = gs._widget._row.get_child(idx).get_global_rect()
	var pieces0: int = gs.view.piece_count()
	var h0: String = SaveGame.state_hash(g)
	press(&"back")
	await frames(1)
	eq(SaveGame.state_hash(g), h0, "B ohne Aktion ändert nichts")
	# Straße über die Leiste bauen, dann mit B zurücknehmen.
	gs._widget.select("road")
	press(&"accept")
	eq(gs.mode, "board", "Straße: Platzwahl offen")
	gs._board_sel = int(g.valid_road_spots(p)[0])
	press(&"accept")
	await frames(2)
	eq(gs.view.piece_count(), pieces0 + 1, "Straße steht")
	undo_it = _bar_item(gs, "undo")
	eq(undo_it.get("enabled"), true, "nach dem Bauen: Zurück aktiv")
	eq(gs._widget._items.find(undo_it), idx, "Zurück am selben Platz")
	eq(gs._widget._row.get_child(idx).get_global_rect(), rect0, "Knopf bewegt sich nicht")
	press(&"back")
	await frames(2)
	eq(SaveGame.state_hash(g), h0, "B: Zustand exakt wie vor der Straße")
	eq(gs.view.piece_count(), pieces0, "Straße vom Brett verschwunden")
	eq(gs.mode, "widget", "zurück in der Aktionsleiste")
	check(gs.hud.history[-1].text.contains("nimmt die Straße zurück"), "Protokoll: Straße zurückgenommen")
	# Bankhandel über die Oberfläche, Rücknahme per Knopf „Zurück“.
	var rate: int = g.trade_rate(p, 0)
	gs._on_main_choice("trade_menu")
	eq(gs._widget.target, TradePanel.BANK, "Bank gewählt, wenn ein Tausch möglich ist")
	for k in 4:
		press(&"right")
	press(&"up")
	eq(gs._widget.give()[0], rate, "Gib-Menge passt sich dem Kurs an")
	press(&"accept")
	await frames(2)
	eq(g.players[p].res[4], 1, "Bankhandel ausgeführt")
	gs._widget.select("undo")
	press(&"accept")
	await frames(2)
	eq(SaveGame.state_hash(g), h0, "Knopf Zurück: Bankhandel zurückgenommen")
	eq(g.players[p].res[0], 4, "Holz wieder da (%d:1)" % rate)
	# Karte kaufen deckt etwas auf: danach nichts mehr zurück.
	g.players[p].res = [4, 4, 1, 1, 1]
	gs._advance()
	await frames(2)
	gs._on_main_choice("road")
	gs._board_sel = int(g.valid_road_spots(p)[0])
	press(&"accept")
	await frames(2)
	gs._on_main_choice("dev")
	await frames(2)
	if gs.mode == "cover":
		press(&"accept")
		await frames(2)
	eq(_bar_item(gs, "undo").get("enabled"), false, "nach dem Kartenziehen: Zurück gesperrt")
	var h1: String = SaveGame.state_hash(g)
	press(&"back")
	await frames(1)
	eq(SaveGame.state_hash(g), h1, "B nach Kartenziehen ändert nichts")
	_main.queue_free()
	await frames(2)


# --- Zu zweit an einem Controller (2 Menschen, 1 Gerät, Rest Computer) -----------------------

func test_duo_build_and_lobby() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var b: Array = TestSetup.build(3, {"mode": "duo", "opponents": 2, "people": "bergvolk", "people2": "seefahrerbund"}, rng)
	var seats: Array = b[0]
	eq(seats.size(), 4, "zu zweit + 2 Computer = 4 Plätze")
	eq([seats[0].people, seats[1].people], ["bergvolk", "seefahrerbund"], "beide gewählten Völker")
	check(seats[0].device == 3 and seats[1].device == 3 and not seats[0].bot and not seats[1].bot, "beide Menschen am selben Gerät")
	check(seats[2].bot and seats[3].bot, "Rest sind Computer")
	check(not b[1].test and b[1].menu_return, "echte Partie ohne Testhilfen, zurück ins Hauptmenü")
	var b1: Array = TestSetup.build(3, {"mode": "duo", "opponents": 1}, rng)
	eq(b1[0].size(), 3, "mindestens 3 Plätze")
	var same: Array = TestSetup.build(3, {"mode": "duo", "opponents": 1, "people": "bergvolk", "people2": "bergvolk"}, rng)
	var named: Array = TestSetup.build(3, {"mode": "duo", "opponents": 1, "name": "Anna"}, rng)
	eq([str(named[0][0].name), str(named[0][1].name), str(named[0][2].name)], ["Anna", "Spieler 2", ""], "Testpartie: Namen in den Plätzen")
	check(same[0][0].people != same[0][1].people, "zwei Menschen nie mit demselben Volk")
	# Einstellungstafel: Zeile „Volk Spieler 2“ nur im Modus zu zweit, Gegner dort 1 oder 2.
	var t = TestSetup.new()
	t.setup({"mode": "duo", "opponents": 3})
	check(t.rows().has("people2"), "Volk Spieler 2 wählbar")
	t.setup({"mode": "bots"})
	check(not t.rows().has("people2"), "allein: keine zweite Volkszeile")
	t._index = 0
	t.handle(&"right")
	eq(t.values.mode, "duo", "Modus zu zweit")
	check(int(t.values.opponents) in [1, 2], "zu zweit: 1 oder 2 Computer")
	t.free()

	# Lobby nach „Neues Spiel“ mit 1 Controller und 2 Spielern: zwei Plätze am selben Gerät, die nacheinander
	# wählen (erster offener Platz).
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	lobby.start_requested.connect(func(s2, _o): started.append(s2))
	lobby.apply_plan(1, 2, 0)
	eq(lobby._seats.size(), 2, "Plan 1 Controller / 2 Spieler: zwei Plätze gleich belegt")
	check(lobby._seats[0].device == 0 and lobby._seats[1].device == 0, "beide Plätze am Gerät, das „Weiter“ drückte")
	# Noch nicht bereit: ⯅ öffnet die Namenstafel; Name tippen und übernehmen.
	lobby.handle_pressed(0, &"up")
	check(lobby.is_naming(), "⯅ öffnet die Namenstafel")
	eq(lobby.seat_name(0), "Spieler 1", "Vorschlag Spieler 1")
	lobby.handle_pressed(1, &"accept")
	eq(lobby._seats.size(), 3, "anderes Gerät tritt bei, während die Eingabe offen ist")
	lobby.handle_pressed(1, &"back")
	eq(lobby._seats.size(), 2, "und verlässt seinen Platz wieder")
	for k in "Anna":
		lobby.name_entry(0).press(k)
	lobby.handle_pressed(0, &"start")
	check(not lobby.is_naming(), "Start übernimmt den Namen")
	eq(lobby.seat_name(0), "Anna", "Name in der Lobby")
	lobby.handle_pressed(0, &"up")
	for k in 5:
		lobby.handle_pressed(0, &"back")
	check(not lobby.is_naming(), "B auf leerem Feld schließt ohne Änderung")
	eq(lobby.seat_name(0), "Anna", "abgebrochen: Name bleibt")
	lobby.handle_pressed(0, &"accept")
	check(lobby._seats[0].locked and not lobby._seats[1].locked, "A meldet den ersten Platz bereit")
	var idx_before: int = lobby._seats[1].idx
	lobby.handle_pressed(0, &"right")
	check(lobby._seats[1].idx != idx_before, "Links/Rechts wählt danach das Volk des zweiten Platzes")
	lobby.handle_pressed(0, &"accept")
	check(lobby._seats[1].locked, "A meldet den zweiten Platz bereit")
	# Bereit: Platz 1 stellt mit ⯅ das Tempo der Computer ein (reihum); die Brettgröße kommt aus „Neues Spiel“.
	var sp: String = lobby.get_options().speed
	lobby.handle_pressed(0, &"up")
	check(lobby.get_options().speed != sp, "⯅ ändert das Tempo der Computer")
	for k in Settings.BOT_SPEEDS.size() - 1:
		lobby.handle_pressed(0, &"up")
	eq(lobby.get_options().speed, sp, "⯅ läuft reihum zurück")
	var bd: String = lobby.get_options().board
	lobby.handle_pressed(0, &"right")
	eq(lobby.get_options().board, bd, "⯈ ändert die Brettgröße nicht (sie steht in „Neues Spiel“)")
	lobby.handle_pressed(0, &"left")
	lobby.handle_pressed(0, &"x")
	lobby.handle_pressed(0, &"start")
	if check(started.size() == 1, "Lobby startet mit 2 Menschen + 1 Computer"):
		var humans := 0
		for st in started[0]:
			if not st.bot:
				humans += 1
				eq(st.device, 0, "Mensch am Controller 0")
		eq(humans, 2, "zwei Menschen")
		eq(started[0].size(), 3, "drei Plätze")
		eq([str(started[0][0].name), str(started[0][1].name), str(started[0][2].name)], ["Anna", "Spieler 2", ""], "Namen an die Partie (Computer ohne Namen)")
	lobby.queue_free()
	# Plan mit 2 Controllern und 3 Spielern: das erste Gerät bekommt zwei Plätze, das zweite einen.
	var l2 = LobbyScript.new()
	add_child(l2)
	l2.apply_plan(2, 3, 0)
	l2.handle_pressed(1, &"accept")
	var per := {}
	for st in l2._seats:
		per[st.device] = int(per.get(st.device, 0)) + 1
	eq(per, {0: 2, 1: 1}, "3 Spieler auf 2 Controllern: 2 + 1")
	l2.queue_free()
	await test_lobby_seat_switch()


## K-02/K-03: Mehrere Spieler an einem Controller wechseln mit ⯆ zwischen ihren Plätzen und einem freien Platz,
## dort fügt A einen weiteren Spieler hinzu. Der Platz, der gerade einstellt, ist eingerahmt, die anderen gedimmt.
func test_lobby_seat_switch() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	lobby.apply_plan(1, 2, 0)
	await frames(2)
	var cards: Array = lobby._cards
	var framed := func() -> Array:
		var out: Array = []
		for i in cards.size():
			if cards[i].focused:
				out.append(i)
		return out
	# Tempo: Der Pfeil steht erst da, wenn Platz 1 bereit ist, und verschiebt nichts.
	var places := func() -> Array: return [lobby._option_label, lobby._speed_arrow, lobby._goal_label].map(func(l): return l.get_global_rect())
	var at: Array = places.call()
	eq(lobby._speed_arrow.modulate.a, 0.0, "Platz 1 wählt noch: kein Pfeil am Tempo")
	lobby._seats[0].locked = true
	lobby._refresh()
	await frames(2)
	eq(lobby._speed_arrow.modulate.a, 1.0, "Platz 1 bereit: Pfeil am Tempo")
	eq([places.call(), lobby._who_label.text], [at, ""], "nichts rückt, kein Satz daneben")
	lobby._seats[0].locked = false
	lobby._refresh()
	await frames(2)
	eq(lobby.editing_seat(0), 0, "zuerst stellt Platz 1 ein")
	eq(framed.call(), [0], "Platz 1 eingerahmt")
	eq(cards[0].device.get_theme_color("font_color"), UITheme.GOLD, "Platz 1: Gerätezeile in Gold")
	check(cards[1].device.get_theme_color("font_color") != UITheme.GOLD, "Platz 2: Gerätezeile leise")
	eq(cards[0].device.text, cards[1].device.text, "nur das Gerät, der Rahmen sagt den Rest")
	check(cards[1].panel.modulate.a < 1.0, "Platz 2 wartet gedimmt")
	lobby.handle_pressed(0, &"down")
	eq([lobby.editing_seat(0), framed.call()], [1, [1]], "⯆: Platz 2 stellt ein, eingerahmt")
	check(cards[0].panel.modulate.a < 1.0 and is_equal_approx(cards[1].panel.modulate.a, 1.0), "jetzt Platz 1 gedimmt")
	var idx0: int = lobby._seats[0].idx
	var idx1: int = lobby._seats[1].idx
	lobby.handle_pressed(0, &"right")
	check(lobby._seats[1].idx != idx1 and lobby._seats[0].idx == idx0, "⯈ wechselt das Volk des gewählten Platzes")
	lobby.handle_pressed(0, &"accept")
	check(lobby._seats[1].locked and not lobby._seats[0].locked, "A meldet den gewählten Platz bereit")
	eq(lobby.editing_seat(0), 0, "danach geht es beim offenen Platz weiter")
	# Freier Platz: ⯆ bis dorthin, A fügt einen Spieler an diesem Controller hinzu.
	lobby.handle_pressed(0, &"down")
	lobby.handle_pressed(0, &"down")
	eq(lobby.editing_seat(0), -2, "⯆ erreicht den freien Platz")
	eq(framed.call(), [2], "freier Platz eingerahmt")
	check(cards[2].empty_btns.visible, "freier Platz: Knöpfe „+ Spieler“ und „+ Computer“")
	lobby.handle_pressed(0, &"right")
	eq(lobby._seats.size(), 2, "auf dem freien Platz ändert ⯈ nichts")
	lobby.handle_pressed(0, &"back")
	eq([lobby._seats.size(), lobby.editing_seat(0)], [2, 0], "B kehrt zurück, nichts hinzugefügt")
	lobby.handle_pressed(0, &"down")
	lobby.handle_pressed(0, &"down")
	lobby.handle_pressed(0, &"accept")
	eq(lobby._seats.size(), 3, "A fügt den Spieler hinzu")
	check(int(lobby._seats[2].device) == 0 and not lobby._seats[2].get("bot", false), "neuer Mensch am selben Controller")
	eq([lobby.editing_seat(0), framed.call()], [2, [2]], "der neue Platz stellt gleich ein")
	lobby.handle_pressed(0, &"accept")
	lobby.handle_pressed(0, &"accept")
	check(lobby._seats[0].locked and lobby._seats[2].locked, "alle drei bereit")
	eq(framed.call(), [], "alle bereit: kein Rahmen mehr")
	# Ein Gerät allein: kein Rahmen, ⯆ führt aber auch dort auf einen freien Platz.
	var l3 = LobbyScript.new()
	add_child(l3)
	l3.apply_plan(1, 1, 0)
	await frames(1)
	var solo: bool = l3._cards[0].focused
	check(not solo, "ein Spieler am Gerät: kein Rahmen")
	l3.handle_pressed(0, &"down")
	l3.handle_pressed(0, &"accept")
	eq(l3._seats.size(), 2, "auch allein: ⯆ und A fügt einen zweiten Spieler hinzu")
	l3.queue_free()
	lobby.queue_free()
	await frames(1)


func test_duo_full_game() -> void:
	await _new_main()
	if not check(await wait_screen("menu"), "Hauptmenü erreicht (zu zweit)"):
		return
	# Zu zweit an einem Controller: in der Testpartie-Tafel (--dev) Modus „zu zweit“ wählen.
	press(&"up")
	press(&"up")
	press(&"accept")
	var menu = _main.get("_menu_layer").get_child(0)
	eq(menu.page, "test", "Testpartie-Tafel offen")
	menu._widget.values.mode = "duo"
	menu._widget.values.opponents = 2
	# Namen über die Tafel: Zeile „Name Spieler 1“ öffnet die Bildschirmtastatur.
	var tw = menu._widget
	tw._index = tw.rows().find("name")
	press(&"accept")
	check(tw.is_naming(), "Tafel zu zweit: Namenstafel offen")
	for k in "Anna":
		tw._editor.press(k)
	press(&"start")
	eq(tw.name_for("name"), "Anna", "Name Spieler 1 übernommen")
	tw.values.name2 = "Ben"
	tw._index = tw.rows().find("start")
	press(&"accept")
	if not check(await wait_screen("game"), "Partie zu zweit startet aus dem Hauptmenü"):
		return
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	Engine.time_scale = 4.0
	eq(gs.seats.size(), 4, "2 Menschen + 2 Computer")
	check(not gs.is_bot(0) and not gs.is_bot(1) and gs.is_bot(2) and gs.is_bot(3), "Plätze 1 und 2 Menschen")
	check(not gs.is_test(), "keine Testhilfen zu zweit")
	# Vorstellung vor dem Startwurf: Namen, Völker und der geteilte Controller.
	eq(gs.mode, "intro", "zu zweit: Vorstellung vor dem Startwurf")
	if gs.intro != null:
		var e: Array = gs.intro.entries
		eq([str(e[0].name), str(e[1].name), str(e[2].name)], ["Anna", "Ben", "Computer"], "Vorstellung: Namen")
		check(bool(e[0].shared) and bool(e[1].shared) and not bool(e[2].shared), "Vorstellung: zwei teilen sich ein Gerät")
		check(str(e[0].device_text).begins_with("teilen sich"), "Vorstellung: „teilen sich …“ (%s)" % e[0].device_text)
	eq(gs.hud.player_name(0), "Anna", "hud.player_name: Mensch")
	eq(gs.hud.player_name(2), "Computer – %s" % gs.game.players[2].people_name(), "hud.player_name: Computer nach Volk")
	eq(gs.game.players[1].display_name(), "Ben – %s" % gs.game.players[1].people_name(), "voller Name mit Volk")
	var cover_named := false
	var me := Bot.new(77)
	var covers := {}
	var offer_covers := 0
	var offers_open := 0
	var offers_answered := 0
	var discard_covers := {}
	var peeked := false
	var did_offer := false
	var did_seven := false
	var seven_active := -1
	var bot_kind_checked := false
	var bot_answered := -1
	var extra_covers := 0
	var discarded := {}
	var du_checks := 0
	var du_wrong := 0
	# Volksfähigkeit: Ringe an den Tafeln stimmen mit dem Spiel, das Aufleuchten kommt nie hinter dem Abdeckbild.
	var ring_wrong := 0
	var flashes := [0, 0]
	gs.hud.ability_ready.connect(func(_p):
		flashes[0] += 1
		flashes[1] += 1 if gs.hud.overlay_visible() else 0)
	gs.game.event.connect(func(kind, d):
		if kind == "discarded":
			discarded[int(d.player)] = true
		if kind in ["trade_done", "trade_declined"] and not gs.is_bot(int(d.from)) and gs.is_bot(int(d.to)):
			bot_answered = int(d.from))
	var frame := 0
	while gs.game.phase != Game.Phase.GAME_OVER and frame < FRAME_CAP:
		frame += 1
		await get_tree().process_frame
		var g = gs.game
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"bot":
				if gs.revealed_for >= 0:
					peeked = true
				if not bot_kind_checked and gs.is_bot(gs.mode_player):
					bot_kind_checked = true
					eq(gs._kind_for(gs.mode_player), InputRouter.device_kind(int(gs.seats[0].device)), "zu zweit: Tastenbilder beim Computerzug vom Gerät der Menschen")
			"cover":
				check(gs.mode_player in [0, 1], "Abdeckbild nur für Menschen")
				if gs.revealed_for >= 0:
					peeked = true
				covers[gs.mode_player] = true
				if bot_answered >= 0 and gs.mode_player == bot_answered and g.active == bot_answered and g.phase == Game.Phase.MAIN:
					extra_covers += 1
				bot_answered = -1
				if gs.hud._overlay_title.text.begins_with(gs.game.players[gs.mode_player].display_name()) or gs.hud._overlay_title.text.contains(gs.game.players[gs.mode_player].display_name()):
					cover_named = true
				if g.phase == Game.Phase.TRADE_PENDING:
					offer_covers += 1
				if g.phase == Game.Phase.DISCARD:
					discard_covers[gs.mode_player] = true
				press(&"accept")
				check(gs.revealed_for == gs.mode_player or gs.mode != "cover", "A deckt die Karten des richtigen Spielers auf")
			"board":
				if gs._board_sel >= 0:
					press(&"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling":
				if not did_seven and g.active in [0, 1] and g.turn_number > 4:
					did_seven = true
					seven_active = int(g.active)
					# Beide Menschen sicher über ihre Abwurfgrenze (Völker haben eigene Grenzen, z. B. erst ab 11).
					for h in [0, 1]:
						while g.players[h].card_count() <= g.discard_limit(h):
							g.debug_give(h, 1)
					gs.forced_roll = 7
				press(&"accept")
			"offer":
				var to := int(g.pending_trade.to)
				if gs._shared_device(to):
					eq(gs.revealed_for, to, "Empfänger sieht beim Angebot seine eigenen Karten")
					if gs.hud.open_res:
						offers_open += 1
						check(gs.hud._hand_dev_hidden or g.players[to].dev_cards.is_empty(), "Angebot ohne Abdeckbild: Entwicklungskarten des Empfängers verdeckt")
				offers_answered += 1
				press(&"accept" if g.trade_target_can_pay() else &"back")
			"widget":
				bot_answered = -1
				if g.phase == Game.Phase.MAIN and g.active in [0, 1]:
					du_checks += 1
					if not _du_follows(gs, int(g.active)):
						du_wrong += 1
					for p in g.players:
						var ring = gs.hud._players_row.get_child(p.index).get_node("AbilityMark")
						ring_wrong += 0 if ring.charge == p.ability_charge else 1
				if g.phase == Game.Phase.MAIN and g.active in [0, 1] and not did_offer:
					var other := 1 - int(g.active)
					var give := Res.empty()
					var want := Res.empty()
					for r in Res.COUNT:
						if g.players[g.active].res[r] > 0 and give.max() == 0:
							give[r] = 1
					for r in Res.COUNT:
						if g.players[other].res[r] > 0 and give[r] == 0 and want.max() == 0:
							want[r] = 1
					if give.max() > 0 and want.max() > 0:
						did_offer = true
						gs._do(g.propose_trade(other, give, want))
						continue
				me.step(g)
				gs._advance()
	Engine.time_scale = 1.0
	eq(gs.game.phase, Game.Phase.GAME_OVER, "Partie zu zweit läuft bis zum Sieg (%d Frames)" % frame)
	check(covers.has(0) and covers.has(1), "Abdeckbild vor dem Zug beider Menschen")
	# Rohstoffe offen (Vorgabe): Am Angebot ist nichts geheim, der andere Mensch antwortet ohne Abdeckbild.
	check(did_offer and offer_covers == 0 and offers_open >= 1, "Angebot an den anderen Menschen ohne Abdeckbild (Rohstoffe offen; %d Abdeckbilder)" % offer_covers)
	check(cover_named, "Abdeckbild nennt Name und Volk („Anna – …“)")
	check(offers_answered >= 1, "Angebot beantwortet")
	eq(extra_covers, 0, "zu zweit: kein Abdeckbild, wenn ein Computer das Angebot des Menschen am Zug beantwortet")
	check(did_seven and discarded.has(0) and discarded.has(1), "Abwurf bei 7: beide Menschen werfen nacheinander ab (sieben %s aktiv %d abgeworfen %s)" % [did_seven, seven_active, discarded.keys()])
	# Wer gewürfelt hat, sieht seine Karten schon; der andere Mensch bekommt vor dem Abwurf ein Abdeckbild.
	check(seven_active >= 0 and not discard_covers.has(1 - seven_active), "Abwurf des anderen Menschen ohne Abdeckbild (Rohstoffe offen)")
	check(not peeked, "zwischen den Menschen und bei Computerzügen bleiben die Karten verdeckt")
	check(du_checks > 0 and du_wrong == 0, "„Du“-Schild und Hand-Medaillon beim Menschen am Zug (%d von %d falsch)" % [du_wrong, du_checks])
	check(flashes[0] > 0 and flashes[1] == 0, "Fähigkeit leuchtet auf, nie hinter dem Abdeckbild (%d-mal, %d verdeckt)" % flashes)
	eq(ring_wrong, 0, "Laderinge aller Tafeln stimmen")
	print("ZU ZWEIT Sieger: %s nach %d Zügen" % [gs.game.players[gs.game.winner].display_name(), gs.game.turn_number])
	await frames(2)
	press(&"accept")  # Siegpause überspringen
	gs._victory_from = 0
	press(&"right")
	press(&"accept")
	check(await wait_screen("menu"), "nach der Partie zu zweit zurück ins Hauptmenü")


## „Seit deinem Zug“: Profilbild auf Höhe der Kartenmitte.
func _face_on_cards(root: Node, what: String) -> void:
	var face = root.find_child("Profilbild", true, false)
	var column = root.find_child("Karte0", true, false)
	if check(face != null and column != null, what + ": Profilbild und Karten da"):
		var a: float = face.get_child(0).get_global_rect().get_center().y
		var b: float = column.get_child(0).get_global_rect().get_center().y
		check(absf(a - b) <= 1.0, "%s: Profilbild auf Kartenmitte (%.1f / %.1f)" % [what, a, b])


## Zu zweit an einem Gerät: „Seit deinem Zug“ steht im Abdeckbild, eine Bestätigung bis zum Wurf.
func test_duo_cover_summary() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "duo", "opponents": 2, "speed": "normal"})
	if not check(await wait_screen("game"), "Zu zweit (Tafel im Abdeckbild): Partie gestartet"):
		return
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	check(gs._shared_device(0) and gs._shared_device(1), "Zu zweit: ein Gerät für beide Menschen")
	check(gs._pace_scale() > 0.0, "Zu zweit: normales Tempo")
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	var v: int = g.buildings.keys()[0]
	# Spieler 2 (Index 1) ist gleich dran; seit seinem Zug haben andere gebaut und ihn bestohlen.
	g.players[1].res = [1, 0, 1, 0, 1]
	gs._since_reset(1)
	g.event.emit("built", {"player": 2, "kind": "settlement", "vertex": v})
	g.event.emit("built", {"player": 0, "kind": "road", "edge": 2})
	g.players[1].res = [0, 0, 1, 0, 0]
	g.event.emit("stolen", {"player": 3, "victim": 1, "count": 2, "cards": [0, 4]})
	g.phase = Game.Phase.ROLL
	g.active = 1
	gs.revealed_for = 0
	gs._advance()
	eq(gs.mode, "cover", "Abdeckbild vor dem Wurf")
	var txt: String = gs.hud.overlay_extra_text()
	check(txt.contains("Seit deinem Zug"), "Abdeckbild zeigt „Seit deinem Zug“ (%s)" % txt)
	check(txt.contains("Gestohlen"), "Abdeckbild: Diebstahl bei dir")
	check(txt.contains(gs.hud.player_name(0)), "Abdeckbild: anderer Mensch mit Namen")
	check(not gs.fx.bot_stage.summary_open(), "keine zweite Tafel neben dem Abdeckbild")
	await frames(2)
	_face_on_cards(gs.hud._overlay_extra, "Abdeckbild")
	eq(gs.hud.you, 1, "„Du“ schon beim Abdeckbild am Menschen, der dran ist")
	gs._advance()
	check(gs.hud.overlay_extra_text().contains("Gestohlen"), "Abdeckbild neu aufgebaut (z. B. nach Pause): Tafel bleibt")
	check(not gs.hud._hand_panel.visible, "Karten bleiben unter dem Abdeckbild verdeckt")
	press(&"accept")
	eq(gs.mode, "rolling", "eine Bestätigung: danach gleich würfeln")
	eq(gs.revealed_for, 1, "Karten des richtigen Spielers aufgedeckt")
	check(_du_follows(gs, 1), "„Du“-Schild und Hand-Medaillon bei Spieler 2")
	eq(gs.since_board(1), {}, "nach dem Bestätigen nicht noch einmal")
	# Nichts passiert: Abdeckbild ohne Tafel.
	g.active = 0
	gs.revealed_for = -1
	gs._since_reset(0)
	gs._advance()
	eq(gs.mode, "cover", "Abdeckbild für Spieler 1")
	eq(gs.hud.overlay_extra_text(), "", "ohne Ereignisse keine Tafel im Abdeckbild")
	press(&"accept")
	eq(gs.mode, "rolling", "Spieler 1: gleich würfeln")
	check(_du_follows(gs, 0), "„Du“-Schild und Hand-Medaillon zurück bei Spieler 1")
	# Rohstoffe verdeckt: Das Abdeckbild verrät nichts, die Tafel kommt erst nach dem Bestätigen.
	gs.options["open_res"] = false
	g.active = 1
	gs.revealed_for = 0
	gs._since_reset(1)
	g.players[1].res[2] = 0
	g.event.emit("stolen", {"player": 3, "victim": 1, "count": 1, "cards": [2]})
	gs._advance()
	eq([gs.mode, gs.hud.overlay_extra_text()], ["cover", ""], "Rohstoffe verdeckt: keine Tafel im Abdeckbild")
	press(&"accept")
	eq(gs.mode, "summary", "Rohstoffe verdeckt: Tafel nach dem Abdeckbild")
	press(&"accept")
	eq(gs.mode, "rolling", "danach würfeln")
	# K-04: A halten schüttelt die Würfel in der Hand, Loslassen wirft (kräftiger, je länger gehalten).
	InputRouter.pressed.emit(KB, &"accept")
	await frames(6)
	eq(gs.mode, "rolling", "A gehalten: noch nicht geworfen")
	check(gs.view.dice_held(), "A gehalten: Würfel in der Hand")
	check(gs._hand.held > 0.0, "Haltedauer zählt")
	InputRouter.released.emit(KB, &"accept")
	eq(gs.mode, "throwing", "Loslassen wirft")
	check(not gs.view.dice_held(), "nach dem Wurf nicht mehr in der Hand")
	_main.queue_free()
	await frames(2)


## K-01: Mehrere Menschen an einem Gerät, Spieler 1 würfelt eine 7, andere müssen abwerfen.
## Der Sturm wird genau einmal versetzt, und zwar von Spieler 1; niemand sonst erscheint als „am Zug“,
## und zurück bei Spieler 1 wirkt nichts wie ein Zugwechsel.
func test_duo_seven(mode := "duo", opp := 2, res_all := false, open_res := true, dev := false) -> void:
	var what := "K-01 (%s, %s%s%s)" % [mode, "alle werfen ab" if res_all else "einer wirft ab", "" if open_res else ", verdeckt", ", Entwicklungskarte" if dev else ""]
	await _new_main()
	_main.start_test_game(KB, {"mode": mode, "opponents": opp, "speed": "fast", "open_res": open_res})
	if not check(await wait_screen("game"), what + ": Partie gestartet"):
		return
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	var storms: Array = []
	g.event.connect(func(kind, data): if kind == "storm": storms.append(int(data.player)))
	g.players[0].res = [1, 1, 1, 0, 0]
	# 12 Karten: über jeder Abwurfgrenze (auch Seefahrerbund).
	g.players[1].res = [3, 3, 2, 2, 2]
	if res_all:
		for i in g.players.size():
			g.players[i].res = [3, 3, 2, 2, 2]
	if dev:
		g.players[0].dev_cards = [{"type": "knight", "turn": 0}]
	g.phase = Game.Phase.ROLL
	g.active = 0
	gs.revealed_for = -1
	gs.forced_roll = 7
	gs._advance()
	var other := "%s ist am Zug" % gs._name(1)
	var wrong: Array = []
	var covers: Array = []
	var discarders: Array = []
	var last := ""
	for i in 4000:
		var st := "%s|%d|%d" % [gs.mode, gs.mode_player, g.phase]
		if st != last:
			last = st
			var txt: String = gs.hud._prompt.text
			# Während der 7 ist nur Spieler 1 am Zug.
			if txt.contains("ist am Zug") and not txt.begins_with(gs._name(0)) and not txt.begins_with(gs._who(0)):
				wrong.append(txt)
			if gs.mode == "cover":
				covers.append(txt)
			if g.phase == Game.Phase.DISCARD:
				discarders.append(g.discarding_player())
		if g.phase == Game.Phase.MAIN and gs.mode == "widget":
			break
		match gs.mode:
			"cover", "rolling", "yielding", "summary", "board":
				press(&"accept")
			"widget":
				if g.phase == Game.Phase.DISCARD:
					var dp: int = g.discarding_player()
					# K-08: Das Abwurf-Fenster zeigt Volk und Namen dessen, der gerade abwirft.
					eq(gs._widget.chooser_text(), gs._name(dp), what + ": Abwurf-Fenster nennt den Abwerfenden")
					eq(str(gs._widget._medal.people_id), str(g.players[dp].people_id), what + ": Abwurf-Fenster mit Porträt seines Volks")
					gs._do(gs._discard(dp, [2, 2, 1, 1, 0]))
				elif g.phase == Game.Phase.STEAL:
					gs._do(g.steal(g.steal_candidates[0]))
		await frames(1)
	check(not discarders.is_empty(), what + ": jemand wirft ab")
	eq(storms, [0], what + ": Sturm genau einmal versetzt, von Spieler 1")
	eq([g.phase, g.active, gs.mode_player, gs.revealed_for], [Game.Phase.MAIN, 0, 0, 0], what + ": danach ist Spieler 1 weiter am Zug")
	eq(wrong, [], what + ": niemand anderes erscheint als „am Zug“")
	check(not other in covers, what + ": kein Abdeckbild für den Nächsten")
	# Zurück beim Werfer: Abdeckbild nur, wenn etwas Geheimes zu verdecken ist, und dann als „versetzt den Sturm“.
	var back: Array = covers.slice(1)
	for c in back:
		check(not str(c).contains("ist am Zug"), what + ": Abdeckbild nach dem Abwerfen ist kein Zugwechsel (%s)" % c)
	if open_res and not dev and discarders.has(1):
		eq(back.filter(func(c): return str(c).begins_with(gs._name(0))), [], what + ": ohne Geheimes kein Abdeckbild zurück zu Spieler 1")
	_main.queue_free()
	await frames(2)


## K-06: Aufgeben im Pausemenü. Zu zweit an einem Gerät: Spieler 2 gibt mitten in seinem Zug auf, der Computer
## spielt weiter (auch im Spielstand); gibt danach der letzte Mensch auf, endet die Partie.
func test_resign() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "duo", "opponents": 2, "speed": "fast"})
	if not check(await wait_screen("game"), "Aufgeben: Partie gestartet"):
		return
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.ROLL
	g.active = 1
	gs.revealed_for = 1
	gs._advance()
	gs.open_pause(KB)
	check(gs.pause_menu._widget._title.text.begins_with("Pause – "), "zu zweit: Der Kopf nennt, wessen Pause es ist")
	var texts: Array = gs.pause_menu._widget._items.map(func(it): return str(it.text))
	check(texts.has("Spieler verlässt"), "Pausemenü zeigt „Spieler verlässt“ (%s)" % ", ".join(texts))
	eq(gs.pause_menu.resign_seats.size(), 2, "zwei Menschen am Gerät: beide wählbar")
	gs.pause_menu._on_main_choice("resign")
	eq(gs.pause_menu.page, "resign", "erst wählen, wer aufgibt")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	eq(gs.pause_menu.page, "resign_confirm", "dann die Sicherheitsfrage")
	eq(gs.pause_menu._widget._title.text, "%s verlässt die Partie?" % g.players[1].short_name(), "zwei wählbar: Die Frage nennt den kurzen Namen")
	gs.pause_menu.handle(&"accept")
	check(not gs.is_cpu(1) and gs.pause_menu.page == "main", "„Nein“ steht vorn: nichts passiert")
	gs.pause_menu._on_main_choice("resign")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	check(gs.is_cpu(1) and not gs.is_paused(), "Spieler 2 gibt auf: der Computer spielt den Platz")
	eq(g.players[1].player_name, gs.seats[1].get("name", g.players[1].player_name), "Name bleibt in der Partie")
	var n0: int = g.turn_number
	for i in 3000:
		if g.active != 1 or g.turn_number != n0:
			break
		await frames(1)
	check(g.active != 1, "der Computer beendet den Zug von Spieler 2")
	if gs.can_save():
		gs.save_now()
		var r: Dictionary = SaveSlots.read(gs.save_slot)
		if check(r.status == "ok", "Spielstand lesbar (%s)" % r.status):
			check(bool(r.data.seats[1].bot), "im Spielstand ist der Platz ein Computer")
	gs.open_pause(KB)
	eq(gs.pause_menu.resign_seats.size(), 1, "danach nur noch Spieler 1 am Gerät")
	eq(gs.pause_menu.resign_note, "Die Partie endet.", "letzter Mensch: Partie endet")
	gs.pause_menu._on_main_choice("resign")
	eq([gs.pause_menu._widget._title.text, gs.pause_menu._widget._note.text], ["Aufgeben?", "Die Partie endet."], "nur einer: Frage ohne Namen")
	gs.pause_menu.handle(&"back")
	var quit := [false]
	gs.quit_to_menu.connect(func(): quit[0] = true)
	var slot: int = gs.save_slot
	gs.resign(0)
	check(quit[0], "letzter Mensch gibt auf: zurück zum Hauptmenü")
	if slot > 0:
		eq(SaveSlots.read(slot).status, "empty", "Spielstand gelöscht")
	_main.queue_free()
	await frames(2)


## Pause -> „Neu starten“ -> Ja: neue Partie mit denselben Plätzen und Völkern; der Spielstand der alten Partie
## wird verworfen und sein Platz gleich wieder belegt.
func test_restart() -> void:
	await _new_main()
	_main.start_test_game(KB, {"mode": "duo", "opponents": 2, "speed": "fast"})
	if not check(await wait_screen("game"), "Neu starten: Partie gestartet"):
		return
	await frames(2)
	var gs = _main.get("_game")
	var plan: Array = gs.seats.map(func(st): return [str(st.people), bool(st.get("bot", false))])
	var slot: int = gs.save_slot
	gs.open_pause(KB)
	check(gs.pause_menu.can_restart, "am eigenen Tisch gibt es „Neu starten“")
	gs.pause_menu._on_main_choice("restart")
	eq([gs.pause_menu.page, gs.pause_menu._widget.current().get("id")], ["restart", "no"], "Sicherheitsfrage, „Nein“ vorgewählt")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	var gs2 = gs
	for i in 120:
		gs2 = _main.get("_game")
		if gs2 != gs and is_instance_valid(gs2) and gs2.game != null:
			break
		await frames(1)
	if not check(gs2 != gs and is_instance_valid(gs2) and gs2.game != null, "„Neu starten“ startet eine neue Partie"):
		return
	eq(gs2.seats.map(func(st): return [str(st.people), bool(st.get("bot", false))]), plan, "dieselben Plätze und Völker")
	check(gs2.game.phase == Game.Phase.START_ROLL or gs2.game.is_setup(), "die neue Partie beginnt von vorn")
	if slot > 0:
		eq(gs2.save_slot, slot, "Spielstand-Platz der alten Partie wird wieder belegt")
	_main.queue_free()
	await frames(2)


func _k01_tests() -> void:
	await test_duo_seven()
	await test_duo_seven("duo", 2, true)
	await test_duo_seven("duo", 2, true, false)
	await test_duo_seven("duo", 2, false, true, true)
	await test_duo_seven("hotseat", 3, true)


## „Du“-Schild nur an der Tafel von p, Hand-Medaillon zeigt p.
func _du_follows(gs, p: int) -> bool:
	if int(gs.hud.you) != p or int(gs.hud._hand_owner.get_meta("p", -2)) != p:
		return false
	var row = gs.hud._players_row
	for i in row.get_child_count():
		var has: bool = row.get_child(i).find_child("Du", true, false) != null
		if has != (i == p):
			return false
	return true


# --- Schnelltasten, Tempo der Computer, Lektion 2 -------------------------------------------

## LT/H öffnet „Handeln“ direkt, RT/N springt auf „Zug beenden“ (ohne zu beenden).
func test_bar_shortcuts() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": KB, "people": "bergvolk", "bot": true}], {"intro": false})
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	var p: int = 0 if not gs.is_bot(0) else 1
	g.active = p
	g.phase = Game.Phase.MAIN
	if g.players[p].card_count() == 0:
		g._take_from_bank(p, Res.WOOL, 1)
	gs.mode_player = p
	gs._main_menu()
	await frames(1)
	if not check(gs._widget_bar, "Aktionsleiste offen"):
		_main.queue_free()
		await frames(2)
		return
	press(&"rt")
	eq(gs._widget.current().get("id"), "end", "RT/N springt auf „Zug beenden“")
	eq(g.active, p, "RT beendet den Zug nicht")
	eq(g.phase, Game.Phase.MAIN, "noch in der Hauptphase")
	press(&"lt")
	check(not gs._widget_bar and gs._widget != null, "LT/H öffnet das Handelsmenü")
	press(&"back")
	await frames(1)
	check(gs._widget_bar, "B führt zurück zur Aktionsleiste (mode %s, widget %s)" % [gs.mode, str(gs._widget)])
	# QoL: Im selben Zug bleibt die Auswahl auf der zuletzt benutzten Aktion, solange sie noch geht.
	if gs._widget_bar:
		eq(gs._widget.current().get("id"), "trade_menu", "zurück aus dem Handel: Auswahl bleibt auf Handeln")
		g.players[p].res = [0, 0, 2, 2, 2]
		gs._main_menu()
		gs._widget.select("dev")
		press(&"accept")
		await frames(2)
		if check(gs._widget_bar, "nach dem Kartenkauf: Aktionsleiste"):
			eq(gs._widget.current().get("id"), "dev", "eine Karte gekauft: Auswahl bleibt auf „Karte kaufen“")
			press(&"accept")
			await frames(2)
			check(gs._widget_bar and gs._widget.current().get("id") != "dev" and gs._widget.current().get("enabled", true),
				"nicht mehr bezahlbar: Auswahl geht auf die erste mögliche Aktion")
	_main.queue_free()
	await frames(2)


## Volkskarte im Spiel (Mattis 22.12.2026): K öffnet sie für den eigenen Spieler, dessen übrige Tasten ruhen, K oder
## Zurück schließt, die Pause schließt sie; Maus über der eigenen Tafel zeigt sie; die Tastenzeile nennt die Taste.
## Zwei Menschen an einem Gerät: jeder sieht in seinem Zug sein Volk. Danach dasselbe im Archipel.
func test_volk_card_ingame() -> void:
	await _new_main()
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": KB, "people": "bergvolk"}, {"device": KB, "people": "waldlaeufer", "bot": true}], {"intro": false})
	await frames(2)
	var gs = _main.get("_game")
	var g = gs.game
	var me := Bot.new(4)
	while g.is_setup():
		me.step(g)
	g.active = 1
	g.phase = Game.Phase.MAIN
	gs.mode_player = 1
	gs._main_menu()
	await frames(2)
	check(gs.hud._hint_row.get_children().any(func(c): return c.get_meta("cmd", &"") == &"volk"), "Tastenzeile zeigt die Volkskarte")
	press(&"volk")
	check(gs.volk.is_open(), "K öffnet die Volkskarte")
	eq(gs.volk.player, 1, "zwei an einem Gerät: das Volk dessen, der am Zug ist")
	eq(str(gs.volk.card().content.name), "Bergvolk", "Volkskarte zeigt das eigene Volk")
	var sel = gs._widget.current().get("id")
	press(&"right")
	eq(gs._widget.current().get("id"), sel, "offen ruhen die übrigen Tasten")
	press(&"volk")
	check(not gs.volk.is_open(), "K schließt wieder")
	# Gekaufte Stufe (K-07): Karte zeigt Stufe, Wirkung und Abklingzeit der Stufe.
	var pl = g.players[1]
	var tile: Dictionary = gs.volk_content(1).tile
	eq(int(tile.levels), pl.ability_max_level(), "Volkskarte: so viele Stufen wie die Fähigkeit")
	eq(int(tile.level), 1, "Volkskarte: Stufe 1 zu Beginn")
	pl.ability_bought = pl.ability_max_level() - 1
	tile = gs.volk_content(1).tile
	eq(int(tile.level), pl.ability_max_level(), "Volkskarte: gekaufte Stufe")
	eq(int(tile.cooldown), int(pl.ability().cooldown), "Volkskarte: Abklingzeit der Stufe")
	eq(str(tile.text), str(pl.ability().text), "Volkskarte: Wirkung der Stufe")
	pl.ability_bought = 0
	press(&"volk")
	press(&"back")
	check(not gs.volk.is_open(), "Zurück schließt")
	press(&"volk")
	press(&"start")
	check(not gs.volk.is_open() and gs.is_paused(), "Pause schließt die Karte")
	gs.close_pause()
	var r: Rect2 = gs.hud.player_rect(1)
	gs._on_pointer(r.get_center())
	check(gs.volk.is_open() and gs.volk.by_mouse, "Maus über der eigenen Tafel zeigt die Karte")
	gs._on_pointer(Vector2(640, 400))
	check(not gs.volk.is_open(), "Maus weg: Karte zu")
	gs._on_pointer(gs.hud.player_rect(2).get_center())
	check(not gs.volk.is_open(), "Tafel des Computers zeigt keine Karte")
	_main.queue_free()
	await frames(2)
	# Archipel: eigene Werte, Monument als Kachel.
	await _new_main()
	var seats := [{"device": KB, "people": "seefahrerbund", "bot": false, "name": ""}, {"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"}]
	_main._start_game(seats, {"mode": "archipel", "speed": "fast", "test": true})
	for i in 120:
		await frames(1)
		if _main.get("_game") != null and _main._game.get("game") != null:
			break
	var s = _main._game
	await frames(5)
	s._on_pressed(KB, &"volk")
	check(s.volk.is_open(), "Archipel: K öffnet die Volkskarte")
	if s.volk.is_open():
		eq(str(s.volk.card().content.tile.kind), "monument", "Archipel: Monument statt Fähigkeit")
		eq(str(s.volk.card().content.style), str(s.game.cfg.peoples.seefahrerbund.playstyle), "Archipel: eigener Volkssatz")
	s._on_pressed(KB, &"volk")
	check(not s.volk.is_open(), "Archipel: K schließt")
	_main.queue_free()
	await frames(2)


## Spielgeschwindigkeit: gilt für jede neue Partie und lässt sich mitten in der Partie im Pausemenü ändern.
func test_bot_speed_option() -> void:
	var Settings = load("res://scripts/core/settings.gd")
	eq(Settings.sanitize({"bot_speed": "slow"}).bot_speed, "slow", "langsam gültig")
	eq(Settings.sanitize({"bot_speed": "turbo"}).bot_speed, "normal", "Unsinn wird normal")
	await _new_main()
	_main.settings["bot_speed"] = "slow"
	eq(_main._with_speed({}).get("speed"), "slow", "normale Partie übernimmt das Tempo")
	eq(_main._with_speed({"test": true, "speed": "fast"}).get("speed"), "fast", "Testpartie mit eigener Wahl")
	eq(_main.settings.bot_speed, "fast", "es bleibt ein Wert: die Wahl ist die Einstellung")
	_main.settings["bot_speed"] = "slow"
	_main._start_game([{"device": KB, "people": "handelsliga"}, {"device": KB, "people": "bergvolk", "bot": true}], {})
	await frames(3)
	var gs = _main.get("_game")
	if check(gs != null, "Partie gestartet"):
		eq(gs.options.get("speed"), "slow", "Partie läuft langsam")
		var pace: Dictionary = gs._pace()
		check(is_equal_approx(gs.bot_delay, float(pace.delay) * Tempo.scale()), "Pause je Aktion = delay × Faktor (nur einmal)")
		check(gs.bot_delay > float(pace.delay), "langsam wartet länger als normal")
		var scales: Array = []
		for sp in Settings.BOT_SPEEDS:
			gs._bot_show_left = 1.0
			var was: float = gs.bot_delay
			gs.open_pause(KB)
			gs.pause_menu.options_changed.emit(_main.settings.merged({"bot_speed": sp[0]}, true))
			gs.close_pause()
			eq([_main.settings.bot_speed, gs.options.speed, Tempo.stage], [sp[0], sp[0], sp[0]], "Pausemenü: überall %s" % sp[0])
			check(is_equal_approx(gs._bot_show_left, gs.bot_delay / was), "laufende Wartezeit zieht mit (%s)" % sp[0])
			check(gs._yield_auto(0) >= float(gs._dice_cfg().yield.own_confirm), "%s: eigene Tafel nie kürzer" % sp[0])
			scales.append([gs.bot_delay, gs._yield_scale(1), gs._yield_auto(1)])
			# Würfel immer gleich schnell (Mattis 23.12.2026): Mensch wie Normal, Computer wie Normal mit seinem Wurftempo.
			eq([gs._throw_speed(false), gs._throw_speed(true)], [1.0, minf(float(gs._bot_throw_cfg().get("speed", 1.0)),
				float(gs._bot_throw_cfg().get("max_speed", 3.6)))], "%s: Würfelflug wie bei Normal" % sp[0])
		for i in range(1, scales.size()):
			for k in 3:
				check(scales[i][k] < scales[i - 1][k], "Tempo %s ist schneller als %s (%d)" % [Settings.BOT_SPEEDS[i][0], Settings.BOT_SPEEDS[i - 1][0], k])
		# Ertragstafel: schließt von selbst (Tempo kürzt die Lesezeit nicht), „immer“ wartet auf A.
		check(gs._yield_auto(0) >= 1.0, "nur bei Sturm: eigene Tafel schließt von selbst")
		gs.settings["yield_table"] = "always"
		check(gs._yield_auto(0) < 0.0, "immer: eigene Tafel wartet auf A")
		gs.settings["yield_table"] = "storm"
		# Was einen Menschen trifft, bleibt auch bei „Sehr schnell“ lesbar.
		gs._bot_events = [["stolen", {"player": 1, "victim": 0, "count": 1}]]
		gs._stage_bot_action()
		check(gs._bot_show_left >= float(pace.human_min), "Diebstahl beim Menschen bleibt sichtbar")
	_main.queue_free()
	await frames(2)


## Hauptmenü (Mattis 18.12.): Neues Spiel → Tafel „Neues Spiel“ (Controller/Spieler) → Lobby mit gleich
## beigetretenem Gerät, Tempo und Brett aus der Lobby; Optionen | Spiel beenden nebeneinander; Mitwirkende in
## den Optionen; Esc = Zurück in den Tafeln; Anleitung startet immer von vorne.
func test_new_game_flow() -> void:
	await _new_main()
	if not check(await wait_screen("menu"), "Hauptmenü erreicht (Neues Spiel)"):
		return
	var menu = _main.get("_menu_layer").get_child(0)
	eq(menu._items.map(func(it): return it.id), ["new", "tutorial", "test", "options", "quit"], "Einträge ohne Spielstände (mit --dev)")
	eq(menu._buttons[menu._index].id, "new", "Fokus auf Neues Spiel")
	# Esc in einer Tafel = Zurück.
	# Neues Spiel öffnet zuerst die Modus-Karten (Klassisch, Archipel, Aufbau), dann die Tafel.
	press(&"accept")
	eq(menu.page, "mode", "Neues Spiel öffnet die Modus-Karten")
	eq(menu._widget.current(), "classic", "vorgewählt: Klassisch")
	press(&"right")
	press(&"right")
	eq(menu._widget.current(), "aufbau", "dritte Karte: Aufbau, auch ohne --dev")
	press(&"right")
	eq(menu._widget.current(), "classic", "Rechts im Kreis: Klassisch")
	press(&"accept")
	eq(menu.page, "new", "die Karte öffnet die Tafel")
	InputRouter.last_key = KEY_ESCAPE
	press(&"back")
	eq(menu.page, "mode", "Esc in der Tafel: zurück zu den Karten")
	press(&"back")
	InputRouter.last_key = KEY_NONE
	eq(menu.page, "main", "Esc schließt die Karten")
	eq(menu._buttons[menu._index].id, "new", "zurück auf Neues Spiel")
	# Untere Zeile: Optionen | Spiel beenden, Links/Rechts wechselt.
	press(&"up")
	eq(menu._buttons[menu._index].id, "options", "Hoch von oben: untere Zeile (Optionen)")
	press(&"right")
	eq(menu._buttons[menu._index].id, "quit", "Rechts: Spiel beenden")
	check(menu._buttons[3].get_parent() == menu._buttons[4].get_parent(), "Optionen und Spiel beenden in einer Zeile")
	press(&"right")
	eq(menu._buttons[menu._index].id, "options", "Rechts im Kreis: Optionen")
	press(&"left")
	press(&"up")
	eq(menu._buttons[menu._index].id, "test", "Hoch aus der unteren Zeile: Testpartie")
	press(&"down")
	press(&"right")
	press(&"accept")
	eq(menu.page, "quit", "Spiel beenden fragt nach")
	press(&"back")
	eq(menu.page, "main", "Zurück: kein Beenden")
	eq(menu._buttons[menu._index].id, "quit", "Fokus bleibt auf Spiel beenden")
	press(&"left")
	press(&"accept")
	eq(menu.page, "options", "Optionen offen")
	var o = menu._widget
	check(o.rows.has("credits") and not o.rows.has("quit") and not o.rows.has("board") and o.rows.has("bot_speed"), "Optionen: Mitwirkende und Spielgeschwindigkeit, ohne Beenden/Brett")
	o._index = o.rows.find("credits")
	press(&"accept")
	eq(menu.page, "credits", "Mitwirkende aus den Optionen")
	press(&"back")
	eq(menu.page, "options", "Mitwirkende: zurück in die Optionen")
	eq(menu._widget.current_row(), "credits", "Auswahl wieder auf Mitwirkende")
	press(&"up")
	press(&"accept")
	eq(menu.page, "achievements", "Erfolge & Statistik aus den Optionen")
	eq(menu._widget._scroll.find_child("Liste", true, false).get_child_count(), 22, "alle Erfolge in der Liste")
	press(&"right")
	eq(menu._widget.page, 1, "Rechts: Statistik")
	press(&"left")
	eq(menu._widget.page, 0, "Links: Erfolge")
	await frames(2)
	press(&"down")
	check(menu._widget._scroll.scroll_vertical > 0, "Runter blättert die Erfolge")
	press(&"back")
	eq(menu._widget.current_row(), "achievements", "zurück in den Optionen auf Erfolge & Statistik")
	# Meldung beim Freischalten: nacheinander, nur bei neuen Erfolgen.
	var SL = load("res://scripts/platform/steam.gd")
	SL.reset()
	for id in ["STORM", "STORM", "ABILITY"]:
		SL.unlock(id)
	await frames(2)
	eq(_main.toast.current, "STORM", "Meldung zum neuen Erfolg")
	check(_main.toast.ribbon.visible and _main.toast.queue == ["ABILITY"], "der nächste Erfolg wartet, doppelte melden sich nicht")
	_main.toast.queue.clear()
	SL.reset()
	press(&"back")
	eq(menu.page, "main", "Optionen: Zurück ins Hauptmenü")
	# Neues Spiel: 1 Controller, 2 Spieler.
	press(&"down")
	eq(menu._buttons[menu._index].id, "new", "Runter aus der unteren Zeile im Kreis: Neues Spiel")
	press(&"accept")
	press(&"accept")
	var t = menu._widget
	eq(t.values, {"controllers": 1, "players": 1, "board": "standard", "win": 10}, "Vorbelegung ohne Controller: 1 Gerät, 1 Spieler, Brett Normal, 10 Siegpunkte")
	eq(t.current_row(), "start", "Fokus auf Weiter")
	# Brettgröße und Siegpunkte stehen in „Neues Spiel“ (über Weiter), nicht mehr in der Lobby.
	press(&"up")
	eq(t.current_row(), "win", "über Weiter: Siegpunkte")
	press(&"up")
	eq(t.current_row(), "board", "darüber: Brett")
	press(&"right")
	eq(t.values.board, "gross", "⯈ Brett: Groß")
	press(&"right")
	eq(t.values.board, "riesig", "⯈ Sehr groß")
	press(&"right")
	eq(t.values.board, "sehr_klein", "⯈ umlaufend: Sehr klein")
	eq([t.values.win, t.win_max()], [6, 11], "Sehr klein: Vorgabe 6, höchstens 11 Punkte")
	press(&"right")
	eq(t.values.board, "klein", "⯈ Klein")
	eq([t.values.win, t.win_max()], [8, 14], "Klein: Vorgabe 8, höchstens 14 Punkte")
	press(&"right")
	eq(t.values.board, "standard", "⯈ Normal")
	press(&"left")
	eq(t.values.board, "klein", "⯇ Klein")
	press(&"left")
	eq(t.values.board, "sehr_klein", "⯇ Sehr klein")
	t.values.controllers = 4
	t.values.players = 4
	t._fit_players()
	eq([t.values.controllers, t.values.players], [3, 3], "Sehr klein: höchstens 3 Spieler")
	t.values.controllers = 1
	t.values.players = 1
	press(&"left")
	eq(t.values.board, "riesig", "⯇ Sehr groß")
	press(&"left")
	eq(t.values.board, "gross", "⯇ Groß")
	check(t.note_text().contains("Felder"), "Hinweis zur Brettgröße: Felder, Häfen, Ziel")
	eq(t.values.win, 15, "Siegpunkte: Vorgabe von Groß")
	press(&"down")
	press(&"right")
	eq(t.values.win, 16, "⯈ Siegpunkte + 1")
	press(&"up")
	press(&"up")
	press(&"right")
	eq(t.values.players, 2, "Spieler 2")
	press(&"up")
	press(&"right")
	press(&"right")
	eq(t.values, {"controllers": 3, "players": 3, "board": "gross", "win": 16}, "Controller wachsen, Spieler ziehen mit")
	press(&"down")
	press(&"left")
	eq(t.values.players, 4, "Spieler nie unter der Controllerzahl (umlaufend 4)")
	t.values = {"controllers": 1, "players": 2, "board": "gross", "win": 16}
	t._index = t.rows.find("start")
	press(&"accept")
	if not check(await wait_screen("lobby"), "Weiter öffnet die Lobby"):
		return
	var lobby = _main.get("_lobby_layer").get_child(0)
	eq(lobby._seats.size(), 2, "Gerät ist gleich mit 2 Plätzen beigetreten")
	check(lobby._seats.all(func(st): return st.device == KB), "beide Plätze an der Tastatur")
	eq(lobby.get_options().board, "gross", "Lobby übernimmt die Brettgröße aus „Neues Spiel“")
	eq(lobby.win_points, 16, "Lobby übernimmt die Siegpunkte aus „Neues Spiel“")
	press(&"accept")
	press(&"accept")
	press(&"up")
	eq(lobby.get_options().speed, "fast", "Platz 1: ⯅ = schneller")
	press(&"right")
	eq(lobby.get_options().board, "gross", "Lobby: ⯈ ändert die Brettgröße nicht mehr")
	press(&"start")
	if not check(await wait_screen("game"), "Partie startet aus der Lobby"):
		return
	var gs = _main.get("_game")
	eq(gs.seats.size(), 3, "2 Menschen + 1 Computer aufgefüllt")
	eq(gs.options.get("speed"), "fast", "Tempo aus der Lobby")
	eq(gs.options.get("board"), "gross", "Brettgröße aus „Neues Spiel“")
	eq(int(gs.options.get("win_points", 0)), 16, "Siegpunkte aus „Neues Spiel“")
	eq(str(_main.settings.bot_speed), "fast", "Tempo wird als Vorbelegung gemerkt")
	# Anleitung startet immer von vorne: auch nach Lektion 2.
	_main._start_tutorial(2)
	await frames(3)
	_main._show_menu()
	await frames(2)
	menu = _main.get("_menu_layer").get_child(0)
	press(&"down")
	press(&"accept")
	if check(await wait_screen("tutorial"), "Anleitung aus dem Hauptmenü"):
		var tut = _main.get("_tutorial")
		eq(tut.lesson, 1, "Anleitung beginnt mit Lektion 1")
		eq(tut.step, "intro", "Anleitung beginnt am Anfang")
		InputRouter.last_key = KEY_ESCAPE
		press(&"back")
		InputRouter.last_key = KEY_NONE
		check(tut.is_paused(), "Esc öffnet auch in der Anleitung die Pause")
		press(&"back")
		check(not tut.is_paused(), "Esc schließt sie wieder")
	_main.queue_free()
	await frames(2)


## Lektion 2 „Erste Partie“: vom Intro bis zum Ende nur mit A/Brett-Wahl/Abwurf-Wahl durchspielbar.
func test_tutorial_lesson2() -> void:
	await _new_main()
	_main._start_tutorial(2)
	await frames(3)
	var tut = _main.get("_tutorial")
	if not check(tut != null and tut.lesson == 2 and tut.game != null, "Lektion 2 gestartet"):
		return
	tut.bot_delay = 0.0
	eq(tut.game.players.size(), 2, "1 Mensch + 1 Computer")
	var seen := {}
	var bad := {}
	for i in 6000:
		if not is_instance_valid(tut) or tut.step == "l2_done":
			break
		seen[tut.step] = true
		_tutorial_fit(tut, bad)
		var w = tut._widget
		if w != null and w.get("mode") == "counts":
			# Abwurf: Menge erhöhen; geht es hier nicht weiter, nächster Rohstoff.
			var before: int = Res.total(w._counts)
			press(&"up")
			if Res.total(w._counts) == before:
				press(&"right")
			press(&"accept")
		elif w != null or tut._board_kind != "" or tut._rolling.is_valid():
			press(&"accept")
		await frames(2)
	if is_instance_valid(tut):
		for s in tut.steps_seen:
			seen[s] = true
		eq(tut.step, "l2_done", "Lektion 2 bis zum Ende")
		check(load("res://scripts/platform/steam.gd").is_unlocked("TUTORIAL_2"), "Erfolg Meisterschüler nach Lektion 2")
		eq(bad.keys(), [], "Lektion 2: Menü und Text immer ganz im Bild, Text nie über der Hand")
		for s in tut.STEPS2:
			check(seen.has(s), "Schritt %s gesehen" % s)
		check(tut.game.players[0].dev_cards.size() >= 1, "Entwicklungskarte gekauft")
		check(tut.game.buildings.size() >= 4, "Aufbau: je 2 Siedlungen gesetzt")
	_main.queue_free()
	await frames(2)



## Sammelt in bad, was in der Anleitung aus dem Bild ragt oder etwas Wichtiges verdeckt.
func _tutorial_fit(tut, bad: Dictionary) -> void:
	if tut._throwing:
		return
	tut.coach.place_now()
	var screen := Rect2(Vector2.ZERO, tut.hud.get_viewport_rect().size)
	var w = tut._widget
	var is_window: bool = is_instance_valid(w) and w != tut.coach and w.is_visible_in_tree() and w.size.x > 0
	if is_window and not screen.encloses(w.get_global_rect()):
		bad["%s: Menü %s" % [tut.step, w.get_global_rect()]] = true
	if not tut.coach.visible:
		return
	var r: Rect2 = tut.coach.panel.get_global_rect()
	if not screen.encloses(r):
		bad["%s: Text %s nicht im Bild" % [tut.step, r]] = true
	for c in [tut.hud._hand_panel, tut.hud._log_panel, w if is_window else null]:
		if c != null and c.is_visible_in_tree() and r.intersects(c.get_global_rect()):
			bad["%s: Text %s über %s" % [tut.step, r, c.get_global_rect()]] = true


## Erster Start (ohne Optionsdatei): einmalige Frage „Zum ersten Mal hier?“; jede Antwort gilt für immer.
func test_first_start() -> void:
	var Settings = load("res://scripts/core/settings.gd")
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	var path := "user://test_erststart_%d.cfg" % OS.get_process_id()
	for answer in ["tutorial", "new", "back"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		var menu = MainMenu.new()
		menu.settings = Settings.load_settings(path)
		menu.settings_path = path
		var asked: Array = []
		menu.tutorial_requested.connect(func(d): asked.append(d))
		add_child(menu)
		await frames(2)
		eq(menu.page, "welcome", "erster Start fragt (%s)" % answer)
		eq(menu._widget.current().id, "tutorial", "Fokus auf Anleitung")
		if answer == "new":
			press(&"down")
		press(&"back" if answer == "back" else &"accept")
		eq(asked.size(), 1 if answer == "tutorial" else 0, "Anleitung startet nur auf Wunsch")
		eq(menu.page, "mode" if answer == "new" else "main", "Seite nach der Antwort (%s)" % answer)
		menu.queue_free()
		await frames(2)
		check(Settings.load_settings(path).welcomed, "Antwort gespeichert (%s)" % answer)
		menu = MainMenu.new()
		menu.settings = Settings.load_settings(path)
		menu.settings_path = path
		add_child(menu)
		await frames(2)
		eq(menu.page, "main", "zweiter Start fragt nicht mehr")
		menu.queue_free()
		await frames(2)
	# Optionsdatei aus einer älteren Version (ohne den Eintrag): kein erster Start.
	var cf := ConfigFile.new()
	cf.set_value(Settings.SECTION, "music", 3)
	cf.save(path)
	check(Settings.load_settings(path).welcomed, "ältere Optionsdatei: keine Frage")
	DirAccess.remove_absolute(path)


## Anleitung, Lektion 1: alles bleibt im Bild, und die Hinweise nennen immer die Tasten des benutzten Geräts.
func test_tutorial_fit_and_keys() -> void:
	await _new_main()
	# Die Partie davor ist weg: Ihr Bauton-Aufschub darf nicht mehr greifen (sonst Skriptfehler beim Bauen).
	check(not Audio.defer_build.is_valid(), "nach der Partie kein alter Bauton-Aufschub")
	_main._start_tutorial()
	await frames(3)
	var tut = _main.get("_tutorial")
	eq(tut.kind, "keyboard", "ohne Controller: Tasten der Tastatur von Anfang an")
	var ActionBar = load("res://scripts/ui/action_bar.gd")
	var bad := {}
	# Schritt -> Knopf der echten Aktionsleiste, der dort als einziger wählbar ist.
	var buttons := {}
	var tips := {}
	for i in 6000:
		if not is_instance_valid(tut) or tut.step == "done":
			break
		_tutorial_fit(tut, bad)
		tips[tut._shown_text()] = true
		if is_instance_of(tut._widget, ActionBar):
			var on: Array = tut._widget._items.filter(func(it): return it.get("enabled", true)).map(func(it): return it.id)
			buttons[tut.step] = on
			check(tut._widget._items.size() == 9, "alle Knöpfe der Partie sind da (%s)" % tut.step)
			check(tut._widget.cell_rect(on[0]).has_area() and tut.coach._ring, "passender Knopf leuchtet (%s)" % tut.step)
			# Die Tafel steht neben ihrem Knopf, nicht quer über dem Bild (Hafenschilder schoben sie bis 600 px weg).
			var gap: float = tut.coach.panel.get_global_rect().get_center().distance_to(tut._widget.cell_rect(on[0]).get_center())
			check(gap < 260.0, "Hinweis neben seinem Knopf (%s: %d px)" % [tut.step, gap])
		if tut._widget != null or tut._board_kind != "" or tut._rolling.is_valid():
			press(&"accept")
		await frames(2)
	if check(is_instance_valid(tut), "Lektion 1 läuft bis zum Schluss"):
		await frames(2)
		_tutorial_fit(tut, bad)
		eq(tut.step, "done", "Lektion 1 bis zum Ende")
		check(load("res://scripts/platform/steam.gd").is_unlocked("TUTORIAL"), "Erfolg Gelehrig nach Lektion 1")
		eq(tut.steps_seen, tut.STEPS, "jeder Schritt einmal, in Reihenfolge")
		eq(buttons, {"build": ["road"], "settlement": ["settlement"], "city": ["city"], "trade": ["trade_menu"],
			"ability": ["ability"], "end": ["end"]}, "Lektion 1 übt die echte Aktionsleiste")
		eq(tut.game.total_vp(0), 4, "Siedlung und Stadt wirklich gebaut")
		for s in tips:
			check(s.length() <= 120, "kurzer Hinweis (%d Zeichen): %s" % [s.length(), s])
		eq(bad.keys(), [], "Lektion 1: Menü und Text immer ganz im Bild, Text nie über der Hand")
		check(tut._shown_text().contains("Tab") and not tut._shown_text().contains("+"), "Tastatur: Pause heißt Tab")
		InputRouter._kinds[5] = "playstation"
		press(&"x", 5)
		check(tut._shown_text().contains("Options") and not tut._shown_text().contains("Esc"), "Gerätewechsel: sofort die Taste des neuen Geräts")
		InputRouter._kinds.erase(5)
	_main.queue_free()
	await frames(2)


## Zusatz 9 (Mattis 18.12.): Völker-Infos in der Lobby – Y/I/F1 öffnet je Platz eine Tafel mit Spielweise,
## Passiv, Aktiv mit Abklingzeit und Schwäche aus balance.json; ⯇ ⯈ blättert, A wählt, Zurück schließt.
## Kameraflug in die Partie: Oberfläche wartet, A überspringt, danach liegt jedes Teil an seinem Platz.
func test_intro_flight() -> void:
	await _new_main()
	_main.fly_in = 1
	for skip in [true, false]:
		_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
		var gs = _main.get("_game")
		eq(gs.mode, "flight", "Partie beginnt mit dem Kameraflug")
		var flight = gs._flight
		check(flight._parts.size() > 100, "Felder, Requisiten und Chips fliegen ein (%d)" % flight._parts.size())
		await frames(3)
		press(&"right")
		eq(gs.mode, "flight", "nur A, Zurück oder Start überspringt")
		check(not gs.view.cam_override.is_empty(), "Regiekamera während des Flugs")
		if skip:
			press(&"accept")
		else:
			flight._t = IntroFlight.length()
			await frames(2)
		check(gs.mode != "flight" and gs._flight == null, "Flug beendet, die Partie beginnt")
		check(gs.view.cam_override.is_empty() and gs.view._dice.visible, "Spielkamera und Würfel zurück")
		var moved := 0
		for c in gs.view._static.get_children():
			var n := String(c.name)
			if (n.begins_with("Hex") or n.begins_with("Chip")) and c.position.y < -0.01:
				moved += 1
		eq(moved, 0, "kein Feld und kein Chip bleibt unter dem Meer")
		await frames(2)
	# „Bewegung reduzieren“: ohne Flug.
	_main.settings = _main.settings.duplicate()
	_main.settings["reduce_motion"] = true
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	check(_main.get("_game").mode != "flight", "Bewegung reduzieren: Partie startet ohne Kameraflug")


func test_people_info() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	await frames(2)
	lobby.handle_pressed(0, &"accept")
	lobby.handle_pressed(1, &"accept")
	lobby.handle_pressed(1, &"accept")  # Gerät 1 bereit
	var mine: int = lobby._seats[0].idx
	lobby.handle_pressed(0, &"y")
	check(lobby.detail_open(0), "Y öffnet die Völker-Tafel")
	check(not lobby.detail_open(1), "nur für den eigenen Platz")
	var c: Dictionary = lobby._cards[0]
	var p: Dictionary = lobby._people(mine)
	var card: Dictionary = c.d_card.content
	eq(str(card.name), lobby._people_name(mine), "Tafel zeigt zuerst das eigene Volk (als Volkskarte)")
	eq(str(card.style), str(p.playstyle), "Spielweise")
	eq(str(card.tile.name), str(p.ability.name), "Fähigkeit aus balance.json")
	eq(int(card.tile.cooldown), int(p.ability.cooldown), "Abklingzeit aus balance.json")
	check(card.rows.any(func(r): return r.good) and card.rows.any(func(r): return not r.good), "Vorteil und Nachteil")
	await frames(2)
	check(c.d_card.size.x <= c.d_card.get_parent().size.x + 1.0 and c.d_card.size.y * c.d_card.scale.y <= c.d_card.get_parent().size.y + 1.0, "Karte passt in den Platz")
	# Anderes Gerät bleibt bedienbar.
	lobby.handle_pressed(1, &"back")
	check(not lobby._seats[1].locked, "anderes Gerät wird nicht blockiert")
	var seen := {}
	for k in lobby._people_ids.size():
		seen[str(c.d_card.content.name)] = true
		lobby.handle_pressed(0, &"right")
	eq(seen.size(), lobby._people_ids.size(), "⯇ ⯈ blättert durch alle Völker")
	eq(lobby._seats[0].idx, mine, "Blättern ändert die Wahl nicht")
	lobby.handle_pressed(0, &"back")
	check(not lobby.detail_open(0) and lobby._seats.size() == 2, "Zurück schließt nur die Tafel")
	# A wählt das gezeigte Volk, wenn es frei ist; vergebene nicht.
	lobby.handle_pressed(1, &"accept")
	var taken: int = lobby._seats[1].idx
	lobby.handle_pressed(0, &"y")
	while int(c.detail_idx) != taken:
		lobby.handle_pressed(0, &"right")
	lobby.handle_pressed(0, &"accept")
	check(lobby.detail_open(0) and lobby._seats[0].idx != taken, "vergebenes Volk lässt sich nicht wählen")
	lobby.handle_pressed(0, &"right")
	var want: int = int(c.detail_idx)
	lobby.handle_pressed(0, &"accept")
	check(not lobby.detail_open(0), "A schließt die Tafel")
	eq(lobby._seats[0].idx, want, "A wählt das gezeigte Volk")
	# Tastatur: I und F1 öffnen ebenfalls.
	lobby.reset()
	lobby._started = false
	_key(KEY_ENTER)
	_key(KEY_I)
	check(lobby.detail_open(0), "Taste I öffnet die Völker-Tafel")
	_key(KEY_ESCAPE)
	check(not lobby.detail_open(0) and lobby._seats.size() == 1, "Esc schließt sie, Platz bleibt")
	_key(KEY_F1)
	check(lobby.detail_open(0), "F1 öffnet die Völker-Tafel")
	_key(KEY_K)
	check(not lobby.detail_open(0), "K schließt sie")
	_key(KEY_K)
	check(lobby.detail_open(0), "K (Volkskarte) öffnet sie ebenso")
	lobby.queue_free()
	await frames(2)
