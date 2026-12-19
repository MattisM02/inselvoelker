extends Node
## Online-Spiel mit echtem Hauptprogramm: Menü, Code-Eingabe, Lobby des Hosts mit einem Gast über eine echte,
## verschlüsselte Verbindung auf 127.0.0.1, Spiegel-Lobby beim Gast.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/online_test.tscn

const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const OnlineBanner = preload("res://scripts/ui/online_banner.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KEYBOARD := -1

var passed := 0
var failed := 0
var router: Node
var main


func _ready() -> void:
	var saves := TestSaves.isolate("online_test_saves")
	OnlineSession.internet_enabled = false
	OnlineSession.bind_address = "127.0.0.1"
	MainMenu.online_enabled = true
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = saves
	main.game_seed = 5
	add_child(main)
	await frames(5)
	await test_menu()
	await test_stun_parse()
	await test_lobby()
	main.queue_free()
	await frames(3)
	TestSaves.clear(saves)
	print("ONLINE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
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


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## Wartet (höchstens ms Millisekunden), bis cond stimmt; die Sitzungen laufen dabei weiter.
func wait_for(cond: Callable, ms := 5000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func press(cmd: StringName, device := KEYBOARD) -> void:
	router.pressed.emit(device, cmd)


func menu():
	return main._menu_layer.get_child(0)


func lobby():
	return main._lobby_layer.get_child(0)


func test_menu() -> void:
	var m = menu()
	check(MainMenu.items().any(func(it): return it.id == "online"), "Hauptmenü hat „Online spielen“")
	m._on_main_choice("online")
	eq(m.page, "online", "Seite „Online spielen“")
	press(&"down")
	press(&"accept")
	eq(m.page, "join", "„Online beitreten“ öffnet die Code-Eingabe")
	var e: CodeEntry = m._widget
	# Controller: Taste wählen und drücken.
	press(&"accept")
	eq(e.text, "0", "A tippt die gewählte Taste")
	press(&"right")
	press(&"accept")
	eq(e.text, "01", "Steuerkreuz wählt die nächste Taste")
	press(&"x")
	eq(e.text, "0", "X löscht ein Zeichen")
	e.type("oil")
	eq(e.text, "0011", "O wird als 0 gelesen, I und L als 1")
	press(&"start")
	check(e._note.text != "" and m.page == "join", "unvollständiger Code: Meldung, Tafel bleibt")
	var good := NetCode.encode_short(NetCode.new_secret())
	e.text = ""
	e.type(good.to_lower())
	eq(NetCode.pretty(e.text), good, "ganzer Code eingefügt (Kleinbuchstaben, Bindestriche)")
	eq([e.row, e.col], [4, 2], "voller Code: Auswahl springt auf „Verbinden“")
	eq(e.text.length(), 16, "der kurze Code hat 16 Zeichen")
	var typo := e.text.substr(0, 5) + ("A" if e.text[5] != "A" else "B") + e.text.substr(6)
	var long_code := NetCode.normalize(NetCode.encode("127.0.0.1", 24699, NetCode.new_secret()))
	check(NetCode.decode(long_code).ok and long_code.length() == 24, "der lange Code gilt weiter")
	e.text = typo
	press(&"start")
	check(e._note.text.contains("Tippfehler"), "Tippfehler: Meldung statt Verbindungsversuch")
	check(main.online() == null, "kein Verbindungsversuch bei falschem Code")
	# Richtiger Code, aber kein Host: Meldung in der Tafel.
	e.text = NetCode.normalize(good)
	press(&"start")
	check(main.online() != null and main.online().role == "guest", "Verbindungsversuch läuft")
	eq(m._widget._note.text, "Verbinde …", "Meldung „Verbinde …“")
	check(await wait_for(func(): return main.online() == null, 20000), "ohne Host endet der Versuch von selbst")
	eq(menu().page, "join", "zurück in der Code-Eingabe")
	eq(menu()._widget._note.text, OnlineSession.WHY_NOBODY, "Grund steht in der Tafel: Code stimmt nicht oder Spiel nicht mehr offen")
	eq(NetCode.pretty(menu()._widget.text), good, "der Code steht noch da")
	press(&"back")  # löscht ein Zeichen
	menu()._widget.text = ""
	press(&"back")
	eq(menu().page, "online", "Zurück führt zur Seite „Online spielen“")
	press(&"back")
	eq(menu().page, "main", "Zurück führt ins Hauptmenü")


func test_stun_parse() -> void:
	# Antwort eines STUN-Servers mit XOR-MAPPED-ADDRESS 203.0.113.7:54321.
	var req := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
	var resp := PackedByteArray([1, 1, 0, 12, 0x21, 0x12, 0xA4, 0x42, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,
		0, 0x20, 0, 8, 0, 1, 0xD4 ^ 0x21, 0x31 ^ 0x12, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 7 ^ 0x42])
	eq(OnlineSession._stun_parse(resp, req), "203.0.113.7", "öffentliche Adresse aus der STUN-Antwort")
	resp[9] = 99
	eq(OnlineSession._stun_parse(resp, req), "", "fremde Antwort wird verworfen")
	check(OnlineSession._is_public("203.0.113.7") and not OnlineSession._is_public("192.168.1.5")
		and not OnlineSession._is_public("10.0.0.1") and not OnlineSession._is_public("100.64.0.1")
		and not OnlineSession._is_public("x"), "private und öffentliche Adressen unterschieden")


func test_lobby() -> void:
	menu()._on_main_choice("online")
	press(&"accept")
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and is_instance_valid(main._lobby_layer), "„Online hosten“ öffnet die Lobby"):
		return
	var lb: Lobby = lobby()
	eq(lb.net_role, "host", "Lobby im Host-Modus")
	eq(lb._seats.size(), 1, "der Host sitzt schon auf Platz 1")
	var code: String = s.best_code()
	var d: Dictionary = NetCode.decode(code)
	check(d.ok and d.short and d.secret == s.secret, "kurzer Einladungscode ohne Adresse")
	var dl: Dictionary = NetCode.decode(s.code_lan())
	check(dl.ok and dl.ip == "127.0.0.1" and dl.port == s.port, "der lange Code zeigt auf den Host")
	var banner: OnlineBanner = main._lobby_layer.get_child(1)
	check(banner._code.text.contains(code), "Tafel zeigt den Code")
	check(banner._info.text != "", "Tafel sagt, wo der Code gilt")
	var before := banner.get_global_rect()

	# Gast (zweite Sitzung im selben Prozess, eigene Spiegel-Lobby).
	var gs := OnlineSession.new()
	add_child(gs)
	var ready := [false]
	gs.guest_ready.connect(func(): ready[0] = true)
	eq(gs.join(code, "Anna"), "", "Gast verbindet sich")
	check(await wait_for(func(): return ready[0]), "Gast ist in der Lobby")
	eq(lb._seats.size(), 2, "Gast sitzt beim Host auf Platz 2")
	eq(lb.seat_name(1), "Anna", "mit seinem Namen")
	eq(lb._kind(int(lb._seats[1].device)), "online", "als Online-Mitspieler")
	eq(lb._cards[1].device.text, "Online", "Karte zeigt „Online“")
	var glayer := CanvasLayer.new()
	add_child(glayer)
	var gl := Lobby.new()
	glayer.add_child(gl)
	# Im Test teilen sich beide Lobbys einen Prozess: Die Tasten des Tests gehen gezielt an eine von beiden.
	router.pressed.disconnect(gl.handle_pressed)
	router.any_button.disconnect(gl._on_any_button)
	router.pointer_moved.disconnect(gl.handle_pointer)
	gs.attach_lobby(gl)
	await frames(2)
	eq(gl.net_role, "guest", "Spiegel-Lobby beim Gast")
	eq(gl._seats.size(), 2, "Gast sieht beide Plätze")
	eq(gl.seat_name(1), "Anna", "Gast sieht seinen Namen")
	eq(gl._net_seat_mine(), 1, "sein eigener Platz ist Platz 2")
	eq(gl._kind(int(gl._seats[0].device)), "online", "der Host ist für den Gast ein Online-Mitspieler")

	# Gast wechselt das Volk und meldet bereit: alles läuft über den Host.
	# Der Host tippt derweil seinen Namen: Das hält den Gast nicht auf.
	press(&"up")
	check(lb.is_naming(), "Host tippt seinen Namen")
	var idx0: int = lb._seats[1].idx
	gl.handle_pressed(KEYBOARD, &"right")
	check(await wait_for(func(): return int(lb._seats[1].idx) != idx0), "Volkswechsel kommt beim Host an")
	check(await wait_for(func(): return int(gl._seats[1].idx) == int(lb._seats[1].idx)), "und zurück beim Gast")
	gl.handle_pressed(KEYBOARD, &"accept")
	check(await wait_for(func(): return bool(lb._seats[1].locked)), "Gast ist bereit (beim Host)")
	check(await wait_for(func(): return bool(gl._seats[1].locked)), "Gast ist bereit (bei sich)")
	check(lb.is_naming(), "die Eingabe des Hosts blieb dabei offen")
	press(&"start")
	check(not lb.is_naming(), "Host ist mit dem Namen fertig")
	# Ein Gast kann weder Computer holen noch starten noch fremde Plätze ändern.
	gl.handle_pressed(KEYBOARD, &"x")
	gl.handle_pressed(KEYBOARD, &"start")
	press(&"accept")  # der Host meldet sich bereit: sein Volk ist vergeben
	gs.client.link.send(0, {"t": "lobby", "cmd": "pick", "v": int(lb._seats[0].idx)})
	await frames(20)
	eq(lb._seats.size(), 2, "Gast kann keine Computer holen")
	check(not lb._started, "Gast kann nicht starten")
	eq(int(lb._seats[1].idx) != int(lb._seats[0].idx), true, "Gast kann dem Host das Volk nicht nehmen")
	gl.handle_pressed(KEYBOARD, &"back")
	check(await wait_for(func(): return not bool(lb._seats[1].locked)), "Zurück löst „bereit“")
	# Völker-Tafel beim Gast: blättern und wählen.
	gl.handle_pressed(KEYBOARD, &"y")
	check(gl.detail_open(1), "Völker-Tafel beim Gast offen")
	var want := -1
	for k in gl._people_ids.size():
		if not gl._blocked_for(k, 1) and k != int(gl._seats[1].idx):
			want = k
	gl._cards[1].detail_idx = want
	gl.handle_pressed(KEYBOARD, &"accept")
	check(await wait_for(func(): return int(lb._seats[1].idx) == want), "Volk aus der Tafel gewählt")

	# Host stellt etwas um: Der Gast sieht es.
	press(&"x")
	check(await wait_for(func(): return gl._seats.size() == 3 and bool(gl._seats[2].get("bot", false))), "Gast sieht den Computer des Hosts")
	press(&"accept")
	await frames(2)
	eq(banner.get_global_rect(), before, "die Code-Tafel hat sich nicht bewegt")

	# Voll: Der vierte Platz geht an einen zweiten Gast, ein dritter Gast verdrängt den Computer nicht doppelt.
	var g2 := OnlineSession.new()
	add_child(g2)
	eq(g2.join(code, "Ben"), "", "zweiter Gast verbindet sich")
	check(await wait_for(func(): return lb._seats.size() == 4), "zweiter Gast sitzt")
	var g3 := OnlineSession.new()
	add_child(g3)
	g3.join(code, "Cem")
	check(await wait_for(func(): return lb.human_count() == 4), "dritter Gast: der Computer macht Platz")
	eq(lb._seats.size(), 4, "es bleiben vier Plätze")
	var g4 := OnlineSession.new()
	add_child(g4)
	var why := [""]
	g4.guest_closed.connect(func(w): why[0] = w)
	g4.join(code, "Dora")
	check(await wait_for(func(): return why[0] != ""), "vierter Gast wird abgewiesen")
	eq(lb._seats.size(), 4, "die Lobby bleibt bei vier Plätzen")

	# Gast geht: Platz wird frei.
	g3.close()
	check(await wait_for(func(): return lb._seats.size() == 3, 20000), "Gast weg: Platz frei")
	check(await wait_for(func(): return gl._seats.size() == 3), "die anderen Gäste sehen es")

	# Host schließt die Lobby: Gäste fliegen mit Meldung raus.
	var gone := [""]
	gs.guest_closed.connect(func(w): gone[0] = w)
	for i in 4:
		press(&"back")  # bereit lösen, Platz verlassen, Lobby schließen
		await frames(2)
	check(await wait_for(func(): return main.online() == null), "Host hat die Sitzung beendet")
	check(is_instance_valid(main._menu_layer), "Host ist im Hauptmenü")
	check(await wait_for(func(): return gone[0] != "", 20000), "Gast merkt, dass der Host weg ist")
	for x in [gs, g2, g3, g4]:
		x.close()
		x.queue_free()
	glayer.queue_free()
	await frames(2)
