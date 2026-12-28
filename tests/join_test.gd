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
	_test_code_suggested()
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


## Siegpunkt-Ziel in der Lobby: nur Anzeige. Es kommt aus „Neues Spiel“ (defaults.win_points, sonst Vorgabe des
## Bretts); LT/RT ändern es nicht mehr, Gäste übernehmen den Wert des Hosts, Start gibt es mit.
func test_lobby_goal() -> void:
	var router = get_tree().root.get_node_or_null("InputRouter")
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	lobby.start_requested.connect(func(seats, opts): started.append(opts))
	eq(lobby.win_points, 10, "Ziel: Vorgabe Normal")
	router.pressed.emit(0, &"accept")
	router.pressed.emit(1, &"accept")
	router.pressed.emit(0, &"rt")
	router.pressed.emit(0, &"accept")
	router.pressed.emit(0, &"rt")
	router.pressed.emit(0, &"lt")
	router.pressed.emit(0, &"lt")
	eq(lobby.win_points, 10, "LT/RT ändern das Ziel in der Lobby nicht")
	eq(lobby._goal_label.text, "Ziel: 10 Punkte", "Anzeige")
	var shown: Array = []
	for c in lobby._footer.get_children():
		if c is Label:
			shown.append(c.text)
	check(not shown.has("Ziel ändern"), "kein Hinweis „Ziel ändern“ mehr")
	router.pressed.emit(0, &"right")
	eq(lobby.get_options().board, "standard", "⯈ ändert die Brettgröße in der Lobby nicht")
	var big = LobbyScript.new()
	big.defaults = {"board": "gross"}
	add_child(big)
	eq(big.get_options().board, "gross", "Brett aus „Neues Spiel“: Groß")
	eq(big.win_points, 15, "ohne Wahl: Vorgabe von Groß")
	big.free()
	# Sehr klein: Vorgabe 6, höchstens 3 Plätze (vier Startsiedlungen fänden auf 7 Feldern nicht sicher Platz).
	var tiny = LobbyScript.new()
	tiny.defaults = {"board": "sehr_klein"}
	add_child(tiny)
	eq([tiny.get_options().board, tiny.win_points, tiny.win_max(), tiny.max_seats()], ["sehr_klein", 6, 11, 3], "Sehr klein: Ziel 6 (höchstens 11), 3 Plätze")
	tiny.free()
	var small = LobbyScript.new()
	small.defaults = {"board": "klein"}
	add_child(small)
	eq([small.get_options().board, small.win_points, small.win_max(), small.max_seats()], ["klein", 8, 14, 4], "Klein: Ziel 8 (höchstens 14), 4 Plätze")
	small.free()
	big = LobbyScript.new()
	big.defaults = {"board": "gross", "win_points": 21}
	add_child(big)
	eq(big.win_points, 21, "Siegpunkte aus „Neues Spiel“")
	var guest = LobbyScript.new()
	add_child(guest)
	guest.net_role = "guest"
	guest.net_apply(big.net_state())
	big.free()
	eq(guest.win_points, 21, "Gast übernimmt das Ziel des Hosts")
	eq(guest.get_options().board, "gross", "Gast sieht die Brettgröße des Hosts")
	guest.net_apply({"seats": [], "win": 99})
	eq(guest.win_points, 21, "ungültiges Ziel bleibt aus")
	var capped = LobbyScript.new()
	capped.defaults = {"win_points": 25}
	add_child(capped)
	eq(capped.win_points, 17, "zu hohes Ziel: auf den Höchstwert des Bretts begrenzt")
	capped.free()
	router.pressed.emit(1, &"accept")
	router.pressed.emit(0, &"start")
	if eq(started.size(), 1, "Start"):
		eq(int(started[0].get("win_points", 0)), 10, "Start gibt das Ziel mit")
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
	eq(t.rows, ["mode", "board", "win", "start"], "Online hosten: Modus, Brett, Siegpunkte, Weiter")
	eq(t.values.board, "riesig", "Vorbelegung aus den Einstellungen")
	eq(t.values.win, 20, "Siegpunkte: Vorgabe von Sehr groß")
	var got := []
	t.start_requested.connect(func(v): got.append(v))
	t.handle(&"up")
	t.handle(&"up")
	eq(t.current_row(), "board", "über Siegpunkte: Brett")
	t.handle(&"right")
	eq(t.values.board, "sehr_klein", "⯈ nach Sehr groß: Sehr klein")
	eq(t.values.win, 6, "unverändert: Siegpunkte springen auf die Vorgabe von Sehr klein")
	t.handle(&"right")
	eq(t.values.board, "klein", "⯈ Klein")
	eq(t.values.win, 8, "Vorgabe von Klein")
	t.handle(&"right")
	eq(t.values.board, "standard", "⯈ Normal")
	eq(t.values.win, 10, "Siegpunkte springen auf die Vorgabe von Normal")
	t.handle(&"up")
	t.handle(&"right")
	eq(t.mode, "archipel", "Modus: Archipel")
	t.handle(&"down")
	t.handle(&"right")
	eq(t.values.board, "standard", "Archipel: Brett lässt sich nicht ändern")
	check(t.value_text("board") == "Inselwelt", "Archipel: eigene Inselwelt")
	t.handle(&"down")
	t.handle(&"right")
	eq(t.values.win, 10, "Archipel: Siegpunkte lassen sich nicht ändern")
	t.handle(&"up")
	t.handle(&"up")
	t.handle(&"left")
	eq(t.mode, "classic", "online nur Klassisch und Archipel")
	t.handle(&"down")
	t.handle(&"right")
	t.handle(&"accept")
	eq(t.values.board, "riesig", "wieder Sehr groß")
	eq(t.values.win, 20, "Vorgabe von Sehr groß")
	t.handle(&"down")
	eq(t.current_row(), "win", "unter dem Brett: Siegpunkte")
	t.handle(&"right")
	eq(t.values.win, 21, "⯈: Siegpunkte + 1")
	for k in 10:
		t.handle(&"right")
	eq(t.values.win, 25, "bleibt am Höchstwert von Sehr groß stehen")
	t.handle(&"up")
	t.handle(&"left")
	eq(t.values.board, "gross", "⯇: Groß")
	eq(t.values.win, 15, "verändert: springt trotzdem auf die Vorgabe von Groß")
	t.handle(&"down")
	t.handle(&"right")
	eq(t.values.win, 16, "danach frei verstellbar")
	t.handle(&"up")
	t.handle(&"right")
	eq(t.values.win, 20, "erneuter Wechsel: Vorgabe von Sehr groß")
	t.handle(&"down")
	for k in 30:
		t.handle(&"left")
	eq(t.values.win, 4, "bleibt bei 4 stehen")
	t.handle(&"right")
	t.handle(&"down")
	t.handle(&"accept")
	if eq(got.size(), 1, "Weiter"):
		eq(str(got[0].get("board", "")), "riesig", "Weiter gibt die Brettgröße mit")
		eq(int(got[0].get("win", 0)), 5, "Weiter gibt die Siegpunkte mit")
	eq(SetupScript.last_values, {"board": "riesig", "win": 5}, "online merkt sich nur Brett und Siegpunkte")
	t.free()
	var local = SetupScript.new()
	add_child(local)
	local.setup(2)
	eq(local.rows, ["mode", "controllers", "players", "board", "win", "start"], "Neues Spiel: Brett und Siegpunkte über Weiter")
	eq(local.values.board, "riesig", "zuletzt gewähltes Brett bleibt")
	eq(local.values.win, 5, "zuletzt gewählte Siegpunkte bleiben")
	# Bild der Plätze: je Gerät ein Feld mit so vielen Figuren, wie Spieler daran sitzen; dahinter die Computer.
	const SeatPicture = preload("res://scripts/ui/seat_picture.gd")
	for v in [[1, 1, [1], 2], [2, 3, [2, 1], 0], [1, 4, [4], 0], [3, 4, [2, 1, 1], 0], [4, 4, [1, 1, 1, 1], 0]]:
		eq(SeatPicture.groups(v[0], v[1]), v[2], "%d Geräte, %d Spieler: Verteilung" % [v[0], v[1]])
		local.values.controllers = v[0]
		local.values.players = v[1]
		local._render()
		eq(local.computers(), v[3], "%d Spieler: Computer füllen auf" % v[1])
		check(local._seats.visible and local._note.text == "", "Plätze stehen als Bild da, kein Satz daneben")
		eq(local._seats.get_child_count(), v[2].size() + (1 if v[3] > 0 else 0), "je Gerät ein Feld, dazu die Computer")
	local._index = local.rows.find("board")
	local._render()
	check(not local._seats.visible and local._note.text != "", "Brettgröße: Felder und Häfen statt der Plätze")
	local.setup(2)
	local.free()
	SetupScript.last_values = {}
	SetupScript.last_win_touched = false
	var fresh = SetupScript.new()
	add_child(fresh)
	fresh.setup(1, "gross")
	eq(fresh.values.win, 15, "ohne Wahl: Vorgabe von Groß")
	fresh.free()
	# Wie zuletzt (QoL): Die Wahl vom letzten Spielstart kommt aus der Optionsdatei zurück.
	SetupScript.recall({"mode": "archipel", "controllers": 3, "players": 4, "board": "gross", "win": 12, "win_touched": true})
	var again = SetupScript.new()
	add_child(again)
	again.setup(1, "standard")
	eq(again.mode, "archipel", "Modus vom letzten Mal")
	eq(again.values.controllers, 2, "nie mehr Geräte als jetzt da sind (1 Controller + Tastatur)")
	eq(again.values.players, 4, "Spielerzahl vom letzten Mal")
	eq(again.values.board, "gross", "Brett vom letzten Mal")
	eq(again.values.win, 12, "verstellte Siegpunkte vom letzten Mal")
	eq(again.current_row(), "start", "Fokus auf Weiter: ein Druck genügt")
	again.handle(&"accept")
	eq(SetupScript.remembered(), {"mode": "archipel", "controllers": 2, "players": 4, "board": "gross", "win": 12, "win_touched": true}, "gemerkt wird, was gestartet wurde")
	SetupScript.recall({"mode": "classic", "players": 1})
	eq(SetupScript.last_mode, "archipel", "in der Sitzung Gewähltes geht vor")
	again.free()
	SetupScript.last_values = {}
	SetupScript.last_win_touched = false
	SetupScript.last_mode = "classic"


## „Online beitreten“ mit dem Code vom letzten Mal (QoL): Verbinden nimmt ihn, Tippen oder Löschen ersetzt ihn ganz.
func _test_code_suggested() -> void:
	var CodeEntry = load("res://scripts/ui/code_entry.gd")
	var e = CodeEntry.new()
	e.text = "K7P-2QX"
	e.suggested = true
	add_child(e)
	eq(e.text, "K7P2QX", "Vorschlag steht da")
	eq(str(CodeEntry.KEY_ROWS[e.row][e.col]), "Verbinden", "Vorschlag: Auswahl auf Verbinden")
	var got: Array = []
	e.done.connect(func(c: String): got.append(c))
	e.handle(&"accept")
	eq(got, ["K7P-2QX"], "ein Druck verbindet mit dem Code vom letzten Mal")
	e.type("A")
	eq(e.text, "A", "erstes getipptes Zeichen ersetzt den Vorschlag")
	e.type("B")
	eq(e.text, "AB", "danach wird normal weitergetippt")
	e.free()
	e = CodeEntry.new()
	e.text = "K7P2QX"
	e.suggested = true
	add_child(e)
	e.handle(&"x")
	eq(e.text, "", "Löschen nimmt den ganzen Vorschlag weg")
	e.free()
	e = CodeEntry.new()
	e.text = "K7P"
	e.suggested = true
	add_child(e)
	check(not e.suggested, "unvollständiger Code ist kein Vorschlag")
	e.handle(&"x")
	eq(e.text, "K7", "dann löscht X ein Zeichen")
	e.free()
