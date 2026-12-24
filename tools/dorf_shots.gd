extends Node
## Aufbau NEU („Dorf“): Standbilder der Bodenansicht am echten Bildschirm (d_screen.gd) – Mockups und Kontrolle.
## Spielt ein kleines Drehbuch (sammeln, bauen, wachsen) und legt Bilder ohne Beschriftung ab. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")

var _out := ""
var scr
var game: DGame


func _ready() -> void:
	var people := "bergvolk"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a.begins_with("--volk="):
			people = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": people, "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	game = scr.game
	_run.call_deferred()


func _shot(shot_name: String, with_hud: bool) -> void:
	scr.hud.visible = with_hud
	scr._aim()
	if not with_hud:
		scr.world.mark("", -1)
	scr.world.update(1.0, 0.016, true)
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _cam(at: Vector2, yaw: float, pitch: float, dist: float) -> void:
	scr.world.cam_at = at
	scr.world.cam_yaw = yaw
	scr.world.cam_pitch = pitch
	scr.world.cam_dist = dist
	scr.world._place_camera(true)


## Regelkern ohne Bild vorspulen.
func _forward(seconds: float) -> void:
	for k in int(seconds * DGame.TICKS_PER_SECOND):
		scr.world.remember()
		game.step()
	scr.world.sync()


func _nearest(kind: String, at: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for nd in game.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0 and game.workers_at("n", int(nd.id)) < game.slots_at("n", int(nd.id)):
			var d := at.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = int(nd.id)
	return best


func _spot(type: String, around: Vector2, from := 5.0) -> Vector2:
	for ring in 14:
		for k in 16:
			var at := around + Vector2.from_angle(TAU * k / 16.0 + ring * 0.4) * (from + ring * 1.3)
			if game.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return around


func _build(type: String, around: Vector2, rot: int, from := 5.0) -> void:
	var at := _spot(type, around, from)
	game.cmd(0, "build", [type, at.x, at.y, rot])


## Spult vor, bis an der Quelle gerade gearbeitet wird; gibt die Blickrichtung von der Seite des Arbeiters zurück.
func _until_working(node: int) -> float:
	for k in 900:
		for isl in game.islanders:
			if str(isl.tk) == "n" and int(isl.t) == node and str(isl.st) == "work" and int(isl.w) > 3:
				scr.world.sync()
				var d := Vector2(isl.x - game.nodes[node].x, isl.z - game.nodes[node].z)
				return atan2(d.x, d.y) + 0.7
		scr.world.remember()
		game.step()
	return 0.0


func _run() -> void:
	var s: Vector2 = game.players[0].start
	_cam(s, 0.6, 33.0, 50.0)
	await _shot("01_lichtung", false)
	_cam(s + Vector2(2, 3), 2.5, 15.0, 30.0)
	await _shot("02_am_boden", false)

	# Drehbuch: sammeln, Hütten, Lager, Acker, Pferch, wachsen.
	game.players[0].res = [40, 30, 12, 12, 4]
	var tree := _nearest("tree", s)
	var rock := _nearest("rock", s)
	var clay := _nearest("clay", s)
	game.cmd(0, "send", ["n", tree])
	game.cmd(0, "send", ["n", clay])
	_build("huette", s + Vector2(7, 3), 1)
	_forward(22.0)
	_build("huette", s + Vector2(-7, 5), 7)
	_build("acker", s + Vector2(2, 10), 0, 3.0)
	for k in 5:
		game.cmd(0, "train", [])
		_forward(14.0)
		if k == 1:
			_build("pferch", s + Vector2(-9, -4), 0, 3.0)
		if k == 2:
			_build("lager", Vector2(game.nodes[tree].x, game.nodes[tree].z), 2, 4.5)
			game.cmd(0, "send", ["n", rock])
			game.cmd(0, "send", ["n", rock])
		if k == 3:
			game.cmd(0, "send", ["n", tree])
			game.cmd(0, "send", ["n", _nearest("grain", s)])
	_forward(25.0)
	game.players[0].res = [14, 9, 3, 6, 5]
	_build("huette", s + Vector2(8, -6), 3)
	game.cmd(0, "train", [])
	_forward(4.0)
	_cam(s + Vector2(0.5, 1.5), 0.75, 30.0, 40.0)
	await _shot("03_dorf_im_bau", true)
	_cam(s + Vector2(1, 2), 3.6, 17.0, 27.0)
	await _shot("04_dorf_am_boden", false)

	# Nah heran: Holzfäller und Steinbruch.
	var t2 := -1
	for isl in game.islanders:
		if str(isl.task) == "gather" and str(isl.tk) == "n" and str(game.nodes[int(isl.t)].kind) == "tree":
			t2 = int(isl.t)
	if t2 >= 0:
		var yaw := _until_working(t2)
		_cam(Vector2(game.nodes[t2].x, game.nodes[t2].z), yaw, 17.0, 15.0)
		await _shot("05_holzfaeller", false)
	var yaw2 := _until_working(rock)
	_cam(Vector2(game.nodes[rock].x, game.nodes[rock].z), yaw2, 18.0, 15.0)
	await _shot("06_steinbruch", false)

	# Bauen: Hütte am Zeiger, Grundriss, Oberfläche.
	scr.hud.ghost = "huette"
	scr._ghost_rot = 1
	_cam(_spot("huette", s + Vector2(-3, -8)), 0.3, 27.0, 26.0)
	await _shot("07_bauen", true)
	scr.hud.ghost = ""
	# Zeigen: Schild an der Lehmgrube.
	_cam(Vector2(game.nodes[clay].x, game.nodes[clay].z), 5.2, 26.0, 20.0)
	await _shot("08_zeigen", true)
	get_tree().quit()
