extends Node3D
## 3D-Ansicht des Spielbretts: Tisch, Insel, Zahlenchips, Häfen, Figuren, Sturm, Würfel und Zielmarker.
## Nur Darstellung, keine Spiellogik. 2D-Brettkoordinaten (x, y) werden zu 3D (x, Höhe, y).
##
## Platzhalter austauschen: Jede Figur und jedes Feld wird über _instance(name, ...) erzeugt.
## Figuren je Volk (road/settlement/city_<volk>.glb) bekommen den Comic-Look aus _toonify().
## Liegt eine Datei res://assets/models/<name>.glb vor, wird sie statt des Primitivs instanziert.
## Namen: tile_forest, tile_hills, tile_pasture, tile_fields, tile_mountains, tile_desert,
## tile_coast (Meer neben Land, sonst tile_sea), tile_sea, number_chip, harbor, storm, die,
## road / settlement / city, jeweils zuerst als <name>_<volk-id> (z. B. settlement_bergvolk, wird
## unverändert benutzt), sonst <name> (wird in Spielerfarbe eingefärbt), sonst Primitiv.
## Feld-Deko: deco_<landschaft> (z. B. deco_forest) wird je Landfeld dreimal am Rand aufgestellt,
## sonst Primitiv-Deko. Die Platte selbst kommt aus dem Code (Shader assets/shaders/terrain.gdshader).
## Konventionen für GLBs: 1 Einheit = Kantenlänge eines Felds, Ursprung in der Mitte der Unterseite,
## Straßen liegen entlang +X, Felder sind spitz oben (Ecken bei -30°, 30°, 90° ...), Oberseite auf TILE_H.

const Res = preload("res://scripts/core/res.gd")

const MODEL_DIR := "res://assets/models/"

const TILE_H := 0.22  # Oberkante Landfeld
const SEA_H := 0.1  # Oberkante Meerfeld
const TILE_SCALE := 0.975  # schmale Fuge zwischen den Feldern
## Würfel treiben auf dem Wasser vor der Insel.
const DICE_Y := SEA_H
## Strand unter jedem Landfeld: etwas breiter als die Platte, reicht unter die Wasseroberfläche.
const BEACH_SCALE := 1.12
const BEACH_COLOR := Color("#ecd49a")
const PIECE_SCALE := 1.85  # Gebäudegröße relativ zu den Primitiv-Maßen

const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const TOON_SHADER := preload("res://assets/shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://assets/shaders/outline.gdshader")
const TERRAIN_IDS := {
	"forest": 0, "hills": 1, "pasture": 2, "fields": 3, "mountains": 4, "desert": 5, "sea": 6,
}
const ICON_SIZE := 0.3  # Kantenlänge des Rohstoffsymbols auf dem Feld

const TERRAIN_COLORS := {
	"forest": Color("#2e6b34"),
	"hills": Color("#c4602f"),
	"pasture": Color("#93c95a"),
	"fields": Color("#e3b93e"),
	"mountains": Color("#8a8f96"),
	"desert": Color("#dcc58e"),
	"sea": Color("#2f78b8"),
}

var _game = null
var _board = null
var _camera: Camera3D
var _static: Node3D
var _pieces: Node3D
var _markers: Node3D
var _dice: Node3D
var _selected_node: Node3D = null
var _storm_node: Node3D = null

var _target_kind := ""
var _target_ids: Array = []
var _target_color := Color.WHITE
var _selected := -1
var _time := 0.0
## Kamera: Gesamtansicht (fit_camera), Zoom 1 = ganze Insel, kleiner = näher; folgt dann dem Fokus.
var _fit := {}
var _zoom := 1.0
var _focus := Vector3.INF
var _cam_pos := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _cam_ready := false
## Würfelplatz im Bild (Pixel) und Bildgröße: die Würfel bleiben dort, auch wenn die Kamera zoomt.
var _dice_px := Vector2.INF
var _view_size := Vector2(1280, 720)
## Würfel rollen gerade (Sekunden seit Beginn, -1 = ruhig).
var _rolling := -1.0
var _roll_flip := 0.0
var _mat_cache := {}
## Würfelplatz (fit_camera setzt ihn ins freie Bild); INF = Standardplatz neben dem Brett.
var _dice_anchor := Vector3.INF
var _dice_scale := 1.0
var _last_dice := [0, 0]
## Figuren auf dem Brett nach Schlüssel (Straße/Gebäude/Sturm samt Besitzer und Stufe); sync() baut nur
## hinzugekommene neu und entfernt verschwundene, statt bei jedem Refresh alles neu aufzubauen.
var _piece_nodes := {}
## Geladene Modelle (Pfad -> PackedScene oder null), geteilt von allen Brettern; siehe preload_models().
static var _scenes := {}


# --- Öffentliche Schnittstelle --------------------------------------------------

func camera() -> Camera3D:
	return _camera


## Baut alles Statische neu auf: Himmel, Licht, Meer, Insel mit Strand, Chips, Häfen, Kamera.
func build(game) -> void:
	_game = game
	_board = game.board
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_static = _layer("Static")
	_pieces = _layer("Pieces")
	_markers = _layer("Markers")
	_dice = _layer("Dice")
	_selected_node = null
	_target_kind = ""
	_target_ids = []
	_selected = -1
	_dice_anchor = Vector3.INF
	_piece_nodes = {}
	_fit = {}
	_cam_ready = false
	_focus = Vector3.INF
	_dice_px = Vector2.INF
	# Große Inseln starten näher dran (Figuren bleiben gut erkennbar); die Kamera folgt der Auswahl,
	# LB/RB zoomt bis zur ganzen Insel heraus.
	_zoom = default_zoom(_board.radius if _board != null else 2)
	_build_environment()
	_build_sea()
	for i in _board.hexes.size():
		_build_hex(i)
	for i in _board.harbors.size():
		_build_harbor(i)
	_build_camera()
	sync(game)


## Gleicht Straßen, Gebäude und Sturm mit dem Spielstand ab: nur Geändertes wird gebaut bzw. entfernt.
func sync(game) -> void:
	_game = game
	_board = game.board
	var want := {}
	for ei in game.roads:
		want["r%d_%d" % [int(ei), int(game.roads[ei])]] = ["road", int(ei), int(game.roads[ei])]
	for vi in game.buildings:
		var b: Dictionary = game.buildings[vi]
		var city := bool(b.get("city", false))
		want["b%d_%d_%s" % [int(vi), int(b.player), city]] = ["building", int(vi), int(b.player), city]
	if game.storm_hex >= 0:
		want["s%d" % game.storm_hex] = ["storm", int(game.storm_hex)]
	var changed := false
	for key in _piece_nodes.keys():
		if not want.has(key):
			var old: Node3D = _piece_nodes[key]
			if old == _storm_node:
				_storm_node = null
			_pieces.remove_child(old)
			old.queue_free()
			_piece_nodes.erase(key)
			changed = true
	for key in want:
		if _piece_nodes.has(key):
			continue
		var d: Array = want[key]
		var node: Node3D
		match d[0]:
			"road":
				node = _make_road(d[1], d[2])
			"building":
				node = _make_building(d[2], d[3])
				node.position = world_pos("vertex", d[1])
			"storm":
				node = _instance("storm", _make_storm)
				node.position = world_pos("hex", d[1])
				_storm_node = node
		_pieces.add_child(node)
		_piece_nodes[key] = node
		changed = true
	# Die Auswahl zeigt je nach Gebäude am Platz Siedlung oder Stadt als Vorschau.
	if changed and _selected >= 0:
		_build_selected()


## Zahl der Figuren-Knoten (Straßen, Gebäude, Sturm) – für Tests.
func piece_count() -> int:
	return _piece_nodes.size()


## kind: "vertex", "edge", "hex" oder "" (leeren). Zeigt dezente Marker auf allen möglichen Zielen.
func set_targets(kind: String, ids: Array, color: Color) -> void:
	_clear(_markers)
	_selected_node = null
	_selected = -1
	_target_kind = kind
	_target_ids = ids.duplicate()
	_target_color = color
	if kind == "":
		return
	var mat := _glass(color, 0.75, 0.0)
	for id in ids:
		var m := MeshInstance3D.new()
		var p := world_pos(kind, int(id))
		match kind:
			"vertex":
				var s := SphereMesh.new()
				s.radius = 0.1
				s.height = 0.2
				m.mesh = s
				m.position = p + Vector3(0, 0.08, 0)
			"edge":
				var b := BoxMesh.new()
				b.size = Vector3(0.5, 0.04, 0.12)
				m.mesh = b
				m.position = p + Vector3(0, 0.02, 0)
				m.rotation.y = _edge_yaw(int(id))
			"hex":
				m.mesh = _hex_ring_mesh(0.82, 0.07, 0.03)
				m.position = p + Vector3(0, 0.02, 0)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_markers.add_child(m)


## Hebt das gewählte Ziel deutlich hervor (pulsierend, leuchtend); -1 = keine Auswahl.
func set_selected(id: int) -> void:
	_selected = id
	_build_selected()
	if id >= 0 and _target_kind != "":
		_focus = world_pos(_target_kind, id)


# --- Kamera: Zoom und Folgen -------------------------------------------------------

const ZOOM_MIN := 0.45
const ZOOM_STEP := 0.15
## Wie schnell die Kamera ihrem Ziel folgt (je Sekunde, exponentiell).
const CAMERA_FOLLOW := 5.0


## Näher heran (d < 0) oder weiter weg (d > 0), in Grenzen: ganz weg = die ganze Insel.
func zoom_by(d: float) -> void:
	_zoom = clampf(_zoom + d, ZOOM_MIN, 1.0)


func zoom() -> float:
	return _zoom


## Anfangszoom je Inselgröße: Standard ganz, größere Inseln näher.
static func default_zoom(radius: int) -> float:
	return clampf(1.0 - 0.15 * float(radius - 2), ZOOM_MIN, 1.0)


## Punkt, dem die Kamera beim Heranzoomen folgt (z. B. ein Bauplatz); INF = Inselmitte.
func set_focus(p: Vector3) -> void:
	_focus = p


## Gesamtansicht: {position, target} der Kamera, in der die ganze Insel im freien Bereich liegt.
func overview() -> Dictionary:
	return _fit


## Wohin die Kamera gerade strebt: bei Zoom 1 die Gesamtansicht, beim Heranzoomen näher und zum Fokus hin
## verschoben (nie über den Inselrand hinaus).
func camera_goal() -> Dictionary:
	if _fit.is_empty():
		return {}
	var t := (1.0 - _zoom) / (1.0 - ZOOM_MIN)
	var center: Vector3 = _fit.target
	var goal := center
	if _focus != Vector3.INF:
		var f := Vector3(_focus.x, 0, _focus.z)
		var r := float(_board.radius) * 1.8 if _board != null else 4.0
		var off := f - center
		if off.length() > r:
			off = off.normalized() * r
		goal = center + off * t
	var dir: Vector3 = _fit.position - _fit.target
	return {"position": goal + dir * _zoom, "target": goal}


func _update_camera(delta: float) -> void:
	var goal := camera_goal()
	if goal.is_empty() or _camera == null:
		return
	if not _cam_ready:
		_cam_pos = goal.position
		_cam_target = goal.target
		_cam_ready = true
	else:
		var k := 1.0 - exp(-delta * CAMERA_FOLLOW)
		_cam_pos = _cam_pos.lerp(goal.position, k)
		_cam_target = _cam_target.lerp(goal.target, k)
	_aim_camera(_cam_pos, _cam_target)
	# Würfel mitführen: Ebene unter dem Würfelplatz im Bild, Größe nach Kameraabstand.
	if _dice != null and _dice_px != Vector2.INF and _dice_anchor != Vector3.INF:
		var a := unproject_to_plane(_dice_px, _cam_pos, _cam_target, CAMERA_FOV, _view_size, DICE_Y)
		var k := _cam_pos.distance_to(_cam_target) / maxf(0.001, (_fit.position as Vector3).distance_to(_fit.target))
		_dice.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), a - _dice_anchor * k)


func world_pos(kind: String, id: int) -> Vector3:
	if _board == null or id < 0:
		return Vector3.ZERO
	match kind:
		"vertex":
			return _v3(_board.vertices[id].pos, TILE_H)
		"edge":
			return _v3(_board.edge_mid(id), TILE_H)
		"hex":
			var h = _board.hexes[id]
			return _v3(h.pos, TILE_H if h.land else SEA_H)
	return Vector3.ZERO


func screen_pos(kind: String, id: int) -> Vector2:
	if _camera == null or not _camera.is_inside_tree():
		return Vector2.ZERO
	return _camera.unproject_position(world_pos(kind, id))


## Wählt aus ids das Ziel, das von current aus am besten in Bildschirmrichtung dir liegt.
func step_selection(kind: String, ids: Array, current: int, dir: Vector2) -> int:
	if ids.is_empty():
		return current
	var has_current := false
	for id in ids:
		if int(id) == current:
			has_current = true
			break
	if current < 0 or not has_current:
		var vp := get_viewport()
		var center := vp.get_visible_rect().size * 0.5 if vp != null else Vector2(640, 360)
		var best := int(ids[0])
		var best_d := INF
		for id in ids:
			var d := screen_pos(kind, int(id)).distance_to(center)
			if d < best_d:
				best_d = d
				best = int(id)
		return best
	if dir.length() < 0.01:
		return current
	var from := screen_pos(kind, current)
	var max_angle := deg_to_rad(70.0)
	var best_id := current
	var best_score := INF
	for id in ids:
		if int(id) == current:
			continue
		var v := screen_pos(kind, int(id)) - from
		var dist := v.length()
		if dist < 1.0:
			continue
		var ang := absf(v.angle_to(dir))
		if ang > max_angle:
			continue
		var score := dist * (1.0 + 2.0 * ang)
		if score < best_score:
			best_score = score
			best_id = int(id)
	return best_id


## Zeigt zwei Würfel, die vor der Insel auf dem Wasser treiben; (0, 0) blendet sie aus.
func set_dice(d1: int, d2: int) -> void:
	_last_dice = [d1, d2]
	_rolling = -1.0
	_place_dice(d1, d2, false)


## Würfel kullern übers Wasser (Augen wechseln, Würfel drehen und hüpfen), bis set_dice das Ergebnis zeigt.
func roll_dice() -> void:
	_rolling = 0.0
	_roll_flip = 0.0
	_place_dice(randi_range(1, 6), randi_range(1, 6), true)


func dice_rolling() -> bool:
	return _rolling >= 0.0


func _place_dice(d1: int, d2: int, tumbling: bool) -> void:
	if _dice == null:
		return
	if _dice_anchor == Vector3.INF:
		_dice_anchor = Vector3(4.0 * _scale(), DICE_Y, 3.2 * _scale())
	_clear(_dice)
	if d1 <= 0 and d2 <= 0:
		return
	var vals := [d1, d2]
	for k in 2:
		var die := _instance("die_%d" % clampi(vals[k], 1, 6), _make_die.bind(clampi(vals[k], 1, 6)))
		die.position = _dice_anchor + Vector3(k * 0.85, 0, -k * 0.35) * _dice_scale
		die.rotation.y = deg_to_rad(12.0 - k * 27.0)
		if tumbling:
			die.position.y += absf(sin(_rolling * 14.0 + k)) * 0.35 * _dice_scale
			# Nur kippeln und drehen, damit die Augen oben sichtbar bleiben.
			die.rotation = Vector3(randf_range(-0.45, 0.45), randf() * TAU, randf_range(-0.45, 0.45))
		die.scale = Vector3.ONE * _dice_scale
		_dice.add_child(die)


# --- Aufbau ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_update_camera(delta)
	if _rolling >= 0.0:
		_rolling += delta
		_roll_flip -= delta
		if _roll_flip <= 0.0:
			_roll_flip = 0.07
			_place_dice(randi_range(1, 6), randi_range(1, 6), true)
	if _selected_node != null and is_instance_valid(_selected_node):
		var s := 1.0 + 0.1 * sin(_time * 5.0)
		_selected_node.scale = Vector3(s, s, s)
		var e := 0.15 + 0.6 * (0.5 + 0.5 * sin(_time * 5.0))
		for m in _selected_node.find_children("*", "MeshInstance3D", true, false):
			var mat = m.material_override
			if mat is StandardMaterial3D:
				mat.emission_energy_multiplier = e
	if _storm_node != null and is_instance_valid(_storm_node):
		var c := _storm_node.get_node_or_null("Cloud")
		if c != null:
			c.position.y = 1.0 + 0.05 * sin(_time * 1.6)
			c.rotation.y = _time * 0.2


func _layer(n: String) -> Node3D:
	var l := Node3D.new()
	l.name = n
	add_child(l)
	return l


func _clear(n: Node) -> void:
	if n == null:
		return
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _build_environment() -> void:
	var env := Environment.new()
	# Comic-Himmel: kräftiges Blau oben, helles Türkis am Horizont; das Meer reicht bis dorthin.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3f8fd6")
	sky_mat.sky_horizon_color = Color("#bfe6f2")
	sky_mat.ground_horizon_color = Color("#7fc0d8")
	sky_mat.ground_bottom_color = Color("#2f78b8")
	sky_mat.sun_angle_max = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Leichter Dunst macht den Horizont weich (nicht den Himmel).
	env.fog_enabled = true
	env.fog_light_color = Color("#bfe6f2")
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffe2c0")
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	_static.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-55, -35, 0)
	_static.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color("#c9dcff")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-35, 150, 0)
	_static.add_child(fill)


## Meer bis zum Horizont, im selben Wellen-Material wie früher die Meerfelder (die entfallen).
func _build_sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	sea.mesh = pm
	sea.position = Vector3(0, SEA_H - 0.01, 0)
	sea.material_override = _terrain_mat("sea", TERRAIN_COLORS["sea"])
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_static.add_child(sea)


func _build_hex(i: int) -> void:
	var h = _board.hexes[i]
	# Meerfelder zeichnet das durchgehende Meer (_build_sea); Häfen stehen trotzdem auf ihnen.
	if not h.land:
		return
	var terrain: String = h.terrain
	var node := _instance("tile_" + terrain, _make_tile.bind(terrain))
	node.name = "Hex%d" % i
	node.position = _v3(h.pos, 0.0)
	_static.add_child(node)
	# Sandstrand unter der Platte: so ragt die Insel aus dem Wasser.
	var beach := MeshInstance3D.new()
	beach.name = "Beach%d" % i
	beach.mesh = _beach_mesh()
	beach.material_override = _matte(BEACH_COLOR, 0.95)
	beach.position = node.position
	_static.add_child(beach)
	if h.land and int(h.number) > 0:
		_build_chip(i)


## Strandsockel eines Landfelds (einmal je Brett gebaut und geteilt).
func _beach_mesh() -> Mesh:
	if not _mat_cache.has("beach_mesh"):
		_mat_cache["beach_mesh"] = _hex_prism_mesh(BEACH_SCALE, SEA_H - 0.25, TILE_H - 0.06)
	return _mat_cache["beach_mesh"]


func _touches_land(i: int) -> bool:
	for n in _board.neighbors_of_hex(i):
		if _board.hexes[n].land:
			return true
	return false


func _make_tile(terrain: String) -> Node3D:
	var root := Node3D.new()
	var col: Color = TERRAIN_COLORS.get(terrain, Color.MAGENTA)
	var top := SEA_H if terrain == "sea" else TILE_H
	var m := MeshInstance3D.new()
	m.mesh = _hex_prism_mesh(TILE_SCALE, 0.0, top)
	m.material_override = _terrain_mat(terrain, col)
	root.add_child(m)
	if terrain == "sea":
		return root
	_add_res_icon(root, terrain, top)
	var deco := _load_model("deco_" + terrain)
	if deco != null:
		var n := 2 if terrain == "desert" else 3
		for k in n:
			var d: Node3D = deco if k == 0 else _load_model("deco_" + terrain)
			var a := deg_to_rad(120.0 * k)
			d.position = _v3(Vector2(0.55, 0).rotated(a), top)
			d.rotation.y = a * 1.7 + 0.4  # gleiche Requisiten nicht alle gleich ausgerichtet
			root.add_child(d)
		return root
	# Kleine Deko in Feldmitte-Nähe, damit Landschaften auch ohne Farbe erkennbar sind.
	var spots: Array[Vector2] = []
	for a in [0.0, 120.0, 240.0]:
		spots.append(Vector2(0.55, 0).rotated(deg_to_rad(a)))
	match terrain:
		"forest":
			for p in spots:
				_deco_tree(root, p, top)
		"mountains":
			for p in spots:
				_deco(root, _cone(0.17, 0.32, 5), Color("#6d7178"), p, top + 0.16)
				_deco(root, _cone(0.062, 0.12, 5), Color("#f2f2f2"), p, top + 0.265)
		"hills":
			for p in spots:
				var s := SphereMesh.new()
				s.radius = 0.15
				s.height = 0.2
				s.is_hemisphere = true
				s.radial_segments = 8
				s.rings = 3
				_deco(root, s, Color("#a44c22"), p, top)
		"pasture":
			for p in spots:
				var b := BoxMesh.new()
				b.size = Vector3(0.14, 0.08, 0.09)
				_deco(root, b, Color("#f4f1e8"), p, top + 0.04)
				var hd := BoxMesh.new()
				hd.size = Vector3(0.05, 0.05, 0.05)
				_deco(root, hd, Color("#3a3a3a"), p + Vector2(0.08, 0), top + 0.07)
		"fields":
			for p in spots:
				var b := BoxMesh.new()
				b.size = Vector3(0.28, 0.05, 0.06)
				for k in 3:
					_deco(root, b, Color("#c99a22"), p + Vector2(0, (k - 1) * 0.09), top + 0.025)
		"desert":
			for p in [spots[0], spots[2]]:
				var c := CylinderMesh.new()
				c.top_radius = 0.035
				c.bottom_radius = 0.04
				c.height = 0.2
				c.radial_segments = 6
				_deco(root, c, Color("#5d8a3a"), p, top + 0.1)
	return root


## Material der Feldplatte: prozedurale Oberfläche je Landschaft (einmal je Landschaft gebaut).
func _terrain_mat(terrain: String, col: Color) -> ShaderMaterial:
	var key := "terrain_" + terrain
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = TERRAIN_SHADER
	m.set_shader_parameter("terrain", TERRAIN_IDS.get(terrain, 0))
	m.set_shader_parameter("base_color", col)
	_mat_cache[key] = m
	return m


## Rohstoffsymbol flach auf dem Feld, in der freien Lücke vorne rechts zwischen den Deko-Plätzen.
func _add_res_icon(root: Node3D, terrain: String, top: float) -> void:
	if not Res.TERRAIN_RES.has(terrain):
		return
	var s := Sprite3D.new()
	s.name = "ResIcon"
	s.texture = Res.icon(Res.TERRAIN_RES[terrain])
	s.pixel_size = ICON_SIZE / float(s.texture.get_width())
	s.rotation_degrees.x = -90
	s.position = _v3(Vector2(0.6, 0).rotated(deg_to_rad(60)), top + 0.004)
	s.shaded = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	root.add_child(s)


func _deco_tree(root: Node3D, p: Vector2, top: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.025
	trunk.bottom_radius = 0.03
	trunk.height = 0.08
	trunk.radial_segments = 5
	_deco(root, trunk, Color("#5a3a1e"), p, top + 0.04)
	_deco(root, _cone(0.12, 0.26, 6), Color("#1f4d25"), p, top + 0.19)


func _deco(root: Node3D, mesh: Mesh, col: Color, p: Vector2, y: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _matte(col)
	m.position = Vector3(p.x, y, p.y)
	root.add_child(m)


func _cone(r: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c  # um die Mitte zentriert


## Zahlenchip: Radius und Neigung zur Kamera (Grad).
const CHIP_R := 0.3
const CHIP_TILT := 35.0


func _build_chip(i: int) -> void:
	var h = _board.hexes[i]
	var num := int(h.number)
	var hot := num == 6 or num == 8
	var chip := _instance("number_chip", _make_chip)
	# Schräg aufgestellt, zur Kamera geneigt: so bleibt die Zahl auch aus dem flachen Blick lesbar.
	chip.position = _v3(h.pos, TILE_H + CHIP_R * sin(deg_to_rad(CHIP_TILT)) + 0.02)
	chip.rotation_degrees.x = CHIP_TILT
	chip.name = "Chip%d" % i
	_static.add_child(chip)
	var lbl := Label3D.new()
	lbl.text = str(num)
	lbl.font_size = 72
	lbl.pixel_size = 0.004
	lbl.outline_size = 0
	lbl.modulate = Color("#b3261e") if hot else Color("#2b2118")
	lbl.rotation_degrees.x = -90
	lbl.position = Vector3(0, 0.052, -0.03)
	lbl.double_sided = false
	chip.add_child(lbl)
	var pips := Label3D.new()
	pips.text = "•".repeat(6 - absi(7 - num))
	pips.font_size = 64
	pips.pixel_size = 0.004
	pips.outline_size = 0
	pips.modulate = lbl.modulate
	pips.rotation_degrees.x = -90
	pips.position = Vector3(0, 0.052, 0.15)
	chip.add_child(pips)


func _make_chip() -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = CHIP_R
	c.bottom_radius = CHIP_R
	c.height = 0.05
	c.radial_segments = 24
	m.mesh = c
	m.position.y = 0.025
	m.material_override = _matte(Color("#f3e7c9"))
	root.add_child(m)
	return root


func _build_harbor(i: int) -> void:
	var hb = _board.harbors[i]
	var e = _board.edges[hb.edge]
	var a: Vector2 = _board.vertices[e.a].pos
	var b: Vector2 = _board.vertices[e.b].pos
	var mid := (a + b) * 0.5
	var sea_c: Vector2 = _board.hexes[hb.sea_hex].pos if hb.sea_hex >= 0 else mid * 1.2
	var out := (sea_c - mid).normalized()
	var root := _instance("harbor", _make_harbor)
	root.name = "Harbor%d" % i
	root.position = _v3(mid, SEA_H)
	root.rotation.y = atan2(-out.y, out.x)  # lokales +X zeigt aufs Meer
	_static.add_child(root)
	# Stege von den beiden Hafenecken zum Anleger.
	var pier_base := mid + out * 0.3
	for v in [a, b]:
		var p0: Vector2 = v + (mid - v) * 0.25
		var d := pier_base - p0
		var plank := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(d.length(), 0.03, 0.06)
		plank.mesh = bm
		plank.material_override = _matte(Color("#8b5e34"))
		plank.position = _v3((p0 + pier_base) * 0.5, SEA_H + 0.07)
		plank.rotation.y = atan2(-d.y, d.x)
		_static.add_child(plank)
	var res: int = int(hb.resource)
	var lbl := Label3D.new()
	lbl.text = "%d:1" % int(hb.rate) if res < 0 else "%d:1 %s" % [int(hb.rate), Res.NAMES[res]]
	# Kleines Schild am Steg (Tinte auf Pergament-Umriss), wird von Feldern davor verdeckt.
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 40
	lbl.pixel_size = 0.0026
	lbl.outline_size = 16
	lbl.outline_modulate = Color("#f1e4c6")
	lbl.modulate = Color("#1b120b")
	lbl.position = _v3(mid + out * 0.62, SEA_H + 0.48)
	_static.add_child(lbl)
	# Fähnchen in Rohstofffarbe (weiß = beliebiger Rohstoff).
	var flag_pos := _v3(mid + out * 0.62, SEA_H)
	var pole := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 0.015
	pc.bottom_radius = 0.015
	pc.height = 0.4
	pc.radial_segments = 6
	pole.mesh = pc
	pole.position = flag_pos + Vector3(0, 0.2, 0)
	pole.material_override = _matte(Color("#4a2f18"))
	_static.add_child(pole)
	var flag := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(0.2, 0.13, 0.02)
	flag.mesh = fb
	flag.position = flag_pos + Vector3(0.1, 0.33, 0)
	flag.material_override = _matte(Color("#f4f1e8") if res < 0 else Res.COLORS[res])
	_static.add_child(flag)


func _make_harbor() -> Node3D:
	var root := Node3D.new()
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.05, 0.26)
	deck.mesh = bm
	deck.position = Vector3(0.48, 0.08, 0)
	deck.material_override = _matte(Color("#a0703f"))
	root.add_child(deck)
	for px in [0.3, 0.66]:
		for pz in [-0.11, 0.11]:
			var post := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.025
			c.bottom_radius = 0.025
			c.height = 0.2
			c.radial_segments = 6
			post.mesh = c
			post.position = Vector3(px, 0.05, pz)
			post.material_override = _matte(Color("#5a3a1e"))
			root.add_child(post)
	return root


## Größe des Bretts relativ zum Standardbrett (Radius 2 + Meerring = 3 Felder vom Mittelpunkt).
func _scale() -> float:
	if _board == null or _board.radius <= 0:
		return 1.0
	return (_board.radius + 1) / 3.0


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = CAMERA_FOV
	# Der Blickwinkel bleibt gleich, der Abstand wächst mit dem Brett, damit es immer ganz zu sehen ist.
	_aim_camera(CAMERA_DIR * _scale(), Vector3(0, 0, 0.7 * _scale()))
	_static.add_child(_camera)
	_camera.current = true
	fit_camera()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(fit_camera):
		vp.size_changed.connect(fit_camera)


# --- Bildausschnitt -------------------------------------------------------------

## Kamera an pos mit Blick auf target (auch außerhalb des Szenenbaums, anders als look_at).
func _aim_camera(pos: Vector3, target: Vector3) -> void:
	_camera.transform = Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)


const CAMERA_FOV := 40.0
## Blickrichtung (Kamera relativ zum Zielpunkt); nur die Richtung zählt, der Abstand wird angepasst.
const CAMERA_DIR := Vector3(0, 4.9, 10.0)

## Ränder (links, oben, rechts, unten) in Pixeln des sichtbaren Bereichs, die die Oberfläche belegt.
## Leer = ganzes Bild. Die Kamera rückt das Brett (alle Felder samt Meer und Häfen) in den Rest.
var fit_margins: Array = []


## Setzt die Kamera so, dass alle Felder in den freien Bereich passen (siehe fit_margins).
func fit_camera() -> void:
	if _camera == null or _board == null or fit_margins.size() != 4:
		return
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var rect := Rect2(fit_margins[0], fit_margins[1],
		size.x - fit_margins[0] - fit_margins[2], size.y - fit_margins[1] - fit_margins[3])
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var fit := fit_view(board_points(), CAMERA_DIR, CAMERA_FOV, size, rect)
	_fit = fit
	# Die Kamera gleitet in _process hin; vor dem ersten Bild sitzt sie sofort richtig.
	if not _cam_ready:
		_update_camera(0.0)
	# Würfel: unten rechts im freien Bereich auf dem Wasser vor der Insel, gleich groß wirkend auf jeder
	# Brettgröße.
	var dice_px := Vector2(rect.end.x - 100.0, rect.end.y - 30.0)
	_dice_px = dice_px
	_view_size = size
	_dice_anchor = unproject_to_plane(dice_px, fit.position, fit.target, CAMERA_FOV, size, DICE_Y)
	_dice_scale = 0.45 * fit.position.distance_to(fit.target) / CAMERA_DIR.length()
	if _game != null:
		set_dice(_last_dice[0], _last_dice[1])


## Punkt auf der waagrechten Ebene y = plane_y, der im Bild bei px (Pixel) liegt (Umkehrung von project).
static func unproject_to_plane(px: Vector2, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2, plane_y: float) -> Vector3:
	var t := tan(deg_to_rad(fov_deg) * 0.5)
	var nx := px.x / view.x * 2.0 - 1.0
	var ny := 1.0 - px.y / view.y * 2.0
	var dir := Basis.looking_at(target - pos, Vector3.UP) * Vector3(nx * t * view.x / view.y, ny * t, -1.0)
	if absf(dir.y) < 0.0001:
		return Vector3(pos.x, plane_y, pos.z)
	return pos + dir * ((plane_y - pos.y) / dir.y)


## Punkte, die ins Bild müssen: Ecken aller Landfelder und die Anleger der Häfen (samt Schild).
func board_points() -> PackedVector3Array:
	var pts := PackedVector3Array()
	for h in _board.hexes:
		if not h.land:
			continue
		for k in 6:
			var a := deg_to_rad(60.0 * k - 30.0)
			pts.append(_v3(h.pos + Vector2(cos(a), sin(a)), TILE_H))
	for hb in _board.harbors:
		var e = _board.edges[hb.edge]
		var mid: Vector2 = (_board.vertices[e.a].pos + _board.vertices[e.b].pos) * 0.5
		var sea_c: Vector2 = _board.hexes[hb.sea_hex].pos if hb.sea_hex >= 0 else mid * 1.2
		var p := mid + (sea_c - mid).normalized() * 0.75
		pts.append(_v3(p, SEA_H))
		pts.append(_v3(p, SEA_H + 0.6))
	return pts


## Bildpunkt (Pixel) eines 3D-Punkts für eine Kamera bei pos mit Blick auf target (wie Camera3D,
## Höhe hält das Sichtfeld fov_deg).
static func project(p: Vector3, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2) -> Vector2:
	var local := Basis.looking_at(target - pos, Vector3.UP).inverse() * (p - pos)
	var f := 1.0 / tan(deg_to_rad(fov_deg) * 0.5)
	var depth := maxf(-local.z, 0.001)
	var nx := local.x / depth * f / (view.x / view.y)
	var ny := local.y / depth * f
	return Vector2((nx + 1.0) * 0.5 * view.x, (1.0 - ny) * 0.5 * view.y)


## Pixel-Rechteck, das die projizierten Punkte einnehmen.
static func projected_bounds(points: PackedVector3Array, pos: Vector3, target: Vector3, fov_deg: float, view: Vector2) -> Rect2:
	var r := Rect2(project(points[0], pos, target, fov_deg, view), Vector2.ZERO)
	for p in points:
		r = r.expand(project(p, pos, target, fov_deg, view))
	return r


## Kamera (Blickrichtung dir bleibt) so verschieben und annähern, dass die Punkte das Rechteck rect
## möglichst ausfüllen, ohne herauszuragen. Liefert {position, target}.
static func fit_view(points: PackedVector3Array, dir: Vector3, fov_deg: float, view: Vector2, rect: Rect2) -> Dictionary:
	var d := dir.normalized()
	var target := Vector3.ZERO
	for p in points:
		target += Vector3(p.x, 0, p.z)
	target /= maxf(1.0, float(points.size()))
	var dist := dir.length()
	var sin_elev := maxf(d.y, 0.1)
	for i in 60:
		var b := projected_bounds(points, target + d * dist, target, fov_deg, view)
		dist *= maxf(b.size.x / rect.size.x, b.size.y / rect.size.y)
		b = projected_bounds(points, target + d * dist, target, fov_deg, view)
		var off := rect.get_center() - b.get_center()
		var world_per_px := 2.0 * dist * tan(deg_to_rad(fov_deg) * 0.5) / view.y
		target.x -= off.x * world_per_px
		target.z -= off.y * world_per_px / sin_elev
	# Nie über den Rand hinaus: in kleinen Schritten zurückweichen und neu mitteln, bis alles drin ist.
	for i in 40:
		var b := projected_bounds(points, target + d * dist, target, fov_deg, view)
		if rect.encloses(b):
			break
		dist *= 1.005
		b = projected_bounds(points, target + d * dist, target, fov_deg, view)
		var off := rect.get_center() - b.get_center()
		var world_per_px := 2.0 * dist * tan(deg_to_rad(fov_deg) * 0.5) / view.y
		target.x -= off.x * world_per_px
		target.z -= off.y * world_per_px / sin_elev
	return {"position": target + d * dist, "target": target}


# --- Figuren --------------------------------------------------------------------

func _player(p: int):
	return _game.players[p] if _game != null and p >= 0 and p < _game.players.size() else null


func _player_color(p: int) -> Color:
	var pl = _player(p)
	return pl.color() if pl != null else Color.WHITE


## Lädt <base>_<volk> (unverändert), sonst <base> (eingefärbt), sonst das Primitiv.
func _piece(base: String, p: int, fallback: Callable) -> Node3D:
	var pl = _player(p)
	if pl != null and pl.people_id != "":
		var own := _load_model(base + "_" + pl.people_id)
		if own != null:
			_toonify(own)
			return own
	var generic := _load_model(base)
	if generic != null:
		_tint(generic, _player_color(p))
		return generic
	return fallback.call()


func _make_road(ei: int, p: int) -> Node3D:
	var node := _piece("road", p, func():
		var r := Node3D.new()
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.62, 0.11, 0.15)
		m.mesh = b
		m.position.y = 0.055
		m.material_override = _matte(_player_color(p))
		r.add_child(m)
		return r)
	node.position = world_pos("edge", ei)
	node.rotation.y = _edge_yaw(ei)
	return node


func _make_building(p: int, city: bool) -> Node3D:
	var col := _player_color(p)
	var node := _piece("city" if city else "settlement", p, func():
		return _make_city_mesh(col) if city else _make_settlement_mesh(col))
	var pl = _player(p)
	var symbol: String = str(pl.people.get("symbol", "")) if pl != null else ""
	var sym := _make_symbol(symbol, col)
	if sym != null:
		sym.position = Vector3(-0.08, 0.58, 0) if city else Vector3(0, 0.35, 0)
		var top := _model_top(node)
		if node.has_meta("toon") and top > 0.0:
			sym.position = Vector3(0, top + 0.06, 0)
		node.add_child(sym)
	node.scale = Vector3.ONE * PIECE_SCALE
	return node


func _make_settlement_mesh(col: Color) -> Node3D:
	var root := Node3D.new()
	var mat := _matte(col)
	_box(root, Vector3(0.22, 0.15, 0.2), Vector3(0, 0.075, 0), mat)
	_roof(root, Vector3(0.27, 0.13, 0.22), Vector3(0, 0.15 + 0.065, 0), mat)
	return root


func _make_city_mesh(col: Color) -> Node3D:
	var root := Node3D.new()
	var mat := _matte(col)
	_box(root, Vector3(0.42, 0.16, 0.24), Vector3(0.04, 0.08, 0), mat)
	_roof(root, Vector3(0.2, 0.1, 0.25), Vector3(0.14, 0.16 + 0.05, 0), mat)
	_box(root, Vector3(0.18, 0.36, 0.22), Vector3(-0.08, 0.18, 0), mat)
	_roof(root, Vector3(0.22, 0.14, 0.24), Vector3(-0.08, 0.36 + 0.07, 0), mat)
	return root


func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	root.add_child(m)
	return m


func _roof(root: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	m.mesh = pm
	m.position = pos
	m.material_override = mat
	root.add_child(m)


## Volkssymbol als kleine Spitze auf dem Gebäude, in Kontrastfarbe.
func _make_symbol(symbol: String, col: Color) -> Node3D:
	var lum := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var mat := _matte(Color("#2a211b") if lum > 0.6 else Color("#f6efe2"))
	var m := MeshInstance3D.new()
	m.material_override = mat
	match symbol:
		"circle":
			var s := SphereMesh.new()
			s.radius = 0.065
			s.height = 0.13
			s.radial_segments = 12
			s.rings = 6
			m.mesh = s
		"triangle":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 0.08
			c.height = 0.15
			c.radial_segments = 3
			m.mesh = c
		"diamond":
			var o := SphereMesh.new()  # 4 Segmente, 2 Ringe = Oktaeder
			o.radius = 0.08
			o.height = 0.2
			o.radial_segments = 4
			o.rings = 2
			m.mesh = o
		"square":
			var b := BoxMesh.new()
			b.size = Vector3(0.12, 0.12, 0.12)
			m.mesh = b
		_:
			return null
	return m


func _make_storm() -> Node3D:
	var root := Node3D.new()
	var cloud := Node3D.new()
	cloud.name = "Cloud"
	cloud.position.y = 1.0
	cloud.scale = Vector3.ONE * 1.35
	root.add_child(cloud)
	var mat := _matte(Color("#3b3f4a"))
	var parts := [[Vector3(0, 0, 0), 0.28], [Vector3(0.25, -0.05, 0.05), 0.2], [Vector3(-0.25, -0.04, -0.03), 0.22],
		[Vector3(0.08, 0.1, -0.15), 0.2], [Vector3(-0.1, -0.06, 0.18), 0.18]]
	for part in parts:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = part[1]
		s.height = part[1] * 1.6
		s.radial_segments = 10
		s.rings = 5
		m.mesh = s
		m.position = part[0]
		m.material_override = mat
		cloud.add_child(m)
	# Blitz
	var bolt := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.12, 0.4, 0.04)
	bolt.mesh = pm
	bolt.rotation_degrees = Vector3(0, 0, 180 + 15)
	bolt.position = Vector3(0.05, -0.38, 0.1)
	var bm := _matte(Color("#ffd84a"))
	bm.emission_enabled = true
	bm.emission = Color("#ffd84a")
	bm.emission_energy_multiplier = 0.6
	bolt.material_override = bm
	cloud.add_child(bolt)
	return root


func _make_die(value: int) -> Node3D:
	var size := 0.5
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(size, size, size)
	body.mesh = b
	body.position.y = size * 0.5
	body.material_override = _matte(Color("#f7f3ea"), 0.5)
	root.add_child(body)
	var layouts := {
		1: [Vector2(0, 0)],
		2: [Vector2(-1, -1), Vector2(1, 1)],
		3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
	}
	var pip_mat := _matte(Color("#b3261e") if value == 1 else Color("#1e1a17"))
	for p in layouts[value]:
		var pip := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.045 if value != 1 else 0.07
		c.bottom_radius = c.top_radius
		c.height = 0.01
		c.radial_segments = 12
		pip.mesh = c
		pip.position = Vector3(p.x * size * 0.27, size + 0.003, p.y * size * 0.27)
		pip.material_override = pip_mat
		root.add_child(pip)
	return root


func _build_selected() -> void:
	if _selected_node != null and is_instance_valid(_selected_node):
		_selected_node.get_parent().remove_child(_selected_node)
		_selected_node.queue_free()
	_selected_node = null
	if _selected < 0 or _target_kind == "" or _board == null:
		return
	var col := _target_color
	var glow := _bright(col)
	var dark := _outline_mat()
	var node := Node3D.new()
	node.name = "Selected"
	node.position = world_pos(_target_kind, _selected)
	match _target_kind:
		"vertex":
			_add_mesh(node, _ring_mesh(0.36, 0.16), dark, 0.015)
			_add_mesh(node, _ring_mesh(0.33, 0.1), glow, 0.03)
			var has_building: bool = _game != null and _game.buildings.has(_selected)
			var ghost := _make_city_mesh(col) if has_building else _make_settlement_mesh(col)
			ghost.position.y = 0.01
			ghost.scale = Vector3.ONE * PIECE_SCALE
			_ghostify(ghost, col)
			node.add_child(ghost)
		"edge":
			node.rotation.y = _edge_yaw(_selected)
			var bd := BoxMesh.new()
			bd.size = Vector3(0.8, 0.03, 0.3)
			_add_mesh(node, bd, dark, 0.015)
			var bm := BoxMesh.new()
			bm.size = Vector3(0.74, 0.04, 0.22)
			_add_mesh(node, bm, glow, 0.025)
			var ghost := Node3D.new()
			_box(ghost, Vector3(0.62, 0.11, 0.15), Vector3(0, 0.08, 0), null)
			_ghostify(ghost, col)
			node.add_child(ghost)
		"hex":
			_add_mesh(node, _hex_ring_mesh(0.97, 0.24, 0.05), dark, 0.0)
			_add_mesh(node, _hex_ring_mesh(0.93, 0.16, 0.07), glow, 0.0)
	# Schwebender Pfeil mit dunklem Rand über jeder Auswahl.
	var arrow := _add_mesh(node, _cone(0.17, 0.36, 8), glow, 1.05 if _target_kind == "vertex" else 0.8)
	arrow.rotation_degrees.x = 180
	var hull := _add_mesh(arrow, arrow.mesh, _outline_mat(true), 0.0)
	hull.scale = Vector3.ONE * 1.18
	for m in node.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_markers.add_child(node)
	_selected_node = node


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position.y = y
	parent.add_child(m)
	return m


## Deckende, leicht leuchtende Auswahlfarbe (Leuchtstärke wird in _process animiert).
func _bright(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.3
	return m


## Dunkler Rand; hull = invertierte Hülle (nur Rückseiten) als Umriss.
func _outline_mat(hull := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.07, 0.05)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if hull:
		m.cull_mode = BaseMaterial3D.CULL_FRONT
	return m


func _ghostify(n: Node3D, col: Color) -> void:
	var mat := _glass(col, 0.6, 0.3)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mat


# --- Hilfen ---------------------------------------------------------------------

func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Drehung um Y, die lokales +X entlang der Kante legt.
func _edge_yaw(ei: int) -> float:
	var e = _board.edges[ei]
	var d: Vector2 = _board.vertices[e.b].pos - _board.vertices[e.a].pos
	return atan2(-d.y, d.x)


func _load_model(n: String) -> Node3D:
	var scene: PackedScene = model_scene(n)
	return scene.instantiate() if scene != null else null


## Modell <n> aus assets/models, einmal geladen und von allen Brettern geteilt (null, wenn es fehlt).
## Läuft für den Pfad ein Hintergrund-Laden (preload_models), wird dessen Ergebnis abgeholt (wartet bei Bedarf).
static func model_scene(n: String) -> PackedScene:
	var path := MODEL_DIR + n + ".glb"
	if not _scenes.has(path):
		var scene = null
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			scene = ResourceLoader.load_threaded_get(path)  # wartet, falls noch nicht fertig
		elif ResourceLoader.exists(path):
			scene = load(path)
		_scenes[path] = scene if scene is PackedScene else null
	return _scenes[path]


## Startet das Laden aller Modelle im Hintergrund (beim Programmstart), damit der Aufbau des Bretts zu
## Spielbeginn nicht auf die Dateien wartet. Gibt die Zahl der angestoßenen Modelle zurück.
static func preload_models() -> int:
	var n := 0
	for f in ResourceLoader.list_directory(MODEL_DIR):
		if f.ends_with(".glb") and not _scenes.has(MODEL_DIR + f):
			if ResourceLoader.load_threaded_request(MODEL_DIR + f) == OK:
				n += 1
	return n


func _instance(n: String, fallback: Callable) -> Node3D:
	var node := _load_model(n)
	if node == null and fallback.is_valid():
		node = fallback.call()
	return node


## Comic-Look für Figuren-Modelle: Toon-Licht in Stufen plus dunkle Kontur (docs/stil.md).
func _toonify(n: Node3D) -> void:
	n.set_meta("toon", true)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i)
			var key := "toon_%d" % (src.get_instance_id() if src != null else 0)
			if not _mat_cache.has(key):
				var t := ShaderMaterial.new()
				t.shader = TOON_SHADER
				if src is BaseMaterial3D:
					t.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color)
					t.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
				var o := ShaderMaterial.new()
				o.shader = OUTLINE_SHADER
				t.next_pass = o
				_mat_cache[key] = t
			m.set_surface_override_material(i, _mat_cache[key])


## Höchster Punkt aller Meshes im lokalen Raum von n (ohne n.scale), 0 ohne Meshes.
func _model_top(n: Node3D) -> float:
	var top := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf: Transform3D = Transform3D.IDENTITY
		var p: Node = m
		while p != n and p != null:
			xf = (p as Node3D).transform * xf if p is Node3D else xf
			p = p.get_parent()
		top = maxf(top, (xf * m.get_aabb()).end.y)
	return top


func _tint(n: Node, col: Color) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _matte(col)


func _matte(col: Color, rough := 0.85) -> StandardMaterial3D:
	var key := "m%s_%.2f" % [col.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.25
	_mat_cache[key] = m
	return m


## Eigenes Material (nicht gecacht), weil die Auswahl die Leuchtstärke animiert.
func _glass(col: Color, alpha: float, emission: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = emission
	return m


## Sechseckiges Prisma, spitz oben wie hex_board.corner(): Ecke i bei 60°·i − 30°.
func _hex_prism_mesh(radius: float, y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Array[Vector2] = []
	for i in 6:
		var a := deg_to_rad(60.0 * i - 30.0)
		c.append(Vector2(cos(a), sin(a)) * radius)
	for i in 6:
		var p := c[i]
		var q := c[(i + 1) % 6]
		_tri(st, Vector3(0, y1, 0), Vector3(p.x, y1, p.y), Vector3(q.x, y1, q.y), Vector3.UP)
		_tri(st, Vector3(0, y0, 0), Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3.DOWN)
		var mid := (p + q) * 0.5
		var n := Vector3(mid.x, 0, mid.y).normalized()
		var a0 := Vector3(p.x, y0, p.y)
		var a1 := Vector3(p.x, y1, p.y)
		var b0 := Vector3(q.x, y0, q.y)
		var b1 := Vector3(q.x, y1, q.y)
		_tri(st, a0, a1, b1, n)
		_tri(st, a0, b1, b0, n)
	return st.commit()


## Flacher Sechseck-Rahmen (spitz oben) mit Außenradius r, Breite w, Höhe h.
func _hex_ring_mesh(r: float, w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a0 := deg_to_rad(60.0 * i - 30.0)
		var a1 := deg_to_rad(60.0 * (i + 1) - 30.0)
		var o0 := Vector3(cos(a0) * r, h, sin(a0) * r)
		var o1 := Vector3(cos(a1) * r, h, sin(a1) * r)
		var i0 := Vector3(cos(a0) * (r - w), h, sin(a0) * (r - w))
		var i1 := Vector3(cos(a1) * (r - w), h, sin(a1) * (r - w))
		_tri(st, o0, o1, i1, Vector3.UP)
		_tri(st, o0, i1, i0, Vector3.UP)
	return st.commit()


func _ring_mesh(r: float, w: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - w
	t.outer_radius = r
	t.rings = 24
	t.ring_segments = 6
	return t


## Dreieck mit Godots Wicklung (im Uhrzeigersinn von vorn gesehen) zur Normalen n.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)
