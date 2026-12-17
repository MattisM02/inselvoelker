extends SceneTree
## Stufen der Computergegner im Vergleich (headless). Aufruf:
##   godot --headless --path . --script res://tests/level_sim.gd -- [Partien] [Startseed]
## Jede Partie: drei Computer mit den Stufen Leicht, Mittel, Schwer, Völker und Sitzreihenfolge
## reihum gewechselt. Gibt die Siegquote je Stufe aus (Erwartung: Schwer > Mittel > Leicht).

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const ORDER: Array = ["easy", "medium", "hard"]
const TURN_CAP := 1000


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 300
	var seed_value := int(args[1]) if args.size() > 1 else 1
	var r := run(n, seed_value)
	print("Stufen-Simulation: %d Partien, 3 Computer (Leicht, Mittel, Schwer)" % n)
	for lv in ORDER:
		print("  %-7s %4d Siege  %5.1f %%" % [Bot.level_name(lv), r.wins[lv], 100.0 * r.wins[lv] / maxf(1.0, r.finished)])
	print("  Durchschnitt %.1f Züge, %d ohne Sieger" % [r.avg_turns, n - r.finished])
	quit()


## Spielt n Partien; liefert {wins: {Stufe: Siege}, finished, avg_turns}.
static func run(n: int, seed_value := 1) -> Dictionary:
	var cfg := Game.load_config()
	var weights := Bot.load_weights()
	var wins := {"easy": 0, "medium": 0, "hard": 0}
	var finished := 0
	var turns := 0
	for gi in n:
		# Sitz und Volk je Stufe reihum, damit weder Startspieler noch Volk den Vergleich verzerren.
		var levels: Array = []
		for k in 3:
			levels.append(ORDER[(k + gi) % 3])
		var peoples: Array = []
		for k in 3:
			peoples.append(PEOPLES[(k + gi / 3) % PEOPLES.size()])
		var g = Game.new()
		g.setup(cfg, peoples, seed_value * 100003 + gi)
		var bot = Bot.new(seed_value * 31 + gi, weights)
		var seats: Array = []
		for lv in levels:
			seats.append({"bot": true, "level": lv})
		bot.set_levels_from_seats(seats)
		var steps := 0
		while g.phase != Game.Phase.GAME_OVER and g.turn_number <= TURN_CAP and steps < 200000:
			steps += 1
			bot.step(g)
		if g.phase == Game.Phase.GAME_OVER and g.winner >= 0:
			finished += 1
			turns += g.turn_number
			wins[levels[g.winner]] += 1
	return {"wins": wins, "finished": finished, "avg_turns": float(turns) / maxf(1.0, float(finished))}
