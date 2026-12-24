extends Node
## Gleiche Bilder in beiden Renderern, zum Angleichen des Web-Renderers (Compatibility) an Windows (Mobile):
## Hauptmenü, klassische Partie zu Beginn (fester Spielstand) und Archipel zu Beginn, immer nach gleich vielen Bildern.
## Aufruf (mit Fenster):
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 --rendering-method mobile \
##     res://tools/renderer_vergleich.tscn -- --out=<ordner> --prefix=mobile
##   dasselbe mit --rendering-method gl_compatibility --prefix=compat
## Zum Ausprobieren: --set=env.glow_enabled:false,sun.shadow_enabled:true (vor jedem Bild). Schlüssel: env.<eigenschaft>,
## sun.<…>, fill.<…>, sub.<…> (Lichter in SubViewports), msaa:<n>, weg (Füll- und Nebenlichter entfernen), nur_meer,
## durchsichtig:true (Durchsichtiges ausblenden), grau (alles mittelgrau); --lichter listet die Lichter.
## Messwerte und Befund: docs/web.md (W2).
## Ohne --out (im Browser: Testbau mit dieser Szene als Hauptszene) schreibt es nur „renderer_vergleich: SHOT <name>“ in die Konsole und wartet dann
## 3 Sekunden: in der Zeit nimmt Playwright das Bild auf.

var _out := ""
var _prefix := "shot"
var _set: Array = []
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--prefix="):
			_prefix = a.trim_prefix("--prefix=")
		elif a.begins_with("--set=") and a != "--set=":
			_set = Array(a.trim_prefix("--set=").split(","))
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
		# Notbremse: hängt etwas, endet der Lauf trotzdem (Reihen laufen unbeaufsichtigt).
		get_tree().create_timer(240.0).timeout.connect(func(): get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	seed(7)
	# Jeder Lauf ohne alten Spielstand (sonst sieht das Menü anders aus und die Partie startet anders).
	var saves := "user://renderer_vergleich_saves"
	for f in DirAccess.get_files_at(saves):
		DirAccess.remove_absolute(saves.path_join(f))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://renderer_vergleich_saves"
	add_child(_main)
	get_window().size = Vector2i(1280, 720)
	await _frames(90)
	await _shot("menue")
	# Klassische Partie: ein Mensch, drei Computer; Einführung wegdrücken, dann Brett zeigen (Würfel liegen dann).
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast"})
	var gs = null
	for i in 600:
		await _frames(1)
		gs = _main.get("_game")
		if is_instance_valid(gs) and gs.get("mode") != null:
			break
	for i in 600:
		if gs.mode != "intro":
			break
		InputRouter.pressed.emit(gs.intro_device(), &"accept")
		InputRouter.released.emit(gs.intro_device(), &"accept")
		await _frames(3)
	await _frames(400)
	await _shot("klassik")
	await _zoom()
	await _shot("klassik_nah")
	_main._show_menu()
	await _frames(20)
	var seats := [
		{"device": InputRouter.KEYBOARD, "people": "handelsliga", "bot": false, "name": "Spieler"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"},
	]
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	await _frames(150)
	await _shot("archipel")
	await _zoom()
	await _shot("archipel_nah")
	print("renderer_vergleich: FERTIG")
	if _out != "":
		get_tree().quit()


## Ganz nah heran (wie mehrmals Zoom im Spiel), dann warten, bis die Kamera steht.
func _zoom() -> void:
	for n in _main.find_children("*", "Node3D", true, false):
		if n.has_method("zoom_by") and n.is_visible_in_tree() and not (n.get_viewport() is SubViewport):
			n.zoom_by(-1.0)
	await _frames(120)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _apply_set(shot: String) -> void:
	for kv in _set:
		if kv.begins_with("msaa:"):
			get_tree().root.msaa_3d = int(kv.get_slice(":", 1))
		var key: String = kv.get_slice(":", 0)
		var val = str_to_var(kv.get_slice(":", 1))
		for n in get_tree().root.find_children("*", "", true, false):
			if key.begins_with("env.") and n is WorldEnvironment:
				n.environment.set(key.trim_prefix("env."), val)
			elif key.begins_with("sun.") and n is DirectionalLight3D and n.name == "Sun":
				n.set(key.trim_prefix("sun."), val)
			elif key.begins_with("fill.") and n is DirectionalLight3D and n.name == "Fill":
				n.set(key.trim_prefix("fill."), val)
			elif key == "weg" and n is DirectionalLight3D and (n.name == "Fill" or (n.get_viewport() is SubViewport and shot != "menue")):
				n.queue_free()
			elif key == "nur_meer" and n is GeometryInstance3D:
				var m = n.material_override
				n.visible = m is ShaderMaterial and m.shader != null and m.shader.resource_path.ends_with("/sea.gdshader")
			elif key == "grau" and n is GeometryInstance3D and n.visible:
				# Alles mittelgrau, ohne eigene Normalen: trennt Licht und Umgebung vom Material.
				var gm := ShaderMaterial.new()
				gm.shader = Shader.new()
				gm.shader.code = "shader_type spatial; uniform vec3 u : source_color = vec3(0.5); void fragment(){ ALBEDO = u; }"
				n.material_override = gm
			elif key == "durchsichtig" and n is GeometryInstance3D and _see_through(n):
				n.visible = not bool(val)
			elif key.begins_with("sub.") and n is DirectionalLight3D and n.get_viewport() is SubViewport and shot != "menue":
				n.set(key.trim_prefix("sub."), val)


## Durchsichtig oder unbeleuchtet gezeichnet (Shader mit unshaded/blend_/ALPHA, Standardmaterial mit Transparenz).
static func _see_through(g: GeometryInstance3D) -> bool:
	var mats: Array = [g.material_override]
	if g is MeshInstance3D and g.mesh != null:
		for i in g.mesh.get_surface_count():
			mats.append(g.get_active_material(i))
	if g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null:
		for i in g.multimesh.mesh.get_surface_count():
			mats.append(g.multimesh.mesh.surface_get_material(i))
	for m in mats:
		if m is ShaderMaterial and m.shader != null:
			var c: String = m.shader.code
			if "unshaded" in c or "blend_" in c or "ALPHA" in c:
				return true
		elif m is BaseMaterial3D and (m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
			return true
	return false


func _shot(name: String) -> void:
	_apply_set(name)
	if "--lichter" in OS.get_cmdline_user_args():
		for n in get_tree().root.find_children("*", "Light3D", true, false):
			print("LICHT ", name, " ", n.get_path(), " ", n.get_class(), " sichtbar=", n.is_visible_in_tree(), " energie=", n.light_energy, " schatten=", n.shadow_enabled)
	await _frames(3)
	await RenderingServer.frame_post_draw
	if _out == "":
		print("renderer_vergleich: SHOT ", name)
		await get_tree().create_timer(3.0).timeout
		return
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%s.png" % [_prefix, name])
	img.save_png(path)
	print("renderer_vergleich: ", path)
