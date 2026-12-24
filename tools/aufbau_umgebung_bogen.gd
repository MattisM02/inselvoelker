extends Node3D
## Kontaktbögen der Aufbau-Umgebung (Bäume, Felsen, Bodendecker): jede Variante nebeneinander und ein
## gemischtes Stück Land. Beschriftung als Streifen UNTER dem Bild.
##
## godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_umgebung_bogen.tscn -- --ordner=entwuerfe/aufbau_umgebung/<name>
## Optional: --nur=baeume,felsen,wald,decker (sonst alle).

const P = preload("res://scripts/aufbau/inhalt/biome/bi_props.gd")
const M = preload("res://scripts/aufbau/inhalt/biome/bi_mesh.gd")
const F = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")
const SCHRIFT := "res://assets/fonts/Alegreya-Variable.ttf"

var kamera: Camera3D
var _buehne: Node3D
var _schrift: Font


func _ready() -> void:
	_schrift = load(SCHRIFT) if ResourceLoader.exists(SCHRIFT) else null
	add_child(Stimmung.new())
	kamera = Camera3D.new()
	kamera.fov = 38.0
	kamera.far = 600.0
	add_child(kamera)
	var ordner := "entwuerfe/aufbau_umgebung"
	var nur: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ordner="):
			ordner = a.trim_prefix("--ordner=")
		elif a.begins_with("--nur="):
			nur = Array(a.trim_prefix("--nur=").split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://").path_join(ordner))
	var saetze := {
		"baeume": [_baeume, "Bäume: Tanne, Laubbaum, Birke, junge Tanne, Kiefer, Eiche, Fichte, Ahorn – dahinter gefällt und Stumpf"],
		"gefaellt": [_gefaellt, "Gefällt: Stumpf mit liegendem Stamm und nur Stumpf, je Baumart – vorn Stumpf, Stamm, Holzstapel"],
		"felsen": [_felsen, "Felsland: Erzfels in zwei Formen (voll, angebrochen, Geröllrest) – vorn Lesesteine"],
		"wald": [_wald, "Mischwald aus allen Baumarten, zufällig gedreht und skaliert wie im Spiel"],
		"decker": [_decker, "Bodendecker je Reihe: Büsche, Blumen, Gräser, Farne, Heidekraut, Pilze, Findlinge, Totholz, Jungbäume – jede Variante"],
		"feld": [_feld, "Korn und Schaf in voll, halb, leer – Mitte: Saat in drei Phasen, Garbe, Holzstapel, Totholz – außen Findlinge"],
		"wiese": [_wiese, "Eine Wiese, dicht gestreut aus allen Bodendeckern (dichter als im Spiel), Kamera wie nah herangezoomt"],
	}
	for name in saetze:
		if not nur.is_empty() and not nur.has(name):
			continue
		_neu()
		(saetze[name][0] as Callable).call()
		await _warte(0.4)
		await _speichere(await _foto(), saetze[name][1], ordner.path_join("%s.png" % name))
	get_tree().quit()


func _neu() -> void:
	if _buehne != null:
		_buehne.free()
	_buehne = Node3D.new()
	add_child(_buehne)


func _boden(farbe: Color, radius := 60.0) -> void:
	var st := M.begin()
	M.add(st, M.cyl(radius, radius, 0.2, 28), M.at(0, -0.1, 0), farbe, 0.0, 0.0, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = M.end(st)
	_buehne.add_child(mi)


func _stelle(mesh: Mesh, wo: Vector3, dreh := 0.0, groesse := 1.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = wo
	mi.rotation.y = dreh
	mi.scale = Vector3.ONE * groesse
	_buehne.add_child(mi)


func _blick(ziel: Vector3, abstand: float, neigung := 48.0, dreh := 0.0) -> void:
	var n := deg_to_rad(neigung)
	kamera.position = ziel + Vector3(sin(dreh) * cos(n), sin(n), cos(dreh) * cos(n)) * abstand
	kamera.look_at(ziel)


func _baeume() -> void:
	_boden(F.BODEN["wald"])
	var n: int = P.varianten("tree")
	for v in n:
		var x := (v - (n - 1) / 2.0) * 3.7
		_stelle(P.mesh("tree", P.VOLL, v), Vector3(x, 0, 2.0), 0.5)
		_stelle(P.mesh("tree", P.VOLL, v), Vector3(x + 0.4, 0, -4.5), 2.6, 0.9)
	_blick(Vector3(0, 2.6, -1.0), 30.0, 38.0)


func _gefaellt() -> void:
	_boden(F.BODEN["wald"])
	var n: int = P.varianten("tree")
	for v in n:
		var x := (v % 4 - 1.5) * 6.5
		var z := (v / 4) * 5.0 - 2.5
		_stelle(P.mesh("tree", P.HALB, v), Vector3(x - 2.0, 0, z), 0.3)
		_stelle(P.mesh("tree", P.LEER, v), Vector3(x - 2.0, 0, z + 2.0), 1.0)
	_stelle(P.mesh("stumpf"), Vector3(-3, 0, 5.5))
	_stelle(P.mesh("stamm"), Vector3(0, 0, 5.5), 0.4)
	_stelle(P.mesh("holzstapel"), Vector3(4, 0, 5.5), 0.4)
	_blick(Vector3(0, 0.3, 1.0), 20.0, 46.0)


func _felsen() -> void:
	_boden(F.BODEN["fels"])
	for v in P.varianten("rock"):
		for s in P.STUFEN:
			_stelle(P.mesh("rock", s, v), Vector3((s - 1) * 4.2 + (v * 2 - 1) * 7.0, 0, -2.0), 0.0)
			_stelle(P.mesh("rock", s, v), Vector3((s - 1) * 4.2 + (v * 2 - 1) * 7.0, 0, -7.0), 2.2)
	for v in P.varianten("stein"):
		_stelle(P.mesh("stein", 0, v), Vector3((v - 1.5) * 2.4, 0, 3.5), 0.4)
	_blick(Vector3(0, 0.6, -2.5), 23.0, 44.0)


func _wald() -> void:
	_boden(F.BODEN["wald"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var n: int = P.varianten("tree")
	for k in 90:
		var wo := Vector3(rng.randf_range(-22.0, 22.0), 0, rng.randf_range(-16.0, 10.0))
		_stelle(P.mesh("tree", P.VOLL, rng.randi() % n), wo, rng.randf() * TAU, 0.85 + rng.randf() * 0.4)
	for k in 14:
		_stelle(P.mesh("stein", 0, rng.randi() % P.varianten("stein")), Vector3(rng.randf_range(-18.0, 18.0), 0, rng.randf_range(4.0, 14.0)), rng.randf() * TAU)
		_stelle(P.mesh("farn", 0, rng.randi() % P.varianten("farn")), Vector3(rng.randf_range(-18.0, 18.0), 0, rng.randf_range(4.0, 14.0)), rng.randf() * TAU)
	_blick(Vector3(0, 1.5, -1.0), 44.0, 50.0)


func _decker() -> void:
	_boden(F.BODEN["wiese"])
	var arten := ["busch", "blume", "gras", "farn", "heidekraut", "pilz", "findling", "totholz", "jungbaum"]
	var z := -7.4
	for art in arten:
		var n: int = P.varianten(art)
		for v in n:
			_stelle(P.mesh(art, 0, v), Vector3((v - (n - 1) / 2.0) * (3.4 if art == "findling" else 1.9), 0, z), 0.3)
		z += 2.6 if art in ["pilz", "findling"] else 1.75
	_blick(Vector3(0, 0.3, 1.9), 25.0, 52.0)


func _feld() -> void:
	_boden(F.BODEN["korn"])
	for v in 2:
		for s in P.STUFEN:
			_stelle(P.mesh("grain", s, v), Vector3((s - 1) * 2.6 + (v * 2 - 1) * 4.6, 0, -3.5), 0.3)
			_stelle(P.mesh("schaf", s, v), Vector3((s - 1) * 2.0 + (v * 2 - 1) * 4.6, 0, 3.6), 0.6 + s)
	for v in 3:
		_stelle(P.mesh("saat", 0, v), Vector3((v - 1) * 2.6 - 4.6, 0, 0.0), 0.3)
	_stelle(P.mesh("garbe"), Vector3(2.4, 0, 0.0))
	_stelle(P.mesh("holzstapel"), Vector3(4.4, 0, 0.0), 0.5)
	_stelle(P.mesh("totholz"), Vector3(7.2, 0, 0.2), 0.3)
	for v in 2:
		_stelle(P.mesh("findling", 0, v), Vector3(-9.0 + v * 18.0, 0, 3.0), 0.4)
	_blick(Vector3(0, 0.4, 0.2), 17.0, 44.0)


func _wiese() -> void:
	_boden(F.BODEN["wiese"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var streu := {"blume": 70, "gras": 90, "busch": 9, "farn": 8, "stein": 6, "pilz": 4, "jungbaum": 3, "findling": 1, "totholz": 1}
	for art in streu:
		for k in int(streu[art]):
			_stelle(P.mesh(art, 0, rng.randi() % P.varianten(art)), Vector3(rng.randf_range(-11.0, 11.0), 0, rng.randf_range(-7.0, 6.0)), rng.randf() * TAU, 0.9 + rng.randf() * 0.3)
	_blick(Vector3(0, 0.3, 0.0), 22.0, 48.0)


func _warte(sekunden: float) -> void:
	await get_tree().create_timer(sekunden).timeout
	await RenderingServer.frame_post_draw


func _foto() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Speichert das Bild mit einem Beschriftungsstreifen UNTER dem Bild.
func _speichere(bild: Image, text: String, pfad: String) -> void:
	var breite: int = bild.get_width()
	var hoehe: int = bild.get_height()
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
	l.add_theme_font_size_override("font_size", 24)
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
	aus.blit_rect(bild, Rect2i(0, 0, breite, hoehe), Vector2i.ZERO)
	aus.blit_rect(band, Rect2i(0, 0, breite, streifen), Vector2i(0, hoehe))
	aus.save_png(pfad)
	print("Bild: ", pfad)
