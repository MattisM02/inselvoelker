extends SceneTree
## Schlüsselt die Dauer der Archipel-Computerzüge nach Abschnitten auf (Modus des Bildschirms) und zählt Schritte.
## Aufruf (echte Zeit, ohne --fixed-fps): godot --headless --audio-driver Dummy -s res://tools/zugfluss_probe_archipel.gd -- <stufe> <seed> [züge] [spieler] [brett]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var s = load("res://scripts/archipel/a_screen.gd").new()
	root.add_child(s)
	var count := int(a[3]) if a.size() > 3 else 4
	var seats: Array = []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"].slice(0, count):
		seats.append({"people": p, "bot": true, "device": -10, "name": ""})
	var opts := {"mode": "archipel", "speed": a[0], "test": true}
	if a.size() > 4:
		opts["board_size"] = a[4]
	s.start(seats, opts, int(a[1]))
	var turns: Array = []
	var want := int(a[2]) if a.size() > 2 else 60
	var cur: int = s.game.current
	var t := 0.0
	var buckets := {}
	var last := Time.get_ticks_usec()
	while turns.size() < want and s.mode != "over":
		await process_frame
		# Echte Zeit: mit --fixed-fps liefen die Rechenschritte des Computers (Arbeitsthread) zu lang.
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000000.0
		last = now
		t += dt
		buckets[s.mode] = buckets.get(s.mode, 0.0) + dt
		if s.game.current != cur:
			turns.append(t)
			cur = s.game.current
			t = 0.0
	turns.sort()
	var n := float(turns.size())
	print("== Archipel %s, seed %s, %d Spieler: ein Computerzug median %.2f p90 %.2f max %.2f n %d" % [a[0], a[1], count, turns[turns.size() / 2], turns[turns.size() * 9 / 10], turns[-1], turns.size()])
	var ks := buckets.keys()
	ks.sort()
	for k in ks:
		print("   %-10s %.2f s je Zug" % [k, buckets[k] / n])
	quit()
