extends Node
## Testlauf des Archipel-Bildschirms ohne Fenster: eine ganze Partie nur mit Computern, danach eine
## kurze Partie mit einem Menschen an der Tastatur (würfeln, Sturm setzen, Zug beenden).
##   godot --headless --audio-driver Dummy --path . res://tests/archipel_screen_test.tscn

const AScreen = preload("res://scripts/archipel/a_screen.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")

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
		for it in s._main_actions() + s.builder.ship_items():
			if it.id == id:
				return it
		return {}
	# Reich: was einen Platz hat, geht; sonst steht ein Grund da, der nicht „zu teuer“ heißt.
	g.builds_left = 3
	pl.stock.fill(12)
	s.show_main()
	for it in s.builder.items() + s.builder.ship_items():
		ok(bool(it.enabled) == (str(it.reason) == ""), "%s: Grund genau dann, wenn es nicht geht (%s)" % [it.id, it.reason])
		ok(it.reason != "zu teuer", "%s: mit vollem Lager nie zu teuer" % it.id)
		ok(it.picture != null, "%s hat ein Bild" % it.id)
		if it.id != "ships" and it.id != "monument" and it.id != "assign":
			ok(bool(it.enabled) == not s.builder.targets(it.id).is_empty(), "%s: machbar wie im Regelkern" % it.id)
	ok(at.call("road").cost == g.cost_of("road") and at.call("work").cost == g.cost_of("workshop") and at.call("cross").cost == g.cost_of("village"), "Kosten wie im Regelkern")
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
	# Ein freies Schiff lässt sich auch ohne Bauaktion einsetzen: „Schiffe“ bleibt offen und zählt sie.
	pl.ships_free = 2
	pl.routes = {1: {"home_v": 0, "far_v": 1, "ships": 1}}
	ok(at.call("ships").enabled and at.call("ships").badge == "2" and at.call("assign").enabled, "Schiffe: zwei frei, einsetzen geht")
	ok(at.call("cross").reason == "keine Bauaktion", "Überfahrt ohne Bauaktion")
	pl.ships_free = 0
	ok(not at.call("ships").enabled and at.call("ships").badge == "", "Schiffe: nichts frei, nichts zu tun")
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
		ok(_storm_reach(view, s._pick_ids, s._sel) == s._pick_ids.size(), "Seed %d: jedes Feld ist per Steuerkreuz erreichbar" % sd)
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


## Zahl der Ziele, die man ab start nur mit den vier Richtungen erreicht.
func _storm_reach(view, ids: Array, start: int) -> int:
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var next: int = view.step_selection("hex", ids, at, dir)
			if not seen.has(next):
				seen[next] = true
				todo.append(next)
	return seen.size()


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


func _run() -> void:
	await _dice_free()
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
	s._over_index = 1
	s._over_choose()
	ok(done[0], "Zur Lobby meldet finished")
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
						if bool(it.enabled if it.has("enabled") else true) and not ["craft", "trade", "end"].has(str(it.id)):
							id = str(it.id)
							break
					s.bar.select(id)
					ok(s.bar.current() == id, "Kachel %s steht in der Leiste" % id)
					if id == "end":
						turns += 1
					_press(&"accept")
				"list":
					_press(&"accept")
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
	# Werkbank: Knopf in der Leiste, zwei Drücke bis zur ersten Ware, Rückgängig, Monument-Knopf, Halten, Maus.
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
		# Fürs Monument: ein Druck stellt alles Sinnvolle her.
		var plan: int = g.monument_craft_plan(me).size()
		ok(plan >= 1 and wb.monument_count() == plan, "Vorschlag fürs Monument vorhanden")
		_press(&"x")
		for i in 40:
			await get_tree().create_timer(0.1).timeout
			if wb._queue.is_empty() and wb._anims.is_empty():
				break
		ok(wb.undo.size() == plan, "ein Druck stellt den ganzen Vorschlag her (%d von %d)" % [wb.undo.size(), plan])
		var cost: Array = g.monument_cost(me)
		var helps := true
		for rec in wb.undo:
			helps = helps and cost[AGame.RAW + int(rec.ware)] > 0
		ok(helps, "der Vorschlag stellt nur her, was die nächste Stufe braucht")
		while not wb.undo.is_empty():
			_press(&"y")
		ok(g.players[me].stock == [6, 6, 6, 6, 6, 0, 0, 0, 0, 0], "alles einzeln wieder rückgängig")
		# Ware und Werkstatt wählen; Unmögliches nennt den Grund.
		var f0: int = wb.focus
		_press(&"right")
		ok(wb.focus == (f0 + 1) % AGame.RAW, "Rechts wechselt die Ware")
		_press(&"down")
		ok(wb.pin == 0, "Runter wählt eine Werkstatt fest")
		_press(&"up")
		ok(wb.pin == -1, "Hoch: wieder die beste Werkstatt")
		g.players[me].stock[wb.focus] = 1
		ok(wb.block(wb.focus) == "raw" and wb.block_text(wb.focus) != "" and wb.info_text() != "", "zu wenig Rohstoff: gedimmt mit Grund")
		var before: Array = g.players[me].stock.duplicate()
		_press(&"accept")
		ok(g.players[me].stock == before, "Unmögliches ändert nichts")
		g.players[me].stock[wb.focus] = 6
		# Halten wiederholt.
		InputRouter.pressed.emit(InputRouter.KEYBOARD, &"accept")
		await get_tree().create_timer(1.3).timeout
		InputRouter.released.emit(InputRouter.KEYBOARD, &"accept")
		ok(wb.undo.size() >= 2, "Halten stellt mehrere her (%d)" % wb.undo.size())
		var held: int = wb.undo.size()
		await get_tree().create_timer(0.5).timeout
		ok(wb.undo.size() == held, "nach dem Loslassen ist Schluss")
		# Maus: Kachel, Knopf und Werkstatt-Zeile liefern ihren Befehl.
		var o: Vector2 = wb.global_position + (wb.size - Vector2(1280, 720)) * 0.5
		ok(wb.hover(o + Vector2(wb.TILE_X + 3 * wb.TILE_STEP + 40, wb.TILE_Y + 60)) == &"accept" and wb.focus == 3, "Zeiger auf Kachel wählt die Ware")
		ok(wb.hover(o + Vector2(wb.BUTTONS[1][1] + 20, wb.BUTTON_Y + 20)) == &"x", "Zeiger auf Monument-Knopf")
		ok(wb.hover(o + Vector2(wb.BUTTONS[2][1] + 20, wb.BUTTON_Y + 20)) == &"y", "Zeiger auf Rückgängig")
		ok(wb.hover(o + Vector2(wb.BUTTONS[3][1] + 20, wb.BUTTON_Y + 20)) == &"back", "Zeiger auf Fertig")
		ok(wb.hover(o + wb._shop_rect(0).get_center()) == &"wb_shop", "Zeiger auf Werkstatt-Zeile")
		g._reset_workshops(me)  # das Halten oben hat je nach Brett schon Werkstatt 0 aufgebraucht
		_press(&"wb_shop")
		ok(wb.pin == 0, "Klick auf Werkstatt-Zeile wählt sie fest")
		# Eine fertige Werkstatt lässt sich nicht fest wählen, solange andere noch Kraft haben: Sonst lehnte die
		# Werkbank jede Ware mit „Kraft verbraucht“ ab (Klick, Hoch/Runter und Einstieg über die Karte).
		ok(wb._shops.size() >= 2, "mehrere Werkstätten für die Auswahl (%d)" % wb._shops.size())
		var w0: Dictionary = wb._shops[0]
		g.slots[w0.hex][w0.slot]["used"] = int(w0.cap)
		g.players[me].stock[wb.focus] = 6
		wb.pin = -1
		wb.hover(o + wb._shop_rect(0).get_center())
		_press(&"wb_shop")
		ok(wb.pin == -1 and wb.block(wb.focus) == "", "Klick auf fertige Werkstatt: die beste freie bleibt gewählt")
		_press(&"down")
		ok(wb.pin == 1, "Runter überspringt die fertige Werkstatt")
		_press(&"up")
		ok(wb.pin == -1, "Hoch überspringt die fertige Werkstatt")
		_press(&"back")
		s.open_workbench({"hex": w0.hex, "slot": w0.slot})
		ok(wb.pin == -1 and wb.block(wb.focus) == "", "Einstieg über eine fertige Werkstatt: Herstellen geht trotzdem")
		# Kraft ganz verbrauchen: danach geht nichts mehr, „Fertig“ schließt.
		for i in 20:
			for r in AGame.RAW:
				g.players[me].stock[r] = 6
				wb.focus = r
				_press(&"accept")
		ok(g.crafts_free(me) == 0 and wb.block(0) == "done", "alle Kraft verbraucht (frei %d, Grund %s, Lager %s)" % [g.crafts_free(me), wb.block(0), str(g.players[me].stock)])
		_press(&"back")
		ok(s.mode == "main" and not wb.is_open() and not s.is_paused(), "Zurück schließt die Werkbank (keine Pause)")
		for i in rects.size():
			ok(s.bar.tile_rect(i) == rects[i], "Kachel %d steht noch am selben Platz" % i)
		ok(s.bar.current() == "craft" and s.bar.item().badge == "", "zurück auf der Werkbank-Kachel, keine Marke mehr ohne freie Kraft")
		# Einstieg über die Karte: Werkstatt anwählen öffnet die Werkbank mit ihr.
		g._reset_workshops(me)
		s.show_main()
		var at: Vector2 = s._world_px(s.extras.slot_pos(first.hex, first.slot) + Vector3(0, 0.2, 0))
		s._on_pointer(at)
		ok(not s._map_shop.is_empty(), "Zeiger auf eigener Werkstatt erkannt")
		_press(&"accept")
		ok(s.mode == "craft" and wb.pin >= 0 and int(wb._shops[wb.pin].hex) == int(first.hex), "Werkstatt auf der Karte öffnet die Werkbank mit ihr")
		_press(&"back")
		# Speichern mitten im Zug behält den Verbrauch.
		g.players[me].stock[0] = 6
		var rec: Dictionary = g.craft(me, first.hex, first.slot, 0)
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
		# Händler da: steht vorn, ist gewählt, und das Fenster bleibt für den zweiten Tausch offen.
		s.game.merchant_left = 2
		s.game.players[me].stock[0] = 5
		s.show_main()
		s._refresh()
		ok(s.merchant.player == me and s.merchant._stall != null, "Händler liegt beim Spieler am Zug")
		ok(Array(s.merchant._path).all(func(q): return s.extras.lanes.land_dist(q) >= 1.3), "Sein Weg führt nur übers Wasser")
		ok(s.bar.items.any(func(it): return it.id == "trade" and it.badge == "2:1 ×2"), "Abzeichen an der Kachel „Handeln“")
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
		# Ereignisband: bleibt, solange es stimmt, und geht beim Tausch oder Zugwechsel sofort.
		s.game.merchant_left = 2
		s._on_event("merchant", {"player": me, "trades": 2})
		s._refresh()
		ok(s.hud._trader != null, "Band des Händlers steht")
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
		s2.queue_free()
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
	# Pause öffnen und schließen.
	_press(&"start")
	ok(s.is_paused(), "Pause offen")
	s.close_pause()
	ok(not s.is_paused(), "Pause zu")
	s.queue_free()
	await get_tree().process_frame
	print("Archipel-Bildschirm: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
