extends Node
## Aufbau, Politur (Phase 4): Standbilder der vier Wahrzeichen, der reagierenden Felder und des Münzflugs.
## Spielt eine Partie am echten Bildschirm an (der Mensch wird von einem Computer geführt), setzt dann jedem Volk
## sein Wahrzeichen neben eine eigene Stadt und nimmt jedes aus der Nähe auf.
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_politur_shots.tscn -- --out=<ordner>

const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const Res = preload("res://scripts/core/res.gd")

const PEOPLE := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

var _out := ""
var _scr
var _helper


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("aufbau_politur_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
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
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("aufbau_politur_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _forward(seconds: float) -> void:
	var g = _scr.game
	for n in g.ticks(seconds):
		if g.phase != "run":
			break
		g.step()
		for p in _scr.bots:
			_scr.bots[p].think()
		_helper.think()
	_scr._view_dirty = true
	_scr._spots_dirty = true


func _building(p: int) -> int:
	var g = _scr.game
	var best := -1
	for v in g.buildings:
		if int(g.buildings[v].player) == p and (best < 0 or bool(g.buildings[v].city)):
			best = int(v)
	return best


func _near(at: Vector3, zoom := -0.75) -> void:
	_scr.view.reset_view()
	_scr.view.set_focus(at)
	_scr.view.zoom_by(zoom)


func _run() -> void:
	var g = _scr.game
	await _wait(1.0)
	while g.phase == "setup":
		if g.setup_player() == 0 and _scr._setup_vertex < 0:
			var c: Array = _helper.setup_choice()
			_scr.cursor_kind = "vertex"
			_scr.cursor_id = int(c[0])
			_scr._on_pressed(-1, &"accept")
			_scr.cursor_kind = "edge"
			_scr.cursor_id = int(c[1])
			await _wait(0.1)
			_scr._on_pressed(-1, &"accept")
		await _wait(0.1)
	# Ein paar Tage: Die Felder tragen Spuren der Ernte.
	_forward(60.0)
	await _wait(14.0)
	_near(_scr.view.world_pos("vertex", _building(0)), -0.7)
	await _wait(6.0)
	await _shot("felder_spuren_nah")
	# Auswahl: der Saum des Felds unter dem Cursor.
	_scr.view.reset_view()
	for s in _scr.spots:
		if s[0] == "hex" and g.workers(0, int(s[1])) > 0:
			_scr.cursor_kind = "hex"
			_scr.cursor_id = int(s[1])
			break
	await _wait(1.6)
	await _shot("feld_auswahl")
	_scr._on_pressed(-1, &"x")
	await _wait(0.12)
	await _shot("feld_abrufen_leuchtet")
	_scr._on_pressed(-1, &"accept")
	# Münzflug: mehrere Münzen unterwegs und wartend.
	for k in 3:
		g.players[0].res[Res.WOOD] += 1
		_scr.hud.fly(_scr.view.screen_pos("vertex", _building(0)), 0, Res.WOOD, ["vertex", _building(0)])
		await _wait(0.16)
	await _shot("muenzflug_unterwegs")
	await _wait(0.42)
	await _shot("muenzflug_wartet")
	await _wait(1.0)
	# Bau: Ein fertiges Bauwerk federt nach, am Boden läuft der Ring.
	_scr.view.reset_view()
	var before: int = g.buildings.size()
	for n in 200:
		_forward(2.0)
		if g.buildings.size() > before:
			break
	await _wait(0.14)
	await _shot("bau_fertig")
	await _wait(1.0)
	# Jedem Volk sein Wahrzeichen neben ein eigenes Gebäude.
	for p in 4:
		g.landmarks[p] = _building(p)
	await _wait(0.5)
	_scr.view.reset_view()
	await _wait(1.5)
	await _shot("wahrzeichen_alle")
	for p in 4:
		var mark: Node3D = _scr.sites.landmark_of(p)
		_near(mark.global_position, -0.85)
		await _wait(2.6)
		await _shot("wahrzeichen_%s" % PEOPLE[p])
	print("aufbau_politur_shots: fertig")
	get_tree().quit()
