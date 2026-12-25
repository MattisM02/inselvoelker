extends "res://tools/dorf_shots.gd"
## Aufbau NEU, Grafik Runde 2: feste Standbilder der Welt (hoher und naher Zoom, Wald, Fels, Heide, Abend) für
## Vorher-/Nachher-Vergleiche, dazu je Bild die gezeichneten Dreiecke und Zeichenaufrufe.
## Aufruf (Fenster, Zweitbildschirm):
##   godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_grafik2_shots.tscn -- --out=<ordner>
## Vergleichsbogen mit Streifen unter dem Bild: tools/aufbau_grafik2_bogen.py.


func _run() -> void:
	get_window().size = Vector2i(1600, 900)
	# Wolkenschatten wandern mit der echten Zeit: für gleiche Vorher-/Nachher-Bilder aus.
	scr.world.wetter.wolken.schatten = false
	var s: Vector2 = game.players[0].start
	_bilanz()
	_zeit(15.5)
	_cam(s, 0.6, 62.0, 140.0)
	await _shot("01_hoch", false)
	_cam(s, 0.6, 52.0, 62.0)
	await _shot("02_mittel", false)
	var orte := {"03_wald_nah": "tree", "04_fels_nah": "rock", "05_lehm_nah": "clay", "06_korn_nah": "grain", "07_heide_nah": "schaf"}
	for name in orte:
		var id := _nearest(str(orte[name]), s)
		if id < 0:
			continue
		var at := Vector2(game.nodes[id].x, game.nodes[id].z)
		_cam(at, s.angle_to_point(at) + PI * 0.5, 36.0, 20.0)
		await _shot(name, false)
	var baum := _nearest("tree", s)
	if baum >= 0:
		var wald := Vector2(game.nodes[baum].x, game.nodes[baum].z)
		_cam(wald.lerp(s, 0.25), s.angle_to_point(wald) + PI * 0.5, 30.0, 12.0)
		await _shot("08_wald_ganz_nah", false)
		_cam(wald.lerp(s, 0.4), 2.2, 44.0, 38.0)
		await _shot("09_waldrand", false)
	_zeit(19.2)
	_cam(s, 2.0, 48.0, 50.0)
	await _shot("10_abend", false)
	_zeit(7.2)
	_cam(s, 1.2, 46.0, 44.0)
	await _shot("11_morgen", false)
	get_tree().quit()


func _zeit(stunde: float) -> void:
	scr.world.hour = stunde
	scr.world.wetter.setze_zeit(stunde)
	scr.world.wetter.sofort()


func _shot(shot_name: String, with_hud: bool) -> void:
	await super._shot(shot_name, with_hud)
	print("grafik2: %s dreiecke=%d aufrufe=%d" % [shot_name,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])


## Wo die Dreiecke herkommen: je MultiMesh Instanzen mal Flächen, die größten zuerst.
func _bilanz() -> void:
	var zeilen: Array = []
	var summe := 0
	for n in scr.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			continue
		var f := 0
		for k in mm.mesh.get_surface_count():
			var a := mm.mesh.surface_get_arrays(k)
			f += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
		var zahl := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		summe += zahl * f
		zeilen.append([zahl * f, "%s x%d a %d%s" % [mm.mesh.resource_name, zahl, f,
			"" if (n as MultiMeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else " (ohne Schatten)"]])
	zeilen.sort_custom(func(a, b): return a[0] > b[0])
	print("grafik2: bilanz summe=%d in %d MultiMeshes" % [summe, zeilen.size()])
	for k in mini(22, zeilen.size()):
		print("grafik2:   %7d  %s" % zeilen[k])
