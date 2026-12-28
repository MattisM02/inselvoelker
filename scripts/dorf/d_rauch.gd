extends MultiMeshInstance3D
## Aufbau („Dorf“): Rauch aus allen Kaminen in einem einzigen Zeichenaufruf. Die Welt nennt nur die Kaminköpfe
## (setze), wenn sich an ihnen etwas ändert; die Bewegung rechnet der Shader (look_rauch.gdshader). Nur Ansicht.

const SHADER := preload("res://scripts/dorf/look_rauch.gdshader")

## Richtwerte zum Nachjustieren; Namen wie im Shader. Farbe und Deckkraft, Dauer (s), Steighöhe (m), Größen,
## Verwehen je Windstärke (m).
const WERTE := {
	"farbe": Color("#e6dfd2"),
	"deckkraft": 0.6,
	"dauer": 5.0,
	"hoehe": 3.4,
	"gross_start": 0.32,
	"gross_ende": 1.35,
	"verwehen": 1.1,
	"pendeln": 0.16,
	"rand": 0.75,
}
## Ballen je Kamin.
const BALLEN := 8
## Halbmesser eines Ballens bei Größe 1 (m), seine Größe schwankt um ±STREUUNG.
const RADIUS := 0.36
const STREUUNG := 0.22
## Luft um die Kamine, die der Rauch höchstens erreicht (Sichtprüfung der Kamera; Sturm = Windstärke 4).
const RAUM := 6.5
## Nach dem Wasser der Teiche (0), vor dem Nebel (5).
const VORRANG := 1

var material: ShaderMaterial
## Kaminköpfe, aus denen es gerade raucht (Weltlage).
var kamine := PackedVector3Array()


func _init() -> void:
	name = "Rauch"  # i18n: aus
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = ball
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = VORRANG
	for k in WERTE:
		material.set_shader_parameter(k, WERTE[k])
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Alle Kaminköpfe (Weltlage). Leer = kein Rauch.
func setze(koepfe: PackedVector3Array) -> void:
	kamine = koepfe
	multimesh.instance_count = kamine.size() * BALLEN
	visible = not kamine.is_empty()
	if kamine.is_empty():
		return
	var raum := AABB(kamine[0], Vector3.ZERO)
	for i in kamine.size():
		var at := kamine[i]
		raum = raum.expand(at)
		# Zufall nur aus dem Ort: Der Rauch springt nicht, wenn anderswo ein Kamin dazukommt.
		var ort := _zufall(at.x * 12.9898 + at.z * 78.233)
		for k in BALLEN:
			var y := _zufall(ort * 91.7 + k * 3.1)
			var z := _zufall(ort * 47.3 + k * 7.7)
			multimesh.set_instance_transform(i * BALLEN + k, Transform3D(Basis.IDENTITY, at))
			multimesh.set_instance_custom_data(i * BALLEN + k, Color(fposmod(ort + (k + y * 0.35) / BALLEN, 1.0), y, z,
				1.0 + STREUUNG * (z * 2.0 - 1.0)))
	custom_aabb = raum.grow(RAUM)


static func _zufall(v: float) -> float:
	return fposmod(sin(v) * 43758.5453, 1.0)
