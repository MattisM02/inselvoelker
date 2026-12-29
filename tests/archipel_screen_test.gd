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
const UITheme = preload("res://scripts/ui/ui_theme.gd")

var _checks := 0
var _fails := 0


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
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


## Werkstatt: Heimatfeld mit den fünf Plätzen, nur fehlende wählbar. Ausbau: eigenes Feld auf der Karte wählen,
## volle Felder nennen den Grund. Jedes Feld ist per Steuerkreuz erreichbar.
func _test_field_pick(s) -> void:
	var g: AGame = s.game
	var me: int = g.current
	var stock: Array = g.players[me].stock.duplicate()
	var builds: int = g.builds_left
	var hf := g.home_field(me)
	var slots: Array = g.slots[hf].duplicate(true)
	var levels := {}
	for f in g.fields_of(me):
		levels[f] = g.field_level(f)
	g.builds_left = 3
	g.players[me].stock.fill(12)
	for i in AGame.RAW:
		g.slots[hf][i] = null
	g.slots[hf][1] = g._workshop_entry(me, 1)
	s._refresh()
	s.show_main()
	s.builder.choose({"id": "work"})
	ok(s.mode == "slot" and s._slot_hex == hf and s._field_hex == hf, "Werkstatt: Ansicht des Heimatfelds (Modus %s)" % s.mode)
	ok(s._slot_ids == [0, 2, 3, 4], "nur die fehlenden Werkstätten sind wählbar: %s" % str(s._slot_ids))
	ok(s.hud._info.text == s.builder.work_text(0), "Infozeile nennt die Werkstatt: " + s.hud._info.text)
	_press(&"right")
	ok(s._slot_ids[s._slot_i] == 2 and s.hud._info.text == s.builder.work_text(2), "Rechts wählt die nächste Werkstatt")
	_press(&"back")
	ok(s.mode == "main" and s.bar.visible, "Zurück zur Leiste")
	s.builder.choose({"id": "work"})
	_press(&"right")
	_press(&"accept")
	ok(g.has_workshop(me, 2) and g.slots[hf][2].kind == "work", "Werkstatt gebaut")
	ok(s.mode == "main" and s.bar.visible and g.builds_left == 2, "Nach dem Bau steht die Leiste wieder da (Modus %s)" % s.mode)
	# Ausbau: Felder auf Stufe 3 sind gesperrt und nennen den Grund.
	var fields := g.fields_of(me)
	for f in fields:
		g.slots[f][AGame.CENTER_SLOT].level = 1
	g.slots[fields[0]][AGame.CENTER_SLOT].level = 3
	g.players[me].stock.fill(12)
	s.show_main()
	s.builder.choose({"id": "upgrade"})
	ok(s.mode == "pick" and s._pick_ids.has(fields[0]) and bool(s._pick_info[fields[0]].blocked), "Ausbau: Feld auf Stufe 3 erscheint gesperrt")
	ok(fields.all(func(f): return s._pick_ids.has(f)) and s._pick_ids.size() == fields.size(), "Ausbau: genau die eigenen Felder")
	s._sel = fields[0]
	s._pick_note()
	ok(s.hud._info.text == s._pick_info[fields[0]].text and s.hud._info.text != "", "Der Grund steht in der Infozeile")
	_press(&"accept")
	ok(s.mode == "pick" and g.field_level(fields[0]) == 3, "Gesperrtes Feld lässt sich nicht ausbauen")
	var found := false
	for i in 40:
		if s._sel == fields[1]:
			found = true
			break
		_press(&"x")
	ok(found, "Jedes eigene Feld mit X erreicht")
	s._pick_note()
	ok(s.hud._info.text.contains(str(g.field_yield(me, fields[1], 2))), "Infozeile nennt den neuen Ertrag: " + s.hud._info.text)
	_press(&"accept")
	ok(g.field_level(fields[1]) == 2 and s.mode == "main", "Feld auf Stufe 2 ausgebaut (Modus %s)" % s.mode)
	for f in levels:
		g.slots[f][AGame.CENTER_SLOT].level = levels[f]
	g.slots[hf] = slots
	g.players[me].stock = stock
	g.builds_left = builds
	s._refresh()
	s.show_main()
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
	var keep := [pl.stock.duplicate(), g.builds_left, pl.routes.duplicate(true)]
	var at := func(id: String) -> Dictionary:
		for it in s._main_actions():
			if it.id == id:
				return it
		return {}
	# Reich: was einen Platz hat, geht; sonst steht ein Grund da.
	g.builds_left = 3
	pl.stock.fill(12)
	s.show_main()
	for it in s.builder.items():
		ok(bool(it.enabled) == (str(it.reason) == ""), "%s: Grund genau dann, wenn es nicht geht (%s)" % [it.id, it.reason])
		ok(it.picture != null, "%s hat ein Bild" % it.id)
		if it.id != "monument":
			ok(bool(it.enabled) == not s.builder.targets(it.id).is_empty(), "%s: machbar wie im Regelkern" % it.id)
	ok(at.call("road").cost == g.cost_of("road") and at.call("work").cost == g.workshop_cost(me) and at.call("sealane").cost == g.sealane_cost(me), "Kosten wie im Regelkern")
	ok(at.call("monument").cost == g.monument_cost(me) and at.call("monument").stages == 3, "Monument: Kosten der nächsten Stufe, drei Stufen")
	var up: Dictionary = s.builder._upgrade_target()
	if not up.is_empty():
		ok(at.call("upgrade").cost == g.upgrade_cost(me, up.hex, up.slot) and s.builder.picture_key("upgrade") == "%s_%d_%d" % [up.kind, up.ware, up.level + 1], "Ausbauen zeigt Bild und Kosten der nächsten Stufe")
	# Wahl bleibt nach „Zurück“ auf derselben Kachel.
	s.bar.select("work")
	if at.call("work").enabled:
		_press(&"accept")
		ok(s.mode == "slot" and not s.bar.visible, "Werkstatt: Plätze auf dem Heimatfeld")
		_press(&"back")
		ok(s.mode == "main" and s.bar.current() == "work", "Zurück zur selben Kachel (%s)" % s.bar.current())
	# Arm: alles mit Platz ist zu teuer, gesperrte Kachel tut nichts.
	pl.stock.fill(0)
	s.show_main()
	ok(at.call("road").reason in ["", "kein Wegstück frei"], "Weg ohne Rohstoffe: %s" % at.call("road").reason)
	# Fehlen nur Rohstoffe, steht kein Text da; dann muss die Kachel die fehlenden rot zeigen.
	for it in s.builder.items():
		if not it.enabled and str(it.reason) == "":
			ok(s.bar.PictureTile.cost_marks(it).any(func(m): return int(m.missing) > 0), "%s: ohne Grund, aber fehlende Rohstoffe rot" % it.id)
	s.bar.select("road")
	_press(&"accept")
	ok(s.mode == "main" and s.bar.current() == "road", "Gesperrte Kachel ändert nichts")
	# Keine Bauaktion mehr.
	g.builds_left = 0
	pl.stock.fill(12)
	for id in ["work", "upgrade", "road", "village", "harbor", "sealane", "post", "monument"]:
		ok(not at.call(id).enabled and at.call(id).reason == "keine Bauaktion", "%s ohne Bauaktion: %s" % [id, at.call(id).reason])
	# Seeweg: wie ein Weg, Ziel auf der Karte wählen; ohne Hafen nennt die Kachel den Grund.
	g.builds_left = 3
	var sail: bool = not g.harbors_of(me).is_empty()
	ok(sail or at.call("sealane").reason == "erst Hafen bauen", "Seeweg ohne Hafen: %s" % at.call("sealane").reason)
	ok(at.call("sealane").get("badge", "") == "", "Seeweg: keine Marke, es gibt keine freien Schiffe mehr")
	ok(not s._main_actions().any(func(it): return it.id == "ships"), "kein Schiffsmenü in der Leiste")
	if not sail:
		var coast: Array = g.villages_of(me).filter(func(v): return g.board.vertices[v].coastal)
		if not coast.is_empty():
			g.harbor[coast[0]] = true
			g._reveal(me, coast[0], true)
			s._refresh()
	s.show_main()
	if at.call("sealane").enabled:
		s.bar.select("sealane")
		_press(&"accept")
		# Erster Seeweg mit mehreren erreichbaren Inseln: erst die Insel (Feld), dann die Küste.
		var island_first: bool = not s.builder.sea_island_hexes().is_empty()
		ok(s.mode == "pick" and not s.bar.visible and s._pick_kind == ("hex" if island_first else "vertex"), "Seeweg: Ziel auf der Karte wählen (Modus %s)" % s.mode)
		var want: Dictionary = g.sealane_targets(me)
		if not island_first:
			ok(s._pick_ids.size() == want.size() and s._pick_ids.all(func(v): return want.has(v)), "Seeweg: genau die Ziele des Regelkerns")
		ok(s.mode != "sea", "keine Seekarte")
		_press(&"back")
		ok(s.mode == "main" and s.bar.current() == "sealane", "Zurück zur selben Kachel (%s, %s)" % [s.mode, s.bar.current()])
		# Bauen: ein Druck, am Ziel stehen Dorf und Hafen, die Insel ist verbunden.
		var routes: int = pl.routes.size()
		_press(&"accept")
		if island_first:
			_press(&"accept")  # Insel gewählt: weiter zur Küste (oder gleich gebaut, wenn dort nur eine möglich ist)
		var to: int = s._sel
		if s.mode != "pick":
			to = -1
			for v in want:
				if g.village[v] == me:
					to = int(v)
		if s.mode == "pick":
			_press(&"accept")
		ok(pl.routes.size() == routes + 1 and g.village[to] == me and g.harbor[to], "Seeweg gebaut: Dorf mit Hafen am Ziel")
		ok(s.mode == "main" and s.bar.current() == "sealane", "nach dem Bau zurück auf der Kachel (Modus %s)" % s.mode)
		g.village[to] = -1
		g.harbor[to] = false
		for hi in g.board.land_hexes_of_vertex(to):
			if g.field_owner(hi) == me:
				g.slots[hi][AGame.CENTER_SLOT] = null
	if not sail:
		for v in g.villages_of(me):
			g.harbor[v] = false
	pl.stock = keep[0]
	g.builds_left = keep[1]
	pl.routes = keep[2]
	s._refresh()
	# Kacheln liegen in der Leiste und überlappen nicht; Links/Rechts erreicht jede und läuft um; die Maus trifft jede.
	s._bar_last = ""
	s.show_main()
	var n: int = s.bar.items.size()
	ok(n == 11, "Elf Kacheln (%d)" % n)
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
		s._on_pointer(s.bar.screen_rect(s.bar.tile_rect(i)).get_center())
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
		var there: Array = g.board.islands[g.board.hexes[s._sel].island].hexes.filter(func(hi): return s._pick_ids.has(hi) and hi != s._sel and hi != g.storm_hex)
		ok(not s._pick_ids.has(g.home_field(1)) and not s._pick_ids.has(g.home_field(0)), "Heimatfelder sind keine Sturmziele")
		var other: int = there[0]
		s._on_pointer(s._world_px(view._hex_ring_pos(other)))
		ok(s._sel == other, "Maus wählt das Feld unter dem Zeiger")
		_press(&"accept")
		ok(g.storm_hex == other and s.mode != "pick", "Sturm liegt auf dem gewählten Feld")
		ok(is_equal_approx(view.zoom(), before[0]) and view.pan().is_equal_approx(before[1]), "Kamera kehrt zur Ansicht des Spielers zurück")
		ok(s._pick_islands.is_empty(), "danach zoomen die Schultertasten wieder")
		s.queue_free()
		await get_tree().process_frame


## Erster Seeweg: erst die Insel wählen, dann die Küste. Ab dem zweiten Seeweg, bei nur einer erreichbaren Insel
## und beim Computer gibt es keine Inselabfrage.
func _test_sea_island() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel"}, 5)
	# Schiff, Händler, Stand, Kielwasser, Schilder und Zahlenplättchen zeichnet der Start einmal vor, danach räumt sich das selbst weg.
	var warm = s.view.get_node_or_null("Warmup")
	ok(warm != null and warm.get_child_count() == 6, "Vorwärmen läuft beim Start")
	var signs: Array = warm.find_children("*", "SpriteBase3D", true, false) + warm.find_children("*", "Label3D", true, false)
	signs = signs.filter(func(l): return l.no_depth_test)
	ok(signs.size() == 4 and signs.all(func(l): return l.modulate.a == 0.0), "Vorgewärmte Schilder sind unsichtbar (%d)" % signs.size())
	for _i in 8:
		await get_tree().process_frame
	ok(not is_instance_valid(warm), "Vorwärmen räumt sich nach wenigen Bildern weg")
	await get_tree().process_frame
	var g: AGame = s.game
	var me: int = g.current
	var pl: Dictionary = g.players[me]
	var keep := [pl.stock.duplicate(), g.builds_left, pl.routes.duplicate(true), g.harbor.duplicate()]
	g.phase = AGame.Phase.MAIN
	g.builds_left = 3
	pl.stock.fill(12)
	pl.routes = {}
	var coast: Array = g.villages_of(me).filter(func(v): return g.board.vertices[v].coastal)
	if coast.is_empty():
		ok(false, "Inselwahl: Testpartie ohne Küstendorf")
		s.queue_free()
		return
	g.harbor[coast[0]] = true
	g._reveal(me, coast[0], true)
	s._refresh()
	s.show_main()
	var spots: Array = s.builder.targets("sealane")
	var islands := {}
	for vi in spots:
		islands[int(g.board.vertex_island[int(vi)])] = vi
	var isles: Dictionary = s.builder.sea_island_hexes()
	if islands.size() < 2:
		ok(isles.is_empty() and not spots.is_empty(), "Inselwahl: nur eine Insel erreichbar, keine Abfrage")
		s.bar.select("sealane")
		_press(&"accept")
		ok(s.mode == "pick" and s._pick_kind == "vertex", "Inselwahl: gleich die Küste (Modus %s)" % s.mode)
		_press(&"back")
	else:
		ok(isles.size() == islands.size() and isles.values().all(func(i): return islands.has(int(i))), "Inselwahl: ein Feld je erreichbare Insel")
		s.bar.select("sealane")
		_press(&"accept")
		ok(s.mode == "pick" and s._pick_kind == "hex" and s._pick_ids.size() == isles.size(), "Inselwahl: beim ersten Seeweg erscheinen die Inseln (%s, %d)" % [s._pick_kind, s._pick_ids.size()])
		ok(s._pick_ids.all(func(h): return isles.has(int(h))), "Inselwahl: genau die Inseln mit möglicher Küste")
		_press(&"back")
		ok(s.mode == "main" and s.bar.current() == "sealane", "Inselwahl: Zurück zur Leiste")
		_press(&"accept")
		var chosen: int = int(s._sel)
		var island: int = int(isles[chosen])
		var coasts: Array = spots.filter(func(vi): return int(g.board.vertex_island[int(vi)]) == island)
		_press(&"accept")
		if coasts.size() == 1:
			ok(s.mode == "main" and pl.routes.has(island), "Inselwahl: eine Küste auf der Insel, gleich angefahren")
		else:
			ok(s.mode == "pick" and s._pick_kind == "vertex" and s._pick_ids.size() == coasts.size() and s._pick_ids.all(func(v): return coasts.has(int(v))), "Inselwahl: danach nur die Küsten der gewählten Insel")
			_press(&"back")
			ok(s.mode == "pick" and s._pick_kind == "hex", "Inselwahl: Zurück von der Küste führt zur Inselwahl")
			island = int(isles[int(s._sel)])
			_press(&"accept")
			if s.mode == "pick":
				_press(&"accept")
			ok(pl.routes.has(island), "Inselwahl: gewählte Insel ist jetzt das Ziel des Seewegs")
		# Zweiter Seeweg: keine Inselabfrage mehr.
		ok(s.builder.sea_island_hexes().is_empty(), "Inselwahl: nur der erste Seeweg fragt")
	# Computer-Gegner bauen ohne Bildschirm: die Inselwahl hängt nur an der Oberfläche, nicht am Regelkern.
	ok(g.sealane_targets(me).size() >= 0 and not g.has_method("sea_island_hexes"), "Inselwahl: Regelkern unberührt, Computer wählt selbst")
	# Aufräumen.
	for i in g.village.size():
		if g.village[i] == me and pl.routes.values().any(func(r): return int(r.far_v) == i):
			g.village[i] = -1
			for hi in g.board.land_hexes_of_vertex(i):
				if g.field_owner(hi) == me:
					g.slots[hi][AGame.CENTER_SLOT] = null
	pl.stock = keep[0]
	g.builds_left = keep[1]
	pl.routes = keep[2]
	g.harbor = keep[3]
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


## Ohne Nebenfäden (Browser) sucht die Flotte ihre Wege in Stücken über mehrere Bilder: dieselben Linien.
func _test_fleet_sliced() -> void:
	const Fleet = preload("res://scripts/archipel/a_fleet.gd")
	var g := AGame.new()
	g.setup(AGame.load_config(), ["handelsliga", "bergvolk", "waldlaeufer"], 11)
	var shore := func(island: int) -> Array: return range(g.board.vertices.size()).filter(func(v):
		return g.board.vertices[v].coastal and g.board.vertices[v].hexes.any(func(h):
			return g.board.hexes[h].land and int(g.board.hexes[h].island) == island))
	var fleets: Array = []
	for i in 2:
		var f := Fleet.new()
		f.threaded = false if i == 0 else true
		f.sliced = true
		f.setup(g, [Color.RED, Color.GREEN, Color.BLUE])
		add_child(f)
		f.sync()
		fleets.append(f)
	var home: int = g.players[0].home
	var far: int = g.players[1].home
	var ends := [shore.call(home)[0], shore.call(far)[0]]
	for v in ends:
		g.harbor[v] = true
		g.village[v] = 0
	g.players[0].routes[far] = {"home_v": ends[0], "far_v": ends[1]}
	for f in fleets:
		f.sync()
	ok(fleets[1]._slicing and fleets[1].drawn.is_empty(), "Flotte: Suche ist nach dem ersten Bild noch unterwegs")
	var frames := 0
	while fleets[1]._slicing and frames < 600:
		await get_tree().process_frame
		fleets[1].advance(0.0)
		frames += 1
	ok(not fleets[1]._slicing and frames > 0, "Flotte: Suche in Stücken wird fertig (%d Bilder)" % frames)
	ok(fleets[0].drawn.size() == 1 and str(fleets[0].drawn) == str(fleets[1].drawn), "Flotte: gleiche Linie wie am Stück")
	for f in fleets:
		f.queue_free()


## Rohstoffstreifen: Die Leiste setzt bei jedem Abgleich alle acht; gezeichnet wird nur, was sich geändert hat.
func _test_strip_redraw() -> void:
	var strip = preload("res://scripts/ui/res_strip.gd").new()
	add_child(strip)
	var draws := [0]
	strip.draw.connect(func(): draws[0] += 1)
	strip.set_counts([1, 0, 2, 0, 0])
	for k in 2:
		await get_tree().process_frame
	ok(draws[0] > 0, "Streifen: erster Bestand wird gezeichnet")
	draws[0] = 0
	for k in 3:
		strip.set_counts([1, 0, 2, 0, 0])
		await get_tree().process_frame
	ok(draws[0] == 0, "Streifen: gleicher Bestand zeichnet nichts neu (%d)" % draws[0])
	strip.set_counts([0, 0, 2, 0, 0])
	strip._process(10.0)
	strip.set_process(false)
	for k in 2:
		await get_tree().process_frame
	ok(draws[0] > 0, "Streifen: gesunkene Zahl wird gezeichnet")
	draws[0] = 0
	strip.marks = [1, 0, 0, 0, 0]
	for k in 2:
		await get_tree().process_frame
	ok(draws[0] > 0, "Streifen: neue Zeichen werden gezeichnet")
	strip.queue_free()


## Zugbeginn: kein sichtbares fremdes Feld schaut halb unter den Spielertafeln hervor oder stößt an ihre Unterkante,
## die Heimatinsel liegt ganz frei (nicht unter den Würfeln). Schultertasten suchen den Ruhepunkt neu.
func _test_clear_focus() -> void:
	var found := 0
	for players in [2, 3, 4]:
		var s = AScreen.new()
		s.bot_delay = 0.0
		add_child(s)
		s.start(_seats(1).slice(0, players), {"mode": "archipel"}, 7)
		s.set_process(false)
		await get_tree().process_frame
		await get_tree().process_frame
		ok(s.panels_rect().size != Vector2.ZERO, "Spielertafeln stehen (%d Spieler)" % players)
		for p in players:
			var goal: Dictionary = s.view.goal_for(s.clear_focus(p, s.home_center(p)), s.TURN_ZOOM)
			var half: Array = s.panel_straddles(p, goal)
			ok(half.is_empty(), "%d Spieler, Platz %d: kein Feld halb unter den Tafeln %s" % [players, p, half])
			ok(s.focus_trouble(p, goal) < 1.0, "%d Spieler, Platz %d: Heimatinsel ganz frei" % [players, p])
		# Der je Spieler gemerkte Ruhepunkt gleicht der frischen Suche, auch nach allem, was ihn verschiebt.
		var shifts: Array[Callable] = [func(): pass, func(): pass, func(): s.view._yaw += 0.7,
			func(): s.view.fit_margins = [s.view.fit_margins[0] + 60.0] + Array(s.view.fit_margins).slice(1),
			func(): for hi in s.game.board.hexes.size() / 2: s.game.visible[hi] = true,
			func(): s.view._fit.position += Vector3(0.0, 1.5, 0.5), func(): s.view._free_off += Vector3(0.6, 0.0, 0.0),
			func(): s.view._dice_center_px += Vector2(-90.0, 60.0), func(): s.view._yaw -= 0.7]
		var keep := [s.view._yaw, s.view.fit_margins, s.game.visible.duplicate(), s.view._fit.duplicate(), s.view._free_off,
			s.view._dice_center_px]
		for k in shifts.size():
			shifts[k].call()
			for p in players:
				var held: bool = k == 1 and s._rest_known[p][0] == [s.home_center(p), s.game.board, int(s.game.players[p].home),
					s.panels_rect(), s.view.goal_key(), s._foreign_fields(p)]
				ok(s._turn_rest(p, s.home_center(p)) == s.clear_focus(p, s.home_center(p)), "Ruhepunkt %d nach Änderung %d" % [p, k])
				ok(held or k != 1, "Ohne Änderung bleibt der Ruhepunkt gemerkt")
		s.view._yaw = keep[0]
		s.view.fit_margins = keep[1]
		s.game.visible = keep[2]
		s.view._fit = keep[3]
		s.view._free_off = keep[4]
		s.view._dice_center_px = keep[5]
		# Die Abkürzung über die Feldmitte (clear_of_edge) übersieht kein Feld: wie Ecke für Ecke nachgesehen.
		for hi in s.game.board.hexes.size():
			s.game.visible[hi] = true
		var panels: Rect2 = s.panels_rect().grow(s.TOUCH_GAP)
		var screen := Rect2(Vector2.ZERO, s.view.view_size())
		for k in 12:
			var goal: Dictionary = s.view.goal_for(s.home_center(0) + Vector3(k % 5 - 2, 0.0, k % 3 - 1), 0.4 + 0.05 * k)
			var want: Array = []
			for hi in s._foreign_fields(0):
				var pts: PackedVector2Array = s._hex_on_screen(hi, goal)
				var inside := Array(pts).filter(func(q): return panels.has_point(q)).size()
				if inside > 0 and inside < 6 and Array(pts).any(func(q): return screen.has_point(q)):
					want.append(hi)
			found += want.size()
			ok(s.panel_straddles(0, goal) == want, "%d Spieler, Lage %d: halb verdeckte Felder %s" % [players, k, want])
		s._turn_home = s.home_center(s.game.current)
		s._turn_focus = s.clear_focus(s.game.current, s._turn_home)
		s.view.glide_to(s._turn_focus, s.TURN_ZOOM, 0.0)
		s.view.zoom_by(-s.BoardView.ZOOM_STEP)
		s._reclear_focus()
		ok(s.view.home_focus == s.clear_focus(s.game.current, s._turn_home, s.view.zoom()), "Schultertaste: Ruhepunkt für die neue Zoomstufe")
		s.queue_free()
		await get_tree().process_frame
	ok(found > 0, "In den geprüften Lagen gibt es halb verdeckte Felder (%d)" % found)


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
	ok([s.hud.base._overlay_title.text, s.hud.base._overlay_text.text, s.hud.base._overlay_text.visible] == [s.player_name(0), "ist am Zug", true], "Abdeckbild nennt den Spieler: " + s.hud.base._overlay_title.text)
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
			s.bar.select("work")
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
			s.bar.select("work")
			for b in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
				_pad(PAD, kind, b)
				ok(s.is_paused(), "%s: einzige Mitteltaste bleibt Pause" % kind)
				s.close_pause()
			_pad(PAD, kind, JOY_BUTTON_LEFT_STICK)
			ok(ex.is_open(), "%s: Stickdruck erklärt" % kind)
			_pad(PAD, kind, JOY_BUTTON_LEFT_STICK)
			ok(not ex.is_open(), "%s: Stickdruck schließt" % kind)
		# Wer nicht am Zug ist, bekommt mit beiden Tasten die Pause.
		s.bar.select("work")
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
		# Tastatur: I erklärt, Esc schließt erst die Erklärung (Zurück) und öffnet dann die Pause, Tab bleibt Pause,
		# F1 bleibt die Anleitung.
		s.seats[0].device = InputRouter.KEYBOARD
		s.mode = "main"
		s.show_main()
		s.bar.select("harbor")
		_key(KEY_I)
		ok(ex.is_open() and s.mode == "main", "I erklärt")
		_key(KEY_ESCAPE)
		s._process(0.0)
		ok(not s.is_paused() and not ex.is_open(), "Esc schließt die Erklärung")
		_key(KEY_ESCAPE)
		s._process(0.0)
		ok(s.is_paused(), "Esc ohne Ziel: Pause")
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
		s.bar.select("work")
		_key(KEY_I)
		var costs := {"work": g.workshop_cost(0), "road": g.cost_of("road", 0), "village": g.cost_of("village", 0), "harbor": g.cost_of("harbor", 0),
			"sealane": g.sealane_cost(0), "post": g.cost_of("post", 0)}
		for id in s.builder.ORDER:
			s.bar.select(id)
			ok(hint.call() == 1.0, "%s: Eintrag „Erklärung“" % id)
			ok(ex.is_open() and ex.target.id == id and ex.content.title != "" and ex.content.text != "", "Karte zeigt %s" % id)
			var shown: Array = ex.content.rows.filter(func(r): return r.kind == "cost")
			if costs.has(id):
				ok(shown.size() == 1 and shown[0].cost == costs[id], "%s: Kosten aus den Regeln" % id)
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
		var own: Dictionary = g.buildings_of(0).filter(func(x): return x.kind == "prod")[0]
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
				ok(int(ex.content.level) == (int(g.slots[t.hex][t.slot].level) if t.id == "prod" else 0), "%s: Stufe (Werkstätten haben keine)" % t.key)
				ok(not ex.content.rows.any(func(r): return r.kind == "demolish"), "%s: kein Abreißen" % t.key)
			var px: Vector2 = s._world_px(t.at)
			if Rect2(Vector2.ZERO, ex.get_viewport_rect().size).has_point(px):
				ok(not ex.get_rect().has_point(px), "%s: verdeckt das Gebäude nicht" % t.key)
			ok(Rect2(Vector2.ZERO, ex.get_viewport_rect().size).encloses(ex.get_rect()), "%s: ganz im Bild" % t.key)
		ok(kinds.has_all(["village", "harbor", "post", "monument", "prod", "work"]), "Alle Arten auf der Karte: %s" % str(kinds.keys()))
		for t in ex.on_map():
			if t.has("slot") and t.hex == own.hex and t.slot == own.slot:
				var r: Array = ex.info(t).rows.filter(func(x): return x.kind == "cost")
				ok(r[0].cost == g.cost_of("upgrade3", 0), "Stufe II nennt die Kosten von Stufe III")
				g.slots[own.hex][own.slot].level = 3
				ok(ex.info(t).rows.filter(func(x): return x.kind == "cost").is_empty(), "Stufe III: kein Ausbau mehr")
		# Erschlossenes Feld: Ertrag je Stufe aus den Regeln. Waren und ihr Zweck: Quader am Steinmetz.
		var field_t: Dictionary = ex.on_map().filter(func(t): return t.has("slot") and t.hex == own.hex and t.slot == own.slot)[0]
		var cells: Array = ex.info(field_t).rows.filter(func(r): return r.kind == "levels")[0].cells
		ok(cells == range(1, 4).map(func(l): return "+%d" % g.field_yield(0, own.hex, l)), "Feld nennt den Ertrag jeder Stufe: %s" % str(cells))
		var uses := func(t: Dictionary) -> Array:
			return ex.info(t).rows.filter(func(r): return r.kind == "use").map(func(r): return r.good)
		ok(uses.call(ex._plan("work", 4)) == [AGame.ASHLAR], "Steinmetz nennt den Zweck der Quader")
		ok(uses.call(ex._plan("work", 0)).is_empty() and uses.call(ex._plan("upgrade", -1)).is_empty(), "Bretter und Rohstoffe ohne Sonderzweck")
		ok(not ex.info(ex._plan("work", 0)).rows.any(func(r): return r.kind == "levels"), "Werkstatt ohne Stufen")
		ok(ex.info(ex._plan("sealane", -1)).text == tr("Wie ein Weg übers Meer: Am Ziel entsteht ein Dorf mit Hafen. Was die Insel bringt, kommt sofort in dein Lager."), "Seeweg: Ertrag kommt sofort")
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
		g.slots[own.hex][own.slot].level = 1
		g.players[0].stock.fill(9)
		g.builds_left = 3
		s._do_action("upgrade")
		ok(s.mode == "pick", "Ausbau öffnet die Feldwahl")
		if s.mode == "pick":
			_key(KEY_I)
			ok(ex.is_open() and ex.target.id == "prod" and int(ex.target.res) == g.board.hex_res(s._sel), "Feldwahl: Ertrag dieses Felds")
			_key(KEY_I)
			_press(&"back")
		s._do_action("work")
		if s.mode == "slot":
			_key(KEY_I)
			ok(ex.is_open() and ex.target.id == "work" and int(ex.target.res) == int(s._slot_ids[s._slot_i]), "Heimatfeld: Karte der gewählten Werkstatt")
			_key(KEY_I)
			_press(&"back")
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


## Abreißen gibt es nicht mehr: Die Karte eines eigenen Gebäudes hat keinen Knopf, und X hält nichts.
func _test_demolish() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
	var g: AGame = s.game
	g.current = 0
	g.phase = AGame.Phase.MAIN
	g.builds_left = 3
	s._token += 1
	s.show_main()
	var ex = s.explain
	var before := JSON.stringify(g.to_dict())
	var seen := 0
	for t in ex.on_map().filter(func(x): return x.has("slot") and int(x.p) == 0):
		seen += 1
		t["mouse"] = true
		ex.close()
		ex.hovered = t
		ok(ex.toggle(InputRouter.KEYBOARD) and not ex.content.rows.any(func(r): return r.kind == "demolish"), "%s: Karte ohne Abreißen" % t.key)
		ok(not ex.press(InputRouter.KEYBOARD) and ex._button.has_area() == (t.id == "prod" and int(t.slot) == AGame.CENTER_SLOT), "%s: X hält nichts, nur Felder haben den Knopf „Ausbauen“" % t.key)
		ex.update(2.0)
		ex.release(InputRouter.KEYBOARD)
	ok(seen == 6, "fünf Felder und eine Werkstatt geprüft (%d)" % seen)
	ok(JSON.stringify(g.to_dict()) == before, "nichts wurde abgerissen")
	s.queue_free()
	await get_tree().process_frame


## Feldkarte (Mattis 24.12.2026): Info zu jedem Feld, Besitzrahmen auf dem Brett, Ausbauen aus der Karte.
func _test_field_info() -> void:
	const ResData = preload("res://scripts/core/res.gd")
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_seats(1), {"mode": "archipel", "test": true}, 5)
	var g: AGame = s.game
	g.current = 0
	g.phase = AGame.Phase.MAIN
	g.builds_left = 3
	g.players[0].stock.fill(9)
	s._token += 1
	s.show_main()
	s.extras.sync()
	var ex = s.explain
	# 1) Jedes sichtbare Feld hat eine Karte, die zu Besitzer und Werten passt.
	var kinds := {}
	for hi in g.board.hexes.size():
		if not g.visible.has(hi):
			continue
		var h: Dictionary = g.board.hexes[hi]
		var t: Dictionary = ex._field_target(hi)
		var c: Dictionary = ex.info(t)
		var who: int = s.extras.owner_of_field(hi)
		ok(c.title != "", "Feld %d: Karte hat einen Namen" % hi)
		ok(int(c.owner) == who, "Feld %d: Besitzer der Karte = Besitzer im Regelkern (%d, %d)" % [hi, int(c.owner), who])
		if g.field_owner(hi) >= 0:
			kinds["owned"] = true
			ok(t.id == "prod" and int(c.level) == g.field_level(hi), "Feld %d: Stufe der Karte" % hi)
			var levels: Array = c.rows.filter(func(r): return r.kind == "levels")
			ok(levels.size() == 1 and levels[0].cells == range(1, AGame.MAX_LEVEL + 1).map(func(l): return "+%d" % g.field_yield(g.field_owner(hi), hi, l)), "Feld %d: Ertrag je Stufe" % hi)
		elif not bool(h.land):
			kinds["sea"] = true
			ok(c.title == tr("Meer") and c.rows.is_empty() and who == -1, "Wasserfeld %d: nur „Meer“" % hi)
		elif str(h.terrain) == "market":
			kinds["market"] = true
			ok(c.title == tr("Marktplatz") and who == -1, "Marktplatz: Name, ohne Besitzer")
		elif str(h.terrain) == "homefield":
			kinds["home"] = true
			ok(c.title == tr("Heimatfeld") and who >= 0 and g.home_field(who) == hi, "Heimatfeld %d gehört seinem Volk" % hi)
		else:
			kinds["free"] = true
			ok(c.title == tr(ResData.TERRAIN_NAMES[str(h.terrain)]) and who == -1 and int(c.owner) == -1, "Freies Feld %d: Gelände, ohne Besitzer" % hi)
			if int(h.number) > 0:
				ok(c.rows.any(func(r): return r.kind == "note" and r.text == tr("Zahl %d") % int(h.number)), "Freies Feld %d: Zahl %d" % [hi, int(h.number)])
		ok(not c.rows.any(func(r): return r.kind == "button"), "Feld %d: Knopf nur mit Mausziel" % hi)
	ok(kinds.has("owned") and kinds.has("sea") and kinds.has("home") and kinds.has("free"), "alle Feldarten kamen vor (%s)" % str(kinds.keys()))
	# Ein Klick auf die Mitte jedes sichtbaren Felds findet dieses Feld.
	var found := 0
	for hi in g.board.hexes.size():
		if g.visible.has(hi) and ex.hex_at(s.view.screen_pos("hex", hi)) == hi:
			found += 1
	var seen := g.visible.keys().size()
	ok(found == seen, "Zeiger über der Feldmitte trifft das Feld (%d von %d)" % [found, seen])
	# 2) Besitzrahmen = Eigentümer, in dessen Volksfarbe, nur auf sichtbarem Land.
	var marks: Dictionary = s.extras.mark_owners()
	for hi in g.board.hexes.size():
		var who: int = s.extras.owner_of_field(hi) if g.visible.has(hi) and g.board.hexes[hi].land else -1
		ok(marks.get(hi, -1) == who, "Feld %d: Rahmen gehört dem Eigentümer (%d)" % [hi, who])
		if who >= 0:
			ok(s.extras.mark_color(hi).is_equal_approx(s.vm.players[who].board_color()), "Feld %d: Rahmen in der Farbe der Gebäude des Volks" % hi)
		else:
			ok(not marks.has(hi), "Feld %d: ohne Besitzer ohne Rahmen" % hi)
	var pats := {}
	for p in g.players.size():
		pats[str(s.extras.MARK_SIDES[p % s.extras.MARK_SIDES.size()])] = true
	ok(pats.size() == g.players.size(), "jeder Spieler hat sein eigenes Muster")
	# Neues Dorf: seine Felder bekommen den Rahmen, die Rahmen der anderen bleiben.
	var before: Dictionary = marks.duplicate()
	var spot := -1
	for vi in g.legal_villages(0):
		spot = vi
		break
	if spot < 0:
		g.build_road(0, g.legal_roads(0)[0])
		g.builds_left = 3
		g.players[0].stock.fill(9)
		spot = g.legal_villages(0)[0] if not g.legal_villages(0).is_empty() else -1
	if spot >= 0:
		g.build_village(0, spot)
		s.extras.sync()
		marks = s.extras.mark_owners()
		for hi in before:
			ok(marks.get(hi, -1) == before[hi], "Feld %d: alter Rahmen bleibt" % hi)
		for hi in marks:
			ok(marks[hi] == s.extras.owner_of_field(hi), "Feld %d: neuer Rahmen = Eigentümer" % hi)
	g.builds_left = 3
	g.players[0].stock.fill(9)
	# 3) Ausbauen aus der Karte: eigenes Feld, bezahlbar.
	var mine := -1
	var theirs := -1
	var free_land := -1
	var sea := -1
	for hi in g.board.hexes.size():
		if not g.visible.has(hi):
			continue
		if mine < 0 and g.field_owner(hi) == 0 and g.field_level(hi) == 1:
			mine = hi
		elif theirs < 0 and g.field_owner(hi) > 0:
			theirs = hi
		elif free_land < 0 and g.board.hexes[hi].land and g.field_owner(hi) < 0 and g.board.hex_res(hi) >= 0:
			free_land = hi
		elif sea < 0 and not g.board.hexes[hi].land:
			sea = hi
	ok(mine >= 0 and free_land >= 0 and sea >= 0, "Probefelder gefunden (%d, %d, %d)" % [mine, free_land, sea])
	for hi in [free_land, sea]:
		var t: Dictionary = ex._field_target(hi)
		t["mouse"] = true
		ok(ex.upgrade_state(t).is_empty() and not ex.info(t).rows.any(func(r): return r.kind == "button"), "Feld %d (frei/Meer): kein Knopf" % hi)
	if theirs >= 0:
		var t: Dictionary = ex._field_target(theirs)
		t["mouse"] = true
		ok(ex.upgrade_state(t).is_empty() and not ex.info(t).rows.any(func(r): return r.kind == "button"), "fremdes Feld: kein Knopf")
	var t: Dictionary = ex._field_target(mine)
	ok(ex.open_target(t) and ex.is_open() and ex.target.pinned, "Klick öffnet und hält die Karte")
	var up: Dictionary = ex.upgrade_state(ex.target)
	ok(bool(up.get("show", false)) and bool(up.enabled), "eigenes, bezahlbares Feld: Knopf an")
	ok(ex._button.has_area() and ex.content.rows.any(func(r): return r.kind == "button" and r.enabled), "Knopf in der Karte")
	var rect: Rect2 = ex._button
	var cost: Array = g.upgrade_cost(0, mine, AGame.CENTER_SLOT)
	var stock: Array = g.players[0].stock.duplicate()
	var left: int = g.builds_left
	ok(ex.upgrade(), "Knopf baut aus")
	ok(g.field_level(mine) == 2, "Feld auf Stufe 2")
	for i in AGame.GOODS:
		ok(g.players[0].stock[i] == stock[i] - cost[i], "Ausbau kostet genau die angezeigten Kosten (Ware %d)" % i)
	ok(g.builds_left == left - 1, "eine Bauaktion weniger")
	ex.update(0.0)
	ok(ex.is_open() and int(ex.content.level) == 2, "Karte zeigt Stufe 2")
	ok(ex._button.position == rect.position and ex._button.size == rect.size, "Knopf bleibt an seiner Stelle")
	ok(ex.upgrade() and g.field_level(mine) == 3, "zweiter Ausbau auf Stufe 3")
	ex.update(0.0)
	ok(not ex._button.has_area() and ex.upgrade_state(ex.target).is_empty(), "Stufe 3: kein Knopf mehr")
	ok(not ex.upgrade() and g.field_level(mine) == 3, "Stufe 3: Knopf tut nichts")
	# Zu teuer oder keine Bauaktion: Knopf aus, nichts geschieht.
	var other := -1
	for hi in g.fields_of(0):
		if g.field_level(hi) < AGame.MAX_LEVEL:
			other = hi
			break
	if other >= 0:
		ex.close()
		ex.open_target(ex._field_target(other))
		g.players[0].stock.fill(0)
		ex.update(0.0)
		ok(ex.upgrade_state(ex.target).show and not ex.upgrade_state(ex.target).enabled, "zu teuer: Knopf aus")
		ok(ex.content.rows.any(func(r): return r.kind == "button" and not r.enabled), "zu teuer: Knopf blass")
		var snap := JSON.stringify(g.to_dict())
		ok(not ex.upgrade() and JSON.stringify(g.to_dict()) == snap, "zu teuer: Klick ändert nichts")
		g.players[0].stock.fill(9)
		g.builds_left = 0
		ex.update(0.0)
		ok(not ex.upgrade_state(ex.target).enabled and not ex.upgrade(), "keine Bauaktion: Knopf aus")
		g.builds_left = 3
		ex.update(0.0)
		ok(ex.upgrade_state(ex.target).enabled, "wieder bezahlbar: Knopf an")
		# Nicht am Zug oder nicht im Bau: kein Knopf.
		s.mode = "roll"
		ok(ex.upgrade_state(ex.target).is_empty(), "außerhalb des Baus: kein Knopf")
		s.mode = "main"
	# Anderes anklicken tauscht die Karte, Leere schließt sie.
	ex.open_target(ex._field_target(free_land))
	ok(ex.target.id == "field" and ex.is_open(), "freies Feld: Karte offen")
	ex.update(0.0)
	ok(ex.is_open() and ex.target.key == "f%d" % free_land, "festgehaltene Karte bleibt stehen")
	ex.close()
	# 4) Feld-Cursor mit Tastatur/Controller: Cursor, A öffnet die Karte, X baut aus, B schließt.
	if other >= 0:
		g.players[0].stock.fill(9)
		g.builds_left = 3
		s.mode = "main"
		ok(s.toggle_look(InputRouter.KEYBOARD) and s.looking(), "Feld-Cursor an")
		s._sel = other
		s.view.set_selected(other)
		s._on_pressed(InputRouter.KEYBOARD, &"accept")
		ok(ex.is_open() and ex.target.hex == other and s.looking(), "A öffnet die Karte des Felds unter dem Cursor")
		ok(bool(ex.upgrade_state(ex.target).get("show", false)), "Karte bietet Ausbauen")
		var lv: int = g.field_level(other)
		s._on_pressed(InputRouter.KEYBOARD, &"x")
		ok(g.field_level(other) == lv + 1, "X baut das Feld aus")
		ok(s.looking() and ex.is_open() and ex.target.hex == other, "Cursor und Karte bleiben nach dem Ausbau")
		s._on_pressed(InputRouter.KEYBOARD, &"back")
		ok(not ex.is_open() and s.looking(), "B schließt zuerst die Karte")
		s._on_pressed(InputRouter.KEYBOARD, &"back")
		ok(not s.looking() and s.mode == "main", "B beendet den Cursor")
	s.queue_free()
	await get_tree().process_frame
	# Der Router meldet einen einfachen Klick auf freie Fläche, nie ein Ziehen.
	var clicks: Array = []
	var cb := func(pos: Vector2): clicks.append(pos)
	InputRouter.pointer_click.connect(cb)
	_click(Vector2(10, 10), true)
	_click(Vector2(10, 10), false)
	ok(clicks.size() == 1, "Klick auf freie Fläche wird gemeldet")
	_click(Vector2(10, 10), true)
	InputRouter._drag_motion(Vector2(60, 60))
	_click(Vector2(60, 60), false)
	ok(clicks.size() == 1, "Ziehen ist kein Klick")
	InputRouter.pointer_click.disconnect(cb)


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
			if kind in ["yield", "fleiss", "revealed"]:
				for p in n:
					for i in AGame.GOODS:
						var up := int(now[p][i]) - int(last.s[p][i])
						if up > 0:
							real.get_or_add(p, AGame.empty())[i] += up
			last.s = now
		measure.call("")
		# Am Ende wieder gelöst: Der Lambda hält g, g hält den Lambda (sonst Leck beim Beenden).
		var on_event := func(kind: String, _d: Dictionary): measure.call(kind)
		g.event.connect(on_event)
		var bot := ABot.new(7)
		for i in 2500:
			if g.phase == AGame.Phase.GAME_OVER:
				break
			real.clear()
			s.hud.gains.dismiss()
			bot.step(g)
			# Auch der Ertrag ferner Inseln liegt sofort im Lager und steht an der Tafel.
			s._flush_gains()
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
		g.event.disconnect(on_event)
		s.queue_free()
		await get_tree().process_frame
	ok(bad.is_empty(), "Schilder zeigen genau den Zuwachs (%d Abweichungen, %s)" % [bad.size(), bad.slice(0, 2)])
	ok(seen[0] > 200 and seen[1] == 0, "Schilder an der Tafel geprüft, keines wartet mehr im Hafen: %s" % [seen])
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
			# Gezeichnete Fläche: Die Pause verkleinert eine zu hohe Tafel als Ganzes (UITheme.fit_box).
			var shown: Rect2 = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
			ok(s.get_viewport().get_visible_rect().encloses(shown), "%s, Schrift %d %%: Kurzregeln passen ins Bild (%s)" % [lang, roundi(big * 100), shown])
			var bad: Array = load("res://tools/text_fit.gd").check(s.pause_menu)
			ok(bad.is_empty(), "%s, Schrift %d %%: Regeltafel, Text im Rahmen %s" % [lang, roundi(big * 100), bad])
			var coins: int = s.pause_menu.find_children("*", "TextureRect", true, false).filter(func(t): return t.texture == load("res://scripts/archipel/a_hud.gd").good_icon(5)).size()
			ok(coins == int(s.game.cost_of("sealane")[5]), "Regeltafel: Bretter des Seewegs aus der Konfiguration (%d)" % coins)
			s.close_pause()
			await _test_help(s, "%s, Schrift %d %%" % [lang, roundi(big * 100)])
		UITheme.text_scale = scale_was
		s.queue_free()
		await get_tree().process_frame
	I18n.apply(was)


## Anleitung (F1) im Hauptzug: ganz im Bild, Text im Rahmen, dieselbe Taste oder „Zurück“ schließt sie.
func _test_help(s, what: String) -> void:
	var mode_was: String = s.mode
	var bar_was: bool = s.bar.visible
	s.mode = "main"
	ok(not s._main_actions().any(func(i): return i.id == "help"), "Kein Anleitung-Knopf in der Aktionsleiste")
	s._on_pressed(InputRouter.KEYBOARD, &"info")
	ok(s.mode == "help" and s.hud.help_open(), "%s: F1 öffnet die Anleitung" % what)
	for i in 3:
		await get_tree().process_frame
	var panel: Control = s.hud._help.find_children("*", "PanelContainer", true, false)[0]
	var shown: Rect2 = panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, panel.size)
	ok(s.get_viewport().get_visible_rect().encloses(shown), "%s: Anleitung passt ins Bild (%s)" % [what, shown])
	var bad: Array = load("res://tools/text_fit.gd").check(s.hud._help)
	ok(bad.is_empty(), "%s: Anleitung, Text im Rahmen %s" % [what, bad])
	s._on_pressed(InputRouter.KEYBOARD, &"info")
	ok(s.mode == "main" and not s.hud.help_open(), "%s: F1 schließt sie wieder, zurück im Hauptzug" % what)
	s._on_pressed(InputRouter.KEYBOARD, &"info")
	s._on_pressed(InputRouter.KEYBOARD, &"back")
	ok(s.mode == "main" and not s.hud.help_open(), "%s: Zurück schließt die Anleitung" % what)
	ok(s.bar.visible == bar_was, "%s: Nach der Anleitung steht die Leiste wie vorher" % what)
	s.mode = mode_was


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
	eq_items(s, ["Spieler verlässt"], "Pausemenü zeigt „Spieler verlässt“")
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
	await _test_field_info()
	await _test_explain()
	await _dice_free()
	await _test_clear_focus()
	await _test_strip_redraw()
	await _test_fleet_sliced()
	await _test_turn_change()
	await _test_signs_true()
	await _test_since()
	await _test_storm_pick()
	await _test_sea_island()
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
		# Würfel immer gleich schnell (Mattis 23.12.2026): der Flug hängt nie am Tempo.
		var want: float = minf(AScreen.BOT_THROW_SPEED if s.is_bot(s.game.current) else 1.0, AScreen.THROW_MAX)
		ok(is_equal_approx(s.throw_speed(), want), "%s: Würfelflug wie bei Normal" % pair[0])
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
	while s.game.round_no < 9 and s.mode != "over" and frames < 40000:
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
					# Bauen, was geht, das Wertvolle zuerst; Wege nur, solange kein Dorf-Platz frei ist.
					# Eine Sackgasse (Wahl ohne Ziel) gibt es nicht.
					var id := "end"
					var can := {}
					for it in s._main_actions():
						if bool(it.enabled if it.has("enabled") else true) and str(it.get("reason", "")) == "":
							can[str(it.id)] = true
					for want in ["monument", "sealane", "upgrade", "village", "harbor", "work", "post", "road"]:
						if can.has(want) and (want != "road" or s.game.legal_villages(s.game.current).is_empty()):
							id = want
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
	ok(s.game.round_no >= 9 and s.mode != "over", "9 Runden mit Mensch gespielt (Runde %d, Modus %s)" % [s.game.round_no, s.mode])
	print("Mensch hat gebaut: ", built)
	ok(built.size() >= 3, "Mensch hat verschiedene Dinge gebaut: %s" % str(built))
	ok(int(built.get("workshop", 0)) > 0, "Werkstatt über das Heimatfeld gebaut")
	ok(turns >= 5, "Mensch hat Züge beendet (%d)" % turns)
	# Werkbank: Knopf in der Leiste, zwei Drücke bis zur ersten Ware, Rückgängig, Halten, Maus.
	frames = 0
	while (s.mode != "main" or s.is_bot(s.game.current)) and s.mode != "over" and frames < 5000:
		frames += 1
		if not s.is_bot(s.game.current) and ["roll", "pick", "yield"].has(s.mode):
			_press(&"accept")
		await get_tree().process_frame
	ok(s.mode == "main", "Hauptzug läuft noch, sonst fielen die folgenden Prüfungen still aus (Modus %s)" % s.mode)
	if s.mode == "main":
		var g = s.game
		var me: int = g.current
		var wb = s.workbench
		ok(not g.workshops_of(me).is_empty(), "Mensch hat eine Werkstatt für die Werkbank")
		var first: Dictionary = g.workshops_of(me)[0]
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
				hb.cue("Versetze den Sturm.", me)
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
		for r in AGame.RAW:
			if not g.has_workshop(me, r):
				g.slots[g.home_field(me)][r] = g._workshop_entry(me, r)
		s._refresh()
		g.players[me].stock = [6, 6, 6, 6, 6, 0, 0, 0, 0, 0]
		g._reset_workshops(me)
		s.show_main()
		var items: Array = s._main_actions()
		var free: int = g.crafts_free(me)
		var craft_item: Dictionary = items.filter(func(it): return it.id == "craft")[0]
		ok(craft_item.enabled and craft_item.badge == str(g.crafts_possible(me)) and g.crafts_possible(me) == 15, "Werkbank-Kachel zeigt, wie viel das Lager hergibt (%s)" % craft_item.badge)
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
		# Jede Werkstatt nur eine Ware; ohne passende Werkstatt ist die Karte gesperrt.
		var gone: Dictionary = g.slots[g.home_field(me)][3]
		g.slots[g.home_field(me)][3] = null
		ok(wb.block(3) == "none", "ohne Schmiede keine Werkzeuge")
		g.slots[g.home_field(me)][3] = gone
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
		# Herstellen ist nicht begrenzt: es geht, bis Rohstoff oder Lagerplatz fehlt; „Fertig“ schließt.
		g.players[me].stock = [12, 12, 12, 12, 12, 0, 0, 0, 0, 0]
		wb.undo.clear()
		wb.focus = 0
		for i in 8:
			_press(&"accept")
		ok(g.players[me].stock[AGame.RAW] == 6 and g.players[me].stock[0] == 0 and wb.block(0) == "raw", "sechsmal hergestellt, dann fehlt der Rohstoff (%s)" % str(g.players[me].stock))
		g.players[me].stock[0] = 12
		g.players[me].stock[AGame.RAW] = 12
		ok(wb.block(0) == "full", "volles Lager sperrt")
		g.players[me].stock = AGame.empty()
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
	ok(s.mode == "main", "Hauptzug läuft noch, sonst fielen die folgenden Prüfungen still aus (Modus %s)" % s.mode)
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
		# Er kommt alle paar Runden wieder: Schiff und Stand bestehen aus wenigen Netzen, die nur einmal entstehen.
		for build: Callable in [s.merchant.ship, s.merchant.stall]:
			var one: Node3D = build.call()
			var two: Node3D = build.call()
			ok(one.get_child_count() <= 3 and one.get_child_count() == two.get_child_count(), "Händler aus höchstens drei Netzen")
			for i in one.get_child_count():
				ok(one.get_child(i).mesh == two.get_child(i).mesh, "Netz des Händlers wird wiederverwendet")
			one.free()
			two.free()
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
		ok(s2.bot.rng.state == s.bot.rng.state and s2.bot.rng.seed == s.bot.rng.seed, "Zufall des Computers übersteht Speichern und Laden")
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
	ok(s.mode == "main", "Hauptzug läuft noch, sonst fielen die folgenden Prüfungen still aus (Modus %s)" % s.mode)
	if s.mode == "main":
		await _test_field_pick(s)
	ok(s.mode == "main", "Hauptzug läuft noch, sonst fielen die folgenden Prüfungen still aus (Modus %s)" % s.mode)
	if s.mode == "main":
		_test_bar(s)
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
	get_tree().quit(ErrorGuard.code(_fails == 0))
