extends Node
## Aufbau (Vorschau): Test am echten Bildschirm (b_screen.gd), ohne Fenster.
## Startplätze über den Cursor, Bauring, Einteilen, Handel, Fähigkeit, Pause, Esc, Maus, Ende mit Revanche.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_screen_test.tscn

const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BHud = preload("res://scripts/aufbau/b_hud.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KB := -1

var _fails := 0
var _checks := 0
var scr


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func press(cmd: StringName) -> void:
	InputRouter.pressed.emit(KB, cmd)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func open(seed_value := 7, watch := false) -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = BScreen.new()
	scr.settings = {"bot_speed": "very_fast", "reduce_motion": false}
	add_child(scr)
	var seats: Array = []
	var ids := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		var bot := i > 0 or watch
		seats.append({"device": -10 if bot else KB, "people": ids[i], "bot": bot, "name": "" if bot else "Anna"})
	scr.start(seats, {"board": "standard"}, seed_value)
	await frames(3)


func cursor(kind: String, id: int) -> void:
	scr.cursor_kind = kind
	scr.cursor_id = id


## Der Mensch setzt seine Startplätze über Cursor und A; die Computer setzen dazwischen.
func do_setup() -> void:
	var g = scr.game
	for n in 2000:
		if g.phase != "setup":
			break
		if g.setup_player() == scr.me:
			if scr._setup_vertex < 0:
				check(scr.cursor_kind == "vertex" and scr.cursor_id >= 0, "Cursor steht auf einem Startplatz")
				press(&"accept")
				eq(scr.cursor_kind, "edge", "danach wählt man den Weg")
			press(&"accept")
		await get_tree().process_frame
	eq(g.phase, "run", "Startplätze gesetzt")
	await frames(3)


## Eigene Baustellen des Menschen (die Computer bauen nebenher).
func mine() -> int:
	return scr.game.sites.filter(func(st): return int(st.player) == scr.me).size()


func own(city := false) -> int:
	for v in scr.game.buildings:
		if int(scr.game.buildings[v].player) == scr.me and bool(scr.game.buildings[v].city) == city:
			return int(v)
	return -1


func _ready() -> void:
	ErrorGuard.install()
	await test_setup_and_cursor()
	await test_ring_and_build()
	await test_fields_trade_ability()
	await test_pause_and_mouse()
	await test_end()
	await test_watch()
	await test_menu()
	print("aufbau_screen_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	scr.queue_free()
	await frames(2)
	get_tree().quit(ErrorGuard.code(_fails == 0))


func test_setup_and_cursor() -> void:
	await open()
	var g = scr.game
	eq(scr.mode, "setup", "Partie beginnt mit den Startplätzen")
	eq(scr.me, 0, "der Mensch sitzt auf Platz 1")
	eq(scr.bots.size(), 3, "drei Computer")
	# Esc nimmt die gewählte Ecke zurück.
	for n in 600:
		if g.setup_player() == scr.me:
			break
		await get_tree().process_frame
	await frames(2)
	press(&"accept")
	check(scr._setup_vertex >= 0, "Ecke gewählt")
	press(&"back")
	eq(scr._setup_vertex, -1, "Esc nimmt die Ecke zurück")
	check(not scr.is_paused(), "Esc öffnet dabei keine Pause")
	var before: int = scr.cursor_id
	var moved := false
	for cmd in [&"right", &"down", &"left", &"up"]:
		press(cmd)
		moved = moved or scr.cursor_id != before
	check(moved, "Cursor wandert mit den Richtungstasten")
	await do_setup()
	eq(scr.mode, "play", "danach läuft die Partie")
	eq(g.islanders_of(0).size(), 4, "vier Insulaner zum Start")
	await frames(5)
	eq(scr.people.shown(), g.islanders.size(), "alle Insulaner sind zu sehen")
	check(scr.spots.size() >= 6, "Cursor findet Plätze (%d)" % scr.spots.size())
	check(scr.cursor_id >= 0, "Cursor steht auf einem Platz")
	var t0: int = g.tick
	await frames(30)
	check(g.tick > t0, "die Uhr läuft")


func test_ring_and_build() -> void:
	var g = scr.game
	for r in Res.COUNT:
		g.players[0].res[r] = 12
	var home := own()
	cursor("vertex", home)
	press(&"accept")
	check(scr.hud.ring_open, "A auf der eigenen Siedlung öffnet den Bauring")
	eq(scr.hud.ring_items.size(), BHud.RING.size(), "Bauring hat feste Plätze")
	eq(scr.hud.ring_items[0].state, "lock", "Siedlung hier gesperrt")
	eq(scr.hud.ring_items[1].state, "ok", "Stadt möglich")
	eq(scr.hud.ring_items[4].state, "lock", "Wahrzeichen braucht eine Stadt")
	var rects: Array = []
	for i in BHud.RING.size():
		rects.append(scr.hud.ring_rect(i))
	for cmd in [&"right", &"down", &"left", &"up", &"right"]:
		press(cmd)
	for i in BHud.RING.size():
		eq(scr.hud.ring_rect(i), rects[i], "Plätze des Baurings bewegen sich nie")
	press(&"back")
	check(not scr.hud.ring_open, "Esc schließt den Bauring")
	check(not scr.is_paused(), "und öffnet keine Pause")
	# Stadt bauen.
	press(&"accept")
	scr.hud.ring_sel = 1
	press(&"accept")
	check(not scr.hud.ring_open, "nach der Wahl schließt der Bauring")
	eq(mine(), 1, "Stadt in Auftrag")
	await frames(4)
	eq(scr.sites.count(), g.sites.size(), "Baustellen stehen auf dem Brett")
	# Gesperrtes bleibt wirkungslos.
	press(&"accept")
	scr.hud.ring_sel = 4
	press(&"accept")
	eq(mine(), 1, "Gesperrtes baut nichts")
	check(scr.hud.ring_open, "der Bauring bleibt offen")
	press(&"back")
	# Weg an einer Kante.
	var roads: Array = g.valid_spots(0, "road")
	cursor("edge", int(roads[0]))
	press(&"accept")
	eq(mine(), 2, "A auf einer Kante bestellt den Weg")
	for n in 3000:
		if mine() == 0:
			break
		await get_tree().process_frame
	eq(mine(), 0, "Baustellen werden fertig")
	check(bool(g.buildings[home].city), "die Stadt steht")
	await frames(4)
	eq(scr.sites.count(), g.sites.size(), "fertige Gerüste sind abgebaut")
	# Wachsen und Wächter.
	cursor("vertex", home)
	press(&"accept")
	scr.hud.ring_sel = 2
	var n0: int = g.islanders_of(0).size()
	press(&"accept")
	eq(g.islanders_of(0).size(), n0 + 1, "Insulaner dazu")
	press(&"accept")
	scr.hud.ring_sel = 3
	press(&"accept")
	eq(g.guards_of(0), 1, "Wächter gestellt")
	await frames(5)
	eq(scr.people.shown(), g.islanders.size(), "alle Insulaner sind zu sehen")
	# Zu teuer: nichts passiert, Kosten leuchten auf.
	for r in Res.COUNT:
		g.players[0].res[r] = 0
	scr._spots_dirty = true
	await frames(2)
	var edge: int = g.valid_spots(0, "road")[0]
	cursor("edge", edge)
	press(&"accept")
	eq(mine(), 0, "ohne Rohstoffe kein Weg")
	check(not scr.hud._deny.is_empty(), "fehlende Kosten werden gezeigt")


func test_fields_trade_ability() -> void:
	var g = scr.game
	var field := -1
	for s in scr.spots:
		if s[0] == "hex" and g.workers(0, int(s[1])) > 0:
			field = int(s[1])
	check(field >= 0, "eigenes Feld mit Arbeiter")
	cursor("hex", field)
	var w0: int = g.workers(0, field)
	press(&"x")
	eq(g.workers(0, field), w0 - 1, "X ruft einen Insulaner ab")
	press(&"accept")
	eq(g.workers(0, field), w0, "A schickt ihn wieder hin")
	# Handel.
	g.players[0].res = [8, 0, 0, 0, 0]
	press(&"lt")
	check(scr.hud.trade_open, "LT öffnet den Handel")
	var panel: Rect2 = scr.hud.trade_panel()
	scr.hud.trade_give = Res.WOOD
	press(&"accept")
	eq(scr.hud.trade_row, 1, "A wechselt zur Zeile „bekommen“")
	scr.hud.trade_get = Res.ORE
	press(&"accept")
	eq(g.players[0].res[Res.ORE], 1, "getauscht")
	eq(scr.hud.trade_panel(), panel, "die Handelstafel steht fest")
	press(&"back")
	check(not scr.hud.trade_open, "Esc schließt den Handel")
	# Fähigkeit.
	g.px[0].charge = 0
	press(&"y")
	check(not g.ability_ready(0) and g.px[0].shaft_until == 0, "leere Fähigkeit tut nichts")
	g.px[0].charge = g.cooldown(0)
	press(&"y")
	eq(int(g.px[0].charge), 0, "Y setzt die Fähigkeit ein")


func test_pause_and_mouse() -> void:
	var g = scr.game
	press(&"back")
	check(scr.is_paused(), "Esc ohne offenes Fenster pausiert")
	var t0: int = g.tick
	await frames(20)
	eq(g.tick, t0, "in der Pause steht die Uhr")
	press(&"back")
	check(not scr.is_paused(), "Esc schließt die Pause")
	press(&"start")
	check(scr.is_paused(), "Start pausiert")
	press(&"accept")
	check(not scr.is_paused(), "„Weiter“ setzt fort")
	# Maus: Zeiger auf einem Platz setzt den Cursor, Klick wirkt wie A.
	InputRouter.pointer_refresh = false
	var home := own(true)
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = scr.view.screen_pos("vertex", home)
	InputRouter.pointer_moved.emit(InputRouter.mouse_pos)
	eq([scr.cursor_kind, scr.cursor_id], ["vertex", home], "Zeiger rastet auf dem Gebäude")
	press(&"accept")
	check(scr.hud.ring_open, "Klick öffnet den Bauring")
	var c: Vector2 = scr.hud.ring_rect(3).get_center()
	InputRouter.pointer_moved.emit(c)
	eq(scr.hud.ring_sel, 3, "Zeiger wählt den Platz im Bauring")
	eq(scr.hud.hit(c).get("what", ""), "ring", "Treffer im Bauring")
	press(&"back")
	eq(scr.hud.hit(scr.hud.ability_rect().get_center()).get("what", ""), "ability", "Fähigkeit-Kachel ist anklickbar")
	eq(scr.hud.hit(scr.hud.trade_rect().get_center()).get("what", ""), "trade", "Handel-Kachel ist anklickbar")
	# Pause: „Hauptmenü“ meldet das Verlassen.
	var left := [false]
	scr.quit_to_menu.connect(func(): left[0] = true)
	press(&"start")
	press(&"down")
	press(&"accept")
	check(left[0], "Pause → Hauptmenü verlässt die Partie")
	scr.hud.paused = false


func test_end() -> void:
	var g = scr.game
	g.cfg = g.cfg.duplicate()
	g.cfg["win_points"] = g.vp(0)
	g._check_win()
	eq(g.phase, "over", "Ziel erreicht")
	eq(scr.mode, "over", "Bildschirm zeigt das Ende")
	check(scr.hud.over, "Siegtafel offen")
	var t0: int = g.tick
	await frames(10)
	eq(g.tick, t0, "die Uhr steht")
	var hits := [0, 0]
	scr.rematch_requested.connect(func(): hits[0] += 1)
	scr.finished.connect(func(): hits[1] += 1)
	press(&"back")
	check(not scr.is_paused(), "nach dem Ende keine Pause")
	press(&"accept")
	eq(hits, [1, 0], "Revanche")
	press(&"right")
	press(&"accept")
	eq(hits, [1, 1], "Hauptmenü")


## Nur Computer: eine ganze Partie am Bildschirm, ohne Fehler bis zur Siegtafel.
func test_watch() -> void:
	await open(11, true)
	var g = scr.game
	eq(scr.me, -1, "niemand am Gerät")
	for n in 400:
		if g.phase != "setup":
			break
		await get_tree().process_frame
	eq(g.phase, "run", "Computer setzen ihre Startplätze selbst")
	# Vorspulen bis zum Ende; dazwischen läuft der Bildschirm mit.
	for round in 400:
		if g.phase != "run":
			break
		for n in 300:
			if g.phase != "run":
				break
			g.step()
			for p in scr.bots:
				scr.bots[p].think()
		scr._view_dirty = true
		await get_tree().process_frame
	eq(g.phase, "over", "Partie endet")
	await frames(3)
	check(scr.hud.over, "Siegtafel offen")
	eq(scr.people.shown(), mini(g.islanders.size(), 4 * 40), "Insulaner bis zum Schluss zu sehen")


## Über das Hauptmenü: der Eintrag erscheint nur mit --dev, startet die Partie, Pause → Hauptmenü führt zurück.
func test_menu() -> void:
	scr.queue_free()
	await frames(2)
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	MainMenu.force_dev = false
	MainMenu.force_release = true
	check(not MainMenu.items().any(func(it): return it.id == "aufbau"), "ohne --dev kein Eintrag „Aufbau“")
	MainMenu.force_release = false
	MainMenu.force_dev = true
	check(MainMenu.items().any(func(it): return it.id == "aufbau"), "mit --dev steht „Aufbau (Vorschau)“ im Menü")
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 4242
	main.settings_path = ""
	add_child(main)
	for i in 300:
		if main.screen() == "menu":
			break
		await get_tree().process_frame
	eq(main.screen(), "menu", "Hauptmenü erreicht")
	var menu = main.get("_menu_layer").get_child(0)
	for i in 8:
		if menu._buttons[menu._index].id == "aufbau":
			break
		press(&"down")
	eq(menu._buttons[menu._index].id, "aufbau", "Eintrag erreichbar")
	press(&"accept")
	for i in 300:
		if is_instance_valid(main.get("_game")) and main._game.get("game") != null:
			break
		await get_tree().process_frame
	scr = main.get("_game")
	check(scr is BScreen, "der Eintrag startet den Aufbau")
	if not (scr is BScreen):
		main.queue_free()
		return
	eq(scr.game.players.size(), 4, "ein Mensch und drei Computer")
	eq(scr.me, 0, "der Mensch sitzt auf Platz 1")
	await do_setup()
	for i in 600:
		if scr.game.tick > 0:
			break
		await get_tree().process_frame
	check(scr.game.tick > 0, "die Partie läuft")
	press(&"back")
	check(scr.is_paused(), "Esc pausiert")
	press(&"down")
	press(&"accept")
	for i in 300:
		if main.screen() == "menu":
			break
		await get_tree().process_frame
	eq(main.screen(), "menu", "Pause → Hauptmenü führt zurück ins Menü")
	MainMenu.force_dev = false
	main.queue_free()
	await frames(2)
	scr = Node.new()
	add_child(scr)
