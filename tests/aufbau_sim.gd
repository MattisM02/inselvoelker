extends SceneTree
## Aufbau NEU („Dorf“): Computer gegen Computer ohne Fenster und ohne Ton, ganze Partien bis zum Sieg oder zur Zeitgrenze.
## Für das Dauertraining der Brutal-Gewichte (tests/aufbau_evolve.gd) und zum Nachmessen der Stufen.
##   godot --headless --audio-driver Dummy --path . --script res://tests/aufbau_sim.gd -- [Partien] [Seed]
##       [--levels=brutal,hard] [--goal=20] [--minutes=40] [--fight=alle] [--wild=mittel] [--weights=res://…json]
## Ablauf: Partie k spielt in Welt Seed+k/2; jede Welt zweimal mit getauschten Plätzen (kein Startvorteil). Ziel „dorf“
## (zuerst goal Bewohner). Gibt je Partie den Sieger aus und am Ende Siege je Stufe, Quote und mittlere Dauer.
## Deterministisch: gleiche Angaben, gleiche Ergebnisse. Ende mit 0 (alles gelaufen) oder 1 (Fehler).

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")

const PEOPLES: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

var games := 10
var base_seed := 1
var levels: Array = ["brutal", "hard"]
var goal := 20
var minutes := 40.0
var fight := "alle"
var wild := "mittel"
var weights_path := ""


func _initialize() -> void:
	var nums: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.trim_prefix("--levels=").split(","))
		elif a.begins_with("--goal="):
			goal = int(a.get_slice("=", 1))
		elif a.begins_with("--minutes="):
			minutes = float(a.get_slice("=", 1))
		elif a.begins_with("--fight="):
			fight = a.get_slice("=", 1)
		elif a.begins_with("--wild="):
			wild = a.get_slice("=", 1)
		elif a.begins_with("--weights="):
			weights_path = a.trim_prefix("--weights=")
		elif a.is_valid_int():
			nums.append(int(a))
		else:
			printerr("Unbekanntes Argument: " + a)
			quit(2)
			return
	if nums.size() >= 1:
		games = maxi(1, int(nums[0]))
	if nums.size() >= 2:
		base_seed = int(nums[1])
	for lv in levels:
		if not DBot.is_level(str(lv)):
			printerr("Unbekannte Stufe: %s" % lv)
			quit(2)
			return
	var w := {}
	if weights_path != "":
		w = DBot.load_weights(weights_path)
	var cfg := DGame.load_config()
	var seat_w: Array = []
	for lv in levels:
		seat_w.append(w if str(lv) == "brutal" else {})
	var res := run_games(cfg, games, base_seed, levels, seat_w, goal, minutes, fight, wild, true)
	print("AUFBAU_SIM Ergebnis: %d Partien, %d entschieden, mittlere Dauer %.1f min" % [games, int(res.finished), float(res.avg_minutes)])
	for k in levels.size():
		print("  %s (Eintrag %d): %d Siege (%.0f %%)" % [levels[k], k + 1, int(res.wins[k]),
			100.0 * float(res.wins[k]) / maxf(1.0, float(res.finished))])
	quit(0 if res.errors.is_empty() else 1)


## Spielt n Partien. levels und weights je Stufen-Eintrag (Eintrag k = Spieler k in den geraden Partien, in den
## ungeraden tauschen erster und zweiter Eintrag ihren Platz). wins zählt je Eintrag, nicht je Platz.
static func run_games(cfg: Dictionary, n: int, seed0: int, lvls: Array, seat_w: Array, goal_n := 20, mins := 40.0,
		fight_mode := "alle", wild_level := "mittel", verbose := false) -> Dictionary:
	var wins: Array = []
	wins.resize(lvls.size())
	wins.fill(0)
	var finished := 0
	var total_min := 0.0
	var errors: Array = []
	for k in n:
		var order: Array = range(lvls.size())
		if k % 2 == 1 and order.size() >= 2:
			order[0] = 1
			order[1] = 0
		var lv: Array = []
		var ws: Array = []
		for e in order:
			lv.append(lvls[e])
			ws.append(seat_w[e] if e < seat_w.size() else {})
		var r := play(cfg, lv, ws, seed0 + k / 2, goal_n, mins, fight_mode, wild_level)
		if r.has("error"):
			errors.append(r.error)
			continue
		var w := int(r.winner)
		if w >= 0:
			finished += 1
			wins[order[w]] += 1
			total_min += float(r.minutes)
		if verbose:
			print("Partie %d (Welt %d): %s" % [k + 1, seed0 + k / 2,
				("Sieger %s nach %.1f min" % [lv[w], float(r.minutes)]) if w >= 0 else "kein Sieger"])
	return {"wins": wins, "finished": finished, "avg_minutes": total_min / maxf(1.0, float(finished)), "errors": errors}


## Eine Partie: Rückgabe {winner (Platz, -1 = keiner bis zur Zeitgrenze), minutes, refused} oder {error}.
static func play(cfg: Dictionary, lv: Array, ws: Array, seed_value: int, goal_n := 20, mins := 40.0,
		fight_mode := "alle", wild_level := "mittel") -> Dictionary:
	var g := DGame.new()
	g.setup(cfg, PEOPLES.slice(0, lv.size()), seed_value, wild_level, "dorf", goal_n, fight_mode)
	if g.players.size() != lv.size():
		return {"error": "Partie ließ sich nicht anlegen (Welt %d)" % seed_value}
	var bots: Array = []
	for p in lv.size():
		bots.append(DBot.new(g, p, str(lv[p]), ws[p] if p < ws.size() else {}))
	var limit := int(mins * 60.0 * DGame.TICKS_PER_SECOND)
	for t in limit:
		g.step()
		for b in bots:
			b.tick()
		if g.winner >= 0:
			break
	var refused := 0
	for b in bots:
		refused += int(b.refused)
	return {"winner": g.winner, "minutes": float(g.tick) / DGame.TICKS_PER_SECOND / 60.0, "refused": refused}
