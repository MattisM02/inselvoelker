extends Node3D
## Seewege auf der Karte: dezente, weiche Bahnen in Volksfarbe, über die Bugwellen nach Hause laufen. Ein Seeweg
## verbindet dauerhaft wie eine Straße; was die Insel bringt, liegt sofort im Lager (keine Ladung, keine Schilder).
## Reine Ansicht; die Schiffe selbst pendeln in a_fleet.gd.

const AGame = preload("res://scripts/archipel/a_game.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Tempo = preload("res://scripts/core/tempo.gd")

## Bugwellen auf den Seewegen: Bildpunkte je Sekunde, Abstand in Bildpunkten (auf 1, 1/2 oder 1/4 Feld gerundet).
## Deckkraft der Seewege (eigene, fremde) und Stärke der hellen Wellen auf der eigenen.
const LINE_MINE := 0.6
const LINE_OTHER := 0.45
const LINE_WAVES := 0.35
## Die Linie beginnt so weit vor der Ecke (Kopf des Stegs, Sealanes.PIER_END).
const PIER_GAP := 0.9
const WAKE_SPEED := 27.0
const WAKE_GAP := 30.0
const WAKE := preload("res://assets/shaders/sea_wake.gdshader")
## Höhe der Bahnen knapp über dem Wasser.
const LINE_Y := BoardView.SEA_H + 0.06
const HALF := 0.34  # halbe Breite des Bandes samt weichem Rand

var s  # a_screen.gd
var _lines: Array[MeshInstance3D] = []
var _shown: Array = []
var _fog_busy := false
var _travel := 0.0
## Weltmaß eines Bildpunkts beim letzten Bild: Die Bugwellen laufen damit auf dem Bildschirm immer gleich schnell.
var _unit := 0.02


func _init(screen) -> void:
	s = screen


## Wessen Seewege „eigene“ sind: der Mensch am Zug, sonst der einzige bzw. erste Mensch an diesem Gerät.
func viewer() -> int:
	if s._is_local(s.game.current):
		return s.game.current
	for p in s.seats.size():
		if s._is_local(p):
			return p
	return s.game.current


func _process(delta: float) -> void:
	if not s.instant() and not bool(s.settings.get("reduce_motion", false)):
		# Nach Hause, in fester Geschwindigkeit auf dem Bildschirm, egal wie die Kamera fährt oder zoomt (A-06).
		# Alle Wellenabstände teilen 1.0: So bleibt _travel klein und genau, ohne dass eine Welle springt.
		_travel = fposmod(_travel - delta * WAKE_SPEED * _unit, 1.0)
	_sync_lines()


# ---------------------------------------------------------------- Linien

func _sync_lines() -> void:
	var busy: bool = s.extras.fog._blend < 1.0
	var drawn: Array = s.extras.fleet.drawn
	# Auch wenn der Nebel gewichen ist: Deckung der Linien neu bestimmen.
	if not is_same(drawn, _shown) or (_fog_busy and not busy):
		_shown = drawn
		for node in _lines:
			node.queue_free()
		_lines.clear()
		for way in drawn:
			var node := MeshInstance3D.new()
			var ends := _to_piers(way)
			node.mesh = _band(ends[0], ends[1], ends[2])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = ShaderMaterial.new()
			node.material_override.shader = WAKE
			node.material_override.render_priority = -3  # unter Schiffen und Nebel
			node.set_meta("player", way.player)
			add_child(node)
			_lines.append(node)
	_fog_busy = busy
	var cam: Camera3D = s.view.camera()
	if cam == null or not cam.is_inside_tree():
		return
	# Gleich dick bei jedem Zoom, wie in der Seekarte.
	var goal: Dictionary = s.view.camera_goal()
	var far: float = cam.global_position.distance_to(goal.target)
	var unit: float = 2.0 * far * tan(deg_to_rad(cam.fov) * 0.5) / s.get_viewport().get_visible_rect().size.y
	_unit = unit
	var gap := wake_period(unit)
	var me := viewer()
	for node in _lines:
		var p: int = node.get_meta("player")
		var mine := p == me
		var m: ShaderMaterial = node.material_override
		var c: Color = s.color_of(p)
		# Dunkle Farben decken stärker und leuchten etwas, helle bleiben zart: So heben sich die Wellen von beiden ab.
		c.a = lerpf(0.85, 0.4, smoothstep(0.3, 0.8, c.get_luminance()))
		m.set_shader_parameter("tint", Color.from_hsv(c.h, c.s, minf(1.0, c.v * 1.2), c.a))
		# Dezent: weiche, halbdurchsichtige Bahn, die man vom Sofa aus noch erkennt; die eigene etwas deutlicher.
		m.set_shader_parameter("strength", LINE_MINE if mine else LINE_OTHER)
		m.set_shader_parameter("radius", clampf((3.4 if mine else 2.4) * unit, 0.02, 0.1))
		m.set_shader_parameter("period", gap)
		m.set_shader_parameter("waves", LINE_WAVES if mine else 0.0)
		m.set_shader_parameter("travel", _travel)


## Abstand der Bugwellen in Feldmaß: nur 1, 1/2 oder 1/4. Ein Zoom ändert ihn nie stufenlos (das schob die Wellen
## früher rasend über die Linie); beim Wechsel der Stufe bleibt jede zweite Welle genau, wo sie war.
static func wake_period(unit: float) -> float:
	var n := clampi(roundi(log(1.0 / maxf(WAKE_GAP * unit, 0.001)) / log(2.0)), 0, 2)
	return 1.0 / float(1 << n)


## Linie samt Nachbar-Angaben, an beiden Enden in weichem Bogen bis an den Kopf des Stegs verlängert: So endet sie
## sauber am Steg, auch wenn gerade kein Schiff davor liegt.
func _to_piers(way: Dictionary) -> Array:
	var pts: PackedVector2Array = way.pts
	var other: PackedVector2Array = way.beside[0]
	var across: PackedVector2Array = way.beside[1]
	var route: Dictionary = s.game.players[int(way.player)].routes.get(int(way.island), {})
	if pts.size() < 3 or int(route.get("home_v", -1)) < 0 or int(route.get("far_v", -1)) < 0:
		return [pts, other, across]
	var lanes = s.extras.fleet.lanes
	var head := _lead_in(lanes.berth(int(route.home_v), PIER_GAP), lanes.sea_dir(int(route.home_v)), pts[0], pts[1] - pts[0])
	var tail := _lead_in(lanes.berth(int(route.far_v), PIER_GAP), lanes.sea_dir(int(route.far_v)), pts[-1], pts[-2] - pts[-1])
	tail.reverse()
	var out := head + pts + tail
	var o := PackedVector2Array()
	var a := PackedVector2Array()
	for i in head.size():
		o.append(Vector2.INF)
		a.append(Vector2.ZERO)
	o.append_array(other)
	a.append_array(across)
	for i in tail.size():
		o.append(Vector2.INF)
		a.append(Vector2.ZERO)
	return [out, o, a]


## Punkte (alle gut 0,1) vom Steg p (hinaus in Richtung d) bis kurz vor q, wo die Linie in Richtung e weiterläuft.
static func _lead_in(p: Vector2, d: Vector2, q: Vector2, e: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var dist := p.distance_to(q)
	if dist < 0.05:
		return out
	var k := dist * 0.45
	var c1 := p + d.normalized() * k
	var c2 := q - e.normalized() * k
	var n := maxi(2, ceili(dist / 0.1))
	for i in n:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + q * t * t * t)
	return out


## Band entlang der Linie pts (von zu Hause aus). UV = Länge und Abstand zur Mitte, UV2.x = Abstand zur Mitte einer
## früheren Linie (nächster Punkt other, Querrichtung across): Wo beide übereinander liegen, malt nur die frühere. Im Nebel durchsichtig.
func _band(pts: PackedVector2Array, other: PackedVector2Array, across: PackedVector2Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var others := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var run := 0.0
	var long := 0.0
	for i in range(1, pts.size()):
		long += pts[i].distance_to(pts[i - 1])
	for i in pts.size():
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var side := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
		var clear := 1.0 - smoothstep(0.2, 0.6, s.extras.fog.density(pts[i]))
		clear *= smoothstep(0.0, 0.12, run) * smoothstep(0.0, 0.12, long - run)
		for e in [-HALF, HALF]:
			var q: Vector2 = pts[i] + side * e
			verts.append(Vector3(q.x, LINE_Y, q.y))
			uvs.append(Vector2(run, e))
			others.append(Vector2((q - other[i]).dot(across[i]) if other[i] != Vector2.INF else 9.0, 0.0))
			cols.append(Color(1, 1, 1, clear))
		if i > 0:
			var n := i * 2
			idx.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = others
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
