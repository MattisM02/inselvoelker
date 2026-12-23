extends Node
const ShotSize = preload("res://tools/shot_size.gd")
## Nahaufnahmen der Hafenschilder (Kanten prüfen), braucht ein Fenster, nicht --headless:
##   godot --path . res://tools/hafenschild_shots.tscn --audio-driver Dummy --screen 1 -- --out=../entwuerfe/x --size=1920x1080 [--tag=vorher] [--archipel]
## Je Zoom (nah 0,45 und weit 1,0) ein Bild des ganzen Bretts und ein Ausschnitt um ein Hafenschild, 4-fach
## vergrößert ohne Glättung (jeder Bildpunkt als Block), damit Treppchen an den runden Ecken sichtbar werden.
## Dateien: hafenschild_<modus>_<höhe>p_<nah|weit>_<tag>.png und …_ganz_<tag>.png.

var _out := "entwuerfe"
var _tag := "jetzt"
var _archipel := false
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a == "--archipel":
			_archipel = true
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(240.0).timeout.connect(func(): get_tree().quit(2))  # nie hängen bleiben
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://hafenschild_shots_%d" % Time.get_ticks_usec()
	add_child(_main)
	await _frames(30)
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "bergvolk", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "handelsliga", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
	]
	var opts := {"speed": "normal"}
	if _archipel:
		opts["mode"] = "archipel"
	_main._start_game(seats, opts)
	await _frames(60)
	var wait := 0
	while _main.get("_game") == null and wait < 600:
		await _frames(10)
		wait += 10
	var screen = _main._game
	var view = screen.view
	if _archipel:
		var g = screen.game
		var tp: Dictionary = g.board.trade_port
		g._reveal(0, int(tp.vertices[0]), true, 1)
		screen._refresh()
		await _frames(30)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false  # nur das Brett
	var sign: Node3D = _pick_sign(view)
	if sign == null:
		push_error("Kein Hafenschild gefunden")
		get_tree().quit(1)
		return
	var mode := "archipel" if _archipel else "klassisch"
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		await _frames(30)
	for z in [[0.45, "nah"], [1.0, "weit"]]:
		view.zoom_by(float(z[0]) - view.zoom())
		view.set_focus(sign.global_position * Vector3(1, 0, 1))
		await _frames(90)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var h := img.get_height()
		var vis := get_viewport().get_visible_rect().size
		var base := "hafenschild_%s_%dp_%s" % [mode, h, z[1]]
		img.save_png(_out.path_join(base + "_ganz_" + _tag + ".png"))
		var cam := get_viewport().get_camera_3d()
		var p := cam.unproject_position(sign.global_position) * Vector2(img.get_size()) / vis
		var cw := int(h * 0.16)
		var ch := int(h * 0.09)
		var rect := Rect2i(int(p.x) - cw / 2, int(p.y) - ch / 2, cw, ch).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(rect)
		crop.resize(crop.get_width() * 4, crop.get_height() * 4, Image.INTERPOLATE_NEAREST)
		var path := _out.path_join(base + "_" + _tag + ".png")
		crop.save_png(path)
		print("Bild: ", path)
	get_tree().quit()


## Ein Schild mit Rohstoff (Tafel mit Pergament-Kreis), möglichst nah an der Bildmitte.
func _pick_sign(view) -> Node3D:
	var best: Node3D = null
	for n in view.find_children("Sign", "Node3D", true, false):
		var s := n as Node3D
		if not s.is_visible_in_tree():
			continue
		var has_icon: bool = s.get_child_count() >= 3
		if best == null or (has_icon and best.get_child_count() < 3):
			best = s
	return best


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
