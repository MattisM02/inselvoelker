extends Control
## Vorschau der Anführer: alle vier Helden nebeneinander, dazu ein Wächter und ein Insulaner als Maßstab.
## Die Beschriftung steht als Streifen unter dem Bild.
##
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_helden.tscn
## Tasten: Pfeil links/rechts = Tätigkeit wechseln, Leertaste = anhalten, Esc = beenden.
## Standbilder: … res://scenes/aufbau/demo_helden.tscn -- --bilder=<ordner>
##   legt Bildnisse (vorn, hinten, im Vergleich), Nahaufnahmen und Kontaktbögen mit allen Tätigkeiten in sechs
##   Phasen ab. Mit --nur=nah nur die Nahaufnahmen.

const Held = preload("res://scripts/aufbau/inhalt/helden/held.gd")
const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const FARBEN := {
	"handelsliga": Color("#E07A2E"), "bergvolk": Color("#76132F"),
	"waldlaeufer": Color("#FFAEC9"), "seefahrerbund": Color("#2F62AE"),
}
const VOLK_TITEL := {
	"bergvolk": "Bergvolk", "handelsliga": "Handelsliga", "waldlaeufer": "Waldläufer", "seefahrerbund": "Seefahrerbund",  # i18n: aus
}
const REIHE: Array = ["wache", "marsch", "waffe_tragen", "ueben", "angriff", "block", "jubeln", "winken", "gehen", "laufen", "warten", "umsehen"]
const TITEL := {
	"wache": "Wache stehen", "marsch": "Marschieren", "waffe_tragen": "Waffe tragen", "ueben": "Üben", "angriff": "Angriff",  # i18n: aus
	"block": "Block", "jubeln": "Jubeln", "winken": "Winken", "gehen": "Gehen", "laufen": "Laufen", "warten": "Warten", "umsehen": "Umsehen",  # i18n: aus
}
const GEHER: Array = ["marsch", "waffe_tragen", "gehen", "laufen"]
const STREIFEN := 56.0
const MEADOW := Color("#9db772")
const MAX := 8

var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _mm: Dictionary = {}
var _nr := -1
var _zeit := 0.0
var _halt := false
var _bilder := ""
var _nur := ""
var _nah_y := 1.0
var _nah_abstand := 4.4
var _nah_gier := -0.8
var _takt: Array = []
var _stand: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--nahblick="):
			var t := a.get_slice("=", 1).split(",")
			_nah_y = float(t[0])
			_nah_abstand = float(t[1])
			_nah_gier = float(t[2])
		elif a.begins_with("--nur="):
			_nur = a.get_slice("=", 1)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_baue_rahmen()
	_baue_welt()
	_zeige(0)
	if _bilder != "":
		_fotos.call_deferred()


# --- Aufbau -------------------------------------------------------------------------

func _baue_rahmen() -> void:
	var halter := SubViewportContainer.new()
	halter.name = "Bild"  # i18n: aus
	halter.stretch = true
	halter.set_anchors_preset(Control.PRESET_FULL_RECT)
	halter.offset_bottom = -STREIFEN
	halter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(halter)
	_welt = SubViewport.new()
	_welt.name = "Welt"  # i18n: aus
	_welt.msaa_3d = Viewport.MSAA_4X
	_welt.own_world_3d = true
	halter.add_child(_welt)
	var band := ColorRect.new()
	band.name = "Streifen"  # i18n: aus
	band.color = Color("#1b150e")
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -STREIFEN
	add_child(band)
	_text = Label.new()
	_text.name = "Beschriftung"  # i18n: aus
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_color_override("font_color", Color("#ecd08f"))
	_text.add_theme_font_size_override("font_size", 22)
	_text.clip_text = true
	band.add_child(_text)


func _baue_welt() -> void:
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
	var we := WorldEnvironment.new()
	we.environment = env
	_welt.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd3a3")
	sun.light_energy = 2.15
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-34, -35, 0)
	_welt.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#bccbdb")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	_welt.add_child(fill)
	var boden := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 60)
	boden.mesh = pm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = MEADOW
	bm.roughness = 1.0
	boden.material_override = bm
	_welt.add_child(boden)
	_kamera = Camera3D.new()
	_kamera.fov = 32.0
	_welt.add_child(_kamera)
	_blick(Vector3(0, 1.0, 0), 11.0, 12.0, 0.0)
	# je Held ein MultiMesh mit MAX Plätzen; Wächter (Maßstab) und Insulaner dazu
	var mat := Held.material()
	for volk in Held.VOELKER:
		_mm[volk] = _neues_mm(Held.mesh(volk, FARBEN[volk]), mat)
	_mm["waechter"] = _neues_mm(FigNetz.waechter(FARBEN["bergvolk"], "triangle"), mat)
	_mm["insulaner"] = _neues_mm(FigNetz.insulaner(FARBEN["bergvolk"], "triangle"), mat)
	for i in MAX:
		_takt.append(0.0)


func _neues_mm(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 8, 80))
	_welt.add_child(mi)
	return mm


func _blick(ziel: Vector3, abstand: float, neigung: float, gier: float) -> void:
	var n := deg_to_rad(neigung)
	var g := deg_to_rad(gier)
	_kamera.position = ziel + Vector3(sin(g) * cos(n), sin(n), cos(g) * cos(n)) * abstand
	_kamera.look_at(ziel)


## Setzt Instanz i des Meshes `wer` an den Ort, mit Tätigkeit und Takt (in Phasen 0..1).
func _setze(wer: String, i: int, ort: Vector3, gier: float, nr: int, phase: float, skala := 1.0) -> void:
	var mm: MultiMesh = _mm[wer]
	if mm.visible_instance_count <= i:
		mm.visible_instance_count = i + 1
	mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, gier, 0)).scaled(Vector3.ONE * skala), ort))
	mm.set_instance_custom_data(i, Color(fposmod(phase, 1.0) * TAU, nr, 0.0, 0.0))


func _leere() -> void:
	for wer in _mm:
		(_mm[wer] as MultiMesh).visible_instance_count = 0


# --- Live ---------------------------------------------------------------------------

func _zeige(i: int) -> void:
	_nr = posmod(i, REIHE.size())
	_zeit = 0.0
	_stand = []
	var name: String = REIHE[_nr]
	_text.text = "%s  ·  %s" % [TITEL[name], "  ·  ".join(Held.VOELKER.map(func(v): return "%s: %s" % [VOLK_TITEL[v], Held.name_vorschlag(v)]))]  # i18n: aus


func _process(delta: float) -> void:
	if _bilder != "" or _halt:
		return
	_zeit += delta
	if _zeit >= 4.5:
		_zeige(_nr + 1)
	var name: String = REIHE[_nr]
	var nr: int = Held.TAETIGKEITEN[name]
	_leere()
	var gehend := name in GEHER
	for k in Held.VOELKER.size():
		var volk: String = Held.VOELKER[k]
		var mitte := Vector3((float(k) - 1.5) * 3.3, 0, 0)
		var ort := mitte
		var gier := 0.35 * (1.0 if k % 2 == 0 else -1.0)
		var takt: float = _takt[k]
		if gehend:
			var w := _zeit * (0.45 + 0.06 * float(k))
			ort = mitte + Vector3(cos(w), 0, sin(w)) * 0.9
			gier = -w
			var v := 1.6 if name != "laufen" else 3.2
			takt += v * delta / (float(P.SCHRITT[nr]) * Held.GROESSE) * TAU
		else:
			takt += float(P.TEMPO[nr]) * delta
		_takt[k] = fposmod(takt, TAU)
		_setze(volk, 0, ort, gier, nr, _takt[k] / TAU, Held.GROESSE)
	# Maßstab hinten rechts: Wächter und Insulaner
	_setze("waechter", 0, Vector3(6.0, 0, -2.2), -0.5, P.WACHE, _takt[0] / TAU)
	_setze("insulaner", 0, Vector3(7.2, 0, -2.2), -0.7, P.WARTEN, _takt[1] / TAU)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_RIGHT:
				_zeige(_nr + 1)
			KEY_LEFT:
				_zeige(_nr - 1)
			KEY_SPACE:
				_halt = not _halt
			KEY_ESCAPE:
				get_tree().quit()


# --- Standbilder --------------------------------------------------------------------

func _warte(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(datei: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_bilder.path_join(datei + ".png"))


func _reihe_helden(gier: float, nr: int, phase: float) -> void:
	_leere()
	for k in Held.VOELKER.size():
		_setze(Held.VOELKER[k], 0, Vector3((float(k) - 1.5) * 2.3, 0, 0), gier, nr, phase, Held.GROESSE)


func _fotos() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("demo_helden: --bilder braucht ein Fenster")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_bilder)
	await _warte(0.6)
	var namen := "  ·  ".join(Held.VOELKER.map(func(v): return Held.name_vorschlag(v)))  # i18n: aus
	# Bildnisse: vorn, hinten, schräg
	var ansichten := [["vorn", 0.0, "Vorn"], ["hinten", PI, "Hinten"], ["seite", PI * 0.5, "Seite"]]  # i18n: aus
	for a in ansichten:
		if _nur == "nah":
			break
		_reihe_helden(float(a[1]), P.WACHE, 0.0)
		_blick(Vector3(0, 1.05, 0), 8.4, 9.0, 0.0)
		_text.text = "%s  ·  %s" % [a[2], namen]  # i18n: aus
		await _warte(0.5)
		await _foto("bildnis_" + str(a[0]))
	# Nahaufnahmen: je Held vorn und von schräg hinten
	for volk in Held.VOELKER:
		for a in [["nah", _nah_gier, "Nah"], ["nah_hinten", PI - 0.6, "Nah, von hinten"]]:  # i18n: aus
			_leere()
			_setze(volk, 0, Vector3.ZERO, float(a[1]), P.WACHE, 0.0, Held.GROESSE)
			_blick(Vector3(0, _nah_y, 0), _nah_abstand, 8.0, 0.0)
			_text.text = "%s  ·  %s (%s)" % [a[2], Held.name_vorschlag(volk), VOLK_TITEL[volk]]  # i18n: aus
			await _warte(0.4)
			await _foto("%s_%s" % [a[0], volk])
	if _nur == "nah":
		get_tree().quit()
		return
	# Vergleich: Held, Wächter, Insulaner je Volk-Mesh nebeneinander (Bergvolk-Maßstab)
	_leere()
	_setze("bergvolk", 0, Vector3(-1.8, 0, 0), 0.3, P.WACHE, 0.0, Held.GROESSE)
	_setze("waechter", 0, Vector3(0.0, 0, 0), 0.0, P.WACHE, 0.0)
	_setze("insulaner", 0, Vector3(1.8, 0, 0), -0.3, P.WARTEN, 0.0)
	_blick(Vector3(0, 0.95, 0), 7.0, 8.0, 0.0)
	_text.text = "Größenvergleich: Held (Bergvolk)  ·  Wächter  ·  Insulaner"  # i18n: aus
	await _warte(0.5)
	await _foto("vergleich")
	# Kontaktbögen: je Tätigkeit vier Reihen (Völker) mit sechs Phasen
	for name in REIHE:
		var nr: int = Held.TAETIGKEITEN[name]
		_leere()
		for k in Held.VOELKER.size():
			for s in 6:
				var mm: MultiMesh = _mm[Held.VOELKER[k]]
				mm.visible_instance_count = 6
				mm.set_instance_transform(s, Transform3D(Basis.from_euler(Vector3(0, 0.5, 0)).scaled(Vector3.ONE * Held.GROESSE), Vector3(-5.0 + s * 2.0, 0, -3.0 + k * 2.6)))
				mm.set_instance_custom_data(s, Color(TAU * float(s) / 6.0, nr, 0.0, 0.0))
		_blick(Vector3(0, 0.6, 0.8), 18.5, 34.0, 0.0)
		_text.text = "%s  ·  sechs Phasen  ·  hinten nach vorn: Berg, Handel, Wald, See" % TITEL[name]  # i18n: aus
		await _warte(0.5)
		await _foto("bogen_" + name)
	get_tree().quit()
