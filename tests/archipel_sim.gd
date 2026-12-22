extends SceneTree
## Headless-Simulation des Testmodus Archipel mit Computergegnern. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/archipel_sim.gd -- [Partien] [Startseed] [Spieler]
## Prüft je Partie: Sieger vor der Rundengrenze (keine Sackgasse), keine negativen Bestände.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() >= 1 and args[0].is_valid_int() else 200
	var seed_value := int(args[1]) if args.size() >= 2 and args[1].is_valid_int() else 1
	var count := int(args[2]) if args.size() >= 3 and args[2].is_valid_int() else 4
	var cfg := AGame.load_config()
	if args.has("--alle"):
		# Jede Partie läuft weiter, bis alle ihr Monument haben: zeigt, wie schnell jedes Volk für sich ist.
		cfg.rules["play_on"] = true
	var result := run_games(n, seed_value, count, cfg)
	print(format_result(result))
	quit(0 if result.errors.is_empty() else 1)


## Spielt n Partien. Liefert {games, finished, stalled, wins, rounds (Liste), stages, errors, stats}.
static func run_games(n: int, seed_value := 1, count := 4, config = null) -> Dictionary:
	var cfg: Dictionary = config if config is Dictionary else AGame.load_config()
	var wins := {}
	var played := {}
	var stage_sum := {}
	var finish := {}
	for id in PEOPLES:
		finish[id] = []
		wins[id] = 0
		played[id] = 0
		stage_sum[id] = 0
	var rounds: Array = []
	var errors: Array = []
	var stalled := 0
	var seat_wins: Array = [0, 0, 0, 0]
	var stats := {"builds": {}, "routes": 0, "posts": 0, "villages": 0, "crafts": 0, "no_workshop_games": 0, "no_main_spot_games": 0,
		"no_workshop_turns": 0, "stranded_turns": 0, "stranded_games": 0, "provisions": 0, "provision_goods": 0, "sail_goods": 0, "sea_goods": 0, "sea_left": 0, "storm_auto": 0, "no_main_spot_turns": 0, "storms": 0, "storm_home": 0, "storm_streaks": [], "storm_field_streaks": [], "storm_share": []}
	stats["wares"] = {}
	stats["turns"] = 0
	stats["full_turns"] = 0
	for id in PEOPLES:
		stats.wares[id] = {"made": [0, 0, 0, 0, 0], "left": [0, 0, 0, 0, 0], "used": {}}
	var seat_rng := RandomNumberGenerator.new()
	seat_rng.seed = seed_value * 7919 + 13
	for gi in n:
		var peoples: Array = PEOPLES.duplicate()
		for i in range(peoples.size() - 1, 0, -1):
			var j := seat_rng.randi_range(0, i)
			var t = peoples[i]
			peoples[i] = peoples[j]
			peoples[j] = t
		peoples = peoples.slice(0, count)
		var g := AGame.new()
		var err := g.setup(cfg, peoples, seed_value * 100003 + gi)
		if err != "":
			errors.append("Partie %d: %s" % [gi, err])
			continue
		var on_event := func(kind: String, data: Dictionary):
			if kind == "built":
				stats.builds[data.what] = int(stats.builds.get(data.what, 0)) + 1
			elif kind == "crafted":
				stats.crafts += 1
			elif kind == "provisioned":
				stats.provisions += 1
			elif kind == "ship_arrived":
				stats.provision_goods += AGame.total(data.provision)
				stats.sail_goods += AGame.total(data.sail)
				stats.sea_goods += AGame.total(data.goods)
				stats.sea_left += AGame.total(data.left)
			elif kind == "storm_moved" and int(data.player) < 0:
				stats.storm_auto += 1
		g.event.connect(on_event)
		var bot := ABot.new(seed_value * 31 + gi)
		var steps := 0
		var risk_games := {}
		var storm := {"home": -1, "run": 0, "hex": -1, "hex_run": 0, "turns": {}}
		while g.phase != AGame.Phase.GAME_OVER:
			steps += 1
			if steps > 200000:
				errors.append("Partie %d: Schrittgrenze erreicht" % gi)
				break
			var was := g.current
			var had: Array = g.players[was].stock.duplicate()
			var acts := g.builds_left
			var what := bot.step(g)
			count_wares(stats.wares[g.players[was].people], what, had, g.players[was].stock)
			if what == "end":
				stats.full_turns += 1 if acts <= 0 else 0
				stats.turns += 1
			if what == "storm":
				stats.storms += 1
				stats.storm_home += 1 if g.board.hexes[g.storm_hex].kind == "home" else 0
			if what == "end" or what == "over" or g.phase == AGame.Phase.GAME_OVER:
				count_storm(g, storm, stats)
			if what == "end":
				# Mögliche Sackgassen am Zugende messen (siehe dead_end_risks).
				var risk := dead_end_risks(g, was)
				if risk.no_workshop:
					stats.no_workshop_turns += 1
					risk_games["w"] = true
				if risk.stranded:
					stats.stranded_turns += 1
					risk_games["s"] = true
				if risk.no_main_spot:
					stats.no_main_spot_turns += 1
					risk_games["m"] = true
		g.event.disconnect(on_event)
		storm_run_ends(storm, stats)
		for p in g.players.size():
			stats.storm_share.append(float(storm.turns.get(p, 0)) / maxi(1, g.turn))
		stats.no_workshop_games += 1 if risk_games.has("w") else 0
		stats.stranded_games += 1 if risk_games.has("s") else 0
		stats.no_main_spot_games += 1 if risk_games.has("m") else 0
		for p in g.players.size():
			for i in AGame.GOODS:
				if g.players[p].stock[i] < 0:
					errors.append("Partie %d: negativer Bestand bei %s" % [gi, g.players[p].people])
			played[g.players[p].people] += 1
			for w in AGame.RAW:
				stats.wares[g.players[p].people].left[w] += int(g.players[p].stock[AGame.RAW + w])
			if g.players[p].has("finished_round"):
				finish[g.players[p].people].append(int(g.players[p].finished_round))
			stage_sum[g.players[p].people] += int(g.players[p].monument)
			stats.routes += g.players[p].routes.size()
			stats.posts += g.players[p].posts.size()
			stats.villages += g.villages_of(p).size()
		if g.stalled or g.winner < 0:
			stalled += 1
			errors.append("Partie %d (Seed %d): kein Sieger nach %d Runden, Stufen %s" % [gi, g.seed_value, g.round_no, str(g.players.map(func(pl): return "%s %d" % [pl.people, pl.monument]))])
			continue
		wins[g.players[g.winner].people] += 1
		seat_wins[g.winner] += 1
		rounds.append(g.round_no)
	return {"games": n, "count": count, "finished": rounds.size(), "stalled": stalled, "wins": wins, "played": played,
		"stage_sum": stage_sum, "finish": finish, "rounds": rounds, "errors": errors, "seat_wins": seat_wins, "stats": stats}


## Waren-Buch: was eine Handlung an Waren hergestellt oder verbraucht hat (wofür: Art der Handlung).
static func count_wares(book: Dictionary, what: String, had: Array, now: Array) -> void:
	for w in AGame.RAW:
		var d: int = int(now[AGame.RAW + w]) - int(had[AGame.RAW + w])
		if d > 0:
			book.made[w] += d
		elif d < 0:
			var why := what if what != "ware" else "sail"
			if not book.used.has(why):
				book.used[why] = [0, 0, 0, 0, 0]
			book.used[why][w] -= d


## Am Zugende: Wie viele Züge am Stück liegt der Sturm schon auf derselben Heimatinsel bzw. auf demselben Feld dort?
static func count_storm(g: AGame, storm: Dictionary, stats: Dictionary) -> void:
	var island := int(g.board.hexes[g.storm_hex].island)
	var home: int = g.board.islands[island].home_of if island >= 0 else -1
	if home != storm.home or g.storm_hex != storm.hex:
		storm_run_ends(storm, stats, home == storm.home)
	storm.home = home
	storm.hex = g.storm_hex
	if home >= 0:
		storm.run += 1
		storm.hex_run += 1
		storm.turns[home] = int(storm.turns.get(home, 0)) + 1


static func storm_run_ends(storm: Dictionary, stats: Dictionary, same_home := false) -> void:
	if storm.hex_run > 0:
		stats.storm_field_streaks.append(storm.hex_run)
	storm.hex_run = 0
	if not same_home:
		if storm.run > 0:
			stats.storm_streaks.append(storm.run)
		storm.run = 0


static func streak_text(list: Array) -> String:
	if list.is_empty():
		return "nie"
	var l := list.duplicate()
	l.sort()
	var sum := 0
	for v in l:
		sum += int(v)
	return "%d Mal, Ø %.1f Züge, Mitte %d, 95 %% bis %d, längste %d" % [l.size(), float(sum) / l.size(), l[l.size() / 2], l[int(l.size() * 0.95)], l[-1]]


## Lagen, aus denen ein Spieler allein nicht mehr herauskommt:
## no_workshop: eine Ware, die sein Monument noch braucht, kann er nirgends mehr herstellen: keine Werkstatt dafür und
##   kein solches Feld mit freiem Bauplatz, an dem er ein Dorf hat oder noch eines gründen könnte.
## stranded: ein solches Feld gäbe es nur über See, aber er hat kein Schiff und kann auch keines mehr bauen.
## no_main_spot: die nächste Stufe verlangt ein Dorf auf der Hauptinsel, dort ist aber keine Küsten-Ecke mehr frei.
static func dead_end_risks(g: AGame, p: int) -> Dictionary:
	var lands := {}
	for v in g.villages_of(p):
		lands[g.board.vertex_island[v]] = true
	# Je Rohstoff (und damit Ware; die Werkstatt geht immer aufs Heimatfeld): 2 = eigenes Feld oder freies Feld auf
	# einer Insel mit eigenem Dorf, 1 = freies Feld nur über See, 0 = nirgends mehr (nur noch Tausch).
	var make: Array = [0, 0, 0, 0, 0]
	for hi in g.board.hexes.size():
		var r := g.board.hex_res(hi)
		if r < 0 or make[r] == 2:
			continue
		var owner := g.field_owner(hi)
		if owner == p:
			make[r] = 2
		elif owner < 0 and g.island_open(p, int(g.board.hexes[hi].island)):
			for vi in g.board.hexes[hi].vertices:
				if g.village_spot_free(vi):
					make[r] = maxi(make[r], 2 if lands.has(int(g.board.hexes[hi].island)) else 1)
	# Seeweg bezahlbar? Seine Waren müssen herstellbar sein, ohne erst über See zu müssen.
	var ship := true
	var cost := g.sealane_cost(p)
	for r in AGame.RAW:
		if cost[AGame.RAW + r] > g.players[p].stock[AGame.RAW + r] and make[r] < 2:
			ship = false
	var no_workshop := false
	var stranded := false
	for st in range(int(g.players[p].monument), g.monument_stages(p)):
		var c := g.monument_cost(p, st)
		for r in AGame.RAW:
			if c[AGame.RAW + r] > g.players[p].stock[AGame.RAW + r]:
				no_workshop = no_workshop or make[r] == 0
				stranded = stranded or (make[r] == 1 and not ship)
	var no_main := false
	var need: Dictionary = g.monument_stage_cfg(p, g.players[p].monument).get("need", {})
	if need.has("main_village") and g.need_value(p, "main_village") < int(need.main_village):
		no_main = true
		for vi in g.board.vertices.size():
			if g.board.islands[g.board.vertex_island[vi]].kind == "main" and g.board.vertices[vi].coastal and g.village_spot_free(vi):
				no_main = false
				break
	return {"no_workshop": no_workshop, "stranded": stranded, "no_main_spot": no_main}


static func format_result(r: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("Archipel-Simulation: %d Partien zu %d, beendet %d, Sackgassen %d" % [r.games, r.count, r.finished, r.stalled])
	var rounds: Array = r.rounds.duplicate()
	rounds.sort()
	if not rounds.is_empty():
		var sum := 0
		for v in rounds:
			sum += int(v)
		lines.append("Runden je Partie: Ø %.1f, Mitte %d, kürzeste %d, längste %d (Züge Ø %.0f)" % [
			float(sum) / rounds.size(), rounds[rounds.size() / 2], rounds[0], rounds[-1], float(sum) / rounds.size() * r.count])
	for id in PEOPLES:
		var played: int = r.played[id]
		if played == 0:
			continue
		var line := "  %-14s Siege %3d (%.1f %% seiner Partien), Ø Monument-Stufe %.2f" % [
			id, r.wins[id], 100.0 * r.wins[id] / played, float(r.stage_sum[id]) / played]
		var fin: Array = r.finish[id]
		if not fin.is_empty():
			fin.sort()
			var fsum := 0
			for v in fin:
				fsum += int(v)
			line += ", fertig in Runde Ø %.1f (Mitte %d, %d von %d)" % [float(fsum) / fin.size(), fin[fin.size() / 2], fin.size(), played]
		lines.append(line)
	lines.append("Siege je Sitzplatz: %s" % str(r.seat_wins))
	var per := float(maxi(1, r.games))
	lines.append("Je Partie: Seewege %.1f, Handelsposten %.1f, Dörfer %.1f" % [r.stats.routes / per, r.stats.posts / per, r.stats.villages / per])
	var b: Dictionary = r.stats.builds
	var keys := b.keys()
	keys.sort()
	var parts: Array[String] = []
	for k in keys:
		parts.append("%s %.1f" % [k, b[k] / per])
	lines.append("Bauten je Partie: " + ", ".join(parts))
	lines.append("Herstellungen von Hand je Partie: %.1f" % (r.stats.crafts / per))
	lines.append("Mögliche Sackgassen: nötige Ware nirgends mehr herstellbar in %d Partien (%d Züge); nur über See, aber ohne Schiff in %d Partien (%d Züge); Hauptinsel ohne freie Küsten-Ecke für die Stufe in %d Partien (%d Züge)" % [
		r.stats.no_workshop_games, r.stats.no_workshop_turns, r.stats.stranded_games, r.stats.stranded_turns, r.stats.no_main_spot_games, r.stats.no_main_spot_turns])
	lines.append("Proviant: %.1f Mal je Partie, je %.1f Güter; Sturm zog %.2f Mal je Partie von selbst zum Marktplatz" % [r.stats.provisions / per, float(r.stats.provision_goods) / maxi(1, r.stats.provisions), r.stats.storm_auto / per])
	lines.append("Sturm: %.1f Mal je Partie versetzt, davon %.0f %% auf eine Heimatinsel" % [r.stats.storms / per, 100.0 * r.stats.storm_home / maxi(1, r.stats.storms)])
	lines.append("  Heimatinsel am Stück im Sturm: " + streak_text(r.stats.storm_streaks))
	lines.append("  dasselbe Heimatfeld am Stück: " + streak_text(r.stats.storm_field_streaks))
	var share: Array = r.stats.storm_share.duplicate()
	share.sort()
	if not share.is_empty():
		lines.append("  Anteil der Züge mit Sturm auf der eigenen Heimatinsel: Mitte %.0f %%, 95 %% bis %.0f %%, höchstens %.0f %%" % [
			100.0 * share[share.size() / 2], 100.0 * share[int(share.size() * 0.95)], 100.0 * share[-1]])
	for e in r.errors.slice(0, 12):
		lines.append("FEHLER " + str(e))
	return "\n".join(lines)
