extends Node3D
## Der Fahrende Händler auf der Karte: Sein beflaggtes Schiff mit gestreiftem Segel kommt vom Meer zum Hafen des
## Spielers am Zug (ohne Hafen: an die Küste bei seinem Dorf), daneben ein Marktstand, solange seine Tausche gelten. Reine Ansicht: Er kommt und
## geht von selbst mit dem Spielstand (sync) und hält das Spiel nie auf.

const Tempo = preload("res://scripts/core/tempo.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const Models = preload("res://scripts/archipel/a_models.gd")
const ShipModels = preload("res://scripts/archipel/a_ship_models.gd")
const Track = preload("res://scripts/archipel/a_track.gd")
const TraderSign = preload("res://scripts/ui/trader_sign.gd")
const MonumentSite = preload("res://scripts/archipel/a_monument_site.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")

## So viele Sekunden bleibt sein Stand mindestens stehen (auch bei schnellen Computern).
const STAY := 3.5
## So lange nach der Ankunft des Händlers im Spiel klappt sein Stand auf (er wartet nicht auf das Schiff).
const OPEN_AT := 0.5
## So weit draußen taucht er auf (Feld-Einheiten).
const WAY := 2.4
## Wie viel schneller als ein Frachtschiff er beschleunigt und bremst.
const HASTE := 3.5
const SHIP_SCALE := 2.2
## Sein Liegeplatz vor der Ecke: Rahe 0,34 halb breit, der Steg endet bei 0,92. Liegt dort ein Schiff oder führt ein Seeweg vorbei, daneben.
const BERTH := 1.5
const STALL_SCALE := 2.3
const BUNTING: Array[Color] = [Color("#c8463a"), Color("#f2c14e"), Color("#2f9c90"), Color("#f7e6c4")]

var reduced := false
## Bei wem er gerade ist (-1 = nicht da).
var player := -1
var _game: AGame
var _extras: AExtras
var _ship: AFleet.Ship
## Schiffe früherer Besuche, die gerade abfahren.
var _gone: Array[AFleet.Ship] = []
var _stall: Node3D
var _sign: Label3D
var _from := Vector2.ZERO
var _out := Vector2.ZERO
var _since := 0.0
var _open := 0.0
var _leaving := false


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


## Ecke, an der er festmacht: ein freier Hafen des Spielers, sonst irgendeiner, sonst die Küste bei seinem Dorf.
## Möglichst rechts hinten: dort verdeckt ihn kein Fenster.
func _port(p: int) -> int:
	var best := -1
	var score := -INF
	for v in _game.villages_of(p):
		var vert: Dictionary = _game.board.vertices[v]
		if not vert.coastal:
			continue
		var s: float = vert.pos.x - 0.6 * vert.pos.y
		if _game.harbor[v]:
			s += 1000.0 if _extras.fleet._holder(v, null) == null else 500.0
		if s > score:
			best = v
			score = s
	return best if best >= 0 else _spot(p, Vector2.INF)


## Freie Küstenecke der Heimatinsel (für den Stand), möglichst nahe an near.
func _spot(p: int, near: Vector2) -> int:
	var best := -1
	var score := -INF
	for v in _game.board.vertices.size():
		var vert: Dictionary = _game.board.vertices[v]
		if not vert.coastal or _game.village[v] >= 0 or _game.harbor[v]:
			continue
		if near == Vector2.INF and not _game.island_vertices(_game.players[p].home).has(v):
			continue
		var s: float = vert.pos.x - 0.6 * vert.pos.y if near == Vector2.INF else -near.distance_to(vert.pos)
		if s > score:
			best = v
			score = s
	return best


func _arrive(p: int) -> void:
	var port := _port(p)
	if port < 0:
		return
	var here: Vector2 = _game.board.vertices[port].pos
	var v := port if not _game.harbor[port] and _game.village[port] < 0 else _spot(p, here)
	player = p
	_ship = _sail_in(port)
	_stall = stall()
	var inland := -_extras.lanes.sea_dir(v)
	_stall.position = _extras.vertex_pos(v) + Vector3(inland.x, 0, inland.y) * 0.3
	_stall.rotation.y = 0.15
	add_child(_stall)
	_sign = sign_label()
	_sign.position = _stall.position + Vector3(-0.1, 0.78, 0)
	add_child(_sign)
	_since = 0.0
	_open = 1.0 if reduced else 0.0
	_place()


## Sein Schiff kommt vom offenen Meer und legt sich längsseits vor Ecke v; liegt dort schon eins, daneben.
func _sail_in(v: int) -> AFleet.Ship:
	var fleet := _extras.fleet
	var lanes := _extras.lanes
	var out := lanes.sea_dir(v)
	var taken: bool = _game.harbor[v] and fleet._holder(v, null) != null
	var at := fleet.guest_berth(v, BERTH)
	var s := AFleet.Ship.new()
	s.num = -1  # hat Vorfahrt
	s.beat = 1.7
	s.node = ship()
	s.scale = SHIP_SCALE
	s.haste = HASTE
	add_child(s.node)
	var way: Track = null
	if not reduced:
		way = _way_in(at, out, _blocks(at))
		if way == null:
			way = _way_in(at, out, PackedVector2Array())
	_from = at
	_out = out
	var along := Vector2(-out.y, out.x)
	s.pos = at
	s.yaw = atan2(along.x, along.y)
	if way != null:
		way.ports = [-1 if taken else v]
		s.track = way
		_from = way.at(0.0)
		s.pos = _from
		var d := way.dir(0.0)
		s.yaw = atan2(d.x, d.y)
		s.v = way.limit(0.0)
	s.was = s.pos
	s.was_yaw = s.yaw
	if _game.harbor[v] and not taken:
		fleet.held[v] = s
		s.port = v
	fleet.guests.append(s)
	return s


## Schiffe rings um at, fahrende auch dort, wo sie sind, wenn er vorbeikommt.
func _blocks(at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for o in _extras.fleet.ships:
		if o.pos != Vector2.INF and o.pos.distance_to(at) < WAY + 1.0:
			out.append(o.pos)
			if o.v > 0.1:
				out.append(o.pos + o.heading() * o.v * 1.2)
	return out


## Kürzeste freie Anfahrt aus WAY Entfernung; null, wenn alles Land oder besetzt ist.
func _way_in(at: Vector2, out: Vector2, blocks: PackedVector2Array) -> Track:
	var lanes := _extras.lanes
	for turn: float in [0.5, -0.5, 0.0, 0.9, -0.9, 1.25, -1.25]:
		var from := at + out.rotated(turn) * WAY
		if lanes.land_dist(from) < 1.7:
			continue
		# Kommt er von rechts, läuft er nach links ein, und umgekehrt.
		var along := Vector2(-out.y, out.x) * (-1.0 if turn > 0.0 else 1.0)
		for side: Vector2 in [along, -along]:
			var way := lanes.detour(from, at, side, blocks, HASTE)
			if way != null and way.length < WAY * 1.4:
				return way
	return null


## Schiff legt ab und fährt im Bogen wieder hinaus; der Stand ist sofort weg.
func _clear() -> void:
	for n in [_stall, _sign]:
		if n != null:
			n.queue_free()
	_stall = null
	_sign = null
	player = -1
	_leaving = false
	if _ship != null:
		var way: Track = null
		if not reduced and _ship.pos.distance_to(_from) > 0.3:
			way = _extras.lanes.leave(_ship.pos, _ship.heading(), _out, WAY, _blocks(_ship.pos), HASTE)
		if way != null:
			way.ports = []
			_ship.s = 0.0
			_ship.docked = false
			_ship.gone = 0.0
		_ship.track = way
		_gone.append(_ship)
	_ship = null


func _sink(s: AFleet.Ship) -> void:
	_extras.fleet.free_port(s)
	_extras.fleet.guests.erase(s)
	s.node.queue_free()


func _process(delta: float) -> void:
	# Draußen taucht er weich auf und verschwindet weich.
	if _ship != null:
		_ship.size = 1.0 if reduced else smoothstep(0.0, 0.8, _ship.pos.distance_to(_from) + 0.25 * _since)
	for s in _gone.duplicate():
		if s.track != null and not s.docked:
			s.size = minf(s.size, smoothstep(0.0, 0.8, s.track.length - s.s))
		if s.track == null or s.docked or (s.v < 0.02 and s.clear < 0.1):  # kein freier Weg hinaus
			s.size = 0.0 if reduced else s.size - delta * 1.5
		if s.size <= 0.02:
			_gone.erase(s)
			_sink(s)
	if player < 0:
		return
	delta *= Tempo.rate()
	_since += delta
	if _leaving and _since > OPEN_AT + STAY:
		_open = 0.0 if reduced else maxf(0.0, _open - delta / 0.4)
		if _open <= 0.0:
			_clear()
			return
	elif _since > OPEN_AT:
		_open = minf(1.0, _open + delta / 0.5)
	_place()


## Stand und Schild klappen auf und zu.
func _place() -> void:
	var open := smoothstep(0.0, 1.0, _open)
	_stall.visible = open > 0.0
	_stall.scale = Vector3.ONE * STALL_SCALE * maxf(0.01, open)
	_sign.visible = open > 0.9 and not _leaving


# ---------------------------------------------------------------- Formen

## Schiff und Stand bestehen aus 48 Teilen. Zusammengefasst zu wenigen Netzen und aufgehoben, denn der Händler kommt
## alle paar Runden wieder; sonst entstehen sie bei jedem Besuch neu, und jedes Teil ist ein eigener Zeichenaufruf.
static var _compacted := {}  # Name -> [[Netz, Material, Lage], …]


static func _compact(key: String, build: Callable) -> Node3D:
	if not _compacted.has(key):
		var raw: Node3D = build.call()
		var parts: Array = []
		# Teile mit eigenen Eckfarben (Rumpf) behalten ihr Material.
		for mi: MeshInstance3D in raw.find_children("*", "MeshInstance3D", true, false):
			if (mi.material_override as BaseMaterial3D).vertex_color_use_as_albedo:
				parts.append([mi.mesh, mi.material_override, mi.transform])
				mi.get_parent().remove_child(mi)
				mi.free()
		for baked in MonumentSite.bake(raw):
			parts.append([baked[0], baked[1], Transform3D.IDENTITY])
		raw.free()
		_compacted[key] = parts
	var n := Node3D.new()
	for part in _compacted[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		mi.transform = part[2]
		n.add_child(mi)
	return n


## Handelsschiff: breiter Rumpf mit Zierstreifen, gestreiftes Segel, Wimpelkette, Laterne, Kisten. Bug nach +z.
static func ship() -> Node3D:
	return _compact("ship", _build_ship)


static func _build_ship() -> Node3D:
	var n := Node3D.new()
	var hull := Color("#9c4f35")
	ShipModels.hull(n, 0.44, 0.17, 0.06, hull, TraderSign.CREAM, Models.WOOD)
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


## Preisschild über dem Stand (ohne Text; auch fürs Vorwärmen, a_warmup.gd).
static func sign_label() -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.font_bold()
	l.font_size = 96
	l.outline_size = 34
	l.pixel_size = 0.0046
	l.modulate = Color.WHITE
	l.outline_modulate = Color("#3a1d0c")
	l.shaded = false
	l.render_priority = 2
	l.outline_render_priority = 1
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l


## Marktstand mit gestreiftem Dach, Auslage und Laterne.
static func stall() -> Node3D:
	return _compact("stall", _build_stall)


static func _build_stall() -> Node3D:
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
