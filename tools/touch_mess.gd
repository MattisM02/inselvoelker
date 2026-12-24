extends Node
## Touch-Befund (web_touch, nur Messung): geht die Bildschirme durch und tastet je Fenstergröße die anklickbaren
## Flächen über den echten Zeigerweg ab (InputRouter.pointer_moved -> claim_pointer, so wie ein Mausklick oder ein
## per Touch emulierter Klick sie trifft). Je Ziel: Befehl, Größe in Geräte-px, Name. Dazu die kleinste Schrift,
## abgeschnittene Texte (TextFit) und echte Touch-Ereignisse (InputEventScreenTouch/Drag über Input.parse_input_event).
##   godot --path . --audio-driver Dummy --screen 1 res://tools/touch_mess.tscn -- --out=<ordner>
##     [--bilder=<ordner>] [--step=4] [--sizes=1280x720,844x390] [--only=lobby,handel] [--touch]
## --touch: wie mit Finger (T3): UI-Größe für Finger (TouchScale) und Fingerkuppe (InputRouter._probe mit Ringen);
## die Größe ist dann die wirksame Trefferfläche (sichtbar plus Kuppe, aus dem Raster nachgerechnet).
## Ein Ziel = alle Probepunkte mit demselben Klick-Befehl und demselben Auswahlzustand der UI (Index, Auswahl,
## Hover-Ziel). Größe = Rahmen dieser Punkte (Genauigkeit ± step Canvas-px).

const Game = preload("res://scripts/core/game.gd")
const GameScreen = preload("res://scripts/game/game_screen.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Res = preload("res://scripts/core/res.gd")
const ShotSize = preload("res://tools/shot_size.gd")
const TextFit = preload("res://tools/text_fit.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const KB := -1
const MIN_PX := 44.0
const TouchScale = preload("res://scripts/ui/touch_scale.gd")

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(932, 430), Vector2i(390, 844),
	Vector2i(1180, 820), Vector2i(820, 1180)]
const SHOTS: Array = ["hauptmenue", "lobby", "klassisch", "archipel", "handel"]
## Skript-Variablen, deren Wert anzeigt, welches Element gerade markiert ist (Teil der Ziel-Kennung).
const STATE_KEYS: Array = ["index", "sel", "hover", "slot_i", "focus", "cursor", "pick", "page", "shop", "site"]

var _out := ""
var _img := ""
var _step := 4.0
var _sizes: Array[Vector2i] = SIZES
var _only: Array = []
var _rep := PackedStringArray()
var _csv := PackedStringArray(["bildschirm;fenster;name;befehl;breite_px;hoehe_px"])
var _main: Node
var _gs
var _holder_log := false
var _touch := false
## Letzte Abtastung: Rasterzelle -> Kennung des Ziels unter der Fingermitte (für die Fingerkuppe).
var _cells := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--out="):
			_out = v
		elif a.begins_with("--bilder="):
			_img = v
		elif a.begins_with("--step="):
			_step = float(v)
		elif a == "--touch":
			_touch = true
		elif a.begins_with("--only="):
			_only = Array(v.split(","))
		elif a.begins_with("--sizes="):
			_sizes = []
			for s in v.split(","):
				_sizes.append(Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1))))
	if _out == "" or DisplayServer.get_name() == "headless":
		push_error("touch_mess: --out=<ordner> und ein Fenster nötig")
		get_tree().quit(1)
		return
	if _img == "":
		_img = _out.path_join("bilder")
	DirAccess.make_dir_recursive_absolute(_out)
	DirAccess.make_dir_recursive_absolute(_img)
	# Schnell rechnen: kein VSync, keine Bildgrenze (die Abtastung wartet je Zeile auf ein Bild).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	InputRouter.pointer_refresh = false
	# Ohne --touch: Stand ohne T3 (UI-Größe bleibt, auch wenn die Touch-Proben unten tippen).
	TouchScale.force = 1 if _touch else 0
	if _touch:
		# Wie am Handy: Fingergröße schon beim Aufbau (Schrift 115 %) für die erste gemessene Größe.
		TouchScale.window_override = Vector2(_sizes[0])
		InputRouter.set_touch_mode(true)
	_run.call_deferred()


func _want(name: String) -> bool:
	return _only.is_empty() or _only.has(name)


func _log(s: String) -> void:
	_rep.append(s)
	print("touch_mess: ", s)


func _save() -> void:
	var f := FileAccess.open(_out.path_join("touch_mess.txt"), FileAccess.WRITE)
	f.store_string("\n".join(_rep) + "\n")
	f = FileAccess.open(_out.path_join("touch_klein.csv"), FileAccess.WRITE)
	f.store_string("\n".join(_csv) + "\n")


func _run() -> void:
	seed(7)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://touch_mess_saves"
	add_child(_main)
	await _frames(45)
	_log("Godot-Einstellung: emulate_mouse_from_touch=%s emulate_touch_from_mouse=%s" % [
		ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true),
		ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)])
	var menu = _main.get("_menu_layer").get_child(0)
	await _measure("hauptmenue")
	if _want("touch_tests"):
		await _touch_menu_test(menu)
	menu._show_main()
	await _frames(10)
	for p in [["new", "neues_spiel"], ["options", "optionen"]]:
		if _want(p[1]):
			menu._on_main_choice(p[0])
			await _frames(20)
			await _measure(p[1])
			menu._show_main()
			await _frames(10)
	if _want("online_hosten") or _want("online_beitreten"):
		menu._show_online()
		await _frames(5)
		menu._show_host()
		await _frames(20)
		await _measure("online_hosten")
		menu.show_join()
		await _frames(20)
		await _measure("online_beitreten")
		menu._show_main()
		await _frames(10)
	if _want("lobby") or _want("namenseingabe") or _want("touch_tests"):
		await _lobby_part()
	_main.queue_free()
	await _frames(6)
	await _classic_part()
	await _archipel_part()
	_log("fertig")
	_save()
	get_tree().quit(0)


# ---------------------------------------------------------------- Lobby

func _lobby_part() -> void:
	_main._show_lobby()
	await _frames(30)
	var lobby = _main.get("_lobby_layer").get_child(0)
	# Touch: Ein Tippen irgendwo soll dem Gerät (Maus = Tastatur) einen Platz geben.
	var before: int = lobby._seats.size()
	await _tap(Vector2(get_viewport().get_visible_rect().size * Vector2(0.5, 0.45)))
	await _frames(10)
	_log("TOUCH lobby: Plätze vor Tippen %d, danach %d (Beitritt per Tippen %s)" % [before, lobby._seats.size(),
		"ja" if lobby._seats.size() > before else "NEIN"])
	if lobby._seats.size() == before:
		InputRouter.pressed.emit(KB, &"accept")
		InputRouter.released.emit(KB, &"accept")
	InputRouter.any_button.emit(0)
	await _frames(10)
	await _measure("lobby")
	_press(KB, &"up")
	await _frames(20)
	if lobby._editors.has(KB):
		await _measure("namenseingabe")
	else:
		_log("namenseingabe: Editor der Tastatur nicht offen (übersprungen)")


func _touch_menu_test(menu) -> void:
	var b: Control = menu._buttons[0]
	var c := b.get_global_rect().get_center()
	await _tap(c)
	await _frames(20)
	_log("TOUCH hauptmenue: Tippen auf ersten Knopf -> Seite '%s' (%s)" % [menu.page, "ok" if menu.page != "main" else "KEINE Wirkung"])


# ---------------------------------------------------------------- Klassisch

func _classic_part() -> void:
	_gs = GameScreen.new()
	add_child(_gs)
	_gs.start([{"device": KB, "people": "handelsliga"}, {"device": 0, "people": "bergvolk"},
		{"device": 1, "people": "waldlaeufer"}, {"device": 2, "people": "seefahrerbund"}],
		{"start_roll": false, "intro": false}, 5)
	await _frames(60)
	var g = _gs.game
	# Aufbau der anderen bis Spieler 1 (Tastatur) seine erste Siedlung setzt; Zugwechsel-Bild mit dessen Gerät bestätigen.
	for i in 600:
		if g.phase == Game.Phase.SETUP_SETTLEMENT and g.active == 0 and _gs.mode == "board":
			break
		if _gs.mode == "cover" and _gs.mode_player >= 0:
			_press(int(_gs.seats[_gs.mode_player].device), &"accept")
		elif g.active != 0 and g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
			_gs._advance()
		elif g.active != 0 and g.phase == Game.Phase.SETUP_ROAD:
			g.place_setup_road(g.valid_road_spots(g.active)[0])
			_gs._advance()
		await _frames(2)
	_log("klassisch: Start mode=%s phase=%d aktiv=%d" % [_gs.mode, g.phase, g.active])
	if _gs.mode == "board" and g.phase == Game.Phase.SETUP_SETTLEMENT:
		await _measure("brett_siedlung")
		if _want("brett_siedlung"):
			_gs.view.zoom_by(-1.0)
			await _frames(30)
			await _measure("brett_siedlung_nah", [Vector2i(1280, 720), Vector2i(844, 390)])
			_gs.view.reset_view()
			await _frames(30)
		if _want("touch_tests"):
			# Ein Tippen auf eine Ecke: baut es sofort (ohne Vorschau/Bestätigung)?
			ShotSize.apply(get_window(), Vector2i(844, 390))
			_nomin()
			await _frames(30)
			var spot: int = g.valid_settlement_spots(g.active)[0]
			var p: Vector2 = _gs.view.screen_pos("vertex", spot)
			var ph: int = g.phase
			await _tap(p)
			await _frames(30)
			_log("TOUCH brett: ein Tippen auf Ecke %d bei %s -> Phase %d->%d (%s)" % [spot, p, ph, g.phase,
				"baut sofort, ohne zweite Bestätigung" if g.phase != ph else "nur markiert"])
	# Aufbau zu Ende bringen.
	var road_done := false
	for i in 40:
		if g.phase == Game.Phase.SETUP_SETTLEMENT:
			g.place_setup_settlement(g.valid_settlement_spots(g.active)[0])
		elif g.phase == Game.Phase.SETUP_ROAD:
			if not road_done and _want("brett_strasse") and g.active == 0:
				road_done = true
				_gs._advance()
				await _frames(20)
				_log("brett_strasse: mode=%s" % _gs.mode)
				await _measure("brett_strasse", [Vector2i(1280, 720), Vector2i(844, 390)])
			g.place_setup_road(g.valid_road_spots(g.active)[0])
		else:
			break
	g.setup_step = g.setup_order.size()
	g.active = 0
	g.turn_number = 3
	g.phase = Game.Phase.MAIN
	g.players[0].res = [3, 2, 2, 2, 4]
	g.players[0].dev_cards = [{"type": "guard", "turn": 0}, {"type": "road_building", "turn": 0},
		{"type": "discovery", "turn": 0}, {"type": "monopoly", "turn": 0}, {"type": "victory_point", "turn": 0}]
	_gs.revealed_for = 0
	_gs._advance()
	await _frames(40)
	await _measure("klassisch")
	if _want("touch_tests"):
		await _touch_board_tests()
	if _want("handel"):
		_gs._player_trade_flow(0)
		await _frames(20)
		await _measure("handel")
		_back_to_main()
		await _frames(20)
	if _want("entwicklungskarten"):
		_gs._play_dev_flow(0)
		await _frames(20)
		await _measure("entwicklungskarten")
		_back_to_main()
		await _frames(20)
	if _want("angebot"):
		var p0 = g.players[0]
		var p1 = g.players[1]
		_gs.hud.show_offer(p1, p0, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0], true, "keyboard")
		_gs.mode = "offer"
		_gs.mode_player = 0
		await _frames(90)
		await _measure("angebot")
		_back_to_main()
		await _frames(20)
	if _want("abwurf"):
		for r in Res.COUNT:
			g.players[0].res[r] = 3
		g.discard_queue = [0]
		g.discard_needed = {0: 7}
		g.return_phase = Game.Phase.MAIN
		g.phase = Game.Phase.DISCARD
		_gs.revealed_for = 0
		_gs._advance()
		await _frames(10)
		_log("abwurf: mode=%s" % _gs.mode)
		if _gs.mode == "cover":
			_press(KB, &"accept")
			await _frames(10)
		await _measure("abwurf")
		_back_to_main()
		await _frames(20)
	if _want("sturm"):
		g.return_phase = Game.Phase.MAIN
		g.phase = Game.Phase.MOVE_STORM
		_gs._advance()
		await _frames(30)
		_log("sturm: mode=%s" % _gs.mode)
		await _measure("sturm", [Vector2i(1280, 720), Vector2i(844, 390)])
		_back_to_main()
		await _frames(20)
	if _want("klau"):
		g.players[1].res = [2, 1, 3, 0, 1]
		g.players[2].res = [1, 0, 1, 2, 0]
		g.return_phase = Game.Phase.MAIN
		g.steal_candidates = [1, 2]
		g.phase = Game.Phase.STEAL
		_gs._advance()
		await _frames(60)
		await _measure("klau_wahl")
		_press(KB, &"accept")
		await _frames(40)
		_log("klau: mode=%s" % _gs.mode)
		await _measure("klau_faecher")
		_back_to_main()
		await _frames(30)
	if _want("pause"):
		_gs.open_pause(KB)
		await _frames(30)
		await _measure("pause")
		_gs.close_pause()
		await _frames(20)
	if _want("siegtafel"):
		var full := _simulate(g)
		var sg = full[0]
		_gs._victory = _gs.hud.show_victory(sg, sg.winner, "", full[1],
			{"humans": [0], "choices": ["rematch", "lobby", "menu"], "unlocked": []})
		_gs.mode = "gameover"
		_gs._finale_until = 0
		await _frames(60)
		await _measure("siegtafel")
	_gs.queue_free()
	await _frames(6)


func _back_to_main() -> void:
	var g = _gs.game
	_gs._clear_interaction()
	_gs.hud.hide_overlay()
	g.phase = Game.Phase.MAIN
	_gs._advance()


## Echte Touch-Ereignisse auf dem Brett: Ziehen mit einem Finger, Zwei-Finger-Spreizen, Tippen auf die eigene Tafel.
func _touch_board_tests() -> void:
	for sz in [Vector2i(1280, 720), Vector2i(844, 390)]:
		ShotSize.apply(get_window(), sz)
		_nomin()
		await _frames(30)
		var view = _gs.view
		var vis := get_viewport().get_visible_rect().size
		var free := _free_point(vis)
		var pan0: Vector3 = view.pan()
		var zoom0: float = view.zoom()
		await _drag(0, free, free + Vector2(120, 60))
		await _frames(20)
		_log("TOUCH %dx%d ein Finger ziehen ab %s: Pan %s -> %s (%s)" % [sz.x, sz.y, free, pan0, view.pan(),
			"Brett verschoben" if view.pan() != pan0 else "KEINE Wirkung"])
		pan0 = view.pan()
		# Zwei Finger spreizen: Finger 0 und 1 auseinander.
		var a := vis * Vector2(0.45, 0.45)
		var b := vis * Vector2(0.55, 0.5)
		_touch_ev(1, b, true)
		await _drag(0, a, a - Vector2(80, 40), false)
		await _drag(1, b, b + Vector2(80, 40), false)
		_touch_ev(1, b + Vector2(80, 40), false)
		await _frames(20)
		_log("TOUCH %dx%d zwei Finger spreizen: Zoom %.2f -> %.2f, Pan %s -> %s (Zoom %s)" % [sz.x, sz.y, zoom0,
			view.zoom(), pan0, view.pan(), "geändert" if not is_equal_approx(view.zoom(), zoom0) else "UNVERÄNDERT"])
		# Magnify-Geste (Godot liefert sie auf Trackpads; im Browser nicht) – wertet das Spiel sie aus?
		var m := InputEventMagnifyGesture.new()
		m.factor = 1.5
		m.position = vis * 0.5 * _f()
		Input.parse_input_event(m)
		await _frames(10)
		_log("TOUCH %dx%d MagnifyGesture 1.5: Zoom %.2f -> %.2f" % [sz.x, sz.y, zoom0, view.zoom()])
		view.reset_view()
		await _frames(20)
		# Tippen auf die eigene Spielertafel: Volkskarte (Hover) – bleibt sie nach dem Loslassen offen?
		var pr: Rect2 = _gs.hud.player_rect(0)
		await _tap(pr.get_center())
		await _frames(40)
		var open1: bool = _gs.volk.is_open()
		InputRouter.pointer_refresh = true
		await _frames(30)
		var open2: bool = _gs.volk.is_open()
		InputRouter.pointer_refresh = false
		await _tap(free)
		await _frames(30)
		_log("TOUCH %dx%d Tippen auf eigene Tafel: Volkskarte offen=%s, 0,5 s später=%s; nach Tippen aufs Brett offen=%s" % [
			sz.x, sz.y, open1, open2, _gs.volk.is_open()])
		InputRouter.mouse_active = false


## Punkt auf dem Brett, unter dem kein Klickziel liegt (dort beginnt ein Ziehen).
func _free_point(vis: Vector2) -> Vector2:
	for fy in [0.45, 0.4, 0.5, 0.35, 0.55]:
		for fx in [0.3, 0.35, 0.65, 0.7, 0.5]:
			var p: Vector2 = vis * Vector2(fx, fy)
			InputRouter._pointer_cmd = &""
			InputRouter.pointer_moved.emit(p)
			if InputRouter._pointer_cmd == &"" and _gs.view.ground_at(p) != Vector3.INF:
				return p
	return vis * 0.4


# ---------------------------------------------------------------- Archipel

func _archipel_part() -> void:
	if not (_want("archipel") or _want("werkbank")):
		return
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 7
	_main.settings_path = ""
	_main.saves_dir = "user://touch_mess_saves"
	add_child(_main)
	await _frames(30)
	_main._start_game([
		{"device": KB, "people": "handelsliga", "bot": false, "name": "Spieler 1"},
		{"device": -10, "people": "bergvolk", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": "", "level": "medium"},
		{"device": -10, "people": "seefahrerbund", "bot": true, "name": "", "level": "medium"}],
		{"mode": "archipel", "speed": "normal", "test": true})
	await _frames(60)
	var screen = _main._game
	var g = screen.game
	_step = maxf(_step, 6.0)
	g.current = 0
	g.phase = AGame.Phase.MAIN
	g.builds_left = 3
	var made := 0
	var home: int = g.home_field(0)
	for b in g.buildings_of(0):
		if b.kind != "prod" or made >= 3:
			continue
		var s: int = int(b.ware)
		if home >= 0 and s >= 0 and s < AGame.RAW and g.slots[home][s] == null:
			g.slots[home][s] = g._workshop_entry(0, s)
			g.slots[home][s].level = 1
			made += 1
	g.players[0].stock = [6, 3, 1, 4, 2, 1, 0, 0, 0, 0]
	screen._token += 1
	screen.show_main()
	await _frames(60)
	_log("archipel: mode=%s" % screen.mode)
	await _measure("archipel")
	if _want("werkbank"):
		screen.bar.select("craft")
		await _frames(5)
		_press(KB, &"accept")
		await _frames(40)
		_log("werkbank: mode=%s" % screen.mode)
		await _measure("werkbank")
	_main.queue_free()
	await _frames(6)


# ---------------------------------------------------------------- Messen

func _nomin() -> void:
	get_window().min_size = Vector2i.ZERO
	DisplayServer.window_set_min_size(Vector2i.ZERO)


## Geräte-px je Canvas-px (stretch canvas_items/expand).
func _f() -> float:
	var vis := get_viewport().get_visible_rect().size
	return minf(float(get_window().size.x) / vis.x, float(get_window().size.y) / vis.y)


func _measure(name: String, sizes: Array = []) -> void:
	if not _want(name):
		return
	if sizes.is_empty():
		sizes = _sizes
	_holder_log = true
	for sz in sizes:
		_nomin()
		ShotSize.apply(get_window(), sz)
		await _frames(25)
		await RenderingServer.frame_post_draw
		var real := get_window().size
		var vis := get_viewport().get_visible_rect().size
		var f := _f()
		if true:  # jedes Bild sichern
			var img := get_viewport().get_texture().get_image()
			img.save_png(_img.path_join("%s_%dx%d.png" % [name, sz.x, sz.y]))
		var t0 := Time.get_ticks_msec()
		var regions: Dictionary = await _probe(vis)
		var eff := _kuppe(vis, f) if _touch else {}
		var ctrls := _controls()
		var small := 0
		var total := 0
		var lines := PackedStringArray()
		var min_side := INF
		var rows := []
		for sig in regions:
			var r: Dictionary = regions[sig]
			if r.n < 3:
				continue
			total += 1
			var w: float = (r.max.x - r.min.x + _step) * f
			var h: float = (r.max.y - r.min.y + _step) * f
			# Mit Finger zählt die wirksame Fläche: sichtbar plus Fingerkuppe (InputRouter._probe).
			if eff.has(sig):
				w = maxf(w, (eff[sig].max.x - eff[sig].min.x + _step) * f)
				h = maxf(h, (eff[sig].max.y - eff[sig].min.y + _step) * f)
			var share: float = r.n * _step * _step / (vis.x * vis.y)
			var rect := Rect2(r.min - Vector2.ONE * _step * 0.5, r.max - r.min + Vector2.ONE * _step)
			var nm := "Brettziel" if r.cmd == &"accept" and str(sig).contains("_board_sel") and is_instance_valid(_gs) and _gs.mode == "board" else _name_for(rect, ctrls)
			rows.append([minf(w, h), nm, str(r.cmd), w, h, share, rect.get_center() * f])
			min_side = minf(min_side, minf(w, h))
		rows.sort_custom(func(a, b): return a[0] < b[0])
		for row in rows:
			# Zu klein: wo (Mitte in Punkten), damit sich das Ziel im Bild finden lässt.
			var flag: String = ("  <44 Mitte %.0f,%.0f" % [row[6].x, row[6].y]) if row[0] < MIN_PX else ""
			if row[0] < MIN_PX:
				small += 1
				_csv.append("%s;%dx%d;%s;%s;%.0f;%.0f" % [name, sz.x, sz.y, row[1], row[2], row[3], row[4]])
			lines.append("    %-44s %-8s %4.0f x %-4.0f  Fläche %4.1f%%%s" % [row[1].substr(0, 44), row[2], row[3], row[4], row[5] * 100.0, flag])
		var fonts := _fonts(f)
		var fit := TextFit.check(get_tree().root)
		_log("== %s %dx%d (Fenster %dx%d, Canvas %.0fx%.0f, Maßstab %.3f): %d Ziele, %d < 44 px, kleinstes %.0f px; Schrift min %.1f px (%s), %d Texte < 12 px; TextFit %d; %d ms" % [
			name, sz.x, sz.y, real.x, real.y, vis.x, vis.y, f, total, small, min_side if min_side != INF else 0.0,
			fonts[0], fonts[1], fonts[2], fit.size(), Time.get_ticks_msec() - t0])
		for l in lines:
			_log(l)
		for k in mini(fit.size(), 6):
			_log("    TextFit: " + fit[k])
		_save()


## Fingerkuppe nachrechnen (wie InputRouter._probe): Trifft die Fingermitte nichts, gewinnt der erste Probepunkt der
## Ringe (r/3, 2r/3, r; erst senkrecht/waagrecht, dann schräg), der ein Ziel trifft. Ergebnis je Kennung: Rahmen
## aller Rasterzellen, die beim Tippen dieses Ziel auslösen (sichtbar plus Kuppe). r = 22 Punkte in Canvas-px.
func _kuppe(vis: Vector2, f: float) -> Dictionary:
	var r := InputRouter.TOUCH_TARGET_PX * 0.5 / maxf(f, 0.01)
	var out := {}
	var y := _step * 0.5
	while y < vis.y:
		var x := _step * 0.5
		while x < vis.x:
			var c := Vector2i(int(x / _step), int(y / _step))
			var sig = _cells.get(c)
			if sig == null:
				for q in InputRouter._ring_points(Vector2(x, y), r):
					if q.x < 0.0 or q.y < 0.0 or q.x >= vis.x or q.y >= vis.y:
						continue
					sig = _cells.get(Vector2i(int(q.x / _step), int(q.y / _step)))
					if sig != null:
						break
			if sig != null and sig != "":
				var p := Vector2(x, y)
				var e = out.get(sig)
				if e == null:
					out[sig] = {"min": p, "max": p}
				else:
					e.min = (e.min as Vector2).min(p)
					e.max = (e.max as Vector2).max(p)
			x += _step
		y += _step
	return out


## Rastert den Canvas ab und sammelt je Ziel (Befehl + Auswahlzustand) den Rahmen der Treffer.
func _probe(vis: Vector2) -> Dictionary:
	var all := _holders()
	# Zeitabhängige Werte (ändern sich ohne Zeigerbewegung) zählen nicht zur Kennung.
	InputRouter.pointer_moved.emit(Vector2(-500, -500))
	InputRouter._pointer_cmd = &""
	var base := _snap_list(all)
	var noisy := {}
	for k in 8:
		await get_tree().process_frame
		var now := _snap_list(all)
		for i in now.size():
			if now[i] != base[i]:
				noisy[i] = true
	var holders := []
	for i in all.size():
		if not noisy.has(i):
			holders.append(all[i])
	if _holder_log:
		_holder_log = false
		var names := PackedStringArray()
		for e in holders:
			names.append("%s.%s" % [e[0].name, e[1]])
		_log("    Kennung aus: " + ", ".join(names).substr(0, 600) + " (zeitabhängig verworfen: %d)" % noisy.size())
	var regions := {}
	_cells = {}
	var y := _step * 0.5
	while y < vis.y:
		var x := _step * 0.5
		while x < vis.x:
			var p := Vector2(x, y)
			var cmd: StringName = &""
			if _touch:
				# Sichtbare Fläche unter der Fingermitte (Brettziele mit Finger-Radius). Die Fingerkuppe
				# (InputRouter._probe, Ringe bis 22 CSS-Punkte) kommt bei freiem Umfeld noch dazu.
				InputRouter.touch_pointer = true
				InputRouter.touch_probe = true
				var hit: Dictionary = InputRouter._probe_at(p)
				InputRouter.touch_pointer = false
				InputRouter.touch_probe = false
				cmd = hit.cmd
				if hit.board != "":
					cmd = StringName(str(hit.cmd) + "@" + str(hit.board))
			else:
				InputRouter._pointer_cmd = &""
				InputRouter._pointer_alt = &""
				InputRouter.pointer_moved.emit(p)
				cmd = InputRouter._pointer_cmd
			# wb_none: Klick auf den Hintergrund einer Leiste/Karte wird nur verschluckt (kein Ziel, aber auch
			# keine Fingerkuppe dort: InputRouter._probe hält bei jedem Befehl an).
			if cmd == &"wb_none":
				_cells[Vector2i(int(x / _step), int(y / _step))] = ""
			if cmd != &"" and cmd != &"wb_none":
				var sig := str(cmd) + "|" + _snap(holders)
				_cells[Vector2i(int(x / _step), int(y / _step))] = sig
				var r = regions.get(sig)
				if r == null:
					regions[sig] = {"cmd": cmd, "min": p, "max": p, "n": 1}
				else:
					r.min = (r.min as Vector2).min(p)
					r.max = (r.max as Vector2).max(p)
					r.n += 1
			x += _step
		y += _step
		await get_tree().process_frame
	InputRouter._pointer_cmd = &""
	InputRouter.pointer_moved.emit(Vector2(-500, -500))
	InputRouter._pointer_cmd = &""
	return regions


func _holders() -> Array:
	var out := []
	_walk_holders(get_tree().root, out)
	return out


func _walk_holders(n: Node, out: Array) -> void:
	if n == InputRouter:
		return
	var s = n.get_script()
	if s != null and n != self:
		for p in s.get_script_property_list():
			if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			# Keine Objekte: die Brettauswahl legt bei jedem Wechsel einen neuen Knoten an (gleiches Ziel, neue Kennung).
			if not int(p.type) in [TYPE_INT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME, TYPE_DICTIONARY]:
				continue
			var nm := str(p.name).to_lower()
			# Wörterbücher nur für die Werkstatt unter dem Zeiger (Archipel); explain.hovered folgt jedem Pixel.
			if int(p.type) == TYPE_DICTIONARY and str(p.name) != "_map_shop":
				continue
			if nm == "row" or nm == "col":
				out.append([n, str(p.name)])
				continue
			for k in STATE_KEYS:
				if nm.contains(k):
					out.append([n, str(p.name)])
					break
	for c in n.get_children():
		_walk_holders(c, out)


func _snap(h: Array) -> String:
	return ",".join(_snap_list(h))


func _snap_list(h: Array) -> PackedStringArray:
	var parts := PackedStringArray()
	for e in h:
		var n = e[0]
		if not is_instance_valid(n):
			parts.append("-")
			continue
		var v = n.get(e[1])
		if v is Object:
			parts.append(str(v.get_instance_id()) if is_instance_valid(v) else "0")
		elif v is Dictionary:
			parts.append(str(v) if v.size() <= 6 else str(v.size()))
		else:
			parts.append(e[1] + "=" + str(v))
	return parts


## Sichtbare Controls mit Rahmen (Canvas) für die Benennung der Ziele.
func _controls() -> Array:
	var out := []
	_walk_controls(get_tree().root, out)
	return out


func _walk_controls(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control:
		var c: Control = n
		var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		if r.size.x > 1 and r.size.y > 1:
			out.append([c, r])
	for k in n.get_children():
		_walk_controls(k, out)


func _name_for(rect: Rect2, ctrls: Array) -> String:
	var best: Control = null
	var best_iou := 0.0
	for e in ctrls:
		var r: Rect2 = e[1]
		var i := r.intersection(rect)
		if i.size.x <= 0 or i.size.y <= 0:
			continue
		var inter := i.size.x * i.size.y
		var iou := inter / (r.size.x * r.size.y + rect.size.x * rect.size.y - inter)
		if iou > best_iou:
			best_iou = iou
			best = e[0]
	if best == null:
		return "?"
	var t := _text_of(best, 0)
	var nm := str(best.name)
	if nm.begins_with("@"):
		nm = best.get_class()
	return ("%s „%s“" % [nm, t]) if t != "" else nm


func _text_of(n: Node, depth: int) -> String:
	if "text" in n and str(n.get("text")).strip_edges() != "":
		return str(n.get("text")).replace("\n", " ").strip_edges().substr(0, 28)
	if depth >= 4:
		return ""
	for c in n.get_children():
		var t := _text_of(c, depth + 1)
		if t != "":
			return t
	return ""


## [kleinste Schrift in Geräte-px, Text dazu, Anzahl Texte unter 12 Geräte-px].
func _fonts(f: float) -> Array:
	var found := []
	_walk_fonts(get_tree().root, f, found)
	if found.is_empty():
		return [0.0, "-", 0]
	found.sort_custom(func(a, b): return a[0] < b[0])
	var below := 0
	for e in found:
		if e[0] < 12.0:
			below += 1
	return [found[0][0], found[0][1], below]


func _walk_fonts(n: Node, f: float, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Label or n is Button or n is RichTextLabel:
		var c: Control = n
		var t := str(c.get("text")).strip_edges()
		var vis := get_viewport().get_visible_rect()
		var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		if t != "" and vis.intersects(r) and c.modulate.a > 0.05:
			var fs := c.get_theme_font_size("normal_font_size" if c is RichTextLabel else "font_size")
			var px := fs * c.get_global_transform_with_canvas().get_scale().y * f
			out.append([px, t.replace("\n", " ").substr(0, 24)])
	for k in n.get_children():
		_walk_fonts(k, f, out)


# ---------------------------------------------------------------- Touch-Ereignisse

func _touch_ev(idx: int, canvas_pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = canvas_pos * _f()
	e.pressed = pressed
	Input.parse_input_event(e)


func _tap(canvas_pos: Vector2) -> void:
	_touch_ev(0, canvas_pos, true)
	await _frames(3)
	_touch_ev(0, canvas_pos, false)
	await _frames(3)


func _drag(idx: int, from: Vector2, to: Vector2, press := true) -> void:
	var f := _f()
	if press:
		_touch_ev(idx, from, true)
		await _frames(2)
	var steps := 10
	var last := from
	for k in steps:
		var p := from.lerp(to, float(k + 1) / steps)
		var e := InputEventScreenDrag.new()
		e.index = idx
		e.position = p * f
		e.relative = (p - last) * f
		last = p
		Input.parse_input_event(e)
		await _frames(2)
	if press:
		_touch_ev(idx, to, false)
		await _frames(2)


# ---------------------------------------------------------------- Hilfen

func _simulate(g) -> Array:
	var s := Game.new()
	s.setup(Game.load_config("res://data/balance.json"), g.players.map(func(p): return p.people_id), 5)
	for i in 4:
		s.players[i].player_name = "Spieler 1" if i == 0 else "Computer"
	var st := {"rolls": range(13).map(func(_i): return 0), "gained": [0, 0, 0, 0], "vp": []}
	var b := Bot.new(5, Bot.load_weights())
	for i in 100000:
		if s.phase == Game.Phase.GAME_OVER:
			break
		b.step(s)
	return [s, st]


func _press(dev: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(dev, cmd)
	InputRouter.released.emit(dev, cmd)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
