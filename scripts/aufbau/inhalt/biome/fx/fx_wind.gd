extends Node3D
## Aufbau-Inhalt, Biome: Wind (fx_wind.tscn). Einmal in die Welt hängen.
## Lässt den Wind in ruhigen Böen an- und abschwellen (Bäume, Korn, Gras, Heidekraut im gemeinsamen
## Material) und schickt ein paar helle Flugsamen mit dem Wind über die Stelle.

const Fx = preload("res://scripts/aufbau/inhalt/biome/fx/fx_basis.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")

## Grundstärke (1 = leichter Wind) und wie stark die Böen darüber hinausgehen.
@export var staerke := 0.85
@export var boeen := 0.45
@export var richtung := Vector2(0.94, 0.34)
## Flugsamen: Anzahl (0 = keine) und Größe der Stelle.
@export var samen := 10
@export var radius := 14.0

var teilchen: CPUParticles3D
var _t := 0.0


func _ready() -> void:
	M.setze_wind(staerke, richtung)
	if samen <= 0:
		return
	var dir := M.wind_richtung()
	teilchen = CPUParticles3D.new()
	teilchen.name = &"Samen"
	teilchen.mesh = Fx.wolke()
	teilchen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teilchen.amount = samen
	teilchen.lifetime = 7.0
	teilchen.preprocess = 7.0
	teilchen.randomness = 0.7
	teilchen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	teilchen.emission_box_extents = Vector3(radius, 1.2, radius)
	teilchen.position = Vector3(0, 2.2, 0) - dir * radius * 0.4
	teilchen.direction = dir
	teilchen.spread = 12.0
	teilchen.initial_velocity_min = 1.3
	teilchen.initial_velocity_max = 2.2
	teilchen.gravity = Vector3(0, -0.05, 0)
	teilchen.scale_amount_min = 0.05
	teilchen.scale_amount_max = 0.09
	var verlauf := Gradient.new()
	verlauf.set_color(0, Color(0.97, 0.94, 0.86, 0.0))
	verlauf.add_point(0.15, Color(0.97, 0.94, 0.86, 0.85))
	verlauf.set_color(2, Color(0.97, 0.94, 0.86, 0.0))
	teilchen.color_ramp = verlauf
	add_child(teilchen)


func _process(delta: float) -> void:
	_t += delta
	# Zwei langsame Wellen übereinander: Böen ohne Takt.
	var boe := maxf(0.0, sin(_t * 0.37) * 0.6 + sin(_t * 0.13 + 1.7) * 0.4)
	M.setze_wind(staerke + boeen * boe, richtung)
