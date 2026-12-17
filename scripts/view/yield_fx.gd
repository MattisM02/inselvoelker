extends RefCounted
## Würfel-Sequenz nach der Landung (Teil von fx.gd, läuft in dessen Takt und ruht unter Abdeckbildern).
## Zeichnet über die Bühne (roll_stage.gd) und das Brett:
##   1. ZAHL: keine große Summen-Tafel; die Augen stehen sofort klein in der Würfelanzeige oben rechts,
##      dann eine kurze Pause (sum + to_pin), in der man die gelandeten Würfel auf dem Brett sieht
##   2. FOLGEN: die getroffenen Felder leuchten nacheinander auf (per_hex je Feld); je Feld fliegt ein Rohstoff
##      erst zum begünstigten Gebäude und dann zum Spieler links, dort steht „+N Symbol“. Das Sturmfeld bleibt
##      dunkel mit dem Hinweis „kein Ertrag – Sturm“.
##   3. Tafel „Ertrag dieser Runde“ (bei 7: Sturm-Tafel mit allen, die abwerfen müssen). Sie bleibt stehen, bis
##      der aktive Spieler bestätigt (confirm); Computer bestätigen nach auto_confirm Sekunden von selbst.
## A während der Animation: erst schneller, dann direkt zur Tafel. Dauer aus balance.json, dice.yield.

const Res = preload("res://scripts/core/res.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")

const DEFAULTS := {"sum": 0.8, "to_pin": 0.0, "per_hex": 1.3, "settle": 0.5}
const LIFT := 0.14
const GLOW := Color("#ffd75e")
const DIM := Color("#2a2f3a")
## Helligkeit eines Felds, nachdem es dran war (bleibt bis zur Tafel sichtbar, damit man alle Treffer sieht).
const AFTER := 0.35

var fx  # fx.gd
var busy := false
## Zeitfaktor der Animationen (1 = Richtwerte, kleiner = schneller); 0 = keine Sequenz.
var scale := 1.0
var speed := 1.0  # A beschleunigt
var t := 0.0
var started := {}  # Zähler für Tests: phase -> Anzahl
## Bestätigung der Tafel: Gerätetyp des aktiven Menschen (Tastenbild) und Sekunden bis zur automatischen
## Bestätigung (< 0 = nur von Hand). game_screen setzt beides vor dem Wurf.
var confirm_kind := "keyboard"
var auto_confirm := -1.0

var _sum := 0
var _dice: Array = [0, 0]
var _player := 0
var _gains: Array = []
var _discards := {}  # bei 7: Spieler -> abzuwerfende Karten
var _hits: Array = []  # Feldindizes mit Ertrag
var _order: Array = []  # Abfolge der Felder (Treffer, zuletzt das Sturmfeld)
var _blocked := -1  # Sturmfeld mit gewürfelter Zahl
var _marks: Array = []  # {node, mat, ring_mat, base_y, hit, color, t0}
var _chips: Array = []  # {label, scale, modulate}
var _signs := {}  # Spieler -> {panel, box, counts}
var _next_hex := 0
var _t_hexes := 0.0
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


func stage():
	return fx.stage


## Start beim Ereignis „rolled“ (die Spiellogik hat gewürfelt; „produced“/„discard_needed“ folgen sofort).
func start(d: Dictionary) -> void:
	finish()
	if fx.game == null or fx.view == null or scale <= 0.0:
		return
	_sum = int(d.sum)
	_dice = d.get("dice", [0, 0])
	_player = int(d.get("player", 0))
	_gains = []
	_discards = {}
	_hits = []
	_blocked = -1
	if _sum != 7:
		for hi in fx.game.board.hexes.size():
			var h = fx.game.board.hexes[hi]
			if not h.land or int(h.number) != _sum or not Res.TERRAIN_RES.has(h.terrain):
				continue
			if hi == int(fx.game.storm_hex):
				_blocked = hi
			else:
				_hits.append(hi)
	_order = _hits.duplicate()
	if _blocked >= 0:
		_order.append(_blocked)
	_d = durations()
	busy = true
	speed = 1.0
	t = 0.0
	_next_hex = 0
	_phase = "sum"
	_count("sequence")
	stage().show_sum(int(_dice[0]), int(_dice[1]), _sum, _player, float(_d.sum), float(_d.to_pin))


## Ergebnis aus dem Ereignis „produced“: gains[Spieler][Rohstoff].
func set_gains(gains: Array) -> void:
	_gains = gains


## Ereignis „discard_needed“ bei einer 7: wer wie viele Karten abwerfen muss.
func set_discards(players: Array) -> void:
	for p in players:
		_discards[int(p)] = fx.game.players[int(p)].card_count() / 2


## A gedrückt: Tafel offen → bestätigen; sonst erst schneller, beim zweiten Mal direkt zur Tafel.
func skip() -> void:
	if not busy:
		return
	if _phase == "table":
		confirm()
	elif speed < 2.0:
		speed = 4.0
	else:
		_to_table()


## Tafel bestätigt: Sequenz zu Ende, das Spiel geht weiter.
func confirm() -> void:
	if busy and _phase == "table":
		finish()


func table_open() -> bool:
	return busy and _phase == "table"


func phase() -> String:
	return _phase


## auto: die Bühne meldet, dass die Tafel von selbst bestätigt werden soll (Computer).
func update(delta: float, auto := false) -> void:
	if not busy:
		return
	t += delta * speed
	match _phase:
		"sum":
			if t >= float(_d.sum) + float(_d.to_pin):
				if _sum == 7 or _order.is_empty():
					_to_table()
				else:
					_phase = "hexes"
					_t_hexes = t
					_count("glow")
		"hexes":
			var per: float = maxf(0.05, float(_d.per_hex))
			while _next_hex < _order.size() and t >= _t_hexes + per * _next_hex:
				_start_hex(_order[_next_hex], per)
				_next_hex += 1
			if t >= _t_hexes + per * _order.size() + float(_d.settle):
				_to_table()
		"table":
			if auto:
				confirm()
	_update_glow(per_hex_now())
	_update_signs()


func per_hex_now() -> float:
	return maxf(0.05, float(_d.get("per_hex", 1.0)))


## Beendet die Sequenz sofort und räumt alles weg (Plakette bleibt bis Zugende); meldet fx.yield_done.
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
	if fx.stage != null:
		fx.stage.clear_sequence()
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


# --- Tafel ------------------------------------------------------------------------------

func _to_table() -> void:
	if _phase == "table":
		return
	# Was noch nicht angekommen ist, sofort eintragen (A hat übersprungen oder Flüge fehlten).
	while _next_hex < _order.size():
		_start_hex(_order[_next_hex], per_hex_now(), true)
		_next_hex += 1
	_settle_signs()
	_phase = "table"
	if _sum == 7:
		stage().show_storm_table(_discards, confirm_kind if auto_confirm < 0.0 else "", auto_confirm)
		if not fx.reduced():
			fx._start_storm(false)
		_count("storm")
		return
	var note := ""
	if not _any_gain():
		note = "Kein Ertrag – der Sturm blockiert das Feld." if _blocked >= 0 and _hits.is_empty() else "Kein Ertrag – an den Feldern mit der %d steht kein Gebäude." % _sum
		if _hits.is_empty() and _blocked < 0:
			note = "Kein Ertrag – kein Feld trägt die %d." % _sum
		_count("none")
	elif _blocked >= 0:
		note = "Das Feld unter dem Sturm bringt nichts."
	stage().show_yield_table(_gains, note, confirm_kind if auto_confirm < 0.0 else "", auto_confirm)


# --- Felder nacheinander ------------------------------------------------------------------

func _start_hex(hi: int, per: float, instant := false) -> void:
	var hit := hi != _blocked
	_add_mark(fx.view, hi, GLOW if hit else DIM, hit, 0.0 if instant else t)
	if not hit:
		if not instant:
			stage().hex_note(hi, "kein Ertrag – Sturm")
		return
	_launch_flights(hi, per, instant)


func _add_mark(view, hi: int, col: Color, hit: bool, t0: float) -> void:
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
	var m := {"node": root, "mat": mat, "ring_mat": ring_mat, "base_y": pos.y, "hit": hit, "color": col, "t0": t0, "chips": []}
	_marks.append(m)
	if hit:
		var chip: Node = view._static.get_node_or_null("Chip%d" % hi) if view._static != null else null
		if chip != null:
			for l in chip.find_children("*", "Label3D", false, false):
				var c := {"label": l, "scale": l.scale, "modulate": l.modulate,
					"no_depth": l.no_depth_test, "prio": l.render_priority}
				_chips.append(c)
				m.chips.append(c)
				# Zahl über dem Leuchten zeichnen, damit sie lesbar bleibt.
				l.no_depth_test = true
				l.render_priority = 20


## Leuchten je Feld: aufpulsen und anheben, solange es dran ist, danach gedämpft stehen bleiben.
func _update_glow(per: float) -> void:
	for m in _marks:
		if not is_instance_valid(m.node):
			continue
		var local: float = t - float(m.t0)
		var rise := clampf(local / maxf(0.05, per * 0.3), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - rise, 3.0)
		var fall := clampf((local - per) / maxf(0.05, per * 0.4), 0.0, 1.0)
		var level := lerpf(1.0, AFTER, fall) if m.hit else 1.0
		var pulse := (0.5 + 0.5 * sin(local * TAU * 2.2)) * (1.0 - fall)
		var a: float = (0.28 + 0.2 * pulse) if m.hit else 0.55
		m.mat.albedo_color = Color(m.color, a * e * level)
		var rc: Color = m.ring_mat.albedo_color
		m.ring_mat.albedo_color = Color(rc.r, rc.g, rc.b, (0.75 + 0.25 * pulse if m.hit else 0.85) * e * maxf(level, 0.5))
		if m.hit:
			m.node.position.y = m.base_y + LIFT * e * (1.0 - fall)
		for c in m.chips:
			if not is_instance_valid(c.label):
				continue
			var k := e * (1.0 - fall)
			c.label.scale = c.scale * (1.0 + 0.35 * k * (0.7 + 0.3 * pulse))
			c.label.modulate = c.modulate.lerp(Color("#7a3d00"), k * 0.6)


# --- Flug: Feld → Gebäude → Spieler -----------------------------------------------------

func _launch_flights(hi: int, per: float, instant: bool) -> void:
	var game = fx.game
	var view = fx.view
	var h = game.board.hexes[hi]
	var r: int = Res.TERRAIN_RES[h.terrain]
	var jobs: Array = []  # [vertex, player]
	for v in h.vertices:
		if v < 0 or not game.buildings.has(v):
			continue
		var b = game.buildings[v]
		var pi := int(b.player)
		if pi >= _gains.size() or int(_gains[pi][r]) <= 0:
			continue
		for k in (2 if bool(b.get("city", false)) else 1):
			jobs.append([int(v), pi])
	if jobs.is_empty():
		return
	_count("fly")
	var step := minf(0.12, per * 0.15) / speed
	for i in jobs.size():
		var v := int(jobs[i][0])
		var p := int(jobs[i][1])
		if instant or fx.reduced():
			_add_gain(p, r)
			continue
		var from: Vector2 = view.screen_pos("hex", hi)
		var at_house := func() -> Vector2: return view.screen_pos("vertex", v)
		if not fx._launch(r, from, at_house, step * i, false, ""):
			_add_gain(p, r)
			continue
		var to_player := anchor_fn(p, r)
		fx._last_flyer.arrive = func():
			# Am Gebäude angekommen: weiter zum Spieler.
			if not busy:
				return
			if fx._launch(r, at_house.call(), to_player, 0.0, false, ""):
				fx._last_flyer.arrive = func(): if busy: _add_gain(p, r)
			else:
				_add_gain(p, r)


## Bildschirmpunkt von Spieler p in der Leiste: mit Rohstoff res die offene Münze (hud.res_anchor), sonst
## hud.player_anchor, sonst Mitte des Banners.
func anchor_fn(p: int, res := -1) -> Callable:
	return func() -> Vector2:
		var hud = fx.hud
		if res >= 0 and hud != null and hud.has_method("res_anchor"):
			return hud.res_anchor(p, res)
		if hud != null and hud.has_method("player_anchor"):
			return hud.player_anchor(p)
		if hud != null and hud.has_method("player_rect"):
			var r: Rect2 = hud.player_rect(p)
			if r.size != Vector2.ZERO:
				return r.position + Vector2(28, r.size.y * 0.5)
		return Vector2(40, 140 + 90 * p)


# --- „+N Symbol“ bei den Spielern ------------------------------------------------------

func _add_gain(p: int, r: int, n := 1) -> void:
	var s = _sign(p)
	s.counts[r] = int(s.counts[r]) + n
	_fill_sign(s)
	s.panel.scale = Vector2.ONE * 1.25


## Vor der Tafel: genau die Mengen aus der Spiellogik zeigen (falls Flüge fehlten oder die Bank knapp war).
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


## Schilder rechts neben dem Anker des Spielers.
func _update_signs() -> void:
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
