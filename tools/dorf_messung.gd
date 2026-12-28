extends Node
## Messung der Bildzeit im Aufbau (Werkzeug, Kern 6): ein Dorf des Menschen und zwei Computer, vorab im Schnelllauf
## hochgezogen (--vorlauf Minuten Spielzeit), dann mit Fenster in Echtzeit gemessen. Ohne Bildsynchronisation, damit die
## Bildzeit die echte Arbeit zeigt. Abschnitte:
##   stand     – Kamera steht, das Dorf lebt
##   schwenk   – die Kamera fährt mit der Tastatur über das Land (wie Pfeiltasten halten)
##   zoom      – die Kamera fährt heraus und wieder hinein
##   platzieren – ein Bauteil am Zeiger, alle paar Bilder ein Gebäude bzw. Schmuck gesetzt
## Ausgabe je Abschnitt: „MESSUNG name bilder= mittel= p95= p99= max= ruckler=“ (ms; Ruckler = Bilder über 25 ms),
## dazu die teuersten Einzelbilder mit dem Anteil von Spiel, Welt und HUD. Spielstand wird nicht gelesen/geschrieben.
## Start: godot --audio-driver Dummy --screen 1 --path . res://tools/dorf_messung.tscn -- [--vorlauf=8] [--seed=7]
##        [--karte=lichtung] [--sekunden=6] [--mauern] (Palisadenring mit Tor um jedes Dorf)

const DScreen = preload("res://scripts/dorf/d_screen.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const SPIKE_MS := 25.0

var scr
var _seed := 7
var _ahead := 8.0
var _secs := 6.0
var _opts := {"fresh": true, "goal": "frei", "fight": "alle", "wild": "mittel", "test": true}
var _frames: Array = []
var _phase := ""
var _log: Array = []
var _log_frames := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--seed="):
			_seed = int(v)
		elif a.begins_with("--vorlauf="):
			_ahead = maxf(0.0, float(v))
		elif a.begins_with("--sekunden="):
			_secs = maxf(1.0, float(v))
		elif a.begins_with("--karte="):
			_opts["karte"] = v
	DSave.dir = ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scr = DScreen.new()
	scr.settings = {"bot_speed": "normal", "reduce_motion": false}
	add_child(scr)
	scr.start([{"device": InputRouter.KEYBOARD, "people": "waldlaeufer", "bot": false, "name": "Test"},
		{"device": DScreen.BOT_DEVICE, "people": "bergvolk", "bot": true, "level": "brutal"},
		{"device": DScreen.BOT_DEVICE, "people": "handelsliga", "bot": true, "level": "brutal"}], _opts, _seed)
	if "--mauern" in OS.get_cmdline_user_args():
		for p in scr.game.players.size():
			load("res://tools/dorf_gleich.gd")._ring(scr.game, p, scr.game.players[p].start)
	await _frames_wait(3)
	# Vorlauf: Alle drei Dörfer wachsen (der Mensch spielt hier wie ein Computer mit).
	var me_bot = load("res://scripts/dorf/d_bot.gd").new(scr.game, 0, "brutal")
	var ticks := int(_ahead * 60.0 * 10.0)
	var t0 := Time.get_ticks_msec()
	for k in ticks:
		scr.world.remember()
		scr.game.step()
		me_bot.tick()
		for p in scr.bots:
			scr.bots[p].tick()
	scr.world.sync()
	scr.world.update(1.0, 0.1, true)
	print("MESSUNG vorlauf min=%.1f ticks=%d ms=%d gebaeude=%d bewohner=%d schmuck=%d" % [_ahead, ticks,
		Time.get_ticks_msec() - t0, scr.game.buildings.size(), scr.game.islanders.size(), scr.game.decor.size()])
	scr.world.cam_at = scr.game.players[0].start
	scr.world._place_camera(true)
	await _frames_wait(30)
	# --pfade: Kosten des Pfad-Netzes (Speicher voll, dann alle neu).
	if "--pfade" in OS.get_cmdline_user_args():
		var w = scr.world
		for rep in 3:
			var t := Time.get_ticks_usec()
			w._cover_update()
			var t1 := Time.get_ticks_usec()
			w._trail_index()
			var t2 := Time.get_ticks_usec()
			var tn = w._build_trails()
			var t3 := Time.get_ticks_usec()
			w._path_key = ""
			w._sync_paths()
			var t4 := Time.get_ticks_usec()
			print("MESSUNG pfade cover=%.1f index=%.1f trails=%.1f sync_paths=%.1f pfade=%d spuren=%d" % [(t1 - t) / 1000.0,
				(t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0, scr.game.paths.size(), w.trail_lines.size()])
			if tn != null:
				tn.free()
		w._trail_cache = {}
		var tk := Time.get_ticks_usec()
		var tn2 = w._build_trails()
		print("MESSUNG pfade alle_neu=%.1f ms je_pfad=%.2f" % [(Time.get_ticks_usec() - tk) / 1000.0, (Time.get_ticks_usec() - tk) / 1000.0 / maxi(1, w.trail_lines.size())])
		get_tree().quit()
		return
	if "--spur" in OS.get_cmdline_user_args():
		scr.game.players[0].res = [9999, 9999, 9999, 9999, 9999]
		var sp := _spots(8)
		for k in sp.size():
			var at: Vector2 = sp[k]
			if k % 2 == 0:
				scr.game.cmd(0, "build", ["huette", at.x, at.y, k % 8])
			else:
				scr.game.cmd(0, "decor", ["laterne", at.x, at.y, 0])
			scr.world.sync()
		var mine: Array = scr.game.buildings.filter(func(b): return int(b.p) == 0 and str(b.type) == "huette")
		print("MESSUNG abriss ", scr.game.cmd(0, "raze", ["b", int(mine[0].id)]), " ", scr.game.why_not(0, "raze", ["b", int(mine[0].id)]))
		scr.world.sync()
		var diff := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for k in 4000:
			var q: Vector2 = scr.game.players[k % 3].start + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
			var reach: float = [1.2, 1.6, 2.2, 6.0][k % 4]
			if scr.world.target_at(q, reach) != _target_alt(q, reach):
				diff += 1
		print("MESSUNG ziel_abweichungen=%d" % diff)
		var tn = scr.world._trail_node
		var arr: Array = (tn.mesh as ArrayMesh).surface_get_arrays(0) if tn != null else []
		var hidden := 0
		for e in scr.world._veil:
			for k in (e.cov as PackedByteArray).size():
				hidden += int(e.cov[k]) * (k + 1)
		print("MESSUNG spur linien=%d hash_linien=%d ecken=%d hash_ecken=%d hash_farben=%d verdeckt=%d" % [scr.world.trail_lines.size(),
			hash(scr.world.trail_lines), (arr[0] as PackedVector3Array).size() if arr.size() > 0 else 0,
			hash(arr[0]) if arr.size() > 0 else 0, hash(arr[Mesh.ARRAY_COLOR]) if arr.size() > 0 else 0, hidden])
		get_tree().quit()
		return
	if "--teile" in OS.get_cmdline_user_args():
		_parts()
		scr.hud.visible = false
		await _measure("ohne_hud", func(_t): pass)
		scr.hud.visible = true
		scr.world.leben.set_process(false)
		scr.world.leben.visible = false
		await _measure("ohne_leben", func(_t): scr.world.leben.set_process(false))
		scr.world.leben.visible = true
		var keep_ton = scr.ton
		scr.ton.set_process(false)
		await _measure("ohne_ton", func(_t): pass)
		scr.ton.set_process(true)
		scr.set_process(false)
		await _measure("ohne_screen_process", func(_t): pass)
		scr.set_process(true)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await _measure("stand", func(_t): pass)
	await _measure("schwenk", func(t):
		var dir: StringName = [&"right", &"up", &"left", &"down"][int(t / 1.5) % 4]
		InputRouter._held[InputRouter.KEYBOARD] = {"messung": dir})
	InputRouter._held[InputRouter.KEYBOARD] = {}
	await _measure("zoom", func(t):
		var kam = scr.steuerung.kam
		kam.dist = clampf(kam.dist * (1.012 if fmod(t, 3.0) < 1.5 else 1.0 / 1.012), 22.0, 175.0))
	scr.world.cam_at = scr.game.players[0].start
	scr.world._place_camera(true)
	scr.game.players[0].res = [9999, 9999, 9999, 9999, 9999]
	var spots := _spots(40)
	var placed := [0]
	# --platz_ohne=hud,leben,ton: diese Knoten rechnen beim Platzieren nicht (wer kostet das Setzen?).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--platz_ohne="):
			for nm in a.get_slice("=", 1).split(","):
				var nd: Node = {"hud": scr.hud, "leben": scr.world.leben, "ton": scr.ton}[nm]
				nd.process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("platzieren", func(t):
		var k := int(t * 6.0)
		if k < spots.size() and k >= placed[0]:
			placed[0] = k + 1
			var at: Vector2 = spots[k]
			var type := "huette" if k % 3 == 0 else "laterne"
			var u0 := Time.get_ticks_usec()
			if type == "huette":
				scr._cmd("build", [type, at.x, at.y, 0])
			else:
				scr._cmd("decor", [type, at.x, at.y, 0])
			var u1 := Time.get_ticks_usec()
			var parts := []
			var w = scr.world
			for f in [w._sync_buildings, w._sync_posts, w._sync_stock, w._sync_paths.bind(w.TRAIL_BUDGET_USEC), w._sync_decor, w._sync_farm, w._refresh_nodes]:
				var v0 := Time.get_ticks_usec()
				f.call()
				parts.append("%s=%.1f" % [f.get_method(), (Time.get_ticks_usec() - v0) / 1000.0])
			_log.append("%s befehl=%.1f sync=%.1f %s" % [type, (u1 - u0) / 1000.0, (Time.get_ticks_usec() - u1) / 1000.0, " ".join(parts)])
			_log_frames = 4)
	print("MESSUNG gesetzt=%d" % placed[0])
	for l in _log.slice(0, 12):
		print("MESSUNG   setzen ", l)
	if "draw_us" in scr.hud:
		for k in scr.hud.draw_us:
			print("MESSUNG hud %s %.2f ms je bild" % [k, scr.hud.draw_us[k] / 1000.0 / maxf(1.0, scr.hud.draw_n)])
	print("MESSUNG ende")
	get_tree().quit()


## Einzelne Teile eines Bilds je 20-mal gemessen (ms je Aufruf).
func _parts() -> void:
	var w = scr.world
	var g = scr.game
	var parts := {
		"welt.update": func(): w.update(0.5, 1.0 / 60.0, true),
		"spiel.step": func(): w.remember(); g.step(),
		"bots.tick": func(): for p in scr.bots: scr.bots[p].tick(),
		"zeiger._aim": func(): scr._aim(),
		"welt.sync": func(): w.sync(),
		"hud.zeichnen": func(): scr.hud.queue_redraw(),
		"aim.ground_at": func(): w.ground_at(scr.hud.size * 0.5, 0),
		"aim.target_at": func(): w.target_at(g.players[0].start + Vector2(3, 3), 2.2),
		"aim.show_units": func(): w.show_units(scr.hud.units, 0),
		"aim.mark": func(): w.mark("", -1, 0),
		"aim.ghost": func(): w.ghost("", Vector2.ZERO, 0, true, 0, 0),
		"aim.explored": func(): g.explored(0, 3.0, 3.0),
		"aim.selected": func(): scr.hud.selected(),
		"aim.box_tick": func(): scr._box_tick(),
		"kamera.tick": func(): scr._camera_input(1.0 / 60.0),
		"w._sync_buildings": func(): w._sync_buildings(),
		"w._sync_paths": func(): w._sync_paths(),
		"w._sync_decor": func(): w._sync_decor(),
		"w._update_people": func(): w._update_people(0.5, 1.0 / 60.0),
		"w._update_camps": func(): w._update_camps(0.5, 1.0 / 60.0),
		"w._update_picks": func(): w._update_picks(),
		"w._update_fog": func(): w._update_fog(),
		"w._graze": func(): w._graze(),
		"w._fly": func(): w._fly(),
		"w._trail_look": func(): w._trail_look(1.0 / 60.0),
		"w._weather": func(): w._weather(1.0 / 60.0),
		"w._place_camera": func(): w._place_camera(false, 1.0 / 60.0),
		"w._fall_tick": func(): w._fall_tick(1.0 / 60.0),
		"w._poke_tick": func(): w._poke_tick(1.0 / 60.0),
	}
	for name in parts:
		var t := Time.get_ticks_usec()
		for k in 20:
			parts[name].call()
		print("MESSUNG teil %s %.2f ms" % [name, (Time.get_ticks_usec() - t) / 20000.0])
	g.players[0].res = [9999, 9999, 9999, 9999, 9999]
	var sp := _spots(6)
	for k in sp.size():
		var at: Vector2 = sp[k]
		var type := "huette" if k % 2 == 0 else "laterne"
		var t0 := Time.get_ticks_usec()
		if type == "huette":
			g.cmd(0, "build", [type, at.x, at.y, 0])
		else:
			g.cmd(0, "decor", [type, at.x, at.y, 0])
		var t1 := Time.get_ticks_usec()
		w._sync_buildings()
		var t2 := Time.get_ticks_usec()
		w._sync_paths()
		var t3 := Time.get_ticks_usec()
		w._sync_decor()
		var t4 := Time.get_ticks_usec()
		w._sync_posts()
		var t5 := Time.get_ticks_usec()
		w.sync()
		var t6 := Time.get_ticks_usec()
		print("MESSUNG setzen %s befehl=%.1f gebaeude=%.1f wege=%.1f schmuck=%.1f pfosten=%.1f sync_rest=%.1f ms" % [type,
			(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0, (t5 - t4) / 1000.0, (t6 - t5) / 1000.0])
	var tc := Time.get_ticks_usec()
	w._cover_update()
	var td := Time.get_ticks_usec()
	var tn = w._build_trails()
	var te := Time.get_ticks_usec()
	print("MESSUNG wege cover=%.1f trails=%.1f ms" % [(td - tc) / 1000.0, (te - td) / 1000.0])
	var tf := Time.get_ticks_usec()
	w._trail_index()
	var tg := Time.get_ticks_usec()
	var ob: Array = w._trail_obst(Rect2(g.players[0].start, Vector2.ZERO).grow(15.0))
	var th := Time.get_ticks_usec()
	var hh := hash(ob)
	var ti := Time.get_ticks_usec()
	print("MESSUNG wege index=%.2f obst=%.2f (n=%d) hash=%.2f ms, pfade=%d wegzellen=%d schmuck=%d" % [(tg - tf) / 1000.0,
		(th - tg) / 1000.0, ob.size(), (ti - th) / 1000.0, w._trail_n, g.paths.size(), g.decor.size()])
	if tn != null:
		tn.free()
	var tq := {}
	for k in 30:
		var t0 := Time.get_ticks_usec()
		w.remember()
		var t1 := Time.get_ticks_usec()
		for isl in g.islanders:
			g._step_islander(isl)
		var t2 := Time.get_ticks_usec()
		for c in g.camps:
			g._step_camp(c)
		var t3 := Time.get_ticks_usec()
		for pl in g.players.size():
			g._scout(pl)
		var t4 := Time.get_ticks_usec()
		g._regrow()
		var t5 := Time.get_ticks_usec()
		g._towers_shoot()
		var t6 := Time.get_ticks_usec()
		g.step()
		var t7 := Time.get_ticks_usec()
		for pair in [["remember", t1 - t0], ["bewohner", t2 - t1], ["lager", t3 - t2], ["spaehen", t4 - t3], ["nachwachsen", t5 - t4], ["tuerme", t6 - t5], ["step_ganz", t7 - t6]]:
			tq[pair[0]] = tq.get(pair[0], 0) + pair[1]
	for k in tq:
		print("MESSUNG schritt %s %.2f ms" % [k, tq[k] / 30000.0])
	var per := {}
	var cnt := {}
	for k in 30:
		for isl in g.islanders:
			var task := str(isl.task)
			var t0 := Time.get_ticks_usec()
			g._step_islander(isl)
			per[task] = per.get(task, 0) + Time.get_ticks_usec() - t0
			cnt[task] = cnt.get(task, 0) + 1
	for k in per:
		print("MESSUNG bewohner %s n=%d je_schritt=%.2f ms je_bewohner=%.1f us" % [k, cnt[k] / 30, per[k] / 30000.0, float(per[k]) / cnt[k]])
	var at := Vector2(g.players[0].start) + Vector2(5, 5)
	var to := at + Vector2(30, 10)
	var t9 := Time.get_ticks_usec()
	for k in 1000:
		g._outside(to, -1)
	var t10 := Time.get_ticks_usec()
	for k in 1000:
		g._gate_via(0, at, to, g.islanders[0])
	var t11 := Time.get_ticks_usec()
	for k in 1000:
		g._way_aim(at, to)
	var t12 := Time.get_ticks_usec()
	print("MESSUNG bewegen outside=%.1f gate_via=%.1f way_aim=%.1f us" % [(t10 - t9) / 1000.0, (t11 - t10) / 1000.0, (t12 - t11) / 1000.0])
	var L = w.leben
	print("MESSUNG tiere=%d stoerer=%d" % [L.anzahl(), L.stoerer.size()])
	var t1 := Time.get_ticks_usec()
	for k in 20:
		L.schritt(1.0 / 60.0)
	print("MESSUNG teil leben.schritt %.2f ms" % ((Time.get_ticks_usec() - t1) / 20000.0))
	var keep: Array = L.stoerer
	L.stoerer = []
	t1 = Time.get_ticks_usec()
	for k in 20:
		L.schritt(1.0 / 60.0)
	print("MESSUNG teil leben.schritt_ohne_stoerer %.2f ms" % ((Time.get_ticks_usec() - t1) / 20000.0))
	L.stoerer = keep
	var calls := {"boden": 0, "begehbar": 0, "wasser": 0}
	var b0: Callable = L.boden
	var b1: Callable = L.begehbar
	var b2: Callable = L.wasser
	L.boden = func(x, z): calls.boden += 1; return b0.call(x, z)
	L.begehbar = func(x, z): calls.begehbar += 1; return b1.call(x, z)
	L.wasser = func(x, z): calls.wasser += 1; return b2.call(x, z)
	for k in 20:
		L.schritt(1.0 / 60.0)
	print("MESSUNG rueckfragen je bild boden=%d begehbar=%d wasser=%d" % [calls.boden / 20, calls.begehbar / 20, calls.wasser / 20])
	L.boden = b0
	L.begehbar = b1
	L.wasser = b2
	t1 = Time.get_ticks_usec()
	for k in 2000:
		b1.call(10.0 + k * 0.01, 5.0)
	print("MESSUNG teil begehbar_einzeln %.4f ms" % ((Time.get_ticks_usec() - t1) / 2000000.0))


## target_at wie vor der Perf-Arbeit (alle Quellen), zum Vergleich.
func _target_alt(at: Vector2, reach: float) -> Dictionary:
	var w = scr.world
	var game = scr.game
	var best := {}
	var best_d := 1e9
	for b in game.buildings:
		var d := at.distance_to(Vector2(b.x, b.z)) - float(game.btype(b).radius)
		if d < reach * 0.3 and d < best_d:
			best_d = d
			best = {"tk": "b", "t": int(b.id)}
	for nd in game.nodes:
		if int(nd.left) <= 0:
			continue
		var d2 := at.distance_to(Vector2(nd.x, nd.z)) - float(game.cfg.nodes[nd.kind].radius)
		var lid := int(w._sheep_life.get(int(nd.id), -1))
		if lid >= 0 and w.leben != null and w.leben.gibt(lid):
			var o: Vector3 = w.leben.ort(lid)
			d2 = minf(d2, at.distance_to(Vector2(o.x, o.z)) - w.SHEEP_BODY)
		if d2 < reach and d2 < best_d:
			best_d = d2
			best = {"tk": "n", "t": int(nd.id)}
	return best


func _frames_wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _spots(n: int) -> Array:
	var out: Array = []
	var s: Vector2 = scr.game.players[0].start
	for ring in range(6, 40):
		for k in 20:
			var at := s + Vector2.from_angle(TAU * k / 20.0 + ring) * (ring * 1.7)
			if out.size() < n and scr.game.why_not_place(0, "huette", at.x, at.y, false) == "":
				var near := false
				for o in out:
					near = near or (o as Vector2).distance_to(at) < 6.0
				if not near:
					out.append(at)
	return out


## Misst einen Abschnitt _secs Sekunden lang; act(t) läuft vor jedem Bild.
func _measure(name: String, act: Callable) -> void:
	print("MESSUNG START ", name)  # ab hier zählt tools/prof_server.gd
	var times: Array = []
	var worst: Array = []
	var t := 0.0
	var vp := get_viewport().get_viewport_rid()
	var last := Time.get_ticks_usec()
	while t < _secs:
		act.call(t)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		t += ms / 1000.0
		times.append(ms)
		if _log_frames > 0:
			_log_frames -= 1
			_log[_log.size() - 1] += " | %.1f" % ms
		worst.append([ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)])
	times.sort()
	var sum := 0.0
	var spikes := 0
	for v in times:
		sum += float(v)
		if float(v) > SPIKE_MS:
			spikes += 1
	var n := times.size()
	print("MESSUNG %s bilder=%d mittel=%.1f p95=%.1f p99=%.1f max=%.1f ruckler=%d fps=%.0f" % [name, n, sum / n,
		times[int(n * 0.95)], times[mini(n - 1, int(n * 0.99))], times[n - 1], spikes, 1000.0 * n / sum])
	worst.sort_custom(func(a, b): return a[0] > b[0])
	for k in mini(3, worst.size()):
		print("MESSUNG   %s teuer %.1f ms: skript %.1f, zeichnen cpu %.1f gpu %.1f" % [name, worst[k][0], worst[k][1], worst[k][2], worst[k][3]])
