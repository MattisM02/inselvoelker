extends Control
## Vorschau der Tier-Bibliothek: je Lebensraum ein Fleck mit seiner üblichen Besetzung. Die Tiere leben von
## selbst; ein Insulaner geht seine Runde und scheucht das Wild auf. Die Beschriftung steht als Streifen unter
## dem Bild.
##
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://scenes/aufbau/demo_tiere.tscn
## Tasten: Pfeil links/rechts = Lebensraum wechseln, Leertaste = anhalten, Esc = beenden.
## Standbilder: … res://scenes/aufbau/demo_tiere.tscn -- --bilder=<ordner>
##   legt je Lebensraum zwei Bilder ab (in Ruhe, auf der Flucht), dazu Nahaufnahmen der Kleinen und je Art
##   einen Bogen: jede Tätigkeit in sechs Phasen. Mit --nur-boegen nur die Bögen, mit --art=<name> nur den
##   Bogen dieser Art.
## Film: … --write-movie <datei.avi> --fixed-fps 30 res://scenes/aufbau/demo_tiere.tscn -- --film
##   zeigt jeden Lebensraum einmal und endet dann von selbst.

const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
const N = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")

## Lebensraum, Titel, Mitte, Bodenfarbe.
const ORTE: Array = [
	["wald", "Wald", Vector3(-34, 0, -15), Color("#7f9a5c")],  # i18n: aus
	["fels", "Felsland", Vector3(0, 0, -15), Color("#a9a493")],  # i18n: aus
	["wiese", "Wiese", Vector3(34, 0, -15), Color("#9db772")],  # i18n: aus
	["korn", "Kornaue", Vector3(-34, 0, 15), Color("#c9b56a")],  # i18n: aus
	["heide", "Heide", Vector3(0, 0, 15), Color("#b7b97c")],  # i18n: aus
	["hof", "Hof", Vector3(34, 0, 15), Color("#b9a67c")],  # i18n: aus
	["teich", "Teich", Vector3(0, 0, 45), Color("#a3b878")],  # i18n: aus
	["bergwald", "Bergwald", Vector3(-34, 0, 45), Color("#86996a")],  # i18n: aus
	["weiher", "Weiher", Vector3(34, 0, 45), Color("#a8b97c")],  # i18n: aus
]
## Der Teich der Vorschau: Mitte (relativ zum Lebensraum) und Radius.
const TEICH_MITTE := Vector3(1.5, 0, -1.0)
const TEICH_RADIUS := 4.6
const TITEL := {
	"reh": "Reh", "rehbock": "Rehbock", "hirsch": "Hirsch", "wildschwein": "Wildschwein", "fuchs": "Fuchs",  # i18n: aus
	"ziege": "Ziege", "kuh": "Kuh", "schwein": "Schwein", "esel": "Esel", "pferd": "Pferd", "hase": "Hase",  # i18n: aus
	"feldhase": "Feldhase", "kaninchen": "Kaninchen", "eichhoernchen": "Eichhörnchen", "murmeltier": "Murmeltier",  # i18n: aus
	"maus": "Maus", "steinadler": "Steinadler", "kraehe": "Krähe", "rebhuhn": "Rebhuhn", "huhn": "Huhn",  # i18n: aus
	"hahn": "Hahn", "schmetterling": "Schmetterling", "weissling": "Weißling", "biene": "Biene", "libelle": "Libelle",  # i18n: aus
	"kitz": "Kitz", "frischling": "Frischling", "dachs": "Dachs", "steinbock": "Steinbock", "schaf": "Schaf",  # i18n: aus
	"widder": "Widder", "lamm": "Lamm", "heidschnucke": "Heidschnucke", "rind": "Rind", "kalb": "Kalb",  # i18n: aus
	"fohlen": "Fohlen", "hund": "Hütehund", "katze": "Katze", "igel": "Igel", "wiesel": "Wiesel", "frosch": "Frosch",  # i18n: aus
	"bussard": "Bussard", "taube": "Taube", "fasan": "Fasan", "storch": "Storch", "ente": "Ente", "erpel": "Erpel",  # i18n: aus
	"gans": "Gans", "zitronenfalter": "Zitronenfalter", "blaeuling": "Bläuling", "hummel": "Hummel",  # i18n: aus
	"hausziege": "Hausziege", "ziegenbock": "Ziegenbock", "zicklein": "Zicklein", "ferkel": "Ferkel",  # i18n: aus
	"ochse": "Ochse", "pony": "Pony", "hirschkuh": "Hirschkuh", "wolf": "Wolf",  # i18n: aus
	"reiher": "Reiher", "kranich": "Kranich", "schwan": "Schwan", "kueken": "Küken", "eule": "Eule",  # i18n: aus
	"elster": "Elster", "spatz": "Spatz", "amsel": "Amsel", "auerhahn": "Auerhahn", "falke": "Falke",  # i18n: aus
	"marder": "Marder", "biber": "Biber", "otter": "Otter", "kroete": "Kröte", "marienkaefer": "Marienkäfer",  # i18n: aus
	"pfauenauge": "Pfauenauge", "admiral": "Admiral",  # i18n: aus
}
## Tätigkeiten, die der Bogen in der Luft zeigt.
const IN_DER_LUFT: Array = ["fliegen", "gleiten", "schweben"]
## Einzelbilder: Blick von schräg vorn; kleine Tiere näher und flacher.
const PORTRAIT_GIER := 38.0
const RADIUS := 12.0
const STREIFEN := 56.0
const ZWISCHEN := Color("#93a86a")

## Sekunden je Lebensraum.
var dauer := 9.0
var leben: TierLeben
var schar: FigSchar
var _welt: SubViewport
var _kamera: Camera3D
var _text: Label
var _nr := -1
var _zeit := 0.0
var _halt := false
var _bilder := ""
var _film := false
var _nur_art := ""
var _laeufer := 0
var _runde := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--dauer="):
			dauer = float(a.get_slice("=", 1))
		elif a.begins_with("--art="):
			_nur_art = a.get_slice("=", 1)
		elif a == "--film":
			_film = true
			dauer = 7.0
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_baue_rahmen()
	_baue_welt()
	_besetze()
	zeige(0)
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
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	sun.directional_shadow_max_distance = 70.0
	sun.rotation_degrees = Vector3(-34, -55, 0)
	_welt.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#bccbdb")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-40, 130, 0)
	_welt.add_child(fill)
	_boden()
	_kulisse()
	_kamera = Camera3D.new()
	_kamera.fov = 32.0
	_welt.add_child(_kamera)
	leben = TierLeben.new()
	leben.name = "Leben"  # i18n: aus
	leben.wasser = _im_teich
	_welt.add_child(leben)
	schar = FigSchar.new()
	schar.name = "Schar"  # i18n: aus
	_welt.add_child(schar)
	schar.angekommen.connect(_weiter)


func _im_teich(x: float, z: float) -> bool:
	for nr in [6, 8]:
		var m: Vector3 = (ORTE[nr][2] as Vector3) + TEICH_MITTE
		if Vector2(x - m.x, z - m.z).length() < TEICH_RADIUS - 0.25:
			return true
	return false


func _blick(ziel: Vector3, abstand: float, neigung: float, gier: float) -> void:
	var n := deg_to_rad(neigung)
	var g := deg_to_rad(gier)
	_kamera.position = ziel + Vector3(sin(g) * cos(n), sin(n), cos(g) * cos(n)) * abstand
	_kamera.look_at(ziel)


func _farbe(x: float, z: float) -> Color:
	var col := ZWISCHEN
	for o in ORTE:
		var m: Vector3 = o[2]
		var nah := 1.0 - smoothstep(RADIUS * 0.85, RADIUS * 1.25, Vector2(x - m.x, z - m.z).length())
		col = col.lerp(o[3], nah)
	return col


func _flaeche(farben: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var schritt := 2.0
	for i in range(-34, 34):
		for j in range(-22, 34):
			var x := i * schritt
			var z := j * schritt
			for halb in 2:
				var mitte := Vector2(x + schritt * (0.33 if halb == 0 else 0.67), z + schritt * (0.33 if halb == 0 else 0.67))
				if farben:
					st.set_color(_farbe(mitte.x, mitte.y).darkened(rng.randf_range(0.0, 0.07)).lightened(rng.randf_range(0.0, 0.04)))
				st.set_normal(Vector3.UP)
				if halb == 0:
					st.add_vertex(Vector3(x, 0, z))
					st.add_vertex(Vector3(x + schritt, 0, z))
					st.add_vertex(Vector3(x, 0, z + schritt))
				else:
					st.add_vertex(Vector3(x + schritt, 0, z))
					st.add_vertex(Vector3(x + schritt, 0, z + schritt))
					st.add_vertex(Vector3(x, 0, z + schritt))
	return st.commit()


func _matt() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


func _boden() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Boden"  # i18n: aus
	mi.mesh = _flaeche(true)
	mi.material_override = _matt()
	_welt.add_child(mi)


## Ein paar einfache Dinge je Lebensraum, damit man ihn erkennt: Bäume, Felsen, Halme, Büsche, Zaun.
func _kulisse() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for o in ORTE:
		var m: Vector3 = o[2]
		match str(o[0]):
			"wald", "bergwald":
				if str(o[0]) == "bergwald":
					for i in 7:
						var wf := rng.randf() * TAU
						var rf := RADIUS * rng.randf_range(0.3, 0.95)
						var gf := rng.randf_range(0.5, 1.3)
						N.teil(st, N.ball(1.0, 5, 3), N.at(m.x + cos(wf) * rf, gf * 0.3, m.z + sin(wf) * rf - 3.0, Vector3(rng.randf(), rng.randf() * 3.0, 0), Vector3(gf, gf * 0.75, gf * 0.9)), Color("#8f8b80").darkened(rng.randf_range(0.0, 0.18)))
				for i in 16:
					var w := TAU * i / 16.0 + rng.randf_range(-0.15, 0.15)
					var r := RADIUS * rng.randf_range(0.72, 1.05) if i % 3 != 0 else RADIUS * rng.randf_range(0.25, 0.5)
					_baum(st, m + Vector3(cos(w) * r, 0, sin(w) * r - 2.0), rng.randf_range(0.85, 1.25), rng)
			"fels":
				for i in 12:
					var w2 := rng.randf() * TAU
					var r2 := RADIUS * rng.randf_range(0.2, 1.0)
					var gr := rng.randf_range(0.5, 1.7)
					var grau := Color("#8f8b80").darkened(rng.randf_range(0.0, 0.18))
					N.teil(st, N.ball(1.0, 5, 3), N.at(m.x + cos(w2) * r2, gr * 0.3, m.z + sin(w2) * r2 - 3.0, Vector3(rng.randf(), rng.randf() * 3.0, 0), Vector3(gr, gr * 0.75, gr * 0.9)), grau)
			"wiese":
				for i in 40:
					var p := m + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * RADIUS * 0.9
					var bl: Color = [Color("#f2e9c8"), Color("#e8c05a"), Color("#d99ab0"), Color("#a9b9e0")][i % 4]
					N.teil(st, N.box(0.02, 0.3, 0.02), N.at(p.x, 0.15, p.z), Color("#6f9150"))
					N.teil(st, N.ball(1.0, 5, 2), N.at(p.x, 0.31, p.z, Vector3(0, rng.randf(), 0), Vector3(0.07, 0.025, 0.07)), bl)
			"korn":
				for i in 150:
					var p2 := m + Vector3(rng.randf_range(-0.9, 0.9) * RADIUS, 0, rng.randf_range(-0.95, -0.1) * RADIUS)
					var hoch := rng.randf_range(0.6, 0.85)
					N.teil(st, N.box(0.06, hoch, 0.06), N.at(p2.x, hoch * 0.5, p2.z, Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))), Color("#d2b45c").darkened(rng.randf_range(0.0, 0.14)))
			"heide":
				for i in 22:
					var p3 := m + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * RADIUS * 0.95
					var gr2 := rng.randf_range(0.3, 0.6)
					var busch := Color("#a58aa6") if i % 2 == 0 else Color("#8f9a62")
					N.teil(st, N.ball(1.0, 5, 3), N.at(p3.x, gr2 * 0.4, p3.z, Vector3(0, rng.randf() * 3.0, 0), Vector3(gr2 * 1.3, gr2 * 0.7, gr2)), busch.darkened(rng.randf_range(0.0, 0.12)))
			"hof":
				var holz := Color("#8a6a48")
				for i in 13:
					var x := m.x - 9.0 + i * 1.5
					for z in [m.z - 8.0, m.z + 7.0]:
						N.teil(st, N.box(0.12, 1.0, 0.12), N.at(x, 0.5, z), holz.darkened(0.1))
						if i < 12:
							N.teil(st, N.box(1.5, 0.08, 0.06), N.at(x + 0.75, 0.8, z), holz)
							N.teil(st, N.box(1.5, 0.08, 0.06), N.at(x + 0.75, 0.45, z), holz)
				# Stall mit Strohdach und eine Tränke
				N.teil(st, N.box(4.2, 2.0, 3.0), N.at(m.x - 5.5, 1.0, m.z - 5.6), Color("#c9b592"))
				N.teil(st, N.cyl(0.0, 3.3, 1.5, 4), N.at(m.x - 5.5, 2.75, m.z - 5.6, Vector3(0, PI * 0.25, 0), Vector3(1.0, 1.0, 0.78)), Color("#cfa860"))
				N.teil(st, N.box(1.8, 0.35, 0.6), N.at(m.x + 5.0, 0.18, m.z - 6.0), holz.darkened(0.15))
			"teich", "weiher":
				var tm := m + TEICH_MITTE
				N.teil(st, N.cyl(TEICH_RADIUS, TEICH_RADIUS + 0.5, 0.03, 16), N.at(tm.x, 0.005, tm.z), Color("#c2b48c"))
				N.teil(st, N.cyl(TEICH_RADIUS - 0.2, TEICH_RADIUS, 0.03, 16), N.at(tm.x, 0.02, tm.z), Color("#93bcc6"))
				N.teil(st, N.cyl(TEICH_RADIUS * 0.6, TEICH_RADIUS * 0.62, 0.03, 12), N.at(tm.x + 0.5, 0.025, tm.z - 0.3), Color("#84b0bd"))
				# Schilf am hinteren Ufer, Seerosenblätter auf dem Wasser
				for i in 34:
					var w3 := -2.6 + 2.1 * i / 33.0 + rng.randf_range(-0.05, 0.05)
					var r3 := TEICH_RADIUS + rng.randf_range(0.1, 0.9)
					var hoch3 := rng.randf_range(0.7, 1.3)
					N.teil(st, N.box(0.035, hoch3, 0.035), N.at(tm.x + cos(w3) * r3, hoch3 * 0.5, tm.z + sin(w3) * r3, Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))), Color("#7f9a52").darkened(rng.randf_range(0.0, 0.15)))
					if i % 3 == 0:
						N.teil(st, N.cyl(0.035, 0.035, 0.2, 5), N.at(tm.x + cos(w3) * r3, hoch3 + 0.08, tm.z + sin(w3) * r3), Color("#6a4a33"))
				for i in 6:
					var w4 := rng.randf() * TAU
					var r4 := TEICH_RADIUS * rng.randf_range(0.2, 0.8)
					N.teil(st, N.cyl(0.22, 0.22, 0.012, 7), N.at(tm.x + cos(w4) * r4, 0.042, tm.z + sin(w4) * r4), Color("#7fa35a").darkened(rng.randf_range(0.0, 0.1)))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Kulisse"  # i18n: aus
	mi.mesh = st.commit()
	mi.material_override = _matt()
	_welt.add_child(mi)


func _baum(st: SurfaceTool, fuss: Vector3, gr: float, rng: RandomNumberGenerator) -> void:
	var laub := Color("#5f8a4e").darkened(rng.randf_range(0.0, 0.16))
	N.teil(st, N.cyl(0.14 * gr, 0.2 * gr, 1.6 * gr, 5), N.at(fuss.x, 0.8 * gr, fuss.z), Color("#7a5a3e"))
	if rng.randf() < 0.5:
		N.teil(st, N.cyl(0.0, 1.3 * gr, 2.4 * gr, 6), N.at(fuss.x, 2.4 * gr, fuss.z), laub)
		N.teil(st, N.cyl(0.0, 0.95 * gr, 2.0 * gr, 6), N.at(fuss.x, 3.6 * gr, fuss.z), laub.lightened(0.06))
	else:
		N.teil(st, N.ball(1.0, 6, 3), N.at(fuss.x, 2.7 * gr, fuss.z, Vector3(0, rng.randf() * 3.0, 0), Vector3(1.5, 1.3, 1.4) * gr), laub.lightened(0.05))


func _besetze() -> void:
	leben.raeume()
	# Die Vorschau zeigt jede Art: volle Besetzung, unabhängig von der Dichte im Spiel.
	leben.dichte = 1.0
	for o in ORTE:
		leben.besiedle(str(o[0]), o[2], RADIUS)
	if _laeufer == 0:
		_laeufer = schar.insulaner(Color("#E07A2E"), "circle")
		schar.setze(_laeufer, Vector3(-48, 0, 0), PI * 0.5)
		_weiter(_laeufer)


## Der Insulaner geht reihum mitten durch die Lebensräume der Wildtiere.
func _weiter(id: int) -> void:
	if id != _laeufer:
		return
	var m: Vector3 = ORTE[[0, 1, 2, 4, 3, 7][_runde % 6]][2]
	_runde += 1
	schar.gehe(_laeufer, m + Vector3(0, 0, 2.0))


## Zeigt einen Lebensraum (wird auch vom Test gerufen).
func zeige(nr: int) -> void:
	_nr = posmod(nr, ORTE.size())
	_zeit = 0.0
	var o: Array = ORTE[_nr]
	if str(o[0]) == "fels":
		# Weiter weg und steiler, damit der kreisende Adler im Bild ist.
		_blick((o[2] as Vector3) + Vector3(0, 2.0, 0.5), 36.0, 42.0, 0.0)
	else:
		_blick((o[2] as Vector3) + Vector3(0, 0.3, 0.5), 23.0, 33.0, 0.0)
	var namen: Array = []
	for e in Art.LEBENSRAUM.get(str(o[0]), []):
		if Art.gibt(str(e[0])):
			namen.append("%d %s" % [int(e[1]), TITEL.get(str(e[0]), str(e[0]))])  # i18n: aus
	_text.text = "%s:  %s" % [o[1], "  ·  ".join(namen)]  # i18n: aus
	_schrift()


## Lange Beschriftungen kleiner und mehrzeilig setzen, damit im Streifen nichts abgeschnitten wird.
func _schrift() -> void:
	var n := _text.text.length()
	_text.add_theme_font_size_override("font_size", 22 if n < 96 else (16 if n < 300 else 13))
	_text.add_theme_constant_override("line_spacing", -2)


func _process(delta: float) -> void:
	leben.stoerer = [schar.ort(_laeufer)] if schar.gibt(_laeufer) else []
	if _bilder != "" or _halt:
		return
	_zeit += delta
	if _zeit >= dauer:
		if _film and _nr + 1 >= ORTE.size():
			get_tree().quit()
			return
		zeige(_nr + 1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_RIGHT:
				zeige(_nr + 1)
			KEY_LEFT:
				zeige(_nr - 1)
			KEY_SPACE:
				_halt = not _halt
			KEY_ESCAPE:
				get_tree().quit()


# --- Standbilder --------------------------------------------------------------------

func _warte(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(datei: String) -> void:
	_schrift()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_bilder.path_join(datei + ".png"))


func _fotos() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("demo_tiere: --bilder braucht ein Fenster")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_bilder)
	var args := OS.get_cmdline_user_args()
	schar.entferne(_laeufer)
	if not ("--nur-boegen" in args) and _nur_art == "":
		for i in ORTE.size():
			var o: Array = ORTE[i]
			zeige(i)
			var basis := _text.text
			_text.text = basis + "   (in Ruhe)"  # i18n: aus
			await _warte(5.0)
			await _foto("%d_%s_ruhe" % [i, o[0]])
			if str(o[0]) != "hof":
				leben.scheuche((o[2] as Vector3) + Vector3(-3, 0, 3), RADIUS * 1.6)
				_text.text = basis + "   (aufgescheucht)"  # i18n: aus
				await _warte(0.9)
				await _foto("%d_%s_flucht" % [i, o[0]])
		_besetze_neu()
		await _warte(4.0)
		await _nah("biene", 2.4, "nah_wiese", "Wiese aus der Nähe: Bienen, Libellen, Weißlinge")  # i18n: aus
		await _nah("schmetterling", 2.4, "nah_wald", "Wald aus der Nähe: Schmetterlinge")  # i18n: aus
		await _nah("huhn", 6.0, "nah_hof", "Hof aus der Nähe: Hühner und Hahn")  # i18n: aus
		await _nah("rebhuhn", 5.0, "nah_korn", "Kornaue aus der Nähe: Rebhühner")  # i18n: aus
		await _nah("kraehe", 6.0, "nah_heide", "Heide aus der Nähe: Krähen")  # i18n: aus
		await _nah("murmeltier", 6.0, "nah_fels", "Felsland aus der Nähe: Murmeltiere")  # i18n: aus
		await _nah("steinadler", 7.0, "nah_adler", "Steinadler im Kreisflug", true)  # i18n: aus
		await _nah("schaf", 8.0, "nah_schafe", "Heide aus der Nähe: Schafe, Lämmer, Widder, Heidschnucken")  # i18n: aus
		await _nah("ente", 8.0, "nah_teich", "Teich aus der Nähe: Enten, Erpel, Gänse, Frösche")  # i18n: aus
		await _nah("gans", 7.0, "nah_gaense", "Hof aus der Nähe: Gänse")  # i18n: aus
		await _nah("frischling", 6.0, "nah_frischlinge", "Wald aus der Nähe: Frischlinge")  # i18n: aus
	if "--portraits" in args or (not ("--nur-boegen" in args)):
		await _portraits()
	if "--portraits" in args:
		get_tree().quit()
		return
	await _boegen()
	get_tree().quit()


func _besetze_neu() -> void:
	leben.raeume()
	# Die Vorschau zeigt jede Art: volle Besetzung, unabhängig von der Dichte im Spiel.
	leben.dichte = 1.0
	for o in ORTE:
		leben.besiedle(str(o[0]), o[2], RADIUS)


## Nahaufnahme: die Kamera geht dicht an das erste Tier der Art (und damit an sein Rudel).
func _nah(art: String, abstand: float, datei: String, text: String, am_tier := false) -> void:
	for id in leben.ids():
		if leben.art_von(id) == art:
			var heim: Vector3 = leben.revier_mitte(id)
			if am_tier:
				_blick(leben.ort(id), abstand, 18.0, 35.0)
			else:
				_blick(Vector3(heim.x, 0.4, heim.z), abstand, 24.0, 20.0)
			_text.text = text
			await _foto(datei)
			return


## Je Art ein Einzelbild von schräg vorn (tier_<art>.png): das Tier in seiner ersten Ruhepose, groß im Bild.
func _portraits() -> void:
	leben.raeume()
	(_welt.get_node("Kulisse") as Node3D).visible = false  # i18n: aus
	var boden := _welt.get_node("Boden") as MeshInstance3D  # i18n: aus
	var alt_mesh := boden.mesh
	var alt_mat := boden.material_override
	boden.mesh = _flaeche(false)
	var hell := StandardMaterial3D.new()
	hell.albedo_color = Color("#a9bd80")
	hell.roughness = 1.0
	boden.material_override = hell
	var war_ruhig := leben.ruhig
	leben.ruhig = true
	for art in Art.arten():
		if _nur_art != "" and art != _nur_art:
			continue
		var hoch: float = Art.hoehe(art)
		var lang: float = Art.laenge(art)
		var werte: Dictionary = Art.werte(art)
		var m: GDScript = Art.modul(art)
		var gross: float = maxf(hoch, lang)
		if werte.has("spann"):
			gross = maxf(gross, float(werte.spann) * 2.0)
		var fliegt: bool = werte.get("falter", false) or werte.get("kreist", false)
		var id: int = leben.tier(art, Vector3.ZERO, 1.0, 0, 1.0)
		leben.setze(id, Vector3(0, gross * 0.6 if fliegt else 0.0, 0), 0.0)
		leben.spiele(id, (m.GLEITEN if werte.get("kreist", false) else m.SCHWEBEN) if fliegt else m.RUHE[0], 0.9)
		_blick(Vector3(0, (gross * 0.6 if fliegt else hoch * 0.5), 0), maxf(gross * 2.5, 0.4), 16.0, PORTRAIT_GIER)
		_text.text = "%s  ·  Name im Code: %s" % [TITEL.get(art, art), art]  # i18n: aus
		await _warte(0.25)
		await _foto("tier_%s" % art)
		leben.raeume()
	leben.ruhig = war_ruhig
	boden.mesh = alt_mesh
	boden.material_override = alt_mat
	(_welt.get_node("Kulisse") as Node3D).visible = true  # i18n: aus


## Je Art ein Bogen: jede Tätigkeit eine Reihe, sechs Phasen nebeneinander.
func _boegen() -> void:
	leben.raeume()
	(_welt.get_node("Kulisse") as Node3D).visible = false  # i18n: aus
	(_welt.get_node("Boden") as MeshInstance3D).mesh = _flaeche(false)  # i18n: aus
	var hell := StandardMaterial3D.new()
	hell.albedo_color = Color("#a9bd80")
	hell.roughness = 1.0
	(_welt.get_node("Boden") as MeshInstance3D).material_override = hell  # i18n: aus
	leben.ruhig = true
	for art in Art.arten():
		if _nur_art != "" and art != _nur_art:
			continue
		var namen: Array = Art.namen(art)
		var hoch: float = Art.hoehe(art)
		var feld: float = maxf(maxf(hoch * 1.75, Art.laenge(art) * 1.45), 0.16)
		var werte: Dictionary = Art.werte(art)
		if werte.has("spann"):
			feld = maxf(feld, float(werte.spann) * 2.7)
		for nr in namen.size():
			for s in 6:
				var id: int = leben.tier(art, Vector3.ZERO, 1.0, 0, 1.0)
				var oben: float = maxf(hoch * 0.9, 0.05) if str(namen[nr]) in IN_DER_LUFT else 0.0
				leben.setze(id, Vector3((s - 2.5) * feld, oben, (nr - (namen.size() - 1) * 0.5) * feld * 0.95), 0.95)
				leben.spiele(id, nr, TAU * s / 6.0)
		_blick(Vector3(0, hoch * 0.4, 0), feld * 9.0, 32.0, 0.0)
		_text.text = "%s, von hinten nach vorn:  %s" % [TITEL.get(art, art), "  ·  ".join(namen)]  # i18n: aus
		await _warte(0.4)
		await _foto("bogen_%s" % art)
		leben.raeume()
