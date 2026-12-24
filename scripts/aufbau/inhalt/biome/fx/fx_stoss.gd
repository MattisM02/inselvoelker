extends Node3D
## Aufbau-Inhalt, Biome: ein Stoß Teilchen beim Abbau – Staubwolke (fx_staub.tscn) oder fliegende
## Brocken (fx_splitter.tscn). An eine Stelle hängen; spielt einmal und räumt sich selbst weg.

const Fx = preload("res://scripts/aufbau/inhalt/biome/fx/fx_basis.gd")

## false: weiche Staubwolken, true: kantige Brocken, die zu Boden fallen.
@export var brocken := false
@export var farbe := Color("#d9c7a3")
@export var menge := 12
@export var groesse := 1.0
## Nach dem Stoß von selbst entfernen.
@export var einmalig := true
@export var autostart := true

var teilchen: CPUParticles3D


func _ready() -> void:
	teilchen = CPUParticles3D.new()
	teilchen.name = &"Teilchen"
	teilchen.emitting = false
	teilchen.one_shot = true
	teilchen.explosiveness = 0.92
	teilchen.amount = maxi(1, menge)
	teilchen.mesh = Fx.brocken() if brocken else Fx.wolke()
	teilchen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teilchen.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	teilchen.emission_sphere_radius = 0.35 * groesse
	teilchen.direction = Vector3.UP
	var kurve := Curve.new()
	var verlauf := Gradient.new()
	if brocken:
		teilchen.lifetime = 0.95
		teilchen.spread = 55.0
		teilchen.initial_velocity_min = 2.2
		teilchen.initial_velocity_max = 4.6
		teilchen.gravity = Vector3(0, -9.8, 0)
		teilchen.scale_amount_min = 0.09 * groesse
		teilchen.scale_amount_max = 0.22 * groesse
		kurve.add_point(Vector2(0.0, 1.0))
		kurve.add_point(Vector2(0.75, 1.0))
		kurve.add_point(Vector2(1.0, 0.0))
		verlauf.set_color(0, farbe)
		verlauf.set_color(1, farbe.darkened(0.12))
	else:
		teilchen.lifetime = 1.25
		teilchen.spread = 80.0
		teilchen.initial_velocity_min = 0.9
		teilchen.initial_velocity_max = 2.3
		teilchen.gravity = Vector3(0, 0.35, 0)
		teilchen.damping_min = 1.6
		teilchen.damping_max = 2.6
		teilchen.scale_amount_min = 0.28 * groesse
		teilchen.scale_amount_max = 0.62 * groesse
		kurve.add_point(Vector2(0.0, 0.35))
		kurve.add_point(Vector2(0.3, 1.0))
		kurve.add_point(Vector2(1.0, 1.25))
		verlauf.set_color(0, Color(farbe.r, farbe.g, farbe.b, 0.75))
		verlauf.set_color(1, Color(farbe.r, farbe.g, farbe.b, 0.0))
	teilchen.scale_amount_curve = kurve
	teilchen.color_ramp = verlauf
	add_child(teilchen)
	if autostart:
		starte()


func starte() -> void:
	teilchen.restart()
	teilchen.emitting = true
	if einmalig:
		get_tree().create_timer(teilchen.lifetime + 0.4).timeout.connect(queue_free)
