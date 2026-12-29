extends Node3D
## Vorwärmen beim Start einer Archipel-Partie (zählt als Ladezeit), wie scripts/view/warmup.gd im klassischen Spiel:
## Was erst einige Züge später zum ersten Mal erscheint, wird einmal winzig unter der Heimatinsel gezeichnet. Sonst
## übersetzt die Grafikkarte die Shader mitten im Spiel; im Browser stand das Bild beim ersten Schiff über zwei
## Sekunden. Danach entfernt sich der Knoten selbst.

const ShipModels = preload("res://scripts/archipel/a_ship_models.gd")
const Merchant = preload("res://scripts/archipel/a_merchant.gd")
const Shipping = preload("res://scripts/archipel/a_shipping.gd")
const Res = preload("res://scripts/core/res.gd")

const FRAMES := 3
const DEPTH := 0.6
const SIZE := 0.05
## Damit die Stücke gezeichnet werden, auch wenn die Kamera gerade woanders hinschaut.
const CULL_MARGIN := 1000.0

var _frames := 0


## view: das Brett (Schilder und Zahlen aus seinen Bausteinen); at: Mitte der Heimatinsel; color: Volksfarbe für das Schiff (auf den Shader hat sie keinen Einfluss).
func _init(view, at: Vector3, color: Color) -> void:
	name = "Warmup"
	position = at + Vector3.DOWN * DEPTH
	scale = Vector3.ONE * SIZE
	var wake := MeshInstance3D.new()
	wake.mesh = QuadMesh.new()
	wake.material_override = ShaderMaterial.new()
	wake.material_override.shader = Shipping.WAKE
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Schilder stehen vor allem anderen, auch vor der Insel darüber: hier durchsichtig, der Shader bleibt derselbe.
	var signs := Node3D.new()
	view.fill_sign(signs, 2, 0)
	var price := Merchant.sign_label()
	price.text = "1"
	signs.add_child(price)
	for l in signs.get_children():
		l.modulate.a = 0.0
		if l is Label3D:
			l.outline_modulate.a = 0.0
	var chip: Node3D = view.chip_node(6, Res.TERRAIN_RES.keys()[0])
	for n: Node3D in [ShipModels.ship(color), Merchant.ship(), Merchant.stall(), wake, signs, chip]:
		add_child(n)
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		n.extra_cull_margin = CULL_MARGIN


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > FRAMES:
		queue_free()
