extends Node
## Bildraten-Messung (nicht headless): Hauptmenü mit Brett im Hintergrund, dann eine Testpartie auf dem
## größten Brett mit 3 Computern, gespielt von einem Bot. VSync aus, Bildrate unbegrenzt.
## Aufruf: godot --path . --audio-driver Dummy res://tools/perf_probe.tscn -- [--board=riesig] [--turns=12]
##   [--vsync] (Bildrate wie im Spiel statt unbegrenzt) [--spikes] (jedes Bild über 25 ms mit Spielzustand)
##   [--shot=pfad.png] (Bild des ruhigen Bretts) [--quality=low|medium|high] (Grafikstufe)
##   [--ui-cost] (Draw Calls der 2D-Oberfläche je Teilbaum)
##   [--archipel] (statt der klassischen Partie: vier Computer im Archipel, --sekunden=40)
##   [--census] (Geometrie und Oberfläche zählen, Draw Calls ohne Schatten/2D vergleichen) [--no-ui]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")

var _main: Node
var _board := "riesig"
var _turns := 12
var _gs: Node
var _last_event := ""
## Was seit dem letzten Bild passiert ist (nur für --spikes): Ereignisse des Spiels.
var _marks: Array = []
## Rechenzeit des Mess-Bots (er spielt den Menschen) im laufenden Bild: gehört nicht zum Spiel, wird abgezogen.
var _probe_usec := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--board="):
			_board = a.get_slice("=", 1)
		elif a.begins_with("--turns="):
			_turns = int(a.get_slice("=", 1))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 11
	_main.settings_path = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			preload("res://scripts/core/settings.gd").set_quality(_main.settings, a.get_slice("=", 1))
	var want := DisplayServer.window_get_size()  # --resolution; die Fenstereinstellung der Optionen überschreibt sie
	add_child(_main)
	DisplayServer.window_set_size(want)
	await _frames(60)
	_uncap()
	print("Bildgröße ", get_window().size)
	await _measure("Menü", 3.0, Callable())
	if "--archipel" in OS.get_cmdline_user_args():
		await _archipel()
		Audio.quit_game(0)
		return
	_main.start_test_game(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "speed": "fast", "board": _board})
	await _frames(60)
	_uncap()
	var gs = _main.get("_game")
	_gs = gs
	gs.game.event.connect(func(kind: String, _d: Dictionary):
		_last_event = kind
		_marks.append(kind))
	gs.bot_delay = 0.05
	var me := Bot.new(3)
	if "--no-ui" in OS.get_cmdline_user_args():
		for c in gs.find_children("*", "CanvasLayer", true, false):
			c.visible = false
	var drive := func():
		var g = gs.game
		if "--log" in OS.get_cmdline_user_args() and Engine.get_process_frames() % 600 == 0:  # Ausgabe kostet selbst Zeit
			print("  Modus %s, Phase %d, Zug %d, aktiv %d" % [gs.mode, g.phase, g.turn_number, g.active])
		match gs.mode:
			"intro":
				InputRouter.pressed.emit(gs.intro_device(), &"accept")
				InputRouter.released.emit(gs.intro_device(), &"accept")
			"board", "rolling", "cover", "summary", "start_wait", "bot_show":
				_press(&"accept")
			"yielding":
				# Sturm-Hinweis und die offene Ertragstafel (wartet auf den Menschen, sonst hängt die
				# Messung in Zug 2) bestätigen; die Ertragsanimation selbst läuft zum Messen ganz durch.
				if g.phase in [Game.Phase.DISCARD, Game.Phase.MOVE_STORM] or gs.fx.yield_seq.table_open():
					_press(&"accept")
			"offer":
				_press(&"back")
			"widget":
				me.step(g)
				gs._advance()
	await _measure("Partie (%s, bis Zug %d)" % [_board, _turns], 90.0, drive, func(): return gs.game.turn_number >= _turns)
	gs.bot_delay = 1000.0
	await _frames(30)
	await _measure("Brett ruhig (%s)" % _board, 4.0, Callable())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
	if "--ui-cost" in OS.get_cmdline_user_args():
		await _ui_cost(gs)
	if "--census" in OS.get_cmdline_user_args():
		_census(gs)
		for l in gs.find_children("*", "DirectionalLight3D", true, false):
			print("LICHT ", l.name, " Schatten ", l.shadow_enabled, " Modus ", l.directional_shadow_mode, " Max ", l.directional_shadow_max_distance)
		var n := 0
		for gi in gs.find_children("*", "GeometryInstance3D", true, false):
			if (gi is Label3D or gi is Sprite3D or gi is CPUParticles3D) and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n += 1
		print("Schatten aus für %d Schilder/Sprites" % n)
		await _measure("Ohne Schilder-Schatten", 3.0, Callable())
		for l in gs.find_children("*", "DirectionalLight3D", true, false):
			l.shadow_enabled = false
		await _measure("Ohne Schatten", 3.0, Callable())
		_ui_census(gs)
		for c in gs.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		await _measure("Ohne Schatten und ohne 2D-Oberfläche", 3.0, Callable())
		for gi in gs.find_children("*", "Label3D", true, false):
			gi.visible = false
		await _measure("dazu ohne Label3D", 3.0, Callable())
		for gi in gs.find_children("*", "MultiMeshInstance3D", true, false):
			gi.visible = false
		await _measure("dazu ohne MultiMesh", 3.0, Callable())
	Audio.quit_game(0)


## Archipel: vier Computer spielen, danach ruht das Brett.
func _archipel() -> void:
	var secs := 40.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sekunden="):
			secs = float(a.get_slice("=", 1))
	var seats: Array = []
	for people in ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]:
		seats.append({"device": -10, "people": people, "bot": true, "name": ""})
	_main._start_game(seats, {"mode": "archipel", "speed": "fast"})
	await _frames(60)
	_uncap()
	_gs = _main.get("_game")
	await _measure("Archipel Partie", secs, Callable())
	print("Archipel Runde/Zug ", _gs.game.get("round_no"), " aktiv ", _gs.game.current)
	_gs.bot_delay = 1000.0
	await _frames(120)
	await _measure("Archipel ruhig", 4.0, Callable())
	if "--census" in OS.get_cmdline_user_args():
		_census(_gs)
	if "--ui-cost" in OS.get_cmdline_user_args():
		await _ui_cost(_gs)


func _uncap() -> void:
	if "--vsync" in OS.get_cmdline_user_args():
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _measure(label: String, secs: float, each: Callable, stop := Callable()) -> void:
	print("MESSUNG START ", label)
	var times: Array[float] = []
	## Bildzeit ohne die Rechenzeit des Mess-Bots (die Eingabe eines Menschen kostet nichts).
	var game_times: Array[float] = []
	var draws := 0.0
	var procs := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var rs_pre := [0]
	var rs_post := [0]
	var on_pre := func(): rs_pre[0] = Time.get_ticks_usec()
	var on_post := func(): rs_post[0] = Time.get_ticks_usec()
	RenderingServer.frame_pre_draw.connect(on_pre)
	RenderingServer.frame_post_draw.connect(on_post)
	while (Time.get_ticks_usec() - t0) / 1e6 < secs:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		game_times.append(times[-1] - _probe_usec / 1000.0)
		var probe_ms := _probe_usec / 1000.0
		_probe_usec = 0
		if game_times[-1] > 20.0 and times.size() > 2 and _gs != null and "--spikes" in OS.get_cmdline_user_args():
			# Aufteilung: Skripte/Layout bis zum Zeichnen, Zeichnen (CPU), Rest (Warten, nächster Bildanfang).
			print("    Skript %.1f ms (davon Mess-Bot %.1f), Zeichnen %.1f ms, Rest %.1f ms, zuletzt: %s" % [(rs_pre[0] - last) / 1000.0, probe_ms, (rs_post[0] - rs_pre[0]) / 1000.0, (now - rs_post[0]) / 1000.0, str(_marks)])
			print("  RUCKLER %.1f ms (%s): Modus %s, Phase %s, letztes Ereignis %s" % [times[-1], _pipelines(), _gs.mode, _gs.game.get("phase"), _last_event])
		_marks.clear()
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		procs += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		if each.is_valid():
			each.call()
		if stop.is_valid() and stop.call():
			break
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
	var n := times.size()
	var total := 0.0
	for t in times:
		total += t
	var sorted := times.duplicate()
	sorted.sort()
	var late := 0
	for t in times:
		if t > 25.0:
			late += 1
	print("PERF %s: %d Bilder über 25 ms;" % [label, late])
	var gs_sorted := game_times.duplicate()
	gs_sorted.sort()
	var over := [0, 0]
	for t in game_times:
		over[0] += 1 if t > 20.0 else 0
		over[1] += 1 if t > 33.0 else 0
	print("SPIEL %s (ohne Mess-Bot): über 20 ms %d, über 33 ms %d, 99 %% %.2f ms, 99,9 %% %.2f ms, max %.1f ms" % [label, over[0], over[1],
		gs_sorted[int(n * 0.99)], gs_sorted[int(n * 0.999)], gs_sorted[n - 1]])
	print("PERF %s: %d Bilder, Ø %.1f FPS, Median %.2f ms, 95 %% %.2f ms, 99 %% %.2f ms, max %.1f ms, Ø Draw Calls %d, Knoten %d" % [
		label, n, n / (total / 1000.0), sorted[n / 2], sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[n - 1],
		int(draws / n), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])


## Bisher kompilierte Pipelines je Auslöser (steigt ein Wert bei einem Ruckler, fehlt etwas im Vorwärmen).
func _pipelines() -> String:
	return "Pipelines Canvas %d, Mesh %d, Surface %d, Draw %d, Spezial %d" % [
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(a: StringName) -> void:
	InputRouter.pressed.emit(InputRouter.KEYBOARD, a)
	InputRouter.released.emit(InputRouter.KEYBOARD, a)


## Welche Meshes wie oft gezeichnet werden (Name des Elternknotens + Mesh), für die Suche nach Bremsen.
func _census(root: Node) -> void:
	var by := {}
	var total := 0
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var key: String = mi.get_class()
		if mi is MeshInstance3D and mi.mesh != null:
			key += " " + (mi.mesh.resource_name if mi.mesh.resource_name != "" else mi.mesh.get_class()) .left(40)
			total += mi.mesh.get_surface_count()
		elif mi is MultiMeshInstance3D:
			key += " multimesh x%d" % mi.multimesh.visible_instance_count
		by[key] = int(by.get(key, 0)) + 1
	var keys := by.keys()
	keys.sort_custom(func(a, b): return by[a] > by[b])
	print("CENSUS %d Geometrie-Knoten, %d Flächen-Surfaces" % [root.find_children("*", "GeometryInstance3D", true, false).size(), total])
	for k in keys.slice(0, 25):
		print("  %5d  %s" % [by[k], k])


## Sichtbare 2D-Elemente je Hauptbereich der Oberfläche (erste Ebene unter jeder CanvasLayer).
func _ui_census(root: Node) -> void:
	for c in root.find_children("*", "CanvasLayer", true, false):
		if not c.visible:
			continue
		for top in c.get_children():
			if not (top is CanvasItem) or not top.visible:
				continue
			var n := 0
			var panels := 0
			var labels := 0
			var tex := 0
			var custom := 0
			for ci in [top] + top.find_children("*", "CanvasItem", true, false):
				if not ci.is_visible_in_tree():
					continue
				n += 1
				if ci is PanelContainer or ci is Panel:
					panels += 1
				elif ci is Label or ci is RichTextLabel:
					labels += 1
				elif ci is TextureRect:
					tex += 1
				if ci.get_script() != null and ci.has_method("_draw"):
					custom += 1
			if n > 5:
				print("UI %s/%s (%s): %d sichtbar, Tafeln %d, Texte %d, Bilder %d, eigenes _draw %d" % [c.name, top.name, top.get_script().resource_path.get_file() if top.get_script() else top.get_class(), n, panels, labels, tex, custom])


## Draw Calls der 2D-Oberfläche im letzten Bild.
func _canvas_draws() -> int:
	return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


## Blendet Teilbäume der Oberfläche einzeln aus und zeigt, wie viele Draw Calls dabei wegfallen (bis Ebene 5, ab 8).
func _ui_cost(root: Node) -> void:
	await _frames(3)
	print("UI-KOSTEN gesamt: %d Draw Calls" % _canvas_draws())
	for c in root.find_children("*", "CanvasLayer", true, false):
		if c.visible:
			for top in c.get_children():
				await _ui_cost_of(top, 0)


func _ui_cost_of(n: Node, depth: int) -> void:
	if not (n is CanvasItem) or not n.is_visible_in_tree():
		return
	var before := _canvas_draws()
	var mod: Color = n.modulate
	n.modulate = Color(mod, 0.0)  # unsichtbar, ohne das Layout zu verschieben
	await _frames(3)
	var cost := before - _canvas_draws()
	n.modulate = mod
	await _frames(3)
	if cost < 8:
		return
	print("  %s%d  %s (%s)" % ["    ".repeat(depth), cost, n.name, n.get_script().resource_path.get_file() if n.get_script() else n.get_class()])
	if depth < 5:
		for ch in n.get_children():
			await _ui_cost_of(ch, depth + 1)
