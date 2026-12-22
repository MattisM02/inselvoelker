extends RefCounted
## Sucht für den Siegmoment Ziel, Blickrichtung und Fahnenseite mit freier Sicht.
## Sichtstrahlen von der Kamera zum Ziel gegen die Hüllen aller Requisiten und Figuren; einmal beim Start der Feier.

const YAWS: Array = [0, -10, 10, -20, 20, -30, 30, -45, 45, -60, 60]
## Hüllen sind größer als das, was sie umschließen (Baumkronen, Grate): nur ihr Kern verdeckt.
const CORE := 0.72

var boxes: Array = []


func collect(root: Node3D) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		if n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
			var mm: MultiMesh = n.multimesh
			var bb := mm.mesh.get_aabb()
			for i in mm.instance_count:
				_add(n.global_transform * mm.get_instance_transform(i) * bb)
		elif n is MeshInstance3D and n.mesh != null:
			_add(n.global_transform * n.mesh.get_aabb())


func _add(b: AABB) -> void:
	if b.end.y < 0.4 or b.size.y < 0.12 or maxf(b.size.x, b.size.z) > 1.5:
		return
	var cut := b.size * (1.0 - CORE) * 0.5
	boxes.append(AABB(b.position + Vector3(cut.x, 0, cut.z), Vector3(b.size.x * CORE, b.size.y * 0.9, b.size.z * CORE)))


## Anteil freier Strahlen von eye auf ein Ziel bei at mit halber Breite w und Höhe h.
func free_share(eye: Vector3, at: Vector3, w: float, h: float) -> float:
	var flat := Vector3(at.x - eye.x, 0, at.z - eye.z).normalized()
	var right := Vector3(-flat.z, 0, flat.x)
	var near: Array = []
	for b: AABB in boxes:
		var c := b.get_center()
		if Vector2(c.x - at.x, c.z - at.z).length() > w + 0.05 and b.grow(w).intersects_segment(eye, at + Vector3(0, h * 0.5, 0)):
			near.append(b)
	var ok := 0
	for i in 5:
		for j in 4:
			var p := at + right * w * (i - 2) * 0.5 + Vector3(0, h * (0.15 + 0.27 * j), 0)
			if not near.any(func(b: AABB): return b.intersects_segment(eye, p) != null):
				ok += 1
	return ok / 20.0
