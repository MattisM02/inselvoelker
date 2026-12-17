extends Node3D
## Vorlagenbilder für die Konzeptbilder (Storyboard Häuser, Vorschlag B): jede Rohform einzeln vor hellem Grund,
## alle Teile in Volksfarbe einheitlich in Schlüssel-Blau, das das Spiel später umfärbt.
## Aufruf: godot --audio-driver Dummy --resolution 1024x1024 --path . res://tools/haeuser_referenz.tscn -- <ordner>
const Bau = preload("res://tools/haeuser_bau.gd")
const KEY := Color("#1f5fe0")

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#f3ecdc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff4e6")
	env.ambient_light_energy = 0.75
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -20, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 22
	add_child(cam)
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://tools/haeuser_b.gdshader")
	mi.material_override = m
	add_child(mi)
	var bau := Bau.new()
	for kind in ["settlement", "city", "road"]:
		for volk in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
			mi.mesh = bau.build(kind, volk, KEY)
			var b: AABB = mi.mesh.get_aabb()
			var c := b.get_center()
			var dir := Vector3(0.45, 0.62, 1.0).normalized()
			cam.look_at_from_position(c + dir * b.size.length() * 2.9, c)
			await get_tree().create_timer(0.2).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var s := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
			img.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
			img.save_png(out.path_join("%s_%s.png" % [kind, volk]))
	get_tree().quit()
