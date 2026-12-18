extends SceneTree
## Misst die erzwungene Wartezeit im echten Spiel gegen 3 Computer (der Mensch entscheidet sofort).
## Aufruf: godot --headless --audio-driver Dummy --fixed-fps 60 -s res://tools/pace_probe.gd -- <tempo> <seed> [warten] [detail]
##   tempo: slow/normal/fast/very_fast; warten: eigene Ertragstafel nicht wegdrücken; detail: Ertragstafel „immer“
var main; var R; var SL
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
	main.settings["yield_table"] = "always" if "detail" in a else "storm"
	main.start_quick_game(-1)
	for i in 5: await process_frame
	var gs = main.get("_game")
	gs.options["speed"] = a[0]; gs.bot_delay = float(gs._pace().get("delay", 0.9)) * gs.speed_scale()
	var me = Bot.new(int(a[1]))
	var t := 0.0; var buckets := {}; var waits: Array = []; var wait := 0.0; var last := 0
	var setup := 0.0; var own := 0.0; var botturn := {}; var cur := -1; var curt := 0.0; var bts: Array = []
	var own_roll: Array = []; var rt := 0.0
	var f := 0
	while f < 900000:
		f += 1
		await process_frame
		var dt := 1.0 / 60.0
		t += dt
		var g = gs.game
		if g.phase == Game.Phase.GAME_OVER: break
		var st: bool = g.is_setup() or g.phase == Game.Phase.START_ROLL or gs.mode == "intro"
		if st: setup += dt
		else:
			var key := ("Mensch " if g.active == 0 else "Computer ") + str(gs.mode)
			buckets[key] = buckets.get(key, 0.0) + dt
			if g.active != cur:
				if cur > 0: bts.append(curt)
				if cur == 0: waits.append(0.0)
				cur = g.active; curt = 0.0; rt = 0.0
			curt += dt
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
				if g.active == 0 and gs.fx.yield_seq.table_open() and not "warten" in a: press(&"accept")
			"widget":
				if not gs.is_bot(g.active) or g.phase == Game.Phase.DISCARD:
					me.step(g); gs._advance()
	var med := func(x): 
		x = x.duplicate(); x.sort()
		return "median %.1f p90 %.1f max %.1f n %d" % [x[x.size()/2], x[x.size()*9/10], x[-1], x.size()] if x.size() else "-"
	print("== Tempo ", gs.options.get("speed"), " seed ", a[1], " Runden ", ceili(gs.game.turn_number / 4.0), " gesamt %.1f min, Aufbau %.0f s" % [t / 60.0, setup])
	print(" Wartezeit zwischen eigenen Zügen: ", med.call(waits))
	print(" ein Computerzug: ", med.call(bts))
	print(" eigener Wurf bis handlungsfähig: ", med.call(own_roll))
	var ks := buckets.keys(); ks.sort()
	for k in ks: print("   %-24s %.0f s" % [k, buckets[k]])
	quit()
