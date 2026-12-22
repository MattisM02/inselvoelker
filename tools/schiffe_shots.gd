extends Node
## Schiffe ansehen (braucht ein Fenster): eine ganze Runde mit Seewegen als Bilder oder Film, Leistung.
##   godot --path . --resolution 1280x720 --audio-driver Dummy res://tools/schiffe_shots.tscn -- --out=entwuerfe/schiffe_1912
##   --vier = vier eigene Seewege, --volk=0..3 = Volk des Menschen, --kurz = nur das erste Bild
##   --perf [--quality=low]  nur Bildrate messen (24 Schiffe)
##   --film                  Ablauf fürs Video: dazu Godot mit --write-movie datei.avi --fixed-fps 30 starten
##   --nah                   Kamera nah am Heimatsteg des Menschen (Anlegen ansehen)

const Settings = preload("res://scripts/core/settings.gd")

var _out := "entwuerfe/schiffe_1912"
var _turned := 0  # welches Volk der Mensch spielt
var _main: Node
var _s
var _g
var _view


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--volk="):
			_turned = int(a.trim_prefix("--volk="))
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
	if want.y > 1300:  # so hoch wie der Bildschirm: ohne Titelleiste
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		want = Vector2i(2560, 1440)
		DisplayServer.window_set_position(DisplayServer.screen_get_position())
	DisplayServer.window_set_size(want)
	await _wait(0.5)
	var seats := []
	var peoples := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	for k in _turned:
		peoples.append(peoples.pop_front())
	for p in peoples:
		seats.append({"device": InputRouter.KEYBOARD if seats.is_empty() else -10, "people": p, "bot": not seats.is_empty(), "name": "", "level": "medium"})
	_main._start_game(seats, {"mode": "archipel", "speed": "normal"})
	while _main._game == null:
		await _wait(0.2)
	await _wait(2.0)
	_s = _main._game
	_g = _s.game
	_view = _s.view
	if "--perf" in args:
		for c in _main.find_children("*", "CanvasLayer", true, false):
			c.visible = false
	for hi in _g.board.hexes.size():
		_g.visible[hi] = true
	_routes(3 if "--perf" in args else 1)
	_fill()
	_s._refresh()
	await _wait(2.0)
	if "--nah" in args:
		_close()
	if "--perf" in args:
		await _perf()
	elif "--film" in args:
		await _round(false)
	else:
		await _round(true)
	get_tree().quit()


## Eigene Kamera schräg über dem Heimatsteg des Menschen, so nah, dass man das Anlegen sieht.
func _close() -> void:
	var fleet = _s.extras.fleet
	var mine: Array = fleet.ships.filter(func(s): return s.player == 0 and not s.ways.is_empty())
	if mine.is_empty():
		return
	var route: Dictionary = _g.players[0].routes[mine[0].island]
	var vi := int(route.home_v)
	var at: Vector3 = mine[0].node.global_position
	var sea: Vector2 = fleet.lanes.sea_dir(vi)
	var side := Vector2(sea.y, -sea.x)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38.0
	var eye := at + Vector3(sea.x, 0, sea.y) * 3.2 + Vector3(side.x, 0, side.y) * 1.2 + Vector3.UP * 2.6
	cam.look_at_from_position(eye, at + Vector3(sea.x, 0, sea.y) * 0.8, Vector3.UP)
	cam.make_current()
	print("FILM NAH an Ecke ", vi)


## Jeder Spieler fährt zu zwei fremden Inseln.
func _routes(n: int) -> void:
	for p in _g.players.size():
		var home: int = _g.players[p].home
		var from := _port(home, p)
		_g.village[from] = p
		_g.harbor[from] = true
		for k in (4 if "--vier" in OS.get_cmdline_user_args() and p == 0 else 2):
			var to: int = _g.players[(p + 1 + maxi(0, k - 1)) % 4].home if k != 1 else _g.board.hexes[_g.board.market_hex].island
			var far := _port(to, p + 2)
			_g.harbor[far] = true
			if _g.village[far] < 0:
				_g.village[far] = p
			_g.players[p].routes[to] = {"ships": n, "home_v": from, "far_v": far, "out": p != 0}


func _port(isl: int, n: int) -> int:
	var all: Array = range(_g.board.vertices.size()).filter(func(v):
		return _g.board.vertices[v].coastal and _g.board.vertex_island[v] == isl and _g.village[v] < 0 \
			and not _g.board.vertices[v].neighbors.any(func(w): return _g.village[w] >= 0 or _g.harbor[w]))
	if all.is_empty():
		all = range(_g.board.vertices.size()).filter(func(v): return _g.board.vertices[v].coastal and _g.board.vertex_island[v] == isl)
	return all[(n * 5) % all.size()]


## In den fremden Häfen wartet schon Ladung; ein Seeweg hat ein Segel.
func _fill() -> void:
	for p in _g.players.size():
		var k := 0
		for island in _g.players[p].routes:
			var depot: Array = _g.empty()
			for hi in _g.board.islands[island].hexes:
				var res: int = _g.board.hex_res(hi)
				if res >= 0 and _g.total(depot) < 3:
					depot[res] += 1 + k
			_g.players[p].depots[island] = depot
			k += 1
	var mine: Dictionary = _g.players[0].routes
	mine[mine.keys()[0]]["sails"] = 1


## Eine ganze Runde: Zugende, die anderen sind dran, Ankunft zu Beginn des nächsten Zugs, Wurf. shots = Bilder statt Film.
func _round(shots: bool) -> void:
	_s._throw()
	while _s.mode != "main":
		if _g.phase == _g.Phase.STORM:
			_g.move_storm(_g.storm_targets()[0])
			_s._advance()
		await get_tree().process_frame
	_g.players[0].stock[_g.BREAD] += 1
	_g.provision(0)
	_s._refresh()
	await _wait(0.5)
	print("FILM AB ", Engine.get_process_frames() / 30.0)
	await _wait(1.5)
	if shots:
		await _shot("1_mein_zug_%d" % _turned if _turned > 0 else "1_mein_zug")
		if "--kurz" in OS.get_cmdline_user_args():
			return
	_g.end_turn()
	_s._advance()
	await _wait(1.6)
	if shots:
		await _shot("2_ablegen")
	var seen := false
	while _s.mode != "arrive":
		if shots and not seen and _g.current == 2:
			seen = true
			await _shot("3_drueben")
		if _s.mode == "summary":
			await _wait(1.5)
			_s._since_done()
		await get_tree().process_frame
	print("FILM HEIM ", Engine.get_process_frames() / 30.0)
	for i in 5:
		await _wait(0.35)
		if shots:
			await _shot("4_heimkehr_%d" % i)
	await _wait(1.5)
	if shots:
		await _shot("5_vor_dem_wurf")
		return
	_s._throw()
	await _wait(5.0)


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
	for out in [true, false, true, false]:
		for p in 4:
			for island in _g.players[p].routes:
				_g.players[p].routes[island].out = out
			var t := Time.get_ticks_usec()
			_s.extras.fleet.sync()
			print("Spieler %d %s: %.1f ms für die Abfahrt" % [p, "hinaus" if out else "heim", (Time.get_ticks_usec() - t) / 1000.0])
			for i in 300:
				_s.extras.fleet.advance(1.0 / 30.0)
	print("Rechenzeit der Flotte je Bild: %.2f ms" % (used / 600000.0))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
