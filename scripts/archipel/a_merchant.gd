extends Node3D
## Der Fahrende Händler auf der Karte: beflaggtes Handelsschiff mit gestreiftem Segel und ein Marktstand an der
## Küste der Heimatinsel des Spielers am Zug, solange seine günstigen Tausche gelten. Reine Ansicht: Er kommt und
## geht von selbst mit dem Spielstand (sync) und hält das Spiel nie auf.

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

## Anfahrt und Abfahrt in Sekunden, dazwischen bleibt er mindestens STAY sichtbar (auch bei schnellen Computern).
const SAIL_IN := 1.4
const SAIL_OUT := 1.2
const STAY := 0.9
## So viel vom Seeweg ist zu sehen (Feld-Einheiten).
const WAY := 4.0
const SHIP_SCALE := 2.7
const BERTH_YAW := -0.55
const STALL_SCALE := 2.3
const BUNTING: Array[Color] = [Color("#c8463a"), Color("#f2c14e"), Color("#2f9c90"), Color("#f7e6c4")]

var reduced := false
## Bei wem er gerade ist (-1 = nicht da).
var player := -1
var _game: AGame
var _extras: AExtras
var _ship: Node3D
var _stall: Node3D
var _sign: Label3D
var _path := PackedVector2Array()
var _u := 0.0
var _since := 0.0
var _leaving := false
var _time := 0.0


func setup(g: AGame, extras: AExtras) -> void:
	_game = g
	_extras = extras


## Gleicht den Händler mit dem Spielstand ab: kommt, zählt seine Tausche herunter, fährt ab.
func sync() -> void:
	var here := _game.current if _game.merchant_left > 0 else -1
	if here >= 0 and here != player:
		_clear()
		_arrive(here)
	elif here < 0 and player >= 0:
		_leaving = true
	if here >= 0:
		_leaving = false
		_sign.text = "%d:1 ×%d" % [int(_game.rules.get("merchant_rate", 2)), _game.merchant_left]


## Küstenecke der Heimatinsel ohne Dorf und Hafen, möglichst rechts hinten: dort verdeckt ihn kein Fenster.
func _spot(p: int) -> int:
	var best := -1
	var score := -INF
	for v in _game.island_vertices(_game.players[p].home):
		var vert: Dictionary = _game.board.vertices[v]
		if not vert.coastal or _game.village[v] >= 0 or _game.harbor[v]:
			continue
		var s: float = vert.pos.x - 0.6 * vert.pos.y
		if s > score:
			best = v
			score = s
	return best


func _arrive(p: int) -> void:
	var v := _spot(p)
	if v < 0:
		return
	player = p
	_path = _way(p, v)
	_ship = ship()
	_ship.scale = Vector3.ONE * SHIP_SCALE
	add_child(_ship)
	_stall = stall()
	var inland := -_extras.lanes.sea_dir(v)
	_stall.position = _extras.vertex_pos(v) + Vector3(inland.x, 0, inland.y) * 0.3
	_stall.rotation.y = 0.15
	add_child(_stall)
	_sign = Label3D.new()
	_sign.font = UITheme.font_bold()
	_sign.font_size = 96
	_sign.outline_size = 34
	_sign.pixel_size = 0.0046
	_sign.modulate = Color.WHITE
	_sign.outline_modulate = Color("#3a1d0c")
	_sign.shaded = false
	_sign.render_priority = 2
	_sign.outline_render_priority = 1
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.no_depth_test = true
	_sign.position = _stall.position + Vector3(-0.1, 0.78, 0)
	add_child(_sign)
	_since = 0.0
	_u = 1.0 if reduced else 0.0
	_place()


## Letztes Stück des Seewegs zum Liegeplatz vor Ecke v, vom nächsten fremden Ufer her.
func _way(p: int, v: int) -> PackedVector2Array:
	var here: Vector2 = _game.board.vertices[v].pos
	var from := -1
	for o in _game.board.vertices.size():
		var vert: Dictionary = _game.board.vertices[o]
		if vert.coastal and not _game.island_vertices(_game.players[p].home).has(o) \
				and (from < 0 or vert.pos.distance_to(here) < _game.board.vertices[from].pos.distance_to(here)):
			from = o
	var curve: Curve2D = _extras.lanes.route(from, v) if from >= 0 else Curve2D.new()
	if curve.point_count < 2:
		return PackedVector2Array([_extras.lanes.berth(v)])
	# Etwas vor dem Liegeplatz halten, damit das große Segel den Stand nicht verdeckt.
	var length := curve.get_baked_length() - 0.45
	var start := maxf(0.0, length - WAY)
	var out := PackedVector2Array()
	for i in 41:
		out.append(curve.sample_baked(lerpf(start, length, i / 40.0)))
	return out


func _clear() -> void:
	for n in [_ship, _stall, _sign]:
		if n != null:
			n.queue_free()
	_ship = null
	_stall = null
	_sign = null
	player = -1
	_leaving = false


func _process(delta: float) -> void:
	if player < 0:
		return
	_time += delta
	delta *= Tempo.rate()
	_since += delta
	if not _leaving:
		_u = 1.0 if reduced else minf(1.0, _u + delta / SAIL_IN)
	elif _since > SAIL_IN + STAY or _u < 1.0:
		_u = 0.0 if reduced else maxf(0.0, _u - delta / SAIL_OUT)
		if _u <= 0.0:
			_clear()
			return
	_place()


## Stellt Schiff, Stand und Schild für den Stand der Fahrt _u (0 = draußen, 1 = angelegt) auf.
func _place() -> void:
	var t := smoothstep(0.0, 1.0, _u) * (_path.size() - 1)
	var i := int(t)
	var at := _path[i].lerp(_path[mini(i + 1, _path.size() - 1)], t - i)
	var dir := _path[mini(i + 2, _path.size() - 1)] - _path[maxi(i - 2, 0)]
	# Wie die anderen Schiffe: Im Nebel taucht er unter, und draußen verschwindet er weich.
	var mist := smoothstep(0.25, 0.8, _extras.fog.density(at))
	_ship.visible = mist < 1.0
	_ship.position = Vector3(at.x, AExtras.SHIP_Y - 0.9 * mist + (0.0 if reduced else sin(_time * 1.4) * 0.015), at.y)
	if dir.length() > 0.001:
		var yaw := atan2(dir.x, dir.y) + (PI if _leaving else 0.0)
		# Am Liegeplatz dreht er bei: Das gestreifte Segel zeigt zum Betrachter.
		_ship.rotation.y = lerp_angle(yaw, BERTH_YAW, smoothstep(0.7, 1.0, _u))
	_ship.scale = Vector3.ONE * SHIP_SCALE * smoothstep(0.0, 0.2, _u)
	# Der Stand klappt auf, sobald das Schiff da ist.
	var open := smoothstep(0.75, 1.0, _u)
	_stall.visible = open > 0.0
	_stall.scale = Vector3.ONE * STALL_SCALE * maxf(0.01, open)
	_sign.visible = open > 0.9 and not _leaving


# ---------------------------------------------------------------- Formen

## Handelsschiff: breiter Rumpf mit Zierstreifen, gestreiftes Segel, Wimpelkette, Laterne, Kisten. Bug nach +z.
static func ship() -> Node3D:
	var n := Node3D.new()
	var hull := Color("#9c4f35")
	Models.box(n, Vector3(0.15, 0.06, 0.3), hull)
	var bow := Models.roof(n, Vector3(0.15, 0.12, 0.06), hull)
	bow.rotation.x = PI * 0.5
	bow.position = Vector3(0, 0.03, 0.21)
	Models.box(n, Vector3(0.156, 0.016, 0.304), TraderSign.CREAM, Vector3(0, 0.044, 0))
	Models.box(n, Vector3(0.12, 0.02, 0.26), Models.WOOD, Vector3(0, 0.055, 0))
	# Heck mit kleinem Aufbau und Laterne.
	Models.box(n, Vector3(0.14, 0.07, 0.07), hull.lightened(0.08), Vector3(0, 0.06, -0.12))
	Models.box(n, Vector3(0.16, 0.012, 0.09), TraderSign.ORANGE, Vector3(0, 0.13, -0.12))
	Models.box(n, Vector3(0.01, 0.1, 0.01), Models.WOOD_DARK, Vector3(0, 0.14, -0.15))
	Models.cyl(n, 0.018, 0.018, 0.035, 6, Models.FIRE, Vector3(0, 0.24, -0.15), 1.6)
	Models.cyl(n, 0.024, 0.003, 0.016, 6, Models.WOOD_DARK, Vector3(0, 0.275, -0.15))
	# Mast mit Segel in Streifen, jeder etwas weiter vorn als der Rand (gebläht).
	Models.box(n, Vector3(0.016, 0.38, 0.016), Models.WOOD_DARK, Vector3(0, 0.06, 0.02))
	Models.box(n, Vector3(0.31, 0.014, 0.014), Models.WOOD_DARK, Vector3(0, 0.36, 0.03))
	for i in 7:
		# Leicht zurückgelehnt, damit die Streifen auch von schräg oben zu sehen sind.
		var strip := Models.box(n, Vector3(0.042, 0.27, 0.012), TraderSign.ORANGE if i % 2 == 0 else TraderSign.CREAM,
			Vector3((i - 3) * 0.042, 0.1, 0.085 - absf(i - 3) * 0.008))
		strip.rotation.x = -0.35
	Models.box(n, Vector3(0.07, 0.035, 0.008), BUNTING[0], Vector3(0.035, 0.405, 0.02))
	# Wimpelketten vom Masttopp zu Bug und Heck.
	for line in [[Vector3(0, 0.43, 0.02), Vector3(0, 0.1, 0.24)], [Vector3(0, 0.43, 0.02), Vector3(0, 0.29, -0.15)]]:
		for i in 5:
			var pos: Vector3 = line[0].lerp(line[1], (i + 1) / 6.0) - Vector3(0, 0.03 + 0.02 * sin((i + 1) / 6.0 * PI), 0)
			Models.roof(n, Vector3(0.008, 0.032, 0.03), BUNTING[i % 4], pos).rotation.x = PI
	# Ladung
	Models.box(n, Vector3(0.05, 0.045, 0.05), Models.GOODS_COLORS[5], Vector3(-0.03, 0.075, -0.045))
	Models.box(n, Vector3(0.04, 0.035, 0.04), Models.GOODS_COLORS[3], Vector3(0.03, 0.075, -0.05))
	Models.ball(n, Vector3(0.022, 0.028, 0.022), Models.GOODS_COLORS[2], Vector3(0.03, 0.095, 0.1))
	return n


## Marktstand mit gestreiftem Dach, Auslage und Laterne.
static func stall() -> Node3D:
	var n := Node3D.new()
	Models.cyl(n, 0.17, 0.18, 0.012, 8, Color("#e6dcc0"))
	Models.box(n, Vector3(0.2, 0.06, 0.08), Models.WOOD, Vector3(0, 0.012, 0.03))
	Models.box(n, Vector3(0.22, 0.012, 0.1), TraderSign.CREAM, Vector3(0, 0.072, 0.03))
	for x in [-0.1, 0.1]:
		for z in [-0.06, 0.07]:
			Models.box(n, Vector3(0.012, 0.19 if z < 0.0 else 0.16, 0.012), Models.WOOD_DARK, Vector3(x, 0.012, z))
	for i in 7:
		var strip := Models.box(n, Vector3(0.038, 0.012, 0.2), TraderSign.ORANGE if i % 2 == 0 else TraderSign.CREAM, Vector3((i - 3) * 0.038, 0.18, 0.01))
		strip.rotation.x = 0.28
	for i in 3:
		Models.box(n, Vector3(0.04, 0.028, 0.04), Models.GOODS_COLORS[[5, 6, 3][i]], Vector3((i - 1) * 0.06, 0.084, 0.035))
	Models.box(n, Vector3(0.05, 0.05, 0.05), Models.GOODS_COLORS[5], Vector3(0.16, 0.0, 0.07))
	Models.cyl(n, 0.014, 0.014, 0.028, 6, Models.FIRE, Vector3(-0.12, 0.12, 0.1), 1.6)
	return n
