extends SceneTree
## Misst die Flotte des Archipels über viele Karten wie _test_fleet in tests/archipel_tests.gd: je Seed zwei Seewege
## je Spieler, drei Minuten Pendeln, nach 20 s ein neuer Steg. Zählt, wie oft sich zwei Rümpfe zu nahe kommen.
## Aufruf: godot --headless --audio-driver Dummy -s res://tools/fleet_scan.gd -- [von] [bis]

const AGame = preload("res://scripts/archipel/a_game.gd")
const Fleet = preload("res://scripts/archipel/a_fleet.gd")
const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args.size() > 0 else 1
	var to := int(args[1]) if args.size() > 1 else 200
	var worst := 0
	var bad := 0
	var kinds := {}
	for sd in range(from, to + 1):
		var r := scan(sd)
		worst = maxi(worst, r.touch)
		if r.touch > r.looks / 300 or r.fast > 1.0 or r.low < 1.3:
			bad += 1
			print("Seed %d: %d Berührungen (erlaubt %d) %s, schnellstes %.2f, Land %.2f %s" % [sd, r.touch, r.looks / 300, r.kinds, r.fast, r.low, r.jump])
		for k in r.kinds:
			kinds[k] = int(kinds.get(k, 0)) + int(r.kinds[k])
	print("FLEET_SCAN Seeds %d-%d: %d über der Grenze, höchstens %d, Arten %s" % [from, to, bad, worst, kinds])
	quit(0 if bad == 0 else 1)


static func coast_of(g) -> Dictionary:
	var out := {}
	for vi in g.board.vertices.size():
		if g.board.vertices[vi].coastal:
			out.get_or_add(g.board.vertex_island[vi], []).append(vi)
	return out


static func site(g, coast: Array, n: int) -> int:
	for k in coast.size():
		var v: int = coast[(n + k) % coast.size()]
		var near := false
		for w in g.harbor.size():
			near = near or (g.harbor[w] and w != v and g.board.vertices[w].pos.distance_to(g.board.vertices[v].pos) < 1.2)
		if not near:
			return v
	return coast[n % coast.size()]


static func scan(sd: int) -> Dictionary:
	var g := AGame.new()
	g.setup(AGame.load_config(), PEOPLES, sd)
	var coast := coast_of(g)
	var islands: Array = coast.keys()
	for p in g.players.size():
		var home: int = g.players[p].home
		var v0 := site(g, coast[home], p * 3 + sd)
		g.harbor[v0] = true
		g.village[v0] = p
		for k in 2:
			var to: int = islands[(islands.find(home) + 1 + k) % islands.size()]
			var v1 := site(g, coast[to], p * 5 + k + sd)
			g.players[p].routes[to] = {"home_v": v0, "far_v": v1}
	var fleet := Fleet.new()
	fleet.setup(g, [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE])
	fleet.sync()
	var touch := 0
	var looks := 0
	var kinds := {}
	var fast := 0.0
	var low := INF
	var jump := ""

	for step in 180 * 30:
		if step == 20 * 30:
			var v2 := site(g, coast[g.players[3].home], sd + 1)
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
			if a.v > 1.0 and jump == "":
				jump = "Sprung: Schiff %d bei %.1f s, %.2f je s, t %.2f von %.1f" % [a.num, fleet._clock, a.v, a.t, a.secs]
			fast = maxf(fast, a.v)
			for j in i:
				var b = fleet.ships[j]
				if (a.moving() or b.moving()) and Fleet._apart(a.pos, a.heading() * 0.25, b.pos, b.heading() * 0.25) < 0.2:
					touch += 1
					var k := ("beide fahren" if a.moving() and b.moving() else "eins liegt") + (" wartet" if a.t < 0.0 or b.t < 0.0 else "")
					kinds[k] = int(kinds.get(k, 0)) + 1
	fleet.free()
	return {"touch": touch, "looks": looks, "kinds": kinds, "fast": fast, "low": low, "jump": jump}
