extends SceneTree
## Computer gegen Computer mit Stufen, 3 oder 4 Spieler, jede Brettgröße (headless, auf allen Kernen):
##   godot --headless --audio-driver Dummy --path . -s res://tests/ki_sim.gd -- [--games=600]
##     [--players=4] [--levels=hard,medium,medium,medium] [--board=standard|gross|riesig] [--seed=1] [--exploit]
## Völker werden je Partie gelost, die Stufen rücken je Partie einen Platz weiter. Ausgabe: Siegquote je Volk
## und Stufe, Titel, Entwicklungskarten, Handel (alles Ø je Partie). Platz 0 steht für den Menschen:
## „Angebote an Platz 0“; --exploit prüft je Zug von Platz 0, ob ein Computer 1:1 oder 2 Karten für 1 gäbe.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Sim = preload("res://tests/sim.gd")
const Res = preload("res://scripts/core/res.gd")

const TURN_CAP := 1000
const STEP_CAP := 200000

## Zum Ausprobieren: --plan=pip:0.2,wait:1 überschreibt Planner.DEFAULTS.
static var plan_over := {}


func _initialize() -> void:
	var opt := {"games": "600", "players": "4", "levels": "medium", "board": "standard", "seed": "1"}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for e in str(opt.get("plan", "")).split(",", false):
		plan_over[e.get_slice(":", 0)] = float(e.get_slice(":", 1))
	var r := run(int(opt.games), int(opt.players), Array(str(opt.levels).split(",")), str(opt.board), int(opt.seed), opt.has("exploit"))
	print(format(r, str(opt)))
	quit(0 if r.errors.is_empty() else 1)


## Spielt n Partien verteilt auf alle Kerne und zählt zusammen.
static func run(n: int, players: int, levels: Array, board := "standard", seed_value := 1, exploit := false, config = null) -> Dictionary:
	var cfg: Dictionary = config if config is Dictionary else Game.load_config("res://data/balance.json", board)
	var weights := Bot.load_weights()
	var games: Array = []
	games.resize(n)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(gi: int):
		var one := _play(cfg, weights, players, levels, seed_value, gi, exploit)
		lock.lock()
		games[gi] = one
		lock.unlock(), n)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {"games": n, "finished": 0, "wins": {}, "played": {}, "lv_wins": {}, "lv_played": {}, "lv_stat": {}, "rounds": [], "count": {}, "errors": []}
	for o in games:
		for i in players:
			_add(out.played, o.peoples[i])
			_add(out.lv_played, o.levels[i])
			var st: Dictionary = out.lv_stat.get_or_add(o.levels[i], {})
			for k in o.seat[i]:
				_add(st, k, o.seat[i][k])
		for k in o.count:
			_add(out.count, k, o.count[k])
		if o.err != "":
			out.errors.append(o.err)
			continue
		out.finished += 1
		_add(out.wins, o.peoples[o.winner])
		_add(out.lv_wins, o.levels[o.winner])
		out.rounds.append(o.rounds)
	out.rounds.sort()
	return out


static func _add(d: Dictionary, k, n = 1) -> void:
	d[k] = d.get(k, 0) + n


static func _play(cfg: Dictionary, weights: Dictionary, players: int, levels: Array, seed_value: int, gi: int, exploit: bool) -> Dictionary:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_value * 7919 + gi
	var peoples: Array = Sim.PEOPLES.duplicate()
	for i in range(peoples.size() - 1, 0, -1):
		var j := rg.randi_range(0, i)
		var t = peoples[i]
		peoples[i] = peoples[j]
		peoples[j] = t
	peoples = peoples.slice(0, players)
	var g = Game.new()
	g.setup(cfg, peoples, seed_value * 100003 + gi)
	var bot = Bot.new(seed_value * 31 + gi, weights)
	var seats: Array = []
	var lv: Array = []
	for i in players:
		lv.append(levels[(i + gi) % levels.size()])
		seats.append({"bot": true, "level": lv[i]})
	bot.set_levels_from_seats(seats)
	bot.plan.base.merge(plan_over, true)
	bot.plan.k.merge(plan_over, true)
	var count := {}
	# Je Platz: abgeworfene Karten, Bankhandel, Handel mit Computern (für den Vergleich der Stufen).
	var seat: Array = []
	for i in players:
		seat.append({"abgeworfen": 0, "Bankhandel": 0, "Handel": 0, "Punkte": 0, "Zugende über Grenze": 0, "Züge": 0})
	var on_event := func(kind: String, d: Dictionary):
		match kind:
			"discarded":
				seat[int(d.player)].abgeworfen += int(d.count)
			"bank_trade":
				seat[int(d.player)].Bankhandel += 1
			"trade_done":
				seat[int(d.from)].Handel += 1
				seat[int(d.to)].Handel += 1
		match kind:
			"built":
				_add(count, "gebaut " + str(d.kind))
			"dev_played":
				_add(count, "gespielt " + str(d.type))
			"trade_offer":
				_add(count, "Angebote")
				if int(d.to) == 0:
					_add(count, "Angebote an Platz 0")
			"dev_bought", "bank_trade", "trade_done", "trade_declined", "largest_army", "longest_road", "ability", "ability_level", "turn":
				_add(count, kind)
	g.event.connect(on_event)
	var steps := 0
	var err := ""
	var seen := -1
	while g.phase != Game.Phase.GAME_OVER and err == "":
		steps += 1
		if steps > STEP_CAP or g.turn_number > TURN_CAP:
			err = "kein Ende"
			break
		if exploit and g.active == 0 and g.phase == Game.Phase.MAIN and seen != g.turn_number:
			seen = g.turn_number
			_add(count, "geprüfte Züge")
			_probe(g, bot, count)
		var was: int = g.active
		var main: bool = g.phase == Game.Phase.MAIN
		var tn: int = g.turn_number
		var r: Dictionary = bot.step(g)
		if main and g.turn_number != tn:
			seat[was]["Züge"] += 1
			if Res.total(g.players[was].res) > g.discard_limit(was):
				seat[was]["Zugende über Grenze"] += 1
			# Siedlung bezahlbar und noch Häuser übrig, aber kein Platz erreichbar: der Plan läuft ins Leere.
			if g.players[was].settlements_left > 0 and g.can_afford(was, g.cost_of(was, "settlement")) and g.valid_settlement_spots(was).is_empty():
				seat[was]["ohne Bauplatz"] = int(seat[was].get("ohne Bauplatz", 0)) + 1
		if not r.ok and g.phase != Game.Phase.MAIN:
			err = "Phase %d: %s" % [g.phase, r.err]
		if err == "":
			err = Sim.check_invariants(g, int(cfg.get("bank_per_resource", 19)))
	g.event.disconnect(on_event)
	if g.largest_army_holder >= 0:
		_add(count, "Ende mit Wache")
	if g.longest_road_holder >= 0:
		_add(count, "Ende mit Handelsweg")
	for i in players:
		seat[i].Punkte = g.total_vp(i)
	return {"peoples": peoples, "levels": lv, "seat": seat, "winner": g.winner, "rounds": ceili(float(g.turn_number) / players),
		"count": count, "err": "" if err == "" else "Partie %d: %s" % [gi, err]}


## Gäbe ein Computer Platz 0 für eine Karte eine (1:1) oder zwei Karten?
static func _probe(g, bot, count: Dictionary) -> void:
	var one := false
	var two := false
	for to in range(1, g.players.size()):
		for gr in Res.COUNT:
			if g.players[0].res[gr] < 1:
				continue
			for a in Res.COUNT:
				for b in range(-1, Res.COUNT):
					if a == gr or b == gr or (one and b < 0) or (two and b >= 0):
						continue
					var give := Res.empty()
					give[gr] = 1
					var want := Res.empty()
					want[a] += 1
					if b >= 0:
						want[b] += 1
					if g.can_afford(to, want) and bot.trade_verdict(g, to, {"from": 0, "to": to, "give": give, "want": want}).yes:
						one = one or b < 0
						two = two or b >= 0
	if one:
		_add(count, "1:1 möglich")
	if two:
		_add(count, "2 für 1 möglich")


static func format(r: Dictionary, title := "") -> String:
	var lines: Array[String] = ["== " + title]
	var rs: Array = r.rounds
	if not rs.is_empty():
		lines.append("  Partien %d/%d, Runden p10/Median/p90: %d/%d/%d" % [r.finished, r.games, rs[rs.size() / 10], rs[rs.size() / 2], rs[rs.size() * 9 / 10]])
	for id in r.played:
		lines.append("  %-14s %5.1f %%" % [id, 100.0 * r.wins.get(id, 0) / r.played[id]])
	for lv in r.lv_played:
		var st: Dictionary = r.lv_stat.get(lv, {})
		var per := "  ".join(["Punkte", "abgeworfen", "Bankhandel", "Handel"].map(func(k): return "%s %.2f" % [k, float(st.get(k, 0)) / r.lv_played[lv]]))
		per += "  Zugende über Abwurfgrenze %.1f %%, mit Siedlung bezahlbar ohne Bauplatz %.1f %%" % [100.0 * st.get("Zugende über Grenze", 0) / maxi(1, st.get("Züge", 0)), 100.0 * st.get("ohne Bauplatz", 0) / maxi(1, st.get("Züge", 0))]
		lines.append("  Stufe %-8s %5.1f %% je Platz, Ø je Platz: %s" % [lv, 100.0 * r.lv_wins.get(lv, 0) / r.lv_played[lv], per])
	var keys: Array = r.count.keys()
	keys.sort()
	lines.append("  Ø je Partie: " + "  ".join(keys.map(func(k): return "%s=%.2f" % [k, float(r.count[k]) / r.games])))
	for e in r.errors.slice(0, 5):
		lines.append("  FEHLER: " + e)
	return "\n".join(lines)
