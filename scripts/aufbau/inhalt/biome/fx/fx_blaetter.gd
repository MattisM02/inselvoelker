extends Node3D
## Aufbau-Inhalt, Biome: fallende Blätter (fx_blaetter.tscn).
## Dauerhaft: über eine Baumgruppe hängen (Ursprung am Boden), Blätter trudeln aus Kronenhöhe herab.
## Einmalig (einmalig = true): ein Schwall Blätter, etwa wenn ein Baum aufschlägt; räumt sich selbst weg.

const Fx = preload("res://scripts/aufbau/inhalt/biome/fx/fx_basis.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

@export var radius := 6.0
@export var hoehe := 5.0
@export var menge := 14
@export var einmalig := false
## Blattfarben: von bis (jedes Blatt nimmt einen Ton dazwischen).
@export var farbe_a := Color("#8caa62")
@export var farbe_b := Color("#c9a65e")

var teilchen: CPUParticles3D


func _ready() -> void:
	teilchen = CPUParticles3D.new()
	teilchen.name = &"Teilchen"
	teilchen.mesh = Fx.blatt()
	teilchen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teilchen.amount = maxi(1, menge)
	var fall := 0.95
	teilchen.gravity = M.wind_richtung() * 0.45 + Vector3(0, -fall * 0.6, 0)
	teilchen.damping_min = 0.5
	teilchen.damping_max = 0.9
	teilchen.direction = Vector3.DOWN
	teilchen.initial_velocity_min = 0.3
	teilchen.initial_velocity_max = 0.7
	teilchen.scale_amount_min = 0.2
	teilchen.scale_amount_max = 0.32
	teilchen.particle_flag_rotate_y = true
	teilchen.angle_min = 0.0
	teilchen.angle_max = 360.0
	teilchen.angular_velocity_min = -220.0
	teilchen.angular_velocity_max = 220.0
	var ton := Gradient.new()
	ton.set_color(0, farbe_a)
	ton.set_color(1, farbe_b)
	teilchen.color_initial_ramp = ton
	var kurve := Curve.new()
	kurve.add_point(Vector2(0.0, 0.0))
	kurve.add_point(Vector2(0.08, 1.0))
	kurve.add_point(Vector2(0.9, 1.0))
	kurve.add_point(Vector2(1.0, 0.0))
	teilchen.scale_amount_curve = kurve
	if einmalig:
		teilchen.one_shot = true
		teilchen.explosiveness = 0.9
		teilchen.lifetime = 2.2
		teilchen.spread = 180.0
		teilchen.initial_velocity_min = 1.0
		teilchen.initial_velocity_max = 2.6
		teilchen.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		teilchen.emission_sphere_radius = radius
		teilchen.position.y = hoehe
		teilchen.emitting = true
		add_child(teilchen)
		get_tree().create_timer(teilchen.lifetime + 0.4).timeout.connect(queue_free)
		return
	teilchen.lifetime = maxf(2.0, hoehe / 0.85)
	teilchen.preprocess = teilchen.lifetime
	teilchen.randomness = 0.6
	teilchen.spread = 35.0
	teilchen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	teilchen.emission_box_extents = Vector3(radius, 0.5, radius)
	teilchen.position.y = hoehe
	add_child(teilchen)
