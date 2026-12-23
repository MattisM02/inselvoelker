extends RefCounted
## Würfel-Sequenz nach der Landung (Teil von fx.gd, läuft in dessen Takt und ruht unter Abdeckbildern).
## Zeichnet über die Bühne (roll_stage.gd) und das Brett:
##   1. ZAHL: keine große Summen-Tafel; die Augen stehen sofort klein in der Würfelanzeige oben rechts,
##      dann eine kurze Pause (sum + to_pin), in der man die gelandeten Würfel auf dem Brett sieht
##   2. FOLGEN: die getroffenen Felder leuchten nacheinander auf (per_hex je Feld); je Karte fliegt ein Rohstoff in
##      einem Bogen vom Feld über das begünstigte Gebäude zur Münze des Spielers (eigene Hand unten oder offene
##      Leiste); dort ruht es kurz und geht dann in der Münze auf, im selben Bild zählt die Zahl hoch (Bahn und
##      Stapeln: coin_flight.gd, fx._update_flyers), daneben steht „+N Symbol“. Das Sturmfeld bleibt
##      dunkel mit dem Hinweis „kein Ertrag – Sturm“ (Waldläufer ernten dort trotzdem ihr Passiv).
##   2b. bei 7: STURM – die Sturmwolke zieht als Bildfolge über dem Sturmfeld auf (fx.STORM_FLIP_SECONDS · scale)
##   3. Tafel „Ertrag dieser Runde“ (bei 7: Sturm-Tafel mit allen, die abwerfen müssen). Sie bleibt stehen, bis
##      der aktive Spieler bestätigt (confirm); Computer bestätigen nach auto_confirm Sekunden von selbst.
## Option „Ertragstafel“ (table_mode): „always“ zeigt alles ausführlich mit Tafel; „storm“ (Standard) nur, wenn der Sturm
## einen Menschen betrifft (eigene 7, Abwurf, gesperrtes Feld); „never“ nie. Kurz und ohne Ertrag für Menschen (watchers)
## leuchten alle Felder gleichzeitig im Tempo quiet_scale.
## A während der Animation: erst schneller, dann direkt zur Tafel. Dauer aus balance.json, dice.yield.
## Angezeigte Zahlen: pending() meldet, was noch nicht angekommen ist; die Anzeige zieht es vom Spielstand ab.
## Die „+N“-Schilder überdauern die Sequenz: finish() legt sie in fx.gains ab, dort bleiben sie dice.yield.read_seconds
## voll lesbar, während das Spiel weiterläuft.
## Es fliegen genau so viele Karten, wie die Spiellogik verteilt hat (fx.production_jobs).

const Res = preload("res://scripts/core/res.gd")
const Tempo = preload("res://scripts/core/tempo.gd")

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
## Anzeige je Wurf: game_screen setzt alles vor dem Wurf.
var table_mode := "always"  # Settings.YIELD_TABLES
var quiet_scale := 1.0  # Zeitfaktor, wenn kein Mensch etwas bekommt
var watchers: Array = []  # Sitzplätze der Menschen

var _sum := 0
var _dice: Array = [0, 0]
var _player := 0
var _gains: Array = []
var _lost: Array = []  # [Spieler][Rohstoff]: stünde zu, aber die Bank ist leer
var _discards := {}  # bei 7: Spieler -> abzuwerfende Karten
var _hits: Array = []  # Feldindizes mit Ertrag
var _order: Array = []  # Abfolge der Felder (Treffer, zuletzt das Sturmfeld)
## Die ersten _idle_n Felder in _order bringen niemandem etwas (kein Gebäude): Sie leuchten zusammen im ersten Takt
## auf, statt je einen eigenen per_hex-Takt ohne Flug zu belegen (großes Brett: viele leere Felder je Zahl).
var _idle_n := 0
var _blocked := -1  # Sturmfeld mit gewürfelter Zahl
var _marks: Array = []  # {node, mat, ring_mat, base_y, hit, color, t0}
var _chips: Array = []  # {label, scale, modulate}
var _signs := {}  # Spieler -> GainSign (nur während der Sequenz, danach in fx.gains)
var _jobs := {}  # Feld -> [[Ecke, Spieler, Rohstoff], ...] aus fx.production_jobs
var _next_hex := 0
var _t_hexes := 0.0
var _phase := ""
var _t_storm := 0.0
var _storm_started := false
var _d := {}
var _quiet := false


func _init(fx_ref) -> void:
	fx = fx_ref


func config() -> Dictionary:
	if fx.game != null and fx.game.cfg is Dictionary:
		return fx.game.cfg.get("dice", {}).get("yield", {})
	return {}


func durations(k_scale := scale) -> Dictionary:
	var cfg := config()
	var out := {}
	for k in DEFAULTS:
		out[k] = float(cfg.get(k, DEFAULTS[k])) * k_scale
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
	_lost = []
	_jobs = {}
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
	_idle_n = 0
	_d = durations()
	_quiet = false
	busy = true
	speed = 1.0
	t = 0.0
	_next_hex = 0
	_storm_started = false
	_phase = "sum"
	_count("sequence")
	stage().show_sum(int(_dice[0]), int(_dice[1]), _sum, _player, float(_d.sum), float(_d.to_pin))


## Ergebnis aus dem Ereignis „produced“: gains[Spieler][Rohstoff].
func set_gains(gains: Array, lost: Array = []) -> void:
	_gains = gains
	_lost = lost
	_jobs = {}
	for j in fx.production_jobs(_sum, gains):
		if not _jobs.has(int(j[0])):
			_jobs[int(j[0])] = []
		_jobs[int(j[0])].append([int(j[1]), int(j[2]), int(j[3])])
	var idle: Array = _hits.filter(func(hi): return not _jobs.has(hi))
	_order = idle + _hits.filter(func(hi): return _jobs.has(hi))
	if _blocked >= 0:
		_order.append(_blocked)
	_idle_n = idle.size()
	_quiet = table_mode != "always" and not _watcher_gains()
	if _quiet:
		_d = durations(minf(scale, quiet_scale))

func _watcher_gains() -> bool:
	for p in watchers:
		if int(p) < _gains.size() and Res.total(_gains[int(p)]) + _lost_total(int(p)) > 0:
			return true
	return false

func _lost_total(p: int) -> int:
	return Res.total(_lost[p]) if p < _lost.size() else 0

## Kommt nach der Animation die Tafel?
func _wants_table() -> bool:
	if table_mode != "storm":
		return table_mode == "always"
	if _sum == 7:
		return watchers.has(_player) or watchers.any(func(p): return _discards.has(int(p)))
	# Auch bei knapper Bank, wenn einem Menschen dadurch Karten entgehen: die Tafel sagt warum.
	return (_blocked >= 0 and _watcher_blocked()) or _watcher_lost()


## Entgehen einem Menschen Karten, weil die Bank zu wenig hat?
func _watcher_lost() -> bool:
	for p in watchers:
		if _lost_total(int(p)) > 0:
			return true
	return false

## Sperrt der Sturm ein Feld, an dem ein Mensch steht (und dort nichts erntet)?
func _watcher_blocked() -> bool:
	var fed: Array = _jobs.get(_blocked, []).map(func(j): return int(j[1]))
	for v in fx.game.board.hexes[_blocked].vertices:
		if fx.game.buildings.has(v):
			var p := int(fx.game.buildings[v].player)
			if watchers.has(p) and not fed.has(p):
				return true
	return false

## Was noch nicht beim Spieler angekommen ist: [Spieler][Rohstoff]; leer, wenn nichts mehr fehlt (Tafel offen,
## Sequenz vorbei oder abgebrochen). Ab der Tafel stimmt die Anzeige genau mit dem Spielstand überein.
func pending() -> Array:
	if not busy or _phase == "table" or _gains.is_empty():
		return []
	var out: Array = []
	for p in _gains.size():
		var row: Array = []
		for r in Res.COUNT:
			var got := int(_signs[p].counts[r]) if _signs.has(p) else 0
			row.append(maxi(0, int(_gains[p][r]) - got))
		out.append(row)
	return out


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
				if _sum == 7 and fx.storm_cloud.available() and not fx.reduced():
					_phase = "storm"
					_t_storm = t
					_storm_started = true
					fx._start_storm(false, fx.STORM_FLIP_SECONDS * scale)
				elif _sum == 7 or _order.is_empty():
					_to_table()
				else:
					_phase = "hexes"
					_t_hexes = t
					_count("glow")
		"hexes":
			var per: float = maxf(0.05, float(_d.per_hex))
			# Ohne Ertrag für Menschen leuchten alle Felder zugleich.
			var step := 0.0 if _quiet else per
			while _next_hex < _order.size() and t >= _t_hexes + step * _slot(_next_hex):
				_start_hex(_order[_next_hex], per)
				_next_hex += 1
			if t >= _t_hexes + (per if _quiet else per * _slots()) + float(_d.settle):
				_to_table()
		"storm":
			if t >= _t_storm + fx.STORM_FLIP_SECONDS * scale or not fx.storm_cloud.active():
				_to_table()
		"table":
			if auto:
				confirm()
	_update_glow(per_hex_now())
	_update_signs(delta)


## Takt, in dem Feld i von _order aufleuchtet: leere Felder alle im ersten.
func _slot(i: int) -> int:
	return maxi(0, i - _idle_n)


## Takte der ganzen Folge (mindestens einer, auch wenn nur leere Felder leuchten).
func _slots() -> int:
	return maxi(1, _order.size() - _idle_n)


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
			c.label.visible = false
	_chips.clear()
	if not _signs.is_empty():
		_settle_signs()
		for p in _signs:
			fx.gains.rest(_signs[p], float(config().get("read_seconds", 3.0)) * Tempo.read_scale())
	_signs.clear()
	if fx.stage != null:
		fx.stage.clear_sequence()
	fx._sync_held()
	if was:
		fx.yield_done.emit()


func _count(kind: String) -> void:
	started[kind] = int(started.get(kind, 0)) + 1


## Hinweis, wenn die Bank einen Rohstoff nicht für alle hatte (gängige Regel: betrifft es mehrere, bekommt
## keiner etwas davon; betrifft es nur einen, bekommt er den Rest). "" = kein Engpass.
static func shortage_note(gains: Array, lost: Array) -> String:
	for r in Res.COUNT:
		var short := false
		var partial := false
		for p in lost.size():
			if int(lost[p][r]) > 0:
				short = true
				if p < gains.size() and int(gains[p][r]) > 0:
					partial = true
		if short:
			return ("Die Bank hat nicht genug %s – es gibt nur den Rest." if partial else "Die Bank hat zu wenig %s – niemand bekommt etwas.") % Res.NAMES[r]
	return ""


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
	if _phase == "storm":
		fx.storm_cloud.stop()  # A: direkt zur Sturm-Tafel
	# Was noch nicht angekommen ist, sofort eintragen (A hat übersprungen oder Flüge fehlten).
	while _next_hex < _order.size():
		_start_hex(_order[_next_hex], per_hex_now(), true)
		_next_hex += 1
	_settle_signs()
	if not _wants_table():
		finish()
		return
	_phase = "table"
	fx._sync_held()  # ab jetzt zeigt die Anzeige genau den Spielstand (auch wenn A übersprungen hat)
	if _sum == 7:
		stage().show_storm_table(_discards, confirm_kind, auto_confirm)
		if not fx.reduced() and not _storm_started:
			fx._start_storm(false)
		_count("storm")
		return
	var note := ""
	var short := shortage_note(_gains, _lost)
	if not _any_gain():
		note = "Kein Ertrag – der Sturm blockiert das Feld." if _blocked >= 0 and _hits.is_empty() else "Kein Ertrag – an den Feldern mit der %d steht kein Gebäude." % _sum
		if short != "":
			note = short
		if _hits.is_empty() and _blocked < 0:
			note = "Kein Ertrag – kein Feld trägt die %d." % _sum
		_count("none")
	elif short != "":
		# Engpass geht vor dem Sturm-Hinweis: sonst wundert sich der Spieler, warum ihm Karten fehlen.
		note = short
	elif _blocked >= 0:
		note = "Das Feld unter dem Sturm bringt nichts."
	stage().show_yield_table(_gains, note, confirm_kind, auto_confirm)


# --- Felder nacheinander ------------------------------------------------------------------

func _start_hex(hi: int, per: float, instant := false) -> void:
	var hit := hi != _blocked
	_add_mark(fx.view, hi, GLOW if hit else DIM, hit, 0.0 if instant else t)
	if not hit and not instant:
		stage().hex_note(hi, "Sturm – nur Waldläufer ernten" if _jobs.has(hi) else "kein Ertrag – Sturm")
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
				l.visible = true  # sonst zeigt das zusammengefasste Zahl-Mesh die Zahl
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

## Je Karte ein Flug: Start zwischen Feldmitte und Gebäude (dort hebt das Symbol ab), dann ein durchgehender
## Bogen zur Münze des Spielers. Die Staffelung ist gleichmäßig und läuft im Tempo der Sequenz (fx: seq).
func _launch_flights(hi: int, per: float, instant: bool) -> void:
	var jobs: Array = _jobs.get(hi, [])
	if jobs.is_empty():
		return
	_count("fly")
	# Gleichmäßig gestaffelt: nie ein Klumpen (mindestens 0,07 s Abstand, solange der Takt reicht), nie eine Lücke.
	var step := minf(0.11, per * 0.6 / maxf(1.0, jobs.size()))
	for i in jobs.size():
		var v := int(jobs[i][0])
		var p := int(jobs[i][1])
		var r := int(jobs[i][2])
		if instant or fx.reduced():
			_add_gain(p, r)
			continue
		var twin := 0
		var twins := 0
		for k in jobs.size():
			if int(jobs[k][0]) == v:
				twins += 1
				if k < i:
					twin += 1
		var from_fn: Callable = fx.field_source(hi, v, twin, twins)
		if not fx._launch(r, from_fn.call(), fx._res_target(p, r), step * i, false, ""):
			_add_gain(p, r)
			continue
		var f = fx._last_flyer
		f.seq = true
		f.from_fn = from_fn
		f.rests = true
		f.rest_d_fn = fx._res_target_d(p, r)
		f.px_fn = fx._res_target_px(p, r)
		f.room_fn = fx._res_target_room(p, r)
		# Bei kurzer Anzeige fliegt die Karte schneller, damit sie vor dem Ende ankommt.
		f.dur = clampf(per + float(_d.settle) - step * i, fx.FLY_MIN_REAL, fx.YIELD_FLY_SECONDS)
		# Nach der Tafel (A hat übersprungen) zählt ein Nachzügler nicht mehr: dort steht schon alles.
		f.arrive = func(): if busy and _phase != "table": _add_gain(p, r)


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
	# Nie mehr als die Spiellogik verteilt hat.
	var cap := int(_gains[p][r]) if p < _gains.size() else n
	s.set_count(r, mini(int(s.counts[r]) + n, cap) if cap > 0 else int(s.counts[r]) + n)


## Vor der Tafel: genau die Mengen aus der Spiellogik zeigen (falls Flüge fehlten oder die Bank knapp war).
func _settle_signs() -> void:
	for p in _gains.size():
		if Res.total(_gains[p]) + _lost_total(p) <= 0:
			continue
		var s = _sign(p)
		for r in Res.COUNT:
			s.set_count(r, int(_gains[p][r]))
			s.set_lost(r, int(_lost[p][r]) if p < _lost.size() else 0)


func _sign(p: int):
	if not _signs.has(p):
		_signs[p] = fx.gains.open(p, fx._color(p), range(Res.COUNT).map(func(r): return Res.icon(r)), sign_anchor(p))
		_count("sign")
	return _signs[p]


## Wo das Schild von Spieler p steht: rechts neben seiner offenen Rohstoffleiste (verdeckt keine Zahl),
## ohne Leiste rechts neben seiner Tafel; Bezugspunkt ist die linke Mitte der beiden Schildplätze.
func sign_anchor(p: int) -> Vector2:
	var hud = fx.hud
	if hud != null and hud.has_method("strip_rect"):
		var sr: Rect2 = hud.strip_rect(p)
		if sr.size != Vector2.ZERO:
			return Vector2(sr.end.x + 8.0, sr.get_center().y)
	if hud != null and hud.has_method("player_rect"):
		var pr: Rect2 = hud.player_rect(p)
		if pr.size != Vector2.ZERO:
			return Vector2(pr.end.x + 8.0, pr.get_center().y)
	return anchor_fn(p).call() + Vector2(30, 0)

func _update_signs(delta: float) -> void:
	for p in _signs:
		_signs[p].pulse(delta, fx.reduced())
