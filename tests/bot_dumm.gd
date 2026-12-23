extends SceneTree
## Dummheiten der Computergegner zählen (headless, auf allen Kernen):
##   godot --headless --audio-driver Dummy --path . -s res://tests/bot_dumm.gd -- [--games=400]
##     [--players=4] [--levels=medium] [--board=standard] [--seed=1]
## Alle Plätze spielen dieselbe Stufenliste (rückt je Partie weiter). Zählt je Stufe und Partie:
## Sturm ohne Opfer, Sturm aufs eigene Feld, abgeworfene Karten, Zugende über der Abwurfgrenze trotz
## Baumöglichkeit, verpasster Sieg, abgelehnte Angebote, Straße ohne Ziel, mageres Monopol,
## Bankhandel hin und zurück, dazu die längste Denkzeit je Schritt und Zug.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Sim = preload("res://tests/sim.gd")
const Res = preload("res://scripts/core/res.gd")

const STEP_CAP := 200000
const TURN_CAP := 1000
const KEYS: Array[String] = ["Sturm ohne Opfer", "Sturm aufs eigene Feld", "Karten abgeworfen", "Zugende über Grenze",
	"Sieg verpasst", "Angebote", "Angebote abgelehnt", "Straße ohne Ziel", "Monopol mager", "Bankhandel zurück",
	"Fähigkeit verpufft", "Aktionsgrenze"]


func _initialize() -> void:
	var opt := {"games": "400", "players": "4", "levels": "medium", "board": "standard", "seed": "1"}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var r := run(int(opt.games), int(opt.players), Array(str(opt.levels).split(",")), str(opt.board), int(opt.seed))
	print(format(r, str(opt)))
	quit(0 if r.errors.is_empty() else 1)


static func run(n: int, players: int, levels: Array, board := "standard", seed_value := 1) -> Dictionary:
	var cfg: Dictionary = Game.load_config("res://data/balance.json", board)
	var weights := Bot.load_weights()
	var games: Array = []
	games.resize(n)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(gi: int):
		var one := _play(cfg, weights, players, levels, seed_value, gi)
		lock.lock()
		games[gi] = one
		lock.unlock(), n)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {"games": n, "finished": 0, "wins": {}, "played": {}, "lv_seats": {}, "dumb": {}, "max_step_us": 0, "max_where": "",
		"max_turn_us": 0, "rounds": [], "errors": []}
	for o in games:
		for i in players:
			_add(out.played, o.peoples[i])
			_add(out.lv_seats, o.levels[i])
		for k in o.dumb:
			_add(out.dumb, k, o.dumb[k])
		if o.max_step_us > out.max_step_us:
			out.max_step_us = o.max_step_us
			out.max_where = o.max_where
		out.max_turn_us = maxi(out.max_turn_us, o.max_turn_us)
		if o.err != "":
			out.errors.append(o.err)
			continue
		out.finished += 1
		_add(out.wins, o.peoples[o.winner])
		out.rounds.append(o.rounds)
	out.rounds.sort()
	return out


static func _add(d: Dictionary, k, n = 1) -> void:
	d[k] = d.get(k, 0) + n


## Spieler hat ein Gebäude an Feld hi? Liefert {own, victim}: eigenes Gebäude, Gegner mit Karten.
static func _hex_info(g, hi: int, p: int) -> Dictionary:
	var own := false
	var victim := false
	for v in g.board.hexes[hi].vertices:
		if v < 0 or not g.buildings.has(v):
			continue
		var o: int = g.buildings[v].player
		if o == p:
			own = true
		elif g.players[o].card_count() > 0:
			victim = true
	return {"own": own, "victim": victim}


## Könnte p jetzt etwas Sinnvolles bauen oder kaufen?
static func _can_build(g, p: int) -> bool:
	var pl = g.players[p]
	if not g.affordable_settlement_spots(p).is_empty():
		return true
	if pl.cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")) and not g.valid_city_spots(p).is_empty():
		return true
	if not g.dev_deck.is_empty() and g.can_afford(p, g.cost_of(p, "dev")):
		return true
	return pl.roads_left > 0 and g.can_afford(p, g.cost_of(p, "road")) and not g.valid_road_spots(p).is_empty()


## Brächte ein bezahlbarer Bau p jetzt den Sieg?
static func _can_win(g, p: int) -> bool:
	var left: int = int(g.cfg.get("win_points", 10)) - g.total_vp(p)
	if left > 1:
		return false
	if not g.affordable_settlement_spots(p).is_empty():
		return true
	return g.players[p].cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")) and not g.valid_city_spots(p).is_empty()


static func _play(cfg: Dictionary, weights: Dictionary, players: int, levels: Array, seed_value: int, gi: int) -> Dictionary:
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
	var dumb := {}
	var bank_got := {}
	var pre_spots := {}
	var pre_len := 0
	var on_event := func(kind: String, d: Dictionary):
		match kind:
			"storm":
				var p: int = d.player
				var any_victim := false
				for hi in g.board.land_hexes():
					if hi == int(d.from):
						continue
					var inf := _hex_info(g, hi, p)
					if inf.victim and not inf.own:
						any_victim = true
				var mine := _hex_info(g, int(d.hex), p)
				if any_victim and not mine.victim:
					_add(dumb, lv[p] + "|Sturm ohne Opfer")
				if any_victim and mine.own:
					_add(dumb, lv[p] + "|Sturm aufs eigene Feld")
			"discarded":
				_add(dumb, lv[int(d.player)] + "|Karten abgeworfen", int(d.count))
			"trade_offer":
				_add(dumb, lv[int(d.from)] + "|Angebote")
			"trade_declined":
				_add(dumb, lv[int(d.from)] + "|Angebote abgelehnt")
			"monopoly":
				if int(d.count) <= 1:
					_add(dumb, lv[int(d.player)] + "|Monopol mager")
			"bank_trade":
				var p: int = d.player
				var key := "%d:%d" % [p, g.turn_number]
				var got: Array = bank_got.get(key, [])
				if got.has(int(d.give)):
					_add(dumb, lv[p] + "|Bankhandel zurück")
				got.append(int(d.get("get", -1)))
				bank_got[key] = got
			"ability":
				var gained = d.get("gained", null)
				if gained is Array and Res.total(gained) == 0 and str(d.id) == "deep_shaft":
					_add(dumb, lv[int(d.player)] + "|Fähigkeit verpufft")
			"built":
				if str(d.kind) == "road" and not g.is_setup():
					var p: int = d.player
					var ei: int = d.edge
					if g.road_length(p) <= pre_len and g.players[p].settlements_left > 0 \
							and bot._road_target_score(g, p, ei, pre_spots) <= 0.0:
						# Führt die Straße zu keinem neuen Bauplatz und verlängert nichts?
						var new_spot := false
						for v in g.valid_settlement_spots(p):
							if not pre_spots.has(v):
								new_spot = true
						if not new_spot:
							_add(dumb, lv[p] + "|Straße ohne Ziel")
	g.event.connect(on_event)
	var steps := 0
	var err := ""
	var max_step := 0
	var max_where := ""
	var max_turn := 0
	var turn_us := 0
	var turn_seen: int = g.turn_number
	var turn_actions := 0
	while g.phase != Game.Phase.GAME_OVER and err == "":
		steps += 1
		if steps > STEP_CAP or g.turn_number > TURN_CAP:
			err = "kein Ende"
			break
		var p: int = g.active
		var main: bool = g.phase == Game.Phase.MAIN
		var over := false
		var could_build := false
		var could_win := false
		if main:
			pre_len = g.road_length(p)
			pre_spots = {}
			for v in g.valid_settlement_spots(p):
				pre_spots[v] = true
			over = Res.total(g.players[p].res) > g.discard_limit(p)
			could_build = over and _can_build(g, p)
			could_win = _can_win(g, p)
		var ph: int = g.phase
		var t0 := Time.get_ticks_usec()
		var r: Dictionary = bot.step(g)
		var dt := Time.get_ticks_usec() - t0
		if dt > max_step:
			max_step = dt
			max_where = "Phase %d" % ph
		turn_us += dt
		if main:
			turn_actions += 1
		if g.turn_number != turn_seen:
			if main and could_build:
				_add(dumb, lv[p] + "|Zugende über Grenze")
			if main and could_win:
				_add(dumb, lv[p] + "|Sieg verpasst")
			if turn_actions > Bot.MAX_ACTIONS_PER_TURN:
				_add(dumb, lv[p] + "|Aktionsgrenze")
			max_turn = maxi(max_turn, turn_us)
			turn_us = 0
			turn_actions = 0
			turn_seen = g.turn_number
		if not r.ok and g.phase != Game.Phase.MAIN:
			err = "Phase %d: %s" % [g.phase, r.err]
	g.event.disconnect(on_event)
	return {"peoples": peoples, "levels": lv, "winner": g.winner, "rounds": ceili(float(g.turn_number) / players),
		"dumb": dumb, "max_step_us": max_step, "max_where": max_where, "max_turn_us": max_turn, "err": "" if err == "" else "Partie %d: %s" % [gi, err]}


static func format(r: Dictionary, title := "") -> String:
	var lines: Array[String] = ["== " + title]
	var rs: Array = r.rounds
	if not rs.is_empty():
		lines.append("  Partien %d/%d, Runden Median %d, längster Schritt %.1f ms, längster Zug %.1f ms (%s)" % [r.finished, r.games,
			rs[rs.size() / 2], r.max_step_us / 1000.0, r.max_turn_us / 1000.0, r.max_where])
	var ids: Array = r.played.keys()
	ids.sort()
	lines.append("  Siege: " + "  ".join(ids.map(func(id): return "%s %.1f %%" % [id, 100.0 * r.wins.get(id, 0) / r.played[id]])))
	for lv in r.lv_seats:
		var per: float = float(r.lv_seats[lv]) / float(r.games)  # Plätze dieser Stufe je Partie
		var parts: Array[String] = []
		for k in KEYS:
			parts.append("%s=%.2f" % [k, float(r.dumb.get(lv + "|" + k, 0)) / r.games / per])
		lines.append("  %s je Spieler und Partie: %s" % [lv, "  ".join(parts)])
	for e in r.errors.slice(0, 5):
		lines.append("  FEHLER: " + e)
	return "\n".join(lines)
