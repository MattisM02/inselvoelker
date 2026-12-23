extends Node
## Randfälle Controller und Gerät, klassisch und Archipel, mit den echten Spielbildschirmen (ohne Fenster):
## Controller getrennt (Pause, Hinweis mit Namen, nichts wird ausgelöst, anderes Gerät übernimmt), mehrere
## getrennt („Wer bist du?“), gehaltene Würfel beim Trennen/Fokusverlust, Pause bei Fokusverlust und Standby
## (nur am eigenen Tisch), Hämmern auf A.
##   godot --headless --audio-driver Dummy --path . res://tests/controller_test.tscn

const GameScreen = preload("res://scripts/game/game_screen.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const Router = preload("res://scripts/autoload/input_router.gd")
const LostSeats = preload("res://scripts/ui/lost_seats.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")

var passed := 0
var failed := 0
## --shots=<ordner>: mit Fenster Bilder ablegen und Auflösungswechsel prüfen (sonst übersprungen).
var _shots := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	if DisplayServer.get_name() == "headless":
		_shots = ""
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_shots) if _shots.begins_with("res://") else _shots)
	var saves := TestSaves.isolate("controller_test_saves")
	await test_classic()
	await test_archipel()
	await test_hammer_classic()
	await test_leave_classic()
	await test_leave_archipel()
	await test_hammer_archipel()
	Router.force_blur_pause = false
	Engine.time_scale = 1.0
	TestSaves.clear(saves)
	print("CONTROLLER_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER: ", msg)
	return cond


func shot(name: String) -> void:
	if _shots == "":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## Auflösung wechselt mitten im Hinweis (wie Dock/Handheld): Titel, Text und Tasten bleiben ganz im Bild.
func resize_check(hud, name: String) -> void:
	if _shots == "":
		return
	var start := DisplayServer.window_get_size()
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1024, 768), Vector2i(1280, 540)]:
		DisplayServer.window_set_size(size)
		await frames(6)
		var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
		var keys: Control = hud._overlay_extra.get_node_or_null("lost_keys")
		for c in [hud._overlay_title, hud._overlay_extra.get_node_or_null("lost_text"), keys]:
			if c != null and c.is_visible_in_tree():
				var r: Rect2 = c.get_global_rect()
				check(view.encloses(r), "%s %s: %s liegt im Bild (%s in %s)" % [name, size, c.name, r, view])
		await shot("%s_%dx%d" % [name, size.x, size.y])
	DisplayServer.window_set_size(start)
	await frames(4)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(device: int, cmd: StringName) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


## Wartet die Schutzzeit nach einer Trennung ab (echte Zeit).
func guard() -> void:
	await get_tree().create_timer(LostSeats.GUARD_MS / 1000.0 + 0.1, true, false, true).timeout


# ---------------------------------------------------------------- klassisch

func _classic_seats() -> Array:
	return [{"device": 0, "people": "handelsliga", "name": "Anna"}, {"device": 1, "people": "bergvolk", "name": "Ben"},
		{"device": -10, "people": "waldlaeufer", "bot": true}]


func test_classic() -> void:
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(_classic_seats(), {}, 11)
	await frames(3)
	var before_mode: String = gs.mode
	var snap := var_to_str(gs.game.snapshot())

	# 1) Controller von Ben getrennt: Pause mit Namen, nichts geschieht; Hämmern sofort danach übernimmt nicht.
	InputRouter.device_connection.emit(1, false)
	check(gs.mode == "lost", "klassisch: Trennung hält die Partie an (Modus %s)" % gs.mode)
	check(gs.hud._overlay.visible and gs.hud._overlay_title.text.contains("Ben"), "klassisch: Hinweis nennt den Spieler: %s" % gs.hud._overlay_title.text)
	check(gs.hud._overlay_extra.has_node("lost_keys"), "klassisch: Tastenhinweis „Platz übernehmen“ im Abdeckbild")
	for k in 5:
		press(0, &"accept")
		press(5, &"accept")
	check(gs.mode == "lost" and int(gs.seats[1].device) == 1, "klassisch: Hämmern direkt nach der Trennung übernimmt nicht")
	press(0, &"start")
	check(not gs.is_paused(), "klassisch: kein Pausemenü über dem Trennungshinweis")
	if snap != "":
		check(var_to_str(gs.game.snapshot()) == snap, "klassisch: nichts ausgelöst")
	await resize_check(gs.hud, "klassisch_getrennt")
	await guard()
	press(5, &"accept")
	check(gs.mode != "lost" and int(gs.seats[1].device) == 5, "klassisch: anderes Gerät übernimmt den Platz")
	check(not gs.hud._overlay_extra.has_node("lost_keys") or not gs.hud._overlay.visible, "klassisch: Hinweis verschwindet")
	check(gs.mode == before_mode, "klassisch: es geht dort weiter, wo es war (%s / %s)" % [before_mode, gs.mode])

	# 2) Beide Controller getrennt (vertauscht wieder verbunden): „Wer bist du?“ – jeder wählt seinen Platz.
	InputRouter.device_connection.emit(0, false)
	InputRouter.device_connection.emit(5, false)
	check(gs.mode == "lost" and gs._lost_seats.size() == 2, "klassisch: zwei getrennte Plätze")
	check(gs.hud._overlay_extra.get_node("lost_text").text.contains(tr("Wer bist du? %d Plätze sind getrennt – wähle deinen eigenen.").get_slice("?", 0)), "klassisch: Abfrage „Wer bist du?“")
	await shot("klassisch_wer_bist_du")
	await guard()
	press(7, &"right")
	check(gs.hud._overlay_title.text.contains("Ben"), "klassisch: Rechts wählt den zweiten Platz")
	press(7, &"accept")
	check(int(gs.seats[1].device) == 7 and gs.mode == "lost", "klassisch: Ben übernimmt mit Gerät 7, Anna fehlt noch")
	check(gs.hud._overlay_title.text.contains("Anna"), "klassisch: jetzt wird Anna gesucht")
	await guard()
	press(8, &"accept")
	check(int(gs.seats[0].device) == 8 and gs.mode != "lost", "klassisch: Anna übernimmt mit Gerät 8")

	# 3) Gehaltene Würfel: Trennung eines anderen Controllers oder Fokusverlust werfen nicht.
	gs._hand.grab(8)
	InputRouter.device_connection.emit(7, false)
	InputRouter.released.emit(8, &"accept")
	check(gs.mode == "lost" and gs._hand.dev == gs._hand.NONE, "klassisch: Loslassen nach Trennung wirft keine Würfel")
	await guard()
	press(7, &"accept")

	# 4) Fokusverlust und Standby (am eigenen Tisch): Pause, alles steht still; zurück bleibt die Pause offen.
	Router.force_blur_pause = true
	gs._hand.grab(8)
	InputRouter.focus_changed.emit(false)
	check(gs.is_paused(), "klassisch: Fokusverlust öffnet die Pause")
	check(Engine.time_scale == 0.0, "klassisch: ohne Fokus steht die Zeit still")
	InputRouter.released.emit(8, &"accept")
	check(gs._hand.dev == gs._hand.NONE and gs.mode != "throwing", "klassisch: Loslassen beim Fokusverlust wirft nicht")
	InputRouter.focus_changed.emit(true)
	check(Engine.time_scale == 1.0 and gs.is_paused(), "klassisch: zurück läuft die Zeit, die Pause bleibt offen")
	check(int(gs._pause_device) == 8 or int(gs._pause_device) == 7, "klassisch: das Pausemenü bedient ein Mensch am Tisch (%d)" % gs._pause_device)
	gs.close_pause()
	InputRouter.woke.emit()
	check(gs.is_paused(), "klassisch: nach Standby pausiert")
	gs.close_pause()
	# Online pausiert der Fokusverlust nie.
	gs.net_host = RefCounted.new()
	InputRouter.focus_changed.emit(false)
	check(not gs.is_paused() and Engine.time_scale == 1.0, "klassisch online: Fokusverlust pausiert nicht")
	InputRouter.focus_changed.emit(true)
	gs.net_host = null
	Router.force_blur_pause = false
	gs.queue_free()
	await frames(2)
	check(Engine.time_scale == 1.0, "klassisch: nach der Partie läuft die Zeit normal")


# ---------------------------------------------------------------- Archipel

func _archipel_seats() -> Array:
	return [{"device": 0, "people": "handelsliga", "bot": false, "name": "Anna"}, {"device": 1, "people": "bergvolk", "bot": false, "name": "Ben"},
		{"device": -10, "people": "waldlaeufer", "bot": true, "name": ""}]


func test_archipel() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_archipel_seats(), {"mode": "archipel"}, 7)
	await frames(3)
	var mode_before: String = s.mode
	var turn_before: int = s.game.turn
	var cur_before: int = s.game.current

	InputRouter.device_connection.emit(1, false)
	check(s.is_paused() and s._lost == [1], "Archipel: Trennung hält die Partie an")
	check(s.hud.base._overlay.visible and s.hud.base._overlay_title.text.contains("Ben"), "Archipel: Hinweis nennt den Spieler: %s" % s.hud.base._overlay_title.text)
	for k in 5:
		press(0, &"accept")
	check(s._lost == [1] and s.game.turn == turn_before and s.game.current == cur_before, "Archipel: Hämmern löst nichts aus")
	press(0, &"start")
	check(s.pause_menu == null, "Archipel: kein Pausemenü über dem Trennungshinweis")
	await resize_check(s.hud.base, "archipel_getrennt")
	await guard()
	press(6, &"accept")
	check(not s.is_paused() and int(s.seats[1].device) == 6, "Archipel: anderes Gerät übernimmt den Platz")
	check(s.mode == mode_before, "Archipel: es geht dort weiter, wo es war (%s / %s)" % [mode_before, s.mode])

	InputRouter.device_connection.emit(0, false)
	InputRouter.device_connection.emit(6, false)
	check(s._lost.size() == 2 and s.hud.base._overlay_extra.get_node("lost_text").text.contains(tr("Wer bist du? %d Plätze sind getrennt – wähle deinen eigenen.").get_slice("?", 0)), "Archipel: „Wer bist du?“ bei zwei Trennungen")
	await guard()
	press(9, &"left")
	check(s.hud.base._overlay_title.text.contains("Ben"), "Archipel: Links wählt den anderen Platz")
	press(9, &"accept")
	await guard()
	press(4, &"accept")
	check(int(s.seats[1].device) == 9 and int(s.seats[0].device) == 4 and not s.is_paused(), "Archipel: beide Plätze neu zugewiesen")

	# Gehaltene Würfel und Fokusverlust.
	s._hand.grab(4)
	InputRouter.device_connection.emit(9, false)
	InputRouter.released.emit(4, &"accept")
	check(s.mode != "dice" and s._hand.dev == s._hand.NONE, "Archipel: Loslassen nach Trennung wirft keine Würfel")
	await guard()
	press(9, &"accept")
	Router.force_blur_pause = true
	InputRouter.focus_changed.emit(false)
	check(s.pause_menu != null and Engine.time_scale == 0.0, "Archipel: Fokusverlust pausiert, Zeit steht")
	InputRouter.focus_changed.emit(true)
	check(Engine.time_scale == 1.0 and s.pause_menu != null, "Archipel: zurück bleibt die Pause offen")
	s.close_pause()
	InputRouter.woke.emit()
	check(s.pause_menu != null, "Archipel: nach Standby pausiert")
	s.close_pause()
	Router.force_blur_pause = false
	s.queue_free()
	await frames(2)


# ---------------------------------------------------------------- Hämmern

const HAMMER_CMDS: Array[StringName] = [&"accept", &"accept", &"accept", &"left", &"right", &"up", &"down", &"back", &"lt", &"rt", &"x"]
## Modi, in denen nur der Spieler am Zug etwas bewirkt.
const OWNER_ONLY := ["board", "widget", "rolling", "summary", "cover"]


## Zwei Menschen hämmern gleichzeitig (mehrfach je Bild) auf ihre Controller: höchstens ein Wurf und eine
## Entwicklungskarte je Zug; Tasten eines Geräts, das nicht dran ist, ändern nichts.
func test_hammer_classic() -> void:
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(_classic_seats(), {}, 23)
	await frames(2)
	var rolls := {}
	var devs := {}
	var bad := []
	gs.game.event.connect(func(kind: String, d: Dictionary):
		var key := int(gs.game.turn_number)
		if kind == "rolled":
			rolls[key] = int(rolls.get(key, 0)) + 1
		elif kind == "dev_played":
			devs[key] = int(devs.get(key, 0)) + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var foreign := 0
	for f in 2500:
		if gs.game.phase == gs.P.GAME_OVER:
			break
		for k in rng.randi_range(1, 4):
			var dev := rng.randi_range(0, 1)
			var cmd: StringName = HAMMER_CMDS[rng.randi() % HAMMER_CMDS.size()]
			var guarded: bool = gs.mode in OWNER_ONLY and not gs._device_owns(gs.mode_player, dev) and not gs.is_paused()
			var before := var_to_str(gs.game.snapshot()) if guarded else ""
			var mode_before: String = gs.mode
			press(dev, cmd)
			if guarded:
				foreign += 1
				if var_to_str(gs.game.snapshot()) != before or gs.mode != mode_before:
					bad.append("%s %s in %s" % [dev, cmd, mode_before])
		if gs.is_paused():
			gs.close_pause()
		await get_tree().process_frame
	check(bad.is_empty(), "klassisch: fremde Tasten bewirken nichts (%d geprüft): %s" % [foreign, str(bad.slice(0, 5))])
	check(foreign > 50, "klassisch: genug fremde Tasten geprüft (%d)" % foreign)
	var twice := rolls.values().filter(func(n): return n > 1)
	check(twice.is_empty(), "klassisch: höchstens ein Wurf je Zug (%d Züge)" % rolls.size())
	check(devs.values().filter(func(n): return n > 1).is_empty(), "klassisch: höchstens eine Entwicklungskarte je Zug")
	print("  Hämmern klassisch: %d Züge, Phase %s" % [int(gs.game.turn_number), str(gs.game.phase)])
	gs.queue_free()
	await frames(2)


func test_hammer_archipel() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_archipel_seats(), {"mode": "archipel"}, 9)
	await frames(2)
	var rolls := {}
	s.game.event.connect(func(kind: String, d: Dictionary):
		if kind == "rolled":
			rolls[int(s.game.turn) * 10 + int(s.game.current)] = int(rolls.get(int(s.game.turn) * 10 + int(s.game.current), 0)) + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var bad := []
	var foreign := 0
	for f in 2500:
		if s.mode == "over":
			break
		for k in rng.randi_range(1, 4):
			var dev := rng.randi_range(0, 1)
			var cmd: StringName = HAMMER_CMDS[rng.randi() % HAMMER_CMDS.size()]
			var guarded: bool = s.mode in ["main", "roll", "pick", "slot", "list", "craft", "cover"] and not s._owns(dev) and not s.is_paused() \
				and not s.hud.base.is_history_open()
			var before := var_to_str(s.game.to_dict()) if guarded else ""
			press(dev, cmd)
			if guarded:
				foreign += 1
				if var_to_str(s.game.to_dict()) != before:
					bad.append("%s %s in %s" % [dev, cmd, s.mode])
		if s.pause_menu != null:
			s.close_pause()
		await get_tree().process_frame
	check(bad.is_empty(), "Archipel: fremde Tasten bewirken nichts (%d geprüft): %s" % [foreign, str(bad.slice(0, 5))])
	check(rolls.values().filter(func(n): return n > 1).is_empty(), "Archipel: höchstens ein Wurf je Zug (%d Züge)" % rolls.size())
	print("  Hämmern Archipel: Runde %d" % int(s.game.turn))
	s.queue_free()
	await frames(2)


# ---------------------------------------------------------------- Spieler verlässt

## Pausemenü „Spieler verlässt“: Pausieren ändert nichts, „ohne ihn weiter“ nimmt den Platz aus der Zugfolge,
## Figuren bleiben, Karten gehen in die Bank; mindestens zwei spielen weiter.
func test_leave_classic() -> void:
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(_classic_seats(), {}, 31)
	await frames(2)
	var g = gs.game
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.ROLL
	g.active = 0
	g.players[1].res = [2, 1, 0, 3, 1]
	g.players[1].dev_cards.append({"type": "knight", "turn": 1})
	var bank_before: Array = g.bank.duplicate()
	var deck_before: int = g.dev_deck.size()
	var pieces_before: int = g.buildings.values().filter(func(b): return int(b.player) == 1).size()
	gs._advance()
	await frames(1)
	gs.open_pause(1)
	var texts: Array = gs.pause_menu._widget._items.map(func(it): return str(it.text))
	check(texts.has("Spieler verlässt"), "klassisch: Pausemenü zeigt „Spieler verlässt“ (%s)" % ", ".join(texts))
	gs.pause_menu._on_main_choice("resign")
	var opts: Array = gs.pause_menu._widget._items.map(func(it): return str(it.id))
	check(opts == ["no", "yes", "drop"], "klassisch: Pausieren / Computer / ohne ihn (%s)" % str(opts))
	await shot("klassisch_spieler_verlaesst")
	gs.pause_menu.handle(&"accept")
	check(gs.is_paused() and gs.pause_menu.page == "main" and not g.has_left(1) and not gs.is_cpu(1), "klassisch: Pausieren ändert nichts")
	gs.pause_menu._on_main_choice("resign")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"down")
	gs.pause_menu.handle(&"accept")
	check(g.has_left(1) and not gs.is_paused(), "klassisch: ohne ihn weiter")
	check(Res.total(g.players[1].res) == 0 and g.bank[0] == bank_before[0] + 2 and g.bank[3] == bank_before[3] + 3, "klassisch: Rohstoffe zurück in der Bank")
	check(g.players[1].dev_cards.is_empty() and g.dev_deck.size() == deck_before + 1, "klassisch: Entwicklungskarte zurück unter den Stapel")
	check(g.buildings.values().filter(func(b): return int(b.player) == 1).size() == pieces_before, "klassisch: Figuren bleiben stehen")
	check(not g.propose_trade(1, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]).ok, "klassisch: kein Handel mit dem Ausgestiegenen")
	check(g.leave_block(0) != "", "klassisch: der vorletzte kann nicht ohne Ersatz gehen")
	var seen := {}
	for k in 8:
		g.phase = Game.Phase.MAIN
		g.end_turn()
		seen[int(g.active)] = true
	check(not seen.has(1) and seen.size() == 2, "klassisch: der Platz ist nie mehr dran (%s)" % str(seen.keys()))
	var snap: Dictionary = g.snapshot()
	var g2 = Game.new()
	g2.setup(g.cfg, g.players.map(func(pl): return pl.people_id), 31)
	g2.restore(snap)
	check(g2.has_left(1), "klassisch: Ausstieg steht im Spielstand")
	gs.queue_free()
	await frames(2)


func test_leave_archipel() -> void:
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_archipel_seats(), {"mode": "archipel"}, 13)
	await frames(2)
	var g = s.game
	g.current = 0
	g.phase = g.Phase.MAIN
	g.players[1].stock[0] = 2
	s.open_pause(1)
	var texts: Array = s.pause_menu._widget._items.map(func(it): return str(it.text))
	check(texts.has("Spieler verlässt"), "Archipel: Pausemenü zeigt „Spieler verlässt“")
	s.pause_menu._on_main_choice("resign")
	s.pause_menu.handle(&"down")
	s.pause_menu.handle(&"down")
	s.pause_menu.handle(&"accept")
	check(g.has_left(1) and s.pause_menu == null, "Archipel: ohne ihn weiter")
	check(g.total(g.players[1].stock) == 0, "Archipel: Waren zurück in den Vorrat")
	var seen := {}
	var round_before: int = g.round_no
	for k in 6:
		g.phase = g.Phase.MAIN
		g.end_turn()
		seen[int(g.current)] = true
	check(not seen.has(1) and seen.size() == 2, "Archipel: der Platz ist nie mehr dran (%s)" % str(seen.keys()))
	check(g.round_no == round_before + 3, "Archipel: Runden zählen weiter (%d -> %d)" % [round_before, g.round_no])
	check(bool(g.to_dict().players[1].left), "Archipel: Ausstieg steht im Spielstand")
	check(g.leave_block(0) != "", "Archipel: der vorletzte kann nicht ohne Ersatz gehen")
	s.queue_free()
	await frames(2)
