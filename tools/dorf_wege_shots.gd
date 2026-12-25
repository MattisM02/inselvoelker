extends Node
## Aufbau: Standbild der Trampelpfade – ein Dorf mit mehreren Gebäuden von oben. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_wege_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_wege_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	scr.world.update(1.0, 0.016, true)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_wege_shots: %s" % path)


func _run() -> void:
	for k in 10:
		await get_tree().process_frame
	var g = scr.game
	var s: Vector2 = g.players[0].start
	var placed := 0
	for type in ["huette", "lager", "acker", "huette", "brunnen", "schmiede", "huette", "pferch", "markt"]:
		var done := false
		for ring in range(4, 14):
			for k in 20:
				var c: Vector2 = s + Vector2.from_angle(TAU * (k + placed * 7) / 20.0) * (ring * 3.2)
				if not done and g.why_not_place(0, type, c.x, c.y, false) == "":
					g._add_building(type, 0, c.x, c.y, 0, true)
					done = true
		placed += 1
	scr.world.sync()
	scr.world.cam_at = s
	scr.world._place_camera(true)
	await _shot("wege_dorf")
	get_tree().quit(0)
