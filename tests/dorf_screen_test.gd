extends Node
## Aufbau NEU („Dorf“, Vorschau): Test am echten Bildschirm (d_screen.gd), ohne Fenster.
## Zeigen und schicken, Abrufen, Bauleiste mit Tasten und Maus, Bauplatz, Kamera, Pause, feste Flächen.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_screen_test.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const BiMesh = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const DHud = preload("res://scripts/dorf/d_hud.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KB := -1
const NetChat = preload("res://scripts/net/net_chat.gd")


## Stellvertreter des Hosts für den Chat-Test.
class ChatHost:
	extends RefCounted
	signal remote_chat(gid: int, seat: int, text: String)
	var out: Array = []

	func broadcast(msg: Dictionary) -> void:
		out.append(msg)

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


## staged: mit Rathaus-Stufen wie geliefert. Sonst ohne: Die übrigen Prüfungen bauen Kaserne, Schmiede, Mauern … gleich.
func open(seed_value := 7, staged := false) -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"}], {"test": true}, seed_value)
	if not staged:
		_unstage()
	await frames(3)


## Rathaus-Stufen aus: Die meisten Prüfungen bauen Kaserne, Schmiede, Wahrzeichen … gleich zu Beginn.
func _unstage() -> void:
	for t in scr.game.cfg.buildings:
		(scr.game.cfg.buildings[t] as Dictionary).erase("stufe")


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
	# Einzelne Prüfungen: -- --only=_pick_cards,_wall_corner_card
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	if only.is_empty():
		await _run()
	for t in only:
		await call(t)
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
	check(scr.ton != null and int(scr.ton.gemeldet.get("befehl_bestaetigt", 0)) >= 1, "Ton-Bus hört den Befehl")
	check(scr.world.figur.is_connected(scr.ton.melde_figur), "Arbeitsbewegungen gehen an den Ton-Bus")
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
	# Das Rathaus ist ein Ziel zum Anwählen (Mattis 26.12.2026), hingeschickt wird niemand.
	look_at(g.players[0].start)
	var hall0: Dictionary = g.buildings.filter(func(b): return str(b.type) == "dorfplatz")[0]
	eq(scr.hud.hover, {"tk": "b", "t": int(hall0.id)}, "das Fadenkreuz zeigt aufs Rathaus")
	var idle0 := g.idle_count(0)
	press(&"accept")
	eq(scr.hud.sel, int(hall0.id), "A wählt das Rathaus")
	eq(g.idle_count(0), idle0, "am Rathaus gibt es nichts zu schicken")
	scr._deselect()

	# Bauleiste mit Tasten: Y öffnet (vorn: Bauen), A öffnet das Bau-Panel, rechts wählt, A nimmt das Gebäude an den
	# Zeiger, B legt es weg und führt zurück ins Panel.
	press(&"y")
	eq(scr.hud.bar_sel, 0, "Y öffnet die Bauleiste")
	eq(str(scr.hud.slots[0]), "bauen", "vorn: Bauen")
	press(&"right")
	eq(scr.hud.bar_sel, 1, "rechts: nächster Platz")
	press(&"left")
	press(&"accept")
	check(scr.hud.bm_open, "A auf Bauen öffnet das Bau-Panel")
	eq(scr.hud.bm_sel, 0, "die Wahl steht vorn im Panel")
	eq(scr.hud.bm_kind(0), "huette", "vorn: die Hütte")
	eq(scr.hud.bm_tip, -1, "Tooltip erst nach kurzer Ruhe")
	await get_tree().create_timer(DHud.BM_TIP_DELAY + 0.2).timeout
	eq(scr.hud.bm_tip, 0, "Controller: Tooltip zur Wahl")
	eq(scr.hud.bm_info_type(), scr.hud.bm_kind(0), "die Infozeile erklärt die Wahl (kein Tooltip darüber)")
	check(not scr.hud.has_method("bm_tip_rect"), "kein schwebender Tooltip über dem Bau-Panel")
	var panel: Rect2 = scr.hud.bm_panel()
	press(&"right")
	eq(scr.hud.bm_sel, 1, "rechts: nächstes Gebäude")
	var cam_before: Vector2 = scr.world.cam_at
	scr._camera_input(0.1)
	eq(scr.world.cam_at, cam_before, "das Panel hält die Kamera still")
	press(&"accept")
	eq(scr.hud.ghost, "lager", "Lager am Zeiger")
	check(not scr.hud.bm_open, "das Panel schließt und gibt den Blick frei")
	eq(scr.hud.bar_sel, -1, "Leiste ruht wieder")
	press(&"back")
	eq(scr.hud.ghost, "", "B legt das Gebäude weg")
	check(scr.hud.bm_open, "und führt zurück ins Panel")
	eq(scr.hud.bm_kind(scr.hud.bm_sel), "lager", "die Wahl steht beim Lager")
	eq(scr.hud.bm_panel(), panel, "das Panel steht, wo es stand")
	press(&"back")
	check(not scr.hud.bm_open, "B schließt das Panel")
	eq(scr.hud.bar_sel, 0, "die Wahl steht wieder auf Bauen")
	press(&"back")
	eq(scr.hud.bar_sel, -1, "B legt die Leiste weg")
	check(scr.pause_menu == null, "B beim Bauen öffnet keine Pause")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")

	# Hütte setzen: wählen, Platz zeigen, drehen, A.
	press(&"y")
	press(&"accept")
	press(&"left")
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
	eq(int(g.players[0].res[Res.WOOD]), wood - int(g.cfg.buildings.huette.cost.wood), "bezahlt")
	press(&"back")
	press(&"back")
	press(&"back")
	if scr.pause_menu != null:
		scr.close_pause()
	eq(scr.hud.ghost, "", "Bauen beendet")
	check(not scr.hud.bm_open, "Panel zu")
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
	var last: int = scr.hud.slots.find("insulaner")
	eq(scr.hud.slots, ["bauen", "insulaner", "waechter", "banner", "handel", "schmuck"], "Leiste: Bauen, Insulaner, Wächter, Banner, Handel, Schmuck")
	var rows: Array = []
	for kind in DHud.BM_KINDS:
		rows.append(g.cfg.build_menu[kind])
	eq(scr.hud.menu, rows, "Bau-Panel: zivil, Arbeit, Militär, Befestigung, Wahrzeichen")
	check((scr.hud.menu[DHud.BM_KINDS.find("befestigung")] as Array).has("steinmauer") and (scr.hud.menu[DHud.BM_KINDS.find("befestigung")] as Array).has("palisadentor"), "Mauern und Tore in der Befestigung")
	g.players[0].res = [9, 9, 0, 0, 0]
	check(scr.hud.slot_locked(last), "ohne Getreide und Wolle gesperrt")
	var pop := g.pop(0)
	click(scr.hud.bar_rect(last).get_center())
	eq(g.pop(0), pop, "gesperrt: kein Insulaner")
	g.players[0].res = [9, 9, 2, 2, 0]
	click(scr.hud.bar_rect(last).get_center())
	eq(g.pop(0), pop + 1, "Klick ruft einen Insulaner")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")

	# Maus: Klick auf Bauen öffnet das Panel, Klick auf einen Platz nimmt das Gebäude, Klick in die Welt setzt es.
	click(scr.hud.bar_rect(0).get_center())
	check(scr.hud.bm_open, "Klick auf Bauen öffnet das Panel")
	eq(scr.hud.bm_sel, -1, "mit der Maus steht keine Tastenwahl")
	check(scr.hud.covers(scr.hud.bm_panel().get_center()), "das Panel verdeckt die Welt")
	# Überfahren mit der Maus: nach kurzer Ruhe der Tooltip, Knöpfe bleiben stehen.
	var r1: Rect2 = scr.hud.bm_rect(1)
	InputRouter.mouse_active = true
	InputRouter.pointer_moved.emit(r1.get_center())
	InputRouter.mouse_active = false
	await get_tree().create_timer(DHud.BM_TIP_DELAY + 0.2).timeout
	eq(scr.hud.bm_tip, 1, "Maus: Tooltip beim Überfahren")
	eq(scr.hud.bm_rect(1), r1, "der Platz bleibt, wo er ist")
	click(scr.hud.bm_rect(0).get_center())
	eq(scr.hud.ghost, "huette", "Klick wählt die Hütte")
	check(not scr.hud.bm_open, "das Panel schließt")
	press(&"back")
	press(&"back")
	check(not scr.hud.bm_open, "Zurück: Panel wieder zu")
	# Zu teuer: gesperrt, der Klick nimmt nichts.
	var keep: Array = (g.players[0].res as Array).duplicate()
	g.players[0].res = [0, 0, 0, 0, 0]
	click(scr.hud.bar_rect(0).get_center())
	check(scr.hud.bm_locked(0), "ohne Holz ist die Hütte gesperrt")
	click(scr.hud.bm_rect(0).get_center())
	eq(scr.hud.ghost, "", "gesperrt: nichts am Zeiger")
	eq(scr.hud.bm_panel(), panel, "abgelehnt: das Panel bleibt, wo es ist")
	g.players[0].res = keep
	click(scr.hud.bar_rect(0).get_center())
	check(not scr.hud.bm_open, "zweiter Klick auf Bauen schließt das Panel")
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
	# „Regeln kurz“: Tafel mit den Kosten aus dorf.json, Text im Rahmen.
	scr.pause_menu.show_rules()
	await frames(3)
	eq(load("res://tools/text_fit.gd").check(scr.pause_menu), [] as Array[String], "Regeltafel: Text im Rahmen")
	var shown: Array = scr.pause_menu.find_children("*", "Label", true, false).map(func(l): return l.text)
	for n in g.islander_cost() + g.cost_of("huette"):
		check(int(n) == 0 or shown.has(str(n)), "Regeltafel nennt den Preis %d" % n)
	scr.pause_menu.show_main()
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
	await _military()
	await _profile()
	await _units()
	await _marquee()
	await _sheep_target()
	await _sheep_touch()
	await _idle_button()
	await _wall_drag()
	await _raid_alarm()
	await _ghost_over_fog()
	await _stones_under_paths()
	await _trail_doors()
	await _double_tap_stays()
	await _wall_icons()
	await _tap_feel()
	await _hall_menu()
	await _ausbau_models()
	await _quiet_hud()
	await _quiet_aim()
	await _trails_spread()
	await _pick_cards()
	await _wall_corner_card()
	await _steuerung()
	await _chat_view()
	await _plate_menu()
	await _way_night()
	await _farm_animals()
	await _biome_mix()
	await _trail_around_decor()
	await _wallpiece_ghost()
	await _pause_button()
	await _building_info()
	await _build_tabs()
	await _decor_tabs()
	await _map_twice()
	await _presence_card()
	await _right_drop()
	await _walls()
	await _living_world()
	await _decor()
	await _click_close()
	await _sea_sound()
	await _music()
	await _neighbours()
	await _sofa()
	await _touch_play()
	await _pad_play()
	await _won_play()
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
	eq(seen.size(), 5, "fünf verschiedene Arbeiten")
	eq(w.mode_of({"st": "work", "task": "build", "tk": "b", "t": 0, "n": 0}, false), DMesh.MODE_HAMMER, "am Bau wird gehämmert")
	eq(w.mode_of({"st": "go", "task": "gather", "tk": "n", "t": 0, "n": 3}, true), DMesh.MODE_CARRY, "mit Last: tragen")
	eq(w.mode_of({"st": "go", "task": "gather", "tk": "n", "t": 0, "n": 0}, true), DMesh.MODE_WALK, "ohne Last: gehen")
	eq(w.mode_of({"st": "", "task": "idle", "tk": "", "t": -1, "n": 0}, false), DMesh.MODE_IDLE, "frei: warten")
	# Die Nummern der Tätigkeiten stimmen mit der Figuren-Bibliothek überein (dort steckt das Werkzeug im Mesh).
	var Posen = load("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
	eq([DMesh.MODE_CHOP, DMesh.MODE_CARRY, DMesh.MODE_MINE, DMesh.MODE_DIG, DMesh.MODE_REAP, DMesh.MODE_SHEAR, DMesh.MODE_HAMMER,
		DMesh.MODE_GUARD, DMesh.MODE_MARCH, DMesh.MODE_DRILL].map(func(m): return int(m)),
		[Posen.AXT, Posen.TRAGEN, Posen.HACKE, Posen.SPATEN, Posen.SICHEL, Posen.SCHERE, Posen.HAMMER, Posen.WACHE, Posen.MARSCH, Posen.UEBEN],
		"Tätigkeiten passen zur Figuren-Bibliothek")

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
	# Knappe Bäume (node_scale): voll aufgefüllt, damit er sichtbar „voll“ steht und zittert.
	tree.left = int(g.cfg.nodes.tree.amount)
	w.reduced = false
	w.update(1.0, 0.05, true)
	check(w.modes.values().has(DMesh.MODE_CHOP), "die Ansicht zeigt die Axt-Bewegung")
	var FigPosen = load("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
	check(w._fig.values().any(func(f): return int(f.nr) == FigPosen.AXT), "die Figur aus der Bibliothek holzt (die Axt steckt im Mesh)")
	check(w._bodies[0].visible_instance_count >= 1, "Insulaner sind zu sehen")
	check(w._shaken.has(int(tree.id)), "der Baum zittert unter der Axt")
	var flock := 0
	for kind in w.BIRD_FLOCKS:
		flock += int(w.BIRD_FLOCKS[kind])
	eq(w.bird_count(), flock, "Vögel kreisen")
	check(w.BIRD_FLOCKS.size() >= 3, "mehrere Vogelarten")
	for kind in w._birds:
		var bm: MultiMesh = w._birds[kind]
		# Im GLES3-Pfad (Web) wird die Vertexfarbe mit der Instanzfarbe malgenommen: ohne sie wären die Vögel schwarz.
		check(bm.use_colors, "%s: mit Instanzfarbe (im Web nicht schwarz)" % kind)
	var p0: Vector3 = w.bird_at(w._bird_paths[0], 1.0)
	check(p0.distance_to(w.bird_at(w._bird_paths[0], 1.0)) < 0.0001, "Flugbahn fest (gleiche Zeit, gleicher Ort)")
	check(p0.distance_to(w.bird_at(w._bird_paths[0], 3.0)) > 0.1, "die Vögel fliegen weiter")
	# Tiere je Landschaft: am Teich Wasservögel, in der Lehmgrube Arten aus der Bibliothek.
	var arten := {}
	for id in w.leben.ids():
		arten[str(w.leben.art_von(id))] = true
	if w.game.patches.any(func(pt): return str(pt.kind) == "teich"):
		check(arten.has("ente") or arten.has("gans"), "am Teich schwimmen Enten oder Gänse")
	if w.game.patches.any(func(pt): return str(pt.kind) == "lehm"):
		check(arten.has("kaninchen") or arten.has("wiesel") or arten.has("igel"), "in der Lehmgrube leben Tiere")
	# Die scherbaren Schafe sind Tiere der Bibliothek (Schaf, Heidschnucke, Widder, Lamm), je Quelle genau eins.
	var sheep_n := 0
	for id in w.leben.ids():
		if str(w.leben.art_von(id)) in w.SHEEP_KEYS:
			sheep_n += 1
	eq(sheep_n, w._sheep.size(), "je Schaf-Quelle ein lebendes Schaf, keine zweite Herde")
	if not w._sheep.is_empty():
		var sid: int = w._sheep[0]
		var nd: Dictionary = w.game.nodes[sid]
		eq(str(w.leben.art_von(int(w._sheep_life[sid]))), w.sheep_key(nd), "Art nach der Variante der Quelle")
		check(w.leben.ort(int(w._sheep_life[sid])).distance_to(Vector3(nd.x, w.leben.ort(int(w._sheep_life[sid])).y, nd.z)) < 2.0, "das Schaf steht an seiner Quelle")
		var keys := {}
		for s in w._sheep:
			keys[w.sheep_key(w.game.nodes[s])] = true
		check(w._sheep.size() < 6 or keys.size() >= 2, "verschiedene Schafe auf der Heide (%s)" % str(keys.keys()))
		var left := int(nd.left)
		nd.left = 0
		w._refresh_nodes()
		check(not w._sheep_life.has(sid), "geschoren: das Schaf der Biom-Bibliothek steht dort")
		nd.left = left
		w._refresh_nodes()
		check(w._sheep_life.has(sid), "mit Wolle wieder lebendig")
	var BiMesh = load("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
	var BiProps = load("res://scripts/aufbau/inhalt/biome/bi_props.gd")
	eq(BiMesh.wind(), 1.0, "Bäume wiegen sich")
	# Beiwerk je Landschaft aus der Dekor-Bibliothek, passend zur Landschaft, abseits der Dorfplätze.
	var Dekor = load("res://scripts/aufbau/inhalt/dekor/dekor.gd")
	check(w.props.size() >= 8, "Beiwerk in der Landschaft (%d)" % w.props.size())
	var prop_types := {}
	var fits := true
	for p in w.props:
		prop_types[p.typ] = true
		if not str(p.typ) in Dekor.fuer_biom(w.game.biome_at(p.at.x, p.at.y)):
			fits = false
		for pl in w.game.players:
			if p.at.distance_to(pl.start) < 14.0:
				fits = false
	check(fits, "jedes Teil passt zu seiner Landschaft und steht abseits der Dörfer")
	check(["hackklotz", "schubkarre", "bienenstand", "steinmann", "futterraufe", "kuerbisbeet"].any(func(t): return prop_types.has(t)),
		"die neuen Teile kommen vor (%s)" % str(prop_types.keys()))
	var fern_mesh: Mesh = BiProps.fern("tree", 0)
	check(w.find_children("*", "MultiMeshInstance3D", true, false).any(func(n): return (n as MultiMeshInstance3D).multimesh.mesh == fern_mesh),
		"Kulissenwald in der schlichten Fernform (Leistung)")
	w.reduced = true
	w.update(1.0, 0.05, true)
	check(w._shaken.is_empty(), "Bewegung reduzieren: der Baum steht still")
	eq(w.bird_count(), 0, "Bewegung reduzieren: keine Vögel")
	eq(BiMesh.wind(), 0.0, "Bewegung reduzieren: kein Wind")
	# Abbau-Stufen aus der Biom-Bibliothek: voll, ab der Hälfte halb (der Baum liegt), am Ende leer (Stumpf).
	tree.left = int(g.cfg.nodes.tree.amount)
	w.sync()
	eq(w.node_stage(tree), BiProps.VOLL, "frischer Baum: voll")
	eq(int(w._stage[int(tree.id)]), BiProps.VOLL, "so wird er gezeigt")
	tree.left = int(g.cfg.nodes.tree.amount) / 2
	eq(w.node_stage(tree), BiProps.HALB, "halb abgebaut: Stamm liegt am Stumpf")
	w.sync()
	eq(int(w._stage[int(tree.id)]), BiProps.HALB, "die Ansicht folgt")
	tree.left = 0
	w.sync()
	eq(int(w._stage[int(tree.id)]), BiProps.LEER, "leer: nur der Stumpf")
	var slot: String = w._node_slot[int(tree.id)]
	eq((w._node_mm[slot] as Array).size(), BiProps.STUFEN, "je Stufe ein eigenes Modell")
	# Leere Stufen-Gruppen ruhen (kein Zeichenaufruf); belegte sind sichtbar.
	var ruhend := 0
	for key in w._node_mm:
		for mm in w._node_mm[key]:
			var frei: bool = (w._node_used[mm] as Dictionary).is_empty()
			ruhend += int(frei)
			if (mm.get_meta("node") as Node3D).visible == frei:
				check(false, "Gruppe %s: sichtbar genau dann, wenn belegt" % key)
			# Gezeichnet werden genau die belegten Plätze, jede Quelle auf ihrem.
			var row: Array = w._node_row[mm]
			var falsch := int(row.size() != (w._node_used[mm] as Dictionary).size()) + int(mm.visible_instance_count != row.size())
			for k in row.size():
				var nd: Dictionary = g.nodes[int(row[k][0])]
				var at: Vector3 = (row[k][1] as Transform3D).origin
				falsch += int(int(w._node_used[mm][row[k][0]]) != k or Vector2(at.x, at.z).distance_to(Vector2(nd.x, nd.z)) > 0.01)
			if falsch > 0:
				check(false, "Gruppe %s: %d Plätze passen nicht" % [key, falsch])
	check(ruhend > 0, "leere Stufen ruhen (%d Gruppen)" % ruhend)
	check((w._node_mm[slot][BiProps.LEER].get_meta("node") as Node3D).visible, "der Stumpf ist zu sehen")
	for kind in ["tree", "rock", "clay", "grain", "schaf"]:
		check(BiProps.mesh(kind, BiProps.VOLL, w.node_variant(nearest(kind))) != null, "%s kommt aus der Biom-Bibliothek" % kind)
	w.reduced = false


## Militär in der Oberfläche: Wächter und Banner sind gesperrt, bis Kaserne, Waffe und Wächter da sind. Die Plätze
## der Leiste bleiben dabei, wo sie sind.
func _military() -> void:
	var DMesh = load("res://scripts/dorf/d_mesh.gd")
	var g: DGame = scr.game
	var hud = scr.hud
	var rects := bar_rects()
	var i_guard: int = hud.slots.find("waechter")
	var i_flag: int = hud.slots.find("banner")
	check(hud.bm_index("schmiede") >= 0 and hud.bm_index("kaserne") >= 0, "Schmiede und Kaserne im Bau-Panel")
	eq(DHud.bm_row(hud.bm_index("schmiede")), DHud.BM_KINDS.find("militaer"), "im Reiter Militär")
	check(hud.slot_locked(i_guard), "ohne Kaserne gesperrt")
	check(not hud.slot_locked(i_flag), "das Banner geht schon mit dem Anführer")
	check(hud.layout_findings().is_empty(), "Flächen sauber: %s" % str(hud.layout_findings()))
	check(hud.covers(hud.WEHR.get_center()), "Tafel für Waffen und Wächter")
	for i in hud.slots.size():
		check(hud.bar_rect(i).size.x >= 44.0 and hud.bar_rect(i).position.x >= 0.0, "Platz %d im Bild" % i)
	# Kaserne sofort fertig stellen (die Bauzeit prüft dorf_tests).
	g.players[0].res = [40, 40, 40, 40, 40]
	var at := free_spot("kaserne")
	check(g.cmd(0, "build", ["kaserne", at.x, at.y, 0]), "Kaserne gesetzt")
	var b: Dictionary = g.buildings[g.buildings.size() - 1]
	for k in 900:
		scr.world.remember()
		g.step()
		if bool(b.done):
			break
	check(bool(b.done), "Kaserne fertig")
	for isl in g.islanders:
		if str(isl.task) != "idle":
			g.cmd(0, "recall", [str(isl.tk), int(isl.t)])
	for k in 300:
		g.step()
	check(hud.slot_locked(i_guard), "ohne Waffe gesperrt")
	var before := g.guards(0).size()
	click(hud.bar_rect(i_guard).get_center())
	eq(g.islanders.filter(func(i): return str(i.task) == "drill").size(), 0, "gesperrt: niemand rückt ein")
	g.players[0].arms = 1
	check(not hud.slot_locked(i_guard), "mit Waffe frei")
	click(hud.bar_rect(i_guard).get_center())
	eq(g.arms(0), 0, "Klick gibt die Waffe aus")
	for k in 600:
		scr.world.remember()
		g.step()
		if g.guards(0).size() > before:
			break
	eq(g.guards(0).size(), before + 1, "ein Wächter")
	scr.world.update(1.0, 0.05, true)
	check(scr.world.modes.values().has(DMesh.MODE_GUARD) or scr.world.modes.values().has(DMesh.MODE_MARCH), "Wächter hat eigene Haltung")
	eq(scr.world._gear[0].visible_instance_count, 1, "Speer und Schild sind zu sehen")
	# Banner: Platz wählen, in die Welt klicken, die Wächter ziehen los.
	check(not hud.slot_locked(i_flag), "Banner frei, sobald es Wächter gibt")
	click(hud.bar_rect(i_flag).get_center())
	eq(hud.ghost, "banner", "Banner am Zeiger")
	var spot: Vector2 = g.players[0].start + Vector2(-8, -7)
	look_at(spot)
	await frames(2)
	click(scr.world.screen_of(spot))
	check(bool(g.players[0].rally), "Banner gesetzt")
	check(Vector2(g.players[0].rx, g.players[0].rz).distance_to(spot) < 2.5, "dort, wo geklickt wurde")
	eq(hud.ghost, "", "Zeiger wieder frei")
	scr.world.update(1.0, 0.05, true)
	check(scr.world._banners[0].visible, "Banner steht in der Welt")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")
	await _troop_looks()


## Neue Truppen tragen ihre eigene Figur aus der Bibliothek, nicht das Wächter-Mesh; der Bogenschütze schießt
## einen fliegenden Pfeil, der Späher bläst im Kampf das Horn.
func _troop_looks() -> void:
	var DMesh = load("res://scripts/dorf/d_mesh.gd")
	var P = load("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
	var g: DGame = scr.game
	var w = scr.world
	var seen := {}
	var added: Array = []
	for kind in ["bogenschuetze", "speertraeger", "spaeher"]:
		var tm: MultiMesh = w._troops[0][kind]
		check(tm.mesh != (w._gear[0] as MultiMesh).mesh, "%s: eigene Figur statt Wächter" % kind)
		check(not seen.has(tm.mesh), "%s: anders als die übrigen Truppen" % kind)
		seen[tm.mesh] = true
		var isl: Dictionary = g._add_islander(0, g._hall(0))
		isl.task = "guard"
		isl.kind = kind
		isl.hp = g.max_hp(isl)
		isl.x = float(g.players[0].start.x) + 4.0 + added.size() * 1.5
		isl.z = float(g.players[0].start.y) + 6.0
		added.append(isl)
	w.remember()
	w.update(1.0, 0.05, true)
	for kind in ["bogenschuetze", "speertraeger", "spaeher"]:
		eq((w._troops[0][kind] as MultiMesh).visible_instance_count, 1, "%s steht in der Welt" % kind)
	eq(int(w._fig[int(added[1].id)].nr), P.WACHE, "Speerträger hält Wache")
	check(int(w._fig[int(added[2].id)].nr) in [P.UMSEHEN, P.SPAEHEN, P.WARTEN], "Späher sieht sich um")
	eq(w.troop_pose("bogenschuetze", DMesh.MODE_GUARD, true), P.BOGEN, "Bogenschütze schießt im Kampf")
	eq(w.troop_pose("speertraeger", DMesh.MODE_GUARD, true), P.ANGRIFF, "Speerträger sticht zu")
	eq(w.troop_pose("spaeher", DMesh.MODE_GUARD, true), P.HORN, "Späher greift nicht an, er bläst das Horn")
	eq(w.troop_pose("spaeher", DMesh.MODE_MARCH, false), P.GEHEN, "Späher geht leichtfüßig")
	# Pfeil: fliegt vom Bogen zum Ziel und ist danach fort.
	var from := Vector2(added[0].x, added[0].z)
	w._shoot(Transform3D(Basis.IDENTITY, Vector3(from.x, w.ground(from.x, from.y), from.y)), from + Vector2(0, 12))
	w.update(1.0, 0.05, true)
	eq(w._arrow_mm.visible_instance_count, 1, "ein Pfeil in der Luft")
	for k in 40:
		w.update(1.0, 0.05, true)
	eq(w._arrow_mm.visible_instance_count, 0, "der Pfeil ist angekommen")
	for isl in added:
		g.islanders.erase(isl)
	w.update(1.0, 0.05, true)


## Wetter, Vorräte, Pfade und Tiere aus den Bibliotheken: je eine Lichtstimmung, sichtbare Stapel, Pfade folgen dem
## Boden, Hoftiere am fertigen Acker.
func _living_world() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	check(w.wetter != null, "das Wetter hängt in der Welt")
	eq(w.find_children("*", "WorldEnvironment", true, false).size(), 1, "genau eine Lichtstimmung")
	var hour: float = w.hour
	for k in 20:
		g.step()
	w.update(1.0, 2.0, true)
	check(w.hour > hour, "die Uhr läuft")
	var paused: float = w.hour
	w.update(1.0, 2.0, false)
	eq(w.hour, paused, "Pause: keine Zeit vergeht")
	var st: Dictionary = w.weather_state()
	w.weather_load({"hour": 22.5, "at": 3, "left": 12.0})
	check(absf(w.hour - 22.5) < 0.01 and w.wetter.nacht() > 0.5, "geladene Uhrzeit: Nacht")
	w.weather_load(st)
	check(absf(w.hour - float(st.hour)) < 0.01, "Stand des Wetters kommt zurück")

	g.players[0].res = [0, 0, 0, 0, 0]
	w.sync()
	eq(w.stock_type(0, Res.WOOD), "", "leeres Lager: kein Stapel")
	g.players[0].res = [12, 70, 0, 30, 3]
	w.sync()
	eq(w.stock_type(0, Res.WOOD), "lager_holz_1", "wenig Holz: kleiner Stapel")
	eq(w.stock_type(0, Res.BRICK), "lager_lehm_3", "viel Lehm: voller Stapel")
	eq(w.stock_type(0, Res.GRAIN), "lager_getreide_2", "Getreide: mittlerer Stapel")
	eq(w.stock_type(0, Res.WOOL), "", "keine Wolle: nichts")

	check(w.leben.anzahl() > 40, "Tiere beleben das Land (%d)" % w.leben.anzahl())
	var kinds := {}
	for id in w.leben.ids():
		kinds[w.leben.art_von(id)] = true
	# Welche Art, würfelt die Tier-Bibliothek (TierArt.DICHTE): irgendein Wild des Walds und irgendeins des Felslands,
	# ohne die Arten, die auch fest in der Lehmgrube stehen.
	var wild := {}
	for raum in ["wald", "fels"]:
		wild[raum] = (w.TierArt.LEBENSRAUM[raum] as Array).any(func(e): return kinds.has(e[0]) and not (e[0] in w.TierArt.BIOM.lehm))
	check(wild.wald and wild.fels, "Wild im Wald und am Fels")
	check(not kinds.has("huhn"), "ohne Acker keine Hühner")
	eq(w.path_tiles(), 0, "ohne Gebäude keine Pfade")
	g.players[0].res = [60, 60, 60, 60, 60]
	var s: Vector2 = g.players[0].start
	var at := Vector2(999, 999)
	for ring in range(8, 20):
		for k in 16:
			var c := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at.x > 900 and g.why_not_place(0, "acker", c.x, c.y, false) == "":
				at = c
	check(g.cmd(0, "build", ["acker", at.x, at.y, 0]), "Acker gesetzt")
	for k in 3000:
		g.step()
		if g.buildings.any(func(b): return str(b.type) == "acker" and bool(b.done)):
			break
	w.sync()
	check(w.trail_count() > 0, "ein Trampelpfad führt zum Acker (%d)" % w.trail_count())
	eq(w.path_tiles(), 0, "Trampelpfade sind keine gelegten Kacheln")
	var flat := true
	var faces: PackedVector3Array = w._trail_node.mesh.get_faces()
	for v in faces:
		if absf(v.y - w.ground(v.x, v.z)) > 0.3:
			flat = false
	check(flat and faces.size() > 0, "Pfade liegen auf dem Boden")
	# Bündig (Kern 6): Jede Ecke des Bands liegt knapp über dem Boden, keine schwebt, keine steckt darin; die Mitte
	# jeder Kante liegt ebenso dicht am Boden (das Band folgt Kuppen und Mulden).
	var worst := 0.0
	var below := 0.0
	for k in faces.size():
		var v: Vector3 = faces[k]
		var nx: Vector3 = faces[k - k % 3 + (k + 1) % 3]
		var m := (v + nx) * 0.5
		for q in [v, m]:
			var d: float = (q as Vector3).y - w.ground((q as Vector3).x, (q as Vector3).z)
			worst = maxf(worst, d)
			below = minf(below, d)
	check(worst < 0.05, "Pfad bündig: höchstens 5 cm über dem Boden (%.3f)" % worst)
	check(below > -0.03, "Pfad bündig: nirgends im Boden versunken (%.3f)" % below)
	# Natürlich: der Pfad schwingt (nicht schnurgerade, kein Winkel aus zwei Geraden) und meidet Bäume.
	var line: PackedVector2Array = w.trail_lines[0]
	var off := 0.0
	for q in line:
		off = maxf(off, Geometry2D.get_closest_point_to_segment(q, line[0], line[-1]).distance_to(q))
	check(off > 0.15 and off < 4.0, "der Pfad schwingt leicht (%.2f m)" % off)
	var turn := 0.0
	for k in range(1, line.size() - 1):
		turn = maxf(turn, absf((line[k] - line[k - 1]).angle_to(line[k + 1] - line[k])))
	check(turn < 0.9, "keine scharfen Knicke (%.2f)" % turn)
	var near_tree := false
	for q in line:
		for nd in g.nodes:
			if int(nd.left) > 0 and q.distance_to(Vector2(nd.x, nd.z)) < 0.8:
				near_tree = true
	check(not near_tree, "der Pfad führt um Bäume und Felsen herum")
	# Mehrere Gebäude: ein Netz (je Gebäude ein Pfad), deterministisch.
	var lines0: Array = w.trail_lines.duplicate()
	w._path_key = ""
	w._sync_paths()
	eq(w.trail_lines, lines0, "gleiche Lage, gleiche Pfade")
	kinds.clear()
	for id in w.leben.ids():
		kinds[w.leben.art_von(id)] = true
	check(kinds.has("huhn") and kinds.has("hahn"), "am fertigen Acker picken Hühner")
	# Ein Gebäude über Beiwerk: das Teil verschwindet.
	var open_props: Array = w.props.filter(func(q): return not bool(q.get("veiled", false)))
	if not open_props.is_empty():
		# Ein Teil auf erkundetem Boden (im Nebel ist es ohnehin verborgen).
		var pr: Dictionary = open_props[0]
		var fake := {"id": 99999, "type": "huette", "x": pr.at.x, "z": pr.at.y, "p": 0, "done": false}
		g.buildings.append(fake)
		w._sync_props()
		check(not (pr.node as MeshInstance3D).visible, "Beiwerk unter einem Gebäude ist fort")
		g.buildings.erase(fake)
		w._sync_props()
		check((pr.node as MeshInstance3D).visible, "und kommt wieder, wenn es fort ist")
	w.reduced = true
	w.update(1.0, 0.05, true)
	check(w.leben.ruhig and w.wetter.blitz_hell == 0.0, "Bewegung reduzieren: ruhige Tiere, kein Aufblitzen")
	w.reduced = false


## Musik im Dorf: die freigegebenen Aufbau-Stücke, passend zum Stand des Dorfs.
func _music() -> void:
	await open(7)
	var g: DGame = scr.game
	var A = Audio.get_script()
	for mood in ["dorf", "dorf_markt", "dorf_wehr"]:
		var pool: Array = A.playlist_paths(mood)
		check(pool.size() >= 2, "Anlass %s hat mindestens zwei Stücke" % mood)
		for path in pool:
			var nr := int(str(path).get_file().split("_")[0])
			check(nr in [10, 11, 12, 14], "nur freigegebene Aufbau-Stücke (%s)" % str(path).get_file())
		check(A.PAUSE.has(mood), "Pause für %s" % mood)
	check(str(A.playlist_paths("dorf")[0]).contains("10_morgennebel"), "das Dorf beginnt mit dem Morgennebel")
	check(str(A.playlist_paths("dorf_wehr")[0]).contains("14_wettstreit"), "die Wehr mit dem Wettstreit")
	eq(scr.music_mood(), "dorf", "frisches Dorf: ruhige Musik")
	eq(Audio.music_mood, "dorf", "und sie ist eingestellt")
	for k in scr.MARKET_BUILDINGS:
		g._add_building("huette", 0, 500.0 + k * 9.0, 500.0, 0, true)
	eq(scr.music_mood(), "dorf_markt", "belebtes Dorf: Markttag")
	g.event.emit("built", {"b": 0, "p": 0})
	eq(Audio.music_mood, "dorf_markt", "der Wechsel kommt mit dem fertigen Gebäude")
	check(A.gentle_step("dorf", "dorf_markt") and A.gentle_step("dorf_markt", "dorf"), "Dorf und Markt wechseln ohne Schnitt")
	check(not A.gentle_step("dorf_markt", "dorf_wehr"), "der erste Wächter blendet über")
	check(A.gentle_step("dorf_wehr", "dorf_markt"), "zurück geht es sanft")
	check(not A.gentle_step("dorf", "menu") and not A.gentle_step("game", "dorf"), "andere Wechsel bleiben wie bisher")
	g.islanders[0].task = "guard"
	eq(scr.music_mood(), "dorf_wehr", "mit Wächtern: Wettstreit der Völker")


func free_spot_in(g: DGame, type: String) -> Vector2:
	var s: Vector2 = g.players[0].start
	for ring in range(4, 20):
		for k in 16:
			var at := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if g.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return Vector2(999, 999)


## Wählt im Hauptmenü „Aufbau (Vorschau)“ und wartet auf das Dorf.
func _menu_start(main) -> Node:
	for i in 300:
		if main.screen() == "menu":
			break
		await get_tree().process_frame
	eq(main.screen(), "menu", "Hauptmenü erreicht")
	var menu = main.get("_menu_layer").get_child(0)
	for i in 8:
		if menu._buttons[menu._index].id == "new":
			break
		press(&"down")
	eq(menu._buttons[menu._index].id, "new", "Neues Spiel erreichbar")
	var before = main.get("_game")
	# Neues Spiel → Modus-Karten → dritte Karte „Aufbau (Vorschau)“.
	press(&"accept")
	await frames(2)
	eq(menu.page, "mode", "Neues Spiel öffnet die Modus-Karten")
	menu._widget.select("aufbau")
	press(&"accept")
	await frames(2)
	# Die Tafel „Aufbau“: vorgewählt ist „Dorf fortsetzen“ (wenn eines da ist), sonst „Neues Dorf gründen“.
	eq(menu.page, "dorf", "die Karte öffnet die Aufbau-Tafel")
	var panel = menu._widget
	eq(panel.current_row(), "resume" if panel.can_resume else "start", "vorgewählt: fortsetzen oder gründen")
	press(&"accept")
	for i in 300:
		var cur = main.get("_game")
		if is_instance_valid(cur) and cur != before and cur.get("game") != null:
			break
		await get_tree().process_frame
	return main.get("_game")


## Hauptmenü: „Aufbau (Vorschau)“ steht immer als Karte hinter „Neues Spiel“; der Eintrag startet das Dorf, die Pause führt zurück.
func _menu() -> void:
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	MainMenu.force_dev = false
	MainMenu.force_release = true
	check(load("res://scripts/ui/mode_cards.gd").CARDS.any(func(c): return c.id == "aufbau"), "auch ohne --dev steht „Aufbau (Vorschau)“ als Karte hinter „Neues Spiel“")
	MainMenu.force_release = false
	MainMenu.force_dev = true
	var main = load("res://scenes/main.tscn").instantiate()
	main.game_seed = 4242
	main.settings_path = ""
	main.saves_dir = "user://dorf_screen_test_saves"
	add_child(main)
	var DSave = load("res://scripts/dorf/d_save.gd")
	check(DSave.enabled(), "das Dorf hat einen eigenen Spielstand-Ordner")
	check(str(DSave.dir).ends_with("dorf"), "getrennt von den anderen Spielständen")
	DSave.delete()
	MainMenu.dorf_values = {"opponents": 0}
	var game_screen = await _menu_start(main)
	if check(game_screen is DScreen, "der Eintrag startet das Dorf (Bodenansicht), nicht das Brett"):
		eq(game_screen.game.players.size(), 1, "ein Dorf")
		check(game_screen.game.seed_value == 4242, "Startwert übernommen")
		await frames(5)
		check(game_screen.game.tick > 0, "die Uhr läuft")
		check(not game_screen.resumed, "ohne Spielstand ein neues Dorf")
		var spot := free_spot_in(game_screen.game, "huette")
		check(game_screen.game.cmd(0, "build", ["huette", spot.x, spot.y, 0]), "Hütte gesetzt")
		var left_buildings: int = game_screen.game.buildings.size()
		game_screen.world.cam_yaw = 1.25
		var left_tick: int = game_screen.game.tick
		press(&"start")
		check(game_screen.pause_menu != null, "Pause im Dorf")
		game_screen.pause_menu.quit_confirmed.emit()
		for i in 300:
			if main.screen() == "menu":
				break
			await get_tree().process_frame
		eq(main.screen(), "menu", "zurück im Hauptmenü")
		# Das Dorf bleibt: Der Eintrag setzt es fort (gleiche Welt, Zeit läuft weiter, Kamera wie verlassen).
		check(DSave.exists(), "beim Verlassen gespeichert")
		var again = await _menu_start(main)
		if check(again is DScreen and again.resumed, "der Eintrag setzt das Dorf fort"):
			eq(again.game.seed_value, 4242, "dieselbe Welt")
			check(again.game.tick >= left_tick, "die Zeit geht weiter (%d ≥ %d)" % [again.game.tick, left_tick])
			eq(again.game.buildings.size(), left_buildings, "Gebäude erhalten")
			check(absf(again.world.cam_yaw - 1.25) < 0.01, "Blick wie verlassen")
			# Speichern in der Pause, dann „Neu starten“: neues Dorf, alter Stand weg.
			press(&"start")
			check(again.pause_menu.can_save, "Pause bietet Speichern an")
			again.pause_menu.save_requested.emit()
			check(DSave.exists(), "gespeichert")
			again.pause_menu.restart_confirmed.emit()
			for i in 300:
				var cur = main.get("_game")
				if is_instance_valid(cur) and cur != again and cur.get("game") != null:
					break
				await get_tree().process_frame
			var fresh = main.get("_game")
			check(fresh is DScreen and not fresh.resumed, "Neu starten beginnt ein neues Dorf")
			eq(fresh.game.buildings.size(), 1, "nur der Dorfplatz")
			# Beschädigte Datei: kein Absturz, neues Dorf.
			fresh.save_now()
			var f := FileAccess.open(DSave.path(), FileAccess.WRITE)
			f.store_string("{kaputt")
			f.close()
			DirAccess.remove_absolute(DSave.path() + ".bak")
			check(DSave.read().is_empty(), "beschädigter Stand wird nicht geladen")
			check(DSave.problem != "", "mit einer Meldung statt eines Absturzes")
			# Spielstand einer älteren Fassung (Fixture der Fassung 1) lädt nach dem Update weiter.
			var old_doc := FileAccess.get_file_as_string("res://tests/fixtures/dorf_fassung1.json")
			var fo := FileAccess.open(DSave.path(), FileAccess.WRITE)
			fo.store_string(old_doc)
			fo.close()
			var got: Dictionary = DSave.read()
			check(not got.is_empty() and DSave.problem == "", "ein Spielstand der Fassung 1 lädt weiter")
		DSave.delete()
	await _menu_neighbours(main)
	MainMenu.dorf_values = {}
	MainMenu.force_dev = false
	main.queue_free()
	await frames(3)


## Abstand eines Punkts im Bezug eines Knotens zum Boden darunter.
func off_ground(node: Node3D, local: Vector3) -> float:
	var p: Vector3 = node.transform * local
	return absf(p.y - scr.world.ground(p.x, p.z))


## Der Spieler setzt selbst: Schmucktafel mit Tasten und Maus, Wege auf dem Raster, Zäune bündig aneinander und
## auf dem Boden, Abriss. Kein Platz der Oberfläche bewegt sich dabei.
func _decor() -> void:
	await open(7)
	var g: DGame = scr.game
	var hud = scr.hud
	var w = scr.world
	# Der Startschmuck des Volks steht schon und ist in der Welt zu sehen; für die Zählungen unten räumen wir ihn weg.
	var gifts: Array = g.decor.filter(func(d): return bool(d.gift))
	check(gifts.size() >= 3, "das Volk beginnt mit eigenem Schmuck am Dorfplatz")
	w.sync()
	for d in gifts:
		check(w.decor_node(int(d.id)) != null, "Startschmuck %s steht in der Welt" % str(d.type))
		check(g.cmd(0, "raze", ["d", int(d.id)]), "und lässt sich abreißen")
	w.sync()
	g.players[0].res = [30, 30, 30, 30, 30]
	var rects := bar_rects()
	var panel: Rect2 = hud.pal_panel()
	var cells: Array = []
	for i in hud.palette.size():
		cells.append(hud.pal_rect(i))
	eq(hud.palette.size() % hud.PAL_COLS, 0, "die Schmucktafel ist ein volles Raster")
	eq(str(hud.palette[-1]), "abriss", "der letzte Platz ist der Abriss")
	check(Rect2(Vector2.ZERO, hud.size).encloses(panel), "die Schmucktafel liegt im Bild")
	check(panel.end.y <= (rects[0] as Rect2).position.y, "die Schmucktafel liegt über der Leiste")
	# Mit Tasten: Y, zum Platz „Schmuck“, Enter öffnet die Tafel, die Wahl steht im Raster.
	press(&"y")
	var want: int = hud.slots.find("schmuck")
	for k in want:
		press(&"right")
	eq(hud.bar_sel, want, "die Leiste steht auf Schmuck")
	press(&"accept")
	check(hud.pal_open, "Enter öffnet die Schmucktafel")
	eq(hud.pal_sel, 0, "die Wahl steht auf dem ersten Platz")
	eq(hud.bar_sel, -1, "die Leiste ruht")
	var cam: Vector2 = w.cam_at
	press(&"right")
	press(&"down")
	eq(hud.pal_sel, hud.PAL_COLS + 1, "rechts und runter wandern im Raster")
	await frames(3)
	eq(w.cam_at, cam, "die Kamera bleibt dabei stehen")
	press(&"up")
	press(&"left")
	press(&"left")
	eq(hud.pal_sel, hud.PAL_COLS - 1, "links am Rand springt in dieselbe Zeile")
	press(&"right")
	eq(hud.pal_sel, 0, "und zurück")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")
	check(hud.layout_findings().is_empty(), "Flächen sauber mit offener Tafel: %s" % str(hud.layout_findings()))
	# Weg legen: Pfad wählen, zeigen, setzen. Das Teil bleibt am Zeiger.
	eq(str(hud.palette[0]), "pfad", "der erste Platz ist der Pfad")
	press(&"accept")
	eq(hud.ghost, "pfad", "der Pfad hängt am Zeiger")
	check(not hud.pal_open, "die Tafel gibt den Blick frei")
	var c := Vector2i(999, 999)
	var s: Vector2 = g.players[0].start
	var c0 := g.path_cell(s.x, s.y)
	for dx in range(2, 8):
		if g.why_not_path(0, "pfad", c0.x + dx, c0.y) == "" and g.why_not_path(0, "pfad", c0.x + dx + 1, c0.y) == "":
			c = c0 + Vector2i(dx, 0)
			break
	check(c.x < 900, "zwei freie Zellen nebeneinander")
	look_at(g.path_mid(c) + Vector2(0.7, -0.9))
	check(scr._ghost_valid, "hier geht ein Weg")
	eq(scr._ghost_at, g.path_mid(c), "der Weg rastet auf sein Raster")
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	check(g.paths.has(c), "der Weg liegt")
	eq(hud.ghost, "pfad", "der Pfad bleibt am Zeiger")
	# Gedrückt halten und weiterziehen legt den Weg fort.
	look_at(g.path_mid(c))
	press(&"accept")
	check(g.paths.has(c), "auf derselben Zelle ändert sich nichts")
	look_at(g.path_mid(c + Vector2i(1, 0)))
	check(g.paths.has(c + Vector2i(1, 0)), "im Ziehen legt sich die nächste Kachel")
	InputRouter.released.emit(KB, &"accept")
	await frames(2)
	var tile: Node3D = null
	for n in w._paths.get_children():
		if n.get_meta(&"zelle", Vector2i(0, 0)) == c:
			tile = n
	check(tile != null, "die Kachel steht in der Welt")
	if tile != null:
		check(off_ground(tile, Vector3.ZERO) < 0.2, "die Kachel liegt auf dem Boden (%.2f)" % off_ground(tile, Vector3.ZERO))
		check(off_ground(tile, Vector3(1.9, 0, 0)) < 0.45 and off_ground(tile, Vector3(-1.9, 0, 0)) < 0.45, "auch ihre Ränder")
	# Zurück führt in die Tafel, noch einmal zurück schließt sie.
	press(&"back")
	eq(hud.ghost, "", "Zurück legt das Teil ab")
	check(hud.pal_open, "und öffnet die Tafel wieder")
	eq(str(hud.palette[hud.pal_sel]), "pfad", "die Wahl steht auf dem letzten Teil")
	press(&"back")
	check(not hud.pal_open, "Zurück schließt die Tafel")
	eq(hud.bar_sel, want, "und steht wieder auf Schmuck in der Leiste")
	press(&"back")
	eq(hud.bar_sel, -1, "Zurück schließt die Leiste")
	check(scr.pause_menu == null, "ohne die Pause zu öffnen")
	# Mit der Maus: Platz „Schmuck“ anklicken, Zaun anklicken, zweimal setzen – der zweite rastet an.
	click((rects[want] as Rect2).get_center())
	check(hud.pal_open, "Klick auf Schmuck öffnet die Tafel")
	eq(hud.pal_sel, -1, "mit der Maus ohne Tastenwahl")
	var fi: int = hud.palette.find("holzzaun")
	# Der Zaun steht im Reiter „Zäune und Mauern“: erst ihn aufschlagen.
	click(hud.pal_head(hud.pal_tabs.find("zaun")).get_center())
	click((cells[fi] as Rect2).get_center())
	eq(hud.ghost, "holzzaun", "Klick auf den Zaun nimmt ihn an den Zeiger")
	var at := Vector2(999, 999)
	for ring in range(6, 24):
		for k in 16:
			var q := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at.x > 900 and q.distance_to(g.path_mid(c)) > 12.0 and q.distance_to(s + Vector2(0.0, 9.0)) > 8.0 and g.why_not_decor(0, "holzzaun", q.x, q.y, 0) == "" and g.why_not_decor(0, "holzzaun", q.x + 4.0, q.y, 0) == "":
				at = q
	check(at.x < 900, "Platz für zwei Abschnitte")
	look_at(at)
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	eq(g.decor.size(), 1, "der erste Abschnitt steht")
	look_at(at + Vector2(4.4, 0.5))
	check(scr._ghost_at.distance_to(Vector2(g.decor[0].x + 4.0, g.decor[0].z)) < 0.01, "der zweite rastet bündig an")
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	eq(g.decor.size(), 2, "der zweite Abschnitt steht")
	# Drehen in Achtelschritten.
	press(&"rb")
	eq(scr._ghost_rot, 1, "RB dreht den Abschnitt")
	press(&"lb")
	await frames(2)
	for d in g.decor:
		var node: MeshInstance3D = w.decor_node(int(d.id))
		check(node != null, "der Abschnitt steht in der Welt")
		if node != null:
			check(off_ground(node, Vector3(-2, 0, 0)) < 0.05 and off_ground(node, Vector3(2, 0, 0)) < 0.05,
				"beide Enden stehen auf dem Boden (%.2f, %.2f)" % [off_ground(node, Vector3(-2, 0, 0)), off_ground(node, Vector3(2, 0, 0))])
			check(absf((node.transform.basis.y as Vector3).y - 1.0) < 0.001 and absf((node.transform.basis.y as Vector3).x) < 0.001, "die Pfosten stehen senkrecht")
	# Licht: Eine Fackel glüht und wirft nachts Schein.
	var ti: int = hud.palette.find("fackel")
	scr._choose_pal(ti)
	look_at(at + Vector2(0.0, 3.0))
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	await frames(2)
	eq(str(g.decor[-1].type), "fackel", "die Fackel steht")
	eq(w.decor_lights(), 1, "sie trägt ein Licht")
	check(off_ground(w.decor_node(int(g.decor[-1].id)), Vector3.ZERO) < 0.05, "sie steht auf dem Boden")
	# Zu teuer: Der Platz bleibt, wo er ist, und das Teil kommt nicht an den Zeiger.
	scr._stop_ghost()
	g.players[0].res = Res.empty()
	scr._choose_pal(hud.palette.find("brunnen"))
	eq(hud.ghost, "", "ohne Lehm kein Brunnen am Zeiger")
	scr._choose_pal(hud.palette.find("blumenbeet"))
	eq(hud.ghost, "blumenbeet", "ein Blumenbeet geht immer")
	# Abriss: zeigen, abreißen, der Preis kommt zurück.
	scr._choose_pal(hud.palette.size() - 1)
	eq(hud.ghost, "abriss", "die Spitzhacke hängt am Zeiger")
	look_at(Vector2(g.decor[0].x, g.decor[0].z))
	check(scr._ghost_valid, "der Zaun ist getroffen")
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	eq(g.decor.size(), 2, "ein Abschnitt ist weg")
	eq(int(g.players[0].res[Res.WOOD]), 1, "sein Holz ist zurück")
	look_at(g.path_mid(c))
	check(scr._ghost_valid, "der Weg ist getroffen")
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	check(not g.paths.has(c), "die Wegkachel ist weg")
	look_at(s + Vector2(0.0, 9.0))
	press(&"accept")
	InputRouter.released.emit(KB, &"accept")
	eq(g.decor.size(), 2, "ins Leere reißt nichts ab")
	await frames(2)
	eq(w._decor.size(), 2, "die Welt zeigt dieselben Teile")
	press(&"back")
	press(&"back")
	press(&"back")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")
	for i in hud.palette.size():
		eq(hud.pal_rect(i), cells[i], "Platz %d der Schmucktafel unverändert" % i)
	# Die Pause schließt Tafel und Zeiger.
	scr._choose(want)
	scr.open_pause(KB)
	check(not hud.pal_open, "die Pause schließt die Schmucktafel")
	scr.close_pause()


## Computer-Dörfer: Jeder Platz gründet sein Dorf, die Computer bauen ihres selbst; der Mensch spielt seins.
func _neighbours() -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -10, "people": "bergvolk", "bot": true, "level": "hard"},
		{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"},
		{"device": -10, "people": "handelsliga", "bot": true, "level": "easy"}], {"test": true}, 7)
	_unstage()
	await frames(3)
	var g: DGame = scr.game
	eq(g.players.size(), 3, "drei Dörfer")
	eq(scr.me, 1, "der Mensch spielt seinen Platz (nicht immer den ersten)")
	eq(scr.hud.me, 1, "die Leiste gehört ihm")
	eq(scr.bots.size(), 2, "zwei Computer-Dörfer")
	eq(str(scr.bots[0].level), "hard", "Stufe je Platz")
	eq(str(scr.bots[2].level), "easy", "Stufe je Platz (zweiter Computer)")
	check(scr.world.cam_at.distance_to(g.players[1].start) < 0.5, "die Kamera beginnt über dem eigenen Dorf")
	# Die Computer bauen über die Uhr des Bildschirms (wie im Spiel), der Mensch bleibt unberührt.
	var own_before: int = g.buildings.filter(func(b): return int(b.p) == 1).size()
	for k in 1500:
		scr.world.remember()
		g.step()
		for p in scr.bots:
			scr.bots[p].tick()
	await frames(2)
	check(g.buildings.filter(func(b): return int(b.p) == 0).size() > 1, "der schwere Computer hat gebaut")
	check(g.pop(0) > g.pop(1), "und ist gewachsen")
	eq(g.buildings.filter(func(b): return int(b.p) == 1).size(), own_before, "im Dorf des Menschen baut niemand sonst")
	eq(int(scr.bots[0].refused) + int(scr.bots[2].refused), 0, "kein abgelehnter Befehl")
	eq(scr.hud.layout_findings(), [] as Array[String], "feste Flächen bleiben im Bild")
	# Bedienung: Der Mensch setzt weiter in seinem Dorf.
	var at := Vector2(1e9, 1e9)
	for ring in range(4, 20):
		for k in 16:
			var c: Vector2 = g.players[1].start + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at.x > 1e8 and g.why_not_place(1, "huette", c.x, c.y, false) == "":
				at = c
	g.players[1].res = [50, 50, 50, 50, 50]
	check(g.cmd(1, "build", ["huette", at.x, at.y, 0]), "der Mensch baut in seinem Dorf")
	# Nebel: Fremde Gebäude im nie gesehenen Land sind ganz ausgeblendet (auch die Spitzen hoher Bauten), im
	# erkundeten sichtbar; die eigenen immer (Mattis 26.12.2026).
	scr.world.sync()
	scr.world._veil_seen = []
	scr.world._veil_update()
	var hidden := 0
	var shown := 0
	for b in g.buildings:
		var root = scr.world._built.get(int(b.id), {}).get("root")
		if root == null:
			continue
		var fc := g.fog_cell(float(b.x), float(b.z))
		var open := (g.seen[1] as PackedByteArray)[fc.y * g.fog_n + fc.x] != 0
		if int(b.p) == 1:
			check(root.visible, "eigenes Gebäude sichtbar")
		elif open:
			shown += 1
			check(root.visible, "fremdes Gebäude im erkundeten Land sichtbar")
		else:
			hidden += 1
			check(not root.visible, "fremdes Gebäude im Nebel ausgeblendet (%s)" % str(b.type))
	check(hidden > 0, "es gibt fremde Gebäude im Nebel (%d)" % hidden)
	var far: Dictionary = {}
	for b in g.buildings:
		var fc2 := g.fog_cell(float(b.x), float(b.z))
		if int(b.p) == 0 and (g.seen[1] as PackedByteArray)[fc2.y * g.fog_n + fc2.x] == 0:
			far = b
	if not far.is_empty():
		var fc3 := g.fog_cell(float(far.x), float(far.z))
		var seen1: PackedByteArray = g.seen[1]
		seen1[fc3.y * g.fog_n + fc3.x] = 1
		g.seen[1] = seen1
		g.seen_rev[1] = int(g.seen_rev[1]) + 1
		scr.world._veil_update()
		check(scr.world._built[int(far.id)].root.visible, "erkundet: das fremde Gebäude erscheint")
	# Fundamente stehen in einem MultiMesh: genau eines je sichtbarem Gebäude, und beim Abriss geht es mit.
	var w2 = scr.world
	var offen: int = w2._built.values().filter(func(x): return (x.root as Node3D).visible).size()
	eq(w2._bases.visible_instance_count, offen, "ein Fundament je sichtbarem Gebäude")
	var weg: Dictionary = g.buildings.pop_back()
	var war: bool = w2._built[int(weg.id)].root.visible
	w2._sync_buildings()
	eq(w2._bases.visible_instance_count, offen - int(war), "ohne Gebäude kein Fundament")
	g.buildings.append(weg)
	w2._sync_buildings()
	eq(w2._bases.visible_instance_count, offen, "wieder gebaut: das Fundament ist zurück")
	await _trade_screen()
	await _peoples()


## Handelstafel mit drei Dörfern (Mensch auf Platz 1): Angebot eines Nachbarn annehmen, selbst anbieten, zurückziehen.
func _trade_screen() -> void:
	var g: DGame = scr.game
	var hud = scr.hud
	var lot := g.trade_lot()
	for p in g.players.size():
		g.players[p].offer = []
	g.players[0].res = [0, 0, 0, 0, 20]
	g.players[1].res = [20, 0, 0, 0, 0]
	check(g.cmd(0, "offer", [4, 0]), "der Nachbar bietet Erz gegen Holz")
	var rects := bar_rects()
	var slot := int(hud.slots.find("handel"))
	check(slot >= 0, "Platz Handel in der Leiste")
	press(&"y")
	hud.bar_sel = slot
	press(&"accept")
	check(hud.tr_open, "A auf Handel öffnet die Tafel")
	eq(hud.tr_sel, 0, "die Wahl steht auf dem Angebot")
	eq(bar_rects(), rects, "die Leiste bleibt, wo sie ist")
	eq(hud.layout_findings(), [] as Array[String], "Handelstafel im Bild, ohne Überlappung")
	await frames(1)
	press(&"accept")
	eq(g.players[1].res, [20 - lot, 0, 0, 0, lot], "angenommen: Holz weg, Erz da")
	eq(g.players[0].res, [lot, 0, 0, 0, 20 - lot], "der Nachbar bekommt Holz")
	check(hud.tr_used(hud.tr_sel), "die Wahl steht auf einem belegten Platz")
	# Selbst anbieten: Holz geben, Lehm wollen.
	hud.tr_sel = DHud.TR_COLS
	press(&"accept")
	eq(hud.tr_give, 0, "Gabe gewählt")
	eq(hud.tr_sel, DHud.TR_COLS * 2 + 1, "die Wahl springt in die Reihe der Wünsche")
	press(&"left")
	press(&"accept")
	check(not g.has_offer(1), "gleiche Ware als Wunsch geht nicht")
	press(&"right")
	press(&"accept")
	eq(g.offer_of(1).get("give", -1), 0, "eigenes Angebot: gibt Holz")
	eq(g.offer_of(1).get("want", -1), 1, "eigenes Angebot: will Lehm")
	eq(hud.tr_sel, DHud.TR_COLS - 1, "die Wahl steht auf dem eigenen Angebot")
	await frames(1)
	press(&"back")
	check(not hud.tr_open, "Zurück schließt die Tafel")
	eq(hud.bar_sel, slot, "und die Wahl steht wieder auf Handel")
	press(&"back")
	# Mit der Maus: Platz klicken, eigenes Angebot zurückziehen, Platz noch einmal klicken.
	click(hud.bar_rect(slot).get_center())
	check(hud.tr_open, "Klick auf Handel öffnet die Tafel")
	click(hud.tr_rect(DHud.TR_COLS - 1).get_center())
	check(not g.has_offer(1), "Klick aufs eigene Angebot zieht es zurück")
	click(hud.bar_rect(slot).get_center())
	check(not hud.tr_open, "noch ein Klick schließt sie")
	eq(bar_rects(), rects, "die Leiste ist unverändert")


## Hauptmenü: Nachbarn und Stufe wählen, Dorf mit Computer-Nachbarn gründen, fortsetzen behält sie.
func _menu_neighbours(main) -> void:
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	var DSave = load("res://scripts/dorf/d_save.gd")
	var TestSetup = load("res://scripts/ui/test_setup.gd")
	# Die Tafel für sich: feste Zeilen, Nachbarn 0 bis 3, drei Stufen.
	var t = TestSetup.new()
	t.kind = "dorf"
	add_child(t)
	t.setup({})
	eq(t.rows(), ["humans", "opponents", "level", "map", "fight", "wild", "goal", "people", "speed", "start"], "Zeilen der Aufbau-Tafel")
	# Landkarte: Lichtung vorgewählt, rechts/links durch alle Karten, die Wahl geht in die Optionen der Partie.
	eq(str(t.values.karte), "lichtung", "Vorgabe: Lichtung")
	t._index = 3
	var maps := {}
	var n_maps: int = DGame.maps().reihe.size()
	for k in n_maps:
		t.handle(&"right")
		maps[str(t.values.karte)] = t.value_text("map")
	eq(maps.size(), n_maps, "alle Karten zur Wahl")
	eq(str(t.values.karte), "lichtung", "nach einer Runde wieder die Lichtung")
	t.handle(&"left")
	eq(str(t.values.karte), str(DGame.maps().reihe[-1]), "links: zurück zur letzten Karte")
	eq(str(TestSetup.build(KB, t.values)[1].karte), str(DGame.maps().reihe[-1]), "Karte in den Optionen der Partie")
	t.handle(&"right")
	eq(int(t.values.opponents), 1, "Vorgabe: ein Nachbar")
	eq(str(t.values.level), "medium", "Vorgabe: Mittel")
	var seen := {}
	t._index = 1
	for k in 4:
		t.handle(&"right")
		seen[int(t.values.opponents)] = true
	eq(seen.size(), 4, "Nachbarn: 0 bis 3")
	t._index = 2
	var levels := {}
	for k in 3:
		t.handle(&"right")
		levels[str(t.values.level)] = true
	eq(levels.size(), 3, "Stufen: Leicht, Mittel, Schwer")
	await frames(2)
	var rows_h: float = t.size.y
	t.can_resume = true
	t.setup({})
	eq(t.rows()[0], "resume", "mit Spielstand: „Dorf fortsetzen“ oben")
	eq(t.current_row(), "resume", "und vorgewählt")
	await frames(2)
	check(absf(t.size.y - rows_h) < 1.0, "die Tafel bleibt gleich hoch (%.0f / %.0f)" % [t.size.y, rows_h])
	t.queue_free()
	for n in 4:
		var built: Array = TestSetup.build(KB, {"mode": "dorf", "opponents": n, "level": "hard"})
		eq(built[0].size(), n + 1, "%d Nachbarn: %d Plätze" % [n, n + 1])
		for i in built[0].size():
			eq(bool(built[0][i].bot), i > 0, "Platz %d: Mensch zuerst, dann Computer" % i)
			if i > 0:
				eq(str(built[0][i].level), "hard", "Stufe am Platz")
	# Über das Menü: zwei schwere Nachbarn.
	var running = main.get("_game")
	if main.screen() != "menu" and is_instance_valid(running):
		press(&"start")
		running.pause_menu.quit_confirmed.emit()
		for i in 300:
			if main.screen() == "menu":
				break
			await get_tree().process_frame
	DSave.delete()
	MainMenu.dorf_values = {"opponents": 2, "level": "hard"}
	var s = await _menu_start(main)
	if not check(s is DScreen, "Dorf mit Nachbarn gestartet"):
		return
	eq(s.game.players.size(), 3, "drei Dörfer")
	eq(s.bots.size(), 2, "zwei Computer")
	eq(str(s.bots[1].level), "hard", "gewählte Stufe")
	check(not s.resumed, "neu gegründet")
	press(&"start")
	s.pause_menu.quit_confirmed.emit()
	for i in 300:
		if main.screen() == "menu":
			break
		await get_tree().process_frame
	var again = await _menu_start(main)
	if check(again is DScreen and again.resumed, "fortgesetzt"):
		eq(again.game.players.size(), 3, "die Nachbarn sind noch da")
		eq(again.bots.size(), 2, "und werden weiter vom Computer gespielt")
		eq(str(again.bots[2].level), "hard", "mit ihrer Stufe")
		eq(again.me, 0, "der Mensch an seinem Platz")
		press(&"start")
		again.pause_menu.quit_confirmed.emit()
		for i in 300:
			if main.screen() == "menu":
				break
			await get_tree().process_frame
	DSave.delete()


## Völker-Identität am Bildschirm: Wappen des eigenen Volks, die Nachbarn mit Wappen, Wahrzeichen in der Leiste.
func _peoples() -> void:
	var g: DGame = scr.game
	var hud = scr.hud
	eq(hud.neighbours(), [0, 2], "die Nachbarn in Sitzfolge")
	var view := Rect2(Vector2.ZERO, hud.size)
	check(view.encloses(hud.WAPPEN), "eigenes Wappen im Bild")
	var first: Rect2 = hud.neighbour_rect(0)
	check(view.encloses(first) and view.encloses(hud.neighbour_rect(1)), "Plätze der Nachbarn im Bild")
	check(not first.intersects(hud.neighbour_rect(1)) and not first.intersects(hud.WAPPEN), "sie überlappen nicht")
	for k in 3:
		check(view.encloses(hud.neighbour_rect(k)) and not hud.neighbour_rect(k).intersects(hud.WAPPEN), "auch drei Nachbarn passen (Platz %d)" % k)
	eq(hud.layout_findings(), [] as Array[String], "feste Flächen mit Wappen und Nachbarn")
	g.players[0].res = [90, 90, 90, 90, 90]
	g.step()
	await frames(2)
	eq(hud.neighbour_rect(0), first, "Plätze der Nachbarn bleiben fest")
	# Wahrzeichen: ein Platz in der Leiste; steht es, ist der Platz grau.
	var i: int = hud.bm_index("wahrzeichen")
	check(i >= 0, "Wahrzeichen im Bau-Panel")
	eq(DHud.bm_row(i), hud.BM_KINDS.find("wahrzeichen"), "in seinem eigenen Reiter")
	g.players[1].res = [90, 90, 90, 90, 90]
	check(not hud.bm_locked(i), "mit Vorrat wählbar")
	var at := Vector2(1e9, 1e9)
	for ring in range(6, 24):
		for k in 16:
			var c: Vector2 = g.players[1].start + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at.x > 1e8 and g.why_not_place(1, "wahrzeichen", c.x, c.y, false) == "":
				at = c
	check(g.cmd(1, "build", ["wahrzeichen", at.x, at.y, 0]), "Wahrzeichen gesetzt")
	check(hud.bm_locked(i), "danach grau: je Dorf eines")
	var site: Dictionary = g.buildings[-1]
	site.done = true
	site.work = 0
	scr.world.sync()
	await frames(2)
	# Jedes Volk zeigt sein eigenes Wahrzeichen (Bibliothek: Kontor, Bergfried, Hüterbaum, Leuchtfeuer).
	var DWorld = load("res://scripts/dorf/d_world.gd")
	var seen := {}
	for id in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		var col := Color(str(load("res://scripts/ui/kt_art.gd").PEOPLE[id].color))
		var mesh: Mesh = DWorld.building_mesh("wahrzeichen", col)
		check(mesh != null and mesh.get_aabb().size.y > 4.0, "Wahrzeichen der %s ist ein hohes Bauwerk" % id)
		var box := mesh.get_aabb()
		seen["%.2f|%.2f|%.2f" % [box.size.x, box.size.y, box.size.z]] = true
	eq(seen.size(), 4, "vier Völker, vier verschiedene Wahrzeichen")


## Geteilter Bildschirm: zwei Menschen am Rechner, je Bildhälfte eigener Blick, eigene Leiste und eigene Geräte.
func _sofa() -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Eins"},
		{"device": KB, "people": "bergvolk", "bot": false, "name": "Zwei"},
		{"device": -10, "people": "handelsliga", "bot": true, "level": "easy"}], {"test": true, "fresh": true}, 7)
	_unstage()
	await frames(3)
	var g: DGame = scr.game
	var pane = scr.pane
	check(pane != null, "zweiter Mensch: zweite Bildhälfte")
	if pane == null:
		return
	eq(scr.me, 0, "erste Hälfte spielt Platz 1")
	eq(pane.me, 1, "zweite Hälfte spielt Platz 2")
	eq(scr.bots.size(), 1, "der Computer bleibt Computer")
	eq(scr.world.views.size(), 2, "zwei Blicke in der Welt")
	check(scr.steuerung.kam != pane.steuerung.kam, "jede Hälfte hat ihre Kamera")
	check(pane.hud.waiting, "die zweite Hälfte wartet auf ihr Gerät")
	eq(pane.devices, [DScreen.WAITING], "noch kein Gerät")
	var all = load("res://scripts/dorf/d_steuerung.gd").new()
	check(all.uses(KB) and all.uses(0) and all.uses(3), "ohne Geräteliste hört die Steuerung auf alle (wie bisher)")
	all.free()
	check(scr.steuerung.uses(KB) and not scr.steuerung.uses(0), "erste Kamera hört nur auf die Tastatur")
	check((scr._half.rect as Rect2).end.x <= (pane._half.rect as Rect2).position.x, "Hälften nebeneinander")
	check(pane.hud.get_parent() is SubViewport and scr.hud.get_parent() is SubViewport, "jede Leiste in ihrer Hälfte")
	eq(pane.hud.layout_findings(), [] as Array[String], "Leiste passt in die Hälfte")
	# Ein Controller tritt mit einer Taste bei; die Taste selbst wirkt noch nicht.
	press(&"accept", 0)
	eq(pane.devices, [0], "Controller 0 spielt die zweite Hälfte")
	check(not pane.hud.waiting, "beigetreten")
	check(pane.steuerung.uses(0) and not pane.steuerung.uses(KB), "zweite Kamera hört nur auf ihren Controller")
	# Jede Hälfte bedient nur ihre Leiste.
	press(&"y", 0)
	eq(pane.hud.bar_sel, 0, "Y am Controller öffnet die Leiste der zweiten Hälfte")
	eq(scr.hud.bar_sel, -1, "die erste bleibt zu")
	press(&"back", 0)
	press(&"y")
	eq(scr.hud.bar_sel, 0, "Y an der Tastatur öffnet die erste")
	eq(pane.hud.bar_sel, -1, "die zweite bleibt zu")
	press(&"back")
	# Schicken in der zweiten Hälfte: ihr Fadenkreuz, ihr Dorf.
	var s2: Vector2 = g.players[1].start
	var tree := {}
	var best := 1e9
	for nd in g.nodes:
		if str(nd.kind) == "tree" and int(nd.left) > 0 and s2.distance_to(Vector2(nd.x, nd.z)) < best:
			best = s2.distance_to(Vector2(nd.x, nd.z))
			tree = nd
	scr.world.view_kam(pane.blick).at = Vector2(tree.x, tree.z)
	scr.world._place_camera(true)
	pane._mouse = false
	pane._aim()
	eq(pane.hud.hover, {"tk": "n", "t": int(tree.id)}, "das Fadenkreuz der zweiten Hälfte zeigt auf ihren Baum")
	press(&"accept", 0)
	eq(g.workers_at("n", int(tree.id), 1), 1, "Controller 0 schickt einen Insulaner aus Dorf 2")
	eq(g.workers_at("n", int(tree.id), 0), 0, "aus Dorf 1 geht niemand")
	# Pause gilt für beide Hälften.
	press(&"start", 0)
	check(scr.is_paused() and pane.is_paused(), "Start am Controller pausiert beide")
	scr.close_pause()
	await frames(2)
	check(not scr.is_paused(), "weiter")


func _finger(pos: Vector2, down: bool, index := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = down
	InputRouter._touch(ev)


func _finger_drag(from: Vector2, to: Vector2, index := 0) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = to
	ev.relative = to - from
	InputRouter._touch_drag(ev)


## Tippen und so lange warten, dass das nächste Tippen kein Doppeltippen ist.
## Leerer Boden nahe einem Ort, im Bild und frei von Zielen, Figuren und Tafeln (INF = keiner gefunden).
func _empty_spot(center: Vector2) -> Vector2:
	for r in [3.0, 4.5, 6.0, 7.5]:
		for k in 12:
			var p: Vector2 = center + Vector2.from_angle(k * TAU / 12.0) * r
			var px: Vector2 = scr.world.screen_of(p, 0.0)
			if not Rect2(Vector2(40, 90), scr.hud.size - Vector2(80, 260)).has_point(px) or scr.hud.covers(px):
				continue
			var at = scr.world.ground_at(px)
			if at == null or scr._order_target(at, 2.6) or scr.world.unit_at(at, 0, 2.0) >= 0:
				continue
			return p
	return Vector2.INF
## Maus wie echt: erst hinfahren (die Ziele unter dem Zeiger stellen sich ein), dann drücken und ohne Ziehen loslassen.
func _mouse_click(pos: Vector2) -> void:
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = pos
	InputRouter.pointer_moved.emit(pos)
	await frames(2)
	InputRouter.mouse_active = true
	click(pos)
	scr._on_click(pos)


## Freier Boden vor einer Stelle (zur Kamera hin), den kein Ziel, keine Tafel und kein hohes Gebäude im Bild deckt.
func _free_ground(center: Vector2) -> Vector2:
	for r in [8.0, 10.0, 12.0, 14.0, 17.0, 20.0]:
		for k in 16:
			var p: Vector2 = center + Vector2.from_angle(PI * 0.5 + (k - 8) * TAU / 16.0) * r
			var px: Vector2 = scr.world.screen_of(p, 0.0)
			if not Rect2(Vector2(40, 90), scr.hud.size - Vector2(80, 260)).has_point(px) or scr.hud.covers(px):
				continue
			var at = scr.world.ground_at(px)
			if at == null or not scr._tall_pick(px, at, scr.world.target_at(at, 1.6)).is_empty() or scr.world.unit_at(at, 0, 2.0) >= 0:
				continue
			return px
	return Vector2.INF


## Meeresrauschen nur nah am Wasser (Mattis 26.12.2026): auf der Lichtung still, auf der Insel am Strand voll, mitten im
## Land leise; beim Verlassen wieder voll (Menü, Archipel).
func _sea_sound() -> void:
	await open()
	scr._sea_tick(1.0)
	eq(Audio.sea_level, 0.0, "Lichtung ohne Wasser: kein Meeresrauschen")
	scr.queue_free()
	await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"}], {"test": true, "karte": "insel"}, 7)
	await frames(3)
	var g: DGame = scr.game
	eq(g.karte, "insel", "Insel-Karte")
	var coast: Vector2 = Vector2.RIGHT * g.coast_at(1.0, 0.0)
	eq(scr.sea_near(coast), 1.0, "am Strand: Meeresrauschen voll")
	check(scr.sea_near(Vector2.ZERO) < scr.sea_near(coast), "in der Inselmitte leiser als am Strand")
	look_at(coast)
	scr._sea_tick(1.0)
	eq(Audio.sea_level, 1.0, "Blick auf den Strand: Meeresrauschen an")
	# Das Meer folgt der Küste: Wasser liegt überall draußen, aber nicht unter der Insel, und zeigt nach oben.
	var meer := (scr.world.find_child("Meer", true, false) as MeshInstance3D).mesh as ArrayMesh
	var orte: PackedVector3Array = meer.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var im_land := 0
	var verkehrt := 0
	for k in orte.size():
		im_land += int(g.shore(orte[k].x, orte[k].z) > 12.0)
		if k % 3 == 0:
			verkehrt += int((orte[k + 1] - orte[k]).cross(orte[k + 2] - orte[k]).y > 0.0)
	eq(im_land, 0, "Meer: kein Wasser mitten unter der Insel")
	eq(verkehrt, 0, "Meer: alle Dreiecke zeigen nach oben")
	var netz := meer.generate_triangle_mesh()
	var trocken := 0
	for k in 72:
		var strahl := Vector2.from_angle(TAU * (k + 0.37) / 72.0)
		for weit: float in [1.0, 6.0, 30.0, g.half]:
			var ort := strahl * (g.coast_at(strahl.x, strahl.y) + weit)
			trocken += int(netz.intersect_ray(Vector3(ort.x, 5.0, ort.y), Vector3.DOWN).is_empty())
	eq(trocken, 0, "Meer: draußen überall Wasser")
	scr.queue_free()
	scr = null
	await frames(2)
	eq(Audio.sea_level, 1.0, "nach dem Aufbau wieder voll (Menü, Archipel)")
	await open()


## Linksklick ins Leere schließt jede offene Tafel – Bauen, Schmuck, Handel, Gebäudekarte –, Ziehen nicht; das
## Rathaus ist per Linksklick anwählbar, auch oben am Dach (Mattis 26.12.2026).
func _click_close() -> void:
	await open()
	var g: DGame = scr.game
	var hud = scr.hud
	var hall: Dictionary = g.buildings.filter(func(b): return str(b.type) == "dorfplatz")[0]
	var c := Vector2(hall.x, hall.z)
	look_at(c + Vector2(0, 6))
	scr._mouse = true
	await frames(2)
	for h in [0.5, 3.0, 6.0]:
		scr._deselect()
		await _mouse_click(scr.world.screen_of(c, h))
		eq(hud.sel, int(hall.id), "Linksklick aufs Rathaus wählt es (%.1f m hoch)" % h)
	check(hud.prof_panel().size.x > 0.0 and not hud.selected().is_empty(), "die Karte des Rathauses ist offen")
	var empty := _free_ground(c)
	if check(empty.x < INF, "freier Boden vor dem Rathaus"):
		await _mouse_click(empty)
		eq(hud.sel, -1, "Linksklick ins Leere schließt die Karte des Rathauses")
		for which in ["bauen", "schmuck", "handel"]:
			await _mouse_click(hud.bar_rect(hud.slots.find(which)).get_center())
			var open_now: bool = hud.bm_open if which == "bauen" else (hud.pal_open if which == "schmuck" else hud.tr_open)
			check(open_now, "%s: Tafel offen" % which)
			var spot := _free_ground(c)
			if check(spot.x < INF, "%s: freier Boden neben der Tafel" % which):
				await _mouse_click(spot)
				check(not hud.bm_open and not hud.pal_open and not hud.tr_open, "%s: Linksklick ins Leere schließt die Tafel" % which)
				eq(hud.ghost, "", "%s: nichts in der Hand" % which)
	# Ziehen (Kamera schieben) ist kein Klick: Die Tafel bleibt offen.
	await _mouse_click(hud.bar_rect(hud.slots.find("bauen")).get_center())
	var spot2 := _free_ground(c)
	if spot2.x < INF:
		InputRouter.mouse_active = true
		InputRouter.pointer_moved.emit(spot2)
		InputRouter.mouse_active = false
		check(hud.bm_open, "nur Zeigen (ohne Loslassen ohne Ziehen) lässt die Tafel offen")
	scr._close_menu()
	InputRouter.mouse_active = false


## Rechtsklick wie die Maus: erst die Markierung unter dem Zeiger, dann gilt „Zurück“ oder der Ersatz dort.
func rclick(pos: Vector2) -> void:
	InputRouter.mouse_active = true
	InputRouter.mouse_pos = pos
	InputRouter.claim_pointer(&"")
	InputRouter.pointer_moved.emit(pos)
	var alt: StringName = InputRouter._pointer_alt if InputRouter._pointer_alt != &"" else &"back"
	press(alt)
	InputRouter.mouse_active = false


## Rechtsklick mit einem Gebäude am Zeiger bricht das Bauen ab und öffnet das Bau-Panel nicht wieder (Mattis
## 25.12.2026); Esc führt weiter ins Panel zurück.
func _right_drop() -> void:
	await open(7)
	var hud = scr.hud
	scr._mouse = true
	scr._choose(hud.slots.find("bauen"))
	check(hud.bm_open, "Bau-Panel offen")
	scr._choose_bm(0)
	check(hud.ghost != "", "Gebäude am Zeiger")
	check(not hud.bm_open, "das Panel gibt den Blick frei")
	var mid: Vector2 = hud.size * 0.5
	rclick(mid)
	eq(hud.ghost, "", "Rechtsklick: Bauen abgebrochen")
	check(not hud.bm_open, "Rechtsklick öffnet das Bau-Panel nicht")
	# Über der Leiste genauso.
	scr._choose(hud.slots.find("bauen"))
	scr._choose_bm(0)
	rclick(hud.bar_rect(0).get_center())
	eq(hud.ghost, "", "Rechtsklick über der Leiste: abgebrochen")
	check(not hud.bm_open, "und kein Panel")
	# Ohne Bauteil bleibt Rechtsklick „Zurück“.
	scr._choose(hud.slots.find("bauen"))
	check(hud.bm_open, "Panel wieder offen")
	rclick(hud.bar_rect(0).get_center())
	check(not hud.bm_open, "ohne Bauteil: Rechtsklick schließt das Panel wie Zurück")
	scr._mouse = false


## Jedes Schaf ist dort anklickbar, wo es gerade grast (nicht nur an seiner Stelle im Regelkern).
func _sheep_target() -> void:
	await open(7)
	var w = scr.world
	var n := 0
	for id in w._sheep_life:
		var lid := int(w._sheep_life[id])
		if not w.leben.gibt(lid):
			continue
		var o: Vector3 = w.leben.ort(lid)
		var t: Dictionary = w.target_at(Vector2(o.x, o.z), 1.2)
		if t.get("tk", "") == "n" and int(t.get("t", -1)) == int(id):
			n += 1
		else:
			check(false, "Schaf %d am Körper nicht getroffen (%s)" % [int(id), str(t)])
	check(n > 0, "Schafe am Körper anklickbar (%d)" % n)


## Mattis 25.12.2026 („präsenter, wie Civ 6“): Die Auswahlkarte ist unten links fest verankert, mit Bildnis, Namen und
## Knopfreihe; sie bewegt sich nie und verdeckt keine feste Fläche – für Gebäude wie für gewählte Figuren.
func _presence_card() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	scr._mouse = true
	var was: Vector2 = hud.size
	for win in [Vector2(1280, 720), Vector2(1366, 1024), Vector2(1152, 648)]:
		hud.size = win
		await frames(1)
		hud.size = win
		hud.sel = int(g.buildings[0].id)
		await frames(1)
		var p: Rect2 = hud.prof_panel()
		var room: float = hud.bar_rect(0).position.x - 28.0
		if room >= hud.PROF_SIZE.x:
			eq(p.end.y, hud.size.y - 14.0, "%s: Karte unten verankert" % str(win))
			check(p.size.x >= hud.PROF_SIZE.x and p.end.x <= hud.bar_rect(0).position.x - 14.0, "%s: so breit wie links Platz ist (%s)" % [str(win), str(p)])
		check(p.encloses(hud.prof_portrait()), "%s: Bildnis in der Karte" % str(win))
		for k in 4:
			var r: Rect2 = hud.prof_rect(k)
			check(p.encloses(r) and r.size.x >= 44.0 and r.size.y >= 44.0, "%s: Knopf %d groß genug und in der Karte" % [str(win), k])
		check(hud.layout_findings().is_empty(), "%s: Flächen sauber mit Karte: %s" % [str(win), str(hud.layout_findings())])
		hud.prof_hover = 0
		await frames(1)
		eq(hud.prof_panel(), p, "%s: Hover bewegt die Karte nicht" % str(win))
		hud.prof_hover = -1
		hud.sel = -1
		# Gewählte Figuren: dieselbe Karte am selben Ort.
		hud.units = [int(g.islanders[0].id)]
		await frames(1)
		eq(hud.prof_panel(), p, "%s: Figuren-Karte am selben Ort" % str(win))
		check(hud.covers(p.get_center()), "%s: die Karte verdeckt die Welt" % str(win))
		hud.units = []
	hud.size = was
	await frames(1)


## Mattis 25.12.2026: größere Herden auf der Heide, und jedes Schaf ist mit dem Finger (iPad) antippbar – auch weit
## herausgezoomt: Die Trefferfläche ist mindestens 44 pt groß.
func _sheep_touch() -> void:
	await open(7)
	var w = scr.world
	var g: DGame = scr.game
	var herds := {}
	for nd in g.nodes:
		if str(nd.kind) == "schaf":
			var pt := ""
			for i in g.patches.size():
				var p: Dictionary = g.patches[i]
				if str(p.kind) == "heide" and Vector2(nd.x, nd.z).distance_to(Vector2(p.x, p.z)) <= float(p.r):
					pt = str(i)
			herds[pt] = int(herds.get(pt, 0)) + 1
	var biggest := 0
	for k in herds:
		biggest = maxi(biggest, int(herds[k]))
	check(biggest >= int(g.cfg.biomes.heide.count) - 1, "eine richtige Herde je Heide (%s)" % str(herds))
	InputRouter.set_touch_mode(true)
	# Weit heraus: Ein Schaf ist dort nur ein paar Bildpunkte groß.
	var sheep: Dictionary = {}
	for id in w._sheep_life:
		if w.leben.gibt(int(w._sheep_life[id])):
			sheep = g.nodes[int(id)]
			break
	check(not sheep.is_empty(), "ein Schaf lebt")
	g._reveal(0, Vector2(sheep.x, sheep.z), 20.0)
	look_at(Vector2(sheep.x, sheep.z))
	w.cam_dist = 60.0
	w._place_camera(true)
	w.update(1.0, 0.05, true)
	var o: Vector3 = w.leben.ort(int(w._sheep_life[int(sheep.id)]))
	var sp: Vector2 = w.screen_of(Vector2(o.x, o.z), 0.0)
	var side = w.ground_at(sp + Vector2(21.0, 0.0))
	check(side != null, "Boden neben dem Schaf")
	if side != null:
		var reach: float = scr._touch_reach(side)
		var t: Dictionary = w.target_at(side, reach)
		check(t.get("tk", "") == "n" and str(g.nodes[int(t.t)].kind) == "schaf", "21 px neben dem Schaf: ein Schaf getroffen (%s)" % str(t))
		# Die Reichweite deckt immer mindestens 22 Bildpunkte am Boden (44 pt Trefferfläche).
		var px22 = w.ground_at(w.screen_of(side, 0.0) + Vector2(22.0, 0.0))
		check(px22 != null and reach >= side.distance_to(px22) - 0.01, "Finger reicht mindestens 22 px (%.1f m)" % reach)
	# Echtes Antippen: ein Freier gewählt, Tippen neben das Schaf schickt ihn zum Scheren.
	var free: Array = g.islanders.filter(func(i): return int(i.p) == 0 and str(i.task) == "idle" and not bool(i.hero))
	check(not free.is_empty(), "ein Freier")
	if not free.is_empty():
		await get_tree().create_timer(0.45).timeout
		scr._clear_units()
		scr._toggle_unit(int(free[0].id))
		w.update(1.0, 0.05, true)
		o = w.leben.ort(int(w._sheep_life[int(sheep.id)]))
		await _tap(w.screen_of(Vector2(o.x, o.z), 0.0) + Vector2(14.0, 0.0))
		var isl: Dictionary = g.islander(int(free[0].id))
		check(str(isl.tk) == "n" and int(isl.t) >= 0 and str(g.nodes[int(isl.t)].kind) == "schaf", "angetippt: er geht zu einem Schaf (%s %s)" % [str(isl.tk), str(isl.t)])
	InputRouter.set_touch_mode(false)


## Mausereignis wie vom System (geht durch den InputRouter).
func _mouse_ev(pos: Vector2, button := 0, down := false) -> void:
	var ev: InputEvent
	if button == 0:
		ev = InputEventMouseMotion.new()
	else:
		var mb := InputEventMouseButton.new()
		mb.button_index = button
		mb.pressed = down
		ev = mb
	ev.position = pos
	ev.global_position = pos
	# Direkt an den Router (wie mouse_test); zwischen den Schritten vergeht kein Bild, sonst sähe _box_tick die Taste
	# (ohne echtes Fenster nie gedrückt) schon als losgelassen.
	InputRouter._input(ev)


## Auswahlrahmen per Maus (Mattis 25.12.2026, „wie Windows“): Linksziehen zieht ihn auf und wählt beim Loslassen;
## ein Klick ohne Ziehen bleibt ein Klick (ins Leere: abwählen); die Kamera fährt dabei nicht.
func _marquee() -> void:
	await open(7)
	var hud = scr.hud
	var kam = scr.steuerung.kam
	InputRouter.set_touch_mode(false)
	scr._mouse = true
	await frames(2)
	# Start auf freiem Boden oben links (auf einem Ziel würde der Druck das Ziel meinen, nicht den Rahmen).
	var a := Vector2(40, 90)
	for k in 40:
		var cand := Vector2(40 + (k % 8) * 24, 80 + (k / 8) * 24)
		if not scr._no_ground_click(cand):
			a = cand
			break
	var b: Vector2 = hud.size - Vector2(40, 170)
	var at0: Vector2 = kam.at
	_mouse_ev(a)
	_mouse_ev(a, MOUSE_BUTTON_LEFT, true)
	for k in 6:
		_mouse_ev(a.lerp(b, (k + 1) / 6.0))
	check(hud.box.size != Vector2.ZERO, "Ziehen zeigt den Rahmen")
	_mouse_ev(b, MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(hud.units.size() >= 3, "der Rahmen wählt mehrere (%d)" % hud.units.size())
	eq(hud.box, Rect2(), "Rahmen weg")
	check(kam.at.distance_to(at0) < 0.01, "die Kamera blieb stehen")
	# Ein Klick ohne Ziehen ins Leere wählt ab, ein Rahmen entsteht nicht.
	var empty_w := _empty_spot(scr.game.players[0].start + Vector2(10, 6))
	check(empty_w != Vector2.INF, "freie Stelle gefunden")
	var empty: Vector2 = scr.world.screen_of(empty_w, 0.0)
	_mouse_ev(empty)
	_mouse_ev(empty, MOUSE_BUTTON_LEFT, true)
	_mouse_ev(empty + Vector2(3, 2))
	_mouse_ev(empty + Vector2(3, 2), MOUSE_BUTTON_LEFT, false)
	await frames(2)
	eq(hud.box, Rect2(), "kurzes Zittern ist kein Rahmen")
	eq(hud.units.size(), 0, "Klick ins Leere wählt ab")
	scr._clear_units()


## Mauer ziehen (Mattis 25.12.2026): Mit der Maus drücken, ziehen, loslassen setzt eine ganze Reihe, mit Vorschau und
## Gesamtkosten; am Finger tippt man Anfang und Ende.
func _wall_drag() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	g.players[0].res = [400, 400, 400, 400, 400]
	var a: Vector2 = g.players[0].start + Vector2(12, -14)
	for nd in g.nodes:
		if Vector2(nd.x, nd.z).distance_to(a + Vector2(8, 0)) < 12.0:
			nd.left = 0
	scr.world.sync()
	look_at(a + Vector2(8, 0))
	InputRouter.set_touch_mode(false)
	scr._mouse = true
	scr._choose_bm(hud.bm_index("palisade"))
	if not eq(hud.ghost, "palisade", "Palisade am Zeiger"):
		return
	var walls0 := g.buildings.filter(func(b): return str(b.type) == "palisade").size()
	var wood0 := int(g.players[0].res[0])
	var pa: Vector2 = scr.world.screen_of(a + Vector2(2, 0), 0.0)
	var pb: Vector2 = scr.world.screen_of(a + Vector2(16, 0), 0.0)
	_mouse_ev(pa)
	await frames(2)
	_mouse_ev(pa, MOUSE_BUTTON_LEFT, true)
	for k in 6:
		_mouse_ev(pa.lerp(pb, (k + 1) / 6.0))
		await frames(1)
	await frames(2)
	check(hud.line_n >= 3, "beim Ziehen: eine Reihe in der Vorschau (%d)" % hud.line_n)
	var per: int = int(g.cost_of("palisade")[0])
	eq(int(hud.line_cost[0]), per * hud.line_n, "Gesamtkosten der Reihe")
	var n: int = hud.line_n
	_mouse_ev(pb, MOUSE_BUTTON_LEFT, false)
	await frames(2)
	var walls1 := g.buildings.filter(func(b): return str(b.type) == "palisade").size()
	eq(walls1 - walls0, n, "Loslassen setzt die ganze Reihe")
	eq(int(g.players[0].res[0]), wood0 - per * n, "bezahlt: alle Abschnitte")
	eq(hud.line_n, 0, "danach keine Vorschau mehr")
	# Finger: Anfang tippen, Ende tippen.
	scr._stop_ghost()
	InputRouter.set_touch_mode(true)
	scr._mouse = false
	var c := a + Vector2(0, 8)
	for nd in g.nodes:
		if Vector2(nd.x, nd.z).distance_to(c + Vector2(6, 0)) < 10.0:
			nd.left = 0
	scr._choose_bm(hud.bm_index("palisade"))
	scr._finger_at = c + Vector2(2, 0)
	await frames(2)
	press(&"accept")
	await frames(1)
	scr._finger_at = c + Vector2(12, 0)
	await frames(2)
	eq(hud.line_n, 3, "Finger: die Reihe zwischen den zwei Tipps (%d)" % hud.line_n)
	press(&"accept")
	await frames(2)
	eq(g.buildings.filter(func(b): return str(b.type) == "palisade").size() - walls1, 3, "Finger: zweiter Tipp setzt sie")
	scr._stop_ghost()
	InputRouter.set_touch_mode(false)


## Angriff wird angezeigt (Mattis 25.12.2026): Zieht ein Trupp aufs eigene Dorf, steht der Alarm fest unter dem
## Vorrat und ein roter Ring auf der Minikarte; Antippen fährt die Kamera hin; danach verschwindet er wieder.
func _raid_alarm() -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"}], {"test": true, "wild": "mittel"}, 7)
	await frames(3)
	var hud = scr.hud
	var g: DGame = scr.game
	if not check(not g.camps.is_empty(), "ein Räuberlager in der Welt"):
		return
	check(not hud.alarm_on(), "ohne Anlass kein Alarm")
	var c: Dictionary = g.camps[0]
	var home: Vector2 = g.players[0].start
	c.pt = 0
	c.pb = false
	c.px = home.x + 18.0
	c.pz = home.y + 6.0
	c.next = g.tick + 100000
	await frames(2)
	check(hud.alarm_on(), "ein Trupp nah am Dorf: Alarm")
	var r: Rect2 = hud.ALARM
	check(Rect2(Vector2.ZERO, hud.size).encloses(r) and r.size.y >= 44.0, "Alarm im Bild, groß genug zum Tippen")
	check(hud.covers(r.get_center()), "ein Tipp auf den Alarm gilt nicht der Welt")
	check(hud.layout_findings().is_empty(), "Flächen sauber mit Alarm: %s" % str(hud.layout_findings()))
	check(hud.map_rect().has_point(hud.world_to_map(hud.alarm.at)), "die Stelle liegt auf der Minikarte")
	check(Vector2(hud.alarm.at).distance_to(Vector2(c.px, c.pz)) < 3.0, "der Alarm zeigt, wo der Trupp ist")
	var kam = scr.steuerung.kam
	var at: Vector2 = hud.alarm.at
	click(r.get_center())
	for k in 90:
		await frames(1)
	check(kam.at.distance_to(at) < 3.0, "Antippen fährt die Kamera hin (%s)" % str(kam.at))
	eq(hud.ALARM, r, "der Alarm steht fest")
	# Weg vom Dorf: der Alarm verklingt.
	c.pt = -1
	c.px = float(c.x)
	c.pz = float(c.z)
	hud.alarm.t = 0.05
	await get_tree().create_timer(0.25).timeout
	await frames(2)
	check(not hud.alarm_on(), "ohne Kampf verschwindet der Alarm")
	# Ein Treffer an einer eigenen Mauer meldet sich auch.
	var w := g._add_building("palisade", 0, home.x + 14.0, home.y, 0, true)
	await frames(2)
	var buttons := [hud.ALARM, hud.map_rect(), hud.idle_rect()]
	var hp := int(w.hp)
	g._hit_wall(int(w.id), 30, 0)
	await frames(1)
	check(hud.alarm_on() and Vector2(hud.alarm.at).distance_to(Vector2(w.x, w.z)) < 0.1, "Mauertreffer: Alarm an der Mauer")
	# Der Treffer ist zu sehen: Zucken, Aufblitzen, eine Leiste mit dem Rest. Nach kurzer Zeit ist alles wieder weg.
	var wd = scr.world
	var key := "b%d" % int(w.id)
	var body: MeshInstance3D = wd._built[int(w.id)].body
	check(wd.treffer.has_bar(key), "Leiste über der getroffenen Mauer")
	check(absf(float(wd.treffer._bars[key].to) - float(hp - 30) / float(g.btype(w).hp)) < 0.001, "sie zeigt den Rest")
	check(body.material_overlay != null, "die Mauer blitzt auf")
	check([hud.ALARM, hud.map_rect(), hud.idle_rect()] == buttons, "in der Oberfläche verrutscht nichts")
	for k in 60:
		wd._treffer_tick(0.1)
	check(not wd.treffer.has_bar(key) and body.material_overlay == null and body.rotation == Vector3.ZERO, "danach steht sie wie zuvor")
	# „Bewegung reduzieren“: kein Zucken.
	wd.reduced = true
	wd._treffer_tick(0.0)
	g._hit_wall(int(w.id), 30, 0)
	eq(wd.treffer.value(key), 0.0, "ruhig bei reduzierter Bewegung")
	check(wd.treffer.has_bar(key), "die Leiste bleibt")
	wd.reduced = false
	# Auch der Trupp und ein getroffener Wächter zeigen es; fällt die Mauer, geht ihre Leiste mit.
	c.merge({"px": home.x + 16.0, "pz": home.y, "pt": 0, "pm": 2, "php": 200}, true)
	wd.camp_hit(int(c.id), true)
	check(wd.treffer.has_bar("c%d" % int(c.id)), "Leiste über dem Trupp")
	var guard: Dictionary = g.islanders.filter(func(i): return int(i.p) == 0)[0]
	wd.guard_hit(int(guard.id))
	check(wd.treffer.has_bar("f%d" % int(guard.id)), "Leiste über dem Wächter")
	g._hit_wall(int(w.id), 100000, 0)
	check(not wd.treffer.has_bar(key), "gefallene Mauer: keine Leiste mehr")
	await frames(3)


## Freie Insulaner in der Kopfleiste (Mattis 25.12.2026): Antippen wählt reihum einen, der nichts zu tun hat, und fährt
## die Kamera zu ihm; Maus, Finger und Controller (Stick drücken) gleich.
func _idle_button() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	var r: Rect2 = hud.idle_rect()
	check(r.size.x >= 44.0 and r.size.y >= 44.0, "Knopf groß genug (%s)" % str(r.size))
	var free: Array = g.islanders.filter(func(i): return int(i.p) == 0 and str(i.task) == "idle" and not bool(i.get("hero", false)))
	check(free.size() >= 2, "zwei frei (%d)" % free.size())
	var seen := {}
	for k in free.size():
		click(r.get_center())
		eq(hud.units.size(), 1, "ein Freier gewählt")
		if hud.units.size() == 1:
			var isl := g.islander(int(hud.units[0]))
			eq(str(isl.task), "idle", "er hat nichts zu tun")
			seen[int(hud.units[0])] = true
	eq(seen.size(), free.size(), "reihum alle Freien")
	click(r.get_center())
	check(seen.has(int(hud.units[0])), "dann wieder von vorn")
	eq(hud.idle_rect(), r, "der Knopf steht fest")
	# Controller: Stick drücken.
	scr._clear_units()
	press(&"volk", 0)
	eq(hud.units.size(), 1, "Controller wählt einen Freien")
	scr._clear_units()
	# Finger: Antippen.
	InputRouter.set_touch_mode(true)
	await get_tree().create_timer(0.45).timeout
	await _tap(r.get_center())
	eq(hud.units.size(), 1, "Finger wählt einen Freien")
	scr._clear_units()
	InputRouter.set_touch_mode(false)
	await get_tree().create_timer(0.45).timeout


## Der Bau-Geist liegt nie unter dem Nebel (Mattis 25.12.2026): nach dem Nebelnetz gezeichnet, ohne Tiefentest.
func _ghost_over_fog() -> void:
	await open(7)
	var w = scr.world
	check(w._ghost_mat.render_priority > w._fog_mat.render_priority, "Geist nach dem Nebel gezeichnet")
	check(w._ghost_mat.no_depth_test, "Geist ohne Tiefentest")
	check((w._ghost_ring.material_override as StandardMaterial3D).render_priority > w._fog_mat.render_priority, "Ring ebenso")
	# Bäume ragen nicht aus dem Nebel: Kulisse und Quellen im nie gesehenen Land sind verborgen, im erkundeten sichtbar.
	var g: DGame = scr.game
	var hidden := 0
	var wrong := 0
	for e in w._veil:
		var wait: PackedInt32Array = e.wait
		for k in (e.xf as Array).size():
			if int(e.cell[k]) < 0:
				continue
			var o: Vector3 = (e.xf[k] as Transform3D).origin
			var shown: bool = not wait.has(k)
			# Gezeichnet wird genau, was erkundet und nicht zugebaut ist.
			if g.explored(0, o.x, o.z) != shown or (w._node_used[e.mm] as Dictionary).has(k) != (shown and int(e.cov[k]) == 0):
				wrong += 1
			if not shown:
				hidden += 1
	check(hidden > 100, "Kulisse im Nebel verborgen (%d)" % hidden)
	for pr in w.props:
		var at: Vector2 = pr.at
		if not g.explored(0, at.x, at.y):
			check(not (pr.node as MeshInstance3D).visible, "Fundstück im Nebel verborgen")
			break
	eq(wrong, 0, "verborgen genau im nie gesehenen Land")
	var trees_hidden := 0
	var trees_wrong := 0
	for nd in g.nodes:
		if str(nd.kind) == "tree":
			var dark := not g.explored(0, float(nd.x), float(nd.z))
			if dark:
				trees_hidden += 1
			if dark != w._node_veiled.has(int(nd.id)):
				trees_wrong += 1
	check(trees_hidden > 0, "es gibt Bäume im Nebel (%d)" % trees_hidden)
	eq(trees_wrong, 0, "Bäume genau im nie gesehenen Land verborgen")


## Steine und Bewuchs unter einem Weg verschwinden und kommen zurück, wenn der Weg weicht (Mattis 25.12.2026).
func _stones_under_paths() -> void:
	await open(7)
	var w = scr.world
	var g: DGame = scr.game
	g.players[0].res = [999, 999, 999, 999, 999]
	var hit := {}
	for e in w._veil:
		for k in (e.xf as Array).size():
			if int(e.cell[k]) < 0 or (e.wait as PackedInt32Array).has(k):
				continue
			var o: Vector3 = (e.xf[k] as Transform3D).origin
			var c := g.path_cell(o.x, o.z)
			if hit.is_empty() and g.why_not_path(0, "pflaster", c.x, c.y) == "":
				hit = {"e": e, "k": k, "c": c}
	check(not hit.is_empty(), "ein Stück Bewuchs auf erkundetem, bepflasterbarem Boden")
	if hit.is_empty():
		return
	# Fensterscheiben tragen das Zeichen für Licht am Abend (Alpha 0,55 bis 0,75), das Haus das Material dazu.
	var saal: MeshInstance3D = w._built[int(g.buildings[0].id)].body
	check(saal.material_override == w.Dekor.material_abend(), "fertige Häuser tragen das Abend-Material")
	var scheiben := 0
	for c in (saal.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
		scheiben += int(c.a > 0.55 and c.a < 0.75)
	check(scheiben > 0, "das Haupthaus hat Fenster, die abends leuchten (%d Ecken)" % scheiben)
	g.cmd(0, "path", ["pflaster", hit.c.x, hit.c.y])
	w.sync()
	eq(int(hit.e.cov[hit.k]), 1, "unter dem Weg verborgen")
	check(not (w._node_used[hit.e.mm] as Dictionary).has(hit.k), "und nicht mehr gezeichnet")
	g.cmd(0, "raze", ["w", hit.c.x, hit.c.y])
	w.sync()
	eq(int(hit.e.cov[hit.k]), 0, "Weg weg: wieder da")
	check((w._node_used[hit.e.mm] as Dictionary).has(hit.k), "und wieder gezeichnet")
	for e in w.RARE.fels:
		check(not (str(e[0]) in w.DECO_TALL), "im Felsland keine Zier-Findlinge, nur Flaches (große Brocken sind abbaubar): %s" % e[0])


## Zweck je Gebäude (Mattis 25.12.2026): Jedes baubare Gebäude hat einen Satz in dorf.json; das Bau-Panel zeigt ihn in
## einer festen Infozeile für die Wahl (Maus, Tasten, Finger), die Plakette beim Platzieren und jede Profilkarte.
func _building_info() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	for row in hud.menu:
		for type in row:
			check(hud.info_of(str(type)) != "", "%s hat einen Zweck" % type)
	scr._mouse = false
	scr._choose(hud.slots.find("bauen"))
	var rects: Array = []
	for i in DHud.BM_PAGE:
		rects.append(hud.bm_rect(i))
	hud.bm_sel = 1
	eq(hud.bm_info_type(), hud.bm_kind(1), "die Infozeile erklärt die Wahl")
	var ir: Rect2 = hud.bm_info_rect()
	check(hud.bm_panel().encloses(ir), "Infozeile im Panel")
	for i in rects.size():
		check(not ir.intersects(rects[i]), "Infozeile verdeckt keinen Platz (%d)" % i)
	hud.bm_hover = 3
	eq(hud.bm_info_type(), hud.bm_kind(3), "unter der Maus: dieses")
	hud.bm_hover = -1
	check(hud.layout_findings().is_empty(), "Flächen sauber %s" % str(hud.layout_findings()))
	scr._choose_bm(1)
	check(hud.ghost_house(), "Gebäude am Zeiger")
	check(Rect2(Vector2.ZERO, hud.size).encloses(hud.ghost_info_rect()), "Plakette im Bild")
	for r in [DHud.STOCK, DHud.FOLK]:
		check(not hud.ghost_info_rect().intersects(r), "Plakette verdeckt die Kopfleiste nicht")
	scr._stop_ghost()
	scr._choose(hud.slots.find("bauen"))
	for i in rects.size():
		eq(hud.bm_rect(i), rects[i], "Plätze stehen fest (%d)" % i)
	scr._close_menu()


## Reiter im Bau-Panel (Kern 6, 56 Gebäude): Jede Art hat links ihren Reiter; ein Klick schlägt ihn auf. Panel und
## Plätze stehen fest, jedes Gebäude aus dorf.json ist in seinem Reiter zu sehen und zu wählen.
func _build_tabs() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	g.players[0].res = [99, 99, 99, 99, 99]
	click(hud.bar_rect(hud.slots.find("bauen")).get_center())
	check(hud.bm_open, "Reiter: Bau-Panel offen")
	var panel: Rect2 = hud.bm_panel()
	var rects: Array = []
	for i in DHud.BM_PAGE:
		rects.append(hud.bm_rect(i))
	var seen := {}
	for row in hud.menu.size():
		var n: int = (hud.menu[row] as Array).size()
		check(n > 0 and n <= DHud.BM_PAGE, "%s passt in sein Raster (%d)" % [DHud.BM_KINDS[row], n])
		var head: Rect2 = hud.bm_head(row)
		check(panel.encloses(head) and head.size.x >= 44.0 and head.size.y >= 44.0, "Reiter %d im Panel und groß genug" % row)
		check(not head.intersects(rects[0]) and not head.intersects(hud.bm_info_rect()), "Reiter %d verdeckt nichts" % row)
		click(head.get_center())
		eq(hud.bm_tab, row, "Klick schlägt Reiter %d auf" % row)
		eq(hud.bm_panel(), panel, "das Panel steht (%d)" % row)
		for col in n:
			var i: int = row * DHud.BM_PAGE + col
			seen[hud.bm_kind(i)] = true
			check(panel.encloses(hud.bm_rect(i)), "%s im Panel" % hud.bm_kind(i))
			eq(hud.bm_hit(hud.bm_rect(i).get_center()), i, "%s zu sehen und zu treffen" % hud.bm_kind(i))
	for type in g.cfg.buildings:
		if str(type) != "dorfplatz":
			check(seen.has(str(type)), "%s steht im Bau-Panel" % type)
	for i in DHud.BM_PAGE:
		eq(hud.bm_rect(i), rects[i], "Platz %d steht fest" % i)
	check(hud.layout_findings().is_empty(), "Reiter: Flächen sauber %s" % str(hud.layout_findings()))
	# Ein Gebäude aus einem späteren Reiter: Klick auf den Reiter, dann auf den Platz.
	click(hud.bm_head(DHud.BM_KINDS.find("militaer")).get_center())
	click(hud.bm_rect(hud.bm_index("zeughaus")).get_center())
	eq(hud.ghost, "zeughaus", "Klick im Reiter Militär nimmt das Zeughaus")
	scr._stop_ghost()
	# Mit Tasten: Die Wahl in einem anderen Reiter schlägt ihn auf.
	hud.bm_open = true
	hud.bm_sel = hud.bm_index("signalturm")
	eq(hud.bm_tab, DHud.BM_KINDS.find("befestigung"), "die Wahl schlägt ihren Reiter auf")
	scr._close_menu()


## Reiter der Schmucktafel (Kern 6, 99 Teile): je Gruppe ein Reiter, in jeder der Abriss am letzten Platz. Tafel und
## Plätze stehen fest, jedes Teil aus dorf.json ist in seinem Reiter zu sehen und zu treffen.
func _decor_tabs() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	g.players[0].res = [99, 99, 99, 99, 99]
	click(hud.bar_rect(hud.slots.find("schmuck")).get_center())
	check(hud.pal_open, "Reiter: Schmucktafel offen")
	var panel: Rect2 = hud.pal_panel()
	var cells: Array = []
	for i in DHud.PAL_PAGE:
		cells.append(hud.pal_rect(i))
	eq(hud.palette.size(), hud.pal_tabs.size() * DHud.PAL_PAGE, "je Reiter eine volle Seite")
	var seen := {}
	for row in hud.pal_tabs.size():
		var head: Rect2 = hud.pal_head(row)
		check(panel.encloses(head) and head.size.x >= 44.0 and head.size.y >= 44.0, "Reiter %d im Panel und groß genug" % row)
		check(not head.intersects(cells[0]), "Reiter %d verdeckt keinen Platz" % row)
		click(head.get_center())
		eq(hud.pal_tab, row, "Klick schlägt Reiter %d auf" % row)
		eq(hud.pal_panel(), panel, "die Tafel steht (%d)" % row)
		eq(str(hud.palette[(row + 1) * DHud.PAL_PAGE - 1]), "abriss", "Abriss am letzten Platz (%d)" % row)
		for k in DHud.PAL_PAGE:
			var i: int = row * DHud.PAL_PAGE + k
			var t := str(hud.palette[i])
			if t == "" or t == "abriss":
				continue
			seen[t] = true
			eq(hud.pal_hit(hud.pal_rect(i).get_center()), i, "%s zu sehen und zu treffen" % t)
	for t in g.cfg.decor:
		check(seen.has(str(t)), "%s steht in der Schmucktafel" % t)
	for i in DHud.PAL_PAGE:
		eq(hud.pal_rect(i), cells[i], "Platz %d steht fest" % i)
	check(hud.layout_findings().is_empty(), "Schmuck-Reiter: Flächen sauber %s" % str(hud.layout_findings()))
	# Klick auf ein Teil eines späteren Reiters nimmt es an den Zeiger.
	var fest: int = hud.pal_tabs.find("fest")
	click(hud.pal_head(fest).get_center())
	click(hud.pal_rect(hud.palette.find("banner")).get_center())
	eq(hud.ghost, "banner", "Klick im Reiter Fest nimmt das Banner")
	scr._stop_ghost()
	# Mit Tasten: runter über die letzte Reihe in den nächsten Reiter.
	hud.pal_open = true
	hud.pal_sel = hud.palette.find("pergola")
	eq(hud.pal_tab, hud.pal_tabs.find("garten"), "die Wahl schlägt ihren Reiter auf")
	for k in DHud.PAL_ROWS:
		hud.pal_move(0, 1)
	check(hud.pal_tab != hud.pal_tabs.find("garten"), "runter: weiter in den nächsten Reiter")
	hud.pal_open = false
	hud.pal_sel = -1


## Zweimal auf die Minikarte (Mattis 26.12.2026: Absturz nach zweimal Tippen): mit Maus, Doppelklick und Finger, an
## Ecken und Mitte, schnell hintereinander und während die Kamera noch fährt, mit offenem Alarm, Schmucktafel,
## Bau-Panel, Gebäudekarte und gewählten Leuten. Danach steht der Blick auf einem gültigen Punkt der Lichtung, die
## Fahrt endet, und es gibt keinen Skriptfehler (der Lauf prüft das Log).
func _map_twice() -> void:
	await open(7)
	var hud = scr.hud
	var g: DGame = scr.game
	var kam = scr.steuerung.kam
	var r: Rect2 = hud.map_rect()
	var pts := [r.get_center(), r.position + Vector2(1, 1), r.end - Vector2(1, 1), Vector2(r.position.x + 1, r.end.y - 1),
		r.position - Vector2(3, 3)]
	for mode in ["frei", "alarm", "schmuck", "bauen", "gebaeude", "leute"]:
		match mode:
			"alarm":
				hud.alarm_ping(Vector2(20, -15))
			"schmuck":
				scr._choose(hud.slots.find("schmuck"))
			"bauen":
				scr._close_menu()
				scr._choose(hud.slots.find("bauen"))
			"gebaeude":
				scr._close_menu()
				scr._select(int(g.buildings[0].id))
			"leute":
				scr._select(-1)
				hud.units = g.islanders.filter(func(i): return int(i.p) == 0).map(func(i): return int(i.id))
		for p in pts:
			# Zweimal sofort (dasselbe Bild), dann noch einmal mitten in der Fahrt.
			click(p)
			click(p)
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.double_click = true
			e.position = p
			scr.steuerung._input(e)
			await frames(2)
			click(p)
			await frames(2)
			var t := InputEventScreenTouch.new()
			t.pressed = true
			t.double_tap = true
			t.position = p
			scr.steuerung._input(t)
			check(kam.at.is_finite() and kam.now_at.is_finite() and is_finite(kam.now_dist), "%s: Blick gültig nach zweimal Tippen" % mode)
			check(kam.at.length() <= g.play_r + 0.01, "%s: Ziel auf der Lichtung (%.1f)" % [mode, kam.at.length()])
		# Eine Fahrt dauert höchstens 1,1 s; ohne Fenster laufen die Bilder schneller, darum nach Uhrzeit warten.
		var t0 := Time.get_ticks_msec()
		while not kam._ride.is_empty() and Time.get_ticks_msec() - t0 < 3000:
			await frames(1)
		check(kam._ride.is_empty(), "%s: die Fahrt endet" % mode)
	hud.units = []
	scr._close_menu()
	# Ungültige Werte führen nirgends hin, statt den Blick zu verderben.
	var before: Vector2 = kam.at
	kam.ride_to(Vector2(NAN, 0.0))
	eq(kam.at, before, "ungültiges Ziel: keine Fahrt")
	check(hud.map_to_world(Vector2(INF, 3.0)).is_finite(), "Minikarte: ungültiger Punkt bleibt endlich")
	var edge: Vector2 = hud.map_to_world(r.position - Vector2(500, 500))
	check(edge.is_finite() and edge.length() <= hud.map_span() * 1.5, "Minikarte: Punkt daneben zählt als Rand")


## Minikarte (Mattis 25.12.2026): oben rechts, fest, verdeckt nichts; Antippen oder Klicken fährt die Kamera hin.
func _minimap() -> void:
	await open(7)
	var hud = scr.hud
	var kam = scr.steuerung.kam
	var r: Rect2 = hud.map_rect()
	check(Rect2(Vector2.ZERO, hud.size).encloses(r.grow(5.0)), "Minikarte im Bild")
	check(r.size.x >= 44.0 and r.size.y >= 44.0, "groß genug für den Finger")
	check(hud.layout_findings().is_empty(), "Flächen sauber %s" % str(hud.layout_findings()))
	check(hud.covers(r.get_center()), "ein Klick auf die Karte gilt nicht der Welt")
	# Ganz oben rechts in der Ecke (Mattis 25.12.2026); die Nachbarn stehen darunter, auf 720p, iPad und schmal.
	var keep: Vector2 = hud.size
	for sz in [Vector2(1280, 720), Vector2(1366, 1024), Vector2(1152, 648)]:
		hud.size = sz
		var m: Rect2 = hud.map_rect()
		check(is_equal_approx(m.end.x, sz.x - 14.0) and is_equal_approx(m.position.y, 12.0), "Minikarte in der Ecke oben rechts (%s)" % str(sz))
		for k in 3:
			var n: Rect2 = hud.neighbour_rect(k)
			check(not n.intersects(m.grow(5.0)) and Rect2(Vector2.ZERO, sz).encloses(n), "Nachbar %d unter der Karte im Bild (%s)" % [k, str(sz)])
			for j in hud.slots.size():
				check(not n.intersects(hud.bar_rect(j)), "Nachbar %d nicht über der Leiste" % k)
		check(not m.intersects(hud.WAPPEN) and not m.intersects(hud.WEHR), "Karte frei von der Kopfleiste (%s)" % str(sz))
	hud.size = keep
	var want: Vector2 = scr.game.players[0].start + Vector2(20, 12)
	var px: Vector2 = hud.world_to_map(want)
	check(hud.map_to_world(px).distance_to(want) < 0.01, "Karte und Welt rechnen gleich")
	click(px)
	await frames(2)
	check(kam.at.distance_to(want) < 0.5, "Klick fährt die Kamera hin (%s)" % str(kam.at))
	await frames(2)
	eq(hud.map_rect(), r, "die Karte steht fest")
	InputRouter.set_touch_mode(true)
	await get_tree().create_timer(0.45).timeout
	var want2: Vector2 = scr.game.players[0].start + Vector2(-15, 6)
	await _tap(hud.world_to_map(want2))
	check(kam.at.distance_to(want2) < 0.5, "Antippen fährt die Kamera hin")
	InputRouter.set_touch_mode(false)
	await get_tree().create_timer(0.45).timeout


func _tap(pos: Vector2) -> void:
	_finger(pos, true)
	_finger(pos, false)
	scr._aim()
	await get_tree().create_timer(0.45).timeout


## Finger (Handy, Tablet, Browser): erst zeigen, dann bestätigen; Ziehen fährt die Kamera; zwei Finger zoomen.
func _touch_play() -> void:
	await open(7)
	var g: DGame = scr.game
	var tree := nearest("tree")
	look_at(Vector2(tree.x, tree.z))
	var px: Vector2 = scr.world.screen_of(Vector2(tree.x, tree.z), 1.0)
	await _tap(px)
	check(InputRouter.touch_mode and scr.hud.finger, "Finger erkannt: Fingerknöpfe statt Tastenhinweise")
	eq(scr.hud.hover, {"tk": "n", "t": int(tree.id)}, "erstes Tippen zeigt den Baum")
	eq(g.workers_at("n", int(tree.id), 0), 0, "erstes Tippen schickt noch niemanden")
	await _tap(px)
	eq(g.workers_at("n", int(tree.id), 0), 1, "zweites Tippen schickt einen Insulaner")
	# Abrufen über den festen Fingerknopf.
	var xi := DHud.FINGER_CMDS.find(&"x")
	check(scr.hud.finger_shown(xi), "Knopf „Abrufen“ ist da, solange ein Ziel gezeigt ist")
	var xr: Rect2 = scr.hud.finger_rect(xi)
	await _tap(xr.get_center())
	eq(g.workers_at("n", int(tree.id), 0), 0, "Fingerknopf ruft ihn zurück")
	eq(scr.hud.finger_rect(xi), xr, "der Knopf steht fest")
	# Ziehen fährt die Kamera und schickt nie.
	var cam: Vector2 = scr.world.view_kam(0).at
	_finger(px, true)
	for k in 6:
		_finger_drag(px + Vector2(-k * 30.0, 0), px + Vector2(-(k + 1) * 30.0, 0))
	_finger(px + Vector2(-180, 0), false)
	await frames(2)
	check(scr.world.view_kam(0).at.distance_to(cam) > 1.0, "ein Finger ziehen fährt die Kamera")
	eq(g.workers_at("n", int(tree.id), 0), 0, "Ziehen schickt niemanden")
	# Zwei Finger: Zoom.
	await get_tree().create_timer(0.45).timeout
	var dist: float = scr.world.view_kam(0).dist
	var mid: Vector2 = scr.hud.size * 0.5
	_finger(mid - Vector2(60, 0), true, 0)
	_finger(mid + Vector2(60, 0), true, 1)
	for k in 5:
		_finger_drag(mid + Vector2(60 + k * 20, 0), mid + Vector2(80 + k * 20, 0), 1)
	_finger(mid + Vector2(160, 0), false, 1)
	_finger(mid - Vector2(60, 0), false, 0)
	await frames(2)
	check(scr.world.view_kam(0).dist < dist - 0.5, "zwei Finger auseinander zoomen heran")
	# Bauen wie Clash of Clans: Tippen und Ziehen verschieben nur das Bauteil, erst das Häkchen baut, X verwirft.
	await get_tree().create_timer(0.45).timeout
	g.players[0].res = [60, 60, 60, 60, 60]
	await _tap(scr.hud.bar_rect(scr.hud.slots.find("bauen")).get_center())
	check(scr.hud.bm_open, "Tippen auf Bauen öffnet das Bau-Panel")
	var bi := DHud.FINGER_CMDS.find(&"back")
	check(scr.hud.finger_shown(bi), "Zurück-Knopf schließt das Panel")
	check(not scr.hud.finger_rect(bi).intersects(scr.hud.bm_panel()), "das Panel lässt die Fingerknöpfe frei")
	# Langes Drücken: Tooltip, aber nichts in die Hand; kurzes Tippen danach wählt wie gewohnt.
	var lp: Vector2 = scr.hud.bm_rect(scr.hud.bm_index("lager")).get_center()
	_finger(lp, true)
	await get_tree().create_timer(DHud.BM_TIP_LONG + 0.25).timeout
	eq(scr.hud.bm_tip, scr.hud.bm_index("lager"), "langes Drücken zeigt den Tooltip")
	_finger(lp, false)
	eq(scr.hud.ghost, "", "nach langem Drücken nichts in der Hand")
	check(scr.hud.bm_open, "das Panel bleibt offen")
	await get_tree().create_timer(0.45).timeout
	eq(scr.hud.bm_tip, -1, "Finger weg: Tooltip weg")
	await _tap(scr.hud.bm_rect(scr.hud.bm_index("huette")).get_center())
	eq(scr.hud.ghost, "huette", "Tippen auf den Platz der Hütte nimmt sie in die Hand")
	check(not scr.hud.bm_open, "das Panel gibt den Blick frei")
	var ai := DHud.FINGER_CMDS.find(&"accept")
	check(scr.hud.finger_shown(ai), "Häkchen ist da, solange ein Bauteil in der Hand ist")
	check(scr.hud.finger_rect(ai).size.x >= 44.0 and scr.hud.finger_rect(ai).size.y >= 44.0, "Häkchen mindestens 44 Punkte")
	var spot := free_spot("huette")
	look_at(spot)
	var sp: Vector2 = scr.world.screen_of(spot, 0.0)
	var before := g.buildings.size()
	await _tap(sp)
	check(scr._ghost_valid and scr._ghost_at.distance_to(spot) < 2.0, "Tippen legt den Grundriss dorthin")
	# Häkchen, Drehen und ✕ schweben direkt am Bauteil (Mattis 26.12.2026), darunter, ohne den Grundriss zu verdecken.
	var row := [DHud.FINGER_CMDS.find(&"back"), DHud.FINGER_CMDS.find(&"rb"), ai]
	var ar: Rect2 = scr.hud.finger_rect(ai)
	check(ar.get_center().distance_to(sp) < 220.0, "das Häkchen sitzt am Bauteil (%.0f px)" % ar.get_center().distance_to(sp))
	check(ar.position.y > sp.y and not ar.has_point(sp), "unter dem Bauteil, nicht darauf")
	for k in 2:
		check(not scr.hud.finger_rect(row[k]).intersects(scr.hud.finger_rect(row[k + 1])), "die Knöpfe am Bauteil überlappen nicht")
	for k in row:
		var fr: Rect2 = scr.hud.finger_rect(k)
		check(fr.size.x >= 44.0 and fr.size.y >= 44.0 and Rect2(Vector2.ZERO, scr.hud.size).encloses(fr), "Knopf am Bauteil mindestens 44 Punkte, ganz im Bild")
	eq(g.buildings.size(), before, "Tippen baut nie")
	await _tap(sp)
	eq(g.buildings.size(), before, "auch ein zweites Tippen baut nicht")
	var ri := DHud.FINGER_CMDS.find(&"rb")
	await _tap(scr.hud.finger_rect(ri).get_center())
	eq(scr._ghost_rot, 1, "Fingerknopf dreht den Grundriss")
	check(scr._ghost_at.distance_to(spot) < 2.0, "der Grundriss bleibt am getippten Ort")
	# Auf dem Bauteil aufsetzen und ziehen: es folgt dem Finger; Loslassen platziert nicht.
	var spot2 := spot + Vector2(3.0, 2.0)
	var sp2: Vector2 = scr.world.screen_of(spot2, 0.0)
	_finger(sp, true)
	var steps := 8
	for k in steps:
		_finger_drag(sp.lerp(sp2, float(k) / steps), sp.lerp(sp2, float(k + 1) / steps))
	_finger(sp2, false)
	scr._aim()
	check(scr._ghost_at.distance_to(spot) > 0.5, "Ziehen am Bauteil verschiebt es")
	eq(g.buildings.size(), before, "Loslassen platziert nicht")
	eq(scr.hud.ghost, "huette", "das Bauteil bleibt in der Hand")
	await get_tree().create_timer(0.45).timeout
	var moved: Vector2 = scr._ghost_at
	var sp3: Vector2 = scr.world.screen_of(moved, 0.0)
	_finger(sp3, true)
	for k in 4:
		_finger_drag(sp3 + Vector2(k * 10.0, 0), sp3 + Vector2((k + 1) * 10.0, 0))
	_finger(sp3 + Vector2(40, 0), false)
	scr._aim()
	check(scr._ghost_at.distance_to(moved) > 0.05, "erneut greifen und verschieben geht beliebig oft")
	eq(g.buildings.size(), before, "wieder nichts gebaut")
	# Ziehen weit weg vom Bauteil (unten im Bild): Das Bauteil wandert um denselben Weg, die Kamera steht.
	await get_tree().create_timer(0.45).timeout
	var cam0: Vector2 = scr.world.view_kam(0).at
	var g0: Vector2 = scr.world.screen_of(scr._ghost_at, 0.0)
	var acc0: Vector2 = scr.hud.finger_rect(ai).position
	var far := Vector2(scr.hud.size.x * 0.8, scr.hud.size.y * 0.75)
	if far.distance_to(g0) < 200.0:
		far = Vector2(scr.hud.size.x * 0.2, scr.hud.size.y * 0.75)
	var d := Vector2(-60, -30)
	_finger(far, true)
	for k in 6:
		_finger_drag(far + d * (k / 6.0), far + d * ((k + 1) / 6.0))
	_finger(far + d, false)
	scr._aim()
	var g1: Vector2 = scr.world.screen_of(scr._ghost_at, 0.0)
	check(g1.distance_to(g0 + d) < 12.0, "Ziehen irgendwo schiebt das Bauteil um denselben Weg (%s → %s)" % [str(g0), str(g1)])
	check(scr.world.view_kam(0).at.distance_to(cam0) < 0.05, "die Kamera bleibt dabei stehen")
	check(scr.hud.finger_rect(ai).position.distance_to(acc0 + d) < 14.0, "das Häkchen wandert mit dem Bauteil")
	eq(g.buildings.size(), before, "Loslassen baut nicht")
	# Ungültiger Platz (Baum): Häkchen gesperrt.
	var bad := Vector2(tree.x, tree.z)
	look_at(bad)
	await _tap(scr.world.screen_of(bad, 0.0))
	check(not scr._ghost_valid and not scr.hud.ghost_ok, "Platz auf dem Baum ist ungültig")
	await _tap(scr.hud.finger_rect(ai).get_center())
	eq(g.buildings.size(), before, "gesperrtes Häkchen baut nicht")
	# Gültiger Platz: Häkchen baut.
	look_at(spot)
	await _tap(scr.world.screen_of(spot, 0.0))
	check(scr._ghost_valid, "gültiger Platz")
	await _tap(scr.hud.finger_rect(ai).get_center())
	eq(g.buildings.size(), before + 1, "Häkchen platziert")
	# X verwirft.
	if scr.hud.ghost == "":
		await _tap(scr.hud.bar_rect(scr.hud.slots.find("bauen")).get_center())
		await _tap(scr.hud.bm_rect(scr.hud.bm_index("huette")).get_center())
	await _tap(scr.hud.finger_rect(DHud.FINGER_CMDS.find(&"back")).get_center())
	eq(scr.hud.ghost, "", "X legt das Bauteil weg")
	eq(g.buildings.size(), before + 1, "X baut nicht")
	check(scr.hud.bm_open, "X führt zurück ins Bau-Panel")
	await _tap(scr.hud.finger_rect(DHud.FINGER_CMDS.find(&"back")).get_center())
	check(not scr.hud.bm_open, "Zurück schließt das Panel")
	var hits: Array = []
	for i in DHud.FINGER_CMDS.size():
		hits.append(scr.hud.finger_rect(i).size.x >= 44.0 and scr.hud.finger_rect(i).size.y >= 44.0)
	eq(hits, [true, true, true, true, true], "Fingerknöpfe mindestens 44 Punkte")
	eq(scr.hud.layout_findings(), [] as Array[String], "feste Flächen mit Fingerknöpfen")
	InputRouter.set_touch_mode(false)


## Controller: Leiste, Bauen, Drehen, Schicken und Abrufen ohne Maus; Tastenbilder des Geräts.
func _pad_play() -> void:
	await open(7)
	var g: DGame = scr.game
	g.players[0].res = [60, 60, 60, 60, 60]
	press(&"y", 0)
	eq(scr.hud.device_kind, "pad", "Controller in der Hand: Tastenbilder des Controllers")
	eq(scr.hud.bar_sel, 0, "Y öffnet die Leiste")
	press(&"accept", 0)
	check(scr.hud.bm_open, "A auf Bauen öffnet das Bau-Panel")
	# Runter: Reihe für Reihe durch das Raster, nach der letzten Reihe in den nächsten Reiter.
	# Erwartet: der erste Platz jeder Reihe jeder Art (aus dem Raster berechnet), am Ende wieder die Hütte.
	var down_to := []
	for row in DHud.BM_KINDS.size():
		var items: Array = scr.hud.menu[row]
		for rr in range(0, items.size(), DHud.BM_COLS):
			down_to.append(str(items[rr]))
	down_to = down_to.slice(1) + [down_to[0]]
	for want in down_to:
		press(&"down", 0)
		eq(scr.hud.bm_kind(scr.hud.bm_sel), want, "runter: %s" % want)
		eq(scr.hud.bm_tab, DHud.bm_row(scr.hud.bm_sel), "der Reiter folgt der Wahl (%s)" % want)
	# Eine leere Art überspringt die Auswahl (in die letzte Reihe der vorigen).
	var fi := DHud.BM_KINDS.find("befestigung")
	var fest: Array = scr.hud.menu[fi]
	scr.hud.menu[fi] = []
	press(&"up", 0)
	press(&"up", 0)
	var mil: Array = scr.hud.menu[DHud.BM_KINDS.find("militaer")]
	eq(scr.hud.bm_kind(scr.hud.bm_sel), str(mil[(mil.size() - 1) / DHud.BM_COLS * DHud.BM_COLS]), "leere Reihen werden übersprungen")
	scr.hud.menu[fi] = fest
	for k in 4:
		press(&"down", 0)
	eq(scr.hud.bm_kind(scr.hud.bm_sel), "huette", "zurück oben")
	press(&"accept", 0)
	eq(scr.hud.ghost, "huette", "A nimmt die Hütte in die Hand")
	var spot := free_spot("huette")
	look_at(spot)
	press(&"rb", 0)
	eq(scr._ghost_rot, 1, "RB dreht")
	var before := g.buildings.size()
	press(&"accept", 0)
	eq(g.buildings.size(), before + 1, "A baut am Fadenkreuz")
	press(&"back", 0)
	check(scr.hud.bm_open, "B: zurück ins Bau-Panel")
	press(&"back", 0)
	press(&"back", 0)
	check(not scr.hud.bm_open and scr.hud.bar_sel < 0, "noch zweimal B: alles zu")
	var tree := nearest("tree")
	look_at(Vector2(tree.x, tree.z))
	press(&"accept", 0)
	eq(g.workers_at("n", int(tree.id), 0), 1, "A schickt an das Ziel im Fadenkreuz")
	press(&"x", 0)
	eq(g.workers_at("n", int(tree.id), 0), 0, "X ruft ab")


## Siegertafel: erscheint beim Ziel, nimmt Klicks und Tasten, Weiterbauen spielt weiter, Hauptmenü verlässt das Dorf.
func _won_play() -> void:
	if scr != null:
		scr.queue_free()
		await frames(2)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": KB, "people": "waldlaeufer", "bot": false, "name": "Test"},
		{"device": -10, "people": "bergvolk", "bot": true, "level": "medium"}], {"test": true, "goal": "reich:100", "wild": "aus"}, 7)
	_unstage()
	await frames(3)
	var g: DGame = scr.game
	eq([g.goal, g.goal_n], ["reich", 100], "Ziel aus dem Menü")
	eq(scr.hud.won, -1, "noch keine Siegertafel")
	g.players[0].res = [20, 20, 20, 20, 20]
	g.step()
	await frames(2)
	eq(scr.hud.won, 0, "Siegertafel für den Sieger")
	eq(scr.hud.names[0], "Test", "mit Namen")
	eq(scr.hud.names[1], "", "Computer ohne Namen")
	eq(scr.hud.layout_findings(), [], "Siegertafel passt ins Bild")
	check(scr.hud.covers(scr.hud.won_panel().get_center()), "die Tafel deckt die Welt ab")
	var r0: Rect2 = scr.hud.won_rect(0)
	var r1: Rect2 = scr.hud.won_rect(1)
	check(not r0.intersects(r1) and r0.size.y >= 44.0, "zwei feste Knöpfe, groß genug")
	press(&"right", 0)
	eq(scr.hud.won_sel, 1, "Controller: rechts wählt Hauptmenü")
	eq(scr.hud.won_rect(1), r1, "die Knöpfe bewegen sich nicht")
	press(&"left", 0)
	eq(scr.hud.won_sel, 0, "links zurück auf Weiterbauen")
	var before := g.buildings.size()
	press(&"y", 0)
	eq(scr.hud.bar_sel, -1, "solange die Tafel steht, öffnet nichts anderes")
	press(&"accept", 0)
	eq(scr.hud.won, -1, "Weiterbauen schließt die Tafel")
	eq(g.winner, 0, "der Sieg bleibt")
	var t0 := g.tick
	g.step()
	check(g.tick > t0 and g.buildings.size() == before, "die Partie läuft weiter")
	# Maus: Klick auf Hauptmenü.
	var left := [false]
	scr.quit_to_menu.connect(func(): left[0] = true)
	scr._show_won(0)
	click(scr.hud.won_rect(1).get_center())
	check(left[0], "Hauptmenü per Klick")
	scr._show_won(0)
	click(scr.hud.won_panel().position + Vector2(10, 10))
	eq(scr.hud.won, 0, "Klick neben die Knöpfe tut nichts")
	click(scr.hud.won_rect(0).get_center())
	eq(scr.hud.won, -1, "Weiterbauen per Klick")


## Gebäude wählen: Klick oder A auf ein eigenes Haus zeigt sein Profil (Name, Stufe, Zustand) mit festen Knöpfen;
## Ausbauen, Einsatz und Abreißen (zweimal) wirken; B, Zurück oder ✕ wählt ab, ins Leere nicht. Nichts verschiebt sich.
func _profile() -> void:
	await open(7)
	var g: DGame = scr.game
	var hud = scr.hud
	var rects := bar_rects()
	g.players[0].res = [60, 60, 60, 60, 60]
	var at := free_spot("huette")
	check(g.cmd(0, "build", ["huette", at.x, at.y, 0]), "Hütte gesetzt")
	var hut: Dictionary = g.buildings[-1]
	hut.done = true
	hut.work = 0
	for isl in g.islanders:
		if str(isl.task) == "build":
			g.cmd(0, "recall", ["b", int(hut.id)])
	scr.world.sync()
	await frames(2)
	# Tasten: Fadenkreuz auf die Hütte, A wählt sie (fertige Hütten haben keine Arbeitsplätze: nur wählen).
	look_at(Vector2(hut.x, hut.z))
	eq(hud.hover, {"tk": "b", "t": int(hut.id)}, "die fertige Hütte ist ein Ziel")
	var idle := g.idle_count(0)
	press(&"accept")
	eq(hud.sel, int(hut.id), "A wählt die Hütte")
	eq(g.idle_count(0), idle, "niemand wird geschickt")
	check(hud.layout_findings().is_empty(), "Profil: feste Flächen sauber %s" % str(hud.layout_findings()))
	check(hud.covers(hud.prof_panel().get_center()), "das Profil verdeckt die Welt")
	var panel: Rect2 = hud.prof_panel()
	var buttons: Array = []
	for k in 4:
		buttons.append(hud.prof_rect(k))
		check(hud.prof_rect(k).size.x >= 44.0 and hud.prof_rect(k).size.y >= 44.0, "Knopf %d groß genug" % k)
	eq(hud.prof_act(0), "upgrade", "Hütte: Ausbauen")
	eq(hud.prof_act(1), "", "Hütte: kein Einsatz")
	eq(hud.prof_act(2), "raze", "Hütte: Abreißen")
	check(hud.prof_locked(1), "der leere Knopf ist grau")
	# Mit Tasten: hoch in die Knöpfe, A baut aus.
	var beds := g.beds(0)
	press(&"up")
	eq(hud.prof_sel, 0, "hoch: erster Knopf")
	var cam: Vector2 = scr.world.cam_at
	scr._camera_input(0.1)
	eq(scr.world.cam_at, cam, "die Knöpfe halten die Kamera still")
	press(&"accept")
	eq(g.level(hut), 2, "A baut aus: Stufe 2")
	check(g.beds(0) > beds, "mehr Schlafplätze")
	scr.world.sync()
	await frames(2)
	eq(hud.prof_panel(), panel, "das Profil steht, wo es stand")
	var now: Array = []
	for k in 4:
		now.append(hud.prof_rect(k))
	eq(now, buttons, "die Knöpfe bleiben, wo sie sind")
	# Ohne Vorrat: gesperrt, der Druck baut nicht aus.
	g.players[0].res = [0, 0, 0, 0, 0]
	check(hud.prof_locked(0), "zu teuer: grau")
	press(&"accept")
	eq(g.level(hut), 2, "gesperrt: keine Stufe mehr")
	g.players[0].res = [60, 60, 60, 60, 60]
	# Abreißen braucht zwei Drücke.
	press(&"right")
	press(&"right")
	eq(hud.prof_sel, 2, "rechts: Abreißen")
	press(&"accept")
	check(hud.prof_armed and not g.building(int(hut.id)).is_empty(), "erster Druck macht scharf, das Haus steht")
	press(&"back")
	check(not hud.prof_armed and hud.prof_sel == -1 and hud.sel == int(hut.id), "B verlässt die Knöpfe, die Wahl bleibt")
	press(&"back")
	eq(hud.sel, -1, "noch einmal B wählt ab")
	check(scr.pause_menu == null, "und öffnet keine Pause")
	# Maus: Klick wählt, Klick auf den Knopf, Klick ins Leere wählt ab.
	click(scr.world.screen_of(Vector2(hut.x, hut.z), 1.0))
	eq(hud.sel, int(hut.id), "Klick wählt die Hütte")
	eq(hud.prof_sel, -1, "mit der Maus steht keine Tastenwahl")
	click(hud.prof_rect(2).get_center())
	check(hud.prof_armed, "Klick auf Abreißen macht scharf")
	var wood := int(g.players[0].res[Res.WOOD])
	var back := g.raze_refund(hut)
	click(hud.prof_rect(2).get_center())
	check(g.building(int(hut.id)).is_empty(), "zweiter Klick reißt ab")
	eq(int(g.players[0].res[Res.WOOD]), wood + int(back[Res.WOOD]), "die Hälfte kommt zurück")
	eq(hud.sel, -1, "abgerissen: nichts mehr gewählt")
	await frames(2)
	# Kaserne: Einsatz bildet einen Wächter aus; Acker: Einsatz schickt einen Insulaner.
	var at2 := free_spot("kaserne")
	check(g.cmd(0, "build", ["kaserne", at2.x, at2.y, 0]), "Kaserne gesetzt")
	var kas: Dictionary = g.buildings[-1]
	kas.done = true
	kas.work = 0
	for isl in g.islanders:
		if str(isl.task) == "build":
			g.cmd(0, "recall", ["b", int(kas.id)])
	g.players[0].arms = 1
	scr.world.sync()
	scr._select(int(kas.id))
	eq(hud.prof_act(1), "enlist", "Kaserne: Einsatz bildet aus")
	eq(hud.prof_act(0), "troop", "Kaserne: Knopf 0 wählt die Truppe")
	eq(hud.troop, "wache", "zuerst der Wächter")
	var r0: Rect2 = hud.prof_rect(0)
	var r1: Rect2 = hud.prof_rect(1)
	click(r0.get_center())
	eq(hud.troop, "bogenschuetze", "ein Klick: Bogenschütze")
	eq(hud.prof_rect(0), r0, "der Knopf bleibt, wo er ist")
	eq(hud.prof_rect(1), r1, "der Einsatz-Knopf auch")
	g.players[0].res[Res.WOOD] = 0
	await frames(1)
	check(hud.prof_locked(1), "ohne Holz kein Bogenschütze")
	for k in g.troop_kinds().size() - 1:
		click(r0.get_center())
	eq(hud.troop, "wache", "einmal rundum: wieder der Wächter")
	click(hud.prof_rect(1).get_center())
	eq(g.arms(0), 0, "die Waffe ist ausgegeben")
	check(g.islanders.any(func(i): return str(i.task) == "drill" and str(i.kind) == "wache"), "einer rückt ein")
	# Gewählter Späher: Einsatz bildet einen Späher aus (ohne Waffe, mit Wolle und Getreide).
	while hud.troop != "spaeher":
		click(r0.get_center())
	g.players[0].res = [5, 5, 5, 5, 5]
	await frames(1)
	click(r1.get_center())
	check(g.islanders.any(func(i): return str(i.task) == "drill" and str(i.kind) == "spaeher"), "ein Späher rückt ein")
	await frames(2)
	click(hud.prof_rect(DHud.PROF_CLOSE).get_center())
	eq(hud.sel, -1, "✕ wählt ab")
	# Tippen mit dem Finger wählt sofort; Tippen ins Leere wählt ab.
	var at3 := free_spot("acker")
	g.players[0].res = [40, 40, 40, 40, 40]
	check(g.cmd(0, "build", ["acker", at3.x, at3.y, 0]), "Acker gesetzt")
	var farm: Dictionary = g.buildings[-1]
	farm.done = true
	farm.work = 0
	scr.world.sync()
	InputRouter.set_touch_mode(true)
	await get_tree().create_timer(0.45).timeout
	look_at(Vector2(farm.x, farm.z))
	await _tap(scr.world.screen_of(Vector2(farm.x, farm.z), 0.0))
	eq(hud.sel, int(farm.id), "Tippen wählt den Acker")
	eq(hud.prof_act(1), "send", "Acker: Einsatz schickt")
	var busy := g.workers_at("b", int(farm.id))
	await _tap(hud.prof_rect(1).get_center())
	eq(g.workers_at("b", int(farm.id)), busy + 1, "Einsatz schickt einen Insulaner")
	check(hud.finger_shown(DHud.FINGER_CMDS.find(&"back")), "Zurück-Knopf ist da")
	# Tippen ins Leere schließt die Karte (Mattis 26.12.2026, zweite Runde); Zurück schließt sie auch.
	var empty := _empty_spot(Vector2(farm.x, farm.z))
	if check(empty.x < INF, "leerer Boden neben dem Acker"):
		await _tap(scr.world.screen_of(empty, 0.0))
		eq(hud.sel, -1, "Tippen ins Leere schließt die Karte")
		eq(g.workers_at("b", int(farm.id)), busy + 1, "Tippen ins Leere schickt niemanden")
	await _tap(scr.world.screen_of(Vector2(farm.x, farm.z), 0.0))
	eq(hud.sel, int(farm.id), "Tippen wählt den Acker wieder")
	await _tap(hud.finger_rect(DHud.FINGER_CMDS.find(&"back")).get_center())
	eq(hud.sel, -1, "Zurück schließt die Karte")
	InputRouter.set_touch_mode(false)
	await get_tree().create_timer(0.45).timeout
	# Maus genauso: Klick ins Leere (Loslassen ohne Ziehen) schließt die Karte, ✕ auch.
	scr._select(int(farm.id))
	if empty.x < INF:
		scr._on_click(scr.world.screen_of(empty, 0.0))
		eq(hud.sel, -1, "Klick ins Leere schließt die Karte")
		eq(hud.ghost, "", "Klick ins Leere baut nichts")
	scr._select(int(farm.id))
	click(hud.prof_rect(DHud.PROF_CLOSE).get_center())
	eq(hud.sel, -1, "✕ schließt die Karte")
	# Controller/Tastatur: A ohne Ziel unter dem Fadenkreuz schließt die Karte.
	scr._select(int(farm.id))
	hud.hover = {}
	scr._send()
	eq(hud.sel, -1, "A ins Leere schließt die Karte")
	eq(bar_rects(), rects, "Plätze der Leiste unverändert")


## Mehrere Einheiten wählen und gemeinsam befehlen: Klick auf eine Figur, Rahmen, Kreis ums Fadenkreuz (X), Finger
## (Rahmen-Knopf, mehrere antippen); Befehl an einen Ort und an eine Quelle; B wählt ab.
func _units() -> void:
	await open(7)
	var g: DGame = scr.game
	var hud = scr.hud
	var w = scr.world
	for k in 30:
		w.remember()
		g.step()
	w.update(1.0, 0.05, true)
	var mine: Array = g.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))
	var one: Dictionary = mine[0]
	look_at(Vector2(one.x, one.z))
	await frames(2)
	# Maus: Klick auf die Figur wählt sie allein.
	var pos: Vector3 = w.isl_pos(one, 1.0)
	scr._mouse = true
	click(w.screen_of(Vector2(pos.x, pos.z), 0.0))
	check(hud.units.has(int(one.id)), "Klick auf die Figur wählt sie")
	eq(hud.units.size(), 1, "allein")
	check(hud.covers(hud.prof_panel().get_center()), "Tafel der Auswahl steht")
	check(hud.layout_findings().is_empty(), "Flächen sauber %s" % str(hud.layout_findings()))
	# Rahmen über das ganze Bild: alle sichtbaren eigenen Figuren.
	hud.box = Rect2(Vector2(2, 70), hud.size - Vector2(4, 200))
	scr._box_tick()
	check(hud.units.size() >= 3, "der Rahmen wählt mehrere (%d)" % hud.units.size())
	eq(hud.box, Rect2(), "der Rahmen ist wieder weg")
	# Befehl an einen Ort: alle gehen hin.
	var spot: Vector2 = g.players[0].start + Vector2(8, -6)
	var ids: Array = hud.units.duplicate()
	scr._command(spot)
	for k in 200:
		w.remember()
		g.step()
	var near := 0
	for id in ids:
		var isl := g.islander(int(id))
		if str(isl.task) == "idle" and Vector2(isl.x, isl.z).distance_to(spot) < 4.0:
			near += 1
	check(near >= 2, "die Gewählten stehen am Ort (%d)" % near)
	eq(hud.units, ids, "die Auswahl bleibt")
	# Befehl an eine Quelle: so viele, wie Plätze frei sind; die übrigen gehen an die Bäume ringsum.
	var tree := nearest("tree")
	scr._command(Vector2(tree.x, tree.z))
	eq(g.workers_at("n", int(tree.id)), g.slots_at("n", int(tree.id)), "die Gewählten arbeiten am Baum")
	press(&"back")
	eq(hud.units, [], "B wählt ab")
	check(scr.pause_menu == null, "und öffnet keine Pause")
	# Maus: Klick auf leeren Boden wählt ab und schickt niemanden los.
	look_at(Vector2(one.x, one.z))
	w.update(1.0, 0.05, true)
	pos = w.isl_pos(one, 1.0)
	scr._mouse = true
	click(w.screen_of(Vector2(pos.x, pos.z), 0.0))
	check(hud.units.has(int(one.id)), "Klick wählt die Figur wieder")
	var empty := _empty_spot(Vector2(one.x, one.z))
	check(empty != Vector2.INF, "leerer Boden im Bild")
	var task_before := str(g.islander(int(one.id)).task)
	# Leerer Boden wählt erst beim Loslassen ohne Ziehen ab (Ziehen zieht den Rahmen auf): ein echter Klick.
	var ep: Vector2 = w.screen_of(empty, 0.0)
	_mouse_ev(ep)
	_mouse_ev(ep, MOUSE_BUTTON_LEFT, true)
	_mouse_ev(ep, MOUSE_BUTTON_LEFT, false)
	await frames(1)
	eq(hud.units, [], "Klick ins Leere wählt ab")
	eq(str(g.islander(int(one.id)).task), task_before, "Klick ins Leere schickt niemanden los")
	# Controller: X ohne Ziel wählt alle im Kreis ums Fadenkreuz.
	look_at(spot + Vector2(0.5, 0.5))
	if hud.hover.is_empty():
		press(&"x", 0)
		check(not hud.units.is_empty(), "X wählt die im Kreis")
		press(&"back", 0)
		eq(hud.units, [], "B wählt ab")
	# Finger: Rahmen-Knopf, ziehen wählt; mehrere antippen.
	InputRouter.set_touch_mode(true)
	await get_tree().create_timer(0.45).timeout
	scr._aim()
	var li := DHud.FINGER_CMDS.find(&"lasso")
	check(hud.finger_shown(li), "Rahmen-Knopf ist da")
	await _tap(hud.finger_rect(li).get_center())
	check(hud.lasso, "Rahmen-Knopf ist scharf")
	await _tap(hud.finger_rect(li).get_center())
	check(not hud.lasso, "noch einmal: aus")
	w.update(1.0, 0.05, true)
	# Zwei, die stehen (am Ort warten), damit das Tippen sie sicher trifft. (Der Befehl an den Baum oben schickt alle
	# Gewählten an Bäume ringsum; zwei holen wir zurück.)
	var back_two: Array = g.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero) and int(i.n) == 0)
	if back_two.size() >= 2:
		var stand := Vector2(back_two[0].x, back_two[0].z)
		g.cmd(0, "move", [[int(back_two[0].id), int(back_two[1].id)], stand.x, stand.y])
		for k in 200:
			g.step()
	var still: Array = g.islanders.filter(func(i): return int(i.p) == 0 and str(i.task) == "idle" and str(i.st) == "idle" and not bool(i.hero))
	check(still.size() >= 2, "zwei stehen (%d)" % still.size())
	var a: Dictionary = still[0]
	var b: Dictionary = still[1]
	look_at(Vector2(a.x, a.z))
	w.update(1.0, 0.05, true)
	var pa: Vector3 = w.isl_pos(a, 1.0)
	await _tap(w.screen_of(Vector2(pa.x, pa.z), 0.0))
	var pb: Vector3 = w.isl_pos(b, 1.0)
	await _tap(w.screen_of(Vector2(pb.x, pb.z), 0.0))
	# Die Figuren stehen dicht beieinander: Getroffen wird die nächste, es sind aber zwei verschiedene.
	eq(hud.units.size(), 2, "zwei angetippt, zwei gewählt (%s)" % str(hud.units))
	await _tap(hud.finger_rect(DHud.FINGER_CMDS.find(&"back")).get_center())
	eq(hud.units, [], "Zurück-Knopf wählt ab")
	# Finger: Tippen auf leeren Boden wählt ab und schickt niemanden los.
	await _tap(w.screen_of(Vector2(pa.x, pa.z), 0.0))
	check(hud.units.has(int(a.id)), "Tippen wählt die Figur wieder")
	var free := _empty_spot(Vector2(a.x, a.z))
	check(free != Vector2.INF, "leerer Boden im Bild (Finger)")
	var a_task := str(g.islander(int(a.id)).task)
	await _tap(w.screen_of(free, 0.0))
	eq(hud.units, [], "Tippen ins Leere wählt ab")
	eq(str(g.islander(int(a.id)).task), a_task, "Tippen ins Leere schickt niemanden los")
	InputRouter.set_touch_mode(false)
	await get_tree().create_timer(0.45).timeout


## Mauern aus dem Bau-Panel: gedrückt halten und ziehen legt Abschnitt an Abschnitt, bündig eingerastet; das Profil
## zeigt, wie viel die Mauer aushält.
func _walls() -> void:
	await open(7)
	var g: DGame = scr.game
	var hud = scr.hud
	g.players[0].res = [60, 60, 60, 60, 60]
	# Mit dem Controller: Y, A (Bau-Panel), runter bis in den Reiter Befestigung, zweimal rechts (Steinmauer), A.
	press(&"y", 0)
	press(&"accept", 0)
	for k in 12:
		if hud.bm_tab == DHud.BM_KINDS.find("befestigung"):
			break
		press(&"down", 0)
	press(&"right", 0)
	press(&"right", 0)
	eq(hud.bm_kind(hud.bm_sel), "steinmauer", "Steinmauer im Panel")
	press(&"accept", 0)
	eq(hud.ghost, "steinmauer", "die Mauer hängt am Zeiger")
	var at := Vector2(999, 999)
	var s: Vector2 = g.players[0].start
	for ring in range(4, 20):
		for j in 16:
			var c := s + Vector2.from_angle(TAU * j / 16.0) * (ring * 1.5)
			if at.x > 900 and g.why_not_place(0, "steinmauer", c.x, c.y, false) == "" and g.why_not_place(0, "steinmauer", c.x + 4.0, c.y, false) == "" \
					and g.why_not_place(0, "steinmauer", c.x + 8.0, c.y, false) == "":
				at = c
	check(at.x < 900, "Platz für drei Abschnitte")
	look_at(at)
	press(&"accept", 0)
	InputRouter.released.emit(0, &"accept")
	var walls := func(): return g.buildings.filter(func(b): return str(b.type) == "steinmauer")
	# Mit dem Controller: A setzt den Anfang der Reihe, A am Ende setzt sie.
	eq(walls.call().size(), 0, "A setzt erst den Anfang")
	eq(hud.ghost, "steinmauer", "die Mauer bleibt am Zeiger")
	look_at(at + Vector2(8.3, -0.2))
	press(&"accept", 0)
	InputRouter.released.emit(0, &"accept")
	var row: Array = walls.call()
	eq(row.size(), 3, "A am Ende legt drei Abschnitte")
	if row.size() == 3:
		check(Vector2(row[1].x, row[1].z).distance_to(at + Vector2(4, 0)) < 0.01, "bündig eingerastet")
	press(&"back", 0)
	press(&"back", 0)
	press(&"back", 0)
	scr._select(int(row[0].id))
	await frames(2)
	check(hud.layout_findings().is_empty(), "Profil der Mauer sauber %s" % str(hud.layout_findings()))
	scr._deselect()
	# Gleicher Name in der Schmucktafel: bleibt Schmuck (ohne Wirkung), das Bau-Panel nimmt das Gebäude.
	var pi: int = hud.palette.find("steinmauer")
	if pi >= 0:
		scr._choose_pal(pi)
		check(hud.ghost_decor() and not hud.ghost_house(), "Steinmauer aus der Schmucktafel ist Schmuck")
		scr._stop_ghost()
	scr._choose_bm(hud.bm_index("brunnen"))
	check(hud.ghost_house() and not hud.ghost_decor(), "Brunnen aus dem Bau-Panel ist ein Gebäude")
	scr._stop_ghost()


## Doppeltippen fährt nicht mehr zum Dorf (Mattis 26.12.2026); Pos1 weiter.
func _double_tap_stays() -> void:
	await open(7)
	var kam = scr.world.view_kam(0)
	InputRouter.set_touch_mode(true)
	await get_tree().create_timer(0.45).timeout
	var away: Vector2 = scr.game.players[0].start + Vector2(14, -10)
	look_at(away)
	await frames(2)
	var at0: Vector2 = kam.at
	var spot := _empty_spot(away)
	var pos: Vector2 = scr.world.screen_of(spot if spot.x < INF else away, 0.0)
	_finger(pos, true)
	_finger(pos, false)
	_finger(pos, true)
	_finger(pos, false)
	await frames(3)
	check(kam.at.distance_to(at0) < 0.5, "Doppeltippen lässt die Kamera stehen (%s → %s, Dorf %s, Finger %s)" % [str(at0), str(kam.at), str(scr.game.players[0].start), str(InputRouter.touch_pointer)])
	InputRouter.set_touch_mode(false)
	await get_tree().create_timer(0.45).timeout
	InputRouter.camera_home.emit(KB)
	eq(kam.at, scr.game.players[0].start, "Pos1 fährt weiter zum Dorf")


## Wege bei Nacht (Mattis 26.12.2026): Trampelpfade und gelegte Wege tragen ein eigenes Material, das nachts kühler und
## dunkler wird wie der Boden, statt rötlich hell herauszustechen; am Tag bleibt es unverändert.
func _way_night() -> void:
	await open(7)
	var w = scr.world
	var g: DGame = scr.game
	g.players[0].res = [99, 99, 99, 99, 99]
	var hall: Dictionary = g._hall(0)
	g._add_building("huette", 0, float(hall.x) + 14.0, float(hall.z) - 3.0, 0, true)
	var c: Vector2i = g.path_cell(float(hall.x) + 6.0, float(hall.z) + 9.0)
	g.paths[c] = {"art": "pfad", "p": 0}
	g.decor_rev += 1
	w.sync()
	await frames(2)
	# Der Nebel wird nach Wasser und anderem Durchscheinenden gezeichnet (sonst verdeckt sein Schleier Teiche ganz).
	for m in w.get_children():
		if m is MeshInstance3D and str(m.name).begins_with("Teich"):
			check((m.material_override as Material).render_priority < w._fog_mat.render_priority, "Teich vor dem Nebel gezeichnet")
			# Das Wasser kennt seine Tiefe: am Rand flach, in der Mitte tief; alle Dreiecke zeigen nach oben.
			var teile: Array = (m.mesh as ArrayMesh).surface_get_arrays(0)
			var orte: PackedVector3Array = teile[Mesh.ARRAY_VERTEX]
			var tiefen: PackedVector2Array = teile[Mesh.ARRAY_TEX_UV]
			var weit := 0.0
			for o in orte:
				weit = maxf(weit, o.length())
			var mitte := 0.0
			var rand := 0.0
			var verkehrt := 0
			for k in orte.size():
				if orte[k].length() < weit * 0.4:
					mitte = maxf(mitte, tiefen[k].x)
				elif orte[k].length() > weit * 0.99:
					rand = maxf(rand, tiefen[k].x)
				if k % 3 == 0:
					verkehrt += int((orte[k + 1] - orte[k]).cross(orte[k + 2] - orte[k]).y > 0.0)
			check(mitte > rand + 0.2, "Teich: in der Mitte tiefer als am Rand (%.2f, %.2f)" % [mitte, rand])
			eq(verkehrt, 0, "Teich: alle Dreiecke zeigen nach oben")
			break
	# Baumspitzen, die aus dem Nebelnetz ragen, tönen sich mit derselben Karte und derselben Höhe wie das Netz.
	var laub := BiMesh.material()
	check(float(laub.get_shader_parameter("schleier_an")) == 1.0 and laub.get_shader_parameter("fog") == w._fog_tex, "Baumspitzen kennen den Nebel")  # i18n: aus
	var netz := (laub.get_shader_parameter("netz") as Texture2D).get_image()
	var ecken := ((w.find_child("Nebel", true, false) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array  # i18n: aus
	var daneben := 0
	for k in range(0, ecken.size(), 97):
		var feld: Vector2 = (Vector2(ecken[k].x, ecken[k].z) + Vector2.ONE * w.game.half) / DGame.FOG_CELL
		daneben += int(absf(netz.get_pixel(roundi(feld.x), roundi(feld.y)).r - ecken[k].y) > 0.01)
	check(daneben == 0, "Höhenkarte gleicht dem Nebelnetz (%d Ecken daneben)" % daneben)  # i18n: aus
	var trail := w.find_child("Trampelpfade", true, false) as MeshInstance3D
	# Trampelpfad und Erdweg tragen das Material des Bodens (Kern 6: Wege liegen im Boden); es dunkelt nachts wie er.
	if check(trail != null, "ein Trampelpfad zur Hütte"):
		check(trail.material_override == w.trail_material(), "Trampelpfad mit dem Boden-Material")
		if w.trail_material() is ShaderMaterial:
			eq((w.trail_material() as ShaderMaterial).get_shader_parameter("karte_ecken"), Vector2.ZERO, "Farbe aus dem Pfad, nicht aus der Farbkarte")
			check(w.trail_material() != w.look.boden_material, "eigene Kopie, der Boden bleibt unberührt")
	var tiles: Array = w._paths.find_children("*", "MeshInstance3D", true, false) if w._paths != null else []
	check(tiles.any(func(m): return m.material_override == w.trail_material()), "gelegter Erdweg mit dem Boden-Material")
	# Pflaster bleibt beim Wege-Material.
	var c2: Vector2i = c + Vector2i(3, 0)
	g.paths[c2] = {"art": "pflaster", "p": 0}
	g.decor_rev += 1
	w.sync()
	await frames(2)
	tiles = w._paths.find_children("*", "MeshInstance3D", true, false)
	check(tiles.any(func(m): return m.get_meta(&"zelle", Vector2i(-999, -999)) == c2 and m.material_override == w.way_material()), "Pflaster mit dem Wege-Material")
	w.hour = 13.0
	w.wetter.setze_zeit(13.0)
	w.wetter.sofort()
	await frames(3)
	eq(w.way_material().albedo_color, Color.WHITE, "am Tag unverändert")
	w.hour = 23.5
	w.wetter.setze_zeit(23.5)
	w.wetter.sofort()
	await frames(3)
	var col: Color = w.way_material().albedo_color
	check(col.r < 0.95 and col.b > col.r, "nachts dunkler und kühler (%s)" % str(col))
	w.hour = 12.0
	w.wetter.setze_zeit(12.0)
	w.wetter.sofort()


## Pause-Knopf (Mattis 26.12.2026: auf dem iPad gibt es kein Esc): fest rechts neben dem Wappen, groß genug für den Finger,
## öffnet die Pause wie Esc, per Finger und per Maus; er steht in keiner Lage im Weg.
func _pause_button() -> void:
	await open(7)
	var r: Rect2 = DHud.PAUSE
	check(r.size.x >= 44.0 and r.size.y >= 44.0, "Pause-Knopf groß genug für den Finger")
	check(Rect2(Vector2.ZERO, scr.hud.size).encloses(r), "ganz im Bild")
	check(not r.intersects(scr.hud.map_rect().grow(5.0)) and not r.intersects(DHud.WAPPEN), "nicht unter der Karte, nicht auf dem Wappen")
	eq(scr.hud.layout_findings(), [] as Array[String], "keine Überlappung in der festen Anordnung")
	check(scr.hud.covers(r.get_center()), "der Knopf deckt den Boden darunter ab")
	await _tap(r.get_center())
	check(scr.pause_menu != null, "Tippen auf den Pause-Knopf öffnet die Pause")
	var tick: int = scr.game.tick
	for k in 10:
		scr._process(0.1)
	eq(scr.game.tick, tick, "die Uhr steht")
	scr.close_pause()
	await frames(2)
	check(scr.pause_menu == null, "Weiter schließt sie")
	InputRouter.set_touch_mode(false)
	_mouse_ev(r.get_center())
	_mouse_ev(r.get_center(), MOUSE_BUTTON_LEFT, true)
	_mouse_ev(r.get_center(), MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(scr.pause_menu != null, "ein Mausklick öffnet sie auch")
	scr.close_pause()
	await frames(2)


## Trampelpfade docken an der Tür an (Mattis 26.12.2026): Aus der Tür (Eingang nach +Z, mit der Drehung) ein kurzer
## gerader Stich, dann um das Haus herum; kein Pfad läuft durch eine Grundfläche oder den Mittelpunkt eines Hauses.
func _trail_doors() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var s: Vector2 = g.players[0].start
	for nd in g.nodes:
		if Vector2(nd.x, nd.z).distance_to(s) < 30.0:
			nd.left = 0
	# Zwei Hütten: eine mit der Tür zum Platz, eine mit der Tür vom Platz weg (der Pfad muss um sie herum).
	var h1 := g._add_building("huette", 0, s.x + 12.0, s.y, 2, true)
	var h2 := g._add_building("huette", 0, s.x - 12.0, s.y + 3.0, 4, true)
	w.sync()
	w._path_key = ""
	w._sync_paths()
	check(w.trail_count() >= 2, "Pfade zu beiden Hütten")
	for h in [h1, h2]:
		var c := Vector2(h.x, h.z)
		var r := float(g.btype(h).radius)
		var door: Vector2 = c + w.door_dir(h) * (r + 0.2)
		var line: PackedVector2Array = PackedVector2Array()
		for l in w.trail_lines:
			if (l as PackedVector2Array)[0].distance_to(door) < 0.05 or (l as PackedVector2Array)[-1].distance_to(door) < 0.05:
				line = l
		if not check(line.size() > 0, "Hütte %d: der Pfad endet an der Tür" % int(h.id)):
			continue
		var inside := false
		for l in w.trail_lines:
			for q in l:
				for b in g.buildings:
					if not g.is_wall(str(b.type)) and q.distance_to(Vector2(b.x, b.z)) < float(g.btype(b).radius) - 0.1:
						inside = true
		check(not inside, "kein Pfad durch eine Grundfläche")
		var near := line[1] if line[0].distance_to(door) < 0.05 else line[-2]
		check((near - door).normalized().dot(w.door_dir(h)) > 0.95, "Hütte %d: gerader Stich aus der Tür" % int(h.id))
	eq(w.door_dir({"type": "dorfplatz", "rot": 0}), Vector2.ZERO, "der Platz hat keine Tür: Pfad am Rand")
	check(w.door_dir({"type": "huette", "rot": 0}).distance_to(Vector2(0, 1)) < 0.001, "Eingang nach +Z")
	check(w.door_dir({"type": "huette", "rot": 2}).distance_to(Vector2(1, 0)) < 0.001, "gedreht: nach +X")
	check(w.door_dir({"type": "neues_haus", "rot": 0}) != Vector2.ZERO, "neue Typen haben eine Tür (Standard)")


## Wehrmauer und Zier-Mäuerchen sind zu unterscheiden (Mattis 26.12.2026): je ein eigenes Bild (Schmuck und Gebäude
## gleichen Namens teilen keins mehr) und eindeutige Namen.
func _wall_icons() -> void:
	await open(7)
	var hud = scr.hud
	await frames(4)
	for t in ["steinmauer", "brunnen"]:
		if not hud.palette.has(t):
			continue
		var kd: String = hud.thumb_key(t, true)
		var kb: String = hud.thumb_key(t, false)
		var ents: Array = hud.thumb_list().filter(func(e): return e.type == t)
		check(ents.size() == 2 and ents[0].key != ents[1].key, "%s: je ein Bild als Schmuck und als Gebäude" % t)
		check(ents.any(func(e): return e.key == kd and not e.house) and ents.any(func(e): return e.key == kb and e.house), "%s: als Schmuck das Schmuckmodell" % t)
		# Mit Fenster (Bilder werden nur dort gerendert): die beiden Bilder unterscheiden sich wirklich.
		if hud._thumbs.has(kd) and hud._thumbs.has(kb):
			var a: Image = hud._thumbs[kd].get_image()
			var b: Image = hud._thumbs[kb].get_image()
			check(a != null and b != null and a.get_data() != b.get_data(), "%s: die beiden Bilder sind verschieden" % t)
		check(hud.shown_name(t, true) != hud.shown_name(t, false), "%s: verschiedene Namen (%s / %s)" % [t, hud.shown_name(t, true), hud.shown_name(t, false)])
	eq(hud.shown_name("steinmauer", true), "Mäuerchen", "das Zier-Mäuerchen heißt so")


## Antippen fühlt sich an (Mattis 26.12.2026): Gebäude und Figur federn kurz (1 → 1,08 → 1, rund 0,14 s), die Figur nickt,
## ein Ring läuft aus und verschwindet; danach ist alles wie vorher.
func _tap_feel() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var hut := g._add_building("huette", 0, g.players[0].start.x + 10.0, g.players[0].start.y, 0, true)
	w.sync()
	await frames(2)
	var body: MeshInstance3D = w._built[int(hut.id)].body
	var rest := body.scale.x
	var rings0: int = w._pings.size()
	scr._select(int(hut.id))
	check(w._pings.size() == rings0 + 1, "ein Ring am Boden")
	var top := 0.0
	for k in 10:
		w.update(1.0, 0.02, false)
		top = maxf(top, body.scale.x / rest)
	check(top > 1.05 and top < 1.1, "das Haus federt kurz (%.3f)" % top)
	for k in 30:
		w.update(1.0, 0.02, false)
	check(absf(body.scale.x - rest) < 0.001, "und steht wieder wie vorher")
	eq(w._pings.size(), rings0, "der Ring ist verschwunden")
	scr._select(int(hut.id))
	check(w.poke_of_building(int(hut.id)) == 0.0, "nochmal dasselbe: kein neues Federn")
	scr._deselect()
	var isl: Dictionary = g.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
	scr._toggle_unit(int(isl.id))
	w.update(1.0, 0.04, false)
	var pk: float = w.poke_of_figure(int(isl.id))
	check(pk > 0.3, "die Figur federt und nickt (%.2f)" % pk)
	for k in 20:
		w.update(1.0, 0.02, false)
	eq(w.poke_of_figure(int(isl.id)), 0.0, "danach wieder ruhig")
	check(w.POKE_TIME <= 0.2 and w.POKE_SCALE <= 0.1, "kurz und dezent")


## Rathaus-Stufen im Bau-Menü: Gesperrtes ist ausgegraut („ab Rathaus Stufe N“), mit dem Ausbau wird es frei; das
## Rathaus (Dorfplatz) lässt sich antippen und zeigt den Ausbau.
func _hall_menu() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var hud = scr.hud
	g.players[0].res = [500, 500, 500, 500, 500]
	var idx := -1
	for row in (hud.menu as Array).size():
		var col: int = (hud.menu[row] as Array).find("schmiede")
		if col >= 0:
			idx = row * hud.BM_PAGE + col
	check(idx >= 0, "Schmiede steht im Menü")
	check(g.locked(0, "schmiede") and hud.bm_locked(idx), "Stufe 1: Schmiede ausgegraut")
	check(tr("ab Rathaus Stufe %d") % g.stage_of("schmiede") != "", "Hinweis auf die Stufe")
	var hall: Dictionary = g.buildings.filter(func(b): return int(b.p) == 0 and str(b.type) == "dorfplatz")[0]
	eq(scr._own_building({"tk": "b", "t": int(hall.id)}), int(hall.id), "das Rathaus lässt sich wählen")
	scr._select(int(hall.id))
	eq(hud.prof_act(0), "upgrade", "Karte des Rathauses zeigt den Ausbau")
	eq(hud.prof_act(2), "", "das Rathaus lässt sich nicht abreißen")
	scr._deselect()
	hall.lvl = 2
	await frames(2)
	check(not hud.bm_locked(idx), "Stufe 2: Schmiede frei")
	hall.lvl = 1


## Ausbau-Stufen sichtbar (Gebäude-Bibliothek mesh_ausbau): Jede Stufe zeigt ihr eigenes Modell am selben Platz, ohne
## Verkleinern; das Rathaus baut mit Bauzeit um (die neue Stufe wächst sichtbar), Rauch und Turmspitze folgen.
## Ruhen Zeiger und Kamera, sucht das Zielen nur ab und zu; jede Änderung löst es im selben Bild aus.
func _quiet_aim() -> void:
	await open(7, true)
	scr.set_process(false)
	var tree := nearest("tree")
	look_at(Vector2(tree.x, tree.z))
	check(str(scr.hud.hover.get("tk", "")) == "n", "der Baum unter dem Fadenkreuz ist das Ziel")
	scr._aim_due(1.0)
	check(not scr._aim_due(0.0), "nichts bewegt: das Zielen ruht")
	check(scr._aim_due(scr.AIM_EVERY + 0.01), "nach kurzer Zeit schaut es wieder nach")
	scr.world.cam_at += Vector2(1, 0)
	scr.world._place_camera(true)
	check(scr._aim_due(0.0) and not scr._aim_due(0.0), "die Kamera bewegt sich: sofort, dann wieder Ruhe")
	scr._mouse = true
	InputRouter.mouse_pos += Vector2(3, 0)
	check(scr._aim_due(0.0) and not scr._aim_due(0.0), "der Zeiger bewegt sich: sofort, dann wieder Ruhe")
	scr.hud.ghost = "lager"
	check(scr._aim_due(0.0) and scr._aim_due(0.0), "mit einem Bauteil am Zeiger jedes Bild")
	scr.hud.ghost = ""
	# Ein Schaf zählt dort, wo es gerade grast, nicht nur an seiner Stelle.
	var w = scr.world
	for nid in w._sheep_life:
		var lid := int(w._sheep_life[nid])
		var nd: Dictionary = scr.game.nodes[int(nid)]
		var weg := Vector2(nd.x, nd.z) + Vector2(4, 0)
		w.leben.setze(lid, Vector3(weg.x, 0, weg.y))
		var t: Dictionary = w.target_at(weg, 0.3)
		check(not t.is_empty() and int(t.t) == int(nid), "das Schaf ist dort Ziel, wo es steht")
		break


## Ruhige Tafel (Kern 6, Perf): Die Tafel zeichnet nur neu, wenn sich etwas zeigt; das Aufleuchten einer Münze,
## Blickring, Fadenkreuz und Alarm liegen auf eigenen Ebenen. Der Zähler der Spieländerungen gehört nicht zum Spielstand.
func _quiet_hud() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var hud = scr.hud
	check(hud._low != null and hud._top != null and hud._low.get_parent() == hud and hud._top.get_parent() == hud, "Tafel hat zwei Ebenen")
	check(hud._low.show_behind_parent and not hud._top.show_behind_parent, "Ebene unten liegt unter der Tafel, oben darüber")
	check(not g.to_dict().has("rev"), "Änderungszähler nicht im Spielstand")
	var rev0 := g.rev
	g.step()
	check(g.rev > rev0, "ein Schritt zählt als Änderung")
	# Spiel und Zeiger angehalten: nichts ändert sich, die Tafel zeichnet nicht neu (nach den Vorschaubildern).
	scr.set_process(false)
	for k in 240:
		if hud.thumbs_ready():
			break
		await frames(1)
	await frames(2)
	var n0: int = hud.redraws
	await frames(10)
	check(hud.redraws - n0 <= 1, "ohne Änderung kein Neuzeichnen (%d in 10 Bildern)" % (hud.redraws - n0))
	# Der Vorrat ändert sich: einmal neu, das Aufleuchten danach ohne Neuzeichnen.
	g.players[0].res[0] = int(g.players[0].res[0]) + 5
	await frames(1)
	check(float(hud._flash[0]) > 0.0, "die Münze leuchtet auf")
	await frames(1)
	var n1: int = hud.redraws
	check(n1 > n0, "neuer Vorrat zeichnet die Tafel neu")
	await frames(4)
	check(hud.redraws - n1 <= 1, "das Aufleuchten zeichnet die Tafel nicht neu (%d)" % (hud.redraws - n1))
	# Sicherheitsnetz: spätestens alle REDRAW_MAX Bilder einmal.
	var n2: int = hud.redraws
	await frames(hud.REDRAW_MAX + 4)
	check(hud.redraws > n2, "spätestens nach %d Bildern neu" % hud.REDRAW_MAX)
	# Ein eigenes Feld der Tafel ändert sich: gleich im nächsten Bild neu.
	var n3: int = hud.redraws
	hud.bm_open = not hud.bm_open
	await frames(2)
	check(hud.redraws > n3, "geändertes Feld zeichnet neu")
	hud.bm_open = not hud.bm_open
	# Die Leiste hat ihre eigene Ebene: Neuer Vorrat, der an ihr nichts ändert, zeichnet sie nicht neu; fehlt er für
	# einen Preis, schon.
	check(hud._leiste.get_parent() == hud and hud._leiste.show_behind_parent, "Leiste liegt auf eigener Ebene unter der Tafel")
	for r in g.players[0].res.size():
		g.players[0].res[r] = 90
	await frames(3)
	hud._bar_n = 0
	var b0: int = hud.bar_redraws
	var n4: int = hud.redraws
	g.players[0].res[0] = 91
	await frames(3)
	check(hud.redraws > n4 and hud.bar_redraws == b0, "mehr Vorrat zeichnet die Tafel neu, die Leiste nicht")
	for r in g.players[0].res.size():
		g.players[0].res[r] = 0
	await frames(3)
	check(hud.bar_redraws > b0, "fehlende Ware zeichnet die Leiste neu")
	# Die Teile der Kopfzeile ebenso: Neuer Vorrat zeichnet nur den Vorrat neu, nicht Volk und Nachbarn.
	hud._felder.volk.n = 0
	hud._felder.nachbarn.n = 0
	var fr: Dictionary = hud.feld_redraws.duplicate()
	g.players[0].res[0] = 7
	await frames(3)
	check(hud.feld_redraws.vorrat > fr.vorrat, "neuer Vorrat zeichnet den Vorrat neu")
	check(hud.feld_redraws.volk == fr.volk and hud.feld_redraws.nachbarn == fr.nachbarn, "neuer Vorrat lässt Volk und Nachbarn in Ruhe")
	hud.pause_hover = not hud.pause_hover
	await frames(3)
	check(hud.feld_redraws.volk > fr.volk, "Maus auf der Pause zeichnet ihren Teil neu")
	hud.pause_hover = not hud.pause_hover
	# Der Bildfilter gilt für die ganze Tafel, nicht nur dort, wo Münzen liegen (sonst wirken die Symbole gerastert).
	check(hud._leiste.maler.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		and hud.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Warensymbole werden weich verkleinert")
	# Gezeigt wird die Leiste als ein Bild: Es deckt alle Plätze ab und liegt genau auf den Bildschirmpixeln.
	var bild: Rect2 = hud._leiste.lage() * hud._leiste._ziel
	check(hud._leiste._ziel.encloses(hud.bar_rect(0).merge(hud.bar_rect(hud.slots.size() - 1))), "Bild der Leiste deckt alle Plätze ab")
	check(bild.size.is_equal_approx(Vector2(hud._leiste._vp.size)) and bild.position.is_equal_approx(bild.position.round()),
		"Bild der Leiste liegt auf ganzen Pixeln (%s)" % bild)
	scr.set_process(true)


## Pfade über mehrere Bilder (Kern 6, Perf): Mit Budget rechnet ein Bild nur einen Teil der neuen Pfade, das alte Netz
## bleibt stehen, bis alle da sind; am Ende liegen genau dieselben Pfade wie sofort gerechnet.
func _trails_spread() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var w = scr.world
	var s: Vector2 = g.players[0].start
	for k in 5:
		var at := s + Vector2.from_angle(TAU * k / 5.0 + 0.3) * 16.0
		g._add_building("huette", 0, at.x, at.y, k, true)
	w.sync()
	var full: Array = w.trail_lines.duplicate()
	check(full.size() >= 5, "Pfade zu den Hütten (%d)" % full.size())
	var node0 = w._trail_node
	w._trail_cache = {}
	w._path_key = ""
	w._sync_paths(1)
	check(w._trail_pending, "über dem Budget: Pfade folgen später")
	check(w._trail_node == node0 and w.trail_lines.size() == full.size(), "bis dahin bleibt das alte Netz")
	var rounds := 1
	while w._trail_pending and rounds < 200:
		w._sync_paths(1)
		rounds += 1
	check(not w._trail_pending and rounds > 2, "über mehrere Bilder fertig (%d)" % rounds)
	eq(w.trail_lines, full, "am Ende dieselben Pfade wie sofort gerechnet")
	check(w._trail_node != node0, "das Netz ist neu gebaut")


## Mauerecke (Mattis 26.12.2026): Zielen auf die Ecke trifft die Ecke (nicht den Abschnitt und nicht den Turm daneben), sie
## hat eine eigene Karte, und erst deren Knopf macht einen Turm daraus. Maus, Finger und Controller gleich.
func _wall_corner_card() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var hud = scr.hud
	g.players[0].res = [500, 500, 500, 500, 500]
	var a: Vector2 = g.players[0].start + Vector2(-4, 14)
	var flat := g._add_building("palisade", 0, a.x + 2.0, a.y, 0, true)
	var near := g._add_building("palisade", 0, a.x + 6.0, a.y, 0, true)
	var side := g._add_building("palisade", 0, a.x, a.y + 2.0, 2, true)
	var tower := g._add_building("wachturm", 0, a.x + 6.0, a.y, 0, true)
	tower["on_wall"] = int(near.id)
	w.sync()
	for dist in [16.0, 24.0, 38.0]:
		w.cam_at = a
		w.cam_dist = dist
		w._place_camera(true)
		await frames(3)
		for up in [0.2, 1.2, 2.2]:
			scr._deselect()
			await _mouse_click(w.screen_of(a, up))
			eq(str(hud.picked().get("k", "")), "e", "Abstand %d, Höhe %.1f: Klick auf die Ecke wählt die Ecke" % [int(dist), up])
			eq(hud.sel, -1, "und kein Gebäude daneben")
		for b in [flat, side]:
			scr._deselect()
			await _mouse_click(w.screen_of(Vector2(b.x, b.z), 0.8))
			eq(hud.sel, int(b.id), "Abstand %d: Klick auf den Abschnitt wählt den Abschnitt" % int(dist))
		scr._deselect()
		await _mouse_click(w.screen_of(Vector2(tower.x, tower.z), 2.5))
		eq(hud.sel, int(tower.id), "Abstand %d: der Turm daneben bleibt der Turm" % int(dist))
	w.cam_at = a
	w.cam_dist = 20.0
	w._place_camera(true)
	await frames(3)
	var count: int = g.buildings.size()
	await _mouse_click(w.screen_of(a, 1.0))
	await _mouse_click(w.screen_of(a, 1.0))
	eq(g.buildings.size(), count, "bloßes Klicken baut nichts, auch nicht zweimal")
	var pk: Dictionary = hud.picked()
	eq(hud.pick_name(pk), tr("Ecke der Palisade"), "eigener Name auf der Karte")
	check(hud.pick_info(pk) != "", "ein Satz dazu")
	eq([hud.prof_act(0), hud.prof_act(1), hud.prof_act(2)], ["corner", "", ""], "ein Knopf: zum Turm aufwerten")
	check(not hud.prof_locked(0), "bezahlbar")
	await frames(2)
	check(w._cursor(0).marker.visible and Vector2(w._cursor(0).marker.position.x, w._cursor(0).marker.position.z).distance_to(a) < 0.1, "der Ring liegt um die Ecke")
	check(hud.layout_findings().is_empty(), "Karte sauber: %s" % str(hud.layout_findings()))
	g.players[0].res = [0, 0, 0, 0, 0]
	await _mouse_click(hud.prof_rect(0).get_center())
	eq(g.buildings.size(), count, "ohne Vorrat gesperrt")
	g.players[0].res = [500, 500, 500, 500, 500]
	await _mouse_click(hud.prof_rect(0).get_center())
	eq(g.buildings.size(), count + 1, "der Knopf macht den Turm")
	var tw: Dictionary = g.buildings[-1]
	check(str(tw.type) == "wachturm" and Vector2(tw.x, tw.z).distance_to(a) < 0.05, "genau auf der Ecke")
	check(not g.building(int(flat.id)).is_empty() and not g.building(int(side.id)).is_empty(), "beide Abschnitte stehen noch")
	check(hud.picked().is_empty(), "die Karte der Ecke ist zu")
	tw.done = true
	tw.work = 0
	g.step()
	w.sync()
	await frames(3)
	check(w._built.has(int(tw.id)) and (w._built[int(tw.id)].body as MeshInstance3D).mesh != null, "das Modell des Turms steht")
	scr._deselect()
	await _mouse_click(w.screen_of(a, 1.5))
	eq(hud.sel, int(tw.id), "jetzt trifft ein Klick dort den Eckturm")
	# Controller: Fadenkreuz auf eine Ecke, A zeigt ihre Karte.
	var c2: Vector2 = a + Vector2(0, 12)
	g._add_building("steinmauer", 0, c2.x + 2.0, c2.y, 0, true)
	g._add_building("steinmauer", 0, c2.x, c2.y + 2.0, 2, true)
	w.sync()
	w.cam_at = c2
	w._place_camera(true)
	await frames(3)
	scr._deselect()
	InputRouter.mouse_active = false
	press(&"right")
	await frames(2)
	w.cam_at = c2
	w._place_camera(true)
	scr._mouse = false
	scr._aim()
	scr._send()
	eq(str(hud.picked().get("k", "")), "e", "Controller: A auf der Ecke zeigt ihre Karte")
	eq(hud.pick_cmd("corner"), ["corner", [hud.pick.x, hud.pick.z, "eckturm"]], "aus Stein wird der Eckturm")
	# Finger: Tippen zeigt die Karte.
	scr._deselect()
	InputRouter.set_touch_mode(true)
	await frames(2)
	await _tap(w.screen_of(c2, 1.0))
	eq(str(hud.picked().get("k", "")), "e", "Finger: Tippen auf die Ecke zeigt ihre Karte")
	InputRouter.set_touch_mode(false)
	await frames(2)


## Auswahl-System (Kern 6): Schmuck, Beiwerk der Landschaft und Quellen haben eine eigene Karte an der Stelle der
## Gebäudekarte. Schmuck entfernen (Kosten zurück), Beiwerk räumen (Spielstand), an Quellen schicken und abrufen.
func _pick_cards() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var w = scr.world
	var hud = scr.hud
	g.players[0].res = [500, 500, 500, 500, 500]
	var s: Vector2 = g.players[0].start
	# Schmuck: Laterne setzen, anwählen, entfernen.
	var at := Vector2(INF, INF)
	for ring in range(6, 16):
		for k in 12:
			var c := s + Vector2.from_angle(TAU * k / 12.0) * ring
			if at.x == INF and g.why_not_decor(0, "laterne", c.x, c.y, 0) == "":
				at = c
	check(g.cmd(0, "decor", ["laterne", at.x, at.y, 0]), "Laterne gesetzt")
	w.sync()
	var pk: Dictionary = w.pick_at(at, 0)
	eq(str(pk.get("k", "")), "d", "Klick auf die Laterne findet Schmuck")
	scr._pick_at = at
	scr._on_pressed(InputRouter.KEYBOARD, &"d_pick")
	eq(hud.picked(), pk, "die Laterne ist gewählt")
	check(scr._open_panel() and hud.covers(hud.prof_panel().get_center()), "ihre Karte steht und deckt den Boden darunter")
	eq(hud.pick_name(pk), tr("Laterne"), "Name auf der Karte")
	eq(hud.prof_act(2), "remove", "Knopf: Entfernen")
	eq(hud.prof_act(0), "", "Schmuck hat sonst keine Aufgabe")
	await frames(2)
	var res0: Array = (g.players[0].res as Array).duplicate()
	scr._choose_prof(2)
	check(g.decor_by_id(int(pk.id)).is_empty(), "Laterne entfernt")
	var back := 0
	for r in 5:
		back += int(g.players[0].res[r]) - int(res0[r])
	check(back > 0, "Kosten zurück (%d)" % back)
	check(hud.picked().is_empty(), "Karte zu")
	# Klick ins Leere schließt die Karte.
	check(g.cmd(0, "decor", ["laterne", at.x, at.y, 0]), "Laterne neu")
	w.sync()
	scr._pick(w.pick_at(at, 0))
	check(not hud.picked().is_empty(), "wieder gewählt")
	scr._on_pressed(InputRouter.KEYBOARD, &"d_unsel")
	check(hud.picked().is_empty(), "Klick ins Leere schließt die Karte")
	# Beiwerk der Landschaft räumen.
	var prop: Dictionary = {}
	for pr in w.props:
		if bool(pr.get("free", true)) and prop.is_empty():
			prop = pr
	check(not prop.is_empty(), "es gibt Beiwerk")
	if not prop.is_empty():
		var pa: Vector2 = prop.at
		g._reveal(0, pa, 10.0)
		w.update(0.0, 0.016, false)
		await frames(3)
		var pp: Dictionary = w.pick_at(pa, 0)
		eq(str(pp.get("k", "")), "p", "Klick auf Beiwerk findet es")
		scr._pick(pp)
		eq(hud.prof_act(2), "clear", "Knopf: Räumen")
		check(hud.pick_name(pp) != "", "Beiwerk hat einen Namen")
		await frames(2)
		scr._choose_prof(2)
		check(g.is_cleared(pa.x, pa.y), "geräumt (im Spielstand)")
		check(not (prop.node as MeshInstance3D).visible, "das Beiwerk ist weg")
		check(w.pick_at(pa, 0).get("k", "") != "p", "Geräumtes ist nicht mehr anwählbar")
	# Quelle: Karte mit Rest und Arbeitsplätzen, Schicken und Abrufen.
	var t := -1
	for i in g.nodes.size():
		if t < 0 and int(g.nodes[i].left) > 0 and Vector2(g.nodes[i].x, g.nodes[i].z).distance_to(s) < 30.0 and g.explored(0, float(g.nodes[i].x), float(g.nodes[i].z)):
			t = i
	check(t >= 0, "Quelle in der Nähe")
	if t >= 0:
		scr._pick_target({"tk": "n", "t": t})
		eq(str(hud.picked().get("k", "")), "n", "Quelle gewählt")
		eq(hud.prof_act(1), "send_n", "Knopf: Schicken")
		eq(hud.prof_act(0), "recall_n", "Knopf: Abrufen")
		await frames(2)
		var busy0 := g.islanders.filter(func(i): return str(i.tk) == "n" and int(i.t) == t).size()
		scr._choose_prof(1)
		var busy1 := g.islanders.filter(func(i): return str(i.tk) == "n" and int(i.t) == t).size()
		eq(busy1, busy0 + 1, "ein Bewohner geht hin")
		scr._choose_prof(0)
		var busy2 := g.islanders.filter(func(i): return str(i.tk) == "n" and int(i.t) == t).size()
		eq(busy2, busy0, "abgerufen")
		check(not hud.picked().is_empty(), "die Karte bleibt nach Schicken und Abrufen")
	# Tier: Karte mit Namen, nur zum Ansehen; ist es fort, schließt sie.
	var aid := -1
	for id in w.leben.ids():
		var o: Vector3 = w.leben.ort(id)
		if aid < 0 and o.y < w.ground(o.x, o.z) + 1.0 and not w._sheep_life.values().has(id) and not str(w.TierArt.modul(str(w.leben.art_von(id))).resource_path).ends_with("tier_insekt.gd"):
			aid = id
	check(aid >= 0, "es gibt Tiere am Boden")
	if aid >= 0:
		var o: Vector3 = w.leben.ort(aid)
		g._reveal(0, Vector2(o.x, o.z), 6.0)
		var ta: Dictionary = w.animal_at(Vector2(o.x, o.z), 0)
		eq(str(ta.get("k", "")), "t", "Klick auf ein Tier findet es")
		scr._pick(ta)
		check(hud.pick_name(ta) != "" and hud.pick_name(ta) != str(ta.art), "das Tier hat einen Namen (%s)" % hud.pick_name(ta))
		eq(hud.prof_act(0) + hud.prof_act(1) + hud.prof_act(2), "", "Tiere: nur ansehen")
		await frames(2)
		w.leben.entferne(int(ta.id))
		await frames(2)
		check(hud.pick.is_empty(), "Tier fort: Karte zu")
	# Ein Schaf, das Wolle gibt, ist eine Quelle: Es zeigt die Karte der Quelle, nicht die eines Tiers.
	for sid in w._sheep_life:
		var so: Vector3 = w.leben.ort(int(w._sheep_life[sid]))
		check(w.animal_at(Vector2(so.x, so.z), 0).get("id", -1) != int(w._sheep_life[sid]), "Woll-Schaf ist kein Tier der Auswahl")
		break
	for a in w.TierArt.arten():
		check(hud.ANIMAL_NAMES.has(a), "Name für %s" % a)
	# Räuberlager: Karte mit den Räubern.
	if not g.camps.is_empty():
		var c: Dictionary = g.camps[0]
		g._reveal(0, Vector2(c.x, c.z), 6.0)
		var cp: Dictionary = w.pick_at(Vector2(c.x, c.z), 0)
		eq(str(cp.get("k", "")), "c", "Klick aufs Räuberlager")
		scr._pick(cp)
		eq(hud.pick_name(cp), tr("Räuberlager"), "Name des Lagers")
		await frames(2)
	# Ein eigenes Gebäude wählen ersetzt die Auswahl.
	var hall: Dictionary = g.buildings.filter(func(b): return int(b.p) == 0 and str(b.type) == "dorfplatz")[0]
	scr._select(int(hall.id))
	check(hud.picked().is_empty() and hud.sel == int(hall.id), "Gebäude statt Auswahl")
	scr._deselect()


## Online-Chat (Kern 6): offline gibt es keinen; online öffnet T oder der Knopf die Eingabe, beim Tippen bekommt das
## Dorf keine Taste (WASD, Leertaste), Enter schickt, Esc schließt; Zeilen anderer erscheinen mit Namen.
func _key(code: Key, uni := 0, down := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.unicode = uni
	ev.pressed = down
	Input.parse_input_event(ev)
	await frames(1)


func _type(text: String) -> void:
	for ch in text:
		var code: Key = OS.find_keycode_from_string(ch.to_upper()) if ch != " " else KEY_SPACE
		await _key(code, ch.unicode_at(0))
		await _key(code, 0, false)


func _chat_view() -> void:
	await open(7, true)
	check(scr.chat == null and scr.chat_view == null, "offline kein Chat")
	var h := ChatHost.new()
	scr.net_host = h
	scr._chat_setup()
	var cv = scr.chat_view
	check(cv != null and scr.chat != null, "online: Chat-Tafel da")
	await frames(2)
	var got := {"n": 0}
	var on_press := func(_d, _c): got.n += 1
	InputRouter.pressed.connect(on_press)
	await _key(KEY_T, 116)
	await _key(KEY_T, 0, false)
	check(cv.open, "T öffnet die Eingabe")
	got.n = 0
	await _type("wasd ok")
	eq(cv.draft, "wasd ok", "getippt")
	eq(got.n, 0, "das Dorf bekommt beim Tippen keine Taste")
	await _key(KEY_BACKSPACE)
	eq(cv.draft, "wasd o", "Rücktaste löscht")
	await _key(KEY_ENTER)
	check(not cv.open, "Enter schickt und schließt")
	eq(scr.chat.lines.size(), 1, "Zeile im Protokoll")
	eq(h.out, [{"t": "chat", "p": scr.me, "m": "wasd o"}], "an alle verteilt")
	eq(got.n, 0, "auch Enter ging nicht ans Dorf")
	# Zeile eines Gastes, Knopf mit der Maus.
	h.remote_chat.emit(3, 1, "Gruß vom Nachbarn")
	eq(scr.chat.lines.size(), 2, "Zeile des Nachbarn")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = get_tree().root.get_final_transform() * scr.hud.chat_button().get_center()
	Input.parse_input_event(click)
	await frames(2)
	check(cv.open, "Knopf öffnet")
	await _key(KEY_ESCAPE)
	check(not cv.open, "Esc schließt")
	check(not scr.is_paused(), "Esc im Chat öffnet nicht die Pause")
	eq(scr.game.journal, null, "nichts im Spiel")
	InputRouter.pressed.disconnect(on_press)
	scr.chat.close()
	scr.net_host = null


## Steuerung (Kern 6): Bau-Panel und Schmucktafel stehen links (rechts bleibt die eigene Welt frei); das Mausrad
## dreht ein Bauteil am Zeiger, ohne zu zoomen; die Hinweise zeigen Maus-Symbole statt „Linksklick“.
func _steuerung() -> void:
	await open(7, true)
	var hud = scr.hud
	for panel in [hud.bm_panel(), hud.pal_panel()]:
		eq((panel as Rect2).position.x, hud.PANEL_LEFT, "Tafel links verankert")
		check((panel as Rect2).end.x < hud.size.x * 0.5, "die rechte Bildhälfte bleibt frei (%s)" % str(panel))
	for row in hud.menu.size():
		check((hud.menu[row] as Array).size() <= hud.BM_PAGE, "jede Art passt ins schmalere Raster")
	await frames(2)
	# Mausrad mit Bauteil: dreht, zoomt nicht.
	hud.ghost = "huette"
	var rot0: int = scr._ghost_rot
	var dist0: float = scr.steuerung.kam.dist
	scr._on_wheel(1, hud.size * 0.5)
	eq(scr._ghost_rot, posmod(rot0 + 1, 8), "Mausrad dreht das Teil")
	scr._on_wheel(-1, hud.size * 0.5)
	scr._on_wheel(-1, hud.size * 0.5)
	eq(scr._ghost_rot, posmod(rot0 - 1, 8), "zurück und weiter")
	await frames(3)
	eq(scr.steuerung.kam.dist, dist0, "dabei kein Zoom")
	# Hinweise mit der Maus: Symbole, das Rad heißt „Drehen“.
	hud.mouse = true
	hud.device_kind = "keyboard"
	var keys: Array = hud.hint_pairs().map(func(pr): return str(pr[0]))
	check("m:lmb" in keys and "m:wheel" in keys and "m:rmb" in keys, "Maus-Symbole beim Setzen (%s)" % str(keys))
	check(not keys.has(tr("Linksklick")), "kein Wort „Linksklick“ mehr")
	scr._stop_ghost()
	keys = hud.hint_pairs().map(func(pr): return str(pr[0]))
	check("m:drag" in keys, "ohne Teil: Ziehen zieht den Rahmen (%s)" % str(keys))
	# Ohne Bauteil zoomt das Rad wie bisher.
	scr._on_wheel(1, hud.size * 0.5)
	await frames(20)
	check(absf(scr.steuerung.kam.dist - dist0) > 0.01, "ohne Teil zoomt das Rad")


func _ausbau_models() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var w = scr.world
	var Gebaeude = load("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
	g.players[0].res = [5000, 5000, 5000, 5000, 5000]
	var hall: Dictionary = g.buildings.filter(func(b): return int(b.p) == 0 and str(b.type) == "dorfplatz")[0]
	var col: Color = w._colors[0]
	w.sync()
	var e: Dictionary = w._built[int(hall.id)]
	check((e.body as MeshInstance3D).mesh == Gebaeude.mesh_ausbau("dorfplatz", col, 1), "Rathaus Stufe 1: heutiges Modell")
	eq(Gebaeude.max_ausbau("dorfplatz"), g.max_level("dorfplatz"), "so viele Rathaus-Modelle wie Stufen")
	# Ausbau mit Bauzeit: die nächste Stufe wächst als eigenes Modell mit Gerüst.
	check(g.cmd(0, "upgrade", [int(hall.id)]), "Rathaus baut aus")
	check(g.upgrading(hall) > 0, "der Ausbau braucht Zeit")
	w.sync()
	await frames(1)
	var um: MeshInstance3D = e.get("umbau")
	check(um != null, "Umbau steht")
	if um != null:
		check(um.mesh == Gebaeude.mesh_ausbau("dorfplatz", col, 2), "der Umbau zeigt Stufe 2")
		var cut0: float = (um.material_override as ShaderMaterial).get_shader_parameter("cut")
		for k in g.upgrade_ticks(hall) / 2:
			g.step()
		w.update(0.0, 0.016, false)
		var cut1: float = (um.material_override as ShaderMaterial).get_shader_parameter("cut")
		check(cut1 > cut0 + 0.5, "der Umbau wächst (%.2f → %.2f)" % [cut0, cut1])
		check(cut1 < Gebaeude.hoehe_ausbau("dorfplatz", col, 2), "halb fertig: noch nicht ganz oben")
		check((e.scaf as MeshInstance3D).visible, "Gerüst beim Umbau")
	while g.upgrading(hall) > 0:
		g.step()
	w.update(0.0, 0.016, false)
	eq(g.level(hall), 2, "Rathaus Stufe 2")
	check((e.body as MeshInstance3D).mesh == Gebaeude.mesh_ausbau("dorfplatz", col, 2), "Rathaus zeigt Stufe 2")
	eq(float(e.get("k", 1.0)), 1.0, "Stufe 2 ohne Verkleinern/Wachsen (up.scale gilt nicht mehr)")
	check(e.get("umbau") == null, "Umbau weg")
	check(not (e.scaf as MeshInstance3D).visible, "Gerüst weg")
	check(w.level_height(hall) > Gebaeude.hoehe_ausbau("dorfplatz", col, 1) + 0.5, "Stufe 2 ist höher")
	# Sofortiger Ausbau (Hütte): Modell und Rauch der Stufe.
	var spot := Vector2.ZERO
	var s0: Vector2 = g.players[0].start
	for a in 32:
		var q := s0 + Vector2.from_angle(TAU * a / 32.0) * 11.0
		if g.why_not_place(0, "huette", q.x, q.y, false) == "":
			spot = q
			break
	check(spot != Vector2.ZERO, "Platz für eine Hütte")
	check(g.cmd(0, "build", ["huette", spot.x, spot.y, 0]), "Hütte gesetzt")
	var hut: Dictionary = g.buildings[g.buildings.size() - 1]
	hut.done = true
	hut.work = 0
	w.sync()
	for lvl in [2, 3]:
		check(g.cmd(0, "upgrade", [int(hut.id)]), "Hütte auf Stufe %d" % lvl)
		w.sync()
		var he: Dictionary = w._built[int(hut.id)]
		check((he.body as MeshInstance3D).mesh == Gebaeude.mesh_ausbau("huette", col, lvl), "Hütte zeigt Stufe %d" % lvl)
		eq(float(he.get("k", 1.0)), 1.0, "Hütte Stufe %d am selben Platz ohne Verkleinern" % lvl)
		var sm: Node3D = he.get("smoke")
		var want: Vector3 = Gebaeude.rauch_ausbau("huette", lvl)
		if want != Vector3.ZERO:
			check(sm != null and sm.position.is_equal_approx(want), "Rauch am Kamin der Stufe %d" % lvl)
	# Aller Kaminrauch steckt in einem MultiMesh: je Kamin gleich viele Ballen, der erste am Kaminkopf in der Welt.
	var kamine: int = w._built.values().filter(func(x): return x.has("smoke") and (x.root as Node3D).visible).size()
	check(kamine > 0, "Rauch: mindestens ein Kamin")
	eq(w._smoke.multimesh.instance_count, kamine * w._smoke.BALLEN, "Rauch: Ballen je Kamin")
	var hut_e: Dictionary = w._built[int(hut.id)]
	var kopf: Vector3 = (hut_e.root as Node3D).transform * (hut_e.smoke as Node3D).position
	# Die Kaminliste statt der MultiMesh-Lagen: Ohne Fenster gibt der Renderer keine Lagen zurück.
	check(Array(w._smoke.kamine).any(func(at): return (at as Vector3).is_equal_approx(kopf)), "Rauch: Kaminkopf der Hütte dabei")
	# Verdecktes Haus raucht nicht, wieder sichtbar raucht es.
	(hut_e.root as Node3D).visible = false
	w._smoke_dirty = true
	w._sync_smoke()
	eq(w._smoke.multimesh.instance_count, (kamine - 1) * w._smoke.BALLEN, "Rauch: verdecktes Haus raucht nicht")
	w._veil_buildings()
	w._sync_smoke()
	eq(w._smoke.multimesh.instance_count, kamine * w._smoke.BALLEN, "Rauch: wieder sichtbar")
	# Laden: Stufe 3 steht gleich richtig da.
	var data: Dictionary = g.to_dict()
	var g2 := DGame.new()
	g2.from_dict(g.cfg, data)
	var e2 := g2.buildings.filter(func(b): return int(b.id) == int(hut.id))
	eq(g2.level(e2[0]) if not e2.is_empty() else 0, 3, "geladen: Hütte Stufe 3")
	await open(7, true)
	scr.game.from_dict(scr.game.cfg, data)
	scr.world.sync()
	var le: Dictionary = scr.world._built.get(int(hut.id), {})
	check(not le.is_empty() and (le.body as MeshInstance3D).mesh == Gebaeude.mesh_ausbau("huette", scr.world._colors[0], 3), "geladen zeigt Stufe 3")


## Hoftiere an den Gebäuden: jede Art aus der Tier-Bibliothek und zahm (Lebensraum „hof“); am fertigen Lager steht
## der Ochse, am Dorfplatz laufen Ferkel und Spatzen.
func _farm_animals() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var TierArt = load("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
	var hof := {}
	for e in TierArt.LEBENSRAUM.hof:
		hof[str(e[0])] = true
	for type in w.FARM_ANIMALS:
		check(g.cfg.buildings.has(type), "%s ist ein Gebäude" % type)
		for e in w.FARM_ANIMALS[type]:
			check(TierArt.gibt(str(e[0])), "%s gibt es in der Bibliothek" % e[0])
			# Schaf und Lamm im Pferch kommen von der Heide, sie sind ebenso zahm.
			check(hof.has(str(e[0])) or str(e[0]) in ["schaf", "lamm"], "%s ist ein zahmes Hoftier" % e[0])
	w.sync()
	var kinds := {}
	for id in w.leben.ids():
		kinds[w.leben.art_von(id)] = true
	if w._tree_low:
		check(not kinds.has("ferkel") and not kinds.has("spatz"), "unter Stufe high: nur die alten Hoftiere")
	else:
		check(kinds.has("ferkel") and kinds.has("spatz"), "am Dorfplatz Ferkel und Spatzen")
	# Kern 6: jedes zahme Hoftier der Bibliothek lebt an einem Gebäude, auch Ziegenbock, Ochse und Pony.
	var used := {}
	for type in w.FARM_ANIMALS:
		for e in w.FARM_ANIMALS[type]:
			used[str(e[0])] = true
	for a in ["hausziege", "ziegenbock", "zicklein", "ferkel", "ochse", "pony", "kueken", "spatz", "elster", "marienkaefer"]:
		check(used.has(a), "%s lebt an einem Gebäude" % a)
	for type in ["reiterstall", "bauernkate", "goepel"]:
		check(w.FARM_ANIMALS.has(type), "%s hat Hoftiere" % type)
	# Schilf am Teichrand statt Einzelhalmen: Büschel nahe am Wasser, nicht mitten im Teich.
	var reeds := {}
	w._pond_reeds(reeds)
	var ponds: Array = g.patches.filter(func(pt): return str(pt.kind) == "teich")
	if not ponds.is_empty():
		var n := 0
		for key in reeds:
			check(str(key).begins_with("schilf|"), "am Teich nur Schilf (%s)" % key)
			for e in reeds[key]:
				n += 1
				var near := 1e9
				for pt in ponds:
					near = minf(near, absf(Vector2(e.x, e.y).distance_to(Vector2(pt.x, pt.z)) - float(pt.r) * DGame.POND_WATER))
				check(near < 1.5, "Schilf am Rand des Wassers (%.2f)" % near)
		check(n >= ponds.size() * 8, "genug Schilf an %d Teichen (%d)" % [ponds.size(), n])


## Landschaften in der Welt: Bäume je Landschaft (Windflüchter auf Heide und Fels, Weide am Teich), Saum an den
## Grenzen, reicheres Beiwerk; alles in wenigen MultiMeshes (eines je Art und Variante).
func _biome_mix() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var BiProps = load("res://scripts/aufbau/inhalt/biome/bi_props.gd")
	var by := {}
	for nd in g.nodes:
		if str(nd.kind) != "tree":
			continue
		var b := g.biome_at(float(nd.x), float(nd.z))
		var t: int = w.node_variant(nd)
		check(t >= 0 and t < BiProps.varianten("tree"), "Baumart aus der Bibliothek (%d)" % t)
		if not by.has(b):
			by[b] = {}
		by[b][t] = true
		if not g.in_pond(float(nd.x), float(nd.z), w.WILLOW_POND):
			var mix: Array = w.TREES_BY_BIOME.get(b, w.TREE_MIX)
			var allowed := mix.map(func(v): return int(w.TREES_LOW.get(v, v)) if w._tree_low else v)
			check(t in allowed, "%s: Baumart %d passt zur Landschaft" % [b, t])
	check((by.get("wald", {}) as Dictionary).size() >= 4, "im Wald mehrere Baumarten (%d)" % (by.get("wald", {}) as Dictionary).size())
	# Saum: nur nahe einer Grenze, mehrere Arten, kein Teil auf dem Wasser.
	var seam := {}
	w._biome_cells = PackedByteArray()
	w._seam_spots(seam)
	var parts := 0
	for key in seam:
		for e in seam[key]:
			parts += 1
			var at := Vector2(e.x, e.y)
			check(not g.in_pond(at.x, at.y), "Saum nicht im Teich")
			var a := g.biome_at(at.x, at.y)
			var near := false
			for j in 8:
				var o: Vector2 = Vector2.from_angle(TAU * j / 8.0) * (float(w.SEAM_W) + float(w.BIOME_CELL) * 1.5)
				near = near or g.biome_at(at.x + o.x, at.y + o.y) != a
			check(near, "Saum liegt an einer Grenze (%s)" % str(at))
			if parts > 400:
				break
		if parts > 400:
			break
	check(parts > 200 and seam.size() >= 10, "Saum mit vielen Teilen und Arten (%d, %d)" % [parts, seam.size()])
	for b in w.RARE:
		for e in w.RARE[b]:
			check(BiProps.varianten(str(e[0])) > 0, "Beiwerk %s gibt es in der Bibliothek" % e[0])
	var mms := 0
	for c in w.get_children():
		if c is MultiMeshInstance3D:
			mms += 1
	check(mms <= 170, "höchstens 170 MultiMeshes in der Welt (%d)" % mms)


## Bodenplatten in der Schmucktafel: alle Platten der Bibliothek, Gesperrtes ausgegraut mit der Stufe; jeder Platz
## mindestens 44 pt; die Tafel bleibt im Bild über der Leiste.
func _plate_menu() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var hud = scr.hud
	g.players[0].res = [500, 500, 500, 500, 500]
	hud.pal_open = true
	await frames(2)
	var kies: int = (hud.palette as Array).find("platte_kies")
	var marmor: int = (hud.palette as Array).find("platte_marmor")
	check(kies >= 0 and marmor >= 0, "Platten in der Schmucktafel")
	eq(hud.pal_stage(kies), 0, "Kies: Stufe 1, frei")
	check(not hud.pal_locked(kies), "Kies wählbar")
	eq(hud.pal_stage(marmor), 4, "Marmor braucht Stufe 4")
	check(hud.pal_locked(marmor), "Marmor ausgegraut")
	var view := Rect2(Vector2.ZERO, hud.size)
	check(view.encloses(hud.pal_panel()), "Tafel mit Platten im Bild")
	check(hud.PAL_SLOT.x >= 44.0 and hud.PAL_SLOT.y >= 44.0, "Plätze groß genug zum Tippen")
	check(hud.pal_rect(marmor).end.y <= hud.pal_panel().end.y, "letzte Reihe in der Tafel")
	hud.pal_open = false
	await frames(1)


## Trampelpfade weichen Schmuck aus (Mattis 25.12.2026, Foto: Fässer mitten auf dem Weg): Steht ein Teil auf der
## geraden Linie, schlängelt sich der Pfad drumherum; ein Tor lässt ihn durch.
func _trail_around_decor() -> void:
	await open(7)
	var g: DGame = scr.game
	var w = scr.world
	var s: Vector2 = g.players[0].start
	for nd in g.nodes:
		if Vector2(nd.x, nd.z).distance_to(s) < 34.0:
			nd.left = 0
	g.decor = g.decor.filter(func(d): return Vector2(d.x, d.z).distance_to(s) > 34.0)
	var h := g._add_building("huette", 0, s.x + 20.0, s.y, 4, true)
	w.sync()
	w._path_key = ""
	w._sync_paths()
	# Mitte des Pfads zur Hütte; dorthin kommen Fässer.
	var line: PackedVector2Array = PackedVector2Array()
	for l in w.trail_lines:
		if (l as PackedVector2Array)[-1].distance_to(Vector2(h.x, h.z)) < 6.0 or (l as PackedVector2Array)[0].distance_to(Vector2(h.x, h.z)) < 6.0:
			line = l
	if not check(line.size() > 4, "Pfad zur Hütte"):
		return
	var mid: Vector2 = line[line.size() / 2]
	g.decor.append({"id": 900, "type": "faesser", "p": 0, "x": mid.x, "z": mid.y, "rot": 0, "gift": false})
	g.decor_rev += 1
	w.sync()
	w._sync_paths()
	var gap: float = w.trail_decor_r("faesser") - 0.05
	var hit := false
	for l in w.trail_lines:
		for q in l:
			hit = hit or q.distance_to(mid) < gap
	check(not hit, "der Pfad geht um die Fässer herum")
	# Ein Tor auf dem Pfad: Der Pfad bleibt, wo er ist.
	g.decor = g.decor.filter(func(d): return int(d.id) != 900)
	g.decor.append({"id": 901, "type": "zauntor", "p": 0, "x": mid.x, "z": mid.y, "rot": 2, "gift": false})
	g.decor_rev += 1
	w.sync()
	w._sync_paths()
	var through := false
	for l in w.trail_lines:
		for q in l:
			through = through or q.distance_to(mid) < 0.6
	check(through, "durch ein Tor läuft der Pfad hindurch")


## Boden an der Mauer in der Hand (Mattis 25.12.2026): Nah an einer Mauer rastet die Bordkante bündig an, auf die
## Seite, auf der der Finger liegt; das Pflaster in der Tafel ist frei, der Wehrgang wartet auf Stufe 3.
func _wallpiece_ghost() -> void:
	await open(7, true)
	var g: DGame = scr.game
	var hud = scr.hud
	g.players[0].res = [500, 500, 500, 500, 500]
	var s: Vector2 = g.players[0].start
	var w := Vector2(s.x + 10.0, s.y + 10.0)
	for k in 40:
		var q := s + Vector2.from_angle(k * 0.6) * (9.0 + k * 0.4)
		if g.why_not_place(0, "palisade", q.x, q.y, false, 0) == "":
			w = q
			break
	var wall := g._add_building("palisade", 0, w.x, w.y, 0, true)
	g.decor_rev += 1
	InputRouter.set_touch_mode(true)
	scr._mouse = true
	hud.ghost = "mauer_bordkante"
	hud.ghost_pal = true
	scr._finger_at = w + Vector2(0.4, 1.3)
	scr._aim()
	check(scr._ghost_at.distance_to(w + Vector2(0, 0.5)) < 0.05, "Bordkante rastet bündig an die Mauer (%s)" % str(scr._ghost_at))
	eq(scr._ghost_rot, 0, "entlang der Mauer")
	scr._finger_at = w + Vector2(0.0, -1.3)
	scr._aim()
	check(scr._ghost_at.distance_to(w - Vector2(0, 0.5)) < 0.05, "andere Seite der Mauer")
	eq(scr._ghost_rot, 4, "gedreht auf die andere Seite")
	check(scr._ghost_valid, "an der Mauer setzbar")
	hud.ghost = ""
	hud.ghost_pal = false
	scr._finger_at = null
	InputRouter.set_touch_mode(false)
	var wg: int = (hud.palette as Array).find("mauer_wehrgang")
	check(wg >= 0 and hud.pal_locked(wg) and hud.pal_stage(wg) == 3, "Wehrgang in der Tafel, ab Stufe 3")
	check(not hud.pal_locked((hud.palette as Array).find("mauer_bordkante")), "Bordkante frei")
	g.buildings.erase(wall)
	await frames(1)
