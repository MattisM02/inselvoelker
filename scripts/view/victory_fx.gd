extends Control
## Siegfeier vor der Siegtafel: Die Kamera fliegt zu den Gebäuden des Siegers und umkreist sie langsam, aus
## den Gebäuden stieben Funken in Volksfarbe, oben stehen Porträt mit Siegkranz und Name, dazu Konfetti.
## Siegt ein Computer über die Menschen (lost), bleibt es bei Kamerafahrt, Porträt und wenigen Funken.
## „Bewegung reduzieren“: nur Porträt und Name, nichts bewegt sich.
##
## Liegt unter dem HUD: Öffnet sich die Siegtafel (end_title), kreist die Kamera dahinter weiter und das
## letzte Konfetti fällt aus.

const UITheme = preload("res://scripts/ui/ui_theme.gd")
const Medallion = preload("res://scripts/ui/medallion.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")

const FLY_SECONDS := 1.5
const TILT := 40.0
const DIST := 7.0
## Langsames Kreisen: höchste Auslenkung (Grad) und Dauer einer Hin- und Rückbewegung. Zahlen bleiben lesbar.
const SWAY := 16.0
const SWAY_SECONDS := 24.0
## Der Blick liegt über den Gebäuden, damit sie unter Porträt und Namen im Bild stehen.
const LOOK_UP := 0.9
## Gebäude in diesem Umkreis zählen zum selben Ort.
const CLUSTER_R := 2.2
const MAX_BURSTS := 5
const CONFETTI := 150
const PORTRAIT := 148.0
const PORTRAIT_Y := 44.0
const MAX_STEP := 1.0 / 30.0

var _view
var _t := 0.0
var _moving := false
var _from_pos := Vector3.ZERO
var _from_target := Vector3.ZERO
var _focus := Vector3.ZERO
var _title: Control
var _wreath: Wreath
var _rain: CPUParticles2D
var _bursts: Array = []


## opts = {lost: bool, reduced: bool, kind: String (Tastenbilder), theme: Theme}
func start(view, game, winner: int, opts: Dictionary) -> void:
	_view = view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = opts.get("theme")
	var reduced: bool = opts.get("reduced", false)
	var lost: bool = opts.get("lost", false)
	var w = game.players[winner]
	var spots := building_spots(view, game, winner)
	_build_title(w, str(opts.get("kind", "generic")), reduced)
	if reduced or spots.is_empty():
		return
	_focus = focus_point(spots)
	_from_pos = view._cam_pos
	_from_target = view._cam_target
	view._dice.visible = false
	_show_signs(false)  # sie stünden genau hinter dem Namen
	_moving = true
	var colors := confetti_colors(w.color())
	for i in mini(spots.size(), 1 if lost else MAX_BURSTS):
		_add_burst(spots[i][0], colors, 0.9 + 0.35 * i)
	if not lost:
		_add_rain(colors)


## Titel ausblenden, sobald die Siegtafel kommt.
func end_title() -> void:
	if _rain != null:
		_rain.emitting = false
	if _moving:
		create_tween().tween_property(_title, "modulate:a", 0.0, 0.2)
	else:
		_title.modulate.a = 0.0


func _exit_tree() -> void:
	if is_instance_valid(_view):
		_view.cam_override = {}
		if _view._dice != null:
			_view._dice.visible = true
		_show_signs(true)
	for b in _bursts:
		if is_instance_valid(b):
			b.queue_free()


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


## Schwerpunkt der dichtesten Gruppe von Gebäuden.
static func focus_point(spots: Array) -> Vector3:
	var best := Vector3.ZERO
	var best_w := -1
	for s in spots:
		var sum := Vector3.ZERO
		var weight := 0
		for o in spots:
			if s[0].distance_to(o[0]) <= CLUSTER_R:
				sum += o[0] * o[1]
				weight += o[1]
		if weight > best_w:
			best_w = weight
			best = sum / weight
	return best


static func confetti_colors(c: Color) -> Array:
	return [c.lerp(Color.WHITE, 0.12), c.lerp(Color.WHITE, 0.4), UITheme.GOLD, UITheme.PARCHMENT]


func _process(delta: float) -> void:
	if not _moving or not is_instance_valid(_view):
		return
	_t += minf(delta, MAX_STEP)
	var k := clampf(_t / FLY_SECONDS, 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var off := _from_pos - _from_target
	var sway := deg_to_rad(SWAY) * sin(TAU * _t / SWAY_SECONDS)
	var tilt := lerpf(asin(off.y / off.length()), deg_to_rad(TILT), k)
	var yaw := lerp_angle(atan2(off.x, off.z), sway, k)
	var dist := lerpf(off.length(), DIST, k)
	var target := _from_target.lerp(_focus + Vector3(0, LOOK_UP, 0), k)
	var dir := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
	_view.cam_override = {"position": target + dir * dist, "target": target}


# --- Porträt und Name ------------------------------------------------------------------

func _build_title(w, kind: String, reduced: bool) -> void:
	_title = Control.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title)
	_title.add_child(_shade(Control.PRESET_TOP_WIDE, 330.0, false))
	_title.add_child(_shade(Control.PRESET_BOTTOM_WIDE, 90.0, true))
	_wreath = Wreath.new()
	_wreath.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wreath.offset_left = -PORTRAIT * 0.5
	_wreath.offset_right = PORTRAIT * 0.5
	_wreath.offset_top = PORTRAIT_Y
	_wreath.offset_bottom = PORTRAIT_Y + PORTRAIT
	_wreath.pivot_offset = Vector2(PORTRAIT, PORTRAIT) * 0.5
	_title.add_child(_wreath)
	var m := Medallion.make(w.people_id, w.color(), PORTRAIT)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wreath.add_child(m)
	var l := UITheme.title_label("Sieg für %s!" % w.display_name(), 44)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = PORTRAIT_Y + PORTRAIT + 22.0
	l.offset_bottom = l.offset_top + 60.0
	_title.add_child(l)
	var keys := KeyHints.make(kind, "A: Siegtafel")
	keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	keys.offset_top = -52.0
	keys.offset_bottom = -22.0
	_title.add_child(keys)
	if reduced:
		return
	_wreath.grow = 0.0
	_wreath.scale = Vector2.ONE * 0.7
	_title.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_title, "modulate:a", 1.0, 0.3).set_delay(0.25)
	tw.tween_property(_wreath, "scale", Vector2.ONE, 0.5).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_wreath, "grow", 1.0, 0.9).set_delay(0.6)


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


# --- Konfetti und Funken ---------------------------------------------------------------

static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / colors.size())
		cols.append(colors[i])
	g.offsets = offsets
	g.colors = cols
	return g


## Papierschnipsel über die ganze Bildbreite.
func _add_rain(colors: Array) -> void:
	var img := Image.create(9, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_rain = CPUParticles2D.new()
	_rain.texture = ImageTexture.create_from_image(img)
	_rain.amount = CONFETTI
	_rain.lifetime = 5.5
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.direction = Vector2(0, 1)
	_rain.spread = 25.0
	_rain.gravity = Vector2(0, 45)
	_rain.initial_velocity_min = 50.0
	_rain.initial_velocity_max = 140.0
	_rain.angle_max = 360.0
	_rain.angular_velocity_min = -260.0
	_rain.angular_velocity_max = 260.0
	_rain.scale_amount_min = 0.7
	_rain.scale_amount_max = 1.5
	_rain.color_initial_ramp = _ramp(colors)
	_rain.emitting = false
	add_child(_rain)
	move_child(_rain, 0)
	resized.connect(_fit_rain)
	_fit_rain()
	get_tree().create_timer(0.8).timeout.connect(_rain.set_emitting.bind(true))


func _fit_rain() -> void:
	_rain.position = Vector2(size.x * 0.5, -20.0)
	_rain.emission_rect_extents = Vector2(size.x * 0.55, 8.0)


## Konfetti-Plättchen der Funkenstöße; warmup.gd zeichnet es beim Partiestart einmal vor, sonst
## kompiliert sein Material (Vertex-Farbe) erst im ersten Stoß der Siegfeier.
static func burst_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.012, 0.045)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	mesh.material = mat
	return mesh


## Funkenstoß aus einem Gebäude.
func _add_burst(at: Vector3, colors: Array, delay: float) -> void:
	var b := CPUParticles3D.new()
	b.mesh = burst_mesh()
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.amount = 44
	b.lifetime = 2.2
	b.one_shot = true
	b.explosiveness = 0.92
	b.direction = Vector3.UP
	b.spread = 32.0
	b.initial_velocity_min = 2.0
	b.initial_velocity_max = 3.8
	b.gravity = Vector3(0, -3.4, 0)
	b.damping_min = 0.3
	b.damping_max = 0.8
	b.particle_flag_rotate_y = true
	b.angle_max = 360.0
	b.angular_velocity_min = -300.0
	b.angular_velocity_max = 300.0
	b.color_initial_ramp = _ramp(colors)
	b.position = at + Vector3(0, 0.3, 0)
	b.emitting = false
	_view.add_child(b)
	_bursts.append(b)
	get_tree().create_timer(delay).timeout.connect(_fire.bind(b))


func _fire(b: CPUParticles3D) -> void:
	b.emitting = true
	Audio.play("vp", -10.0, randf_range(0.95, 1.15))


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
