extends SceneTree
## Zeigt den Verlauf einer Archipel-Partie für ein Volk (Fehlersuche und Balance).
##   godot --headless --audio-driver Dummy --path . -s res://tests/archipel_trace.gd -- [Seed] [Volk]

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() >= 1 else 1
	var who := str(args[1]) if args.size() >= 2 else "handelsliga"
	var g := AGame.new()
	g.setup(AGame.load_config(), ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], seed_value)
	var bot := ABot.new(seed_value)
	var me := 0
	for p in g.players.size():
		if g.players[p].people == who:
			me = p
	var log: Array = []
	g.event.connect(func(kind: String, data: Dictionary):
		if int(data.get("player", -1)) == me and kind in ["built", "bank_trade", "ship_arrived", "fleiss", "crafted"]:
			log.append(kind + (":" + str(data.what) if data.has("what") else "")))
	while g.phase != AGame.Phase.GAME_OVER:
		var was := g.current
		var kind := bot.step(g)
		if kind == "end" and was == me:
			var prod: Array = [0, 0, 0, 0, 0]
			var work: Array = [0, 0, 0, 0, 0]
			for b in g.buildings_of(me):
				if b.kind == "prod":
					prod[b.ware] += int(b.level)
				else:
					work[b.ware] += int(b.level)
			print("R%02d %s | Stufe %d | Prod %s Werk %s | %s" % [g.round_no, AGame.describe(g.players[me].stock), g.players[me].monument, str(prod), str(work), " ".join(log)])
			log.clear()
	print("Sieger: ", g.players[g.winner].people if g.winner >= 0 else "keiner", " nach Runde ", g.round_no)
	quit(0)
