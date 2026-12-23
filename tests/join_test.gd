extends Node
## Beitrittsablauf der Lobby mit echten Autoloads (InputRouter, Audio), ohne Controller:
## Geräte werden über die InputRouter-Signale nachgestellt.
## Aufruf: godot --headless --path . res://tests/join_test.tscn

const LobbyScript = preload("res://scripts/ui/lobby.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const SetupScript = preload("res://scripts/ui/new_game_setup.gd")

var passed := 0
var failed := 0


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
	var saves := TestSaves.isolate("join_test_saves")
	test_lobby_join_flow()
	test_lobby_goal()
	test_setup_board()
	TestSaves.clear(saves)
	print("JOIN_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(ErrorGuard.code(failed == 0))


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


## Siegpunkt-Ziel: Vorgabe je Brett, Platz 1 stellt es (LT/RT, 5–25), Start gibt es mit. Die Brettgröße kommt aus
## „Neues Spiel“ (defaults.board): ⯇ ⯈ ändern sie in der Lobby nicht mehr.
func test_lobby_goal() -> void:
	var router = get_tree().root.get_node_or_null("InputRouter")
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	lobby.start_requested.connect(func(seats, opts): started.append(opts))
	eq(lobby.win_points, 10, "Ziel: Vorgabe Normal")
	router.pressed.emit(0, &"accept")
	router.pressed.emit(1, &"accept")
	router.pressed.emit(1, &"rt")
	eq(lobby.win_points, 10, "Platz 2 stellt das Ziel nicht")
	var arrow_x: float = lobby._goal_r.position.x
	router.pressed.emit(0, &"rt")
	eq(lobby.win_points, 11, "RT: Ziel + 1 (Platz 1, auch vor Bereit)")
	router.pressed.emit(0, &"accept")
	check(lobby._seats[0].locked, "Platz 1 bereit")
	for k in 16:
		router.pressed.emit(0, &"rt")
	eq(lobby.win_points, lobby.win_max(), "RT bleibt am Höchstwert des Bretts stehen")
	eq(lobby.win_max(), 17, "Normal: höchstens 17 (alle Gebäude und beide Titel)")
	check(lobby._goal_r.modulate.a < 1.0 and lobby._goal_l.modulate.a == 1.0, "Pfeil am Rand ausgegraut")
	for k in 20:
		router.pressed.emit(0, &"lt")
	eq(lobby.win_points, 5, "LT bleibt bei 5 stehen")
	check(lobby._goal_l.modulate.a < 1.0, "linker Pfeil am Rand ausgegraut")
	for k in 4:
		router.pressed.emit(0, &"rt")
	eq(lobby.win_points, 9, "RT wieder hoch")
	eq(lobby._goal_label.text, "Ziel: 9 Punkte", "Anzeige")
	eq(lobby._goal_r.position.x, arrow_x, "Pfeil bleibt an seinem Platz")
	eq(lobby.net_state().get("win"), 9, "Gäste bekommen das Ziel")
	router.pressed.emit(0, &"right")
	eq(lobby.get_options().board, "standard", "⯈ ändert die Brettgröße in der Lobby nicht")
	eq(lobby.win_points, 9, "Ziel bleibt")
	var big = LobbyScript.new()
	big.defaults = {"board": "gross"}
	add_child(big)
	eq(big.get_options().board, "gross", "Brett aus „Neues Spiel“: Groß")
	eq(big.win_points, 15, "Ziel startet mit der Vorgabe von Groß")
	eq(big.win_max(), 23, "Groß: höchstens 23 (7 Siedlungen, 6 Städte, beide Titel)")
	var guest = LobbyScript.new()
	add_child(guest)
	guest.net_role = "guest"
	guest.net_apply(big.net_state())
	big.free()
	eq(guest.win_points, 15, "Gast übernimmt das Ziel")
	eq(guest.get_options().board, "gross", "Gast sieht die Brettgröße des Hosts")
	guest.net_apply({"seats": [], "win": 99})
	eq(guest.win_points, 15, "ungültiges Ziel bleibt aus")
	router.pressed.emit(0, &"lt")
	router.pressed.emit(1, &"accept")
	router.pressed.emit(0, &"start")
	if eq(started.size(), 1, "Start"):
		eq(int(started[0].get("win_points", 0)), 8, "Start gibt das Ziel mit")
	guest.queue_free()
	lobby.queue_free()


## „Neues Spiel“ / „Online hosten“: Die Brettgröße wird vor der Lobby gewählt; Archipel zeigt sie nur an.
func test_setup_board() -> void:
	SetupScript.last_values = {}
	SetupScript.last_mode = "classic"
	var t = SetupScript.new()
	t.online = true
	add_child(t)
	t.setup(1, "riesig")
	eq(t.rows, ["mode", "board", "start"], "Online hosten: Modus, Brett, Weiter")
	eq(t.values.board, "riesig", "Vorbelegung aus den Einstellungen")
	var got := []
	t.start_requested.connect(func(v): got.append(v))
	t.handle(&"up")
	eq(t.current_row(), "board", "über Weiter: Brett")
	t.handle(&"right")
	eq(t.values.board, "standard", "⯈ nach Sehr groß wieder Normal")
	t.handle(&"up")
	t.handle(&"right")
	eq(t.mode, "archipel", "Modus: Archipel")
	t.handle(&"down")
	t.handle(&"right")
	eq(t.values.board, "standard", "Archipel: Brett lässt sich nicht ändern")
	check(t.value_text("board") == "Inselwelt", "Archipel: eigene Inselwelt")
	t.handle(&"up")
	t.handle(&"left")
	eq(t.mode, "classic", "online nur Klassisch und Archipel")
	t.handle(&"down")
	t.handle(&"right")
	t.handle(&"accept")
	t.handle(&"down")
	t.handle(&"accept")
	if eq(got.size(), 1, "Weiter"):
		eq(str(got[0].get("board", "")), "riesig", "Weiter gibt die Brettgröße mit")
	eq(SetupScript.last_values, {"board": "riesig"}, "online merkt sich nur das Brett")
	t.free()
	var local = SetupScript.new()
	add_child(local)
	local.setup(2)
	eq(local.rows, ["mode", "controllers", "players", "board", "start"], "Neues Spiel: Brett über Weiter")
	eq(local.values.board, "riesig", "zuletzt gewähltes Brett bleibt")
	local.free()
	SetupScript.last_values = {}
