extends SceneTree
## Kontaktbogen und Film der Insulaner und Wächter: Völker, Vielfalt (Keim), jede Tätigkeit in sechs Phasen.
## Die Beschriftung steht als Streifen unter dem Bild, nie im Bild.
##
## Standbilder:
##   godot --audio-driver Dummy --screen 1 --path . -s res://scripts/aufbau/inhalt/figuren/figuren_bogen.gd -- --bilder=<ordner> --name=nachher
## Film (wichtigste Bewegungen in echter Zeit, Gehen wirklich über den Boden, dann Zeitlupe):
##   godot --audio-driver Dummy --screen 1 --write-movie <datei.avi> --fixed-fps 30 --path . -s res://scripts/aufbau/inhalt/figuren/figuren_bogen.gd -- --film

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")

const STREIFEN := 56
const WIESE := Color("#9db772")
const HIMMEL := Color("#dfe6d8")
## Völker wie KtArt.PEOPLE (Farbe, Form).
const VOELKER: Array = [
	["Handelsliga", Color("#E07A2E"), "circle"], ["Bergvolk", Color("#76132F"), "triangle"],  # i18n: aus
	["Waldläufer", Color("#FFAEC9"), "diamond"], ["Seefahrerbund", Color("#2F62AE"), "square"],  # i18n: aus
]
## Tätigkeiten, die der Wächter zeigt (Speer und Schild).
const MILITAER: Array = ["wache", "marsch", "ueben", "waffe_tragen", "angriff", "block"]  # i18n: aus

var _name := "nachher"
var _bilder := ""
var _film := false
var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _buehne: Node3D
var _figuren: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			_name = a.get_slice("=", 1)
		elif a == "--film":
			_film = true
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
	_figuren.clear()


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
	var f := {"mm": mm, "ort": ort, "gier": gier, "nr": nr, "takt": phase * TAU, "keim": keim, "weg": Vector3.ZERO}
	_figuren.append(f)
	_stelle(f)
	return f


func _stelle(f: Dictionary) -> void:
	var mm: MultiMesh = f.mm
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(f.gier)), (f.ort as Vector3) + (f.weg as Vector3)))
	mm.set_instance_custom_data(0, Color(fposmod(float(f.takt), TAU), int(f.nr), float(f.keim), 0.0))


func _blick(ziel: Vector3, abstand: float, hoch: float, seite: float) -> void:
	var richtung := Vector3(sin(seite), 0, cos(seite)) * cos(hoch) + Vector3(0, sin(hoch), 0)
	_kamera.position = ziel + richtung * abstand
	_kamera.look_at(ziel, Vector3.UP)


func _foto(datei: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_bilder.path_join(datei + ".png"))


# --- Bögen --------------------------------------------------------------------------

func _boegen() -> void:
	DirAccess.make_dir_recursive_absolute(_bilder)
	# 1. Die vier Völker: Insulaner, Insulanerin, Wächter.
	_leeren()
	for i in VOELKER.size():
		var v: Array = VOELKER[i]
		var x := (i - 1.5) * 2.4
		_figur(FigNetz.insulaner(v[1], v[2]), Vector3(x - 0.7, 0, 0), 0.25, P.WARTEN, 0.3, 0.0)
		_figur(FigNetz.insulaner(v[1], v[2], "kleid"), Vector3(x, 0, 0.3), 0.0, P.WARTEN, 0.6, 0.0)
		_figur(FigNetz.waechter(v[1], v[2]), Vector3(x + 0.7, 0, 0), -0.25, P.WACHE, 0.1, 0.0)
	_blick(Vector3(0, 0.9, 0), 12.0, 0.1, 0.18)
	_text.text = "%s · Völker: Handelsliga · Bergvolk · Waldläufer · Seefahrerbund (Insulaner, Insulanerin, Wächter)" % _name  # i18n: aus
	await _foto("%s_00_voelker" % _name)  # i18n: aus
	# 2. Nahaufnahme der Köpfe.
	_blick(Vector3(-2.4, 1.2, 0), 6.0, 0.06, 0.25)
	_text.text = "%s · Nahaufnahme: Handelsliga und Bergvolk" % _name  # i18n: aus
	await _foto("%s_01_nah" % _name)  # i18n: aus
	# 3. Vielfalt aus dem Keim: dieselbe Figur, acht Keime.
	_leeren()
	for i in 8:
		var v: Array = VOELKER[i % 4]
		var keim := 0.07 + 0.117 * i
		_figur(FigNetz.insulaner(v[1], v[2], "kleid" if i % 3 == 2 else "kittel"), Vector3((i - 3.5) * 1.05, 0, 0), 0.2, P.WARTEN, 0.13 * i, keim)
	_blick(Vector3(0, 0.9, 0), 10.5, 0.08, 0.12)
	_text.text = "%s · Vielfalt aus dem Keim (INSTANCE_CUSTOM.z): Haut, Haar, Stoff, Körperbau" % _name  # i18n: aus
	await _foto("%s_02_vielfalt" % _name)  # i18n: aus
	# 4. Jede Tätigkeit in sechs Phasen.
	var v0: Array = VOELKER[0]
	for nr in P.NAMEN.size():
		_leeren()
		var name: String = P.NAMEN[nr]
		var mesh: Mesh = FigNetz.waechter(v0[1], v0[2]) if name in MILITAER else FigNetz.insulaner(v0[1], v0[2])
		for k in 6:
			_figur(mesh, Vector3((k - 2.5) * 1.3, 0, 0), 0.9, nr, k / 6.0, 0.0)
		_blick(Vector3(0, 0.85, 0), 9.6, 0.1, 0.0)
		_text.text = "%s · %d %s · Phasen 0, 1/6 … 5/6" % [_name, nr, name]  # i18n: aus
		await _foto("%s_t%02d_%s" % [_name, nr, name])


# --- Film ---------------------------------------------------------------------------

## Szenen des Films: [Titel, Tätigkeit, Wächter?, Gang (Meter je Sekunde oder 0), Sekunden, Zeitlupe].
const FILM: Array = [
	["Gehen: Füße bleiben stehen, Gewicht wandert", "gehen", false, 1.5, 4.0, 1.0],  # i18n: aus
	["Gehen in Zeitlupe", "gehen", false, 1.5, 4.0, 0.3],  # i18n: aus
	["Laufen", "laufen", false, 3.6, 3.0, 1.0],  # i18n: aus
	["Tragen mit Kiepe", "tragen", false, 0.9, 4.0, 1.0],  # i18n: aus
	["Holzen", "axt", false, 0.0, 4.0, 1.0],  # i18n: aus
	["Hacke in Zeitlupe", "hacke", false, 0.0, 5.0, 0.35],  # i18n: aus
	["Hämmern", "hammer", false, 0.0, 3.5, 1.0],  # i18n: aus
	["Ruhe: warten, umsehen, strecken", "ruhe", false, 0.0, 9.0, 1.0],  # i18n: aus
	["Feierabend und Jubel", "feier", false, 0.0, 6.0, 1.0],  # i18n: aus
	["Marsch im Gleichschritt", "marsch", true, 1.4, 4.0, 1.0],  # i18n: aus
	["Angriff und Block", "kampf", true, 0.0, 6.0, 1.0],  # i18n: aus
	["Angriff in Zeitlupe", "angriff", true, 0.0, 4.0, 0.3],  # i18n: aus
]


## Breite der Laufbahn im Film (Meter): wer rechts hinausgeht, kommt links wieder herein.
const WEG := 8.0


func _filmen() -> void:
	for szene in FILM:
		_leeren()
		var name: String = szene[1]
		var gang := float(szene[3])
		var folge := _folge(name)
		for i in 4:
			var v: Array = VOELKER[i]
			var mesh: Mesh = FigNetz.waechter(v[1], v[2]) if bool(szene[2]) else FigNetz.insulaner(v[1], v[2], "kleid" if i == 2 else "kittel")
			# Wer geht, geht quer durchs Bild nach rechts (im Profil sieht man den Gang am besten) und kommt
			# links wieder herein; die anderen stehen nebeneinander und schauen zur Kamera.
			var ort := Vector3(-WEG * 0.5 + 0.7 * i, 0, (1.5 - i) * 0.9) if gang > 0.0 else Vector3((1.5 - i) * 1.7, 0, 0)
			var gier := PI * 0.5 if gang > 0.0 else 0.0
			var f := _figur(mesh, ort, gier, folge[i % folge.size()], 0.11 * i, 0.2 + 0.21 * i)
			f["gang"] = gang
		_blick(Vector3(0, 0.8, 0), 10.0 if gang > 0.0 else 12.5, 0.13, 0.55)
		var lupe := float(szene[5])
		_text.text = str(szene[0]) + ("" if lupe >= 1.0 else " (Zeitlupe %d %%)" % int(lupe * 100.0))  # i18n: aus
		var bilder := int(float(szene[4]) * 30.0)
		for b in bilder:
			var dt := lupe / 30.0
			for f in _figuren:
				var nr := int(f.nr)
				if float(f.gang) > 0.0 and P.SCHRITT.has(nr):
					var schritt := float(f.gang) * dt
					f.weg = (f.weg as Vector3) + Vector3(schritt, 0, 0)
					if (f.ort as Vector3).x + (f.weg as Vector3).x > WEG * 0.5:
						f.weg = (f.weg as Vector3) - Vector3(WEG, 0, 0)
					f.takt = float(f.takt) + schritt / float(P.SCHRITT[nr]) * TAU
				else:
					f.takt = float(f.takt) + float(P.TEMPO[nr]) * dt
				# Ruhe- und Kampffolgen wechseln die Tätigkeit nach jedem Durchlauf.
				if f.has("folge") and float(f.takt) >= TAU:
					f.i = (int(f.i) + 1) % (f.folge as Array).size()
					f.nr = f.folge[f.i]
				f.takt = fposmod(float(f.takt), TAU)
				_stelle(f)
			await process_frame


## Welche Tätigkeit jede der vier Figuren zeigt (Folgen wechseln reihum).
func _folge(name: String) -> Array:
	match name:
		"ruhe":
			return [P.WARTEN, P.NAMEN.find("umsehen"), P.NAMEN.find("strecken"), P.NAMEN.find("reden") if P.NAMEN.find("reden") >= 0 else P.STIRN]
		"feier":
			return [P.JUBELN, P.NAMEN.find("feierabend") if P.NAMEN.find("feierabend") >= 0 else P.SITZEN, P.WINKEN, P.JUBELN]
		"kampf":
			return [P.ANGRIFF, P.BLOCK, P.UEBEN, P.ANGRIFF]
	var nr := P.NAMEN.find(name)
	return [nr]
