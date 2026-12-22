extends Node
## Bilder zum Konzept vom 22.12. (Heimatfeld, Feldstufen, größere Mitte); braucht ein Fenster:
##   godot --path . --resolution 1920x1080 --audio-driver Dummy --screen 1 res://tools/konzept_shots.tscn -- --out=../entwuerfe/crs_2212/konzept/bilder
## Nutzt die Schalter map.home_field und map.main_outer_numbers; die Regeln dazu sind noch nicht eingebaut.

const AGame = preload("res://scripts/archipel/a_game.gd")

var _out := "entwuerfe"
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://konzept_shots_saves"
	add_child(_main)
	await _frames(30)
	var cfg := AGame.load_config()
	cfg.map["home_field"] = true
	cfg.map["home_shape"] = [[0, 0], [1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1]]
	cfg.map["main_outer_numbers"] = [2, 3, 3, 4, 4, 5, 9, 10, 10, 11, 11, 12]
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal", "config": cfg})
	await _frames(60)
	var screen = _main._game
	var g = screen.game
	# Alles aufdecken, Startgebäude entfernen.
	for hi in g.board.hexes.size():
		g.visible[hi] = true
		for s in g.slots[hi].size():
			g.slots[hi][s] = null
	for isl in g.board.islands:
		g.discovered[isl.id] = true
	# Je Heimatinsel: Werkstätten auf dem Heimatfeld, jedes Zahlenfeld mit seinem Gebäude auf Stufe 1 bis 3.
	var focus := Vector2.ZERO
	for p in g.players.size():
		var isl: Dictionary = g.board.islands[int(g.players[p].home)]
		var levels: Array = [3, 2, 1, 1, 2] if p == 0 else [1, 1, 2, 1, 1]
		var k := 0
		for hi in isl.hexes:
			var h: Dictionary = g.board.hexes[hi]
			if h.terrain == "homefield":
				if p == 0:
					focus = h.pos
				var wares: Array = [0, 1, 2, 3, 4] if p == 0 else [0, 1]
				for i in wares.size():
					g.slots[hi][[5, 0, 4, 1, 3][i]] = {"kind": "workshop", "owner": p, "level": 1, "ware": wares[i]}
				continue
			g.slots[hi][6] = {"kind": "prod", "owner": p, "level": levels[k % levels.size()], "ware": g.board.hex_res(hi)}
			k += 1
		g.players[p].monument = [2, 1, 0, 1][p]
	screen._refresh()
	if "hud" in screen and screen.hud != null:
		screen.hud.visible = false
	if "bar" in screen and screen.bar != null:
		screen.bar.visible = false
	await _frames(90)
	# Werkstätten auf dem Heimatfeld klein im Kreis ums Monument.
	for key in screen.extras._nodes:
		var n: Node3D = screen.extras._nodes[key]
		if n.has_meta("hex") and g.board.hexes[int(n.get_meta("hex"))].terrain == "homefield":
			var hp: Vector2 = g.board.hexes[int(n.get_meta("hex"))].pos
			var ang: float = deg_to_rad([330.0, 30.0, 90.0, 150.0, 270.0][[5, 0, 4, 1, 3].find(int(n.get_meta("slot")))])
			n.position = Vector3(hp.x + cos(ang) * 0.62, n.position.y, hp.y + sin(ang) * 0.62)
			n.scale = Vector3.ONE * 1.45
	var cam: Camera3D = screen.view._camera
	screen.view.zoom_by(5.0)
	screen.view.set_focus(Vector3.ZERO)
	await _frames(120)
	await _shot("karte")
	screen.view.zoom_by(-5.0)
	screen.view.set_focus(Vector3(focus.x, 0.0, focus.y))
	var fov := cam.fov
	cam.fov = fov * 0.5
	await _frames(120)
	await _shot("heimatinsel")
	var home: Dictionary = g.board.islands[int(g.players[0].home)]
	for hi in home.hexes:
		var h: Dictionary = g.board.hexes[hi]
		var b = g.slots[hi][6]
		var px := cam.unproject_position(Vector3(h.pos.x, 0.3, h.pos.y))
		print("FELD %s %d %d %d" % [h.terrain, int(b.level) if b != null else 0, int(px.x), int(px.y)])
	cam.fov = fov * 0.75
	screen.view.set_focus(Vector3.ZERO)
	await _frames(120)
	await _shot("mitte")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("Bild: ", path)
