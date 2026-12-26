extends Node3D
## Aufbau-Inhalt, Gebäude: Demo. Alle Gebäude in einer Reihe, je Gebäude drei Bau-Zustände hintereinander
## (vorn Grundriss, Mitte halbfertig, hinten fertig), daneben die vier Völker im Vergleich und der Höhen-Schnitt.
## Tasten 1–9 wechseln die Ansicht, Pfeil links/rechts blättert durch alle.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://scenes/aufbau/demo_gebaeude.tscn
## Vorschaubilder (Beschriftung als Streifen unter dem Bild): … --resolution 1600x900 -- --shots=<ordner>
## Ein Bild je Gebäude (fertig, schräg von vorn): … -- --einzeln=<ordner> [--typen=kornspeicher,ziegelei] [--nah=0.5]

const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")

const REIHE := 12.0
const GRUPPEN: Array = [
	["dorf", "Dorf", ["dorfplatz", "huette", "wohnhaus_mittel", "wohnhaus_gross", "lager"]],  # i18n: aus
	["arbeit", "Arbeit", ["holzfaeller", "bergwerk", "lehmhuette", "acker", "pferch"]],  # i18n: aus
	["militaer", "Militär", ["schmiede", "kaserne", "wachturm", "palisade", "palisadentor"]],  # i18n: aus
	["mauern", "Mauern und Türme", ["steinmauer", "steinmauertor", "steinturm", "eckturm"]],  # i18n: aus
	["neudorf", "Markt und Dorf", ["markt", "brunnen", "werkstatt", "taverne"]],  # i18n: aus
	["runde3", "Speicher, Jagd, Ziegel und Heilung", ["kornspeicher", "jaegerhuette", "ziegelei", "heilerhaus"]],  # i18n: aus
	["runde4", "Wohnen und Dorfleben", ["bauernkate", "reihenhaus", "stadthaus", "rundhaus", "herrenhaus", "speicherhaus", "backhaus"]],  # i18n: aus
	["runde5", "Handwerk", ["koehlerei", "imkerei", "weberei", "toepferei", "steinmetz", "saegewerk", "raeucherhaus", "gerberei", "brauerei"]],  # i18n: aus
	["runde6", "Wehr und Waffen", ["uebungsplatz", "bogenturm", "schildmacherei", "waffenkammer", "signalturm", "reiterstall", "zeughaus"]],  # i18n: aus
	["runde7", "Bürger, Prunk und Zier", ["kraeutergarten", "marktsaeule", "torbogen", "kapelle", "goepel", "buehne", "zunfthaus", "badehaus", "denkmal", "gildenhalle"]],  # i18n: aus
	["wahrzeichen", "Wahrzeichen", ["wahrzeichen_handelsliga", "wahrzeichen_bergvolk", "wahrzeichen_waldlaeufer", "wahrzeichen_seefahrerbund"]],  # i18n: aus
]
const DORF: Array[String] = ["huette", "wohnhaus_mittel", "lager", "schmiede", "wachturm"]

## Ansichten: {id, titel, text, mitte, breite}.
var ansichten: Array = []
## Alle gezeigten Gebäude (für den Test).
var gebaeude: Array[MeshInstance3D] = []
var kamera: Camera3D
var _schnitt_mats: Array = []
## Typ -> x in der Reihe (für die Einzelbilder).
var _orte := {}
## Einzelbilder: Abstand der Kamera als Anteil (0.5 = doppelt so nah).
var _nah := 1.0
var _zeit := 0.0
var _ansicht := 0


func _ready() -> void:
	_licht()
	_boden()
	_reihe()
	_voelker()
	_schnitt()
	kamera = Camera3D.new()
	kamera.fov = 32.0
	kamera.far = 600.0
	add_child(kamera)
	zeige(0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_bilder.call_deferred(a.get_slice("=", 1))
		elif a.begins_with("--einzeln="):
			var typen: Array = []
			for t in OS.get_cmdline_user_args():
				if t.begins_with("--typen="):
					typen = Array(t.get_slice("=", 1).split(","))
				elif t.begins_with("--nah="):
					_nah = float(t.get_slice("=", 1))
			_einzelbilder.call_deferred(a.get_slice("=", 1), typen)


func _process(delta: float) -> void:
	# Der Schnitt läuft in der Demo hin und her: das Gebäude wächst aus dem Boden.
	_zeit += delta
	for e in _schnitt_mats:
		if e.fest < 0.0:
			(e.mat as ShaderMaterial).set_shader_parameter("cut", e.hoehe * (0.5 - 0.5 * cos(_zeit * 0.8)))


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if k.keycode >= KEY_1 and k.keycode <= KEY_9 and k.keycode < KEY_1 + ansichten.size():
		zeige(k.keycode - KEY_1)
	elif k.keycode == KEY_RIGHT:
		zeige((_ansicht + 1) % ansichten.size())
	elif k.keycode == KEY_LEFT:
		zeige((_ansicht + ansichten.size() - 1) % ansichten.size())


func farbe(volk: String) -> Color:
	return Gebaeude.VOELKER[volk]


func _licht() -> void:
	# Licht und Himmel wie im Dorf (d_world.gd): warmes, gedämpftes Licht, Sättigung 0,82.
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#8db3cf")
	sky_mat.sky_horizon_color = Color("#f2e0c6")
	sky_mat.ground_horizon_color = Color("#e3d6b8")
	sky_mat.ground_bottom_color = Color("#6f8356")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_color = Color("#f6e4cc")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.06
	env.fog_enabled = true
	env.fog_light_color = Color("#efdcc4")
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd3a3")
	sun.light_energy = 2.15
	sun.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	sun.shadow_blur = 2.5
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 160.0
	sun.rotation_degrees = Vector3(-34, -55, 0)
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#bccbdb")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	add_child(fill)


func _boden() -> void:
	var plane := PlaneMesh.new()
	# Die Reihe ist lang geworden: Der Boden reicht weit über sie hinaus.
	plane.size = Vector2(4000, 1200)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a3b877")
	mat.roughness = 1.0
	mi.material_override = mat
	add_child(mi)


## Maßfigur: ein Insulaner von 1,8 Höhe, nur zum Größenvergleich.
func _figur(col: Color) -> Mesh:
	var b := Kit.new(Gebaeude.stil(col), 2)
	for sx in [-0.14, 0.14]:
		b.kasten(Vector3(0.2, 0.75, 0.22), sx, 0.38, 0, Color("#5d4a3a"))
	b.walze(0.24, 0.36, 0.7, 0, 1.05, 0, Color("#efe4c8"), 6)
	b.walze(0.33, 0.36, 0.14, 0, 0.8, 0, col, 6)
	b.kugel(0.24, 0, 1.56, 0, Color("#d9a583"))
	b.walze(0.0, 0.34, 0.3, 0, 1.88, 0, col, 6)
	return b.mesh()


func _stelle(typ: String, col: Color, stufe: int, pos: Vector3) -> MeshInstance3D:
	var mi := Gebaeude.knoten(typ, col, stufe)
	mi.position = pos
	mi.name = "%s_%d_%d" % [typ, stufe, gebaeude.size()]  # i18n: aus
	add_child(mi)
	gebaeude.append(mi)
	return mi


func _schild(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.pixel_size = 0.012
	l.modulate = Color("#4a3a2c")
	l.outline_modulate = Color("#f3e7cc")
	l.outline_size = 14
	l.position = pos
	add_child(l)


## Die Reihe: alle Gebäude nebeneinander, die drei Bau-Zustände hintereinander.
func _reihe() -> void:
	var x := 0.0
	var volk_i := 0
	for g in GRUPPEN:
		var start := x
		for typ in g[2]:
			var r := Gebaeude.radius(typ)
			x += r + 1.2
			_orte[typ] = x
			var col: Color = farbe(str(typ).trim_prefix("wahrzeichen_")) if str(typ).begins_with("wahrzeichen_") else Gebaeude.VOELKER.values()[volk_i % 4]
			for stufe in 3:
				_stelle(typ, col, stufe, Vector3(x, 0, (1 - stufe) * REIHE))
			var fig := MeshInstance3D.new()
			fig.mesh = _figur(col)
			fig.material_override = Gebaeude.material()
			fig.position = Vector3(x + r * 0.75, 0, -REIHE + r + 0.8)
			add_child(fig)
			_schild(Gebaeude.name_von(typ), Vector3(x, 0.5, REIHE + r * 0.6 + 1.6))
			x += r + 1.2
			volk_i += 1
		ansichten.append({"id": g[0], "titel": g[1], "text": "%s  ·  vorn Grundriss, Mitte halbfertig, hinten fertig" % g[1], "mitte": Vector3((start + x) * 0.5, 0, 0), "breite": x - start, "tiefe": REIHE * 2.0 + 14.0})  # i18n: aus
		x += 14.0


## Vier kleine Dörfer, je Volk eine Reihe: derselbe Bau, andere Dachfarbe, Holz und Putz.
func _voelker() -> void:
	var z0 := -260.0
	var breite := 0.0
	var row := 0
	for volk in Gebaeude.VOELKER:
		var x := 0.0
		for typ in DORF:
			var r := Gebaeude.radius(typ)
			x += r + 0.8
			_stelle(typ, farbe(volk), 2, Vector3(x, 0, z0 + row * 9.0))
			x += r + 0.8
		breite = x
		row += 1
	ansichten.append({"id": "voelker", "titel": "Völker", "text": "Je Volk eine Reihe (von hinten: Handelsliga, Bergvolk, Waldläufer, Seefahrerbund): gleiche Bauten, eigenes Dach, Holz und Putz", "mitte": Vector3(breite * 0.5, 0, z0 + 13.5), "breite": breite, "tiefe": 40.0})  # i18n: aus


## Höhen-Schnitt: dasselbe fertige Mesh, Uniform „cut“ bei 25 %, 50 %, 75 % – und eines, das laufend wächst.
func _schnitt() -> void:
	var z0 := -400.0
	var col := farbe("seefahrerbund")
	var x := 0.0
	for k in 5:
		var typ := "kaserne" if k < 4 else "wahrzeichen"
		var r := Gebaeude.radius(typ)
		x += r + 1.0
		var mi := _stelle(typ, col, 2, Vector3(x, 0, z0))
		var fest := [0.25, 0.5, 0.75, 1.0, -1.0][k] as float
		var h := Gebaeude.hoehe(typ, col)
		var mat := Gebaeude.material_schnitt(h * maxf(fest, 0.0))
		mi.material_override = mat
		_schnitt_mats.append({"mat": mat, "hoehe": h, "fest": fest})
		x += r + 1.0
	ansichten.append({"id": "schnitt", "titel": "Schnitt", "text": "Höhen-Schnitt (cut): Kaserne bei 25 %, 50 %, 75 %, 100 %  ·  rechts ein Wahrzeichen, das aus dem Boden wächst", "mitte": Vector3(x * 0.5, 0, z0), "breite": x, "tiefe": 16.0})  # i18n: aus


func zeige(i: int) -> void:
	_ansicht = i
	var a: Dictionary = ansichten[i]
	_blick(a.mitte, float(a.breite), float(a.tiefe))


func _blick(mitte: Vector3, breite: float, tiefe: float, dreh := 0.0, hoch := 2.2, neigung := 38.0, abstand := 0.0) -> void:
	var seite := float(get_viewport().get_visible_rect().size.x) / maxf(1.0, get_viewport().get_visible_rect().size.y)
	var t := tan(deg_to_rad(kamera.fov * 0.5))
	# Breite und Tiefe müssen ins Bild: Am Boden ist bei 38° Neigung etwa 2·t/sin(38°) mal der Abstand zu sehen.
	var dist := maxf((breite * 0.5 + 1.5) / (t * seite), tiefe * 1.3 * sin(deg_to_rad(neigung)) / (2.0 * t))
	if abstand > 0.0:
		dist = abstand
	var ziel: Vector3 = mitte + Vector3(0, hoch, 0)
	var richtung := Vector3(0, sin(deg_to_rad(neigung)), cos(deg_to_rad(neigung))).rotated(Vector3.UP, dreh)
	kamera.position = ziel + richtung * dist
	kamera.look_at(ziel)


# --- Vorschaubilder ---------------------------------------------------------------

func _streifen(text: String, breite: int) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(breite, 56)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color("#f3e7cc")
	bg.size = vp.size
	vp.add_child(bg)
	var l := Label.new()
	l.text = text
	l.size = vp.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color("#4a3a2c"))
	vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


## Das Bild im Fenster mit der Beschriftung als Streifen darunter speichern.
func _speichern(pfad: String, text: String) -> void:
	for f in 6:
		await RenderingServer.frame_post_draw
	var bild := get_viewport().get_texture().get_image()
	var unten: Image = await _streifen(text, bild.get_width())
	var out := Image.create(bild.get_width(), bild.get_height() + unten.get_height(), false, Image.FORMAT_RGBA8)
	bild.convert(Image.FORMAT_RGBA8)
	unten.convert(Image.FORMAT_RGBA8)
	out.blit_rect(bild, Rect2i(Vector2i.ZERO, bild.get_size()), Vector2i.ZERO)
	out.blit_rect(unten, Rect2i(Vector2i.ZERO, unten.get_size()), Vector2i(0, bild.get_height()))
	out.save_png(pfad)


func _bilder(ordner: String) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	for e in _schnitt_mats:
		if e.fest < 0.0:
			e.fest = 0.6
			(e.mat as ShaderMaterial).set_shader_parameter("cut", e.hoehe * 0.6)
	for i in ansichten.size():
		zeige(i)
		await _speichern("%s/gebaeude_%d_%s.png" % [ordner, i + 1, ansichten[i].id], ansichten[i].text)
	get_tree().quit()


## Ein Bild je Gebäude: der fertige Bau schräg von vorn, mit Maßfigur.
func _einzelbilder(ordner: String, typen: Array) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	if typen.is_empty():
		typen = _orte.keys()
	for typ in typen:
		if not _orte.has(typ):
			continue
		var r := Gebaeude.radius(typ)
		var mesh := Gebaeude.mesh_stufe(typ, Gebaeude.VOELKER.handelsliga, 2) as ArrayMesh
		var hoch := Gebaeude.hoehe(typ, Gebaeude.VOELKER.handelsliga)
		# Die ganze Kugel um den Bau muss ins Bild.
		var kugel := Vector2(r + 0.6, hoch * 0.5).length()
		_blick(Vector3(_orte[typ], 0, -REIHE), 0.0, 0.0, 0.55, hoch * 0.45, 24.0, _nah * kugel / sin(deg_to_rad(kamera.fov * 0.5)))
		await _speichern("%s/%s.png" % [ordner, typ], "%s  ·  %d Dreiecke" % [Gebaeude.name_von(typ), mesh.surface_get_array_len(0) / 3])  # i18n: aus
	get_tree().quit()
