extends Node
## Aufbau NEU („Dorf“), Runde 2: Standbilder der neuen Teile am echten Bildschirm, jedes mit einem Streifen
## Beschriftung UNTER dem Bild (nie über der gezeigten Stelle). Braucht ein Fenster.
## Aufruf: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_runde2.tscn -- --out=<ordner> [--szene=schmuck|nachbarn|voelker]

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DGame = preload("res://scripts/dorf/d_game.gd")

var _out := ""
var _scene := ""
var scr
var game: DGame


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		if a.begins_with("--szene="):
			_scene = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("dorf_runde2: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _open(people: String, seed_value := 7) -> void:
	if scr != null:
		scr.queue_free()
		await get_tree().process_frame
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": people, "bot": false, "name": "Mattis"}], {"test": true, "fresh": true}, seed_value)
	scr.set_process(false)
	game = scr.game


func _strip(text: String, width: int) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(width, 56)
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


func _shot(shot_name: String, text: String, with_hud := true) -> void:
	scr.hud.visible = with_hud
	scr._aim()
	if not with_hud:
		scr.world.mark("", -1)
	scr.world.sync()
	scr.world.update(1.0, 0.016, true)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var below: Image = await _strip(text, img.get_width())
	var out := Image.create(img.get_width(), img.get_height() + below.get_height(), false, Image.FORMAT_RGBA8)
	img.convert(Image.FORMAT_RGBA8)
	below.convert(Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	out.blit_rect(below, Rect2i(Vector2i.ZERO, below.get_size()), Vector2i(0, img.get_height()))
	var path := _out.path_join(shot_name + ".png")
	out.save_png(path)
	print("dorf_runde2: %s" % path)


func _cam(at: Vector2, yaw: float, pitch: float, dist: float) -> void:
	scr.world.cam_at = at
	scr.world.cam_yaw = yaw
	scr.world.cam_pitch = pitch
	scr.world.cam_dist = dist
	scr.world._place_camera(true)


func _forward(seconds: float) -> void:
	for k in int(seconds * DGame.TICKS_PER_SECOND):
		scr.world.remember()
		game.step()
	scr.world.sync()


func _spot(type: String, around: Vector2, from := 5.0) -> Vector2:
	for ring in 14:
		for k in 16:
			var at := around + Vector2.from_angle(TAU * k / 16.0 + ring * 0.4) * (from + ring * 1.3)
			if game.why_not_place(0, type, at.x, at.y, false) == "":
				return at
	return around


func _run() -> void:
	if _scene in ["", "schmuck"]:
		await _schmuck()
	if _scene in ["", "nachbarn"]:
		await _nachbarn()
	if _scene in ["", "voelker"]:
		await _voelker()
	get_tree().quit()


func _path(art: String, from: Vector2i, to: Vector2i) -> void:
	var c := from
	while true:
		game.cmd(0, "path", [art, c.x, c.y])
		if c == to:
			break
		if c.x != to.x:
			c.x += signi(to.x - c.x)
		else:
			c.y += signi(to.y - c.y)


## Setzt eine Kette von Abschnitten ab einem Punkt in eine Richtung; gibt das Ende zurück.
func _chain(type: String, start: Vector2, rot: int, count: int) -> Vector2:
	var dir: Vector2 = DGame.DIRS[rot]
	var at := start + dir * 2.0
	for k in count:
		var snapped: Vector2 = game.snap_decor(type, at.x, at.y, rot)
		game.cmd(0, "decor", [type, snapped.x, snapped.y, rot])
		at = snapped + dir * 4.0
	return at - dir * 2.0


## Wege, Zäune, Mauern, Tore und Schmuck, vom Spieler gesetzt.
func _schmuck() -> void:
	await _open("handelsliga")
	var s: Vector2 = game.players[0].start
	game.players[0].res = [200, 200, 200, 200, 200]
	for spec in [["huette", Vector2(11, 4), 1], ["huette", Vector2(-10, 6), 7], ["lager", Vector2(-12, -6), 2]]:
		var at := _spot(str(spec[0]), s + (spec[1] as Vector2), 1.0)
		game.cmd(0, "build", [str(spec[0]), at.x, at.y, int(spec[2])])
	_forward(60.0)
	var c0 := game.path_cell(s.x, s.y)
	# Marktplatz vor dem Dorfplatz, Pflasterstraße nach Osten, Pfad nach Süden.
	for dx in range(-1, 2):
		for dz in range(2, 4):
			game.cmd(0, "path", ["marktmitte" if dx == 0 and dz == 2 else "marktpflaster", c0.x + dx, c0.y + dz])
	_path("pflaster", c0 + Vector2i(2, 2), c0 + Vector2i(7, 2))
	_path("pflaster", c0 + Vector2i(5, 2), c0 + Vector2i(5, -3))
	_path("pfad", c0 + Vector2i(0, 4), c0 + Vector2i(0, 8))
	_path("pfad", c0 + Vector2i(0, 6), c0 + Vector2i(-5, 6))
	# Zaun um eine Weide, mit Gatter; Mauer mit Tor und Pfeilern.
	var a := s + Vector2(14.0, 10.0)
	var e := _chain("holzzaun", a, 0, 3)
	e = _chain("holzzaun", e, 6, 1)
	e = _chain("zauntor", e, 6, 1)
	e = _chain("holzzaun", e, 6, 1)
	e = _chain("holzzaun", e, 4, 3)
	e = _chain("holzzaun", e, 2, 3)
	var m := s + Vector2(-22.0, -14.0)
	var me := _chain("steinmauer", m, 0, 2)
	game.cmd(0, "decor", ["mauerpfeiler", me.x, me.y, 0])
	me = _chain("mauertor", me, 0, 1)
	game.cmd(0, "decor", ["mauerpfeiler", me.x, me.y, 0])
	me = _chain("steinmauer", me, 0, 2)
	me = _chain("steinmauer", me, 7, 2)
	# Schmuck am Markt.
	var mk := game.path_mid(c0 + Vector2i(0, 2))
	for spec in [["brunnen", Vector2(0, 5.5), 0], ["marktstand", Vector2(-5.5, 1.0), 2], ["marktstand_tuch", Vector2(5.5, 1.0), 6],
			["bank", Vector2(-3.0, 6.5), 1], ["bank", Vector2(3.0, 6.5), 7], ["laterne", Vector2(-6.5, 6.5), 0], ["laterne", Vector2(6.5, 6.5), 0],
			["fahne", Vector2(-6.5, -2.5), 0], ["pflanzkuebel", Vector2(2.2, -1.6), 0], ["pflanzkuebel", Vector2(-2.2, -1.6), 0],
			["blumenbeet", Vector2(9.5, 4.0), 0], ["wegweiser", Vector2(2.6, 9.0), 3], ["fackel", Vector2(-2.6, 9.0), 0],
			["heuhaufen", Vector2(17.0, 14.0), 0], ["vogelscheuche", Vector2(20.0, 16.0), 2], ["holzstapel", Vector2(-9.0, 3.5), 1],
			["faesser", Vector2(-8.0, 0.5), 0], ["kisten", Vector2(8.5, -1.0), 0], ["sackstapel", Vector2(9.5, 1.5), 0], ["lagerfeuer", Vector2(-13.0, 12.0), 0]]:
		var at2: Vector2 = mk + (spec[1] as Vector2)
		if not game.cmd(0, "decor", [str(spec[0]), at2.x, at2.y, int(spec[2])]):
			print("dorf_runde2: %s passt nicht (%s)" % [spec[0], game.why_not(0, "decor", [str(spec[0]), at2.x, at2.y, int(spec[2])])])
	_forward(4.0)
	_cam(s + Vector2(2, 8), 0.5, 50.0, 58.0)
	await _shot("r2_01_schmuck_dorf", "Selbst gesetzt: Marktpflaster, Pflasterweg, Trampelpfad, Zaun mit Gatter, Mauer mit Tor, Brunnen, Stände, Laternen", false)
	_cam(mk + Vector2(0, 3), 0.9, 44.0, 30.0)
	await _shot("r2_02_markt_nah", "Marktplatz aus der Nähe: Alles steht bündig auf dem Boden", false)
	_cam(a + Vector2(6, -4), -0.5, 42.0, 30.0)
	await _shot("r2_03_zaun_gatter", "Zaun, Gatter und Trampelpfad: Abschnitte rasten Ende an Ende ein", false)
	_cam(m + Vector2(10, 0), 0.3, 42.0, 32.0)
	await _shot("r2_04_mauer_tor", "Steinmauer mit Tor und Pfeilern, auch schräg", false)
	# Die Schmucktafel offen, dann ein Zaun am Zeiger.
	_cam(s + Vector2(2, 8), 0.5, 50.0, 58.0)
	game.players[0].res = [14, 6, 3, 2, 0]
	scr.hud.pal_open = true
	scr.hud.pal_sel = scr.hud.palette.find("holzzaun")
	await _shot("r2_05_schmucktafel", "Die Schmucktafel über der Bauleiste: Bild und Preis, keine Worte; zu Teures ist grau")
	scr.hud.pal_open = false
	scr._choose_pal(scr.hud.palette.find("holzzaun"))
	_cam(a + Vector2(14.5, 1.0), 0.5, 46.0, 34.0)
	scr._mouse = false
	await _shot("r2_06_zaun_am_zeiger", "Ein Zaunabschnitt am Zeiger: Er rastet an das Ende des stehenden Zauns")
	scr._stop_ghost()
	# Abend: Laternen, Fackel und Feuer leuchten.
	scr.world.hour = 22.5
	scr.world.wetter.setze_zeit(22.5)
	scr.world.wetter.sofort()
	_cam(mk + Vector2(0, 4), 0.9, 44.0, 36.0)
	await _shot("r2_07_abend", "Am Abend leuchten Laternen, Fackel und Lagerfeuer", false)


## Computer-Dörfer: drei Stufen bauen 14 Spielminuten lang ihr eigenes Dorf neben dem des Menschen.
func _nachbarn() -> void:
	if scr != null:
		scr.queue_free()
		await get_tree().process_frame
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	scr.start([{"device": -1, "people": "waldlaeufer", "bot": false, "name": "Mattis"},
		{"device": -10, "people": "bergvolk", "bot": true, "level": "easy"},
		{"device": -10, "people": "handelsliga", "bot": true, "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "level": "hard"}], {"test": true, "fresh": true}, 11)
	scr.set_process(false)
	game = scr.game
	for k in 14 * 60 * DGame.TICKS_PER_SECOND:
		scr.world.remember()
		game.step()
		for p in scr.bots:
			scr.bots[p].tick()
	scr.world.sync()
	var names := {1: "Leicht", 2: "Mittel", 3: "Schwer"}
	for p in [1, 2, 3]:
		var at: Vector2 = game.players[p].start
		_cam(at, 0.6 + p * 0.5, 50.0, 62.0)
		await _shot("r2_1%d_nachbar_%s" % [p, str(names[p]).to_lower()], "Computer-Dorf, Stufe %s, nach 14 Minuten: %d Bewohner, selbst gebaut (%s)" % [names[p], game.pop(p), str(game.players[p].people)], false)
	_cam(game.players[3].start, 2.4, 38.0, 30.0)
	await _shot("r2_14_nachbar_schwer_nah", "Das schwere Computer-Dorf aus der Nähe: Brunnen, Fackeln, Wächter vor der Kaserne", false)
	# Das fertige Dorf: Vorrat an der Obergrenze, Pflasterwege und Fackeln, die Freien schlendern durchs Dorf.
	for k in 12 * 60 * DGame.TICKS_PER_SECOND:
		scr.world.remember()
		game.step()
		for p in scr.bots:
			scr.bots[p].tick()
	scr.world.sync()
	var at_hall := 0
	for isl in game.islanders:
		if int(isl.p) == 3 and str(isl.task) == "idle" and Vector2(isl.x, isl.z).distance_to(game.players[3].start) < 8.0:
			at_hall += 1
	_cam(game.players[3].start, 2.1, 52.0, 58.0)
	await _shot("r2_15_schwer_fertig", "Schwer nach 26 Minuten, fertig gebaut: %d Bewohner, %d frei, davon %d am Dorfplatz – die anderen schlendern durchs Dorf" % [game.pop(3), game.idle_count(3), at_hall], false)
	_cam(game.players[3].start + Vector2(0, 6), 2.6, 40.0, 30.0)
	await _shot("r2_16_schwer_fertig_nah", "Pflasterwege zu den Häusern, Fackeln an den Hütten, Markt und Feuer am Platz; Vorrat %s" % str(game.players[3].res), false)


## Völker-Identität: vier Dörfer, jedes mit seinem Startschmuck, seinen Farben und seinem Wahrzeichen.
func _voelker() -> void:
	if scr != null:
		scr.queue_free()
		await get_tree().process_frame
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal"}
	add_child(scr)
	var ids: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	var names: Array = ["Handelsliga: Kontor", "Bergvolk: Bergfried", "Waldläufer: Hüterbaum", "Seefahrerbund: Leuchtfeuer"]
	var seats: Array = []
	for i in 4:
		seats.append({"device": -1 if i == 0 else -10, "people": ids[i], "bot": i > 0, "level": "hard", "name": "Mattis"})
	scr.start(seats, {"test": true, "fresh": true}, 11)
	scr.set_process(false)
	game = scr.game
	await _shot("r2_20_start_wappen", "Beginn: oben das eigene Wappen, rechts die Nachbarn mit Wappen und Bewohnern; in der Leiste das Wahrzeichen")
	for p in 4:
		_cam(game.players[p].start + Vector2(0, 2.0), 0.0, 36.0, 26.0)
		await _shot("r2_2%d_start_%s" % [p + 1, ids[p]], "Dorfplatz der %s zu Beginn: eigene Farben und eigener Schmuck" % str(names[p]).get_slice(":", 0), false)
	# Der Mensch setzt sein Wahrzeichen selbst, die Computer bauen ihres am Ende.
	game.players[0].res = [90, 90, 90, 90, 90]
	var at := _spot("wahrzeichen", game.players[0].start, 12.0)
	game.cmd(0, "build", ["wahrzeichen", at.x, at.y, 0])
	for k in 16 * 60 * DGame.TICKS_PER_SECOND:
		scr.world.remember()
		game.step()
		for p in scr.bots:
			scr.bots[p].tick()
	scr.world.sync()
	for p in 4:
		var mark := Vector2.ZERO
		for b in game.buildings:
			if int(b.p) == p and str(b.type) == "wahrzeichen":
				mark = Vector2(b.x, b.z)
		_cam(mark.lerp(game.players[p].start, 0.35), 0.5 + p * 0.9, 34.0, 40.0)
		await _shot("r2_2%d_wahrzeichen_%s" % [p + 5, ids[p]], "%s – das Wahrzeichen krönt das Dorf (nur Aussehen, kein Vorteil)" % names[p], false)
