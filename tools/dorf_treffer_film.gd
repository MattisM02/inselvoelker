extends Node
## Aufbau: Aufnahme eines Überfalls auf einen Palisadenring – Räuber schlagen die Mauer ein, ein Turm schießt zurück.
## Zur Kontrolle der Treffer (d_treffer.gd). Schreibt Einzelbilder (30 je Sekunde); braucht ein Fenster und feste Bildrate.
## Aufruf: godot --audio-driver Dummy --screen 1 --fixed-fps 60 --resolution 1280x720 --path . res://tools/dorf_treffer_film.tscn
##   -- --out=<ordner> [--sec=14]

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var _sec := 14.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--sec="):
			_sec = float(a.get_slice("=", 1))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_treffer_film: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true, "wild": "mittel"}, 7)
	var g = scr.game
	var s: Vector2 = g.players[0].start
	for k in 5:
		var o := -8.0 + k * 4.0
		g._add_building("palisade", 0, s.x + o, s.y + 10.0, 0, true)
		g._add_building("palisade", 0, s.x + o, s.y - 10.0, 0, true)
		g._add_building("palisade", 0, s.x + 10.0, s.y + o, 2, true)
		g._add_building("palisade", 0, s.x - 10.0, s.y + o, 2, true)
	g._add_building("steinturm", 0, s.x + 6.0, s.y + 6.0, 0, true)
	for b in g.buildings:
		if str(b.type) == "palisade":
			b.hp = 120
	for c in g.camps:
		c.next = 999999
		c.rn = 999999
	g.camps[0].merge({"px": s.x + 1.0, "pz": s.y + 19.0, "pt": 0, "pb": false, "pm": 3, "php": 420, "fl": false, "ro": 0, "men": 4}, true)
	scr.world.remember()
	scr.world.sync()
	scr.world.cam_at = s + Vector2(1, 10)
	scr.world.cam_dist = 20.0
	scr.world.cam_yaw = 0.35
	scr.world._place_camera(true)
	for k in 60:
		await get_tree().process_frame
	var n := 0
	for k in int(_sec * 60.0):
		await get_tree().process_frame
		if k % 2 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("%04d.jpg" % n), 0.92)
			n += 1
	print("dorf_treffer_film: %d Bilder" % n)
	get_tree().quit()
