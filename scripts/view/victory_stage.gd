extends Node3D
## Bühne der Siegfeier auf dem Brett (Storyboard 20.12.2026, Freigabe Mattis):
## „fest“ (ein Mensch gewinnt): Abend bis blaue Stunde, Häuser und Wege des Siegers glühen, Wimpelmasten fahren
## aus dem Boden, Raketen und Feuerwerk in Volksfarbe und Gold über dem Meer.
## „laternen“ (ein Computer gewinnt): warmer Abend, Häuser leuchten, zwei Masten mit Wimpelkette am Ziel, Papierlaternen
## steigen auf.
## Während der Feier ruhen Sturmwolke, Möwen und alles in hide; das Meer glänzt weicher. Beim Entfernen stellt die
## Bühne Licht, Himmel und alles Ausgeblendete genau wieder her.
## Leistung: Laternen und Funken sind CPUParticles3D (je ein Draw Call), höchstens MAX_LAMPS Punktlichter.

const Bauten = preload("res://scripts/archipel/a_bauten.gd")

## Dauer, bis der Abend da ist (s).
const DUSK := 2.0
const MAX_LAMPS := 6
const MAX_MASTS := 5
## Feuerwerk: Zeitpunkte der ersten Blüten, danach alle BURST_EVERY Sekunden eine neue.
const BURSTS := [2.0, 2.5, 3.1, 3.6, 4.2]
const BURST_EVERY := 1.3
const MAX_BURSTS := 12
const ROCKET := 0.55

const LAMP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float boost = 1.35;
void fragment() {
	// Papier glüht unten heller als oben.
	ALBEDO = COLOR.rgb * boost * mix(1.25, 0.8, clamp(UV.y, 0.0, 1.0));
}
"""

static var _lamp_shader: Shader

var variant := "fest"
var reduced := false
var _view
var _t := 0.0
var _col := Color.WHITE
var _target := Vector3.ZERO
var _right := Vector3.RIGHT
var _back := Vector3.BACK
var _saved := {}
var _hidden: Array = []
var _masts: Array = []
var _bursts: Array = []
var _next_burst := 0
var _lanterns: CPUParticles3D


## view: BoardView; target: Mitte des Ziels (Stadt oder Monument); yaw: Blickrichtung der Kamera (Grad);
## spots: Gebäude des Siegers (Vector3), nächste zuerst; roads: Mitten seiner Straßen; hide: weitere Knoten, die ruhen.
func setup(view, col: Color, target: Vector3, yaw: float, spots: Array, roads: Array, hide: Array) -> void:
	_view = view
	_col = col
	_target = target
	var y := deg_to_rad(yaw)
	_right = Vector3(cos(y), 0, -sin(y))
	_back = Vector3(-sin(y), 0, -cos(y))
	name = "VictoryStage"
	_save_light()
	for n in hide + [view._storm_node, view._sea_life.get_node_or_null("gulls") if is_instance_valid(view._sea_life) else null]:
		if is_instance_valid(n) and n.visible:
			n.visible = false
			_hidden.append(n)
	if view._sea_mat != null:
		_saved["gloss"] = view._sea_mat.get_shader_parameter("gloss_rough")
		view._sea_mat.set_shader_parameter("gloss_rough", 0.75)  # tiefe Sonne: keine grelle Spiegelung
	var lamps := 0
	for p: Vector3 in spots:
		if lamps < MAX_LAMPS:
			_lamp(p + Vector3(0.05, 0.3, 0.3), 1.2)
			lamps += 1
		if variant == "fest":
			_halo(p + Vector3(0, 0.25, 0.1), 2.0, 0.42)
	if variant == "fest":
		for p: Vector3 in roads:
			_halo(p + Vector3(0, 0.14, 0), 1.0, 0.3)
		for i in mini(spots.size(), MAX_MASTS):
			_mast(spots[i] + Vector3(-0.3, 0, -0.1), 1.15, 0.6, yaw, 1.0 + 0.18 * i)
	else:
		var a: Vector3 = target - _right * 0.62
		var b: Vector3 = target + _right * 0.62
		_mast(a, 1.0, 0.5, yaw + 180.0, 0.9, true)
		_mast(b, 1.0, 0.5, yaw, 1.0)
		_garland(a + Vector3(0, 0.66, 0), b + Vector3(0, 0.66, 0))
		_lanterns = lanterns(target + _back * 0.9, col)
		add_child(_lanterns)
	if reduced:
		_t = 99.0
		_apply(1.0)
		for m in _masts:
			m.node.position.y = m.base.y
		if _lanterns != null:
			_lanterns.emitting = false
			_lanterns.visible = false
	else:
		_apply(0.0)
		for m in _masts:
			m.node.position.y = m.base.y - m.h * 1.05


func _exit_tree() -> void:
	_restore_light()
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	if is_instance_valid(_view) and _view._sea_mat != null and _saved.has("gloss"):
		_view._sea_mat.set_shader_parameter("gloss_rough", _saved.gloss)


func _process(delta: float) -> void:
	if reduced:
		return
	_t += minf(delta, 1.0 / 30.0)
	_apply(smoothstep(0.0, DUSK, _t))
	for m in _masts:
		var k := clampf((_t - m.at) / 0.7, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		m.node.position.y = m.base.y - m.h * 1.05 * (1.0 - k)
	if _lanterns != null and not _lanterns.emitting and _t >= 1.0:
		_lanterns.emitting = true
	if variant == "fest":
		var at := _burst_time(_next_burst)
		if _next_burst < MAX_BURSTS and _t >= at - ROCKET:
			_launch(_next_burst)
			_next_burst += 1


func _burst_time(i: int) -> float:
	return BURSTS[i] if i < BURSTS.size() else BURSTS[-1] + BURST_EVERY * (i - BURSTS.size() + 1)


# --- Licht -----------------------------------------------------------------------------

func _env() -> Environment:
	var we = _view._static.get_node_or_null("Environment")
	return we.environment if we != null else null


func _save_light() -> void:
	var env := _env()
	var sun: DirectionalLight3D = _view._static.get_node_or_null("Sun")
	var fill: DirectionalLight3D = _view._static.get_node_or_null("Fill")
	if env == null or sun == null or fill == null:
		return
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	_saved["light"] = {
		"sun": [sun.light_color, sun.light_energy, sun.light_specular, sun.rotation_degrees],
		"fill": [fill.light_color, fill.light_energy, fill.rotation_degrees],
		"env": [env.ambient_light_color, env.ambient_light_energy, env.ambient_light_sky_contribution, env.tonemap_exposure,
			env.glow_intensity, env.fog_light_color, env.fog_density],
		"sky": [sky.sky_top_color, sky.sky_horizon_color, sky.sky_curve, sky.ground_horizon_color, sky.ground_bottom_color],
	}


func _restore_light() -> void:
	if not _saved.has("light") or not is_instance_valid(_view):
		return
	var env := _env()
	var sun: DirectionalLight3D = _view._static.get_node_or_null("Sun")
	var fill: DirectionalLight3D = _view._static.get_node_or_null("Fill")
	if env == null or sun == null or fill == null:
		return
	var l: Dictionary = _saved.light
	sun.light_color = l.sun[0]
	sun.light_energy = l.sun[1]
	sun.light_specular = l.sun[2]
	sun.rotation_degrees = l.sun[3]
	fill.light_color = l.fill[0]
	fill.light_energy = l.fill[1]
	fill.rotation_degrees = l.fill[2]
	env.ambient_light_color = l.env[0]
	env.ambient_light_energy = l.env[1]
	env.ambient_light_sky_contribution = l.env[2]
	env.tonemap_exposure = l.env[3]
	env.glow_intensity = l.env[4]
	env.fog_light_color = l.env[5]
	env.fog_density = l.env[6]
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = l.sky[0]
	sky.sky_horizon_color = l.sky[1]
	sky.sky_curve = l.sky[2]
	sky.ground_horizon_color = l.sky[3]
	sky.ground_bottom_color = l.sky[4]


## Abendlicht: k 0 = Licht der Partie, 1 = Abend („laternen“) bzw. blaue Stunde („fest“).
func _apply(k: float) -> void:
	if not _saved.has("light"):
		return
	var l: Dictionary = _saved.light
	var env := _env()
	var sun: DirectionalLight3D = _view._static.get_node("Sun")
	var fill: DirectionalLight3D = _view._static.get_node("Fill")
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	var night := k if variant == "fest" else 0.0
	sun.light_color = (l.sun[0] as Color).lerp(Color("#ff8f4a"), k)
	sun.light_energy = lerpf(l.sun[1], 1.35, k) * lerpf(1.0, 0.6, night)
	sun.light_specular = lerpf(l.sun[2], 0.2, k)
	var yaw := -150.0 if variant == "fest" else -120.0
	sun.rotation_degrees = (l.sun[3] as Vector3).lerp(Vector3(-12, yaw, 0), k)
	fill.light_color = (l.fill[0] as Color).lerp(Color("#c98f9c"), k)
	fill.light_energy = lerpf(l.fill[1], 0.4, k)
	fill.rotation_degrees = (l.fill[2] as Vector3).lerp(Vector3(-35, 20, 0), k)
	env.ambient_light_color = (l.env[0] as Color).lerp(Color("#8d86b4"), k).lerp(Color("#6f7cb8"), night)
	env.ambient_light_energy = lerpf(l.env[1], 0.34, k) * lerpf(1.0, 1.25, night)
	env.ambient_light_sky_contribution = lerpf(l.env[2], 0.35, k)
	env.tonemap_exposure = lerpf(l.env[3], 0.9, k)
	env.glow_intensity = lerpf(l.env[4], 1.0, k)
	env.fog_light_color = (l.env[5] as Color).lerp(Color("#d98a68"), k).lerp(Color("#7d6a8c"), night)
	env.fog_density = lerpf(l.env[6], 0.004, k)
	sky.sky_top_color = (l.sky[0] as Color).lerp(Color("#39436f"), k).lerp(Color("#1d2548"), night)
	sky.sky_horizon_color = (l.sky[1] as Color).lerp(Color("#f39a62"), k).lerp(Color("#c87866"), night)
	sky.sky_curve = lerpf(lerpf(l.sky[2], 0.11, k), 0.055, night)
	sky.ground_horizon_color = (l.sky[3] as Color).lerp(Color("#d98a68"), k).lerp(Color("#8a6478"), night)
	sky.ground_bottom_color = (l.sky[4] as Color).lerp(Color("#33476a"), k)
	for c in get_children():
		if c is OmniLight3D:
			c.light_energy = float(c.get_meta("energy")) * smoothstep(0.3, 1.0, k)
		elif c.has_meta("halo"):
			(c as MeshInstance3D).material_override.albedo_color.a = float(c.get_meta("halo")) * smoothstep(0.4, 1.0, k)


# --- Teile -----------------------------------------------------------------------------

func _lamp(at: Vector3, energy: float) -> void:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = Color("#ff9440")
	o.light_energy = 0.0
	o.omni_range = 1.0
	o.light_specular = 0.1
	o.set_meta("energy", energy)
	add_child(o)


static var _halo_tex: GradientTexture2D
static var _spark_tex: GradientTexture2D


static func _spark_texture() -> GradientTexture2D:
	if _spark_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.3, Color(1, 1, 1, 0.9))
		_spark_tex = GradientTexture2D.new()
		_spark_tex.gradient = g
		_spark_tex.width = 32
		_spark_tex.height = 32
		_spark_tex.fill = GradientTexture2D.FILL_RADIAL
		_spark_tex.fill_from = Vector2(0.5, 0.5)
		_spark_tex.fill_to = Vector2(1.0, 0.5)
	return _spark_tex


## Weicher warmer Schein, immer zur Kamera gedreht.
func _halo(at: Vector3, size: float, alpha: float) -> void:
	if _halo_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.35))
		_halo_tex = GradientTexture2D.new()
		_halo_tex.gradient = g
		_halo_tex.width = 128
		_halo_tex.height = 128
		_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_halo_tex.fill_from = Vector2(0.5, 0.5)
		_halo_tex.fill_to = Vector2(1.0, 0.5)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(Color("#ffb04a"), 0.0)
	m.albedo_texture = _halo_tex
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("halo", alpha)
	add_child(mi)


## Mast mit langem Wimpel in Volksfarbe; fährt ab Sekunde at aus dem Boden.
func _mast(at: Vector3, h: float, length: float, yaw_deg: float, at_time: float, flip := false) -> void:
	var b := Bauten.Bau.new()
	b.cyl(0.016, 0.011, h, 6, Color("#8f6a48"))
	b.cyl(0.022, 0.0, 0.05, 6, Color("#cfae62"), Vector3(0, h, 0))
	var top := h * 0.97
	var seg := 7
	for i in seg:
		var x0 := length * i / seg
		var x1 := length * (i + 1) / seg
		var z0 := 0.045 * sin(i * 1.1) * (0.3 + 0.7 * x0 / length)
		var z1 := 0.045 * sin((i + 1) * 1.1) * (0.3 + 0.7 * x1 / length)
		var w0 := lerpf(0.11, 0.025, x0 / length)
		var w1 := lerpf(0.11, 0.025, x1 / length)
		var c := _col.lightened(0.28) if i % 2 == 0 else _col.lightened(0.18)
		for side: float in [-1.0, 1.0]:
			b.face([Vector3(x0, top - 0.11 - w0, z0), Vector3(x1, top - 0.11 - w1, z1), Vector3(x1, top - 0.11 + w1, z1), Vector3(x0, top - 0.11 + w0, z0)],
				c, Vector3((x0 + x1) * 0.5, top - 0.11, (z0 + z1) * 0.5 - side))
	var mi := b.node()
	mi.position = at
	mi.rotation.y = deg_to_rad(yaw_deg) + (PI if flip else 0.0)
	add_child(mi)
	_masts.append({"node": mi, "base": at, "h": h + 0.1, "at": at_time})


## Wimpelkette von p nach q, abwechselnd Volksfarbe und Pergament.
func _garland(p: Vector3, q: Vector3) -> void:
	var b := Bauten.Bau.new()
	var n := 12
	var last := p
	for i in range(1, n + 1):
		var f := float(i) / n
		var at := p.lerp(q, f) - Vector3(0, 0.13 * 4.0 * f * (1.0 - f), 0)
		b.beam(last, at, 0.006, Color("#5e432c"))
		var m := (last + at) * 0.5
		var d := (at - last) * 0.36
		for side: float in [-1.0, 1.0]:
			b.face([m - d, m + d, m - Vector3(0, 0.085, 0)], _col.lightened(0.08) if i % 2 == 0 else Color("#f1e4c6"), m - Vector3(0, 0.03, side))
		last = at
	var mi := b.node()
	add_child(mi)
	# Die Kette hängt an den Masten und fährt mit ihnen hoch.
	_masts.append({"node": mi, "base": Vector3.ZERO, "h": 1.1, "at": 0.95})


# --- Laternen und Feuerwerk ------------------------------------------------------------

static func _shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code
	return s


## Papierlaternen, die am Ziel aufsteigen und übers Meer treiben; jede vierte in Volksfarbe.
static func lanterns(at: Vector3, col: Color) -> CPUParticles3D:
	if _lamp_shader == null:
		_lamp_shader = _shader(LAMP_SHADER)
	var b := Bauten.Bau.new()
	b.cyl(0.05, 0.075, 0.1, 6, Color.WHITE)
	b.cyl(0.075, 0.04, 0.05, 6, Color.WHITE, Vector3(0, 0.1, 0))
	var mesh := b.st.commit()
	var m := ShaderMaterial.new()
	m.shader = _lamp_shader
	mesh.surface_set_material(0, m)
	var p := CPUParticles3D.new()
	p.name = &"Lanterns"
	p.mesh = mesh
	p.amount = 70
	p.lifetime = 9.0
	p.emitting = false
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.1, 0.1, 0.9)
	p.direction = Vector3(0, 1, -0.25)
	p.spread = 18.0
	p.gravity = Vector3(0, 0.02, -0.03)
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.38
	p.angle_max = 30.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.9
	p.local_coords = false
	var g := Gradient.new()
	var warm := Color("#ff9a3c")
	g.set_color(0, warm)
	g.set_color(1, warm)
	g.add_point(0.74, warm)
	g.add_point(0.76, col.lerp(Color("#ff9d5a"), 0.3))
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-6, -1, -8), Vector3(12, 8, 12))
	return p


## Eine Feuerwerksblüte: Funken nach allen Seiten, bremsen ab, sinken und verglimmen.
static func burst(r: float, col: Color) -> CPUParticles3D:
	# Weicher runder Funke, immer zur Kamera gedreht, in der Partikelfarbe (nicht addiert, sonst wird alles weiß).
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = _spark_texture()
	m.disable_fog = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = 120
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = r * 2.6
	p.initial_velocity_max = r * 3.0
	p.damping_min = r * 2.4
	p.damping_max = r * 2.8
	p.gravity = Vector3(0, -0.25 * r, 0)
	p.scale_amount_min = r * 1.5
	p.scale_amount_max = r * 2.0
	var fade := Gradient.new()
	fade.set_color(0, Color(col.lightened(0.6), 1.0))
	fade.set_color(1, Color(col, 0.0))
	fade.add_point(0.12, Color(col.lightened(0.15), 1.0))
	p.color_ramp = fade
	# Verglimmen über die Größe: Funken werden zum Ende kleiner (Alpha allein ließe dunkle Punkte stehen).
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -r * 2.0, Vector3.ONE * r * 4.0)
	return p


## Rakete und Blüte Nummer i: abwechselnd links und rechts über dem Meer hinter dem Ziel.
func _launch(i: int) -> void:
	var places := [[-1.75, 1.75, 0.95], [0.15, 2.2, 0.8], [-3.3, 2.35, 0.7], [-0.55, 1.15, 0.45], [1.6, 1.9, 0.75], [-2.4, 1.4, 0.6]]
	var f: Array = places[i % places.size()]
	var gold := Color("#ffb03a")
	var folk := _col.lerp(Color("#ff8fd8"), 0.45) if _col.get_luminance() < 0.1 else _col.lightened(0.15)
	var col: Color = [folk, gold, gold, Color("#ffe3b0")][i % 4]
	var at: Vector3 = _target + _right * float(f[0]) + _back * (3.0 + 0.3 * (i % 3)) + Vector3(0, float(f[1]), 0)
	# Rakete: ein heller Funke, der aufsteigt und oben erlischt.
	var rocket := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rm.albedo_color = Color("#ffd27a")
	rm.albedo_texture = _spark_texture()
	rm.disable_fog = true
	rocket.mesh = q
	rocket.material_override = rm
	rocket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rocket.position = at - Vector3(0, float(f[1]) * 0.9, 0)
	add_child(rocket)
	var tw := create_tween()
	tw.tween_property(rocket, "position", at, ROCKET).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var p := burst(f[2], col)
	p.position = at
	add_child(p)
	_bursts.append(p)
	tw.tween_callback(func():
		p.emitting = true
		Audio.play("vp", -9.0, randf_range(0.9, 1.15)))
	tw.tween_callback(rocket.queue_free)
	p.finished.connect(p.queue_free)


## Für warmup.gd: Shader der Feier einmal vorzeichnen, damit die erste Blüte nicht ruckelt.
static func warm(parent: Node3D, at: Vector3) -> void:
	for p: CPUParticles3D in [burst(0.3, Color.WHITE), lanterns(Vector3.ZERO, Color.WHITE)]:
		p.amount = 2
		p.position = at
		parent.add_child(p)
		# Erst im Baum einschalten: emitting liest die globale Lage (sonst Fehler „!is_inside_tree()“,
		# z. B. wenn die Partie geladen wird, bevor das Brett im Baum hängt).
		if p.is_inside_tree():
			p.emitting = true
		else:
			p.ready.connect(p.set_emitting.bind(true), CONNECT_ONE_SHOT)
