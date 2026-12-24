extends Node
## Mockups für den dritten Modus „Aufbau“ (Konzept, Phase 1): echtes Brett, darauf Insulaner und Baustelle aus
## einfachen Low-Poly-Formen, darüber eine gezeichnete Oberfläche im Kartentisch-Stil. Kein Spiel, nur Standbilder.
## Aufruf (mit Fenster, ohne Ton):
##   godot --audio-driver Dummy --screen 1 --resolution 1920x1080 --path . res://tools/aufbau_mockups.tscn -- --out=<ordner>

const GameScreen = preload("res://scripts/game/game_screen.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")

const PEOPLE := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
const NAMES := ["MATTIS", "HANDELSLIGA", "WALDLÄUFER", "SEEFAHRERBUND"]
const RES_3D := ["#6f8a4e", "#a35a3a", "#efe8d2", "#d8b96c", "#7f868e"]
const TERRAIN_RES := {"forest": 0, "hills": 1, "pasture": 2, "fields": 3, "mountains": 4}

var _out := ""
var _gs
var _mock: Mock
var _figures: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("aufbau_mockups: --out=<ordner> und ein Fenster nötig")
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


func _shot(shot_name: String) -> void:
	_mock.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("aufbau_mockups: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _populate() -> void:
	var g = _gs.game
	while g.phase == Game.Phase.SETUP_SETTLEMENT or g.phase == Game.Phase.SETUP_ROAD:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		else:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
	for k in g.players.size():
		var p = g.players[g.active]
		g.phase = Game.Phase.MAIN
		for r in Res.COUNT:
			p.res[r] += 9
		for n in 3:
			var roads: Array = g.valid_road_spots(g.active)
			if not roads.is_empty():
				g.build_road(roads[roads.size() / 2])
		var cities: Array = g.valid_city_spots(g.active)
		if not cities.is_empty():
			g.build_city(cities[0])
		g.end_turn()
	g.phase = Game.Phase.MAIN
	_gs.view.sync(g)


func _mat(col: String, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = 1.0
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = glow
	return m


func _part(parent: Node3D, mesh: Mesh, col: String, pos: Vector3, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


## Ein Insulaner: Kittel, Kopf, Hut in Volksfarbe und -form; carry = Rohstoff auf der Schulter, guard = Laterne.
func _islander(player: int, pos: Vector3, yaw: float, carry := -1, guard := false) -> Node3D:
	var n := Node3D.new()
	var pid: String = PEOPLE[player]
	var col: String = KtArt.PEOPLE[pid].color
	_part(n, _cyl(0.026, 0.046, 0.09), "#efe4c8" if not guard else "#9a8f7c", Vector3(0, 0.045, 0))
	var head := SphereMesh.new()
	head.radius = 0.03
	head.height = 0.06
	head.radial_segments = 7
	head.rings = 3
	_part(n, head, "#d9a583", Vector3(0, 0.115, 0))
	match str(KtArt.PEOPLE[pid].shape):
		"circle":
			_part(n, _cyl(0.04, 0.04, 0.02, 8), col, Vector3(0, 0.15, 0))
		"triangle":
			_part(n, _cyl(0.0, 0.042, 0.06, 5), col, Vector3(0, 0.168, 0))
		"diamond":
			_part(n, _cyl(0.0, 0.04, 0.04, 4), col, Vector3(0, 0.17, 0))
			_part(n, _cyl(0.04, 0.0, 0.022, 4), col, Vector3(0, 0.139, 0))
		_:
			_part(n, _box(Vector3(0.066, 0.026, 0.066)), col, Vector3(0, 0.152, 0))
	if carry >= 0:
		var load_mesh: Mesh = _box(Vector3(0.05, 0.04, 0.045))
		if carry == Res.WOOD:
			load_mesh = _box(Vector3(0.1, 0.03, 0.03))
		_part(n, load_mesh, RES_3D[carry], Vector3(0.045, 0.1, 0.0))
	if guard:
		_part(n, _box(Vector3(0.008, 0.16, 0.008)), "#6b4a2c", Vector3(0.055, 0.08, 0.0))
		_part(n, _box(Vector3(0.03, 0.036, 0.03)), "#ffd27a", Vector3(0.055, 0.17, 0.0), 2.2)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * 2.3
	_gs.view.add_child(n)
	_figures.append(n)
	return n


func _scaffold(pos: Vector3) -> void:
	var n := Node3D.new()
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_part(n, _box(Vector3(0.016, 0.26, 0.016)), "#a67c52", Vector3(sx * 0.1, 0.13, sz * 0.1))
	for sz in [-1, 1]:
		_part(n, _box(Vector3(0.23, 0.014, 0.014)), "#b98d60", Vector3(0, 0.2, sz * 0.1))
		_part(n, _box(Vector3(0.23, 0.014, 0.014)), "#b98d60", Vector3(0, 0.1, sz * 0.1))
	_part(n, _box(Vector3(0.22, 0.012, 0.07)), "#c9a274", Vector3(0, 0.21, 0.04))
	_part(n, _box(Vector3(0.16, 0.09, 0.16)), "#e6dcc4", Vector3(0, 0.045, 0))
	_part(n, _box(Vector3(0.2, 0.02, 0.2)), "#f2ead6", Vector3(0, 0.01, 0))
	n.position = pos
	n.scale = Vector3.ONE * 1.7
	n.rotation.y = 0.5
	_gs.view.add_child(n)
	_figures.append(n)


## Insulaner auf die Felder an jedem Gebäude; gibt je Spieler die Zahl der Leute zurück.
func _people_on_board() -> Array:
	var g = _gs.game
	var view = _gs.view
	var count := [0, 0, 0, 0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for v in g.buildings:
		var b: Dictionary = g.buildings[v]
		var p := int(b.player)
		var vp: Vector2 = g.board.vertices[int(v)].pos
		var n := 4 if bool(b.get("city", false)) else 2
		var hexes: Array = g.board.vertices[int(v)].hexes.filter(func(hi): return g.board.hexes[hi].land and int(g.board.hexes[hi].number) > 0)
		if hexes.is_empty():
			continue
		for k in n:
			var hi: int = hexes[k % hexes.size()]
			var h: Dictionary = g.board.hexes[hi]
			var t: float = [0.3, 0.62, 0.45, 0.78][k] + rng.randf_range(-0.05, 0.05)
			var side := Vector2(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.1, 0.1))
			var target: Vector2 = h.pos + Vector2(0, -0.12)
			var p2: Vector2 = vp.lerp(target, t) + side
			var homeward := (k + int(v)) % 2 == 0
			var dir: Vector2 = (vp - p2) if homeward else (target - p2)
			var y: float = view.world_pos("hex", hi).y - 0.02
			_islander(p, Vector3(p2.x, y, p2.y), atan2(dir.x, dir.y) - PI * 0.5, int(TERRAIN_RES.get(h.terrain, 0)) if homeward else -1)
			count[p] += 1
	return count


func _guard_at(player: int) -> int:
	var g = _gs.game
	for v in g.buildings:
		if int(g.buildings[v].player) == player:
			var vp: Vector2 = g.board.vertices[int(v)].pos
			var out := vp.normalized() * 0.2
			_islander(player, Vector3(vp.x + out.x, 0.22, vp.y + out.y), 0.0, -1, true)
			return int(v)
	return -1


func _run() -> void:
	_populate()
	_gs.hud.visible = false
	var view = _gs.view
	var g = _gs.game
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_mock = Mock.new()
	_mock.view = view
	_mock.game = g
	_mock.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_mock)
	_mock.people = _people_on_board()
	# Baustelle des Menschen (Spieler 0) an einem erlaubten Platz, mit Bauarbeiter.
	var spots: Array = g.valid_settlement_spots(0)
	var site := -1
	if not spots.is_empty():
		site = int(spots[0])
		var sp: Vector3 = view.world_pos("vertex", site)
		_scaffold(sp)
		_islander(0, sp + Vector3(0.3, 0, 0.16), -2.2)
	await _wait(2.5)

	# 1) Überblick: ganze Insel, alle arbeiten gleichzeitig.
	_mock.scene = "ueberblick"
	_mock.site = site
	await _shot("01_ueberblick")

	# 2) Bauring: nah an einer freien Ecke des Menschen.
	var own: Array = g.buildings.keys().filter(func(v): return int(g.buildings[v].player) == 0)
	var ring_at: int = site if site >= 0 else int(own[0])
	var roads: Array = g.valid_road_spots(0)
	_mock.scene = "bauring"
	_mock.ring_vertex = ring_at
	_mock.ring_edge = int(roads[0]) if not roads.is_empty() else -1
	view.set_piece_symbols(false)
	view.set_focus(view.world_pos("vertex", ring_at) + Vector3(0.5, 0, 0.2))
	view.zoom_by(-0.55)
	await _wait(1.8)
	await _shot("02_bauring")

	# 3) Leute einteilen: Cursor auf einem Feld, Arbeitsplätze als Punkte.
	var field := -1
	for v in own:
		for hi in g.board.vertices[int(v)].hexes:
			var fh: Dictionary = g.board.hexes[hi]
			var front_free: bool = fh.vertices.all(func(fv): return not g.buildings.has(fv) or g.board.vertices[fv].pos.y < fh.pos.y + 0.8)
			if fh.land and int(fh.number) > 0 and front_free:
				field = int(hi)
	if field < 0:
		field = int(g.board.vertices[int(own[0])].hexes[0])
	_mock.scene = "einteilen"
	_mock.field = field
	view.set_focus(view.world_pos("hex", field))
	await _wait(1.8)
	await _shot("03_einteilen")

	# 4) Sofa: vier Cursor gleichzeitig, zwei Bauringe offen.
	view.reset_view()
	view.set_piece_symbols(true)
	_mock.scene = "sofa"
	await _wait(2.0)
	await _shot("04_sofa")

	# 5) Sturm mit Vorhersage und Wachen.
	var storm: int = g.storm_hex
	var nxt := -1
	var alt := -1
	var guard_v := -1
	for nb in g.board.neighbors_of_hex(storm):
		var nh: Dictionary = g.board.hexes[nb]
		if not nh.land:
			continue
		var mine: Array = nh.vertices.filter(func(v): return g.buildings.has(v) and int(g.buildings[v].player) == 0)
		if nxt < 0 and not mine.is_empty():
			nxt = nb
			guard_v = int(mine[0])
		elif alt < 0 and mine.is_empty():
			alt = nb
	if guard_v >= 0:
		var gp: Vector2 = g.board.vertices[guard_v].pos
		var to_field: Vector2 = (g.board.hexes[nxt].pos - gp).normalized() * 0.34
		_islander(0, Vector3(gp.x + to_field.x, 0.24, gp.y + to_field.y), 0.0, -1, true)
	_mock.guards = [guard_v]
	_mock.storm_alt = alt
	view.set_piece_symbols(false)
	_mock.scene = "sturm"
	_mock.storm = storm
	_mock.storm_next = nxt
	view.set_focus(view.world_pos("hex", storm))
	view.zoom_by(-0.4)
	await _wait(2.5)
	await _shot("05_sturm")
	get_tree().quit()


## Gezeichnete Oberfläche (Maße bei 720 Zeilen).
class Mock extends Control:
	var view
	var game
	var scene := ""
	var people: Array = [0, 0, 0, 0]
	var site := -1
	var ring_vertex := -1
	var ring_edge := -1
	var field := -1
	var storm := -1
	var storm_next := -1
	var storm_alt := -1
	var guards: Array = []
	var _vig: Texture2D
	var _shade: Texture2D

	const STOCK := [[4, 3, 2, 5, 1], [2, 6, 3, 1, 0], [7, 1, 1, 2, 3], [1, 2, 6, 3, 2]]
	const POINTS := [4, 3, 3, 4]
	const GUARDS := [1, 0, 2, 0]

	func _txt(font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
		draw_string(font, pos + Vector2(0, 1), s, align, width, size, Color(0.04, 0.03, 0.01, 0.7))
		draw_string(font, pos, s, align, width, size, col)

	func _box(preset: String, rect: Rect2, state := "") -> void:
		UITheme.kt(preset, state).draw(get_canvas_item(), rect)

	func _tex(tex: Texture2D, center: Vector2, px: float, mod := Color.WHITE) -> void:
		draw_texture_rect(tex, Rect2(center - Vector2(px, px) * 0.5, Vector2(px, px)), false, mod)

	func _person(c: Vector2, s: float, col: Color) -> void:
		draw_circle(c + Vector2(0, -s * 0.36), s * 0.2, col, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.16, -s * 0.12), c + Vector2(s * 0.16, -s * 0.12), c + Vector2(s * 0.3, s * 0.5), c + Vector2(-s * 0.3, s * 0.5)]), col)

	func _shape(c: Vector2, r: float, form: String, col: Color) -> void:
		var pts := PackedVector2Array()
		match form:
			"circle":
				for i in 20:
					pts.append(c + Vector2.from_angle(TAU * i / 20.0) * r)
			"triangle":
				pts = PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)])
			"diamond":
				pts = PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 0.9, 0), c + Vector2(0, r * 1.2), c + Vector2(-r * 0.9, 0)])
			_:
				pts = PackedVector2Array([c + Vector2(-r, -r) * 0.85, c + Vector2(r, -r) * 0.85, c + Vector2(r, r) * 0.85, c + Vector2(-r, r) * 0.85])
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, UITheme.PARCHMENT, 1.6, true)

	func _cursor(c: Vector2, player: int) -> void:
		var pid: String = PEOPLE[player]
		draw_circle(c + Vector2(0, 2), 19.0, Color(0.04, 0.03, 0.01, 0.35), false, 4.0, true)
		draw_circle(c, 19.0, UITheme.GOLD_LIGHT, false, 2.6, true)
		draw_circle(c, 23.5, Color(UITheme.GOLD_LIGHT, 0.35), false, 1.2, true)
		_shape(c + Vector2(0, -36), 9.0, str(KtArt.PEOPLE[pid].shape), Color(str(KtArt.PEOPLE[pid].color)))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -24), c + Vector2(5, -24), c + Vector2(0, -17)]), UITheme.PARCHMENT)

	func _costs(c: Vector2, cost: Array, missing := -1) -> void:
		var fb := UITheme.font_bold()
		var width := 0.0
		for r in cost.size():
			if int(cost[r]) > 0:
				width += 22.0 + (10.0 if int(cost[r]) > 1 else 0.0)
		var x := c.x - width * 0.5
		for r in cost.size():
			var n := int(cost[r])
			if n <= 0:
				continue
			var lack := r == missing
			_tex(KtArt.coin(Res.KEYS[r], 20.0), Vector2(x + 10, c.y), 20.0, Color(1, 1, 1, 0.55) if lack else Color.WHITE)
			x += 22.0
			if n > 1:
				_txt(fb, Vector2(x - 2, c.y + 6), str(n), 16, UITheme.LACQUER_LINE if lack else UITheme.GOLD_LIGHT)
				x += 10.0
	func _ring(c: Vector2, player: int, items: Array, sel: int) -> void:
		var n := items.size()
		draw_circle(c, 112.0, Color(0.09, 0.07, 0.04, 0.5), true, -1.0, true)
		draw_circle(c, 112.0, Color(UITheme.GOLD_SHADE, 0.8), false, 1.2, true)
		for i in n:
			var it: Dictionary = items[i]
			var a := -PI * 0.5 + TAU * i / float(n)
			var tc := c + Vector2.from_angle(a) * 112.0
			var rect := Rect2(tc - Vector2(48, 43), Vector2(96, 86))
			var locked: bool = it.get("locked", false)
			_box("neutral", rect, "disabled" if locked else ("focus" if i == sel else ""))
			var ic := tc + Vector2(0, -14)
			if it.icon == "person":
				_person(ic, 36.0, UITheme.OLD_GOLD if not locked else UITheme.ASH_TEXT)
			else:
				_tex(KtArt.icon(it.icon, 38.0, UITheme.ASH_TEXT if locked else UITheme.OLD_GOLD), ic, 38.0)
			if locked:
				_tex(KtArt.icon("schloss", 16.0, UITheme.ASH_TEXT), rect.position + Vector2(13, 13), 16.0)
			_costs(tc + Vector2(0, 25), it.cost, int(it.get("missing", -1)))
		_cursor(c, player)

	func _head(day: int) -> void:
		var w := size.x
		draw_rect(Rect2(0, 0, w, 38), Color(UITheme.INK_BAND, 0.9))
		draw_line(Vector2(0, 38), Vector2(w, 38), Color(UITheme.OLD_GOLD, 0.8), 1.0)
		_txt(UITheme.font_title(), Vector2(18, 26), "TAG %d" % day, 16, UITheme.GOLD_LIGHT)
		# Sonnenbogen: Morgen links, Abend rechts.
		var ac := Vector2(w * 0.5, 62.0)
		draw_arc(ac, 52.0, PI * 1.16, PI * 1.84, 32, Color(UITheme.GOLD_SHADE, 0.95), 1.3, true)
		for k in 5:
			var ta := lerpf(PI * 1.16, PI * 1.84, k / 4.0)
			draw_circle(ac + Vector2.from_angle(ta) * 52.0, 1.7, UITheme.OLD_GOLD, true, -1.0, true)
		var sun := ac + Vector2.from_angle(lerpf(PI * 1.16, PI * 1.84, 0.62)) * 52.0
		draw_circle(sun, 9.0, Color(UITheme.GOLD_LIGHT, 0.25), true, -1.0, true)
		draw_circle(sun, 5.6, UITheme.GOLD_LIGHT, true, -1.0, true)
		_tex(KtArt.seal(32.0), Vector2(w - 34, 19), 32.0)
		_txt(UITheme.font_bold(), Vector2(w - 54, 27), "10", 16, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 40)

	func _tile(i: int, you: bool) -> void:
		var pid: String = PEOPLE[i]
		var rect := Rect2(12 + (10 if you else 0), 50 + i * 102, 236, 94)
		_box("aktiv" if you else "still", rect)
		_tex(KtArt.shield(pid, 50.0), rect.position + Vector2(34, 44), 50.0)
		var light := Color(str(KtArt.PEOPLE_LIGHT[pid]))
		_txt(UITheme.font_title(), rect.position + Vector2(66, 28), NAMES[i], 15, UITheme.GOLD_LIGHT if you else light)
		_tex(KtArt.seal(34.0), rect.position + Vector2(206, 60), 34.0)
		_txt(UITheme.font_bold(), rect.position + Vector2(190, 68), str(POINTS[i]), 19, UITheme.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 32)
		_person(rect.position + Vector2(76, 60), 26.0, UITheme.OLD_GOLD)
		_txt(UITheme.font_bold(), rect.position + Vector2(90, 70), str(people[i]), 22, UITheme.GOLD_LIGHT)
		_tex(KtArt.icon("waechter", 22.0), rect.position + Vector2(136, 61), 22.0)
		_txt(UITheme.font_bold(), rect.position + Vector2(151, 70), str(GUARDS[i]), 22, UITheme.GOLD_LIGHT if GUARDS[i] > 0 else UITheme.ASH_TEXT)
		for r in Res.COUNT:
			var c := rect.position + Vector2(262 + r * 46, 26)
			var n: int = STOCK[i][r]
			_tex(KtArt.coin(Res.KEYS[r], 26.0), c, 26.0, Color(1, 1, 1, 1.0 if n > 0 else 0.45))
			if n > 0:
				_txt(UITheme.font_bold(), c + Vector2(14, 8), str(n), 20, UITheme.GOLD_LIGHT)

	func _bar() -> void:
		var w := size.x
		var h := size.y
		draw_texture_rect(_shade, Rect2(0, h - 64, w, 64), false)
		var r1 := Rect2(w - 216, h - 150, 90, 96)
		var r2 := Rect2(w - 114, h - 150, 90, 96)
		_box("neutral", r1, "selected")
		_box("neutral", r2)
		var c1 := r1.get_center() + Vector2(0, -6)
		draw_circle(c1, 31.0, Color(UITheme.GOLD_LIGHT, 0.2), true, -1.0, true)
		draw_arc(c1, 28.0, 0, TAU, 48, UITheme.GOLD_LIGHT, 2.6, true)
		_tex(KtArt.shield(PEOPLE[0], 38.0), c1 + Vector2(0, 2), 38.0)
		_tex(KtArt.icon("stern", 13.0, UITheme.GOLD_LIGHT), c1 + Vector2(0, -30), 13.0)
		_tex(KtArt.icon("handel", 44.0), r2.get_center() + Vector2(0, -6), 44.0)
		_keys([["A", "Bauen"], ["X", "Abrufen"], ["Y", "Fähigkeit"], ["Esc", "Zurück"]])

	func _keys(pairs: Array) -> void:
		var x := size.x - 24.0
		var y := size.y - 14.0
		var f := UITheme.font_body()
		var fb := UITheme.font_bold()
		for i in range(pairs.size() - 1, -1, -1):
			var tw := f.get_string_size(pairs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			x -= tw
			_txt(f, Vector2(x, y), pairs[i][1], 19, UITheme.PARCHMENT)
			var kw := maxf(26.0, fb.get_string_size(pairs[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0)
			x -= kw + 7
			var cap := Rect2(x, y - 20, kw, 26)
			draw_style_box(UITheme.kt("pergfeld"), cap)
			draw_string(fb, Vector2(x, y - 1), pairs[i][0], HORIZONTAL_ALIGNMENT_CENTER, kw, 16, UITheme.TUSCHE)
			x -= 22

	func _flight(from: Vector2, to: Vector2, t: float, r: int) -> void:
		var p := from.lerp(to, t) + Vector2(0, -sin(t * PI) * 60.0)
		draw_circle(p + Vector2(3, 9), 11.0, Color(0.04, 0.03, 0.01, 0.25), true, -1.0, true)
		_tex(KtArt.coin(Res.KEYS[r], 26.0), p, 26.0)

	func _slots(c: Vector2, total: int, mine: int, player: int) -> void:
		var wd := total * 24.0 + 16.0
		var rect := Rect2(c.x - wd * 0.5, c.y + 26, wd, 34)
		_box("plakette", rect)
		_tex(KtArt.shield(PEOPLE[player], 30.0), Vector2(rect.position.x - 12, rect.position.y + 17), 30.0)
		for k in total:
			var pc := Vector2(rect.position.x + 20 + k * 24.0, rect.position.y + 18)
			if k < mine:
				_person(pc, 24.0, UITheme.PARCHMENT)
			else:
				draw_circle(pc, 6.0, Color(UITheme.GOLD_SHADE, 0.9), false, 1.4, true)

	func _arrow(a: Vector2, b: Vector2, alpha: float) -> void:
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var s := a + d * 44.0
		var e := b - d * 30.0
		var length := s.distance_to(e)
		var k := 0.0
		while k < length - 26.0:
			var p0 := s + d * k
			var p1 := s + d * minf(k + 16.0, length - 26.0)
			draw_line(p0, p1, Color(UITheme.TUSCHE, 0.9 * alpha), 9.0, true)
			draw_line(p0, p1, Color(UITheme.PARCHMENT, alpha), 5.0, true)
			k += 26.0
		var tip := PackedVector2Array([e + d * 6.0, e - d * 24.0 + n * 16.0, e - d * 24.0 - n * 16.0])
		draw_colored_polygon(tip, Color(UITheme.PARCHMENT, alpha))
		tip.append(tip[0])
		draw_polyline(tip, Color(UITheme.TUSCHE, alpha), 2.0, true)

	func _draw() -> void:
		if scene == "" or view == null:
			return
		if _vig == null:
			var vr := UITheme.vignette()
			_vig = vr.texture
			vr.free()
			var br := UITheme.bottom_shade(64, 0.66)
			_shade = br.texture
			br.free()
		draw_texture_rect(_vig, Rect2(Vector2.ZERO, size), false)
		var own: Array = game.buildings.keys().filter(func(v): return int(game.buildings[v].player) == 0)
		match scene:
			"ueberblick":
				for v in game.buildings.keys().slice(0, 5):
					var p := int(game.buildings[v].player)
					var hx: Array = game.board.vertices[int(v)].hexes.filter(func(hi): return game.board.hexes[hi].land and int(game.board.hexes[hi].number) > 0)
					if hx.is_empty():
						continue
					var r := int(TERRAIN_RES.get(game.board.hexes[hx[0]].terrain, 0))
					_flight(view.screen_pos("vertex", int(v)), Vector2(274 + r * 46, 76 + p * 102), 0.25 + 0.13 * p, r)
				if site >= 0:
					var sp: Vector2 = view.screen_pos("vertex", site)
					_box("plakette", Rect2(sp.x - 30, sp.y - 78, 60, 16))
					draw_rect(Rect2(sp.x - 26, sp.y - 74, 31, 8), UITheme.GOLD_LIGHT)
			"bauring":
				if ring_edge >= 0:
					var ep: Vector2 = view.screen_pos("edge", ring_edge)
					draw_circle(ep, 9.0, Color(UITheme.PARCHMENT, 0.8), true, -1.0, true)
				_ring(view.screen_pos("vertex", ring_vertex), 0, [
					{"icon": "siedlung", "cost": [1, 1, 1, 1, 0]},
					{"icon": "strasse", "cost": [1, 1, 0, 0, 0]},
					{"icon": "waechter", "cost": [0, 0, 1, 1, 1]},
					{"icon": "stern", "cost": [3, 3, 0, 0, 4], "locked": true, "missing": 4},
					{"icon": "stadt", "cost": [0, 0, 0, 2, 3], "locked": true, "missing": 4},
				], 0)
			"einteilen":
				var fh: Dictionary = game.board.hexes[field]
				var fp: Vector2 = view.camera().unproject_position(Vector3(fh.pos.x, 0.3, fh.pos.y - 0.42))
				_cursor(fp, 0)
				_slots(fp, 4, 2, 0)
			"sofa":
				var marks: Array = []
				for p in 4:
					var mine: Array = game.buildings.keys().filter(func(v): return int(game.buildings[v].player) == p)
					marks.append(view.screen_pos("vertex", int(mine[mine.size() - 1])))
				_ring(marks[1], 1, [
					{"icon": "stadt", "cost": [0, 0, 0, 2, 3]},
					{"icon": "strasse", "cost": [1, 1, 0, 0, 0]},
					{"icon": "waechter", "cost": [0, 0, 1, 1, 1], "locked": true, "missing": 4},
				], 1)
				_cursor(marks[0] + Vector2(60, 34), 0)
				_cursor(marks[2] + Vector2(46, -34), 2)
				_cursor(marks[3] + Vector2(40, -30), 3)
			"sturm":
				var s0: Vector2 = view.screen_pos("hex", storm)
				if storm_next >= 0:
					var s1: Vector2 = view.screen_pos("hex", storm_next)
					_arrow(s0, s1, 0.7)
					var mid := s0.lerp(s1, 0.62)
					draw_circle(mid, 17.0, UITheme.NIGHT, true, -1.0, true)
					draw_circle(mid, 17.0, UITheme.GOLD_LIGHT, false, 1.6, true)
					_tex(KtArt.icon("waechter", 22.0, UITheme.GOLD_LIGHT), mid, 22.0)
				if storm_alt >= 0:
					_arrow(s0, view.screen_pos("hex", storm_alt), 1.0)
				for gv in guards:
					if int(gv) >= 0:
						var gp: Vector2 = view.screen_pos("vertex", int(gv))
						draw_circle(gp + Vector2(0, -20), 40.0, Color(1.0, 0.82, 0.48, 0.13), true, -1.0, true)
		_head(7)
		for i in 4:
			_tile(i, i == 0 and scene != "sofa")
		_bar()
