extends Node
## Bildfolgen der Inszenierungen: Hauptmenü mit Insel, Kameraflug in die Partie und Siegfeier.
## Aufruf (mit Fenster): godot --path . --audio-driver Dummy res://tools/feier_shots.tscn --
##   --out=<ordner> [--size=1920x1080] [--only=menu,flug,sieg,takt]   (takt = Bildzeiten messen)

const MenuBackdrop = preload("res://scripts/ui/menu_backdrop.gd")
const KB := -1

var _out := ""
var _size := Vector2i(1280, 720)
var _only: Array = ["menu", "flug", "sieg", "takt"]
var _main: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--size="):
			_size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a.begins_with("--only="):
			_only = Array(a.get_slice("=", 1).split(","))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("feier_shots: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.game_seed = 11
	add_child(_main)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = _size
	await _wait(0.8)
	if "menu" in _only:
		await _shot("menu_1_haupt")
		InputRouter.pressed.emit(KB, &"accept")
		await _wait(0.6)
		await _shot("menu_2_neues_spiel")
		InputRouter.pressed.emit(KB, &"back")
		InputRouter.pressed.emit(KB, &"up")
		InputRouter.pressed.emit(KB, &"accept")
		await _wait(0.2)
		await _shot("menu_3_uebergang")
		await _wait(0.6)
		await _shot("menu_4_optionen")
		_main._show_menu()
		await _wait(0.6)
	if "flug" in _only:
		_main.fly_in = 1
		var t := Time.get_ticks_msec()
		_start()
		print("Aufbau: %d ms" % (Time.get_ticks_msec() - t))
		var gs = _main._game
		for k in 9:
			while gs._flight != null and gs._flight._t < 0.1 + k * 0.23:
				await get_tree().process_frame
			await _shot("flug_%d" % k)
		while gs.mode == "flight":
			await get_tree().process_frame
		await _wait(0.5)
		await _shot("flug_ende")
		_main._show_menu()
		await _wait(0.4)
	if "sieg" in _only:
		await _victory("sieg", 0)
		await _victory("niederlage", 1)
	if "takt" in _only:
		await _measure()
	print("feier_shots fertig: ", _out)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%dx%d.png" % [n, _size.x, _size.y]))


## Testpartie: ein Mensch (Tastatur) gegen Computer.
func _start() -> void:
	_main.start_test_game(KB, {"mode": "bots", "opponents": 3, "people": "waldlaeufer", "board": "standard", "name": "Mattis"})


## Bildzeiten (ms) ohne Bildschirmtakt: Kameraflug gegen die ruhige Partie danach.
func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_main.fly_in = 1
	_start()
	var gs = _main._game
	for k in 3:
		await get_tree().process_frame
	print("Kameraflug: ", await _frames_while(func(): return gs.mode == "flight"))
	var until := Time.get_ticks_msec() + 2000
	print("Partie:     ", await _frames_while(func(): return Time.get_ticks_msec() < until))
	if gs.intro != null:
		gs.intro.queue_free()
		gs.intro = null
	_populate(gs.game, 0)
	gs.view.sync(gs.game)
	await _wait(0.5)
	gs._show_game_over()
	print("Siegfeier:  ", await _frames_while(func(): return gs.in_finale()))


func _frames_while(cond: Callable) -> String:
	var ms: Array = []
	var last := Time.get_ticks_usec()
	while cond.call():
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
	ms.sort()
	return "%d Bilder, Median %.1f ms, 99 %% unter %.1f ms, längstes %.1f ms" % [ms.size(), ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1]]


## Partie mit bebautem Brett, in der Platz winner mit 10 Punkten gewinnt: Siegfeier und Siegtafel.
func _victory(prefix: String, winner: int) -> void:
	_main.fly_in = 0
	_start()
	var gs = _main._game
	if gs.intro != null:
		gs.intro.queue_free()
		gs.intro = null
	_populate(gs.game, winner)
	gs.view.sync(gs.game)
	await _wait(0.4)
	gs._show_game_over()
	gs._finale_until = 0  # Das Speichern der Bilder dauert: Die Siegtafel darf nicht von allein kommen.
	var at := [0.2, 0.8, 1.4, 2.2, 3.2, 4.6]
	for k in at.size():
		while gs._party._t < at[k]:
			await get_tree().process_frame
		await _shot("%s_%d" % [prefix, k])
	gs._finale_until = 1
	gs._show_victory_board()
	await _wait(0.9)
	await _shot("%s_6" % prefix)
	# Bis die Kamera in der weiten Aufsicht steht (Gleitzeit zählt in Spielzeit, auf langsamen Rechnern länger).
	for i in 600:
		if not is_instance_valid(gs._party) or not gs._party._moving:
			break
		await get_tree().process_frame
	await _wait(0.3)
	await _shot("%s_7_tafel" % prefix)
	# Ohne Tafel: was dahinter liegt.
	gs.hud.modulate.a = 0.0
	await _shot("%s_8_dahinter" % prefix)
	gs.hud.modulate.a = 1.0


## Gebäude und Straßen der Titelinsel, dazu Werte für Verlauf und Würfel.
func _populate(g, winner: int) -> void:
	var n: int = g.players.size()
	for v in MenuBackdrop.BUILDINGS:
		g.buildings[v] = {"player": (int(MenuBackdrop.BUILDINGS[v][0]) + winner) % n, "city": MenuBackdrop.BUILDINGS[v][1] == 1}
	for e in MenuBackdrop.ROADS:
		g.roads[e] = (int(MenuBackdrop.ROADS[e]) + winner) % n
	g.longest_road_holder = winner
	g.winner = winner
	g.phase = g.Phase.GAME_OVER
	var gs = _main._game
	for k in range(2, 13):
		gs.stats.rolls[k] = 6 - absi(7 - k)
	gs.stats.vp = []
	for r in 12:
		var row: Array = [r * n + 1]
		for i in n:
			row.append(mini(2 + int(r * (0.75 if i == winner else 0.4 + 0.1 * i)), g.total_vp(i)))
		gs.stats.vp.append(row)
