extends SceneTree
## Aufbau: Die drei Stufen des Computers sind nachweislich verschieden stark. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_stufen_test.gd
## Je Paarung 48 Partien, zwei Plätze je Stufe; Sitzfolge und Völker wechseln reihum (tests/aufbau_sim.gd, duel),
## damit weder Startplatz noch Volk den Ausschlag geben. Die Partien sind fest (Startwerte), das Ergebnis also auch:
## Die Schwellen liegen mit Abstand unter den gemessenen Werten und schlagen an, wenn eine Änderung die Staffelung
## einebnet. Gemessen am 24.12.2026: Schwer–Leicht 81 %, Schwer–Mittel 75 %, Mittel–Leicht 63 %.
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const Sim = preload("res://tests/aufbau_sim.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const GAMES := 48
## [stärkere Stufe, schwächere Stufe, Mindestanteil der Siege der stärkeren in Prozent]
const PAIRS: Array = [["hard", "easy", 70.0], ["hard", "medium", 62.0], ["medium", "easy", 55.0]]

var passed := 0
var failed := 0


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func _initialize() -> void:
	ErrorGuard.install()
	var acfg := BGame.load_aufbau()
	# Jede Stufe hat ihre Werte in aufbau.json.
	var bot: Dictionary = acfg.get("bot", {})
	for key in ["think_seconds", "actions", "trade_gap", "trade_finish", "storm_guards"]:
		for level in ["easy", "medium", "hard"]:
			check(bot.get(key, {}).has(level), "aufbau.json: bot.%s.%s fehlt" % [key, level])
	check(float(bot.think_seconds.easy) > float(bot.think_seconds.medium) and float(bot.think_seconds.medium) > float(bot.think_seconds.hard),
		"Leicht denkt seltener nach als Mittel, Mittel seltener als Schwer")
	check(float(bot.trade_gap.easy) > float(bot.trade_gap.medium) and float(bot.trade_gap.medium) > float(bot.trade_gap.hard),
		"Leicht lässt Rohstoffe länger liegen als Mittel, Mittel länger als Schwer")
	for pair in PAIRS:
		var d := Sim.duel(str(pair[0]), str(pair[1]), GAMES)
		var share := 100.0 * float(d.a) / maxf(1.0, float(d.a + d.b))
		print("  %-6s gegen %-6s  %2d : %-2d Siege (%.0f %%), Punkte %d : %d" % [pair[0], pair[1], d.a, d.b, share, d.vp_a, d.vp_b])
		check(int(d.open) == 0, "%s gegen %s: jede Partie endet mit einem Sieger (%d offen)" % [pair[0], pair[1], d.open])
		check(share >= float(pair[2]), "%s gewinnt gegen %s mindestens %.0f %% der Partien (ist %.0f %%)" % [pair[0], pair[1], pair[2], share])
		check(int(d.vp_a) > int(d.vp_b), "%s sammelt mehr Siegpunkte als %s (%d : %d)" % [pair[0], pair[1], d.vp_a, d.vp_b])
		var minutes: Array = d.minutes
		minutes.sort()
		check(not minutes.is_empty() and float(minutes[minutes.size() - 1]) <= 60.0, "%s gegen %s: keine Partie dauert über eine Stunde" % [pair[0], pair[1]])
	# Auch unter sich spielt jede Stufe ihre Partien zu Ende (vier gleiche Computer).
	for level in ["easy", "medium", "hard"]:
		for seed_value in [301, 302, 303]:
			var g: BGame = Sim.play(seed_value, [level])
			check(g.winner >= 0, "vier Computer der Stufe %s: Partie %d endet mit einem Sieger" % [level, seed_value])
	print("AUFBAU_STUFEN_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))
