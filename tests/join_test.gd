extends Node
## Beitrittsablauf der Lobby mit echten Autoloads (InputRouter, Audio), ohne Controller:
## Geräte werden über die InputRouter-Signale nachgestellt.
## Aufruf: godot --headless --path . res://tests/join_test.tscn

const LobbyScript = preload("res://scripts/ui/lobby.gd")
const TestSaves = preload("res://tests/test_saves.gd")

var passed := 0
var failed := 0


func _ready() -> void:
	var saves := TestSaves.isolate("join_test_saves")
	test_lobby_join_flow()
	TestSaves.clear(saves)
	print("JOIN_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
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


func test_lobby_join_flow() -> void:
	var router = get_tree().root.get_node_or_null("InputRouter")
	var audio = get_tree().root.get_node_or_null("Audio")
	if not check(router != null and audio != null, "Autoloads vorhanden"):
		return
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	var back := []
	lobby.start_requested.connect(func(seats, opts): started.append([seats, opts]))
	lobby.back_requested.connect(func(): back.append(true))
	check(not audio.auto_ui, "Lobby spielt eigene Töne (auto_ui aus)")
	# Vier Controller (Geräte 0–3): jede Taste außer Zurück tritt bei, auch eine ohne Befehl.
	router.pressed.emit(0, &"x")
	router.pressed.emit(1, &"accept")
	router.any_button.emit(2)
	router.pressed.emit(3, &"lb")
	eq(lobby._seats.size(), 4, "4 Geräte mit je 1 Tastendruck beigetreten")
	var devs := []
	for s in lobby._seats:
		devs.append(s.device)
	eq(devs, [0, 1, 2, 3], "Plätze in Beitrittsreihenfolge")
	var peoples := {}
	for s in lobby._seats:
		peoples[s.idx] = true
	eq(peoples.size(), 4, "jeder bekommt gleich ein anderes Volk")
	# Fünftes Gerät: kein Platz mehr.
	router.pressed.emit(4, &"accept")
	eq(lobby._seats.size(), 4, "kein fünfter Platz")
	# Richtungen und Zurück eines freien Geräts treten nicht bei.
	router.pressed.emit(5, &"left")
	eq(lobby._seats.size(), 4, "Richtung tritt nicht bei")
	# Bereit, Bereit lösen, Platz verlassen, wieder beitreten.
	router.pressed.emit(0, &"accept")
	check(lobby._seats[0].locked, "A: bereit")
	router.pressed.emit(0, &"back")
	check(not lobby._seats[0].locked, "B: Bereit gelöst")
	router.pressed.emit(3, &"back")
	eq(lobby._seats.size(), 3, "B (nicht bereit): Platz verlassen")
	router.pressed.emit(3, &"y")
	eq(lobby._seats.size(), 4, "wieder beigetreten")
	# Volkswahl: vergebene (bereite) Völker werden übersprungen.
	router.pressed.emit(1, &"accept")
	var taken: int = lobby._seats[1].idx
	for k in 4:
		router.pressed.emit(2, &"right")
		check(lobby._seats[2].idx != taken, "vergebenes Volk wird übersprungen")
	# Start geht erst, wenn alle bereit sind.
	router.pressed.emit(1, &"start")
	eq(started.size(), 0, "kein Start, solange nicht alle bereit")
	for d in 4:
		router.pressed.emit(d, &"accept")
	check(lobby.all_ready(), "alle bereit")
	# Controller-Verlust gibt den Platz frei, ein neues Gerät übernimmt mit beliebiger Taste.
	router.device_connection.emit(2, false)
	eq(lobby._seats.size(), 3, "getrennter Controller: Platz frei")
	router.pressed.emit(6, &"rb")
	router.pressed.emit(6, &"accept")
	eq(lobby._seats.size(), 4, "neues Gerät tritt bei")
	check(lobby.all_ready(), "wieder alle bereit")
	# Automatischer Start: Balken läuft, Zurück eines freien Geräts bricht ab und es bleibt abgebrochen.
	lobby._process(0.5)
	check(lobby.countdown > 0.0, "alle bereit: Start-Balken läuft")
	router.pressed.emit(8, &"back")
	check(lobby.auto_cancelled, "Zurück bricht den automatischen Start ab")
	lobby._process(lobby.COUNTDOWN + 0.5)
	lobby._process(lobby.COUNTDOWN + 0.5)
	eq(started.size(), 0, "abgebrochen bleibt abgebrochen, obwohl alle bereit sind")
	# Neues Bereit (lösen und wieder bestätigen) gibt den automatischen Start wieder frei.
	router.pressed.emit(1, &"back")
	router.pressed.emit(1, &"accept")
	check(not lobby.auto_cancelled, "neues Bereit hebt den Abbruch auf")
	router.pressed.emit(8, &"back")
	check(lobby.auto_cancelled, "erneut abgebrochen")
	router.pressed.emit(0, &"start")
	eq(started.size(), 1, "Start/+ startet sofort")
	if started.size() == 1:
		var seats: Array = started[0][0]
		eq(seats.size(), 4, "4 Plätze übergeben")
		var ids := {}
		for s in seats:
			ids[s.people] = true
		eq(ids.size(), 4, "4 verschiedene Völker")
	# Nach dem Start keine weiteren Aktionen.
	router.pressed.emit(7, &"accept")
	eq(lobby._seats.size(), 4, "nach Start kein Beitritt mehr")
	# Leere Lobby: Zurück führt ins Hauptmenü.
	lobby.reset()
	router.pressed.emit(0, &"back")
	eq(back.size(), 1, "leere Lobby: Zurück -> Hauptmenü")
	check(not lobby.auto_cancelled, "reset hebt den Abbruch auf")
	# Physisches Steuerkreuz tritt bei, der Stick nicht (leichtes Wackeln soll niemanden anmelden).
	var stick := InputEventJoypadMotion.new()
	stick.device = 10
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	router._input(stick)
	eq(lobby._seats.size(), 0, "Stick tritt nicht bei")
	stick.axis_value = 0.0
	router._input(stick)
	var dpad := InputEventJoypadButton.new()
	dpad.device = 9
	dpad.button_index = JOY_BUTTON_DPAD_LEFT
	dpad.pressed = true
	router._input(dpad)
	eq(lobby._seats.size(), 1, "Steuerkreuz tritt bei")
	if lobby._seats.size() == 1:
		eq(lobby._seats[0].device, 9, "Platz gehört dem Gerät mit Steuerkreuz")
	dpad.pressed = false
	router._input(dpad)
	remove_child(lobby)
	lobby.free()
	check(audio.auto_ui, "auto_ui nach der Lobby wieder an")
