extends "res://scripts/aufbau/inhalt/gebaeude/demo_gebaeude.gd"
## Aufbau-Inhalt, Gebäude: Demo der Ausbau-Stufen (sichtbare Aufwertung). Je aufwertbarem Typ eine Reihe: alle
## Ausbau-Stufen nebeneinander, links Stufe 1, daneben je eine Maßfigur (1,8 hoch). Pfeil links/rechts blättert.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://scripts/aufbau/inhalt/gebaeude/demo_ausbau.tscn
## Vorschaubilder (Beschriftung als Streifen unter dem Bild, je Stufe unter ihrem Gebäude):
##   … --resolution 1600x900 -- --shots=<ordner> [--typen=wachturm,dorfplatz]      je Typ ein Bild mit allen Stufen
##   … --resolution 1600x900 -- --einzeln=<ordner> [--typen=wachturm,dorfplatz]    je Typ und Stufe ein Bild

const REIHEN_ABSTAND := 60.0

## typ -> {z, xs: [x je Stufe], mitte, breite, hoch, farbe, knoten}
var reihen := {}
var typen: Array = []


func _ready() -> void:
	_licht()
	_grund()
	kamera = Camera3D.new()
	kamera.fov = 32.0
	kamera.far = 4000.0
	add_child(kamera)
	typen = Gebaeude.Ausbau.STUFEN.keys()
	var volk_i := 0
	for typ in typen:
		_reihe_ausbau(typ, Gebaeude.VOELKER.values()[volk_i % 4], volk_i * REIHEN_ABSTAND)
		volk_i += 1
	zeige(0)
	var wahl: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--typen="):
			wahl = Array(a.get_slice("=", 1).split(","))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_bilder_ausbau.call_deferred(a.get_slice("=", 1), wahl)
		elif a.begins_with("--einzeln="):
			_einzeln_ausbau.call_deferred(a.get_slice("=", 1), wahl)


func _process(_delta: float) -> void:
	pass


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if k.keycode == KEY_RIGHT:
		zeige((_ansicht + 1) % typen.size())
	elif k.keycode == KEY_LEFT:
		zeige((_ansicht + typen.size() - 1) % typen.size())


func _grund() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a3b877")
	mat.roughness = 1.0
	mi.material_override = mat
	add_child(mi)


## Eine Reihe: alle Ausbau-Stufen eines Typs nebeneinander, je eine Maßfigur rechts davor.
func _reihe_ausbau(typ: String, col: Color, z: float) -> void:
	var r := Gebaeude.radius(typ)
	var n := Gebaeude.max_ausbau(typ)
	var xs: Array = []
	var hoch := 0.0
	var halter := Node3D.new()
	halter.name = "reihe_" + typ  # i18n: aus
	add_child(halter)
	for stufe in range(1, n + 1):
		var x := (stufe - 1) * (r * 2.0 + 2.6)
		xs.append(x)
		var mi := Gebaeude.knoten_ausbau(typ, col, stufe)
		mi.position = Vector3(x, 0, z)
		mi.name = "%s_ausbau_%d" % [typ, stufe]  # i18n: aus
		halter.add_child(mi)
		gebaeude.append(mi)
		hoch = maxf(hoch, Gebaeude.hoehe_ausbau(typ, col, stufe))
		var fig := MeshInstance3D.new()
		fig.mesh = _figur(col)
		fig.material_override = Gebaeude.material()
		fig.position = Vector3(x + r + 0.7, 0, z + r * 0.6)
		halter.add_child(fig)
	reihen[typ] = {"z": z, "xs": xs, "mitte": (xs[0] + xs[-1]) * 0.5, "breite": xs[-1] - xs[0] + r * 2.0 + 2.0, "hoch": hoch, "farbe": col, "knoten": halter}
	ansichten.append({"id": typ, "titel": Gebaeude.name_von(typ)})


func zeige(i: int) -> void:
	_ansicht = i
	_rahmen(typen[i])


## Die ganze Reihe eines Typs ins Bild: leicht von oben, schräg von vorn rechts. Die anderen Reihen sind
## ausgeblendet, damit nichts im Hintergrund steht.
func _rahmen(typ: String) -> void:
	var r: Dictionary = reihen[typ]
	for t in reihen:
		(reihen[t].knoten as Node3D).visible = t == typ
	var groesse := get_viewport().get_visible_rect().size
	var seite := float(groesse.x) / maxf(1.0, groesse.y)
	var t := tan(deg_to_rad(kamera.fov * 0.5))
	var dist := maxf((float(r.breite) * 0.5 + 1.2) / (t * seite), (float(r.hoch) * 0.5 + 2.0) / t) * 1.12
	_blick(Vector3(r.mitte, 0, r.z), 0.0, 0.0, 0.4, float(r.hoch) * 0.46, 15.0, dist)


## Streifen unter dem Bild: oben der Titel, darunter je Eintrag {x, text} ein Text unter seinem Gebäude.
func _streifen_stufen(titel: String, eintraege: Array, breite: int) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(breite, 150)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color("#f3e7cc")
	bg.size = vp.size
	vp.add_child(bg)
	var kopf := Label.new()
	kopf.text = titel
	kopf.position = Vector2(0, 6)
	kopf.size = Vector2(breite, 30)
	kopf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kopf.add_theme_font_size_override("font_size", 22)
	kopf.add_theme_color_override("font_color", Color("#4a3a2c"))
	vp.add_child(kopf)
	var feld := float(breite) / maxf(1.0, eintraege.size()) - 12.0
	for i in range(1, eintraege.size()):
		feld = minf(feld, absf(float(eintraege[i].x) - float(eintraege[i - 1].x)) - 14.0)
	feld = maxf(feld, 120.0)
	for e in eintraege:
		var l := Label.new()
		l.text = str(e.text)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(feld, 106)
		l.position = Vector2(clampf(float(e.x) - feld * 0.5, 4.0, breite - feld - 4.0), 40)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", Color("#4a3a2c"))
		vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _speichern_stufen(pfad: String, titel: String, eintraege: Array) -> void:
	for f in 6:
		await RenderingServer.frame_post_draw
	var bild := get_viewport().get_texture().get_image()
	var unten: Image = await _streifen_stufen(titel, eintraege, bild.get_width())
	var out := Image.create(bild.get_width(), bild.get_height() + unten.get_height(), false, Image.FORMAT_RGBA8)
	bild.convert(Image.FORMAT_RGBA8)
	unten.convert(Image.FORMAT_RGBA8)
	out.blit_rect(bild, Rect2i(Vector2i.ZERO, bild.get_size()), Vector2i.ZERO)
	out.blit_rect(unten, Rect2i(Vector2i.ZERO, unten.get_size()), Vector2i(0, bild.get_height()))
	out.save_png(pfad)


## Name für die Bildunterschrift; der Dorfplatz ist im Spiel das Rathaus.
func _titel(typ: String) -> String:
	return "Rathaus (Dorfplatz)" if typ == "dorfplatz" else Gebaeude.name_von(typ)  # i18n: aus


func _dreiecke(typ: String, col: Color, stufe: int) -> int:
	return (Gebaeude.mesh_ausbau(typ, col, stufe) as ArrayMesh).surface_get_array_len(0) / 3


## Je Typ ein Bild: alle Ausbau-Stufen nebeneinander.
func _bilder_ausbau(ordner: String, wahl: Array) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	var nr := 0
	for typ in typen:
		nr += 1
		if not wahl.is_empty() and not wahl.has(typ):
			continue
		var r: Dictionary = reihen[typ]
		_rahmen(typ)
		await RenderingServer.frame_post_draw
		var eintraege: Array = []
		var n := Gebaeude.max_ausbau(typ)
		for stufe in range(1, n + 1):
			# Die Kamera rechnet in der Größe der Leinwand, das Bild hat die Größe des Fensters.
			var punkt := kamera.unproject_position(Vector3(r.xs[stufe - 1], 0, r.z)) * (float(get_window().size.x) / maxf(1.0, get_viewport().get_visible_rect().size.x))
			var text := "Stufe %d" % stufe  # i18n: aus
			if stufe == 1:
				text += "\nheutiges Modell"  # i18n: aus
			else:
				text += "\n" + Gebaeude.ausbau_text(typ, stufe)
			eintraege.append({"x": punkt.x, "text": text})
		await _speichern_stufen("%s/ausbau_%02d_%s.png" % [ordner, nr, typ], "%s  ·  Ausbau-Stufen 1 bis %d" % [_titel(typ), n], eintraege)  # i18n: aus
	get_tree().quit()


## Je Typ und Stufe ein Bild: der Bau schräg von vorn, mit Maßfigur.
func _einzeln_ausbau(ordner: String, wahl: Array) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	for typ in typen:
		if not wahl.is_empty() and not wahl.has(typ):
			continue
		var r: Dictionary = reihen[typ]
		var rad := Gebaeude.radius(typ)
		for t in reihen:
			(reihen[t].knoten as Node3D).visible = t == typ
		for stufe in range(1, Gebaeude.max_ausbau(typ) + 1):
			var hoch := Gebaeude.hoehe_ausbau(typ, r.farbe, stufe)
			var kugel := Vector2(rad + 0.9, hoch * 0.5).length()
			_blick(Vector3(r.xs[stufe - 1], 0, r.z), 0.0, 0.0, 0.55, hoch * 0.46, 20.0, kugel / sin(deg_to_rad(kamera.fov * 0.5)))
			await _speichern("%s/%s_stufe%d.png" % [ordner, typ, stufe], "%s  ·  Ausbau-Stufe %d  ·  %.1f hoch  ·  %d Dreiecke" % [_titel(typ), stufe, hoch, _dreiecke(typ, r.farbe, stufe)])  # i18n: aus
	get_tree().quit()
