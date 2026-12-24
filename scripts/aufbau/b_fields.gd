extends Node3D
## Aufbau: Die Insel antwortet auf das, was auf ihr geschieht – nur Ansicht, der Regelkern weiß davon nichts.
## - Ertrag: Wo ein Insulaner geerntet hat, bleibt eine Spur (Baumstumpf, gemähter Streifen, geschorener Fleck,
##   Lehmgrube, Bruchsteine), die nach gut einem Tag wieder zuwächst; dazu springen ein paar Späne auf.
## - Auswahl: Das Feld unter dem Cursor trägt einen Saum in der Farbe des Volks; Schicken und Abrufen lassen ihn
##   kurz aufleuchten.
## - Bau: Ein fertiges Bauwerk federt kurz nach, am Boden läuft ein Ring auseinander, Staub steigt auf.
## Alles Low Poly aus dem Code. „Bewegung reduzieren“: Spuren und Saum bleiben, nichts springt oder federt.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BPeople = preload("res://scripts/aufbau/b_people.gd")
const Fx = preload("res://scripts/view/fx.gd")
const Res = preload("res://scripts/core/res.gd")

## So viele Spuren liegen höchstens auf der Insel (die älteste weicht).
const MARKS_MAX := 60
## So lange bleibt eine Spur (Tage), das letzte Fünftel wächst sie zu.
const MARK_DAYS := 1.4
const MARK_GROW := 0.28
## Späne beim Ertrag: Zahl und Dauer (Sekunden).
const CHIPS := 4
const CHIP_SECONDS := 0.5
## Saum eines Felds: innerer und äußerer Rand (Anteil des Felds; ab 0,875 ist jedes Feld flach).
const HEM_IN := 0.885
const HEM_OUT := 0.955
const HEM_Y := 0.012
const FLASH_SECONDS := 0.55
## Fertiges Bauwerk: Nachfedern und Ring am Boden (Sekunden).
const POP_SECONDS := 0.45
const RIPPLE_SECONDS := 0.6
const DUST_POOL := 6

var game: BGame
var view: BoardView
var people: BPeople
var colors: Array = []
var reduced := false
## Nur für diese Plätze leuchtet beim Ertrag der Saum des Felds (die Menschen an diesem Gerät).
var locals: Array = []

var _acts := {}  # Insulaner -> letzte Tätigkeit
var _marks: Array = []  # {node, born, hex}
var _chips: Array = []  # {node, from, vel, t}
var _hems := {}  # Hand -> {node, hex}
var _flashes: Array = []  # {node, t}
var _pops: Array = []  # {node, base, t}
var _ripples: Array = []  # {node, t}
var _dust: Array = []
var _dust_next := 0
var _seen := false
static var _meshes := {}
static var _mats := {}


func setup(g: BGame, v: BoardView, ppl: BPeople, cols: Array) -> void:
	game = g
	view = v
	people = ppl
	colors = cols
	if view != null and not view.piece_added.is_connected(_on_piece):
		view.piece_added.connect(_on_piece)


# --- Modelle ----------------------------------------------------------------------

static func _plain() -> StandardMaterial3D:
	if not _mats.has("plain"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		_mats["plain"] = m
	return _mats["plain"]


## Leuchtender Saum: ohne Schattierung, halb durchsichtig, wirft keinen Schatten.
static func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Spur je Landschaft (Ursprung am Boden).
static func mark_mesh(terrain: String) -> ArrayMesh:
	if _meshes.has(terrain):
		return _meshes[terrain]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match terrain:
		"forest":
			# Baumstumpf mit heller Schnittfläche und einem Span daneben.
			BPeople._add(st, BPeople._cyl(0.03, 0.038, 0.04, 6), BPeople._at(0, 0.02, 0), Color("#6f4a2e"))
			BPeople._add(st, BPeople._cyl(0.026, 0.026, 0.004, 6), BPeople._at(0, 0.042, 0), Color("#d9b98a"))
			BPeople._add(st, BPeople._box(Vector3(0.03, 0.008, 0.012)), BPeople._at(0.05, 0.004, 0.02, Vector3(0, 0.6, 0)), Color("#c9a274"))
		"fields":
			# Gemähter Streifen: Stoppeln in zwei Reihen und eine kleine Garbe.
			BPeople._add(st, BPeople._box(Vector3(0.15, 0.006, 0.034)), BPeople._at(0, 0.003, -0.022), Color("#c9a85c"))
			BPeople._add(st, BPeople._box(Vector3(0.15, 0.006, 0.034)), BPeople._at(0, 0.003, 0.022), Color("#bd9a50"))
			BPeople._add(st, BPeople._cyl(0.006, 0.02, 0.05, 5), BPeople._at(0.05, 0.025, 0.0), Color("#dcb45e"))
		"pasture":
			# Geschorener Fleck mit zwei Wollflocken.
			BPeople._add(st, BPeople._cyl(0.07, 0.075, 0.006, 7), BPeople._at(0, 0.003, 0), Color("#b4c98c"))
			BPeople._add(st, BPeople._ball(0.018, 5, 2), BPeople._at(0.03, 0.016, 0.015), Color("#f1ead6"))
			BPeople._add(st, BPeople._ball(0.013, 5, 2), BPeople._at(-0.028, 0.012, -0.02), Color("#e6dcc4"))
		"hills":
			# Lehmgrube: dunkle Mulde und zwei frische Ziegel.
			BPeople._add(st, BPeople._cyl(0.06, 0.068, 0.006, 7), BPeople._at(0, 0.003, 0), Color("#8a4f3c"))
			BPeople._add(st, BPeople._box(Vector3(0.04, 0.014, 0.022)), BPeople._at(0.035, 0.012, 0.012, Vector3(0, 0.4, 0)), Color("#b5644a"))
			BPeople._add(st, BPeople._box(Vector3(0.04, 0.014, 0.022)), BPeople._at(-0.03, 0.012, -0.018, Vector3(0, -0.3, 0)), Color("#a9573a"))
		_:
			# Bruchsteine.
			BPeople._add(st, BPeople._ball(0.026, 5, 2), BPeople._at(0, 0.016, 0), Color("#8b8f94"))
			BPeople._add(st, BPeople._ball(0.017, 4, 2), BPeople._at(0.036, 0.01, 0.012), Color("#a3a6aa"))
			BPeople._add(st, BPeople._ball(0.013, 4, 2), BPeople._at(-0.03, 0.008, 0.02), Color("#767a80"))
	st.generate_normals()
	_meshes[terrain] = st.commit()
	return _meshes[terrain]


## Saum eines Felds: flacher Sechseck-Rahmen (Ecken bei 30°, 90°, … wie die Felder, Kantenlänge 1).
static func hem_mesh() -> ArrayMesh:
	if _meshes.has("hem"):
		return _meshes["hem"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a0 := deg_to_rad(30.0 + 60.0 * k)
		var a1 := deg_to_rad(30.0 + 60.0 * (k + 1))
		var i0 := Vector3(cos(a0), 0, sin(a0)) * HEM_IN
		var i1 := Vector3(cos(a1), 0, sin(a1)) * HEM_IN
		var o0 := Vector3(cos(a0), 0, sin(a0)) * HEM_OUT
		var o1 := Vector3(cos(a1), 0, sin(a1)) * HEM_OUT
		for p in [i0, o0, o1, i0, o1, i1]:
			st.add_vertex(p)
	_meshes["hem"] = st.commit()
	return _meshes["hem"]


static func _chip_mesh() -> BoxMesh:
	if not _meshes.has("chip"):
		_meshes["chip"] = BPeople._box(Vector3(0.022, 0.014, 0.018))
	return _meshes["chip"]


static func _ripple_mesh() -> TorusMesh:
	if not _meshes.has("ripple"):
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.0
		t.rings = 20
		t.ring_segments = 4
		_meshes["ripple"] = t
	return _meshes["ripple"]


# --- Ablauf -----------------------------------------------------------------------

## Jedes Bild (b_screen.gd): Ernten bemerken, Spuren altern lassen, Bewegungen weiterführen.
func update(delta: float) -> void:
	if game == null:
		return
	_watch()
	_age_marks()
	_move(delta)


## Ein Insulaner hat fertig geerntet, sobald er vom Arbeiten zum Heimtragen wechselt.
func _watch() -> void:
	var now := {}
	for isl in game.islanders:
		var id := int(isl.id)
		var act := str(isl.act)
		now[id] = act
		if _seen and act == "back" and str(_acts.get(id, "")) == "work" and int(isl.carry) >= 0 and int(isl.hex) >= 0:
			harvested(isl)
	_acts = now
	_seen = true


func harvested(isl: Dictionary) -> void:
	var hi := int(isl.hex)
	var hex: Dictionary = game.board.hexes[hi]
	var at := Vector2(float(isl.x0), float(isl.y0))
	if people != null:
		var w := people.world_pos(isl)
		at = Vector2(w.x, w.z)
	# Die Spur liegt ein Stück vor dem Insulaner zum Feld hin, jede an einer etwas anderen Stelle.
	var inward: Vector2 = (hex.pos - at).normalized() if at.distance_to(hex.pos) > 0.01 else Vector2(0, 1)
	var turn := ((int(isl.id) * 5 + _marks.size() * 3) % 7 - 3) * 0.32
	var spot := at + inward.rotated(turn) * 0.13
	if people != null:
		spot = people._off_chip(spot)
	var y := people.ground_y(spot) if people != null else BoardView.TILE_H
	var node := MeshInstance3D.new()
	node.mesh = mark_mesh(str(hex.terrain))
	node.material_override = _plain()
	node.position = Vector3(spot.x, y, spot.y)
	node.rotation.y = float((int(isl.id) * 37 + game.tick) % 360) * PI / 180.0
	node.scale = Vector3.ONE * (0.01 if not reduced else 1.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_marks.append({"node": node, "born": game.tick, "hex": hi, "t": 0.0})
	if _marks.size() > MARKS_MAX:
		var old: Dictionary = _marks.pop_front()
		old.node.queue_free()
	if reduced:
		return
	var r := int(isl.carry)
	var col: Color = BPeople.LOAD_COLORS[r] if r >= 0 and r < Res.COUNT else Color.WHITE
	for k in CHIPS:
		var chip := MeshInstance3D.new()
		chip.mesh = _chip_mesh()
		chip.material_override = Paint.of(col.lightened(0.08 * (k % 2)))
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chip)
		var a := TAU * (k + 0.37 * (int(isl.id) % 3)) / CHIPS
		_chips.append({"node": chip, "from": node.position + Vector3(0, 0.03, 0),
			"vel": Vector3(cos(a) * 0.32, 0.95, sin(a) * 0.32), "t": 0.0, "spin": 6.0 + k * 2.0})
	if locals.has(int(isl.player)):
		flash_hex(hi, col.lightened(0.35))


## Kleiner Vorrat einfarbiger Materialien.
class Paint:
	static var _cache := {}

	static func of(col: Color) -> StandardMaterial3D:
		var key := col.to_html()
		if not _cache.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.roughness = 1.0
			_cache[key] = m
		return _cache[key]


func _age_marks() -> void:
	var life := maxf(1.0, float(game.ticks(float(game.acfg.get("day_seconds", 40)) * MARK_DAYS)))
	for i in range(_marks.size() - 1, -1, -1):
		var m: Dictionary = _marks[i]
		var age := float(game.tick - int(m.born)) / life
		if age >= 1.0 or age < 0.0:
			m.node.queue_free()
			_marks.remove_at(i)
		elif age > 0.8:
			# Wächst zu: sinkt weich in den Boden.
			var k := 1.0 - (age - 0.8) / 0.2
			m.node.scale = Vector3(1.0, maxf(0.02, k), 1.0) * lerpf(0.6, 1.0, k)


func _hex_pos(hi: int) -> Vector3:
	var p: Vector2 = game.board.hexes[hi].pos
	return Vector3(p.x, BoardView.TILE_H + HEM_Y, p.y)


## Saum am Feld unter dem Cursor der Hand key (hi < 0: keiner).
func select_hex(key: int, hi: int, col: Color) -> void:
	var cur: Dictionary = _hems.get(key, {})
	if hi < 0:
		if not cur.is_empty():
			cur.node.queue_free()
			_hems.erase(key)
		return
	if cur.is_empty():
		var node := MeshInstance3D.new()
		node.mesh = hem_mesh()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = _glow(Color(col, 0.7))
		add_child(node)
		cur = {"node": node, "hex": -1, "t": 0.0}
		_hems[key] = cur
	if int(cur.hex) != hi:
		cur.hex = hi
		cur.t = 0.0
		cur.node.position = _hex_pos(hi)
	(cur.node.material_override as StandardMaterial3D).albedo_color = Color(col, (cur.node.material_override as StandardMaterial3D).albedo_color.a)


## Der Saum eines Felds leuchtet kurz auf (geschickt, abgerufen, geerntet).
func flash_hex(hi: int, col: Color) -> void:
	if hi < 0 or hi >= game.board.hexes.size():
		return
	var node := MeshInstance3D.new()
	node.mesh = hem_mesh()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = _glow(Color(col, 0.9))
	node.position = _hex_pos(hi) + Vector3(0, 0.004, 0)
	add_child(node)
	_flashes.append({"node": node, "t": 0.0})


## Ein Bauwerk ist fertig (BoardView.piece_added): nachfedern, Ring am Boden, Staub.
func _on_piece(node: Node3D, kind: String) -> void:
	if kind == "storm" or not is_instance_valid(node):
		return
	var at := node.position
	var ring := MeshInstance3D.new()
	ring.mesh = _ripple_mesh()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _glow(Color("#ffe6b0", 0.0 if reduced else 0.8))
	ring.position = Vector3(at.x, BoardView.TILE_H + 0.02, at.z)
	ring.scale = Vector3(0.12, 0.05, 0.12)
	add_child(ring)
	_ripples.append({"node": ring, "t": 0.0, "wide": 0.52 if kind != "road" else 0.36})
	if reduced:
		return
	node.set_meta("fx_moving", true)
	_pops.append({"node": node, "base": node.scale, "t": 0.0})
	_apply_pop(_pops[-1])
	if not is_inside_tree():
		return
	if _dust.size() < DUST_POOL:
		var p := Fx.make_dust()
		add_child(p)
		_dust.append(p)
		_dust_next = _dust.size() - 1
	var d: CPUParticles3D = _dust[_dust_next]
	_dust_next = (_dust_next + 1) % _dust.size()
	d.position = Vector3(at.x, BoardView.TILE_H + 0.04, at.z)
	d.restart()
	d.emitting = true


## Nachfedern: erst gestaucht, dann kurz über die Größe hinaus, dann ruhig.
static func pop_scale(k: float) -> Vector3:
	k = clampf(k, 0.0, 1.0)
	var sq := 1.0 - 0.3 * cos(k * PI * 2.5) * (1.0 - k) * (1.0 - k)
	return Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))


func _apply_pop(p: Dictionary) -> void:
	var b: Vector3 = p.base
	p.node.scale = b * pop_scale(float(p.t) / POP_SECONDS)


func _move(delta: float) -> void:
	for i in range(_marks.size() - 1, -1, -1):
		var m: Dictionary = _marks[i]
		if float(m.t) < MARK_GROW and not reduced:
			m.t = float(m.t) + delta
			var k := clampf(float(m.t) / MARK_GROW, 0.0, 1.0)
			# Taucht mit kleinem Überschwinger auf.
			m.node.scale = Vector3.ONE * (1.0 + 0.18 * sin(k * PI)) * k
	for i in range(_chips.size() - 1, -1, -1):
		var c: Dictionary = _chips[i]
		c.t = float(c.t) + delta
		var t := float(c.t)
		if t >= CHIP_SECONDS:
			c.node.queue_free()
			_chips.remove_at(i)
			continue
		var v: Vector3 = c.vel
		c.node.position = c.from + v * t + Vector3(0, -2.4 * t * t, 0)
		c.node.rotation = Vector3(t * float(c.spin), t * float(c.spin) * 0.7, 0)
		c.node.scale = Vector3.ONE * (1.0 - smoothstep(0.6, 1.0, t / CHIP_SECONDS))
	for key in _hems:
		var h: Dictionary = _hems[key]
		h.t = float(h.t) + delta
		var mat: StandardMaterial3D = h.node.material_override
		# Ruhiges Atmen statt Blinken.
		mat.albedo_color.a = 0.7 if reduced else 0.62 + 0.16 * sin(float(h.t) * 3.2)
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Dictionary = _flashes[i]
		f.t = float(f.t) + delta
		var k := float(f.t) / FLASH_SECONDS
		if k >= 1.0:
			f.node.queue_free()
			_flashes.remove_at(i)
			continue
		var mat: StandardMaterial3D = f.node.material_override
		mat.albedo_color.a = 0.9 * (1.0 - k) * (1.0 - k)
		if not reduced:
			f.node.scale = Vector3.ONE * (1.0 + 0.03 * sin(k * PI))
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r.t = float(r.t) + delta
		var k := float(r.t) / RIPPLE_SECONDS
		if k >= 1.0:
			r.node.queue_free()
			_ripples.remove_at(i)
			continue
		var wide := lerpf(0.12, float(r.wide), 1.0 - (1.0 - k) * (1.0 - k))
		r.node.scale = Vector3(wide, 0.05, wide)
		(r.node.material_override as StandardMaterial3D).albedo_color.a = 0.0 if reduced else 0.8 * (1.0 - k)
	var done := false
	for i in range(_pops.size() - 1, -1, -1):
		var p: Dictionary = _pops[i]
		if not is_instance_valid(p.node):
			_pops.remove_at(i)
			continue
		p.t = float(p.t) + delta
		if float(p.t) >= POP_SECONDS:
			p.node.scale = p.base
			p.node.remove_meta("fx_moving")
			_pops.remove_at(i)
			done = true
		else:
			_apply_pop(p)
	if done and view != null:
		view.rebatch()


# --- Für Tests und Bildwerkzeuge ----------------------------------------------------

func marks() -> int:
	return _marks.size()


func marks_on(hi: int) -> int:
	return _marks.filter(func(m): return int(m.hex) == hi).size()


func hem_hex(key: int) -> int:
	return int(_hems[key].hex) if _hems.has(key) else -1


func flashes() -> int:
	return _flashes.size()


func pops() -> int:
	return _pops.size()


func ripples() -> int:
	return _ripples.size()
