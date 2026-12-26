extends Node3D
## Aufbau-Inhalt, Biome: Vorschau (scenes/aufbau/demo_biome.tscn).
## Zeigt die sechs Biome nebeneinander mit Boden, Props und Effekten und baut reihum ab:
## Bäume fallen, Fels bricht, Lehm wird gestochen, Korn gemäht und wächst nach, Schafe werden geschoren.
## Dahinter steht ein Katalog aller Props in ihren drei Stufen.
##
## Tasten: 1–6 ein Biom aus der Nähe, 7 Katalog, 0 Übersicht, Leertaste Abbau anhalten, Esc beenden.
## Bilder für entwuerfe/: godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_biome.tscn -- --shots=<Ordner>

const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const Flicken = preload("res://scripts/aufbau/inhalt/biome/bi_flicken.gd")
const Quelle = preload("res://scripts/aufbau/inhalt/biome/bi_quelle.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")
const WIND := preload("res://scripts/aufbau/inhalt/biome/fx/fx_wind.tscn")

const RADIUS := 11.0
const ABSTAND_X := 24.0
const ABSTAND_Z := 13.0
## Hinten die hohen Biome, vorn die flachen: nichts verdeckt sich.
const REIHEN: Array = [["wald", "fels", "lehm"], ["wiese", "korn", "heide"]]
const TITEL := {
	"wiese": "Wiese · Bauland",  # i18n: aus
	"wald": "Wald · Holz",  # i18n: aus
	"fels": "Felsland · Erz",  # i18n: aus
	"lehm": "Lehmhügel · Lehm",  # i18n: aus
	"korn": "Kornaue · Getreide",  # i18n: aus
	"heide": "Heide · Wolle",  # i18n: aus
}
const KATALOG_ORT := Vector3(0, 0, -700)
const SCHRIFT := "res://assets/fonts/Alegreya-Variable.ttf"

var flicken := {}
var kamera: Camera3D
var katalog: Node3D
var abbau_an := true

var _ziel_pos := Vector3.ZERO
var _ziel_blick := Vector3.ZERO
var _blick := Vector3.ZERO
var _uhr := 0.0
var _takt := 0.0
var _reihum := 0
var _zeiger := {}
var _schrift: Font
var _schilder: Array = []
var _katalog_mitte := Vector3.ZERO
var _katalog_tiefe := 40.0


func _ready() -> void:
	_schrift = load(SCHRIFT) if ResourceLoader.exists(SCHRIFT) else null
	add_child(Stimmung.new())
	add_child(WIND.instantiate())
	_grund()
	for j in REIHEN.size():
		for i in REIHEN[j].size():
			var biom: String = REIHEN[j][i]
			var f = Flicken.neu(biom, RADIUS, 3 + i + j * 3)
			f.position = Vector3((i - 1) * ABSTAND_X, 0, (j * 2 - 1) * ABSTAND_Z)
			add_child(f)
			flicken[biom] = f
			_schild(TITEL[biom], f.position + Vector3(0, 1.5, RADIUS + 0.8), 0.038)
	_katalog()
	kamera = Camera3D.new()
	kamera.name = &"Kamera"
	kamera.fov = 38.0
	kamera.far = 400.0
	add_child(kamera)
	zeige("")
	_blick = _ziel_blick
	kamera.position = _ziel_pos
	kamera.look_at(_blick)
	var ordner := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			ordner = a.trim_prefix("--shots=")
	if ordner != "":
		_bilder(ordner)


func _grund() -> void:
	var st := M.begin()
	M.add(st, M.cyl(150.0, 150.0, 0.2, 28), M.at(0, -0.1, -40), F.ERDE, 0.0, 0.0, 0.0)
	M.add(st, M.cyl(130.0, 130.0, 0.2, 24), M.at(KATALOG_ORT.x, -0.1, KATALOG_ORT.z + 40.0), F.ERDE, 0.0, 0.0, 0.0)
	var mi := MeshInstance3D.new()
	mi.name = &"Grund"
	mi.mesh = M.end(st)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _schild(text: String, wo: Vector3, groesse: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _schrift
	l.font_size = 64
	l.pixel_size = groesse
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("#3f3026")
	l.outline_size = 0
	l.position = wo
	add_child(l)
	_schilder.append(l)
	return l


## Alle Rohstoff-Props in voll, halb, leer nebeneinander (je Reihe höchstens zwei Varianten); vorn die Deko.
func _katalog() -> void:
	katalog = Node3D.new()
	katalog.name = &"Katalog"
	katalog.position = KATALOG_ORT
	add_child(katalog)
	var z := 0.0
	for art in P.ROHSTOFFE:
		var breite: float = {"tree": 3.6, "rock": 4.4, "clay": 4.6, "grain": 3.0, "schaf": 2.4}[art]
		var reihe: Array = []
		for v in P.varianten(art):
			for s in P.STUFEN:
				# Der gefällte Baum liegt längs +X und braucht mehr Platz.
				reihe.append([Quelle.neu(art, v, s), breite + (3.2 if art == "tree" and s == P.HALB else 0.0)])
			reihe.append([null, 1.6])
			if reihe.size() >= 8:
				_reihe(reihe, z)
				reihe = []
				z += 7.0 if art == "tree" else 5.2
		if not reihe.is_empty():
			_reihe(reihe, z)
			z += 5.2
	var deko: Array = []
	for art in P.DEKO:
		for v in P.varianten(art):
			var mi := MeshInstance3D.new()
			mi.mesh = P.mesh(art, 0, v)
			deko.append([mi, 3.6 if art in ["holzstapel", "schlot", "stamm"] else 2.0])
		if deko.size() >= 11:
			_reihe(deko, z)
			deko = []
			z += 3.6
	if not deko.is_empty():
		_reihe(deko, z)
	_katalog_mitte = KATALOG_ORT + Vector3(0, 0, z * 0.5 + 1.0)
	_katalog_tiefe = maxf(40.0, z + 6.0)


## Stellt eine Reihe [Knoten oder Lücke, Breite] mittig auf.
func _reihe(teile: Array, z: float) -> void:
	var summe := 0.0
	for t in teile:
		summe += t[1]
	var x := -summe / 2.0
	for t in teile:
		if t[0] != null:
			# Liegende Stämme ragen nach +X: links im Feld beginnen.
			t[0].position = Vector3(x + minf(t[1] * 0.5, 1.8), 0.02, z)
			katalog.add_child(t[0])
		x += t[1]


## Kamera auf ein Biom ("wald" …), den Katalog ("katalog") oder die Übersicht ("").
func zeige(was: String, nah := false) -> void:
	if was == "katalog":
		_ziel_blick = _katalog_mitte
		# Der Katalog wächst mit jeder neuen Variante: die Kamera rückt so weit ab, dass alle Reihen ins Bild passen.
		_ziel_pos = _katalog_mitte + Vector3(0, _katalog_tiefe * 0.95, _katalog_tiefe * 0.85)
	elif flicken.has(was):
		var c: Vector3 = flicken[was].position
		if nah:
			_ziel_blick = c + Vector3(0, 0.6, 4.0)
			_ziel_pos = c + Vector3(0, 6.5, 15.5)
		else:
			_ziel_blick = c + Vector3(0, 1.4, 0)
			_ziel_pos = c + Vector3(0, 9.5, 21)
	else:
		_ziel_blick = Vector3(0, 0, 3.0)
		_ziel_pos = Vector3(0, 38, 67)
	# Die Namensschilder gehören zur Übersicht; aus der Nähe stünden sie im Bild.
	for l in _schilder:
		l.visible = was == ""


func _process(delta: float) -> void:
	_uhr += delta
	var g := 1.0 - exp(-delta * 3.0)
	kamera.position = kamera.position.lerp(_ziel_pos + Vector3(sin(_uhr * 0.15) * 1.2, 0, 0), g)
	_blick = _blick.lerp(_ziel_blick, g)
	kamera.look_at(_blick)
	if abbau_an:
		_takt += delta
		if _takt >= 0.55:
			_takt = 0.0
			schritt()


## Ein Schritt Abbau: reihum in jedem Biom die nächste Quelle eine Stufe weiter; leere wachsen nach.
func schritt() -> void:
	var namen: Array = F.BIOME
	for versuch in namen.size():
		var biom: String = namen[_reihum % namen.size()]
		_reihum += 1
		var q = naechste(biom)
		if q != null:
			weiter(q)
			return


func naechste(biom: String) -> Node3D:
	var liste: Array = flicken[biom].quellen
	if liste.is_empty():
		return null
	var k: int = _zeiger.get(biom, 0)
	_zeiger[biom] = k + 1
	return liste[k % liste.size()]


func weiter(q: Node3D) -> void:
	if q.ist_bewegt():
		return
	if q.ist_leer():
		q.nachwachsen(3.0)
	else:
		q.abbauen()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_0:
			zeige("")
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
			zeige(F.BIOME[event.keycode - KEY_1])
		KEY_7:
			zeige("katalog")
		KEY_SPACE:
			abbau_an = not abbau_an
		KEY_ESCAPE:
			get_tree().quit()


# --- Bilder für entwuerfe/ ----------------------------------------------------------------------

func _warte(sekunden: float) -> void:
	await get_tree().create_timer(sekunden).timeout
	await RenderingServer.frame_post_draw


func _sprung(was: String, nah := false) -> void:
	zeige(was, nah)
	kamera.position = _ziel_pos
	_blick = _ziel_blick


## Speichert das Bild mit einem Beschriftungsstreifen UNTER dem Spielbild.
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
	var n := bilder.size()
	if n == 1:
		aus.blit_rect(bilder[0], Rect2i(0, 0, breite, hoehe), Vector2i.ZERO)
	else:
		# Mehrere Bilder: zwei mal zwei, jedes halb so groß.
		for k in n:
			var klein: Image = bilder[k]
			klein.resize(breite / 2, hoehe / 2, Image.INTERPOLATE_LANCZOS)
			aus.blit_rect(klein, Rect2i(0, 0, breite / 2, hoehe / 2), Vector2i((k % 2) * breite / 2, (k / 2) * hoehe / 2))
	aus.blit_rect(band, Rect2i(0, 0, breite, streifen), Vector2i(0, hoehe))
	aus.save_png(pfad)
	print("Bild: ", pfad)


func _foto() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _bilder(ordner: String) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	abbau_an = false
	_sprung("")
	await _warte(2.0)
	await _speichere([await _foto()], "Sechs Biome des Aufbaus: hinten Wald, Felsland, Lehmhügel – vorn Wiese, Kornaue, Heide", ordner.path_join("biome_uebersicht.png"))  # i18n: aus
	for biom in F.BIOME:
		_sprung(biom)
		await _warte(0.8)
		await _speichere([await _foto()], TITEL[biom], ordner.path_join("biom_%s.png" % biom))
	_sprung("katalog")
	await _warte(0.8)
	await _speichere([await _foto()], "Katalog: jede Rohstoffquelle in den Stufen voll, halb, leer (je Variante) – vorn die Deko", ordner.path_join("katalog_stufen.png"))  # i18n: aus
	# Abbau im Ablauf: je vier Bilder.
	var ablauf := {
		"wald": "Baum fällen: knacken, stürzen, aufschlagen mit Staub und Blättern, Stumpf und Stamm bleiben",  # i18n: aus
		"fels": "Fels brechen: rütteln, Staub und Splitter, Geröll bleibt",  # i18n: aus
		"korn": "Korn mähen: halb gemäht mit Garbe, dann Stoppeln",  # i18n: aus
	}
	for biom in ablauf:
		_sprung(biom, true)
		var liste: Array = flicken[biom].quellen
		# Die vordersten Quellen sind am besten zu sehen.
		liste = liste.duplicate()
		liste.sort_custom(func(a, b): return a.position.z > b.position.z)
		var vorn: Array = liste.slice(0, 7 if biom == "korn" else 3)
		await _warte(0.5)
		var fotos: Array = [await _foto()]
		for q in vorn:
			q.abbauen()
		for t in [0.75, 0.75, 1.3]:
			await _warte(t)
			fotos.append(await _foto())
		await _speichere(fotos, ablauf[biom], ordner.path_join("abbau_%s.png" % biom))
	get_tree().quit()
