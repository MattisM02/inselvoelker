extends SceneTree
## Misst die Flächenzahl jedes Biom-Props (Budget 1.500 je Mesh) und die Bauzeit aller Meshes.
## godot --headless --audio-driver Dummy --path . -s res://tools/aufbau_props_mass.gd

const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")


func _init() -> void:
	var t0 := Time.get_ticks_usec()
	var summe := 0
	var groesstes := 0
	for art in P.arten():
		var stufen: int = P.STUFEN if P.ist_rohstoff(art) else 1
		var zeile := "%s:" % art
		for v in P.varianten(art):
			var teile: Array = []
			for s in stufen:
				var n: int = M.flaechen(P.mesh(art, s, v))
				summe += n
				groesstes = maxi(groesstes, n)
				teile.append(str(n))
			zeile += " " + "/".join(teile)
		print(zeile)
	var fern := "fern:"
	for v in P.varianten("tree"):
		fern += " %d" % M.flaechen(P.fern("tree", v))
	print(fern)
	print("summe=%d groesstes=%d bauzeit=%.0f ms" % [summe, groesstes, (Time.get_ticks_usec() - t0) / 1000.0])
	quit()
