extends SceneTree
## Misst auf vielen zufälligen Karten (2 bis 4 Spieler, Computerpartien), ob die Schiffe des Archipels auf ihrer
## gezeichneten Linie bleiben und weder Land, Stege noch einander berühren. Aufruf mit eigener Anzahl Karten:
##   godot --headless --audio-driver Dummy --path . -s res://tests/ship_lines.gd -- 60
## archipel_tests.gd misst wenige Karten mit.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const AMerchant = preload("res://scripts/archipel/a_merchant.gd")
const MonumentSite = preload("res://scripts/archipel/a_monument_site.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const ROUNDS := 12


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if not args.is_empty() else 30
	var sum := {}
	for i in n:
		add(sum, measure(100 + i, 2 + i % 3))
	print(text(sum))
	quit(0)


static func add(sum: Dictionary, m: Dictionary) -> void:
	for k: String in m:
		sum[k] = maxf(sum.get(k, 0.0), m[k]) if k.begins_with("max_") else sum.get(k, 0.0) + m[k]


static func text(m: Dictionary) -> String:
	var sail := maxf(1.0, m.sail)
	var swim: float = sail + m.move
	var rest := maxf(1.0, m.rest)
	return "Schiffe auf %d Karten, %d Seewege: Abstand zur Linie in Fahrt im Mittel %.3f (höchstens %.2f), am Platz %.3f (höchstens %.2f), Ende der Linie bis zum Schiff %.3f (höchstens %.2f), Rumpf an Land oder Steg %.2f %% in Fahrt, %.2f %% am Platz, Überlappung zweier Schiffe %d von %d Proben (Händler %d), Linien an Land %d, Suche höchstens %d ms" % [
		m.maps, m.lines, m.off_sail / sail, m.max_off_sail, m.off_rest / rest, m.max_off_rest, m.gap_rest / rest, m.max_gap_rest, 100.0 * m.land_sail / swim, 100.0 * m.land_rest / rest, m.touch, m.looks, m.touch_guest, m.dry, m.max_ms]


## Eine Computerpartie samt Flotte und Händler; Abstände in Feld-Einheiten (Rumpf 0,82 lang, 0,26 breit).
static func measure(sd: int, players: int) -> Dictionary:
	var m := {"maps": 1.0, "lines": 0.0, "sail": 0.0, "rest": 0.0, "move": 0.0, "looks": 0.0, "off_sail": 0.0, "off_rest": 0.0, "gap_rest": 0.0, "land_sail": 0.0, "land_rest": 0.0,
		"touch": 0.0, "touch_guest": 0.0, "dry": 0.0, "max_off_sail": 0.0, "max_off_rest": 0.0, "max_gap_rest": 0.0, "max_ms": 0.0, "spin_over": 0.0, "spin_still": 0.0}
	var g := AGame.new()
	g.setup(AGame.load_config(), PEOPLES.slice(0, players), sd)
	var bot := ABot.new(sd)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ex := AExtras.new()
	ex.setup(g, [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE])
	var fleet := ex.fleet
	var trader := AMerchant.new()
	trader.setup(g, ex)
	var shown: Array = []
	while g.phase != AGame.Phase.GAME_OVER and g.round_no <= ROUNDS:
		var was := g.current
		bot.step(g)
		if g.current != was:
			fleet.hold = g.current
		var t0 := Time.get_ticks_msec()
		fleet.sync()
		m.max_ms = maxf(m.max_ms, Time.get_ticks_msec() - t0)
		trader.sync()
		if not is_same(fleet.drawn, shown):
			shown = fleet.drawn
			for way in shown:
				for q: Vector2 in way.pts.slice(4, -4):
					m.dry += 1.0 if fleet.lanes.land_dist(q) < 1.25 else 0.0
		if g.current != was:
			_run(m, g, ex, trader, rng.randf_range(0.2, 1.0))
			fleet.land(g.current)
			_run(m, g, ex, trader, 1.6)
		_run(m, g, ex, trader, rng.randf_range(0.1, 1.2))
	m.lines = float(shown.size())
	trader.free()
	ex.free()
	return m


static func _run(m: Dictionary, g: AGame, ex: AExtras, trader: AMerchant, secs: float) -> void:
	var fleet := ex.fleet
	var last := {}  # Schiff -> [Bug, Tempo, Uhr]
	for i in int(secs * 30.0):
		fleet.advance(AFleet.DT)
		# Kein Drehen auf der Stelle: höchstens so schnell, wie es die Fahrt vorher oder nachher erlaubt.
		for s: AFleet.Ship in fleet.ships + fleet.guests:
			if s.pos == Vector2.INF:
				continue
			var was: Array = last.get(s, [s.yaw, s.v, fleet._clock])
			last[s] = [s.yaw, s.v, fleet._clock]
			var secs_run: float = (fleet._clock - was[2]) * AFleet.Tempo.rate()
			if secs_run <= 0.0:
				continue
			var turn := absf(angle_difference(was[0], s.yaw))
			var v := maxf(was[1], s.v)
			if turn > AFleet.spin_cap(v) * secs_run + 0.001:
				m.spin_over += 1.0
			if v < 0.02 and turn > AFleet.spin_cap(0.02) * secs_run + 0.001:
				m.spin_still += 1.0
		trader._process(AFleet.DT)
		if i % 3 > 0:
			continue
		m.looks += 1.0
		for s: AFleet.Ship in fleet.ships:
			if s.island >= 0:
				var off := INF
				var gap := INF
				for way in fleet.drawn:
					if way.player == s.player:
						off = minf(off, _beside(way.pts, s.pos))
						gap = minf(gap, minf(s.pos.distance_to(way.pts[0]), s.pos.distance_to(way.pts[-1])))
				if s.moving() and not s.ways.has(s.track):
					m.move += 1.0  # ein neues Schiff sucht erst seinen Liegeplatz auf
					m.land_sail += 1.0 if hull_hits(g, s.pos, s.yaw, 1.38, 0.13) else 0.0
					continue
				var kind := "sail" if s.moving() else "rest"
				m[kind] += 1.0
				if off < INF:
					m["off_" + kind] += off
					m["max_off_" + kind] = maxf(m["max_off_" + kind], off)
					if kind == "rest":
						m.gap_rest += gap
						m.max_gap_rest = maxf(m.max_gap_rest, gap)
				m["land_" + kind] += 1.0 if hull_hits(g, s.pos, s.yaw, 1.38, 0.13) else 0.0
		var all: Array = fleet.ships + fleet.guests
		for a in all.size():
			for b in a:
				if all[a].pos.distance_squared_to(all[b].pos) < 1.0 and AFleet._apart(all[a].pos, all[a].heading() * AFleet.HALF, all[b].pos, all[b].heading() * AFleet.HALF) < 0.24:
					m["touch_guest" if all[a].num < 0 else "touch"] += 1.0


static func _beside(pts: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in range(1, pts.size()):
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i])))
	return sqrt(best)


## Überschneidet der Rumpf eines Frachters (Mitte at) einen Steg oder den Strand? Maße wie Models.ship und Models.harbor.
static func hull_hits(g: AGame, at: Vector2, yaw: float, big := 1.0, wide := 0.094) -> bool:
	var f := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(-f.y, f.x) * wide
	var hull := PackedVector2Array([at - f * 0.294 * big - side, at - f * 0.294 * big + side, at + f * 0.21 * big + side, at + f * 0.294 * big, at + f * 0.21 * big - side])
	for h in g.board.hexes:
		if h.land and h.pos.distance_to(at) < 1.7:
			var shore := PackedVector2Array()
			for k in 6:
				shore.append(h.pos + Vector2.from_angle(deg_to_rad(60.0 * k - 30.0)) * 1.22)
			if not Geometry2D.intersect_polygons(hull, shore).is_empty():
				return true
	for pl in g.players:
		var site: Vector2 = MonumentSite.spot(g.board, int(pl.home))
		if site.distance_to(at) < 1.2 and site.distance_to(Geometry2D.get_closest_point_to_segment(site, at - f * 0.2 * big, at + f * 0.2 * big)) < MonumentSite.RADIUS + wide * 0.7:
			return true
	for vi in g.harbor.size():
		if g.harbor[vi] and g.board.vertices[vi].pos.distance_to(at) < 1.6:
			for pier in _pier_shape(g, vi):
				if not Geometry2D.intersect_polygons(hull, pier).is_empty():
					return true
	return false


## Umriss des Stegs an Ecke vi: Laufsteg und Querkopf.
static func _pier_shape(g: AGame, vi: int) -> Array[PackedVector2Array]:
	var land := Vector2.ZERO
	var lands: Array = g.board.land_hexes_of_vertex(vi)
	for hi in lands:
		land += g.board.hexes[hi].pos
	var p: Vector2 = g.board.vertices[vi].pos
	var d := (p - land / lands.size()).normalized()
	var q := Vector2(-d.y, d.x)
	var out: Array[PackedVector2Array] = []
	for r in [[0.2, 0.85, 0.075], [0.77, 0.92, 0.2125]]:
		out.append(PackedVector2Array([p + d * r[0] - q * r[2], p + d * r[1] - q * r[2], p + d * r[1] + q * r[2], p + d * r[0] + q * r[2]]))
	return out
