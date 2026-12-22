extends SceneTree
## Misst Balance- und Tempo-Vorschläge fürs Archipel: Runden, Züge und Siege je Volk mit Computergegnern.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://tools/tempo_probe.gd -- <änderung.json oder -> [Partien] [Seed] [Spieler]
## Die Datei wird tief über data/archipel.json gelegt (z. B. {"monuments": {"bergvolk": {"stages": {"2": {"cost": {"ashlar": 6}}}}}});
## in Listen nennt der Schlüssel den Eintrag. Ein Kostenblock ("cost") wird ganz ersetzt.

const Sim = preload("res://tests/archipel_sim.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var file := str(a[0]) if a.size() > 0 else "-"
	var n := int(a[1]) if a.size() > 1 else 200
	var seed_value := int(a[2]) if a.size() > 2 else 1
	var count := int(a[3]) if a.size() > 3 else 4
	var cfg := AGame.load_config()
	if file != "-":
		var patch = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not patch is Dictionary:
			printerr("Änderung nicht lesbar: ", file)
			quit(1)
			return
		overlay(cfg, patch)
	var r := Sim.run_games(n, seed_value, count, cfg)
	var sum := 0
	for x in r.rounds:
		sum += int(x)
	var sorted: Array = r.rounds.duplicate()
	sorted.sort()
	var wins := ""
	for id in Sim.PEOPLES:
		wins += " %s %.1f%%" % [id.substr(0, 4), 100.0 * r.wins[id] / maxi(1, r.played[id])]
	print("TEMPO %s spieler=%d partien=%d fertig=%d sackgassen=%d runden=%.1f mitte=%d laengste=%d zuege=%.1f sitz=%s |%s" % [
		file.get_file(), count, n, r.finished, r.stalled, float(sum) / maxi(1, r.rounds.size()),
		int(sorted[sorted.size() / 2]) if not sorted.is_empty() else 0, int(sorted[-1]) if not sorted.is_empty() else 0,
		float(r.stats.turns) / maxi(1, n), str(r.get("seat_wins", [])), wins])
	quit()


static func overlay(base, patch: Dictionary) -> void:
	for key in patch:
		var k = int(key) if base is Array else key
		if patch[key] is Dictionary and str(key) != "cost" and (base is Array or base.has(k)) and (base[k] is Dictionary or base[k] is Array):
			overlay(base[k], patch[key])
		else:
			base[k] = patch[key]
