extends Node3D
## Aufbau-Inhalt, Biome: Belebung in der Luft.
##   fx_voegel.tscn   – ein kleiner Zug Vögel kreist hoch über der Stelle.
##   fx_insekten.tscn – Schmetterlinge gaukeln dicht über dem Boden.
## Ursprung am Boden in die Mitte der Stelle hängen. Ein MultiMesh, Flügelschlag im Shader.

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const FLUEGEL := preload("res://scripts/aufbau/inhalt/biome/fx/fx_fluegel.gdshader")

const FALTER: Array = [Color("#f1ead6"), Color("#e3c56a"), Color("#e0a878"), Color("#c9d0cf")]
const GEFIEDER: Array = [Color("#4a4038"), Color("#5a5048"), Color("#3f3832")]

## true: Vögel, false: Schmetterlinge.
@export var voegel := true
@export var anzahl := 5
## Kreisradius der Vögel bzw. Revier der Schmetterlinge.
@export var radius := 7.0
## Flughöhe der Vögel (Schmetterlinge bleiben bei 0,4 bis 1,6).
@export var hoehe := 9.0
@export var tempo := 1.0

var schwarm: MultiMeshInstance3D
var _t := 0.0


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _vogel() if voegel else _falter()
	mm.instance_count = maxi(1, anzahl)
	for i in mm.instance_count:
		mm.set_instance_custom_data(i, Color(M.rausch(Vector3(i, 1, 0), 3), M.rausch(Vector3(i, 2, 0), 4), 0, 0))
		mm.set_instance_color(i, GEFIEDER[i % GEFIEDER.size()] if voegel else FALTER[i % FALTER.size()])
	schwarm = MultiMeshInstance3D.new()
	schwarm.name = &"Schwarm"
	schwarm.multimesh = mm
	schwarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Die Tiere fliegen weit um den Ursprung: großzügige Hülle, damit nichts weggeschnitten wird.
	var r := radius + 6.0
	schwarm.custom_aabb = AABB(Vector3(-r, -1, -r), Vector3(r * 2.0, hoehe + 8.0, r * 2.0))
	add_child(schwarm)
	_t = M.rausch(global_position if is_inside_tree() else Vector3.ZERO, 9) * 40.0
	_setze()


func _process(delta: float) -> void:
	_t += delta * tempo
	_setze()


func _lage(i: int, t: float) -> Vector3:
	if voegel:
		var w := t * 2.6 / maxf(1.0, radius)
		var mitte := Vector3(cos(w), 0, sin(w)) * radius
		var vor := Vector3(-sin(w), 0, cos(w))
		var quer := Vector3(cos(w), 0, sin(w))
		# Keil: der erste vorn, die anderen abwechselnd links und rechts dahinter.
		var rang := (i + 1) / 2
		var seite := 1.0 if i % 2 == 1 else -1.0
		return mitte - vor * rang * 1.1 + quer * seite * rang * 0.95 + Vector3(0, hoehe + sin(t * 0.7 + i * 1.3) * 0.5, 0)
	var a := 0.31 + 0.23 * M.rausch(Vector3(i, 5, 0), 1)
	var b := 0.27 + 0.19 * M.rausch(Vector3(i, 6, 0), 2)
	var ph := i * 2.4
	var weit := radius * (0.35 + 0.65 * M.rausch(Vector3(i, 7, 0), 3))
	return Vector3(sin(t * a + ph) * weit, 0.95 + sin(t * 1.9 + ph) * 0.35 + sin(t * 5.3 + ph * 2.0) * 0.12, cos(t * b + ph * 1.7) * weit)


func _setze() -> void:
	var mm := schwarm.multimesh
	for i in mm.instance_count:
		var p := _lage(i, _t)
		var vor := _lage(i, _t + 0.05) - p
		vor.y *= 0.4
		if vor.length() < 0.0001:
			vor = Vector3.FORWARD
		vor = vor.normalized()
		var quer := Vector3.UP.cross(vor).normalized()
		var hoch := vor.cross(quer).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(quer, hoch, vor), p))


func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLUEGEL
	mat.set_shader_parameter("tempo", 7.5 if voegel else 15.0)
	mat.set_shader_parameter("hub", 0.5 if voegel else 0.95)
	return mat


func _flaeche(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_smooth_group(-1)
	st.set_color(Color.WHITE)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Vogel: Blick nach +Z, Spannweite 1,2.
func _vogel() -> ArrayMesh:
	var st := M.begin()
	M.add(st, M.ball(0.1, 4, 2), M.at(0, 0, 0, Vector3.ZERO, Vector3(0.75, 0.7, 2.8)), Color.WHITE, 0.0, 0.0, 0.0)
	for s in [-1.0, 1.0]:
		_flaeche(st, Vector3(0, 0.02, 0.16), Vector3(0, 0.02, -0.12), Vector3(s * 0.34, 0.02, 0.0))
		_flaeche(st, Vector3(s * 0.34, 0.02, 0.0), Vector3(0, 0.02, -0.12), Vector3(s * 0.6, 0.02, -0.14))
	_flaeche(st, Vector3(0, 0, -0.2), Vector3(0.09, 0, -0.42), Vector3(-0.09, 0, -0.42))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _material())
	return mesh


## Schmetterling: Blick nach +Z, Spannweite 0,45.
func _falter() -> ArrayMesh:
	var st := M.begin()
	for s in [-1.0, 1.0]:
		_flaeche(st, Vector3(0, 0, 0.02), Vector3(s * 0.22, 0, 0.16), Vector3(s * 0.2, 0, 0.0))
		_flaeche(st, Vector3(0, 0, 0.02), Vector3(s * 0.2, 0, 0.0), Vector3(s * 0.15, 0, -0.14))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _material())
	return mesh
