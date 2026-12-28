extends Node
## Aufbau („Dorf“): Standbilder des Kaminrauchs bei Tag, Abend und Nacht, dazu die Zeichenaufrufe je Bild. Mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_rauch_shots.tscn -- --out=<ordner> [--stufe=low]

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const RINGE: Array = [11.0, 15.0, 19.0, 23.0]
const ANZAHL := 16
## Bild: Name, Uhrzeit, Neigung, Abstand der Kamera.
const BILDER: Array = [["tag_nah", 11.0, 32.0, 24.0], ["tag_weit", 11.0, 45.0, 60.0], ["abend", 19.5, 32.0, 24.0], ["nacht", 23.0, 32.0, 24.0]]

var _out := ""
var _stufe := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--stufe="):
			_stufe = a.trim_prefix("--stufe=")
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_rauch_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "bergvolk", "bot": false, "name": "Test"}], {"test": true}, 7)
	scr.set_process(false)
	scr.hud.visible = false
	var g = scr.game
	var w = scr.world
	if _stufe != "":
		w.look.setze_stufe(_stufe)
	var start: Vector2 = g.players[0].start
	var gesetzt := 0
	for r in RINGE:
		for k in 24:
			if gesetzt >= ANZAHL:
				break
			var q := start + Vector2.from_angle(TAU * k / 24.0) * float(r)
			var typ := "huette"
			g.players[0].res = [9999, 9999, 9999, 9999, 9999]
			if g.why_not_place(0, typ, q.x, q.y, false) == "" and g.cmd(0, "build", [typ, q.x, q.y, k % 8]):
				var b: Dictionary = g.buildings[g.buildings.size() - 1]
				b.done = true
				b.work = 0
				gesetzt += 1
	w.sync()
	for bild in BILDER:
		w.hour = float(bild[1])
		w.cam_at = start
		w.cam_yaw = 0.6
		w.cam_pitch = float(bild[2])
		w.cam_dist = float(bild[3])
		w._place_camera(true)
		w.mark("", -1)
		w._weather(0.0)
		w.wetter.sofort()
		# Eine volle Rauchfahne abwarten (die Teilchen brauchen ihre Lebensdauer).
		var ende := Time.get_ticks_msec() + 4500
		while Time.get_ticks_msec() < ende:
			w.update(1.0, get_process_delta_time(), true)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join(str(bild[0]) + ".png"))
		print("RAUCH %s haeuser=%d aufrufe=%d objekte=%d" % [bild[0], gesetzt,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	get_tree().quit()
