extends SceneTree
## Headless-Simulation mit Bots (Balancing). Aufruf:
##   godot --headless --path . --script res://tests/sim.gd -- [Partien] [Startseed] [--board=<preset>]
## Prüft pro Partie: Sieger innerhalb der Zuggrenze, keine negativen Rohstoffe,
## Bank + Handkarten je Rohstoff == bank_per_resource.
## Die Computer spielen hier ohne Stufe (eigene Gewichte, kein Planer, keine Fehler) – das ist keine der
## spielbaren Stufen. Siegquoten je Stufe (Leicht/Mittel/Schwer) misst tests/ki_sim.gd.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const TURN_CAP := 1000
const STEP_CAP := 200000


func _initialize() -> void:
	var board_preset := ""
	var args: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--board="):
			board_preset = arg.trim_prefix("--board=")
		else:
			args.append(arg)
	var n := 200
	var seed_value := 1
	if args.size() >= 1:
		if not args[0].is_valid_int() or int(args[0]) <= 0:
			printerr("Partienzahl muss eine positive ganze Zahl sein: %s" % args[0])
			quit(2)
			return
		n = int(args[0])
	if args.size() >= 2 and args[1].is_valid_int():
		seed_value = int(args[1])
	var result := run_games(n, seed_value, true, board_preset)
	print(format_result(result))
	quit(0 if result.errors.is_empty() else 1)


## Spielt n Partien. Liefert {games, wins: {people: n}, seat_wins, avg_turns, max_turns, errors: Array[String],
## lead_changes (Ø Führungswechsel je Partie), ability_uses: {people: Ø Einsätze je Partie}}.
## weights: Bot-Gewichte je Volk; null = aus data/bot_weights.json (fehlt sie: Standard-Bot).
## config: fertige Konfiguration (z. B. mit geänderten Volkswerten); null = data/balance.json.
static func run_games(n: int, seed_value := 1, verbose := false, board_preset := "", weights = null, config = null) -> Dictionary:
	var bot_weights: Dictionary = Bot.load_weights() if weights == null else weights
	var cfg: Dictionary = config if config is Dictionary else Game.load_config("res://data/balance.json", board_preset)
	var per := int(cfg.get("bank_per_resource", 19))
	var wins := {}
	for id in PEOPLES:
		wins[id] = 0
	var seat_wins := [0, 0, 0, 0]
	var errors: Array = []
	var total_turns := 0
	var max_turns := 0
	var finished := 0
	var turn_list: Array = []
	var lead_changes := 0
	var ability_uses := {}
	for id in PEOPLES:
		ability_uses[id] = 0
	var seat_rng := RandomNumberGenerator.new()
	seat_rng.seed = seed_value * 7919 + 13
	for gi in n:
		var peoples: Array = PEOPLES.duplicate()
		for i in range(peoples.size() - 1, 0, -1):
			var j := seat_rng.randi_range(0, i)
			var t = peoples[i]
			peoples[i] = peoples[j]
			peoples[j] = t
		# „Sehr klein“ (7 Felder) spielt man zu dritt (siehe Lobby.max_seats).
		if str(cfg.get("board", {}).get("preset", "")) == "sehr_klein":
			peoples.resize(3)
		var g = Game.new()
		g.setup(cfg, peoples, seed_value * 100003 + gi)
		var bot = Bot.new(seed_value * 31 + gi, bot_weights)
		var stats := {"leader": -1, "changes": 0, "uses": {}}
		# Die Funktion hält g fest: nach der Partie wieder lösen, sonst bleibt g als Zyklus im Speicher.
		var on_event := func(kind: String, data: Dictionary): _track(g, kind, data, stats)
		g.event.connect(on_event)
		var steps := 0
		var err := ""
		while g.phase != Game.Phase.GAME_OVER:
			steps += 1
			if steps > STEP_CAP:
				err = "Schrittgrenze erreicht"
				break
			if g.turn_number > TURN_CAP:
				err = "Zuggrenze %d erreicht" % TURN_CAP
				break
			var r: Dictionary = bot.step(g)
			if not r.ok and g.phase != Game.Phase.MAIN:
				# Außerhalb der Hauptphase muss jede Bot-Aktion gültig sein, sonst hängt das Spiel.
				err = "Aktion fehlgeschlagen in Phase %d: %s" % [g.phase, r.err]
				break
			err = check_invariants(g, per)
			if err == "":
				err = check_pieces(g)
			if err != "":
				break
		g.event.disconnect(on_event)
		if err == "" and (g.winner < 0 or g.total_vp(g.winner) < int(cfg.get("win_points", 10))):
			err = "Kein gültiger Sieger"
		if err != "":
			errors.append("Partie %d (seed %d): %s" % [gi, seed_value * 100003 + gi, err])
			continue
		finished += 1
		lead_changes += int(stats.changes)
		for id in stats.uses:
			ability_uses[id] += int(stats.uses[id])
		wins[g.players[g.winner].people_id] += 1
		seat_wins[(g.winner - g.start_player + peoples.size()) % peoples.size()] += 1
		total_turns += g.turn_number
		turn_list.append(g.turn_number)
		max_turns = maxi(max_turns, g.turn_number)
		if verbose and (gi + 1) % 50 == 0:
			print("  %d/%d Partien" % [gi + 1, n])
	turn_list.sort()
	var median: int = turn_list[turn_list.size() / 2] if not turn_list.is_empty() else 0
	var p90: int = turn_list[mini(turn_list.size() - 1, int(turn_list.size() * 0.9))] if not turn_list.is_empty() else 0
	return {
		"median_turns": median, "p90_turns": p90,
		"games": n, "finished": finished, "wins": wins, "seat_wins": seat_wins,
		"avg_turns": float(total_turns) / maxf(1.0, float(finished)), "max_turns": max_turns, "errors": errors,
		"lead_changes": float(lead_changes) / maxf(1.0, float(finished)),
		"ability_uses": _per_game(ability_uses, finished),
	}


static func check_invariants(g, per: int) -> String:
	for r in Res.COUNT:
		var sum: int = g.bank[r]
		if g.bank[r] < 0:
			return "Bank negativ bei %s" % Res.KEYS[r]
		for p in g.players:
			if p.res[r] < 0:
				return "Spieler %d hat negativ %s" % [p.index, Res.KEYS[r]]
			sum += p.res[r]
		if sum != per:
			return "Erhaltung verletzt bei %s: %d" % [Res.KEYS[r], sum]
	return ""


## Figuren: was auf dem Brett steht und was übrig ist, ergibt immer den Vorrat (Stadt gibt die Siedlung zurück).
static func check_pieces(g) -> String:
	var pieces: Dictionary = g.cfg.get("pieces", {})
	for p in g.players:
		var on_board := {"road": 0, "settlement": 0, "city": 0}
		for ei in g.roads:
			if g.roads[ei] == p.index:
				on_board.road += 1
		for v in g.buildings:
			if g.buildings[v].player == p.index:
				on_board["city" if g.buildings[v].city else "settlement"] += 1
		var left := {"road": p.roads_left, "settlement": p.settlements_left, "city": p.cities_left}
		for kind in on_board:
			var total: int = on_board[kind] + int(left[kind])
			if int(left[kind]) < 0 or (pieces.has(kind) and total != int(pieces[kind])):
				return "Figuren stimmen nicht: Spieler %d, %s %d gebaut + %d übrig" % [p.index, kind, on_board[kind], int(left[kind])]
	return ""


static func format_result(r: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("Partien: %d, beendet: %d, Ø Züge: %.1f, Median %d, 90-Perzentil %d, max Züge: %d" % [
		r.games, r.finished, r.avg_turns, r.median_turns, r.p90_turns, r.max_turns])
	for id in PEOPLES:
		lines.append("  %-14s %4d Siege  %5.1f %%" % [id, r.wins[id], 100.0 * r.wins[id] / maxf(1.0, float(r.finished))])
	lines.append("  Siege nach Sitz (0 = Startspieler): %s" % str(r.seat_wins))
	for e in r.errors:
		lines.append("  FEHLER: " + e)
	return "\n".join(lines)


## Führungswechsel (alleiniger Spitzenreiter nach sichtbaren Punkten wechselt, gezählt zu Zugbeginn)
## und Fähigkeitseinsätze je Volk.
static func _track(g, kind: String, data: Dictionary, stats: Dictionary) -> void:
	if kind == "ability":
		var id: String = g.players[int(data.player)].people_id
		stats.uses[id] = int(stats.uses.get(id, 0)) + 1
	elif kind == "turn":
		var best := -1
		var best_vp := -1
		var tie := false
		for p in g.players:
			var vp: int = g.public_vp(p.index)
			if vp > best_vp:
				best_vp = vp
				best = p.index
				tie = false
			elif vp == best_vp:
				tie = true
		if not tie and best != int(stats.leader):
			if int(stats.leader) >= 0:
				stats.changes = int(stats.changes) + 1
			stats.leader = best


static func _per_game(counts: Dictionary, finished: int) -> Dictionary:
	var out := {}
	for id in counts:
		out[id] = float(counts[id]) / maxf(1.0, float(finished))
	return out
