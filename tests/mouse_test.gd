extends Node
## Mausbedienung mit echten Autoloads: simulierte InputEventMouseButton/-Motion über InputRouter.
## Die Maus gehört zum Tastatur-Gerät: Lobby-Beitritt per Klick, Menüklick, Bauplatzwahl auf dem Brett.
## Aufruf: godot --headless --path . res://tests/mouse_test.tscn

const LobbyScript = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Settings = preload("res://scripts/core/settings.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const P := Game.Phase

var passed := 0
var failed := 0
var router: Node


func _ready() -> void:
	var saves := TestSaves.isolate("mouse_test_saves")
	router = get_tree().root.get_node_or_null("InputRouter")
	if check(router != null, "InputRouter vorhanden"):
		await test_router()
		await test_lobby()
		await test_lobby_footer()
		await test_lobby_archipel()
		await test_lobby_names()
		await test_seat_assign_names()
		await test_main_menu()
		await test_menu_back_state()
		await test_board()
		await test_settlement_chain()
		await test_counts()
		await test_offer()
		await test_camera()
		await test_cursor_in_view()
		await test_reaktiv()
	TestSaves.clear(saves)
	print("MOUSE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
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


func move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	router._input(ev)


func click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = pos
	ev.pressed = true
	router._input(ev)
	ev = ev.duplicate()
	ev.pressed = false
	router._input(ev)


func button(pos: Vector2, b: MouseButton, down: bool, double := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.position = pos
	ev.pressed = down
	ev.double_click = double
	router._input(ev)


func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Klick ohne Ziel bleibt wirkungslos, Klick mit Ziel wird zum Befehl der Tastatur, Rechtsklick ist Zurück.
func test_router() -> void:
	var got := []
	var rel := []
	var on_p := func(d, c): got.append([d, c])
	var on_r := func(d, c): rel.append([d, c])
	router.pressed.connect(on_p)
	router.released.connect(on_r)
	click(Vector2(10, 10))
	eq(got.size(), 0, "Klick ins Leere löst nichts aus")
	var claim := func(_pos): router.claim_pointer(&"left")
	router.pointer_moved.connect(claim)
	click(Vector2(10, 10))
	eq(got, [[router.KEYBOARD, &"left"]], "Klick auf Ziel: Befehl des Ziels für die Tastatur")
	eq(rel, [[router.KEYBOARD, &"left"]], "Loslassen gibt den Befehl frei")
	router.pointer_moved.disconnect(claim)
	got.clear()
	click(Vector2(10, 10), MOUSE_BUTTON_RIGHT)
	eq(got, [[router.KEYBOARD, &"back"]], "Rechtsklick = Zurück")
	var wheel := []
	var on_w := func(st, _p): wheel.append(st)
	router.wheel.connect(on_w)
	click(Vector2.ZERO, MOUSE_BUTTON_WHEEL_UP)
	click(Vector2.ZERO, MOUSE_BUTTON_WHEEL_DOWN)
	eq(wheel, [1, -1], "Mausrad: heran, weg")
	# Nach Esc ist „Zurück“ per Maus wieder ein Zurück: Sonst öffnete es im Spiel die Pause.
	for b in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]:
		router.last_key = KEY_ESCAPE
		check(router.is_escape(router.KEYBOARD, &"back"), "Esc-Taste gilt als Esc")
		click(Vector2(10, 10), b)
		check(not router.is_escape(router.KEYBOARD, &"back"), "Mausklick nach Esc gilt nicht als Esc")
	router.wheel.disconnect(on_w)
	router.pressed.disconnect(on_p)
	router.released.disconnect(on_r)
	await frames(1)


func test_lobby() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	await frames()
	router.pressed.emit(0, &"accept")
	eq(lobby._seats.size(), 1, "Controller beigetreten")
	# Mausklick irgendwo: die Tastatur tritt bei.
	click(Vector2(5, 5))
	eq(lobby._seats.size(), 2, "Linksklick tritt bei")
	eq(lobby._seats[1].device, router.KEYBOARD, "Platz gehört der Tastatur")
	await frames()
	var c: Dictionary = lobby._cards[1]
	var idx: int = lobby._seats[1].idx
	click(center(c.arrow_r))
	check(lobby._seats[1].idx != idx, "Klick auf ⯈ wechselt das Volk")
	var idx2: int = lobby._seats[1].idx
	click(center(c.arrow_l))
	check(lobby._seats[1].idx != idx2, "Klick auf ⯇ wechselt zurück")
	check(not lobby._seats[0].locked and not lobby._seats[1].locked, "noch niemand bereit")
	# Klick auf eine fremde Karte tut nichts, Klick auf die eigene meldet bereit.
	click(center(lobby._cards[0].panel))
	check(not lobby._seats[1].locked, "Klick auf fremde Karte: nicht bereit")
	check(not lobby._seats[0].locked, "fremder Platz bleibt unberührt")
	click(center(c.panel))
	check(lobby._seats[1].locked, "Klick auf eigene Karte: bereit")
	click(Vector2(5, 5), MOUSE_BUTTON_RIGHT)
	check(not lobby._seats[1].locked, "Rechtsklick löst Bereit")
	eq(lobby._seats.size(), 2, "Platz bleibt")
	remove_child(lobby)
	lobby.free()
	await frames(1)


func press(cmd: StringName, device: int) -> void:
	router.pressed.emit(device, cmd)
	router.released.emit(device, cmd)


## Echter Tastendruck durch den ganzen Baum (erst Tafeln, dann InputRouter, dann unhandled).
func key(code: Key, unicode := 0) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode if down else 0
		ev.pressed = down
		get_viewport().push_input(ev)


## Nur mit der Maus: beitreten, bereit, Computer dazu und starten über die Tastenzeile.
func test_lobby_footer() -> void:
	var lobby = LobbyScript.new()
	add_child(lobby)
	await frames()
	var started := []
	lobby.start_requested.connect(func(st, _o): started.append(st))
	# Jede Karte hat ihre Knöpfe: „+ Spieler“ auf der freien Karte, „Bereit“ auf der eigenen.
	click(center(lobby_chip(lobby, "slot:0:human")))
	await frames()
	click(center(lobby_chip(lobby, "slot:0:ready")))
	await frames()
	check(lobby._seats.size() == 1 and lobby._seats[0].locked, "Maus: beigetreten und bereit")
	click(center(lobby_chip(lobby, "slot:1:bot")))
	await frames()
	eq(lobby._seats.size(), 2, "Klick auf „+ Computer“ setzt einen Computer dazu")
	check(lobby._seats[1].bot and lobby._seats[1].locked, "Computer ist sofort bereit")
	check(await footer_click(lobby, &"start"), "Tastenzeile zeigt den Start")
	await frames(10)
	check(started.size() == 1 or lobby.all_ready(), "Klick auf den Start startet mit Computern")
	remove_child(lobby)
	lobby.free()


## Im Archipel startet schon eine Runde zu zweit, klassisch erst zu dritt; dazu eigene Sätze zu den Völkern.
func test_lobby_archipel() -> void:
	var classic_styles := []
	for archipel in [false, true]:
		var lobby = LobbyScript.new()
		lobby.archipel = archipel
		add_child(lobby)
		await frames()
		var started := []
		lobby.start_requested.connect(func(st, o): started.append([st, o]))
		for device in [0, 1]:
			press(&"accept", device)
			press(&"accept", device)
		eq(lobby.all_ready(), archipel, "Zwei Menschen bereit: %s" % ("Archipel" if archipel else "klassisch"))
		press(&"start", 0)
		eq(started.size(), 1, "Start zu zweit")
		eq(started[0][0].size(), 2 if archipel else 3, "Plätze beim Start")
		eq(started[0][1].get("mode", ""), "archipel" if archipel else "", "Modus beim Start")
		var styles := []
		for i in lobby._people_ids.size():
			styles.append(lobby._playstyle(i))
		check(not styles.has(""), "Jedes Volk hat seinen Satz")
		if archipel:
			check(styles.all(func(t): return not classic_styles.has(t)), "Archipel: eigene Sätze")
			# Höchstens zwei Zeilen, sonst rutscht die Fußzeile bei 1280×720 aus dem Bild.
			var font: Font = lobby._cards[0].playstyle.get_theme_font("font")
			var two := font.get_height(22) * 2.0 + 1.0
			I18n.apply("en")
			var english := styles.map(func(t): return tr(t))
			I18n.apply("de")
			check(english.all(func(t): return not styles.has(t)), "Sätze sind übersetzt")
			for t in styles + english:
				check(t != "" and font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, 236.0, 22).y <= two, "Zwei Zeilen reichen: %s" % t)
		classic_styles = styles
		lobby._started = false
		press(&"back", 0)
		lobby.open_detail(0)
		eq(str(lobby._cards[0].d_card.content.tile.kind), "monument" if archipel else "ability", "Völker-Infos: Fähigkeit klassisch, Monument im Archipel")
		remove_child(lobby)
		lobby.free()


## Klick auf einen Eintrag der Tastenzeile in der Partie wirkt wie die Taste.
func hint_click(hud, cmd: StringName) -> bool:
	for c in hud._hint_row.get_children():
		if c is Label and c.get_meta("cmd", &"") == cmd:
			click(center(c))
			return true
	return false


## Knopf einer Lobby-Karte mit diesem Befehl („slot:<Karte>:<Aktion>“); null = gibt es nicht.
func lobby_chip(node: Node, cmd: String) -> Control:
	for ch in node.get_children():
		if ch.is_queued_for_deletion():
			continue
		if ch is Control and ch.has_meta("cmd") and str(ch.get_meta("cmd")) == cmd and ch.is_visible_in_tree():
			return ch
		var inner := lobby_chip(ch, cmd)
		if inner != null:
			return inner
	return null


func footer_click(lobby, cmd: StringName) -> bool:
	for c in lobby._footer.get_children():
		if c is Label and c.has_meta("cmd") and c.get_meta("cmd") == cmd and not c.is_queued_for_deletion():
			click(center(c))
			await frames()
			return true
	return false


## Namenseingabe in der Lobby gehört nur ihrem Gerät: A (Controller 0) und C (Tastatur) tippen gleichzeitig,
## B (Controller 1) wählt sein Volk und meldet bereit, D tritt bei und geht. Start erst, wenn alle fertig sind.
func test_lobby_names() -> void:
	var old_path: String = PlayerNames.path
	PlayerNames.path = ""
	var kb: int = router.KEYBOARD
	var lobby = LobbyScript.new()
	add_child(lobby)
	var started := []
	var tests := []
	lobby.start_requested.connect(func(s, _o): started.append(s))
	lobby.test_requested.connect(func(_d, _p): tests.append(1))
	await frames()
	press(&"accept", 0)
	press(&"up", 0)
	check(lobby.name_entry(0) != null, "A tippt")
	# Maus und Tastatur arbeiten weiter: Klick auf eine freie Karte tritt bei.
	click(center(lobby._cards[1].panel))
	eq(lobby._seats.size(), 2, "Klick tritt bei, während A tippt")
	await frames()
	var kb_people: int = lobby._seats[1].idx
	click(center(lobby._cards[1].arrow_r))
	check(int(lobby._seats[1].idx) != kb_people, "Klick auf ⯈ wechselt das Volk, während A tippt")
	# Buchstaben der Tastatur gehen nicht in den Namen des Controller-Spielers.
	key(KEY_M, 109)
	eq(lobby.name_entry(0).text, "", "Tastatur tippt nicht in den Namen von A")
	press(&"accept", 1)
	press(&"up", kb)
	check(lobby.name_entry(kb) != null and lobby.name_entry(0) != null, "A und C tippen gleichzeitig")
	# C: Buchstaben mit Befehl (W, A, X, Q, E, I) und Tasten ohne Zeichen steuern nichts.
	var before: Array = lobby._seats.map(func(st): return [st.device, st.idx, st.locked])
	for ch in "Waxqei":
		key(OS.find_keycode_from_string(ch.to_upper()), ch.unicode_at(0))
	key(KEY_F1)
	key(KEY_F9)
	eq(lobby.name_entry(kb).text, "Waxqei", "getippt wird nur der Name")
	eq(lobby._seats.map(func(st): return [st.device, st.idx, st.locked]), before, "kein Buchstabe löst ein Kürzel aus")
	eq(tests.size(), 0, "F9 startet keine Testpartie")
	eq(lobby.name_entry(0).text, "", "A hat nichts davon")
	# Maus in der eigenen Eingabe; in der Eingabe von A bewirkt sie nichts.
	await frames()
	click(center(lobby.name_entry(0)._rows[-1][-1]))
	check(lobby.name_entry(0) != null and lobby.name_entry(kb) != null, "Klick auf „Fertig“ von A bleibt ohne Wirkung")
	click(center(lobby.name_entry(kb)._rows[-2][-1]))
	eq(lobby.name_entry(kb).text, "Waxqe", "Klick auf ⌫ löscht im eigenen Namen")
	# A tippt mit dem Controller nur bei sich.
	press(&"accept", 0)
	eq([lobby.name_entry(0).text, lobby.name_entry(kb).text], ["A", "Waxqe"], "A tippt nur in seinen Namen")
	# B wählt, liest Infos, wird bereit; D kommt und geht.
	var b_people: int = lobby._seats[2].idx
	press(&"right", 1)
	check(int(lobby._seats[2].idx) != b_people, "B wechselt sein Volk")
	press(&"y", 1)
	check(lobby.detail_open(2), "B liest die Völker-Infos")
	press(&"back", 1)
	press(&"accept", 1)
	check(lobby._seats[2].locked, "B ist bereit")
	press(&"start", 1)
	eq(started.size(), 0, "kein Start, solange A und C tippen")
	press(&"accept", 3)
	eq(lobby._seats.size(), 4, "D tritt bei")
	press(&"back", 3)
	eq(lobby._seats.size(), 3, "D verlässt seinen Platz")
	# Fertig: Namen sitzen am richtigen Platz, gestartet wird erst, wenn beide bereit sind.
	press(&"start", 0)
	key(KEY_ENTER)
	check(not lobby.is_naming(), "beide fertig")
	eq([lobby.seat_name(0), lobby.seat_name(1), lobby.seat_name(2)], ["A", "Waxqe", "Spieler 3"], "jeder Name an seinem Platz")
	check(not lobby._seats[0].locked and not lobby._seats[1].locked, "wer getippt hat, ist noch nicht bereit")
	press(&"accept", 0)
	press(&"up", kb)
	press(&"start", 0)
	eq(started.size(), 0, "C tippt noch einmal: kein Start")
	key(KEY_ESCAPE)
	check(not lobby.is_naming() and lobby._seats.size() == 3, "Esc schließt nur die Eingabe")
	eq(lobby.seat_name(1), "Waxqe", "abgebrochen: Name bleibt")
	# Platz davor wird frei: Die Eingabe rückt mit auf die neue Karte.
	press(&"up", kb)
	key(KEY_O, 111)
	press(&"back", 0)
	press(&"back", 0)
	eq(lobby.name_entry(kb).get_parent(), lobby._cards[0].panel, "Eingabe rückt mit ihrem Platz mit")
	eq(lobby.name_entry(kb).suggestion, "Spieler 1", "Vorschlag passt zum neuen Platz")
	key(KEY_ENTER)
	eq(lobby.seat_name(0), "Waxqeo", "Name landet am richtigen Platz")
	# Gerät getrennt: Eingabe schließt, Platz ist frei, die anderen bleiben.
	press(&"accept", 0)
	press(&"up", 0)
	check(lobby.name_entry(0) != null, "A tippt wieder")
	router.device_connection.emit(0, false)
	check(not lobby.is_naming(), "getrennt: Eingabe zu")
	eq(lobby._seats.size(), 2, "Platz von A ist frei")
	# Online: Host tippt, der Gast wählt und meldet bereit.
	lobby.net_role = "host"
	lobby.net_add(1, "Gast")
	press(&"up", kb)
	var g_people: int = lobby._seats[2].idx
	lobby.net_cmd(1, "right")
	check(int(lobby._seats[2].idx) != g_people, "Gast wechselt sein Volk, während der Host tippt")
	lobby.net_cmd(1, "accept")
	check(lobby._seats[2].locked and lobby.is_naming(), "Gast ist bereit, der Host tippt weiter")
	lobby.net_add(2, "Gast 2")
	lobby.net_remove(1)
	eq(lobby._seats.size(), 3, "Gäste kommen und gehen")
	lobby.reset()
	check(not lobby.is_naming(), "leere Lobby: keine Eingabe offen")
	remove_child(lobby)
	lobby.free()
	PlayerNames.path = old_path


## Plätze beim Laden: Zwei tippen gleichzeitig, die anderen ordnen sich weiter zu; Start erst, wenn niemand mehr tippt.
func test_seat_assign_names() -> void:
	var old_path: String = PlayerNames.path
	PlayerNames.path = ""
	var kb: int = router.KEYBOARD
	var sa = SeatAssign.new()
	add_child(sa)
	var got := []
	sa.done.connect(func(s): got.append(s))
	sa.setup(["handelsliga", "bergvolk", "waldlaeufer"].map(func(p): return {"people": p, "bot": false, "name": ""}))
	press(&"accept", 0)
	press(&"accept", 0)
	press(&"y", 0)
	press(&"accept", kb)
	press(&"accept", kb)
	press(&"y", kb)
	check(sa.name_entry(0) != null and sa.name_entry(kb) != null, "Laden: zwei tippen gleichzeitig")
	key(KEY_E, 69)
	press(&"accept", 0)
	eq([sa.name_entry(0).text, sa.name_entry(kb).text], ["A", "E"], "Laden: jeder tippt nur bei sich")
	press(&"accept", 1)
	press(&"right", 1)
	press(&"accept", 1)
	check(sa.all_assigned(), "Laden: der Dritte ordnet sich derweil zu")
	eq(got.size(), 0, "Laden: kein Start, solange jemand tippt")
	await frames()
	for e in [[0, 0], [1, kb]]:
		check(sa._row.get_child(e[0]).get_global_rect().encloses(sa.name_entry(e[1]).get_global_rect()), "Laden: Eingabe liegt in ihrer Karte")
	press(&"start", 0)
	eq(got.size(), 0, "Laden: C tippt noch")
	router.device_connection.emit(1, false)
	check(not sa.all_assigned(), "Laden: getrenntes Gerät gibt sein Volk frei")
	press(&"accept", 1)
	press(&"accept", 1)
	key(KEY_ENTER)
	if eq(got.size(), 1, "Laden: Start, sobald alle fertig sind"):
		eq(got[0].map(func(s): return s.name), ["A", "E", "Spieler 3"], "Laden: Namen übernommen")
	remove_child(sa)
	sa.free()
	# Getrennt beim Tippen: Eingabe schließt.
	sa = SeatAssign.new()
	add_child(sa)
	sa.setup([{"people": "bergvolk", "bot": false, "name": "Ida"}])
	press(&"accept", 0)
	press(&"y", 0)
	router.device_connection.emit(0, false)
	check(not sa.is_naming() and sa.claims.is_empty(), "Laden: getrennt schließt die Eingabe und gibt das Volk frei")
	remove_child(sa)
	sa.free()
	PlayerNames.path = old_path


func test_main_menu() -> void:
	# Ohne Spielstände (echte des Nutzers nicht lesen): kein „Fortsetzen“/„Spiel laden“.
	var SaveSlots = load("res://scripts/core/save_slots.gd")
	var old_dir: String = SaveSlots.dir
	SaveSlots.dir = ""
	var menu = MainMenu.new()
	menu.settings_path = ""
	add_child(menu)
	var tut := [0]
	menu.tutorial_requested.connect(func(_device): tut[0] += 1)
	await frames(5)
	# Einträge per Kennung (MainMenu.items()), nicht per Position: „Fortsetzen“/„Spiel laden“ kommen nur mit Spielständen.
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	var i_tut := ids.find("tutorial")
	var b: Control = menu._buttons[i_tut]
	move(center(b))
	eq(menu._index, i_tut, "Zeiger über „Anleitung“ setzt den Fokus")
	check(b.focused, "Knopf zeigt den Fokus")
	click(center(b))
	eq(tut[0], 1, "Klick auf „Anleitung“")
	click(center(menu._buttons[ids.find("options")]))
	eq(menu.page, "options", "Klick auf „Optionen“ öffnet die Optionen")
	await frames(5)
	var o = menu._widget
	var row: Control = o._list.get_child(1)
	move(center(row))
	eq(o.current_row(), "sfx", "Zeiger wählt die Zeile")
	var before := int(o.values.sfx)
	var val: Control = row.get_child(0).get_child(0).get_child(1)  # Zeile > fester Platzhalter > Inhalt > Wert
	click(val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.9, val.size.y * 0.5))
	var louder := mini(before + 1, Settings.VOLUME_MAX)
	eq(int(o.values.sfx), louder, "Klick rechts auf den Wert: lauter")
	await frames(2)
	row = o._list.get_child(1)
	val = row.get_child(0).get_child(0).get_child(1)
	click(val.get_global_transform_with_canvas() * Vector2(val.size.x * 0.1, val.size.y * 0.5))
	eq(int(o.values.sfx), louder - 1, "Klick links auf den Wert: leiser")
	click(Vector2(5, 5), MOUSE_BUTTON_RIGHT)
	eq(menu.page, "main", "Rechtsklick: zurück ins Hauptmenü")
	remove_child(menu)
	menu.free()
	SaveSlots.dir = old_dir
	await frames(1)


## Mattis 23.12.2026: „Wenn man im Menü zurückgeht, sieht der Knopf noch ausgewählt aus.“ Nach Zurück (Maus,
## Controller, Tastatur) sieht genau ein Knopf gewählt aus: der mit Fokus; keiner bleibt dunkel gedrückt.
func test_menu_back_state() -> void:
	var SaveSlots = load("res://scripts/core/save_slots.gd")
	var old_dir: String = SaveSlots.dir
	SaveSlots.dir = ""
	var menu = MainMenu.new()
	menu.settings_path = ""
	add_child(menu)
	await frames(5)
	var lit := func() -> Array:
		var out := []
		for j in menu._buttons.size():
			if menu._buttons[j].state() != "normal" or menu._buttons[j].modulate != Color.WHITE:
				out.append(j)
		return out
	var ids: Array = MainMenu.items().map(func(it): return it.id)
	# Maus: Klick auf den Knopf, Rechtsklick zurück; Controller (A/B) und Tastatur (Enter/Esc) über den Router.
	var ways := [["new", "maus"], ["online", "controller"], ["options", "tastatur"], ["new", "controller"]]
	for w in ways:
		var i: int = ids.find(w[0])
		if i < 0:
			continue
		if w[1] == "maus":
			click(center(menu._buttons[i]))
		else:
			menu._focus(i)
			menu.handle_pressed(0 if w[1] == "controller" else router.KEYBOARD, &"accept")
		await frames(3)
		check(menu.page != "main", "%s (%s): Unterseite offen" % w)
		for k in 3:
			if menu.page != "main":
				if w[1] == "maus":
					click(Vector2(5, 5), MOUSE_BUTTON_RIGHT)
				else:
					menu.handle_pressed(0 if w[1] == "controller" else router.KEYBOARD, &"back")
				await frames(2)
		await frames(20)
		eq(menu.page, "main", "%s (%s): zurück im Hauptmenü" % w)
		eq(lit.call(), [menu._index], "%s (%s): nur der Knopf mit Fokus sieht gewählt aus" % w)
		eq(menu._buttons[menu._index].state(), "focus", "%s (%s): Fokus, nicht gedrückt" % w)
		var other: int = (int(menu._index) + 1) % menu._buttons.size()
		move(center(menu._buttons[other]))
		await frames(2)
		eq(lit.call(), [other], "%s (%s): Zeiger auf einen anderen Knopf, der alte ist wieder normal" % w)
	remove_child(menu)
	menu.free()
	SaveSlots.dir = old_dir
	await frames(1)


func test_board() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false}, 7)
	# Wer beginnt, ist zufällig: die Tastatur bekommt den Platz des Startspielers.
	var first: int = gs.mode_player
	var kb_seat := 0
	gs.seats[kb_seat].device = gs.seats[first].device
	gs.seats[first].device = router.KEYBOARD
	await frames(10)
	eq(gs.mode, "cover", "Zugbeginn: Abdeckbild")
	click(Vector2(5, 5))
	eq(gs.mode, "board", "Klick bestätigt das Abdeckbild")
	await frames(10)
	var ids: Array = gs.game.valid_settlement_spots(first)
	var target: int = ids[ids.size() / 2]
	if target == gs._board_sel:
		target = ids[0]
	check(hint_click(gs.hud, &"start") and gs.is_paused(), "Klick auf „Pause“ in der Tastenzeile öffnet die Pause")
	press(&"back", router.KEYBOARD)
	check(not gs.is_paused(), "Pause wieder zu")
	await frames(2)
	var pos: Vector2 = gs.view.screen_pos("vertex", target)
	move(pos)
	eq(gs._board_sel, target, "Zeiger über dem Bauplatz markiert ihn")
	click(pos)
	check(gs.game.buildings.has(target), "Klick setzt die Siedlung auf den markierten Platz")
	eq(gs.game.phase, P.SETUP_ROAD, "weiter zur Straße")
	await frames(3)
	var roads: Array = gs.game.valid_road_spots(first)
	pos = gs.view.screen_pos("edge", roads[0])
	click(pos)
	check(gs.game.roads.has(roads[0]), "Klick setzt die Straße")
	# Jetzt ist ein Controller-Spieler dran: die Maus darf nichts auslösen.
	await frames(3)
	check(gs.mode_player != first, "der Nächste ist dran")
	click(Vector2(5, 5))
	eq(gs.mode, "cover", "fremdes Abdeckbild: Mausklick wirkt nicht")
	# Würfeln: Aufbau überspringen, die Tastatur ist am Zug; ein Klick irgendwo würfelt.
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = first
	g.phase = P.ROLL
	gs.revealed_for = -1
	gs._advance()
	await frames(3)
	click(Vector2(5, 5))
	eq(gs.mode, "rolling", "Klick bestätigt den Zugbeginn, die Würfel schweben")
	await frames(3)
	click(Vector2(5, 5))
	eq(gs.mode, "throwing", "Klick irgendwo würfelt")
	# Klick während des Würfelflugs wird nicht verworfen: Er beschleunigt die folgende Ertragsanzeige.
	click(Vector2(5, 5))
	check(gs._hurry_buffered, "Klick im Würfelflug ist gepuffert")
	for i in 600:
		if gs.mode != "throwing":
			break
		await get_tree().process_frame
	check(gs.mode != "throwing", "Würfel gelandet")
	if gs.mode == "yielding":
		check(gs.fx.yield_seq.speed >= 4.0 or gs.fx.yield_seq.table_open(), "gepufferter Klick beschleunigt die Ertragsanzeige")
	check(not gs._hurry_buffered, "Puffer nach der Landung verbraucht")
	remove_child(gs)
	gs.free()


## Kette von n eigenen Straßen ab v0 (ohne Umkehr, ohne fremde Gebäude); sd wählt die Richtung. [] = nicht möglich.
func _chain(g, v0: int, n: int, sd: int) -> Array:
	var path := [v0]
	var cur := v0
	for k in n:
		var opts: Array = []
		for ei in g.board.vertices[cur].edges:
			var e = g.board.edges[ei]
			var nx: int = e.b if e.a == cur else e.a
			if path.has(nx) or g.roads.has(ei) or g.buildings.has(nx):
				continue
			opts.append([ei, nx])
		if opts.is_empty():
			return []
		var pick = opts[(sd + k) % opts.size()]
		g.roads[pick[0]] = g.active
		cur = pick[1]
		path.append(cur)
	return path


## Fehlerbericht Mattis: Siedlung vier Straßen entfernt ließ sich nicht ans Ende der Straße setzen, der
## Cursor schlug einen Platz mitten in der Kette vor. Für alle 4 Völker, mehrere Kettenlängen und Richtungen
## (auch ab Küstenecken): Das Kettenende ist gültig, der Cursor beginnt dort (Controller), der Mauszeiger
## darüber markiert es (auch leicht daneben), und Klick bzw. A baut dort.
func test_settlement_chain() -> void:
	var cases := 0
	for people in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		var gs = GameScreen.new()
		add_child(gs)
		gs.start([{"device": router.KEYBOARD, "people": people}, {"device": 0, "people": "bergvolk" if people != "bergvolk" else "handelsliga"}], {}, 3)
		await frames(5)
		var g = gs.game
		g.setup_step = g.setup_order.size()
		var coast := -1
		var inland := -1
		for v in g.board.vertices.size():
			if g.board.vertices[v].coastal and coast < 0:
				coast = v
			elif not g.board.vertices[v].coastal and inland < 0 and v > 20:
				inland = v
		for start_v in [coast, inland]:
			for n in [2, 3, 4, 5]:
				for sd in [0, 1]:
					g.buildings.clear()
					g.roads.clear()
					g.active = 0
					g.phase = P.MAIN
					g.buildings[start_v] = {"player": 0, "city": false}
					var path := _chain(g, start_v, n, sd)
					if path.is_empty() or not g._distance_ok(path[-1]):
						continue
					var end: int = path[-1]
					for i in g.players[0].res.size():
						g.players[0].res[i] = 9
					g.players[0].settlements_left = 5
					cases += 1
					var tag := "%s ab %s-Ecke, %d Straßen, Richtung %d" % [people, "Küsten" if start_v == coast else "Binnen", n, sd]
					gs.view.sync(g)
					gs.mode_player = 0
					gs._on_main_choice("settlement")
					await frames(2)
					if not eq(gs.mode, "board", tag + ": Platzwahl offen"):
						continue
					check(gs._board_ids.has(end), tag + ": Kettenende ist ein gültiger Platz")
					eq(gs._board_sel, end, tag + ": Cursor beginnt am Kettenende")
					# Maus: erst woanders hin, dann leicht neben das Kettenende zeigen.
					var other: int = path[2] if n >= 3 and gs._board_ids.has(path[2]) else gs._board_sel
					move(gs.view.screen_pos("vertex", other))
					var pos: Vector2 = gs.view.screen_pos("vertex", end) + Vector2(6, -4)
					move(pos)
					eq(gs._board_sel, end, tag + ": Mauszeiger markiert das Kettenende")
					if sd == 0:
						click(pos)
					else:
						router.pressed.emit(router.KEYBOARD, &"accept")
						router.released.emit(router.KEYBOARD, &"accept")
					check(g.buildings.has(end) and g.buildings[end].player == 0, tag + ": Siedlung steht am Kettenende")
					await frames(2)
		remove_child(gs)
		gs.free()
	check(cases >= 24, "genug Kettenfälle geprüft (%d)" % cases)
	# Seefahrerbund abseits der Küste ohne das Extra-Holz: Platz blass, Wählen erklärt den Aufpreis statt still
	# zu fehlen; an der Küste wird gebaut.
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([{"device": router.KEYBOARD, "people": "seefahrerbund"}, {"device": 0, "people": "bergvolk"}], {}, 3)
	await frames(5)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	var found := false
	for v0 in g.board.vertices.size():
		for sd in [0, 1, 2]:
			g.buildings.clear()
			g.roads.clear()
			g.active = 0
			g.phase = P.MAIN
			g.buildings[v0] = {"player": 0, "city": false}
			var path := _chain(g, v0, 4, sd)
			if path.is_empty() or not g._distance_ok(path[-1]) or g.board.vertices[path[-1]].coastal:
				continue
			var end: int = path[-1]
			var base: Array = g.cost_of(0, "settlement")
			for i in base.size():
				g.players[0].res[i] = base[i]
			if g.affordable_settlement_spots(0).is_empty():
				continue
			found = true
			gs.view.sync(g)
			gs.mode_player = 0
			gs._on_main_choice("settlement")
			await frames(2)
			check(gs._board_ids.has(end), "Seefahrer: Binnen-Kettenende wird gezeigt (blass)")
			var pos: Vector2 = gs.view.screen_pos("vertex", end)
			move(pos)
			click(pos)
			check(not g.buildings.has(end), "Seefahrer: ohne Extra-Holz kein Bau abseits der Küste")
			eq(gs.mode, "board", "Seefahrer: Platzwahl bleibt offen, Hinweis statt Abbruch")
			break
		if found:
			break
	check(found, "Seefahrer-Fall gefunden")
	remove_child(gs)
	gs.free()


## Mengenwahl (Spielerhandel): Linksklick auf einen Rohstoff +1, Rechtsklick −1, in den Grenzen wie per
## Controller; Rechtsklick auf einen Rohstoff schließt den Dialog nicht, daneben bleibt er „Zurück“.
func test_counts() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false}, 11)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 1
	g.phase = P.MAIN
	g.players[0].res = [2, 1, 0, 0, 0]
	g.players[1].res = [1, 1, 1, 1, 1]
	gs.revealed_for = 0
	gs.mode_player = 0
	gs._picker().setup_counts("Mengen", g.players[0].res.duplicate())
	await frames(5)
	var pk = gs._widget
	if not check(pk != null and pk.mode == "counts", "Mengenwahl offen"):
		gs.free()
		return
	var tile := func(i: int) -> Vector2: return center(pk._row.get_child(i))
	var holz: Vector2 = tile.call(0)
	var erz: Vector2 = tile.call(4)
	for k in 3:
		click(holz)
	eq(pk._counts[0], 2, "Linksklick +1, höchstens der eigene Bestand")
	click(holz, MOUSE_BUTTON_RIGHT)
	eq(pk._counts[0], 1, "Rechtsklick −1")
	click(holz, MOUSE_BUTTON_RIGHT)
	click(holz, MOUSE_BUTTON_RIGHT)
	eq(pk._counts[0], 0, "nicht unter 0")
	check(gs._widget == pk and gs.mode == "widget", "Rechtsklick auf Rohstoff schließt nicht")
	click(erz)
	eq(pk._counts[4], 0, "ohne Bestand kein +1")
	await frames(3)
	click(tile.call(1))
	eq(pk._counts[1], 1, "anderer Rohstoff +1")
	await frames(3)
	# Tastenhinweise: Klick auf „ändern“ tut nichts, Klick auf „zurück“ bricht ab (bestätigt nicht).
	var hint_px := func(t: String) -> Vector2:
		for l in pk._status_keys.get_children():
			if l is Label and l.text.strip_edges() == t:
				return center(l)
		return Vector2(-1, -1)
	var change_px: Vector2 = hint_px.call("Ändern")
	var back_px: Vector2 = hint_px.call("Zurück")
	check(change_px.x >= 0 and back_px.x >= 0, "Hinweise „ändern“ und „zurück“ sichtbar")
	click(change_px)
	check(gs._widget == pk and g.pending_trade.is_empty(), "Klick auf „ändern“: nichts passiert")
	var res_before: Array = g.players[0].res.duplicate()
	click(back_px)
	await frames(2)
	check(gs._widget != pk, "Klick auf „zurück“ schließt die Mengenwahl")
	eq(g.players[0].res, res_before, "Klick auf „zurück“ gibt nichts weg")
	gs._picker().setup_counts("Mengen", g.players[0].res.duplicate())
	await frames(5)
	pk = gs._widget
	click(Vector2(5, 5), MOUSE_BUTTON_RIGHT)
	check(gs._widget != pk, "Rechtsklick neben die Rohstoffe: zurück")
	# Handelsfenster: Karten links = gebe ich, rechts = möchte ich; Partner und Knöpfe per Klick.
	gs._player_trade_flow(0)
	await frames(5)
	var w = gs._widget
	click(center(w.tile(w.ALL)))
	eq(w.target, w.ALL, "Klick auf „An alle“")
	click(center(w._give_cards[0]))
	click(center(w._give_cards[0]))
	click(center(w._give_cards[0]))
	eq(w.net[0], -2, "Klick links: gebe ich, höchstens der eigene Bestand")
	click(center(w._give_cards[0]), MOUSE_BUTTON_RIGHT)
	eq(w.net[0], -1, "Rechtsklick links: eine weniger")
	click(center(w._want_cards[3]))
	eq(w.net[3], 1, "Klick rechts: möchte ich")
	click(center(w._want_cards[3]), MOUSE_BUTTON_RIGHT)
	click(center(w._want_cards[3]), MOUSE_BUTTON_RIGHT)
	eq(w.net[3], 0, "Rechtsklick rechts: nicht unter 0")
	click(center(w._want_cards[3]))
	click(center(w.tile(1)))
	eq(w.target, 1, "Klick auf einen Mitspieler wählt ihn")
	check(gs._widget == w and g.pending_trade.is_empty(), "noch nichts angeboten")
	click(center(w._offer_btn))
	eq(g.phase, P.TRADE_PENDING, "Klick auf „Anbieten“ bietet an")
	eq(g.pending_trade.get("give"), [1, 0, 0, 0, 0], "Angebot: 1 Holz")
	g.respond_trade(false)
	gs.revealed_for = 0  # Nach dem Angebot ist Spieler 1 dran; sonst stellt _advance das zurück.
	gs.mode_player = 0
	gs._player_trade_flow(0)
	await frames(5)
	click(center(gs._widget._back_btn))
	check(gs._widget == gs._main_bar, "Klick auf „Zurück“ schließt das Handelsfenster")
	remove_child(gs)
	gs.free()


## Handelsangebot an den Maus-Spieler: Klick neben die Knöpfe tauscht nicht, Klick auf Ablehnen lehnt ab,
## Klick auf Annehmen nimmt an, Rechtsklick irgendwo lehnt ab.
func test_offer() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {}, 11)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 1
	g.turn_number = 2
	g.phase = P.MAIN
	g.players[0].res = [0, 0, 0, 3, 0]
	g.players[1].res = [2, 2, 0, 0, 0]
	var offer := func() -> void:
		g.phase = P.MAIN
		g.propose_trade(0, [1, 0, 0, 0, 0], [0, 0, 0, 1, 0])
		gs._show_offer()
	offer.call()
	await frames(5)
	if not eq(gs.mode, "offer", "Angebot offen"):
		remove_child(gs)
		gs.free()
		return
	move(Vector2(5, 5))
	click(Vector2(5, 5))
	eq(g.phase, P.TRADE_PENDING, "Klick neben die Knöpfe tauscht nicht")
	var back: Vector2 = center(gs.hud._offer_buttons[&"back"])
	move(back)
	click(back)
	await frames(3)
	check(g.phase == P.MAIN and g.players[0].res[3] == 3, "Klick auf Ablehnen lehnt ab")
	offer.call()
	await frames(5)
	var acc: Vector2 = center(gs.hud._offer_buttons[&"accept"])
	move(acc)
	click(acc)
	await frames(3)
	check(g.players[0].res[0] == 1 and g.players[0].res[3] == 2, "Klick auf Annehmen tauscht")
	offer.call()
	await frames(5)
	move(Vector2(5, 5))
	click(Vector2(5, 5), MOUSE_BUTTON_RIGHT)
	await frames(3)
	check(g.phase == P.MAIN and g.players[0].res[3] == 2, "Rechtsklick lehnt ab")
	remove_child(gs)
	gs.free()


## Kamera per Maus: Rad zoomt zum Zeiger, Linksziehen auf freier Fläche (ab 8 px) und mittlere Taste
## verschieben, Rechtsziehen dreht begrenzt ohne „Zurück“, Doppelklick Mitte und Pos1 = Gesamtansicht.
## Großes Brett: Der Cursor bleibt bei jedem Zoom im Bild (Kamera folgt), auch nach einer Maus-Verschiebung;
## Weiterschalten (X) und Richtungen bedienen sich im echten Spielbildschirm.
func test_cursor_in_view() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
	], {"start_roll": false, "board": "riesig"}, 9)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 1
	g.phase = P.MAIN
	for i in g.players[0].res.size():
		g.players[0].res[i] = 9
	g.buildings[g.board.vertices.size() / 2] = {"player": 0, "city": false}
	gs.revealed_for = 0
	gs._advance()
	await frames(5)
	gs._on_main_choice("road")
	await frames(2)
	if not eq(gs.mode, "board", "Straßenwahl offen"):
		remove_child(gs)
		gs.free()
		return
	# Alle Kanten als Ziele (wie viele gültige Plätze auf dem großen Brett).
	var ids: Array = []
	for i in g.board.edges.size():
		ids.append(i)
	gs._board_ids = ids
	gs.view.set_targets("edge", ids, Color.WHITE)
	var rect: Rect2 = gs.view.get_viewport().get_visible_rect()
	var out := 0
	var checked := 0
	for z in [1.0, 0.7, 0.45]:
		gs.view.zoom_by(z - gs.view.zoom())
		for k in ids.size() / 4:
			router.pressed.emit(router.KEYBOARD, &"x")
			router.released.emit(router.KEYBOARD, &"x")
			if k % 3 != 0:
				continue
			gs.view.set("_pan", Vector3(5, 0, 5))  # Maus hat verschoben – die Auswahl holt die Kamera zurück
			gs.view.set_selected(gs._board_sel)
			gs.view.set("_cam_ready", false)
			await frames(2)
			checked += 1
			var p: Vector2 = gs.view.screen_pos("edge", gs._board_sel)
			if not rect.grow(-8).has_point(p):
				out += 1
				if out < 4:
					print("  außerhalb: Kante %d bei %s (Zoom %.2f)" % [gs._board_sel, str(p), z])
	check(checked > 50, "genug Cursorlagen geprüft (%d)" % checked)
	eq(out, 0, "Cursor nie außerhalb des Bilds (großes Brett, Zoom 1/0,7/0,45)")
	# Richtungen und Weiterschalten wirken im Spielbildschirm.
	var before: int = gs._board_sel
	router.pressed.emit(router.KEYBOARD, &"x")
	router.released.emit(router.KEYBOARD, &"x")
	check(gs._board_sel != before, "X schaltet weiter")
	remove_child(gs)
	gs.free()


func test_camera() -> void:
	var gs = GameScreen.new()
	add_child(gs)
	gs.start([
		{"device": router.KEYBOARD, "people": "handelsliga"},
		{"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"},
	], {"start_roll": false}, 5)
	var g = gs.game
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 1
	g.phase = P.MAIN
	gs.revealed_for = 0
	gs._advance()
	await frames(10)
	var view = gs.view
	var w = gs._widget
	eq(gs.mode, "widget", "Aktionsleiste offen")
	var size: Vector2 = view.get_viewport().get_visible_rect().size
	var mid := size * 0.5
	# In der Gesamtansicht verschiebt Ziehen etwas (kleiner Spielraum, die Insel bleibt im Bild), der Zoom bleibt.
	button(mid, MOUSE_BUTTON_LEFT, true)
	move(mid + Vector2(60, 0))
	button(mid + Vector2(60, 0), MOUSE_BUTTON_LEFT, false)
	check(view.pan() != Vector3.ZERO and view.zoom() == 1.0, "Gesamtansicht: Verschieben ohne Zoomänderung")
	view.set_pan(Vector3.ZERO)
	# Rad zum Zeiger: näher heran und zur Zeigerseite hin.
	var right_px := mid + Vector2(size.x * 0.2, 0)
	var before: Vector3 = view.camera_goal().target
	for k in 3:
		click(right_px, MOUSE_BUTTON_WHEEL_UP)
	check(view.zoom() < 1.0, "Rad heran")
	var after: Vector3 = view.camera_goal().target
	var screen_right: Vector3 = view.ground_at(right_px) - view.ground_at(mid)
	check((after - before).dot(screen_right) > 0.0, "Zoom zur Mausposition hin")
	await frames(20)
	# Linksziehen auf freier Fläche verschiebt, kleiner Ruck (< 8 px) nicht; kein Klick ausgelöst.
	var accepted := []
	var on_p := func(d, c): accepted.append(c)
	router.pressed.connect(on_p)
	var p0: Vector3 = view.pan()
	button(mid, MOUSE_BUTTON_LEFT, true)
	move(mid + Vector2(4, 0))
	button(mid + Vector2(4, 0), MOUSE_BUTTON_LEFT, false)
	eq(view.pan(), p0, "unter 8 px: kein Ziehen")
	button(mid, MOUSE_BUTTON_LEFT, true)
	move(mid + Vector2(-40, 0))
	move(mid + Vector2(-80, 0))
	button(mid + Vector2(-80, 0), MOUSE_BUTTON_LEFT, false)
	var p1: Vector3 = view.pan()
	check(p1 != p0, "Linksziehen verschiebt das Brett")
	check((p1 - p0).dot(screen_right) > 0.0, "Brett folgt dem Zeiger (Ziehen nach links zeigt mehr von rechts)")
	button(mid, MOUSE_BUTTON_MIDDLE, true)
	move(mid + Vector2(0, 30))
	button(mid + Vector2(0, 30), MOUSE_BUTTON_MIDDLE, false)
	check(view.pan() != p1, "mittlere Taste verschiebt")
	# Grenzen: weit ziehen bleibt innerhalb der Insel.
	button(mid, MOUSE_BUTTON_MIDDLE, true)
	for k in 40:
		move(mid + Vector2(-60 * (k + 1), 0))
	button(mid, MOUSE_BUTTON_MIDDLE, false)
	check(view.pan().length() <= float(g.board.radius) * 1.8 + 0.01, "Verschieben begrenzt")
	# Rechtsziehen dreht höchstens ±30° und ist kein „Zurück“.
	button(mid, MOUSE_BUTTON_RIGHT, true)
	for k in 30:
		move(mid + Vector2(20 * (k + 1), 0))
	button(mid + Vector2(600, 0), MOUSE_BUTTON_RIGHT, false)
	check(absf(view.yaw()) > 0.1, "Rechtsziehen dreht")
	check(absf(view.yaw()) <= PI / 6.0 + 0.001, "Drehung höchstens 30°")
	check(not accepted.has(&"back"), "Rechtsziehen löst kein Zurück aus")
	check(not accepted.has(&"accept"), "Ziehen löst keinen Klick aus")
	eq(gs._widget, w, "Aktionsleiste bleibt offen")
	router.pressed.disconnect(on_p)
	# Gesamtansicht: Doppelklick mittlere Taste, ebenso Pos1.
	button(mid, MOUSE_BUTTON_MIDDLE, true, true)
	button(mid, MOUSE_BUTTON_MIDDLE, false)
	check(view.pan() == Vector3.ZERO and view.yaw() == 0.0 and view.zoom() == 1.0, "Doppelklick Mitte: Gesamtansicht")
	click(mid, MOUSE_BUTTON_WHEEL_UP)
	var home := InputEventKey.new()
	home.keycode = KEY_HOME
	home.physical_keycode = KEY_HOME
	home.pressed = true
	router._input(home)
	eq(view.zoom(), 1.0, "Pos1: Gesamtansicht")
	click(mid, MOUSE_BUTTON_WHEEL_UP)
	router.camera_home.emit(0)
	eq(view.zoom(), 1.0, "LB halten (Controller): Gesamtansicht")
	remove_child(gs)
	gs.free()


func key_ev(code: Key, down: bool, echo := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	ev.echo = echo
	router._input(ev)


## Reaktionsgefühl: eigene Tastenwiederholung, Hover-Nachführung unter ruhendem Zeiger, Klick-Impuls,
## Druck-Rückmeldung im selben Bild, Holzknopf-Schrift bleibt bei schnellen Klicks an ihrem Platz.
func test_reaktiv() -> void:
	var downs := []
	var on_p := func(d, c):
		if d == router.KEYBOARD and c == &"down":
			downs.append(c)
	router.pressed.connect(on_p)
	key_ev(KEY_DOWN, true)
	eq(downs.size(), 1, "Pfeil runter: erster Schritt sofort")
	key_ev(KEY_DOWN, true, true)
	eq(downs.size(), 1, "Wiederholung des Betriebssystems wird ignoriert")
	router._process(router.REPEAT_DELAY - 0.02)
	eq(downs.size(), 1, "vor der Verzögerung keine Wiederholung")
	router._process(0.03)
	eq(downs.size(), 2, "nach ~0,3 s die erste Wiederholung")
	for i in 12:
		router._process(router.REPEAT_INTERVAL)
	eq(downs.size(), 14, "danach ~12 Schritte je Sekunde")
	router._process(2.0)
	eq(downs.size(), 15, "nach einem Ruckler nur ein Schritt, kein Nachholen")
	key_ev(KEY_DOWN, false)
	router._process(1.0)
	eq(downs.size(), 15, "Loslassen beendet die Wiederholung")
	router.pressed.disconnect(on_p)
	check(abs(router.REPEAT_DELAY - 0.3) < 0.001 and abs(1.0 / router.REPEAT_INTERVAL - 12.0) < 0.3, "Wiederholung 0,3 s, dann ~12/s")

	# Hover-Nachführung: Zeiger ruht, darunter ändert sich etwas -> ohne Bewegung neu markiert.
	var moved := []
	var on_m := func(pos): moved.append(pos)
	router.pointer_moved.connect(on_m)
	var was: bool = router.pointer_refresh
	router.pointer_refresh = true
	move(Vector2(321, 123))
	moved.clear()
	router._process(router.POINTER_REFRESH + 0.01)
	eq(moved, [Vector2(321, 123)], "ruhender Zeiger: Markierung wird nachgeführt")
	moved.clear()
	key_ev(KEY_DOWN, true)
	key_ev(KEY_DOWN, false)
	router._process(1.0)
	eq(moved.size(), 0, "nach einer Taste führt die Maus nichts mehr nach (Tastatur behält ihre Auswahl)")
	router.pointer_refresh = was
	router.pointer_moved.disconnect(on_m)

	# Klick-Impuls: nur, wenn der Klick etwas trifft.
	var claim := func(_pos): router.claim_pointer(&"x")
	router.pointer_moved.connect(claim)
	click(Vector2(40, 40))
	check(router.click_pulse != null and router.click_pulse.ring_count() >= 1, "Klick auf Ziel: Ring am Zeiger")
	router.pointer_moved.disconnect(claim)
	await get_tree().create_timer(0.4).timeout
	eq(router.click_pulse.ring_count(), 0, "Ring verblasst nach kurzer Zeit")

	# Druck-Rückmeldung einer Listenzeile im selben Bild, Lage unverändert.
	var MenuList = load("res://scripts/ui/menu_list.gd")
	var m = MenuList.new()
	add_child(m)
	m.setup("Test", [{"id": "a", "text": "A"}, {"id": "b", "text": "B"}])
	await frames(2)
	var row: Control = m._list.get_child(0)
	var r0 := row.get_global_rect()
	m.handle(&"accept")
	check(row.modulate.r < 0.95, "A/Klick: Zeile im selben Bild gedrückt")
	m.handle(&"accept")
	await get_tree().create_timer(0.3).timeout
	check(row.modulate.is_equal_approx(Color.WHITE), "nach dem Druck wieder hell (auch nach zwei schnellen Drücken)")
	eq(row.get_global_rect(), r0, "Druck verschiebt die Zeile nicht")
	m.queue_free()

	# Holzknopf: schnelle Klicks lassen die Schrift nicht wandern.
	var WoodButton = load("res://scripts/ui/wood_button.gd")
	var box := VBoxContainer.new()
	add_child(box)
	var wb = WoodButton.new()
	box.add_child(wb)
	wb.setup("x", "Spielen")
	await frames(2)
	var y0: float = wb._label.position.y
	for i in 5:
		wb.press()
		await get_tree().process_frame
	check(wb.modulate.r < 0.95, "Holzknopf: Druck sofort sichtbar")
	await get_tree().create_timer(0.4).timeout
	check(is_equal_approx(wb._label.position.y, y0), "Holzknopf: Schrift nach schnellen Klicks wieder an ihrem Platz")
	check(wb.modulate.is_equal_approx(Color.WHITE), "Holzknopf: wieder hell")
	box.queue_free()
	await frames(1)
