extends Node3D
## Aufbau NEU („Dorf“): die Welt in Bodenperspektive. Eine Lichtung im Wald ohne Wasser: facettiertes Gelände,
## Bäume, Fels, Lehmgruben, Wildkorn, frei gesetzte Gebäude und Insulaner – alles Low Poly aus dem Code
## (d_mesh.gd), im warmen, leicht gedämpften Licht des Spiels (docs/stil.md). Zeigt nur, was d_game.gd führt.

const DGame = preload("res://scripts/dorf/d_game.gd")
const DMesh = preload("res://scripts/dorf/d_mesh.gd")
## Gebäude kommen aus der Inhalts-Bibliothek (scripts/aufbau/inhalt/gebaeude, eigene Bauart je Volk).
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const Res = preload("res://scripts/core/res.gd")

const MEADOW := Color("#9db772")
const MEADOW_DRY := Color("#b7b97c")
const FOREST_FLOOR := Color("#5d7a48")
const HILL := Color("#4c6538")
const CLAY_TINT := Color("#ad6d57")
const ROCK_TINT := Color("#9a988f")
const PATH := Color("#cdb994")
const MAX_PEOPLE := 80
## Boden je Landschaft (Grundton, zweiter Ton für Flecken): an der Farbe erkennt man, was dort zu holen ist.
const BIOME_GROUND := {
	"wiese": [Color("#9db772"), Color("#b7b97c")],
	"wald": [Color("#5d7a48"), Color("#526d40")],
	"fels": [Color("#a3a097"), Color("#8b8982")],
	"lehm": [Color("#b9795e"), Color("#a5664f")],
	"korn": [Color("#dcc57c"), Color("#cdb466")],
	"heide": [Color("#a9b980"), Color("#b295ac")],
}
## Höhere Kamera (Mattis 24.12.2026): erhöhter, leicht schräger Blick über ein größeres Stück Land.
const PITCH_MIN := 38.0
const PITCH_MAX := 70.0
const DIST_MIN := 22.0
const DIST_MAX := 105.0

var game: DGame
var reduced := false
## Werkzeug je Tätigkeit (Reihenfolge = MultiMesh in _tools).
const TOOLS: Array = ["axe", "pick", "spade", "sickle", "shears", "hammer"]
const TOOL_OF := {2: 0, 4: 1, 5: 2, 6: 3, 7: 4, 8: 5}
const BIRDS := 7
var _tools: Array = []
var _gear: Array = []
var _banners: Array = []
var _sway_tree: ShaderMaterial
var _sway_grass: ShaderMaterial
var _shaken := {}
var _sheep: Array = []
var _birds: MultiMesh
var _bird_paths: Array = []
var _puff_mat: StandardMaterial3D
var _puff_mesh: SphereMesh
## Tätigkeit je Insulaner im letzten Bild (für Tests und Bilder): id -> Zahl aus DMesh.MODE_*.
var modes := {}
var camera: Camera3D
var sun: DirectionalLight3D
## Kamera: Blickpunkt am Boden, Drehung, Neigung (Grad über dem Boden), Abstand.
var cam_at := Vector2.ZERO
var cam_yaw := 0.6
var cam_pitch := 52.0
var cam_dist := 62.0
var _cam_now := {}

var _colors: Array = []
var _bodies: Array = []
var _loads: Array = []
## Je Art der Quelle: {"mm": MultiMesh, "ids": [Knoten-Nummer je Instanz]}; Bäume in zwei Formen.
var _node_mm := {}
var _node_slot := {}
var _stumps: MultiMesh
var _built := {}
var _prev := {}
var _face := {}
var _clock := 0.0
var _marker: MeshInstance3D
var _ghost: Node3D
var _ghost_mesh: MeshInstance3D
var _ghost_ring: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _plain: StandardMaterial3D
var _falling: Array = []


func build(g: DGame) -> void:
	game = g
	_plain = StandardMaterial3D.new()
	_plain.vertex_color_use_as_albedo = true
	_plain.vertex_color_is_srgb = true
	_plain.roughness = 1.0
	_plain.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for pl in game.players:
		_colors.append(Color(str(KtArt.PEOPLE.get(str(pl.people), {}).get("color", "#c9a45c"))))
	_build_environment()
	_build_ground()
	_build_nodes()
	_build_far_forest()
	_build_deco()
	_build_birds()
	_build_people()
	_build_marker()
	camera = Camera3D.new()
	camera.fov = 36.0
	camera.near = 0.3
	camera.far = 600.0
	add_child(camera)
	cam_at = game.players[0].start
	_place_camera(true)
	sync()


# --- Licht und Himmel -------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#8db3cf")
	sky_mat.sky_horizon_color = Color("#f2e0c6")
	# Unter dem Horizont kein Meer: derselbe Dunst wie über dem Wald.
	sky_mat.ground_horizon_color = Color("#e3d6b8")
	sky_mat.ground_bottom_color = Color("#6f8356")
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_color = Color("#f6e4cc")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Dunst lässt den Wald am Rand weich im warmen Licht verschwinden.
	env.fog_enabled = true
	env.fog_light_color = Color("#efdcc4")
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.12
	env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#ffd3a3")
	sun.light_energy = 2.15
	sun.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 2.0
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 190.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.rotation_degrees = Vector3(-34, -55, 0)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color("#bccbdb")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	add_child(fill)


# --- Gelände ----------------------------------------------------------------------

func _jitter(i: int, j: int, k: int) -> float:
	var v := (i * 73856093 + j * 19349663 + k * 83492791) & 0xFFFF
	return float(v) / 65535.0


func _ground_color(x: float, z: float, i: int, j: int, k: int) -> Color:
	var at := Vector2(x, z)
	# Leicht versetzt abtasten: Die Grenzen der Landschaften fransen aus, statt einer Linie zu folgen.
	var jx := (_jitter(i, j, k + 7) - 0.5) * game.cell * 1.3
	var jz := (_jitter(j, i, k + 3) - 0.5) * game.cell * 1.3
	var biome := game.biome_at(x + jx, z + jz)
	var tones: Array = BIOME_GROUND[biome]
	var fleck := game._noise(x * 0.16 + 11.0, z * 0.16 + 5.0)
	var col: Color = (tones[0] as Color).lerp(tones[1], smoothstep(0.5, 0.72, fleck) if biome != "heide" else smoothstep(0.5, 0.6, game._noise(x * 0.3 + 3.0, z * 0.3 + 9.0)) * 0.8)
	col = col.lerp(HILL, smoothstep(game.play_r * 0.92, game.play_r + 14.0, at.length()))
	var near := 1e9
	for pl in game.players:
		near = minf(near, at.distance_to(pl.start))
	col = col.lerp(PATH, (1.0 - smoothstep(2.0, 6.5, near)) * 0.75)
	var f := 0.94 + 0.12 * _jitter(i, j, k)
	return Color(col.r * f, col.g * f, col.b * f)


func _build_ground() -> void:
	var n := game.grid_n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for j in n - 1:
		for i in n - 1:
			var x0 := -game.half + i * game.cell
			var z0 := -game.half + j * game.cell
			var x1 := x0 + game.cell
			var z1 := z0 + game.cell
			var p00 := Vector3(x0, game.grid_height(i, j), z0)
			var p10 := Vector3(x1, game.grid_height(i + 1, j), z0)
			var p01 := Vector3(x0, game.grid_height(i, j + 1), z1)
			var p11 := Vector3(x1, game.grid_height(i + 1, j + 1), z1)
			st.set_color(_ground_color(x0 + game.cell * 0.33, z0 + game.cell * 0.33, i, j, 0))
			for v in [p00, p10, p01]:
				st.add_vertex(v)
			st.set_color(_ground_color(x0 + game.cell * 0.67, z0 + game.cell * 0.67, i, j, 1))
			for v in [p10, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"  # i18n: aus
	mi.mesh = st.commit()
	mi.material_override = _plain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func ground(x: float, z: float) -> float:
	return game.height(x, z)


func _sway(bend: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = DMesh.SWAY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("bend", bend)
	return mat


func _mm(mesh: Mesh, count: int, colors := false, custom := false, mat: Material = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = maxi(count, 1)
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat if mat != null else _plain
	node.custom_aabb = AABB(Vector3(-game.half, -4, -game.half), Vector3(game.half * 2.0, 40, game.half * 2.0))
	add_child(node)
	mm.set_meta("node", node)
	return mm


func _node_xf(nd: Dictionary, scale := 1.0) -> Transform3D:
	var v := int(nd["var"])
	var s := scale
	match str(nd.kind):
		"tree":
			s = (0.85 + 0.4 * float(v % 97) / 96.0) * scale
		"rock":
			s = 1.3 * scale
		"grain":
			s = 1.5 * scale
	var basis := Basis.from_euler(Vector3(0, float(v % 628) * 0.01, 0)).scaled(Vector3(s, s * (0.9 + 0.25 * float(v % 13) / 12.0), s))
	return Transform3D(basis, Vector3(nd.x, ground(nd.x, nd.z) - 0.05, nd.z))


func _build_nodes() -> void:
	var lists := {"pine": [], "leafy": [], "rock": [], "clay": [], "grain": [], "schaf": []}
	_sway_tree = _sway(0.0035)
	_sway_grass = _sway(0.09)
	for nd in game.nodes:
		var key := str(nd.kind)
		if key == "tree":
			key = "leafy" if int(nd["var"]) % 4 == 0 else "pine"
		lists[key].append(int(nd.id))
	var meshes := {"pine": DMesh.pine(), "leafy": DMesh.leafy(), "rock": DMesh.rock(), "clay": DMesh.clay(), "grain": DMesh.grain(),
		"schaf": DMesh.wild_sheep()}
	for key in lists:
		var ids: Array = lists[key]
		var wind: Material = _sway_tree if key == "pine" or key == "leafy" else (_sway_grass if key == "grain" else null)
		var mm := _mm(meshes[key], ids.size(), key == "pine" or key == "leafy", false, wind)
		mm.visible_instance_count = ids.size()
		if key == "schaf":
			_sheep = ids.duplicate()
		for k in ids.size():
			var nd: Dictionary = game.nodes[ids[k]]
			_node_slot[int(nd.id)] = [key, k]
			if mm.use_colors:
				var t := float(int(nd["var"]) % 53) / 52.0
				mm.set_instance_color(k, Color(0.9 + 0.2 * t, 0.92 + 0.14 * (1.0 - t), 0.88 + 0.1 * t))
		_node_mm[key] = mm
	_stumps = _mm(DMesh.stump(), lists.pine.size() + lists.leafy.size())
	_refresh_nodes()


## Abgeerntete Quellen verschwinden (Baum: Stumpf bleibt), Fels und Grube schrumpfen mit dem Vorrat.
func _refresh_nodes() -> void:
	var stumps := 0
	for nd in game.nodes:
		var slot: Array = _node_slot[int(nd.id)]
		var mm: MultiMesh = _node_mm[slot[0]]
		var left := int(nd.left)
		var full := float(game.cfg.nodes[nd.kind].amount)
		if left <= 0 and str(nd.kind) == "schaf":
			# Geschoren: das Schaf bleibt, schmal und ohne Wolle.
			mm.set_instance_transform(slot[1], _node_xf(nd, 0.62))
		elif left <= 0:
			if not _is_falling(int(nd.id)):
				mm.set_instance_transform(slot[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3(nd.x, -50, nd.z)))
			if str(nd.kind) == "tree":
				_stumps.set_instance_transform(stumps, _node_xf(nd))
				stumps += 1
		elif str(nd.kind) == "tree":
			mm.set_instance_transform(slot[1], _node_xf(nd))
		elif str(nd.kind) == "schaf":
			mm.set_instance_transform(slot[1], _node_xf(nd))
		else:
			mm.set_instance_transform(slot[1], _node_xf(nd, 0.55 + 0.45 * left / full))
	_stumps.visible_instance_count = stumps


func _is_falling(id: int) -> bool:
	for f in _falling:
		if int(f.id) == id:
			return true
	return false


## Ein gefällter Baum kippt um und versinkt.
func fell(id: int) -> void:
	if reduced or not _node_slot.has(id) or str(game.nodes[id].kind) != "tree":
		return
	_falling.append({"id": id, "t": 0.0})
	var nd: Dictionary = game.nodes[id]
	puff(Vector3(nd.x, ground(nd.x, nd.z) + 0.4, nd.z), Color("#c9b48a"), 10)


func _fall_tick(delta: float) -> void:
	for k in range(_falling.size() - 1, -1, -1):
		var f: Dictionary = _falling[k]
		f.t = float(f.t) + delta
		var nd: Dictionary = game.nodes[int(f.id)]
		var slot: Array = _node_slot[int(f.id)]
		var mm: MultiMesh = _node_mm[slot[0]]
		var t := float(f.t)
		if t >= 1.6:
			_falling.remove_at(k)
			mm.set_instance_transform(slot[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3(nd.x, -50, nd.z)))
			continue
		var xf := _node_xf(nd)
		var tip := minf(1.0, t / 0.9)
		var lean := Basis(Vector3(1, 0, 0.4).normalized(), tip * tip * 1.45)
		xf.basis = lean * xf.basis
		xf.origin.y -= maxf(0.0, t - 1.0) * 1.2
		mm.set_instance_transform(slot[1], xf)


## Wald jenseits der Lichtung (nur Kulisse): dichte Tannen auf den Höhen bis zum Horizont.
func _build_far_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 77
	var spots: Array = []
	var tries := 0
	while spots.size() < 2200 and tries < 12000:
		tries += 1
		var r := lerpf(game.play_r + 2.5, game.half - 1.0, sqrt(rng.randf()))
		var at := Vector2.from_angle(rng.randf() * TAU) * r
		if absf(at.x) < game.half - 1.0 and absf(at.y) < game.half - 1.0:
			spots.append(at)
	var mm := _mm(DMesh.pine(), spots.size(), true, false, _sway_tree)
	mm.visible_instance_count = spots.size()
	for k in spots.size():
		var at: Vector2 = spots[k]
		var far := smoothstep(game.play_r, game.half, at.length())
		var s := 1.0 + far * 0.9 + rng.randf() * 0.45
		mm.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * 1.1, s)),
			Vector3(at.x, ground(at.x, at.y) - 0.1, at.y)))
		var t := rng.randf()
		mm.set_instance_color(k, Color(0.78 + 0.2 * t, 0.86 + 0.12 * t, 0.8 + 0.12 * t))


## Bewuchs je Landschaft (nur Ansicht): Geröll im Felsland, dürre Büsche am Lehm, Halme in der Kornaue,
## Heidekraut und Blumen auf der Heide, wenige Blumen auf der Wiese.
func _build_deco() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 311
	var lists := {"fels": [], "lehm": [], "korn": [], "heide": [], "wiese": []}
	var chance := {"fels": 0.75, "lehm": 0.4, "korn": 0.95, "heide": 0.7, "wiese": 0.1}
	for k in 9000:
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * game.play_r
		var biome := game.biome_at(at.x, at.y)
		if not lists.has(biome) or rng.randf() > float(chance[biome]):
			continue
		var blocked := false
		for pl in game.players:
			if at.distance_to(pl.start) < 5.5:
				blocked = true
		if not blocked:
			lists[biome].append(at)
	var meshes := {"fels": DMesh.pebbles(), "lehm": DMesh.dry_bush(), "korn": DMesh.grass_tuft(), "heide": DMesh.heather(), "wiese": DMesh.flowers()}
	for biome in lists:
		var spots: Array = lists[biome]
		var mm := _mm(meshes[biome], spots.size(), true, false, _sway_grass if biome == "korn" or biome == "wiese" else null)
		mm.visible_instance_count = spots.size()
		(mm.get_meta("node") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in spots.size():
			var at: Vector2 = spots[k]
			var sc := (0.7 + rng.randf() * 0.7) * (0.65 if biome == "korn" else 1.0)
			mm.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(sc, sc, sc)),
				Vector3(at.x, ground(at.x, at.y) - 0.03, at.y)))
			var t := rng.randf()
			mm.set_instance_color(k, Color(0.88 + 0.2 * t, 0.9 + 0.14 * t, 0.86 + 0.16 * t))


# --- Insulaner --------------------------------------------------------------------

func _build_people() -> void:
	var shader := Shader.new()
	shader.code = DMesh.FIGURE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for p in game.players.size():
		var shape := str(KtArt.PEOPLE.get(str(game.players[p].people), {}).get("shape", "circle"))
		_bodies.append(_mm(DMesh.figure(_colors[p], shape), MAX_PEOPLE, false, true, mat))
	for r in Res.COUNT:
		_loads.append(_mm(DMesh.load_mesh(r), MAX_PEOPLE))
	for kind in TOOLS:
		_tools.append(_mm(DMesh.tool(kind), MAX_PEOPLE, false, true, mat))
	for p in game.players.size():
		_gear.append(_mm(DMesh.gear(_colors[p]), MAX_PEOPLE, false, true, mat))
		var flag := MeshInstance3D.new()
		flag.mesh = DMesh.building("banner", _colors[p])
		flag.material_override = _plain
		flag.visible = false
		add_child(flag)
		_banners.append(flag)


## Tätigkeit eines Insulaners für die Ansicht: jede Arbeit hat ihre eigene Bewegung und ihr Werkzeug.
func mode_of(isl: Dictionary, moving: bool) -> float:
	match str(isl.task):
		"guard":
			return DMesh.MODE_MARCH if moving else DMesh.MODE_GUARD
		"drill":
			return DMesh.MODE_DRILL if str(isl.st) == "work" else DMesh.MODE_WALK
		"craft":
			if str(isl.st) == "work":
				return DMesh.MODE_HAMMER
			return DMesh.MODE_WALK if moving else DMesh.MODE_IDLE
	if str(isl.st) == "work":
		if str(isl.task) == "build":
			return DMesh.MODE_HAMMER
		var res := ""
		if str(isl.tk) == "n":
			match str(game.nodes[int(isl.t)].kind):
				"tree":
					return DMesh.MODE_CHOP
				"rock":
					return DMesh.MODE_MINE
				"clay":
					return DMesh.MODE_DIG
				"grain":
					return DMesh.MODE_REAP
				_:
					return DMesh.MODE_SHEAR
		else:
			var b := game.building(int(isl.t))
			if not b.is_empty() and not bool(b.done):
				return DMesh.MODE_HAMMER
			res = str(game.btype(b).get("res", "")) if not b.is_empty() else ""
		return DMesh.MODE_SHEAR if res == "wool" else DMesh.MODE_REAP
	if int(isl.n) > 0:
		return DMesh.MODE_CARRY
	return DMesh.MODE_WALK if moving else DMesh.MODE_IDLE


## Stand der Insulaner merken (vor jedem Schritt des Regelkerns), damit die Ansicht dazwischen gleiten kann.
func remember() -> void:
	for isl in game.islanders:
		_prev[int(isl.id)] = Vector2(isl.x, isl.z)


func isl_pos(isl: Dictionary, alpha: float) -> Vector3:
	var now := Vector2(isl.x, isl.z)
	var before: Vector2 = _prev.get(int(isl.id), now)
	var at := before.lerp(now, clampf(alpha, 0.0, 1.0))
	return Vector3(at.x, ground(at.x, at.y), at.y)


func _update_people(alpha: float, delta: float) -> void:
	var counts: Array = []
	var loads: Array = []
	for p in game.players.size():
		counts.append(0)
	for r in Res.COUNT:
		loads.append(0)
	var tools: Array = []
	for k in TOOLS.size():
		tools.append(0)
	var gear: Array = []
	for p in game.players.size():
		gear.append(0)
	var shake := {}
	modes.clear()
	for isl in game.islanders:
		var id := int(isl.id)
		var p := int(isl.p)
		if counts[p] >= MAX_PEOPLE:
			continue
		var pos := isl_pos(isl, alpha)
		var now := Vector2(isl.x, isl.z)
		var before: Vector2 = _prev.get(id, now)
		var moving := before.distance_to(now) > 0.01
		var want: float = _face.get(id, 0.0)
		var st := str(isl.st)
		if st == "work" and int(isl.t) >= 0:
			var to := game.target_pos(str(isl.tk), int(isl.t)) - now
			if to.length() > 0.05:
				want = atan2(to.x, to.y)
		elif moving:
			want = atan2(now.x - before.x, now.y - before.y)
		var yaw: float = lerp_angle(_face.get(id, want), want, minf(1.0, delta * 10.0))
		_face[id] = yaw
		var mode := mode_of(isl, moving)
		modes[id] = mode
		if mode == DMesh.MODE_CHOP:
			shake[int(isl.t)] = true
		# Wer wartet, sieht sich um.
		var look := 0.0
		if not reduced and mode == DMesh.MODE_IDLE:
			look = sin(_clock * 0.45 + id * 2.3) * 0.7
		elif not reduced and mode == DMesh.MODE_GUARD:
			look = sin(_clock * 0.3 + id * 1.9) * 0.45
		var basis := Basis.from_euler(Vector3(0, yaw + look, 0)).scaled(Vector3.ONE * DMesh.FIGURE)
		var mm: MultiMesh = _bodies[p]
		mm.set_instance_transform(counts[p], Transform3D(basis, pos))
		var speed := 9.0
		match mode:
			DMesh.MODE_IDLE:
				speed = 6.0
			DMesh.MODE_CHOP:
				speed = 5.5
			DMesh.MODE_MINE:
				speed = 4.2
			DMesh.MODE_DIG:
				speed = 3.6
			DMesh.MODE_REAP:
				speed = 5.0
			DMesh.MODE_SHEAR:
				speed = 6.0
			DMesh.MODE_HAMMER:
				speed = 8.0
			DMesh.MODE_GUARD:
				speed = 6.0
			DMesh.MODE_DRILL:
				speed = 3.4
		var phase := _clock * speed + id * 1.7
		var still := reduced and (mode == DMesh.MODE_WALK or mode == DMesh.MODE_IDLE or mode == DMesh.MODE_CARRY)
		var custom := Color(0.0 if still else phase, mode, fmod(id * 0.37, 1.0), 1.0 if moving else 0.0)
		mm.set_instance_custom_data(counts[p], custom)
		counts[p] += 1
		if TOOL_OF.has(int(mode)):
			var k := int(TOOL_OF[int(mode)])
			var tm: MultiMesh = _tools[k]
			tm.set_instance_transform(tools[k], Transform3D(basis, pos))
			tm.set_instance_custom_data(tools[k], custom)
			tools[k] += 1
		if mode >= DMesh.MODE_GUARD:
			var gm: MultiMesh = _gear[p]
			gm.set_instance_transform(gear[p], Transform3D(basis, pos))
			gm.set_instance_custom_data(gear[p], custom)
			gear[p] += 1
		if int(isl.n) > 0 and int(isl.res) >= 0:
			var r := int(isl.res)
			var lm: MultiMesh = _loads[r]
			lm.set_instance_transform(loads[r], Transform3D(basis, pos + Vector3(0, 0.215 * DMesh.FIGURE, 0)))
			loads[r] += 1
	for p in game.players.size():
		(_bodies[p] as MultiMesh).visible_instance_count = counts[p]
	for r in Res.COUNT:
		(_loads[r] as MultiMesh).visible_instance_count = loads[r]
	for k in TOOLS.size():
		(_tools[k] as MultiMesh).visible_instance_count = tools[k]
	for p in game.players.size():
		(_gear[p] as MultiMesh).visible_instance_count = gear[p]
		var pl: Dictionary = game.players[p]
		var flag: MeshInstance3D = _banners[p]
		flag.visible = bool(pl.rally)
		if flag.visible:
			flag.position = Vector3(pl.rx, ground(pl.rx, pl.rz), pl.rz)
	_shake_trees(shake)


## Ein Baum unter der Axt zittert bei jedem Schlag.
func _shake_trees(shake: Dictionary) -> void:
	if reduced:
		shake = {}
	for id in _shaken.keys():
		if not shake.has(id):
			_shaken.erase(id)
			var nd: Dictionary = game.nodes[int(id)]
			if int(nd.left) > 0 and not _is_falling(int(id)):
				var slot: Array = _node_slot[int(id)]
				(_node_mm[slot[0]] as MultiMesh).set_instance_transform(slot[1], _node_xf(nd))
	if reduced:
		return
	for id in shake:
		var nd: Dictionary = game.nodes[int(id)]
		if int(nd.left) <= 0 or _is_falling(int(id)):
			continue
		_shaken[id] = true
		var slot: Array = _node_slot[int(id)]
		var xf := _node_xf(nd)
		var hit := maxf(0.0, sin(_clock * 5.5 + int(id)))
		xf.basis = Basis(Vector3(1, 0, 0.3).normalized(), sin(_clock * 31.0) * 0.022 * hit * hit) * xf.basis
		(_node_mm[slot[0]] as MultiMesh).set_instance_transform(slot[1], xf)


## Wilde Schafe grasen: Sie drehen sich langsam und rücken ein Stück vor und zurück. Wer geschoren wird, hält still.
func _graze() -> void:
	if reduced:
		return
	var mm: MultiMesh = _node_mm["schaf"]
	for k in _sheep.size():
		var nd: Dictionary = game.nodes[int(_sheep[k])]
		if game.workers_at("n", int(nd.id)) > 0:
			continue
		var xf := _node_xf(nd, 1.0 if int(nd.left) > 0 else 0.62)
		var t := _clock * 0.22 + int(nd["var"]) * 0.01
		var turn := sin(t) * 0.9
		xf.basis = Basis(Vector3.UP, turn) * xf.basis
		# Kopf zum Gras: kurzes Nicken.
		xf.basis = xf.basis * Basis(Vector3.RIGHT, maxf(0.0, sin(t * 5.0)) * 0.22)
		xf.origin += Vector3(sin(t * 0.7), 0, cos(t * 0.9)) * 0.28
		xf.origin.y = ground(xf.origin.x, xf.origin.z) - 0.05
		mm.set_instance_transform(k, xf)


## Vögel kreisen über dem Land (nur Ansicht).
func _build_birds() -> void:
	var sh := Shader.new()
	sh.code = DMesh.BIRD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_birds = _mm(DMesh.bird(), BIRDS, false, true, mat)
	(_birds.get_meta("node") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = game.seed_value + 911
	for k in BIRDS:
		# Zwei kleine Schwärme: je ein Kreis, die Vögel darin leicht versetzt.
		var flock := k % 2
		var c := Vector2.from_angle(flock * 2.4 + 0.8) * game.play_r * 0.45
		_bird_paths.append({"c": c, "r": 14.0 + rng.randf() * 9.0, "h": 15.0 + rng.randf() * 5.0,
			"w": (0.16 + rng.randf() * 0.05) * (1.0 if flock == 0 else -1.0), "o": rng.randf() * 1.3 + flock * 2.0})
		_birds.set_instance_custom_data(k, Color(rng.randf() * TAU, 0, 0, 0))


func _fly() -> void:
	_birds.visible_instance_count = 0 if reduced else BIRDS
	if reduced:
		return
	for k in BIRDS:
		var path: Dictionary = _bird_paths[k]
		var a := _clock * float(path.w) + float(path.o)
		var at: Vector2 = path.c + Vector2(cos(a), sin(a)) * float(path.r)
		var dir := Vector2(-sin(a), cos(a)) * signf(float(path.w))
		var basis := Basis.from_euler(Vector3(0, atan2(dir.x, dir.y), 0)) * Basis(Vector3.FORWARD, 0.25 * signf(float(path.w)))
		_birds.set_instance_transform(k, Transform3D(basis, Vector3(at.x, float(path.h) + sin(a * 3.0) * 0.8, at.y)))


## Staubwolke (Bau fertig, Baum fällt) oder Rauchfahne (Schornstein): wenige weiche Low-Poly-Ballen.
func _particles(col: Color, amount: int, life: float) -> CPUParticles3D:
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.3
		_puff_mesh.height = 0.6
		_puff_mesh.radial_segments = 5
		_puff_mesh.rings = 2
		_puff_mesh.material = _puff_mat
	var ps := CPUParticles3D.new()
	ps.mesh = _puff_mesh
	ps.amount = amount
	ps.lifetime = life
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col.r, col.g, col.b, 0.0))
	ramp.add_point(0.15, Color(col.r, col.g, col.b, 0.7))
	ramp.set_color(ramp.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	ps.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.5))
	ps.scale_amount_curve = grow
	return ps


func puff(at: Vector3, col: Color, amount := 8) -> void:
	if reduced:
		return
	var ps := _particles(col, amount, 1.1)
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 1.0
	ps.direction = Vector3.UP
	ps.spread = 70.0
	ps.initial_velocity_min = 0.8
	ps.initial_velocity_max = 2.0
	ps.gravity = Vector3(0, -0.6, 0)
	ps.position = at
	add_child(ps)
	ps.emitting = true
	ps.finished.connect(ps.queue_free)


func _smoke(root: Node3D, at: Vector3) -> void:
	var ps := _particles(Color("#efe9dc"), 7, 3.6)
	ps.direction = Vector3(0.25, 1, 0.1)
	ps.spread = 8.0
	ps.initial_velocity_min = 0.7
	ps.initial_velocity_max = 1.0
	ps.gravity = Vector3(0.12, 0.05, 0.0)
	ps.position = at
	ps.name = "Rauch"  # i18n: aus
	root.add_child(ps)


# --- Gebäude ----------------------------------------------------------------------

## Modell eines Gebäudes: aus der Bibliothek; was sie nicht kennt (Banner), aus dem eigenen Baukasten.
static func building_mesh(type: String, col: Color) -> Mesh:
	return Gebaeude.mesh(type, col) if Gebaeude.ARTEN.has(type) else DMesh.building(type, col)


func _sync_buildings() -> void:
	var seen := {}
	for b in game.buildings:
		var id := int(b.id)
		seen[id] = true
		var e: Dictionary = _built.get(id, {})
		if e.is_empty():
			var root := Node3D.new()
			root.position = Vector3(b.x, ground(b.x, b.z), b.z)
			root.rotation.y = int(b.rot) * PI * 0.25
			add_child(root)
			var body := MeshInstance3D.new()
			body.mesh = building_mesh(str(b.type), _colors[int(b.p)])
			body.material_override = _plain
			if not bool(b.done):
				# Im Bau wächst das Haus von unten nach oben: Alles über der Bauhöhe bleibt unsichtbar.
				var rising := ShaderMaterial.new()
				rising.shader = _site_shader()
				body.material_override = rising
			root.add_child(body)
			var scaf := MeshInstance3D.new()
			scaf.mesh = DMesh.scaffold(float(game.btype(b).radius))
			scaf.material_override = _plain
			root.add_child(scaf)
			e = {"root": root, "body": body, "scaf": scaf, "done": false, "pop": 1.0}
			_built[id] = e
		var done := bool(b.done)
		var full := maxf(1.0, float(game.btype(b).work))
		var grown := 1.0 if done else clampf(1.0 - float(b.work) / full, 0.0, 1.0)
		(e.scaf as MeshInstance3D).visible = not done
		var body_mi := e.body as MeshInstance3D
		if done and not bool(e.done):
			e.done = true
			e.pop = 0.0 if body_mi.material_override != _plain else 1.0
			if float(e.pop) == 0.0:
				puff((e.root as Node3D).position + Vector3(0, 0.6, 0), Color("#d8c9a6"), 14)
			body_mi.material_override = _plain
			if str(b.type) == "huette":
				_smoke(e.root, Vector3(0.8, 3.0, -0.5))
			elif str(b.type) == "schmiede":
				_smoke(e.root, Vector3(0.95, 3.7, -0.75))
		elif not done:
			var top := body_mi.mesh.get_aabb().end.y
			(body_mi.material_override as ShaderMaterial).set_shader_parameter("cut", 0.25 + (top - 0.2) * grown)
		# Fertig federt das Haus einmal kurz nach.
		var bounce := 1.0
		if float(e.pop) < 1.0:
			bounce = 1.0 + 0.12 * sin(float(e.pop) * PI) * (1.0 - float(e.pop))
		body_mi.scale = Vector3(bounce, bounce, bounce)
	for id in _built.keys():
		if not seen.has(id):
			(_built[id].root as Node3D).queue_free()
			_built.erase(id)


static var _site: Shader = null


static func _site_shader() -> Shader:
	if _site == null:
		_site = Shader.new()
		_site.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float cut = 100.0;
varying float model_y;
varying vec3 tint;
void vertex() {
	model_y = VERTEX.y;
	vec3 c3 = COLOR.rgb;
	tint = mix(pow((c3 + vec3(0.055)) / 1.055, vec3(2.4)), c3 / 12.92, lessThan(c3, vec3(0.04045)));
}
void fragment() {
	if (model_y > cut) {
		discard;
	}
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""
	return _site


# --- Zeiger, Grundriss ------------------------------------------------------------

func _build_marker() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ecd08f")
	glow.emission_enabled = true
	glow.emission = Color("#ecd08f")
	glow.emission_energy_multiplier = 0.8
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.no_depth_test = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker = MeshInstance3D.new()
	_marker.mesh = DMesh.ring(1.0, 0.12)
	_marker.material_override = glow
	_marker.visible = false
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)
	_ghost = Node3D.new()
	_ghost.visible = false
	add_child(_ghost)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.vertex_color_use_as_albedo = true
	_ghost_mat.vertex_color_is_srgb = true
	_ghost_mat.roughness = 1.0
	_ghost_mesh = MeshInstance3D.new()
	_ghost_mesh.material_override = _ghost_mat
	_ghost_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(_ghost_mesh)
	_ghost_ring = MeshInstance3D.new()
	_ghost_ring.material_override = glow.duplicate()
	_ghost_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(_ghost_ring)


## Goldener Ring um das Ziel unter dem Zeiger ("" blendet ihn aus).
func mark(tk: String, t: int) -> void:
	if tk == "" or t < 0:
		_marker.visible = false
		return
	var at := game.target_pos(tk, t)
	var r := game.target_radius(tk, t) + 0.35
	_marker.visible = true
	_marker.position = Vector3(at.x, ground(at.x, at.y) + 0.25, at.y)
	_marker.scale = Vector3(r, 1, r)


## Grundriss und Vorschau beim Bauen: grünlich, wenn es geht, rötlich, wenn nicht ("" blendet aus).
func ghost(type: String, at := Vector2.ZERO, rot := 0, ok := true, p := 0) -> void:
	if type == "":
		_ghost.visible = false
		return
	_ghost.visible = true
	_ghost.position = Vector3(at.x, ground(at.x, at.y) + 0.03, at.y)
	_ghost_mesh.mesh = building_mesh(type, _colors[p])
	_ghost_mesh.rotation.y = rot * PI * 0.25
	_ghost_mat.albedo_color = Color(0.85, 1.0, 0.8, 0.72) if ok else Color(1.0, 0.55, 0.45, 0.6)
	var r := float(game.cfg.guard.ring) + 0.8 if type == "banner" else float(game.cfg.buildings[type].radius)
	if _ghost_ring.mesh == null:
		_ghost_ring.mesh = DMesh.ring(1.0, 0.1)
	_ghost_ring.scale = Vector3(r, 1, r)
	_ghost_ring.position.y = 0.2
	(_ghost_ring.material_override as StandardMaterial3D).albedo_color = Color("#cfe6a6") if ok else Color("#e5927c")
	(_ghost_ring.material_override as StandardMaterial3D).emission = Color("#cfe6a6") if ok else Color("#e5927c")


# --- Kamera -----------------------------------------------------------------------

func clamp_camera() -> void:
	cam_pitch = clampf(cam_pitch, PITCH_MIN, PITCH_MAX)
	cam_dist = clampf(cam_dist, DIST_MIN, DIST_MAX)
	var limit := game.play_r - 3.0
	if cam_at.length() > limit:
		cam_at = cam_at.normalized() * limit


func _place_camera(snap := false, delta := 0.0) -> void:
	clamp_camera()
	var want := {"at": cam_at, "yaw": cam_yaw, "pitch": cam_pitch, "dist": cam_dist}
	if snap or _cam_now.is_empty():
		_cam_now = want
	else:
		var k := 1.0 - exp(-delta * 12.0)
		_cam_now.at = (_cam_now.at as Vector2).lerp(cam_at, k)
		_cam_now.yaw = lerp_angle(float(_cam_now.yaw), cam_yaw, k)
		_cam_now.pitch = lerpf(float(_cam_now.pitch), cam_pitch, k)
		_cam_now.dist = lerpf(float(_cam_now.dist), cam_dist, k)
	var at: Vector2 = _cam_now.at
	var focus := Vector3(at.x, ground(at.x, at.y), at.y)
	var pitch := deg_to_rad(float(_cam_now.pitch))
	var yaw := float(_cam_now.yaw)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var eye := focus + back * float(_cam_now.dist)
	# Nie unter den Boden (Hügel hinter der Kamera).
	eye.y = maxf(eye.y, ground(eye.x, eye.z) + 1.5)
	camera.position = eye
	camera.look_at(focus, Vector3.UP)


## Verschiebt den Blickpunkt in Blickrichtung (v: x rechts, y nach vorn, in Welteinheiten).
func pan(v: Vector2) -> void:
	var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var right := Vector2(cos(cam_yaw), -sin(cam_yaw))
	cam_at += right * v.x + fwd * v.y
	clamp_camera()


## Bodenpunkt unter einem Bildpunkt (Schnitt des Sehstrahls mit dem Gelände); null, wenn der Strahl in den Himmel geht.
func ground_at(screen: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := 0.0
	var step := 0.6
	while t < 260.0:
		var p := from + dir * t
		if absf(p.x) > game.half or absf(p.z) > game.half:
			return null
		if p.y <= ground(p.x, p.z):
			# Feiner nachfassen zwischen den letzten beiden Punkten.
			var lo := maxf(0.0, t - step)
			var hi := t
			for k in 8:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= ground(q.x, q.z):
					hi = mid
				else:
					lo = mid
			var hit := from + dir * hi
			return Vector2(hit.x, hit.z)
		t += step
		step = minf(1.5, step * 1.04)
	return null


## Was am Bodenpunkt liegt: {"tk": "n"/"b", "t": Nummer} oder {} – das nächste Ziel in Griffweite.
func target_at(at: Vector2, reach := 1.2) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for b in game.buildings:
		var d := at.distance_to(Vector2(b.x, b.z)) - float(game.btype(b).radius)
		if d < reach * 0.3 and d < best_d:
			best_d = d
			best = {"tk": "b", "t": int(b.id)}
	for nd in game.nodes:
		if int(nd.left) <= 0:
			continue
		var d2 := at.distance_to(Vector2(nd.x, nd.z)) - float(game.cfg.nodes[nd.kind].radius)
		if d2 < reach and d2 < best_d:
			best_d = d2
			best = {"tk": "n", "t": int(nd.id)}
	return best


func screen_of(at: Vector2, up := 0.0) -> Vector2:
	return camera.unproject_position(Vector3(at.x, ground(at.x, at.y) + up, at.y))


# --- Takt -------------------------------------------------------------------------

func sync() -> void:
	_sync_buildings()
	_refresh_nodes()


func update(alpha: float, delta: float, running: bool) -> void:
	if running:
		_clock += delta
	for id in _built:
		var e: Dictionary = _built[id]
		if float(e.pop) < 1.0:
			e.pop = minf(1.0, float(e.pop) + delta * 2.2)
	_fall_tick(delta)
	_sync_buildings()
	_update_people(alpha, delta)
	_graze()
	_fly()
	var amp := 0.0 if reduced else 1.0
	_sway_tree.set_shader_parameter("amp", amp)
	_sway_grass.set_shader_parameter("amp", amp)
	_place_camera(false, delta)
	if _marker.visible:
		var m := _marker.material_override as StandardMaterial3D
		m.albedo_color.a = 0.75 + 0.25 * sin(_clock * 4.0)
