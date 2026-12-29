extends Node
## Aufbau NEU („Dorf“): das Look-Modul (scripts/dorf/look.gd) an der echten Welt, ohne Fenster.
## Ein Aufruf, Boden-Shader mit Kontaktschatten, Schatten folgen dem Zoom, Stufen, Vignette fängt keine Eingaben.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_look_test.tscn

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const Grundform = preload("res://scripts/aufbau/inhalt/grundform.gd")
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
	_grundformen()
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
	_lehmgruben(world)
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
	check(float(look.boden_material.get_shader_parameter("fein")) > 0.0, "Boden: feines Korn nah an der Kamera")
	check("RENDERER_COMPATIBILITY" in Look.BODEN.code, "Boden: im Web nicht doppelt dunkel (eigener Zweig für GLES3)")
	var ground := world.get_node_or_null(^"Ground") as MeshInstance3D
	check(ground != null and ground.material_override == look.boden_material, "der Boden trägt das Look-Material")
	_hoefe(world, look)
	check(look.boden_material.get_shader_parameter("kontakt") == look.kontakt_tex, "der Boden bekommt die Kontaktschatten")
	check(look.kontakt_bild.get_width() == 512, "Stufe hoch: Kontakttextur 512")

	# Natürlicher Boden: eine Ecke je Rasterpunkt mit weicher Normale (keine Facetten im Licht), die Höhen bleiben
	# genau die der Welt; dazu eine Farbkarte je Rasterecke und zwei kachelbare Rauschtexturen.
	print("  Boden umbauen: %.0f ms" % look.glaetten_ms)
	check(look.glaetten_ms < 1500.0, "Boden-Umbau bleibt unter 1,5 s (%.0f ms)" % look.glaetten_ms)
	var gn: int = g.grid_n
	var garr := ground.mesh.surface_get_arrays(0)
	var gpos: PackedVector3Array = garr[Mesh.ARRAY_VERTEX]
	var gnorm: PackedVector3Array = garr[Mesh.ARRAY_NORMAL]
	var gcol: PackedColorArray = garr[Mesh.ARRAY_COLOR]
	check(garr[Mesh.ARRAY_INDEX] != null and gpos.size() == gn * gn, "Boden: eine Ecke je Rasterpunkt (%d für %d x %d)" % [gpos.size(), gn, gn])
	check((garr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == (gn - 1) * (gn - 1) * 6, "Boden: alle Dreiecke bleiben")
	var hoehen_gleich := true
	var normalen_gut := true
	var schraeg := 0
	for e in [0, gn + 3, gn * (gn / 2) + 7, gn * (gn / 3) + gn / 2, gn * gn - 1]:
		var v := gpos[e]
		var i: int = e % gn
		var j: int = e / gn
		hoehen_gleich = hoehen_gleich and absf(v.y - g.grid_height(i, j)) < 0.001 \
				and absf(v.x - (-g.half + i * g.cell)) < 0.001 and absf(v.z - (-g.half + j * g.cell)) < 0.001
	for e in gnorm.size():
		var nrm := gnorm[e]
		normalen_gut = normalen_gut and absf(nrm.length() - 1.0) < 0.01 and nrm.y > 0.2
		if nrm.y < 0.999:
			schraeg += 1
	check(hoehen_gleich, "Boden: Höhen und Raster unverändert (die Figuren stehen weiter richtig)")
	check(normalen_gut, "Boden: weiche Normalen, alle zeigen nach oben")
	check(schraeg > gn, "Boden: die Normalen folgen den Hügeln (%d schräge Ecken)" % schraeg)
	check(look.farbkarte != null and look.farbkarte.get_width() == gn and look.farbkarte.get_height() == gn, "Boden: Farbkarte je Rasterecke")
	check(look.boden_material.get_shader_parameter("karte_ecken") == Vector2(gn, gn), "Boden: der Shader kennt die Farbkarte")
	var karte: Image = look.farbkarte.get_image()
	var mitte_e: int = gn * (gn / 2) + gn / 2
	var kc: Color = karte.get_pixel(gn / 2, gn / 2)
	check(absf(kc.r - gcol[mitte_e].r) < 0.01 and absf(kc.g - gcol[mitte_e].g) < 0.01 and absf(kc.b - gcol[mitte_e].b) < 0.01,
			"Boden: Farbkarte und Eckfarbe stimmen überein")
	var korn: ImageTexture = look.boden_material.get_shader_parameter("korn")
	check(korn != null and look.boden_material.get_shader_parameter("zellen") != null, "Boden: Rauschtexturen (Korn, Zellen) liegen an")
	if korn != null:
		var kb := korn.get_image()
		check(kb.has_mipmaps(), "Boden: das Korn hat Mipmaps (in der Ferne kein Flimmern)")
		var kd := kb.get_data()
		var ks := 0
		for i in Look.RAUSCH_PX * Look.RAUSCH_PX:
			ks += kd[i]
		var km := float(ks) / (Look.RAUSCH_PX * Look.RAUSCH_PX)
		check(absf(km - 128.0) < 1.5, "Boden: das Korn mittelt sich zu 0,5 (in der Ferne bleibt die Farbe, %.1f)" % km)
	check(float(look.boden_material.get_shader_parameter("relief")) > 0.0, "Stufe hoch: sanftes Relief im Licht")
	check("linear_srgb" in Look.BODEN.code, "Boden: Flecken auf jedem Renderer gleich stark (linear gerechnet)")
	check("specular_disabled" in Look.BODEN.code, "Boden: matt, kein Glanz")

	# Boden bei Nacht und Regen: nie wie stehendes Wasser. Matte Struktur in der Farbe (auch im Web), nachts kräftiger;
	# nachts kein Relief im Mondlicht (Kräuselwellen), weniger weiche Flecken, kein Türkis; nass dunkler, aber mit
	# Struktur und ohne Schimmer (die Wetter-Decke lässt den Boden aus).
	var bt: Dictionary = Look.boden_werte(0.0)
	var bn: Dictionary = Look.boden_werte(1.0)
	check(float(bt["struktur"]) > 0.0 and float(bn["struktur"]) > float(bt["struktur"]), "Boden: matte Struktur am Tag, nachts kräftiger")
	check(is_equal_approx(float(bt["relief_licht"]), 1.0) and float(bn["relief_licht"]) <= 0.2, "Boden: nachts kein Kräuseln im Mondlicht")
	check(is_equal_approx(float(bt["flecken"]), 1.0) and float(bn["flecken"]) < 0.7, "Boden: nachts weniger weiche Flecken")
	check(float(Look.boden_werte(0.0, 0.0, 5.0)["relief_licht"]) <= 0.01 and float(Look.boden_werte(0.0, 0.0, 28.0)["relief_licht"]) >= 0.99,
			"Boden: bei tiefer Sonne kein Kräuseln, mittags (auch im Winter) volles Relief")
	check(is_zero_approx(float(bt["erdig"])) and float(bn["erdig"]) > 0.0, "Boden: nachts erdiger statt türkis, am Tag unverändert")
	check(is_equal_approx(float(bt["nass_ton"]), 1.0), "Boden: trocken unverändert hell")
	var bnass: Dictionary = Look.boden_werte(1.0, 1.0)
	check(float(bnass["nass_ton"]) < 0.9 and float(bnass["nass_ton"]) >= 0.5, "Boden: nass dunkler, aber lesbar (%.2f)" % float(bnass["nass_ton"]))
	check(is_equal_approx(float(bnass["struktur"]), float(bn["struktur"])), "Boden: nass bleibt die Struktur")
	for wert in ["struktur", "flecken", "relief_licht", "erdig", "nass_ton"]:
		check(("uniform float %s" % wert) in Look.BODEN.code, "Boden-Shader kennt „%s“" % wert)
	var vor_struktur := Look.BODEN.code.find("float dicht")
	check(vor_struktur > 0 and vor_struktur < Look.BODEN.code.find("#if CURRENT_RENDERER == RENDERER_COMPATIBILITY"),
			"Boden: die Struktur gilt auf jedem Renderer (auch Web und iPad)")
	check(ground.get_instance_shader_parameter(&"boden_eigen") == 1.0, "Boden: die Wetter-Decke lässt die Nässe dem Boden")
	check("instance uniform float boden_eigen" in (load("res://scripts/aufbau/inhalt/wetter/we_decke.gdshader") as Shader).code,
			"Wetter-Decke: kennt Böden mit eigener Nässe")
	# Der Boden folgt der Sonne: mittags Tag, um Mitternacht Nacht; im Regen liest er die Nässe von der Decke.
	world.wetter.setze("klar", 0.8, 0.0)
	world.wetter.setze_zeit(12.5)
	world.wetter.sofort()
	look._boden_folgen()
	check(look.nachtwert() < 0.05, "Boden: mittags Tag (%.2f)" % look.nachtwert())
	check(look.sonnenhoehe() > 40.0 and look.sonnenhoehe() < 80.0, "Boden: mittags steht die Sonne hoch (%.0f Grad)" % look.sonnenhoehe())
	check(is_equal_approx(float(look.boden_material.get_shader_parameter("relief_licht")), 1.0), "Boden: am Tag volles Relief")
	check(is_zero_approx(look.naesse()) and is_equal_approx(float(look.boden_material.get_shader_parameter("nass_ton")), 1.0),
			"Boden: bei klarem Wetter trocken")
	world.wetter.setze_zeit(0.5)
	world.wetter.sofort()
	look._boden_folgen()
	check(look.nachtwert() > 0.95, "Boden: um Mitternacht Nacht (%.2f)" % look.nachtwert())
	check(float(look.boden_material.get_shader_parameter("relief_licht")) <= 0.2
			and is_equal_approx(float(look.boden_material.get_shader_parameter("struktur")), Look.STRUKTUR_NACHT),
			"Boden: nachts ohne Relief, mit kräftiger Struktur")
	world.wetter.setze("regen", 0.8, 0.0)
	world.wetter.sofort()
	look._boden_folgen()
	check(look.naesse() > 0.5, "Boden: im Regen nass (%.2f)" % look.naesse())
	check(float(look.boden_material.get_shader_parameter("nass_ton")) < 0.9, "Boden: im Regen dunkelt er selbst ab")
	check(float(look.boden_material.get_shader_parameter("tropfen")) > 0.0, "Boden: im Regen schlagen Tropfen auf")
	world.reduced = true
	look._boden_folgen()
	check(is_zero_approx(float(look.boden_material.get_shader_parameter("tropfen"))), "Boden: keine Tropfenringe bei reduzierter Bewegung")
	world.reduced = false
	check(ground.material_overlay != null and ground.material_override == look.boden_material,
			"Boden: im Regen bleibt sein Material unter der Decke (Schnee und Jahreszeit gehen weiter)")
	world.wetter.setze("klar", 0.8, 0.0)
	world.wetter.setze_zeit(world.hour)
	world.wetter.sofort()
	look._boden_folgen()

	# Kontaktschatten unter Figuren und Tieren: je MultiMesh der Figuren eines aus flachen Flecken mit denselben Lagen
	# (derselbe Puffer, kein Skript je Figur). Flach legen, an den Boden schmiegen und Fliegende auslassen macht der
	# Shader über die Höhenkarte. Läuft auf jedem Renderer – auch im Web, wo es keine Sonnenschatten gibt.
	await _frames(3)
	look._pruefe()
	look._flecken_folgen()
	check(look.flecken != null and look.flecken.get_parent() == look and look.flecken.visible, "Flecken: hängen am Look-Modul")
	check(look._laeufer.size() > 0, "Flecken: findet die Figuren und Tiere (%d MultiMeshes)" % look._laeufer.size())
	var figuren := 0
	var breiten: Array = []
	for k in look._laeufer:
		var qm: MultiMesh = (k as MultiMeshInstance3D).multimesh
		if qm.visible_instance_count <= 0 or not (k as Node3D).is_visible_in_tree():
			continue
		figuren += qm.visible_instance_count
		breiten.append(is_equal_approx(look._fleck_breiten.get(k.get_instance_id(), 0.0), Look.fleck_breite(qm.mesh.get_aabb())))
	var alle: MultiMeshInstance3D = look._fleck_alle
	var am: MultiMesh = alle.multimesh
	var mit_fleck := am.visible_instance_count
	check(figuren >= g.islanders.size(), "Flecken: alle Insulaner sind dabei (%d Figuren und Tiere, %d Insulaner)" % [figuren, g.islanders.size()])
	check(mit_fleck == figuren, "Flecken: einer je Figur (%d für %d)" % [mit_fleck, figuren])
	check(breiten.all(func(b): return b), "Flecken: jede Gruppe hat die Breite ihrer Figur")
	check(look.flecken.get_child_count() == 1 and alle.visible and alle.material_override == look.fleck_material
			and alle.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and am.instance_count >= figuren
			and (am.mesh as PlaneMesh).size == Vector2.ONE, "Flecken: alle in einem MultiMesh, eigenes Material, kein Schattenwurf")
	# Der Aufbau des Puffers: So legt ein MultiMesh eine Lage ab.
	var lage := Transform3D(Basis.from_euler(Vector3(0.3, 1.1, -0.4)).scaled(Vector3(1.0, 2.0, 0.5)), Vector3(3, 4, 5))
	var puffer := PackedFloat32Array()
	puffer.resize(Look.FLECK_ZAHLEN)
	Look._fleck_lage(puffer, 0, lage)
	check(is_equal_approx(puffer[1], lage.basis.y.x) and is_equal_approx(puffer[4], lage.basis.x.y)
			and puffer[3] == 3.0 and puffer[7] == 4.0 and puffer[11] == 5.0, "Flecken: Lage zeilenweise im Puffer")
	var t_fleck := Time.get_ticks_usec()
	for i in 50:
		look._flecken_folgen()
	var fleck_ms := (Time.get_ticks_usec() - t_fleck) / 50000.0
	print("  Flecken setzen: %.3f ms je Bild (%d Flecken aus %d Figurengruppen)" % [fleck_ms, mit_fleck, look._fleck_breiten.size()])
	check(fleck_ms < 0.5, "Flecken: unter 0,5 ms je Bild (%.3f ms)" % fleck_ms)
	# Größe: Grundfläche der Figur mit etwas Rand, in Grenzen.
	check(is_equal_approx(Look.fleck_breite(AABB(Vector3.ZERO, Vector3(0.8, 1.7, 0.5))), 0.8 * Look.FLECK_GROESSE), "Fleck: so breit wie die Grundfläche mit etwas Rand")
	check(is_equal_approx(Look.fleck_breite(AABB(Vector3.ZERO, Vector3(0.05, 0.1, 0.05))), Look.FLECK_MIN)
			and is_equal_approx(Look.fleck_breite(AABB(Vector3.ZERO, Vector3(9.0, 3.0, 4.0))), Look.FLECK_MAX), "Fleck: Größe in Grenzen")
	# Höhenkarte: die Höhen der Welt je Rasterecke; der Shader kennt Raster und Lage.
	check(look.hoehenkarte != null and look.hoehenkarte.get_width() == gn and look.hoehenkarte.get_height() == gn, "Flecken: Höhenkarte je Rasterecke")
	if look.hoehenkarte != null:
		var hk: Image = look.hoehenkarte.get_image()
		var hoehen_gut := true
		for e in [[0, 0], [3, 1], [gn / 2, gn / 2], [gn / 3, gn - 2], [gn - 1, gn - 1]]:
			hoehen_gut = hoehen_gut and absf(hk.get_pixel(e[0], e[1]).r - g.grid_height(e[0], e[1])) < 0.01
		check(hoehen_gut, "Flecken: die Höhenkarte stimmt mit dem Gelände überein")
	var fmat: ShaderMaterial = look.fleck_material
	check(fmat.get_shader_parameter("hoehen") == look.hoehenkarte and fmat.get_shader_parameter("karte_ecken") == Vector2(gn, gn)
			and is_equal_approx(float(fmat.get_shader_parameter("zelle")), g.cell)
			and (fmat.get_shader_parameter("ursprung") as Vector2).is_equal_approx(Vector2(-g.half, -g.half)), "Flecken: der Shader kennt Raster und Lage des Geländes")
	check(is_equal_approx(float(fmat.get_shader_parameter("flug")), Look.FLECK_FLUG) and "flug" in Look.FLECK.code, "Flecken: wer fliegt, wirft keinen")
	check("blend_mix" in Look.FLECK.code and "unshaded" in Look.FLECK.code and not ("blend_mul" in Look.FLECK.code),
			"Flecken: Schwarz mit wenig Deckkraft (im Mobile-Renderer dunkelt Malnehmen das ganze Viereck)")
	var fs := float(fmat.get_shader_parameter("staerke"))
	check(fs > 0.1 and fs <= 0.45, "Flecken: dezent (%.2f)" % fs)
	# Die Figuren zählen nicht mehr zur festen Kontakttextur (dort blieben ihre Flecken am alten Platz stehen).
	var viele: Array = []
	var einzelne: Array = []
	look._sammle(world, viele, einzelne)
	var doppelt := false
	for k in viele:
		doppelt = doppelt or Look.ist_laeufer(k) or (k as Node).get_parent() == look.flecken
	check(not doppelt, "Flecken: Figuren und Tiere stehen nicht zusätzlich in der festen Kontakttextur")
	# Verschwindet ein MultiMesh der Figuren, räumt die Prüfrunde seine Flecken weg.
	var probe := MultiMeshInstance3D.new()
	var probe_mm := MultiMesh.new()
	probe_mm.transform_format = MultiMesh.TRANSFORM_3D
	probe_mm.mesh = BoxMesh.new()
	probe_mm.instance_count = 3
	probe.multimesh = probe_mm
	var probe_mat := ShaderMaterial.new()
	probe_mat.shader = (look._laeufer[0] as MultiMeshInstance3D).material_override.shader if not look._laeufer.is_empty() else null
	if probe_mat.shader != null:
		probe_mat.set_shader_parameter("posen", (look._laeufer[0] as MultiMeshInstance3D).material_override.get_shader_parameter("posen"))
		probe.material_override = probe_mat
		world.add_child(probe)
		look._pruefe()
		look._flecken_folgen()
		var pid := probe.get_instance_id()
		check(look._fleck_breiten.has(pid) and am.visible_instance_count == figuren + 3, "Flecken: ein neues MultiMesh bekommt welche (%d)" % am.visible_instance_count)
		probe_mm.instance_count = 8
		look._flecken_folgen()
		check(am.visible_instance_count == figuren + 8, "Flecken: wachsen mit, wenn Figuren dazukommen")
		world.remove_child(probe)
		probe.free()
		look._pruefe()
		look._flecken_folgen()
		check(not look._fleck_breiten.has(pid) and am.visible_instance_count == figuren, "Flecken: verschwinden mit ihrem Figuren-MultiMesh")
	else:
		probe.free()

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

	# Ändert sich der Bestand an Bäumen und Felsen (gefällt, aufgedeckt), entsteht ihre Schicht in Häppchen neu.
	while not look._neu.is_empty():
		look._kontakt_weiter(0)
	look.bestand += 1
	look._pruefe()
	check(not look._neu.is_empty(), "Kontaktschatten: neuer Bestand beginnt eine Runde, ohne sie abzuwarten")
	var happen := 0
	while not look._neu.is_empty() and happen < 100000:
		look._kontakt_weiter(1)
		happen += 1
	check(happen > 1 and look._neu.is_empty(), "Kontaktschatten: die Runde wird in Häppchen fertig (%d)" % happen)
	var gestueckelt: PackedByteArray = look._grund.duplicate()
	look.bestand += 1
	look._pruefe()
	look._kontakt_weiter(0)
	check(gestueckelt == look._grund, "Kontaktschatten: in Häppchen genau wie in einem Zug")
	look._pruefe()
	check(look._neu.is_empty(), "Kontaktschatten: ohne Änderung keine neue Runde")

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
	check(float(look.boden_material.get_shader_parameter("relief")) == 0.0, "Stufe niedrig: kein Relief (spart im Web)")
	check((ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == gn * gn, "Stufenwechsel baut den Boden nicht noch einmal um")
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


## Höfe: Erde um die Gebäude, vor der Tür weiter als hinter dem Haus, in der Wiese keine; abgerissen wächst sie zu.
func _hoefe(world: Node3D, look) -> void:
	var hall: Dictionary = world.game._hall(0)
	var ort := Vector2(hall.x, hall.z)
	var vorn := Vector2.from_angle(PI * 0.5 - int(hall.rot) * PI * 0.25)
	var tief: float = world.footprint(str(hall.type)).y * 0.5
	var wert := func(at: Vector2) -> int:
		var u: Vector2 = (at - look._ursprung) / look._spanne * look.HOF_PX
		return look.hof_bild.get_pixel(int(u.x), int(u.y)).r8
	world._hof_update()
	check(look.boden_material.get_shader_parameter("hof") == look.hof_tex, "der Boden bekommt die Höfe")
	check(wert.call(ort) == 255 and wert.call(ort + vorn * (tief + 0.8)) > 100, "festgetretene Erde am Dorfplatz")
	check(wert.call(ort + vorn * (tief + 1.0)) > wert.call(ort - vorn * (tief + 1.0)), "vor der Tür reicht der Hof weiter")
	var viele: Array = []
	for k in 60:
		viele.append([ort + Vector2(k % 10, k / 10) * 9.0, Vector2(2.5, 2.0), k * PI * 0.25])
	var t0 := Time.get_ticks_usec()
	look.hof_setze(viele)
	print("  Höfe von 60 Gebäuden zeichnen: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	look.hof_setze([[ort, Vector2(2.5, 2.0), 0.0]])
	check(wert.call(ort) == 255 and wert.call(ort + Vector2(7.0, 0.0)) == 0, "die Wiese daneben bleibt Wiese")
	# Haus für Haus ergänzt, eines abgerissen, derselbe Stand noch einmal: immer dasselbe Bild wie von vorn gemalt.
	var gleich := 0
	for k in 14:
		var stand: Array = viele.slice(0, k + 1) if k < 12 else viele.slice(1, 12)
		look.hof_setze(stand)
		var nach_und_nach: PackedByteArray = look.hof_bild.get_data()
		look._hof_lage = Rect2()
		look.hof_setze(stand)
		gleich += int(nach_und_nach == look.hof_bild.get_data())
	check(gleich == 14, "Höfe nach und nach wie von vorn gemalt (%d von 14)" % gleich)
	look.hof_setze([])
	check(wert.call(ort) == 0, "ohne Gebäude wächst der Hof zu")
	world._hof_update()


## Lehmgruben am Hang: Der Grubenboden bleibt in jeder Stufe über dem Gelände, der äußere Rand steckt darin.
func _lehmgruben(world: Node3D) -> void:
	var anzahl := 0
	var frei := INF
	var rand := -INF
	for nd in world.game.nodes:
		if str(nd.kind) != "clay":
			continue
		anzahl += 1
		var xf: Transform3D = world._node_xf(nd)
		for stufe in BiProps.STUFEN:
			var ecken: PackedVector3Array = BiProps.mesh("clay", stufe, world.node_variant(nd)).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for e in ecken:
				var p := xf * e
				var luft: float = p.y - world.ground(p.x, p.z)
				if e.y == BiProps.GRUBE_SOCKEL:
					rand = maxf(rand, luft)
				elif Vector2(e.x, e.z).length() < BiProps.GRUBE_RADIUS:
					frei = minf(frei, luft)
	print("  Lehmgruben: %d, frei %.3f, Rand %.3f" % [anzahl, frei, rand])
	check(anzahl > 0 and frei > 0.0, "Lehmgruben: kein Gelände im Grubenboden (%d Gruben, knappste Stelle %.3f m)" % [anzahl, frei])
	check(is_finite(rand) and rand < 0.0, "Lehmgruben: der Rand schwebt nirgends (höchste Stelle %.3f m)" % rand)


## Aus der Einheitsform abgeleitete Kästen und Zylinder sind Zahl für Zahl die von Godot (ändert Godot seine Formen,
## fällt es hier auf). Zweimal gelesen, damit auch die gemerkte Form geprüft ist.
func _grundformen() -> void:
	var formen: Array = []
	for i in 24:
		var c := CylinderMesh.new()
		c.top_radius = 0.0 if i % 4 == 0 else 0.13 + i * 0.07
		c.bottom_radius = 0.0 if i % 7 == 3 else 0.31 + i * 0.03
		c.height = 0.17 + i * 0.11
		c.radial_segments = 3 + i % 6
		c.rings = i % 3
		c.cap_top = i % 2 == 0
		c.cap_bottom = i % 5 < 3
		var b := BoxMesh.new()
		b.size = Vector3(0.1 + i * 0.07, 0.3 + i * 0.013, 0.9 - i * 0.03)
		var s := SphereMesh.new()
		s.radius = 0.2 + i * 0.05
		s.height = 0.3 + i * 0.09
		s.radial_segments = 4 + i % 5
		s.rings = 1 + i % 4
		formen.append_array([c, b, s])
	var gleich := true
	for lauf in 2:
		for m: PrimitiveMesh in formen:
			var soll := m.surface_get_arrays(0)
			var ist := Grundform.arrays(m)
			gleich = gleich and not (soll[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty() \
				and ist[Mesh.ARRAY_VERTEX] == soll[Mesh.ARRAY_VERTEX] and ist[Mesh.ARRAY_INDEX] == soll[Mesh.ARRAY_INDEX]
	check(gleich, "Grundformen: dieselben Ecken wie aus Godot")
