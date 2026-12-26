extends Node3D
## Aufbau-Inhalt, Dekor: Demo. Alle Dekor-Teile gruppiert (Wege, Zäune, Vorräte, Markt, Stimmung, Licht) und
## eine Dorfecke, in der alles zusammenspielt – bei Tag und am Abend; dazu die Bodenplatten. Tasten 1–9 und 0
## wechseln die Ansicht.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://scenes/aufbau/demo_dekor.tscn
## Vorschaubilder (Beschriftung als Streifen unter dem Bild): … --resolution 1600x900 -- --shots=<ordner>

const Dekor = preload("res://scripts/aufbau/inhalt/dekor/dekor.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")

const BLOCK := 150.0
## Bodenfarben der Landschaften (Stand scripts/dorf/d_world.gd), nur für die Demo.
const BODEN := {
	"wiese": Color("#9db772"), "wald": Color("#5d7a48"), "fels": Color("#a3a097"),
	"lehm": Color("#b9795e"), "korn": Color("#dcc57c"), "heide": Color("#a9b980"),
}
## Wegenetz der Demo: P Pflaster, p Trampelpfad, M Marktpflaster, m Marktmitte.
const NETZ: Array[String] = [
	"..p....",
	"..p....",
	"PPPPMMM",
	"..P.MmM",
	".pPPMMM",
	".p.....",
]

## Ansichten: {id, titel, text, rahmen (Rect2 am Boden: X, Z), abend}.
var ansichten: Array = []
## Alle gezeigten Dekor-Teile (für den Test).
var teile: Array[MeshInstance3D] = []
var lichter: Array[OmniLight3D] = []
var kamera: Camera3D
var aktuell := 0
var _env: Environment
var _himmel: ProceduralSkyMaterial
var _sonne: DirectionalLight3D
var _fuell: DirectionalLight3D
var _farben: Array = []
## Bodenfläche (X, Z) der Teile seit der letzten Ansicht: daraus stellt sich die Kamera ein.
var _rahmen := Rect2()
var _rahmen_leer := true


func _ready() -> void:
	_farben = Gebaeude.VOELKER.values()
	_licht()
	_boden()
	_wege(0)
	_zaeune(1)
	_vorraete(2)
	_markt(3)
	_stimmung(4)
	_lichter(5)
	_dorf(6)
	_platten(7)
	_platz_mit_mauer(8)
	_garten(9)
	_gartenhof(10)
	_prunk(11)
	_festplatz(12)
	kamera = Camera3D.new()
	kamera.fov = 32.0
	kamera.far = 600.0
	add_child(kamera)
	zeige(0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_bilder.call_deferred(a.get_slice("=", 1))


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and k.keycode >= KEY_1 and k.keycode < KEY_1 + mini(ansichten.size(), 9):
		zeige(k.keycode - KEY_1)
	elif k != null and k.pressed and k.keycode == KEY_0 and ansichten.size() > 9:
		zeige(9)


func _licht() -> void:
	# Licht und Himmel wie im Dorf (d_world.gd): warmes, gedämpftes Licht, Sättigung 0,82.
	_env = Environment.new()
	_himmel = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _himmel
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.7
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.97
	_env.tonemap_white = 5.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.82
	_env.adjustment_contrast = 1.06
	_env.fog_enabled = true
	_env.fog_density = 0.0016
	_env.fog_sky_affect = 0.0
	_env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	_env.ssao_radius = 1.2
	_env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sonne = DirectionalLight3D.new()
	_sonne.shadow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_sonne.shadow_blur = 2.5
	_sonne.shadow_opacity = 0.85
	_sonne.directional_shadow_max_distance = 160.0
	_sonne.rotation_degrees = Vector3(-34, -55, 0)
	add_child(_sonne)
	_fuell = DirectionalLight3D.new()
	_fuell.rotation_degrees = Vector3(-40, 130, 0)
	add_child(_fuell)
	_tageszeit(false)


## Tag oder Abend: Himmel, Sonne, Nebel; abends leuchten Flammen und Laternen und ihre Lichter gehen an.
func _tageszeit(abend: bool) -> void:
	_himmel.sky_top_color = Color("#27304f") if abend else Color("#8db3cf")
	_himmel.sky_horizon_color = Color("#b9805f") if abend else Color("#f2e0c6")
	_himmel.ground_horizon_color = Color("#6f5a52") if abend else Color("#e3d6b8")
	_himmel.ground_bottom_color = Color("#2c3331") if abend else Color("#6f8356")
	_env.ambient_light_color = Color("#7f8fb8") if abend else Color("#f6e4cc")
	_env.ambient_light_energy = 0.42 if abend else 0.5
	_env.fog_light_color = Color("#4d4a5c") if abend else Color("#efdcc4")
	_sonne.light_color = Color("#9fb0d9") if abend else Color("#ffd3a3")
	_sonne.light_energy = 0.32 if abend else 2.15
	_fuell.light_color = Color("#d99a78") if abend else Color("#bccbdb")
	_fuell.light_energy = 0.12 if abend else 0.25
	Dekor.material_abend().set_shader_parameter("abend", 1.0 if abend else 0.0)
	for l in lichter:
		l.visible = abend


func _boden() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 2400)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0, 0, -BLOCK * 3.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#a3b877")
	mat.roughness = 1.0
	mi.material_override = mat
	add_child(mi)


## Flecken Boden in der Farbe einer Landschaft.
func _fleck(col: Color, pos: Vector3, gr: Vector2, rund := true) -> void:
	var mi := MeshInstance3D.new()
	if rund:
		var c := CylinderMesh.new()
		c.top_radius = gr.x
		c.bottom_radius = gr.x
		c.height = 0.02
		c.radial_segments = 14
		mi.mesh = c
	else:
		var q := BoxMesh.new()
		q.size = Vector3(gr.x, 0.02, gr.y)
		mi.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 1.0
	mi.material_override = mat
	mi.position = pos + Vector3(0, 0.008, 0)
	add_child(mi)


func _setze(typ: String, col: Color, pos: Vector3, dreh := 0.0) -> MeshInstance3D:
	var mi := Dekor.knoten(typ, col, true)
	mi.position = pos
	mi.rotation.y = dreh
	mi.name = "%s_%d" % [typ, teile.size()]  # i18n: aus
	add_child(mi)
	teile.append(mi)
	_merke(pos, maxf(Dekor.radius(typ), Dekor.laenge(typ) * 0.5))
	var l := mi.get_node_or_null("Licht") as OmniLight3D  # i18n: aus
	if l != null:
		l.shadow_enabled = false
		lichter.append(l)
	return mi


func _merke(pos: Vector3, r: float) -> void:
	var q := Rect2(pos.x - r, pos.z - r, r * 2.0, r * 2.0)
	_rahmen = q if _rahmen_leer else _rahmen.merge(q)
	_rahmen_leer = false


func _haus(typ: String, col: Color, pos: Vector3, dreh := 0.0) -> void:
	var mi := Gebaeude.knoten(typ, col)
	mi.position = pos
	mi.rotation.y = dreh
	add_child(mi)
	_merke(pos, Gebaeude.radius(typ))


func _schild(text: String, pos: Vector3, gross := 64) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = gross
	l.pixel_size = 0.012
	l.modulate = Color("#4a3a2c")
	l.outline_modulate = Color("#f3e7cc")
	l.outline_size = 14
	l.position = pos
	add_child(l)
	_merke(pos, 1.0)


func _platz(typ: String, luft: float) -> float:
	return maxf(Dekor.radius(typ), 1.25) + luft


## Teile nebeneinander mit Namen davor, um die Stelle mitte herum.
func _zeile(typen: Array, mitte: Vector3, luft := 0.6, schrift := 34) -> void:
	var breite := 0.0
	for typ in typen:
		breite += _platz(typ, luft) * 2.0
	var x := -breite * 0.5
	var i := 0
	var vorn := 1.0
	for typ in typen:
		vorn = maxf(vorn, Dekor.radius(typ))
	for typ in typen:
		var halb := _platz(typ, luft)
		x += halb
		_setze(typ, _farben[i % 4], mitte + Vector3(x, 0, 0))
		var name_ := Dekor.name_von(typ).replace(" (", "\n(")
		if not name_.contains("\n"):
			name_ = name_.replace(" ", "\n")
		# Mehrzeilige Schilder stehen höher, damit die untere Zeile nicht im Boden steckt.
		_schild(name_, mitte + Vector3(x, 0.1 + (name_.count("\n") + 1) * schrift * 0.0085, vorn + 1.4), schrift)
		x += halb
		i += 1


## Abschnitte aneinanderreihen: ab start in Richtung dreh (0 = +X); gibt das Ende zurück.
func _kette(typen: Array, col: Color, start: Vector3, dreh: float) -> Vector3:
	var dir := Vector3(cos(dreh), 0, -sin(dreh))
	var p := start
	for typ in typen:
		var lang := Dekor.laenge(typ)
		if lang <= 0.0:
			lang = 0.8
		_setze(typ, col, p + dir * lang * 0.5, dreh)
		p += dir * lang
	return p


func _ist_weg(i: int, j: int) -> bool:
	return j >= 0 and j < NETZ.size() and i >= 0 and i < NETZ[j].length() and NETZ[j][i] != "."


## Wegstück aus den Anschlüssen (w −X, s +Z, o +X, n −Z).
func _wk(art: String, col: Color, pos: Vector3, w: bool, s: bool, o: bool, n: bool) -> void:
	var k := Dekor.weg_kachel(art, w, s, o, n)
	_setze(k.typ, col, pos, k.dreh)


## Schließt eine Ansicht ab: Alles, was seit der letzten gesetzt wurde, gehört ins Bild.
func _ansicht(id: String, titel: String, text: String, abend := false) -> void:
	ansichten.append({"id": id, "titel": titel, "text": text, "rahmen": _rahmen, "abend": abend})
	_rahmen_leer = true


# --- Ansichten --------------------------------------------------------------------

func _wege(nr: int) -> void:
	var z0 := -BLOCK * nr
	var col: Color = _farben[0]
	# Hinten: ein Netz, aus den Kacheln gelegt (weg_kachel wählt Stück und Drehung).
	var netz := Vector3(0, 0, z0 - 20.0)
	for j in NETZ.size():
		for i in NETZ[j].length():
			var c := NETZ[j][i]
			var pos := netz + Vector3(i * 4.0, 0, j * 4.0)
			match c:
				".":
					pass
				"M":
					_setze("marktpflaster", col, pos)
				"m":
					_setze("marktmitte", col, pos)
				_:
					_wk("pflaster" if c == "P" else "pfad", col, pos, _ist_weg(i - 1, j), _ist_weg(i, j + 1), _ist_weg(i + 1, j), _ist_weg(i, j - 1))
	# Rechts: die Brücke über den trockenen Graben, Pflaster auf beiden Seiten.
	var br := netz + Vector3(40.0, 0, 8.0)
	for k in 5:
		_setze("graben", col, br + Vector3(0, 0, (k - 2) * 4.0))
	_setze("bruecke", col, br)
	for sx in [-1.0, 1.0]:
		_setze("pflaster_gerade", col, br + Vector3(sx * 5.0, 0, 0))
	_schild(Dekor.name_von("bruecke") + " · " + Dekor.name_von("graben"), br + Vector3(0, 0.35, 11.5), 44)
	# Vorn: jedes Stück einzeln.
	for art in Dekor.WEG_ARTEN:
		var zeile: Array = []
		for form in Dekor.WEG_FORMEN:
			zeile.append("%s_%s" % [art, form])
		if art == "pflaster":
			zeile.append_array(["marktpflaster", "marktmitte"])
		_zeile(zeile, Vector3(26.0, 0, z0 + 9.0 + Dekor.WEG_ARTEN.find(art) * 8.5), 0.5, 40)
	_ansicht("wege", "Wege", "Wege und Plätze  ·  hinten ein gelegtes Netz mit Marktplatz, rechts Brücke über den trockenen Graben, vorn jedes Stück einzeln (Kachel 4 × 4)")  # i18n: aus


func _zaeune(nr: int) -> void:
	var z0 := -BLOCK * nr
	var col: Color = _farben[3]
	_zeile(["holzzaun", "zauntor", "flechtzaun", "lesesteine", "steinmauer", "mauerpfeiler", "mauertor"], Vector3(17.0, 0, z0 + 3.0), 0.5, 40)
	# Hinten links: Koppel aus Holzzaun mit Gatter.
	var p := Vector3(2, 0, z0 - 4.0)
	p = _kette(["holzzaun", "zauntor", "holzzaun"], col, p, 0.0)
	p = _kette(["holzzaun", "holzzaun"], col, p, PI * 0.5)
	p = _kette(["holzzaun", "holzzaun", "holzzaun"], col, p, PI)
	_kette(["holzzaun", "holzzaun"], col, p, -PI * 0.5)
	_setze("heuhaufen", col, Vector3(5, 0, z0 - 8.5))
	_setze("heuhaufen", col, Vector3(8, 0, z0 - 9.5), 1.0)
	_setze("deko_wiese", col, Vector3(11, 0, z0 - 7.0))
	# Hinten rechts: Mauerwinkel mit Tor und Pfeilern.
	p = Vector3(18, 0, z0 - 4.0)
	p = _kette(["mauerpfeiler", "steinmauer", "mauertor", "steinmauer", "mauerpfeiler"], col, p, 0.0)
	p = _kette(["steinmauer", "steinmauer", "mauerpfeiler"], col, p + Vector3(-0.4, 0, -0.4), PI * 0.5)
	# Feldgrenzen um ein Kornfeld.
	_fleck(BODEN.korn, Vector3(24, 0, z0 - 9.5), Vector2(8, 5), false)
	_kette(["flechtzaun", "flechtzaun"], col, Vector3(20, 0, z0 - 7.0), 0.0)
	_kette(["lesesteine", "lesesteine"], col, Vector3(20, 0, z0 - 12.0), 0.0)
	_setze("deko_korn", col, Vector3(22.5, 0, z0 - 9.5))
	_setze("vogelscheuche", col, Vector3(25.5, 0, z0 - 9.8))
	_ansicht("zaun", "Zäune", "Zäune, Mauern und Feldgrenzen  ·  Abschnitte von 4 entlang X, hinten aneinandergereiht (Koppel mit Gatter, Mauer mit Tor und Pfeilern)")  # i18n: aus


func _vorraete(nr: int) -> void:
	var z0 := -BLOCK * nr
	_zeile(["heuhaufen", "holzstapel", "faesser", "kisten", "sackstapel"], Vector3(8.8, 0, z0 + 5.5), 0.5, 34)
	var x0 := 1.6
	for w in Dekor.WAREN.size():
		for stufe in [1, 2, 3]:
			_setze("lager_%s_%d" % [Dekor.WAREN[w], stufe], _farben[w % 4], Vector3(x0 + w * 3.6, 0, z0 - 1.0 - (stufe - 1) * 3.2))
		_schild(Dekor.name_von("lager_%s_1" % Dekor.WAREN[w]).get_slice(" ", 1), Vector3(x0 + w * 3.6, 0.35, z0 + 1.2), 40)
	_ansicht("lager", "Vorräte", "Vorräte  ·  hinten die sichtbare Lager-Füllung je Rohstoff (Holz, Ziegel, Korn, Wolle, Erz) in drei Stufen: vorn wenig, hinten voll")  # i18n: aus


func _markt(nr: int) -> void:
	var z0 := -BLOCK * nr
	_zeile(["marktstand", "marktstand_tuch", "verkaufstisch_korn", "verkaufstisch_wolle", "verkaufstisch_ton", "verkaufstisch_erz", "brunnen"], Vector3(0, 0, z0 - 11.0), 0.45, 30)
	_zeile(["banner", "fahne", "wimpel", "wimpelkette", "bank", "pflanzkuebel"], Vector3(0, 0, z0), 0.45, 30)
	_zeile(["wegweiser", "wegweiser_wald", "wegweiser_fels", "wegweiser_lehm", "wegweiser_korn", "wegweiser_heide", "wegweiser_wiese"], Vector3(0, 0, z0 + 6.5), 0.3, 30)
	_ansicht("markt", "Markt", "Markt und Dorfleben  ·  Tuch, Banner und Bänder tragen die Farbe des Volks, Banner auch sein Symbol; Wegweiser zeigen Symbole statt Text")  # i18n: aus


func _stimmung(nr: int) -> void:
	var z0 := -BLOCK * nr
	for i in Dekor.BIOME.size():
		var biom := Dekor.BIOME[i]
		var m := Vector3((i % 3) * 8.0, 0, z0 - 4.5 - (1 - i / 3) * 9.0)
		_fleck(BODEN[biom], m, Vector2(3.2, 3.2))
		var liste: Array = Dekor.fuer_biom(biom)
		_setze(liste[0], _farben[1], m + Vector3(-1.3, 0, 0.9))
		_setze(liste[0], _farben[1], m + Vector3(1.6, 0, 1.4), 2.0)
		_setze(liste[0], _farben[1], m + Vector3(0.4, 0, -1.8), 4.0)
		_schild(Dekor.name_von(liste[0]).get_slice(" ", 1), m + Vector3(0, 0.45, 4.2), 40)
	_zeile(["blumenbeet", "laubhaufen", "vogelscheuche"], Vector3(8.0, 0, z0 + 3.0), 0.9, 40)
	_zeile(["hackklotz", "schubkarre", "bienenstand", "steinmann", "futterraufe", "kuerbisbeet"], Vector3(8.0, 0, z0 + 8.0), 0.9, 40)
	_ansicht("stimmung", "Stimmung", "Stimmung  ·  hinten Beiwerk je Landschaft (Wiese, Wald, Felsland, Lehmhügel, Kornaue, Heide), vorn Blumenbeet, Laub, Vogelscheuche, Hackklotz, Schubkarre, Bienenstand, Steinmann, Futterraufe, Kürbisbeet")  # i18n: aus


func _lichter(nr: int) -> void:
	var z0 := -BLOCK * nr
	var col: Color = _farben[0]
	for i in 3:
		var typ: String = ["fackel", "laterne", "lagerfeuer"][i]
		_setze(typ, col, Vector3(3.0 + i * 6.0, 0, z0))
		_schild(Dekor.name_von(typ), Vector3(3.0 + i * 6.0, 0.35, z0 + 3.6), 40)
	# Etwas zum Anleuchten.
	_setze("bank", col, Vector3(1.2, 0, z0 - 1.4), 0.4)
	_setze("verkaufstisch_korn", col, Vector3(7.0, 0, z0 - 1.8))
	_setze("banner", col, Vector3(11.4, 0, z0 - 2.0))
	_setze("kisten", col, Vector3(17.6, 0, z0 - 1.2))
	_ansicht("licht", "Licht", "Licht am Abend  ·  Fackel, Laterne, Lagerfeuer: Flamme und Glas leuchten im Abend-Material, je Teil ein Lichtpunkt (Dekor.licht)", true)  # i18n: aus


## Dorfecke: Marktplatz mit Ständen, Brunnen und Bannern, Mauer mit Tor, Lagerhaus mit Vorräten, Kornfeld.
func _dorf(nr: int) -> void:
	var o := Vector3(0, 0, -BLOCK * nr)
	var col: Color = _farben[0]
	# Marktplatz 3 × 3 Kacheln.
	for i in [-1, 0, 1]:
		for j in [-1, 0, 1]:
			_setze("marktmitte" if i == 0 and j == 0 else "marktpflaster", col, o + Vector3(i * 4.0, 0, j * 4.0))
	# Wege: nach Norden durchs Tor, nach Süden mit Abzweig, Trampelpfad nach Osten am Feld entlang.
	_wk("pflaster", col, o + Vector3(0, 0, -8), false, true, false, true)
	_wk("pfad", col, o + Vector3(0, 0, -12), false, true, false, true)
	_wk("pfad", col, o + Vector3(0, 0, -16), false, true, false, false)
	_wk("pflaster", col, o + Vector3(0, 0, 8), true, true, false, true)
	_wk("pflaster", col, o + Vector3(-4, 0, 8), true, false, true, false)
	_wk("pflaster", col, o + Vector3(-8, 0, 8), false, false, true, false)
	_wk("pflaster", col, o + Vector3(0, 0, 12), false, false, false, true)
	_wk("pfad", col, o + Vector3(8, 0, 4), true, false, true, false)
	_wk("pfad", col, o + Vector3(12, 0, 4), true, true, false, false)
	_wk("pfad", col, o + Vector3(12, 0, 8), false, false, false, true)
	# Markt.
	_setze("marktstand", col, o + Vector3(-3.7, 0, -4.3))
	_setze("marktstand_tuch", col, o + Vector3(3.7, 0, -4.3))
	_setze("verkaufstisch_korn", col, o + Vector3(-4.9, 0, 2.6), PI * 0.5)
	_setze("verkaufstisch_ton", col, o + Vector3(4.9, 0, 3.8), -PI * 0.5)
	_setze("brunnen", col, o + Vector3(4.2, 0, -0.2))
	_setze("bank", col, o + Vector3(-5.2, 0, -0.9), PI * 0.5)
	_setze("bank", col, o + Vector3(1.9, 0, 5.2), PI)
	for sx in [-1.0, 1.0]:
		_setze("banner", col, o + Vector3(sx * 3.3, 0, 6.5))
		_setze("pflanzkuebel", col, o + Vector3(sx * 5.6, 0, 5.6))
		_setze("pflanzkuebel", col, o + Vector3(sx * 6.2, 0, -5.9))
		_setze("laterne", col, o + Vector3(sx * 6.6, 0, 1.4), 0.0 if sx < 0.0 else PI)
		_setze("fackel", col, o + Vector3(sx * 2.7, 0, -8.6))
	_setze("wimpelkette", col, o + Vector3(0, 0, 6.5))
	_setze("fahne", col, o + Vector3(-6.6, 0, -7.6))
	_setze("wegweiser", col, o + Vector3(2.4, 0, 9.4))
	# Mauer im Norden mit Tor, dahinter zwei Häuser mit Garten.
	var p := _kette(["mauerpfeiler", "steinmauer", "steinmauer", "steinmauer"], col, o + Vector3(-14.8, 0, -9.6), 0.0)
	p = _kette(["mauertor", "steinmauer", "steinmauer", "steinmauer", "mauerpfeiler"], col, p, 0.0)
	_haus("huette", col, o + Vector3(-7.5, 0, -15.0))
	_haus("wohnhaus_mittel", col, o + Vector3(7.5, 0, -15.5))
	_setze("blumenbeet", col, o + Vector3(-7.5, 0, -11.6))
	_setze("blumenbeet", col, o + Vector3(5.6, 0, -11.6))
	_setze("laubhaufen", col, o + Vector3(11.6, 0, -11.8))
	_setze("deko_wiese", col, o + Vector3(-11.5, 0, -12.2))
	# Lagerhaus im Westen: die Füllung steht sichtbar davor.
	_haus("lager", col, o + Vector3(-14.5, 0, -3.0))
	_setze("lager_holz_3", col, o + Vector3(-10.6, 0, -4.4), PI * 0.5)
	_setze("lager_lehm_2", col, o + Vector3(-10.6, 0, -1.6), PI * 0.5)
	_setze("lager_getreide_3", col, o + Vector3(-12.8, 0, 1.2))
	_setze("lager_wolle_1", col, o + Vector3(-15.6, 0, 1.2))
	_setze("lager_erz_2", col, o + Vector3(-18.2, 0, 0.6), 0.3)
	_setze("faesser", col, o + Vector3(-17.6, 0, -3.6))
	_setze("holzstapel", col, o + Vector3(-14.6, 0, -6.4))
	_setze("kisten", col, o + Vector3(-9.2, 0, 2.4))
	# Kornfeld im Osten: Flechtzaun mit Gatter, Garben, Heu, Vogelscheuche.
	_fleck(BODEN.korn, o + Vector3(15.0, 0, -3.4), Vector2(11.6, 7.6), false)
	p = _kette(["flechtzaun", "flechtzaun", "flechtzaun"], col, o + Vector3(9, 0, -7.4), 0.0)
	p = _kette(["flechtzaun", "flechtzaun"], col, p, -PI * 0.5)
	p = _kette(["flechtzaun", "zauntor", "flechtzaun"], col, p, PI)
	_kette(["lesesteine", "lesesteine"], col, p, PI * 0.5)
	for q in [Vector2(11.5, -5.5), Vector2(14.5, -4.6), Vector2(17.5, -5.8), Vector2(12.6, -2.2)]:
		_setze("deko_korn", col, o + Vector3(q.x, 0, q.y), q.x)
	_setze("vogelscheuche", col, o + Vector3(15.6, 0, -2.6), 0.3)
	_setze("heuhaufen", col, o + Vector3(18.8, 0, -1.8))
	_setze("sackstapel", col, o + Vector3(16.6, 0, 1.4))
	# Lagerfeuer im Südosten.
	_setze("lagerfeuer", col, o + Vector3(8.2, 0, 10.6), 0.5)
	_setze("bank", col, o + Vector3(8.4, 0, 8.4))
	_setze("deko_wald", col, o + Vector3(-10.5, 0, 11.5))
	_setze("deko_heide", col, o + Vector3(16.5, 0, 9.5))
	_setze("deko_fels", col, o + Vector3(-18.5, 0, 8.0))
	var rahmen := _rahmen
	_ansicht("dorf", "Dorfecke", "Dorfecke der Handelsliga  ·  alles aus Dekor-Teilen gelegt; die drei Häuser stammen aus der Gebäude-Bibliothek")  # i18n: aus
	_rahmen = rahmen
	_ansicht("dorf_abend", "Dorfecke am Abend", "Dorfecke am Abend  ·  dieselben Teile; Laternen, Fackeln und Lagerfeuer leuchten und werfen Licht", true)  # i18n: aus


## Bodenplatten: jede Platte einzeln, vorn die Mauer-Anschluss-Teile je an einem Stück Mauer.
func _platten(nr: int) -> void:
	var z0 := -BLOCK * nr
	var col: Color = _farben[0]
	var platten := Dekor.typen_kategorie("platte")
	var halb := (platten.size() + 1) / 2
	_zeile(platten.slice(0, halb), Vector3(0, 0, z0 - 15.0), 0.35, 30)
	_zeile(platten.slice(halb), Vector3(0, 0, z0 - 7.0), 0.35, 30)
	var teile_mauer := Dekor.typen_kategorie("platte_mauer")
	for i in teile_mauer.size():
		var typ := teile_mauer[i]
		var mauer := Vector2((i - (teile_mauer.size() - 1) * 0.5) * 6.4, z0 + 1.0)
		var lage := Dekor.platte_an_mauer(typ, mauer, 0.0)
		_setze(typ, col, Vector3(lage.pos.x, 0, lage.pos.y), lage.dreh)
		_setze("mauerpfeiler" if Dekor.mass(typ).x < 4.0 else "steinmauer", col, Vector3(mauer.x, 0, mauer.y))
		_schild(Dekor.name_von(typ).replace(" (", "\n("), Vector3(mauer.x, 0.6, z0 + 4.6), 30)
	_ansicht("platten", "Bodenplatten", "Bodenplatten  ·  Kachel 4 × 4 wie die Wege, flach, liegen unter Häusern und Dekor  ·  vorn die Teile, die an Mauern andocken")  # i18n: aus


## Platz aus Platten mit Mauer: Die Mauer im Norden trägt innen den Wehrgang (Streifen bündig bis an die
## Platten), die Mauer im Süden steht magnetisch auf den Plattenkanten, außen die Bordkante.
func _platz_mit_mauer(nr: int) -> void:
	var o := Vector3(0, 0, -BLOCK * nr)
	var col: Color = _farben[0]
	var muster := [
		["platte_kopfstein", "platte_kopfstein", "platte_kopfstein", "platte_kopfstein", "platte_kopfstein", "platte_rasenkante", "platte_rasen"],
		["platte_marmor", "platte_marmor", "platte_mosaik", "platte_marmor", "platte_marmor", "platte_rasenkante", "platte_trittsteine"],
		["platte_fliesen", "platte_fliesen", "platte_ziegel", "platte_terrakotta", "platte_terrakotta", "platte_rasenkante", "platte_rasen"],
	]
	for j in muster.size():
		for i in muster[j].size():
			var typ: String = muster[j][i]
			# Die Steinkante der Rasenkante zeigt zum Platz (Kante −Z nach Westen).
			_setze(typ, col, o + Vector3(i * 4.0, 0, j * 4.0), PI * 0.5 if typ == "platte_rasenkante" else 0.0)
	for i in 7:
		# Norden: Mauer zwei Einheiten vor den Platten, der Wehrgang füllt genau den Streifen dazwischen.
		var mauer := Vector2(o.x + i * 4.0, o.z - 4.0)
		_setze("steinmauer", col, Vector3(mauer.x, 0, mauer.y))
		var innen := Dekor.platte_an_mauer("mauer_wehrgang" if i < 5 else "mauer_bohlengang", mauer, 0.0)
		_setze("mauer_wehrgang" if i < 5 else "mauer_bohlengang", col, Vector3(innen.pos.x, 0, innen.pos.y), innen.dreh)
		var aussen := Dekor.platte_an_mauer("mauer_bordkante", mauer, 0.0, -1)
		_setze("mauer_bordkante", col, Vector3(aussen.pos.x, 0, aussen.pos.y), aussen.dreh)
		# Süden: Die Mauer rastet auf die Kante der Platte, die dem Zeiger am nächsten liegt.
		var platte := Vector2(o.x + i * 4.0, o.z + 8.0)
		var k := Dekor.mauer_an_platte(muster[2][i], platte, 0.0, platte + Vector2(0.3, 3.0))
		_setze("mauertor" if i == 2 else "steinmauer", col, Vector3(k.pos.x, 0, k.pos.y), k.dreh)
		if i != 2:
			var sockel := Dekor.platte_an_mauer("mauer_sockel", k.pos, k.dreh)
			_setze("mauer_sockel", col, Vector3(sockel.pos.x, 0, sockel.pos.y), sockel.dreh)
	for ecke in [Vector2(-2, -4), Vector2(26, -4), Vector2(-2, 10), Vector2(26, 10)]:
		_setze("mauer_eckplatte", col, o + Vector3(ecke.x, 0, ecke.y))
		_setze("mauerpfeiler", col, o + Vector3(ecke.x, 0, ecke.y))
	# Leben auf dem Platz: Die Platten liegen als Schicht unter Haus und Dekor.
	_haus("lager", col, o + Vector3(15.6, 0, 0.6), -0.2)
	_setze("marktstand", col, o + Vector3(1.2, 0, 0.6), 0.1)
	_setze("verkaufstisch_ton", col, o + Vector3(5.6, 0, 0.2))
	_setze("banner", col, o + Vector3(5.2, 0, 2.6))
	_setze("banner", col, o + Vector3(10.8, 0, 2.6))
	_setze("bank", col, o + Vector3(8.0, 0, 7.2), PI)
	_setze("pflanzkuebel", col, o + Vector3(0.0, 0, 7.6))
	_setze("pflanzkuebel", col, o + Vector3(16.0, 0, 7.6))
	_setze("laterne", col, o + Vector3(3.6, 0, 6.0))
	_setze("faesser", col, o + Vector3(12.4, 0, 8.6))
	_setze("blumenbeet", col, o + Vector3(24.4, 0, 0.4))
	_setze("bank", col, o + Vector3(24.6, 0, 8.2), PI * 0.5)
	_setze("bienenstand", col, o + Vector3(22.2, 0, 8.6))
	_ansicht("platz", "Platz mit Mauer", "Platz aus Bodenplatten  ·  hinten Mauer mit Wehrgang und Bohlengang, vorn rasten Mauer und Tor auf die Plattenkanten")  # i18n: aus


## Garten, Hof und Markt: jedes Teil einzeln.
func _garten(nr: int) -> void:
	var z0 := -BLOCK * nr
	_zeile(["hecke", "heckenbogen", "waescheleine", "spalier", "pergola", "sonnensegel"], Vector3(0, 0, z0 - 9.5), 0.45, 30)
	_zeile(["obstbaum", "zierbaum", "rosenbeet", "blumentreppe", "steinbank", "feuerschale"], Vector3(0, 0, z0 - 1.5), 0.45, 30)
	_zeile(["heuballen", "handkarren", "fassstapel", "vogelhaus", "grenzstein"], Vector3(0, 0, z0 + 5.5), 0.45, 30)
	_ansicht("garten", "Garten und Hof", "Garten, Hof und Markt  ·  17 Teile, Stufe 1 bis 3  ·  Hecke, Heckenbogen, Wäscheleine und Spalier lassen sich reihen")  # i18n: aus


## Ein Garten hinter der Hecke: Rasenplatten mit Trittsteinen, Pergola, Obstbäume, Beete, Wäsche; davor der Hof.
func _gartenhof(nr: int) -> void:
	var o := Vector3(0, 0, -BLOCK * nr)
	var col: Color = _farben[1]
	for i in 4:
		for j in 3:
			_setze("platte_trittsteine" if j == 1 else "platte_rasen", col, o + Vector3(i * 4.0, 0, j * 4.0))
		# Hecken sind 4 lang wie die Mauern: Sie stehen auf den Plattenkanten.
		_setze("hecke", col, o + Vector3(i * 4.0, 0, -2.0))
		_setze("hecke", col, o + Vector3(i * 4.0, 0, 10.0))
	for j in 3:
		_setze("heckenbogen" if j == 1 else "hecke", col, o + Vector3(-2.0, 0, j * 4.0), PI * 0.5)
		_setze("heckenbogen" if j == 1 else "hecke", col, o + Vector3(14.0, 0, j * 4.0), PI * 0.5)
	_setze("pergola", col, o + Vector3(10.6, 0, 0.4))
	_setze("steinbank", col, o + Vector3(10.6, 0, 0.1))
	_setze("obstbaum", col, o + Vector3(1.0, 0, 0.2))
	_setze("obstbaum", col, o + Vector3(4.8, 0, 0.5), 2.0)
	_setze("blumentreppe", col, o + Vector3(7.4, 0, -0.7))
	_setze("rosenbeet", col, o + Vector3(2.4, 0, 8.3))
	_setze("rosenbeet", col, o + Vector3(5.6, 0, 8.3))
	_setze("waescheleine", col, o + Vector3(10.2, 0, 7.8))
	_setze("vogelhaus", col, o + Vector3(0.0, 0, 6.6))
	_setze("zierbaum", col, o + Vector3(-0.7, 0, 2.3))
	_setze("zierbaum", col, o + Vector3(-0.7, 0, 5.7))
	_setze("spalier", col, o + Vector3(13.2, 0, 1.0), PI * 0.5)
	_setze("spalier", col, o + Vector3(13.2, 0, 7.0), PI * 0.5)
	_setze("feuerschale", col, o + Vector3(7.6, 0, 6.4))
	# Der Hof davor und daneben.
	_setze("grenzstein", col, o + Vector3(-3.6, 0, 9.0))
	_setze("handkarren", col, o + Vector3(-5.0, 0, 3.0), 0.4)
	_setze("sonnensegel", col, o + Vector3(18.6, 0, 3.6))
	_setze("verkaufstisch_korn", col, o + Vector3(18.6, 0, 3.4))
	_setze("fassstapel", col, o + Vector3(21.8, 0, 5.0), 0.3)
	_setze("heuballen", col, o + Vector3(18.2, 0, 8.6))
	_ansicht("garten_hof", "Garten hinter der Hecke", "Garten hinter der Hecke  ·  Hecken und Heckenbögen stehen auf den Kanten der Rasenplatten, rechts der Hof mit Sonnensegel")  # i18n: aus


## Prunk und Fest: jedes Teil einzeln.
func _prunk(nr: int) -> void:
	var z0 := -BLOCK * nr
	_zeile(["girlande", "festlaeufer", "fahnenreihe", "ehrenbogen", "prunkfahne"], Vector3(0, 0, z0 - 12.5), 0.45, 30)
	_zeile(["festbaum", "wappenschild", "sonnenuhr", "ziersaeule", "glockenstuhl"], Vector3(0, 0, z0 - 1.5), 0.6, 30)
	_zeile(["denkmalsockel", "kandelaber", "blumenschale", "standbild", "denkmal"], Vector3(0, 0, z0 + 5.5), 0.6, 30)
	_ansicht("prunk", "Prunk und Fest", "Prunk und Fest  ·  15 Teile, Stufe 2 bis 5  ·  Tuch, Bänder und Symbole tragen die Farbe des Volks")  # i18n: aus


## Festplatz am Abend: Marmor und Mosaik, Denkmal in der Mitte, Ehrenbogen, Festläufer, Fahnen, Kandelaber.
func _festplatz(nr: int) -> void:
	var o := Vector3(0, 0, -BLOCK * nr)
	var col: Color = _farben[3]
	for i in 5:
		for j in 3:
			var rand := i == 0 or i == 4 or j == 0
			_setze("platte_mosaik" if i == 2 and j == 1 else ("platte_fliesen" if rand else "platte_marmor"), col, o + Vector3(i * 4.0, 0, j * 4.0))
	_setze("denkmal", col, o + Vector3(8.0, 0, 4.0))
	_setze("ehrenbogen", col, o + Vector3(8.0, 0, 10.0))
	_setze("festlaeufer", col, o + Vector3(8.0, 0, 8.2), PI * 0.5)
	for sx in [-1.0, 1.0]:
		_setze("girlande", col, o + Vector3(8.0 + sx * 4.0, 0, 10.0))
		_setze("girlande", col, o + Vector3(8.0 + sx * 8.0, 0, 10.0))
		_setze("fahnenreihe", col, o + Vector3(8.0 + sx * 6.0, 0, -1.6))
		_setze("kandelaber", col, o + Vector3(8.0 + sx * 3.6, 0, 7.0))
		_setze("kandelaber", col, o + Vector3(8.0 + sx * 3.6, 0, 1.0))
		_setze("ziersaeule", col, o + Vector3(8.0 + sx * 1.9, 0, 1.2))
		_setze("wappenschild", col, o + Vector3(8.0 + sx * 5.4, 0, 8.4))
		_setze("feuerschale", col, o + Vector3(8.0 + sx * 9.0, 0, 8.6))
	_setze("prunkfahne", col, o + Vector3(8.0, 0, -1.2))
	_setze("standbild", col, o + Vector3(1.2, 0, 4.0), 0.3)
	_setze("blumenschale", col, o + Vector3(14.8, 0, 4.0))
	_setze("festbaum", col, o + Vector3(14.6, 0, 8.4))
	_setze("glockenstuhl", col, o + Vector3(0.4, 0, 0.2), 0.3)
	_setze("sonnenuhr", col, o + Vector3(1.4, 0, 8.4))
	_setze("denkmalsockel", col, o + Vector3(15.6, 0, 0.2))
	_ansicht("festplatz", "Festplatz am Abend", "Festplatz am Abend  ·  Denkmal auf dem Mosaik, Ehrenbogen mit Festläufer, Girlanden, Fahnen; Kandelaber und Feuerschalen leuchten", true)  # i18n: aus


func zeige(i: int) -> void:
	aktuell = i
	var a: Dictionary = ansichten[i]
	_tageszeit(bool(a.abend))
	# Die Kamera rückt so weit ab, bis die ganze Bodenfläche der Ansicht im Bild liegt.
	var r: Rect2 = a.rahmen
	var neig := deg_to_rad(44.0)
	var ziel := Vector3(r.get_center().x, 0.8, r.get_center().y + r.size.y * 0.05)
	var dist := 6.0
	while dist < 500.0:
		kamera.position = ziel + Vector3(0, sin(neig), cos(neig)) * dist
		kamera.look_at(ziel)
		if _im_bild(r):
			break
		dist *= 1.04


func _im_bild(r: Rect2) -> bool:
	var gr := get_viewport().get_visible_rect().size
	for hoch in [0.0, 3.0]:
		for ecke in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			var p := Vector3(ecke.x, hoch, ecke.y)
			if kamera.is_position_behind(p):
				return false
			var s := kamera.unproject_position(p)
			if s.x < gr.x * 0.02 or s.x > gr.x * 0.98 or s.y < gr.y * 0.03 or s.y > gr.y * 0.97:
				return false
	return true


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
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("#4a3a2c"))
	vp.add_child(l)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _bilder(ordner: String) -> void:
	DirAccess.make_dir_recursive_absolute(ordner)
	for i in ansichten.size():
		zeige(i)
		for f in 8:
			await RenderingServer.frame_post_draw
		var bild := get_viewport().get_texture().get_image()
		var unten: Image = await _streifen(ansichten[i].text, bild.get_width())
		var out := Image.create(bild.get_width(), bild.get_height() + unten.get_height(), false, Image.FORMAT_RGBA8)
		bild.convert(Image.FORMAT_RGBA8)
		unten.convert(Image.FORMAT_RGBA8)
		out.blit_rect(bild, Rect2i(Vector2i.ZERO, bild.get_size()), Vector2i.ZERO)
		out.blit_rect(unten, Rect2i(Vector2i.ZERO, unten.get_size()), Vector2i(0, bild.get_height()))
		out.save_png("%s/dekor_%d_%s.png" % [ordner, i + 1, ansichten[i].id])
	get_tree().quit()
