extends SceneTree
## Wie pace_probe.gd, aber in echter Zeit (Rechenzeit des Computers im Arbeitsthread zählt richtig) und mit
## Gegnerzahl und Brett: Wartezeit zwischen eigenen Zügen, Dauer eines Computerzugs, Abschnitte je Modus.
## Aufruf (ohne --fixed-fps): godot --headless --audio-driver Dummy -s res://tools/zugfluss_probe.gd -- <tempo> <seed> <gegner> <brett> [runden]
##   brett: standard/gross/riesig
var main; var R; var SL; var _last_mode := ""
func _initialize(): _run.call_deferred()
func press(c): 
	R.pressed.emit(-1, c); R.released.emit(-1, c)
func _run():
	var a := OS.get_cmdline_user_args()
	var Game = load("res://scripts/core/game.gd"); var Bot = load("res://scripts/ai/bot.gd")
	R = root.get_node("InputRouter")
	load("res://scripts/platform/steam.gd").path = "user://fable_probe_ach.cfg"
	load("res://scripts/core/player_names.gd").path = ""
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""; main.game_seed = int(a[1])
	root.add_child(main)
	for i in 30: await process_frame
	main.settings["bot_speed"] = a[0]
	main.settings["yield_table"] = "always" if false else "storm"
	var built: Array = load("res://scripts/ui/test_setup.gd").build(-1, {"mode": "bots", "opponents": int(a[2]), "people": "", "board": a[3], "speed": a[0], "name": ""})
	for s in built[0]:
		if s.bot:
			s["level"] = "medium"
	built[1].test = false
	main._start_game(built[0], built[1])
	for i in 5: await process_frame
	var gs = main.get("_game")
	gs._set_speed(a[0])
	var me = Bot.new(int(a[1]))
	var t := 0.0; var buckets := {}; var waits: Array = []; var wait := 0.0; var last := 0
	var setup := 0.0; var own := 0.0; var botturn := {}; var cur := -1; var curt := 0.0; var bts: Array = []
	var own_roll: Array = []; var rt := 0.0
	var f := 0
	var rounds := int(a[4]) if a.size() > 4 else 12
	var tick := Time.get_ticks_usec()
	while f < 900000 and bts.size() < rounds * int(a[2]):
		f += 1
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - tick) / 1000000.0
		tick = now
		t += dt
		var g = gs.game
		if g.phase == Game.Phase.GAME_OVER: break
		var st: bool = g.is_setup() or g.phase == Game.Phase.START_ROLL or gs.mode == "intro"
		if st:
			setup += dt
			var sk := "Aufbau %s %s" % ["Mensch" if g.active == 0 else "Computer", gs.mode]
			buckets[sk] = buckets.get(sk, 0.0) + dt
		else:
			var key := ("Mensch " if g.active == 0 else "Computer ") + str(gs.mode)
			buckets[key] = buckets.get(key, 0.0) + dt
			if g.active != cur:
				if cur > 0: bts.append(curt)
				if cur == 0: waits.append(0.0)
				cur = g.active; curt = 0.0; rt = 0.0
			curt += dt
			if OS.get_environment("ZF_TRACE") != "" and g.active == 0 and str(gs.mode) != _last_mode:
				_last_mode = str(gs.mode)
				print("T %.2f %s phase %d" % [curt, _last_mode, g.phase])
			if g.active != 0 and waits.size() > 0: waits[-1] += dt
			if g.active == 0:
				if g.phase == Game.Phase.ROLL or gs.mode in ["rolling","throwing","yielding"]: rt += dt
				elif rt > 0.0: own_roll.append(rt); rt = 0.0
		match gs.mode:
			"intro":
				R.pressed.emit(gs.intro_device(), &"accept"); R.released.emit(gs.intro_device(), &"accept")
			"summary": press(&"accept")
			"board", "rolling", "cover":
				if gs.mode == "board" and gs._board_sel < 0:
					me.step(g); gs._advance()
				elif not gs.is_bot(gs.mode_player) or gs.mode == "cover": press(&"accept")
			"offer": press(&"back" if f % 3 else &"accept")
			"yielding":
				if g.active == 0 and gs.fx.yield_seq.table_open() and true: press(&"accept")
			"widget":
				if not gs.is_bot(g.active) or g.phase == Game.Phase.DISCARD:
					me.step(g); gs._advance()
	var med := func(x): 
		x = x.duplicate(); x.sort()
		return "median %.1f p90 %.1f max %.1f n %d" % [x[x.size()/2], x[x.size()*9/10], x[-1], x.size()] if x.size() else "-"
	print("== Tempo ", gs.options.get("speed"), " seed ", a[1], " Gegner ", a[2], " Brett ", a[3], " Runden ", ceili(gs.game.turn_number / (int(a[2]) + 1.0)), " gesamt %.1f min, Aufbau %.0f s" % [t / 60.0, setup])
	print(" Wartezeit zwischen eigenen Zügen: ", med.call(waits))
	print(" ein Computerzug: ", med.call(bts))
	print(" eigener Wurf bis handlungsfähig: ", med.call(own_roll))
	var ks := buckets.keys(); ks.sort()
	for k in ks: print("   %-24s %.0f s" % [k, buckets[k]])
	quit()
