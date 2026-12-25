extends Node
## Vergleichsbilder der Biome: Lehm, Heide (Schafwiese) und Wiese (Start) – einmal als Biom-Flicken der
## Bibliothek, einmal im Dorf bei normalem Zoom. Mit Fenster:
##   godot --audio-driver Dummy --screen 1 --path . res://scripts/aufbau/inhalt/biome/werkzeug/biome_shots.tscn -- --out=<ordner>

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const Flicken = preload("res://scripts/aufbau/inhalt/biome/bi_flicken.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")

var _out := "user://"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	get_viewport().get_texture().get_image().save_png(_out.path_join(name))
	print("Bild: ", _out.path_join(name))


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	# Flicken der Bibliothek.
	var buehne := Node3D.new()
	add_child(buehne)
	buehne.add_child(Stimmung.new())
	var cam := Camera3D.new()
	cam.fov = 40.0
	buehne.add_child(cam)
	cam.position = Vector3(0, 17, 25)
	cam.look_at(Vector3(0, 0, 0))
	cam.current = true
	for biom in ["lehm", "heide", "wiese"]:
		var f := Flicken.neu(biom, 11.0, 3, false)
		buehne.add_child(f)
		await _shot("flicken_%s.png" % biom)
		f.queue_free()
		await _frames(2)
	buehne.queue_free()
	await _frames(2)
	# Im Dorf.
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Eins"},
		{"device": -10, "people": "bergvolk", "bot": true, "level": "medium"}], {"test": true, "fresh": true}, 7)
	await _frames(20)
	var s: Vector2 = scr.game.players[0].start
	for kind in ["lehm", "heide", "start"]:
		var at := s
		var r := 20.0
		if kind != "start":
			var best = null
			for pt in scr.game.patches:
				if str(pt.kind) == kind and (best == null or s.distance_to(Vector2(pt.x, pt.z)) < s.distance_to(Vector2(best.x, best.z))):
					best = pt
			if best == null:
				continue
			at = Vector2(best.x, best.z)
			r = float(best.r)
		scr.game._reveal(0, at, r + 30.0)
		var k = scr.world.view_kam(0)
		k.at = at
		k.dist = 62.0
		scr.world.cam_at = at
		scr.world.cam_dist = 62.0
		scr.world._place_camera(true)
		await _frames(30)
		await _shot("dorf_%s.png" % kind)
	get_tree().quit()
