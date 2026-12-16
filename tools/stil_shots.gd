extends Node
## Vergleichsbilder Brett-Stil heute / Prototyp (Tiny-Glade-Stimmung) und Leistung, ohne HUD.
## Bilder: <tag>_gesamt, _nah, _hafen, _figuren; Leistung in der Gesamtansicht (fps, längster Frame, GPU).
## Aufruf (mit Fenster, ohne Ton):
##   godot --audio-driver Dummy --resolution 1920x1080 --path . res://tools/stil_shots.tscn -- --out=<ordner>
##         --tag=tg_proto_heute --stil=heute|tinyglade|lowpoly [--board=standard]

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var _out := ""
var _tag := "bild"
var _board := "standard"
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
		elif a.begins_with("--board="):
			_board = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("stil_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"][i]})
	_gs.start(seats, {"board": _board, "start_roll": false}, 7)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [_tag, name])
	img.save_png(path)
	print("stil_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


## Startaufstellung, dann je Spieler eine Straße mehr und eine Stadt: Figuren aller Völker auf dem Brett.
func _populate() -> void:
	var g = _gs.game
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	for k in g.players.size():
		var p = g.players[g.active]
		g.phase = Game.Phase.MAIN
		for r in Res.COUNT:
			p.res[r] += 6
		var roads: Array = g.valid_road_spots(g.active)
		if not roads.is_empty():
			g.build_road(roads[0])
		var cities: Array = g.valid_city_spots(g.active)
		if not cities.is_empty():
			g.build_city(cities[0])
		g.end_turn()
	_gs.view.sync(g)


func _measure() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _wait(0.5)
	var frames := 300
	var worst := 0.0
	var gpu_sum := 0.0
	var gpu_worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	for i in frames:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		gpu_sum += gpu
		gpu_worst = maxf(gpu_worst, gpu)
	var fps := frames / ((last - t0) / 1e6)
	print("stil_shots LEISTUNG %s: %.1f fps, längster Frame %.1f ms, GPU Mittel %.2f ms, GPU max %.2f ms, Draw Calls %d" % [
		_tag, fps, worst, gpu_sum / frames, gpu_worst,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _run() -> void:
	_populate()
	_gs.hud.visible = false
	var view = _gs.view
	var g = _gs.game
	await _wait(2.5)
	await _shot("gesamt")
	await _measure()
	# Nah: Mitte der Insel, zwei Zoomstufen näher.
	view.set_focus(Vector3(0, 0.2, 0.3))
	view.zoom_by(-0.55)
	await _wait(1.5)
	await _shot("nah")
	# Hafen: erster Hafen mit Steg und Schild.
	if not g.board.harbors.is_empty():
		var hp: Vector2 = g.board.hexes[int(g.board.harbors[0].sea_hex)].pos
		view.set_focus(Vector3(hp.x, 0.2, hp.y) * 0.85)
		await _wait(1.5)
		await _shot("hafen")
	# Figuren: nah an der ersten Stadt.
	var city := -1
	for v in g.buildings:
		if bool(g.buildings[v].get("city", false)):
			city = int(v)
			break
	if city < 0 and not g.buildings.is_empty():
		city = int(g.buildings.keys()[0])
	if city >= 0:
		view.set_focus(view.world_pos("vertex", city))
		view.zoom_by(-0.3)
		await _wait(1.5)
		await _shot("figuren")
	# Detail: eine Weide ganz nah (Gras, Blumen, Feldrand).
	for i in g.board.hexes.size():
		if g.board.hexes[i].terrain == "pasture":
			view.set_focus(view.world_pos("hex", i))
			view.zoom_by(-1.0)
			await _wait(1.5)
			await _shot("detail")
			break
	get_tree().quit()
