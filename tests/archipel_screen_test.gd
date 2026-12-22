extends Node
## Testlauf des Archipel-Bildschirms ohne Fenster: eine ganze Partie nur mit Computern, danach eine
## kurze Partie mit einem Menschen an der Tastatur (würfeln, Sturm setzen, Zug beenden).
##   godot --headless --audio-driver Dummy --path . res://tests/archipel_screen_test.tscn

const BoardSig = preload("res://tests/board_sig.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const ALog = preload("res://scripts/archipel/a_log.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const Marks = preload("res://scripts/archipel/a_seamap_marks.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _checks := 0
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FEHLER: ", what)


func _seats(humans: int) -> Array:
	var out: Array = []
	var peoples := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		var bot := i >= humans
		out.append({"device": -10 if bot else InputRouter.KEYBOARD, "people": peoples[i], "bot": bot, "name": "" if bot else "Test %d" % (i + 1)})
	return out


## Alle Ziele, die man ab start nur mit den vier Richtungen erreicht (mit der Regel am Rand).
func _reach(view, ids: Array, start: int) -> Dictionary:
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var next: int = view.step_selection("hex", ids, at, dir)
			if next == at:
				next = AScreen.lost_target(view, "hex", ids, at)
			if not seen.has(next):
				seen[next] = true
				todo.append(next)
	return seen


func _test_field_pick(s) -> void:
	var g: AGame = s.game
	var me: int = g.current
	var stock: Array = g.players[me].stock.duplicate()
	var builds: int = g.builds_left
	g.builds_left = 3
	for i in AGame.RAW:
		g.players[me].stock[i] = 12
	# Ein eigenes Feld bis zur Grenze mit Ertragsgebäuden füllen.
	var hi := -1
	for h in g.access_hexes(me):
		if g.slots[h].count(null) >= 3 and s.builder.work_slots(h).size() > g.prod_cap(me) - g.prod_count(me, h):
			hi = h
			break
	ok(hi >= 0, "Eigenes Feld mit freien Plätzen gefunden")
	if hi < 0:
		return
	var slots: Array = g.slots[hi].duplicate(true)
	while g.prod_count(me, hi) < g.prod_cap(me):
		g.slots[hi][s.builder.work_slots(hi)[0]] = {"owner": me, "kind": "prod", "level": 1, "ware": g.board.hex_res(hi), "paused": false}
	s.builder.choose({"id": "work"})
	ok(s.mode == "pick" and s._pick_ids.has(hi) and not bool(s._pick_info[hi].blocked), "Werkstatt: Feld mit %d Ertragsgebäuden ist wählbar" % g.prod_cap(me))
	var found := false
	for i in 40:
		if s._sel == hi:
			found = true
			break
		# Echte Eingabe: Weiterschalten mit X.
		_press(&"x")
	ok(found, "Volles Feld mit X erreicht")
	_press(&"accept")
	ok(s.mode == "slot" and s._slot_hex == hi, "Feld-Ansicht zeigt die Bauplätze (Modus %s)" % s.mode)
	_press(&"accept")
	ok(s.mode == "main" and s.bar.visible, "Nach dem Bau steht die Leiste wieder da (Modus %s)" % s.mode)
	s.builder.choose({"id": "prod"})
	if s.mode == "pick":
		ok(s._pick_ids.has(hi) and bool(s._pick_info[hi].blocked), "Ertragsgebäude: volles Feld erscheint gesperrt")
		s._sel = hi
		s._pick_note()
		ok(s.hud._info.text == s._pick_info[hi].text, "Der Grund steht in der Infozeile")
		_press(&"accept")
		ok(s.mode == "pick", "Gesperrtes Feld lässt sich nicht bebauen")
		_press(&"back")
	ok(s.mode == "main", "Zurück im Hauptzug (Modus %s)" % s.mode)
	g.slots[hi] = slots
	g.players[me].stock = stock
	g.builds_left = builds
	s._refresh()
	# Viele Lagen: von jedem Feld aus ist jedes andere nur mit Richtungen erreichbar.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad := 0
	for rep in 400:
		var ids: Array = []
		for k in rng.randi_range(2, 6):
			for h in g.board.land_hexes_of_vertex(rng.randi_range(0, g.board.vertices.size() - 1)):
				if g.board.hex_res(h) >= 0 and not ids.has(h):
					ids.append(h)
		for start in ids:
			if _reach(s.view, ids, start).size() < ids.size():
				bad += 1
				break
	ok(bad == 0, "Jedes Feld per Steuerkreuz erreichbar (%d von 400 Lagen nicht)" % bad)
	await get_tree().process_frame


## Aktionsleiste: Bilder, Plätze, Kosten, Gründe, gemerkte Wahl, Maus.
func _test_bar(s) -> void:
	for people in s.bar.PEOPLES:
		for key in s.bar.picture_keys():
			ok(s.bar.picture(people, key) != null, "Bild %s für %s vorhanden" % [key, people])
	var g: AGame = s.game
	var me: int = g.current
	var pl: Dictionary = g.players[me]
	var keep := [pl.stock.duplicate(), g.builds_left, pl.ships_free, pl.routes.duplicate(true)]
	var at := func(id: String) -> Dictionary:
		for it in s._main_actions():
			if it.id == id:
				return it
		return {}
	# Reich: was einen Platz hat, geht; sonst steht ein Grund da, der nicht „zu teuer“ heißt.
	g.builds_left = 3
	pl.stock.fill(12)
	s.show_main()
	for it in s.builder.items():
		ok(bool(it.enabled) == (str(it.reason) == ""), "%s: Grund genau dann, wenn es nicht geht (%s)" % [it.id, it.reason])
		ok(it.reason != "zu teuer", "%s: mit vollem Lager nie zu teuer" % it.id)
		ok(it.picture != null, "%s hat ein Bild" % it.id)
		if it.id != "monument":
			ok(bool(it.enabled) == not s.builder.targets(it.id).is_empty(), "%s: machbar wie im Regelkern" % it.id)
	ok(at.call("road").cost == g.cost_of("road") and at.call("work").cost == g.cost_of("workshop"), "Kosten wie im Regelkern")
	ok(at.call("monument").cost == g.monument_cost(me) and at.call("monument").stages == 3, "Monument: Kosten der nächsten Stufe, drei Stufen")
	var up: Dictionary = s.builder._upgrade_target()
	if not up.is_empty():
		ok(at.call("upgrade").cost == g.upgrade_cost(me, up.hex, up.slot) and s.builder.picture_key("upgrade") == "%s_%d_%d" % [up.kind, up.ware, up.level + 1], "Ausbauen zeigt Bild und Kosten der nächsten Stufe")
	# Wahl bleibt nach „Zurück“ auf derselben Kachel.
	s.bar.select("work")
	if at.call("work").enabled:
		_press(&"accept")
		ok(s.mode == "pick" and not s.bar.visible, "Werkstatt: Feldwahl auf der Karte")
		_press(&"back")
		ok(s.mode == "main" and s.bar.current() == "work", "Zurück zur selben Kachel (%s)" % s.bar.current())
	# Arm: alles mit Platz ist zu teuer, gesperrte Kachel tut nichts.
	pl.stock.fill(0)
	s.show_main()
	ok(at.call("road").reason == "zu teuer" or at.call("road").reason == "kein Wegstück frei", "Weg ohne Rohstoffe: %s" % at.call("road").reason)
	s.bar.select("road")
	_press(&"accept")
	ok(s.mode == "main" and s.bar.current() == "road", "Gesperrte Kachel ändert nichts")
	# Keine Bauaktion mehr.
	g.builds_left = 0
	pl.stock.fill(12)
	for id in ["prod", "work", "upgrade", "road", "village", "harbor", "post", "monument"]:
		ok(not at.call(id).enabled and at.call(id).reason == "keine Bauaktion", "%s ohne Bauaktion: %s" % [id, at.call(id).reason])
	# „Schiffe“ öffnet die Seekarte auch ohne Bauaktion; Zurück führt auf dieselbe Kachel.
	pl.ships_free = 2
	ok(at.call("ships").badge == "2", "Schiffe: Marke zählt die freien")
	pl.ships_free = 0
	ok(at.call("ships").get("badge", "") == "", "Schiffe: keine Marke ohne freies Schiff")
	var sail: bool = not g.harbors_of(me).is_empty()
	ok(at.call("ships").enabled == sail and (sail or at.call("ships").reason == "kein Hafen"), "Schiffe geht mit eigenem Hafen")
	s.show_main()
	if sail:
		s.bar.select("ships")
		_press(&"accept")
		ok(s.mode == "sea" and not s.bar.visible, "Schiffe öffnet die Seekarte")
		_press(&"back")
		ok(s.mode == "main" and s.bar.current() == "ships", "Zurück von der Seekarte zur selben Kachel (%s, %s)" % [s.mode, s.bar.current()])
	pl.stock = keep[0]
	g.builds_left = keep[1]
	pl.ships_free = keep[2]
	pl.routes = keep[3]
	# Kacheln liegen in der Leiste und überlappen nicht; Links/Rechts erreicht jede und läuft um; die Maus trifft jede.
	s._bar_last = ""
	s.show_main()
	var n: int = s.bar.items.size()
	ok(n == 12, "Zwölf Kacheln (%d)" % n)
	for i in n:
		ok(s.bar.BAR.encloses(s.bar.tile_rect(i)), "Kachel %d liegt in der Leiste" % i)
		if i > 0:
			ok(s.bar.tile_rect(i).position.x >= s.bar.tile_rect(i - 1).end.x + 3.0, "Kachel %d überlappt nicht" % i)
	var seen := {}
	for i in n:
		seen[s.bar.current()] = true
		_press(&"right")
	ok(seen.size() == n, "Links/Rechts erreicht jede Kachel")
	for i in n:
		s._on_pointer(s.bar._o + s.bar.tile_rect(i).get_center())
		ok(s.bar.index == i, "Maus trifft Kachel %d" % i)
	_press(&"rt")
	ok(s.mode == "main" and s.bar.current() == "end", "RT springt auf Zug beenden, ohne zu beenden")


## Sturmwahl: alle Inseln per Schultertaste, jedes Feld per Steuerkreuz, Maus trifft direkt, Kamera kehrt zurück.
func _test_storm_pick() -> void:
	for sd in [3, 5, 8, 12]:
		var s = AScreen.new()
		s.bot_delay = 0.0
		add_child(s)
		s.start(_seats(1), {"mode": "archipel", "test": true}, sd)
		var g: AGame = s.game
		# Auch mit teils aufgedeckter Karte (Löcher im Nebel).
		if sd > 3:
			for isl in g.board.islands:
				if isl.kind == "islet" and (isl.id + sd) % 2 == 0:
					for hi in isl.hexes:
						for h2 in g.board.hexes_within(hi, 1):
							g.visible[h2] = true
		g.current = 0
		g.phase = AGame.Phase.STORM
		var view = s.view
		s._refresh()
		view.zoom_by(-0.1)
		view.set_pan(Vector3(0.7, 0, 0.4))
		var before := [view.zoom(), view.pan()]
		s._advance()
		ok(s.mode == "pick" and s._pick_ids == g.storm_targets(), "Seed %d: Sturmwahl offen" % sd)
		var home: int = g.players[0].home
		ok(int(g.board.hexes[s._sel].island) != home, "Vorauswahl ist nicht die eigene Heimatinsel")
		ok(_reach(view, s._pick_ids, s._sel).size() == s._pick_ids.size(), "Seed %d: jedes Feld ist per Steuerkreuz erreichbar" % sd)
		var seen := {}
		for i in s._pick_islands.size():
			seen[g.board.hexes[s._sel].island] = true
			var z: float = view.zoom()
			_press(&"rb")
			ok(view.zoom() == z, "Schultertaste zoomt in der Sturmwahl nicht")
		for q in 4:
			ok(seen.has(g.players[q].home), "Seed %d: Heimatinsel %d per Schultertaste" % [sd, q])
		ok(seen.size() == s._pick_islands.size(), "Schultertaste besucht alle Inseln (%d)" % seen.size())
		var at: int = s._sel
		_press(&"rb")
		_press(&"lb")
		ok(s._sel == at, "LB geht zurück")
		while int(g.board.hexes[s._sel].island) != int(g.players[1].home):
			_press(&"rb")
		for i in 30:
			view._update_camera(0.1)
		var other: int = g.board.islands[g.board.hexes[s._sel].island].hexes[0]
		if other == s._sel or other == g.storm_hex:
			other = g.board.islands[g.board.hexes[s._sel].island].hexes[1]
		s._on_pointer(s._world_px(view._hex_ring_pos(other)))
		ok(s._sel == other, "Maus wählt das Feld unter dem Zeiger")
		_press(&"accept")
		ok(g.storm_hex == other and s.mode != "pick", "Sturm liegt auf dem gewählten Feld")
		ok(is_equal_approx(view.zoom(), before[0]) and view.pan().is_equal_approx(before[1]), "Kamera kehrt zur Ansicht des Spielers zurück")
		ok(s._pick_islands.is_empty(), "danach zoomen die Schultertasten wieder")
		s.queue_free()
		await get_tree().process_frame


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


## Würfel nie verdeckt: kein Nebel am Würfelplatz, Würfel über allem auf dem Brett, zuletzt gezeichnet.
func _dice_free() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel"}, 7)
	s.set_process(false)
	var view = s.view
	var fog = s.extras.fog
	for vi in s.game.village.size():
		if s.game.village[vi] >= 0:
			ok(fog.density(s.game.board.vertices[vi].pos) < 0.05, "Dorf %d liegt frei" % vi)
	var dark := -1
	for hi in s.game.board.hexes.size():
		var h: Dictionary = s.game.board.hexes[hi]
		if h.land and not s.game.visible.has(hi):
			ok(fog.density(h.pos) > 0.6, "verdecktes Feld %d liegt im Nebel" % hi)
			dark = hi
	view.set_dice(5, 3)
	# Gesamtansicht, herangezoomt, Feld-Ansicht; Würfelplatz am Rand und mitten im Bild.
	for cam in [1.0, 0.5, -1.0]:
		if cam < 0.0:
			var t := Vector3(s.game.board.hexes[dark].pos.x, 0.2, s.game.board.hexes[dark].pos.y)
			view.cam_override = {"position": t + view.CAMERA_DIR.normalized() * 6.4, "target": t}
		else:
			view._zoom = cam
		for px in [Vector2(0.85, 0.75), Vector2(0.5, 0.5), Vector2(0.4, 0.3)]:
			view._dice_px = view._view_size * px
			for i in 8:
				view._update_camera(0.5)
				fog.advance(0.2, view.dice_spot())
			for die in view._die_nodes():
				var what := "Kamera %s, Platz %s" % [cam, px]
				var low: float = die.global_position.y - 0.5 * view.DIE_SIZE * die.global_basis.get_scale().x
				ok(low > view.DICE_CLEAR_Y - 0.01, "Würfel über allem (%s): %.2f" % [what, low])
				# Punkt auf dem Wasser, den der Würfel im Bild verdeckt.
				var dir: Vector3 = die.global_position - view._cam_pos
				var at: Vector3 = view._cam_pos + dir * ((view._cam_pos.y - view.SEA_H) / -dir.y)
				ok(fog.density(Vector2(at.x, at.z)) < 0.05, "kein Nebel unter dem Würfel (%s)" % what)
	var mesh: Mesh = view._die_nodes()[0].mesh
	var sym: Sprite3D = view._building_symbol(0, false)
	for i in mesh.get_surface_count():
		ok(mesh.surface_get_material(i).render_priority > sym.render_priority, "Würfel zeichnen nach den Volkssymbolen")
		ok(not mesh.surface_get_material(i).no_depth_test, "Würfel scheinen nirgends durch")
	sym.free()
	s.queue_free()
	await get_tree().process_frame


## Geht auf der Seekarte gerade etwas (Überfahrt oder freies Schiff auf einen Seeweg)?
func _can_sail(s) -> bool:
	var g: AGame = s.game
	if g.players[g.current].ships_free <= 0:
		return false
	if not g.players[g.current].routes.is_empty():
		return true
	var cross: Dictionary = g.cross_targets(g.current)
	return cross.keys().any(func(v): return g.can_cross(g.current, cross[v], v))


## Seekarte: jedes Ziel per Steuerkreuz und Schultertasten, Linien nur über Wasser, nichts im Nebel verraten,
## ein Druck führt aus, die Kamera kehrt genau zurück.
func _test_seamap(people: String) -> void:
	var s = AScreen.new()
	s.bot_delay = 0.5
	s.settings = {"reduce_motion": false}
	add_child(s)
	var seats := _seats(1)
	for seat in seats:
		if seat.people == people:
			seat.people = seats[0].people
	seats[0].people = people
	s.start(seats, {"mode": "archipel", "test": true}, 7)
	var g: AGame = s.game
	var pl: Dictionary = g.players[0]
	for vi in g.villages_of(0):
		if g.board.vertices[vi].coastal and g.harbors_of(0).is_empty():
			g.harbor[vi] = true
	g._reveal(0, g.harbors_of(0)[0], false)
	pl.ships_free = 1
	for i in AGame.GOODS:
		pl.stock[i] = 9
	g._start_main()
	s.show_main()
	s.view.home_focus = s.home_center(0)
	s.view.zoom_by(0.6 - s.view.zoom())
	s.view.set_pan(Vector3(1.2, 0, -0.7))
	s.view.rotate_by(0.3)
	for i in 60:
		s.view._update_camera(0.1)
	var before: Transform3D = s.view.camera().transform
	var map = s.seamap
	var clock := Time.get_ticks_msec()
	map.open(s.show_main)
	print("Seekarte geöffnet (%s): %d Ziele auf %d Inseln, %d ms" % [people, map.targets.size(), map.shown.size(), Time.get_ticks_msec() - clock])
	ok(s.mode == "sea" and map.is_open() and not map.targets.is_empty(), "Seekarte offen mit Zielen (%s)" % people)
	for i in 20:
		map._process(0.05)
		s.view._update_camera(0.05)
	var cam: Camera3D = s.view.camera()
	ok(cam.global_basis.z.y > 0.99, "Kamera schaut senkrecht nach unten")
	var screen := Rect2(Vector2.ZERO, s.get_viewport().get_visible_rect().size)
	var panels := Rect2(0, 0, s.view.fit_margins[0], screen.size.y)
	var ids: Array = map.targets.map(func(t): return int(t.v))
	for t in map.targets:
		ok(g.board.vertices[t.v].coastal and g.vertex_visible(t.v), "Ziel %d ist eine sichtbare Küste" % t.v)
		var at: Vector2 = map.px(map.berth(t.v))
		ok(screen.grow(-10).has_point(at) and not panels.has_point(at), "Ziel %d im freien Bild (%s)" % [t.v, at])
		for b in map.BoardView.block_rects(s.view.fit_blocks, map._size):
			ok(not (b as Rect2).grow(Marks.BIG - 1.0).has_point(at), "Ziel %d samt Marke nicht unter Protokoll oder Zieltafel (%s)" % [t.v, at])
	for start in ids:
		var seen := {start: true}
		var todo: Array = [start]
		while not todo.is_empty():
			var from: int = todo.pop_back()
			for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var next: int = map.step_selection("", ids, from, dir)
				if not seen.has(next):
					seen[next] = true
					todo.append(next)
		if seen.size() < ids.size():
			ok(false, "Ab Hafen %d nur %d von %d Zielen per Steuerkreuz" % [start, seen.size(), ids.size()])
	# Schultertasten: jede Insel einmal, dann wieder am Anfang.
	var first: int = map.sel
	var islands := {}
	for i in map.shown.size():
		islands[int(map.target(map.sel).island)] = true
		_press(&"rb")
	ok(islands.size() == map.shown.size() and map.sel == first, "Schultertasten erreichen jede Insel")
	# Linien entstehen über mehrere Bilder (Suche im Nebenfaden, wenige Bänder je Bild): bis alle da sind.
	for i in 600:
		if not map._open_lines:
			break
		await get_tree().process_frame
	ok(map._lines.size() == map.shown.size(), "Eine Linie je Insel")
	_sea_lines(s)
	# Maus: ein Punkt auf der Marke wählt das Ziel.
	for t in map.targets:
		if int(map.shown[t.island]) == int(t.v):
			ok(map.hover(map.px(map.berth(t.v))) == &"accept" and map.target(map.sel).island == t.island, "Maus wählt Hafen %d" % t.v)
	ok(map.hover(map.marks.button_rect(&"x").get_center()) == &"x", "Maus trifft den Knopf „Schiff bauen“")
	# Ein Druck: Überfahrt, die Karte bleibt offen, das Ziel ist jetzt ein Seeweg. Möglichst weit weg, damit neues
	# Land auftaucht und das Brett neu gebaut wird.
	var far := -1
	for t in map.targets:
		if far < 0 or g.board.sea_between(int(t.from), int(t.v)) > g.board.sea_between(int(map.target(far).from), far):
			far = int(t.v)
	map.select(far)
	var seen_before: int = g.discovered.size()
	var goal: Dictionary = map.target(map.sel)
	var button: Rect2 = map.marks.button_rect(&"x")
	_press(&"accept")
	ok(g.village[goal.v] == 0 and pl.routes.has(goal.island) and pl.ships_free == 0, "Ein Druck setzt über")
	# Das entdeckte Land ergänzt das Brett, statt es neu zu bauen; das Ergebnis ist dasselbe Brett.
	if g.discovered.size() > seen_before:
		ok(s.view.extended > 0, "Entdecktes Land ergänzt das Brett")
		var board_diff: String = BoardSig.live_diff(s)
		ok(board_diff == "", "Ergänztes Brett gleicht einem frisch gebauten (%s): %s" % [people, board_diff.left(1500)])
	ok(s.mode == "sea" and map.is_open() and map.target(goal.v).kind == "route" and map.sel == goal.v, "Karte bleibt offen, Ziel ist ein Seeweg")
	ok(not map._trip.is_empty(), "Das Schiff fährt sichtbar los")
	_press(&"accept")
	ok(int(pl.routes[goal.island].ships) == 1, "Ohne freies Schiff passiert nichts")
	_press(&"x")
	ok(pl.ships_free == 1, "X baut ein Schiff")
	_press(&"accept")
	ok(int(pl.routes[goal.island].ships) == 2 and pl.ships_free == 0, "Ein Druck schickt das freie Schiff auf den Seeweg")
	_sea_lines(s)
	ok(map.marks.button_rect(&"x") == button, "Knopf bleibt an seinem Platz")
	# Proviant: gleich großer Knopf, einmal je Zug, die Marke zeigt die zusätzlichen Güter.
	var food: Rect2 = map.marks.button_rect(&"y")
	ok(food.size == button.size and not food.intersects(button) and food.position.y == button.position.y, "Proviant: gleich groß neben „Schiff bauen“")
	ok(map.hover(food.get_center()) == &"y", "Maus trifft den Knopf „Proviant“")
	for i in AGame.RAW:
		pl.stock[i] = 1
	pl.stock[AGame.BREAD] = 0
	_press(&"y")
	ok(map.extra(goal.island) == 0 and not map.button_state(&"y").used, "Ohne Brot kein Proviant")
	pl.stock[AGame.BREAD] = 2
	_press(&"y")
	ok(map.extra(goal.island) == 2 and AGame.total(pl.stock.slice(0, AGame.RAW)) == AGame.RAW, "Proviant: zwei Schiffe bringen bei der nächsten Ankunft 2 Güter mehr, jetzt noch nichts")
	ok(pl.stock[AGame.BREAD] == 1 and map.button_state(&"y").used, "Proviant kostet 1 Brot, Knopf dunkel")
	_press(&"y")
	ok(pl.stock[AGame.BREAD] == 1 and map.extra(goal.island) == 2, "Proviant nur einmal je Zug")
	# Segel: dritter Knopf, je Schiff eins, dauerhaft.
	var sail: Rect2 = map.marks.button_rect(&"lt")
	ok(sail.size == button.size and not sail.intersects(food) and sail.position.y == food.position.y and map.hover(sail.get_center()) == &"lt", "Segel: gleich groß neben „Proviant“, Maus trifft")
	pl.stock[AGame.CLOTH] = 0
	_press(&"lt")
	ok(map.sails_on(goal.island) == 0, "Ohne Tuch kein Segel")
	pl.stock[AGame.CLOTH] = 3
	for i in 3:
		_press(&"lt")
	ok(map.sails_on(goal.island) == 2 and pl.stock[AGame.CLOTH] == 1 and map.extra(goal.island) == 4, "Segel: je Schiff eins für 1 Tuch, die Marke zählt sie dazu")
	ok(map.marks.button_rect(&"lt") == sail and map.marks.button_rect(&"y") == food and map.marks.button_rect(&"x") == button, "Knöpfe bleiben an ihrem Platz")
	# Mausrad und Ziehen ändern die Ansicht dahinter nicht; Zurück führt genau dorthin.
	s._on_wheel(1, Vector2(600, 300))
	s._on_drag(MOUSE_BUTTON_RIGHT, Vector2(40, 0), Vector2(600, 300))
	_press(&"back")
	ok(s.mode == "main" and not map.is_open() and not map.marks.visible, "Zurück schließt die Karte (Modus %s)" % s.mode)
	# Quader: X gibt einmal je Zug eine Bauaktion mehr.
	pl.stock[AGame.ASHLAR] = 2
	var builds: int = s.game.builds_left
	for i in 2:
		_press(&"x")
	ok(s.game.builds_left == builds + 1 and pl.stock[AGame.ASHLAR] == 1 and s.mode == "main", "Quader: einmal je Zug 1 Bauaktion mehr")
	for i in 20:
		map._process(0.05)
		s.view._update_camera(0.05)
	var after: Transform3D = s.view.camera().transform
	ok(s.view.cam_override.is_empty() and after.origin.distance_to(before.origin) < 0.01 and after.basis.is_equal_approx(before.basis),
		"Kamera kehrt genau zurück (%s, %d neue Inseln, Abweichung %.3f)" % [people, g.discovered.size() - seen_before, after.origin.distance_to(before.origin)])
	print("  Rückkehr: %d neue Inseln, Abweichung %.4f" % [g.discovered.size() - seen_before, after.origin.distance_to(before.origin)])
	ok(map._lines.is_empty() and map._trip.is_empty(), "Keine Linien übrig")
	# Bewegung reduzieren: Schnitt statt Fahrt.
	s.settings = {"reduce_motion": true}
	map.open(s.show_main)
	s.view._update_camera(0.0)
	ok(s.view.camera().global_basis.z.y > 0.99, "Bewegung reduzieren: sofort oben")
	map.close()
	s.view._update_camera(0.0)
	ok(s.view.camera().transform.origin.distance_to(before.origin) < 0.01, "Bewegung reduzieren: sofort zurück")
	s.queue_free()
	await get_tree().process_frame


## Linien der Seekarte: jeder Punkt über Wasser, im dichten Nebel unsichtbar.
func _sea_lines(s) -> void:
	var dry := 0
	var leak := 0
	for key in s.seamap._lines:
		var arr: Array = s.seamap._lines[key].mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i in range(0, pts.size(), 2):
			var mid := (pts[i] + pts[i + 1]) * 0.5
			var at := Vector2(mid.x, mid.z)
			if s.extras.lanes.land_dist(at) < 1.2:
				dry += 1
			if s.extras.fog.density(at) > 0.7 and cols[i].a > 0.01:
				leak += 1
	ok(dry == 0, "Linien nur über Wasser (%d Punkte an Land)" % dry)
	ok(leak == 0, "Linien verraten nichts im Nebel (%d Punkte)" % leak)


## Schiffe in Runden: Am Zugende legen sie ab, vor dem eigenen Wurf laufen sie ein. Die Spielertafel zählt jede Ladung
## genau dann und genau so viel, wie ihr Schiff bringt.
func _test_voyage() -> void:
	var s = AScreen.new()
	add_child(s)
	s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
	s.bot_delay = 1.0
	s.extras.fleet.threaded = false
	var g = s.game
	var pl: Dictionary = g.players[0]
	var ports: Array = range(g.board.vertices.size()).filter(func(v): return g.board.vertices[v].coastal and g.village[v] < 0 and not g.harbor[v])
	var home: int = ports.filter(func(v): return g.board.vertex_island[v] == pl.home)[0]
	var far: int = ports.filter(func(v): return g.board.vertex_island[v] != pl.home and not s.extras.lanes.line(home, v).is_empty())[0]
	var island: int = g.board.vertex_island[far]
	for v in [home, far]:
		g.village[v] = 0
		g.harbor[v] = true
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	pl.routes[island] = {"ships": 1, "home_v": home, "far_v": far, "out": false}
	pl.depots[island] = g.empty()
	pl.depots[island][3] = 1
	s._refresh()
	var ship = s.shipping._ship(0, island)
	ok(ship != null and not ship.moving() and not ship.out, "Vor dem Zugende liegt das Schiff daheim")
	await get_tree().process_frame
	ok(s.shipping._lines.size() == 1, "Der Seeweg ist als Linie zu sehen")
	var before: int = pl.stock[3]
	g._depart(0)
	s._refresh()
	ok(ship.out and ship.moving(), "Am Zugende legt es ab")
	s.extras.fleet.finish(0)
	for i in 400:
		s.extras.fleet.advance(1.0 / 30.0)
	ok(not ship.moving() and ship.pos.distance_to(ship.ways[1].pts[-1]) < 0.02, "Dann liegt es drüben")
	var shown := func() -> int: return int(s.hud.base.shown_res(0)[3])
	g._arrive(0)
	s._refresh()
	ok(int(pl.stock[3]) == before + 1 and shown.call() == before, "Gutgeschrieben, aber auf der Tafel erst nach dem Anlegen")
	ok(ship.out and not ship.moving(), "Das Schiff wartet, bis der Spieler hinschaut")
	s._await_roll()
	ok(s.mode == "arrive" and ship.moving() and not ship.out, "Vor dem Wurf läuft es ein (Modus %s)" % s.mode)
	var frames := 0
	var early := false
	while s.mode == "arrive" and frames < 600:
		frames += 1
		early = early or (ship.moving() and shown.call() != before)
		await get_tree().process_frame
	ok(s.mode == "roll" and not early, "Danach wird gewürfelt, vorher kam nichts auf die Tafel (Modus %s)" % s.mode)
	ok(shown.call() == before + 1 and s.shipping._loads.is_empty(), "Auf der Tafel steht genau die Ladung")
	# Wegdrücken: sofort fertig, die Menge stimmt trotzdem. Volles Lager: Es wird nichts angekündigt, was nicht kommt.
	g._depart(0)
	s._refresh()
	pl.depots[island][3] = 1
	g._arrive(0)
	s._refresh()
	s._await_roll()
	await get_tree().process_frame
	_press(&"accept")
	ok(s.mode == "roll" and shown.call() == before + 2, "A überspringt die Ankunft (Modus %s)" % s.mode)
	pl.stock[3] = int(g.rules.stock_limit)
	g._depart(0)
	pl.depots[island][3] = 1
	g._arrive(0)
	ok(s.shipping._loads.is_empty() and int(pl.depots[island][3]) == 1, "Volles Lager: keine Ladung an Bord, sie wartet drüben")
	# Ein Schild, das unter einer Spielertafel läge, rückt ins Freie.
	var taken: Array[Rect2] = s.shipping._blocked()
	var sign := Rect2(40, 60, 90, 32)
	for i in 60:
		s.shipping._make_room("probe", sign, taken, Vector2(1280, 720))
	sign.position += s.shipping._moved.probe.at
	ok(not taken.any(func(r): return r.intersects(sign)), "Hafenschild steht frei (%s)" % sign)
	s.queue_free()
	await get_tree().process_frame


## Zugwechsel wie im klassischen Spiel: Abdeckbild zwischen Menschen, Farbband vor dem Zug eines Computers.
## „Seit deinem Zug“: dieselbe Tafel wie im klassischen Spiel, mit den zehn Gütern.
func _test_since() -> void:
	var s = AScreen.new()
	add_child(s)
	s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
	ok(s._since.has(0) and not s._since.has(1), "Merkliste nur für Menschen")
	ok(s._since[0].board(s.game).is_empty() and not s._show_since(0), "nichts passiert: keine Tafel")
	s.game.players[0].stock[0] += 2
	s._since[0].note("yield", {"sum": 8, "gains": [{"player": 0, "good": 0, "n": 2, "kept": 2, "depot": false}]}, s.game)
	s.game.players[0].stock[6] += 1
	s._since[0].note("built", {"player": 1, "what": "village"}, s.game)
	var data: Dictionary = s._since[0].board(s.game)
	ok(data.me.now.size() == 10 and int(data.me.diff[0]) == 2 and int(data.me.diff[6]) == 1, "Bilanz über alle zehn Güter")
	ok(data.me.reasons.size() == 2 and data.me.reasons[0].why == "other" and data.me.reasons[1].why == "yield", "Gründe: Wurf und Sonstiges")
	ok(data.others.size() == 1 and int(data.others[0].acts.get("settlement", 0)) == 1, "Mitspieler: neues Dorf")
	ok(s._show_since(0) and s.mode == "summary" and s.hud.base.summary_open(), "Tafel steht vor dem Wurf (Modus %s)" % s.mode)
	var text: String = s.hud.base.summary_text()
	ok(text.contains("Seit deinem Zug") or text.contains("+2"), "Tafel zeigt den Zuwachs: " + text)
	ok(text.contains("+2") and text.contains("8"), "Wurf 8 mit +2 steht da")
	await get_tree().process_frame
	_press(&"accept")
	ok(s.mode == "roll" and not s.hud.base.summary_open(), "A schließt die Tafel, dann wird gewürfelt (Modus %s)" % s.mode)
	ok(not s._show_since(0), "Tafel kommt bis zum nächsten Zugende nicht noch einmal")
	s.game.event.emit("turn_ended", {"player": 0})
	ok(not s._since[0].shown and s._since[0].board(s.game).is_empty(), "Zugende: Merkliste beginnt neu")
	s.queue_free()
	await get_tree().process_frame


func _test_turn_change() -> void:
	var s = AScreen.new()
	add_child(s)
	s.start(_seats(2), {"mode": "archipel", "test": true}, 5)
	ok(not s.instant(), "Partie läuft nicht im Sofort-Modus")
	ok(s.mode == "cover" and s.hud.base.overlay_visible(), "Zwei Menschen: Abdeckbild vor dem Zug (Modus %s)" % s.mode)
	ok(s.hud.base._overlay_title.text == "%s ist am Zug" % s.player_name(0), "Abdeckbild nennt den Spieler: " + s.hud.base._overlay_title.text)
	_press(&"accept")
	ok(s.mode == "roll" and not s.hud.base.overlay_visible(), "A deckt auf, dann wird gewürfelt (Modus %s)" % s.mode)
	ok(s.hud.base.dice_call_text() != "", "Aufforderung zum Würfeln steht an den Würfeln")
	s.hud.base.show_turn(2, 0.5)
	ok(s.hud.base.turn_text() == s.vm.players[2].display_name() + " ist am Zug", "Farbband: " + s.hud.base.turn_text())
	for i in 90:
		await get_tree().process_frame
	ok(s.hud.base.turn_text() == "", "Farbband geht von selbst")
	s.queue_free()
	await get_tree().process_frame
	# Ein Mensch: kein Abdeckbild, gleich die Würfel.
	s = AScreen.new()
	add_child(s)
	s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
	ok(s.mode == "roll" and not s.hud.base.overlay_visible(), "Ein Mensch: kein Abdeckbild (Modus %s)" % s.mode)
	s.queue_free()
	await get_tree().process_frame


## Echter Knopfdruck eines Controllers (kind erzwingt die Geräteart).
func _pad(device: int, kind: String, button: int) -> void:
	InputRouter._kinds[device] = kind
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = device
		e.button_index = button as JoyButton
		e.pressed = down
		InputRouter._input(e)


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code as Key
		e.pressed = down
		InputRouter._input(e)


## Erklärung zum Gebäude: Tasten je Gerät, Pause in jeder Lage, Inhalt aus den Regeldaten, Lage der Karte.
func _test_explain() -> void:
	const CT = preload("res://scripts/ui/controller_type.gd")
	const PAD := 7
	for players in [2, 3, 4]:
		var s = AScreen.new()
		s.bot_delay = 0.0
		add_child(s)
		s.start(_seats(1).slice(0, players), {"mode": "archipel", "test": true}, 5)
		var g: AGame = s.game
		g.current = 0
		g.phase = AGame.Phase.MAIN
		g.builds_left = 3
		g.players[0].stock.fill(9)
		s._token += 1
		s.show_main()
		var ex = s.explain
		var hint := func() -> float:
			s._process(0.0)
			return s.hud.base._explain_hint.modulate.a
		# Tasten: PS5, Xbox und Switch. Options/Menü/+ erklärt, die zweite Mitteltaste ist immer Pause.
		s.seats[0].device = PAD
		for kind in ["playstation", "xbox", "pro", "joycon_pair", "steamdeck", "generic"]:
			s.bar.select("prod")
			_pad(PAD, kind, JOY_BUTTON_START)
			ok(ex.is_open() and not s.is_paused(), "%s: Options erklärt die Kachel" % kind)
			_pad(PAD, kind, JOY_BUTTON_START)
			ok(not ex.is_open() and not s.is_paused(), "%s: Options schließt wieder" % kind)
			_pad(PAD, kind, JOY_BUTTON_START)
			_pad(PAD, kind, JOY_BUTTON_A if CT.is_nintendo(kind) else JOY_BUTTON_B)
			ok(not ex.is_open() and s.mode == "main", "%s: Zurück schließt" % kind)
			_pad(PAD, kind, JOY_BUTTON_START)
			_pad(PAD, kind, JOY_BUTTON_BACK)
			s._process(0.0)
			ok(s.is_paused() and not ex.is_open(), "%s: Create/Ansicht öffnet die Pause auch bei offener Karte" % kind)
			s.close_pause()
			for id in ["craft", "trade", "end"]:
				s.bar.select(id)
				ok(hint.call() == 0.0, "%s: kein Eintrag „Erklärung“" % id)
				_pad(PAD, kind, JOY_BUTTON_START)
				ok(s.is_paused(), "%s, %s: ohne Gebäude ist Options die Pause" % [kind, id])
				_pad(PAD, kind, JOY_BUTTON_START)
				ok(not s.is_paused(), "Options schließt die Pause")
			ok(CT.start_label(kind) != CT.explain_label(kind), "%s: zwei verschiedene Tastenbilder" % kind)
		ok(CT.start_label("playstation") == "Create" and CT.explain_label("playstation") == "Options", "PS5: Create = Pause, Options = Erklärung")
		for kind in ["joycon_l", "joycon_r"]:
			s.bar.select("prod")
			for b in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
				_pad(PAD, kind, b)
				ok(s.is_paused(), "%s: einzige Mitteltaste bleibt Pause" % kind)
				s.close_pause()
			_pad(PAD, kind, JOY_BUTTON_LEFT_STICK)
			ok(ex.is_open(), "%s: Stickdruck erklärt" % kind)
			_pad(PAD, kind, JOY_BUTTON_LEFT_STICK)
			ok(not ex.is_open(), "%s: Stickdruck schließt" % kind)
		# Wer nicht am Zug ist, bekommt mit beiden Tasten die Pause.
		s.bar.select("prod")
		for b in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
			_pad(PAD + 1, "playstation", b)
			ok(s.is_paused() and not ex.is_open(), "Anderer Spieler: Pause")
			s.close_pause()
		# Jede Lage: Create pausiert immer, Options nur dann nicht, wenn es erklärt.
		for m in ["roll", "dice", "yield", "bot", "cover", "summary", "offer", "trade", "craft", "main"]:
			s.mode = m
			_pad(PAD, "playstation", JOY_BUTTON_BACK)
			ok(s.is_paused(), "Create pausiert in „%s“" % m)
			s.close_pause()
			_pad(PAD, "playstation", JOY_BUTTON_START)
			ok(s.is_paused() != ex.is_open(), "Options wirkt in „%s“" % m)
			s.close_pause()
			ex.close()
		# Tastatur: I erklärt, Esc und Tab bleiben Pause, F1 bleibt die Anleitung.
		s.seats[0].device = InputRouter.KEYBOARD
		s.mode = "main"
		s.show_main()
		s.bar.select("harbor")
		_key(KEY_I)
		ok(ex.is_open() and s.mode == "main", "I erklärt")
		_key(KEY_ESCAPE)
		s._process(0.0)
		ok(s.is_paused() and not ex.is_open(), "Esc: Pause")
		_key(KEY_ESCAPE)
		_key(KEY_TAB)
		ok(s.is_paused(), "Tab: Pause")
		s.close_pause()
		_key(KEY_F1)
		ok(s.mode == "help", "F1: Anleitung")
		_key(KEY_F1)
		s.bar.select("end")
		_key(KEY_I)
		ok(not ex.is_open() and s.mode == "main", "I ohne Gebäude tut nichts")
		# Inhalt jeder Kachel aus den Regeldaten; die Tastenzeile springt nicht; die Karte folgt der Auswahl.
		var width: float = s.hud.base._hint_row.get_combined_minimum_size().x
		s.bar.select("prod")
		_key(KEY_I)
		var costs := {"prod": "prod", "work": "workshop", "road": "road", "village": "village", "harbor": "harbor", "ships": "ship", "post": "post"}
		for id in s.builder.ORDER:
			s.bar.select(id)
			ok(hint.call() == 1.0, "%s: Eintrag „Erklärung“" % id)
			ok(ex.is_open() and ex.target.id == id and ex.content.title != "" and ex.content.text != "", "Karte zeigt %s" % id)
			var shown: Array = ex.content.rows.filter(func(r): return r.kind == "cost")
			if costs.has(id):
				ok(shown.size() == 1 and shown[0].cost == g.cost_of(costs[id], 0), "%s: Kosten aus den Regeln" % id)
			ok(Rect2(Vector2.ZERO, ex.get_viewport_rect().size).encloses(ex.get_rect()), "%s: ganz im Bild" % id)
			ok(not ex.get_rect().intersects(ex.tile_screen_rect(id)), "%s: verdeckt die Kachel nicht" % id)
			ok(not ex.get_rect().intersects(s.view.dice_screen_rect()) or not s.view.dice_screen_rect().has_area(), "%s: verdeckt die Würfel nicht" % id)
		ok(s.hud.base._hint_row.get_combined_minimum_size().x == width, "Tastenzeile bleibt gleich breit")
		var stage_cost: Array = ex.content.rows.filter(func(r): return r.kind == "cost")[0].cost
		ok(stage_cost == g.monument_cost(0), "%d Spieler: Monumentkosten dieser Spielerzahl" % players)
		s.bar.select("trade")
		s._process(0.0)
		ok(not ex.is_open(), "Kachel ohne Gebäude: Karte zu")
		# Jedes gebaute Gebäude der Karte: Besitzer, Stufe, Werte, Platz.
		var home_v: int = g.villages_of(0)[0]
		g.harbor[home_v] = true
		g.players[0].posts[int(g.players[1].home)] = true
		var own: Dictionary = g.buildings_of(0)[0]
		g.slots[own.hex][own.slot].level = 2
		for h2 in g.board.islands[g.players[1].home].hexes:
			g.visible[h2] = true
		s._refresh()
		var kinds := {}
		for t in ex.on_map():
			kinds[t.id] = true
			ex.hovered = t
			t["mouse"] = true
			if ex.is_open():
				ex.close()
			_key(KEY_I)
			ok(ex.is_open() and ex.target.key == t.key and int(ex.content.owner) == int(t.p), "Karte %s nennt den Besitzer" % t.key)
			if t.has("slot"):
				ok(int(ex.content.level) == int(g.slots[t.hex][t.slot].level), "%s: Stufe" % t.key)
			var px: Vector2 = s._world_px(t.at)
			if Rect2(Vector2.ZERO, ex.get_viewport_rect().size).has_point(px):
				ok(not ex.get_rect().has_point(px), "%s: verdeckt das Gebäude nicht" % t.key)
			ok(Rect2(Vector2.ZERO, ex.get_viewport_rect().size).encloses(ex.get_rect()), "%s: ganz im Bild" % t.key)
		ok(kinds.has_all(["village", "harbor", "post", "monument", "prod"]), "Alle Arten auf der Karte: %s" % str(kinds.keys()))
		for t in ex.on_map():
			if t.has("slot") and t.hex == own.hex and t.slot == own.slot:
				var r: Array = ex.info(t).rows.filter(func(x): return x.kind == "cost")
				ok(r[0].cost == g.cost_of("upgrade3", 0), "Stufe II nennt die Kosten von Stufe III")
				g.slots[own.hex][own.slot].level = 3
				ok(ex.info(t).rows.filter(func(x): return x.kind == "cost").is_empty(), "Stufe III: kein Ausbau mehr")
		# Waren und ihr Zweck: Segel und Proviant am Schiff, Quader am Steinmetz, Werte aus den Regeln.
		var uses := func(t: Dictionary) -> Array:
			return ex.info(t).rows.filter(func(r): return r.kind == "use").map(func(r): return r.good)
		ok(uses.call(ex._plan("ships", -1)) == [AGame.CLOTH, AGame.BREAD], "Schiff nennt Segel und Proviant")
		ok(uses.call(ex._plan("work", 4)) == [AGame.ASHLAR] and uses.call(ex._plan("work", 2)) == [AGame.CLOTH], "Werkstatt nennt den Zweck ihrer Ware")
		ok(uses.call(ex._plan("work", 0)).is_empty() and uses.call(ex._plan("prod", 4)).is_empty(), "Bretter und Rohstoffe ohne Sonderzweck")
		var was_sail = g.rules.sail_yield
		g.rules.sail_yield = 0
		ok(uses.call(ex._plan("ships", -1)) == [AGame.BREAD], "Segel abgeschaltet: nicht erklärt")
		g.rules.sail_yield = was_sail
		# Maus trifft das Gebäude; Pfeiltaste wechselt zurück zur Kachel; neuer Zug schließt.
		ex.close()
		s.show_main()
		var spot: Dictionary = ex.on_map().filter(func(t): return t.has("slot") and t.p == 0)[0]
		s._on_pointer(s._world_px(spot.at))
		ok(not ex.hovered.is_empty(), "Maus erkennt ein Gebäude")
		s.bar.select("road")
		_key(KEY_I)
		ok(ex.is_open() and bool(ex.content.owner >= 0), "I über dem Gebäude")
		s._on_pressed(InputRouter.KEYBOARD, &"right")
		s._process(0.0)
		ok(ex.is_open() and ex.target.has("tile"), "Pfeiltaste: Karte zeigt die Kachel")
		g.turn += 1
		s._process(0.0)
		ok(not ex.is_open(), "Neuer Zug schließt die Karte")
		# Fenster schließt; Feldwahl und Bauplatz erklären, was dort entsteht.
		_key(KEY_I)
		s.open_workbench() if not g.workshops_of(0).is_empty() else s._do_action("trade")
		s._process(0.0)
		ok(not ex.is_open(), "Fenster schließt die Karte (Modus %s)" % s.mode)
		s.trade.close() if s.trade.has_method("close") else null
		s.show_main()
		s._do_action("prod")
		if s.mode == "pick":
			_key(KEY_I)
			ok(ex.is_open() and int(ex.target.res) == g.board.hex_res(s._sel), "Feldwahl: Ertrag dieses Felds")
			_key(KEY_I)
		# Ertragsschilder ruhen unter der Werkbank und stehen danach für den Rest ihrer Zeit da.
		s.show_main()
		s.hud.gains.dismiss()
		s.hud.show_gain(0, [2, 0, 0, 0, 0, 0, 0, 0, 0, 0], AGame.empty(), 3.0)
		s._process(0.5)
		s.mode = "craft"
		s._process(5.0)
		ok(not s.hud.gains.visible and s.hud.gains.signs.size() == 1 and is_equal_approx(s.hud.gains.signs[0].left, 2.5), "Werkbank: Schild verborgen, seine Zeit ruht")
		s.mode = "main"
		s._process(0.1)
		ok(s.hud.gains.visible and s.hud.gains.signs.size() == 1, "Danach steht es wieder da")
		s.hud.gains.dismiss()
		# Tastenzeile anklicken: Pause und Anleitung.
		await get_tree().process_frame
		for want in [&"start", &"F1"]:
			var part = s.hud.base._hint_row.get_children().filter(func(c): return c is Label and c.get_meta("cmd", &"") == want)
			ok(part.size() == 1, "Tastenzeile zeigt %s" % want)
			InputRouter._pointer_cmd = &""
			s._on_pointer(part[0].get_global_transform_with_canvas() * (part[0].size * 0.5))
			ok(InputRouter._pointer_cmd == (&"info" if want == &"F1" else want), "Klick darauf wirkt wie die Taste (%s)" % InputRouter._pointer_cmd)
		s.queue_free()
		await get_tree().process_frame
		ok(CT.start_label("playstation") == "Options", "Klassisches Spiel: Options bleibt Pause")
	InputRouter._kinds.erase(PAD)
	InputRouter._kinds.erase(PAD + 1)
	InputRouter._held.clear()
	InputRouter.last_key = KEY_NONE


## Volles Lager im echten Handelsfenster: Bank, Händler und Mitspieler lassen nur wählen, was hineinpasst.
func _test_full_trade(s, me: int) -> void:
	var g = s.game
	var limit := int(g.rules.stock_limit)
	var keep: Array = g.players.map(func(p): return p.stock.duplicate())
	var other: int = (me + 1) % g.players.size()
	for p in g.players:
		p.stock = AGame.empty()
	g.players[me].stock[0] = 8
	g.players[me].stock[1] = limit
	g.players[me].stock[2] = limit - 1
	g.players[other].stock[0] = limit - 2
	g.players[other].stock[1] = 5
	g.players[other].stock[2] = 5
	s._do_action("trade")
	var panel = s.trade.panel
	var more := func(good: int, incoming: bool, n: int):
		panel.index = panel._index_of(good, incoming)
		for i in n:
			panel.handle(&"up")
	for shop in [panel.BANK, panel.TRADER]:
		if panel._shop(shop).is_empty():
			continue
		panel._pick(shop)
		panel.net.fill(0)
		more.call(1, true, 1)
		ok(panel.want()[1] == 0 and panel._msg == "✗ Lager voll", "Volles Gut gibt es weder bei der Bank noch beim Händler")
		ok(panel._want_cards[1].full and panel._want_cards[1].locked and not panel._want_cards[2].full, "Volle Karte ist gesperrt und rot")
	panel._pick(other)
	panel.net.fill(0)
	more.call(1, true, 2)
	more.call(2, true, 3)
	more.call(0, false, 5)
	ok(panel.want() == [0, 0, 1, 0, 0] + panel.want().slice(5) and panel.give()[0] == 2, "Mitspieler: nur so viel, wie auf beiden Seiten passt (%s)" % [panel.net])
	ok(panel.can_offer(), "Das passende Angebot geht")
	g.players[other].stock[0] = limit
	panel.handle(&"back")
	s._do_action("trade")
	panel = s.trade.panel
	panel._pick(other)
	panel._update()
	ok(panel._give_cards[0].full and panel._give_cap(0) == 0, "Was beim Mitspieler nicht passt, ist auf der eigenen Seite gesperrt")
	panel.handle(&"back")
	for p in g.players.size():
		g.players[p].stock = keep[p]
	s._refresh()
	s.show_main()


## Abreißen auf der Erklärungskarte: halten mit Controller, Tastatur und Maus; kurz drücken tut nichts.
func _test_demolish() -> void:
	const PAD := 7
	for way in ["pad", "key", "mouse"]:
		var s = AScreen.new()
		s.bot_delay = 0.0
		add_child(s)
		s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
		var g: AGame = s.game
		g.current = 0
		g.phase = AGame.Phase.MAIN
		g.builds_left = 3
		g.players[0].stock.fill(0)
		s._token += 1
		s.show_main()
		var ex = s.explain
		var dev := PAD if way == "pad" else InputRouter.KEYBOARD
		s.seats[0].device = dev
		InputRouter._kinds[PAD] = "playstation"
		var b: Dictionary = g.buildings_of(0)[0]
		var t: Dictionary
		if way == "pad":
			# Nichts bezahlbar, nichts ausbaubar: Die Kachel „Ausbauen“ führt trotzdem zu den eigenen Gebäuden.
			s.bar.select("upgrade")
			ok(bool(s.bar.item().enabled) and s.bar.item().reason != "", "Ausbauen offen, mit Grund")
			s._on_pressed(dev, &"accept")
			ok(s.mode == "pick" and s._sel >= 0, "Feldwahl offen")
			s._on_pressed(dev, &"accept")
			ok(s.mode == "slot", "Feld-Ansicht offen")
			s._on_pressed(dev, &"accept")
			ok(s.mode == "slot" and g.builds_left == 3, "Bestätigen ohne Ausbau tut nichts")
			b = {"hex": s._slot_hex, "slot": s._slot_ids[s._slot_i]}
			ex.toggle(dev)
		else:
			t = ex.on_map().filter(func(x): return x.has("slot") and x.hex == b.hex and x.slot == b.slot)[0]
			t["mouse"] = true
			ex.hovered = t
			ex.toggle(dev)
		ok(ex.is_open() and ex.content.rows[-1].kind == "demolish" and ex._button.has_area(), "%s: Karte zeigt Abreißen" % way)
		ok(Rect2(Vector2.ZERO, ex.size).encloses(ex._button), "Knopf liegt in der Karte")
		var at: Vector2 = ex.global_position + ex._button.get_center()
		var down := func() -> void:
			if way == "mouse":
				_click(at, true)
			else:
				s._on_pressed(dev, &"x")
		var up := func() -> void:
			if way == "mouse":
				_click(at, false)
			else:
				s._on_released(dev, &"x")
		down.call()
		ex.update(0.5)
		up.call()
		ex.update(2.0)
		ok(g.slots[b.hex][b.slot] != null and g.builds_left == 3 and ex.is_open(), "%s: zu kurz gehalten" % way)
		down.call()
		ex.update(0.5)
		ok(g.slots[b.hex][b.slot] != null, "%s: noch nicht" % way)
		ex.update(0.5)
		up.call()
		ok(g.slots[b.hex][b.slot] == null and g.builds_left == 2, "%s: abgerissen" % way)
		ok(not ex.is_open() and s.mode == "main", "%s: zurück zur Leiste" % way)
		# Fremde Gebäude, Dörfer und Häfen haben den Knopf nicht; ohne Bauaktion ist er gesperrt.
		for o in ex.on_map():
			var can: bool = o.has("slot") and int(o.p) == 0
			o["mouse"] = true
			ex.close()
			ex.hovered = o
			if dev == InputRouter.KEYBOARD and ex.toggle(dev):
				ok(ex.content.rows.any(func(r): return r.kind == "demolish") == can, "%s: Knopf nur am eigenen Gebäude" % o.key)
				ok(ex.press(dev) == can, "%s: Halten nur am eigenen Gebäude" % o.key)
				ex.release(dev)
		g.builds_left = 0
		var left: Array = g.buildings_of(0)
		if dev == InputRouter.KEYBOARD and not left.is_empty():
			ex.close()
			ex.hovered = ex.on_map().filter(func(x): return x.has("slot") and int(x.p) == 0)[0]
			ex.hovered["mouse"] = true
			ex.toggle(dev)
			ex.press(dev)
			ex.update(2.0)
			ok(g.buildings_of(0).size() == left.size() and not ex.content.rows[-1].on, "ohne Bauaktion gesperrt")
			# Ein gemerktes Gebäude, das verschwindet, schließt die Karte.
			g.slots[ex.target.hex][ex.target.slot] = null
			ex.update(0.1)
			ok(not ex.is_open() and ex.hovered.is_empty(), "Gebäude weg: Karte zu")
		s.queue_free()
		await get_tree().process_frame
	InputRouter._kinds.erase(PAD)
	InputRouter._held.clear()
	InputRouter._mouse_held.clear()


func _click(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	InputRouter._mouse_button(e)


## Jedes wirkliche Ertragsschild gegen die Änderung des Vorrats: Computer spielen ganze Partien auf dem echten Bildschirm.
func _test_signs_true() -> void:
	const ABot = preload("res://scripts/archipel/a_bot.gd")
	var bad: Array = []
	var seen := [0, 0]
	for n in [2, 3, 4]:
		var s = AScreen.new()
		s.bot_delay = 1.0
		add_child(s)
		s.start(_seats(0).slice(0, n), {"mode": "archipel", "speed": "normal"}, 20 + n)
		var g = s.game
		var last := {"s": []}
		# [Platz oder Hafen -> Güter], gemessen am Spielstand, ohne die Angaben im Ereignis.
		var real := {}
		var measure := func(kind: String):
			var now: Array = g.players.map(func(p): return p.stock.duplicate())
			if kind in ["yield", "fleiss", "ship_arrived", "revealed"]:
				for p in n:
					for i in AGame.GOODS:
						var up := int(now[p][i]) - int(last.s[p][i])
						if up > 0:
							real.get_or_add(p, AGame.empty())[i] += up
			last.s = now
		measure.call("")
		g.event.connect(func(kind: String, _d: Dictionary): measure.call(kind))
		var bot := ABot.new(7)
		for i in 2500:
			if g.phase == AGame.Phase.GAME_OVER:
				break
			real.clear()
			s.hud.gains.dismiss()
			var depots: Array = g.players.map(func(p): return p.depots.duplicate(true))
			bot.step(g)
			# Schiffe legen an: Erst dann erscheint ihre Ladung an der Tafel.
			for p in n:
				s.shipping.settle(p)
			s._flush_gains()
			# Am Hafen: was nach dem Schritt dort mehr liegt (am eigenen Hafen zeigt es a_shipping.gd dauerhaft).
			for p in n:
				for island in g.players[p].depots:
					for k in AGame.GOODS:
						var up := int(g.players[p].depots[island][k]) - int(depots[p].get(island, AGame.empty())[k])
						if up > 0:
							real.get_or_add(100 * (p + 1) + island, AGame.empty())[k] += up
			var shown := {}
			for sign in s.hud.gains.signs:
				if shown.has(sign.seat):
					bad.append("zwei Schilder für einen Wurf")
				# Fleiß und Posten stehen in eigener Zeile auf demselben Schild.
				var all: Array = sign.counts.duplicate()
				for sec in sign.sections:
					for k in all.size():
						all[k] += int(sign.sections[sec].counts[k])
				if AGame.total(all) > 0:
					shown[sign.seat] = all
			if shown != real:
				bad.append("%d Spieler, Schritt %d: Schilder %s, wirklich %s" % [n, i, shown, real])
			for key in shown:
				seen[0 if key < 100 else 1] += 1
		s.queue_free()
		await get_tree().process_frame
	ok(bad.is_empty(), "Schilder zeigen genau den Zuwachs (%d Abweichungen, %s)" % [bad.size(), bad.slice(0, 2)])
	ok(seen[0] > 200 and seen[1] > 5, "Schilder an Tafel und Hafen geprüft: %s" % [seen])
	print("Ertragsschilder geprüft (Tafel, Hafen): ", seen)


## Englisch: Namen in den fertigen Sätzen des Protokolls sind übersetzt, eigene Namen bleiben. Die Kurzregeln passen
## in beiden Sprachen und mit großer Schrift ins Bild.
func _test_language() -> void:
	var was := I18n.current()
	var scale_was := UITheme.text_scale
	for lang in ["en", "de"]:
		I18n.apply(lang)
		var s = AScreen.new()
		s.bot_delay = 100.0
		add_child(s)
		var seats := _seats(2)
		seats[0].name = "Spieler 1"
		seats[1].name = "Bergvolk"
		s.start(seats, {"mode": "archipel"}, 11)
		ok(s.shown_name(0) == ("Player 1" if lang == "en" else "Spieler 1"), "%s: Standardname" % lang)
		ok(s.shown_name(1) == "Bergvolk", "%s: eigener Name bleibt, auch wenn er wie ein Volk heißt" % lang)
		ok(s.shown_name(2) == s.tr(s.player_name(2)), "%s: Volksname des Computers" % lang)
		s.vm.players[1].player_name = "Gast 1"
		ok(s.shown_name(1) == ("Guest 1" if lang == "en" else "Gast 1"), "%s: Standardname des Gasts" % lang)
		var built: String = ALog.line(s.game, "built", {"player": 2, "what": "road"}, s.shown_name, s).text
		ok(built == ("Rangers build a path." if lang == "en" else "Waldläufer baut einen Weg."), "%s: Satz zum Volk (%s)" % [lang, built])
		built = ALog.line(s.game, "built", {"player": 0, "what": "road"}, s.shown_name, s).text
		ok(built == ("Player 1 builds a path." if lang == "en" else "Spieler 1 baut einen Weg."), "%s: Satz zum Spieler (%s)" % [lang, built])
		ok(lang == "de" or not s.shown_name(2).contains("Waldläufer"), "en: kein deutscher Volksname")
		for big in [1.0, 1.3]:
			UITheme.text_scale = big
			s.open_pause(InputRouter.KEYBOARD)
			s.pause_menu.show_rules()
			for i in 3:
				await get_tree().process_frame
			var panel: Control = s.pause_menu.find_children("*", "PanelContainer", true, false).filter(func(c): return not c.is_queued_for_deletion())[0]
			ok(panel.get_combined_minimum_size().y <= 720.0, "%s, Schrift %d %%: Kurzregeln passen ins Bild (%d)" % [lang, roundi(big * 100), panel.get_combined_minimum_size().y])
			s.close_pause()
		UITheme.text_scale = scale_was
		s.queue_free()
		await get_tree().process_frame
	I18n.apply(was)


## Gegenvorschlag im schmalen Reiter: Jedes Gut ist ganz zu sehen, auch bei sechs Reitern und mehreren Gütern.
func _test_counter_row() -> void:
	for width in [49.0, 70.0, 120.0]:
		for goods in [[0, 1, 0, 0, 1], [1, 0, 0, 0, 0], [0, 2, 0, 1, 0], [1, 1, 1, 0, 0]]:
			var row: Array = TradePanel.counter_row(goods, width)
			ok(row.size() == goods.filter(func(n): return n > 0).size(), "Breite %d: alle Güter" % width)
			var end: float = row[-1].icon + row[-1].px
			ok(end <= width + 0.1, "Breite %d: %s endet bei %.1f" % [width, goods, end])
			ok(row.all(func(it): return it.n > 0 or int(goods[it.good]) == 1), "Breite %d: nur die 1 fällt weg" % width)


## K-06: Aufgeben im Pausemenü. Zwei Menschen an einem Gerät: Wer aufgibt, dessen Platz spielt der Computer weiter;
## gibt der letzte Mensch auf, endet die Partie.
func _test_resign() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(2), {"mode": "archipel", "test": true}, 5)
	var quit := [false]
	s.quit_to_menu.connect(func(): quit[0] = true)
	var frames := 0
	while s.is_bot(s.game.current) and frames < 2000:
		frames += 1
		await get_tree().process_frame
	var p: int = s.game.current
	ok(not s.is_bot(p), "Aufgeben: ein Mensch ist dran")
	s.open_pause(InputRouter.KEYBOARD)
	eq_items(s, ["Aufgeben"], "Pausemenü zeigt „Aufgeben“")
	ok(s.pause_menu.resign_seats.size() == 2, "zwei Menschen am Gerät: beide wählbar")
	s.pause_menu._on_main_choice("resign")
	ok(s.pause_menu.page == "resign", "erst wählen, wer aufgibt")
	s.pause_menu.show_resign_confirm(p)
	s.pause_menu.handle(&"accept")
	ok(not s.is_bot(p) and s.pause_menu.page == "main", "„Nein“ steht vorn: nichts passiert")
	s.pause_menu._on_main_choice("resign")
	s.pause_menu.show_resign_confirm(p)
	s.pause_menu.handle(&"down")
	s.pause_menu.handle(&"accept")
	ok(s.is_bot(p) and not s.is_paused(), "Aufgegeben: der Computer spielt den Platz")
	ok(s.player_name(p) == "Test %d (Computer)" % (p + 1), "Name bleibt, mit „(Computer)“ (%s)" % s.player_name(p))
	# Nach dem Laden: weiter der Name des Menschen, gespielt vom Computer.
	var s2 = AScreen.new()
	s2.bot_delay = 0.0
	add_child(s2)
	s2.start_loaded({"state": s.game.to_dict(), "seats": s.seats.duplicate(true), "options": s.options.duplicate(true)}, InputRouter.KEYBOARD)
	ok(s2.is_bot(p) and s2.player_name(p) == "Test %d (Computer)" % (p + 1), "geladen: Name bleibt (%s)" % s2.player_name(p))
	s2.queue_free()
	frames = 0
	while s.game.current == p and frames < 4000:
		frames += 1
		await get_tree().process_frame
	ok(s.game.current != p, "der Computer beendet den Zug (%d Bilder)" % frames)
	ok(not quit[0], "Partie läuft weiter")
	s.open_pause(InputRouter.KEYBOARD)
	ok(s.pause_menu.resign_seats.size() == 1 and s.pause_menu.resign_note == "Die Partie endet.", "letzter Mensch: Partie endet")
	s.resign(int(s.pause_menu.resign_seats[0].seat))
	ok(quit[0], "letzter Mensch gibt auf: zurück zum Hauptmenü")
	s.queue_free()
	await get_tree().process_frame


func eq_items(s, want: Array, what: String) -> void:
	var texts: Array = []
	for it in s.pause_menu._widget._items:
		texts.append(str(it.text))
	for w in want:
		ok(texts.has(w), "%s (%s)" % [what, ", ".join(texts)])


func _run() -> void:
	_test_counter_row()
	await _test_resign()
	await _test_language()
	await _test_demolish()
	await _test_explain()
	await _dice_free()
	await _test_turn_change()
	await _test_signs_true()
	await _test_since()
	await _test_voyage()
	for people in ["seefahrerbund", "handelsliga", "waldlaeufer"]:
		await _test_seamap(people)
	await _test_storm_pick()
	# 1) Nur Computer bis zum Sieg.
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(0), {"mode": "archipel", "speed": "very_fast"}, 11)
	var frames := 0
	while s.mode != "over" and frames < 60000:
		frames += 1
		await get_tree().process_frame
	ok(s.mode == "over", "Computer-Partie endet (Modus %s nach %d Bildern, Runde %d)" % [s.mode, frames, s.game.round_no])
	ok(s.game.winner >= 0, "Es gibt einen Sieger")
	ok(s.victory_open(), "Siegtafel offen")
	print("Computer-Partie: Sieger %s in Runde %d" % [s.game.players[maxi(0, s.game.winner)].people, s.game.round_no])
	var done := [false]
	s.finished.connect(func(): done[0] = true)
	# Siegtafel des klassischen Spiels: Tabelle, Knöpfe nebeneinander, Rechts + A wählt „Lobby“.
	s._show_over_panel()
	ok(s._victory != null and s.hud.base.overlay_visible(), "Siegtafel im Abdeckbild")
	ok(s._victory.buttons.size() == 3 and s._victory.focused_id() == "rematch", "Drei Knöpfe, Revanche zuerst")
	ok(s._victory.find_child("Punkte", true, false) != null, "Tabelle mit Monument-Stufen")
	s._victory.handle(&"right")
	s._victory.handle(&"accept")
	ok(done[0], "Zur Lobby meldet finished")
	s.queue_free()
	await get_tree().process_frame
	# Spielgeschwindigkeit mitten in der Partie ändern (Pausemenü).
	s = AScreen.new()
	add_child(s)
	s.start(_seats(0), {"mode": "archipel"}, 11)
	ok(is_equal_approx(s.bot_delay, 1.0), "ohne Angabe: Normal")
	for pair in [["slow", 2.0], ["very_fast", 0.3], ["normal", 1.0]]:
		s.open_pause(-1)
		s.pause_menu.options_changed.emit({"bot_speed": pair[0]})
		s.close_pause()
		ok(is_equal_approx(s.bot_delay, pair[1]) and s.options.speed == pair[0], "Pausemenü: %s wirkt sofort" % pair[0])
	s.queue_free()
	await get_tree().process_frame
	# 2) Ein Mensch: würfeln, gegebenenfalls Sturm setzen, Zug beenden – einige Runden lang.
	s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel"}, 5)
	ok(s.mode == "roll", "Mensch beginnt mit Würfeln (Modus %s)" % s.mode)
	frames = 0
	var turns := 0
	var built := {}
	s.game.event.connect(func(kind: String, d: Dictionary):
		if kind == "built" and int(d.player) == 0:
			built[d.what] = int(built.get(d.what, 0)) + 1)
	while s.game.round_no < 14 and s.mode != "over" and frames < 40000:
		frames += 1
		if not s.is_bot(s.game.current):
			match s.mode:
				"roll":
					_press(&"accept")
				"pick":
					_press(&"accept")
				"yield":
					_press(&"accept")
				"main":
					# Bauen, was geht; eine Sackgasse (Wahl ohne Ziel) gibt es nicht.
					var id := "end"
					for it in s._main_actions():
						if bool(it.enabled if it.has("enabled") else true) and str(it.get("reason", "")) == "" and not ["craft", "trade", "end"].has(str(it.id)) and (str(it.id) != "ships" or _can_sail(s)):
							id = str(it.id)
							break
					s.bar.select(id)
					ok(s.bar.current() == id, "Kachel %s steht in der Leiste" % id)
					if id == "end":
						turns += 1
					_press(&"accept")
				"list":
					_press(&"accept")
				"sea":
					_press(&"accept" if _can_sail(s) else &"back")
				"slot":
					ok(s._field_hex >= 0, "Feld-Ansicht aktiv")
					_press(&"right")
					_press(&"accept")
		await get_tree().process_frame
	ok(s.game.round_no >= 14 or s.mode == "over", "14 Runden mit Mensch gespielt (Runde %d, Modus %s)" % [s.game.round_no, s.mode])
	print("Mensch hat gebaut: ", built)
	ok(built.size() >= 3, "Mensch hat verschiedene Dinge gebaut: %s" % str(built))
	ok(int(built.get("prod", 0)) > 0 and int(built.get("workshop", 0)) > 0, "Ertragsgebäude und Werkstatt über die Feld-Ansicht gebaut")
	ok(turns >= 5, "Mensch hat Züge beendet (%d)" % turns)
	# Werkbank: Knopf in der Leiste, zwei Drücke bis zur ersten Ware, Rückgängig, Halten, Maus.
	frames = 0
	while (s.mode != "main" or s.is_bot(s.game.current)) and s.mode != "over" and frames < 5000:
		frames += 1
		if not s.is_bot(s.game.current) and ["roll", "pick", "yield"].has(s.mode):
			_press(&"accept")
		await get_tree().process_frame
	if s.mode == "main":
		var g = s.game
		var me: int = g.current
		var wb = s.workbench
		ok(not g.workshops_of(me).is_empty(), "Mensch hat eine Werkstatt für die Werkbank")
		var first: Dictionary = g.workshops_of(me)[0]
		g.slots[first.hex][first.slot].level = 3
		# Zieltafel: fester Platz, golden, sobald Waren und Bedingungen reichen; die Kachel leuchtet einmal auf.
		var goal = s.hud.base.goal
		var goal_at: Rect2 = goal.get_global_rect()
		var goal_stage: int = g.players[me].monument
		g.players[me].monument = 0
		g.players[me].stock = AGame.empty()
		s.show_main()
		ok(goal.visible and s.hud.base.goal_player == me and not goal.ready_to_build(), "Zieltafel zeigt die nächste Stufe")
		g.players[me].stock = g.monument_cost(me)
		s.show_main()
		ok(goal.ready_to_build() and s.bar.flashing("monument"), "bezahlbar: Ziel golden, Monument-Kachel leuchtet auf")
		s.bar._process(5.0)
		s.show_main()
		ok(not s.bar.flashing("monument"), "kein zweites Aufleuchten ohne neue Güter")
		ok(goal.get_global_rect() == goal_at and not goal_at.intersects(s.hud.base.log_rect()), "Zieltafel steht fest und neben dem Protokoll")
		g.players[me].monument = goal_stage
		# Händler-Band: Auch bei großer Schrift und auf Englisch bleiben Tafeln, Waren, Protokoll und Ziel frei.
		var UIT = load("res://scripts/ui/ui_theme.gd")
		for text_scale in [1.0, 1.3]:
			for band_text in ["Pasch! Der Händler ist da: 2 Tausche zum Kurs 2:1", "Doubles! The merchant is with Seafarers' Alliance (PC)."]:
				UIT.text_scale = text_scale
				s.hud.show_trader(band_text, 4.0, me, g.merchant_left)
				await get_tree().process_frame
				await get_tree().process_frame
				var band: Rect2 = s.hud._trader.get_global_rect()
				var taken: Array = [s.hud.base.log_rect(), goal.get_global_rect()]
				for p in g.players.size():
					taken.append(s.hud.base.player_rect(p))
					taken.append(s.hud.base._ware_strips[p].get_global_rect())
				ok(band.size.x > 400.0 and not taken.any(func(r): return r.intersects(band)), "Händler-Band verdeckt nichts (%d %%): %s" % [int(text_scale * 100), band])
				s.hud._drop_trader()
				# Ebenso die Aufforderung zum Sturm, das große Band und „… ist am Zug“.
				var hb = s.hud.base
				hb.hide_cue()
				hb.cue("Seefahrerbund: Versetze den Sturm auf ein anderes Feld.", me)
				hb.banner("The Great Lighthouse of the Seafarers", "Seafarers' Alliance (PC)", Color.RED, "", me)
				hb.show_turn(me, 3.0)
				await get_tree().process_frame
				for r in [hb._cue, hb._banner, hb._turn_band]:
					var at: Rect2 = r.get_global_rect()
					ok(not taken.any(func(t): return t.intersects(at)), "Band verdeckt nichts (%d %%): %s %s" % [int(text_scale * 100), r.name, at])
				for r in [hb._cue, hb._banner]:
					ok(r._text_w(r._title_l, r.band_text()) <= r._title_l.size.x, "Bandtext passt ganz hinein (%d %%)" % int(text_scale * 100))
				s._on_event("storm_moved", {"player": me, "from": g.storm_hex, "to": g.storm_hex})
				ok(hb.cue_text() == "", "Aufforderung verschwindet, sobald der Sturm versetzt ist")
				hb._banner.stop()
				hb.hide_turn()
		UIT.text_scale = 1.0
		# Für jede Ware eine Werkstatt.
		for hi in g.board.islands[g.players[me].home].hexes:
			for r in AGame.RAW:
				if not g.workshops_of(me).any(func(w): return int(w.ware) == r) and g.slots[hi].has(null):
					g.slots[hi][g.slots[hi].find(null)] = {"owner": me, "kind": "work", "level": 3, "ware": r, "paused": false, "used": 0, "bonus_used": false}
		g.players[me].stock = [6, 6, 6, 6, 6, 0, 0, 0, 0, 0]
		g._reset_workshops(me)
		s.show_main()
		var items: Array = s._main_actions()
		var free: int = g.crafts_free(me)
		var craft_item: Dictionary = items.filter(func(it): return it.id == "craft")[0]
		ok(craft_item.enabled and craft_item.badge == str(free), "Werkbank-Kachel zeigt die freien Herstellungen")
		ok(items[-1].id == "end" and bool(items[-1].get("enabled", true)), "Zug beenden steht zuletzt und geht immer")
		var rects: Array = []
		for i in items.size():
			rects.append(s.bar.tile_rect(i))
		s.bar.select("craft")
		_press(&"accept")
		ok(s.mode == "craft" and wb.is_open(), "erster Druck öffnet die Werkbank")
		_press(&"accept")
		var wares := 0
		for i in range(AGame.RAW, AGame.GOODS):
			wares += int(g.players[me].stock[i])
		ok(wares >= 1 and wb.undo.size() == 1, "zweiter Druck stellt die erste Ware her")
		ok(g.crafts_free(me) == free - 1, "eine Herstellung verbraucht")
		_press(&"y")
		ok(g.players[me].stock == [6, 6, 6, 6, 6, 0, 0, 0, 0, 0] and g.crafts_free(me) == free and wb.undo.is_empty(), "Rückgängig stellt Vorrat und Kraft wieder her")
		_press(&"y")
		ok(g.players[me].stock == [6, 6, 6, 6, 6, 0, 0, 0, 0, 0], "Rückgängig ohne Herstellung ändert nichts")
		# Ware wählen; Unmögliches ändert nichts.
		var f0: int = wb.focus
		_press(&"right")
		ok(wb.focus == (f0 + 1) % AGame.RAW, "Rechts wechselt die Ware")
		g.players[me].stock[wb.focus] = 1
		ok(wb.block(wb.focus) == "raw", "zu wenig Rohstoff: Karte gesperrt")
		var before: Array = g.players[me].stock.duplicate()
		_press(&"accept")
		ok(g.players[me].stock == before and wb.undo.is_empty(), "Unmögliches ändert nichts")
		g.players[me].stock[wb.focus] = 6
		# Die Karte verspricht genau, was der Druck bringt (Zugabe eingerechnet).
		for r in AGame.RAW:
			wb.focus = r
			var promised: int = wb.output(r)
			_press(&"accept")
			ok(wb.undo.size() == 1 and int(wb.undo[0].made) == promised, "Karte %d: ×%d versprochen und bekommen" % [r, promised])
			_press(&"y")
		wb.focus = (f0 + 1) % AGame.RAW
		# Jede Werkstatt nur eine Ware: Marken je Karte, ohne passende Werkstatt ist die Karte gesperrt.
		var sum := 0
		for r in AGame.RAW:
			var n: Vector2i = g.crafts_for(me, r)
			sum += n.y
			ok(wb.block(r) == ("" if n.x > 0 else "none"), "eine Ware je Werkstatt: Karte %d passt zu ihren Werkstätten" % r)
			if n.x > 0:
				wb.focus = r
				_press(&"accept")
				ok(g.crafts_for(me, r).x == n.x - 1 and wb.undo.size() == 1, "Karte %d leert nur ihre eigenen Marken" % r)
				_press(&"y")
		ok(sum > 0, "eine Ware je Werkstatt: es gibt Marken")
		wb.focus = (f0 + 1) % AGame.RAW
		# Halten wiederholt.
		InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
		await get_tree().create_timer(1.3).timeout
		InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
		ok(wb.undo.size() >= 2, "Halten stellt mehrere her (%d)" % wb.undo.size())
		var held: int = wb.undo.size()
		await get_tree().create_timer(0.5).timeout
		ok(wb.undo.size() == held, "nach dem Loslassen ist Schluss")
		# Maus: Karten und Knöpfe liefern ihren Befehl; wandert der Zeiger weiter, endet das Halten.
		var o: Vector2 = wb.global_position + wb._origin()
		wb.focus = 0
		wb._hold = true
		ok(wb.hover(o + wb._card_rect(3).get_center()) == &"accept" and wb.focus == 3 and not wb._hold, "Zeiger auf Karte wählt die Ware")
		ok(wb.hover(o + wb._button_rect(0).get_center()) == &"y", "Zeiger auf Rückgängig")
		ok(wb.hover(o + wb._button_rect(1).get_center()) == &"back", "Zeiger auf Fertig")
		ok(wb.hover(o + wb.PANEL.position + Vector2(8, 8)) == &"wb_none", "Zeiger auf leerer Stelle: kein Befehl")
		# Kraft ganz verbrauchen: danach geht nichts mehr, „Fertig“ schließt.
		for i in 20:
			for r in AGame.RAW:
				g.players[me].stock[r] = 6
				g.players[me].stock[AGame.RAW + r] = 0
				wb.focus = r
				_press(&"accept")
		ok(g.crafts_free(me) == 0 and wb.block(0) == "done", "alle Kraft verbraucht (frei %d, Grund %s, Lager %s)" % [g.crafts_free(me), wb.block(0), str(g.players[me].stock)])
		_press(&"back")
		ok(s.mode == "main" and not wb.is_open() and not s.is_paused(), "Zurück schließt die Werkbank (keine Pause)")
		for i in rects.size():
			ok(s.bar.tile_rect(i) == rects[i], "Kachel %d steht noch am selben Platz" % i)
		ok(s.bar.current() == "craft" and s.bar.item().badge == "", "zurück auf der Werkbank-Kachel, keine Marke mehr ohne freie Kraft")
		# Einstieg über die Karte: Werkstatt anwählen öffnet dieselbe Werkbank.
		g._reset_workshops(me)
		s.show_main()
		var at: Vector2 = s._world_px(s.extras.slot_pos(first.hex, first.slot) + Vector3(0, 0.2, 0))
		s._on_pointer(at)
		ok(not s._map_shop.is_empty(), "Zeiger auf eigener Werkstatt erkannt")
		_press(&"accept")
		ok(s.mode == "craft" and wb.is_open(), "Werkstatt auf der Karte öffnet die Werkbank")
		_press(&"back")
		# Baustelle des Monuments: Ein Klick springt zur Monument-Kachel und baut nichts; auch die Kachel lässt sie leuchten.
		s.show_main()
		s.bar.select("trade")
		var stage_before := int(g.players[me].monument)
		s._on_pointer(s._world_px(s.extras.monument_pos(me) + Vector3(0, 0.3, 0)))
		s._process(0.0)
		ok(s._map_site and s.extras.sites.marked == me and s.bar.current() == "trade", "Zeiger auf der Baustelle: hervorgehoben")
		_press(&"accept")
		ok(s.mode == "main" and s.bar.current() == "monument" and int(g.players[me].monument) == stage_before, "Klick springt zur Monument-Kachel, ohne zu bauen")
		_press(&"left")
		s._process(0.0)
		ok(not s._map_site and s.extras.sites.marked == -1, "andere Kachel: Baustelle leuchtet nicht mehr")
		_press(&"right")
		s._process(0.0)
		ok(s.bar.current() == "monument" and s.extras.sites.marked == me, "Monument-Kachel mit Controller: Baustelle leuchtet")
		s.bar.select("craft")
		# Speichern mitten im Zug behält den Verbrauch.
		g.players[me].stock[int(first.ware)] = 6
		var rec: Dictionary = g.craft(me, first.hex, first.slot, int(first.ware))
		ok(not rec.is_empty(), "Herstellung vor dem Speichern")
		var g2 := AGame.new()
		ok(g2.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g.to_dict()))) == "" and g2.crafts_free(me) == g.crafts_free(me), "Spielstand behält den Verbrauch des Zugs")
		s.show_main()
	# Handel: bis der Mensch im Hauptzug ist, dann 4 Holz gegen 1 Stein tauschen.
	frames = 0
	while (s.mode != "main" or s.is_bot(s.game.current)) and s.mode != "over" and frames < 5000:
		frames += 1
		if not s.is_bot(s.game.current) and ["roll", "pick", "yield"].has(s.mode):
			_press(&"accept")
		await get_tree().process_frame
	if s.mode == "main":
		var me: int = s.game.current
		s.game.players[me].stock[0] = 8
		var before: int = s.game.players[me].stock[4]
		var rate: int = s.game.bank_rate(me)
		s.game.merchant_left = 0
		rate = s.game.bank_rate(me, 0)
		for k in range(1, 5):
			s.game.players[me].stock[k] = 0
		before = 0
		s._do_action("trade")
		ok(s.mode == "trade", "Handelsfenster offen")
		var w = s.trade.panel
		ok(w.target == w.BANK, "Bank gewählt")
		for k in 4:
			_press(&"right")
		_press(&"up")
		ok(w.give()[0] == rate and w.want()[4] == 1, "Stein gewünscht, Holz passt sich dem Kurs an")
		_press(&"accept")
		ok(s.game.players[me].stock[4] == before + 1, "Tausch bringt 1 Stein")
		ok(s.game.players[me].stock[0] == 8 - rate, "Tausch kostet %d Holz" % rate)
		ok(s.mode == "main", "Zurück im Hauptzug (Modus %s)" % s.mode)
		# Mehrfachtausch: noch einmal hoch = doppelt (8:2), mehr als die Hand hergibt geht nicht.
		s.game.players[me].stock[0] = rate * 2 + 1
		s.game.players[me].stock[4] = 0
		s._do_action("trade")
		w = s.trade.panel
		for k in 4:
			_press(&"right")
		_press(&"up")
		_press(&"up")
		ok(w.give()[0] == rate * 2 and w.want()[4] == 2, "Zweimal hoch: %d Holz gegen 2 Stein" % (rate * 2))
		_press(&"up")
		ok(w.give()[0] == rate * 2 and w.want()[4] == 2, "Dreimal geht nicht, so viel Holz fehlt")
		_press(&"down")
		_press(&"up")
		ok(w.want()[4] == 2, "Runter und wieder hoch")
		_press(&"accept")
		ok(s.game.players[me].stock[4] == 2 and s.game.players[me].stock[0] == 1, "Doppelter Tausch bringt 2 Stein für %d Holz" % (rate * 2))
		# Händler da: steht vorn, ist gewählt, und das Fenster bleibt für den zweiten Tausch offen.
		s.game.merchant_left = 2
		s.game.players[me].stock[0] = 5
		s.show_main()
		s._refresh()
		ok(s.merchant.player == me and s.merchant._stall != null, "Händler liegt beim Spieler am Zug")
		ok(s.bar.items.any(func(it): return it.id == "trade" and it.badge == "2:1 ×2"), "Abzeichen an der Kachel „Handeln“")
		ok(Array(s.merchant._ship.track.pts).all(func(q): return s.extras.lanes.land_dist(q) >= 1.3), "Sein Weg führt nur übers Wasser")
		s._do_action("trade")
		ok(s.trade.panel.target == s.trade.panel.TRADER, "Händler gewählt")
		_press(&"right")
		_press(&"up")
		_press(&"accept")
		# Nur wenn sein Kurs besser ist als der eigene, verbraucht der Tausch eine Marke.
		var left := 1 if s.game.base_rate(me, 0) > 2 else 2
		ok(s.mode == "trade" and s.game.merchant_left == left and s.game.players[me].stock[1] == 1, "Tausch beim Händler, danach wieder sein Fenster")
		_press(&"back")
		ok(s.mode == "main", "B schließt das Handelsfenster")
		_test_full_trade(s, me)
		# Schiffstöne: nah hörbar, mit Mindestabstand, in der Pause und weit weg still.
		var snd = s.extras.sounds
		var cam: Camera3D = s.view.camera()
		var close: Vector3 = cam.global_position - cam.global_basis.z * 3.0
		snd.advance(10.0, cam, [])
		var had := int(snd.played.get("ship_land", 0))
		snd.hit("land", cam.global_position - cam.global_basis.z * 40.0)
		ok(int(snd.played.get("ship_land", 0)) == had, "Ferne Schiffe sind still")
		snd.hit("land", close)
		snd.hit("land", close)
		ok(int(snd.played.get("ship_land", 0)) == had + 1, "Anlegen klingt, aber nicht zweimal kurz nacheinander")
		for k in 30:
			snd.advance(0.1, cam, [["a", close, 1.0], ["b", close, 0.9], ["c", close, 0.8]])
		ok(snd._level.min() > 0.5 and not snd._keys.has("c"), "Höchstens zwei Fahrtschleifen, die lautesten")
		snd.quiet = true
		for k in 20:
			snd.advance(0.1, cam, [["a", close, 1.0]])
		snd.hit("land", close)
		ok(snd._level.max() == 0.0 and int(snd.played.ship_land) == had + 1, "In der Pause still")
		snd.quiet = false
		# Ereignisband: bleibt, solange es stimmt, und geht beim Tausch oder Zugwechsel sofort.
		s.game.merchant_left = 2
		var tunes := int(Audio.played.get("merchant", 0))
		s._on_event("merchant", {"player": me, "trades": 2})
		s._refresh()
		ok(s.hud._trader != null, "Band des Händlers steht")
		ok(int(Audio.played.get("merchant", 0)) == tunes + 1, "Melodie des Händlers genau einmal")
		s.game.merchant_left = 1
		s._refresh()
		ok(s.hud._trader == null, "Band geht, wenn die Zahl der Tausche nicht mehr stimmt")
		s.game.current = (me + 1) % 4
		s._on_event("merchant", {"player": s.game.current, "trades": 1})
		s._refresh()
		ok(s.hud._trader != null, "Band nennt den Computer am Zug")
		s.game.current = me
		s._refresh()
		ok(s.hud._trader == null, "Band mit altem Namen bleibt beim Zugwechsel nicht stehen")
		s.game.merchant_left = 0
		s._refresh()
		ok(s.merchant._leaving, "Ohne Tausche fährt der Händler ab")
		for k in 4:
			s.merchant._process(2.0)
		ok(s.merchant.player == -1 and s.merchant._ship == null, "Händler ist weg")
		# Gemeinsame Bausteine des klassischen Spiels: Tafeln, Protokoll, Band, Verlauf.
		var base = s.hud.base
		ok(base._players_row.get_child_count() == 4 and base._ware_strips.size() == 4, "Vier Spielertafeln mit Rohstoff- und Warenspalte")
		ok(base.find_child("VpPlaque", true, false) != null, "Monument-Stufen stehen auf der Stern-Plakette")
		s._on_event("built", {"player": me, "what": "road"})
		s._on_event("storm_moved", {"player": me, "from": 0, "to": 1})
		ok(str(base.history[-2].text).contains(tr("einen Weg")) and str(base.history[-1].text).contains(s.player_name(me)) and str(base.history[-1].kind) == "storm_moved", "Ereignisse stehen im Protokoll")
		s.hud.toast("Probe")
		ok(base._toast.text == "Probe" and base._toast.playing(), "Meldung als Stoffband")
		base.banner("Sturm! Eine 7", "", Color.GRAY, "sturm")
		ok(base.banner_title() == "Sturm! Eine 7", "Großes Ereignis-Band")
		_press(&"history")
		ok(base.is_history_open(), "Verlauf offen")
		_press(&"back")
		ok(not base.is_history_open() and not s.is_paused() and s.mode == "main", "B schließt nur den Verlauf")
		# Computer: ein gutes Angebot nimmt er an, ein schlechtes lehnt er ab und bleibt sichtbar.
		s.game.players[me].stock = [6, 6, 6, 6, 6, 0, 0, 0, 0, 0]
		for k in range(1, 4):
			s.game.players[k].stock = [0, 0, 0, 3, 0, 0, 0, 0, 0, 0]
		s.trade._state = {"net": [-1, 0, 0, 3, 0, 0, 0, 0, 0, 0], "target": -1}
		s._do_action("trade")
		_press(&"accept")
		for k in 60:
			if s.mode == "trade":
				break
			await get_tree().process_frame
		ok(s.mode == "trade" and s.trade.panel._answers.size() == 3, "Alle drei Computer lehnen 1 gegen 3 ab")
		s.trade._refusals = {}
		s.trade._state = {"net": [-2, -2, 0, 1, -2, 0, 0, 0, 0, 0], "target": -1}
		s.trade.open()
		_press(&"accept")
		for k in 60:
			if s.mode == "main":
				break
			await get_tree().process_frame
		ok(s.mode == "main" and s.game.players[me].stock[3] == 7, "Gutes Angebot angenommen (Modus %s)" % s.mode)
		# Mensch als Empfänger: Angebotstafel, annehmen mit A.
		s.seats[1].bot = false
		s.seats[1].device = InputRouter.KEYBOARD
		s.game.players[1].stock = [0, 0, 0, 0, 2, 1, 0, 0, 0, 0]
		s.game.players[me].stock = [3, 0, 0, 0, 0, 0, 0, 0, 0, 0]
		s.trade._state = {"net": [-2, 0, 0, 0, 0, 1, 0, 0, 0, 0], "target": 1}
		s._do_action("trade")
		_press(&"accept")
		ok(s.mode == "offer" and s.trade.asked == 1, "Mensch wird gefragt")
		_press(&"accept")
		ok(s.mode == "main" and s.game.players[me].stock[5] == 1 and s.game.players[1].stock[0] == 2, "Ware gegen Rohstoffe getauscht")
		s.seats[1].bot = true
		# Speichern und Fortsetzen.
		ASave.dir = "user://archipel_test_saves"
		s._stats.rolls[8] += 3
		s._stats.gained[me] += 7
		ok(s.save_now() == "", "Speichern klappt")
		ok(ASave.exists(), "Spielstand liegt vor")
		var doc: Dictionary = ASave.read()
		ok(not doc.is_empty(), "Spielstand lesbar")
		var s2 = AScreen.new()
		s2.bot_delay = 0.0
		add_child(s2)
		s2.start_loaded(doc, InputRouter.KEYBOARD)
		ok(s2.game != null and s2.game.round_no == s.game.round_no and s2.game.current == me, "Geladene Partie steht an derselben Stelle")
		ok(s2.game.players[me].stock == s.game.players[me].stock, "Lager gleich")
		ok(s2.mode == "main", "Geladene Partie ist im Hauptzug (Modus %s)" % s2.mode)
		ok(s2._stats == s._stats, "Zahlen der Siegtafel überstehen Speichern und Laden (%s / %s)" % [s2._stats, s._stats])
		# Nach dem Laden entdecktes Land ergänzt das Brett genauso.
		var more: Array = range(s2.game.board.hexes.size()).filter(func(hi): return s2.game.board.hexes[hi].land and not s2.game.visible.has(hi))
		if not more.is_empty():
			for hi in more.slice(0, 5):
				s2.game.visible[hi] = true
			s2._refresh()
			ok(s2.view.extended == 1, "Geladene Partie: neues Land ergänzt das Brett")
			var loaded_diff: String = BoardSig.live_diff(s2)
			ok(loaded_diff == "", "Geladene Partie: ergänztes Brett gleicht einem frisch gebauten: %s" % loaded_diff.left(1500))
		s2.queue_free()
		# Online-Partie des Hosts: eigener Platz, die Partie vom Tisch bleibt unberührt; geladen geht sie an einem Gerät weiter.
		var table := FileAccess.get_file_as_string(ASave.path())
		s.online_save = true
		s.seats[1]["gid"] = 7
		s.seats[1]["away"] = false
		ok(s.save_now() == "" and ASave.exists(true), "Online-Partie liegt auf eigenem Platz")
		ok(FileAccess.get_file_as_string(ASave.path()) == table, "Spielstand vom Tisch unberührt")
		var doc_online: Dictionary = ASave.read(true)
		ok(not doc_online.is_empty() and not doc_online.seats.any(func(st): return st.has("gid") or st.has("away") or st.has("net")), "Online-Spielstand ohne Leitungsdaten")
		var s3 = AScreen.new()
		s3.bot_delay = 0.0
		add_child(s3)
		s3.start_loaded(doc_online, InputRouter.KEYBOARD, true)
		ok(s3.game != null and s3.game.round_no == s.game.round_no and s3.net == null and s3.online_save, "Online-Spielstand geht an einem Gerät weiter und bleibt auf seinem Platz")
		s3.queue_free()
		ASave.delete(true)
		ok(not ASave.exists(true) and ASave.exists(), "Online-Spielstand gelöscht, der vom Tisch bleibt")
		s.online_save = false
		s.seats[1].erase("gid")
		s.seats[1].erase("away")
		ASave.delete()
		ok(not ASave.exists(), "Spielstand gelöscht")
		ASave.dir = ""
	# Feld mit zwei Ertragsgebäuden: Werkstatt geht, Ertragsgebäude nicht (mit Grund), jede Richtungstaste führt hin.
	if s.mode == "main":
		await _test_field_pick(s)
	if s.mode == "main":
		_test_bar(s)
	# Anleitung öffnen und schließen.
	if s.mode == "main":
		ok(not s._main_actions().any(func(i): return i.id == "help"), "Kein Anleitung-Knopf in der Aktionsleiste")
		s._on_pressed(InputRouter.KEYBOARD, &"info")
		ok(s.mode == "help" and s.hud.help_open(), "F1 öffnet die Anleitung")
		s._on_pressed(InputRouter.KEYBOARD, &"info")
		ok(s.mode == "main" and not s.hud.help_open(), "F1 schließt sie wieder, zurück im Hauptzug")
		s._on_pressed(InputRouter.KEYBOARD, &"info")
		_press(&"back")
		ok(s.mode == "main" and not s.hud.help_open(), "Zurück schließt die Anleitung")
		ok(s.bar.visible, "Nach der Anleitung steht die Leiste noch da")
	# Ertragsschilder: wirkliche Mengen, bleiben über den Zugwechsel hinaus lesbar, in der Pause ruht die Zeit.
	s.bot_delay = 1.0
	s.hud.gains.dismiss()
	var far := -1
	for isl in s.game.board.islands:
		if isl.kind != "home":
			far = isl.hexes[0]
	s._on_event("yield", {"sum": 5, "gains": [
		{"player": 0, "hex": -1, "slot": 0, "good": 1, "n": 3, "kept": 2, "depot": false},
		{"player": 1, "hex": far, "slot": 0, "good": 1, "n": 1, "kept": 1, "depot": true}]})
	s._flush_gains()
	var signs: Array = s.hud.gains.signs
	ok(signs.size() == 2 and int(signs[0].counts[1]) == 2 and int(signs[0].lost[1]) == 1, "Schild an der Tafel: genau, was ins Lager kam, Verfallenes durchgestrichen")
	ok(signs.size() == 2 and signs[1].seat >= 100 and int(signs[1].counts[1]) == 1, "Was im fremden Hafen wartet, steht dort")
	signs[1].left = -9.0
	s.hud.tick_gains(0.0, 0.3)
	var read: float = s.game.cfg.display.read_seconds
	ok(read >= 2.5, "Mindestens 2,5 s Lesezeit")
	s._refresh()
	s.hud.tick_gains(read - 0.1, 0.3)
	ok(signs.size() == 1 and signs[0].modulate.a == 1.0, "Schild bis zum Ende der Lesezeit voll deckend")
	s.hud.tick_gains(0.5, 0.3)
	ok(signs.is_empty(), "Danach weg")
	s._on_event("fleiss", {"player": 0, "good": 4})
	s._flush_gains()
	ok(signs.size() == 1 and int(signs[0].counts[4]) == 0 and signs[0].sections.has("Fleiß") and int(signs[0].sections["Fleiß"].counts[4]) == 1,
		"Rohstoff aus Fleiß steht in eigener Zeile „Fleiß“")
	ok(s.hud.gains.dismiss(), "Von Hand wegnehmen")
	s.bot_delay = 0.0
	# Pause öffnen und schließen.
	_press(&"start")
	ok(s.is_paused(), "Pause offen")
	s.close_pause()
	ok(not s.is_paused(), "Pause zu")
	s.queue_free()
	await get_tree().process_frame
	print("Archipel-Bildschirm: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
