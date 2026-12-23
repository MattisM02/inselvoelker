extends Node
## Misst einzelne Oberflächen-Vorgänge, die bei Eingaben passieren (nicht headless): Aufruf und das Bild danach
## (Layout, Text, Zeichnen). Testpartie auf dem größten Brett, der Mensch steht in seinem Zug vor der Aktionsleiste.
## Aufruf: godot --path . --audio-driver Dummy --screen 1 --resolution 1280x720 res://tools/ui_bench.tscn [-- --reps=12]
## Ausgabe je Fall: BENCH <Fall>: Aufruf Median/max ms, Bild danach Median/max ms.

const Bot = preload("res://scripts/ai/bot.gd")

var _main: Node
var _gs: Node
var _reps := 12


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reps="):
			_reps = int(a.get_slice("=", 1))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 11
	_main.settings_path = ""
	var want := DisplayServer.window_get_size()
	add_child(_main)
	DisplayServer.window_set_size(want)
	await _frames(30)
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast", "board": "riesig"})
	await _frames(30)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_gs = _main.get("_game")
	_gs.bot_delay = 0.05
	# Bis zum eigenen Zug mit Aktionsleiste spielen, mit ein paar Runden, damit Tafeln und Leiste gefüllt sind.
	var me := Bot.new(3)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
		var g = _gs.game
		if _gs.mode == "widget" and g.turn_number >= 6 and is_instance_valid(_gs.get("_main_bar")) and _gs.get("_widget") == _gs.get("_main_bar"):
			break
		match _gs.mode:
			"intro":
				InputRouter.pressed.emit(_gs.intro_device(), &"accept")
				InputRouter.released.emit(_gs.intro_device(), &"accept")
			"board", "rolling", "cover", "summary", "start_wait", "bot_show", "yielding":
				_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				_gs._advance()
	_gs.bot_delay = 1000.0
	await _frames(60)
	print("Bildgröße ", get_window().size, ", Zug ", _gs.game.turn_number, ", Modus ", _gs.mode)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			await _frames(30)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
	await _bench("leer (nur ein Bild)", func(): pass)
	await _bench("Aktionsleiste (_advance im Zug)", func(): _gs._advance())
	if "--detail" in OS.get_cmdline_user_args():
		var bar0 = _gs._main_bar
		var ids0 := []
		for c in bar0._row.get_children():
			ids0.append(c.get_instance_id())
		_gs._advance()
		var ids1 := []
		for c in _gs._main_bar._row.get_children():
			ids1.append(c.get_instance_id())
		print("Leiste gleich: ", _gs._main_bar == bar0, ", Knöpfe gleich: ", ids0 == ids1, " ", ids0.size(), "/", ids1.size())
		if ids0 != ids1 and ids1.size() > 0:
			print("  Eintrag: ", _gs._main_bar._row.get_child(0).get_meta("item"))
		var TA = _gs.TurnActions
		await _bench("  TurnActions.items", func(): TA.items(_gs.game, _gs.game.active))
		await _bench("  _clear_interaction", func(): _gs._clear_interaction(), func(): _gs._advance())
		await _bench("  _main_menu", func(): _gs._main_menu())
		await _bench("  Leiste setup (gleiche Einträge)", func(): _gs._main_bar.setup("", TA.items(_gs.game, _gs.game.active), false))
		await _bench("  view.set_targets leer", func(): _gs.view.set_targets("", [], Color.WHITE))
		await _bench("  _refresh", func(): _gs._refresh())
		await _bench("  view.sync", func(): _gs.view.sync(_gs.game))
	await _bench("Leiste zurück nach Brett-Auswahl", func(): _gs._advance(), Callable(), func(): _gs._clear_interaction())
	var since: Dictionary = _gs.since_board(_gs.game.active)
	print("Tafel seit deinem Zug: ", "leer" if since.is_empty() else "%d Mitspieler" % since.get("others", []).size())
	if not since.is_empty():
		await _bench("Tafel „Seit deinem Zug“", func(): _gs.fx.bot_stage.show_summary(since, "keyboard"), func(): _gs.fx.bot_stage.hide_summary())
	await _bench("Brett: Figuren neu zusammenfassen", func(): _gs.view._rebatch_pieces())
	await _bench("Brett: Sturm versetzen (Ansicht)", func():
		var g = _gs.game
		var was: int = g.storm_hex
		var to: int = (was + 5) % g.board.hexes.size()
		g.storm_hex = to
		_gs.view.sync(g)
		g.storm_hex = was, func(): _gs.view.sync(_gs.game))
	await _bench("Aktionsleiste: Auswahl rechts", func(): _gs._widget.handle(&"right"))
	var hud = _gs.hud
	await _bench("Spielertafel eine neu", func():
		hud._tile_sigs[1] = null
		hud.update_players(_gs.game))
	await _bench("Spielertafeln alle neu", func():
		for i in hud._tile_sigs.size():
			hud._tile_sigs[i] = null
		hud.update_players(_gs.game))
	await _bench("Zugwechsel-Anzeige (zwei Tafeln wechseln)", func():
		hud._active = -1
		var g = _gs.game
		var a: int = g.active
		g.active = (a + 1) % g.players.size()
		hud.update_players(g)
		g.active = a
		hud.update_players(g))
	await _bench("Spielertafeln Zugwechsel (zwei neu)", func():
		hud._tile_sigs[0] = null
		hud._tile_sigs[1] = null
		hud.update_players(_gs.game))
	await _bench("Hinweiszeile", func(): _gs._hint(_gs.HINT_BAR if Engine.get_process_frames() % 2 == 0 else _gs.HINT_BAR_UNDO))
	var victims: Array = []
	for p in _gs.game.players:
		if p.index != _gs.game.active:
			victims.append(p.index)
	await _bench("Klau-Fächer öffnen", func(): _gs._steal_fan(_gs.game.active, victims), func(): _gs._advance())
	Audio.quit_game(0)


func _bench(label: String, op: Callable, after := Callable(), before := Callable()) -> void:
	var calls: Array[float] = []
	var frames: Array[float] = []
	for i in _reps:
		if before.is_valid():
			before.call()
			await _frames(3)
		await get_tree().process_frame
		await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		op.call()
		var t1 := Time.get_ticks_usec()
		await get_tree().process_frame
		var t2 := Time.get_ticks_usec()
		calls.append((t1 - t0) / 1000.0)
		frames.append((t2 - t0) / 1000.0)
		if after.is_valid():
			after.call()
			await _frames(3)
	calls.sort()
	frames.sort()
	print("BENCH %-36s Aufruf Median %5.2f max %5.2f ms | mit Bild Median %5.2f max %5.2f ms" % [label + ":", calls[_reps / 2], calls[-1], frames[_reps / 2], frames[-1]])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(a: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, a)
	InputRouter.released.emit(InputRouter.KEYBOARD, a)
