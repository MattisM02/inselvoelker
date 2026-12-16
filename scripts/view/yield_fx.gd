extends RefCounted
## Ertrags-Sequenz nach dem Würfeln (Teil von fx.gd, läuft in dessen Takt und ruht unter Abdeckbildern):
##   1. Summe steht groß da (sum)
##   2. getroffene Felder leuchten und heben sich, der Zahlenchip glüht; das Sturmfeld bleibt sichtbar
##      dunkel (glow)
##   3. je Gebäude fliegt ein Rohstoffsymbol (Stadt: zwei) aus dem Feld zum richtigen Spieler links (fly)
##   4. bei jedem Spieler steht „+N Symbol“ je Rohstoff und bleibt kurz stehen (show)
## Ohne Ertrag erscheint nach dem Leuchten kurz „Kein Ertrag“. Dauer aus balance.json, dice.yield.

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")

const DEFAULTS := {"sum": 0.8, "glow": 0.8, "fly": 1.0, "show": 2.0}
const FADE := 0.3
const LIFT := 0.14
const GLOW := Color("#ffd75e")
const DIM := Color("#2a2f3a")

var fx  # fx.gd
var busy := false
## Zeitfaktor der laufenden Sequenz (1 = Richtwerte, kleiner = schneller); 0 = sofort fertig.
var scale := 1.0
var speed := 1.0  # A beschleunigt
var t := 0.0
var started := {}  # Zähler für Tests: phase -> Anzahl

var _sum := 0
var _gains: Array = []
var _hits: Array = []  # Feldindizes mit Ertrag
var _blocked := -1  # Sturmfeld mit gewürfelter Zahl
var _marks: Array = []  # {node, mat, base_y, color}
var _chips: Array = []  # {label, scale, modulate}
var _signs := {}  # Spieler -> {panel, box, counts}
var _none: Control
var _launched := false
var _phase := ""
var _d := {}


func _init(fx_ref) -> void:
	fx = fx_ref


func durations() -> Dictionary:
	var cfg: Dictionary = {}
	if fx.game != null and fx.game.cfg is Dictionary:
		cfg = fx.game.cfg.get("dice", {}).get("yield", {})
	var out := {}
	for k in DEFAULTS:
		out[k] = float(cfg.get(k, DEFAULTS[k])) * scale
	return out


## Start beim Ereignis „rolled“ (die Spiellogik hat gewürfelt; „produced“ folgt sofort danach).
func start(sum: int) -> void:
	finish()
	if sum == 7 or fx.game == null or fx.view == null or scale <= 0.0:
		return
	_sum = sum
	_gains = []
	_hits = []
	_blocked = -1
	for hi in fx.game.board.hexes.size():
		var h = fx.game.board.hexes[hi]
		if not h.land or int(h.number) != sum or not Res.TERRAIN_RES.has(h.terrain):
			continue
		if hi == int(fx.game.storm_hex):
			_blocked = hi
		else:
			_hits.append(hi)
	_d = durations()
	busy = true
	speed = 1.0
	t = 0.0
	_launched = false
	_phase = "sum"
	_count("sequence")


## Ergebnis aus dem Ereignis „produced“: gains[Spieler][Rohstoff].
func set_gains(gains: Array) -> void:
	_gains = gains


## A gedrückt: erst schneller, beim zweiten Mal sofort fertig.
func skip() -> void:
	if not busy:
		return
	if speed < 2.0:
		speed = 4.0
	else:
		finish()


func update(delta: float) -> void:
	if not busy:
		return
	t += delta * speed
	var t_glow: float = _d.sum
	var t_fly: float = t_glow + _d.glow
	var t_show: float = t_fly + _d.fly
	var t_end: float = t_show + _d.show
	if not _any_gain():
		t_end = t_fly + minf(_d.show, 1.2)
	if t >= t_glow and _phase == "sum":
		_phase = "glow"
		_start_glow()
	if t >= t_fly and _phase == "glow":
		_phase = "fly"
		if _any_gain():
			_launch_flights(maxf(0.0, _d.fly - fx.FLY_SECONDS) / speed)
		else:
			_show_none()
	_update_glow(t - t_glow, _d.glow, t_show - t_glow)
	if _phase == "fly" and t >= t_show:
		_phase = "show"
		_settle_signs()
	_update_signs(t_end - t)
	if t >= t_end:
		finish()


## Beendet die Sequenz sofort und räumt alles weg (Schilder, Leuchten); meldet fx.yield_done.
func finish() -> void:
	var was := busy
	busy = false
	_phase = ""
	for m in _marks:
		if is_instance_valid(m.node):
			m.node.queue_free()
	_marks.clear()
	for c in _chips:
		if is_instance_valid(c.label):
			c.label.scale = c.scale
			c.label.modulate = c.modulate
			c.label.no_depth_test = c.no_depth
			c.label.render_priority = c.prio
	_chips.clear()
	for p in _signs:
		if is_instance_valid(_signs[p].panel):
			_signs[p].panel.queue_free()
	_signs.clear()
	if is_instance_valid(_none):
		_none.queue_free()
	_none = null
	if was:
		fx.yield_done.emit()


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


func _any_gain() -> bool:
	for g in _gains:
		for n in g:
			if int(n) > 0:
				return true
	return false


# --- 2. Felder leuchten ---------------------------------------------------------------

func _start_glow() -> void:
	_count("glow")
	var view = fx.view
	for hi in _hits:
		_add_mark(view, hi, GLOW, true)
	if _blocked >= 0:
		_add_mark(view, _blocked, DIM, false)


func _add_mark(view, hi: int, col: Color, hit: bool) -> void:
	var root := Node3D.new()
	root.name = "YieldGlow%d" % hi
	var pos: Vector3 = view._hex_ring_pos(hi)
	root.position = pos
	# Fläche: getroffene Felder hellt sie additiv auf (Leuchten), das Sturmfeld dunkelt sie ab.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if hit:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(col, 0.0)
	var fill := MeshInstance3D.new()
	fill.mesh = view._hex_prism_mesh(0.9, 0.0, 0.02)
	fill.material_override = mat
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fill)
	# Kräftiger Rand in Gold (Sturmfeld: dunkelgrau).
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(col if hit else Color("#3a3f4c"), 0.0)
	var ring := MeshInstance3D.new()
	ring.mesh = view._hex_ring_mesh(0.98, 0.16, 0.08)
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	view.add_child(root)
	_marks.append({"node": root, "mat": mat, "ring_mat": ring_mat, "base_y": pos.y, "hit": hit, "color": col})
	if hit:
		var chip: Node = view._static.get_node_or_null("Chip%d" % hi) if view._static != null else null
		if chip != null:
			for l in chip.find_children("*", "Label3D", false, false):
				_chips.append({"label": l, "scale": l.scale, "modulate": l.modulate,
					"no_depth": l.no_depth_test, "prio": l.render_priority})
				# Zahl über dem Leuchten zeichnen, damit sie lesbar bleibt.
				l.no_depth_test = true
				l.render_priority = 20


## Leuchten: in der Leuchtphase aufpulsen und anheben, während des Flugs ausblenden.
func _update_glow(local: float, glow: float, until: float) -> void:
	if local < 0.0:
		return
	var rise := clampf(local / maxf(0.05, glow * 0.4), 0.0, 1.0)
	var e := 1.0 - pow(1.0 - rise, 3.0)
	var fade := 1.0 - clampf((local - glow) / maxf(0.05, until - glow), 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(local * TAU * 2.2)
	for m in _marks:
		if not is_instance_valid(m.node):
			continue
		var a: float = (0.28 + 0.2 * pulse) if m.hit else 0.55
		m.mat.albedo_color = Color(m.color, a * e * fade)
		var rc: Color = m.ring_mat.albedo_color
		m.ring_mat.albedo_color = Color(rc.r, rc.g, rc.b, (0.75 + 0.25 * pulse if m.hit else 0.85) * e * fade)
		if m.hit:
			m.node.position.y = m.base_y + LIFT * e * (0.6 + 0.4 * fade)
	for c in _chips:
		if not is_instance_valid(c.label):
			continue
		var k := e * fade
		c.label.scale = c.scale * (1.0 + 0.35 * k * (0.7 + 0.3 * pulse))
		c.label.modulate = c.modulate.lerp(Color("#7a3d00"), k * 0.6)


# --- 3. Flug zu den Spielern -------------------------------------------------------------

func _launch_flights(spread: float) -> void:
	var game = fx.game
	var view = fx.view
	var jobs: Array = []  # [r, from, player]
	for hi in _hits:
		var h = game.board.hexes[hi]
		var r: int = Res.TERRAIN_RES[h.terrain]
		for v in h.vertices:
			if v < 0 or not game.buildings.has(v):
				continue
			var b = game.buildings[v]
			var pi := int(b.player)
			if pi >= _gains.size() or int(_gains[pi][r]) <= 0:
				continue
			var from: Vector2 = view.screen_pos("hex", hi).lerp(view.screen_pos("vertex", v), 0.5)
			for k in (2 if bool(b.get("city", false)) else 1):
				jobs.append([r, from, pi])
	_count("fly")
	var step := spread / maxf(1.0, jobs.size() - 1)
	for i in jobs.size():
		var job: Array = jobs[i]
		var p := int(job[2])
		var r := int(job[0])
		if fx.reduced():
			_add_gain(p, r)
			continue
		if not fx._launch(r, job[1], anchor_fn(p), step * i, false, ""):
			_add_gain(p, r)
			continue
		fx._last_flyer.arrive = func(): _add_gain(p, r)


## Bildschirmpunkt von Spieler p in der Leiste (hud.player_anchor, sonst Mitte des Banners).
func anchor_fn(p: int) -> Callable:
	return func() -> Vector2:
		var hud = fx.hud
		if hud != null and hud.has_method("player_anchor"):
			return hud.player_anchor(p)
		if hud != null and hud.has_method("player_rect"):
			var r: Rect2 = hud.player_rect(p)
			if r.size != Vector2.ZERO:
				return r.position + Vector2(28, r.size.y * 0.5)
		return Vector2(40, 140 + 90 * p)


# --- 4. „+N Symbol“ bei den Spielern ------------------------------------------------------

func _add_gain(p: int, r: int, n := 1) -> void:
	var s = _sign(p)
	s.counts[r] = int(s.counts[r]) + n
	_fill_sign(s)
	s.panel.scale = Vector2.ONE * 1.25


## Nach dem Flug: genau die Mengen aus der Spiellogik zeigen (falls Flüge fehlten oder die Bank knapp war).
func _settle_signs() -> void:
	for p in _gains.size():
		var total := 0
		for n in _gains[p]:
			total += int(n)
		if total <= 0:
			continue
		var s = _sign(p)
		var changed := false
		for r in Res.COUNT:
			if int(s.counts[r]) != int(_gains[p][r]):
				s.counts[r] = int(_gains[p][r])
				changed = true
		if changed:
			_fill_sign(s)


func _sign(p: int) -> Dictionary:
	if _signs.has(p):
		return _signs[p]
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTheme.PARCHMENT, 0.96)
	sb.border_color = fx._color(p)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	fx._root.add_child(panel)
	var counts: Array = []
	counts.resize(Res.COUNT)
	counts.fill(0)
	_signs[p] = {"panel": panel, "box": box, "counts": counts, "player": p}
	_count("sign")
	return _signs[p]


func _fill_sign(s: Dictionary) -> void:
	for c in s.box.get_children():
		c.queue_free()
	for r in Res.COUNT:
		var n := int(s.counts[r])
		if n <= 0:
			continue
		var l := Label.new()
		l.text = "+%d" % n
		l.add_theme_font_override("font", UiTheme.font_title())
		l.add_theme_font_size_override("font_size", 24)
		l.add_theme_color_override("font_color", UiTheme.INK)
		s.box.add_child(l)
		var icon := TextureRect.new()
		icon.texture = Res.icon(r)
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.box.add_child(icon)
	s.panel.reset_size()


## Schilder rechts neben dem Anker; zum Schluss ausblenden.
func _update_signs(left: float) -> void:
	var a := clampf(left / FADE, 0.0, 1.0)
	for p in _signs:
		var s: Dictionary = _signs[p]
		var panel: PanelContainer = s.panel
		if not is_instance_valid(panel):
			continue
		var at: Vector2 = anchor_fn(p).call()
		var sz := panel.get_combined_minimum_size()
		panel.pivot_offset = Vector2(0, sz.y * 0.5)
		panel.position = at + Vector2(30, -sz.y * 0.5)
		panel.scale = panel.scale.lerp(Vector2.ONE, 0.25)
		panel.modulate.a = a
	if is_instance_valid(_none):
		_none.modulate.a = a


# --- Kein Ertrag ------------------------------------------------------------------------

func _show_none() -> void:
	_count("none")
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.frame_box(UiTheme.BRASS, UiTheme.WOOD, 3, 12, Vector2(16, 12)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var icon := NoYieldIcon.new()
	icon.custom_minimum_size = Vector2(34, 34)
	row.add_child(icon)
	var l := Label.new()
	l.text = "Kein Ertrag" if _blocked < 0 or not _hits.is_empty() else "Kein Ertrag – der Sturm blockiert das Feld"
	l.add_theme_font_override("font", UiTheme.font_title())
	l.add_theme_font_size_override("font_size", 26)
	row.add_child(l)
	fx._root.add_child(panel)
	var vp: Vector2 = fx._root.get_viewport_rect().size if fx._root.is_inside_tree() else Vector2(1280, 720)
	var sz := panel.get_combined_minimum_size()
	panel.position = Vector2((vp.x - sz.x) * 0.5, vp.y * 0.16)
	_none = panel


## Symbol „kein Ertrag“: Karte, rot durchgestrichen.
class NoYieldIcon extends Control:
	func _draw() -> void:
		var s := size
		var card := Rect2(s.x * 0.22, s.y * 0.08, s.x * 0.56, s.y * 0.84)
		draw_rect(card, UiTheme.PARCHMENT)
		draw_rect(card, UiTheme.INK, false, 2.0)
		var c := s * 0.5
		draw_arc(c, s.x * 0.46, 0.0, TAU, 24, Color("#c0392b"), 3.0)
		draw_line(c + Vector2(-1, 1) * s.x * 0.32, c + Vector2(1, -1) * s.x * 0.32, Color("#c0392b"), 3.0)
