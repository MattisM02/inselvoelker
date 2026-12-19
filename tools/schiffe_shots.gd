extends Node
## Schiffe ansehen (braucht ein Fenster): Nahaufnahmen am Steg von oben und der Seite, Händler-Ankunft, Leistung.
##   godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/schiffe_shots.tscn -- --out=entwuerfe/schiffe_1912
##   --perf [--quality=low]  nur Bildrate messen (24 Schiffe)
##   --film                  Ablauf fürs Video: dazu Godot mit --write-movie datei.avi --fixed-fps 30 starten

const Settings = preload("res://scripts/core/settings.gd")

var _out := "entwuerfe/schiffe_1912"
var _main: Node
var _s
var _g
var _view


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://schiffe_shots_saves"
	for a in args:
		if a.begins_with("--quality="):
			Settings.set_quality(_main.settings, a.get_slice("=", 1))
	_main.settings.music = 0
	var want := DisplayServer.window_get_size()
	add_child(_main)
	DisplayServer.window_set_size(want)
	await _wait(0.5)
	var seats := []
	for p in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": InputRouter.KEYBOARD if seats.is_empty() else -10, "people": p, "bot": not seats.is_empty(), "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	while _main._game == null:
		await _wait(0.2)
	await _wait(2.0)
	_s = _main._game
	_g = _s.game
	_view = _s.view
	_s.set_process(false)
	for c in _main.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for hi in _g.board.hexes.size():
		_g.visible[hi] = true
	_routes(3 if "--perf" in args else 1)
	_s._refresh()
	await _wait(3.0)
	if "--perf" in args:
		await _perf()
	elif "--film" in args:
		await _film()
	else:
		await _shots()
	get_tree().quit()


## Jeder Spieler fährt zu zwei fremden Inseln.
func _routes(n: int) -> void:
	for p in _g.players.size():
		var home: int = _g.players[p].home
		var from := _port(home, p)
		_g.village[from] = p
		_g.harbor[from] = true
		for k in 2:
			var to: int = _g.players[(p + 1) % 4].home if k == 0 else _g.board.hexes[_g.board.market_hex].island
			var far := _port(to, p + 2)
			_g.harbor[far] = true
			if _g.village[far] < 0:
				_g.village[far] = p
			_g.players[p].routes[to] = {"ships": n, "home_v": from, "far_v": far, "line": []}


func _port(isl: int, n: int) -> int:
	var all: Array = range(_g.board.vertices.size()).filter(func(v):
		return _g.board.vertices[v].coastal and _g.board.vertex_island[v] == isl and _g.village[v] < 0 \
			and not _g.board.vertices[v].neighbors.any(func(w): return _g.village[w] >= 0 or _g.harbor[w]))
	if all.is_empty():
		all = range(_g.board.vertices.size()).filter(func(v): return _g.board.vertices[v].coastal and _g.board.vertex_island[v] == isl)
	return all[(n * 5) % all.size()]


func _at(v: int, out := 0.9) -> Vector3:
	var p: Vector2 = _g.board.vertices[v].pos + _s.extras.lanes.sea_dir(v) * out
	return Vector3(p.x, 0.1, p.y)


func _cam(from: Vector3, to: Vector3) -> void:
	_view.cam_override = {"position": from, "target": to}


## Wartet, bis an irgendeinem Steg ein Schiff liegt, und gibt es zurück.
func _docked():
	for i in 3000:
		for s in _s.extras.fleet.ships:
			if s.docked and s.stay > 1.0 and _s.extras.fleet._bound(s) >= 0:
				return s
		await get_tree().process_frame
	return null


func _shots() -> void:
	await _wait(1.0)
	await _shot("ueberblick")
	var s = await _docked()
	if s == null:
		print("kein Schiff am Steg")
		return
	var port: int = _s.extras.fleet._bound(s)
	var at := _at(port)
	var out: Vector2 = _s.extras.lanes.sea_dir(port)
	_cam(at + Vector3(0, 3.2, 0.5), at)
	await _wait(0.2)
	await _shot("steg_von_oben")
	_cam(at + Vector3(out.x * 2.4 + out.y * 0.9, 0.9, out.y * 2.4 - out.x * 0.9), at)
	await _wait(0.2)
	await _shot("steg_von_der_seite")
	_cam(at + Vector3(0, 2.0, 2.2), at)
	for i in 4:
		await _wait(1.2)
		at = Vector3(s.pos.x, 0.1, s.pos.y)
		_cam(at + Vector3(0, 1.8, 2.0), at)
		await _wait(0.1)
		await _shot("fahrt_%d" % i)
	_g.current = 0
	_g.merchant_left = 2
	_s.merchant.sync()
	var m = _s.merchant._ship
	var to: Vector2 = m.track.at(m.track.length)
	at = Vector3(to.x, 0.1, to.y)
	_cam(at + Vector3(0, 3.0, 3.2), at)
	for i in 4:
		await _wait(0.8)
		await _shot("haendler_%d" % i)
	_cam(at + Vector3(0, 4.0, 0.4), at)
	await _wait(0.2)
	await _shot("haendler_von_oben")


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for show: bool in [true, false, true, false]:
		_s.extras.fleet.visible = show
		_s.extras.set_process(show)
		await _wait(1.0)
		var times: Array[float] = []
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < 4000000:
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			times.append((Time.get_ticks_usec() - t) / 1000.0)
		times.sort()
		print("%s %d Schiffe: im Mittel %.2f ms, 99%% unter %.2f ms, längstes %.2f ms" % ["mit" if show else "ohne", _s.extras.fleet.ships.size(),
			4000.0 / times.size(), times[times.size() * 99 / 100], times[-1]])
	var used := 0
	for i in 600:
		var t := Time.get_ticks_usec()
		_s.extras.fleet.advance(1.0 / 60.0)
		used += Time.get_ticks_usec() - t
	print("Rechenzeit der Flotte je Bild: %.2f ms" % (used / 600000.0))


func _film() -> void:
	var s = await _docked()
	while s.docked:
		var here := Vector3(s.pos.x, 0.1, s.pos.y)
		_cam(here + Vector3(0.3, 2.0, 2.3), here)
		if s.stay < 0.6 and s.stay > 0.5:
			break
		await get_tree().process_frame
	print("FILM AB ", Engine.get_process_frames() / 30.0)
	_g.current = 0
	# Begleitet ein Schiff vom Ablegen auf See.
	var t := 0.0
	while t < 8.0:
		var p := Vector3(s.pos.x, 0.1, s.pos.y)
		_cam(p + Vector3(0.3, 2.0 + t * 0.12, 2.3 + t * 0.12), p)
		await get_tree().process_frame
		t += get_process_delta_time()
	_g.current = 0
	_g.merchant_left = 2
	_s._on_event("merchant", {"player": 0, "trades": 2})
	var m = _s.merchant._ship
	var to: Vector2 = m.track.at(m.track.length)
	var at := Vector3(to.x, 0.1, to.y)
	_cam(at + Vector3(0, 3.4, 3.4), at)
	await _wait(4.5)
	_g.merchant_left = 0
	_s.merchant.sync()
	await _wait(2.5)
	_view.cam_override = {}
	await _wait(2.5)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
