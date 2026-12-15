extends SceneTree
## Balancing-Bericht: Siegquote je Volk mit 95-%-Konfidenzintervall (Wilson). Aufruf:
##   godot --headless --path . --script res://tests/balance_report.gd -- [Partien] [Startseed]
## Standard: 4000 Partien ab Seed 1, Sitzplätze zufällig gemischt (siehe sim.gd).
## Ziel laut SPEC: jedes Volk 22–28 % der 4er-Partien. Exit-Code 0 = alle Quoten im Ziel,
## 1 = eine Quote außerhalb, 2 = Fehler in der Simulation oder falscher Aufruf.

const Sim = preload("res://tests/sim.gd")

const TARGET_MIN := 0.22
const TARGET_MAX := 0.28
const Z95 := 1.96


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var n := 4000
	var seed_value := 1
	if args.size() >= 1:
		if not args[0].is_valid_int() or int(args[0]) <= 0:
			printerr("Partienzahl muss eine positive ganze Zahl sein: %s" % args[0])
			quit(2)
			return
		n = int(args[0])
	if args.size() >= 2:
		if not args[1].is_valid_int():
			printerr("Seed muss eine ganze Zahl sein: %s" % args[1])
			quit(2)
			return
		seed_value = int(args[1])
	var r := Sim.run_games(n, seed_value)
	print(report(r, seed_value))
	if not r.errors.is_empty():
		quit(2)
		return
	quit(0 if all_in_target(r) else 1)


## Wilson-Intervall für k Erfolge aus n Versuchen. Liefert [unten, oben].
static func wilson(k: int, n: int, z := Z95) -> Array:
	if n <= 0:
		return [0.0, 1.0]
	var p := float(k) / float(n)
	var z2 := z * z
	var denom := 1.0 + z2 / n
	var center := (p + z2 / (2.0 * n)) / denom
	var half := z * sqrt(p * (1.0 - p) / n + z2 / (4.0 * n * n)) / denom
	return [maxf(0.0, center - half), minf(1.0, center + half)]


static func all_in_target(r: Dictionary) -> bool:
	if r.finished <= 0:
		return false
	for id in Sim.PEOPLES:
		var q := float(r.wins[id]) / float(r.finished)
		if q < TARGET_MIN or q > TARGET_MAX:
			return false
	return true


static func report(r: Dictionary, seed_value: int) -> String:
	var lines: Array[String] = []
	lines.append("Balancing: %d Partien (Seed %d), beendet %d, Ø Züge %.1f" % [r.games, seed_value, r.finished, r.avg_turns])
	lines.append("  %-14s %6s %7s   %s" % ["Volk", "Siege", "Quote", "95-%-KI"])
	for id in Sim.PEOPLES:
		var k: int = r.wins[id]
		var q := float(k) / maxf(1.0, float(r.finished))
		var ci := wilson(k, r.finished)
		var mark := "ok" if q >= TARGET_MIN and q <= TARGET_MAX else "AUSSERHALB"
		lines.append("  %-14s %6d %6.1f %%   %4.1f–%4.1f %%   %s" % [id, k, 100.0 * q, 100.0 * ci[0], 100.0 * ci[1], mark])
	lines.append("  Siege nach Sitz (0 = Startspieler): %s" % str(r.seat_wins))
	lines.append("  Ziel: %d–%d %% je Volk" % [roundi(TARGET_MIN * 100), roundi(TARGET_MAX * 100)])
	for e in r.errors:
		lines.append("  FEHLER: " + e)
	return "\n".join(lines)
