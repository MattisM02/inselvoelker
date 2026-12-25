extends Control
## Vorschau der drei Truppen (Bogenschütze, Speerträger, Späher) in allen vier Völkern. Die Beschriftung steht
## als Streifen unter dem Bild.
##
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_truppen.tscn
##   Die Truppen führen ihre Tätigkeiten nacheinander vor; Pfeil links/rechts wechselt, Esc beendet.
## Standbilder: … res://scenes/aufbau/demo_truppen.tscn -- --bilder=<ordner>
##   Übersicht von vorn und hinten, Nahaufnahme je Truppe, jede Tätigkeit in acht Phasen.
## Film: … --write-movie <datei.avi> --fixed-fps 30 res://scenes/aufbau/demo_truppen.tscn -- --film
##   je Truppe eine Drehung und ihre Bewegungen, endet von selbst. Mit --film=<key> nur eine Truppe.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigTruppen = preload("res://scripts/aufbau/inhalt/figuren/fig_truppen.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const STREIFEN := 56.0
const WIESE := Color("#9db772")
const HIMMEL := Color("#dfe6d8")
const VOELKER: Array = [
	["Handelsliga", Color("#E07A2E"), "circle"], ["Bergvolk", Color("#76132F"), "triangle"],  # i18n: aus
	["Waldläufer", Color("#FEABD8"), "diamond"], ["Seefahrerbund", Color("#2F62AE"), "square"],  # i18n: aus
]
## Was jede Truppe vorführt: [Tätigkeit, Titel].
const SCHAU := {
	"bogenschuetze": [[P.WARTEN, "wartet"], [P.BOGEN, "schießt"], [P.GEHEN, "geht"], [P.LAUFEN, "läuft"], [P.UMSEHEN, "sieht sich um"]],  # i18n: aus
	"speertraeger": [[P.WACHE, "steht Wache"], [P.ANGRIFF, "greift an"], [P.BLOCK, "wehrt ab"], [P.MARSCH, "marschiert"], [P.UEBEN, "übt"]],  # i18n: aus
	"spaeher": [[P.UMSEHEN, "sieht sich um"], [P.SPAEHEN, "späht"], [P.HORN, "gibt das Hornsignal"], [P.LAUFEN, "läuft"], [P.GEHEN, "geht"]],  # i18n: aus
}

## Alle Figuren der Bühne: {mm, ort, gier, nr, takt, keim, alt, blend}.
var figuren: Array = []
var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _buehne: Node3D
var _bilder := ""
var _film := ""
var _stufe := 0
var _zeit := 0.0
var _dreh := 0.0
var _von_hand := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a == "--film":
			_film = "alle"
		elif a.begins_with("--film="):
			_film = a.get_slice("=", 1)
	_rahmen()
	zeige(0)
	if _bilder != "":
		_boegen.call_deferred()
	elif _film != "":
		_filmen.call_deferred()


# --- Aufbau -------------------------------------------------------------------------

func _rahmen() -> void:
	var halter := SubViewportContainer.new()
	halter.name = "Bild"  # i18n: aus
	halter.stretch = true
	halter.set_anchors_preset(Control.PRESET_FULL_RECT)
	halter.offset_bottom = -STREIFEN
	add_child(halter)
	_welt = SubViewport.new()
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
	_text.add_theme_font_size_override("font_size", 22)  # i18n: aus
	_text.add_theme_color_override("font_color", Color("#f3e9d2"))  # i18n: aus
	band.add_child(_text)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = HIMMEL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfd6e6")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	var we := WorldEnvironment.new()
	we.environment = env
	_welt.add_child(we)
	var sonne := DirectionalLight3D.new()
	sonne.light_color = Color("#ffe9c4")
	sonne.light_energy = 1.25
	sonne.shadow_enabled = true
	sonne.rotation = Vector3(-0.85, -2.5, 0)
	_welt.add_child(sonne)
	var boden := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	boden.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WIESE
	mat.roughness = 1.0
	# Ohne Glanz: sonst hellt die Wiese auf, wenn die Kamera gegen die Sonne schaut.
	mat.metallic_specular = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	boden.material_override = mat
	_welt.add_child(boden)
	_kamera = Camera3D.new()
	_kamera.fov = 30.0
	_welt.add_child(_kamera)
	_buehne = Node3D.new()
	_welt.add_child(_buehne)


func _leeren() -> void:
	for k in _buehne.get_children():
		k.queue_free()
	figuren.clear()


## Eine Figur auf die Bühne: ein eigenes MultiMesh mit einer Instanz (INSTANCE_CUSTOM wie im Spiel).
func _figur(mesh: Mesh, ort: Vector3, gier: float, nr: int, phase: float, keim: float) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = FigRig.material(P.rig())
	_buehne.add_child(mi)
	var f := {"mm": mm, "ort": ort, "gier": gier, "nr": nr, "takt": phase * TAU, "keim": keim, "weg": Vector3.ZERO, "gang": 0.0, "alt": nr, "blend": 0.0}
	figuren.append(f)
	_stelle(f)
	return f


func _stelle(f: Dictionary) -> void:
	var mm: MultiMesh = f.mm
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(f.gier)), (f.ort as Vector3) + (f.weg as Vector3)))
	mm.set_instance_custom_data(0, Color(fposmod(float(f.takt), TAU), int(f.nr), float(f.keim), int(f.alt) + clampf(float(f.blend), 0.0, 0.99)))


func _blick(ziel: Vector3, abstand: float, hoch: float, seite: float) -> void:
	var richtung := Vector3(sin(seite), 0, cos(seite)) * cos(hoch) + Vector3(0, sin(hoch), 0)
	_kamera.position = ziel + richtung * abstand
	_kamera.look_at(ziel, Vector3.UP)


## Die Figuren um dt weiterbewegen (Gang nach dem Weg getaktet, sonst nach P.TEMPO).
func schritt(dt: float) -> void:
	for f in figuren:
		var nr := int(f.nr)
		if float(f.gang) > 0.0 and P.SCHRITT.has(nr):
			var weit := float(f.gang) * dt
			var vor := Basis(Vector3.UP, float(f.gier)) * Vector3(0, 0, weit)
			f.weg = (f.weg as Vector3) + vor
			if (f.weg as Vector3).length() > 4.0:
				f.weg = -(f.weg as Vector3)
			f.takt = float(f.takt) + weit / float(P.SCHRITT[nr]) * TAU
		else:
			f.takt = float(f.takt) + float(P.TEMPO[nr]) * dt
		f.blend = maxf(0.0, float(f.blend) - dt * 4.0)
		_stelle(f)


# --- Vorschau im Fenster ------------------------------------------------------------

## Bühne der Vorschau: je Volk die drei Truppen nebeneinander; stufe wählt, was sie vorführen.
func zeige(stufe: int) -> void:
	_stufe = posmod(stufe, 5)
	_zeit = 0.0
	if figuren.size() != 12:
		_leeren()
		for i in VOELKER.size():
			var v: Array = VOELKER[i]
			for k in FigTruppen.KEYS.size():
				var f := _figur(FigNetz.truppe(FigTruppen.KEYS[k], v[1], v[2]), Vector3((k - 1) * 2.6 + (i - 1.5) * 0.55, 0, (i - 1.5) * 1.5), 0.0, 0, 0.13 * i, 0.0 if i == 0 else 0.13 + 0.21 * i)
				f["key"] = FigTruppen.KEYS[k]
	var teile: Array = []
	for f in figuren:
		var e: Array = SCHAU[f.key][_stufe]
		f.alt = int(f.nr)
		f.blend = 0.99 if int(e[0]) != int(f.nr) else 0.0
		f.nr = int(e[0])
		f.weg = Vector3.ZERO
		f.gang = 1.5 if int(e[0]) == P.GEHEN else (3.4 if int(e[0]) == P.LAUFEN else (1.3 if P.SCHRITT.has(int(e[0])) else 0.0))
		f.gier = PI * 0.5 if float(f.gang) > 0.0 else 0.35
		var satz := "%s %s" % [FigTruppen.NAMEN[f.key], e[1]]
		if satz not in teile:
			teile.append(satz)
		_stelle(f)
	_text.text = " · ".join(teile)
	_blick(Vector3(0, 0.85, 0), 15.0, 0.2, 0.5 + _dreh)


func _process(delta: float) -> void:
	if _bilder != "" or _film != "":
		return
	schritt(delta)
	_zeit += delta
	_dreh += delta * 0.06
	_blick(Vector3(0, 0.85, 0), 15.0, 0.2, 0.5 + _dreh)
	if not _von_hand and _zeit > 6.0:
		zeige(_stufe + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var taste := event as InputEventKey
	if taste == null or not taste.pressed:
		return
	match taste.keycode:
		KEY_RIGHT:
			_von_hand = true
			zeige(_stufe + 1)
		KEY_LEFT:
			_von_hand = true
			zeige(_stufe - 1)
		KEY_ESCAPE:
			get_tree().quit()


# --- Standbilder --------------------------------------------------------------------

func _foto(datei: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_bilder.path_join(datei + ".png"))


func _reihe(nr_je_key: Dictionary, gier: float) -> void:
	_leeren()
	for i in VOELKER.size():
		var v: Array = VOELKER[i]
		for k in FigTruppen.KEYS.size():
			var key: String = FigTruppen.KEYS[k]
			_figur(FigNetz.truppe(key, v[1], v[2]), Vector3((i - 1.5) * 3.3 + (k - 1) * 0.95, 0, 0.25 * absf(k - 1.0)), gier + (1 - k) * 0.2, int(nr_je_key[key]), 0.1, 0.0)


func _boegen() -> void:
	DirAccess.make_dir_recursive_absolute(_bilder)
	var stand := {"bogenschuetze": P.WARTEN, "speertraeger": P.WACHE, "spaeher": P.WARTEN}
	_reihe(stand, 0.0)
	_blick(Vector3(0, 0.95, 0), 15.5, 0.1, 0.12)
	_text.text = "Truppen je Volk: Bogenschütze · Speerträger · Späher (Handelsliga, Bergvolk, Waldläufer, Seefahrerbund)"  # i18n: aus
	await _foto("truppen_00_voelker")  # i18n: aus
	_reihe(stand, PI)
	_text.text = "Truppen von hinten: Köcher, Schild und Umhang"  # i18n: aus
	await _foto("truppen_01_hinten")  # i18n: aus
	for k in FigTruppen.KEYS.size():
		var key: String = FigTruppen.KEYS[k]
		# Nahaufnahme: vier Ansichten derselben Figur.
		_leeren()
		var v: Array = VOELKER[(k + 3) % 4]
		for i in 4:
			_figur(FigNetz.truppe(key, v[1], v[2]), Vector3((i - 1.5) * 1.5, 0, 0), [0.35, -0.9, PI, 1.9][i], int(stand[key]), 0.1, 0.0)
		_blick(Vector3(0, 0.95, 0), 7.6, 0.08, 0.0)
		_text.text = "%s (%s) von vorn, von der Seite, von hinten, von links" % [FigTruppen.NAMEN[key], v[0]]  # i18n: aus
		await _foto("truppen_1%d_%s_nah" % [k, key])  # i18n: aus
		# Jede Tätigkeit in acht Phasen.
		for e in SCHAU[key]:
			_leeren()
			var v2: Array = VOELKER[k]
			for i in 8:
				_figur(FigNetz.truppe(key, v2[1], v2[2]), Vector3((i - 3.5) * 1.35, 0, 0), 0.9, int(e[0]), i / 8.0, 0.0)
			_blick(Vector3(0, 0.9, 0), 12.5, 0.1, 0.0)
			_text.text = "%s %s · %d %s · Phasen 0, 1/8 … 7/8" % [FigTruppen.NAMEN[key], e[1], e[0], P.NAMEN[e[0]]]  # i18n: aus
			await _foto("truppen_2%d_%s_%s" % [k, key, P.NAMEN[e[0]]])
	# Der Schuss genau: sechs Augenblicke um das Lösen herum, von der Seite.
	_leeren()
	var phasen := [0.14, 0.3, 0.42, 0.6, P.BOGEN_SCHUSS + 0.02, 0.85]
	for i in 6:
		_figur(FigNetz.truppe("bogenschuetze", VOELKER[2][1], "diamond"), Vector3((i - 2.5) * 1.6, 0, 0), PI * 0.5, P.BOGEN, phasen[i], 0.0)
	_blick(Vector3(0, 0.95, 0), 8.6, 0.06, 0.0)
	_text.text = "Bogenschuss: Pfeil ziehen · auflegen · heben und ausziehen · halten · lösen · senken"  # i18n: aus
	await _foto("truppen_30_schuss")  # i18n: aus
	get_tree().quit()


# --- Film ---------------------------------------------------------------------------

func _filmen() -> void:
	for k in FigTruppen.KEYS.size():
		var key: String = FigTruppen.KEYS[k]
		if _film != "alle" and _film != key:
			continue
		# 1. Drehung: die vier Völker nebeneinander, die Kamera fährt einmal herum.
		_leeren()
		var steh := int(FigTruppen.TAETIGKEIT[key].stehen)
		for i in 4:
			var v: Array = VOELKER[i]
			_figur(FigNetz.truppe(key, v[1], v[2]), Vector3((i - 1.5) * 1.5, 0, 0), 0.0, steh, 0.2 * i, 0.0 if i == 0 else 0.13 + 0.21 * i)
		_text.text = "%s · Handelsliga, Bergvolk, Waldläufer, Seefahrerbund" % FigTruppen.NAMEN[key]  # i18n: aus
		for b in 180:
			schritt(1.0 / 30.0)
			_blick(Vector3(0, 0.9, 0), 8.2, 0.12, TAU * b / 180.0)
			await get_tree().process_frame
		# 2. Bewegungen.
		for e in SCHAU[key]:
			var nr := int(e[0])
			var gang := 1.5 if nr == P.GEHEN else (3.4 if nr == P.LAUFEN else (1.3 if P.SCHRITT.has(nr) else 0.0))
			var lupe := 0.4 if nr in [P.BOGEN, P.ANGRIFF] else 1.0
			for durchgang in (2 if lupe < 1.0 else 1):
				var tempo := 1.0 if durchgang == 0 else lupe
				_leeren()
				for i in 4:
					var v: Array = VOELKER[i]
					var f := _figur(FigNetz.truppe(key, v[1], v[2]), Vector3((i - 1.5) * 1.5, 0, 0) if gang <= 0.0 else Vector3(-2.6 + 0.9 * i, 0, (1.5 - i) * 0.9), (PI * 0.5 if nr == P.BOGEN else 0.75) if gang <= 0.0 else PI * 0.5, nr, 0.17 * i, 0.0 if i == 0 else 0.13 + 0.21 * i)
					f.gang = gang
				_blick(Vector3(0, 0.9, 0), 9.4, 0.12, 0.35)
				_text.text = "%s %s%s" % [FigTruppen.NAMEN[key], e[1], "" if tempo >= 1.0 else " (Zeitlupe %d %%)" % int(tempo * 100.0)]  # i18n: aus
				var dauer := maxf(3.0, TAU / float(P.TEMPO[nr]) * (2.0 if tempo >= 1.0 else 1.0) / tempo)
				for b in int(minf(dauer, 8.0) * 30.0):
					schritt(tempo / 30.0)
					await get_tree().process_frame
	get_tree().quit()
