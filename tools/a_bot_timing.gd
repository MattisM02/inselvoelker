extends SceneTree
## Rechenzeit des Archipel-Computers je Schritt (headless): Aufruf
##   godot --headless --audio-driver Dummy --path . -s res://tools/a_bot_timing.gd -- [Partien] [Spieler]
## Gibt je Schrittart Median, 99 % und Höchstwert aus (bot.step, wie im Spiel im Hauptthread).

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() >= 1 and args[0].is_valid_int() else 6
	var count := int(args[1]) if args.size() >= 2 and args[1].is_valid_int() else 4
	var cfg := AGame.load_config()
	var by := {}
	for gi in n:
		var g := AGame.new()
		g.setup(cfg, ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"].slice(0, count), 1000 + gi)
		var bot := ABot.new(31 + gi)
		var steps := 0
		while g.phase != AGame.Phase.GAME_OVER and steps < 50000:
			steps += 1
			var t0 := Time.get_ticks_usec()
			var what := bot.step(g)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			if not by.has(what):
				by[what] = []
			by[what].append(ms)
	for k in by.keys():
		var a: Array = by[k]
		a.sort()
		print("ABOT %-10s %6d Schritte, Median %6.2f ms, 99 %% %6.2f ms, max %6.2f ms" % [k, a.size(), a[a.size() / 2], a[int(a.size() * 0.99)], a[-1]])
	quit(0)
