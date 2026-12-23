extends Node
## Brett bei Farbsehschwäche messen: lässt eine Partie mit vier Völkern laufen und speichert dann
##   <name>_voll.png  (Brett mit Figuren, ohne Volkssymbole, ohne HUD),
##   <name>_leer.png  (dasselbe Bild ohne Figuren und Schiffe: der Unterschied zeigt, wo Figuren stehen),
##   <name>_symbole.png (wie im Spiel: Figuren mit Volkssymbolen, ohne HUD),
##   <name>.json      (Bildlage jeder Figur mit Besitzer, Stichproben je Feld, Zahlenchips).
## Auswertung: python tools/farbschwaeche.py <ordner>. Braucht ein Fenster:
##   godot --path . --audio-driver Dummy --screen 1 res://tools/farbschwaeche_shots.tscn --
##     --out=entwuerfe/x --mode=klassik|archipel [--board=standard|riesig] [--turns=16] --size=1920x1080

const ShotSize = preload("res://tools/shot_size.gd")
const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const BoardView = preload("res://scripts/view/board_view.gd")

const PEOPLE := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _out := "entwuerfe/farbschwaeche"
var _mode := "klassik"
var _board := "standard"
var _turns := 16
var _main: Node
var _me := Bot.new(99)
var _gs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--mode="):
			_mode = a.trim_prefix("--mode=")
		elif a.begins_with("--board="):
			_board = a.trim_prefix("--board=")
		elif a.begins_with("--turns="):
			_turns = int(a.trim_prefix("--turns="))
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# Notbremse: hängt die Partie, endet der Lauf trotzdem.
	get_tree().create_timer(900.0).timeout.connect(func(): print("Abbruch: Zeit"); get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = OS.get_user_data_dir().path_join("farbschwaeche_saves_%d" % int(Time.get_unix_time_from_system() * 1000.0))
	add_child(_main)
	ShotSize.apply(get_window(), ShotSize.wanted())
	await _frames(40)
	var seats := [{"device": InputRouter.KEYBOARD, "people": PEOPLE[0], "bot": false, "name": "Mattis"}]
	for i in range(1, 4):
		seats.append({"device": -10, "people": PEOPLE[i], "bot": true, "name": "", "level": "medium"})
	if _mode == "archipel":
		_main._start_game(seats, {"mode": "archipel", "speed": "fast"})
	else:
		_main._start_game(seats, {"board": _board, "speed": "fast"})
	for i in 600:
		if _main.get("_game") != null:
			break
		await get_tree().process_frame
	_gs = _main._game
	await _frames(60)
	if _mode == "archipel":
		await _play_rounds_archipel(_turns)
	else:
		await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
		await _play_turns(_turns)
		await _until(func(): return _gs.game.phase == Game.Phase.MAIN and _gs.game.active == 0 and _gs.mode == "widget")
	await _frames(30)
	await _measure("%s_%s" % [_mode, _board if _mode != "archipel" else "normal"])
	print("Fertig: ", _out)
	get_tree().quit()


func _measure(name: String) -> void:
	var view: BoardView = _gs.view
	var hud: CanvasItem = _gs.hud
	hud.visible = false
	# Auch Erfolgs-Banner und andere 2D-Ebenen über dem Brett ausblenden.
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false)
	for l in layers:
		l.visible = false
	# Hafenschilder verdecken sonst Schiffe und Felder.
	for n in view._sign_nodes.values():
		n.visible = false
	view.set_calm(0.0)
	var syms := view.piece_symbols
	view.set_piece_symbols(true)
	# Gesamtansicht (Archipel: sonst nah an der Heimatinsel).
	view.reset_view()
	view.set_focus(Vector3.INF)
	view.zoom_by(1.0)
	# Ohne HUD rückt die Kamera nach: warten, bis sie ruht.
	await _frames(30)
	var last := Transform3D()
	for i in 900:
		var now := view.camera().global_transform
		if now.is_equal_approx(last):
			break
		last = now
		await get_tree().process_frame
	await _frames(10)
	await _save(name + "_symbole")
	view.set_piece_symbols(false)
	await _frames(10)
	await _save(name + "_voll")
	var layout := _layout(view)
	var cam_xf := view.camera().global_transform
	var hide: Array[Node3D] = [view.get_node("Pieces"), view.get_node("PiecesBatch")]
	var fleet = _fleet()
	if fleet != null:
		hide.append(fleet)
		for n in _gs.extras._nodes.values():
			hide.append(n)
	for n in hide:
		n.visible = false
	await _frames(4)
	await _save(name + "_leer")
	if not view.camera().global_transform.is_equal_approx(cam_xf):
		push_error("Kamera hat sich zwischen den Bildern bewegt")
	for n in hide:
		n.visible = true
	view.set_piece_symbols(syms)
	hud.visible = true
	for l in layers:
		l.visible = true
	for n in view._sign_nodes.values():
		n.visible = true
	var f := FileAccess.open(_out.path_join(name + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(layout, " "))


func _fleet():
	var ex = _gs.get("extras")
	return ex.fleet if ex != null else null


func _layout(view: BoardView) -> Dictionary:
	var cam := view.camera()
	var game = view._game
	var board = view._board
	var px := func(p: Vector3) -> Array:
		var s := cam.unproject_position(p)
		return [s.x, s.y]
	var players := []
	for pl in game.players:
		players.append({"people": str(pl.people_id), "color": pl.color().to_html(false)})
	var pieces := []
	for key in view._piece_nodes:
		var k := String(key)
		var parts := k.substr(1).split("_")
		var node: Node3D = view._piece_nodes[key]
		if k.begins_with("r"):
			var ei := int(parts[0])
			var mid := view.world_pos("edge", ei)
			var e = board.edges[ei]
			var d: Vector2 = (board.vertices[e.b].pos - board.vertices[e.a].pos).normalized() * 0.27
			var dir := Vector3(d.x, 0, d.y)
			pieces.append({"kind": "road", "player": int(parts[1]), "a": px.call(mid - dir + Vector3(0, 0.05, 0)),
				"b": px.call(mid + dir + Vector3(0, 0.05, 0)), "r": _radius(cam, mid, 0.09)})
		elif k.begins_with("b"):
			var city := parts[2] == "true"
			var c := node.global_position + Vector3(0, 0.3 if city else 0.22, 0)
			pieces.append({"kind": "city" if city else "settlement", "player": int(parts[1]), "a": px.call(c),
				"b": px.call(c), "r": _radius(cam, c, 0.4 if city else 0.3)})
	var fleet = _fleet()
	if fleet != null:
		for s in fleet.ships:
			if s.node != null and s.player >= 0 and s.node.is_visible_in_tree():
				var c: Vector3 = s.node.global_position + Vector3(0, 0.2, 0)
				pieces.append({"kind": "ship", "player": int(s.player), "a": px.call(c), "b": px.call(c), "r": _radius(cam, c, 0.4)})
	if fleet != null:
		# Archipel: Ertragsgebäude und Werkstätten auf den Feldern, Häfen, Handelsposten.
		for key in _gs.extras._nodes:
			var k := String(key)
			var parts := k.substr(1).split("_")
			var owner := int(parts[2]) if k.begins_with("b") else int(parts[1]) if k.begins_with("h") else int(parts[0])
			var kind: String = {"b": "bau", "h": "hafen", "p": "posten"}[k.substr(0, 1)]
			var c: Vector3 = _gs.extras._nodes[key].global_position + Vector3(0, 0.15, 0)
			pieces.append({"kind": kind, "player": owner, "a": px.call(c), "b": px.call(c), "r": _radius(cam, c, 0.3)})
	var hexes := []
	for i in board.hexes.size():
		var h = board.hexes[i]
		if not h.land:
			continue
		var pts := []
		for r: float in [0.35, 0.5, 0.65, 0.78]:
			for a in 18:
				var off: Vector2 = Vector2(cos(a * TAU / 18.0), sin(a * TAU / 18.0)) * r
				if int(h.number) > 0 and off.distance_to(BoardView.TERRACE_C) < BoardView.TERRACE_R + 0.08:
					continue
				var y: float = BoardView.TILE_H + BoardView.relief(str(h.terrain), off.x, off.y)
				pts.append(px.call(Vector3(h.pos.x + off.x, y, h.pos.y + off.y)))
		var e := {"terrain": str(h.terrain), "number": int(h.number), "samples": pts}
		if int(h.number) > 0:
			var cc := view.world_pos("hex", i)
			e["chip"] = px.call(cc)
			e["chip_r"] = _radius(cam, cc, BoardView.CHIP_R)
		hexes.append(e)
	return {"players": players, "pieces": pieces, "hexes": hexes, "size": [get_viewport().size.x, get_viewport().size.y],
		"visible": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]}


func _radius(cam: Camera3D, p: Vector3, r: float) -> float:
	return cam.unproject_position(p).distance_to(cam.unproject_position(p + Vector3(r, 0, 0)))


func _save(name: String) -> void:
	if ShotSize.apply(get_window(), ShotSize.wanted()):
		await _frames(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("Bild: ", _out.path_join(name + ".png"))


# --- Partie laufen lassen ------------------------------------------------------------

func _until(cond: Callable, cap := 30000) -> void:
	_gs.bot_delay = 0.0
	for i in cap:
		if cond.call() or _gs.game.phase == Game.Phase.GAME_OVER:
			break
		_step()
		await get_tree().process_frame
	_gs.bot_delay = -1.0


func _play_turns(n: int) -> void:
	var target: int = _gs.game.turn_number + n
	await _until(func(): return _gs.game.turn_number >= target)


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


func _play_rounds_archipel(rounds: int) -> void:
	_gs.bot_delay = 0.0
	var guard := 0
	while _gs.game.round_no < rounds and guard < 20000:
		guard += 1
		if not _gs.is_bot(_gs.game.current):
			if _gs.mode == "main":
				_gs._do_action("end")
			elif _gs.mode == "list":
				_press(&"back")
			elif ["roll", "yield", "pick"].has(_gs.mode):
				_press(&"accept")
		await get_tree().process_frame
	_gs.bot_delay = 1.0
	# Bis der Mensch wieder dran ist und die Schiffe liegen.
	for i in 3000:
		if _gs.mode == "main" and not _gs.is_bot(_gs.game.current):
			break
		if not _gs.is_bot(_gs.game.current) and ["roll", "pick", "yield"].has(_gs.mode):
			_press(&"accept")
		await get_tree().process_frame
	await _frames(120)


func _press(cmd: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, cmd)
	InputRouter.released.emit(InputRouter.KEYBOARD, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
