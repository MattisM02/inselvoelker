extends Node
## Aufbau NEU („Dorf“, Vorschau): Test am echten Bildschirm (d_screen.gd), ohne Fenster.
## Zeigen und schicken, Abrufen, Bauleiste mit Tasten und Maus, Bauplatz, Kamera, Pause, feste Flächen.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_screen_test.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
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


func press(cmd: StringName, device := KB) -> void:
	InputRouter.pressed.emit(device, cmd)


func click(pos: Vector2) -> void:
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = pos
	InputRouter.claim_pointer(&"")
	InputRouter.pointer_moved.emit(pos)
	if InputRouter._pointer_cmd != &"":
		press(InputRouter._pointer_cmd)
	InputRouter.mouse_active = false


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func open(seed_value := 7) -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"}], {"test": true}, seed_value)
	await frames(3)


## Kamera so stellen, dass die Bildmitte (Fadenkreuz) auf einen Ort zeigt.
func look_at(at: Vector2) -> void:
	scr.world.cam_at = at
	scr.world._place_camera(true)
	scr._mouse = false
	scr._aim()


func nearest(kind: String) -> Dictionary:
	var s: Vector2 = scr.game.players[0].start
	var best := {}
	var best_d := 1e9
	for nd in scr.game.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0:
			var d := s.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = nd
	return best


func free_spot(type: String) -> Vector2:
	var s: Vector2 = scr.game.players[0].start
	for ring in range(4, 20):
		for k in 16:
			var at := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if scr.game.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return Vector2(999, 999)


func bar_rects() -> Array:
	var out: Array = []
	for i in scr.hud.slots.size():
		out.append(scr.hud.bar_rect(i))
	return out


func _ready() -> void:
	ErrorGuard.install()
	await _run()
	print("dorf_screen_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(ErrorGuard.code(_fails == 0))


func _run() -> void:
	await open()
	var g: DGame = scr.game
	eq(g.players.size(), 1, "ein Dorf")
	eq(str(g.players[0].people), "waldlaeufer", "das gewählte Volk")
	check(scr.world.camera != null and scr.world.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Bodenkamera, perspektivisch")
	check(scr.world.cam_pitch >= 45.0 and scr.world.cam_pitch <= 60.0, "erhöhter, leicht schräger Blick über das Land (%.0f°)" % scr.world.cam_pitch)
	check(scr.world.cam_dist >= 50.0, "die Grundhöhe zeigt ein großes Stück Land (Abstand %.0f)" % scr.world.cam_dist)
	check(scr.get_node_or_null("BoardView") == null and not ("view" in scr), "kein Sechseckbrett")
	eq(scr.hud.layout_findings(), [] as Array[String], "feste Flächen: im Bild, ohne Überlappung")
	var rects := bar_rects()

	# Zeigen und schicken: Fadenkreuz auf den Baum, A schickt den nächsten freien Insulaner.
	var tree := nearest("tree")
	look_at(Vector2(tree.x, tree.z))
	eq(scr.hud.hover, {"tk": "n", "t": int(tree.id)}, "das Fadenkreuz zeigt auf den Baum")
	press(&"accept")
	eq(g.workers_at("n", int(tree.id)), 1, "A schickt einen Insulaner")
	press(&"accept")
	press(&"accept")
	eq(g.workers_at("n", int(tree.id)), 2, "höchstens zwei am Baum")
	press(&"x")
	eq(g.workers_at("n", int(tree.id)), 1, "X ruft einen ab")
	# Ins Leere zeigen: nichts passiert.
	look_at(g.players[0].start + Vector2(7.0, 0.0))
	if scr.hud.hover.is_empty():
		var idle := g.idle_count(0)
		press(&"accept")
		eq(g.idle_count(0), idle, "A ins Leere schickt niemanden")
	# Der fertige Dorfplatz ist kein Ziel.
	look_at(g.players[0].start)
	eq(scr.hud.hover, {}, "am Dorfplatz gibt es nichts zu schicken")

	# Bauleiste mit Tasten: Y öffnet, rechts wählt, A nimmt das Gebäude an den Zeiger, B legt es weg.
	press(&"y")
	eq(scr.hud.bar_sel, 0, "Y öffnet die Bauleiste")
	press(&"right")
	eq(scr.hud.bar_sel, 1, "rechts: nächster Platz")
	var cam_before: Vector2 = scr.world.cam_at
	scr._camera_input(0.1)
	eq(scr.world.cam_at, cam_before, "die Leiste hält die Kamera still")
	press(&"accept")
	eq(scr.hud.ghost, "lager", "Lager am Zeiger")
	eq(scr.hud.bar_sel, -1, "Leiste ruht wieder")
	press(&"back")
	eq(scr.hud.ghost, "", "B legt das Gebäude weg")
	check(scr.pause_menu == null, "B beim Bauen öffnet keine Pause")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")

	# Hütte setzen: wählen, Platz zeigen, drehen, A.
	press(&"y")
	press(&"accept")
	eq(scr.hud.ghost, "huette", "Hütte am Zeiger")
	var blocked: Vector2 = g.players[0].start
	look_at(blocked)
	check(not scr.hud.ghost_ok, "auf dem Dorfplatz geht es nicht")
	var count := g.buildings.size()
	press(&"accept")
	eq(g.buildings.size(), count, "dort wird nichts gebaut")
	eq(bar_rects(), rects, "abgelehnt: kein Platz der Leiste bewegt sich")
	var spot := free_spot("huette")
	look_at(spot)
	check(scr.hud.ghost_ok, "freier Platz")
	var yaw: float = scr.world.cam_yaw
	press(&"rb")
	eq(scr._ghost_rot, 1, "RB dreht das Gebäude")
	eq(scr.world.cam_yaw, yaw, "und nicht die Kamera")
	var wood := int(g.players[0].res[Res.WOOD])
	press(&"accept")
	eq(g.buildings.size(), count + 1, "Hütte gesetzt")
	var site: Dictionary = g.buildings[g.buildings.size() - 1]
	eq(int(site.rot), 1, "gedreht gebaut")
	check(Vector2(site.x, site.z).distance_to(spot) < 0.6, "am gezeigten Ort (frei, ohne Raster)")
	eq(int(g.players[0].res[Res.WOOD]), wood - 4, "bezahlt")
	press(&"back")
	press(&"back")
	if scr.pause_menu != null:
		scr.close_pause()
	eq(scr.hud.ghost, "", "Bauen beendet")
	# Baustelle: zeigen und noch jemanden schicken.
	look_at(Vector2(site.x, site.z))
	eq(scr.hud.hover, {"tk": "b", "t": int(site.id)}, "die Baustelle ist ein Ziel")
	var builders := g.workers_at("b", int(site.id))
	press(&"accept")
	eq(g.workers_at("b", int(site.id)), builders + 1, "zweiter Bauarbeiter")

	# Die Uhr läuft: Holz kommt an, die Hütte wird fertig.
	await frames(4)
	for k in 500:
		scr._process(0.1)
	check(bool(site.done), "Hütte fertig")
	check(int(g.players[0].res[Res.WOOD]) > wood - 4, "Holz kam ins Lager")
	check(g.beds(0) > 5, "mehr Schlafplätze")

	# Insulaner rufen: Platz in der Leiste; ohne Nahrung gesperrt (er bleibt, wo er ist).
	var last: int = scr.hud.slots.size() - 1
	eq(str(scr.hud.slots[last]), "insulaner", "letzter Platz: Insulaner")
	g.players[0].res = [9, 9, 0, 0, 0]
	check(scr.hud.slot_locked(last), "ohne Getreide und Wolle gesperrt")
	var pop := g.pop(0)
	click(scr.hud.bar_rect(last).get_center())
	eq(g.pop(0), pop, "gesperrt: kein Insulaner")
	g.players[0].res = [9, 9, 2, 2, 0]
	click(scr.hud.bar_rect(last).get_center())
	eq(g.pop(0), pop + 1, "Klick ruft einen Insulaner")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")

	# Maus: Klick auf einen Platz nimmt das Gebäude, Klick in die Welt setzt es.
	click(scr.hud.bar_rect(0).get_center())
	eq(scr.hud.ghost, "huette", "Klick wählt die Hütte")
	press(&"back")
	check(scr.hud.covers(scr.hud.STOCK.get_center()), "die Vorratstafel verdeckt die Welt")

	# Kamera: schwenken, drehen, zoomen – und nie aus der Lichtung hinaus.
	scr.world.cam_at = Vector2.ZERO
	scr.world.pan(Vector2(0, 5))
	check(scr.world.cam_at.length() > 4.9, "Schwenk nach vorn")
	scr.world.pan(Vector2(900, 0))
	check(scr.world.cam_at.length() <= g.play_r, "die Kamera bleibt in der Lichtung")
	var yaw2: float = scr.world.cam_yaw
	press(&"rb")
	check(absf(scr.world.cam_yaw - yaw2 - PI * 0.25) < 0.001, "RB dreht die Kamera um ein Achtel")
	var dist: float = scr.world.cam_dist
	scr._on_wheel(1, Vector2.ZERO)
	check(scr.world.cam_dist < dist, "Rad zoomt heran")
	for k in 80:
		scr._on_wheel(1, Vector2.ZERO)
	eq(scr.world.cam_dist, scr.world.DIST_MIN, "heran bis zur Nahsicht, nicht weiter")
	for k in 80:
		scr._on_wheel(-1, Vector2.ZERO)
	eq(scr.world.cam_dist, scr.world.DIST_MAX, "hinaus bis zur Übersicht, nicht weiter")
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(0, -4000), Vector2.ZERO)
	eq(scr.world.cam_pitch, scr.world.PITCH_MIN, "Neigung nach unten begrenzt: der Blick bleibt erhöht")
	check(scr.world.PITCH_MIN >= 35.0, "nie flach am Boden (Mattis 24.12.: Kamera höher)")
	scr._on_drag(MOUSE_BUTTON_RIGHT, Vector2(0, 4000), Vector2.ZERO)
	eq(scr.world.cam_pitch, scr.world.PITCH_MAX, "Neigung nach oben begrenzt")
	check(scr.world.PITCH_MAX <= 72.0, "nie die senkrechte Draufsicht des Bretts")
	await frames(3)
	check(scr.world.camera.position.y > g.height(scr.world.camera.position.x, scr.world.camera.position.z), "Kamera über dem Boden")

	# Pause: hält die Uhr an; Start öffnet, Weiter schließt.
	press(&"start")
	check(scr.pause_menu != null, "Start öffnet die Pause")
	var tick := g.tick
	for k in 20:
		scr._process(0.1)
	eq(g.tick, tick, "die Uhr steht")
	scr.close_pause()
	for k in 5:
		scr._process(0.1)
	check(g.tick > tick, "die Uhr läuft wieder")
	# Esc ohne etwas Offenes: Pause.
	InputRouter.last_key = KEY_ESCAPE
	press(&"back")
	check(scr.pause_menu != null, "Esc öffnet die Pause")
	scr.close_pause()
	InputRouter.last_key = KEY_NONE

	# Controller: zeigt mit dem Fadenkreuz, die Tastenbilder wechseln.
	press(&"y", 0)
	eq(scr.hud.device_kind, "pad", "Controller erkannt")
	check(scr.hud.bar_sel == 0, "Y am Controller öffnet die Leiste")
	press(&"back", 0)
	eq(scr.hud.bar_sel, -1, "B schließt sie")
	await frames(2)
	check(scr.hud.reticle, "Fadenkreuz in der Bildmitte")
	_animations()
	scr.queue_free()
	scr = null
	await frames(2)
	await _menu()


## Jede Arbeit hat ihre eigene Bewegung und ihr Werkzeug; die Welt lebt (Wind, Vögel), und „Bewegung reduzieren“
## beruhigt sie.
func _animations() -> void:
	var DMesh = load("res://scripts/dorf/d_mesh.gd")
	var w = scr.world
	var g: DGame = scr.game
	var want := {"tree": DMesh.MODE_CHOP, "rock": DMesh.MODE_MINE, "clay": DMesh.MODE_DIG, "grain": DMesh.MODE_REAP, "schaf": DMesh.MODE_SHEAR}
	var seen := {}
	for kind in want:
		var nd := nearest(kind)
		var isl := {"st": "work", "task": "gather", "tk": "n", "t": int(nd.id), "n": 0}
		eq(w.mode_of(isl, false), want[kind], "eigene Bewegung an %s" % kind)
		seen[want[kind]] = true
		check(w.TOOL_OF.has(int(want[kind])), "Werkzeug an %s" % kind)
	eq(seen.size(), 5, "fünf verschiedene Arbeiten")
	eq(w.mode_of({"st": "work", "task": "build", "tk": "b", "t": 0, "n": 0}, false), DMesh.MODE_HAMMER, "am Bau wird gehämmert")
	eq(w.mode_of({"st": "go", "task": "gather", "tk": "n", "t": 0, "n": 3}, true), DMesh.MODE_CARRY, "mit Last: tragen")
	eq(w.mode_of({"st": "go", "task": "gather", "tk": "n", "t": 0, "n": 0}, true), DMesh.MODE_WALK, "ohne Last: gehen")
	eq(w.mode_of({"st": "", "task": "idle", "tk": "", "t": -1, "n": 0}, false), DMesh.MODE_IDLE, "frei: warten")
	eq(w.TOOLS.size(), 6, "sechs Werkzeuge")
	for k in w.TOOLS.size():
		check(DMesh.tool(w.TOOLS[k]).get_faces().size() > 0, "Werkzeug %s hat eine Gestalt" % w.TOOLS[k])

	# Im Spiel: Holzfäller am Baum hält die Axt, der Baum zittert.
	var tree := nearest("tree")
	check(g.cmd(scr.me, "send", ["n", int(tree.id)]), "Insulaner zum Baum geschickt")
	var chopping := false
	for k in 600:
		w.remember()
		g.step()
		for isl in g.islanders:
			if str(isl.st) == "work" and str(isl.tk) == "n" and int(isl.t) == int(tree.id):
				chopping = true
		if chopping:
			break
	check(chopping, "er arbeitet am Baum")
	w.reduced = false
	w.update(1.0, 0.05, true)
	check(w.modes.values().has(DMesh.MODE_CHOP), "die Ansicht zeigt die Axt-Bewegung")
	eq(w._tools[0].visible_instance_count, 1, "eine Axt ist zu sehen")
	check(w._shaken.has(int(tree.id)), "der Baum zittert unter der Axt")
	eq(w._birds.visible_instance_count, w.BIRDS, "Vögel kreisen")
	eq(float(w._sway_tree.get_shader_parameter("amp")), 1.0, "Bäume wiegen sich")
	w.reduced = true
	w.update(1.0, 0.05, true)
	check(w._shaken.is_empty(), "Bewegung reduzieren: der Baum steht still")
	eq(w._birds.visible_instance_count, 0, "Bewegung reduzieren: keine Vögel")
	eq(float(w._sway_tree.get_shader_parameter("amp")), 0.0, "Bewegung reduzieren: kein Wind")
	w.reduced = false


## Hauptmenü: „Aufbau (Vorschau)“ gibt es nur mit --dev; der Eintrag startet das Dorf, die Pause führt zurück.
func _menu() -> void:
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	MainMenu.force_dev = false
	MainMenu.force_release = true
	check(not MainMenu.items().any(func(it): return it.id == "aufbau"), "ohne --dev kein Eintrag „Aufbau“")
	MainMenu.force_release = false
	MainMenu.force_dev = true
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 4242
	main.settings_path = ""
	main.saves_dir = "user://dorf_screen_test_saves"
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
	var game_screen = main.get("_game")
	if check(game_screen is DScreen, "der Eintrag startet das Dorf (Bodenansicht), nicht das Brett"):
		eq(game_screen.game.players.size(), 1, "ein Dorf")
		check(game_screen.game.seed_value == 4242, "Startwert übernommen")
		await frames(5)
		check(game_screen.game.tick > 0, "die Uhr läuft")
		press(&"start")
		check(game_screen.pause_menu != null, "Pause im Dorf")
		game_screen.pause_menu.quit_confirmed.emit()
		for i in 300:
			if main.screen() == "menu":
				break
			await get_tree().process_frame
		eq(main.screen(), "menu", "zurück im Hauptmenü")
	MainMenu.force_dev = false
	main.queue_free()
	await frames(3)
