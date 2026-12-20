extends Node
## Storyboard „Gebäude“ (19.12.2026): rendert die neuen Archipel-Gebäude aus a_bauten.gd im echten Spiellicht.
## Braucht ein Fenster (nicht --headless):
##   godot --path . res://tools/gebaeude_storyboard.tscn --audio-driver Dummy -- --out=<ordner> [--mode=einzel,feld,clip] [--only=ertrag_3_2]
## einzel: jedes Gebäude einzeln (Bild + schwarzer Umriss aus Spielhöhe), feld: neu und heute auf echten Feldern
## in Spielhöhe, clip: Einzelbilder der Bewegungen. Die Tafeln setzt tools/gebaeude_tafeln.py zusammen. 0 Credits.

const BoardView = preload("res://scripts/view/board_view.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const Bauten = preload("res://scripts/archipel/a_bauten.gd")

const TERRAINS: Array = ["forest", "hills", "pasture", "fields", "mountains"]
const TILE := Vector2i(560, 500)
const FRONT := BoardView.TERRACE_C
const GAME_DIR := Vector3(0, 16.0, 8.5)
## Pixel je Feld-Einheit im Spiel bei 1920 × 1080 (Feldbreite rund 170 px).
const GAME_PX := 98.0


class StudioView extends BoardView:
	func _easter_egg_hex() -> int:
		return -1


var _out := "user://gebaeude"
var _modes: Array = ["einzel", "feld", "clip"]
var _only: Array = []
var _farbe := "seefahrerbund"
var _vp: SubViewport
var _sil: SubViewport
var _sil_cam: Camera3D
var _view: BoardView
var _cam: Camera3D
var _vm: AViewModel
var _colors := {}
var _alive: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--mode="):
			_modes = Array(a.trim_prefix("--mode=").split(","))
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--farbe="):
			_farbe = a.trim_prefix("--farbe=")
	_run.call_deferred()


func _run() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_sil = SubViewport.new()
	_sil.own_world_3d = true
	_sil.transparent_bg = true
	_sil.msaa_3d = Viewport.MSAA_4X
	_sil.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sil)
	_sil_cam = Camera3D.new()
	_sil.add_child(_sil_cam)
	var peoples: Dictionary = AViewModel.load_peoples()
	for id in peoples:
		var ps := PlayerState.new()
		ps.people_id = id
		ps.people = peoples[id]
		_colors[id] = ps.color()
	for m in _modes:
		match m:
			"einzel":
				await _einzel()
			"feld":
				await _feld()
			"clip":
				await _clip()
			"hoehe":
				await _hoehe()
	print("FERTIG")
	get_tree().quit()


static func keys() -> Array:
	var out: Array = []
	for r in 5:
		for l in [1, 2, 3]:
			out.append("ertrag_%d_%d" % [r, l])
		for l in [1, 2, 3]:
			out.append("werk_%d_%d" % [r, l])
	out.append_array(["hafen", "posten"])
	return out


func _make(key: String, color: Color) -> Node3D:
	var p := key.split("_")
	match p[0]:
		"ertrag":
			return Bauten.ertrag(int(p[1]), int(p[2]), color)
		"werk":
			return Bauten.werkstatt(int(p[1]), int(p[2]), color)
		"hafen":
			return Bauten.hafen(color)
	return Bauten.posten(color)


func _make_old(key: String, color: Color) -> Node3D:
	var p := key.split("_")
	match p[0]:
		"ertrag":
			return Models.prod_building(int(p[1]), int(p[2]), color)
		"werk":
			return Models.workshop(int(p[1]), int(p[2]), color)
		"hafen":
			return Models.harbor(color)
	return Models.post(color)


## Insel aus den Landfeldern land ({Koordinate: Landschaft}) im offenen Meer; villages = [[Feld, Ecke]].
func _island(land: Dictionary, people := "seefahrerbund", villages := [], chips := false, swap := true) -> void:
	if _view != null:
		_view.free()
	_alive.clear()
	var ps := PlayerState.new()
	ps.index = 0
	ps.people_id = people
	ps.people = AViewModel.load_peoples().get(people, {})
	var board := HexBoard.new()
	board.radius = 2
	for x in range(-3, 4):
		for y in range(-3, 4):
			var c := Vector2i(x, y)
			if HexBoard.hex_distance(c) > 3:
				continue
			board.hex_at[c] = board.hexes.size()
			var on := land.has(c)
			board.hexes.append({"coord": c, "pos": HexBoard.hex_center(c), "terrain": land.get(c, "sea"), "number": 5 if on else 0, "land": on, "vertices": []})
	board._build_topology()
	_vm = AViewModel.new()
	_vm.board = board
	_vm.players = [ps]
	for v in villages:
		_vm.buildings[_vertex(v[0], v[1])] = {"player": 0, "city": false}
	_view = StudioView.new()
	_view.scenery = not chips
	_view.archipel_props = swap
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


func _hex(c: Vector2i) -> Dictionary:
	return _vm.board.hexes[_vm.board.hex_at[c]]


func _vertex(c: Vector2i, i: int) -> int:
	return _hex(c).vertices[i]


func _ground(at: Vector2, terrain: String, terrace := true) -> Vector3:
	return Vector3(at.x, BoardView.TILE_H + BoardView.relief(terrain, at.x, at.y, terrace), at.y)


## Bauplatz s des Felds c (wie a_extras.slot_pos).
func _slot(c: Vector2i, s: int) -> Vector3:
	var h := _hex(c)
	var off := Vector2(0.0, -0.24)  # frühere Lage der Plätze (bis Dezember 2026), nur für den Vergleich „heute“
	if s < 6:
		off = (Vector2(_vm.board.vertices[h.vertices[s]].pos) - Vector2(h.pos)).normalized() * 0.6
	var y: float = BoardView.TILE_H + BoardView.relief(str(h.terrain), off.x, off.y, true)
	return Vector3(h.pos.x + off.x, y, h.pos.y + off.y)


func _put(node: Node3D, pos: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	node.position = pos
	node.rotation.y = yaw
	node.scale *= size
	_view.add_child(node)
	if node is Bauten.Leben:
		node.manuell = true
		_alive.append(node)
	return node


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


func _frames(n := 6) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _save(vp: SubViewport, path: String, half := true) -> void:
	var img := vp.get_texture().get_image()
	if half:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)


## Ort, Drehung und Größe eines einzelnen Gebäudes auf seiner Fotoinsel.
func _stage(key: String, old: bool, color: Color) -> Array:
	var p := key.split("_")
	var mid := Vector2i.ZERO
	var node := _make_old(key, color) if old else _make(key, color)
	match p[0]:
		"ertrag", "werk":
			var terrain: String = TERRAINS[int(p[1])]
			_island({mid: terrain}, "seefahrerbund", [], false, not old)
			var pos := _ground(FRONT, terrain)
			_put(node, pos + Vector3(0, 0.005, 0), -0.25, AExtras.BUILDING_SCALE * 1.15)
			return [node, pos]
		"hafen":
			_island({mid: "fields"})
			var v: Vector2 = _vm.board.vertices[_vertex(mid, 2)].pos
			var dir: Vector2 = v.normalized()
			_put(node, Vector3(v.x + dir.x * 0.1, BoardView.TILE_H - 0.1, v.y + dir.y * 0.1), atan2(dir.x, dir.y) + 0.5, 1.45)
			return [node, Vector3(v.x + dir.x * 0.62, BoardView.TILE_H - 0.22, v.y + dir.y * 0.62 + 0.2)]
	_island({mid: "desert"})
	var at := _ground(FRONT, "desert")
	_put(node, at, -0.25, 1.9)
	return [node, at]


func _einzel() -> void:
	var color: Color = _colors["seefahrerbund"]
	for key in keys():
		if not _only.is_empty() and not _only.has(key):
			continue
		for old in [false, true]:
			_vp.size = TILE * 2
			var st := _stage(key, old, color)
			var node: Node3D = st[0]
			if node is Bauten.Leben:
				node.vor(1.4)
			_aim(st[1] + Vector3(0, 0.17, 0), 16.0, 36.0, 1.28)
			await _frames()
			_save(_vp, _out.path_join("heute" if old else "einzel").path_join(key + ".png"))
			if old:
				continue
			print(key, ": ", node.get_meta("faces", 0), " Flächen")
			# Umriss aus Spielhöhe: nur das Gebäude, schwarz.
			_sil.size = Vector2i(400, 400) * 2
			var copy := _make(key, color)
			copy.transform = node.transform
			if copy is Bauten.Leben:
				copy.manuell = true
				copy.vor(1.4)
			var black := StandardMaterial3D.new()
			black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			black.albedo_color = Color("#1b120b")
			for mi in copy.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = black
			_sil.add_child(copy)
			var dist := 9.0
			_sil_cam.fov = 7.2 if key != "hafen" else 9.0
			var tgt: Vector3 = st[1] + Vector3(0, 0.2, 0)
			_sil_cam.look_at_from_position(tgt + GAME_DIR.normalized() * dist, tgt)
			_sil_cam.make_current()
			await _frames(4)
			_save(_sil, _out.path_join("umriss").path_join(key + ".png"))
			# Derselbe Umriss schräg von vorn (Ansicht der Bildtafel).
			_sil.size = TILE * 2
			_sil_cam.fov = _cam.fov
			_sil_cam.global_transform = _cam.global_transform
			await _frames(4)
			_save(_sil, _out.path_join("umriss_schraeg").path_join(key + ".png"))
			copy.free()


## Jedes Gebäude einzeln aus Spielhöhe (Blickrichtung und Drehung wie im Spiel), --farbe=volk wählt die Volksfarbe.
func _hoehe() -> void:
	var color: Color = _colors[_farbe]
	for key in keys():
		if not _only.is_empty() and not _only.has(key):
			continue
		_vp.size = Vector2i(360, 360) * 2
		var st := _stage(key, false, color)
		var node: Node3D = st[0]
		if not key.begins_with("hafen"):
			node.rotation.y = -0.25
		if node is Bauten.Leben:
			node.vor(1.4)
		var tgt: Vector3 = st[1] + Vector3(0, 0.12, 0)
		_cam = Camera3D.new()
		_cam.fov = 26.0
		_view.add_child(_cam)
		_cam.look_at_from_position(tgt + GAME_DIR.normalized() * 3.4, tgt)
		_cam.make_current()
		await _frames()
		_save(_vp, _out.path_join("hoehe_" + _farbe).path_join(key + ".png"))


const FIELDS := {Vector2i(0, 0): "mountains", Vector2i(-1, 0): "forest", Vector2i(1, 0): "pasture", Vector2i(-1, 1): "hills", Vector2i(0, 1): "fields"}
## Vorschlag für die sieben Bauplätze: Bogen hinten und an den Seiten, vorn nur außen. So bleiben Zahl und
## Symbol auf der Chip-Terrasse (0 / 0,22) immer frei, auch wenn alle Plätze bebaut sind.
const NEW_SLOTS: Array = [Vector2(0.5, -0.36), Vector2(0.63, 0.1), Vector2(0.47, 0.5), Vector2(-0.47, 0.5), Vector2(-0.63, 0.1), Vector2(-0.5, -0.36), Vector2(0.0, -0.32)]  # wie AExtras.SLOTS
## Besetzung der sieben Plätze: [Platz, Art, Stufe, Farbe 0/1].
const FILL_NEW: Array = [[0, "ertrag", 3, 0], [1, "werk", 3, 1], [2, "werk", 2, 0], [3, "ertrag", 2, 1], [4, "werk", 1, 1], [5, "ertrag", 1, 0], [6, "ertrag", 2, 0]]
const FILL_OLD: Array = [[6, "ertrag", 3, 0], [5, "werk", 3, 1], [0, "werk", 2, 0], [4, "ertrag", 2, 1], [1, "werk", 1, 1], [3, "ertrag", 1, 0], [2, "ertrag", 2, 0]]


func _slot_new(c: Vector2i, s: int) -> Vector3:
	var h := _hex(c)
	var off: Vector2 = NEW_SLOTS[s]
	var y: float = BoardView.TILE_H + BoardView.relief(str(h.terrain), off.x, off.y, true)
	return Vector3(h.pos.x + off.x, y, h.pos.y + off.y)


## Fünf Felder, alle sieben Plätze bebaut (Ertrag und Werkstatt in allen Stufen), zwei Volksfarben,
## dazu Hafen und Handelsposten.
func _populate(old: bool, a: Color, b: Color) -> void:
	for c in FIELDS:
		var res := TERRAINS.find(FIELDS[c])
		for u in (FILL_OLD if old else FILL_NEW):
			var key := "%s_%d_%d" % [u[1], res, u[2]]
			var col: Color = a if u[3] == 0 else b
			var node := _make_old(key, col) if old else _make(key, col)
			_put(node, _slot(c, u[0]) if old else _slot_new(c, u[0]), -0.25, AExtras.BUILDING_SCALE)
	var hv: Vector2 = _vm.board.vertices[_vertex(Vector2i(1, 0), 1)].pos
	var hd: Vector2 = (hv - Vector2(_hex(Vector2i(1, 0)).pos)).normalized()
	_put(_make_old("hafen", a) if old else _make("hafen", a), Vector3(hv.x + hd.x * 0.22, BoardView.TILE_H - 0.1, hv.y + hd.y * 0.22), atan2(hd.x, hd.y), 1.25)
	var pv: Vector2 = _vm.board.vertices[_vertex(Vector2i(0, 1), 2)].pos
	_put(_make_old("posten", b) if old else _make("posten", b), Vector3(pv.x, BoardView.TILE_H + 0.02, pv.y), -0.25, 1.6 if old else 1.3)


func _feld() -> void:
	# [Datei, heutige Modelle, Volk A, Volk B]
	for job in [["neu", false, "seefahrerbund", "bergvolk"], ["heute", true, "seefahrerbund", "bergvolk"], ["neu_b", false, "handelsliga", "waldlaeufer"]]:
		var old: bool = job[1]
		_vp.size = Vector2i(660, 500) * 2
		_island(FIELDS, job[2], [[Vector2i(-1, 0), 4]], true, not old)
		_populate(old, _colors[job[2]], _colors[job[3]])
		for n in _alive:
			n.vor(1.4)
		var tgt := Vector3(0.0, BoardView.TILE_H, 0.85)
		_cam = Camera3D.new()
		_cam.fov = 26.0
		_view.add_child(_cam)
		# Spielhöhe: 62° Neigung, Maßstab wie im Spiel bei 1920 × 1080.
		var dist := (500.0 / GAME_PX) * 0.5 / tan(deg_to_rad(13.0))
		_cam.look_at_from_position(tgt + GAME_DIR.normalized() * dist, tgt)
		_cam.make_current()
		await _frames(8)
		_save(_vp, _out.path_join("feld").path_join("%s.png" % job[0]), false)
		# Nah: dieselbe Insel größer, weiter aus Spielhöhe.
		_cam.look_at_from_position(tgt + Vector3(0.0, 0.0, -0.05) + GAME_DIR.normalized() * dist * 0.84, tgt + Vector3(0.0, 0.0, -0.05))
		await _frames(4)
		_save(_vp, _out.path_join("feld").path_join("%s_nah.png" % job[0]), false)


func _clip() -> void:
	_vp.size = Vector2i(1280, 720)
	_island(FIELDS, "seefahrerbund", [[Vector2i(-1, 0), 4]], true)
	_populate(false, _colors["seefahrerbund"], _colors["bergvolk"])
	var tgt := Vector3(0.0, BoardView.TILE_H + 0.1, 0.8)
	_cam = Camera3D.new()
	_cam.fov = 26.0
	_view.add_child(_cam)
	var dir := Vector3(0, 10.0, 9.0).normalized()
	_cam.look_at_from_position(tgt + dir * 11.5, tgt)
	_cam.make_current()
	await _frames(6)
	DirAccess.make_dir_recursive_absolute(_out.path_join("clip"))
	var total := 240
	for f in total:
		for n in _alive:
			n.vor(1.0 / 30.0)
		# Langsame Fahrt näher heran.
		var t := float(f) / total
		var pos := tgt + dir * lerpf(9.2, 7.4, smoothstep(0.0, 1.0, t)) + Vector3(lerpf(-0.5, 0.5, t), 0, 0)
		_cam.look_at_from_position(pos, tgt + Vector3(lerpf(-0.25, 0.25, t), 0, 0))
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png(_out.path_join("clip").path_join("f%04d.png" % f))
