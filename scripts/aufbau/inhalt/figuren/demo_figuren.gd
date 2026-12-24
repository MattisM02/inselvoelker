extends Control
## Vorschau der Figuren-Bibliothek: Insulaner aller vier Völker, Wächter, Schafe und Vögel führen ihre
## Tätigkeiten nacheinander vor. Die Beschriftung steht als Streifen unter dem Bild.
##
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_figuren.tscn
## Tasten: Pfeil links/rechts = Tätigkeit wechseln, Leertaste = anhalten, Esc = beenden.
## Standbilder: … res://scenes/aufbau/demo_figuren.tscn -- --bilder=<ordner>
##   legt je Tätigkeit ein Bild der Bühne ab und dazu Bögen mit allen Tätigkeiten in sechs Phasen.
## Film: … --write-movie <datei.avi> --fixed-fps 30 res://scenes/aufbau/demo_figuren.tscn -- --film
##   zeigt jede Tätigkeit einmal und endet dann von selbst.
## Messen: … --disable-vsync res://scenes/aufbau/demo_figuren.tscn -- --menge=640
##   stellt so viele Insulaner zusätzlich hin und schreibt nach fünf Sekunden die Bilder je Sekunde.

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
const FigHeide = preload("res://scripts/aufbau/inhalt/figuren/fig_heide.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")

const VOELKER: Array = [
	[Color("#E07A2E"), "circle"], [Color("#76132F"), "triangle"], [Color("#FEABD8"), "diamond"], [Color("#2F62AE"), "square"],
]
const ZIVIL: Array = [
	P.WARTEN, P.UMSEHEN, P.STRECKEN, P.STIRN, P.WINKEN, P.GEHEN, P.LAUFEN, P.TRAGEN, P.AXT, P.HACKE, P.SPATEN,
	P.SAEEN, P.SICHEL, P.SCHERE, P.HAMMER, P.SITZEN, P.JUBELN,
]
const MILITAER: Array = [P.WACHE, P.MARSCH, P.WAFFE_TRAGEN, P.UEBEN, P.ANGRIFF, P.BLOCK]
const UNTERWEGS: Array = [P.GEHEN, P.LAUFEN, P.TRAGEN, P.SAEEN, P.MARSCH, P.WAFFE_TRAGEN]
const TITEL := {
	P.WARTEN: "Warten", P.GEHEN: "Gehen", P.AXT: "Holzen (Axt)", P.TRAGEN: "Tragen (Kiepe)", P.HACKE: "Stein klopfen (Hacke)",  # i18n: aus
	P.SPATEN: "Lehm graben (Spaten)", P.SICHEL: "Ernten (Sichel)", P.SCHERE: "Schafe scheren", P.HAMMER: "Bauen (Hammer)",  # i18n: aus
	P.WACHE: "Wache stehen", P.MARSCH: "Marschieren", P.UEBEN: "Üben", P.SAEEN: "Säen", P.JUBELN: "Jubeln",  # i18n: aus
	P.UMSEHEN: "Umsehen", P.STRECKEN: "Strecken", P.STIRN: "Stirn wischen", P.SITZEN: "Ausruhen", P.LAUFEN: "Laufen",  # i18n: aus
	P.WAFFE_TRAGEN: "Waffe tragen", P.ANGRIFF: "Angriff", P.BLOCK: "Block", P.WINKEN: "Winken",  # i18n: aus
}
const SCHAF_TITEL: Array = ["Stehen", "Gehen", "Grasen", "Kauen", "Liegen", "Hüpfen (Lamm)", "Rennen"]  # i18n: aus
const VOGEL_TITEL: Array = ["Sitzen", "Picken", "Hüpfen", "Fliegen", "Gleiten"]  # i18n: aus
const STREIFEN := 56.0
const MEADOW := Color("#9db772")
const HEATH := Color("#b7b97c")

## Sekunden je Tätigkeit.
var dauer := 4.5
var schar: FigSchar
var heide: FigHeide
var zivil: Array = []
var wache: Array = []
var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _nr := -1
var _zeit := 0.0
var _halt := false
var _heim := {}
var _seite := {}
var _dann := {}
var _bilder := ""
var _film := false
var _menge := 0
var _mess_zeit := 0.0
var _mess_bilder := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--dauer="):
			dauer = float(a.get_slice("=", 1))
		elif a.begins_with("--menge="):
			_menge = int(a.get_slice("=", 1))
		elif a == "--film":
			_film = true
			dauer = 2.6
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_baue_rahmen()
	_baue_welt()
	_besetze()
	_zeige(0)
	_viele()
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
	env.fog_enabled = true
	env.fog_light_color = Color("#efdcc4")
	env.fog_density = 0.0016
	var we := WorldEnvironment.new()
	we.environment = env
	_welt.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffd3a3")
	sun.light_energy = 2.15
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 2.0
	sun.shadow_opacity = 0.85
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-34, -55, 0)
	_welt.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#bccbdb")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	_welt.add_child(fill)
	_boden()
	_kamera = Camera3D.new()
	_kamera.fov = 32.0
	_welt.add_child(_kamera)
	_blick(Vector3(1.5, 0.8, 0.3), 15.0, 22.0, 0.0)
	schar = FigSchar.new()
	schar.name = "Schar"  # i18n: aus
	_welt.add_child(schar)
	heide = FigHeide.new()
	heide.name = "Heide"  # i18n: aus
	heide.schar = schar
	_welt.add_child(heide)


func _blick(ziel: Vector3, abstand: float, neigung: float, gier: float) -> void:
	var n := deg_to_rad(neigung)
	var g := deg_to_rad(gier)
	_kamera.position = ziel + Vector3(sin(g) * cos(n), sin(n), cos(g) * cos(n)) * abstand
	_kamera.look_at(ziel)


## Flache Wiese mit facettierten Farbfeldern, rechts die trockenere Heide.
func _boden() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var schritt := 1.5
	for i in range(-24, 24):
		for j in range(-16, 16):
			var x := i * schritt
			var z := j * schritt
			for halb in 2:
				var heide_anteil := smoothstep(2.5, 6.0, x + schritt * 0.5)
				var col := MEADOW.lerp(HEATH, heide_anteil).darkened(rng.randf_range(0.0, 0.07)).lightened(rng.randf_range(0.0, 0.04))
				st.set_color(col)
				st.set_normal(Vector3.UP)
				if halb == 0:
					st.add_vertex(Vector3(x, 0, z))
					st.add_vertex(Vector3(x + schritt, 0, z))
					st.add_vertex(Vector3(x, 0, z + schritt))
				else:
					st.add_vertex(Vector3(x + schritt, 0, z))
					st.add_vertex(Vector3(x + schritt, 0, z + schritt))
					st.add_vertex(Vector3(x, 0, z + schritt))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Boden"  # i18n: aus
	mi.mesh = st.commit()
	mi.material_override = mat
	_welt.add_child(mi)


func _besetze() -> void:
	# Vorn acht Insulaner (je Volk Kittel und Kleid), dahinter vier Wächter, rechts die Heide.
	for i in 8:
		var volk: Array = VOELKER[i / 2]
		var id := schar.insulaner(volk[0], volk[1], "kittel" if i % 2 == 0 else "kleid")
		var ort := Vector3(-4.7 + i * 1.2, 0, 2.4 + 0.3 * sin(i * 1.9))
		schar.setze(id, ort, 0.0)
		_heim[id] = ort
		zivil.append(id)
	for i in 4:
		var volk2: Array = VOELKER[i]
		var id2 := schar.waechter(volk2[0], volk2[1])
		var ort2 := Vector3(-3.6 + i * 1.7, 0, -1.4)
		schar.setze(id2, ort2, 0.0)
		_heim[id2] = ort2
		wache.append(id2)
	heide.herde(Vector3(6.9, 0, -0.6), 2.5, 7)
	heide.voegel(Vector3(6.6, 0, 0.4), 3.0, 5, 2.6)
	schar.angekommen.connect(_wende)


# --- Ablauf -------------------------------------------------------------------------

func _zeige(nr: int) -> void:
	var lang := ZIVIL.size() * MILITAER.size()
	_nr = posmod(nr, lang)
	_zeit = 0.0
	var z: int = ZIVIL[_nr % ZIVIL.size()]
	var m: int = MILITAER[_nr % MILITAER.size()]
	for i in zivil.size():
		_starte(zivil[i], z, i)
	for i in wache.size():
		_starte(wache[i], m, i)
	_text.text = "Insulaner: %s   ·   Wächter: %s   ·   Heide: Schafe und Vögel" % [TITEL[z], TITEL[m]]  # i18n: aus


func _starte(id: int, anim: int, platz: int) -> void:
	schar.last(id, platz % 5 if anim == P.TRAGEN else -1)
	if anim in UNTERWEGS:
		_dann.erase(id)
		_seite[id] = 1.0 if platz % 2 == 0 else -1.0
		_laufe(id, anim)
	else:
		_seite.erase(id)
		if schar.ort(id).distance_to(_heim[id]) > 0.05:
			# Erst zurück auf den Platz gehen, dann anfangen: kein Sprung im Bild.
			_dann[id] = anim
			schar.gehe(id, _heim[id], 2.4, P.GEHEN if id in zivil else P.WAFFE_TRAGEN)
		else:
			_dann.erase(id)
			schar.blick(id, 0.0)
			schar.spiele(id, anim)


func _laufe(id: int, anim: int) -> void:
	var weit := 2.4 if anim == P.LAUFEN else 1.5
	var ziel: Vector3 = _heim[id] + Vector3(0.25 * _seite[id], 0, weit * _seite[id])
	var schnell := float(P.SCHRITT[anim]) * float(P.TEMPO[anim]) / TAU
	schar.gehe(id, ziel, schnell, anim)


func _wende(id: int) -> void:
	if _dann.has(id):
		schar.blick(id, 0.0)
		schar.spiele(id, _dann[id])
		_dann.erase(id)
		return
	if not _seite.has(id):
		return
	_seite[id] = -_seite[id]
	_laufe(id, schar.taetigkeit(id))


## Viele Insulaner auf einmal, jeder mit eigener Tätigkeit: zum Messen der Bildrate.
func _viele() -> void:
	var breit := int(ceil(sqrt(float(_menge) * 2.0)))
	for i in _menge:
		var volk: Array = VOELKER[i % 4]
		var id := schar.insulaner(volk[0], volk[1], "kleid" if i % 3 == 1 else "kittel")
		schar.setze(id, Vector3(-breit * 0.5 + (i % breit), 0, -4.0 - (i / breit) * 1.2), 0.0)
		schar.spiele(id, ZIVIL[i % ZIVIL.size()])


func _process(delta: float) -> void:
	if _menge > 0 and _mess_zeit >= 0.0:
		_mess_zeit += delta
		_mess_bilder += 1
		if _mess_zeit >= 5.0:
			print("demo_figuren: %d Figuren, %.0f Bilder je Sekunde (%.2f ms je Bild)" % [schar.anzahl(), _mess_bilder / _mess_zeit, 1000.0 * _mess_zeit / _mess_bilder])
			_mess_zeit = -1.0
			get_tree().quit()
	if _bilder != "" or _halt:
		return
	_zeit += delta
	if _zeit >= dauer:
		if _film and _nr + 1 >= maxi(ZIVIL.size(), MILITAER.size()):
			get_tree().quit()
			return
		_zeige(_nr + 1)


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


func _fotos() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("demo_figuren: --bilder braucht ein Fenster")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_bilder)
	await _warte(0.6)
	var n := 0 if "--nur-boegen" in OS.get_cmdline_user_args() else maxi(ZIVIL.size(), MILITAER.size())
	for i in n:
		_zeige(i)
		await _warte(2.4)
		await _foto("buehne_%02d" % i)
	# Bögen: jede Tätigkeit in sechs Phasen nebeneinander.
	for id in zivil + wache:
		schar.entferne(id)
	heide.raeume()
	var alle: Array = ZIVIL + MILITAER
	var blatt := 0
	for start in range(0, alle.size(), 2):
		var ids: Array = []
		var zeilen: Array = []
		for r in mini(2, alle.size() - start):
			var anim: int = alle[start + r]
			zeilen.append(TITEL[anim])
			for s in 6:
				var volk: Array = VOELKER[(start + r) % 4]
				var id: int
				if anim in MILITAER:
					id = schar.waechter(volk[0], volk[1])
				else:
					id = schar.insulaner(volk[0], volk[1], "kleid" if (start + r) % 3 == 1 else "kittel")
				schar.groesse(id, 1.0)
				schar.setze(id, Vector3(-4.25 + s * 1.7, 0, -1.7 + r * 3.3), 0.55)
				schar.spiele(id, anim, 0.0)
				schar.takt(id, TAU * s / 6.0)
				schar.last(id, (start + r) % 5 if anim == P.TRAGEN else -1)
				ids.append(id)
		_blick(Vector3(0, 0.7, 0), 10.8, 38.0, 0.0)
		_text.text = "Je Reihe sechs Phasen, von hinten nach vorn: " + "  ·  ".join(zeilen)  # i18n: aus
		await _warte(0.5)
		await _foto("bogen_%d" % blatt)
		blatt += 1
		for id in ids:
			schar.entferne(id)
	# Tiere groß
	var tiere: Array = []
	for nr in T.SCHAF_NAMEN.size():
		for s in 6:
			var id := schar.schaf(0.58 if nr == T.S_HUEPFEN else 1.0)
			schar.setze(id, Vector3(-4.0 + s * 1.6, 0, -4.2 + nr * 1.4), 0.9)
			schar.spiele(id, nr, 0.0)
			schar.takt(id, TAU * s / 6.0)
			tiere.append(id)
	_blick(Vector3(0, 0.3, 0), 16.0, 30.0, 0.0)
	_text.text = "Schaf, von hinten nach vorn: " + "  ·  ".join(SCHAF_TITEL)  # i18n: aus
	await _warte(0.5)
	await _foto("bogen_schaf")
	for id in tiere:
		schar.entferne(id)
	for nr in T.VOGEL_NAMEN.size():
		for s in 6:
			var id := schar.vogel()
			schar.frei(id)
			schar.groesse(id, 1.0)
			schar.setze(id, Vector3(-1.5 + s * 0.6, 0.0, -1.0 + nr * 0.5), 0.9)
			schar.spiele(id, nr, 0.0)
			schar.takt(id, TAU * s / 6.0)
	_blick(Vector3(0, 0.1, 0), 4.6, 30.0, 0.0)
	_text.text = "Vogel, von hinten nach vorn: " + "  ·  ".join(VOGEL_TITEL)  # i18n: aus
	await _warte(0.5)
	await _foto("bogen_vogel")
	get_tree().quit()
