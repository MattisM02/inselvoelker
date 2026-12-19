extends SceneTree
## Regeltests für den Testmodus Archipel. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/archipel_tests.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ATrade = preload("res://scripts/archipel/a_trade_ai.gd")
const Sim = preload("res://tests/archipel_sim.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_test_map()
	_test_start()
	_test_yield_and_fleiss()
	_test_build_rules()
	_test_workshops()
	_test_sea()
	_test_sealanes()
	_test_monument_site()
	_test_storm()
	_test_trade()
	_test_monument()
	_test_save()
	_test_player_trade()
	_test_trade_answers()
	_test_bots()
	print("Archipel-Tests: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


func _ok(cond: bool, text: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("FEHLER: " + text)


## Baustelle des Monuments: fester Platz auf der Landzunge, verdeckt keine Zahl, kein Dorf und keinen Bauplatz
## (nichts von der eigenen Insel liegt dahinter), Schiffe fahren außen herum, je Stufe ein sparsames Netz.
func _test_monument_site() -> void:
	const Site = preload("res://scripts/archipel/a_monument_site.gd")
	const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
	for n in [2, 3, 4]:
		for sd in [1, 7, 11, 42]:
			var g := _game(sd, PEOPLES.slice(0, n))
			var lanes := Sealanes.new()
			lanes.setup(g.board)
			var spots: Array = []
			for p in n:
				var home := int(g.players[p].home)
				var at: Vector2 = Site.spot(g.board, home)
				spots.append(at)
				lanes.blocks.append([at, Site.KEEP, -1])
				var sea := Site.sea_hex(g.board, home)
				_ok(sea >= 0 and not g.board.hexes[sea].land, "Landzunge ragt in ein Meerfeld")
				for h in g.board.hexes:
					if h.land:
						_ok(at.distance_to(h.pos) > 1.4, "Baustelle liegt auf keinem Feld")
						_ok(h.pos.y > at.y or absf(h.pos.x - at.x) > 1.4 or at.y - h.pos.y > 2.0, "keine Zahl hinter der Baustelle")
				for v in g.board.vertices:
					_ok(at.distance_to(v.pos) > 0.7, "Baustelle hält Abstand zu jeder Dorf-Ecke")
					_ok(v.pos.y > at.y or absf(v.pos.x - at.x) > 0.7 or at.y - v.pos.y > 2.0, "kein Dorf hinter der Baustelle")
			var piers: Array = []
			for vi in g.board.vertices.size():
				if g.board.vertices[vi].coastal and g.board.vertex_island[vi] == int(g.players[0].home):
					piers.append(vi)
			var goal := -1
			for vi in g.board.vertices.size():
				if goal < 0 and g.board.vertices[vi].coastal and g.board.vertex_island[vi] == int(g.players[1].home):
					goal = vi
			for a in piers:
				lanes.set_piers([a, goal], false)
				var path: Curve2D = lanes.route(a, goal, 0)
				_ok(path.point_count > 1, "Seeweg trotz Landzunge")
				for q in path.get_baked_points():
					for at in spots:
						_ok(q.distance_to(at) > Site.RADIUS + 0.08, "Schiff fährt um die Landzunge (Seed %d, Ecke %d, %.2f)" % [sd, a, q.distance_to(at)])
	var last := 0
	for id in PEOPLES:
		var seen := {}
		for stage in Site.LAST + 1:
			var node: Node3D = Site.build(id, stage, Color.RED)
			_ok(node.get_child_count() >= 1 and node.get_child_count() <= 2, "%s Stufe %d: höchstens 2 Netze" % [id, stage])
			last = node.get_child(0).mesh.surface_get_array_len(0)
			_ok(last < 6000, "%s Stufe %d: sparsam (%d Ecken)" % [id, stage, last])
			seen[last] = true
			node.free()
		_ok(seen.size() == Site.LAST + 1, "%s: jede Stufe sieht anders aus" % id)


## Schiffe fahren nur über Wasser: Seewege zwischen allen Inseln, mehrere Seeds, alle drei Spuren.
func _test_sealanes() -> void:
	const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
	var count := 0
	for sd in [1, 2, 3, 7, 11, 42]:
		var g := _game(sd)
		var lanes := Sealanes.new()
		lanes.setup(g.board)
		var coast := {}  # Insel -> Küstenecken
		for vi in g.board.vertices.size():
			if g.board.vertices[vi].coastal:
				coast.get_or_add(g.board.vertex_island[vi], []).append(vi)
		# Ein Hafen je Insel steht als Hindernis da, dazu der Handelshafen.
		var piers: Array = []
		for island in coast:
			piers.append(coast[island][sd % coast[island].size()])
		lanes.set_piers(piers, true)
		for island in coast:
			for vi in coast[island]:
				_ok(lanes.land_dist(lanes.berth(vi)) >= 1.4, "Seed %d: Liegeplatz an Ecke %d frei" % [sd, vi])
			for at in lanes.spots(coast[island][0], 3):
				_ok(lanes.land_dist(at) >= 1.4, "Seed %d: freies Schiff liegt auf dem Wasser" % sd)
			for other in coast:
				if other == island:
					continue
				# Alle Inselpaare, Ecken wechseln durch.
				var a: int = coast[island][(other * 5 + sd) % coast[island].size()]
				var b: int = coast[other][(island * 7 + sd) % coast[other].size()]
				for lane in 3:
					var path: Curve2D = lanes.route(a, b, lane)
					var length := path.get_baked_length()
					_ok(length > 0.5, "Seed %d: Seeweg %d-%d gefunden" % [sd, a, b])
					var low := INF
					for i in ceili(length / 0.05) + 1:
						low = minf(low, lanes.land_dist(path.sample_baked(i * 0.05)))
					_ok(low >= 1.3, "Seed %d: Seeweg %d-%d, Spur %d bleibt auf dem Wasser (%.2f)" % [sd, a, b, lane, low])
					_ok(lanes.route(a, b, lane) == path, "Seeweg ist zwischengespeichert")
				count += 1
	# Ein neuer Steg verwirft nur Wege, denen er im Weg steht.
	var g2 := _game(7)
	var l2 := Sealanes.new()
	l2.setup(g2.board)
	l2.set_piers([], false)
	var coast2: Array = range(g2.board.vertices.size()).filter(func(v): return g2.board.vertices[v].coastal)
	var far: int = coast2[-1]
	var kept := l2.route(coast2[0], far)
	l2.set_piers([coast2[0], far], false)
	_ok(l2.route(coast2[0], far) == kept, "eigene Stege lassen den Seeweg stehen")
	print("Seewege geprüft: %d" % count)


func _game(seed_value := 11, peoples: Array = PEOPLES) -> AGame:
	var g := AGame.new()
	var err := g.setup(AGame.load_config(), peoples, seed_value)
	_ok(err == "", "Aufbau ohne Fehler: " + err)
	return g


## Bringt die Partie in die Bauphase des Spielers p, ohne zu würfeln (kein Ertrag).
func _to_main(g: AGame, p: int) -> void:
	g.current = p
	g.phase = AGame.Phase.MAIN
	g.builds_left = int(g.rules.get("builds_per_turn", 3))
	g.merchant_left = 0


func _rich(g: AGame, p: int, n := 12) -> void:
	for i in AGame.GOODS:
		g.players[p].stock[i] = n


func _test_map() -> void:
	for count in [2, 3, 4]:
		var g := _game(5 + count, PEOPLES.slice(0, count))
		var homes := 0
		var islets := 0
		for isl in g.board.islands:
			if isl.kind == "home":
				homes += 1
				_ok(isl.hexes.size() == 5, "Heimatinsel hat 5 Felder")
				var res := {}
				for hi in isl.hexes:
					res[g.board.hex_res(hi)] = int(res.get(g.board.hex_res(hi), 0)) + 1
				_ok(not res.has(isl.missing), "der fehlende Rohstoff kommt zu Hause nicht vor")
				_ok(int(res.get(isl.strength, 0)) == 2, "die Stärke kommt doppelt vor")
			elif isl.kind == "islet":
				islets += 1
			elif isl.kind == "main":
				_ok(isl.hexes.size() == 7, "Hauptinsel: Marktplatz und 6 Felder")
		_ok(homes == count, "je Spieler eine Heimatinsel")
		_ok(islets == 4, "vier Eilande")
		for hi in g.board.hexes.size():
			var h: Dictionary = g.board.hexes[hi]
			if h.kind in ["home", "islet"]:
				_ok(int(h.number) != 6 and int(h.number) != 8, "6 und 8 liegen nur auf der Hauptinsel")
		# Jede Heimatinsel hat ein Eiland mit ihrem fehlenden Rohstoff in Reichweite.
		for isl in g.board.islands:
			if isl.kind != "home":
				continue
			var found := false
			for other in g.board.islands:
				if other.kind == "islet" and g.board.hex_res(other.hexes[0]) == isl.missing:
					for hi in isl.hexes:
						if g.board.hex_dist(hi, other.hexes[0]) - 1 <= int(g.rules.get("range", 4)):
							found = true
			_ok(found, "Eiland mit dem fehlenden Rohstoff liegt in Reichweite")


func _test_start() -> void:
	var g := _game()
	for p in 4:
		_ok(g.villages_of(p).size() == 2, "Start mit 2 Dörfern")
		var roads := 0
		for ei in g.road.size():
			if g.road[ei] == p:
				roads += 1
		_ok(roads == 2, "Start mit 2 Wegen")
		_ok(g.buildings_of(p).size() >= 2, "Start mit Gratis-Gebäuden")
		for v in g.villages_of(p):
			_ok(g.board.vertex_island[v] == g.players[p].home, "Startdörfer stehen auf der Heimatinsel")
		var sea: bool = g.players[p].people == "seefahrerbund"
		_ok(g.harbors_of(p).size() == (1 if sea else 0), "nur Seefahrer starten mit Hafen")
		_ok(g.players[p].ships_free == (1 if sea else 0), "nur Seefahrer starten mit Schiff")
	# Nebel: Heimatinseln sichtbar, die Hauptinsel noch nicht ganz.
	var hidden := 0
	for isl in g.board.islands:
		for hi in isl.hexes:
			if isl.kind == "home":
				_ok(g.hex_visible(hi), "Heimatinseln sind von Beginn an sichtbar")
			elif not g.hex_visible(hi):
				hidden += 1
	_ok(hidden > 0, "ein Teil der Karte liegt im Nebel")
	# Gleicher Seed, gleiche Karte.
	var g2 := _game()
	var same := true
	for hi in g.board.hexes.size():
		if g.board.hexes[hi].terrain != g2.board.hexes[hi].terrain or g.board.hexes[hi].number != g2.board.hexes[hi].number:
			same = false
	_ok(same and g.village == g2.village, "gleicher Seed ergibt dieselbe Partie")


func _test_yield_and_fleiss() -> void:
	var g := _game()
	var b: Dictionary = g.buildings_of(0)[0]
	var number := int(g.board.hexes[b.hex].number)
	var good: int = b.ware
	for p in 4:
		g.players[p].stock = AGame.empty()
	g.current = 0
	g.phase = AGame.Phase.ROLL
	var a := mini(6, number - 1)
	_ok(g.roll_with(a, number - a), "würfeln geht")
	_ok(g.players[0].stock[good] >= 1, "Produktionsgebäude liefert bei seiner Zahl")
	_ok(g.phase == AGame.Phase.MAIN and g.builds_left == 3, "nach dem Würfeln: Bauphase mit 3 Bauaktionen")
	# Stufe 3 liefert auch bei der Nachbarzahl.
	g.slots[b.hex][b.slot].level = 3
	for p in 4:
		g.players[p].stock = AGame.empty()
	g._produce(number + 1 if number + 1 != 7 and number < 12 else number - 1)
	_ok(g.players[0].stock[good] >= 1, "Stufe 3 liefert 1 bei der Nachbarzahl")
	# Fleiß: dreimal leer ausgehen bringt einen Rohstoff.
	var g2 := _game()
	for p in 4:
		g2.players[p].stock = AGame.empty()
	for i in 3:
		g2._produce(2)
	var got := 0
	for p in 4:
		got += AGame.total(g2.players[p].stock)
	_ok(got == 4, "3 Fleiß geben jedem 1 Rohstoff (bei der 2 liefert kein Feld)")
	# Lagergrenze.
	g2.players[0].stock[0] = 11
	g2._add_stock(0, 0, 5)
	_ok(g2.players[0].stock[0] == 12, "das Lager fasst höchstens 12 je Sorte")


func _test_build_rules() -> void:
	var g := _game()
	_to_main(g, 0)
	_rich(g, 0)
	# Höchstens 3 Bauaktionen.
	var built := 0
	for hi in g.board.islands[g.players[0].home].hexes:
		var s := g.free_slot(0, hi)
		if s >= 0 and g.build_workshop(0, hi, s, 0):
			built += 1
	_ok(built == 3 and g.builds_left == 0, "höchstens 3 Bauaktionen je Zug")
	# Produktionsgebäude: höchstens 2 je Feld und Spieler; nur an Feldern mit eigenem Dorf.
	var g2 := _game()
	_to_main(g2, 1)
	_rich(g2, 1)
	var hex := -1
	for hi in g2.board.islands[g2.players[1].home].hexes:
		if g2.has_access(1, hi) and g2.prod_count(1, hi) == 0 and g2.free_slot(1, hi) >= 0:
			hex = hi
	if hex >= 0:
		_ok(g2.build_prod(1, hex, g2.free_slot(1, hex)), "erstes Produktionsgebäude")
		_ok(g2.build_prod(1, hex, g2.free_slot(1, hex)), "zweites Produktionsgebäude")
		_ok(not g2.can_build_prod(1, hex, g2.free_slot(1, hex)), "kein drittes Produktionsgebäude im Feld")
	var foreign: int = g2.board.islands[g2.players[0].home].hexes[0]
	_ok(not g2.can_build_prod(1, foreign, 6), "ohne Dorf am Feld kein Gebäude")
	# Der Platz vor einem fremden Dorf ist gesperrt.
	var v0: int = g2.villages_of(0)[0]
	var h0: int = g2.board.land_hexes_of_vertex(v0)[0]
	_ok(not g2.slot_allowed(1, h0, g2.board.hexes[h0].vertices.find(v0)), "Platz vor fremdem Dorf ist reserviert")
	# Weg und Dorf: Anschluss ans eigene Netz, Abstand zum nächsten Dorf.
	var g3 := _game()
	_to_main(g3, 2)
	_rich(g3, 2)
	var v: int = g3.villages_of(2)[0]
	for n in g3.board.vertices[v].neighbors:
		_ok(not g3.can_build_village(2, n), "kein Dorf direkt neben einem Dorf")
	var free_edge := -1
	for ei in g3.board.vertices[v].edges:
		if g3.road[ei] < 0:
			free_edge = ei
	if free_edge >= 0:
		_ok(g3.build_road(2, free_edge), "Weg am eigenen Dorf")
	_ok(not g3.can_build_road(2, _far_edge(g3, 2)), "kein Weg ohne Anschluss")
	# Ausbau kostet Waren und hebt die Stufe.
	var b: Dictionary = g3.buildings_of(2)[0]
	_ok(g3.upgrade(2, b.hex, b.slot) and g3.slots[b.hex][b.slot].level == 2, "Ausbau auf Stufe 2")
	g3.players[2].stock = AGame.empty()
	_to_main(g3, 2)
	_ok(not g3.can_upgrade(2, b.hex, b.slot), "ohne Waren kein Ausbau")


func _far_edge(g: AGame, p: int) -> int:
	for ei in g.road.size():
		var e: Dictionary = g.board.edges[ei]
		if g.board.vertex_island[e.a] != g.players[p].home and g.road[ei] < 0:
			return ei
	return -1


func _test_workshops() -> void:
	var g := _game()
	_to_main(g, 0)
	_rich(g, 0, 6)
	var b: Dictionary = g.buildings_of(0)[0]
	var raw: int = b.ware
	_ok(g.build_workshop(0, b.hex, g.free_slot(0, b.hex)), "Werkstatt neben dem passenden Gebäude (ohne Waren-Wahl)")
	var ws: Dictionary = g.workshops_of(0)[0]
	var before: int = g.players[0].stock[AGame.RAW + raw]
	var raw_before: int = g.players[0].stock[raw]
	var builds: int = g.builds_left
	# Am Zugende geschieht nichts mehr von selbst.
	_ok(g.crafts_free(0) == 1 and g.crafts_possible(0) == 1, "Stufe 1: eine Herstellung je Zug frei")
	var rec := g.craft(0, ws.hex, ws.slot, raw)
	_ok(not rec.is_empty() and int(rec.made) == 2 and int(rec.bonus) == 1, "von Hand: 2 Rohstoffe werden 1 Ware, +1 auf dem passenden Feld")
	_ok(g.players[0].stock[AGame.RAW + raw] == before + 2 and g.players[0].stock[raw] == raw_before - 2, "Lager nach der Herstellung")
	_ok(g.builds_left == builds, "Herstellen kostet keine Bauaktion")
	_ok(g.craft_block(0, ws.hex, ws.slot, raw) == "done" and g.crafts_free(0) == 0, "Kraft der Werkstatt ist für diesen Zug verbraucht")
	# Rückgängig stellt alles wieder her, auch die Zugabe.
	_ok(g.uncraft(rec), "letzte Herstellung rückgängig")
	_ok(g.players[0].stock[AGame.RAW + raw] == before and g.players[0].stock[raw] == raw_before and g.crafts_free(0) == 1, "nach Rückgängig wie vorher")
	# Jede Werkstatt stellt jede Ware her; ohne Zugabe genau 1.
	var other := (raw + 1) % AGame.RAW
	var o_before: int = g.players[0].stock[AGame.RAW + other]
	rec = g.craft(0, ws.hex, ws.slot, other)
	_ok(not rec.is_empty() and g.players[0].stock[AGame.RAW + other] == o_before + 1, "andere Ware in derselben Werkstatt: 1 Ware ohne Zugabe")
	# Laufender Verbrauch steht im Spielstand.
	var g2 := AGame.new()
	_ok(g2.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g.to_dict()))) == "", "Spielstand mit Verbrauch lädt")
	_ok(g2.crafts_free(0) == 0 and g2.craft_block(0, ws.hex, ws.slot, raw) == "done", "Verbrauch des Zugs bleibt nach dem Laden")
	# Nicht genutzte Kraft verfällt, im nächsten eigenen Zug ist sie wieder da; am Zugende entsteht nichts.
	var wares_before: Array = g.players[0].stock.slice(AGame.RAW)
	g.end_turn()
	_ok(g.players[0].stock.slice(AGame.RAW) == wares_before, "am Zugende stellt keine Werkstatt von selbst her")
	_ok(not g.can_craft(0, ws.hex, ws.slot, raw) and g.craft_block(0, ws.hex, ws.slot, raw) == "turn", "außerhalb des eigenen Zugs keine Herstellung")
	g.current = 0
	g._start_main()
	_ok(g.crafts_free(0) == 1, "neuer Zug: Kraft wieder frei")
	# Gründe für Unmögliches.
	g.players[0].stock[other] = 1
	_ok(g.craft_block(0, ws.hex, ws.slot, other) == "raw", "zu wenig Rohstoff")
	g.players[0].stock[raw] = 6
	g.players[0].stock[AGame.RAW + raw] = 12
	_ok(g.craft_block(0, ws.hex, ws.slot, raw) == "full", "volles Lager")
	# Ausbau: mehr Herstellungen je Zug, die Zugabe nur einmal.
	g.players[0].stock[AGame.RAW + raw] = 0
	g.slots[ws.hex][ws.slot].level = 3
	_ok(g.crafts_free(0) == 3, "Stufe 3: drei Herstellungen")
	g.craft(0, ws.hex, ws.slot, raw)
	g.craft(0, ws.hex, ws.slot, raw)
	g.craft(0, ws.hex, ws.slot, raw)
	_ok(g.players[0].stock[AGame.RAW + raw] == 4 and g.players[0].stock[raw] == 0, "drei Herstellungen: 3 Waren + 1 Zugabe")
	# Alter Spielstand: feste Ware und Pause werden zur Werkstatt für alles.
	var old: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	for hi in old.slots.size():
		for sl in old.slots[hi]:
			if sl != null:
				sl.erase("used")
				sl.erase("bonus_used")
				sl["paused"] = true
	var g3 := AGame.new()
	_ok(g3.from_dict(AGame.load_config(), old) == "", "alter Archipel-Spielstand lädt")
	_ok(g3.crafts_free(0) == 3 and g3.can_craft(0, ws.hex, ws.slot, raw) == false and g3.craft_block(0, ws.hex, ws.slot, raw) == "raw", "alte Werkstatt hat volle Kraft")
	g3.players[0].stock[other] = 2
	_ok(g3.can_craft(0, ws.hex, ws.slot, other), "alte Werkstatt mit fester Ware stellt jetzt alles her")
	# Schalter aus: jede Werkstatt nur ihre Ware.
	var cfg := AGame.load_config()
	cfg.rules["workshop_universal"] = false
	var g4 := AGame.new()
	g4.setup(cfg, PEOPLES, 11)
	_to_main(g4, 0)
	_rich(g4, 0, 6)
	var b4: Dictionary = g4.buildings_of(0)[0]
	_ok(not g4.can_build_workshop(0, b4.hex, g4.free_slot(0, b4.hex)), "Schalter aus: Werkstatt braucht eine Ware")
	_ok(g4.build_workshop(0, b4.hex, g4.free_slot(0, b4.hex), 2), "Schalter aus: Weberei gebaut")
	var w4: Dictionary = g4.workshops_of(0)[0]
	_ok(g4.craft_block(0, w4.hex, w4.slot, 1) == "ware" and g4.can_craft(0, w4.hex, w4.slot, 2), "Schalter aus: nur die eigene Ware")
	_test_best_workshop()


## Die Werkbank wählt die Werkstatt selbst: Keine Reihenfolge verschenkt eine Zugabe, und Rückgängig führt immer
## genau zurück. Geprüft mit zufälligen Werkstätten und zufälliger Reihenfolge gegen das rechnerische Höchstmaß.
func _test_best_workshop() -> void:
	var g := _game()
	_to_main(g, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var fields: Array = range(g.slots.size()).filter(func(hi): return g.board.hex_res(hi) >= 0 and g.slots[hi].size() >= 2)
	var lost := 0
	var blocked := 0
	var undo_bad := 0
	var moved := 0
	for trial in 300:
		for hi in g.slots.size():
			for s in g.slots[hi].size():
				g.slots[hi][s] = null
		var chances := [0, 0, 0, 0, 0]
		for k in rng.randi_range(2, 6):
			var hi: int = fields[rng.randi_range(0, fields.size() - 1)]
			if g.slots[hi][0] != null:
				continue
			var res: int = g.board.hex_res(hi)
			g.slots[hi][0] = {"owner": 0, "kind": "work", "level": maxi(1, rng.randi_range(-3, 3)), "ware": res, "paused": false, "used": 0, "bonus_used": false}
			if rng.randf() < 0.7:
				g.slots[hi][1] = {"owner": 0, "kind": "prod", "level": 1, "ware": res, "paused": false}
				chances[res] += 1
		g.players[0].stock = [60, 60, 60, 60, 60, 0, 0, 0, 0, 0]
		g.rules["stock_limit"] = 99
		var start := JSON.stringify([g.slots, g.players[0].stock])
		var done: Array = []
		var count := [0, 0, 0, 0, 0]
		var free := g.crafts_free(0)
		for k in free:
			var ware := rng.randi_range(0, AGame.RAW - 1)
			moved += 1 if int(g.craft_plan(0, ware, done).move) >= 0 else 0
			if g.craft_best(0, ware, done).is_empty():
				blocked += 1
			count[ware] += 1
		var bonus := 0
		var best := 0
		for rec in done:
			bonus += int(rec.bonus)
		for r in AGame.RAW:
			best += mini(count[r], chances[r])
		if bonus != best or done.size() != free or g.crafts_free(0) != 0:
			lost += 1
		while not done.is_empty():
			if not g.uncraft(done.pop_back()):
				undo_bad += 1
				break
		if JSON.stringify([g.slots, g.players[0].stock]) != start:
			undo_bad += 1
	_ok(blocked == 0 and lost == 0, "beste Werkstatt: keine Zugabe durch die Reihenfolge verschenkt (%d von 300)" % lost)
	_ok(moved > 10, "der Wechsel der Werkstatt kam dabei vor (%d-mal)" % moved)
	_ok(undo_bad == 0, "Rückgängig stellt Lager und Werkstätten genau wieder her (%d Fehler)" % undo_bad)


func _test_sea() -> void:
	var g := _game()
	var p := 0
	for i in 4:
		if g.players[i].people == "waldlaeufer":
			p = i
	_to_main(g, p)
	_rich(g, p)
	_ok(not g.can_buy_ship(p), "ohne Hafen kein Schiff")
	# Hafen an einem Küstendorf; das erste Schiff ist dabei, der Nebel lichtet sich.
	var seen := g.visible.size()
	var coast := -1
	for v in g.villages_of(p):
		if g.board.vertices[v].coastal:
			coast = v
	_ok(coast >= 0, "ein Startdorf liegt an der Küste")
	_ok(g.build_harbor(p, coast), "Hafen am Küstendorf")
	_ok(g.players[p].ships_free == 1, "das erste Schiff ist beim Hafen dabei")
	_ok(g.visible.size() > seen, "der Hafen deckt Nebel auf")
	# Überfahrt: nur in Reichweite, nur zu sichtbarer, freier Küste; dort entsteht Dorf mit Hafen und Seeweg.
	var target := -1
	var too_far := -1
	for v in g.board.vertices.size():
		if g.board.vertex_island[v] == g.players[p].home or not g.board.vertices[v].coastal:
			continue
		if g.cross_spot_ok(p, coast, v):
			target = v
		elif g.board.sea_between(coast, v) > g.range_of(p):
			too_far = v
	_ok(too_far >= 0 and not g.can_cross(p, coast, too_far), "keine Überfahrt außer Reichweite")
	if target < 0:
		return
	var island := g.board.vertex_island[target]
	_ok(g.cross(p, coast, target), "Überfahrt gründet ein Dorf")
	_ok(g.village[target] == p and g.harbor[target], "am Ziel stehen Dorf und Hafen")
	_ok(g.players[p].routes.has(island) and g.players[p].ships_free == 0, "das Schiff fährt jetzt den Seeweg")
	_ok(not g.cross_spot_ok(p, coast, target), "keine zweite Überfahrt zur selben Insel")
	# Ertrag fremder Inseln wartet im Hafenlager (höchstens 6) und kommt mit dem Schiff (4 je Zug).
	_ok(g._give(p, island, 0, 9) == 6, "das Hafenlager fasst 6")
	g.players[p].stock = AGame.empty()
	g._ship(p)
	_ok(g.players[p].stock[0] == 4 and AGame.total(g.players[p].depots[island]) == 2, "ein Schiff bringt 4 Güter je Zug")
	# Zweites Schiff verdoppelt den Laderaum.
	_rich(g, p)
	_to_main(g, p)
	_ok(g.buy_ship(p) and g.assign_ship(p, island), "zweites Schiff auf dem Seeweg")
	g.players[p].depots[island] = AGame.empty()
	g.players[p].depots[island][1] = 6
	g.players[p].stock = AGame.empty()
	g._ship(p)
	_ok(g.players[p].stock[1] == 6, "zwei Schiffe bringen bis zu 8 Güter")
	# Handelsposten auf fremder Heimatinsel: Gast und Gastgeber bekommen je vom Stärke-Rohstoff.
	var g2 := _game()
	var guest := 0
	var host := 1
	g2.players[guest].posts[g2.players[host].home] = true
	var isl: Dictionary = g2.board.islands[g2.players[host].home]
	var number := 0
	for hi in isl.hexes:
		if g2.board.hex_res(hi) == isl.strength:
			number = int(g2.board.hexes[hi].number)
	for q in 4:
		g2.players[q].stock = AGame.empty()
	g2.storm_hex = g2.board.market_hex
	g2._produce(number)
	_ok(g2.players[guest].stock[isl.strength] >= 1, "Handelsposten liefert dem Gast")


func _test_storm() -> void:
	var g := _game()
	g.current = 0
	g.phase = AGame.Phase.ROLL
	g.roll_with(3, 4)
	_ok(g.phase == AGame.Phase.STORM, "bei einer 7 wandert der Sturm")
	var targets := g.storm_targets()
	_ok(not targets.is_empty(), "der Sturm hat Ziele")
	_ok(not targets.has(g.storm_hex) and not g.move_storm(g.storm_hex), "der Sturm bleibt nicht liegen")
	var fog := g.fog_hexes()
	_ok(not fog.is_empty(), "anfangs liegt Nebel auf der Karte")
	for hi in g.board.hexes.size():
		if hi != g.storm_hex:
			_ok(targets.has(hi) != fog.has(hi), "Sturm auf jedes Feld ohne Nebel, auf keines darin (%d)" % hi)
	for q in 4:
		for hi in g.board.islands[g.players[q].home].hexes:
			_ok(targets.has(hi), "Heimatinsel von Spieler %d ist wählbar" % q)
	for hi in fog:
		_ok(not g.move_storm(hi), "kein Sturm in den Nebel")
		break
	g.rules.storm_range = 2
	for hi in g.storm_targets():
		_ok(g.board.hex_dist(hi, g.storm_hex) <= 2, "Regelwert storm_range begrenzt die Reichweite")
	g.rules.storm_range = 0
	# Ein Spielstand mitten in der Sturmwahl lädt mit der neuen Reichweite.
	var loaded := AGame.new()
	_ok(loaded.from_dict(AGame.load_config(), g.to_dict()) == "" and loaded.storm_targets() == targets, "Sturmwahl nach dem Laden gleich")
	_ok(g.move_storm(g.board.islands[g.players[0].home].hexes[0]) and g.phase == AGame.Phase.MAIN, "Sturm auf die eigene Heimatinsel, danach folgt die Bauphase")
	# Computer: nie das eigene Feld, vorrangig der Führende, nicht immer derselbe.
	var hits := {}
	var lead_hits := 0
	for sd in 40:
		var gb := _game(sd)
		var bot := ABot.new(sd)
		var me := sd % 4
		gb.current = me
		gb.players[(me + 1) % 4].monument = 2
		for k in 6:
			var hi := bot._storm_target(gb, me)
			var harm := gb.storm_harm(hi)
			_ok(gb.storm_targets().has(hi) and not harm.has(me), "Computer schadet sich nicht selbst")
			_ok(not harm.is_empty(), "Computer trifft einen Gegner")
			for q in harm:
				_ok(gb.people_rule(q, "storm_proof", false) == false or gb.board.hexes[hi].kind != "home", "Computer verschwendet den Sturm nicht auf Sturmfeste")
				hits[(q - me + 4) % 4] = int(hits.get((q - me + 4) % 4, 0)) + 1
			lead_hits += 1 if harm.has((me + 1) % 4) else 0
			gb.storm_hex = hi
	_ok(int(hits.get(1, 0)) > int(hits.get(2, 0)) and int(hits.get(1, 0)) > int(hits.get(3, 0)), "Computer trifft vorrangig den Führenden: %s" % str(hits))
	_ok(lead_hits < 240 * 0.9 and int(hits.get(2, 0)) > 0 and int(hits.get(3, 0)) > 0, "Computer trifft nicht immer denselben: %s" % str(hits))
	print("Sturmziele der Computer (1 = Führender): %s" % str(hits))
	# Feld unter dem Sturm liefert nichts, Waldläufern schon.
	var g2 := _game()
	for p in 4:
		var b: Dictionary = g2.buildings_of(p)[0]
		g2.storm_hex = b.hex
		g2.players[p].stock = AGame.empty()
		var others := 0
		for x in g2.buildings_of(p):
			if x.hex != b.hex and int(g2.board.hexes[x.hex].number) == int(g2.board.hexes[b.hex].number):
				others += 1
		g2._produce(int(g2.board.hexes[b.hex].number))
		var got: int = g2.players[p].stock[b.ware]
		if g2.players[p].people == "waldlaeufer":
			_ok(got >= 1, "Waldläufer ernten auch im Sturm")
		elif others == 0:
			_ok(got == 0, "Feld im Sturm liefert nichts")
	# Sturm auf dem Seeweg: die Fahrt fällt aus.
	var g3 := _game()
	g3.players[0].routes[9] = {"ships": 1, "home_v": 0, "far_v": 1, "line": [5, 6, 7]}
	g3.players[0].depots[9] = AGame.empty()
	g3.players[0].depots[9][2] = 3
	var sea := -1
	for hi in g3.board.hexes.size():
		if not g3.board.hexes[hi].land:
			sea = hi
			break
	g3.players[0].routes[9].line = [sea]
	g3.storm_hex = sea
	g3.players[0].stock = AGame.empty()
	g3._ship(0)
	_ok(g3.players[0].stock[2] == 0, "Sturm auf dem Seeweg: keine Lieferung")
	g3.storm_hex = g3.board.market_hex
	g3._ship(0)
	_ok(g3.players[0].stock[2] == 3, "ohne Sturm kommt die Ladung an")


func _test_trade() -> void:
	var g := _game()
	for p in 4:
		_to_main(g, p)
		g.players[p].stock = AGame.empty()
		g.players[p].stock[0] = 4
		var rate := g.bank_rate(p)
		_ok(rate == (2 if g.players[p].people == "handelsliga" else 4), "Bankkurs je Volk")
		_ok(g.bank_trade(p, 0, 1), "Tausch mit der Bank")
		_ok(g.players[p].stock[0] == 4 - rate and g.players[p].stock[1] == 1, "Tausch zieht den Kurs ab und gibt 1")
	# Fahrender Händler beim Pasch: zweimal 2:1.
	var q := 0
	for p in 4:
		if g.players[p].people != "handelsliga":
			q = p
	g.current = q
	g.phase = AGame.Phase.ROLL
	g.roll_with(2, 2)
	g.players[q].stock = AGame.empty()
	g.players[q].stock[0] = 8
	_ok(g.bank_rate(q) == 2, "Pasch: der Fahrende Händler tauscht 2:1")
	g.bank_trade(q, 0, 1)
	g.bank_trade(q, 0, 1)
	_ok(g.bank_rate(q) == 4, "der Händler tauscht nur zweimal")
	_test_trade_port()


## Handelshafen der Hauptinsel: zufällige Küste, zufällige Art, je Seed gleich, im Nebel verborgen.
func _test_trade_port() -> void:
	var kinds := {}
	var spots := {}
	for s in 40:
		var g := _game(100 + s)
		var tp: Dictionary = g.board.trade_port
		_ok(not tp.is_empty(), "Seed %d: Handelshafen liegt auf der Karte" % (100 + s))
		if tp.is_empty():
			continue
		_ok(g.board.main_coast_edges().has(int(tp.edge)), "Handelshafen an der Küste der Hauptinsel")
		_ok(int(g.board.hexes[int(tp.land_hex)].island) == int(g.board.hexes[g.board.market_hex].island), "Hafenufer gehört zur Hauptinsel")
		_ok(not g.board.hexes[int(tp.sea_hex)].land, "Hafen zeigt aufs Meer")
		var res := int(tp.resource)
		_ok((res < 0 and int(tp.rate) == 3) or (res >= 0 and res < AGame.RAW and int(tp.rate) == 2), "Hafen 3:1 beliebig oder 2:1 je Rohstoff")
		kinds[res] = true
		spots[int(tp.edge)] = true
		var g2 := _game(100 + s)
		_ok(g2.board.trade_port.edge == tp.edge and g2.board.trade_port.resource == res, "gleicher Seed, gleicher Hafen")
	_ok(kinds.size() >= 4, "verschiedene Hafenarten über die Seeds (%d)" % kinds.size())
	_ok(spots.size() >= 6, "verschiedene Hafenplätze über die Seeds (%d)" % spots.size())
	# Zu Beginn liegt die Hauptinsel im Nebel, also auch der Hafen.
	var g := _game()
	_ok(not g.port_visible(), "Hafen zu Beginn im Nebel")
	var events: Array = []
	g.event.connect(func(kind: String, d: Dictionary): if kind == "revealed": events.append(d))
	var v: int = g.board.trade_port.vertices[0]
	g._reveal(0, v, true, 1)
	_ok(g.port_visible(), "Hafen erscheint beim Aufdecken")
	_ok(not events.is_empty() and bool(events[0].get("port", false)), "Aufdecken meldet den Hafen")
	# Kurs: Dorf am Hafen tauscht zum Hafenkurs, ohne Dorf gilt der Normalkurs.
	var p := 0
	for i in 4:
		if g.players[i].people != "handelsliga":
			p = i
	_to_main(g, p)
	var normal := g.bank_rate(p, 0)
	g.board.set_trade_port(int(g.board.trade_port.edge), 0, 2)
	_ok(g.bank_rate(p, 0) == normal, "ohne Dorf am Hafen gilt der Normalkurs")
	g.village[v] = p
	_ok(g.bank_rate(p, 0) == 2, "Dorf am 2:1-Holzhafen: Holz 2:1")
	_ok(g.bank_rate(p, 1) == normal, "2:1-Holzhafen hilft nicht bei Lehm")
	g.players[p].stock = AGame.empty()
	g.players[p].stock[0] = 2
	_ok(g.bank_trade(p, 0, 3) and g.players[p].stock[0] == 0 and g.players[p].stock[3] == 1, "Tausch über den Hafen")
	g.board.set_trade_port(int(g.board.trade_port.edge), -1, 3)
	_ok(g.bank_rate(p, 1) == mini(normal, 3) and g.bank_rate(p) == mini(normal, 3), "3:1-Hafen gilt für jeden Rohstoff")
	# Speichern und Laden behalten den Hafen.
	g.board.set_trade_port(int(g.board.trade_port.edge), 4, 2)
	var h := AGame.new()
	_ok(h.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g.to_dict()))) == "", "Laden mit Hafen")
	_ok(h.board.trade_port.edge == g.board.trade_port.edge and int(h.board.trade_port.resource) == 4 and int(h.board.trade_port.rate) == 2, "Hafen nach dem Laden gleich")
	_ok(h.has_port_village(p) and h.port_visible(), "Dorf am Hafen und Sichtbarkeit nach dem Laden")
	# Computergegner tauschen über den Hafen, wenn er günstiger ist.
	var bot := ABot.new()
	h.players[p].stock = AGame.empty()
	h.players[p].stock[4] = 2
	var need := AGame.empty()
	need[3] = 1
	_ok(bot._trade_for(h, p, need, {"reserve": AGame.empty()}), "Computergegner tauscht über den Hafen")
	_ok(h.players[p].stock[4] == 0 and h.players[p].stock[3] == 1, "Computergegner zahlt den Hafenkurs 2:1")


func _test_monument() -> void:
	var g := _game()
	for p in 4:
		_to_main(g, p)
		g.players[p].stock = AGame.empty()
		_ok(not g.can_build_monument(p), "ohne Waren kein Monument")
	var p := 0
	for i in 4:
		if g.players[i].people == "waldlaeufer":
			p = i
	_to_main(g, p)
	_rich(g, p)
	_ok(g.build_monument(p) and g.players[p].monument == 1, "Stufe 1")
	_ok(not g.can_build_monument(p), "Stufe 2 der Waldläufer braucht Gebäude auf 5 Feldern")
	# Gebäude auf 5 Feldern herstellen.
	for hi in g.board.islands[g.players[p].home].hexes:
		if g.free_slot(p, hi) >= 0:
			g.slots[hi][g.free_slot(p, hi)] = {"owner": p, "kind": "prod", "level": 1, "ware": g.board.hex_res(hi), "paused": false}
	_ok(g.need_value(p, "built_hexes") >= 5, "Gebäude auf 5 Feldern")
	_rich(g, p)
	_ok(g.build_monument(p), "Stufe 2")
	_rich(g, p)
	_ok(g.build_monument(p), "Stufe 3")
	_ok(g.phase == AGame.Phase.GAME_OVER and g.winner == p, "wer Stufe 3 baut, gewinnt sofort")


func _test_bots() -> void:
	var r := Sim.run_games(12, 3, 4)
	_ok(r.errors.is_empty(), "12 Partien mit Computern ohne Fehler: " + str(r.errors))
	_ok(r.finished == 12, "jede Partie hat einen Sieger")
	var r3 := Sim.run_games(4, 5, 3)
	_ok(r3.errors.is_empty() and r3.finished == 4, "Partien zu dritt enden")
	var r2 := Sim.run_games(4, 9, 2)
	_ok(r2.errors.is_empty() and r2.finished == 4, "Partien zu zweit enden")


func _test_save() -> void:
	# Eine Partie halb spielen, über JSON speichern und laden: der Rest läuft gleich weiter.
	var cfg := AGame.load_config()
	var g := _game(21)
	var bot := ABot.new(4)
	while g.turn < 40 and g.phase != AGame.Phase.GAME_OVER:
		bot.step(g)
	var text := JSON.stringify(g.to_dict())
	var g2 := AGame.new()
	var err := g2.from_dict(cfg, JSON.parse_string(text))
	_ok(err == "", "Spielstand lädt: " + err)
	_ok(JSON.stringify(g2.to_dict()) == text, "geladener Spielstand ist gleich dem gespeicherten")
	var bot_a := ABot.new(9)
	var bot_b := ABot.new(9)
	for i in 400:
		if g.phase == AGame.Phase.GAME_OVER:
			break
		bot_a.step(g)
		bot_b.step(g2)
	_ok(JSON.stringify(g.to_dict()) == JSON.stringify(g2.to_dict()), "nach dem Laden läuft die Partie gleich weiter")
	var g3 := AGame.new()
	_ok(g3.from_dict(cfg, {"mode": "klassisch"}) != "", "fremder Spielstand wird abgelehnt")


func _test_player_trade() -> void:
	var g := _game()
	_to_main(g, 0)
	for p in 4:
		g.players[p].stock = AGame.empty()
	g.players[0].stock[0] = 2
	g.players[1].stock[6] = 1
	var give := AGame.empty()
	give[0] = 2
	var get := AGame.empty()
	get[6] = 1
	_ok(g.player_trade(0, give, 1, get), "Tausch zwischen Spielern")
	_ok(g.players[0].stock[6] == 1 and g.players[1].stock[0] == 2 and g.players[0].stock[0] == 0, "Güter wechseln den Besitzer")
	_ok(not g.can_player_trade(0, give, 1, get), "ohne Güter kein Tausch")
	_ok(not g.can_player_trade(1, get, 0, give), "getauscht wird nur im Zug des aktiven Spielers")


## Computer antworten fair: geschenkt gibt es nichts, Dringendes zählt mehr, Gegenvorschläge nähme er selbst an.
func _test_trade_answers() -> void:
	var g := _game()
	var bot := ABot.new()
	_to_main(g, 0)
	_rich(g, 0, 6)
	g.players[1].stock = [0, 0, 0, 5, 0, 1, 0, 0, 0, 0]
	var amounts := func(a: Dictionary) -> Array:
		var out := AGame.empty()
		for k in a:
			out[k] = a[k]
		return out
	_ok(not ATrade.verdict(g, bot, 1, 0, amounts.call({0: 1}), amounts.call({3: 3})).yes, "1 gegen 3 lehnt er ab")
	_ok(not ATrade.verdict(g, bot, 1, 0, amounts.call({0: 1}), amounts.call({5: 1})).yes, "1 Rohstoff gegen 1 Ware lehnt er ab")
	var yes := 0
	for give in 5:
		for get in [3]:
			if give == get:
				continue
			var c := ATrade.find_counter(g, bot, 1, 0, amounts.call({give: 1}), amounts.call({get: 2}))
			if not c.is_empty():
				yes += 1
				_ok(ATrade.verdict(g, bot, 1, 0, c.give, c.want).yes, "Gegenvorschlag nähme er selbst an")
				_ok(g.can_player_trade(0, c.give, 1, c.want), "Gegenvorschlag ist bezahlbar")
				_ok(ATrade._cost(c.give) >= ATrade._cost(c.want), "Gegenvorschlag verschenkt nichts")
	_ok(yes > 0, "es gibt Gegenvorschläge")
	g.players[0].monument = g.monument_stages(0) - 1
	_ok(not ATrade.verdict(g, bot, 1, 0, amounts.call({0: 6, 1: 6}), amounts.call({5: 1})).yes, "keine Waren kurz vor dem Sieg")
	# Händler da, aber bewusst zum normalen Kurs getauscht: seine Tausche bleiben.
	g.merchant_left = 2
	var stock: int = g.players[0].stock[0]
	_ok(g.bank_trade(0, 0, 1, false) and g.merchant_left == 2, "normaler Kurs verbraucht keinen Händler-Tausch")
	_ok(stock - int(g.players[0].stock[0]) == g.base_rate(0, 0), "normaler Kurs bezahlt")
