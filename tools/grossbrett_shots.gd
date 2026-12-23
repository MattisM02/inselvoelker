extends Node
## Große Bretter lesbar: klassische Partie gegen Computer auf Groß oder Sehr groß, Bilder in der Gesamtansicht
## samt Messwerten (braucht ein Fenster, nicht --headless):
##   godot --path . --resolution 1280x720 --audio-driver Dummy --screen 1 res://tools/grossbrett_shots.tscn --
##     --out=entwuerfe/x --players=2 --board=gross [--seed=7] [--turns=12]
## Je Bild eine Zeile MESS: Ecken unter Hafenschildern, Gebäude unter Schildern, Schilder unter Spielertafeln,
## überlappende Schilder, kleinster Zahlenchip in Pixeln (Durchmesser).

## Echte 1080er Bilder: nach „--“ zusätzlich --size=1920x1080 (siehe tools/shot_size.gd).
const ShotSize = preload("res://tools/shot_size.gd")

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const CB_DEUT := Basis(Vector3(0.367322, 0.280085, -0.011820), Vector3(0.860646, 0.672501, 0.042940), Vector3(-0.227968, 0.047413, 0.968881))

var _out := "entwuerfe/grossbrett"
var _players := 2
var _board := "gross"
var _seed := 7
var _turns := 12
var _main: Node
var _me := Bot.new(99)
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--players="):
			_players = clampi(int(a.trim_prefix("--players=")), 2, 4)
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--board="):
			_board = a.trim_prefix("--board=")
		elif a.begins_with("--turns="):
			_turns = int(a.trim_prefix("--turns="))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	# Eigener leerer Ordner je Lauf: volle Speicherplätze würden nach dem Überschreiben fragen.
	_main.saves_dir = OS.get_user_data_dir().path_join("grossbrett_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": PEOPLE[0], "bot": false, "name": "Mattis"}]
	for i in range(1, _players):
		seats.append({"device": -10, "people": PEOPLE[i], "bot": true, "name": "", "level": "medium"})
	_main._start_game(seats, {"board": _board, "speed": "fast"})
	# Erster Start (Shader noch nicht im Zwischenspeicher) braucht länger: bis 90 s warten.
	var t0 := Time.get_ticks_msec()
	while _main.get("_game") == null and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	_gs = _main._game
	if _gs == null:
		push_error("Partie startet nicht")
		get_tree().quit(1)
		return
	await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(90)
	await _shot("01_erster_zug")
	var target: int = _gs.game.turn_number + _turns
	await _until(func(): return _gs.game.turn_number >= target)
	await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(90)
	await _shot("02_mitte", true)
	# Herangezoomt am linken Rand (unter der Spielerspalte): dort lag ein 3:1-Schild unter der Tafel.
	var v = _gs.view
	var left := Vector3.INF
	for h in _gs.game.board.hexes:
		if h.land and (left == Vector3.INF or h.pos.x < left.x):
			left = Vector3(h.pos.x, 0.0, h.pos.y)
	v.zoom_by(0.6 - v.zoom())
	v.set_focus(left + Vector3(1.6, 0, 0))
	await _frames(120)
	await _shot("03_nah_links")
	get_tree().quit()


## Messwerte zum aktuellen Bild (Gesamtansicht).
func measure() -> String:
	var view = _gs.view
	var g = _gs.game
	var cam: Camera3D = view.camera()
	var signs: Array = view.sign_screen_rects()
	# Ecken an der Küste (an Land), deren Gebäudeplatz (±10 px) ein Schild überdeckt.
	var corners := 0
	var built := 0
	for v in g.board.vertices.size():
		var land := false
		for h in g.board.vertices[v].hexes:
			if g.board.hexes[h].land:
				land = true
		if not land:
			continue
		var p: Vector2 = view.screen_pos("vertex", v)
		var spot := Rect2(p - Vector2(10, 10), Vector2(20, 20))
		for r in signs:
			if (r as Rect2).intersects(spot):
				corners += 1
				if g.buildings.has(v):
					built += 1
				break
	# Schilder unter Tafeln der Oberfläche (Spielertafeln, offene Rohstoffe).
	var panels: Array = []
	var row: Control = _gs.hud.get("_players_row")
	if row != null:
		for c in row.get_children():
			if c is Control and (c as Control).is_visible_in_tree():
				panels.append((c as Control).get_global_rect())
	for s in _gs.hud.get("_res_strips"):
		if s is Control and (s as Control).is_visible_in_tree():
			panels.append((s as Control).get_global_rect())
	var under := 0
	for r in signs:
		for pr in panels:
			if (r as Rect2).intersects(pr):
				under += 1
				break
	var overlap := 0
	for i in signs.size():
		for j in range(i + 1, signs.size()):
			if (signs[i] as Rect2).intersects(signs[j]):
				overlap += 1
	# Kleinster Zahlenchip im Bild: Durchmesser waagrecht projiziert.
	var chip_min := INF
	var chip_max := 0.0
	for h in g.board.hexes.size():
		var n: Node3D = view.get_node_or_null("Static/Chip%d" % h)
		if n == null:
			n = view.find_child("Chip%d" % h, true, false)
		if n == null or not n.is_visible_in_tree():
			continue
		var c: Vector3 = n.global_position
		var r := BoardView.CHIP_R * n.global_basis.get_scale().x
		var d := cam.unproject_position(c + Vector3(r, 0, 0)).distance_to(cam.unproject_position(c - Vector3(r, 0, 0)))
		chip_min = minf(chip_min, d)
		chip_max = maxf(chip_max, d)
	return "Ecken unter Schild %d | Gebäude unter Schild %d | Schild unter Tafel %d | Schilder überlappend %d | Chip %.1f–%.1f px | Schilder %d" % [
		corners, built, under, overlap, chip_min, chip_max, signs.size()]


func _until(cond: Callable, cap := 30000) -> void:
	_gs.bot_delay = 0.0
	for i in cap:
		if cond.call() or _gs.game.phase == Game.Phase.GAME_OVER:
			break
		_step()
		await get_tree().process_frame
	_gs.bot_delay = -1.0


func _step() -> void:
	var g = _gs.game
	match _gs.mode:
		"intro":
			InputRouter.pressed.emit(_gs.intro_device(), &"accept")
			InputRouter.released.emit(_gs.intro_device(), &"accept")
		"cover", "rolling":
			_press(&"accept")
		"offer":
			_press(&"back")
		"board":
			if _gs._board_sel >= 0:
				_press(&"accept")
			else:
				_me.step(g)
				_gs._advance()
		"widget":
			_me.step(g)
			_gs._advance()


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String, cb := false) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		for i in 3:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var base := _out.path_join("%s_%dp_%s" % [_board, _players, shot_name])
	img.save_png(base + ".png")
	print("Bild: ", base + ".png")
	print("MESS %s %dp %s: %s" % [_board, _players, shot_name, measure()])
	if cb:
		_simulate(img, CB_DEUT).save_png(base + "_deut.png")


## Deuteranopie nachbilden (Machado 2009, halbe Größe).
static func _simulate(src: Image, m: Basis) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGB8)
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y).srgb_to_linear()
			var v := m * Vector3(c.r, c.g, c.b)
			img.set_pixel(x, y, Color(clampf(v.x, 0, 1), clampf(v.y, 0, 1), clampf(v.z, 0, 1)).linear_to_srgb())
	return img
