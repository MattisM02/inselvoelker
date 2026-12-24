extends Node3D
## Aufbau-Inhalt, Biome: Rauch aus einem Schornstein. An die Mündung hängen (fx_rauch.tscn).
## Facettierte warme Wölkchen steigen, werden größer, ziehen mit dem Wind und lösen sich auf.

const Fx = preload("res://scripts/aufbau/inhalt/biome/fx/fx_basis.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

@export var farbe := Color("#d6cbbb")
## 1 = gemütlicher Herdrauch, 2 = Brennofen unter Feuer.
@export var staerke := 1.0
@export var an := true: set = setze_an

var teilchen: CPUParticles3D


func _ready() -> void:
	teilchen = CPUParticles3D.new()
	teilchen.name = &"Teilchen"
	teilchen.mesh = Fx.wolke()
	teilchen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teilchen.amount = int(14 * staerke)
	teilchen.lifetime = 4.4
	teilchen.preprocess = 4.4
	teilchen.randomness = 0.4
	teilchen.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	teilchen.emission_sphere_radius = 0.08
	teilchen.direction = Vector3.UP
	teilchen.spread = 10.0
	teilchen.initial_velocity_min = 0.75
	teilchen.initial_velocity_max = 1.1
	teilchen.gravity = M.wind_richtung() * 0.32 + Vector3(0, 0.12, 0)
	teilchen.scale_amount_min = 0.5 * sqrt(staerke)
	teilchen.scale_amount_max = 0.8 * sqrt(staerke)
	var kurve := Curve.new()
	kurve.add_point(Vector2(0.0, 0.3))
	kurve.add_point(Vector2(0.4, 0.85))
	kurve.add_point(Vector2(1.0, 1.5))
	teilchen.scale_amount_curve = kurve
	var verlauf := Gradient.new()
	verlauf.set_color(0, Color(farbe.r, farbe.g, farbe.b, 0.0))
	verlauf.add_point(0.12, Color(farbe.r, farbe.g, farbe.b, 0.72))
	verlauf.set_color(2, Color(farbe.r, farbe.g, farbe.b, 0.0))
	teilchen.color_ramp = verlauf
	teilchen.emitting = an
	add_child(teilchen)


func setze_an(wert: bool) -> void:
	an = wert
	if teilchen != null:
		teilchen.emitting = wert
