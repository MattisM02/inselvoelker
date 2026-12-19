extends Node
## Fotostudio für die Aktionsleisten beider Spiele (scripts/ui/picture_tile.gd): baut für jede Kachel eine kleine Insel mit der echten
## Brett-Ansicht (Meer, Strand, Landschaft, Licht) und den echten Figuren und speichert je Volk die Bilder.
## Nach Änderungen an a_models.gd oder an den Figuren neu ausführen (braucht ein Fenster, nicht --headless):
##   godot --path . res://tools/baubilder.tscn --audio-driver Dummy -- [--out=assets/baubilder] [--people=bergvolk] [--only=prod_0_1,ship]
## Danach einmal --import. Die Bilder werden als WebP gespeichert, keine Higgsfield-Credits.

const BoardView = preload("res://scripts/view/board_view.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const AMerchant = preload("res://scripts/archipel/a_merchant.gd")
const Bar = preload("res://scripts/archipel/a_action_bar.gd")

const TERRAINS: Array = ["forest", "hills", "pasture", "fields", "mountains"]
## Bildgröße der Kacheln (vierfach, scharf bis 4K); gerendert wird doppelt so groß.
const CARD := Vector2i(352, 284)
const TALL := Vector2i(352, 392)
const STAGE := Vector2i(488, 284)
const FRONT := BoardView.TERRACE_C
## Bilder nur für die klassische Leiste (Weg, Dorf und Handel teilen sich beide Spiele).
const CLASSIC_KEYS: Array = ["city", "cards_buy", "cards_play"]
const CARD_DIR := "res://assets/cards/"


## Brett ohne das Osterei: der Bauwagen bleibt eine Überraschung auf der Karte.
class StudioView extends BoardView:
	func _easter_egg_hex() -> int:
		return -1


var _out := "assets/baubilder"
var _peoples: Array = []
var _only: Array = []
var _vp: SubViewport
var _view: BoardView
var _cam: Camera3D
var _vm: AViewModel
var _color := Color.WHITE
var _people := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--people="):
			_peoples = Array(a.trim_prefix("--people=").split(","))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
	if _peoples.is_empty():
		_peoples = Bar.PEOPLES
	_run.call_deferred()


func _run() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	for p in _peoples:
		_people = str(p)
		DirAccess.make_dir_recursive_absolute(_out.path_join(_people))
		for key in Bar.picture_keys() + CLASSIC_KEYS:
			if _only.is_empty() or _only.has(key):
				await _picture(key)
	print("FERTIG")
	get_tree().quit()


## Insel aus den Landfeldern land ({Koordinate: Landschaft}) im offenen Meer.
func _island(land: Dictionary, roads := [], villages := [], cities := []) -> void:
	if _view != null:
		_view.free()
	var ps := PlayerState.new()
	ps.index = 0
	ps.people_id = _people
	ps.people = AViewModel.load_peoples().get(_people, {})
	_color = ps.color()
	var board := HexBoard.new()
	board.radius = 2
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := Vector2i(x, y)
			if HexBoard.hex_distance(c) > 3:
				continue
			board.hex_at[c] = board.hexes.size()
			var on := land.has(c)
			# Die Zahl sorgt für die flache Terrasse vorn im Feld; der Chip selbst bleibt aus (scenery).
			board.hexes.append({"coord": c, "pos": HexBoard.hex_center(c), "terrain": land.get(c, "sea"), "number": 5 if on else 0, "land": on, "vertices": []})
	board._build_topology()
	_vm = AViewModel.new()
	_vm.board = board
	_vm.players = [ps]
	for pair in roads:
		_vm.roads[board.edge_between(_vertex(pair[0]), _vertex(pair[1]))] = 0
	for v in villages:
		_vm.buildings[_vertex(v)] = {"player": 0, "city": false}
	for v in cities:
		_vm.buildings[_vertex(v)] = {"player": 0, "city": true}
	_view = StudioView.new()
	_view.scenery = true
	_view.piece_symbols = false
	_vp.add_child(_view)
	_view.build(_vm)
	_view.set_calm(0.0)
	_view._boats = []
	for n in _view._static.get_children():
		if str(n.name) == "Leuchtturm" or str(n.name).begins_with("Boat"):
			n.free()
	if is_instance_valid(_view._sea_life):
		_view._sea_life.visible = false


## Ecke des Mittelfelds: 0 oben rechts, dann im Uhrzeigersinn (2 = vorn, 5 = hinten).
func _vertex(i: int) -> int:
	return _vm.board.hexes[_vm.board.hex_at[Vector2i.ZERO]].vertices[i]


func _ground(at: Vector2, terrain: String) -> Vector3:
	return Vector3(at.x, BoardView.TILE_H + BoardView.relief(terrain, at.x, at.y, true), at.y)


func _put(node: Node3D, pos: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	node.position = pos
	node.rotation_degrees.y = yaw
	node.scale *= size
	_view.add_child(node)
	return node


func _harbor(i: int) -> void:
	var v: Vector2 = _vm.board.vertices[_vertex(i)].pos
	var dir := v.normalized()
	_put(Models.harbor(_color), Vector3(v.x + dir.x * 0.22, BoardView.TILE_H - 0.1, v.y + dir.y * 0.22), rad_to_deg(atan2(dir.x, dir.y)), 1.25)


func _ship(at: Vector2, yaw: float, size := AFleet.SHIP_SCALE) -> void:
	_put(Models.ship(_color), Vector3(at.x, AFleet.WATER_Y, at.y), yaw, size)


func _bench() -> Node3D:
	var n := Node3D.new()
	Models.box(n, Vector3(0.6, 0.035, 0.24), Models.WOOD.lightened(0.1), Vector3(0, 0.15, 0))
	for x in [-0.25, 0.25]:
		for z in [-0.08, 0.08]:
			Models.box(n, Vector3(0.035, 0.15, 0.035), Models.WOOD_DARK, Vector3(x, 0, z))
	var ware: Array = Models.GOODS_COLORS.slice(5)
	for i in 3:
		Models.box(n, Vector3(0.17, 0.016, 0.05), ware[0].lightened(0.06 * i), Vector3(-0.18, 0.185 + 0.016 * i, 0.04 - 0.02 * i))
	for i in 2:
		Models.box(n, Vector3(0.06, 0.04, 0.045), ware[1], Vector3(-0.02 + 0.07 * i, 0.185, -0.06))
	Models.box(n, Vector3(0.06, 0.04, 0.045), ware[1].lightened(0.08), Vector3(0.015, 0.225, -0.06))
	Models.box(n, Vector3(0.085, 0.075, 0.08), ware[4], Vector3(0.22, 0.185, 0.0))
	# Hammer: Stiel liegt auf dem Tisch, der Kopf vorn.
	Models.box(n, Vector3(0.15, 0.018, 0.018), Models.WOOD_DARK, Vector3(0.06, 0.19, 0.07)).rotation.y = 0.3
	Models.box(n, Vector3(0.035, 0.045, 0.075), Models.STONE_DARK, Vector3(0.13, 0.185, 0.05)).rotation.y = 0.3
	return n


## Großer Haufen des Rohstoffs vor dem Ertragsgebäude: daran erkennt man die Kachel ohne Text.
func _pile(res: int) -> Node3D:
	var n := Node3D.new()
	var col: Color = Models.GOODS_COLORS[res]
	match res:
		0:
			# Stammstapel: drei unten, zwei darauf, einer oben, helle Schnittflächen.
			var spots: Array = [Vector2(-0.07, 0.035), Vector2(0.0, 0.035), Vector2(0.07, 0.035), Vector2(-0.035, 0.095), Vector2(0.035, 0.095), Vector2(0.0, 0.155)]
			for sp in spots:
				var log := Models.cyl(n, 0.034, 0.034, 0.26, 7, Models.WOOD_DARK)
				log.rotation.x = PI * 0.5
				log.position = Vector3(sp.x, sp.y, 0)
				var cut := Models.cyl(n, 0.027, 0.027, 0.005, 7, Models.THATCH.lightened(0.15))
				cut.rotation.x = PI * 0.5
				cut.position = Vector3(sp.x, sp.y, 0.131)
		1:
			# Lehmhaufen mit Spaten.
			Models.ball(n, Vector3(0.13, 0.075, 0.11), col, Vector3(0, 0.04, 0))
			Models.ball(n, Vector3(0.08, 0.05, 0.07), col.lightened(0.08), Vector3(0.1, 0.03, 0.05))
			Models.ball(n, Vector3(0.07, 0.045, 0.06), col.darkened(0.1), Vector3(-0.1, 0.025, 0.05))
			Models.box(n, Vector3(0.014, 0.2, 0.014), Models.WOOD_DARK, Vector3(0.02, 0.07, 0.0)).rotation.z = 0.25
		2:
			# Wollballen.
			for sp in [Vector3(-0.08, 0.05, 0), Vector3(0.07, 0.05, 0.02), Vector3(0.0, 0.13, 0.0)]:
				Models.ball(n, Vector3(0.085, 0.06, 0.075), Models.WOOL_WHITE, sp)
				Models.box(n, Vector3(0.02, 0.088, 0.156), Models.WOOD, sp - Vector3(0, 0.044, 0))
		3:
			# Garben.
			for sp in [Vector3(-0.09, 0, 0.0), Vector3(0.0, 0, 0.05), Vector3(0.09, 0, 0.0)]:
				Models.cyl(n, 0.02, 0.045, 0.13, 7, Models.THATCH, sp)
				Models.cyl(n, 0.05, 0.02, 0.07, 7, Models.THATCH.lightened(0.12), sp + Vector3(0, 0.13, 0))
				Models.cyl(n, 0.027, 0.027, 0.02, 7, Models.ROOF, sp + Vector3(0, 0.115, 0))
		_:
			# Erzbrocken in einer Lore.
			Models.box(n, Vector3(0.2, 0.08, 0.14), Models.WOOD_DARK, Vector3(0, 0.03, 0))
			for x in [-0.07, 0.07]:
				var wheel := Models.cyl(n, 0.03, 0.03, 0.16, 8, Models.STONE_DARK)
				wheel.rotation.x = PI * 0.5
				wheel.position = Vector3(x, 0.03, 0)
			for sp in [Vector3(-0.05, 0.12, 0.0), Vector3(0.04, 0.125, 0.02), Vector3(0.0, 0.15, -0.02)]:
				Models.ball(n, Vector3(0.05, 0.042, 0.048), col, sp)
	return n


## Sägebock mit Säge und Hammer vor der Werkstatt, daneben die fertige Ware.
func _tools(raw: int) -> Node3D:
	var n := Node3D.new()
	var ware: Color = Models.GOODS_COLORS[5 + raw]
	for z in [-0.09, 0.09]:
		for tilt in [-0.5, 0.5]:
			Models.box(n, Vector3(0.022, 0.2, 0.022), Models.WOOD_DARK, Vector3(-0.045 * signf(tilt), 0, z)).rotation.z = tilt
	Models.box(n, Vector3(0.05, 0.05, 0.34), Models.WOOD.lightened(0.15), Vector3(0, 0.15, 0))
	# Säge: Blatt steckt im Balken, Griff oben.
	Models.box(n, Vector3(0.006, 0.07, 0.2), Models.STONE.lightened(0.25), Vector3(0, 0.185, 0.02)).rotation.x = -0.35
	Models.box(n, Vector3(0.022, 0.06, 0.04), Models.ROOF, Vector3(0, 0.235, 0.13))
	# Hammer lehnt am Bock.
	Models.box(n, Vector3(0.018, 0.2, 0.018), Models.WOOD, Vector3(0.14, 0, 0.1)).rotation.z = 0.3
	Models.box(n, Vector3(0.085, 0.045, 0.045), Models.STONE_DARK, Vector3(0.085, 0.17, 0.1))
	for i in 3:
		Models.box(n, Vector3(0.08, 0.035, 0.11), ware.lightened(0.06 * i), Vector3(0.0, 0.035 * i, -0.3))
	return n


## Spielkarte als flache Platte mit dem echten Kartenbild (assets/cards), liegt auf y = 0.
func _card(image: String) -> Node3D:
	var n := Node3D.new()
	var size := Vector2(0.30, 0.415)
	Models.box(n, Vector3(size.x, 0.012, size.y), Models.PLASTER.darkened(0.12))
	var face := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	face.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(CARD_DIR + image + ".webp")
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override = m
	face.position.y = 0.0125
	n.add_child(face)
	return n


## Kamera: Blickpunkt, Drehung um die Hochachse, Neigung und Bildbreite in Feld-Einheiten.
func _aim(target: Vector3, yaw: float, pitch: float, width: float) -> void:
	var fov := 26.0
	var aspect := float(_vp.size.x) / _vp.size.y
	var dist := width / aspect * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(yaw))
	_cam = Camera3D.new()
	_cam.fov = fov
	_view.add_child(_cam)
	_cam.look_at_from_position(target + dir * dist, target)
	_cam.make_current()


func _picture(key: String) -> void:
	var parts := key.split("_")
	_vp.size = (STAGE if parts[0] == "monument" else (TALL if parts[0] in ["assign", "craft", "trade"] else CARD)) * 2
	var mid := Vector2i.ZERO
	match parts[0]:
		"prod", "work":
			var res := int(parts[1])
			var level := int(parts[2])
			var terrain: String = TERRAINS[res]
			_island({mid: terrain})
			var b := Models.prod_building(res, level, _color) if parts[0] == "prod" else Models.workshop(res, level, _color)
			var pos := _ground(FRONT, terrain)
			_put(Models.slot_pad(false), pos, 0.0, 1.5)
			_put(b, pos + Vector3(-0.1, 0.02, -0.08), 24.0, AExtras.BUILDING_SCALE * 1.15)
			# Vorn groß das Erkennungszeichen: Rohstoffhaufen (Ertrag) oder Sägebock mit Werkzeug (Werkstatt).
			if parts[0] == "prod":
				_put(_pile(res), pos + Vector3(0.24, 0.02, 0.2), 20.0, 1.2)
			else:
				_put(_tools(res), pos + Vector3(0.22, 0.02, 0.22), 105.0, 1.25)
			_aim(pos + Vector3(0.03, 0.17, 0.04), 14.0, 30.0, 1.06)
		"road":
			_island({mid: "pasture"}, [[0, 1], [1, 2], [2, 3]], [0])
			_aim(Vector3(0.04, 0.2, 0.82), 6.0, 40.0, 1.68)
		"village":
			_island({mid: "fields"}, [[1, 2]], [2])
			_aim(Vector3(0.08, 0.47, 0.95), 16.0, 30.0, 1.14)
		"city":
			_island({mid: "fields"}, [[1, 2]], [], [2])
			_aim(Vector3(0.04, 0.5, 0.98), 16.0, 30.0, 1.72)
		"cards":
			# Entwicklungskarten im Gras: kaufen = Stapel mit Rückseite, eine Karte wird gezogen;
			# spielen = drei offene Karten als Fächer.
			_island({mid: "pasture"})
			var pos := _ground(FRONT, "pasture") + Vector3(0, 0.03, 0)
			if parts[1] == "buy":
				for i in 7:
					_put(_card("back"), pos + Vector3(-0.1 + 0.004 * i, 0.013 * i, 0.0), -8.0 + 2.0 * i).rotation_degrees.x = 38.0
				var top := _put(_card("back"), pos + Vector3(0.16, 0.16, 0.06), 14.0)
				top.rotation_degrees.x = 52.0
			else:
				var faces: Array = ["dev_guard", "dev_road_building", "dev_discovery"]
				for i in 3:
					var c := _put(_card(faces[i]), pos + Vector3(-0.24 + 0.24 * i, 0.08 + (0.02 if i == 1 else 0.0), 0.02 * absf(i - 1.0) - 0.012 * i), 16.0 - 16.0 * i)
					c.rotation_degrees.x = 50.0
			_aim(pos + Vector3(0, 0.1, 0), 0.0, 34.0, 1.22)
		"harbor":
			_island({mid: "fields"}, [], [1])
			_harbor(1)
			_aim(Vector3(1.2, 0.28, 0.66), 8.0, 32.0, 1.57)
		"assign":
			_island({mid: "forest"}, [], [0])
			_ship(Vector2(1.5, 0.35), 36.0, 2.2)
			_ship(Vector2(1.2, 1.15), 36.0, 2.2)
			_aim(Vector3(1.32, 0.28, 0.6), 2.0, 34.0, 1.33)
		"post":
			_island({mid: "desert"})
			var at := Vector2(0.1, 0.5)
			_put(Models.post(_color), _ground(at, "desert"), 20.0, 2.1)
			_aim(_ground(at, "desert") + Vector3(0, 0.17, 0), 8.0, 26.0, 1.10)
		"monument":
			_island({mid: "pasture"})
			var pos := _ground(FRONT, "pasture")
			_put(Models.monument(_people, int(parts[1]), _color), pos, 20.0, 1.7)
			_aim(pos + Vector3(0, 0.62, 0), 8.0, 16.0, 2.44)
		"craft":
			# Werktisch vor der Werkstatt: Bretter, Ziegel, Tuch, Brot und Quader, dazu ein Hammer.
			_island({mid: "forest"})
			var pos := _ground(FRONT, "forest")
			_put(Models.workshop(0, 1, _color), pos + Vector3(0.05, 0.0, -0.3), 12.0, 2.3)
			_put(_bench(), pos + Vector3(0, 0.0, 0.14), 14.0)
			_aim(pos + Vector3(0, 0.22, 0), 10.0, 30.0, 1.07)
		"trade":
			# Handelsschiff am Strand, davor der Stand des Händlers.
			_island({mid: "pasture"})
			_put(AMerchant.ship(), Vector3(1.62, AFleet.WATER_Y, 0.0), -10.0, 2.2)
			_put(AMerchant.stall(), _ground(Vector2(0.62, 0.3), "pasture"), -32.0, 2.1)
			_aim(Vector3(0.84, 0.5, 0.24), -46.0, 26.0, 1.28)
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_webp(_out.path_join(_people).path_join(key + ".webp"), true, 0.88)
	print("Bild: ", _people, "/", key)
