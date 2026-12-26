extends SceneTree
## Aufbau: Partien nur mit Computern, ohne Anzeige. Zeigt Dauer und Siegquote je Volk. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_sim.gd -- 40 [medium]

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const Game = preload("res://scripts/core/game.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
## Obergrenze je Partie in Spielminuten (danach zählt sie als nicht beendet).
const LIMIT_MIN := 90.0


## Eine Partie mit Computern bis zum Sieg oder bis limit_min. Rückgabe: der Regelkern.
static func play(seed_value: int, levels: Array, peoples: Array = PEOPLES, limit_min := LIMIT_MIN, cfg := {}, acfg := {}) -> BGame:
	var g := BGame.new()
	if cfg.is_empty():
		cfg = Game.load_config("res://data/balance.json", "standard")
	if acfg.is_empty():
		acfg = BGame.load_aufbau()
	g.setup(cfg, acfg, peoples, seed_value)
	var bots: Array = []
	for p in peoples.size():
		bots.append(BBot.new(g, p, str(levels[p % levels.size()])))
	while g.phase == "setup":
		var p := g.setup_player()
		var c: Array = bots[p].setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	var limit := g.ticks(limit_min * 60.0)
	while g.phase == "run" and g.tick < limit:
		g.step()
		for b in bots:
			b.think()
	return g


## Zwei Stufen gegeneinander: je Partie zwei Plätze a und zwei Plätze b. Sitzfolge und Völker wechseln reihum, damit
## weder Startplatz noch Volk den Ausschlag geben. Rückgabe: {a: Siege, b: Siege, open: ohne Sieger, vp_a, vp_b
## (Summe der Punkte aller Plätze der Stufe), minutes: [Dauer der beendeten Partien]}.
static func duel(a: String, b: String, games: int, first_seed := 5000, cfg := {}, acfg := {}) -> Dictionary:
	var out := {"a": 0, "b": 0, "open": 0, "vp_a": 0, "vp_b": 0, "minutes": []}
	if cfg.is_empty():
		cfg = Game.load_config("res://data/balance.json", "standard")
	if acfg.is_empty():
		acfg = BGame.load_aufbau()
	for n in games:
		var order := PEOPLES.duplicate()
		for k in n % 4:
			order.append(order.pop_front())
		# Sitzfolgen: abab, baba, aabb, bbaa, abba, baab
		var pattern: String = ["abab", "baba", "aabb", "bbaa", "abba", "baab"][n % 6]
		var levels: Array = []
		for ch in pattern:
			levels.append(a if ch == "a" else b)
		var g := play(first_seed + n, levels, order, LIMIT_MIN, cfg, acfg)
		for p in 4:
			out["vp_a" if pattern[p] == "a" else "vp_b"] += g.vp(p)
		if g.winner < 0:
			out.open += 1
			continue
		out["a" if pattern[g.winner] == "a" else "b"] += 1
		out.minutes.append(g.tick / float(BGame.TICKS_PER_SECOND) / 60.0)
	return out


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] == "stufen":
		# Stufen gegeneinander: … -- stufen [Partien je Paarung] [erster Startwert]
		var n := int(args[1]) if args.size() > 1 else 60
		var first := int(args[2]) if args.size() > 2 else 5000
		for pair in [["hard", "easy"], ["hard", "medium"], ["medium", "easy"]]:
			var t0 := Time.get_ticks_msec()
			var d := duel(pair[0], pair[1], n, first)
			print("aufbau_sim: %-6s gegen %-6s  %3d : %-3d Siege (%.0f %%), %d offen, Punkte %d : %d, %.1f s" % [pair[0], pair[1], d.a, d.b,
				100.0 * d.a / maxf(1.0, d.a + d.b), d.open, d.vp_a, d.vp_b, (Time.get_ticks_msec() - t0) / 1000.0])
		quit(0)
		return
	var games := int(args[0]) if args.size() > 0 else 20
	var level := str(args[1]) if args.size() > 1 else "medium"
	# Weitere Argumente "schlüssel=wert" überschreiben Werte aus aufbau.json (zum Ausprobieren).
	var acfg := BGame.load_aufbau()
	for a in args.slice(2):
		if "=" in a:
			acfg[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var wins := {}
	var minutes: Array = []
	var open := 0
	for n in games:
		var order := PEOPLES.duplicate()
		for k in n % 4:
			order.append(order.pop_front())
		var g := play(1000 + n, [level], order, LIMIT_MIN, {}, acfg)
		if g.winner < 0:
			open += 1
			continue
		var id: String = g.players[g.winner].people_id
		wins[id] = int(wins.get(id, 0)) + 1
		minutes.append(g.tick / float(BGame.TICKS_PER_SECOND) / 60.0)
	minutes.sort()
	var done := minutes.size()
	print("aufbau_sim: %d Partien (%s), %d ohne Sieger" % [games, level, open])
	if done > 0:
		print("  Dauer (min): kürzeste %.1f · Mitte %.1f · längste %.1f" % [minutes[0], minutes[done / 2], minutes[done - 1]])
	for id in PEOPLES:
		print("  %-14s %3d Siege (%.0f %%)" % [id, int(wins.get(id, 0)), 100.0 * int(wins.get(id, 0)) / maxf(1.0, done)])
	quit(0)
