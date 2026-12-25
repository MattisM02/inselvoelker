extends Node
## Aufbau Runde 5: Standbilder für Nebel über dem sichtbaren Dorf, Bewuchs auf Lehm und Heide, Vögel.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_kern5_shots.tscn -- --out=<ordner> [--tag=vorher]

const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""
var _tag := "jetzt"
var scr


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_kern5_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_window().size = Vector2i(1600, 900)
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true, "wild": "mittel"}, 7)
	scr.set_process(false)
	_run.call_deferred()


func _frames(n: int) -> void:
	for k in n:
		scr.world.update(1.0, 0.016, true)
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("%s_%s.png" % [shot_name, _tag])
	get_viewport().get_texture().get_image().save_png(path)
	print("dorf_kern5_shots: %s" % path)


func _look(at: Vector2, dist: float, pitch := -1.0, yaw := -999.0) -> void:
	var w = scr.world
	w.cam_at = at
	w.cam_dist = dist
	if pitch > 0.0:
		w.cam_pitch = pitch
	if yaw > -999.0:
		w.cam_yaw = yaw
	w._place_camera(true)


## Nächster Punkt einer Landschaft vom Dorfplatz aus (außerhalb der Lichtung).
func _biome_spot(g, biome: String) -> Vector2:
	var s: Vector2 = g.players[0].start
	for ring in range(20, 110, 3):
		for k in 48:
			var p: Vector2 = s + Vector2.from_angle(TAU * k / 48.0) * float(ring)
			if g.biome_at(p.x, p.y) == biome and g.biome_at(p.x + 6, p.y) == biome and g.biome_at(p.x - 6, p.y) == biome:
				return p
	return s


func _run() -> void:
	await _frames(10)
	var g = scr.game
	var s: Vector2 = g.players[0].start
	# Das Dorf von schräg oben, flach und steil: Über dem, was in Sicht ist, darf kein Schleier liegen.
	_look(s, 34.0, 0.55)
	await _shot("dorf_flach")
	_look(s, 22.0, 0.95)
	await _shot("dorf_steil")
	# Messung: dasselbe Bild ohne Nebelnetz. Unterschied über dem Dorf (Bildmitte) = Schleier über Sichtbarem.
	_look(s, 34.0, 0.55)
	await _frames(6)
	await RenderingServer.frame_post_draw
	var with_fog := get_viewport().get_texture().get_image()
	var fog_node: Node3D = scr.world.get_node_or_null("Nebel")
	if fog_node != null:
		fog_node.visible = false
	await _frames(6)
	await RenderingServer.frame_post_draw
	var without := get_viewport().get_texture().get_image()
	if fog_node != null:
		fog_node.visible = true
	var diff := 0.0
	var count := 0
	for y in range(250, 700, 6):
		for x in range(300, 1300, 6):
			var a := with_fog.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			diff += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			count += 1
	print("dorf_kern5_shots: Nebel über dem Dorf, mittlerer Unterschied %.4f (Nebelnetz %s)" % [diff / count / 3.0, "da" if fog_node != null else "fehlt"])
	# Lehm und Heide: aufdecken und nah heran.
	for biome in ["lehm", "heide"]:
		var at := _biome_spot(g, biome)
		g._reveal(0, at, 30.0)
		scr.world._update_fog()
		_look(at, 24.0, 0.7)
		await _shot(biome)
	get_tree().quit(0)
