extends Node
## Screenshots von Nebel und Würfeln (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/nebel_shots.tscn -- --out=entwuerfe/nebel_1912 --tag=720

var _out := "entwuerfe/nebel_1912"
var _tag := "720"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var seats := []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": InputRouter.KEYBOARD if seats.is_empty() else -10, "people": p, "bot": not seats.is_empty(), "name": "", "level": "medium"})
	# Archipel: Start, Würfel liegend, im Wurf, verschoben, herangezoomt, Aufdecken.
	await _start(seats, {"mode": "archipel", "speed": "normal"})
	var s = _main._game
	var view = s.view
	s.set_process(false)
	await _shot("01_start")
	view.throw_dice(5, 3)
	await _wait(0.45)
	await _shot("02_wurf")
	await _wait(1.2)
	await _shot("03_liegend")
	view._zoom = 0.5
	await _wait(1.5)
	await _shot("04_zoom")
	# Würfelplatz mitten in den Nebel, danach auf ein Dorf.
	view._zoom = 1.0
	view._dice_px = view._view_size * Vector2(0.55, 0.42)
	await _wait(1.5)
	await _shot("05_nebelmitte")
	_dice_on_village(view)
	await _wait(0.5)
	await _shot("06_dorf")
	view.set_dice(0, 0)
	# Aufdecken: etwa die Hälfte der verdeckten Felder nahe der ersten Heimatinsel.
	var g = s.game
	var from: Vector2 = g.board.hexes[g.board.islands[g.players[0].home].hexes[0]].pos
	var hid := []
	for hi in g.board.hexes.size():
		if not g.visible.has(hi):
			hid.append(hi)
	hid.sort_custom(func(a, b): return g.board.hexes[a].pos.distance_to(from) < g.board.hexes[b].pos.distance_to(from))
	for i in hid.size() / 2:
		g.visible[hid[i]] = true
	s._refresh()
	await _wait(0.3)
	await _shot("07_aufdecken")
	await _wait(1.2)
	await _shot("08_halb")
	# Seewege: alles aufgedeckt, jeder Spieler fährt zu zwei fremden Inseln, der Weg ist gepunktet.
	for hi in g.board.hexes.size():
		g.visible[hi] = true
	for p in g.players.size():
		var home: int = g.players[p].home
		var from_v: int = g.villages_of(p)[0]
		for vi in g.board.vertices.size():
			if g.board.vertex_island[vi] == home and g.board.vertices[vi].coastal and g.village[vi] < 0:
				from_v = vi
		for k in 2:
			var to: int = g.players[(p + 1 + k) % 4].home if k == 0 else g.board.hexes[g.board.market_hex].island
			for vi in g.board.vertices.size():
				if g.board.vertex_island[vi] == to and g.board.vertices[vi].coastal and (vi + p) % 3 == 0:
					g.players[p].routes[to] = {"ships": 3, "home_v": from_v, "far_v": vi, "line": []}
		g.players[p].ships_free = 2
	s._refresh()
	for p in g.players.size():
		for to in g.players[p].routes:
			var r: Dictionary = g.players[p].routes[to]
			var path := Curve2D.new()
			for q in s.extras.lanes.line(r.home_v, r.far_v):
				path.add_point(q)
			for i in int(path.get_baked_length() / 0.3):
				var dot := CSGSphere3D.new()
				dot.radius = 0.05
				var q := path.sample_baked(i * 0.3)
				dot.position = Vector3(q.x, 0.15, q.y)
				s.add_child(dot)
	await _wait(2.5)
	await _shot("10_seewege")
	_main.queue_free()
	await _wait(0.3)
	# Klassisch: Würfel über einem Dorf.
	seats[0].bot = true
	seats[0].device = -10
	await _start(seats, {"speed": "fast"})
	for i in 40:
		if _main._game.view._game.buildings.size() >= 8:
			break
		await _wait(0.5)
	await _wait(1.0)
	view = _main._game.view
	view.set_dice(6, 4)
	_dice_on_village(view)
	await _wait(0.3)
	await _shot("09_klassisch")
	print("fertig, Bilder/s: ", Engine.get_frames_per_second())
	get_tree().quit()


func _start(seats: Array, opts: Dictionary) -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://nebel_shots_saves"
	add_child(_main)
	await _wait(0.5)
	_main._start_game(seats, opts)
	for i in 100:
		if _main._game != null:
			break
		await _wait(0.2)
	await _wait(2.0)


func _dice_on_village(view) -> void:
	var ids: Array = view._game.buildings.keys()
	if ids.is_empty():
		print("kein Dorf")
		return
	view._dice_px = view.camera().unproject_position(view.world_pos("vertex", ids[0])) - Vector2(8, 0)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [n, _tag]))
