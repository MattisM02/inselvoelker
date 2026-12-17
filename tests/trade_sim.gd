extends SceneTree
## Spielerhandel vorher/nachher (headless). Aufruf:
##   godot --headless --path . --script res://tests/trade_sim.gd -- [Partien] [Startseed]
## Vier Computer (Mittel) spielen; in jedem Zug von Sitz 0 wird einmal nachgerechnet, ob ein einfacher
## 1:1-Wunsch (eine fehlende Karte gegen eine übrige) klappt. Das Spiel selbst bleibt unverändert.
##   Vorher: ein ausgeloster zahlungsfähiger Partner, vier Auswahlschritte je Angebot.
##   Nachher: „An alle“ im Handelsfenster, nach der Absage der billigste Gegenvorschlag.

const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const TradeCounter = preload("res://scripts/ai/trade_counter.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 200
	var seed_value := int(args[1]) if args.size() > 1 else 1
	var s := {"wishes": 0, "one": 0, "all": 0, "counter": 0, "keys_old": 0, "keys_old_all": 0, "keys_new": 0, "us": 0, "us_max": 0, "finds": 0}
	for gi in n:
		_play(gi, seed_value, s)
	var w := maxf(1.0, s.wishes)
	print("Handels-Simulation: %d Partien, %d Wünsche" % [n, s.wishes])
	print("  Vorher, ein Partner:          %.1f %% klappen, %.1f Tastendrücke" % [100.0 * s.one / w, s.keys_old / w])
	print("  Vorher, alle nacheinander:    %.1f Tastendrücke, bis jemand annimmt oder alle abgelehnt haben" % (s.keys_old_all / w))
	print("  Nachher, An alle:             %.1f %% klappen, %.1f Tastendrücke" % [100.0 * s.all / w, s.keys_new / w])
	print("  Nachher, mit Gegenvorschlag:  %.1f %% bekommen ein Geschäft" % (100.0 * (s.all + s.counter) / w))
	print("  Suche Gegenvorschlag: %.2f ms im Mittel, %.2f ms höchstens" % [s.us / 1000.0 / maxf(1.0, s.finds), s.us_max / 1000.0])
	quit()


func _play(gi: int, seed_value: int, s: Dictionary) -> void:
	var g = Game.new()
	var peoples: Array = []
	for k in 4:
		peoples.append(PEOPLES[(k + gi) % 4])
	g.setup(Game.load_config(), peoples, seed_value * 100003 + gi)
	var weights := Bot.load_weights()
	var bot = Bot.new(seed_value * 31 + gi, weights)
	var judge = Bot.new(seed_value * 17 + gi, weights)
	bot.levels = {0: "medium", 1: "medium", 2: "medium", 3: "medium"}
	judge.levels = bot.levels.duplicate()
	var last := -1
	var steps := 0
	while g.phase != Game.Phase.GAME_OVER and g.turn_number <= 1000 and steps < 200000:
		steps += 1
		if g.phase == Game.Phase.MAIN and g.active == 0 and g.turn_number != last:
			last = g.turn_number
			_measure(g, judge, s)
		bot.step(g)


func _measure(g, judge, s: Dictionary) -> void:
	var have: Array = g.players[0].res
	var target: Array = judge._target_cost(g, 0)
	var need: Array = judge._missing(have, target)
	var w := -1
	var gi := -1
	for r in Res.COUNT:
		if need[r] > 0 and w < 0 and [1, 2, 3].any(func(q): return g.players[q].res[r] > 0):
			w = r
		if have[r] > int(target[r]) and (gi < 0 or have[r] - target[r] > have[gi] - target[gi]):
			gi = r
	if w < 0 or gi < 0:
		return
	var give := Res.empty()
	var want := Res.empty()
	give[gi] = 1
	want[w] = 1
	var can: Array = [1, 2, 3].filter(func(q): return g.can_afford(q, want))
	var yes: Array = can.filter(func(q): return judge.trade_verdict(g, q, {"from": 0, "to": q, "give": give, "want": want}).yes)
	s.wishes += 1
	# Alte Wahl je Angebot: Geben (hin, +1, A), Wollen (hin, +1, A), Partner (hin, A); „Handel öffnen“ zählt beidseits nicht.
	var pick: int = can[judge.rng.randi() % can.size()]
	var cost := func(q: int) -> int: return _way(gi, 5) + 2 + _way(w, 5) + 2 + can.find(q) + 1
	s.keys_old += cost.call(pick)
	s.one += 1 if yes.has(pick) else 0
	for q in can:
		s.keys_old_all += cost.call(q)
		if yes.has(q):
			break
	# Neues Fenster: zum ersten Rohstoff, Hoch/Runter, zum zweiten, Hoch/Runter, A; Gegenvorschlag mit X.
	s.keys_new += mini(_way(gi, 6), _way(w, 6)) + _way(absi(gi - w), 6) + 3
	if not yes.is_empty():
		s.all += 1
		return
	var found := false
	for q in can:
		var t := Time.get_ticks_usec()
		found = not TradeCounter.find(g, judge, q, 0, give, want).is_empty() or found
		t = Time.get_ticks_usec() - t
		s.us += t
		s.us_max = maxi(s.us_max, t)
		s.finds += 1
	if found:
		s.counter += 1
		s.keys_new += 1


func _way(i: int, n: int) -> int:
	return mini(i, n - i)
