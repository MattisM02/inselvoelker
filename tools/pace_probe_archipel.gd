extends SceneTree
## Misst die Dauer der Computerzüge im Archipel (nur Computer), je Stufe der Spielgeschwindigkeit.
## Aufruf: godot --headless --audio-driver Dummy --fixed-fps 60 -s res://tools/pace_probe_archipel.gd -- <stufe> <seed> [züge]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var s = load("res://scripts/archipel/a_screen.gd").new()
	root.add_child(s)
	var seats: Array = []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"people": p, "bot": true, "device": -10, "name": ""})
	s.start(seats, {"mode": "archipel", "speed": a[0], "test": true}, int(a[1]))
	var turns: Array = []
	var want := int(a[2]) if a.size() > 2 else 60
	var cur: int = s.game.current
	var t := 0.0
	while turns.size() < want and s.mode != "over":
		await process_frame
		t += 1.0 / 60.0
		if s.game.current != cur:
			turns.append(t)
			cur = s.game.current
			t = 0.0
	turns.sort()
	print("== Archipel %s, seed %s: ein Computerzug median %.1f p90 %.1f max %.1f n %d" % [a[0], a[1], turns[turns.size() / 2], turns[turns.size() * 9 / 10], turns[-1], turns.size()])
	quit()
