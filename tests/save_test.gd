extends Node
## Spielstände mit der echten Hauptszene (headless): neue Partie belegt Platz 1, automatisches Speichern
## je Zug, Speichern im Pausemenü, Hauptmenü → Fortsetzen → „Wer spielt welches Volk?“ → identischer Zustand,
## weiterspielen bis zum Sieg (Platz wird frei); alle 4 Plätze belegt → Überschreiben mit Rückfrage;
## beschädigte Datei, Löschen mit Rückfrage; zu zweit an einem Controller nach dem Laden.
## Aufruf: godot --headless --path . res://tests/save_test.tscn

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const KB := -1
## Eigener Ordner je Prozess: parallele Läufe stören sich nicht.
var DIR := "user://test_saves_ui_%d" % OS.get_process_id()
const FRAME_CAP := 60000

var passed := 0
var failed := 0
var _main: Node


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
	_clear()
	# Zuletzt benutzte Namen des Nutzers weder lesen noch schreiben.
	load("res://scripts/core/player_names.gd").path = ""
	# Diese Prüfung zählt die Einträge des Hauptmenüs ohne „Online spielen“ (das prüft online_test).
	load("res://scripts/ui/main_menu.gd").online_enabled = false
	# Einzelne Prüfungen: godot … res://tests/save_test.tscn -- --only=reload (Teil des Namens).
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	for t in [test_save_continue_to_win, test_overwrite_and_broken, test_duo_after_load, test_resigned_after_load,
			test_reload_same_luck, test_reload_mid_states, test_old_builds]:
		if only == "" or str(t.get_method()).contains(only):
			await t.call()
	_clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	print("SAVE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	Audio.quit_game(ErrorGuard.code(failed == 0))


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


func _clear() -> void:
	SaveSlots.dir = DIR
	for s in range(1, SaveSlots.SLOTS + 1):
		SaveSlots.delete(s)


func _new_main() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await frames(2)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 4242
	_main.settings_path = ""
	_main.saves_dir = DIR
	add_child(_main)
	await frames(2)


func _menu():
	return _main.get("_menu_layer").get_child(0)


## Spielt mit Tastendrücken/eigenem Bot, bis cond() wahr ist oder die Partie endet.
func _play(gs, cond: Callable, me) -> int:
	var frame := 0
	while frame < FRAME_CAP and gs.game.phase != Game.Phase.GAME_OVER and not cond.call():
		frame += 1
		await get_tree().process_frame
		var g = gs.game
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"cover", "summary":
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
				press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	return frame


func test_save_continue_to_win() -> void:
	await _new_main()
	check(not _menu().items().any(func(it): return it.id == "continue"), "ohne Spielstand kein Fortsetzen")
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	if not check(await wait_screen("game"), "Partie gestartet"):
		return
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	Engine.time_scale = 4.0
	eq(gs.save_slot, 1, "neue Partie belegt Platz 1")
	eq(SaveSlots.read(1).status, "ok", "Platz 1 sofort gespeichert")
	var me := Bot.new(5)
	# Gespeichert wird zu Beginn eines Zugs des Menschen, wenn seit seinem letzten Zug etwas passiert ist: Nach dem
	# Laden erscheint dann die Tafel „Seit deinem Zug“ (unabhängig von Brett und Startwurf; ab Zug 4 = schon gesichert).
	var human: int = gs.single_human()
	await _play(gs, func(): return gs.game.turn_number >= 4 and gs.game.active == human and gs.game.phase == Game.Phase.ROLL \
			and not gs._since[human].board(gs.game).is_empty(), me)
	await frames(2)
	var info: Dictionary = SaveSlots.read(1)
	check(int(info.meta.get("turn", 0)) >= 3, "automatisch gespeichert nach Zügen (Zug %d)" % int(info.meta.get("turn", 0)))
	eq(info.meta.players.size(), 3, "Karte: 3 Völker")
	# Pausemenü: Speichern, dann zum Hauptmenü (speichert ebenfalls).
	gs.open_pause(KB)
	var pm = gs.pause_menu
	check(pm.can_save, "Pausemenü bietet Speichern")
	pm._widget.select("save")
	press(&"accept")
	check(str(pm._saved_text).begins_with("Gespeichert"), "Speichern meldet Erfolg")
	var hash_before := SaveGame.state_hash(gs.game)
	var vp_before: Array = gs.stats.vp.duplicate(true)
	pm._widget.select("quit")
	press(&"accept")
	pm._widget.select("yes")
	press(&"accept")
	if not check(await wait_screen("menu"), "zurück im Hauptmenü"):
		return
	await frames(2)
	var menu = _menu()
	menu.settings["bot_speed"] = "slow"  # inzwischen in den Optionen geändert
	eq(menu._items.map(func(it): return it.id), ["continue", "new", "load", "tutorial", "aufbau", "options", "quit"], "mit Spielstand: Fortsetzen ganz oben, Spiel laden unter Neues Spiel")
	eq(menu.continue_target(), {"slot": SaveSlots.latest()}, "Fortsetzen meint den jüngsten Spielstand")
	press(&"down")
	press(&"down")
	press(&"accept")  # Spiel laden
	eq(menu.page, "load", "Spiel laden offen")
	eq(menu._widget.index + 1, SaveSlots.latest(), "Auswahl auf dem jüngsten Spielstand")
	press(&"accept")  # laden: nur ein Mensch am Tisch, die Tastatur bekommt ihn ohne Zuordnungs-Tafel (QoL)
	if not check(await wait_screen("game"), "geladene Partie läuft"):
		return
	gs = _main.get("_game")
	gs.bot_delay = 0.0
	eq([gs.options.speed, _main.settings.bot_speed], ["slow", "slow"], "geladene Partie nimmt die Einstellung, nicht das Tempo im Spielstand")
	eq(SaveGame.state_hash(gs.game), hash_before, "geladener Zustand identisch")
	check(vp_before.size() >= 3 and str(gs.stats.vp[0].map(func(v): return int(v))) == str(vp_before[0]) and gs.stats.vp.size() >= vp_before.size(), "Punkteverlauf überlebt Speichern und Laden")
	eq(gs.save_slot, 1, "geladene Partie speichert weiter auf Platz 1")
	eq(gs.seats[0].device if not gs.is_bot(0) else gs.seats[gs.single_human()].device, KB, "Mensch an der Tastatur")
	eq(gs.mode, "summary", "nach dem Laden: Tafel „Seit deinem Zug“ aus dem Spielstand")
	check(not gs.since_board(0).get("others", []).is_empty() or not gs.fx.bot_stage.summary_text().is_empty(), "Tafel hat Inhalt")
	var frame: int = await _play(gs, func(): return false, me)
	Engine.time_scale = 1.0
	eq(gs.game.phase, Game.Phase.GAME_OVER, "geladene Partie läuft bis zum Sieg (%d Frames)" % frame)
	await frames(2)
	eq(SaveSlots.read(1).status, "empty", "fertige Partie gibt den Platz frei")
	press(&"accept")  # Siegpause überspringen
	gs._victory_from = 0
	press(&"left")  # letzter Knopf: Hauptmenü
	press(&"accept")
	check(await wait_screen("menu"), "Siegtafel: Hauptmenü")


func test_overwrite_and_broken() -> void:
	_clear()
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	await wait_screen("game")
	await frames(2)
	var src := SaveSlots.path(1)
	var text := FileAccess.get_file_as_string(src)
	for s in [2, 3, 4]:
		var f := FileAccess.open(SaveSlots.path(s), FileAccess.WRITE)
		f.store_string(text)
		f.close()
	var f3 := FileAccess.open(SaveSlots.path(3), FileAccess.WRITE)
	f3.store_string("{ kaputt")
	f3.close()
	eq(SaveSlots.next_free(), 0, "alle 4 Plätze belegt")
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	await frames(3)
	var menu = _menu()
	eq(menu.page, "overwrite", "Auswahl: welcher Platz wird überschrieben")
	var v = menu._widget
	eq(v.infos[2].status, "broken", "kaputte Datei als beschädigt gezeigt")
	v.index = 1
	press(&"accept")
	eq(menu.page, "overwrite_confirm", "Sicherheitsfrage vor dem Überschreiben")
	eq(menu._widget.current().get("id"), "no", "„Nein, behalten“ ist vorausgewählt")
	press(&"accept")
	eq(menu.page, "overwrite", "schnelles A, A überschreibt nichts: zurück zu den Karten")
	eq(menu._widget.current_slot(), 2, "Auswahl bleibt auf dem Platz")
	press(&"accept")
	press(&"back")
	eq(menu.page, "overwrite", "B bricht die Rückfrage ab")
	press(&"accept")
	press(&"down")
	eq(menu._widget.current().get("id"), "yes", "„Ja, überschreiben“ erst nach bewusstem Wechsel")
	press(&"accept")
	if not check(await wait_screen("game"), "neue Partie auf überschriebenem Platz"):
		return
	eq(_main.get("_game").save_slot, 2, "Platz 2 überschrieben")
	# Spiel laden: beschädigten Platz löschen (mit Rückfrage).
	_main._show_menu()
	await frames(3)
	menu = _menu()
	menu._show_load()
	v = menu._widget
	v.index = 2
	press(&"accept")
	eq(menu.page, "load", "beschädigter Platz lädt nicht")
	press(&"x")
	eq(menu.page, "delete", "Sicherheitsfrage vor dem Löschen")
	eq(menu._widget.current().get("id"), "no", "„Nein“ ist vorausgewählt")
	press(&"accept")
	eq(menu.page, "load", "Nein: zurück zu den Karten")
	eq(SaveSlots.read(3).status, "broken", "schnelles X, A löscht nichts")
	eq(menu._widget.current_slot(), 3, "Auswahl bleibt auf dem Platz")
	press(&"x")
	press(&"back")
	eq([menu.page, SaveSlots.read(3).status], ["load", "broken"], "B bricht die Sicherheitsfrage ab")
	press(&"x")
	press(&"down")
	press(&"accept")
	eq(SaveSlots.read(3).status, "empty", "beschädigter Platz nach „Ja, löschen“ gelöscht")
	eq([menu.page, menu._widget.current_slot()], ["load", 4], "zurück zu den Karten, Auswahl auf dem nächsten Spielstand (freie Plätze sind beim Laden kein Ziel)")
	press(&"back")
	eq(menu.page, "main", "zurück ins Hauptmenü")


## K-06: Ein aufgegebener Platz behält nach dem Laden den Namen des Menschen; der Computer spielt ihn weiter.
func test_resigned_after_load() -> void:
	_clear()
	await _new_main()
	_main.start_test_game(KB, {"mode": "duo", "opponents": 1, "speed": "fast", "name2": "Ben"})
	await wait_screen("game")
	await frames(2)
	var gs = _main.get("_game")
	var name: String = gs.game.players[1].player_name
	check(name != "" and name != "Computer", "Spieler 2 hat einen Namen (%s)" % name)
	gs.resign(1)
	check(gs.is_cpu(1), "Spieler 2 gibt auf")
	eq(gs.save_now(), "", "gespeichert")
	_main._show_menu()
	await frames(3)
	_main.show_assign(1)
	await frames(2)
	var a = _main.get("_lobby_layer").get_child(0)
	eq(a.humans().size(), 1, "nur noch ein Mensch zu verteilen")
	eq(a.seat_name(1), "%s (Computer)" % name, "Platzwahl zeigt den Namen mit „(Computer)“")
	for k in 3:
		if _main.screen() == "game":
			break
		press(&"accept")
		await frames(2)
	if not check(await wait_screen("game"), "Partie geladen"):
		return
	gs = _main.get("_game")
	check(gs.is_cpu(1), "geladen: der Computer spielt Platz 2")
	eq(gs.game.players[1].player_name, name, "geladen: Name des Menschen bleibt")
	check(gs._who(1).contains("(Computer)"), "„… ist am Zug“ mit „(Computer)“ (%s)" % gs._who(1))
	# Fortsetzen (QoL, Mattis 24.12.2026): ein Druck im Hauptmenü lädt die jüngste Partie; sitzt nur ein Mensch
	# am Tisch, entfällt „Wer spielt welches Volk?“.
	eq(gs.save_now(), "", "gespeichert")
	_main._show_menu()
	await frames(3)
	var m2 = _menu()
	eq(str(m2._items[m2._index].id), "continue", "Hauptmenü: Auswahl steht auf Fortsetzen")
	press(&"accept")
	await frames(3)
	if check(await wait_screen("game"), "Fortsetzen: direkt in der Partie, ohne Platzwahl"):
		gs = _main.get("_game")
		check(not gs.is_cpu(0) and gs.is_cpu(1), "Fortsetzen: Mensch auf Platz 1, Computer auf Platz 2")
	_main.queue_free()
	await frames(2)


func test_duo_after_load() -> void:
	_clear()
	await _new_main()
	_main.start_test_game(KB, {"mode": "duo", "opponents": 1, "speed": "fast"})
	await wait_screen("game")
	await frames(2)
	_main._show_menu()
	await frames(3)
	_main.show_assign(1)
	await frames(2)
	var a = _main.get("_lobby_layer").get_child(0)
	eq(a.humans().size(), 2, "zwei Menschen-Völker")
	press(&"accept")
	press(&"right")
	press(&"accept")
	check(not a.all_assigned(), "noch ein Volk offen")
	press(&"up")  # zweites Volk am selben Controller
	press(&"accept")
	if not check(await wait_screen("game"), "Partie zu zweit geladen"):
		return
	var gs = _main.get("_game")
	check(gs._shared_device(0) and gs._shared_device(1), "beide Menschen am selben Gerät")
	check(gs.is_bot(2), "Computer bleibt Computer")
	_main.queue_free()
	await frames(2)


## Eingefrorene Dateien älterer Spielversionen (tests/fixtures/altstaende) über „Spiel laden“ fortsetzen.
func test_old_builds() -> void:
	for c in [["vor307/gross_handel", 3, Game.Phase.MAIN], ["vor307/riesig_abwurf", 4, Game.Phase.DISCARD],
			["vor339/standard_klau", 2, Game.Phase.STEAL]]:
		_clear()
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(SaveSlots.path(1), FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string("res://tests/fixtures/altstaende/%s.json" % c[0]))
		f.close()
		await _new_main()
		var gs = await _reload()
		if not check(gs != null, c[0] + ": geladen"):
			continue
		eq([gs.game.board.radius, gs.game.phase], [c[1], c[2]], c[0] + ": Brett und Phase")
		eq(gs.game.cfg.pieces.city, gs.game.players[0].cities_left + gs.game.buildings.values().filter(
			func(b): return int(b.player) == 0 and b.city).size(), c[0] + ": Städte nach heutiger Regel")
		_main.queue_free()
		await frames(2)
	_clear()
	var ASave = load("res://scripts/archipel/a_save.gd")
	await _new_main()
	DirAccess.make_dir_recursive_absolute(ASave.dir)
	var af := FileAccess.open(ASave.path(false), FileAccess.WRITE)
	af.store_string(FileAccess.get_file_as_string("res://tests/fixtures/altstaende/vor307/archipel.json"))
	af.close()
	_main._load_archipel(KB)
	if check(await wait_screen("game"), "Archipel vor #307 geladen"):
		eq(int(_main.get("_game").game.round_no), 4, "Archipel: Runde")
	ASave.delete(false)
	_main.queue_free()
	await frames(2)


## Speichern, Hauptmenü, „Spiel laden“ (Platz 1), Zuordnung bestätigen. Liefert den neuen Spielbildschirm oder null.
func _reload():
	_main._show_menu()
	await frames(3)
	_main.show_assign(1)
	await frames(2)
	for k in 4:
		if _main.screen() == "game":
			break
		press(&"accept")
		await frames(2)
	if not await wait_screen("game"):
		return null
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	return gs


## Wartet, bis der Mensch h würfeln darf (Tafel „Seit deinem Zug“ wird bestätigt); geprüft nach jedem Bild, bevor
## _play den Wurf auslösen würde.
func _to_own_roll(gs, h: int, me) -> bool:
	for k in FRAME_CAP:
		if gs.game.phase == Game.Phase.GAME_OVER:
			break
		if gs.game.phase == Game.Phase.ROLL and gs.game.active == h and gs.mode == "rolling":
			return true
		await _step(gs, me)
	print("  (eigener Wurf nicht erreicht: Modus %s, Phase %d, am Zug %d, Mensch %d, Zug %d)" % [gs.mode, gs.game.phase, gs.game.active, h, gs.game.turn_number])
	return false


## Ein Schritt wie in _play, ohne den Wurf auszulösen.
func _step(gs, me) -> void:
	await get_tree().process_frame
	var g = gs.game
	match gs.mode:
		"intro":
			InputRouter.pressed.emit(gs.intro_device(), &"accept")
			InputRouter.released.emit(gs.intro_device(), &"accept")
		"cover", "summary":
			press(&"accept")
		"board":
			if gs._board_sel >= 0:
				press(&"accept")
			else:
				me.step(g)
				gs._advance()
		"offer":
			press(&"back")
		"widget":
			me.step(g)
			gs._advance()


## Wirft und wartet auf die Landung (Phase verlässt ROLL).
func _throw_and_land(gs) -> bool:
	gs._throw()
	for i in 1200:
		if gs.game.phase != Game.Phase.ROLL:
			return true
		await get_tree().process_frame
	return false


func _cards(g) -> int:
	var n: int = 0
	for r in g.bank:
		n += int(r)
	for p in g.players:
		n += p.card_count()
	return n


## Neuladen bringt keinen neuen Wurf: speichern → würfeln → laden → würfeln = gleich; auch mitten im Flug gespeichert.
func test_reload_same_luck() -> void:
	_clear()
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	if not check(await wait_screen("game"), "Würfel: Partie gestartet"):
		return
	Engine.time_scale = 4.0
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var h: int = gs.single_human()
	var me := Bot.new(5)
	await _play(gs, func(): return gs.game.turn_number >= 3, me)
	if not check(await _to_own_roll(gs, h, me), "Würfel: eigener Wurf erreicht"):
		Engine.time_scale = 1.0
		return
	eq(gs.save_now(), "", "Würfel: vor dem Wurf gespeichert")
	var saved := SaveGame.state_hash(gs.game)
	check(await _throw_and_land(gs), "Würfel: erster Wurf gelandet")
	var first: Array = gs.game.last_roll.duplicate()
	var after := SaveGame.state_hash(gs.game)
	gs = await _reload()
	if not check(gs != null, "Würfel: geladen"):
		Engine.time_scale = 1.0
		return
	eq(SaveGame.state_hash(gs.game), saved, "Würfel: Stand vor dem Wurf geladen")
	check(await _to_own_roll(gs, h, Bot.new(5)), "Würfel: nach dem Laden wieder am Wurf")
	check(await _throw_and_land(gs), "Würfel: zweiter Wurf gelandet")
	eq(gs.game.last_roll, first, "Würfel: nach dem Laden dieselben Augen")
	eq(SaveGame.state_hash(gs.game), after, "Würfel: nach dem Laden derselbe Ertrag")
	# Mitten im Flug gespeichert (Pausemenü, Hauptmenü): Die Augen stehen schon fest und bleiben.
	gs = await _reload()
	check(await _to_own_roll(gs, h, Bot.new(5)), "Würfel: dritter Anlauf am Wurf")
	gs._throw()
	await frames(1)
	eq(gs.mode, "throwing", "Würfel: Würfel fliegen")
	eq(gs.save_now(), "", "Würfel: im Flug gespeichert")
	gs = await _reload()
	check(await _to_own_roll(gs, h, Bot.new(5)), "Würfel: nach Laden im Flug am Wurf")
	check(await _throw_and_land(gs), "Würfel: Wurf nach Laden im Flug gelandet")
	eq(gs.game.last_roll, first, "Würfel: im Flug gespeichert → dieselben Augen")
	Engine.time_scale = 1.0


## Gespeichert mitten in Angebot, Abwerfen, Sturm und Klau: Laden geht, das Angebot ist zurückgezogen (Karten bleiben),
## der Rest läuft weiter; zweimal geladen ergibt denselben Klau.
func test_reload_mid_states() -> void:
	_clear()
	await _new_main()
	_main.start_test_game(KB, {"mode": "bots", "opponents": 2, "speed": "fast"})
	if not check(await wait_screen("game"), "Zwischenstand: Partie gestartet"):
		return
	Engine.time_scale = 4.0
	var gs = _main.get("_game")
	gs.bot_delay = 0.0
	var h: int = gs.single_human()
	var me := Bot.new(5)
	await _play(gs, func(): return gs.game.turn_number >= 3, me)
	check(await _to_own_roll(gs, h, me), "Zwischenstand: eigener Zug")
	await _throw_and_land(gs)
	await _play(gs, func(): return gs.game.phase == Game.Phase.MAIN and gs.game.active == h, me)
	var g = gs.game
	# Offenes Angebot an einen Computer.
	var to: int = (h + 1) % g.players.size()
	var total := _cards(g)
	for r in 5:
		g.bank[r] += g.players[h].res[r] + g.players[to].res[r]
		g.players[h].res[r] = 0
		g.players[to].res[r] = 0
	g.players[h].res[0] = 1
	g.players[to].res[1] = 1
	g.bank[0] -= 1
	g.bank[1] -= 1
	check(g.propose_trade(to, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]).ok, "Angebot offen")
	var res_h: Array = g.players[h].res.duplicate()
	var res_to: Array = g.players[to].res.duplicate()
	eq(gs.save_now(), "", "mit offenem Angebot gespeichert")
	gs = await _reload()
	if not check(gs != null, "Angebot: geladen"):
		Engine.time_scale = 1.0
		return
	g = gs.game
	eq(g.phase, Game.Phase.MAIN, "Angebot: nach dem Laden zurückgezogen")
	eq(g.pending_trade, {}, "Angebot: nichts mehr offen")
	eq([g.players[h].res, g.players[to].res], [res_h, res_to], "Angebot: Karten unverändert")
	eq(_cards(g), total, "Angebot: keine Karte verloren")
	# Die 7 mit Abwerfen (der Mensch hat 15 Karten, mehr als jedes Volk halten darf), gespeichert vor dem Abwerfen.
	g.players[h].res = [3, 3, 3, 3, 3]
	for r in 5:
		g.bank[r] -= 3
	total = _cards(g)
	g.phase = Game.Phase.ROLL
	g.pending_dice = [3, 4]
	g.roll()
	eq(g.phase, Game.Phase.DISCARD, "Abwerfen offen")
	eq(gs.save_now(), "", "vor dem Abwerfen gespeichert")
	var ends: Array = []
	for run in 2:
		gs = await _reload()
		if not check(gs != null, "Abwerfen: geladen (%d)" % run):
			break
		g = gs.game
		eq(g.phase, Game.Phase.DISCARD, "Abwerfen: Phase bleibt (%d)" % run)
		var bot_me := Bot.new(9)
		await _play(gs, func(): return gs.game.phase == Game.Phase.MAIN, bot_me)
		eq(g.phase, Game.Phase.MAIN, "Abwerfen, Sturm, Klau erledigt (%d)" % run)
		check(g.players[h].card_count() <= 9, "abgeworfen (%d, %d Karten)" % [run, g.players[h].card_count()])
		eq(_cards(g), total, "Abwerfen: Karten erhalten (%d)" % run)
		ends.append(SaveGame.state_hash(g))
	eq(ends.size(), 2, "zweimal geladen")
	if ends.size() == 2:
		eq(ends[0], ends[1], "zweimal geladen: derselbe Sturm und Klau")
	Engine.time_scale = 1.0
