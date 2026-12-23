extends SceneTree
## Archipel: Computer-Stufen gegeneinander (headless, auf allen Kernen):
##   godot --headless --audio-driver Dummy --path . -s res://tests/a_level_sim.gd -- [--games=600]
##     [--players=4] [--levels=easy,medium,hard,medium] [--seed=1]
## Völker werden je Partie gelost, die Stufen rücken je Partie einen Platz weiter. Ausgabe: Siegquote je Stufe
## und Volk, Ø Monument-Stufe je Stufe, Runden.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]


func _initialize() -> void:
	var opt := {"games": "600", "players": "4", "levels": "easy,medium,hard,medium", "seed": "1"}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var r := run(int(opt.games), int(opt.players), Array(str(opt.levels).split(",")), int(opt.seed))
	print(format(r, str(opt)))
	quit(0 if r.errors.is_empty() else 1)


static func run(n: int, players: int, levels: Array, seed_value := 1) -> Dictionary:
	var cfg := AGame.load_config()
	var games: Array = []
	games.resize(n)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(gi: int):
		var one := _play(cfg, players, levels, seed_value, gi)
		lock.lock()
		games[gi] = one
		lock.unlock(), n)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {"games": n, "finished": 0, "wins": {}, "played": {}, "lv_wins": {}, "lv_played": {}, "lv_stage": {}, "rounds": [], "errors": []}
	for o in games:
		for i in players:
			_add(out.played, o.peoples[i])
			_add(out.lv_played, o.levels[i])
			_add(out.lv_stage, o.levels[i], o.stages[i])
		if o.err != "":
			out.errors.append(o.err)
			continue
		out.finished += 1
		_add(out.wins, o.peoples[o.winner])
		_add(out.lv_wins, o.levels[o.winner])
		out.rounds.append(o.rounds)
	out.rounds.sort()
	return out


static func _add(d: Dictionary, k, v = 1) -> void:
	d[k] = d.get(k, 0) + v


static func _play(cfg: Dictionary, players: int, levels: Array, seed_value: int, gi: int) -> Dictionary:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_value * 7919 + gi
	var peoples: Array = PEOPLES.duplicate()
	for i in range(peoples.size() - 1, 0, -1):
		var j := rg.randi_range(0, i)
		var t = peoples[i]
		peoples[i] = peoples[j]
		peoples[j] = t
	peoples = peoples.slice(0, players)
	var lv: Array = []
	var seats: Array = []
	for i in players:
		lv.append(levels[(i + gi) % levels.size()])
		seats.append({"bot": true, "level": lv[i]})
	var g := AGame.new()
	var err := g.setup(cfg, peoples, seed_value * 100003 + gi)
	var bot := ABot.new(seed_value * 31 + gi)
	bot.set_levels_from_seats(seats)
	var steps := 0
	while err == "" and g.phase != AGame.Phase.GAME_OVER:
		steps += 1
		if steps > 200000:
			err = "Schrittgrenze"
			break
		bot.step(g)
	if err == "" and (g.stalled or g.winner < 0):
		err = "kein Sieger (Seed %d)" % g.seed_value
	var stages: Array = []
	for p in players:
		stages.append(int(g.players[p].monument) if err == "" or g.players.size() > p else 0)
	return {"peoples": peoples, "levels": lv, "stages": stages, "winner": g.winner, "rounds": g.round_no, "err": err}


static func format(r: Dictionary, head: String) -> String:
	var lines: Array = ["== " + head]
	var rd: Array = r.rounds
	if not rd.is_empty():
		lines.append("  Partien %d/%d, Runden p10/Median/p90: %d/%d/%d" % [r.finished, r.games, rd[rd.size() / 10], rd[rd.size() / 2], rd[rd.size() * 9 / 10]])
	for id in PEOPLES:
		if r.played.has(id):
			lines.append("  %-14s %5.1f %%" % [id, 100.0 * r.wins.get(id, 0) / r.played[id]])
	for lv in ["easy", "medium", "hard"]:
		if r.lv_played.has(lv):
			lines.append("  Stufe %-7s %5.1f %% je Platz, Ø Monument-Stufe %.2f" % [lv, 100.0 * r.lv_wins.get(lv, 0) / r.lv_played[lv], float(r.lv_stage[lv]) / r.lv_played[lv]])
	for e in r.errors.slice(0, 5):
		lines.append("  Fehler: " + str(e))
	return "\n".join(lines)
