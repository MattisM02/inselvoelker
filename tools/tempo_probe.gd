extends SceneTree
## Misst Tempo-Vorschläge fürs Archipel (A-14): Runden und Züge je Partie mit Computergegnern.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://tools/tempo_probe.gd -- <variante> [Partien] [Seed] [Spieler]
## Varianten: basis, ertrag, nachbar, start, monument, fleiss, nachbar_monument

const Sim = preload("res://tests/archipel_sim.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var name := str(a[0]) if a.size() > 0 else "basis"
	var n := int(a[1]) if a.size() > 1 else 200
	var seed_value := int(a[2]) if a.size() > 2 else 1
	var count := int(a[3]) if a.size() > 3 else 4
	var cfg := AGame.load_config()
	for part in name.split("_"):
		apply(cfg, part)
	var r := Sim.run_games(n, seed_value, count, cfg)
	var sum := 0
	for x in r.rounds:
		sum += int(x)
	var sorted: Array = r.rounds.duplicate()
	sorted.sort()
	var wins := ""
	for id in Sim.PEOPLES:
		wins += " %s %.0f%%" % [id.substr(0, 4), 100.0 * r.wins[id] / maxi(1, r.played[id])]
	print("TEMPO %s spieler=%d partien=%d fertig=%d sackgassen=%d runden=%.1f mitte=%d laengste=%d zuege=%.1f |%s" % [
		name, count, n, r.finished, r.stalled, float(sum) / maxi(1, r.rounds.size()),
		int(sorted[sorted.size() / 2]) if not sorted.is_empty() else 0, int(sorted[-1]) if not sorted.is_empty() else 0,
		float(r.stats.turns) / maxi(1, n), wins])
	quit()


func apply(cfg: Dictionary, part: String) -> void:
	match part:
		"ertrag":  # jedes Ertragsgebäude liefert 1 mehr
			cfg.rules["yield_bonus"] = 1
		"nachbar":  # jedes Ertragsgebäude liefert auch 1 bei der Nachbarzahl
			cfg.rules["near_from_level"] = 1
		"start":  # doppelter Startvorrat, 4 statt 3 Startgebäude je Dorf
			for k in cfg.start.stock:
				cfg.start.stock[k] = int(cfg.start.stock[k]) * 2
			cfg.start["free_buildings_per_village"] = 4
			for t in cfg.get("tuning", []):
				if t.has("start"):
					t.start.erase("stock")
		"monument":  # Monument ein Viertel billiger
			for id in cfg.monuments:
				for st in cfg.monuments[id].stages:
					for k in st.cost:
						st.cost[k] = maxi(1, int(round(float(st.cost[k]) * 0.75)))
			for t in cfg.get("tuning", []):
				t.erase("monuments")
		"fleiss":  # wer leer ausgeht, bekommt sofort 1 Rohstoff
			cfg.rules["fleiss_for_resource"] = 1
		_:
			pass
