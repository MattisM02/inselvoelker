extends Node
## Aufbau (Vorschau): Test am echten Bildschirm (b_screen.gd), ohne Fenster.
## Startplätze über den Cursor, Bauring, Einteilen, Handel, Fähigkeit, Pause, Esc, Maus, Ende mit Revanche.
## Sofa: mehrere Menschen an einem Gerät, jeder mit eigenem Cursor (Tastatur mit Maus und Controller gemischt).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_screen_test.tscn

const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BHud = preload("res://scripts/aufbau/b_hud.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const BFields = preload("res://scripts/aufbau/b_fields.gd")
const BSites = preload("res://scripts/aufbau/b_sites.gd")
const BoardView = preload("res://scripts/view/board_view.gd")

const KB := -1
## Eigener Ordner für die Spielstände dieses Tests.
const SAVES := "user://aufbau_screen_test_saves"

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


## Mausklick an einer Stelle: Zeiger dorthin, dann das, was der Bildschirm dafür angemeldet hat.
func click(pos: Vector2) -> void:
	InputRouter.claim_pointer(&"")
	InputRouter.pointer_moved.emit(pos)
	if InputRouter._pointer_cmd != &"":
		press(InputRouter._pointer_cmd)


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
	await test_coin_flight()
	await test_pause_and_mouse()
	await test_end()
	await test_watch()
	await test_menu()
	await test_save_sofa()
	await test_sofa()
	await test_sofa_shared()
	await test_fields_landmarks()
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
	# Mit den Mitspielern: dritte Zeile. Links anbieten, daneben die Angebote der anderen.
	g.players[0].res = [2, 0, 0, 0, 0]
	g.players[1].res = [0, 3, 0, 0, 0]
	scr.hud.trade_give = Res.WOOD
	scr.hud.trade_get = Res.BRICK
	press(&"down")
	eq(scr.hud.trade_row, 2, "runter zur Zeile der Mitspieler")
	scr.hud.trade_slot = 0
	press(&"accept")
	check(g.has_offer(0), "A bietet den Mitspielern an")
	eq(g.offer_of(0).give, Res.WOOD, "angeboten wird, was oben gewählt ist")
	eq(scr.hud.trade_panel(), panel, "die Handelstafel steht fest (Angebot)")
	press(&"accept")
	check(not g.has_offer(0), "A zieht das eigene Angebot zurück")
	check(g.command(1, "offer", [Res.BRICK, Res.WOOD]).ok, "ein Mitspieler bietet Lehm gegen Holz")
	var slots: Array = []
	for k in scr.hud.others().size() + 1:
		slots.append(scr.hud.trade_slot_rect(k))
	for a in slots.size():
		check(panel.encloses(slots[a]), "Platz %d liegt in der Tafel" % a)
		for b in range(a + 1, slots.size()):
			check(not slots[a].intersects(slots[b]), "Plätze %d und %d überlappen nicht" % [a, b])
	press(&"right")
	eq(scr.hud.trade_slot, 1, "rechts steht der erste Mitspieler")
	var flights: int = scr.hud.flights()
	press(&"accept")
	eq(g.players[0].res, [1, 1, 0, 0, 0], "angenommen: 1 Holz gegen 1 Lehm")
	eq(g.players[1].res, [1, 2, 0, 0, 0], "der Mitspieler hat getauscht")
	eq(scr.hud.flights(), flights + 2, "beide Rohstoffe fliegen zwischen den Tafeln")
	press(&"accept")
	eq(g.players[0].res, [1, 1, 0, 0, 0], "ohne Angebot passiert nichts")
	press(&"back")
	check(not scr.hud.trade_open, "Esc schließt den Handel")
	# Mit der Maus: Das Schild am Mitspieler nimmt das Angebot an.
	check(g.command(1, "offer", [Res.BRICK, Res.WOOD]).ok, "noch ein Angebot")
	var tag: Rect2 = scr.hud.offer_rect(1)
	eq(scr.hud.hit(tag.get_center()).get("what", ""), "offer", "das Schild ist anklickbar")
	check(Rect2(Vector2.ZERO, scr.hud.size).encloses(tag), "das Schild liegt im Bild")
	for i in g.players.size():
		for j in range(i + 1, g.players.size()):
			check(not scr.hud.offer_rect(i).intersects(scr.hud.offer_rect(j)), "Schilder %d und %d überlappen nicht" % [i, j])
	click(tag.get_center())
	eq(g.players[0].res, [0, 2, 0, 0, 0], "Klick nimmt an")
	g.command(0, "withdraw", [])
	# Fähigkeit.
	g.px[0].charge = 0
	press(&"y")
	check(not g.ability_ready(0) and g.px[0].shaft_until == 0, "leere Fähigkeit tut nichts")
	g.px[0].charge = g.cooldown(0)
	press(&"y")
	eq(int(g.px[0].charge), 0, "Y setzt die Fähigkeit ein")


## Rohstoff-Flug: Die Münze wartet neben ihrem Symbol, gleitet deckungsgleich hinein und wird zum Symbol; erst dann
## zählt die Tafel. Dazu die Schriftgröße aus den Optionen: Zahlen wachsen, die Flächen bleiben frei.
func test_coin_flight() -> void:
	var g = scr.game
	var hud = scr.hud
	const CoinFlight = preload("res://scripts/view/coin_flight.gd")
	const UITheme = preload("res://scripts/ui/ui_theme.gd")
	hud.set_process(false)
	hud._flights.clear()
	hud._sym.clear()
	hud._streak.clear()
	g.players[0].res = [0, 0, 0, 0, 0]
	var landed: Array = []
	var on_land := func(p: int, r: int, streak: int): landed.append([p, r, streak])
	hud.coin_landed.connect(on_land)
	var goal: Vector2 = hud.coin_pos(0, Res.WOOD)
	# Der Regelkern hat schon gezählt, die Tafel noch nicht.
	g.players[0].res[Res.WOOD] = 1
	check(hud.fly(Vector2(700, 420), 0, Res.WOOD), "die Münze fliegt")
	eq(hud.shown_res(0, Res.WOOD), 0, "unterwegs zählt die Tafel die Münze noch nicht")
	var f: Dictionary = hud._flights[0]
	eq(hud.flight_pose(f).pos, Vector2(700, 420), "Start genau an der Brettstelle")
	# Flug: ohne Sprung (kein Schritt weiter als 1/8 der Strecke bei 60 Bildern je Sekunde).
	var prev: Vector2 = hud.flight_pose(f).pos
	var far := 0.0
	while float(f.t) + 1.0 / 60.0 < float(f.fly):
		hud._fly_tick(1.0 / 60.0)
		var q: Dictionary = hud.flight_pose(f)
		far = maxf(far, prev.distance_to(q.pos))
		prev = q.pos
	check(far < Vector2(700, 420).distance_to(goal) / 6.0,"der Flug springt nicht (größter Schritt %.1f)" % far)
	hud._fly_tick(float(f.fly) - float(f.t) + 0.001)
	var wait: Dictionary = hud.flight_pose(f)
	var off: Vector2 = wait.pos - goal
	check(off.length() > 6.0 and off.length() < CoinFlight.NEAR * hud.COIN + 3.0, "angekommen wartet sie dicht neben dem Symbol (%.1f)" % off.length())
	check(off.x < 0.0 and off.y < 0.0, "links über dem Symbol: Zahl und Nachbarmünze bleiben frei")
	check(absf(float(wait.px) - hud.COIN) < hud.COIN * (CoinFlight.REST_PULSE + 0.01), "in der Größe des Symbols")
	eq(hud.shown_res(0, Res.WOOD), 0, "wartend zählt sie noch nicht")
	# Hineingleiten bis zum Bild der Übergabe: deckungsgleich auf dem Symbol.
	for n in 200:
		if bool(f.done):
			break
		hud._fly_tick(1.0 / 60.0)
	check(bool(f.done), "die Münze kommt an")
	var last: Dictionary = hud.flight_pose(f)
	eq(last.pos, goal, "im Bild der Übergabe liegt sie genau auf dem Symbol")
	eq(float(last.px), hud.COIN, "und ist genau so groß")
	eq(float(last.shade), 0.0, "ohne Schatten")
	eq(hud.shown_res(0, Res.WOOD), 0, "die Zahl springt erst im Bild danach")
	check(landed.is_empty(), "noch kein Ton")
	hud._fly_tick(1.0 / 60.0)
	eq(hud.flights(), 0, "im nächsten Bild übernimmt das Symbol")
	eq(hud.shown_res(0, Res.WOOD), 1, "jetzt zählt die Tafel")
	eq(landed, [[0, Res.WOOD, 0]], "Ton bei der Ankunft")
	check(hud.sym_grow(0, Res.WOOD) < 0.01, "das Symbol beginnt seinen Puls ohne Sprung")
	hud._fly_tick(CoinFlight.PULSE_SECONDS * 0.4)
	check(hud.sym_grow(0, Res.WOOD) > 0.05, "dann pulsiert es")
	# Zweite Münze gleich danach: Der Puls springt nicht, der Ton steigt an.
	var before: float = hud.sym_grow(0, Res.WOOD)
	g.players[0].res[Res.WOOD] = 2
	hud._land(0, Res.WOOD)
	check(absf(hud.sym_grow(0, Res.WOOD) - before) < 0.001, "ein neuer Puls schließt ohne Sprung an den laufenden an")
	eq(landed[-1], [0, Res.WOOD, 1], "die zweite Münze kurz danach klingt höher")
	hud.reduced = true
	check(not hud.fly(Vector2(700, 420), 0, Res.WOOD), "Bewegung reduziert: kein Flug")
	eq(hud.shown_res(0, Res.WOOD), 2, "dann zählt die Tafel sofort")
	eq(hud.sym_grow(0, Res.WOOD), 0.0, "und das Symbol wächst nicht")
	hud.reduced = false
	# Zwei warten zugleich: als flacher Stapel, jede an ihrem Platz.
	g.players[0].res[Res.WOOD] = 4
	hud.fly(Vector2(700, 420), 0, Res.WOOD)
	hud.fly(Vector2(700, 420), 0, Res.WOOD)
	eq(hud.shown_res(0, Res.WOOD), 2, "zwei unterwegs")
	check(hud.wait_offset(0).length() > hud.wait_offset(1).length(), "die zweite wartet näher am Symbol")
	# Zwischen den Tafeln (Handel): hebt deckungsgleich vom Symbol ab.
	hud.fly_between(1, 0, Res.BRICK)
	var lift: Dictionary = hud.flight_pose(hud._flights[-1])
	eq(lift.pos, hud.coin_pos(1, Res.BRICK), "abgegebene Münze startet auf ihrem Symbol")
	eq(float(lift.px), hud.COIN, "in dessen Größe")
	for n in 400:
		hud._fly_tick(1.0 / 60.0)
	eq(hud.flights(), 0, "alle angekommen")
	hud.coin_landed.disconnect(on_land)
	# Schriftgröße aus den Optionen: Zahlen wachsen, nichts überdeckt sich, die Tafeln stehen fest.
	var tile: Rect2 = hud.tile_rect(1)
	var keep := UITheme.text_scale
	var font: Font = UITheme.font_bold()
	var small := BHud._fit(font, "7", 20, 100.0)
	UITheme.text_scale = 1.3
	check(BHud._fit(font, "7", 20, 100.0) > small, "größere Schrift wirkt im Aufbau (%d statt %d)" % [BHud._fit(font, "7", 20, 100.0), small])
	check(hud.coin_step() > hud.COIN_STEP, "die Münzen rücken für die größeren Zahlen auseinander")
	eq(hud.tile_rect(1), tile, "die Tafeln stehen fest")
	var room: float = hud.coin_step() - hud.COIN - 1.0
	check(font.get_string_size("12", HORIZONTAL_ALIGNMENT_LEFT, -1, BHud._fit(font, "12", 20, room)).x <= room, "zweistellige Zahlen reichen nicht in die Nachbarmünze")
	hud.trade_open = true
	check(hud.layout_findings().is_empty(), "Layout bei Schrift 130 %% in Ordnung: %s" % str(hud.layout_findings()))
	hud.trade_open = false
	UITheme.text_scale = keep
	hud.set_process(true)


## Reagierende Felder (b_fields.gd) und die Wahrzeichen der vier Völker (b_sites.gd).
func test_fields_landmarks() -> void:
	await open(7)
	var f = scr.fields
	eq(f.pops(), 0, "beim Start federt nichts nach (das Brett steht schon)")
	eq(f.ripples(), 0, "beim Start läuft kein Ring")
	await do_setup()
	var g = scr.game
	check(f.pops() + f.ripples() > 0, "ein gesetztes Bauwerk federt nach, am Boden läuft ein Ring")
	# Auswahl: Das Feld unter dem Cursor trägt den Saum; auf einer Ecke oder in der Pause nicht.
	var field := -1
	for s in scr.spots:
		if s[0] == "hex" and g.workers(0, int(s[1])) > 0:
			field = int(s[1])
	check(field >= 0, "eigenes Feld mit Arbeiter")
	cursor("hex", field)
	await frames(2)
	eq(f.hem_hex(0), field, "das Feld unter dem Cursor trägt den Saum")
	var hem: Node3D = f._hems[0].node
	var at: Vector2 = g.board.hexes[field].pos
	check(Vector2(hem.position.x, hem.position.z).distance_to(at) < 0.001, "der Saum liegt genau auf dem Feld")
	cursor("vertex", own())
	await frames(2)
	eq(f.hem_hex(0), -1, "auf einer Ecke gibt es keinen Saum")
	cursor("hex", field)
	await frames(2)
	press(&"start")
	await frames(2)
	eq(f.hem_hex(0), -1, "in der Pause gibt es keinen Saum")
	press(&"start")
	await frames(2)
	eq(f.hem_hex(0), field, "nach der Pause ist er wieder da")
	# Schicken und Abrufen: Der Saum leuchtet kurz auf und verschwindet wieder.
	var fl: int = f.flashes()
	press(&"x")
	check(f.flashes() > fl, "Abrufen lässt das Feld aufleuchten")
	press(&"accept")
	check(f.flashes() > fl + 1, "Schicken auch")
	for n in 90:
		f._move(0.02)
	eq(f.flashes(), 0, "das Aufleuchten klingt ab")
	# Ernte: Wechselt ein Insulaner vom Arbeiten zum Heimtragen, bleibt eine Spur auf seinem Feld.
	for n in 4000:
		if f.marks() > 0:
			break
		await get_tree().process_frame
	check(f.marks() > 0, "die Ernte hinterlässt eine Spur")
	var m: Dictionary = f._marks[0]
	var hex: Dictionary = g.board.hexes[int(m.hex)]
	check(Vector2(m.node.position.x, m.node.position.z).distance_to(hex.pos) < 1.0, "die Spur liegt auf dem geernteten Feld")
	eq(f.marks_on(int(m.hex)) > 0, true, "und zählt zu diesem Feld")
	check(Vector2(m.node.position.x, m.node.position.z).distance_to(hex.pos + BoardView.TERRACE_C) > 0.2 or int(hex.number) <= 0,
		"nie auf dem Zahlenchip")
	# Jedes Gelände hat seine eigene Spur.
	var seen := {}
	for t in ["forest", "hills", "pasture", "fields", "mountains"]:
		var mesh: Mesh = BFields.mark_mesh(t)
		check(mesh != null and mesh.get_faces().size() > 0, "Spur für %s" % t)
		seen[mesh.get_faces().size()] = true
	check(seen.size() >= 4, "die Spuren der Gelände unterscheiden sich")
	# Spuren wachsen zu: nach gut einem Tag sind sie fort; mehr als MARKS_MAX gibt es nie.
	var isl: Dictionary = {}
	for i in g.islanders:
		if int(i.hex) >= 0:
			isl = i.duplicate()
	check(not isl.is_empty(), "ein Insulaner auf einem Feld")
	isl["carry"] = Res.WOOD
	for n in BFields.MARKS_MAX + 5:
		f.harvested(isl)
	eq(f.marks(), BFields.MARKS_MAX, "höchstens MARKS_MAX Spuren")
	for mk in f._marks:
		mk.born = g.tick - g.ticks(float(g.acfg.get("day_seconds", 40)) * BFields.MARK_DAYS) - 1
	f._age_marks()
	eq(f.marks(), 0, "alte Spuren verschwinden")
	# Weniger Bewegung: Spur ohne Späne, kein Nachfedern.
	f.reduced = true
	for n in 60:
		f._move(0.02)
	var chips: int = f._chips.size()
	f.harvested(isl)
	eq(f._chips.size(), chips, "weniger Bewegung: keine Späne")
	check(is_equal_approx(f._marks[-1].node.scale.x, 1.0), "weniger Bewegung: die Spur ist sofort da")
	var pops: int = f.pops()
	f._on_piece(scr.view.get_child(0) as Node3D if scr.view.get_child(0) is Node3D else Node3D.new(), "city")
	eq(f.pops(), pops, "weniger Bewegung: nichts federt nach")
	f.reduced = false
	# Nachfedern endet genau in der Ausgangsgröße.
	check(BFields.pop_scale(1.0).is_equal_approx(Vector3.ONE), "das Nachfedern endet in der Ruhegröße")
	check(BFields.pop_scale(0.0).y < 0.8, "und beginnt gestaucht")
	# Wahrzeichen: je Volk ein eigenes Modell.
	var shapes := {}
	for pid in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		var node: Node3D = BSites.landmark_node(pid, Color("#76132f"))
		var body: MeshInstance3D = node.get_node("Body")
		var box: AABB = body.mesh.get_aabb()
		check(box.size.y * node.scale.y > 0.9, "%s: das Wahrzeichen überragt eine Stadt" % pid)
		check(absf(box.position.y) < 0.06, "%s: steht auf dem Boden" % pid)
		check(node.get_node_or_null("Glow") != null, "%s: Fenster oder Feuer leuchten" % pid)
		shapes["%d|%.2f" % [body.mesh.get_faces().size(), box.size.y]] = true
		node.free()
	eq(shapes.size(), 4, "vier verschiedene Wahrzeichen")
	check(BSites.landmark_meshes("bergvolk", Color.RED)[0] == BSites.landmark_meshes("bergvolk", Color.RED)[0], "die Modelle werden nur einmal gebaut")
	# Im Spiel: Es steht neben der Stadt auf Land, nicht auf einem Weg, und federt beim Fertigwerden nach.
	for v in g.board.vertices.size():
		var hexes: Array = g.board.vertices[v].hexes
		if hexes.filter(func(hi): return g.board.hexes[hi].land).is_empty():
			continue
		var off: Vector3 = scr.sites._landmark_offset(v)
		var d := Vector2(off.x, off.z)
		if not check(absf(d.length() - BSites.LANDMARK_AWAY) < 0.001, "Ecke %d: Wahrzeichen im festen Abstand" % v):
			break
		var on_land := false
		for hi in hexes:
			var local: Vector2 = g.board.vertices[v].pos + d - g.board.hexes[hi].pos
			if g.board.hexes[hi].land and BoardView.hex_r(local.x, local.y) < 0.9:
				on_land = true
		if not check(on_land, "Ecke %d: Wahrzeichen steht auf Land" % v):
			break
		var clear := true
		for hi in hexes:
			var road: Vector2 = (g.board.vertices[v].pos - g.board.hexes[hi].pos).normalized()
			if d.distance_to(road * clampf(d.dot(road), 0.0, 1.0)) < 0.2:
				clear = false
		if not check(clear, "Ecke %d: Wahrzeichen steht auf keinem Weg" % v):
			break
	pops = f.pops()
	g.landmarks[0] = own()
	await frames(2)
	var mark: Node3D = scr.sites.landmark_of(0)
	check(mark != null, "das Wahrzeichen steht")
	check(f.pops() > pops, "ein fertiges Wahrzeichen federt nach")
	for n in 60:
		f._move(0.02)
	check(mark.scale.is_equal_approx(Vector3.ONE * float(BSites.LANDMARK_SCALE["bergvolk"])), "danach hat es wieder seine Größe")
	# Geladene Partie: Was schon steht, federt nicht nach.
	var again := BSites.new()
	again.game = g
	again.colors = scr.sites.colors
	var raised := [0]
	again.raised.connect(func(_n): raised[0] += 1)
	add_child(again)
	again.sync()
	eq(raised[0], 0, "ein schon stehendes Wahrzeichen federt beim Laden nicht nach")
	check(again.landmark_of(0) != null, "es steht aber da")
	again.queue_free()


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
	check(scr.pause_menu != null and scr.hud.paused, "das Pausemenü der anderen Modi ist offen")
	check(not scr.pause_menu.can_save, "ohne Speicherordner bietet es kein Speichern an")
	check(not scr.pause_menu.show_history and scr.pause_menu.rules_override != "", "eigene Regeln, kein Verlauf")
	eq(scr.hud.hit(scr.hud.trade_rect().get_center()).get("what", ""), "block", "unter der Pause ist nichts anklickbar")
	scr.pause_menu.quit_confirmed.emit()
	check(left[0], "Pause → Hauptmenü verlässt die Partie")
	check(not scr.is_paused() and not scr.hud.paused, "die Pause ist zu")
	# Neu starten: nur, wenn jemand die Revanche abnimmt (main.gd).
	check(not scr.can_restart(), "ohne Abnehmer kein „Neu starten“")
	var again := [0]
	scr.rematch_requested.connect(func(): again[0] += 1)
	press(&"start")
	check(scr.pause_menu.can_restart, "am eigenen Gerät bietet die Pause „Neu starten“ an")
	scr.pause_menu.restart_confirmed.emit()
	eq(again[0], 1, "„Neu starten“ verlangt die Revanche")
	check(not scr.is_paused(), "und schließt die Pause")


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
	main.saves_dir = SAVES
	add_child(main)
	BSave.delete()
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
	check(scr.pause_menu.can_save and scr.pause_menu.can_restart, "die Pause bietet Speichern und „Neu starten“ an")
	var sum: int = scr.game.checksum()
	var tick: int = scr.game.tick
	scr.pause_menu.quit_confirmed.emit()
	for i in 300:
		if main.screen() == "menu":
			break
		await get_tree().process_frame
	eq(main.screen(), "menu", "Pause → Hauptmenü führt zurück ins Menü")
	# Fortsetzen: Das Hauptmenü bietet die gespeicherte Partie an und setzt sie an derselben Stelle fort.
	eq(BSave.info().status, "ok", "die Partie ist gespeichert")
	eq(MainMenu.continue_target(), {"aufbau": true}, "„Fortsetzen“ meint die Aufbau-Partie")
	await frames(3)
	menu = main.get("_menu_layer").get_child(0)
	for i in 12:
		if menu._buttons[menu._index].id == "continue":
			break
		press(&"up")
	eq(menu._buttons[menu._index].id, "continue", "„Fortsetzen“ steht im Menü")
	press(&"accept")
	for i in 300:
		if is_instance_valid(main.get("_game")) and main._game.get("game") != null:
			break
		await get_tree().process_frame
	scr = main.get("_game")
	if check(scr is BScreen, "„Fortsetzen“ öffnet den Aufbau"):
		eq(scr.game.checksum(), sum, "derselbe Stand wie beim Verlassen")
		eq(scr.game.tick, tick, "dieselbe Zeit")
		eq([scr.mode, scr.me, scr.hands.size()], ["play", 0, 1], "der Mensch spielt auf seinem Platz weiter")
		eq(scr.bots.size(), 3, "drei Computer spielen weiter")
		for i in 600:
			if scr.game.tick > tick + 5:
				break
			await get_tree().process_frame
		check(scr.game.tick > tick + 5, "die Partie läuft weiter")
		# Jeder neue Tag wird gesichert.
		var day: int = scr.game.day()
		for i in 3000:
			if scr.game.day() > day:
				break
			await get_tree().process_frame
		await frames(2)
		var info := BSave.info()
		check(info.status == "ok" and BSave.build(info.doc).day() == scr.game.day(), "der neue Tag ist gesichert")
		# Ist die Partie entschieden, gibt es nichts mehr fortzusetzen.
		scr.game.cfg = scr.game.cfg.duplicate()
		scr.game.cfg["win_points"] = scr.game.vp(0)
		scr.game._check_win()
		eq(scr.mode, "over", "Partie entschieden")
		check(not BSave.exists(), "der Spielstand ist gelöscht")
		check(MainMenu.continue_target().is_empty(), "das Hauptmenü bietet nichts mehr an")
	BSave.delete()
	BSave.dir = ""
	MainMenu.force_dev = false
	main.queue_free()
	await frames(2)
	scr = Node.new()
	add_child(scr)


# --- Sofa: mehrere Menschen an einem Gerät -----------------------------------------

## devices: Gerät je Mensch (KB = Tastatur mit Maus, 0, 1 … = Controller); die übrigen Plätze spielen Computer.
func open_sofa(devices: Array, seed_value := 7) -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = BScreen.new()
	scr.settings = {"bot_speed": "very_fast", "reduce_motion": false}
	add_child(scr)
	var seats: Array = []
	var ids := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		var bot := i >= devices.size()
		seats.append({"device": -10 if bot else int(devices[i]), "people": ids[i], "bot": bot, "name": "" if bot else ["Anna", "Ben", "Cleo", "Dora"][i]})
	scr.start(seats, {"board": "standard"}, seed_value)
	await frames(3)


func press_on(device: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(device, cmd)


## Alle Menschen setzen ihre Startplätze, jeder mit seinem Gerät.
func sofa_setup() -> void:
	var g = scr.game
	for n in 4000:
		if g.phase != "setup":
			break
		var hi: int = scr._hand_of(g.setup_player())
		if hi >= 0:
			var dev := int(scr.hands[hi].device)
			press_on(dev, &"accept")
			press_on(dev, &"accept")
		await get_tree().process_frame
	eq(g.phase, "run", "Startplätze gesetzt")
	await frames(3)


func own_of(p: int) -> int:
	for v in scr.game.buildings:
		if int(scr.game.buildings[v].player) == p:
			return int(v)
	return -1


func put(hi: int, kind: String, id: int) -> void:
	scr._use(hi)
	scr.cursor_kind = kind
	scr.cursor_id = id


## Mehrere Menschen: Der Stand trägt keine Geräte; beim Fortsetzen bekommt jeder Platz sein Gerät von heute.
func test_save_sofa() -> void:
	BSave.dir = SAVES
	BSave.delete()
	await open_sofa([KB, 0])
	await sofa_setup()
	await frames(30)
	eq(scr.save_now(), "", "Speichern mit zwei Menschen")
	var doc := BSave.read()
	if not check(not doc.is_empty(), "Spielstand ladbar"):
		BSave.dir = ""
		return
	check(not doc.seats[0].has("device") and not doc.seats[1].has("device"), "der Stand merkt sich keine Geräte")
	eq([str(doc.seats[0].name), str(doc.seats[1].name), bool(doc.seats[2].bot)], ["Anna", "Ben", true], "Namen und Computer bleiben")
	var sum: int = scr.game.checksum()
	var g2 = BSave.build(doc)
	scr.queue_free()
	await frames(2)
	scr = BScreen.new()
	scr.settings = {"bot_speed": "very_fast", "reduce_motion": false}
	add_child(scr)
	var seats: Array = []
	for i in 4:
		var st: Dictionary = (doc.seats[i] as Dictionary).duplicate()
		# Heute sitzt Anna am Controller und Ben an der Tastatur.
		st["device"] = -10 if bool(st.bot) else [0, KB][i]
		seats.append(st)
	scr.start_loaded(seats, doc.options, g2, BSave.preset_of(doc))
	# Gleich prüfen, nicht erst nach ein paar Bildern: Auf einem ausgelasteten Rechner läuft sonst schon ein Takt.
	eq(scr.game.checksum(), sum, "derselbe Stand")
	await frames(3)
	eq([scr.mode, scr.hands.size(), scr.bots.size()], ["play", 2, 2], "zwei Menschen und zwei Computer spielen weiter")
	eq([int(scr.hands[0].device), int(scr.hands[1].device)], [0, KB], "jeder mit seinem Gerät von heute")
	eq(scr.hud.names[0], "Anna", "die Namen stehen wieder an den Tafeln")
	var t: int = scr.game.tick
	await frames(20)
	check(scr.game.tick > t, "die Partie läuft")
	BSave.delete()
	BSave.dir = ""


func test_sofa() -> void:
	await open_sofa([KB, 0])
	var g = scr.game
	eq(scr.hands.size(), 2, "zwei Menschen am Gerät")
	eq(scr.bots.size(), 2, "zwei Computer")
	eq(scr.hud.locals, [0, 1], "beide Tafeln gehören Menschen")
	check(scr.hud.tile_rect(0).position.x == scr.hud.tile_rect(1).position.x and scr.hud.tile_rect(2).position.x < scr.hud.tile_rect(0).position.x,
		"beide eigenen Tafeln sind hervorgehoben")
	# Startplätze: Nur wer dran ist, hat Ziele; das Gerät des anderen bewegt und setzt nichts.
	var seen := {}
	for n in 4000:
		if g.phase != "setup" or seen.size() == 2:
			break
		var hi: int = scr._hand_of(g.setup_player())
		if hi >= 0 and not seen.has(hi):
			await frames(2)
			seen[hi] = true
			var mine_h: Dictionary = scr.hand_state(hi)
			var other_h: Dictionary = scr.hand_state(1 - hi)
			check(int(mine_h.cursor_id) >= 0 and not (mine_h.spots as Array).is_empty(), "wer dran ist, hat Startplätze zur Wahl (Hand %d)" % hi)
			check(int(other_h.cursor_id) < 0 and (other_h.spots as Array).is_empty(), "der andere hat gerade keine")
			var step: int = g.setup_step
			var at: int = int(mine_h.cursor_id)
			press_on(int(other_h.device), &"right")
			press_on(int(other_h.device), &"accept")
			press_on(int(other_h.device), &"accept")
			eq(g.setup_step, step, "das Gerät des anderen setzt nicht für ihn")
			eq(int(scr.hand_state(hi).cursor_id), at, "und bewegt seinen Cursor nicht")
			eq(int(scr.hand_state(hi)._setup_vertex), -1, "und wählt keine Ecke für ihn")
			press_on(int(mine_h.device), &"accept")
			press_on(int(mine_h.device), &"accept")
			eq(g.setup_step, step + 1, "das eigene Gerät setzt")
		elif hi >= 0:
			press_on(int(scr.hands[hi].device), &"accept")
			press_on(int(scr.hands[hi].device), &"accept")
		await get_tree().process_frame
	eq(seen.size(), 2, "beide Menschen haben selbst gesetzt")
	await sofa_setup()
	eq(scr.mode, "play", "Partie läuft")
	for p in 2:
		var own_n := 0
		for v in g.buildings:
			if int(g.buildings[v].player) == p:
				own_n += 1
		eq(own_n, 2, "zwei Siedlungen für Platz %d" % p)
	await frames(3)
	# Jeder hat seinen eigenen Cursor und nur seine eigenen Plätze.
	for hi in 2:
		var h: Dictionary = scr.hand_state(hi)
		check(int(h.cursor_id) >= 0, "Hand %d hat einen Cursor" % hi)
		var foreign := false
		for sp in h.spots:
			if sp[0] == "vertex" and g.buildings.has(int(sp[1])) and int(g.buildings[int(sp[1])].player) != hi:
				foreign = true
			if sp[0] == "hex" and g.slots(hi, int(sp[1])) <= 0:
				foreign = true
		check(not foreign, "Hand %d rastet nur an eigenen Plätzen" % hi)
	# Bewegen: Jedes Gerät führt nur seinen Cursor.
	var a0 := [str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)]
	var b0 := [str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)]
	var moved := false
	for cmd in [&"right", &"down", &"left", &"up", &"down"]:
		press_on(0, cmd)
		var b1 := [str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)]
		moved = moved or b1 != b0
	check(moved, "der Controller bewegt seinen Cursor")
	eq([str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)], a0, "der Cursor der Tastatur bleibt stehen")
	moved = false
	b0 = [str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)]
	for cmd in [&"right", &"down", &"left", &"up", &"down"]:
		press(cmd)
		var a1 := [str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)]
		moved = moved or a1 != a0
	check(moved, "die Tastatur bewegt ihren Cursor")
	eq([str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)], b0, "der Cursor des Controllers bleibt stehen")
	# Beide Bauringe zugleich offen, jeder an seiner Siedlung.
	for p in 2:
		for r in Res.COUNT:
			g.players[p].res[r] = 12
	put(0, "vertex", own_of(0))
	press(&"accept")
	put(1, "vertex", own_of(1))
	press_on(0, &"accept")
	check(bool(scr.hand_state(0).ring_open) and bool(scr.hand_state(1).ring_open), "beide Bauringe sind zugleich offen")
	eq(int(scr.hand_state(0).ring_at), own_of(0), "Ring der Tastatur an ihrer Siedlung")
	eq(int(scr.hand_state(1).ring_at), own_of(1), "Ring des Controllers an seiner Siedlung")
	await frames(3)
	check(bool(scr.hand_state(0).ring_open) and bool(scr.hand_state(1).ring_open), "sie bleiben über Bilder hinweg offen")
	# Der Controller baut eine Stadt, der Ring der Tastatur bleibt unberührt.
	scr._use(1)
	scr.hud.ring_sel = 1
	press_on(0, &"accept")
	check(not bool(scr.hand_state(1).ring_open), "nach der Wahl schließt nur der Ring des Controllers")
	check(bool(scr.hand_state(0).ring_open), "der Ring der Tastatur bleibt offen")
	eq(g.sites.filter(func(st): return int(st.player) == 1 and str(st.kind) == "city").size(), 1, "Stadt für Platz 2 in Auftrag")
	eq(g.sites.filter(func(st): return int(st.player) == 0).size(), 0, "nichts für Platz 1")
	press(&"back")
	check(not bool(scr.hand_state(0).ring_open), "Esc schließt den Ring der Tastatur")
	check(not scr.is_paused(), "und öffnet keine Pause")
	# Beide bestellen gleichzeitig einen Weg.
	put(0, "edge", int(g.valid_spots(0, "road")[0]))
	put(1, "edge", int(g.valid_spots(1, "road")[0]))
	press(&"accept")
	press_on(0, &"accept")
	eq(g.sites.filter(func(st): return int(st.player) == 0 and str(st.kind) == "road").size(), 1, "Weg für Platz 1")
	eq(g.sites.filter(func(st): return int(st.player) == 1 and str(st.kind) == "road").size(), 1, "Weg für Platz 2")
	# Handel: zwei Tafeln zugleich, jede an ihrer festen Stelle; Knöpfe bewegen sich nie.
	press(&"lt")
	press_on(0, &"lt")
	check(bool(scr.hand_state(0).trade_open) and bool(scr.hand_state(1).trade_open), "beide Handelstafeln sind zugleich offen")
	scr._use(0)
	var t0: Rect2 = scr.hud.trade_panel()
	var ab0: Rect2 = scr.hud.ability_rect()
	scr._use(1)
	var t1: Rect2 = scr.hud.trade_panel()
	var ab1: Rect2 = scr.hud.ability_rect()
	check(not t0.intersects(t1), "die Handelstafeln überdecken sich nicht")
	check(not ab0.intersects(ab1) and not ab0.intersects(scr.hud.trade_rect()) and not ab1.intersects(scr.hud.trade_rect()), "je Mensch ein eigener Knopf für die Fähigkeit")
	for r in [t0, t1, ab0, ab1]:
		check(Rect2(Vector2.ZERO, scr.hud.size).encloses(r), "alles liegt im Bild (%s)" % str(r))
	for k in 4:
		check(not scr.hud.tile_rect(k).intersects(t0) and not scr.hud.tile_rect(k).intersects(t1), "die Tafeln der Spieler bleiben frei")
	# Der Controller tauscht 4 Holz gegen 1 Erz, während die Tafel der Tastatur offen bleibt.
	g.players[1].res[Res.WOOD] = 8
	var ore: int = g.players[1].res[Res.ORE]
	var wood0: int = g.players[0].res[Res.WOOD]
	scr._use(1)
	scr.hud.trade_give = Res.WOOD
	scr.hud.trade_get = Res.ORE
	scr.hud.trade_row = 1
	press_on(0, &"accept")
	eq(int(g.players[1].res[Res.ORE]), ore + 1, "der Controller hat getauscht")
	eq(int(g.players[0].res[Res.WOOD]), wood0, "der Vorrat der Tastatur bleibt")
	await frames(2)
	scr._use(0)
	eq(scr.hud.trade_panel(), t0, "Handelstafel der Tastatur steht fest")
	eq(scr.hud.ability_rect(), ab0, "Knopf der Tastatur steht fest")
	scr._use(1)
	eq(scr.hud.trade_panel(), t1, "Handelstafel des Controllers steht fest")
	eq(scr.hud.ability_rect(), ab1, "Knopf des Controllers steht fest")
	press(&"back")
	press_on(0, &"back")
	check(not bool(scr.hand_state(0).trade_open) and not bool(scr.hand_state(1).trade_open), "beide Tafeln wieder zu")
	check(not scr.is_paused(), "ohne Pause")
	# Maus: Sie gehört zur Tastatur und führt nur deren Cursor.
	scr._spots_dirty = true
	await frames(2)
	var target: Array = []
	for sp in scr.hand_state(0).spots:
		if sp[0] != scr.hand_state(0).cursor_kind or int(sp[1]) != int(scr.hand_state(0).cursor_id):
			target = sp
			break
	b0 = [str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)]
	InputRouter.pointer_moved.emit(scr.view.screen_pos(str(target[0]), int(target[1])))
	eq([str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)], [str(target[0]), int(target[1])], "die Maus setzt den Cursor der Tastatur")
	eq([str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)], b0, "der Cursor des Controllers bleibt")
	a0 = [str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)]
	InputRouter.pointer_moved.emit(scr.view.screen_pos("vertex", own_of(1)))
	eq([str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)], a0, "auf fremden Plätzen rastet die Maus nicht")
	# Fähigkeit: Y gilt dem eigenen Platz.
	g.px[0].charge = g.cooldown(0)
	g.px[1].charge = g.cooldown(1)
	press_on(0, &"y")
	check(int(g.px[1].charge) < g.cooldown(1) or g.ability_block(1) != "", "Y am Controller nutzt die Fähigkeit von Platz 2")
	eq(int(g.px[0].charge), g.cooldown(0), "die Ladung von Platz 1 bleibt")
	# Pause von jedem Gerät; sie schließt alles Offene.
	put(0, "vertex", own_of(0))
	press(&"accept")
	press_on(0, &"lt")
	press_on(0, &"start")
	check(scr.is_paused(), "Start am Controller öffnet die Pause")
	check(not bool(scr.hand_state(0).ring_open) and not bool(scr.hand_state(1).trade_open), "die Pause schließt Bauring und Handel aller")
	var t: int = g.tick
	await frames(20)
	eq(g.tick, t, "die Uhr steht")
	press(&"accept")
	check(not scr.is_paused(), "die Tastatur schließt die Pause")
	# Ein Gerät ohne Platz (zweiter Controller) bewegt nichts, öffnet aber die Pause.
	a0 = [str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)]
	b0 = [str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)]
	for cmd in [&"right", &"accept", &"y", &"lt", &"back"]:
		press_on(3, cmd)
	eq([str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)], a0, "fremdes Gerät: Cursor 1 bleibt")
	eq([str(scr.hand_state(1).cursor_kind), int(scr.hand_state(1).cursor_id)], b0, "fremdes Gerät: Cursor 2 bleibt")
	check(not scr.is_paused() and not bool(scr.hand_state(0).ring_open) and not bool(scr.hand_state(0).trade_open), "fremdes Gerät öffnet nichts")
	# Ende: Bei mehreren Menschen nennt die Tafel den Sieger beim Namen.
	g.players[1].res[Res.WOOD] = 0
	g.cfg["win_points"] = g.vp(1)
	for n in 600:
		if scr.mode == "over":
			break
		await get_tree().process_frame
	eq(scr.mode, "over", "Partie endet")
	check(g.winner >= 0, "es gibt einen Sieger")
	await frames(3)
	check(not bool(scr.hand_state(0).ring_open) and not bool(scr.hand_state(1).ring_open), "am Ende ist nichts mehr offen")
	press_on(0, &"accept")
	await frames(2)


## Zwei Menschen teilen sich die Tastatur: RT (Taste N) wechselt, wer sie führt; bei den Startplätzen führt, wer dran ist.
func test_sofa_shared() -> void:
	await open_sofa([KB, KB, 0])
	var g = scr.game
	eq(scr.hands.size(), 3, "drei Menschen, zwei davon an der Tastatur")
	check(not bool(scr.hands[0].idle) and bool(scr.hands[1].idle) and not bool(scr.hands[2].idle), "zuerst führt Platz 1 die Tastatur")
	await sofa_setup()
	for p in 3:
		var own_n := 0
		for v in g.buildings:
			if int(g.buildings[v].player) == p:
				own_n += 1
		eq(own_n, 2, "zwei Siedlungen für Platz %d (geteiltes Gerät)" % p)
	await frames(3)
	var a0 := int(scr.hand_state(0).cursor_id)
	var b0 := int(scr.hand_state(1).cursor_id)
	var a_kind := str(scr.hand_state(0).cursor_kind)
	var moved := false
	for cmd in [&"right", &"down", &"left", &"up", &"down"]:
		press(cmd)
		moved = moved or int(scr.hand_state(0).cursor_id) != a0 or str(scr.hand_state(0).cursor_kind) != a_kind
	check(moved, "die Tastatur bewegt den Cursor von Platz 1")
	eq(int(scr.hand_state(1).cursor_id), b0, "der von Platz 2 ruht")
	press(&"rt")
	check(bool(scr.hands[0].idle) and not bool(scr.hands[1].idle), "RT übergibt die Tastatur an Platz 2")
	a0 = int(scr.hand_state(0).cursor_id)
	a_kind = str(scr.hand_state(0).cursor_kind)
	for r in Res.COUNT:
		g.players[1].res[r] = 12
	put(1, "edge", int(g.valid_spots(1, "road")[0]))
	press(&"accept")
	eq(g.sites.filter(func(st): return int(st.player) == 1).size(), 1, "jetzt baut die Tastatur für Platz 2")
	eq(g.sites.filter(func(st): return int(st.player) == 0).size(), 0, "nicht für Platz 1")
	eq([str(scr.hand_state(0).cursor_kind), int(scr.hand_state(0).cursor_id)], [a_kind, a0], "der Cursor von Platz 1 bleibt, wo er war")
	press(&"rt")
	check(not bool(scr.hands[0].idle) and bool(scr.hands[1].idle), "RT gibt sie zurück")
	press_on(0, &"rt")
	check(not bool(scr.hands[2].idle), "RT am Controller eines Einzelnen ändert nichts")
	await frames(3)
