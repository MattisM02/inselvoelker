extends Node
## Fotostudio für das Baumenü des Archipel-Modus: baut für jede Karte eine kleine Insel mit der echten
## Brett-Ansicht (Meer, Strand, Landschaft, Licht) und den echten Figuren und speichert je Volk die Bilder.
## Nach Änderungen an a_models.gd oder an den Figuren neu ausführen (braucht ein Fenster, nicht --headless):
##   godot --path . res://tools/baubilder.tscn --audio-driver Dummy -- [--out=assets/build] [--people=bergvolk] [--only=prod_0_1,ship]
## Danach einmal --import. Die Bilder werden als WebP gespeichert, keine Higgsfield-Credits.

const BoardView = preload("res://scripts/view/board_view.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Menu = preload("res://scripts/archipel/a_build_menu.gd")

const TERRAINS: Array = ["forest", "hills", "pasture", "fields", "mountains"]
## Bildgröße der Karten und der Monument-Stufen; gerendert wird doppelt so groß.
const CARD := Vector2i(528, 376)
const STAGE := Vector2i(360, 376)
const FRONT := BoardView.TERRACE_C


## Brett ohne das Osterei: der Bauwagen bleibt eine Überraschung auf der Karte.
class StudioView extends BoardView:
	func _easter_egg_hex() -> int:
		return -1


var _out := "assets/build"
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
		_peoples = Menu.PEOPLES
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
		for key in Menu.picture_keys():
			if _only.is_empty() or _only.has(key):
				await _picture(key)
	print("FERTIG")
	get_tree().quit()


## Insel aus den Landfeldern land ({Koordinate: Landschaft}) im offenen Meer.
func _island(land: Dictionary, roads := [], villages := []) -> void:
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


func _ship(at: Vector2, yaw: float, size := AExtras.SHIP_SCALE) -> void:
	_put(Models.ship(_color), Vector3(at.x, AExtras.SHIP_Y, at.y), yaw, size)


## Kamera: Blickpunkt, Drehung um die Hochachse, Neigung und Bildbreite in Feld-Einheiten.
## lift schiebt das Motiv nach oben (Anteil der Bildhöhe): unten liegen im Menü Name und Kosten.
func _aim(target: Vector3, yaw: float, pitch: float, width: float, lift := 0.17) -> void:
	var fov := 26.0
	var aspect := float(_vp.size.x) / _vp.size.y
	var dist := width / aspect * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -deg_to_rad(pitch)).rotated(Vector3.UP, deg_to_rad(yaw))
	_cam = Camera3D.new()
	_cam.fov = fov
	_cam.v_offset = -width / aspect * lift
	_view.add_child(_cam)
	_cam.look_at_from_position(target + dir * dist, target)
	_cam.make_current()


func _picture(key: String) -> void:
	var parts := key.split("_")
	_vp.size = (STAGE if parts[0] == "monument" else CARD) * 2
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
			_put(b, pos + Vector3(0, 0.02, 0), 24.0, AExtras.BUILDING_SCALE * 1.15)
			_aim(pos + Vector3(0, 0.17, 0), 14.0, 30.0, 1.42, 0.16)
		"road":
			_island({mid: "pasture"}, [[0, 1], [1, 2], [2, 3]], [0])
			_aim(Vector3(0.36, 0.2, 0.6), 24.0, 38.0, 1.7, 0.13)
		"village":
			_island({mid: "fields"}, [[1, 2]], [2])
			_aim(Vector3(0.1, 0.4, 0.95), 16.0, 30.0, 1.4)
		"harbor":
			_island({mid: "fields"}, [], [1])
			_harbor(1)
			_aim(Vector3(1.18, 0.25, 0.62), 8.0, 32.0, 1.8)
		"ship":
			_island({mid: "forest"}, [], [0])
			_harbor(0)
			_ship(Vector2(1.5, 0.5), 38.0, 2.3)
			_aim(Vector3(1.42, 0.42, 0.4), 4.0, 24.0, 1.8)
		"assign":
			_island({mid: "forest"}, [], [0])
			for i in 3:
				_ship(Vector2(0.95 + i * 0.72, 1.2 + 0.1 * i - 0.42 * (i % 2)), 42.0, 1.9)
			_aim(Vector3(1.62, 0.3, 1.0), 2.0, 30.0, 2.5)
		"cross":
			_island({mid: "mountains"}, [], [2])
			_harbor(2)
			_ship(Vector2(1.15, 1.45), -120.0, 2.4)
			_aim(Vector3(0.3, 0.35, 0.75), 6.0, 27.0, 3.2)
		"post":
			_island({mid: "desert"})
			var at := Vector2(0.1, 0.5)
			_put(Models.post(_color), _ground(at, "desert"), 20.0, 2.1)
			_aim(_ground(at, "desert") + Vector3(0, 0.2, 0), 8.0, 26.0, 1.4)
		"monument":
			_island({mid: "pasture"})
			var pos := _ground(FRONT, "pasture")
			_put(Models.monument(_people, int(parts[1]), _color), pos, 20.0, 1.7)
			_aim(pos + Vector3(0, 0.6, 0), 8.0, 16.0, 2.1, 0.2)
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_webp(_out.path_join(_people).path_join(key + ".webp"), true, 0.88)
	print("Bild: ", _people, "/", key)
