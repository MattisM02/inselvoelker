extends Node
## Aufbau NEU („Dorf“): das Look-Modul (scripts/dorf/look.gd) an der echten Welt, ohne Fenster.
## Ein Aufruf, Boden-Shader mit Kontaktschatten, Schatten folgen dem Zoom, Stufen, Vignette fängt keine Eingaben.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_look_test.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const Look = preload("res://scripts/dorf/look.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

var _fails := 0
var _checks := 0


const BiProps = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const DMeshLib = preload("res://scripts/dorf/d_mesh.gd")


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func _ready() -> void:
	ErrorGuard.install()
	await _run()
	print("dorf_look_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	get_tree().quit(ErrorGuard.code(_fails == 0))


func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _wert(look, x: float, z: float) -> int:
	var n: int = look.kontakt_bild.get_width()
	var u: Vector2 = (Vector2(x, z) - look._ursprung) / look._spanne
	return int(look.kontakt_bild.get_pixel(clampi(int(u.x * n), 0, n - 1), clampi(int(u.y * n), 0, n - 1)).r8)


func _run() -> void:
	var scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": -1, "people": "bergvolk", "bot": false, "name": "Test"}], {"test": true, "fresh": true}, 7)
	await _frames(3)
	var world: Node3D = scr.world
	check("RENDERER_COMPATIBILITY" in DMeshLib.BIRD_SHADER, "Vögel: im Web nicht schwarz (eigener Ton für GLES3)")
	var rare := {}
	for n in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		for art in ["pilz", "findling", "totholz", "jungbaum"]:
			if mm != null and mm.mesh != null and mm.mesh == BiProps.mesh(art, BiProps.VOLL, 0):
				rare[art] = true
	check(rare.size() >= 3, "seltene Fundstücke liegen in der Welt %s" % str(rare.keys()))
	# Nebel in drei Stufen: unerkundet (R 0), erkundet und gesehen (R und G), erkundet, aber gerade nicht in Sicht.
	var g = scr.game
	var home: Vector2 = g.players[0].start
	var far := home + Vector2(40, 0)
	g._reveal(0, far, 6.0)
	g.tick += 3
	world._update_fog()
	var px := func(at: Vector2) -> Color:
		var c: Vector2i = g.fog_cell(at.x, at.y)
		return world._fog_img.get_pixel(c.x, c.y)
	check((px.call(home) as Color).r > 0.9 and (px.call(home) as Color).g > 0.9, "am Dorf: erkundet und in Sicht")
	check((px.call(far) as Color).r > 0.9 and (px.call(far) as Color).g < 0.1, "weit weg erkundet: gedämpft, nicht in Sicht")
	check((px.call(home + Vector2(0, -90)) as Color).r < 0.1, "ganz weg: unerkundet")
	check(world.in_sight(0, home.x, home.y) and not world.in_sight(0, far.x, far.y), "in_sight stimmt mit dem Bild")
	var t0 := Time.get_ticks_usec()
	var look = Look.setup(world, "high")
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  Einrichten: %.0f ms" % ms)
	check(look != null and look.get_parent() == world, "ein Aufruf hängt das Look-Modul an die Welt")
	check(Look.setup(world, "high") == look, "ein zweiter Aufruf nimmt denselben Knoten")
	check(world.find_children("Look", "", false, false).size() == 1, "nur ein Look-Modul an der Welt")
	check(ms < 3000.0, "Einrichten bleibt unter 3 s (%.0f ms)" % ms)
	check(look.umgebung != null and is_equal_approx(look.umgebung.adjustment_saturation, Look.SAETTIGUNG), "Sättigung kommt aus dem Look-Modul")
	check(Look.SAETTIGUNG >= 0.95 and Look.SAETTIGUNG <= 1.08, "Sättigung kräftig, aber nicht grell (%.2f)" % Look.SAETTIGUNG)
	check(look.sonne != null, "findet die Sonne der Wetter-Bibliothek")
	var kurve: GradientTexture1D = look.umgebung.adjustment_color_correction
	check(kurve != null and kurve == look.farbkurve, "Farbstimmung: eine Farbkurve liegt auf der Umgebung")
	if kurve != null:
		var dunkel: Color = kurve.gradient.sample(0.2)
		var hell: Color = kurve.gradient.sample(0.85)
		var mitte: Color = kurve.gradient.sample(0.5)
		check(dunkel.b > dunkel.r and hell.r > hell.b, "Farbkurve: Schatten kühler, Lichter wärmer")
		check(absf(mitte.r - 0.5) < 0.01 and absf(mitte.g - 0.5) < 0.01 and absf(mitte.b - 0.5) < 0.01, "Farbkurve: Mitteltöne bleiben")
		check(dunkel.b - dunkel.r < 0.05 and hell.r - hell.b < 0.05, "Farbkurve: nur eine Spur, kein Farbstich")
		check(dunkel.g < 0.2 and dunkel.g > 0.1 and hell.g >= 0.85 and hell.g < 0.9, "Farbkurve: leichte S-Form (Schatten tiefer, Lichter heller), nichts säuft ab")
		var vor := -1.0
		var steigt := true
		for k in 33:
			var gruen: float = kurve.gradient.sample(k / 32.0).g
			steigt = steigt and gruen > vor
			vor = gruen
		check(steigt, "Farbkurve: steigt durchgehend (keine Umkehr, kein Abriss)")
	check(look.sonne != null and look.sonne.shadow_blur >= 1.0, "Schattenkanten sind weich")
	# Schatten sitzen am Fuß (kleiner Versatz) und nachts weicher; jede Stufe trägt eigene Werte.
	for st in Look.STUFEN:
		var sv: Dictionary = Look.STUFEN[st]
		check(float(sv["normal_bias"]) <= 1.1 and float(sv["bias"]) <= 0.04, "Stufe %s: Schatten löst sich nicht vom Fuß" % st)
	check(look.sonne.shadow_normal_bias <= 1.1, "Sonne: kleiner Versatz")
	if look.mond != null:
		check(look.mond.shadow_blur > look.sonne.shadow_blur, "Mondschatten weicher als die Sonne")
	check(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")) == 3,
			"Rechner: feinere weiche Schatten")
	check(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size.mobile", 2048)) <= 2048,
			"Tablet: Schattenatlas bleibt sparsam")
	check(float(look.boden_material.get_shader_parameter("fein")) > 0.0, "Boden: feine Tupfen nah an der Kamera")
	check("RENDERER_COMPATIBILITY" in Look.BODEN.code, "Boden: im Web nicht doppelt dunkel (eigener Zweig für GLES3)")
	var ground := world.get_node_or_null(^"Ground") as MeshInstance3D
	check(ground != null and ground.material_override == look.boden_material, "der Boden trägt das Look-Material")
	check(look.boden_material.get_shader_parameter("kontakt") == look.kontakt_tex, "der Boden bekommt die Kontaktschatten")
	check(look.kontakt_bild.get_width() == 512, "Stufe hoch: Kontakttextur 512")

	# Ein neuer Gegenstand auf freier Wiese dunkelt den Boden darunter; bewegt er sich, gilt er als unterwegs.
	var spot: Vector2 = scr.game.players[0].start + Vector2(0.0, -30.0)
	var vorher := _wert(look, spot.x, spot.y)
	var kiste := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3, 3, 3)
	kiste.mesh = box
	world.add_child(kiste)
	kiste.position = Vector3(spot.x, 1.5, spot.y)
	t0 = Time.get_ticks_usec()
	look.kontakt_neu()
	ms = (Time.get_ticks_usec() - t0) / 1000.0
	print("  Neu zeichnen nach einem Bau: %.1f ms" % ms)
	var mit := _wert(look, spot.x, spot.y)
	check(mit < vorher - 40, "Kontaktschatten unter einem neuen Bau (%d -> %d)" % [vorher, mit])
	check(_wert(look, spot.x + 2.0, spot.y) < vorher - 5, "der Schatten läuft weich nach außen aus")
	check(_wert(look, spot.x + 5.0, spot.y) >= vorher - 2, "weiter weg bleibt der Boden hell")
	check(ms < 250.0, "ein Bau zeichnet nur die einzelnen Meshes neu (%.1f ms)" % ms)
	kiste.position += Vector3(40, 0, 0)
	look._pruefe()
	check(_wert(look, spot.x, spot.y) >= vorher - 2, "was sich bewegt, lässt keinen Schatten am alten Platz")
	kiste.queue_free()

	# Schatten folgen dem Zoom: nah kurz und scharf, weit lang genug fürs ganze Bild.
	var cam: Camera3D = world.camera
	cam.global_position = Vector3(0, 20, 20)
	cam.look_at(Vector3.ZERO)
	look._schatten_folgen()
	var nah: float = look.sonne.directional_shadow_max_distance
	cam.global_position = Vector3(0, 120, 120)
	cam.look_at(Vector3.ZERO)
	look._schatten_folgen()
	var weit: float = look.sonne.directional_shadow_max_distance
	check(nah < weit, "Schattenreichweite wächst mit dem Zoom (%.0f < %.0f)" % [nah, weit])
	check(nah >= Look.SCHATTEN_MIN and weit <= Look.SCHATTEN_MAX, "Schattenreichweite in ihren Grenzen")
	# Eine Karte für das ganze Bild: Sie reicht bis zum fernsten Boden am oberen Bildrand und kaum weiter, damit
	# die Auflösung auf dem liegt, was man sieht (Figuren und Tiere werfen einen erkennbaren Schatten).
	check(look.sonne.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "Sonne: eine Schattenkarte fürs ganze Bild")
	for blick in [[52.0, 62.0], [38.0, 22.0], [70.0, 175.0], [38.0, 175.0]]:
		var w := deg_to_rad(float(blick[0]))
		cam.global_position = Vector3(0, sin(w), cos(w)) * float(blick[1])
		cam.look_at(Vector3.ZERO)
		look._schatten_folgen()
		var tief: float = Look.bodentiefe(cam)
		var reich: float = look.sonne.directional_shadow_max_distance
		# Fernster Bodenpunkt im Bild nachgerechnet: Strahl durch die Mitte des oberen Rands.
		var oben: Vector3 = cam.project_ray_normal(Vector2(get_viewport().get_visible_rect().size.x * 0.5, 0.0))
		var fern := cam.global_position + oben * (cam.global_position.y / -oben.y)
		var echt := (fern - cam.global_position).dot(-cam.global_basis.z)
		check(absf(tief - echt) < echt * 0.02, "Neigung %d°, Abstand %d: fernster Boden richtig gerechnet (%.1f, echt %.1f)" % [blick[0], blick[1], tief, echt])
		check(reich * Look.SCHATTEN_AUSBLENDEN >= minf(echt, Look.SCHATTEN_MAX * Look.SCHATTEN_AUSBLENDEN),
				"Neigung %d°, Abstand %d: Schatten bis zum oberen Bildrand (%.0f für %.0f)" % [blick[0], blick[1], reich, echt])
		check(reich <= maxf(echt * 1.3 + 10.0, Look.SCHATTEN_MIN), "Neigung %d°, Abstand %d: keine Auflösung verschenkt (%.0f für %.0f)" % [blick[0], blick[1], reich, echt])
	# Am Startblick (Neigung 52°, Abstand 62) kommen bei 4096 mindestens 20 Texel auf den Meter (vorher 10 oben im Bild).
	cam.global_position = Vector3(0, sin(deg_to_rad(52.0)), cos(deg_to_rad(52.0))) * 62.0
	cam.look_at(Vector3.ZERO)
	look._schatten_folgen()
	var weite: float = look.sonne.directional_shadow_max_distance
	var halb_diag := weite * tan(deg_to_rad(cam.fov) * 0.5) * Vector2(16.0 / 9.0, 1.0).length()
	var durchmesser := 2.0 * Vector2(weite * 0.5, halb_diag).length()
	check(4096.0 / durchmesser >= 20.0, "Startblick: mindestens 20 Texel je Meter bei 4096 (%.1f)" % (4096.0 / durchmesser))
	check(look.atlas == Look.atlas_fuer("high") and look.atlas >= 4096, "Stufe hoch: Schattenkarte %d" % look.atlas)
	check(Look.atlas_fuer("low") <= 4096 and Look.atlas_fuer("medium") <= 4096, "Stufen niedrig und mittel: Schattenkarte bleibt bei 4096")
	check(float(Look.STUFEN["high"]["weich"]) <= 1.5, "Schatten: wenig Unschärfe, die Form bleibt erkennbar")

	# Vignette: unter der Oberfläche, fängt weder Maus noch Fokus.
	check(look.vignette != null and look.vignette.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Vignette lässt die Maus durch")
	check(look.vignette.focus_mode == Control.FOCUS_NONE, "Vignette nimmt keinen Fokus")
	check((look.vignette.get_parent() as CanvasLayer).layer < 1, "Vignette liegt unter der Oberfläche")

	# Stufe niedrig (Web, schwache Geräte): kleinere Textur, zwei Schattenstufen.
	look.setze_stufe("low")
	check(look.kontakt_bild.get_width() == 256, "Stufe niedrig: Kontakttextur 256")
	check(look.sonne.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "Stufe niedrig: eine Schattenkarte")
	check(look.atlas == Look.atlas_fuer("low"), "Stufe niedrig: Schattenkarte %d" % look.atlas)
	check(ground.material_override == look.boden_material, "Stufenwechsel behält das Boden-Material")
	look.setze_stufe("gibtsnicht")
	check(look.stufe in ["low", "high"], "unbekannte Stufe fällt auf die eigene Wahl zurück")
	await _frames(2)
	# Die Schattenkarte gehört dem ganzen Spiel: Verlässt die Welt den Baum, gilt wieder die Projekteinstellung.
	world.remove_child(look)
	check(look.atlas == 0, "beim Verlassen: Schattenkarte zurück auf die Projekteinstellung")
	world.add_child(look)
	check(look.atlas == Look.atlas_fuer(look.stufe), "zurück in der Welt: Schattenkarte wieder gesetzt")
