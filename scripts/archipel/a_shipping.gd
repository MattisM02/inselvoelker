extends Node3D
## Seewege auf der normalen Karte: ruhige Linien in Volksfarbe, am fremden Hafen ein Schild mit den wartenden Gütern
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

## So lange fliegt die Ladung vom Steg zur Spielertafel (Sekunden bei „Normal“).
const FLY := 0.45
const ICON := 24.0

var s  # a_screen.gd
var marks: Marks
var _lines := {}
var _sig := ""
var _fog_busy := false
## Ladung auf dem Weg nach Hause: [{player, island, goods, extra, t}]; t = Sekunden seit dem Abheben, -1 = an Bord.
var _loads: Array = []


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


## Wessen Seewege „eigene“ sind: der Mensch am Zug, sonst der einzige bzw. erste Mensch am Tisch.
func viewer() -> int:
	if not s.is_bot(s.game.current):
		return s.game.current
	for p in s.seats.size():
		if not s.is_bot(p):
			return p
	return s.game.current


# ---------------------------------------------------------------- Ankunft

## Das Spiel hat die Ladung gutgeschrieben; gezeigt wird sie erst, wenn das Schiff anlegt.
func arrived(d: Dictionary) -> void:
	var p := int(d.player)
	if _loads.any(func(l): return l.player == p and l.island == int(d.island)):
		settle(p)
	s.extras.fleet.hold = p
	if AGame.total(d.goods) <= 0:
		return
	var extra := AGame.empty()
	for i in AGame.GOODS:
		extra[i] = int(d.sail[i]) + int(d.provision[i])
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
	_show_stock(l.player)
	s._show_gain(l.player, l.goods)  # je Schiff ein Schild mit genau seiner Ladung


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
		if ship.player == p and ship.island == island and ship.nth == 0:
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
	var g: AGame = s.game
	var busy: bool = s.extras.fog._blend < 1.0
	if _fog_busy and not busy:
		_sig = ""  # Nebel ist gewichen: Deckung der Linien neu bestimmen
	_fog_busy = busy
	var want := {}
	for p in g.players.size():
		for island in g.players[p].routes:
			var r: Dictionary = g.players[p].routes[island]
			if int(r.home_v) >= 0 and int(r.far_v) >= 0:
				want["%d_%d_%d" % [p, r.home_v, r.far_v]] = [p, int(r.home_v), int(r.far_v)]
	var sig := str(want.keys(), s.extras.fleet.lanes._key, s.extras.fleet.lanes._piers)
	if sig != _sig:
		_sig = sig
		for key in _lines:
			_lines[key].queue_free()
		_lines = {}
		for key in want:
			var mesh: ArrayMesh = s.seamap._ribbon(s.extras.lanes.route(want[key][1], want[key][2]))
			if mesh == null:
				continue
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = ShaderMaterial.new()
			node.material_override.shader = ASeamap.SHADER
			node.set_meta("player", want[key][0])
			add_child(node)
			_lines[key] = node
	var cam: Camera3D = s.view.camera()
	if cam == null or not cam.is_inside_tree():
		return
	# Gleich dick bei jedem Zoom, wie in der Seekarte.
	var goal: Dictionary = s.view.camera_goal()
	var far: float = cam.global_position.distance_to(goal.target)
	var unit: float = 2.0 * far * tan(deg_to_rad(cam.fov) * 0.5) / s.get_viewport().get_visible_rect().size.y
	var me := viewer()
	for key in _lines:
		var p: int = _lines[key].get_meta("player")
		var mine := p == me
		var m: ShaderMaterial = _lines[key].material_override
		var c: Color = s.color_of(p)
		c.a = 0.85 if mine else 0.6
		m.render_priority = -3  # unter Schiffen und Nebel
		m.set_shader_parameter("tint", c)
		m.set_shader_parameter("dash", 0.0)
		m.set_shader_parameter("radius", clampf((1.9 if mine else 1.2) * unit, 0.01, 0.08))
		m.set_shader_parameter("rim", clampf((0.9 if mine else 0.4) * unit, 0.004, 0.04))


# ---------------------------------------------------------------- Schilder und Ladung

func paint(ci: Control) -> void:
	var g: AGame = s.game
	var me := viewer()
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
			_chips(ci, s._world_px(at), wait, AGame.empty(), s.color_of(me), 1.0, more)
		# Proviant an Bord: ein Brot über dem Schiff, bis es seine Ladung heimbringt.
		var fed := _ship(me, int(island))
		if bool(g.players[me].get("provisioned", false)) and fed != null and not fed.hidden:
			var bread := AGame.empty()
			bread[AGame.BREAD] = int(r.ships)
			_chips(ci, _over(fed), bread, AGame.empty(), s.color_of(me), 0.85)
	for l in _loads:
		if l.t >= 0.0:
			_fly(ci, l)
		else:
			var ship := _ship(l.player, l.island)
			if ship != null and ship.moving() and not ship.hidden:
				_chips(ci, _free(_over(ship)), l.goods, l.extra, s.color_of(l.player), 1.15)


## So viel bringen Segel und Proviant auf diesem Seeweg beim nächsten Mal zusätzlich.
func _more(p: int, island: int) -> int:
	var g: AGame = s.game
	var r: Dictionary = g.players[p].routes[island]
	var bread: int = int(r.ships) * int(g.rules.get("provision_bonus", 1)) if g.players[p].get("provisioned", false) else 0
	return int(r.get("sails", 0)) * int(g.rules.get("sail_yield", 1)) + bread


## Holztäfelchen mit Gütersymbolen und Mengen; was Segel und Proviant zusätzlich brachten, steht golden dahinter.
func _chips(ci: Control, at: Vector2, goods: Array, extra: Array, color: Color, k: float, more := 0) -> void:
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
