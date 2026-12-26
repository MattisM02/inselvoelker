extends Node
## Aufbau NEU („Dorf“): Standbilder der Oberfläche (Bau-Panel, Profil, Auswahl) am echten Bildschirm – zur
## Kontrolle der Tafeln. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_ui_shots.tscn -- --out=<ordner> [--touch]

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var scr


func _ready() -> void:
	var touch := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a == "--touch":
			touch = true
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_ui_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if touch:
		InputRouter.set_touch_mode(true)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	scr.hud.finger = InputRouter.touch_mode
	scr.world.update(1.0, 0.016, true)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_ui_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _run() -> void:
	for k in 10:
		await get_tree().process_frame
	# Die Bilder der Tafeln entstehen paketweise in den ersten Frames.
	for k in 120:
		if scr.hud.thumbs_ready():
			break
		await get_tree().process_frame
	var g = scr.game
	# Etwas Vorrat, damit manches bezahlbar ist und manches nicht (gesperrt).
	g.players[0].res = [12, 6, 2, 3, 1]
	scr._mouse = true
	scr._choose(scr.hud.slots.find("bauen"))
	await _shot("bau_panel")
	# Jeder Reiter des Bau-Panels (Kern 6): die Gebäude einer Art.
	for row in scr.hud.menu.size():
		scr.hud.bm_show_tab(row)
		await _shot("bau_reiter_%d_%s" % [row, scr.hud.BM_KINDS[row]])
	scr.hud.bm_show_tab(0)
	# Jeder Reiter der Schmucktafel.
	scr._close_menu()
	scr._choose(scr.hud.slots.find("schmuck"))
	for row in scr.hud.pal_tabs.size():
		scr.hud.pal_show_tab(row)
		await _shot("schmuck_reiter_%d_%s" % [row, scr.hud.pal_tabs[row]])
	scr.hud.pal_show_tab(0)
	scr._choose(scr.hud.slots.find("schmuck"))
	scr._choose(scr.hud.slots.find("bauen"))
	# Tooltip beim Überfahren: Hütte, Kornspeicher, Ziegelei.
	for type in ["huette", "kornspeicher", "ziegelei"]:
		scr.hud.bm_hover = scr.hud.bm_index(type)
		for k in 40:
			await get_tree().process_frame
		await _shot("bau_tipp_" + type)
	scr.hud.bm_hover = -1
	scr._mouse = false
	scr._close_menu()
	scr._choose(scr.hud.slots.find("bauen"))
	scr.hud.bm_move(1, 0)
	await _shot("bau_panel_tasten")
	scr._choose_bm(scr.hud.bm_sel)
	await _shot("bau_geist")
	scr._stop_ghost()
	# Befestigung: Reihe im Bau-Panel, dann eine Mauer mit Tor und zwei Türmen am Dorf, eine Mauer gewählt.
	g.players[0].res = [40, 40, 10, 10, 10]
	scr._choose(scr.hud.slots.find("bauen"))
	scr.hud.bm_move(1, 0)
	scr.hud.bm_move(1, 0)
	await _shot("befestigung_panel")
	scr._close_menu()
	var base: Vector2 = g.players[0].start + Vector2(-10, 12)
	for k in 5:
		var t := "steinmauertor" if k == 2 else "steinmauer"
		g._add_building(t, 0, base.x + k * 4.0, base.y, 0, true)
	g._add_building("eckturm", 0, base.x - 2.0, base.y, 0, true)
	g._add_building("steinturm", 0, base.x + 18.0, base.y, 0, true)
	g._add_building("palisade", 0, base.x - 2.0, base.y - 2.0, 2, true)
	g._add_building("brunnen", 0, base.x + 8.0, base.y - 6.0, 0, true)
	scr.world.sync()
	scr.world.cam_at = base + Vector2(8, -2)
	scr.world._place_camera(true)
	await _shot("mauer")
	scr._select(int(g.buildings[-5].id))
	scr._aim()
	await _shot("mauer_profil")
	scr._deselect()
	# Profil: eine fertige, einmal ausgebaute Hütte, gewählt.
	g.players[0].res = [20, 10, 4, 4, 2]
	var at: Vector2 = g.players[0].start + Vector2(9, 3)
	for k in 32:
		var c: Vector2 = g.players[0].start + Vector2.from_angle(TAU * k / 16.0) * (8.0 + k / 16 * 3.0)
		if g.why_not_place(0, "huette", c.x, c.y, false) == "":
			at = c
			break
	g.cmd(0, "build", ["huette", at.x, at.y, 1])
	var hut: Dictionary = g.buildings[-1]
	hut.done = true
	hut.work = 0
	g.cmd(0, "upgrade", [int(hut.id)])
	scr.world.sync()
	scr.world.cam_at = at
	scr.world._place_camera(true)
	scr._select(int(hut.id))
	scr._aim()
	await _shot("profil")
	scr.hud.prof_sel = 2
	scr.hud.prof_armed = true
	await _shot("profil_abriss_scharf")
	# Auswahl: mehrere Insulaner gewählt, Rahmen wird gezogen.
	scr._deselect()
	for k in 20:
		scr.world.remember()
		g.step()
	scr.world.cam_at = g.players[0].start
	scr.world._place_camera(true)
	scr.world.update(1.0, 0.016, true)
	for isl in g.islanders:
		if int(isl.p) == 0 and scr.hud.units.size() < 4:
			scr.hud.units.append(int(isl.id))
	scr.hud.box = Rect2(Vector2(420, 220), Vector2(360, 220))
	scr._aim()
	await _shot("auswahl")
	scr.hud.box = Rect2()
	get_tree().quit(0)
