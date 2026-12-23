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


func _ready() -> void:
	_clear()
	# Zuletzt benutzte Namen des Nutzers weder lesen noch schreiben.
	load("res://scripts/core/player_names.gd").path = ""
	# Diese Prüfung zählt die Einträge des Hauptmenüs ohne „Online spielen“ (das prüft online_test).
	load("res://scripts/ui/main_menu.gd").online_enabled = false
	await test_save_continue_to_win()
	await test_overwrite_and_broken()
	await test_duo_after_load()
	await test_resigned_after_load()
	_clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	print("SAVE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	Audio.quit_game(0 if failed == 0 else 1)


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
	eq(menu._items.map(func(it): return it.id), ["new", "load", "tutorial", "options", "quit"], "mit Spielstand: Spiel laden unter Neues Spiel")
	press(&"down")
	press(&"accept")  # Spiel laden
	eq(menu.page, "load", "Spiel laden offen")
	eq(menu._widget.index + 1, SaveSlots.latest(), "Auswahl auf dem jüngsten Spielstand")
	press(&"accept")  # laden
	if not check(await wait_screen("lobby"), "Zuordnungs-Tafel"):
		return
	await frames(2)
	press(&"accept")  # Tastatur nimmt das Menschen-Volk
	press(&"accept")  # bestätigt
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
	eq(v.confirm, "overwrite", "Rückfrage vor dem Überschreiben")
	press(&"back")
	eq(v.confirm, "", "B bricht die Rückfrage ab")
	press(&"accept")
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
	eq(v.confirm, "delete", "Rückfrage vor dem Löschen")
	press(&"accept")
	eq(SaveSlots.read(3).status, "empty", "beschädigter Platz gelöscht")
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
