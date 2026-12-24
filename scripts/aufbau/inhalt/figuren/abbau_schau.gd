extends SceneTree
## Schau der Abbau- und Arbeits-Bewegungen: je Tätigkeit eine Bühne mit Rohstoff (Stamm, Fels, Lehm, Korn, Schaf,
## Pfosten). Der Rohstoff reagiert genau auf den Aufprall aus P.EREIGNISSE (Rütteln, Splitter).
## Die Beschriftung steht als Streifen unter dem Bild.
##
## Standbilder (je Tätigkeit ein Bogen mit acht Phasen):
##   godot --audio-driver Dummy --screen 1 --path . -s res://scripts/aufbau/inhalt/figuren/abbau_schau.gd -- --bilder=<ordner> --name=nachher
## Film (jede Tätigkeit in echter Zeit, dann in Zeitlupe):
##   godot --audio-driver Dummy --screen 1 --write-movie <datei.avi> --fixed-fps 30 --path . -s res://scripts/aufbau/inhalt/figuren/abbau_schau.gd -- --film --name=nachher

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")

const ARTEN: Array = [P.AXT, P.HACKE, P.SPATEN, P.SICHEL, P.SCHERE, P.TRAGEN, P.HAMMER]
const TITEL := {
	P.AXT: "Holzen (Axt)", P.HACKE: "Stein und Erz (Hacke)", P.SPATEN: "Lehm graben (Spaten)",  # i18n: aus
	P.SICHEL: "Ernten (Sichel)", P.SCHERE: "Schafe scheren", P.TRAGEN: "Tragen (Kiepe)", P.HAMMER: "Bauen (Hammer)",  # i18n: aus
}
const DATEI := {
	P.AXT: "axt", P.HACKE: "hacke", P.SPATEN: "spaten", P.SICHEL: "sichel", P.SCHERE: "schere", P.TRAGEN: "tragen",  # i18n: aus
	P.HAMMER: "hammer",  # i18n: aus
}
## Arbeitspunkt des Werkzeugs im Raum der rechten Hand (Ruhepose), falls die Bibliothek ihn nicht selbst nennt.
const SPITZE := {
	P.AXT: Vector3(-0.29, 0.37, 0.46), P.HACKE: Vector3(-0.29, 0.25, 0.6), P.SPATEN: Vector3(-0.29, 0.56, 0.89),
	P.SICHEL: Vector3(-0.29, 0.36, 0.3), P.SCHERE: Vector3(-0.29, 0.56, 0.28), P.HAMMER: Vector3(-0.29, 0.45, 0.34),
}
## Ereignisse der alten Fassung (dort stand nur „Schlag bei 0,60 bis 0,66“ in der LIESMICH).
const ALT_EREIGNISSE := {
	P.AXT: [[0.62, "schlag"]], P.HACKE: [[0.63, "schlag"]], P.SPATEN: [[0.2, "stich"], [0.72, "wurf"]],  # i18n: aus
	P.SICHEL: [[0.66, "schnitt"]], P.HAMMER: [[0.6, "schlag"]], P.SCHERE: [], P.TRAGEN: [],  # i18n: aus
}
const STREIFEN := 56
## Richtung vom Geschehen zur Kamera: von der Werkzeugseite, leicht von vorn.
const BLICK := Vector3(-1.0, 0.36, 0.4)
## Wer über die linke Schulter ausholt, zeigt sich von links besser.
const SICHT := {P.AXT: Vector3(1.0, 0.36, 0.5), P.SCHERE: Vector3(-1.0, 0.42, -0.2)}
const WIESE := Color("#9db772")
const HIMMEL := Color("#dfe6d8")
const HOLZ := Color("#8a5d3a")
const FELS := Color("#8d8f8a")
const LEHM := Color("#a9573a")
const KORN := Color("#dcb45e")

var _name := "nachher"
var _bilder := ""
var _film := false
var _nur := ""
var _phasen: Array = []
var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _buehne: Node3D
var _mm: Array = []
var _ding: Node3D
var _ding_ruhe := Transform3D.IDENTITY
var _wackel := 9.0
var _splitter: Array = []
var _kiesel: Array = []
var _farbe := HOLZ
var _treffer := Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			_name = a.get_slice("=", 1)
		elif a == "--film":
			_film = true
		elif a.begins_with("--nur="):
			_nur = a.get_slice("=", 1)
		elif a.begins_with("--phasen="):
			for teil in a.get_slice("=", 1).split(",", false):
				_phasen.append(float(teil))
	_lauf.call_deferred()


func _lauf() -> void:
	_rahmen()
	if _bilder != "":
		await _boegen()
	if _film:
		await _filmen()
	quit()


# --- Aufbau -------------------------------------------------------------------------

func _rahmen() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	var halter := SubViewportContainer.new()
	halter.stretch = true
	halter.set_anchors_preset(Control.PRESET_FULL_RECT)
	halter.offset_bottom = -STREIFEN
	root.add_child(halter)
	_welt = SubViewport.new()
	_welt.msaa_3d = Viewport.MSAA_4X
	_welt.own_world_3d = true
	halter.add_child(_welt)
	var band := ColorRect.new()
	band.color = Color("#1b150e")
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -STREIFEN
	root.add_child(band)
	_text = Label.new()
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 24)  # i18n: aus
	_text.add_theme_color_override("font_color", Color("#f3e9d2"))  # i18n: aus
	band.add_child(_text)
	_licht(_welt)
	_kamera = Camera3D.new()
	_welt.add_child(_kamera)


func _licht(wo: Node) -> void:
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
	wo.add_child(we)
	var sonne := DirectionalLight3D.new()
	sonne.light_color = Color("#ffe9c4")
	sonne.light_energy = 1.25
	sonne.shadow_enabled = true
	sonne.rotation = Vector3(-0.85, -2.3, 0)
	wo.add_child(sonne)
	var boden := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	boden.mesh = pm
	boden.material_override = _matt(WIESE)
	wo.add_child(boden)


func _matt(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


func _klotz(wo: Node3D, mesh: Mesh, c: Color, ort: Vector3, dreh := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _matt(c)
	mi.position = ort
	mi.rotation = dreh
	wo.add_child(mi)
	return mi


## Ob die Bibliothek ihre Ereignisse selbst nennt (die alte Fassung tat es nicht).
func _neu() -> bool:
	return (P as Script).get_script_constant_map().has("EREIGNISSE")


func _ereignisse(nr: int) -> Array:
	var k: Dictionary = (P as Script).get_script_constant_map()
	if k.has("EREIGNISSE"):
		return k.EREIGNISSE.get(nr, [])
	return ALT_EREIGNISSE.get(nr, [])


func _spitze(nr: int, phase: float) -> Vector3:
	var k: Dictionary = (P as Script).get_script_constant_map()
	var s: Vector3 = (k.WZ_SPITZE as Dictionary).get(nr, Vector3.ZERO) if k.has("WZ_SPITZE") else SPITZE.get(nr, Vector3.ZERO)
	return FigRig.gelenk_xf(P.rig(), nr, phase, P.HR) * s


## Ort, an dem das Werkzeug den Rohstoff trifft (Raum der Figur).
func _ziel(nr: int) -> Vector3:
	var k: Dictionary = (P as Script).get_script_constant_map()
	if k.has("TREFFER") and (k.TREFFER as Dictionary).has(nr):
		return k.TREFFER[nr]
	var e := _ereignisse(nr)
	return _spitze(nr, float(e[0][0]) if e.size() > 0 else 0.5)


func _figur(wo: Node3D, mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	wo.add_child(mi)
	return mm


## Eine Bühne: Figur am Ursprung (Blick nach +Z) und ihr Rohstoff am Treffpunkt.
func _baue(wo: Node3D, nr: int, phase: float) -> void:
	_mm = [_figur(wo, FigNetz.insulaner(Color("#E07A2E"), "circle"), FigRig.material(P.rig()))]
	if nr == P.TRAGEN:
		_mm.append(_figur(wo, FigNetz.last(0), FigRig.material(P.rig())))
	_setze(nr, phase * TAU)
	_ding = Node3D.new()
	wo.add_child(_ding)
	_kiesel = []
	var z := _ziel(nr)
	_treffer = z
	match nr:
		P.AXT:
			_farbe = Color("#e2c79a")
			_ding.position = Vector3(z.x, 0, z.z + 0.17)
			_klotz(_ding, FigNetz.cyl(0.15, 0.2, 2.3, 7), HOLZ, Vector3(0, 1.15, 0))
			_klotz(_ding, FigNetz.cyl(0.0, 0.7, 1.3, 7), Color("#6f9a62"), Vector3(0, 2.75, 0))
			_klotz(_ding, FigNetz.cyl(0.0, 0.52, 1.1, 7), Color("#7fa86c"), Vector3(0, 3.45, 0))
		P.HACKE:
			_farbe = FELS.lightened(0.15)
			_ding.position = Vector3(z.x, 0, z.z)
			var hoch := maxf(z.y, 0.12)
			_klotz(_ding, FigNetz.ball(0.5, 6, 3), FELS, Vector3(0, hoch - 0.36, 0.12), Vector3(0.2, 0.5, 0)).scale = Vector3(1.2, 0.75, 1.0)
			_klotz(_ding, FigNetz.ball(0.3, 5, 3), FELS.darkened(0.12), Vector3(0.5, 0.05, 0.1), Vector3(0, 1.1, 0.3))
			_klotz(_ding, FigNetz.ball(0.1, 5, 2), Color("#9b6a4a"), Vector3(-0.2, hoch - 0.1, 0.25))
		P.SPATEN:
			_farbe = LEHM
			_ding.position = Vector3(z.x, 0, z.z)
			_klotz(_ding, FigNetz.cyl(0.55, 0.75, 0.05, 8), LEHM.darkened(0.1), Vector3(0, 0.02, 0.15))
			_klotz(_ding, FigNetz.cyl(0.1, 0.42, 0.3, 6), LEHM, Vector3(-1.0, 0.15, 0.1) if _neu() else Vector3(1.05, 0.15, -0.3))
		P.SICHEL:
			_farbe = KORN
			_ding.position = Vector3(z.x, 0, z.z)
			for i in 14:
				var x := -0.55 + 0.085 * i
				_klotz(_ding, FigNetz.box(0.025, 0.8, 0.025), KORN.darkened(0.05 * (i % 3)), Vector3(x, 0.4, 0.12 + 0.1 * (i % 3)), Vector3(0.05 * (i % 2), 0, 0.04 * (i % 3 - 1)))
		P.SCHERE:
			_farbe = Color("#f1ead6")
			_ding.position = Vector3(z.x + 0.1, 0, z.z + 0.34)
			var schaf := _figur(_ding, FigNetz.schaf(), FigRig.material(T.schaf()))
			schaf.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)), Vector3.ZERO))
			schaf.set_instance_custom_data(0, Color(1.0, 0.0, 0.0, 0.0))
		P.HAMMER:
			_farbe = Color("#e2c79a")
			_ding.position = Vector3(z.x, 0, z.z)
			_klotz(_ding, FigNetz.box(0.13, z.y, 0.13), HOLZ.lightened(0.15), Vector3(0, z.y * 0.5, 0))
			_klotz(_ding, FigNetz.box(1.3, 0.1, 0.1), HOLZ.lightened(0.1), Vector3(0, z.y * 0.6, 0.1))
		P.TRAGEN:
			for i in 9:
				_kiesel.append(_klotz(wo, FigNetz.ball(0.05, 5, 2), FELS.lightened(0.1), Vector3(0.35 * (i % 3 - 1) + 0.1, 0.0, -3.0 + 0.7 * i)))
	_ding_ruhe = _ding.transform
	_wackel = 9.0


func _setze(nr: int, takt: float) -> void:
	for mm in _mm:
		(mm as MultiMesh).set_instance_custom_data(0, Color(fposmod(takt, TAU), nr, 0.0, 0.0))


func _schau(nr: int, mitte: Vector3, breit: float, ortho := true) -> void:
	var blick: Vector3 = SICHT.get(nr, BLICK)
	_kamera.projection = Camera3D.PROJECTION_ORTHOGONAL if ortho else Camera3D.PROJECTION_PERSPECTIVE
	_kamera.size = breit
	_kamera.fov = 30.0
	var weg := blick.normalized() * (20.0 if ortho else breit)
	_kamera.position = mitte + weg
	_kamera.look_at(mitte)


# --- Standbilder --------------------------------------------------------------------

func _boegen() -> void:
	DirAccess.make_dir_recursive_absolute(_bilder)
	root.size = Vector2i(1920, 430 + STREIFEN)
	await process_frame
	var phasen := _phasen
	if phasen.is_empty():
		for i in 8:
			phasen.append(i / 8.0)
	var anzahl := phasen.size()
	for nr in ARTEN:
		if _nur != "" and DATEI[nr] != _nur:
			continue
		if _buehne != null:
			_buehne.free()
		_buehne = Node3D.new()
		_welt.add_child(_buehne)
		var blick: Vector3 = SICHT.get(nr, BLICK)
		var rechts := Vector3(-blick.x, 0, -blick.z).cross(Vector3.UP).normalized()
		for i in anzahl:
			var platz := Node3D.new()
			platz.position = rechts * (i - (anzahl - 1) * 0.5) * 2.55
			_buehne.add_child(platz)
			_baue(platz, nr, phasen[i])
		_schau(nr, Vector3(0, 0.95, 0.25), anzahl * 2.55 * 430.0 / 1920.0)
		_text.text = "%s: %s – %d Phasen eines Durchlaufs" % [_name, TITEL[nr], anzahl]  # i18n: aus
		for k in 4:
			await process_frame
		var bild := root.get_texture().get_image()
		bild.save_png(_bilder.path_join("%s_%s.png" % [DATEI[nr], _name]))
		print("Bild: ", DATEI[nr])


# --- Film ---------------------------------------------------------------------------

func _filmen() -> void:
	var d := 1.0 / 30.0
	root.size = Vector2i(1280, 720)
	await process_frame
	for nr in ARTEN:
		if _nur != "" and DATEI[nr] != _nur:
			continue
		if _buehne != null:
			_buehne.free()
		_buehne = Node3D.new()
		_welt.add_child(_buehne)
		_splitter = []
		_baue(_buehne, nr, 0.0)
		_schau(nr, Vector3(0.0, 0.95, 0.55), 5.8, false)
		var takt := 0.0
		var tempo: float = P.TEMPO[nr]
		for teil in [[5.0, 1.0, ""], [4.0, 0.3, " – Zeitlupe"]]:  # i18n: aus
			_text.text = "%s: %s%s" % [_name, TITEL[nr], teil[2]]  # i18n: aus
			var zeit := 0.0
			while zeit < float(teil[0]):
				await process_frame
				var dt: float = d * float(teil[1])
				zeit += d
				var neu := takt + tempo * dt
				for e in _ereignisse(nr):
					var ph: float = float(e[0]) * TAU
					if fposmod(ph - fposmod(takt, TAU), TAU) < neu - takt:
						_ereignis(nr, str(e[1]), float(e[0]))
				takt = neu
				_setze(nr, takt)
				_bewege(nr, dt, tempo)
	print("Film fertig")


func _ereignis(nr: int, was: String, phase: float) -> void:
	if was in ["schlag", "stich", "schnitt"]:  # i18n: aus
		_wackel = 0.0
	var ort := _treffer
	var menge := 5
	match was:
		"wurf":  # i18n: aus
			ort = _spitze(nr, phase)
			menge = 3
		"nachschlag":  # i18n: aus
			menge = 2
		"tritt", "ablegen", "vlies":  # i18n: aus
			menge = 0
	if nr == P.SCHERE and menge > 0:
		menge = 1
	for i in menge:
		var s := _klotz(_buehne, FigNetz.box(0.05, 0.035, 0.06), _farbe, ort, Vector3(i, i * 2.0, 0))
		var w := i * 1.3
		var flug := Vector3(sin(w) * 1.1 - 0.5, 1.6 + 0.35 * i, -0.6 + cos(w) * 0.7)
		if was == "wurf":  # i18n: aus
			flug = (Vector3(-2.2, 1.6, 0.2) if _neu() else Vector3(2.2, 1.6, -0.6)) + Vector3(0.3 * sin(w), 0.2 * i, 0.3 * cos(w))
		_splitter.append([s, flug, 0.0])


func _bewege(nr: int, dt: float, tempo: float) -> void:
	_wackel += dt
	if _wackel < 1.0 and nr != P.SCHERE:
		var w := exp(-7.0 * _wackel) * sin(_wackel * 46.0)
		_ding.transform = _ding_ruhe * Transform3D(Basis.from_euler(Vector3(0.012 * w, 0, 0.02 * w)), Vector3.ZERO)
	for s in _splitter:
		var mi: MeshInstance3D = s[0]
		s[2] += dt
		s[1] += Vector3(0, -6.5, 0) * dt
		mi.position += s[1] * dt
		mi.rotation += Vector3(7, 5, 3) * dt
		if mi.position.y < 0.02:
			mi.position.y = 0.02
			s[1] = Vector3.ZERO
			mi.rotation = Vector3(0, mi.rotation.y, 0)
		if s[2] > 2.5:
			mi.visible = false
	# Beim Tragen zieht der Boden unter der Figur weg: So zeigt sich, ob die Füße rutschen.
	if nr == P.TRAGEN:
		var weg: float = tempo * dt / TAU * float(P.SCHRITT[P.TRAGEN])
		for kiesel in _kiesel:
			var k: MeshInstance3D = kiesel
			k.position.z -= weg
			if k.position.z < -3.2:
				k.position.z += 6.3
