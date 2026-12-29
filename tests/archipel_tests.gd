extends SceneTree
## Regeltests für den Testmodus Archipel. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/archipel_tests.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const ATrade = preload("res://scripts/archipel/a_trade_ai.gd")
const Sim = preload("res://tests/archipel_sim.gd")
const ShipLines = preload("res://tests/ship_lines.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _fails := 0
var _checks := 0


const MonumentSite = preload("res://scripts/archipel/a_monument_site.gd")


const ErrorGuard = preload("res://tests/error_guard.gd")


func _initialize() -> void:
	ErrorGuard.install()
	# Die langsamen zuerst, abwechselnd: so teilen sich --teil=0/2 und 1/2 die Zeit etwa hälftig.
	var tests: Array[String] = [
		"_test_sealanes_a", "_test_sealanes_b", "_test_sealanes_sliced", "_test_fleet", "_test_bots",
		"_test_map", "_test_start", "_test_yield_and_fleiss", "_test_build_rules",
		"_test_workshops", "_test_sea", "_test_monument_site",
		"_test_ship_lines", "_test_merchant_ship", "_test_storm",
		"_test_provision", "_test_purpose", "_test_trade", "_test_monument",
		"_test_tuning", "_test_save", "_test_save_edges", "_test_save_trial", "_test_player_trade",
		"_test_trade_answers", "_test_bot_thinker", "_test_rand_boxed_in",
	]
	# Teilmenge: -- --only=_test_a,_test_b; --failfast: nach dem ersten Fehler aufhören (tools/mutation.py); --zeit: Dauer je Test.
	# Teil K von N: -- --teil=K/N, jeder N-te Test ab K (tools/alle_tests.py startet die Teile zugleich).
	var failfast := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var only := arg.trim_prefix("--only=").split(",")
			tests.assign(tests.filter(func(t): return t in only))
		failfast = failfast or arg == "--failfast"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teil="):
			var k := int(arg.trim_prefix("--teil=").get_slice("/", 0))
			var n := maxi(1, int(arg.get_slice("/", 1)))
			var picked: Array[String] = []
			for i in tests.size():
				if i % n == k:
					picked.append(tests[i])
			tests = picked
	var timed := OS.get_cmdline_user_args().has("--zeit")
	var slow: Array = []
	for t in tests:
		var t0 := Time.get_ticks_msec()
		call(t)
		slow.append([Time.get_ticks_msec() - t0, t])
		if timed:
			print("ZEIT  %s (%d ms)" % [t, Time.get_ticks_msec() - t0])
		if failfast and (_fails > 0 or ErrorGuard._counter.count > 0):
			print("FAIL  ", t)
			break
	slow.sort_custom(func(a, b): return a[0] > b[0])
	print("Langsamste: ", ", ".join(slow.slice(0, 6).map(func(x): return "%s %.1f s" % [x[1], x[0] / 1000.0])))
	print("Archipel-Tests: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(ErrorGuard.code(_fails == 0))


func _ok(cond: bool, text: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("FEHLER: " + text)


## Baustelle des Monuments: mitten auf dem Heimatfeld, neben den Werkstätten, ohne ein Dorf oder ein Zahlenfeld zu
## berühren; je Stufe ein sparsames Netz.
func _test_monument_site() -> void:
	const Site = preload("res://scripts/archipel/a_monument_site.gd")
	const Extras = preload("res://scripts/archipel/a_extras.gd")
	for n in [2, 3, 4]:
		for sd in [1, 7, 11, 42]:
			var g := _game(sd, PEOPLES.slice(0, n))
			for p in n:
				var home := int(g.players[p].home)
				var hf := g.home_field(p)
				var at: Vector2 = Site.spot(g.board, home)
				_ok(Site.home_field(g.board, home) == hf and at.distance_to(g.board.hexes[hf].pos) < 0.2, "Baustelle liegt mitten auf dem Heimatfeld")
				for hi in g.board.hexes.size():
					if hi != hf and g.board.hexes[hi].land:
						_ok(at.distance_to(g.board.hexes[hi].pos) > 1.4, "Baustelle berührt kein Zahlenfeld")
				for v in g.board.vertices:
					_ok(at.distance_to(v.pos) > 0.7, "Baustelle hält Abstand zu jeder Dorf-Ecke")
				for i in AGame.RAW:
					var off: Vector2 = Extras.HOME_SLOTS[i]
					_ok(off.length() > Site.RADIUS + 0.1 and off.length() < 0.8, "Werkstatt %d steht neben dem Monument auf dem Heimatfeld" % i)
					for j in i:
						_ok(off.distance_to(Extras.HOME_SLOTS[j]) > 0.5, "Werkstätten stehen nicht ineinander")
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


## Je Seeweg genau eine Linie: von Liegeplatz zu Liegeplatz, übers Wasser, ohne Schleife und Knick, der Rumpf frei von Steg,
## Strand und fremden Liegeplätzen. Aus einem Hafen gehen mehrere Seewege zu allen anderen Inseln.
## Seewege in zwei Hälften (je drei Karten), damit die Teile von tools/alle_tests.py sie zugleich prüfen können.
func _test_sealanes_a() -> void:
	_test_sealanes([1, 3, 11])


func _test_sealanes_b() -> void:
	_test_sealanes([2, 7, 42])


## Im Browser läuft die Wegsuche in Stücken (Sealanes.until): dieselben Seewege wie am Stück.
func _test_sealanes_sliced() -> void:
	const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
	var g := _game(11)
	var coast := _coast(g)
	var isles: Array = coast.keys()
	var routes: Array = []
	for i in 3:
		routes.append([i % 2, isles[i + 1], coast[isles[0]][i], coast[isles[i + 1]][i]])
	var piers: Array = routes.map(func(r): return r[2]) + routes.map(func(r): return r[3])
	var whole := Sealanes.new()
	var parts := Sealanes.new()
	for l in [whole, parts]:
		l.setup(g.board)
		l.set_piers(piers, true)
	var want: Dictionary = await whole.lay(routes)
	var got := [null]
	var run := func(): got[0] = await parts.lay(routes)
	parts.until = 1  # hält an jeder Stelle an
	run.call()
	_ok(got[0] == null, "Suche in Stücken hält an")
	var steps := 0
	while got[0] == null and steps < 5000:
		parts.go.emit()
		steps += 1
	_ok(got[0] != null and steps > 100, "Suche in Stücken kommt an (%d Stücke)" % steps)
	for r in want:
		_ok(got[0][r].pts == want[r].pts and got[0][r].ends == want[r].ends and got[0][r].extra == want[r].extra,
			"Seeweg %s: in Stücken wie am Stück" % str(r))


func _test_sealanes(seeds: Array) -> void:
	const Sealanes = preload("res://scripts/archipel/a_sealanes.gd")
	var count := 0
	for sd in seeds:
		var g := _game(sd)
		var lanes := Sealanes.new()
		lanes.setup(g.board)
		for pl in g.players:
			lanes.blocks.append([MonumentSite.spot(g.board, int(pl.home)), MonumentSite.KEEP, -1])
		var coast := _coast(g)
		for home in coast:
			for turn in 3:
				var a: int = coast[home][(turn * 5 + sd) % coast[home].size()]
				var routes: Array = []
				for i in coast:
					if i != home and routes.size() < 5:
						routes.append([0, i, a, coast[i][(turn * 3 + home) % coast[i].size()]])
				var piers: Array = [a] + routes.map(func(r): return r[3])
				var built: Array = g.harbor.duplicate()
				for vi in g.harbor.size():
					if g.harbor[vi] and not piers.has(vi):
						piers.append(vi)
				for vi in piers:
					g.harbor[vi] = true
					_ok(lanes.land_dist(lanes.berth(vi)) >= 1.4, "Seed %d: Liegeplatz an Ecke %d frei" % [sd, vi])
				lanes.set_piers(piers, true)
				# Nur die Stege wechseln: Das Raster ist dasselbe wie frisch gerechnet.
				if turn == 0:
					var fresh := Sealanes.new()
					fresh.setup(g.board)
					fresh.blocks = lanes.blocks
					fresh.set_piers(piers, true)
					var same: bool = fresh._room == lanes._room
					for y in lanes._size.y:
						for x in lanes._size.x:
							var at := Vector2i(x, y)
							same = same and fresh._grid.is_point_solid(at) == lanes._grid.is_point_solid(at) \
								and fresh._grid.get_point_weight_scale(at) == lanes._grid.get_point_weight_scale(at)
					_ok(same, "Seed %d: Raster nach neuen Stegen wie frisch gerechnet" % sd)
				var laid: Dictionary = await lanes.lay(routes)
				var ends: Array = []
				for r in routes:
					ends.append_array(laid[r].ends)
				for i in ends.size():
					for j in i:
						_ok(ends[i].distance_to(ends[j]) > 0.6, "Seed %d: Liegeplätze getrennt" % sd)
				for at in lanes.spots(a, 3, ends, routes.map(func(r): return laid[r].pts)):
					_ok(lanes.land_dist(at) >= 1.4, "Seed %d: freies Schiff liegt auf dem Wasser" % sd)
				for r in routes:
					var name := "Seed %d: Linie %d-%d" % [sd, a, r[3]]
					var pts: PackedVector2Array = laid[r].pts
					_ok(pts.size() > 2 and laid[r].tracks.size() == 2, name + " gefunden")
					if pts.size() < 3:
						continue
					count += 1
					_ok(pts[0].distance_to(laid[r].ends[0]) < 0.01 and pts[-1].distance_to(laid[r].ends[1]) < 0.01, name + " reicht von Liegeplatz zu Liegeplatz")
					_ok(pts[0].distance_to(g.board.vertices[a].pos) < 4.6 and pts[-1].distance_to(g.board.vertices[r[3]].pos) < 4.6, name + " endet an den Stegen (%.2f)" % maxf(pts[0].distance_to(g.board.vertices[a].pos), pts[-1].distance_to(g.board.vertices[r[3]].pos)))
					var crossed := false
					var near := INF
					for i in pts.size():
						for j in range(i + 12, pts.size()):
							crossed = crossed or pts[i].distance_to(pts[j]) < 0.12
						for at in ends:
							if not laid[r].ends.has(at):
								near = minf(near, pts[i].distance_to(at))
					_ok(not crossed, name + " ohne Schleife")
					_ok(near > 0.36, name + " umfährt fremde Liegeplätze (%.2f)" % near)
					var low := INF
					var bend := 0.0
					var hit := 0
					var track = laid[r].tracks[1]
					for i in track.pts.size():
						var dir: Vector2 = track.dir(i * track.STEP)
						low = minf(low, lanes.land_dist(track.pts[i]))
						bend = maxf(bend, absf(dir.angle_to(track.dir((i + 4) * track.STEP))) / (4.0 * track.STEP))
						if i % 2 == 0 and ShipLines.hull_hits(g, track.pts[i], atan2(dir.x, dir.y), 1.38, 0.13):
							hit += 1
					_ok(low >= 1.3, name + " bleibt auf dem Wasser (%.2f)" % low)
					_ok(bend < 8.0, name + " ohne Knick (Halbmesser %.2f)" % (1.0 / bend))
					_ok(hit == 0, name + ": Rumpf frei (%d)" % hit)
				_ok((await lanes.lay(routes))[routes[0]].tracks[0] == laid[routes[0]].tracks[0], "Seeweg ist zwischengespeichert")
				g.harbor = built
	print("Seewege geprüft: %d" % count)


## Insel -> Küstenecken.
func _coast(g: AGame) -> Dictionary:
	var out := {}
	for vi in g.board.vertices.size():
		if g.board.vertices[vi].coastal:
			out.get_or_add(g.board.vertex_island[vi], []).append(vi)
	return out


## Schiffe pendeln von selbst ruhig auf ihrem Seeweg: hinüber, kurze Rast, zurück, ohne Land, Steg oder einander zu berühren.
func _test_fleet() -> void:
	const Fleet = preload("res://scripts/archipel/a_fleet.gd")
	# 12, 13, 17, 63: enge Karten, auf denen sich Schiffe früher streiften (alle 200 Seeds: tools/fleet_scan.gd).
	for sd in [1, 2, 3, 4, 5, 7, 11, 12, 13, 17, 42, 63]:
		var g := _game(sd)
		var coast := _coast(g)
		var islands: Array = coast.keys()
		for p in g.players.size():
			var home: int = g.players[p].home
			var v0 := _site(g, coast[home], p * 3 + sd)
			g.harbor[v0] = true
			g.village[v0] = p
			for k in 2:
				var to: int = islands[(islands.find(home) + 1 + k) % islands.size()]
				var v1 := _site(g, coast[to], p * 5 + k + sd)
				g.players[p].routes[to] = {"home_v": v0, "far_v": v1}
		var fleet := Fleet.new()
		fleet.setup(g, [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE])
		fleet.sync()
		_ok(fleet.ships.size() == 8, "Seed %d: je Seeweg genau ein Schiff (%d)" % [sd, fleet.ships.size()])
		_ok(fleet.ships.all(func(s): return not s.moving() and not s.out and s.pos.distance_to(s.berth()) < 0.01), "Seed %d: neue Schiffe liegen am Heimathafen" % sd)
		for i in fleet.ships.size():
			for j in i:
				var a = fleet.ships[i]
				var b = fleet.ships[j]
				_ok(Fleet._apart(a.pos, a.heading() * Fleet.HALF, b.pos, b.heading() * Fleet.HALF) > 0.28, "Seed %d: Liegeplätze getrennt" % sd)
		var touch := 0
		var looks := 0
		var low := INF
		var clip := 0
		var fast := 0.0
		var far := {}
		var back := {}
		for step in 180 * 30:
			if step == 20 * 30:  # mitten im Spiel: neuer Steg
				var v2 := _site(g, coast[g.players[3].home], sd + 1)
				g.harbor[v2] = true
				g.village[v2] = 3
				fleet.sync()
			fleet.advance(Fleet.DT)
			looks += 1
			if looks % 3 > 0:
				continue
			for i in fleet.ships.size():
				var a = fleet.ships[i]
				low = minf(low, fleet.lanes.land_dist(a.pos))
				fast = maxf(fast, a.v)
				if a.out and not a.moving():
					far[a.num] = true
				elif not a.out and not a.moving() and far.has(a.num):
					back[a.num] = true
				if a.moving() and ShipLines.hull_hits(g, a.pos, a.yaw, 1.38, 0.13):
					clip += 1
				for j in i:
					var b = fleet.ships[j]
					if (a.moving() or b.moving()) and Fleet._apart(a.pos, a.heading() * 0.25, b.pos, b.heading() * 0.25) < 0.2:
						touch += 1
		print("Flotte Seed %d: drüben %d, wieder daheim %d von %d, schnellstes %.2f, Land %.2f, Berührungen %d von %d, Rumpf %d" % [sd, far.size(), back.size(), fleet.ships.size(), fast, low, touch, looks / 3, clip])
		_ok(far.size() == fleet.ships.size(), "Seed %d: jedes Schiff fährt von selbst hinüber (%d)" % [sd, far.size()])
		_ok(back.size() == fleet.ships.size(), "Seed %d: jedes Schiff kommt von selbst zurück (%d)" % [sd, back.size()])
		_ok(fast <= 1.0, "Seed %d: ruhige Fahrt (%.2f Felder je Sekunde)" % [sd, fast])
		_ok(low >= 1.3, "Seed %d: kein Schiff fährt über Land (%.2f)" % [sd, low])
		# Nur in sehr engen Hafenbuchten schieben sich zwei kurz aneinander vorbei.
		_ok(touch <= looks / 300, "Seed %d: Schiffe überlappen höchstens ganz kurz (%d)" % [sd, touch])
		# Der Rumpf darf in einer engen Wende einzelne Bilder lang streifen (drei Minuten Pendeln, 1800 Blicke).
		_ok(clip <= 20, "Seed %d: kein Rumpf steckt in Steg oder Ufer (%d)" % [sd, clip])
		fleet.free()


## Computerpartien auf zufälligen Karten: Jedes Schiff bleibt auf seiner gezeichneten Linie, sie endet am Schiff, und kein
## Rumpf steckt in Land, Steg oder einem anderen Schiff (ship_lines.gd misst auf Wunsch viel mehr Karten).
func _test_ship_lines() -> void:
	var m := {}
	for i in 9:
		ShipLines.add(m, ShipLines.measure(200 + i, 2 + i % 3))
	print(ShipLines.text(m))
	_ok(m.lines > 10, "genug Seewege gemessen (%d)" % m.lines)
	_ok(m.sail > 0.0 and m.off_sail / m.sail < 0.02, "Schiffe pendeln auf ihrer Linie")
	_ok(m.max_gap_rest < 0.02, "Die Linie endet am liegenden Schiff (%.2f)" % m.max_gap_rest)
	_ok(m.dry == 0.0, "Linien bleiben auf dem Wasser")
	_ok(m.spin_over == 0.0 and m.spin_still == 0.0, "Schiffe drehen nur in Fahrt, nie auf der Stelle (%d, %d)" % [m.spin_over, m.spin_still])
	_ok(m.land_sail < m.sail * 0.002 and m.land_rest == 0.0, "Kein Rumpf an Land oder Steg (%d, %d)" % [m.land_sail, m.land_rest])
	_ok(m.touch < m.looks * 0.001 and m.touch_guest < m.looks * 0.004, "Schiffe fahren nicht durcheinander hindurch (%d, Händler %d)" % [m.touch, m.touch_guest])


## Der Händler: zügig vom Meer zum Hafen, längsseits neben dem Steg, nie in Land, Steg oder einem liegenden Schiff.
func _test_merchant_ship() -> void:
	const Merchant = preload("res://scripts/archipel/a_merchant.gd")
	const Extras = preload("res://scripts/archipel/a_extras.gd")
	var slow := 0.0
	var all := 0.0
	var calls := 0
	for sd in [1, 3, 7, 11, 42]:
		for p in 4:
			for build in [0, 1, 2]:  # ohne Hafen, freier Hafen, besetzter Hafen
				var g := _game(sd)
				if build == 0:
					for v in g.harbor.size():
						g.harbor[v] = g.harbor[v] and g.village[v] != p
				else:
					for v in g.villages_of(p):
						g.harbor[v] = g.harbor[v] or g.board.vertices[v].coastal
					if g.harbors_of(p).is_empty():
						var site := _site(g, _coast(g)[g.players[p].home], sd + p)
						g.village[site] = p
						g.harbor[site] = true
				var ex := Extras.new()
				ex.setup(g, [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE])
				ex.fleet.sync()
				var ports: Array = g.harbors_of(p)
				if build == 2:
					for v in ports:  # an jedem Steg liegt schon ein Frachter
						var s = ex.fleet._hire([] as Array[Extras.AFleet.Ship], p)
						s.pos = ex.lanes.berth(v)
						var d: Vector2 = ex.lanes.sea_dir(v)
						s.yaw = atan2(-d.y, d.x)
						s.port = v
						ex.fleet.held[v] = s
				var m := Merchant.new()
				m.setup(g, ex)
				g.current = p
				g.merchant_left = 2
				m.sync()
				_ok(m.player == p and m._ship != null, "Händler kommt")
				var ship = m._ship
				var what := "Seed %d Spieler %d Fall %d" % [sd, p, build]
				_ok(ship.track != null, what + ": Händler kommt übers Meer")
				_ok(ports.is_empty() or ports.any(func(v): return ex.lanes.berth(v).distance_to(ship.track.at(ship.track.length) if ship.track else ship.pos) < 1.5), what + ": Ziel ist der Hafen")
				var time := 0.0
				var hits := 0
				var near := INF
				for i in 400:
					ex.fleet.advance(1.0 / 60.0)
					if ship.track != null:
						time += 1.0 / 60.0
					if i == 300:
						g.merchant_left = 0
						m._clear()
					if i % 3 == 0 and ex.fleet.guests.has(ship):
						hits += 1 if ShipLines.hull_hits(g, ship.pos, ship.yaw, 1.3, 0.172) else 0
						for o in ex.fleet.ships:
							if build == 2 and o.pos != Vector2.INF:
								near = minf(near, ex.fleet._apart(ship.pos, ship.heading() * ship.half(), o.pos, o.heading() * o.half()))
					if i == 299:
						slow = maxf(slow, time)
						all += time
						_ok(ship.track == null, what + ": Händler hat angelegt")
				_ok(hits == 0, what + ": Händler frei von Steg und Land (%d)" % hits)
				_ok(near > 0.26, what + ": Händler frei von anderen Schiffen (%.2f)" % near)
				calls += 1
				m.free()
				ex.free()
	print("Händler: %d Ankünfte, im Mittel %.1f s, längste %.1f s" % [calls, all / calls, slow])
	_ok(slow < 3.5, "Händler ist zügig da (%.1f s)" % slow)


## Bauplatz ab Nummer n, der wie im Spiel nicht direkt neben einem anderen Hafen liegt.
func _site(g: AGame, coast: Array, n: int) -> int:
	for k in coast.size():
		var v: int = coast[(n + k) % coast.size()]
		var near := false
		for w in g.harbor.size():
			near = near or (g.harbor[w] and w != v and g.board.vertices[w].pos.distance_to(g.board.vertices[v].pos) < 1.2)
		if not near:
			return v
	return coast[n % coast.size()]


## Wofür ein Gut ist, folgt allein aus den Regeldaten: jede Ware hat für jedes Volk und jede Spielerzahl einen Zweck.
func _test_purpose() -> void:
	var Purpose = load("res://scripts/archipel/a_purpose.gd")
	for count in [2, 3, 4]:
		for first in PEOPLES:
			var order: Array = [first] + PEOPLES.filter(func(x): return x != first)
			var g := _game(11, order.slice(0, count))
			for stage in g.monument_stages(0):
				g.players[0].monument = stage
				var cost := g.monument_cost(0)
				var goal: Dictionary = Purpose.goal(g, 0)
				var marks: Array = Purpose.marks(g, 0)
				for good in AGame.GOODS:
					var uses: Array = Purpose.of(g, 0, good)
					_ok(not uses.is_empty(), "%s hat einen Zweck" % AGame.NAMES[good])
					var now := uses.filter(func(u): return bool(u.get("now", false)))
					_ok((cost[good] > 0) == (now.size() == 1), "%s: nächste Stufe genau dann genannt, wenn sie es kostet" % AGame.NAMES[good])
					_ok(goal.goods.any(func(e): return int(e.good) == good and int(e.need) == cost[good]) == (cost[good] > 0), "Ziel nennt %s" % AGame.NAMES[good])
					if good >= AGame.RAW:
						_ok((int(marks[good - AGame.RAW]) > 0) == (cost[good] > 0), "Zeichen an %s" % AGame.NAMES[good])
				_ok(not goal.ready, "leeres Lager: Stufe nicht bezahlbar")
				g.players[0].stock = cost
				_ok(bool(Purpose.goal(g, 0).ready) == g.need_ok(0, g.monument_stage_cfg(0, stage).get("need", {})), "volle Kosten: bereit, außer eine Bedingung fehlt")
				g.players[0].stock = AGame.empty()
			g.players[0].monument = g.monument_stages(0)
			_ok(Purpose.goal(g, 0).is_empty(), "fertiges Monument: kein Ziel")
	var h := _game()
	var kinds := func(good: int) -> Array: return Purpose.of(h, 0, good).map(func(u): return u.id)
	h.rules["ashlar_builds"] = 1
	_ok(kinds.call(9).has("extra_build"), "Bauaktion kommt aus den Regeln")
	h.rules["ashlar_builds"] = 0
	_ok(not kinds.call(9).has("extra_build"), "ohne Regel keine Bauaktion")
	_ok(kinds.call(5).has("sealane") and kinds.call(6).has("upgrade2"), "Baukosten kommen aus den Regeln")
	_ok(kinds.call(AGame.CLOTH).has("sealane") and kinds.call(AGame.BREAD).has("sealane"), "Tuch und Brot: weitere Seewege")
	_ok(not kinds.call(0).has("workshop_more") and kinds.call(0).count("workshop") == 1, "Aufpreise zählen zu ihrem Bau")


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
				_ok(isl.hexes.size() == 6, "Heimatinsel: Heimatfeld und 5 Zahlenfelder")
				var hf: int = g.board.home_field(isl.id)
				_ok(g.board.hexes[hf].terrain == g.board.HOME_TERRAIN and int(g.board.hexes[hf].number) == 0 and g.board.hex_res(hf) < 0, "Heimatfeld ohne Zahl und Rohstoff")
				for hi in isl.hexes:
					_ok(hi == hf or g.board.hex_dist(hi, hf) == 1, "alle Felder der Heimatinsel liegen am Heimatfeld")
				var res := {}
				for hi in isl.hexes:
					if g.board.hex_res(hi) >= 0:
						res[g.board.hex_res(hi)] = int(res.get(g.board.hex_res(hi), 0)) + 1
				_ok(not res.has(isl.missing), "der fehlende Rohstoff kommt zu Hause nicht vor")
				_ok(int(res.get(isl.strength, 0)) == 2, "die Stärke kommt doppelt vor")
			elif isl.kind == "islet":
				islets += 1
				var owner := int(isl.get("owner", -1))
				_ok(owner >= 0 and owner < count, "jede kleine Insel gehört einem Spieler")
				_ok(g.board.hex_res(isl.hexes[0]) == int(g.board.islands[g.players[owner].home].missing), "kleine Insel trägt den fehlenden Rohstoff ihres Spielers")
				_ok(g.own_islet(owner) == isl.id, "own_islet findet sie")
				for q in count:
					_ok(g.island_open(q, isl.id) == (q == owner), "nur ihr Spieler darf dort bauen")
				var near := false
				for hi in g.board.islands[g.players[owner].home].hexes:
					if g.board.hex_dist(hi, isl.hexes[0]) - 1 <= int(g.rules.get("range", 4)):
						near = true
				_ok(near, "die kleine Insel liegt in Reichweite der Heimat")
			elif isl.kind == "main":
				_ok(isl.hexes.size() == 1 + 3 * (count + 2), "Hauptinsel zu %d: Marktplatz und %d Felder" % [count, 3 * (count + 2)])
				var seen := {}
				for hi in isl.hexes:
					var n := int(g.board.hexes[hi].number)
					seen[n] = true
					_ok(hi == g.board.market_hex or (n >= 2 and n <= 12 and n != 7), "jedes Feld der Mitte hat eine Zahl")
					if n == 6 or n == 8:
						for other in isl.hexes:
							if other != hi and g.board.hex_dist(hi, other) == 1:
								_ok(not int(g.board.hexes[other].number) in [6, 8], "6 und 8 liegen nie nebeneinander")
				for n in [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]:
					_ok(seen.has(n), "zu %d: die Zahl %d kommt in der Mitte vor" % [count, n])
		_ok(homes == count, "je Spieler eine Heimatinsel")
		_ok(islets == count, "je Spieler eine kleine Insel")
		for hi in g.board.hexes.size():
			var h: Dictionary = g.board.hexes[hi]
			if h.kind in ["home", "islet"]:
				_ok(int(h.number) != 6 and int(h.number) != 8, "6 und 8 liegen nur auf der Hauptinsel")


func _test_start() -> void:
	var g := _game()
	for p in 4:
		_ok(g.villages_of(p).size() == 2, "Start mit 2 Dörfern")
		var roads := 0
		for ei in g.road.size():
			if g.road[ei] == p:
				roads += 1
		_ok(roads == 2, "Start mit 2 Wegen")
		var home: Dictionary = g.board.islands[g.players[p].home]
		var fields := g.fields_of(p)
		_ok(fields.size() == 5 and fields.all(func(hi): return home.hexes.has(hi) and g.field_level(hi) == 1), "Start: alle 5 Felder der Heimat auf Stufe 1")
		var ws := g.workshops_of(p)
		_ok(ws.size() == 1 and int(ws[0].hex) == g.home_field(p) and int(ws[0].ware) == int(home.strength) and int(ws[0].slot) == int(home.strength), "Start: Werkstatt des starken Rohstoffs auf dem Heimatfeld")
		for v in g.villages_of(p):
			_ok(g.board.vertex_island[v] == g.players[p].home, "Startdörfer stehen auf der Heimatinsel")
		var sea: bool = g.players[p].people == "seefahrerbund"
		_ok(g.harbors_of(p).size() == (1 if sea else 0), "nur Seefahrer starten mit Hafen")
		_ok(g.players[p].routes.is_empty() and g.ship_count(p) == 0, "niemand startet mit Seeweg")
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
	var plus := int(g.rules.get("yield_bonus", 0))
	var steps: Array = g.rules.level_yield
	_ok(steps.map(func(x): return int(x)) == [1, 2, 4], "Grundertrag je Stufe 1/2/4")
	var p := 0
	for i in 4:
		if g.players[i].people == "bergvolk":
			p = i
	var hi: int = g.fields_of(p)[0]
	var number := int(g.board.hexes[hi].number)
	var good := g.board.hex_res(hi)
	var twins := g.fields_of(p).filter(func(x): return int(g.board.hexes[x].number) == number and g.board.hex_res(x) == good).size()
	for q in 4:
		g.players[q].stock = AGame.empty()
	g.current = p
	g.phase = AGame.Phase.ROLL
	g.storm_hex = g.board.market_hex
	var a := mini(6, number - 1)
	_ok(g.roll_with(a, number - a), "würfeln geht")
	_ok(g.players[p].stock[good] == twins * (1 + plus), "Feld der Stufe 1 bringt %d bei seiner Zahl" % (1 + plus))
	_ok(g.phase == AGame.Phase.MAIN and g.builds_left == 3, "nach dem Würfeln: Bauphase mit 3 Bauaktionen")
	for lv in [2, 3]:
		g.slots[hi][AGame.CENTER_SLOT].level = lv
		_ok(g.field_yield(p, hi) == int(steps[lv - 1]) + plus, "Stufe %d bringt %d" % [lv, int(steps[lv - 1]) + plus])
		for q in 4:
			g.players[q].stock = AGame.empty()
		g._produce(number)
		_ok(g.players[p].stock[good] == g.field_yield(p, hi) + (twins - 1) * (1 + plus), "Ertrag der Stufe %d kommt an" % lv)
	# Nur die gewürfelte Zahl bringt Ertrag, auch auf Stufe 3.
	for q in 4:
		g.players[q].stock = AGame.empty()
	var beside := number + 1 if number + 1 != 7 and number < 12 else number - 1
	var also := g.fields_of(p).filter(func(x): return int(g.board.hexes[x].number) == beside and g.board.hex_res(x) == good).size()
	g.players[p].fleiss = 0
	g._produce(beside)
	_ok(g.players[p].stock[good] == also * (1 + plus), "die Zahl daneben bringt dem Feld nichts")
	# Waldläufer: eigene Waldfelder bringen 1 Holz mehr.
	var w := 0
	for i in 4:
		if g.players[i].people == "waldlaeufer":
			w = i
	for f in g.fields_of(w):
		var more := 1 if g.board.hex_res(f) == 0 else 0
		_ok(g.field_yield(w, f, 1) == 1 + plus + more and g.field_yield(w, f, 3) == 4 + plus + more, "Waldläufer: Wald bringt 1 mehr, anderes nicht")
	_ok(g.field_yield(p, g.fields_of(w)[0], 1) == 1 + plus, "der Vorteil gilt nur den Waldläufern")
	# Fleiß: dreimal leer ausgehen bringt einen Rohstoff.
	var g2 := _game()
	for q in 4:
		g2.players[q].stock = AGame.empty()
	for i in 3:
		g2._produce(2)
	var got := 0
	for q in 4:
		got += AGame.total(g2.players[q].stock)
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
	for w in AGame.RAW:
		if g.build_workshop(0, g.home_field(0), w):
			built += 1
	_ok(built == 3 and g.builds_left == 0, "höchstens 3 Bauaktionen je Zug")
	# Feldbesitz: Ein Dorf erschließt die freien Felder ringsum; ein Feld hat genau einen Besitzer.
	var g2 := _game()
	for p in 4:
		for hi in g2.board.islands[g2.players[p].home].hexes:
			_ok(hi == g2.home_field(p) or g2.field_owner(hi) == p, "Heimatfelder gehören ihrem Volk")
	_ok(g2.field_owner(g2.home_field(0)) < 0 and g2.field_owner(g2.board.market_hex) < 0 and g2.field_owner(-1) < 0, "Heimatfeld, Marktplatz und Meer haben keinen Besitzer")
	var main: Dictionary = g2.board.islands.filter(func(isl): return isl.kind == "main")[0]
	var spot := -1
	for vi in g2.island_vertices(main.id):
		if g2.board.land_hexes_of_vertex(vi).filter(func(hi): return g2.board.hex_res(hi) >= 0).size() == 3:
			spot = vi
	var near: Array = g2.board.land_hexes_of_vertex(spot)
	_ok(g2.claimable(1, spot).size() == 3, "freie Ecke der Mitte: drei Felder zu holen")
	var seen: Array = []
	g2.event.connect(func(kind: String, d: Dictionary): if kind == "claimed": seen.append(d))
	g2.village[spot] = 1
	_ok(g2._claim(1, spot).size() == 3 and near.all(func(hi): return g2.field_owner(hi) == 1 and g2.field_level(hi) == 1), "Dorf erschließt seine Felder auf Stufe 1")
	_ok(seen.size() == 1 and int(seen[0].player) == 1 and (seen[0].hexes as Array).size() == 3, "Ereignis zum Erschließen")
	var next := -1
	for vi in g2.island_vertices(main.id):
		var own := g2.board.land_hexes_of_vertex(vi).filter(func(hi): return near.has(hi)).size()
		if vi != spot and own >= 1 and g2.claimable(0, vi).size() >= 1:
			next = vi
	_ok(next >= 0, "Ecke mit fremdem und freiem Feld gefunden")
	var free_before: Array = g2.claimable(0, next)
	g2.village[next] = 0
	g2._claim(0, next)
	_ok(near.all(func(hi): return g2.field_owner(hi) == 1) and free_before.all(func(hi): return g2.field_owner(hi) == 0), "ein zweites Dorf nimmt nur freie Felder, fremde bleiben")
	_ok(g2.need_value(1, "fields") == 8 and g2.fields_of(1).size() == 8, "Zahl der eigenen Felder")
	# Eigene kleine Insel: nur ihr Spieler darf hin.
	var islet := g2.own_islet(0)
	for vi in g2.island_vertices(islet):
		_ok(g2.claimable(1, vi).is_empty() and g2.claimable(0, vi).size() == 1, "kleine Insel: nur für ihren Spieler")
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
	# Ausbau: kostet Waren, hebt die Stufe bis 3, nur auf eigenen Feldern.
	var f: int = g3.fields_of(2)[0]
	var c := AGame.CENTER_SLOT
	_to_main(g3, 2)
	_ok(g3.upgrade_cost(2, f, c) == g3.cost_of("upgrade2", 2), "Stufe 2 kostet upgrade2")
	_ok(g3.upgrade(2, f, c) and g3.field_level(f) == 2, "Ausbau auf Stufe 2")
	_ok(g3.upgrade_cost(2, f, c) == g3.cost_of("upgrade3", 2), "Stufe 3 kostet upgrade3")
	_ok(g3.upgrade(2, f, c) and g3.field_level(f) == 3, "Ausbau auf Stufe 3")
	_to_main(g3, 2)
	_ok(not g3.can_upgrade(2, f, c), "über Stufe 3 geht es nicht")
	_ok(not g3.can_upgrade(2, g3.fields_of(1)[0], c), "fremdes Feld nicht ausbauen")
	_ok(not g3.can_upgrade(2, g3.home_field(2), g3.workshops_of(2)[0].slot), "Werkstätten haben keine Stufen")
	g3.players[2].stock = AGame.empty()
	_ok(not g3.can_upgrade(2, g3.fields_of(2)[1], c), "ohne Waren kein Ausbau")
	var c2 := g3.cost_of("upgrade2")
	_ok(c2[AGame.RAW + 1] == 2 and c2[4] == 1 and AGame.total(c2) == 3, "Stufe 2: 2 Ziegel und 1 Stein")
	var c3 := g3.cost_of("upgrade3")
	_ok(c3[AGame.RAW + 1] == 3 and c3[AGame.RAW] == 2 and c3[AGame.RAW + 4] == 2 and AGame.total(c3) == 7, "Stufe 3: 3 Ziegel, 2 Bretter, 2 Quader")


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
	var hf := g.home_field(0)
	var have: int = g.workshops_of(0)[0].ware
	# Bauen: nur auf dem eigenen Heimatfeld, je Ware eine; die erste kostet 1 Holz + 1 Stein, jede weitere 1 Holz mehr.
	var base := g.cost_of("workshop")
	_ok(base[0] == 1 and base[4] == 1 and AGame.total(base) == 2, "erste Werkstatt: 1 Holz und 1 Stein")
	_ok(g.workshop_cost(0)[0] == 2 and g.workshop_cost(0)[4] == 1, "zweite Werkstatt: 1 Holz mehr")
	_ok(not g.can_build_workshop(0, hf, have), "jede Werkstatt gibt es nur einmal")
	_ok(not g.can_build_workshop(0, g.fields_of(0)[0], 0), "keine Werkstatt auf einem Zahlenfeld")
	_ok(not g.can_build_workshop(0, g.home_field(1), 0), "keine Werkstatt auf fremdem Heimatfeld")
	_ok(not g.can_build_workshop(0, hf, AGame.CENTER_SLOT) and not g.can_build_workshop(0, hf, -1), "nur die fünf Plätze der Waren")
	var raw := (have + 1) % AGame.RAW
	var wood: int = g.players[0].stock[0]
	_ok(not g.has_workshop(0, raw) and g.build_workshop(0, hf, raw) and g.has_workshop(0, raw), "Werkstatt für eine zweite Ware")
	_ok(g.players[0].stock[0] == wood - 2 and g.workshop_cost(0)[0] == 3, "bezahlt, die dritte kostet 3 Holz")
	_ok(g.slots[hf][raw].kind == "work" and int(g.slots[hf][raw].ware) == raw, "Platz auf dem Heimatfeld = Ware")
	# Herstellen: so oft das Lager reicht, ohne Bauaktion, ohne Zugabe.
	var ws: Dictionary = g.workshops_of(0).filter(func(w): return int(w.ware) == raw)[0]
	g.players[0].stock[raw] = 7
	g.players[0].stock[AGame.RAW + raw] = 0
	var builds: int = g.builds_left
	_ok(g.crafts_possible(0) >= 3, "Herstellen ist nicht begrenzt")
	var recs: Array = []
	for i in 3:
		recs.append(g.craft(0, ws.hex, ws.slot, raw))
	_ok(recs.all(func(r): return not r.is_empty() and int(r.made) == 1 and int(r.bonus) == 0), "dreimal: je 2 Rohstoffe werden 1 Ware")
	_ok(g.players[0].stock[AGame.RAW + raw] == 3 and g.players[0].stock[raw] == 1, "Lager nach der Herstellung")
	_ok(g.builds_left == builds, "Herstellen kostet keine Bauaktion")
	_ok(g.craft_block(0, ws.hex, ws.slot, raw) == "raw", "zu wenig Rohstoff")
	# Rückgängig stellt alles wieder her.
	_ok(g.uncraft(recs[2]) and g.players[0].stock[AGame.RAW + raw] == 2 and g.players[0].stock[raw] == 3, "letzte Herstellung rückgängig")
	# Jede Werkstatt stellt nur ihre Ware her.
	var other := (raw + 1) % AGame.RAW
	g.players[0].stock[other] = 6
	_ok(g.craft_block(0, ws.hex, ws.slot, other) == "ware" and g.craft(0, ws.hex, ws.slot, other).is_empty(), "andere Ware: geht hier nicht")
	var done: Array = []
	_ok(not g.craft_best(0, raw, done).is_empty() and done.size() == 1, "Werkbank findet die passende Werkstatt")
	var none: int = range(AGame.RAW).filter(func(r): return not g.has_workshop(0, r))[0]
	g.players[0].stock[none] = 6
	_ok(g.craft_best(0, none, done).is_empty() and done.size() == 1, "ohne Werkstatt keine Ware")
	g.players[0].stock[raw] = 6
	g.players[0].stock[AGame.RAW + raw] = 12
	_ok(g.craft_block(0, ws.hex, ws.slot, raw) == "full", "volles Lager")
	g.players[0].stock[AGame.RAW + raw] = 0
	# Am Zugende geschieht nichts von selbst; außerhalb des eigenen Zugs keine Herstellung.
	var wares_before: Array = g.players[0].stock.slice(AGame.RAW)
	g.end_turn()
	_ok(g.players[0].stock.slice(AGame.RAW) == wares_before, "am Zugende stellt keine Werkstatt von selbst her")
	_ok(not g.can_craft(0, ws.hex, ws.slot, raw) and g.craft_block(0, ws.hex, ws.slot, raw) == "turn", "außerhalb des eigenen Zugs keine Herstellung")
	# Spielstand: Werkstätten und Felder bleiben.
	var g2 := AGame.new()
	_ok(g2.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g.to_dict()))) == "", "Spielstand lädt")
	_ok(g2.has_workshop(0, raw) and g2.has_workshop(0, have) and g2.fields_of(0) == g.fields_of(0), "Werkstätten und Felder nach dem Laden gleich")
	# Regelwert craft_limit begrenzt, wenn er gesetzt ist.
	g.current = 0
	g._start_main()
	g.rules["craft_limit"] = 1
	g.players[0].stock[raw] = 6
	_ok(not g.craft(0, ws.hex, ws.slot, raw).is_empty() and g.craft_block(0, ws.hex, ws.slot, raw) == "done", "craft_limit 1: eine Herstellung je Zug")
	g.rules["craft_limit"] = 0


func _test_sea() -> void:
	var g := _game()
	var p := 0
	for i in 4:
		if g.players[i].people == "waldlaeufer":
			p = i
	_to_main(g, p)
	_rich(g, p)
	_ok(g.sealane_targets(p).is_empty(), "ohne Hafen kein Seeweg")
	# Hafen an einem Küstendorf; der Nebel lichtet sich.
	var seen := g.visible.size()
	var coast := -1
	for v in g.villages_of(p):
		if g.board.vertices[v].coastal:
			coast = v
	_ok(coast >= 0, "ein Startdorf liegt an der Küste")
	_ok(g.build_harbor(p, coast), "Hafen am Küstendorf")
	_ok(g.visible.size() > seen, "der Hafen deckt Nebel auf")
	# Seeweg: nur in Reichweite, nur zu sichtbarer, freier Küste; dort entsteht ein Dorf mit Hafen.
	var targets := g.sealane_targets(p)
	_ok(not targets.is_empty(), "mit Hafen gibt es Ziele")
	var too_far := -1
	var foreign := -1
	for v in g.board.vertices.size():
		if g.board.vertex_island[v] < 0 or g.board.vertex_island[v] == g.players[p].home or not g.board.vertices[v].coastal:
			continue
		if g.board.sea_between(coast, v) > g.range_of(p):
			too_far = v
		var isl: Dictionary = g.board.islands[g.board.vertex_island[v]]
		if int(isl.get("owner", -1)) >= 0 and int(isl.owner) != p:
			foreign = v
	_ok(too_far >= 0 and not g.can_build_sealane(p, coast, too_far), "kein Seeweg außer Reichweite")
	_ok(foreign >= 0 and not targets.has(foreign) and not g.can_build_sealane(p, coast, foreign), "kein Seeweg zur kleinen Insel eines anderen")
	# Kosten: der erste nach costs.sealane, jeder weitere um costs.sealane_more teurer.
	var cost := g.sealane_cost(p)
	_ok(cost == g.cost_of("sealane"), "erster Seeweg: Grundkosten")
	var target := -1
	for v in targets:
		if g.board.vertex_island[v] == g.own_islet(p):
			target = v
	_ok(target >= 0, "die eigene kleine Insel ist erreichbar")
	if target < 0:
		return
	var island := g.board.vertex_island[target]
	var stock: Array = g.players[p].stock.duplicate()
	var builds := g.builds_left
	var events: Array = []
	g.event.connect(func(kind: String, d: Dictionary): events.append([kind, d]))
	g.players[p].stock = AGame.empty()
	_ok(not g.can_build_sealane(p, coast, target), "ohne Güter kein Seeweg")
	g.players[p].stock = stock.duplicate()
	_ok(g.build_sealane(p, int(targets[target]), target), "Seeweg gebaut")
	_ok(g.village[target] == p and g.harbor[target], "am Ziel stehen Dorf und Hafen")
	_ok(g.players[p].routes.has(island) and int(g.players[p].routes[island].far_v) == target and g.ship_count(p) == 1, "der Seeweg ist eingetragen")
	_ok(g.builds_left == builds - 1 and range(AGame.GOODS).all(func(i): return g.players[p].stock[i] == stock[i] - cost[i]), "eine Bauaktion und die Kosten")
	_ok(events.any(func(e): return e[0] == "built" and e[1].what == "sealane" and int(e[1].island) == island and int(e[1].vertex) == target), "Ereignis zum Seeweg")
	_ok(not g.sealane_targets(p).has(target) and not g.cross_spot_ok(p, coast, target), "kein zweiter Seeweg zur selben Insel")
	var more := g.cost_of("sealane_more")
	_ok(AGame.total(more) > 0 and range(AGame.GOODS).all(func(i): return g.sealane_cost(p)[i] == cost[i] + more[i]), "jeder weitere Seeweg kostet mehr")
	# Das Feld der Insel gehört jetzt dem Spieler, sein Ertrag kommt sofort ins Lager.
	var field: int = g.board.islands[island].hexes[0]
	_ok(g.field_owner(field) == p and g.field_level(field) == 1, "das Feld der Insel ist erschlossen")
	var good := g.board.hex_res(field)
	_ok(good == int(g.board.islands[g.players[p].home].missing), "es bringt den Rohstoff, der zu Hause fehlt")
	for q in 4:
		g.players[q].stock = AGame.empty()
	events.clear()
	g.storm_hex = g.board.market_hex
	g._produce(int(g.board.hexes[field].number))
	_ok(g.players[p].stock[good] >= g.field_yield(p, field), "Ertrag der Insel liegt sofort im Lager")
	var gains: Array = []
	for e in events:
		if e[0] == "yield":
			gains = e[1].gains
	var mine := gains.filter(func(x): return int(x.hex) == field)
	_ok(mine.size() == 1 and bool(mine[0].sea) and int(mine[0].island) == island and not bool(mine[0].depot) and int(mine[0].kept) == int(mine[0].n), "Ereignis nennt den Seeweg, nichts wartet im Hafen")
	_ok(gains.filter(func(x): return int(x.hex) != field and x.has("sea")).all(func(x): return not bool(x.sea)), "Erträge der Heimat fahren nicht über See")
	# Seefahrer: Seewege kosten 1 Brett weniger und reichen weiter.
	for q in 4:
		if g.players[q].people == "seefahrerbund":
			_ok(g.sealane_cost(q)[AGame.RAW] == g.cost_of("sealane")[AGame.RAW] - 1 and g.range_of(q) > g.range_of(p), "Seefahrer: günstiger und weiter")
	# Spielstand mit Seeweg.
	var copy := AGame.new()
	_ok(copy.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g.to_dict()))) == "" and copy.players[p].routes.has(island) and copy.field_owner(field) == p, "Seeweg steht im Spielstand")
	# Handelsposten auf fremder Heimatinsel: Gast und Gastgeber bekommen je vom Stärke-Rohstoff.
	var g2 := _game()
	var guest := 0
	var host := 1
	g2.players[guest].posts[g2.players[host].home] = true
	var isl2: Dictionary = g2.board.islands[g2.players[host].home]
	var number := 0
	for hi in isl2.hexes:
		if g2.board.hex_res(hi) == isl2.strength:
			number = int(g2.board.hexes[hi].number)
	for q in 4:
		g2.players[q].stock = AGame.empty()
	g2.storm_hex = g2.board.market_hex
	g2._produce(number)
	_ok(g2.players[guest].stock[isl2.strength] >= 1, "Handelsposten liefert dem Gast")
	# docs/reihenfolge.md: Handelsliga-Posten doppelt (nur ihre eigenen), Gastgeber je 1; Posten auf dem
	# Sturmfeld bringen niemandem etwas, auch dem Waldläufer nicht.
	var strength_hex := -1
	for hi in isl2.hexes:
		if g2.board.hex_res(hi) == isl2.strength:
			strength_hex = hi
	var wl := 2
	for storm_on in [false, true]:
		var g3 := _game()
		g3.players[guest].posts[g3.players[host].home] = true
		g3.players[wl].posts[g3.players[host].home] = true
		g3.storm_hex = strength_hex if storm_on else g3.board.market_hex
		var posts: Array = []
		g3.event.connect(func(k, d): if k == "yield": posts.append_array(d.gains.filter(func(x): return x.get("post", false))))
		g3._produce(number)
		var by := {}
		for x in posts:
			by[int(x.player)] = int(by.get(int(x.player), 0)) + int(x.n)
		if storm_on:
			_ok(posts.is_empty(), "Handelsposten auf dem Sturmfeld bringen niemandem etwas (auch Waldläufer nicht)")
		else:
			_ok(int(by.get(guest, 0)) == 2, "Handelsliga-Posten bringt doppelt")
			_ok(int(by.get(wl, 0)) == 1, "Waldläufer-Posten bringt einfach")
			_ok(int(by.get(host, 0)) == 2, "Gastgeber bekommt je Posten 1")


func _test_storm() -> void:
	var g := _game()
	g.current = 0
	g.phase = AGame.Phase.ROLL
	g.roll_with(3, 4)
	_ok(g.phase == AGame.Phase.STORM, "bei einer 7 wandert der Sturm")
	var targets := g.storm_targets()
	_ok(not targets.is_empty(), "der Sturm hat Ziele")
	_ok(not targets.has(g.storm_hex) and not g.move_storm(g.storm_hex), "der Sturm bleibt nicht liegen")
	var safe: Array = range(4).map(func(q): return g.home_field(q))
	for isl in g.board.islands:
		if int(isl.get("owner", -1)) >= 0:
			safe.append_array(isl.hexes)
	for hi in g.board.hexes.size():
		if hi != g.storm_hex:
			_ok(targets.has(hi) == (g.board.hexes[hi].land and g.visible.has(hi) and not safe.has(hi)), "Sturm auf jedes Landfeld ohne Nebel außer Heimatfeld und kleiner Insel (%d)" % hi)
	for q in 4:
		for hi in g.board.islands[g.players[q].home].hexes:
			_ok(targets.has(hi) == (hi != g.home_field(q)), "Heimatinsel von Spieler %d ist wählbar, ihr Heimatfeld nie" % q)
	for hi in safe:
		_ok(not g.move_storm(hi), "kein Sturm aufs Heimatfeld oder die kleine Insel")
	for land in [true, false]:
		for hi in g.board.hexes.size():
			if g.board.hexes[hi].land == land and not targets.has(hi) and hi != g.storm_hex:
				_ok(not g.move_storm(hi), "kein Sturm in den Nebel oder aufs Meer")
				break
	g.rules.storm_range = 2
	for hi in g.storm_targets():
		_ok(g.board.hex_dist(hi, g.storm_hex) <= 2, "Regelwert storm_range begrenzt die Reichweite")
	g.rules.storm_range = 0
	# Ein Spielstand mitten in der Sturmwahl lädt mit der neuen Reichweite.
	var loaded := AGame.new()
	_ok(loaded.from_dict(AGame.load_config(), g.to_dict()) == "" and loaded.storm_targets() == targets, "Sturmwahl nach dem Laden gleich")
	_ok(g.move_storm(g.fields_of(0)[0]) and g.phase == AGame.Phase.MAIN, "Sturm auf die eigene Heimatinsel, danach folgt die Bauphase")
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
		var b: Dictionary = g2.buildings_of(p).filter(func(x): return x.kind == "prod")[0]
		g2.storm_hex = b.hex
		g2.players[p].stock = AGame.empty()
		var others := 0
		for x in g2.buildings_of(p):
			if x.kind == "prod" and x.hex != b.hex and int(x.ware) == int(b.ware) and int(g2.board.hexes[x.hex].number) == int(g2.board.hexes[b.hex].number):
				others += 1
		var seen := [[]]
		var keep := func(kind: String, d: Dictionary) -> void:
			if kind == "yield":
				seen[0] = d.get("blocked", [])
		g2.event.connect(keep)
		g2._produce(int(g2.board.hexes[b.hex].number))
		g2.event.disconnect(keep)
		var got: int = g2.players[p].stock[b.ware]
		var mine: Array = seen[0].filter(func(e): return int(e.player) == p and int(e.hex) == int(b.hex))
		if g2.players[p].people == "waldlaeufer":
			_ok(got >= 1 and mine.is_empty(), "Waldläufer ernten auch im Sturm")
		else:
			_ok(not mine.is_empty() and int(mine[0].good) == int(b.ware), "Das Ereignis nennt, was der Sturm verhindert (Anzeige, A-03)")
			if others == 0:
				_ok(got == 0, "Feld im Sturm liefert nichts")
	# Alter Spielstand mit Sturm auf dem Meer: er liegt danach am Marktplatz.
	var old := g2.to_dict()
	for hi in g2.board.hexes.size():
		if not g2.board.hexes[hi].land:
			old.storm_hex = hi
	var g3 := AGame.new()
	_ok(g3.from_dict(AGame.load_config(), old) == "" and g3.storm_hex == g3.board.market_hex, "Sturm auf dem Meer aus altem Stand zieht zum Marktplatz")
	# Zwei volle Runden auf derselben Heimatinsel (auch mit Wechsel des Felds), dann zum Marktplatz.
	for n in [4, 2]:
		var g4 := _game(11, PEOPLES.slice(0, n))
		g4.phase = AGame.Phase.STORM
		var home: Array = g4.fields_of(1)
		g4.move_storm(home[0])
		g4.end_turn()
		for i in 2 * n:
			_ok(home.has(g4.storm_hex), "%d Spieler: Sturm liegt im Zug %d noch auf der Insel" % [n, i + 1])
			if i == 2:
				g4.phase = AGame.Phase.STORM
				g4.move_storm(home[1])
				var g5 := AGame.new()
				g5.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g4.to_dict())))
				_ok(g5.storm_turns == g4.storm_turns, "Sturmdauer steht im Spielstand")
			g4.phase = AGame.Phase.MAIN
			g4.end_turn()
		_ok(g4.storm_hex == g4.board.market_hex, "%d Spieler: nach 2 vollen Runden zieht der Sturm zum Marktplatz" % n)
	# Auf der Hauptinsel bleibt er liegen.
	var g6 := _game()
	for hi in g6.board.hexes.size():
		if g6.board.hexes[hi].kind == "main":
			g6.storm_hex = hi
	var lies := g6.storm_hex
	for i in 20:
		g6.phase = AGame.Phase.MAIN
		g6.end_turn()
	_ok(g6.storm_hex == lies, "auf der Hauptinsel bleibt der Sturm liegen")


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
	# Jedes Volk braucht über seine drei Stufen alle fünf Waren; die Listen der Völker unterscheiden sich.
	var lists := {}
	for p in 4:
		var sum := AGame.empty()
		for st in g.monument_stages(p):
			var c := g.monument_cost(p, st)
			_ok(AGame.total(c.slice(0, AGame.RAW)) == 0, "Monument kostet nur Waren")
			for i in AGame.GOODS:
				sum[i] += c[i]
		_ok(range(AGame.RAW, AGame.GOODS).all(func(i): return sum[i] > 0), "%s braucht alle fünf Waren" % g.players[p].people)
		lists[str(sum)] = true
	_ok(lists.size() == 4, "jedes Volk hat seine eigene Liste")
	var p := 0
	for i in 4:
		if g.players[i].people == "waldlaeufer":
			p = i
	_to_main(g, p)
	_rich(g, p)
	_ok(g.build_monument(p) and g.players[p].monument == 1, "Stufe 1")
	var want := int(g.monument_stage_cfg(p, 1).need.fields)
	_ok(want > g.fields_of(p).size() and not g.can_build_monument(p), "Stufe 2 der Waldläufer braucht %d eigene Felder" % want)
	for hi in g.board.hexes.size():
		if g.board.hexes[hi].kind == "main" and g.board.hex_res(hi) >= 0 and g.fields_of(p).size() < want:
			g.slots[hi][AGame.CENTER_SLOT] = g._field(p, hi)
	_ok(g.need_value(p, "fields") == want, "%d eigene Felder" % want)
	_rich(g, p)
	_ok(g.build_monument(p), "Stufe 2")
	_rich(g, p)
	_ok(g.build_monument(p), "Stufe 3")
	_ok(g.phase == AGame.Phase.GAME_OVER and g.winner == p, "wer Stufe 3 baut, gewinnt sofort")
	# Bergvolk: Stufe 2 braucht ein Feld auf Stufe 3.
	var g2 := _game()
	var b := 0
	for i in 4:
		if g2.players[i].people == "bergvolk":
			b = i
	_to_main(g2, b)
	_rich(g2, b)
	g2.build_monument(b)
	_rich(g2, b)
	_ok(not g2.can_build_monument(b), "Bergvolk: ohne Feld auf Stufe 3 keine Stufe 2")
	g2.slots[g2.fields_of(b)[0]][AGame.CENTER_SLOT].level = 3
	_ok(g2.need_value(b, "level3") == 1 and g2.can_build_monument(b), "Bergvolk: mit Feld auf Stufe 3 geht es")


func _test_bots() -> void:
	var r := Sim.run_games(12, 3, 4)
	_ok(r.errors.is_empty(), "12 Partien mit Computern ohne Fehler: " + str(r.errors))
	_ok(r.finished == 12, "jede Partie hat einen Sieger")
	var r3 := Sim.run_games(4, 5, 3)
	_ok(r3.errors.is_empty() and r3.finished == 4, "Partien zu dritt enden")
	var r2 := Sim.run_games(4, 9, 2)
	_ok(r2.errors.is_empty() and r2.finished == 4, "Partien zu zweit enden")


## Nachdenken im Hintergrund (a_bot_thinker.gd): dieselben Schritte, Ereignisse und derselbe Spielstand wie bot.step
## direkt, über ganze Partien zu viert und zu zweit.
func _test_bot_thinker() -> void:
	var Thinker = load("res://scripts/archipel/a_bot_thinker.gd")
	var cfg := AGame.load_config()
	for count in [4, 2]:
		var a := AGame.new()
		var b := AGame.new()
		a.setup(cfg, PEOPLES.slice(0, count), 777 + count)
		b.setup(cfg, PEOPLES.slice(0, count), 777 + count)
		var ba := ABot.new(5)
		var bb := ABot.new(5)
		var ea: Array = []
		var eb: Array = []
		a.event.connect(func(k, _d): ea.append(k))
		b.event.connect(func(k, _d): eb.append(k))
		var th = Thinker.new()
		var steps := 0
		var same := true
		while a.phase != AGame.Phase.GAME_OVER and steps < 20000 and same:
			steps += 1
			var ka := ba.step(a)
			th.start(bb, b)
			var kb: String = th.finish(b)
			same = ka == kb and ea == eb and JSON.stringify(a.to_dict()) == JSON.stringify(b.to_dict())
		_ok(b.phase == AGame.Phase.GAME_OVER, "Archipel-Partie mit Nachdenken im Hintergrund endet (%d Spieler)" % count)
		_ok(same, "Hintergrund-Bot spielt im Archipel gleich wie bot.step (%d Spieler, Schritt %d)" % [count, steps])
		var gone: WeakRef = weakref(th)
		th = null
		_ok(gone.get_ref() == null, "Archipel-Denker wird nach der Partie freigegeben (%d Spieler)" % count)


## Quader: einmal je Zug 1 Bauaktion mehr. Die alte Schiffsverwaltung (Proviant, Segel, Laderaum) gibt es nicht mehr.
func _test_provision() -> void:
	var g := _game(21)
	_to_main(g, 0)
	var stock: Array = g.players[0].stock
	stock.fill(5)
	var builds := g.builds_left
	_ok(g.extra_build(0) and g.builds_left == builds + 1 and stock[AGame.ASHLAR] == 4, "1 Quader gibt 1 Bauaktion")
	_ok(g.extra_build_block(0) == "used" and not g.extra_build(0), "Quader: nur einmal je Zug")
	g._start_main()
	_ok(g.extra_build_block(0) == "" and g.builds_left == 3, "Quader: im nächsten Zug wieder")
	stock[AGame.ASHLAR] = 0
	_ok(g.extra_build_block(0) == "ashlar", "Quader: ohne Quader nicht")
	_ok(g.extra_build_block(1) == "turn", "Quader: nur im eigenen Zug")
	_ok(not g.has_method("provision") and not g.has_method("set_sail") and not g.has_method("buy_ship") and not g.has_method("demolish"), "Proviant, Segel, Schiffskauf und Abriss gibt es nicht mehr")
	var seen := {}
	g.event.connect(func(kind, d): seen[kind] = d)
	for i in 8:
		g.phase = AGame.Phase.MAIN
		g.end_turn()
	_ok(not seen.has("ship_departed") and not seen.has("ship_arrived"), "keine Rundreisen mehr")


## Werte je Spielerzahl ("tuning"): zu viert unverändert, zu zweit und zu dritt nur die genannten Werte anders.
func _test_tuning() -> void:
	var base := AGame.load_config()
	var before := JSON.stringify(base)
	# Ohne eigenen Eintrag gelten die Grundwerte unverändert (seit #324 hat auch „zu viert“ einen kleinen Eintrag).
	for n in [2, 3, 4]:
		if not base.tuning.any(func(t): return int(t.players) == n):
			_ok(is_same(AGame.config_for(base, n), base), "zu %d ohne Eintrag: Grundwerte" % n)
	for t in base.tuning:
		var n := int(t.players)
		var g := _game(5, PEOPLES.slice(0, n))
		var fleiss: int = int(t.get("rules", {}).get("fleiss_for_resource", base.rules.fleiss_for_resource))
		_ok(not g.cfg.has("players") and int(g.rules.fleiss_for_resource) == fleiss, "zu %d: angepasste Regelwerte" % n)
		_ok(g.rules.stock_limit == base.rules.stock_limit and g.cfg.costs == base.costs, "zu %d: übrige Werte bleiben" % n)
		for id in base.monuments:
			_ok(g.cfg.monuments[id].stages.size() == 3 and g.cfg.monuments[id].stages[1].need == base.monuments[id].stages[1].need, "zu %d: Monument-Bedingungen bleiben" % n)
			for i in 3:
				var change: Dictionary = t.get("monuments", {}).get(id, {}).get("stages", {}).get(str(i), {}).get("cost", {})
				for good in AGame.KEYS:
					var want: int = int(change.get(good, base.monuments[id].stages[i].cost.get(good, 0)))
					_ok(int(g.cfg.monuments[id].stages[i].cost.get(good, 0)) == want and want <= int(base.rules.stock_limit), "zu %d: Kosten %s Stufe %d %s" % [n, id, i + 1, good])
	_ok(JSON.stringify(base) == before, "Anpassung ändert die Grundwerte nicht")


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
	# Stände aus der Zeit vor dem neuen Konzept: freundlich ablehnen, nichts halb laden.
	var old: Dictionary = JSON.parse_string(text)
	old.version = 1
	_ok(AGame.new().from_dict(cfg, old) == AGame.OLD_SAVE and AGame.OLD_SAVE.length() > 20, "alter Archipel-Spielstand wird mit Erklärung abgelehnt")
	old.erase("version")
	_ok(AGame.new().from_dict(cfg, old) == AGame.OLD_SAVE, "Stand ohne Versionsnummer ebenso")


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
	# Volles Lager: weder Bank noch Händler noch Mitspieler, auf beiden Seiten.
	var full := int(g.rules.stock_limit)
	g.players[0].stock = AGame.empty()
	g.players[1].stock = AGame.empty()
	g.players[0].stock[0] = 8
	g.players[1].stock[6] = 2
	g.players[1].stock[0] = full - 1
	_ok(not g.can_player_trade(0, give, 1, get), "Mitspieler hat nur für 1 Platz: kein Tausch über 2")
	g.players[1].stock[0] = full - 2
	_ok(g.can_player_trade(0, give, 1, get), "2 passen genau")
	g.players[0].stock[6] = full
	_ok(not g.player_trade(0, give, 1, get) and g.players[0].stock[0] == 8, "eigenes Lager voll: kein Tausch, nichts bezahlt")
	g.players[0].stock[1] = full
	g.merchant_left = 2
	_ok(not g.bank_trade(0, 0, 1) and not g.bank_trade(0, 0, 1, false) and g.players[0].stock[0] == 8 and g.merchant_left == 2, "Bank und Händler: kein Tausch in ein volles Lager")
	g.players[0].stock[1] = full - 1
	_ok(g.bank_trade(0, 0, 1) and g.players[0].stock[1] == full, "das letzte freie Fach geht noch")
	# Computer lehnen ab, wenn es bei einem von beiden nicht passt.
	var one := AGame.empty()
	one[1] = 1
	g.players[1].stock = AGame.empty()
	g.players[1].stock[0] = full
	_ok(not ATrade.verdict(g, ABot.new(1), 1, 0, give, one).yes, "Computer nimmt nichts, wofür er keinen Platz hat")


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


## Randfälle beim Speichern: gleicher Wurf nach dem Laden (auch im Flug gespeichert), Sicherung, Wiederherstellung
## nach Absturz, beschädigte, leere, abgeschnittene und neuere Dateien (kein Skriptfehler, Datei bleibt erhalten).
## Der Probelauf beim Speichern behält die Karte und setzt nur den Stand neu ein: Er urteilt wie eine frisch gebaute
## Partie, auch gleich nach einem beschädigten Stand.
func _test_save_trial() -> void:
	var cfg := AGame.load_config()
	ASave._trial = null
	var kept: AGame = null
	for sd in [33, 34]:
		var g := _game(sd)
		var bot := ABot.new(6)
		var saves := 0
		while g.turn < 14 and g.phase != AGame.Phase.GAME_OVER:
			var turn: int = g.turn
			while g.turn == turn and g.phase != AGame.Phase.GAME_OVER:
				bot.step(g)
			var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
			var fresh := AGame.new()
			var err := fresh.from_dict(cfg, d)
			_ok(ASave._trial_error(d) == err and err == "", "Probelauf: heiler Stand (Zug %d)" % g.turn)
			_ok(JSON.stringify(ASave._trial.to_dict()) == JSON.stringify(fresh.to_dict()), "Probelauf: gleicher Stand wie frisch gebaut (Zug %d)" % g.turn)
			_ok(saves == 0 or ASave._trial == kept, "Probelauf: dieselbe Karte wird nicht neu gebaut")
			kept = ASave._trial
			saves += 1
			for bad in [["village", []], ["slots", null], ["current", 9], ["phase", -1], ["road", [1]], ["mode", "x"], ["players", [1, 2]],
					["seed", "x"], ["version", 0]]:
				var broken := d.duplicate(true)
				broken[bad[0]] = bad[1]
				var want := AGame.new().from_dict(cfg, broken)
				_ok(want != "" and ASave._trial_error(broken) == want, "Probelauf: beschädigt (%s) fällt auf" % bad[0])
	ASave._trial = null


func _test_save_edges() -> void:
	var cfg := AGame.load_config()
	var g := _game(33)
	var bot := ABot.new(6)
	while g.turn < 12 and g.phase != AGame.Phase.GAME_OVER:
		bot.step(g)
	while g.phase != AGame.Phase.ROLL:
		bot.step(g)
	# speichern → würfeln → laden → würfeln = gleich.
	var saved := JSON.stringify(g.to_dict())
	g.roll()
	var first: Array = g.dice.duplicate()
	var after := JSON.stringify(g.to_dict())
	var g2 := AGame.new()
	_ok(g2.from_dict(cfg, JSON.parse_string(saved)) == "", "Würfel: Stand vor dem Wurf lädt")
	g2.roll()
	_ok(g2.dice == first and JSON.stringify(g2.to_dict()) == after, "Würfel: nach dem Laden derselbe Wurf und Ertrag")
	# Im Flug gespeichert: Die Augen stehen fest und gelten auch nach dem Laden.
	var g3 := AGame.new()
	g3.from_dict(cfg, JSON.parse_string(saved))
	var flying: Array = g3.draw_dice()
	_ok(g3.draw_dice() == flying, "Würfel: gezogener Wurf bleibt bis zur Landung")
	var g4 := AGame.new()
	_ok(g4.from_dict(cfg, JSON.parse_string(JSON.stringify(g3.to_dict()))) == "" and g4.draw_dice() == flying,
		"Würfel: im Flug gespeichert, nach dem Laden dieselben Augen")
	g4.roll()
	_ok(g4.dice == first and g4.to_dict().pending_dice.is_empty(), "Würfel: Landung verbraucht den gezogenen Wurf")
	_ok(not NetArchipel.fields().has("_pending_dice") and not NetArchipel.actions().has("draw_dice"),
		"Würfel: der gezogene Wurf geht nie an Gäste")
	# Dateien: Sicherung, Wiederherstellung, Beschädigungen.
	var old_dir: String = ASave.dir
	ASave.dir = "user://archipel_save_edges_%d" % OS.get_process_id()
	ASave.delete()
	var p: String = ASave.path()
	var seats: Array = []
	for i in g.players.size():
		seats.append({"people": g.players[i].people, "bot": i > 0})
	var state_a := g.to_dict()
	_ok(ASave.write(state_a, seats, {}, 5, {}, false, "123") == "", "Datei: gespeichert")
	_ok(ASave.info().status == "ok" and str(ASave.read().get("bot_state", "")) == "123", "Datei: lesbar, Zufall des Computers dabei")
	g.roll()
	var state_b := g.to_dict()
	ASave.write(state_b, seats, {}, 5)
	_ok(FileAccess.file_exists(p + ".bak"), "Datei: Sicherung des vorherigen Stands")
	var good := FileAccess.get_file_as_string(p)
	var turn_of := func() -> String: return str((ASave.read().get("state", {}).get("dice", []) as Array).map(func(v): return int(v)))
	for bad in ["", "{ Müll", good.left(good.length() / 2), "[1, 2, 3]"]:
		_put(p, bad)
		var inf := ASave.info()
		_ok(inf.status == "ok" and inf.recovered and turn_of.call() == str(state_a.dice), "Datei: beschädigt (%d Zeichen) → Sicherung" % bad.length())
	DirAccess.remove_absolute(p + ".bak")
	_put(p, "{ Müll")
	_ok(ASave.info().status == "broken" and ASave.read().is_empty() and ASave.message() != "" and ASave.exists(),
		"Datei: ohne Sicherung beschädigt gemeldet, nicht stumm leer")
	_ok(ASave.write(state_b, seats, {}, 5) == "" and FileAccess.get_file_as_string(p + ".broken") == "{ Müll", "Datei: beschädigte Datei beiseitegelegt, nicht überschrieben")
	_ok(not FileAccess.file_exists(p + ".bak"), "Datei: beschädigte Datei wird keine Sicherung")
	# Absturz zwischen den Umbenennungen: nur die Zwischendatei.
	DirAccess.rename_absolute(p, p + ".tmp")
	_ok(ASave.info().status == "ok" and not ASave.info().recovered, "Datei: Zwischendatei nach Absturz geladen")
	DirAccess.rename_absolute(p + ".tmp", p)
	# Neuere Fassung (Hülle oder Zustand), ältere Regeln.
	var doc: Dictionary = JSON.parse_string(good)
	doc.version = ASave.VERSION + 1
	_put(p, JSON.stringify(doc))
	_ok(ASave.info().status == "newer" and ASave.message() != "", "Datei: neuere Spielversion gemeldet")
	doc = JSON.parse_string(good)
	doc.state.version = AGame.SAVE_VERSION + 1
	_put(p, JSON.stringify(doc))
	_ok(ASave.info().status == "newer", "Datei: Zustand aus neuerer Version gemeldet")
	doc.state.version = AGame.SAVE_VERSION - 1
	_put(p, JSON.stringify(doc))
	_ok(ASave.outdated() and ASave.message() != "", "Datei: alte Regeln gemeldet")
	# Sturm außerhalb des Bretts: zieht zum Marktplatz (wie bei älteren Ständen auf dem Meer).
	doc = JSON.parse_string(good)
	doc.state.storm_hex = 99999
	_put(p, JSON.stringify(doc))
	_ok(ASave.info().status == "ok", "Datei: Sturm außerhalb des Bretts wird geheilt")
	# Von Hand verändert: falsche Typen, Werte außerhalb des Bretts.
	var breaks := [
		func(d): d.state.players[0] = 5,
		func(d): d.state.players = [d.state.players[0]],
		func(d): d.state.current = 7,
		func(d): d.state.slots[0] = "x",
		func(d): d.state.slots[0][0] = {"owner": 0},
		func(d): d.state.players[0].stock = [1, 2],
		func(d): d.state.players[0].routes = {"3": 4},
		func(d): d.state.rng_state = 5,
		func(d): d.seats = [1, 2],
		func(d): d.state.village = "x",
	]
	for i in breaks.size():
		doc = JSON.parse_string(good)
		breaks[i].call(doc)
		_put(p, JSON.stringify(doc))
		_ok(ASave.info().status == "broken", "Datei: verändert (%d) → beschädigt" % i)
	DirAccess.remove_absolute(p + ".broken")
	_check_save_later(state_a, state_b, seats, p)
	ASave.delete()
	_ok(not ASave.exists() and FileAccess.file_exists(p + ".broken"), "Datei: Partie zu Ende löscht den Stand, die beiseitegelegte Datei bleibt")
	DirAccess.remove_absolute(p + ".broken")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ASave.dir))
	ASave.dir = old_dir


## Speichern über mehrere Bilder: Geschrieben wird der Augenblick des Aufrufs, mit denselben Regeln wie sofort.
func _check_save_later(state_a: Dictionary, state_b: Dictionary, seats: Array, p: String) -> void:
	var plain := func(file: String) -> Dictionary:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		d.erase("saved_at")
		return d
	var options := {"speed": "fast"}
	var stats := {"rolls": [1, 2], "gained": [3]}
	ASave.delete()
	ASave.write(state_b, seats, options, 5, stats, false, "9")
	var want: Dictionary = plain.call(p)
	ASave.delete()
	ASave.write(state_a, seats, options, 5)
	var before: Dictionary = plain.call(p)
	ASave.write_later(state_b, seats, options, 5, stats, false, "9")
	options.speed = "slow"
	stats.rolls[0] = 99
	_ok(ASave.busy() and plain.call(p) == before, "Später speichern: der Aufruf selbst schreibt noch nichts")
	var frames := 0
	while ASave.busy() and frames < 50:
		ASave.advance()
		frames += 1
	_ok(frames > 1 and plain.call(p) == want, "Später speichern: gleiche Datei wie sofort, Stand des Aufrufs")
	_ok(plain.call(p + ".bak") == before, "Später speichern: der vorige Stand ist die Sicherung")
	_put(p, "{ kaputt")
	ASave.write_later(state_b, seats, {}, 5)
	_ok(ASave.read().get("options", {"x": 1}) == {}, "Später speichern: Lesen wartet darauf")
	_ok(FileAccess.file_exists(p + ".broken") and plain.call(p + ".bak") == before,
		"Später speichern: Beschädigtes liegt beiseite, die Sicherung bleibt")
	ASave.write_later(state_a, seats, {}, 5)
	ASave.write_later(state_b, seats, {}, 6)
	ASave.finish()
	_ok(int(plain.call(p).bot_seed) == 6 and int(plain.call(p + ".bak").bot_seed) == 5, "Später speichern: Reihenfolge bleibt")
	ASave.write_later(state_a, seats, {}, 5)
	ASave.delete()
	_ok(not ASave.busy() and not FileAccess.file_exists(p), "Später speichern: Löschen gilt auch dafür")
	ASave.write_later(state_a, seats, {}, 5)
	_ok(ASave.exists(), "Später speichern: der erste Stand zählt sofort als vorhanden")


func _put(file: String, text: String) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Randfall: eingebaut (kein Wegstück und kein Dorfplatz frei). Die Kacheln sagen warum, der Computer beendet
## seinen Zug ohne Endlos-Versuch. Einen gemeinsamen Vorrat und Figurenlimits gibt es im Archipel nicht (jeder hat
## sein eigenes Lager mit Obergrenze), einen Längsten Handelsweg auch nicht.
func _test_rand_boxed_in() -> void:
	const ABuild = preload("res://scripts/archipel/a_build.gd")
	for p in [0, 2]:
		var g := _game(13)
		_to_main(g, p)
		_rich(g, p)
		var other: int = (p + 1) % 4
		for _r in 12:
			var roads := g.legal_roads(p)
			var spots := g.legal_villages(p)
			if roads.is_empty() and spots.is_empty():
				break
			for ei in roads:
				g.road[ei] = other
			for vi in spots:
				g.village[vi] = other
		_ok(g.legal_roads(p).is_empty() and g.legal_villages(p).is_empty(), "Spieler %d eingebaut" % p)
		var build = ABuild.new({"game": g})
		_ok(build.reason("road") == "kein Wegstück frei", "Weg-Kachel: kein Wegstück frei (%s)" % build.reason("road"))
		_ok(build.reason("village") == "kein freier Platz", "Dorf-Kachel: kein freier Platz statt „erst Weg bauen“ (%s)" % build.reason("village"))
		var bot := ABot.new(3)
		var steps := 0
		var kind := ""
		while steps < 80:
			steps += 1
			kind = bot.step(g)
			if kind == "end" or kind == "over":
				break
			_ok(kind != "road" and kind != "village", "eingebaut: kein Weg/Dorf gebaut")
		_ok(kind == "end" or kind == "over", "Computer eingebaut beendet den Zug selbst (%d Schritte)" % steps)
		_ok(g.current != p or g.phase != AGame.Phase.MAIN, "Zug ist weitergegangen")
