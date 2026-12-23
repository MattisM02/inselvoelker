extends Control
## Siegmoment vor der Siegtafel (Storyboard 20.12.2026, Freigabe Mattis), im klassischen Spiel und im Archipel gleich:
## Gewinnt ein Mensch („fest“): Abend bis blaue Stunde, Häuser und Wege des Siegers glühen, Wimpel fahren hoch,
## Feuerwerk über dem Meer; vom oberen Bildrand rollt eine Standarte mit Porträt und Namen.
## Gewinnt ein Computer („laternen“): warmer Abend, Laternen steigen auf, unten ein Band mit Porträt und Namen.
## Die Kamera fliegt zur Stadt (Archipel: zum Monument) und schaut aus der Richtung mit der freiesten Sicht
## (victory_shot.gd); die Standarte hängt auf der Seite, auf der sie kein Haus des Siegers verdeckt. Die Wahl
## hängt nur vom Brett ab und ist online bei allen gleich.
## „Bewegung reduzieren“: sofort das fertige Bild, nichts fliegt, steigt oder blüht.
## Liegt unter dem HUD; A zeigt jederzeit die Siegtafel (end_title), die Bühne bleibt dahinter stehen. Mit der
## Siegtafel gleitet die Kamera aus der Nähe in eine ruhige, weite Aufsicht auf das Gebiet des Siegers und steht dann.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const EventRibbon = preload("res://scripts/ui/event_ribbon.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const VictoryStage = preload("res://scripts/view/victory_stage.gd")
const Shot = preload("res://scripts/view/victory_shot.gd")

const FLY_SECONDS := 1.6
## Nach dem Anflug schiebt sich die Kamera in dieser Zeit langsam näher.
const DRIFT_SECONDS := 6.0
const TILT := 14.0
## Blick der Variante fest: Ziel etwas links im Bild (Platz für die Standarte), Feuerwerk dahinter.
const FEST_DIST := 4.6
const FEST_UP := 1.0
const FEST_SIDE := 0.6
const LANTERN_DIST := 3.3
const LANTERN_UP := 0.5
## Standarte in UI-Pixeln (1280 x 720): Mitte, Breite, Höhe des Tuchs samt Spitze.
const FLAG_X := 1010.0
const FLAG_W := 300.0
const FLAG_H := 446.0
const PORTRAIT := 150.0
const RIBBON_Y := 596.0
const MAX_STEP := 1.0 / 30.0
## Gebäude in diesem Umkreis zählen zum selben Ort.
const CLUSTER_R := 2.2
const MAX_CANDIDATES := 4
## Hinter der Siegtafel: Gleitzeit in die weite Aufsicht, Abstand als Anteil der Spielkamera fürs ganze Brett
## (Blickwinkel wie im Spiel) und wie weit die Mitte vom Brett zu den Gebäuden des Siegers rückt. Auf großen
## Karten (Archipel) höchstens BOARD_NEAR weit weg, damit die Insel des Siegers nicht winzig wird.
const BOARD_SECONDS := 2.4
const BOARD_DIST := 0.7
const BOARD_PULL := 0.6
const BOARD_NEAR := 14.0

var variant := "fest"
var shot := {}
var stage: Node3D
var _view
var _t := 0.0
var _moving := false
var _from_pos := Vector3.ZERO
var _from_target := Vector3.ZERO
var _title: Control
var _flag: Standarte
var _ribbon: EventRibbon
var _symbols := false
var _near: Array = []
var _big := false
## Weite Aufsicht hinter der Siegtafel: {position, target}; leer, solange die Feier läuft.
var board_cam := {}
var _board_t := 0.0
var _board_from := {}


## opts = {bot: bool (ein Computer hat gewonnen), reduced: bool, kind: String (Tastenbilder), theme: Theme,
##         target: Vector3 (Archipel: Monument; sonst die Stadt mit der freiesten Sicht), big: bool (Ziel ist ein Monument),
##         hide: Array (Knoten, die während der Feier ruhen)}
func start(view, game, winner: int, opts: Dictionary) -> void:
	_view = view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = opts.get("theme")
	var reduced: bool = opts.get("reduced", false)
	variant = "laternen" if bool(opts.get("bot", false)) else "fest"
	var w = game.players[winner]
	var spots := building_spots(view, game, winner)
	var candidates: Array = [opts.target] if opts.has("target") else candidates_of(spots)
	if candidates.is_empty():
		_build_title(w, str(opts.get("kind", "generic")), reduced, false)
		return
	shot = choose(view, candidates, spots, variant, bool(opts.get("big", false)))
	var roads: Array = []
	if "roads" in game:
		for e in game.roads:
			if int(game.roads[e]) == winner:
				roads.append(view.world_pos("edge", int(e)))
	var near: Array = spots.map(func(s): return s[0])
	near.sort_custom(func(a: Vector3, b: Vector3): return a.distance_squared_to(shot.at) < b.distance_squared_to(shot.at))
	_near = near
	_big = bool(opts.get("big", false))
	stage = VictoryStage.new()
	stage.variant = variant
	stage.reduced = reduced
	view.add_child(stage)
	stage.setup(view, w.color(), shot.at, shot.yaw, near, roads, opts.get("hide", []))
	view._dice.visible = false
	_show_signs(false)
	# Symbole über den Figuren und Ringe der Hervorhebung stören das Bild; die Häuser glühen stattdessen.
	_symbols = view.piece_symbols
	view.set_piece_symbols(false)
	view.set_highlight([], Color.WHITE)
	_build_title(w, str(opts.get("kind", "generic")), reduced, shot.left)
	_from_pos = view._cam_pos
	_from_target = view._cam_target
	_moving = true
	if reduced:
		_t = FLY_SECONDS + DRIFT_SECONDS
	_aim()


## Titel ausblenden, sobald die Siegtafel kommt.
func end_title() -> void:
	if _title != null:
		create_tween().tween_property(_title, "modulate:a", 0.0, 0.2)
	if shot.is_empty() or not is_instance_valid(_view) or _view.cam_override.is_empty():
		return
	board_cam = wide_camera(_view._fit, shot.at, [] if _big else _near, 1.0 if _big else BOARD_PULL)
	_board_from = _view.cam_override.duplicate()
	_board_t = BOARD_SECONDS if bool(stage != null and stage.reduced) else 0.0
	_moving = true
	_aim()


## Ruhige, weite Aufsicht: Blickrichtung und Neigung der Spielkamera (fit = {position, target} fürs ganze Brett),
## näher dran und um pull zur Mitte der Gebäude des Siegers (near; sonst at) gerückt.
static func wide_camera(fit: Dictionary, at: Vector3, near: Array, pull := BOARD_PULL) -> Dictionary:
	if fit.is_empty():
		return {}
	var c := at
	if not near.is_empty():
		c = Vector3.ZERO
		for p: Vector3 in near:
			c += p
		c /= near.size()
	var ft: Vector3 = fit.target
	var target := ft.lerp(Vector3(c.x, ft.y, c.z), pull)
	var back: Vector3 = ((fit.position as Vector3) - ft) * BOARD_DIST
	return {"position": target + back.limit_length(BOARD_NEAR), "target": target}


func _exit_tree() -> void:
	if is_instance_valid(_view):
		_view.cam_override = {}
		if _view._dice != null:
			_view._dice.visible = true
		_show_signs(true)
		if _symbols:
			_view.set_piece_symbols(true)
	if is_instance_valid(stage):
		stage.get_parent().remove_child(stage)
		stage.queue_free()


func _show_signs(on: bool) -> void:
	for s in _view._sign_nodes.values():
		if is_instance_valid(s):
			s.visible = on


## Gebäude des Siegers als [Ort, Gewicht], Städte zuerst.
static func building_spots(view, game, winner: int) -> Array:
	var out: Array = []
	for v in game.buildings:
		var b: Dictionary = game.buildings[v]
		if int(b.player) == winner:
			out.append([view.world_pos("vertex", int(v)), 2 if b.get("city", false) else 1])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


## Mögliche Ziele: Städte, sonst Siedlungen, die mit den meisten Nachbarn zuerst.
static func candidates_of(spots: Array) -> Array:
	var best: Array = spots.filter(func(s): return s[1] == spots[0][1]) if not spots.is_empty() else []
	best.sort_custom(func(a, b): return _weight(spots, a[0]) > _weight(spots, b[0]))
	return best.slice(0, MAX_CANDIDATES).map(func(s): return s[0])


static func _weight(spots: Array, at: Vector3) -> int:
	var n := 0
	for o in spots:
		if at.distance_to(o[0]) <= CLUSTER_R:
			n += o[1]
	return n


## Kamera für Ziel at aus Richtung yaw (Grad): {position, target}.
static func camera_for(at: Vector3, yaw: float, variant_name: String, left: bool, dist_scale := 1.0) -> Dictionary:
	var y := deg_to_rad(yaw)
	var t := deg_to_rad(TILT)
	var right := Vector3(cos(y), 0, -sin(y))
	var look := at + Vector3(0, LANTERN_UP, 0)
	var dist := LANTERN_DIST
	if variant_name == "fest":
		look = at + right * FEST_SIDE * (-1.0 if left else 1.0) + Vector3(0, FEST_UP, 0)
		dist = FEST_DIST
	return {"position": look + Vector3(sin(y) * cos(t), sin(t), cos(y) * cos(t)) * dist * dist_scale, "target": look}


## Bester Blick: freieste Sicht aufs Ziel, dabei keine Standarte über einem Haus des Siegers; bei Gleichstand
## der geradeste Blick. {at, yaw, left, seen}
static func choose(view, candidates: Array, spots: Array, variant_name: String, big: bool) -> Dictionary:
	var sight := Shot.new()
	sight.collect(view._static)
	for n in [view._pieces, view._pieces_batch]:
		if is_instance_valid(n):
			sight.collect(n)
	var aspect := 16.0 / 9.0
	if view.get_viewport() != null:
		var vs: Vector2 = view.get_viewport().get_visible_rect().size
		aspect = vs.x / maxf(vs.y, 1.0)
	var best := {}
	var score := []
	for at: Vector3 in candidates:
		for yaw in Shot.YAWS:
			for left in ([false, true] if variant_name == "fest" else [false]):
				var cam := camera_for(at, yaw, variant_name, left)
				var seen := sight.free_share(cam.position, at, 0.4 if big else 0.25, 1.1 if big else 0.6)
				var free := variant_name != "fest" or not _under_flag(cam, spots, left, aspect)
				var s := [1 if free else 0, roundi(seen * 20.0), -absf(yaw), 0 if left else 1]
				if score.is_empty() or _better(s, score):
					score = s
					best = {"at": at, "yaw": float(yaw), "left": left, "seen": seen}
	return best


static func _better(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


## Liegt ein Haus des Siegers dort im Bild, wo die Standarte hängt?
static func _under_flag(cam: Dictionary, spots: Array, left: bool, aspect: float) -> bool:
	var basis := Basis.looking_at(cam.target - cam.position)
	var inv := basis.inverse()
	var h := tan(deg_to_rad(35.0) * 0.5)
	var cx := (1280.0 - FLAG_X if left else FLAG_X) / 1280.0
	var half := FLAG_W * 0.5 / 1280.0
	for s in spots:
		for up: float in [0.1, 0.35]:
			var p: Vector3 = inv * (s[0] + Vector3(0, up, 0) - cam.position)
			if p.z >= -0.1:
				continue
			var x := 0.5 + 0.5 * p.x / (-p.z * h * aspect)
			var y := 0.5 - 0.5 * p.y / (-p.z * h)
			if absf(x - cx) < half + 0.02 and y < FLAG_H / 720.0 + 0.02:
				return true
	return false


func _process(delta: float) -> void:
	if _ribbon != null:
		_ribbon.step(minf(delta, MAX_STEP))
	if not _moving or not is_instance_valid(_view):
		return
	_t += minf(delta, MAX_STEP)
	if not board_cam.is_empty():
		_board_t += minf(delta, MAX_STEP)
	_aim()


## Anflug von der Spielkamera (FLY_SECONDS), danach schiebt sie sich langsam etwas näher.
func _aim() -> void:
	if not board_cam.is_empty():
		var b := smoothstep(0.0, 1.0, clampf(_board_t / BOARD_SECONDS, 0.0, 1.0))
		_view.cam_override = {"position": (_board_from.position as Vector3).lerp(board_cam.position, b),
			"target": (_board_from.target as Vector3).lerp(board_cam.target, b)}
		_moving = b < 1.0
		return
	var drift := clampf((_t - FLY_SECONDS) / DRIFT_SECONDS, 0.0, 1.0)
	var cam := camera_for(shot.at, shot.yaw + 4.0 * (1.0 - drift), variant, shot.left, lerpf(1.1, 1.0, smoothstep(0.0, 1.0, drift)))
	var k := clampf(_t / FLY_SECONDS, 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	_view.cam_override = {"position": _from_pos.lerp(cam.position, k), "target": _from_target.lerp(cam.target, k)}


# --- Standarte, Band, Porträt ----------------------------------------------------------

func _build_title(w, kind: String, reduced: bool, left: bool) -> void:
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title)
	_title.add_child(_shade(Control.PRESET_BOTTOM_WIDE, 90.0, true))
	if variant == "fest":
		_build_flag(w, reduced, 1280.0 - FLAG_X if left else FLAG_X)
		var keys := KeyHints.make(kind, "A: Siegtafel")
		keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		keys.offset_top = -52.0
		keys.offset_bottom = -22.0
		_title.add_child(keys)
	else:
		_build_ribbon(w, reduced)


## Standarte vom oberen Bildrand: rollt aus, dann erscheinen Porträt mit Kranz, „Sieg!“, Name und Volk.
func _build_flag(w, reduced: bool, x: float) -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = x / 1280.0
	box.anchor_right = x / 1280.0
	box.offset_left = -FLAG_W * 0.5
	box.offset_right = FLAG_W * 0.5
	box.offset_bottom = 720.0
	_title.add_child(box)
	_flag = Standarte.new()
	_flag.col = w.color()
	_flag.size = Vector2(FLAG_W, 720)
	box.add_child(_flag)
	var text := Control.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size = Vector2(FLAG_W, 720)
	box.add_child(text)
	var wreath := _portrait(w, Vector2(FLAG_W * 0.5, 138.0), PORTRAIT)
	text.add_child(wreath)
	var who: PackedStringArray = w.display_name().split(" – ")
	for e in [["Sieg!", 50, 236.0, 64.0], [who[0], 38, 296.0, 52.0], [who[-1] if who.size() > 1 else "", 26, 342.0, 38.0]]:
		var l := UITheme.title_label(e[0], e[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.add_theme_color_override("font_color", UITheme.FOCUS_TEXT if e[1] == 50 else UITheme.PARCHMENT)
		l.add_theme_constant_override("outline_size", 0)
		l.position = Vector2(15.0, e[2])
		l.size = Vector2(FLAG_W - 30.0, e[3])
		text.add_child(l)
	if reduced:
		return
	_flag.down = 0.0
	text.modulate.a = 0.0
	wreath.grow = 0.0
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(_flag, "down", 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(text, "modulate:a", 1.0, 0.25)
	tw.tween_property(wreath, "grow", 1.0, 0.8)


## Band unten mit dem Porträt am linken Ende.
func _build_ribbon(w, reduced: bool) -> void:
	var r := EventRibbon.new()
	_ribbon = r
	_title.add_child(r)
	# Das Porträt ist das Bild des Bands (links vor dem Stoff); Band samt Porträt stehen in der Bildmitte.
	var s := 1.3
	var d := 138.0 / s
	var wreath := _portrait(w, Vector2(d, d) * 0.5, d)
	wreath.custom_minimum_size = Vector2(d, d)
	r.picture = wreath
	r.centered = true
	r.accent = w.color()
	r.title = "Sieg für %s!" % w.display_name()
	r.play(600.0, 0.01 if reduced else 0.45, 0.2)
	# Lange Namen: Band samt Porträt passt immer ins Bild.
	s = minf(s, 1200.0 / maxf(r.size.x, 1.0))
	r.scale = Vector2.ONE * s
	r.pivot_offset = Vector2.ZERO  # sonst skaliert das Band um seine Mitte und die Lage unten stimmt nicht
	r.set_anchors_preset(Control.PRESET_TOP_LEFT)
	r.position = Vector2(640.0 - r.size.x * s * 0.5, RIBBON_Y - r._band.get_center().y * s)
	if reduced:
		r.step(1.2)
		return
	wreath.grow = 0.0
	wreath.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(wreath, "modulate:a", 1.0, 0.3)
	tw.tween_property(wreath, "grow", 1.0, 0.8)


func _portrait(w, center: Vector2, d: float) -> Wreath:
	var wreath := Wreath.new()
	wreath.position = center - Vector2(d, d) * 0.5
	wreath.size = Vector2(d, d)
	var m := Medallion.make(w.people_id, w.color(), d)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wreath.add_child(m)
	return wreath


## Weicher dunkler Verlauf am Bildrand, damit Name und Tastenhinweis lesbar bleiben.
func _shade(preset: int, height: float, bottom: bool) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(UITheme.WOOD_DARK, 0.72))
	g.set_color(1, Color(UITheme.WOOD_DARK, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 64
	t.fill_from = Vector2(0, 1 if bottom else 0)
	t.fill_to = Vector2(0, 0 if bottom else 1)
	var r := TextureRect.new()
	r.texture = t
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_and_offsets_preset(preset)
	if bottom:
		r.offset_top = -height
	else:
		r.offset_bottom = height
	return r


## Lorbeerkranz aus goldenen Blättern um das Porträt; grow 0..1 lässt ihn von unten nach oben wachsen.
class Wreath extends Control:
	const LEAVES := 11
	const DARK := Color("#94783a")

	var grow := 1.0:
		set(v):
			grow = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5 + 9.0
		for side: float in [-1.0, 1.0]:
			for i in LEAVES:
				var g := clampf(grow * (LEAVES + 2) - i, 0.0, 1.0)
				if g <= 0.05:
					continue
				# Von unten (90°) seitlich hinauf, oben bleibt der Kranz offen.
				var a: float = PI * 0.5 - side * deg_to_rad(9.0 + i * 13.5)
				var at := c + Vector2(cos(a), sin(a)) * r
				var up: Vector2 = Vector2(sin(a), -cos(a)) * side
				for out: float in [1.0, -1.0]:
					var dir: Vector2 = (up + Vector2(cos(a), sin(a)) * 0.75 * out).normalized()
					_leaf(at, dir, 30.0 * g * (1.0 - 0.025 * i), DARK if out < 0.0 else UITheme.GOLD)

	func _leaf(at: Vector2, dir: Vector2, length: float, col: Color) -> void:
		var n := dir.orthogonal() * length * 0.2
		draw_colored_polygon(PackedVector2Array([at, at + dir * length * 0.35 + n, at + dir * length * 0.75 + n * 0.7,
			at + dir * length, at + dir * length * 0.75 - n * 0.7, at + dir * length * 0.35 - n]), col)
		draw_line(at, at + dir * length * 0.9, col.darkened(0.25), 1.0, true)


## Standarte in Volksfarbe mit Goldsaum und Spitze; down 0..1 = ausgerollt.
class Standarte extends Control:
	var col := Color.WHITE
	var down := 1.0:
		set(v):
			down = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := col.lerp(UITheme.WOOD, 0.22)
		if col.get_luminance() > 0.55:
			c = UITheme.BRASS.darkened(0.32)
		var w := size.x
		var h := 400.0 * down
		var shape := func(o: Vector2) -> PackedVector2Array:
			return PackedVector2Array([o, o + Vector2(w, 0), o + Vector2(w, h + 46), o + Vector2(w * 0.5, h), o + Vector2(0, h + 46)])
		draw_colored_polygon(shape.call(Vector2(8, 10)), Color(UITheme.WOOD_DARK, 0.3))
		draw_colored_polygon(shape.call(Vector2.ZERO), c)
		# Zwei Stofffalten als hellere und dunklere Facette.
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.34, 0), Vector2(w * 0.2, h + 28), Vector2(0, h + 46)]), c.lightened(0.09))
		draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w * 0.78, 0), Vector2(w * 0.7, h + 18), Vector2(w, h + 46)]), c.darkened(0.1))
		var gold := UITheme.BRASS_LIGHT
		for o: float in [0.0, 12.0]:
			draw_polyline(PackedVector2Array([Vector2(o + 3, 0), Vector2(o + 3, h + 40 - o), Vector2(w * 0.5, h - 6 - o), Vector2(w - o - 3, h + 40 - o), Vector2(w - o - 3, 0)]),
				gold if o == 0.0 else Color(gold, 0.45), 5.0 if o == 0.0 else 1.5, true)
