extends "res://tools/dorf_shots.gd"
## Aufbau NEU, Farbstimmung: dieselben Standbilder bei mehreren Tageszeiten, Wetterlagen und Zooms, um die
## Farbkorrektur des Look-Moduls (scripts/dorf/look.gd) zu vergleichen. Ohne weitere Angaben gilt, was look.gd setzt.
## Aufruf (Fenster, Zweitbildschirm):
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_farben_shots.tscn -- --out=<ordner>
##       [--sat=0.82] [--kon=1.1] [--kurve=aus] [--exp=0.97] [--weiss=5.0]
## Die Angaben überschreiben einzelne Werte der Umgebung (für Vorher-Bilder und Versuche).
## Bogen mit Beschriftung unter dem Bild und Messwerte: tools/dorf_farben_bogen.py.


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	var env: Environment = scr.world.look.umgebung
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--sat="):
			env.adjustment_saturation = float(v)
		elif a.begins_with("--kon="):
			env.adjustment_contrast = float(v)
		elif a.begins_with("--hell="):
			env.adjustment_brightness = float(v)
		elif a == "--kurve=aus":
			env.adjustment_color_correction = null
		elif a.begins_with("--exp="):
			env.tonemap_exposure = float(v)
		elif a.begins_with("--weiss="):
			env.tonemap_white = float(v)
	print("farben: renderer=%s sat=%.2f kon=%.2f hell=%.2f kurve=%s exp=%.2f weiss=%.1f" % [
		RenderingServer.get_current_rendering_method(), env.adjustment_saturation, env.adjustment_contrast,
		env.adjustment_brightness, env.adjustment_color_correction != null, env.tonemap_exposure, env.tonemap_white])
	# Wolkenschatten wandern mit der echten Zeit: für gleiche Vorher-/Nachher-Bilder aus.
	scr.world.wetter.wolken.schatten = false
	var s: Vector2 = game.players[0].start

	game.players[0].res = [60, 40, 20, 20, 10]
	var tree := _nearest("tree", s)
	game.cmd(0, "send", ["n", tree])
	game.cmd(0, "send", ["n", _nearest("clay", s)])
	_build("huette", s + Vector2(7, 3), 1)
	_forward(22.0)
	_build("huette", s + Vector2(-7, 5), 7)
	_build("acker", s + Vector2(2, 10), 0, 3.0)
	for k in 5:
		game.cmd(0, "train", [])
		_forward(16.0)
		if k == 1:
			_build("pferch", s + Vector2(-9, -4), 0, 3.0)
		if k == 3:
			_build("huette", s + Vector2(9, 8), 2)
	_forward(30.0)
	var wald := Vector2(game.nodes[tree].x, game.nodes[tree].z)

	_zeit(12.5, "klar")
	_cam(s, 0.6, 62.0, 140.0)
	await _shot("01_mittag_weit", false)
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("02_mittag_dorf", false)
	_cam(s + Vector2(1, 2), 3.6, 40.0, 30.0)
	await _shot("03_mittag_nah", false)
	_cam(s + Vector2(4, 2), 2.2, 38.0, 22.0)
	await _shot("04_mittag_ganz_nah", false)
	_cam(wald.lerp(s, 0.25), s.angle_to_point(wald) + PI * 0.5, 42.0, 34.0)
	await _shot("05_mittag_waldrand", false)

	_zeit(15.5, "klar")
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("06_nachmittag_dorf", false)

	_zeit(19.2, "klar")
	_cam(s + Vector2(0.5, 1.5), 2.0, 48.0, 50.0)
	await _shot("07_abend_dorf", false)
	_cam(s + Vector2(1, 2), 3.6, 40.0, 30.0)
	await _shot("08_abend_nah", false)

	_zeit(22.5, "klar")
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("09_nacht_dorf", false)

	_zeit(12.5, "regen")
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("10_regen_dorf", false)
	_cam(s + Vector2(1, 2), 3.6, 40.0, 30.0)
	await _shot("11_regen_nah", false)

	_zeit(7.0, "nebel")
	_cam(s + Vector2(0.5, 1.5), 0.75, 52.0, 58.0)
	await _shot("12_morgen_nebel", false)
	get_tree().quit()


func _zeit(stunde: float, art: String) -> void:
	scr.world.hour = stunde
	scr.world.wetter.setze(art, 0.8, 0.0)
	scr.world.wetter.setze_zeit(stunde)
	scr.world.wetter.sofort()
