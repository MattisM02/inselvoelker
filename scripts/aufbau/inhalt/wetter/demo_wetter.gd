extends Node3D
## Aufbau-Inhalt, Wetter: Vorschau (scenes/aufbau/demo_wetter.tscn).
## Ein kleines Dorf auf einem Stück Gelände (Biome und Gebäude aus den Nachbar-Bibliotheken). Der Ablauf
## zeigt einen Tag von früh bis in die Nacht und danach die Wetterarten und Jahreszeiten.
##
## Tasten: Leertaste Ablauf anhalten, N nächster Abschnitt, 1–6 Wetter, T Uhr laufen lassen,
## Pfeil links/rechts Uhr stellen, J Jahreszeit, W Wind, B Blitz, V Blick wechseln, Esc beenden.
## Bilder für entwuerfe/: godot --audio-driver Dummy --screen 1 --resolution 1600x900 --path .
##     res://scenes/aufbau/demo_wetter.tscn -- --shots=<Ordner>

const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")
const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const BiMesh = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const BiFarben = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const BiBoden = preload("res://scripts/aufbau/inhalt/biome/bi_boden.gd")
const Flicken = preload("res://scripts/aufbau/inhalt/biome/bi_flicken.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

const SCHRIFT := "res://assets/fonts/Alegreya-Variable.ttf"
const RADIUS := 11.0
const VOLK := Color("#b5533c")
## Biom, Ort, Startwert.
const LAND: Array = [
	["wiese", Vector3(0, 0, 0), 4], ["wald", Vector3(-20, 0, -9), 5], ["korn", Vector3(20, 0, -7), 6],
	["heide", Vector3(-17, 0, 15), 7], ["fels", Vector3(18, 0, 15), 8],
]
## Typ, Ort auf der Wiese (x, z), Drehung in Grad, Fenster [x, y, z] an der Vorderwand.
const HAEUSER: Array = [
	["huette", Vector2(-4.6, -3.2), 20.0, [[0.65, 1.43, 1.2]]],
	["wohnhaus_mittel", Vector2(4.4, -3.6), -25.0, [[-1.15, 1.55, 1.4], [1.15, 1.55, 1.4]]],
	["huette", Vector2(5.2, 3.6), -110.0, [[0.65, 1.43, 1.2]]],
	["wohnhaus_mittel", Vector2(-4.8, 4.0), 115.0, [[-1.15, 1.55, 1.4], [1.15, 1.55, 1.4]]],
]
## Titel, Dauer in Sekunden, Blick ("dorf" oder Azimut des Himmelsblicks).
const ABLAUF: Array = [
	["Ein Tag: Morgen, Mittag, Abend, Nacht", 30.0, 75.0],  # i18n: aus
	["Wolkig mit frischem Wind", 9.0, "dorf"],  # i18n: aus
	["Regen: Tropfen fallen, der Boden glänzt nass", 12.0, "dorf"],  # i18n: aus
	["Sturm am Abend: schräger Regen, Blitze, die Fenster leuchten", 13.0, "dorf"],  # i18n: aus
	["Nebel am Morgen", 10.0, "dorf"],  # i18n: aus
	["Schnee im Winter: eine dünne weiße Schicht", 15.0, "dorf"],  # i18n: aus
	["Jahreszeiten: Frühling, Sommer, Herbst, Winter", 18.0, "dorf"],  # i18n: aus
	["Nacht: Mond, Sterne, Fackeln und Fenster", 9.0, 61.0],  # i18n: aus
]
const NAMEN := {"fruehling": "Frühling", "sommer": "Sommer", "herbst": "Herbst", "winter": "Winter",  # i18n: aus
	"klar": "klar", "wolkig": "wolkig", "regen": "Regen", "schnee": "Schnee", "nebel": "Nebel", "sturm": "Sturm"}  # i18n: aus

var wetter: Wetter
var kamera: Camera3D
var welt: Node3D
var dorf: Node3D
var abschnitt := -1
var laeuft := true
var blitze_gesehen := 0

var _rest := 0.0
var _schrift: Font
var _zeile: Label
var _leiste: CanvasLayer
var _blick = "dorf"


func _ready() -> void:
	_schrift = load(SCHRIFT) if ResourceLoader.exists(SCHRIFT) else null
	wetter = Wetter.new()
	wetter.name = &"Wetter"
	add_child(wetter)
	wetter.blitz.connect(func(_s): blitze_gesehen += 1)
	_baue_welt()
	kamera = Camera3D.new()
	kamera.name = &"Kamera"
	kamera.fov = 38.0
	kamera.far = 700.0
	add_child(kamera)
	wetter.kamera = kamera
	wetter.melde_windmaterial(BiMesh.material())
	wetter.belege(welt, true)
	wetter.belege(dorf)
	_baue_leiste()
	zeige("dorf")
	var ordner := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			ordner = a.trim_prefix("--shots=")
	if ordner != "":
		laeuft = false
		_bilder(ordner)
	else:
		schritt()


func _process(delta: float) -> void:
	if laeuft:
		_rest -= delta
		if _rest <= 0.0:
			schritt()
	if _zeile != null:
		var titel: String = ABLAUF[abschnitt][0] if abschnitt >= 0 else ""
		_zeile.text = "%s     ·     %s Uhr · %s · %s" % [titel, uhr(wetter.zeit), NAMEN[wetter.jahreszeit_name()], NAMEN[wetter.art]]  # i18n: aus


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match (ev as InputEventKey).keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_SPACE:
			laeuft = not laeuft
		KEY_N:
			schritt()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			laeuft = false
			wetter.setze(Wetter.ARTEN[(ev as InputEventKey).keycode - KEY_1], 1.0, 4.0)
		KEY_T:
			laeuft = false
			wetter.tageslaenge = 0.0 if wetter.tageslaenge > 0.0 else 40.0
		KEY_LEFT:
			wetter.setze_zeit(wetter.zeit - 0.5)
		KEY_RIGHT:
			wetter.setze_zeit(wetter.zeit + 0.5)
		KEY_J:
			wetter.setze_jahreszeit(floorf(wetter.jahreszeit + 1.0), 4.0)
		KEY_W:
			wetter.setze_wind(fposmod(wetter.wind_grund + 1.0, 4.0))
		KEY_B:
			wetter.blitze()
		KEY_V:
			zeige(60.0 if _blick is String else "dorf")


static func uhr(stunde: float) -> String:
	var minuten := int(round(fposmod(stunde, 24.0) * 60.0)) % 1440
	return "%d:%02d" % [minuten / 60, minuten % 60]


# --- Ablauf -------------------------------------------------------------------------------------

## Geht zum nächsten Abschnitt des Ablaufs.
func schritt() -> void:
	abschnitt = (abschnitt + 1) % ABLAUF.size()
	_rest = ABLAUF[abschnitt][1]
	zeige(ABLAUF[abschnitt][2])
	wetter.tageslaenge = 0.0
	match abschnitt:
		0:
			wetter.setze_jahreszeit("sommer", 3.0)
			wetter.setze("klar", 1.0, 3.0)
			wetter.setze_wind(1.0)
			wetter.setze_zeit(4.6)
			# Von 4:36 bis kurz vor Mitternacht.
			wetter.tageslaenge = (_rest - 1.0) * 24.0 / 19.0
		1:
			wetter.setze_zeit(14.0)
			wetter.setze("wolkig", 0.9, 3.0)
			wetter.setze_wind(1.8)
		2:
			wetter.setze("regen", 0.9, 3.0)
			wetter.setze_wind(1.0)
		3:
			wetter.setze_zeit(19.6)
			wetter.setze("sturm", 1.0, 3.0)
		4:
			wetter.setze_zeit(7.2)
			wetter.setze("nebel", 1.0, 3.0)
			wetter.setze_wind(0.4)
		5:
			wetter.setze_jahreszeit("winter", 3.0)
			wetter.setze_zeit(15.0)
			wetter.setze("schnee", 0.9, 3.0)
		6:
			wetter.setze("klar", 1.0, 3.0)
			wetter.setze_schneedecke(0.0)
			wetter.setze_zeit(16.5)
			wetter.setze_wind(1.0)
			wetter.setze_jahreszeit("fruehling")
			wetter.setze_jahreszeit("winter", _rest - 2.0)
		7:
			wetter.setze_jahreszeit("sommer", 2.0)
			wetter.setze("klar", 1.0, 2.0)
			wetter.setze_zeit(4.2)


## Blick: "dorf" = erhöht wie im Aufbau; eine Zahl = flach über das Dorf in diese Himmelsrichtung
## (Grad, 0 Süden, 90 Westen), damit Sonne, Mond und Wolken ins Bild kommen.
func zeige(blick) -> void:
	_blick = blick
	if blick is String:
		kamera.position = Vector3(0, 30, 44)
		kamera.look_at(Vector3(0, 1.0, -1.0))
		return
	var az := deg_to_rad(float(blick))
	var hin := Vector3(-sin(az), 0, cos(az))
	kamera.position = -hin * 40.0 + Vector3(0, 5.0, 0)
	kamera.look_at(hin * 10.0 + Vector3(0, 9.5, 0))


# --- Welt ---------------------------------------------------------------------------------------

func _baue_welt() -> void:
	welt = Node3D.new()
	welt.name = &"Welt"
	add_child(welt)
	# Grund bis zum Horizont, dahinter flache Höhen als Schattenriss.
	var st := BiMesh.begin()
	BiMesh.add(st, BiMesh.cyl(420.0, 420.0, 0.2, 36), BiMesh.at(0, -0.12, 0), BiFarben.BODEN_WIESE.darkened(0.06), 0.0, 0.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 26:
		var w := TAU * float(i) / 26.0 + rng.randf_range(-0.08, 0.08)
		var weit := rng.randf_range(150.0, 250.0)
		var gross := rng.randf_range(34.0, 62.0)
		BiMesh.add(st, BiMesh.ball(1.0, 7, 4), BiMesh.at(cos(w) * weit, -gross * 0.12, sin(w) * weit, Vector3(0, w, 0),
			Vector3(gross * 1.5, gross * rng.randf_range(0.35, 0.6), gross)), BiFarben.BODEN_WALD.lightened(rng.randf_range(0.0, 0.12)), 0.0, 0.0, 0.05, i)
	var grund := MeshInstance3D.new()
	grund.name = &"Grund"
	grund.mesh = BiMesh.end(st)
	welt.add_child(grund)
	for l in LAND:
		var f = Flicken.neu(l[0], RADIUS, l[2], false)
		f.position = l[1]
		welt.add_child(f)

	dorf = Node3D.new()
	dorf.name = &"Dorf"
	add_child(dorf)
	for h in HAEUSER:
		var ort: Vector2 = h[1]
		var haus := MeshInstance3D.new()
		haus.name = StringName(str(h[0]).capitalize())
		haus.mesh = Gebaeude.mesh(h[0], VOLK)
		haus.material_override = Gebaeude.material()
		haus.position = Vector3(ort.x, _hoehe(ort), ort.y)
		haus.rotation_degrees.y = h[2]
		dorf.add_child(haus)
		for fe in h[3]:
			var scheibe: MeshInstance3D = wetter.lichter.fenster(0.5, 0.54)
			scheibe.position = Vector3(fe[0], fe[1], fe[2])
			haus.add_child(scheibe)
	for ort in [Vector2(-1.6, -0.6), Vector2(2.2, 0.4), Vector2(-7.4, 0.6), Vector2(7.6, -0.4)]:
		var fackel: Node3D = wetter.lichter.fackel()
		fackel.position = Vector3(ort.x, _hoehe(ort), ort.y)
		dorf.add_child(fackel)
	var feuer: Node3D = wetter.lichter.feuerstelle()
	feuer.position = Vector3(0.2, _hoehe(Vector2(0.2, 2.4)), 2.4)
	dorf.add_child(feuer)


func _hoehe(ort: Vector2) -> float:
	return BiBoden.hoehe_im_flicken("wiese", ort.x, ort.y, RADIUS, 4)


func _baue_leiste() -> void:
	_leiste = CanvasLayer.new()
	_leiste.name = &"Leiste"
	add_child(_leiste)
	var papier := ColorRect.new()
	papier.color = Color("#2b2520")
	papier.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	papier.offset_top = -44.0
	_leiste.add_child(papier)
	_zeile = Label.new()
	_zeile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_zeile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zeile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zeile.add_theme_font_size_override("font_size", 22)
	_zeile.add_theme_color_override("font_color", Color("#f1e6cc"))
	if _schrift != null:
		_zeile.add_theme_font_override("font", _schrift)
	papier.add_child(_zeile)


# --- Bilder für entwuerfe/ ----------------------------------------------------------------------

func _warte(sekunden: float) -> void:
	await get_tree().create_timer(sekunden).timeout
	await RenderingServer.frame_post_draw


func _foto() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Stellt alles sofort ein und macht ein Bild.
func _aufnahme(stunde: float, art: String, staerke: float, jahr: String, blick, wind := 1.0, blitz := false) -> Image:
	zeige(blick)
	wetter.setze_jahreszeit(jahr)
	wetter.setze_wind(wind)
	wetter.setze_zeit(stunde)
	wetter.setze(art, staerke, 0.0)
	await _warte(0.7)
	if blitz:
		wetter.blitze(1.0)
		for i in 3:
			await get_tree().process_frame
	return await _foto()


## Speichert die Bilder (eines, oder vier als zwei mal zwei) mit einem Beschriftungsstreifen UNTER dem Bild.
func _speichere(bilder: Array, text: String, pfad: String) -> void:
	var breite: int = bilder[0].get_width()
	var hoehe: int = bilder[0].get_height()
	var streifen := 64
	var vp := SubViewport.new()
	vp.size = Vector2i(breite, streifen)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var papier := ColorRect.new()
	papier.color = Color("#2b2520")
	papier.size = Vector2(breite, streifen)
	vp.add_child(papier)
	var l := Label.new()
	l.text = text
	l.size = Vector2(breite, streifen)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color("#f1e6cc"))
	if _schrift != null:
		l.add_theme_font_override("font", _schrift)
	vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var band: Image = vp.get_texture().get_image()
	band.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	var aus := Image.create(breite, hoehe + streifen, false, Image.FORMAT_RGBA8)
	if bilder.size() == 1:
		aus.blit_rect(bilder[0], Rect2i(0, 0, breite, hoehe), Vector2i.ZERO)
	else:
		for k in bilder.size():
			var klein: Image = bilder[k]
			klein.resize(breite / 2, hoehe / 2, Image.INTERPOLATE_LANCZOS)
			aus.blit_rect(klein, Rect2i(0, 0, breite / 2, hoehe / 2), Vector2i((k % 2) * breite / 2, (k / 2) * hoehe / 2))
	aus.blit_rect(band, Rect2i(0, 0, breite, streifen), Vector2i(0, hoehe))
	aus.save_png(pfad)
	print("Bild: ", pfad)


func _bilder(ordner: String) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	_leiste.visible = false
	await _warte(1.0)
	var reihe := " (links oben, rechts oben, links unten, rechts unten)"  # i18n: aus
	var b: Array = []
	b.append(await _aufnahme(6.7, "klar", 1.0, "sommer", -81.0))
	b.append(await _aufnahme(13.0, "wolkig", 0.3, "sommer", 180.0))
	b.append(await _aufnahme(20.3, "klar", 1.0, "sommer", 90.0))
	b.append(await _aufnahme(4.2, "klar", 1.0, "sommer", 61.0))
	await _speichere(b, "Tageszeit: Morgen 6:40 · Mittag 13:00 · Abend 20:20 · Nacht 4:10" + reihe, ordner.path_join("tageszeiten_himmel.png"))  # i18n: aus
	b = []
	for stunde in [6.7, 13.0, 20.3, 4.2]:
		b.append(await _aufnahme(stunde, "klar", 1.0, "sommer", "dorf"))
	await _speichere(b, "Dieselben Tageszeiten im Blick des Aufbaus: Schatten wandern, nachts leuchten Fenster und Fackeln" + reihe, ordner.path_join("tageszeiten_dorf.png"))  # i18n: aus
	b = []
	b.append(await _aufnahme(14.0, "regen", 0.9, "sommer", "dorf"))
	b.append(await _aufnahme(19.6, "sturm", 1.0, "sommer", "dorf", 1.0, true))
	b.append(await _aufnahme(7.2, "nebel", 1.0, "sommer", "dorf", 0.4))
	b.append(await _aufnahme(15.0, "schnee", 0.9, "winter", "dorf"))
	await _speichere(b, "Wetter: Regen · Sturm mit Blitz · Nebel am Morgen · Schnee im Winter" + reihe, ordner.path_join("wetter.png"))  # i18n: aus
	b = []
	for jahr in ["fruehling", "sommer", "herbst", "winter"]:
		wetter.setze_jahreszeit(jahr)
		# Je Jahreszeit derselbe Sonnenstand am Nachmittag: Der Wintertag ist kürzer.
		var nachmittag: float = lerpf(wetter.himmel.aufgang(), wetter.himmel.untergang(), 0.72)
		b.append(await _aufnahme(nachmittag, "klar", 1.0, jahr, "dorf"))
	await _speichere(b, "Jahreszeiten: Frühling · Sommer · Herbst · Winter (ohne Schnee)" + reihe, ordner.path_join("jahreszeiten.png"))  # i18n: aus
	var einzeln: Array = [
		["nacht.png", "Nacht: Mond und Sterne, Fenster, Fackeln und Feuerstelle leuchten", 4.2, "klar", 1.0, "sommer", 61.0, false],  # i18n: aus
		["regen.png", "Regen: fallende Tropfen, dunkler nasser Boden mit Schimmer, keine Wasserfläche", 14.0, "regen", 1.0, "sommer", "dorf", false],  # i18n: aus
		["sturm.png", "Sturm am Abend: schräger Regen im starken Wind, ein Blitz erhellt das Dorf", 19.6, "sturm", 1.0, "sommer", 75.0, true],  # i18n: aus
		["schnee.png", "Schnee: fallende Flocken, dünne weiße Schicht auf Boden, Dächern und Bäumen", 15.0, "schnee", 1.0, "winter", "dorf", false],  # i18n: aus
		["nebel.png", "Nebel am Morgen: das Land verschwindet in der Tiefe", 7.2, "nebel", 1.0, "herbst", 20.0, false],  # i18n: aus
		["wolken.png", "Wolken: Low-Poly-Wolken ziehen mit dem Wind und werfen Schatten", 15.5, "wolkig", 0.8, "sommer", 150.0, false],  # i18n: aus
	]
	for e in einzeln:
		var bild: Image = await _aufnahme(e[2], e[3], e[4], e[5], e[6], 1.0, e[7])
		await _speichere([bild], e[1], ordner.path_join(e[0]))
	get_tree().quit()
