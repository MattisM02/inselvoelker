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


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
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
