extends SceneTree
## Messung für das Balancing des Aufbaus (scripts/dorf): Computer-Dörfer je Stufe über mehrere Welten, dazu
## Kampfdauer am Räuberlager. Ändert nichts, druckt nur Zahlen.
##   godot --headless --audio-driver Dummy --path . -s res://tools/dorf_balance.gd

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")
const Res = preload("res://scripts/core/res.gd")

const LEVELS: Array = ["easy", "medium", "hard"]
const PEOPLES: Array = ["bergvolk", "handelsliga", "waldlaeufer"]
const MARKS: Array = [1, 2, 4, 6, 10, 15, 20]


func _initialize() -> void:
	var cfg := DGame.load_config()
	if "--nur-kampf" in OS.get_cmdline_user_args():
		_fights(cfg)
		quit(0)
		return
	for seed_value in [11, 28, 45]:
		var g := DGame.new()
		g.setup(cfg, PEOPLES, seed_value)
		var bots: Array = []
		for p in 3:
			bots.append(DBot.new(g, p, str(LEVELS[p])))
		var first := [-1, -1, -1]
		var idle := [0, 0, 0]
		var samples := 0
		var m := 0
		for k in int(20 * 60 * DGame.TICKS_PER_SECOND):
			g.step()
			for b in bots:
				b.tick()
			if k % 50 == 0:
				samples += 1
				for p in 3:
					idle[p] += g.idle_count(p)
			for p in 3:
				if first[p] < 0:
					for b in g.buildings:
						if int(b.p) == p and bool(b.done) and str(b.type) != "dorfplatz":
							first[p] = k / 10
							break
			if m < MARKS.size() and k + 1 == int(MARKS[m]) * 600:
				var line := "Welt %d  %2d min:" % [seed_value, MARKS[m]]
				for p in 3:
					var n := 0
					for b in g.buildings:
						if int(b.p) == p and bool(b.done):
							n += 1
					line += "  %s pop %2d bau %2d wa %d vorrat %s" % [str(LEVELS[p]).substr(0, 1), g.pop(p), n, g.guards(p).size(), str(g.players[p].res)]
				print(line)
				m += 1
		var ln := "Welt %d: erster Bau nach s %s, Leerlauf je Messung %s" % [seed_value, str(first), str([float(idle[0]) / samples, float(idle[1]) / samples, float(idle[2]) / samples])]
		print(ln)
	_fights(cfg)
	quit(0)


## Wächter gegen ein Lager: Wie lange dauert es, wer verliert wen?
func _fights(cfg: Dictionary) -> void:
	for n in [1, 2, 3, 4, 6]:
		var g := DGame.new()
		g.setup(cfg, ["bergvolk", "handelsliga"], 11, "mittel", "frei", 0, "raeuber")
		if g.camps.is_empty():
			print("keine Lager")
			return
		var c: Dictionary = g.camps[0]
		var p := 0
		for k in n:
			var isl := g._add_islander(p, g._hall(p))
			isl.task = "guard"
			isl.x = float(c.x) + 1.0
			isl.z = float(c.z) + 1.0 + k * 0.3
			g._post(isl, Vector2(c.x, c.z))
		var hp0 := int(c.hp)
		var t := 0
		while t < 6000 and not bool(c.gone) and g.guards(p).size() > 0:
			g.step()
			t += 1
		print("%d Wächter gegen %d Räuber (%d LP): %s nach %.1f s, übrig %d Wächter, Lager %d LP" % [n, int(c.men), hp0,
			"geräumt" if bool(c.gone) else "abgebrochen", t / 10.0, g.guards(p).size(), int(c.hp)])
