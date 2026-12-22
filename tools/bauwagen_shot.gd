extends Node
## Bilder des Osterei-Bauwagens im echten Spiel (braucht ein Fenster, nicht --headless):
##   godot --path . res://tools/bauwagen_shot.tscn --screen 1 --audio-driver Dummy -- --out=../entwuerfe/x [--seed=7] [--far] [--alt=res://pfad.glb] [--foto=pfad.jpg]
## Nah: Kamera vor der Fotoseite (Längsseite, +z des Wagens), etwa auf Augenhöhe wie ein Foto; speichert bauwagen_nah.png.
## --far: Spielkamera, ans Feld herangezoomt; speichert bauwagen_spiel.png.
## --alt=<glb>: zusätzlich dieselben Bilder mit einem anderen Modell an gleicher Stelle (Vergleich, Endung _alt).
## --foto=<jpg>: legt Foto | alt | neu nebeneinander (bauwagen_vergleich.png), Foto auf gleiche Höhe skaliert.

const BauwagenMesh = preload("res://scripts/view/bauwagen_mesh.gd")

var _out := "entwuerfe"
var _seed := 7
var _far := false
var _alt := ""
var _foto := ""
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--far":
			_far = true
		elif a.begins_with("--alt="):
			_alt = a.trim_prefix("--alt=")
		elif a.begins_with("--foto="):
			_foto = a.trim_prefix("--foto=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	_main.saves_dir = "user://bauwagen_shot_%d" % Time.get_ticks_usec()
	add_child(_main)
	await _frames(30)
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"speed": "normal"})
	await _frames(60)
	var wait := 0
	while _main.get("_game") == null and wait < 600:
		await _frames(10)
		wait += 10
	var view = _main._game.view
	var found: Array = view.find_children("DecoBauwagen", "", true, false)
	if found.is_empty():
		push_error("Kein Bauwagen auf dem Brett")
		get_tree().quit(1)
		return
	var wagon: Node3D = found[0]
	var old: Node3D = null
	if _alt != "":
		old = (load(_alt) as PackedScene).instantiate()
		view._toon_prop(old, 0.0)
		old.transform = wagon.transform
		old.visible = false
		wagon.get_parent().add_child(old)
	var suffix := "spiel" if _far else "nah"
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false  # Leisten und Fenster weg, nur das Brett
	if _far:
		view.zoom_by(0.16 - view.zoom())
		view.set_focus(wagon.get_parent().global_position)
		await _frames(90)
	else:
		for c in view.find_children("*", "SpriteBase3D", true, false) + view.find_children("*", "Label3D", true, false):
			(c as Node3D).visible = false  # Hafenschilder
		var g := wagon.global_transform
		var s := g.basis.get_scale().x
		var front := g.basis.z.normalized()
		var center := g * (Vector3(0.1, 0.62, 0.0) * BauwagenMesh.LEN)
		var dist := 1.7 * s
		var cam := Camera3D.new()
		cam.fov = 24.0
		cam.near = 0.05
		add_child(cam)
		cam.global_position = center + front * dist + Vector3.UP * 0.12 * s
		cam.look_at(center + Vector3.UP * 0.05 * s)
		cam.make_current()
		await _frames(40)
	await _shot("bauwagen_" + suffix)
	if old != null:
		wagon.visible = false
		old.visible = true
		await _frames(10)
		await _shot("bauwagen_%s_alt" % suffix)
	if _foto != "" and old != null:
		_compose(suffix)
	get_tree().quit()


## Foto | alt | neu nebeneinander, alles auf die Bildhöhe des Spiels gebracht.
func _compose(suffix: String) -> void:
	var neu := Image.load_from_file(_out.path_join("bauwagen_%s.png" % suffix))
	var alt := Image.load_from_file(_out.path_join("bauwagen_%s_alt.png" % suffix))
	var foto := Image.load_from_file(_foto)
	var h := neu.get_height()
	foto.resize(int(foto.get_width() * float(h) / foto.get_height()), h, Image.INTERPOLATE_LANCZOS)
	foto.convert(neu.get_format())
	alt.convert(neu.get_format())
	const GAP := 12
	var out := Image.create(foto.get_width() + alt.get_width() + neu.get_width() + GAP * 2, h, false, neu.get_format())
	out.fill(Color("#f4efe4"))
	var x := 0
	for img in [foto, alt, neu]:
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, 0))
		x += img.get_width() + GAP
	var path := _out.path_join("bauwagen_vergleich_%s.png" % suffix)
	out.save_png(path)
	print("Bild: ", path)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if not _far:
		# Hochformat wie das Foto, um die Bildmitte (dorthin schaut die Kamera).
		var w := int(img.get_height() * 0.5625)
		img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("Bild: ", path)
