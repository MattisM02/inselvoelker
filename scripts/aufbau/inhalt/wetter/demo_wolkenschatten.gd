extends SceneTree
## Aufbau-Inhalt, Wetter: Bildfolge „Wolkenschatten haften an der Welt“.
## Teil 1: Die Kamera fährt, der Wind steht – die Schatten müssen am Boden stehen bleiben.
## Teil 2: Die Kamera steht, der Wind weht – die Schatten ziehen.
##
##     godot --audio-driver Dummy --screen 1 --resolution 960x540 --path .
##         -s res://scripts/aufbau/inhalt/wetter/demo_wolkenschatten.gd -- --aus=<Ordner> [--wolken=<we_wolken.gd>]
##
## --wolken lädt eine andere Fassung von we_wolken.gd (zum Vergleich mit einem älteren Stand).

const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")

const FAHRT := 48
const WIND := 36
const STRECKE := 70.0


func _initialize() -> void:
	var aus := ""
	var pfad := "res://scripts/aufbau/inhalt/wetter/we_wolken.gd"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aus="):
			aus = a.trim_prefix("--aus=")
		elif a.begins_with("--wolken="):
			pfad = a.trim_prefix("--wolken=")
	if aus == "":
		push_error("demo_wolkenschatten: --aus=<Ordner> fehlt")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(aus)
	_lauf(aus, pfad)


func _lauf(aus: String, pfad: String) -> void:
	# Erst im ersten Bild hängt die Wurzel im Baum.
	await process_frame
	var welt := Node3D.new()
	root.add_child(welt)
	var wetter: Wetter = Wetter.new()
	welt.add_child(wetter)
	wetter.setze_zeit(13.0)
	wetter.setze("klar", 1.0, 0.0)
	wetter.set_process(false)
	wetter.wolken.set_process(false)
	wetter.wolken.schatten = false
	wetter.wolken.visible = false
	# Weiter Blick wie im Aufbau bei herausgezoomter Kamera (dort stellt look.gd die Schattenweite nach).
	wetter.himmel.sonne.directional_shadow_max_distance = 420.0

	var kamera := Camera3D.new()
	kamera.fov = 50.0
	kamera.far = 600.0
	welt.add_child(kamera)
	kamera.make_current()
	wetter.kamera = kamera

	var wolken: Node3D = (load(pfad) as GDScript).new()
	welt.add_child(wolken)
	wolken.set_process(false)
	wolken.setze_wind(1.0, Vector2(0.94, 0.34))
	wolken.setze_licht(Color.WHITE, Color(0.6, 0.65, 0.7))
	# Genau die neun Schönwetterwolken, die Schatten werfen.
	wolken.setze_dichte(0.36, true)

	_boden(welt)
	_blick(kamera, -STRECKE * 0.5)
	wolken.mitte = wetter._bezug()
	wolken._stelle(0.0, true)
	# Ein Merkzeichen dorthin, wo zu Beginn ein Wolkenschatten liegt: Bleibt er dort, haftet er an der Welt.
	var sonne: Vector3 = -wetter.himmel.sonne.global_transform.basis.z
	var bester := Vector3.ZERO
	var abstand := 1e9
	for w in wolken.get_children():
		if not (w as MeshInstance3D).visible or (w as MeshInstance3D).global_transform.basis.get_scale().x < 1.4:
			continue
		var p: Vector3 = (w as Node3D).global_position
		var s := p + sonne * (p.y / -sonne.y)
		var d := Vector2(s.x, s.z + 85.0).length()
		if d < abstand:
			abstand = d
			bester = s
	_merkzeichen(welt, Vector3(bester.x, 0, bester.z))
	print("Merkzeichen bei %s (Abstand zum Blick %.1f), Sonne %s" % [str(bester), abstand, str(sonne)])

	var bild := 0
	for i in FAHRT:
		_blick(kamera, lerpf(-STRECKE * 0.5, STRECKE * 0.5, float(i) / float(FAHRT - 1)))
		wolken.mitte = wetter._bezug()
		wolken._stelle(0.0, false)
		await _speichere(aus, "fahrt", bild)
		bild += 1
	bild = 0
	for i in WIND:
		wolken.mitte = wetter._bezug()
		wolken._stelle(0.0 if i == 0 else 0.35, false)
		await _speichere(aus, "wind", bild)
		bild += 1
	quit(0)


func _blick(kamera: Camera3D, x: float) -> void:
	var ziel := Vector3(x, 0, 0)
	var neigung := deg_to_rad(50.0)
	kamera.global_position = ziel + Vector3(0, sin(neigung), cos(neigung)) * 140.0
	kamera.look_at(ziel)


func _speichere(aus: String, name: String, nr: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%03d.png" % [aus, name, nr])


func _boden(welt: Node3D) -> void:
	var boden := MeshInstance3D.new()
	var flaeche := PlaneMesh.new()
	flaeche.size = Vector2(900, 900)
	boden.mesh = flaeche
	boden.material_override = _matt(Color("#a9c48a"))
	welt.add_child(boden)
	# Feste Punkte in der Welt: Hütten und Steine in einem lockeren Raster.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for gx in range(-16, 17):
		for gz in range(-17, 6):
			var ort := Vector3(gx * 13.0 + rng.randf_range(-3.0, 3.0), 0, gz * 13.0 + rng.randf_range(-3.0, 3.0))
			if rng.randf() < 0.45:
				_huette(welt, ort, rng)
			else:
				var stein := MeshInstance3D.new()
				var kiste := BoxMesh.new()
				kiste.size = Vector3(rng.randf_range(0.8, 1.6), rng.randf_range(0.5, 1.0), rng.randf_range(0.8, 1.6))
				stein.mesh = kiste
				stein.material_override = _matt(Color("#b9b4a6"))
				stein.position = ort + Vector3(0, kiste.size.y * 0.5, 0)
				stein.rotation.y = rng.randf() * TAU
				welt.add_child(stein)


func _huette(welt: Node3D, ort: Vector3, rng: RandomNumberGenerator) -> void:
	var h := Node3D.new()
	h.position = ort
	h.rotation.y = rng.randf() * TAU
	welt.add_child(h)
	var wand := MeshInstance3D.new()
	var kiste := BoxMesh.new()
	kiste.size = Vector3(2.6, 1.8, 2.2)
	wand.mesh = kiste
	wand.position.y = 0.9
	wand.material_override = _matt(Color("#e6d3b1"))
	h.add_child(wand)
	var dach := MeshInstance3D.new()
	var prisma := PrismMesh.new()
	prisma.size = Vector3(3.0, 1.4, 2.6)
	dach.mesh = prisma
	dach.position.y = 2.5
	dach.material_override = _matt(Color("#b5533c").lerp(Color("#8a6a4a"), rng.randf()))
	h.add_child(dach)


## Ein Fahnenmast mit hellem Steinkreis: leicht wiederzufinden, wenn die Kamera fährt.
func _merkzeichen(welt: Node3D, ort: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 8.6
	torus.outer_radius = 10.0
	torus.rings = 28
	torus.ring_segments = 4
	ring.mesh = torus
	ring.position = ort + Vector3(0, 0.05, 0)
	ring.scale.y = 0.15
	ring.material_override = _matt(Color("#fff4d6"))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	welt.add_child(ring)
	var mast := MeshInstance3D.new()
	var stab := CylinderMesh.new()
	stab.top_radius = 0.3
	stab.bottom_radius = 0.36
	stab.height = 11.0
	stab.radial_segments = 6
	mast.mesh = stab
	mast.position = ort + Vector3(0, 5.5, 0)
	mast.material_override = _matt(Color("#8a6a4a"))
	welt.add_child(mast)
	var fahne := MeshInstance3D.new()
	var tuch := BoxMesh.new()
	tuch.size = Vector3(4.6, 2.6, 0.1)
	fahne.mesh = tuch
	fahne.position = ort + Vector3(2.4, 9.6, 0)
	fahne.material_override = _matt(Color("#c8553d"))
	welt.add_child(fahne)


func _matt(farbe: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m
