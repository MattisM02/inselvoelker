extends Node
## Aufbau am Sofa: Standbilder einer Partie mit mehreren Menschen an einem Gerät (jeder mit eigenem Cursor).
## Drei Menschen (Tastatur mit Maus, zwei Controller) und ein Computer; die Menschen führt je ein Computer.
## Aufruf (mit Fenster): godot --audio-driver Dummy --screen 1 --path . res://tools/aufbau_sofa_shots.tscn -- --out=<ordner>

const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const Res = preload("res://scripts/core/res.gd")

const PEOPLE := ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
const DEVICES := [-1, 0, 1]

var _out := ""
var _scr
var _helpers: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("aufbau_sofa_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_scr = BScreen.new()
	_scr.settings = {"bot_speed": "normal"}
	add_child(_scr)
	var seats: Array = []
	for i in 4:
		var bot := i >= DEVICES.size()
		seats.append({"device": -10 if bot else DEVICES[i], "people": PEOPLE[i], "bot": bot, "name": "" if bot else ["Mattis", "Jona", "Lea"][i],
			"level": "medium"})
	_scr.start(seats, {"board": "standard"}, 7)
	for i in DEVICES.size():
		_helpers.append(BBot.new(_scr.game, i))
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(shot_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("aufbau_sofa_shots: %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _press(hand: int, cmd: StringName) -> void:
	_scr._on_pressed(DEVICES[hand], cmd)


func _put(hand: int, kind: String, id: int) -> void:
	_scr._use(hand)
	_scr.cursor_kind = kind
	_scr.cursor_id = id


func _forward(seconds: float) -> void:
	var g = _scr.game
	for n in g.ticks(seconds):
		if g.phase != "run":
			break
		g.step()
		for p in _scr.bots:
			_scr.bots[p].think()
		for h in _helpers:
			h.think()
	_scr._view_dirty = true
	_scr._spots_dirty = true


func _own(p: int, city := false) -> int:
	var g = _scr.game
	for v in g.buildings:
		if int(g.buildings[v].player) == p and bool(g.buildings[v].city) == city:
			return int(v)
	return -1


func _run() -> void:
	var g = _scr.game
	await _wait(1.5)
	var shown := false
	while g.phase == "setup":
		var hi: int = _scr._hand_of(g.setup_player())
		if hi >= 0:
			var c: Array = _helpers[hi].setup_choice()
			_put(hi, "vertex", int(c[0]))
			if not shown and hi == 1:
				shown = true
				await _wait(0.3)
				await _shot("s1_startplatz_controller")
			_press(hi, &"accept")
			_put(hi, "edge", int(c[1]))
			await _wait(0.2)
			_press(hi, &"accept")
		await _wait(0.2)
	await _wait(5.0)
	_forward(150.0)
	await _wait(3.0)
	# Drei Cursor zugleich: Feld, Weg, Siedlung.
	for hi in 3:
		var spots: Array = _scr.hand_state(hi).spots
		var want: String = ["hex", "edge", "vertex"][hi]
		for sp in spots:
			if sp[0] == want:
				_put(hi, want, int(sp[1]))
				break
	await _wait(0.4)
	await _shot("s2_drei_cursor")
	# Zwei Bauringe und ein Handel zugleich.
	for p in 3:
		for r in Res.COUNT:
			g.players[p].res[r] = maxi(int(g.players[p].res[r]), 4)
	_put(0, "vertex", _own(0))
	_press(0, &"accept")
	_put(2, "vertex", _own(2))
	_press(2, &"accept")
	_press(1, &"lt")
	await _wait(0.4)
	await _shot("s3_bauringe_und_handel")
	_press(0, &"back")
	_press(2, &"back")
	# Alle drei handeln zugleich: jede Tafel an ihrer festen Stelle.
	_press(0, &"lt")
	_press(2, &"lt")
	await _wait(0.4)
	await _shot("s4_drei_handelstafeln")
	for hi in 3:
		_press(hi, &"back")
	_forward(400.0)
	await _wait(3.0)
	await _shot("s5_spaeter")
	_press(1, &"start")
	await _wait(0.4)
	await _shot("s6_pause")
	_press(0, &"accept")
	g.cfg["win_points"] = maxi(g.vp(0), maxi(g.vp(1), g.vp(2)))
	_forward(30.0)
	await _wait(2.0)
	await _shot("s7_ende")
	get_tree().quit()
