extends Node
## Aufbau: Mauerecke anklicken, Karte zeigen, Knopf 0 drücken, fertiger Turm – je für Palisade und Steinmauer.
## Aufruf: godot --audio-driver Dummy --screen 1 --resolution 1280x720 --path . res://tools/dorf_ecke_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_ecke_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for wall in ["palisade", "steinmauer"]:
		await _tour(wall)
	get_tree().quit()


func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _click(pos: Vector2) -> void:
	for down in [false, true]:
		InputRouter.mouse_active = true
		InputRouter.mouse_pos = pos
		InputRouter.pointer_moved.emit(pos)
		await _frames(2)
	if InputRouter._pointer_cmd != &"":
		InputRouter.pressed.emit(InputRouter.KEYBOARD, InputRouter._pointer_cmd)
	scr._on_click(pos)
	await _frames(3)


func _shot(shot_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
	print("dorf_ecke_shots: %s" % shot_name)


func _tour(wall: String) -> void:
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	var g = scr.game
	for t in g.cfg.buildings:
		(g.cfg.buildings[t] as Dictionary).erase("stufe")
	g.players[0].res = [60, 60, 60, 60, 60]
	var a: Vector2 = g.players[0].start + Vector2(-5, 13)
	for k in 3:
		g._add_building(wall, 0, a.x + 2.0 + k * 4.0, a.y, 0, true)
		g._add_building(wall, 0, a.x, a.y - 2.0 - k * 4.0, 2, true)
	g._reveal(0, a, 16.0)
	g.step()
	scr.world.sync()
	scr.world.cam_at = a + Vector2(2, -1)
	scr.world.cam_dist = 17.0
	scr.world.cam_yaw = -0.5
	scr.world._place_camera(true)
	await _frames(60)
	await _click(scr.world.screen_of(a, 1.0))
	await _shot(wall + "_1_karte")
	var n: int = g.buildings.size()
	await _click(scr.hud.prof_rect(0).get_center())
	if g.buildings.size() > n:
		var tw: Dictionary = g.buildings[-1]
		tw.done = true
		tw.work = 0
		for isl in g.islanders:
			if str(isl.task) == "build":
				g._after_build(isl)
	g.step()
	scr.world.sync()
	await _frames(30)
	await _shot(wall + "_2_turm")
	scr.queue_free()
	await _frames(3)
