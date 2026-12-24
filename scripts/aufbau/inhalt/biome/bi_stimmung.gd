extends Node3D
## Aufbau-Inhalt, Biome: Tageslicht-Stimmung – später Nachmittag, warm und gedämpft.
## Werte wie in docs/stil.md (Sonne #ffd3a3, 30° hoch, weiche braune Schatten, kühles Fülllicht,
## Sättigung 0,82, Kontrast 1,06, Belichtung 0,97, ein Hauch warmer Dunst).
## In die Szene hängen; bringt Himmel, Umgebung, Sonne und Fülllicht mit.

var umgebung: WorldEnvironment
var sonne: DirectionalLight3D
var fuell: DirectionalLight3D


func _init() -> void:
	var env := Environment.new()
	var himmel_mat := ProceduralSkyMaterial.new()
	himmel_mat.sky_top_color = Color("#8db3cf")
	himmel_mat.sky_horizon_color = Color("#f2e0c6")
	himmel_mat.ground_horizon_color = Color("#e3d6b8")
	himmel_mat.ground_bottom_color = Color("#6f8356")
	himmel_mat.sun_angle_max = 8.0
	var himmel := Sky.new()
	himmel.sky_material = himmel_mat
	env.background_mode = Environment.BG_SKY
	env.sky = himmel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_color = Color("#f6e4cc")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color("#efdcc4")
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.12
	umgebung = WorldEnvironment.new()
	umgebung.name = &"Umgebung"
	umgebung.environment = env
	add_child(umgebung)

	sonne = DirectionalLight3D.new()
	sonne.name = &"Sonne"
	sonne.rotation_degrees = Vector3(-30.0, -42.0, 0.0)
	sonne.light_color = Color("#ffd3a3")
	sonne.light_energy = 2.15
	sonne.shadow_enabled = true
	sonne.shadow_blur = 2.5
	sonne.light_angular_distance = 2.0
	sonne.shadow_opacity = 0.85
	sonne.directional_shadow_max_distance = 130.0
	sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sonne)

	fuell = DirectionalLight3D.new()
	fuell.name = &"Fuelllicht"
	fuell.rotation_degrees = Vector3(-40.0, 140.0, 0.0)
	fuell.light_color = Color("#bccbdb")
	fuell.light_energy = 0.25
	fuell.shadow_enabled = false
	add_child(fuell)


func _ready() -> void:
	# Der Kompatibilitäts-Renderer (Web) zeichnet keine weichen Sonnenschatten in dieser Güte.
	sonne.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
