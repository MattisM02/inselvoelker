extends Node
## Storyboard-Aufnahmen (ohne Credits): Häuser und Straßen heute / Vorschlag A / Vorschlag B im echten Spielbild.
## Ändert nichts am Spiel, tauscht die Figuren nur in dieser Szene aus. Tafel: tools/haeuser_tafel.py
## Aufruf (mit Fenster): godot --audio-driver Dummy --resolution 1920x1080 --path . res://tools/haeuser_storyboard.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Bau = preload("res://tools/haeuser_bau.gd")
const SHADER_A := preload("res://tools/haeuser_a.gdshader")
const SHADER_B := preload("res://tools/haeuser_b.gdshader")
const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

const ORANGE := Color("#8a6240")
const GREY := Color("#8f8b84")
## Masken je Modell (Vorschlag A), siehe haeuser_a.gdshader.
const MASKS := {
	"settlement_handelsliga": {"up_min": 0.3, "y_min": 0.0, "g_mid": 0.13},
	"city_handelsliga": {"up_min": 0.3, "y_min": -0.15, "g_mid": 0.17},
	"settlement_bergvolk": {"key": Vector3(1, 0, 0), "key_tol": 0.45, "key_y": -0.1, "up_min": 0.3, "y_min": 0.0, "g_mid": 0.3, "wood": GREY},
	"city_bergvolk": {"key": Vector3(1, 0, 0), "key_tol": 0.4, "up_min": 0.6, "y_min": -0.1, "g_mid": 0.45, "wood": GREY},
	"settlement_waldlaeufer": {"up_min": 0.3, "y_min": 0.0, "g_mid": 0.33},
	"city_waldlaeufer": {"up_min": 0.3, "y_min": -0.2, "g_mid": 0.33},
	"settlement_seefahrerbund": {"key": Vector3(0.05, 0.3, 0.65), "key_tol": 0.25, "up_min": 0.3, "y_min": 0.0, "g_mid": 0.16, "wood": GREY},
	"city_seefahrerbund": {"key": Vector3(0.05, 0.3, 0.65), "key_tol": 0.25, "g_mid": 0.16, "wood": GREY},
	"road_handelsliga": {"up_min": 0.6, "y_min": 0.0, "g_mid": 0.75},
	"road_bergvolk": {"up_min": 0.6, "y_min": -0.02, "g_mid": 0.35, "wood": GREY},
	"road_waldlaeufer": {"up_min": 0.6, "y_min": 0.0, "g_mid": 0.16},
	"road_seefahrerbund": {"up_min": 0.6, "y_min": -0.15, "g_mid": 0.3},
}

var _out := ""
var _gs
var _bau := Bau.new()
var _cache := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("haeuser_storyboard: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_gs = GameScreen.new()
	add_child(_gs)
	var seats: Array = []
	for i in 4:
		seats.append({"device": 100 + i, "people": PEOPLE[i]})
	_gs.start(seats, {"board": "standard", "start_roll": false}, 7)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(n + ".png"))
	print("haeuser_storyboard: ", n)


## Bauplatz mit dem größten Abstand zu allen Gebäuden und mindestens zwei Landfeldern daneben.
func _far_spot(g, spots: Array) -> int:
	var best := -1
	var bd := -1.0
	for v in spots:
		var p: Vector3 = _gs.view.world_pos("vertex", v)
		if p.length() > 3.2:
			continue
		# Nicht direkt hinter einem Gebirge: dort verdecken die Gipfel die Figur in jeder Variante.
		if g.board.hexes.any(func(h): return h.terrain == "mountains" and absf(h.pos.x - p.x) < 0.1 and absf(h.pos.y - p.z - 1.0) < 0.1):
			continue
		var d := 9.0
		for b in g.buildings:
			d = minf(d, p.distance_to(_gs.view.world_pos("vertex", b)))
		if d > bd + 0.01:
			bd = d
			best = int(v)
	return best if best >= 0 else int(spots[0])


func _populate() -> void:
	var g = _gs.game
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(_far_spot(g, g.valid_settlement_spots(g.active)))
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	for rounds in 2:
		for k in g.players.size():
			g.phase = Game.Phase.MAIN
			for r in g.players[g.active].res.size():
				g.players[g.active].res[r] += 6
			var roads: Array = g.valid_road_spots(g.active)
			if not roads.is_empty():
				g.build_road(roads[roads.size() - 1 if rounds else 0])
			if rounds == 0:
				var cities: Array = g.valid_city_spots(g.active)
				if not cities.is_empty():
					g.build_city(cities[0])
			g.end_turn()


## Figur in Variante v ("heute", "a", "b").
func _figure(kind: String, p: int, v: String) -> Node3D:
	var volk: String = PEOPLE[p]
	var col: Color = _gs.view._player_color(p)
	var n: Node3D
	if v == "b":
		n = Node3D.new()
		var mi := MeshInstance3D.new()
		var key := kind + volk
		if not _cache.has(key):
			_cache[key] = _bau.build(kind, volk, col)
		mi.mesh = _cache[key]
		if not _cache.has("matb"):
			var m := ShaderMaterial.new()
			m.shader = SHADER_B
			_cache["matb"] = m
		mi.material_override = _cache["matb"]
		n.add_child(mi)
		return n
	n = BoardView.model_scene("%s_%s" % [kind, volk]).instantiate()
	if v == "heute":
		_gs.view._toonify(n, Color(col.r, col.g, col.b, BoardView.PIECE_TINT))
		return n
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var key2 := "a" + kind + volk
		if not _cache.has(key2):
			var m2 := ShaderMaterial.new()
			m2.shader = SHADER_A
			m2.set_shader_parameter("albedo_tex", (mi.get_active_material(0) as BaseMaterial3D).albedo_texture)
			m2.set_shader_parameter("people", col)
			var cfg: Dictionary = MASKS["%s_%s" % [kind, volk]]
			for k in cfg:
				m2.set_shader_parameter(k, cfg[k])
			_cache[key2] = m2
		mi.set_surface_override_material(0, _cache[key2])
	return n


func _dress(kind: String, p: int, v: String) -> Node3D:
	var n := _figure(kind, p, v)
	if kind != "road":
		var city := kind == "city"
		n.add_child(_gs.view._piece_base(0.21 if city else 0.15))
		n.add_child(_gs.view._ground_shadow(0.25 if city else 0.18))
		n.scale = Vector3.ONE * BoardView.PIECE_SCALE
	return n


## Alle Figuren auf dem Brett durch Variante v ersetzen.
func _swap(v: String) -> void:
	var view = _gs.view
	for key in view._piece_nodes.keys():
		var parts := String(key).substr(1).split("_")
		var old: Node3D = view._piece_nodes[key]
		var kind := ""
		if String(key).begins_with("r"):
			kind = "road"
		elif String(key).begins_with("b"):
			kind = "city" if parts[2] == "true" else "settlement"
		else:
			continue
		var n := _dress(kind, int(parts[1]), v)
		# Sollplatz statt old.position: die Bau-Animation (Fallen) läuft in dieser Szene nicht ab.
		n.position = view.world_pos("edge" if kind == "road" else "vertex", int(parts[0]))
		n.rotation = old.rotation
		view._pieces.remove_child(old)
		old.queue_free()
		view._pieces.add_child(n)
		view._piece_nodes[key] = n
	view._rebatch_pieces()


func _run() -> void:
	_populate()
	_gs.view.sync(_gs.game)
	_gs.hud.visible = false
	for n in _gs.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var view = _gs.view
	await _wait(2.5)
	for v in ["heute", "a", "b"]:
		_swap(v)
		await _wait(0.4)
		await _shot("brett_" + v)
	# Nahaufnahme: eigene kleine Bühne im selben Licht.
	for l in view.find_children("*", "Light3D", true, false):
		print("Licht ", l.name, " unter ", l.get_parent().name, " ", l.light_energy)
		l.reparent(view)
	for c in view.get_children():
		if c is Node3D and not (c is Light3D or c is Camera3D or c is WorldEnvironment):
			c.visible = false
	var stage := Node3D.new()
	view.add_child(stage)
	var ground := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(30, 0.1, 30)
	ground.mesh = pm
	ground.position.y = -0.05
	ground.material_override = view._matte(Color("#a8c27e"))
	stage.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 20
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 4.6, 5.4), Vector3(0, 0.17, 0))
	cam.current = true
	for v in ["heute", "a", "b"]:
		for p in 4:
			var set_node := Node3D.new()
			stage.add_child(set_node)
			var s := _dress("settlement", p, v)
			s.position = Vector3(-1.0, 0, 0.0)
			var c := _dress("city", p, v)
			c.position = Vector3(0.0, 0, 0.0)
			var r := _dress("road", p, v)
			r.position = Vector3(1.0, 0, 0.0)
			r.rotation.y = deg_to_rad(30)
			for n in [s, c, r]:
				set_node.add_child(n)
			await _wait(0.3)
			await _shot("nah_%s_%s" % [v, PEOPLE[p]])
			stage.remove_child(set_node)
			set_node.queue_free()
	get_tree().quit()
