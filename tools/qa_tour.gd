extends Node
## QA-Rundgang: spielt mit der echten Hauptszene komplette Testpartien (1 Mensch, den ein Bot über
## echte Tastendrücke bzw. die Spiellogik steuert, plus Computergegner) und macht Screenshots von
## Menü, Optionen, Testpartie-Seite, jeder Phase und den Effekten. Misst dabei die Frame-Zeiten.
## Aufruf (mit Fenster): godot --path . --resolution 1920x1080 res://tools/qa_tour.tscn --
##   --out=<ordner> [--board=standard|gross|riesig] [--kind=keyboard|joycon_r|xbox|playstation] [--opponents=2|3]
##   [--seed=<n>] [--speed=<time_scale>]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const KB := -1
const Settings = preload("res://scripts/core/settings.gd")

var _out := ""
var _board := 0  # Index in Settings.BOARD_SIZES (--board=<Preset> wie im Spiel selbst)
var _kind := "keyboard"
var _opponents := 2
var _seed := 4242
var _speed := 2.0
## Nur messen, keine Bilder (Bilder kosten selbst Frame-Zeit).
var _no_shots := false
var _size := Vector2i.ZERO
var _main: Node
var _dev := KB
var _tag := ""
var _shots := {}
var _shooting := false
var _last_us := 0
var _worst: Array = []  # [ms, context]
var _pending: Array = []  # [due_ms, name]


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if OS.has_environment("QA_PIPES"):
		get_tree().node_added.connect(_on_node_added)
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--board="):
			# Derselbe Schalter gilt auch für Game.load_config (Menü-Hintergrund): deshalb der Preset-Name.
			_board = maxi(0, Settings.board_index(v))
		elif a.begins_with("--kind="):
			_kind = v
		elif a.begins_with("--opponents="):
			_opponents = int(v)
		elif a.begins_with("--seed="):
			_seed = int(v)
		elif a.begins_with("--speed="):
			_speed = float(v)
		elif a == "--no-shots":
			_no_shots = true
		elif a == "--tempo=normal":
			_tempo_normal = true
		elif a.begins_with("--size="):
			_size = Vector2i(int(v.get_slice("x", 0)), int(v.get_slice("x", 1)))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("qa_tour: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _size != Vector2i.ZERO:
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = _size
		await frames(5)
	var sz := get_window().size
	_tag = "%dx%d_b%d_%s" % [sz.x, sz.y, _board, _kind]
	if _kind != "keyboard":
		_dev = 0
		InputRouter._kinds[0] = _kind
	_run.call_deferred()


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var pipes := _pipelines()
	if _last_us > 0 and not _shooting:
		var ms := (now - _last_us) / 1000.0
		if ms > 34.0:
			_worst.append([ms, _context() + " rcpu=%.0f gpu=%.0f pipe=%s" % [RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), _pipe_delta(pipes)]])
	if OS.has_environment("QA_PIPES") and _last_pipes.size() == pipes.size() and pipes != _last_pipes:
		print("QA_PIPES %s %s ev=%s new=%s" % [_pipe_delta(pipes), _context(), ",".join(_ev_log), ",".join(_added.slice(-6))])
	_added.clear()
	_last_pipes = pipes
	_last_us = now
	var t := Time.get_ticks_msec()
	for i in range(_pending.size() - 1, -1, -1):
		if t >= int(_pending[i][0]):
			var name: String = _pending[i][1]
			_pending.remove_at(i)
			_shot(name)


var _last_pipes: Array = []
var _added: Array = []


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_added.append("%s:%s<%s" % [n.get_class(), n.name, n.get_parent().name if n.get_parent() else ""])


## Zähler der Pipeline-Kompilierungen (Canvas, Mesh, Surface, Draw, Specialization), aufsummiert.
func _pipelines() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
		Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m): return int(Performance.get_monitor(m)))


func _pipe_delta(now: Array) -> String:
	if _last_pipes.size() != now.size():
		return "-"
	var parts := []
	for i in now.size():
		parts.append(str(now[i] - _last_pipes[i]))
	return "/".join(parts)


func _context() -> String:
	var gs = _main.get("_game") if _main else null
	if gs == null or gs.game == null:
		return "screen=%s" % (_main.screen() if _main else "")
	return "mode=%s phase=%s turn=%d fx=%d draws=%d" % [gs.mode, Game.Phase.keys()[gs.game.phase], gs.game.turn_number,
		gs.fx.active_count() if gs.get("fx") != null else -1,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func press(cmd: StringName) -> void:
	InputRouter.pressed.emit(_dev, cmd)
	InputRouter.released.emit(_dev, cmd)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait_screen(name: String) -> bool:
	for i in 600:
		if _main.screen() == name:
			return true
		await get_tree().process_frame
	return false


## Screenshot (je Name höchstens limit Stück pro Lauf).
func _shot(name: String, limit := 1) -> void:
	var n := int(_shots.get(name, 0))
	if n >= limit or _no_shots:
		return
	_shots[name] = n + 1
	_shooting = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join("%s_%02d_%s%s.png" % [_tag, _shots.size(), name, "" if n == 0 else "_%d" % n])
	img.save_png(path)
	_last_us = 0
	_shooting = false


func _later(ms: int, name: String) -> void:
	_pending.append([Time.get_ticks_msec() + int(ms / _speed), name])


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = _seed
	_main.settings_path = ""
	add_child(_main)
	if not await wait_screen("menu"):
		_finish("FEHLER: Hauptmenü nicht erreicht")
		return
	await frames(20)
	await _shot("menue")
	# Testpartie-Seite: vom ersten Eintrag so oft hinunter, bis „Testpartie“ gewählt ist (robust gegen neue Einträge).
	var MainMenu = load("res://scripts/ui/main_menu.gd")
	for it in MainMenu.items():  # sichtbare Einträge (ohne Spielstände kein Fortsetzen/Laden)
		if it.id == "test":
			break
		press(&"down")
	press(&"accept")
	await frames(10)
	# Fokus steht auf „Testpartie starten“: hoch zur Brettgröße, ggf. Gegnerzahl, Tempo schnell.
	press(&"up")
	for i in _board:
		press(&"right")
	press(&"up")
	if not _tempo_normal:
		press(&"right")  # Tempo: Schnell
	# Tempo → Volk → Name → Gegner (Zeilen der Partie mit Computern, siehe TestSetup.rows).
	for i in 3:
		press(&"up")
	for i in _opponents - 2:
		press(&"right")
	await frames(10)
	await _shot("testpartie_seite")
	for i in 5:
		press(&"down")
	press(&"accept")
	if not await wait_screen("game"):
		_finish("FEHLER: Testpartie startet nicht")
		return
	var gs = _main.get("_game")
	Engine.time_scale = _speed
	var me := Bot.new(99)
	gs.game.event.connect(_on_ev)
	var frame := 0
	var paused_once := false
	while gs.game.phase != Game.Phase.GAME_OVER and frame < 80000:
		frame += 1
		await get_tree().process_frame
		var g = gs.game
		var key := "%s_%s" % [gs.mode, Game.Phase.keys()[g.phase].to_lower()]
		if gs.mode != "" and not _shooting:
			await _shot(key)
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"cover":
				press(&"accept")
			"board":
				if gs._board_sel >= 0:
					press(&"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling", "start_wait", "summary":
				press(&"accept")
			"yielding":
				# Ertrags-/Sturm-Tafel wartet auf die Bestätigung des Würfelnden.
				if gs.fx.yield_seq.table_open() and not gs.is_ai(gs.mode_player):
					await frames(int(30 * _speed))
					press(&"accept")
			"offer":
				press(&"back")
			"widget":
				if g.phase == Game.Phase.MAIN and g.active == 0 and not paused_once and g.turn_number > 6:
					paused_once = true
					press(&"start")
					await frames(10)
					await _shot("pause")
					press(&"start")
					await frames(5)
					press(&"x")
					await frames(10)
					await _shot("testhilfen")
					press(&"back")
					await frames(5)
					continue
				if g.phase == Game.Phase.MAIN and g.active == 0 and g.turn_number % 9 == 0:
					await _shot("hand_mitte_partie", 3)
				me.step(g)
				gs._advance()
	await frames(int(40 * _speed))
	await _shot("spielende")
	Engine.time_scale = 1.0
	var msg := "OK: Sieger %s nach %d Zügen, %d Frames" % [gs.game.players[gs.game.winner].display_name() if gs.game.winner >= 0 else "-", gs.game.turn_number, frame]
	if gs.game.phase != Game.Phase.GAME_OVER:
		msg = "FEHLER: Partie nicht beendet (%d Frames)" % frame
	_finish(msg)


func _finish(msg: String) -> void:
	_worst.sort_custom(func(a, b): return a[0] > b[0])
	print("QA_TOUR %s %s" % [_tag, msg])
	print("QA_TOUR %s Bilder: %d" % [_tag, _shots.size()])
	for i in mini(8, _worst.size()):
		print("QA_TOUR %s langsam %.0f ms (%s)" % [_tag, _worst[i][0], _worst[i][1]])
	get_tree().quit(0 if msg.begins_with("OK") else 1)


var _ev_log: Array = []
var _yield_shot := {}
var _tempo_normal := false


## Bildfolge der Ertrags-Sequenz (einmal mit Ertrag, einmal ohne), nur bei vollem Tempo (Mensch würfelt).
func _yield_shots(gains: Array) -> void:
	var gs = _main.get("_game") if _main else null
	if gs == null or gs.fx == null or not gs.fx.yield_seq.busy or gs.fx.yield_seq.scale < 1.0:
		return
	var any := false
	for g in gains:
		for n in g:
			any = any or int(n) > 0
	var kind := "mit" if any else "ohne"
	if _yield_shot.has(kind):
		return
	_yield_shot[kind] = true
	var seq = gs.fx.yield_seq
	var dd: Dictionary = seq.durations()
	var t1: float = dd.sum + dd.to_pin
	var t_table: float = t1 + dd.per_hex * seq._order.size() + dd.settle
	if any:
		_later(int(dd.sum * 600), "ertrag_1_summe")
		_later(int((t1 + dd.per_hex * 0.3) * 1000), "ertrag_2_felder")
		_later(int((t1 + dd.per_hex * 0.6) * 1000), "ertrag_3_flug")
		_later(int((t_table + 0.5) * 1000), "ertrag_4_tafel")
	else:
		_later(int((t_table + 0.5) * 1000), "ertrag_5_kein_ertrag")


func _on_ev(kind: String, d: Dictionary) -> void:
	_ev_log.append(kind)
	if _ev_log.size() > 3:
		_ev_log.pop_front()
	match kind:
		"rolled":
			_later(120, "wurf")
			_later(450, "ertrag" if int(d.sum) != 7 else "sturm")
			var gs7 = _main.get("_game") if _main else null
			if int(d.sum) == 7 and gs7 != null and gs7.fx != null and gs7.fx.yield_seq.scale > 0.0:
				var d7: Dictionary = gs7.fx.yield_seq.durations()
				_later(int((d7.sum + d7.to_pin + 0.8) * 1000), "sturm_tafel")
		"produced":
			_yield_shots(d.gains)
		"start_rolled":
			_later(500, "startwurf_1_summe")
			if int(d.round) > 1:
				_later(500, "startwurf_3_nachwurf")
		"start_tie":
			_later(300, "startwurf_2_gleichstand")
		"start_order":
			_later(600, "startwurf_4_reihenfolge")
			var gs = _main.get("_game") if _main else null
			var secs := 3.0
			if gs != null:
				secs = float(gs._dice_cfg().get("start_roll", {}).get("order", 3.0)) * gs._start_scale()
			_later(int(secs * 1000) + 700, "startwurf_5_aufstellung")
		"built":
			_later(120, "bauen_" + str(d.kind))
		"trade_done", "bank_trade":
			_later(200, "handel")
		"longest_road", "largest_army":
			_later(250, "banner")
		"stolen":
			_later(200, "diebstahl")
		"win":
			_later(400, "sieg")
