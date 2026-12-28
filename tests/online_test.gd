extends Node
## Online-Spiel mit echtem Hauptprogramm: Menü, Code-Eingabe, Lobby des Hosts mit einem Gast über eine echte,
## verschlüsselte Verbindung auf 127.0.0.1, Spiegel-Lobby beim Gast.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/online_test.tscn

const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const CodeEntry = preload("res://scripts/ui/code_entry.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const OnlineBanner = preload("res://scripts/ui/online_banner.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KEYBOARD := -1

var passed := 0
var failed := 0
var router: Node
var main


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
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


## Eine Taste der echten Tastatur (Zeichen ch) an die offene Code-Eingabe.
func _key(ch: String) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.unicode = ch.unicode_at(0)
	ev.keycode = KEY_MINUS if ch == "-" else (KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper()))
	menu()._widget._input(ev)


func _hint_cmds(m) -> Array:
	return m._hints.get_children().filter(func(c): return not c.is_queued_for_deletion() and c.get("cmd") != null).map(func(c): return c.cmd)


func _hint_texts(m) -> Array:
	return m._hints.get_children().filter(func(c): return not c.is_queued_for_deletion() and c is Label).map(func(c): return c.text)


## Tastenbilder auf Löschen, Einfügen und Verbinden (&"" = keins).
func _key_cmds(e: CodeEntry) -> Array:
	return e._rows[4].map(func(b): return b.get_child(0).get_child(0).get("cmd") if b.get_child(0).get_child_count() > 1 else &"")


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
	# Löschen, Einfügen und Verbinden stehen nur einmal da: als Knopf mit Tastenbild. Unten bleibt „Zurück“.
	eq(_hint_texts(m), ["Zurück"], "Tastatur: unten nur Zurück")
	eq(_key_cmds(e), [&"", &"paste", &"enter"], "Tastatur: Tastenbilder auf den Knöpfen")
	await get_tree().process_frame
	await get_tree().process_frame
	var wide: Array = e._rows[4].map(func(b): return b.get_global_rect())
	press(&"left", 0)
	press(&"right", 0)
	eq(_hint_cmds(m), [&"accept", &"back"], "Controller: unten nur Taste und Zurück")
	eq(_key_cmds(e), [&"x", &"y", &"start"], "Controller: Tastenbilder auf den Knöpfen")
	await get_tree().process_frame
	await get_tree().process_frame
	eq(e._rows[4].map(func(b): return b.get_global_rect()), wide, "Gerätewechsel verschiebt keinen Knopf")
	eq(e.text, "", "Steuerkreuz tippt nichts")
	press(&"left")
	press(&"right")
	eq(_key_cmds(e), [&"", &"paste", &"enter"], "zurück zur Tastatur: Tastenbilder der Tastatur")
	# Controller: Taste wählen und drücken.
	press(&"accept")
	eq(e.text, "2", "A tippt die gewählte Taste")
	press(&"right")
	press(&"accept")
	eq(e.text, "23", "Steuerkreuz wählt die nächste Taste")
	press(&"x")
	eq(e.text, "2", "X löscht ein Zeichen")
	e.type("0o1il")
	eq(e.text, "2", "verwechselbare Zeichen (0, O, 1, I, L) kommen im Code nicht vor")
	press(&"start")
	check(e._note.text != "" and m.page == "join", "unvollständiger Code: Meldung, Tafel bleibt")
	# Vollständige Tastatur: alle Ziffern, alle Buchstaben und der Strich, ohne Umschalten.
	var on_keys := ""
	for r in CodeEntry.KEY_ROWS.size() - 1:
		for k in CodeEntry.KEY_ROWS[r]:
			on_keys += str(k)
	for ch in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-":
		check(on_keys.contains(ch), "Taste für „%s“" % ch)
	eq(on_keys.length(), 37, "37 Zeichentasten (36 + Strich)")
	for ch in NetCode.ALPHABET:
		check(not ch in CodeEntry.DEAD_KEYS, "Code-Zeichen „%s“ ist keine graue Taste" % ch)
	for ch in CodeEntry.DEAD_KEYS:
		check(not NetCode.ALPHABET.contains(ch), "graue Taste „%s“ kommt im Code nie vor" % ch)
	# Graue Taste und Strich: nichts getippt, nur ein Hinweis.
	e.text = "K7"
	for ch in CodeEntry.DEAD_KEYS + ["-"]:
		e.press(ch)
	eq(e.text, "K7", "graue Tasten und Strich tippen nichts")
	check(e._note.text.contains("Strich"), "Hinweis zum Strich")
	e.press("O")
	check(e._note.text.contains("kommen im Code nicht vor"), "Hinweis zu grauen Tasten")
	e.text = ""
	e.set_note("")
	eq(e._note.text, "", "ohne Meldung kein Dauerhinweis")
	var long_typed := NetCode.normalize(NetCode.encode("203.0.113.7", 24690, NetCode.new_code()))
	e.text = ""
	for ch in long_typed:
		var r: int = CodeEntry.KEY_ROWS.find_custom(func(line): return ch in line)
		e.press(str(CodeEntry.KEY_ROWS[r][CodeEntry.KEY_ROWS[r].find(ch)]))
	eq(e.text, long_typed, "langer Ersatzcode über die Bildschirmtastatur")
	check(NetCode.decode(e.text).ok, "langer Ersatzcode gilt")
	# Echte Tastatur: Striche/Leerzeichen/Kleinbuchstaben werden übergangen, verwechselbare Zeichen melden sich.
	e.text = ""
	for ch in "k7p-2 qx":
		_key(ch)
	eq(e.text, "K7P2QX", "getippt mit Strich, Leerzeichen und Kleinbuchstaben")
	eq(e._text_l.text, "K7P-2QX", "angezeigt mit genau einem Strich")
	e.text = "K7"
	_key("o")
	eq(e.text, "K7", "O wird nicht getippt")
	check(e._note.text.contains("kommen im Code nicht vor"), "Meldung: O gibt es im Code nicht")
	e.set_note("")
	var good := NetCode.pretty(NetCode.new_code())
	e.text = ""
	e.type(good.to_lower())
	eq(NetCode.pretty(e.text), good, "ganzer Code eingegeben (Kleinbuchstaben, Bindestrich)")
	eq([e.row, e.col], [4, 2], "voller Code: Auswahl springt auf „Verbinden“")
	eq(e.text.length(), 6, "der Code hat 6 Zeichen")
	# Sechs Felder zeigen den Code; „Verbinden“ ist erst mit vollem Code der Hauptknopf, vorher grau.
	eq("".join(e._slots.map(func(s): return s.get_child(0).text)), e.text, "sechs Felder zeigen die sechs Zeichen")
	var go: Control = e._rows[4][2]
	check(e.complete() and e._slot_row.visible and not e._long.visible, "voller kurzer Code: Felder sichtbar")
	eq(go.get_theme_stylebox("panel"), UITheme.primary_box("focus", UITheme.R_S), "voller Code: „Verbinden“ ist der Hauptknopf")
	press(&"x")
	check(not e.complete(), "ein Zeichen gelöscht: nicht mehr vollständig")
	eq(e._slots[5].get_child(0).text, "", "letztes Feld wieder leer")
	eq(go.get_theme_stylebox("panel"), UITheme.button_box("focus", UITheme.R_S), "unvollständig: „Verbinden“ kein Hauptknopf")
	press(&"left")
	check(go.modulate.a < 1.0, "unvollständig und nicht gewählt: „Verbinden“ grau")
	var size_before := e.get_combined_minimum_size()
	e.type(good.right(1))
	eq(e.get_combined_minimum_size(), size_before, "Tippen ändert die Größe der Tafel nicht")
	var long_code := NetCode.normalize(NetCode.encode("127.0.0.1", 24699, NetCode.new_code()))
	check(NetCode.decode(long_code).ok and long_code.length() == 15, "der lange Ersatzcode gilt weiter")
	e.text = e.text.left(5)
	press(&"start")
	check(e._note.text.contains("6 Zeichen"), "zu kurz: Meldung statt Verbindungsversuch")
	check(main.online() == null, "kein Verbindungsversuch bei unvollständigem Code")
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
	# Erst die Tafel „Online hosten“: Modus und Brettgröße, Fokus auf Weiter.
	eq(menu().page, "host", "„Online hosten“ zeigt zuerst Modus und Brett")
	eq(menu()._widget.rows, ["mode", "board", "win", "start"], "Tafel: Modus, Brett, Siegpunkte, Weiter")
	press(&"up")
	press(&"right")
	press(&"up")
	press(&"right")
	var board: String = menu()._widget.values.board
	var win: int = menu()._widget.values.win
	press(&"down")
	press(&"down")
	press(&"accept")
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and is_instance_valid(main._lobby_layer), "„Online hosten“ öffnet die Lobby"):
		return
	var lb: Lobby = lobby()
	eq(lb.net_role, "host", "Lobby im Host-Modus")
	eq(lb.get_options().board, board, "Lobby übernimmt die Brettgröße der Tafel")
	eq(lb.net_state().get("board"), Lobby.BOARD_SIZES.map(func(b): return b[0]).find(board), "Gäste bekommen die Brettgröße")
	eq(lb.win_points, win, "Lobby übernimmt die Siegpunkte der Tafel")
	eq(lb.net_state().get("win"), win, "Gäste bekommen die Siegpunkte")
	eq(lb._seats.size(), 1, "der Host sitzt schon auf Platz 1")
	var code: String = s.best_code()
	var d: Dictionary = NetCode.decode(code)
	check(d.ok and d.short and d.code == s.code_text and code.length() == 7, "Einladungscode aus 6 Zeichen ohne Adresse")
	var dl: Dictionary = NetCode.decode(s.code_lan())
	check(dl.ok and dl.ip == "127.0.0.1" and dl.port == s.port, "der lange Code zeigt auf den Host")
	var banner: OnlineBanner = main._lobby_layer.get_child(1)
	check(banner._code.text.contains(code), "Tafel zeigt den Code")
	check(banner._info.text != "", "Tafel sagt, wo der Code gilt")
	eq(banner.last_copied, code, "beim Hosten liegt der Code gleich in der Zwischenablage")
	check(banner.tick_shown(), "Häkchen am Code zeigt das selbsttätige Kopieren")
	check(not banner._info.text.begins_with("Kopiert"), "kein Satz „Kopiert.“ in der Infozeile")
	var before := banner.get_global_rect()
	# Kopieren: Knopf fester Größe neben dem Code, kopiert nur den Code; LT, Strg+C und Klick auf den Code.
	await frames(2)
	var btn_rect: Rect2 = banner._copy.get_global_rect()
	eq(banner.copy_label(), "Kopieren", "Knopf „Kopieren“ neben dem Code")
	eq(banner.copy_text(), code, "kopiert wird nur der Code")
	banner.last_copied = ""
	press(&"lt")
	eq(banner.last_copied, code, "LT kopiert den Code")
	eq(banner.copy_label(), "Kopiert ✓", "Rückmeldung „Kopiert ✓“ am Knopf")
	eq(banner._copy.get_global_rect(), btn_rect, "Knopf bewegt sich nicht")
	banner.last_copied = ""
	var ev := InputEventKey.new()
	ev.keycode = KEY_C
	ev.ctrl_pressed = true
	ev.pressed = true
	lb._unhandled_input(ev)
	eq(banner.last_copied, code, "Strg+C kopiert den Code")
	check(banner.over_copy(banner._code.get_global_rect().get_center()) and banner.over_copy(btn_rect.get_center()), "Klick auf Code oder Knopf kopiert")
	check(lb._footer.get_children().any(func(p): return p.get_meta("cmd", &"") == &"lt"), "Tastenzeile zeigt „Code kopieren“")
	await get_tree().create_timer(OnlineBanner.COPIED_SECONDS + 0.2).timeout
	eq(banner.copy_label(), "Kopieren", "nach kurzer Zeit wieder „Kopieren“")
	eq(banner._copy.get_global_rect(), btn_rect, "Knopf steht weiter an derselben Stelle")
	await get_tree().create_timer(OnlineBanner.TICK_SECONDS).timeout
	check(not banner.tick_shown(), "Häkchen blendet nach kurzer Zeit aus")
	eq(banner._copy.get_global_rect(), btn_rect, "Knopf steht auch ohne Häkchen an derselben Stelle")

	# Gast (zweite Sitzung im selben Prozess, eigene Spiegel-Lobby).
	var gs := OnlineSession.new()
	add_child(gs)
	var ready := [false]
	var waiting := [false]
	gs.guest_ready.connect(func(): ready[0] = true)
	gs.guest_waiting.connect(func(): waiting[0] = true)
	eq(gs.join(code, "Anna"), "", "Gast verbindet sich")
	# Der Gastgeber wird gefragt und nimmt mit A an; bis dahin wartet der Gast.
	check(await wait_for(func(): return lb.asking() == "Anna" and waiting[0]), "Anfrage „Anna möchte mitspielen“, Gast wartet")
	check(lb._ask_panel.visible and lb._ask_title.text == "Anna möchte mitspielen", "Tafel mit der Anfrage")
	eq(lb._seats.size(), 1, "vor der Antwort sitzt niemand Neues")
	var ask_rect := lb._ask_panel.get_global_rect()
	press(&"accept")
	check(await wait_for(func(): return ready[0]), "angenommen: Gast ist in der Lobby")
	check(not lb._ask_panel.visible, "Tafel verschwindet nach der Antwort")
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
	await frames(2)
	eq(banner.get_global_rect(), before, "die Code-Tafel hat sich nicht bewegt")

	# Ein Fremder mit dem Code: Der Gastgeber lehnt mit B ab.
	var ge := OnlineSession.new()
	add_child(ge)
	var refused := [""]
	ge.guest_closed.connect(func(w): refused[0] = w)
	ge.join(code, "Eve")
	check(await wait_for(func(): return lb.asking() == "Eve"), "Anfrage von Eve")
	eq(lb._ask_panel.get_global_rect(), ask_rect, "die Anfrage-Tafel steht immer an derselben Stelle")
	press(&"back")
	check(await wait_for(func(): return refused[0] != ""), "abgelehnt: Eve ist draußen")
	eq(refused[0], NetHost.WHY_REFUSED, "Eve erfährt: der Gastgeber hat abgelehnt")
	eq(lb._seats.size(), 3, "die Lobby bleibt, wie sie war")
	# Voll: Der vierte Platz geht an einen zweiten Gast, ein dritter Gast verdrängt den Computer nicht doppelt.
	var g2 := OnlineSession.new()
	add_child(g2)
	eq(g2.join(code, "Ben"), "", "zweiter Gast verbindet sich")
	check(await wait_for(func(): return lb.asking() == "Ben"), "Anfrage von Ben")
	lb.handle_pointer(lb._ask_chips[1].get_global_rect().get_center())
	eq(router._pointer_cmd, &"back", "Maus über „Ablehnen“: ein Klick lehnt ab")
	lb.handle_pointer(lb._ask_chips[0].get_global_rect().get_center())
	eq(router._pointer_cmd, &"accept", "Maus über „Annehmen“: ein Klick nimmt an")
	press(&"accept")
	check(await wait_for(func(): return lb._seats.size() == 4), "zweiter Gast sitzt")
	var g3 := OnlineSession.new()
	add_child(g3)
	g3.join(code, "Cem")
	check(await wait_for(func(): return lb.asking() == "Cem"), "Anfrage von Cem")
	press(&"accept")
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
	# Der Abschied geht noch über den gestanzten Weg hinaus: Der Host merkt es sofort, nicht erst nach dem Zeitablauf.
	check(await wait_for(func(): return lb._seats.size() == 3, 3000), "Gast weg: Platz sofort frei")
	check(await wait_for(func(): return gl._seats.size() == 3), "die anderen Gäste sehen es")

	# Host schließt die Lobby: Gäste fliegen mit Meldung raus.
	var gone := [""]
	gs.guest_closed.connect(func(w): gone[0] = w)
	for i in 4:
		press(&"back")  # bereit lösen, Platz verlassen, Lobby schließen
		await frames(2)
	check(await wait_for(func(): return main.online() == null), "Host hat die Sitzung beendet")
	check(is_instance_valid(main._menu_layer), "Host ist im Hauptmenü")
	# Der Abschied kommt sofort an (auch über den gestanzten Weg); die 20 s sind nur die Notbremse.
	check(await wait_for(func(): return gone[0] != "", 20000), "Gast merkt, dass der Host weg ist")
	eq(gone[0], preload("res://scripts/net/net_link.gd").WHY_HOST_GONE, "mit der Meldung, dass der Host beendet hat")
	for x in [gs, ge, g2, g3, g4]:
		x.close()
		x.queue_free()
	glayer.queue_free()
	await frames(2)
