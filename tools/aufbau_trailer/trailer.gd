extends Node
## Aufbau-Trailer: nimmt EINE Einstellung auf (Kamerafahrt, Szene, Licht). Der Schnitt liegt in schnitt.py.
## Einstellungen aus dem echten Spiel (scripts/dorf, d_screen.gd) und aus den Inhalts-Bibliotheken
## (scripts/aufbau/inhalt). Ändert keine Spieldatei, braucht ein Fenster.
##
## Film:  godot --audio-driver Dummy --screen 1 --resolution 1920x1080 --fixed-fps 30 --disable-vsync --path .
##          res://tools/aufbau_trailer/trailer.tscn -- --shot=<name> --sek=<dauer> --film=<ordner>
##        (eigene Einzelbilder statt --write-movie: der Movie Writer nimmt nur in Projektgröße 1280×720 auf)
## Probe: … wie oben, aber --bilder=<ordner> --bei=0.5,2.0 statt --film
## Namen: siehe _starte().

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const BiFlicken = preload("res://scripts/aufbau/inhalt/biome/bi_flicken.gd")
const BiFarben = preload("res://scripts/aufbau/inhalt/biome/bi_farben.gd")
const BiStimmung = preload("res://scripts/aufbau/inhalt/biome/bi_stimmung.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
const FigHeide = preload("res://scripts/aufbau/inhalt/figuren/fig_heide.gd")
const CINZEL := preload("res://assets/fonts/Cinzel-Variable.ttf")

const FPS := 30.0
const DT := 1.0 / FPS
const STEP := 1.0 / DGame.TICKS_PER_SECOND

## Lichtstimmungen: Sonne (Neigung, Richtung), Farbe, Stärke, Himmel oben, Horizont, Dunstfarbe, Dunst,
## Umgebungslicht (Farbe, Stärke), Belichtung, Bodennebel.
const LICHT := {
	"tag": [-34.0, -55.0, "#ffd3a3", 2.15, "#8db3cf", "#f2e0c6", "#efdcc4", 0.0011, "#f6e4cc", 0.5, 0.97, 0.0],
	"morgen": [-13.0, -118.0, "#ffc8a2", 1.55, "#a3b9cf", "#f7dccb", "#f3e1d4", 0.0021, "#f3e2d6", 0.62, 1.0, 0.022],
	"abend": [-12.0, 38.0, "#ffb173", 2.0, "#7f9cc4", "#f6c898", "#f0c9a2", 0.002, "#f3d5b6", 0.5, 0.97, 0.0],
	"daemmerung": [-5.0, 34.0, "#d7958a", 0.55, "#50628f", "#dc9f8a", "#a8a4c2", 0.0024, "#a4b2d8", 0.75, 0.9, 0.012],
}

var _shot := ""
var _sek := 4.0
var _bilder := ""
var _film := ""
var _bei: Array = []
var _frame := 0
var _fn := Callable()
var _cam: Camera3D
var _env: Environment
var _sonne: DirectionalLight3D

# echtes Spiel
var scr
var game: DGame
var world
var _acc := 0.0
var _s := Vector2.ZERO

# Bühne aus den Bibliotheken
var _flicken: Array = []
var schar: FigSchar


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.get_slice("=", 1)
		elif a.begins_with("--sek="):
			_sek = float(a.get_slice("=", 1))
		elif a.begins_with("--film="):
			_film = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_film)
		elif a.begins_with("--bilder="):
			_bilder = a.get_slice("=", 1)
		elif a.begins_with("--bei="):
			for z in a.get_slice("=", 1).split(","):
				_bei.append(int(round(float(z) * FPS)))
	if DisplayServer.get_name() == "headless":
		push_error("trailer: braucht ein Fenster")
		get_tree().quit(1)
		return
	if _bilder != "":
		DirAccess.make_dir_recursive_absolute(_bilder)
	var gr := get_window().size
	get_window().borderless = true
	get_window().size = gr
	_starte()
	if not _fn.is_valid():
		push_error("trailer: unbekannte Einstellung '%s'" % _shot)
		get_tree().quit(1)
		return
	_fn.call(0.0, 0.0)
	print("trailer: %s, %.2f s, %s" % [_shot, _sek, str(get_viewport().get_visible_rect().size)])


func _process(_delta: float) -> void:
	if not _fn.is_valid():
		return
	var t := _frame * DT
	_fn.call(t, DT)
	if _bilder != "" and _bei.has(_frame):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_bilder.path_join("%s_%04d.png" % [_shot, _frame]))
	if _film != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_film.path_join("b%05d.png" % _frame))
	_frame += 1
	if t >= _sek + 2.0 * DT:
		_fn = Callable()
		get_tree().quit()


func _starte() -> void:
	match _shot:
		"morgen":
			_morgen()
		"biome_a":
			_flug(["fels", "lehm"], 0.35, 0.8, 0.5)
		"biome_b":
			_flug(["korn", "heide"], 0.8, 1.0, -0.45)
		"herde":
			_herde()
		"axt":
			_arbeit("wald", "tree", "axt", 1.0, true)
		"hacke":
			_arbeit("fels", "rock", "hacke", 2.3, false)
		"sichel":
			_arbeit("korn", "grain", "sichel", 0.75, true)
		"spaten":
			_arbeit("lehm", "clay", "spaten", 1.35, true)
		"dorf_1":
			_dorf(0, 0)
		"dorf_2":
			_dorf(1, 1)
		"dorf_3":
			_dorf(2, 2)
		"bau":
			_bau()
		"abend":
			_abend()
		"wehr":
			_wehr()
		"marsch":
			_marsch()
		"wz_handelsliga":
			_wahrzeichen("handelsliga", ["korn", "wiese", "korn", "wald", "wiese", "korn", "wald"], "tag", 0)
		"wz_bergvolk":
			_wahrzeichen("bergvolk", ["fels", "wald", "fels", "fels", "wald", "fels", "wald"], "abend", 1)
		"wz_waldlaeufer":
			_wahrzeichen("waldlaeufer", ["wald", "wald", "wald", "wald", "wald", "wald", "wald"], "tag", 2)
		"wz_seefahrerbund":
			_wahrzeichen("seefahrerbund", ["heide", "wald", "heide", "wiese", "heide", "wald", "heide"], "morgen", 3)
		"finale":
			_finale()


# --- Kamera und Licht ---------------------------------------------------------------------------

## Kamera um einen Blickpunkt: Richtung (Bogenmaß), Neigung (Grad), Abstand, Brennweite als Bildwinkel.
func _kam(at: Vector3, yaw: float, pitch: float, dist: float, fov: float) -> void:
	var p := deg_to_rad(pitch)
	var eye := at + Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p)) * dist
	if world != null:
		eye.y = maxf(eye.y, world.ground(eye.x, eye.z) + 1.2)
	else:
		eye.y = maxf(eye.y, _hoehe(eye.x, eye.z) + 0.9)
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(at, Vector3.UP)


## Weiche Fahrt zwischen zwei Lagen [Blickpunkt, Richtung, Neigung, Abstand, Bildwinkel]. Die Fahrt läuft durch
## (kein Stillstand an den Enden), nur ein Hauch Anlauf und Auslauf.
func _fahrt(t: float, a: Array, b: Array) -> void:
	var k := clampf(t / _sek, 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.35)
	_kam((a[0] as Vector3).lerp(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k), lerpf(a[4], b[4], k))


func _licht(von: String, nach := "", k := 0.0) -> void:
	var a: Array = LICHT[von]
	var b: Array = LICHT[nach] if nach != "" else a
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	_sonne.rotation_degrees = Vector3(lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), 0.0)
	_sonne.light_color = Color(str(a[2])).lerp(Color(str(b[2])), k)
	_sonne.light_energy = lerpf(a[3], b[3], k)
	sky.sky_top_color = Color(str(a[4])).lerp(Color(str(b[4])), k)
	sky.sky_horizon_color = Color(str(a[5])).lerp(Color(str(b[5])), k)
	sky.ground_horizon_color = sky.sky_horizon_color.darkened(0.06)
	_env.fog_light_color = Color(str(a[6])).lerp(Color(str(b[6])), k)
	_env.fog_density = lerpf(a[7], b[7], k)
	_env.ambient_light_color = Color(str(a[8])).lerp(Color(str(b[8])), k)
	_env.ambient_light_energy = lerpf(a[9], b[9], k)
	_env.tonemap_exposure = lerpf(a[10], b[10], k)
	_env.fog_height_density = lerpf(a[11], b[11], k)


# --- Echtes Spiel -------------------------------------------------------------------------------

func _vor(sek: float) -> void:
	for k in int(sek * DGame.TICKS_PER_SECOND):
		world.remember()
		game.step()


func _nah(kind: String, at: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for nd in game.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0 and game.workers_at("n", int(nd.id)) < game.slots_at("n", int(nd.id)):
			var d := at.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = int(nd.id)
	return best


func _baue(type: String, around: Vector2, rot: int, from := 5.0) -> void:
	for ring in 14:
		for k in 16:
			var at := around + Vector2.from_angle(TAU * k / 16.0 + ring * 0.4) * (from + ring * 1.3)
			if game.why_not_place(0, type, at.x, at.y, false) == "":
				game.cmd(0, "build", [type, at.x, at.y, rot])
				return


func _flecken(kind: String) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1e9
	for pt in game.patches:
		var at := Vector2(pt.x, pt.z)
		if str(pt.kind) == kind and _s.distance_to(at) < best_d:
			best_d = _s.distance_to(at)
			best = at
	return best


func _b(at: Vector2, hoch := 0.0) -> Vector3:
	return Vector3(at.x, world.ground(at.x, at.y) + hoch, at.y)


## Startet das echte Spiel und spielt das Drehbuch bis zur Stufe: 0 Anfang, 1 erste Hütten, 2 Dorf, 3 Wehr.
func _spiel(stufe: int) -> void:
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "bergvolk", "bot": false, "name": "Trailer"}], {"test": true}, 7)
	scr.set_process(false)
	scr.set_process_input(false)
	scr.set_process_unhandled_input(false)
	game = scr.game
	world = scr.world
	scr.hud.visible = false
	world.mark("", -1)
	_cam = world.camera
	_env = (world.get_node("Environment") as WorldEnvironment).environment
	_sonne = world.sun
	_s = game.players[0].start
	var s := _s
	var tree := _nah("tree", s)
	var rock := _nah("rock", s)
	var clay := _nah("clay", s)
	if stufe >= 1:
		game.players[0].res = [40, 30, 12, 12, 4]
		game.cmd(0, "send", ["n", tree])
		game.cmd(0, "send", ["n", clay])
		_baue("huette", s + Vector2(7, 3), 1)
		_vor(22.0)
		_baue("huette", s + Vector2(-7, 5), 7)
		_baue("acker", s + Vector2(2, 10), 0, 3.0)
		_vor(26.0 if stufe == 1 else 0.0)
	if stufe >= 2:
		for k in 6:
			game.cmd(0, "train", [])
			_vor(16.0)
			if k == 1:
				_baue("pferch", s + Vector2(-9, -4), 0, 3.0)
			if k == 2:
				_baue("lager", Vector2(game.nodes[rock].x, game.nodes[rock].z), 2, 5.0)
				game.cmd(0, "send", ["n", rock])
				game.cmd(0, "send", ["n", rock])
			if k == 3:
				game.cmd(0, "send", ["n", tree])
				game.cmd(0, "send", ["n", _nah("grain", s)])
			if k == 4:
				game.cmd(0, "send", ["n", _nah("schaf", s)])
				_baue("huette", s + Vector2(9, 8), 2)
		_vor(30.0)
		game.players[0].res = [60, 40, 6, 8, 5]
		_baue("huette", s + Vector2(8, -6), 3)
		_baue("huette", s + Vector2(-12, 10), 6)
		_baue("huette", s + Vector2(13, 2), 4)
		_baue("lager", s + Vector2(-2, -9), 0, 3.0)
		game.cmd(0, "train", [])
		_vor(150.0)
		game.cmd(0, "train", [])
		_vor(20.0)
	if stufe >= 3:
		game.players[0].res = [60, 60, 10, 10, 30]
		_baue("schmiede", s + Vector2(-12, 3), 1, 4.0)
		_baue("kaserne", s + Vector2(-4, -12), 0, 4.0)
		_vor(60.0)
		for b in game.buildings:
			if str(b.type) == "schmiede":
				game.cmd(0, "send", ["b", int(b.id)])
		game.players[0].arms = 6
		for k in 6:
			game.cmd(0, "train", [])
		_vor(40.0)
		for k in 6:
			game.cmd(0, "enlist", [])
		_vor(25.0)
		game.cmd(0, "rally", [s.x + 6.0, s.y - 13.0])
		_vor(14.0)
	world.sync()
	# Bauten stehen schon: nicht mitten im Bild aufploppen lassen.
	for k in 40:
		world.update(1.0, DT, true)


func _spiel_takt(dt: float) -> void:
	_acc += dt
	while _acc >= STEP:
		_acc -= STEP
		world.remember()
		game.step()
	world.update(_acc / STEP, dt, true)


func _morgen() -> void:
	_spiel(0)
	_env.fog_height = world.ground(_s.x, _s.y) + 5.0
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		_licht("morgen", "tag", 0.25 * t / _sek)
		_fahrt(t, [_b(_s, 2.0), 2.35, 13.0, 92.0, 30.0], [_b(_s, 2.5), 2.6, 17.0, 60.0, 30.0])


## Flug über zwei Landschaften, flach über den Wipfeln.
func _flug(arten: Array, licht_a: float, licht_b: float, seite: float) -> void:
	_spiel(0)
	_env.fog_height = world.ground(_s.x, _s.y) + 5.0
	# Die Vögel des Spiels kreisen auf Flughöhe der Kamera und wirken so nah wie dunkle Balken.
	for k in world.find_children("*", "MultiMeshInstance3D", true, false):
		if (k as MultiMeshInstance3D).multimesh == world._birds:
			k.visible = false
	var a := _flecken(arten[0])
	var b := _flecken(arten[1])
	var dir := (b - a).normalized()
	var yaw := atan2(-dir.x, -dir.y) + seite
	a -= dir * 6.0
	b -= dir * 4.0
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		_licht("morgen", "tag", lerpf(licht_a, licht_b, t / _sek))
		_fahrt(t, [_b(a, 1.0), yaw, 21.0, 54.0, 34.0], [_b(b, 1.0), yaw - seite * 0.5, 27.0, 40.0, 34.0])


func _dorf(stufe: int, teil: int) -> void:
	_spiel(stufe)
	var at := _b(_s + Vector2(0.5, 1.5), 1.0)
	# Eine Fahrt, in drei Teile geschnitten: jeder Teil setzt dort an, wo der vorige aufhörte.
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		_licht("tag")
		var g := teil * _sek + t
		_kam(at, 3.25 + 0.085 * g, 34.0 + 0.5 * g, 58.0 - 1.1 * g, 32.0)


func _abend() -> void:
	_spiel(2)
	var at := _b(_s + Vector2(1, 1), 1.5)
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		var k := t / _sek
		if k < 0.5:
			_licht("tag", "abend", smoothstep(0.0, 0.5, k))
		else:
			_licht("abend", "daemmerung", smoothstep(0.5, 1.0, k))
		_fahrt(t, [at, 3.9, 20.0, 50.0, 30.0], [at, 4.2, 23.0, 44.0, 30.0])


func _wehr() -> void:
	_spiel(3)
	var at := _b(_s + Vector2(4.5, -12.0), 1.0)
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		_licht("tag", "abend", 0.35)
		_fahrt(t, [at, 2.75, 27.0, 34.0, 30.0], [at, 2.3, 22.0, 22.0, 30.0])


func _finale() -> void:
	_spiel(3)
	var at := _b(_s + Vector2(0, -2), 1.5)
	var titel := _titel()
	_fn = func(t: float, dt: float) -> void:
		_spiel_takt(dt)
		_licht("tag", "abend", 0.8)
		_fahrt(t, [at, 3.5, 24.0, 46.0, 30.0], [at, 3.95, 36.0, 84.0, 30.0])
		titel.call(t)


# --- Titel --------------------------------------------------------------------------------------

func _schrift(gewicht: int, abstand: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = CINZEL
	f.variation_opentype = {"wght": gewicht}
	f.spacing_glyph = abstand
	return f


func _zeile(text: String, px: int, gewicht: int, abstand: int, farbe: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ls := LabelSettings.new()
	ls.font = _schrift(gewicht, abstand)
	ls.font_size = px
	ls.font_color = farbe
	ls.shadow_color = Color(0.1, 0.07, 0.04, 0.42)
	ls.shadow_size = maxi(2, px / 9)
	ls.shadow_offset = Vector2(0, px / 40.0)
	l.label_settings = ls
	return l


## Schlusstitel im Kartentisch-Stil: Cinzel in Goldlicht, feine Altgold-Linie mit Raute, Pergament-Zeile.
func _titel() -> Callable:
	var gr := get_viewport().get_visible_rect().size
	var m := gr.y / 1080.0
	var layer := CanvasLayer.new()
	add_child(layer)
	var dunkel := ColorRect.new()
	dunkel.color = Color("#1b150e")
	dunkel.set_anchors_preset(Control.PRESET_FULL_RECT)
	dunkel.modulate.a = 0.0
	layer.add_child(dunkel)
	var klein := _zeile("INSELVÖLKER", int(46 * m), 600, int(20 * m), Color("#f1e6c8"))
	var gross := _zeile("AUFBAU", int(168 * m), 600, int(26 * m), Color("#ecd08f"))
	var linie := Control.new()
	for l in [klein, gross]:
		l.size = Vector2(gr.x, l.get_minimum_size().y)
		l.modulate.a = 0.0
		layer.add_child(l)
	gross.position = Vector2(13 * m, gr.y * 0.5 - gross.size.y * 0.5 - 10 * m)
	klein.position = Vector2(10 * m, gross.position.y - klein.size.y + 2 * m)
	gross.pivot_offset = gross.size * 0.5
	linie.position = Vector2(gr.x * 0.5, gross.position.y + gross.size.y + 14 * m)
	linie.modulate.a = 0.0
	layer.add_child(linie)
	for seite in [-1.0, 1.0]:
		var strich := ColorRect.new()
		strich.color = Color("#c9a45c")
		strich.size = Vector2(190 * m, maxf(2.0, 2.0 * m))
		strich.position = Vector2(22 * m if seite > 0.0 else -22 * m - strich.size.x, -strich.size.y * 0.5)
		linie.add_child(strich)
	var raute := ColorRect.new()
	raute.color = Color("#ecd08f")
	raute.size = Vector2(12, 12) * m
	raute.pivot_offset = raute.size * 0.5
	raute.position = -raute.size * 0.5
	raute.rotation = PI / 4.0
	linie.add_child(raute)
	return func(t: float) -> void:
		dunkel.modulate.a = 0.34 * smoothstep(2.2, 4.2, t)
		var k := smoothstep(3.0, 4.6, t)
		gross.modulate.a = k
		gross.scale = Vector2.ONE * lerpf(1.05, 1.0, smoothstep(3.0, 7.5, t))
		linie.modulate.a = smoothstep(4.0, 5.2, t)
		linie.scale.x = lerpf(0.4, 1.0, smoothstep(4.0, 5.6, t))
		klein.modulate.a = smoothstep(4.4, 5.6, t)


# --- Bühne aus den Bibliotheken -----------------------------------------------------------------

func _hoehe(x: float, z: float) -> float:
	for f in _flicken:
		var lx: float = x - f.position.x
		var lz: float = z - f.position.z
		if lx * lx + lz * lz < f.radius * f.radius:
			return f._hoehe(lx, lz)
	return 0.0


func _auf(x: float, z: float, hoch := 0.0) -> Vector3:
	return Vector3(x, _hoehe(x, z) + hoch, z)


## Lichtung aus einem Flicken in der Mitte und einem Ring weiterer Flicken als Hintergrund.
func _buehne(mitte: String, r_mitte: float, ring: Array, licht: String, keim := 3) -> Node3D:
	var stimmung := BiStimmung.new()
	add_child(stimmung)
	_env = stimmung.umgebung.environment
	_sonne = stimmung.sonne
	_sonne.directional_shadow_max_distance = 90.0
	_licht(licht)
	var grund := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	grund.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = BiFarben.BODEN_WALD.lerp(BiFarben.BODEN_WIESE, 0.35)
	gm.roughness = 1.0
	gm.metallic_specular = 0.0
	grund.material_override = gm
	grund.position.y = -0.03
	add_child(grund)
	var m: Node3D = BiFlicken.neu(mitte, r_mitte, keim)
	add_child(m)
	_flicken.append(m)
	for lage in 2:
		var n := ring.size() + lage * 4
		for i in n:
			var f: Node3D = BiFlicken.neu(ring[i % ring.size()] if lage == 0 else "wald", 13.0 + lage * 3.0, keim * 5 + i + lage * 40, lage == 0)
			var w := TAU * (i + 0.5 * lage) / n
			f.position = Vector3(sin(w), 0, cos(w)) * (r_mitte + 10.5 + lage * 21.0)
			add_child(f)
			_flicken.append(f)
	schar = FigSchar.new()
	schar.boden = func(x: float, z: float) -> float: return _hoehe(x, z)
	add_child(schar)
	_cam = Camera3D.new()
	_cam.near = 0.2
	_cam.far = 500.0
	add_child(_cam)
	_cam.make_current()
	return m


## Eine Arbeit aus der Nähe: Insulaner an der Rohstoffquelle, der Schlag trifft, die Quelle gibt nach.
func _arbeit(biom: String, art: String, tat: String, abstand: float, gleich: bool) -> void:
	var m := _buehne(biom, 15.0, ["wald", "wald", "wiese", "wald", "wald", "wiese"], "tag", 4)
	var q: Node3D = null
	var best := -1e9
	for kand in m.quellen:
		# Bäume: ein großer nahe der Mitte. Alles andere: am Rand, damit der Insulaner frei davor steht.
		var d: float = -(kand.position - Vector3(1.0, 0, 3.0)).length() if art == "tree" else kand.position.length()
		if kand.art == art and (art != "tree" or kand.variante < 2) and d > best:
			best = d
			q = kand
	var fall := q.global_transform.basis.x.normalized()
	if art != "tree":
		fall = -Vector3(q.position.x, 0, q.position.z).normalized()
	var quer := fall.rotated(Vector3.UP, PI / 2.0)
	var ort := q.global_position - fall * abstand
	var farbe := Color(str(KtArt.PEOPLE.bergvolk.color))
	var id := schar.insulaner(farbe, "triangle")
	schar.setze(id, _auf(ort.x, ort.z), atan2(fall.x, fall.z))
	schar.spiele(id, tat)
	var tempo: float = FigSchar.P.TEMPO[schar.taetigkeit(id)] * schar._figuren[id].tempo
	# Der Aufprall der Tätigkeit (Figuren-Bibliothek) fällt 0,45 s nach dem Schnitt.
	schar.takt(id, fposmod((float(FigSchar.P.AUFPRALL.get(schar.taetigkeit(id), 0.63)) - 0.45 * tempo / TAU) * TAU, TAU))
	# Ein Zweiter trägt im Hintergrund vorbei.
	var t2 := schar.insulaner(farbe, "triangle")
	var seitlich := q.global_position + quer * -5.5
	schar.setze(t2, _auf(seitlich.x - fall.x * 6.0, seitlich.z - fall.z * 6.0))
	schar.last(t2, {"tree": 0, "rock": 4, "grain": 3, "clay": 1}[art])
	schar.gehe(t2, _auf(seitlich.x + fall.x * 9.0, seitlich.z + fall.z * 9.0), 1.15, "tragen")
	var yaw := atan2(-fall.x, -fall.z) + 0.95
	if art == "tree":
		var bz := q.global_transform.basis.z.normalized()
		yaw = atan2(bz.x, bz.z) + 0.1
	var hoch := 19.0 if art == "grain" else 11.0
	var at := q.global_position - fall * abstand * 0.45 + Vector3(0, 1.05, 0)
	var zustand := {"vor": 0.0, "schlaege": 0}
	_fn = func(t: float, _dt: float) -> void:
		var ph: float = fposmod(schar._figuren[id].takt, TAU) / TAU
		if zustand.vor < 0.63 and ph >= 0.63 and t > 0.05:
			zustand.schlaege += 1
			if gleich or zustand.schlaege >= 2:
				q.abbauen()
				if art == "tree":
					get_tree().create_timer(0.55).timeout.connect(func() -> void: schar.spiele(id, "stirn"))
			else:
				q.treffer()
		zustand.vor = ph
		_fahrt(t, [at, yaw + 0.2, hoch, 8.2, 30.0], [at, yaw, hoch - 2.0, 7.2, 30.0])


## Schafe auf der Heide im Morgenlicht.
func _herde() -> void:
	_buehne("heide", 17.0, ["wald", "heide", "wald", "wald", "heide", "wald"], "morgen", 6)
	_licht("morgen", "tag", 0.55)
	_env.fog_height = 3.0
	var heide := FigHeide.new()
	heide.schar = schar
	add_child(heide)
	heide.herde(_auf(0.5, 1.0), 5.0, 8)
	heide.voegel(_auf(-3, 3), 6.0, 4)
	var hirte := schar.insulaner(Color(str(KtArt.PEOPLE.bergvolk.color)), "triangle")
	schar.setze(hirte, _auf(-4.6, -1.5), 1.2)
	schar.ruhe(hirte)
	# Die Herde soll schon grasen, wenn das Bild beginnt.
	for k in 90:
		heide._process(DT)
		schar._process(DT)
	var at := _auf(0.0, 0.5, 0.7)
	_fn = func(t: float, _dt: float) -> void:
		_fahrt(t, [at, 0.65, 10.0, 15.5, 30.0], [at, 0.4, 8.5, 13.5, 30.0])


## Gebäude wachsen aus dem Boden, Insulaner hämmern und jubeln.
func _bau() -> void:
	_buehne("wiese", 19.0, ["wald", "korn", "wald", "wald", "heide", "wald", "wald"], "tag", 3)
	var farbe := Color(str(KtArt.PEOPLE.bergvolk.color))
	var plan := [["dorfplatz", 0.0, -4.5, 0.0], ["huette", -8.0, -0.5, 0.5], ["wohnhaus_mittel", 8.2, -1.0, -0.45],
		["lager", -5.2, 5.5, 0.9], ["acker", 6.0, 6.0, -0.8]]
	var bauten: Array = []
	for i in plan.size():
		var e: Array = plan[i]
		var typ := str(e[0])
		var ort := _auf(e[1], e[2])
		var haus := MeshInstance3D.new()
		haus.mesh = Gebaeude.mesh(typ, farbe)
		var mat := Gebaeude.material_schnitt(0.0)
		haus.material_override = mat
		haus.position = ort
		haus.rotation.y = e[3]
		add_child(haus)
		var riss := Gebaeude.knoten(typ, farbe, 0)
		riss.position = ort
		riss.rotation.y = e[3]
		add_child(riss)
		var leute: Array = []
		for k in 2:
			var w: float = e[3] + (0.75 if k == 0 else -0.6)
			var p := ort + Vector3(sin(w), 0, cos(w)) * (Gebaeude.radius(typ) + 0.35)
			var id := schar.insulaner(farbe, "triangle")
			schar.setze(id, _auf(p.x, p.z), w + PI)
			schar.spiele(id, "hammer")
			leute.append(id)
		bauten.append({"mat": mat, "haus": haus, "riss": riss, "hoch": Gebaeude.hoehe(typ, farbe), "ab": 0.35 + i * 0.5,
			"leute": leute, "fertig": false})
	var at := _auf(0.0, 0.5, 2.2)
	_fn = func(t: float, _dt: float) -> void:
		for b in bauten:
			var k := clampf((t - float(b.ab)) / 1.7, 0.0, 1.0)
			(b.mat as ShaderMaterial).set_shader_parameter("cut", (float(b.hoch) + 0.2) * smoothstep(0.0, 1.0, k))
			if k >= 1.0 and not b.fertig:
				b.fertig = true
				(b.riss as Node3D).visible = false
				var tw := create_tween()
				tw.tween_property(b.haus, "scale", Vector3(1.035, 1.05, 1.035), 0.09)
				tw.tween_property(b.haus, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				for id in b.leute:
					schar.spiele(id, "jubeln")
		_fahrt(t, [at, 0.42, 17.0, 34.0, 32.0], [at, 0.12, 20.0, 29.0, 32.0])


## Wächter im Gleichschritt vor Palisade, Wachturm und Kaserne.
func _marsch() -> void:
	_buehne("wiese", 22.0, ["wald", "fels", "wald", "wald", "wald", "fels", "wald"], "tag", 8)
	_licht("tag", "abend", 0.3)
	var farbe := Color(str(KtArt.PEOPLE.bergvolk.color))
	for i in 7:
		var typ := "palisadentor" if i == 3 else "palisade"
		var teil := Gebaeude.knoten(typ, farbe)
		teil.position = _auf(-12.0 + i * 4.0, -5.0)
		add_child(teil)
	var turm := Gebaeude.knoten("wachturm", farbe)
	turm.position = _auf(-15.5, -6.0)
	add_child(turm)
	var kaserne := Gebaeude.knoten("kaserne", farbe)
	kaserne.position = _auf(6.0, -11.5)
	add_child(kaserne)
	var schmiede := Gebaeude.knoten("schmiede", farbe)
	schmiede.position = _auf(-5.0, -11.0)
	schmiede.rotation.y = 0.3
	add_child(schmiede)
	var trupp: Array = []
	for reihe in 6:
		for spalte in 3:
			var id := schar.waechter(farbe, "triangle")
			schar._figuren[id].tempo = 1.0
			schar._figuren[id].mass = 1.0 + 0.02 * ((reihe + spalte) % 3 - 1)
			var p := _auf(-9.0 - reihe * 1.5, 0.6 + spalte * 1.25)
			schar.setze(id, p, PI / 2.0)
			schar.takt(id, 0.0)
			schar.gehe(id, _auf(p.x + 40.0, p.z), 1.42, "marsch")
			trupp.append(id)
	_fn = func(t: float, _dt: float) -> void:
		var vorn: Vector3 = schar.ort(trupp[0])
		var at := Vector3(vorn.x - 3.2, 1.15, 1.6)
		_fahrt(t, [at, 0.62, 5.0, 12.5, 30.0], [at, 0.3, 6.5, 11.0, 30.0])


## Das Wahrzeichen eines Volks, davor sein Dorf und seine Leute.
func _wahrzeichen(volk: String, ring: Array, licht: String, nr: int) -> void:
	_buehne("wiese", 19.0, ring, licht, 10 + nr)
	if licht == "morgen":
		_licht("morgen", "tag", 0.6)
	elif licht == "abend":
		_licht("tag", "abend", 0.55)
	var farbe := Color(str(KtArt.PEOPLE[volk].color))
	var form := str(KtArt.PEOPLE[volk].shape)
	var typ := "wahrzeichen_" + volk
	var wz := Gebaeude.knoten(typ, farbe)
	wz.position = _auf(0, 0)
	add_child(wz)
	var hoch := Gebaeude.hoehe(typ, farbe)
	var haeuser := [["wohnhaus_gross", -9.5, -3.0, 0.7], ["huette", 9.0, -4.0, -0.6], ["wohnhaus_mittel", -7.0, -10.5, 0.3],
		["lager", 8.0, -11.0, -0.3]]
	for e in haeuser:
		var h := Gebaeude.knoten(str(e[0]), farbe)
		h.position = _auf(e[1], e[2])
		h.rotation.y = e[3]
		add_child(h)
	var leute := [[-2.6, 6.2, "jubeln"], [2.9, 6.6, "winken"], [0.4, 7.4, "jubeln"], [-5.5, 5.2, "winken"], [5.6, 5.0, "umsehen"]]
	for e in leute:
		var id := schar.insulaner(farbe, form)
		schar.setze(id, _auf(e[0], e[1]), PI + atan2(e[0], e[1]) * 0.6)
		schar.spiele(id, str(e[2]))
	var geher := schar.insulaner(farbe, form)
	schar.setze(geher, _auf(-9.0, 4.0))
	schar.last(geher, nr)
	schar.gehe(geher, _auf(9.0, 8.5), 1.2, "tragen")
	var at := Vector3(0, hoch * 0.55, 0)
	var dist := hoch * 1.15 + 11.0
	var y0 := 0.5 - nr * 0.0
	_fn = func(t: float, _dt: float) -> void:
		_fahrt(t, [at, y0, -7.0, dist + 2.5, 32.0], [at, y0 - 0.3, -3.0, dist, 32.0])
