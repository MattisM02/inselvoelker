extends Node
## Misst, ob zu Zugbeginn ein Feld einer fremden Insel die Spielertafeln nur halb berührt (Feldkante an der
## Tafelunterkante). Für jede Spielerzahl, jeden Platz und mehrere Startwerte; mit Fenster für echte Bildgrößen:
##   godot --path . --audio-driver Dummy --screen 1 res://tools/archipel_kante.tscn -- --size=1920x1080 [--shots=ordner]

const ShotSize = preload("res://tools/shot_size.gd")

const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const SEEDS := [3, 7, 11, 19, 23, 42]

var _shots := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
	_run.call_deferred()


func _run() -> void:
	var worst := 0
	var total := 0
	var cases := 0
	var slowest := 0
	var home_hit := 0
	var shift := 0.0
	var by_zoom := {}
	for players in [2, 3, 4]:
		for game_seed in SEEDS:
			var main: Node = load("res://scenes/main.tscn").instantiate()
			main.game_seed = game_seed
			main.settings_path = ""
			main.saves_dir = OS.get_user_data_dir().path_join("kante_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
			add_child(main)
			ShotSize.apply(get_window(), ShotSize.wanted())
			await _frames(10)
			var seats := []
			for i in players:
				seats.append({"device": InputRouter.KEYBOARD if i == 0 else -10, "people": PEOPLE[i], "bot": i > 0, "name": "T" if i == 0 else "", "level": "medium"})
			main._start_game(seats, {"mode": "archipel", "speed": "normal"})
			await _frames(30)
			var s = main._game
			for p in players:
				var c: Vector3 = s.home_center(p)
				var t0 := Time.get_ticks_usec()
				var f: Vector3 = s.clear_focus(p, c)
				slowest = maxi(slowest, Time.get_ticks_usec() - t0)
				shift = maxf(shift, Vector2(f.x - c.x, f.z - c.z).length())
				# Schultertasten ab dem Zugbeginn (Zoom 0,72 ± 0,15 je Druck): Ruhepunkt neu gesucht (_reclear_focus).
				for z in [0.45, 0.57, 0.72, 0.87, 1.0]:
					var fz: Vector3 = s.clear_focus(p, c, z)
					var zn: Array = s.panel_straddles(p, s.view.goal_for(fz, z))
					by_zoom[z] = int(by_zoom.get(z, 0)) + zn.size()
					if not zn.is_empty() and game_seed == SEEDS[0]:
						var tr: float = s.focus_trouble(p, s.view.goal_for(fz, z))
						print("  Zoom %.2f, %d Spieler, Platz %d: Unruhe %.0f, Verschiebung %.2f, Pan-Radius %.2f" % [z, players, p, tr, Vector2(fz.x - c.x, fz.z - c.z).length(), s.view._pan_radius()])
				var n: Array = s.panel_straddles(p, s.view.goal_for(f, s.TURN_ZOOM))
				cases += 1
				if s.focus_trouble(p, s.view.goal_for(f, s.TURN_ZOOM)) >= 100.0:
					home_hit += 1
					print("%d Spieler, Start %d, Platz %d: Heimatinsel nicht ganz frei (Rand oder Würfel)" % [players, game_seed, p])
				total += n.size()
				worst = maxi(worst, n.size())
				if not n.is_empty():
					print("%d Spieler, Start %d, Platz %d: %d Felder halb unter den Tafeln %s" % [players, game_seed, p, n.size(), n])
				if _shots != "" and game_seed == SEEDS[0]:
					s.view.glide_to(f, s.TURN_ZOOM, 0.0)
					await _frames(40)
					get_viewport().get_texture().get_image().save_png(_shots.path_join("p%d_platz%d.png" % [players, p]))
			main.queue_free()
			await _frames(3)
	print("Fälle %d, Felder halb unter den Tafeln: %d, höchstens %d je Fall (Bild %s)" % [cases, total, worst, get_window().size])
	print("Heimatinsel nicht ganz frei: %d Fälle" % home_hit)
	print("langsamste Suche %.1f ms, weiteste Verschiebung %.2f Felder" % [slowest / 1000.0, shift])
	print("je Zoom (Ruhepunkt je Zoom gesucht, Felder halb unter den Tafeln, alle Fälle): ", by_zoom)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
