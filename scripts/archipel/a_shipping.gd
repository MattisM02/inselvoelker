extends Node3D
## Seewege auf der normalen Karte: weiche Bahnen in Volksfarbe, über die Bugwellen nach Hause laufen, am fremden Hafen ein Schild mit den wartenden Gütern
## und über jedem einlaufenden Schiff seine Ladung, die beim Anlegen zur Spielertafel fliegt. Linien und Zeichen sind
## dieselben wie in der Seekarte (a_seamap.gd). Reine Ansicht; die Schiffe selbst fahren in a_fleet.gd.

const AGame = preload("res://scripts/archipel/a_game.gd")
const AFleet = preload("res://scripts/archipel/a_fleet.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const ASeamap = preload("res://scripts/archipel/a_seamap.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const SeamapMarks = preload("res://scripts/archipel/a_seamap_marks.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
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

## So lange fliegt die Ladung vom Steg zur Spielertafel (Sekunden bei „Normal“).
const FLY := 0.45
const ICON := 24.0
const WAKE := preload("res://assets/shaders/sea_wake.gdshader")
const HALF := 0.34  # halbe Breite des Bandes samt weichem Rand

var s  # a_screen.gd
var marks: Marks
var _lines: Array[MeshInstance3D] = []
var _shown: Array = []
var _fog_busy := false
var _travel := 0.0
## Weltmaß eines Bildpunkts beim letzten Bild: Die Bugwellen laufen damit auf dem Bildschirm immer gleich schnell.
var _unit := 0.02
## Ladung auf dem Weg nach Hause: [{player, island, goods, extra, t}]; t = Sekunden seit dem Abheben, -1 = an Bord.
var _loads: Array = []
## Je Spieler: Schiffe mit Ladung in dieser Ankunft und ihre Summe.
var _ships := {}
var _sum := {}
## Wohin ein Schild gerückt ist, damit es nichts verdeckt: Schlüssel -> Versatz in Bildpunkten.
var _moved := {}


class Marks extends Control:
	var ship_view

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		ship_view.paint(self)


func _init(screen) -> void:
	s = screen
	marks = Marks.new()
	marks.ship_view = self


## Wessen Seewege „eigene“ sind: der Mensch am Zug, sonst der einzige bzw. erste Mensch an diesem Gerät.
func viewer() -> int:
	if s._is_local(s.game.current):
		return s.game.current
	for p in s.seats.size():
		if s._is_local(p):
			return p
	return s.game.current


# ---------------------------------------------------------------- Ankunft

## Das Spiel hat die Ladung gutgeschrieben; gezeigt wird sie erst, wenn das Schiff anlegt.
func arrived(d: Dictionary) -> void:
	var p := int(d.player)
	if _loads.any(func(l): return l.player == p and l.island == int(d.island)):
		settle(p)
	if not _loads.any(func(l): return l.player == p):
		_ships[p] = 0
		_sum[p] = AGame.empty()
	s.extras.fleet.hold = p
	if AGame.total(d.goods) <= 0:
		return
	var extra := AGame.empty()
	for i in AGame.GOODS:
		extra[i] = int(d.sail[i]) + int(d.provision[i])
	_ships[p] = int(_ships.get(p, 0)) + 1
	_loads.append({"player": p, "island": int(d.island), "goods": (d.goods as Array).duplicate(), "extra": extra, "t": -1.0})
	_show_stock(p)


## Schiffe des Spielers p laufen ein; liefert die Sekunden, bis die letzte Ladung auf der Tafel steht.
func land(p: int) -> float:
	var secs: float = s.extras.fleet.land(p)
	if not _loads.any(func(l): return l.player == p):
		return secs
	return secs + FLY / Tempo.rate() + 0.1


## Alles sofort auf die Tafel (Ankunft weggedrückt oder der Zug geht weiter).
func settle(p: int) -> void:
	s.extras.fleet.finish(p)
	for l in _loads.filter(func(l): return l.player == p):
		_book(l)


func _book(l: Dictionary) -> void:
	_loads.erase(l)
	var p: int = l.player
	_show_stock(p)
	for i in AGame.GOODS:
		_sum[p][i] += l.goods[i]
	# Bis zu zwei Schiffe: je Schiff ein Schild mit seiner Ladung. Mehr passen nicht neben die Tafel, dann eines für alle.
	var last := not _loads.any(func(o): return o.player == p)
	if int(_ships[p]) <= 2:
		s._show_gain(p, l.goods)
	elif last:
		s._show_gain(p, _sum[p])


## Die Spielertafel zählt erst mit, was angekommen ist.
func _show_stock(p: int) -> void:
	var away := AGame.empty()
	for l in _loads:
		if l.player == p:
			for i in AGame.GOODS:
				away[i] += l.goods[i]
	s.hud.base.at_sea[p] = away
	s.hud.refresh()


func _ship(p: int, island: int) -> AFleet.Ship:
	for ship: AFleet.Ship in s.extras.fleet.ships:
		if ship.player == p and ship.island == island:
			return ship
	return null


# ---------------------------------------------------------------- Bild für Bild

func _process(delta: float) -> void:
	var open: bool = not s.seamap._active
	visible = open
	marks.visible = open and s._field_hex < 0
	if not s.is_paused():
		for l in _loads.duplicate():
			if l.t >= 0.0:
				l.t += delta * Tempo.rate()
				if l.t >= FLY:
					_book(l)
				continue
			var ship := _ship(l.player, l.island)
			if s.extras.fleet.hold != l.player and (ship == null or (not ship.out and not ship.moving())):
				l.t = 0.0
				l.from = _over(ship) if ship != null else s.get_viewport().get_visible_rect().size * 0.5
				Audio.play("card_gain", -8.0 if s.is_bot(l.player) else -2.0)
	if open:
		if not s.instant() and not bool(s.settings.get("reduce_motion", false)):
			# Nach Hause, in fester Geschwindigkeit auf dem Bildschirm, egal wie die Kamera fährt oder zoomt (A-06).
			# Alle Wellenabstände teilen 1.0: So bleibt _travel klein und genau, ohne dass eine Welle springt.
			_travel = fposmod(_travel - delta * WAKE_SPEED * _unit, 1.0)
		_sync_lines()
		marks.queue_redraw()


func _over(ship: AFleet.Ship) -> Vector2:
	return s._world_px(Vector3(ship.pos.x, AFleet.WATER_Y + 1.0, ship.pos.y))


## Ladung, die gerade heimkommt, bleibt im freien Bild, auch wenn ihr Schiff noch hinter den Spielertafeln fährt.
func _free(at: Vector2) -> Vector2:
	var size: Vector2 = s.get_viewport().get_visible_rect().size
	return at.clamp(Vector2(AHud.LEFT_UI + 125.0, 60.0), size - Vector2(125.0, 50.0))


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
			verts.append(Vector3(q.x, ASeamap.LINE_Y, q.y))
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


# ---------------------------------------------------------------- Schilder und Ladung

func paint(ci: Control) -> void:
	var g: AGame = s.game
	var me := viewer()
	var view := Rect2(Vector2.ZERO, ci.size)
	var taken := _blocked()
	for island in g.players[me].routes:
		var r: Dictionary = g.players[me].routes[island]
		if int(r.far_v) < 0:
			continue
		var wait: Array = g.waiting_at(me, int(island))
		var more := _more(me, int(island))
		if AGame.total(wait) + more <= 0:
			continue
		var out: Vector2 = s.extras.lanes.sea_dir(int(r.far_v))
		var at: Vector3 = s.extras.vertex_pos(int(r.far_v)) + Vector3(-out.x, 0.0, -out.y) * 0.15 + Vector3(0, 0.75, 0)
		if not s.view.camera().is_position_behind(at):
			var px: Vector2 = s._world_px(at)
			if view.grow(20.0).has_point(px):
				_chips(ci, px, wait, AGame.empty(), s.color_of(me), 1.0, more, "i%d" % island, taken)
		# Proviant an Bord: ein Brot über dem Schiff, bis es seine Ladung heimbringt.
		var fed := _ship(me, int(island))
		if bool(g.players[me].get("provisioned", false)) and fed != null and not fed.hidden:
			var bread := AGame.empty()
			bread[AGame.BREAD] = int(r.ships)
			var by := _over(fed)
			if not taken.any(func(o): return o.grow(16.0).has_point(by)):
				_chips(ci, by, bread, AGame.empty(), s.color_of(me), 0.85)
	var cargo: Array[Rect2] = []
	for l in _loads:
		if l.t >= 0.0:
			_fly(ci, l)
		else:
			var ship := _ship(l.player, l.island)
			if ship != null and ship.moving() and not ship.hidden:
				_chips(ci, _free(_over(ship)), l.goods, l.extra, s.color_of(l.player), 1.15, 0, "s%d" % l.island, cargo)


## So viel bringen Segel und Proviant auf diesem Seeweg beim nächsten Mal zusätzlich.
func _more(p: int, island: int) -> int:
	var g: AGame = s.game
	var r: Dictionary = g.players[p].routes[island]
	var bread: int = int(r.ships) * int(g.rules.get("provision_bonus", 1)) if g.players[p].get("provisioned", false) else 0
	return int(r.get("sails", 0)) * int(g.rules.get("sail_yield", 1)) + bread


## Wo kein Schild stehen darf: Spielertafeln samt Ertragsschildern, Protokoll, Würfel, Aktionsleiste und Tastenzeile.
func _blocked() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var hud: AHud = s.hud
	for p in s.seats.size():
		var tile: Rect2 = hud.base.player_rect(p)
		out.append(Rect2(0, tile.position.y - 4.0, AHud.LEFT_UI + 4.0, tile.size.y + 8.0))
	for sign in hud.gains.signs:
		out.append(sign.get_global_rect())
	out.append(hud.base.log_rect())
	out.append(s.view.dice_screen_rect())
	out.append_array(s.view.sign_screen_rects())  # Handelshafen
	if hud.base._dice_call.visible:
		out.append(hud.base._dice_call.get_global_rect())
	var size: Vector2 = s.get_viewport().get_visible_rect().size
	out.append(Rect2(0, size.y - (170.0 if s.bar.visible else 34.0), size.x, 170.0))
	return out.filter(func(r): return r.has_area())


## Versatz für das Schild key mit der gewünschten Lage rect: der kürzeste, bei dem es frei steht. Es gleitet dorthin und
## bleibt, solange der Platz frei ist.
func _make_room(key: String, rect: Rect2, taken: Array[Rect2], size: Vector2) -> Vector2:
	var area := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	var free := func(by: Vector2) -> bool:
		var r := Rect2(rect.position + by, rect.size).grow(4.0)
		return area.encloses(r) and not taken.any(func(o): return o.intersects(r))
	var now: Dictionary = _moved.get_or_add(key, {"at": Vector2.ZERO, "goal": Vector2.ZERO})
	if free.call(Vector2.ZERO):
		now.goal = Vector2.ZERO
	elif now.goal == Vector2.ZERO or not free.call(now.goal):
		var best := Vector2.ZERO
		for ring in range(1, 16):
			for turn in 16:
				var by := Vector2.from_angle(TAU * turn / 16.0) * ring * 24.0
				if free.call(by):
					best = by
					break
			if best != Vector2.ZERO:
				break
		now.goal = best
	now.at = (now.at as Vector2).lerp(now.goal, 0.2)
	return now.at


## Holztäfelchen mit Gütersymbolen und Mengen; was Segel und Proviant zusätzlich brachten, steht golden dahinter.
func _chips(ci: Control, at: Vector2, goods: Array, extra: Array, color: Color, k: float, more := 0, key := "", taken: Array[Rect2] = []) -> void:
	k *= lerpf(1.0, UITheme.text_scale, 0.6)
	var font := UITheme.font_bold()
	var fs := roundi(19 * k)
	var parts: Array = []
	var w := 8.0 * k
	for i in AGame.GOODS:
		if int(goods[i]) <= 0:
			continue
		var plus := mini(int(extra[i]), int(goods[i]))
		var base := int(goods[i]) - plus
		var one := str(base) if base > 0 else ""
		var two := "+%d" % plus if plus > 0 else ""
		var a := font.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var b := font.get_string_size(two, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		parts.append([i, one, two, a])
		w += (ICON + 3.0) * k + a + b + 6.0 * k
	var gold := "+%d" % more if more > 0 else ""
	if more > 0:
		w += font.get_string_size(gold, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0 * k + (0.0 if not parts.is_empty() else ICON * k)
	var h := (ICON + 8.0) * k
	var rect := Rect2((at - Vector2(w * 0.5, h)).round(), Vector2(w, h))
	if key != "":
		rect.position = (rect.position + _make_room(key, rect, taken, ci.size)).round()
		taken.append(rect)
		var near := Vector2(clampf(at.x, rect.position.x, rect.end.x), clampf(at.y, rect.position.y, rect.end.y))
		if near.distance_to(at) > 14.0 and key.begins_with("i"):  # weggerückt: ein Strich zeigt zum Hafen
			ci.draw_line(near, at, Color(UITheme.WOOD_DARK, 0.9), 5.0, true)
			ci.draw_line(near, at, color, 2.5, true)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UITheme.WOOD_DARK, 0.92)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(roundi(9 * k))
	ci.draw_style_box(box, rect)
	var x := rect.position.x + 6.0 * k
	for part in parts:
		AHud.draw_good(ci, Rect2(Vector2(x, rect.position.y + 4.0 * k), Vector2.ONE * ICON * k), part[0])
		x += (ICON + 3.0) * k
		var y := rect.position.y + h * 0.5 + fs * 0.36
		ci.draw_string(font, Vector2(x, y), part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.PARCHMENT)
		x += part[3]
		ci.draw_string(font, Vector2(x, y), part[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD)
		x += font.get_string_size(part[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0 * k
	if more > 0:
		if parts.is_empty():
			SeamapMarks.draw_crate(ci, Vector2(x + ICON * 0.45 * k, rect.get_center().y), 8.0 * k, UITheme.PARCHMENT)
			x += ICON * k
		ci.draw_string(font, Vector2(x, rect.get_center().y + fs * 0.36), gold, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.GOLD)


## Die Symbole heben vom Schiff ab und fliegen an ihren Platz auf der Spielertafel.
func _fly(ci: Control, l: Dictionary) -> void:
	var f := smoothstep(0.0, 1.0, clampf(l.t / FLY, 0.0, 1.0))
	var kinds := range(AGame.GOODS).filter(func(i): return int(l.goods[i]) > 0)
	for n in kinds.size():
		var i: int = kinds[n]
		var from: Vector2 = l.from + Vector2((n - (kinds.size() - 1) * 0.5) * 34.0, -16.0)
		var at := from.lerp(s.hud.base.good_anchor(l.player, i), f) - Vector2(0, sin(f * PI) * 40.0)
		AHud.draw_good(ci, Rect2(at - Vector2.ONE * 17.0, Vector2.ONE * 34.0), i)
