extends Node
## Aufbau (Vorschau): spielt eine Partie am echten Bildschirm (b_screen.gd) und legt Standbilder ab.
## Der Mensch auf Platz 1 wird von einem Computer geführt; einzelne Bilder zeigen Bauring, Feld und Handel.
## Film (ohne Beschriftung im Bild): … --write-movie <datei.avi> --fixed-fps 30 res://tools/aufbau_shots.tscn -- --film
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_shots.tscn -- --out=<ordner>

const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")

const PEOPLE := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

var _out := ""
var _scr
var _helper
var _film_mode := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	_film_mode = "--film" in OS.get_cmdline_user_args()
	if (_out == "" and not _film_mode) or DisplayServer.get_name() == "headless":
		push_error("aufbau_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_scr = BScreen.new()
	_scr.settings = {"bot_speed": "normal"}
	add_child(_scr)
	var seats: Array = []
	for i in 4:
		seats.append({"device": -1 if i == 0 else -10, "people": PEOPLE[i], "bot": i > 0, "name": "Mattis" if i == 0 else "", "level": "medium"})
	_scr.start(seats, {"board": "standard"}, 7)
	_helper = BBot.new(_scr.game, 0)
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(shot_name: String) -> void:
	if _film_mode:
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("aufbau_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _press(cmd: StringName) -> void:
	_scr._on_pressed(-1, cmd)


## Zeit vorspulen: Regelkern und Computer ohne Bild, der Mensch wird vom Helfer gespielt.
func _forward(seconds: float, play := true) -> void:
	var g = _scr.game
	for n in g.ticks(seconds):
		if g.phase != "run":
			break
		g.step()
		for p in _scr.bots:
			_scr.bots[p].think()
		if play:
			_helper.think()
	_scr._view_dirty = true
	_scr._spots_dirty = true


func _own(city := false) -> int:
	var g = _scr.game
	for v in g.buildings:
		if int(g.buildings[v].player) == 0 and bool(g.buildings[v].city) == city:
			return int(v)
	return -1


func _run() -> void:
	var g = _scr.game
	await _wait(1.5)
	# Startplätze: der Mensch setzt über den Cursor.
	var shown := false
	while g.phase == "setup":
		if g.setup_player() == 0 and _scr._setup_vertex < 0:
			var c: Array = _helper.setup_choice()
			_scr.cursor_kind = "vertex"
			_scr.cursor_id = int(c[0])
			if not shown:
				shown = true
				await _wait(0.3)
				await _shot("01_startplatz")
			_press(&"accept")
			_scr.cursor_kind = "edge"
			_scr.cursor_id = int(c[1])
			await _wait(0.2)
			_press(&"accept")
		await _wait(0.2)
	if "--film" in OS.get_cmdline_user_args():
		await _film()
		return
	await _wait(6.0)
	await _shot("02_erster_tag")
	_forward(70.0)
	await _wait(4.0)
	await _shot("03_alle_arbeiten")
	# Nahansicht: Insulaner bei der Arbeit.
	_scr.view.set_focus(_scr.view.world_pos("vertex", _own()))
	_scr.view.zoom_by(-0.6)
	await _wait(2.5)
	await _shot("03b_nah")
	await _wait(1.3)
	await _shot("03c_nah")
	if "--quick" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	_scr.view.reset_view()
	await _wait(1.5)
	# Bauring an der eigenen Siedlung.
	_scr.cursor_kind = "vertex"
	_scr.cursor_id = _own()
	_press(&"accept")
	await _wait(0.4)
	await _shot("04_bauring")
	_press(&"back")
	# Feld: Arbeitsplätze.
	for s in _scr.spots:
		if s[0] == "hex" and g.workers(0, int(s[1])) > 0:
			_scr.cursor_kind = "hex"
			_scr.cursor_id = int(s[1])
			break
	await _wait(0.4)
	await _shot("05_feld")
	_press(&"lt")
	await _wait(0.4)
	await _shot("06_handel")
	_press(&"back")
	# Bis zur ersten Sturm-Vorhersage.
	for n in 40:
		if not g.storm_plan.is_empty():
			break
		_forward(5.0)
	await _wait(3.0)
	await _shot("07_sturm_vorhersage")
	_forward(360.0)
	await _wait(4.0)
	await _shot("08_mitte")
	_forward(420.0)
	await _wait(4.0)
	await _shot("09_spaet")
	for n in 400:
		if g.phase != "run":
			break
		_forward(10.0)
	await _wait(1.5)
	await _shot("10_ende")
	print("aufbau_shots: fertig, Tag %d, Sieger %d" % [g.day(), g.winner])
	get_tree().quit()


## Kurzer Film: erster Tag, Nahansicht der Insulaner, Bauring, Handel, Sturm-Vorhersage.
func _film() -> void:
	var g = _scr.game
	await _wait(7.0)
	_forward(60.0)
	await _wait(3.0)
	_scr.view.set_focus(_scr.view.world_pos("vertex", _own()))
	_scr.view.zoom_by(-0.6)
	await _wait(8.0)
	_scr.view.reset_view()
	await _wait(2.0)
	_scr.cursor_kind = "vertex"
	_scr.cursor_id = _own()
	_press(&"accept")
	await _wait(1.2)
	for cmd in [&"right", &"down", &"left"]:
		_press(cmd)
		await _wait(0.7)
	_press(&"back")
	await _wait(0.8)
	_press(&"lt")
	await _wait(1.0)
	_press(&"right")
	await _wait(0.6)
	_press(&"accept")
	await _wait(1.2)
	_press(&"back")
	for n in 40:
		if not g.storm_plan.is_empty():
			break
		_forward(5.0)
	await _wait(5.0)
	_forward(300.0)
	await _wait(6.0)
	get_tree().quit()
