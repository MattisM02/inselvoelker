extends Node
## Aufbau: Standbilder der Vögel – Nahtafel der drei Arten (Milan, Krähe, Schwalbe) in warmem Licht und das Dorf
## von oben mit Vögeln. Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_voegel_shots.tscn -- --out=<ordner>

const DMesh = preload("res://scripts/dorf/d_mesh.gd")
const DScreen = preload("res://scripts/dorf/d_screen.gd")

var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_voegel_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("dorf_voegel_shots: %s" % path)


func _run() -> void:
	# Nahtafel: Himmel in Pastell, warme Sonne, die drei Arten nebeneinander, leicht von unten.
	var stage := Node3D.new()
	add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#cfdde4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d8cbb8")
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffe6c4")
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	stage.add_child(sun)
	var sh := Shader.new()
	sh.code = DMesh.BIRD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var x := -3.2
	for kind in ["milan", "kraehe", "schwalbe"]:
		var s: float = {"milan": 1.7, "kraehe": 0.95, "schwalbe": 0.7}[kind] * 1.0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = DMesh.bird(kind)
		mm.instance_count = 1
		mm.set_instance_color(0, Color.WHITE)
		mm.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(0.75, 0.0, 0.15)).scaled(Vector3.ONE * s), Vector3(x, 0, 0)))
		mm.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		stage.add_child(node)
		x += 3.2
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.6, 7.5)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0))
	cam.fov = 50
	stage.add_child(cam)
	cam.current = true
	await _shot("voegel_nah")
	stage.queue_free()
	await get_tree().process_frame
	# Im Spiel: Dorf von oben, etwas weiter weg, damit Milane und Krähen im Bild sind.
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"}], {"test": true}, 7)
	scr.set_process(false)
	for k in 10:
		await get_tree().process_frame
	var w = scr.world
	for t in [12.0, 31.0]:
		w._clock = t
		w._fly()
		# Kamera über dem eigenen Dorf (dort jagen die Schwalben).
		w.cam_at = scr.game.players[0].start
		w._place_camera(true)
		w.update(1.0, 0.016, true)
		w._clock = t
		w._fly()
		await _shot("voegel_spiel_%d" % int(t))
	get_tree().quit(0)
