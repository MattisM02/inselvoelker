extends SceneTree
## Zählt Dreiecke des Kulissenwalds: volles Baum-Mesh gegen die Fernform (je Tanne und für 2200 Stück).

const BiProps = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")


func _init() -> void:
	var voll := _dreiecke(BiProps.mesh("tree", BiProps.VOLL, 0))
	var fern := _dreiecke(BiProps.fern("tree", 0))
	print("Tanne voll: %d, fern: %d, Kulisse 2200: %d -> %d (spart %d)" % [voll, fern, voll * 2200, fern * 2200, (voll - fern) * 2200])
	quit()


func _dreiecke(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n
