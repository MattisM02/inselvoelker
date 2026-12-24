extends SceneTree
## Aufbau NEU: Messlauf der Computer-Dörfer. Jede Stufe baut auf mehreren Welten ihr Dorf; gedruckt wird der
## Stand je Spielminuten-Marke (Bewohner, Gebäude, Wächter, Schmuck, Vorrat).
##   godot --headless --audio-driver Dummy --path . -s res://tools/dorf_bot_sim.gd -- [--minuten=20] [--welten=3]

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")


func _initialize() -> void:
	var minutes := 20
	var worlds := 3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minuten="):
			minutes = int(arg.trim_prefix("--minuten="))
		elif arg.begins_with("--welten="):
			worlds = int(arg.trim_prefix("--welten="))
	var cfg := DGame.load_config()
	for level in ["easy", "medium", "hard"]:
		for w in worlds:
			var g := DGame.new()
			g.setup(cfg, ["bergvolk", "handelsliga", "waldlaeufer"], 11 + w * 17)
			var bots: Array = []
			for p in 3:
				bots.append(DBot.new(g, p, level))
			var t0 := Time.get_ticks_msec()
			for m in minutes:
				for k in 60 * DGame.TICKS_PER_SECOND:
					g.step()
					for b in bots:
						b.tick()
				if (m + 1) % 5 == 0:
					var line := "%s Welt %d Min %2d:" % [level, w, m + 1]
					for p in 3:
						var built := 0
						var sites := 0
						for b in g.buildings:
							if int(b.p) == p:
								if bool(b.done):
									built += 1
								else:
									sites += 1
						var deco := 0
						for d in g.decor:
							if int(d.p) == p:
								deco += 1
						line += "  [Bew %d/%d Geb %d+%d Wä %d Schm %d Frei %d Vorrat %s Ziel %s Abg %d]" % [g.pop(p), g.beds(p), built, sites,
							g.guards(p).size(), deco, g.idle_count(p), str(g.players[p].res), bots[p].goal, bots[p].refused]
					print(line)
			print("  (%d ms)" % (Time.get_ticks_msec() - t0))
	quit(0)
