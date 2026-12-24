extends Node
## Randfälle Controller und Gerät, klassisch und Archipel, mit den echten Spielbildschirmen (ohne Fenster):
## Controller getrennt (Pause, Hinweis mit Namen, nichts wird ausgelöst, anderes Gerät übernimmt), mehrere
## getrennt („Wer bist du?“), gehaltene Würfel beim Trennen/Fokusverlust, Pause bei Fokusverlust und Standby
## (nur am eigenen Tisch), Hämmern auf A; mitten in Handel, Abwurf und Angebot (Entwurf bleibt, Tastenbilder des
## neuen Geräts), neue Controller stören nicht, Online-Gast.
##   godot --headless --audio-driver Dummy --path . res://tests/controller_test.tscn

const GameScreen = preload("res://scripts/game/game_screen.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const Router = preload("res://scripts/autoload/input_router.gd")
const LostSeats = preload("res://scripts/ui/lost_seats.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")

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
	await test_mid_action_classic()
	await test_mid_action_archipel()
	await test_online_guest()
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


## Wartet die Schutzzeit nach einer Trennung ab, auf derselben Uhr wie das Spiel (Time.get_ticks_msec). Ein Timer
## reichte nicht: Er bekommt im ersten Bild das ganze Bild-Delta gutgeschrieben, auch die Zeit vor seinem Start, und
## feuerte unter Last real zu früh – dann ignorierte das Spiel den Tastendruck noch (gelegentlich rot).
func guard() -> void:
	var until := Time.get_ticks_msec() + LostSeats.GUARD_MS + 100
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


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


# ---------------------------------------------------------------- mitten in Handel, Abwurf, Angebot

## Klassische Partie nach dem Aufbau, Spieler 0 am Zug (Hauptphase).
func _classic_after_setup(seed_no: int):
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	gs.start(_classic_seats(), {}, seed_no)
	await frames(2)
	var g = gs.game
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.MAIN
	g.active = 0
	return gs


## Bestätigt ein Abdeckbild mit dem Gerät des Spielers, falls eines steht.
func _pass_cover(gs, device: int) -> void:
	for k in 3:
		if gs.mode == "cover":
			press(device, &"accept")


## Handel offen, Controller fällt weg, Tastatur übernimmt: Entwurf, Partner und Auswahl bleiben, Tastenbilder wechseln.
func test_mid_action_classic() -> void:
	var gs = await _classic_after_setup(41)
	var g = gs.game
	g.players[0].res = [3, 3, 3, 3, 3]
	g.players[1].res = [2, 2, 2, 2, 2]
	gs.revealed_for = 0
	gs._advance()
	_pass_cover(gs, 0)
	gs._player_trade_flow(0)
	var w = gs._widget
	check(w is GameScreen.TradePanel and gs.mode == "widget", "klassisch Handel: Fenster offen (%s)" % gs.mode)
	for c in [&"up", &"right", &"down", &"right", &"right"]:
		press(0, c)
	var st: Dictionary = w.state()
	print("  Handel vorher: net=%s target=%s index=%s kind=%s" % [st.net, st.target, st.index, w.kind])
	var snap := var_to_str(g.snapshot())
	# Neuer, unbekannter Controller mitten im Handel: stört nicht.
	InputRouter.device_connection.emit(9, true)
	for c in [&"accept", &"back", &"up", &"start", &"lt", &"rt"]:
		press(9, c)
	check(gs.mode == "widget" and gs._widget == w and w.state().net == st.net and not gs.is_paused(), "klassisch: neuer Controller stört nicht (%s)" % gs.mode)
	check(var_to_str(g.snapshot()) == snap, "klassisch: neuer Controller löst nichts aus")
	InputRouter.device_connection.emit(0, false)
	check(gs.mode == "lost", "klassisch Handel: Trennung hält an (%s)" % gs.mode)
	InputRouter.device_connection.emit(0, true)
	check(gs.mode == "lost", "klassisch Handel: Wiederverbinden allein übernimmt nicht")
	press(9, &"accept")  # fremder, neuer Controller in der Schutzzeit
	await guard()
	press(InputRouter.KEYBOARD, &"accept")
	_pass_cover(gs, InputRouter.KEYBOARD)
	check(var_to_str(g.snapshot()) == snap, "klassisch Handel: nichts ausgelöst")
	var w2 = gs._widget
	var ok: bool = w2 is GameScreen.TradePanel
	check(ok, "klassisch Handel: Fenster wieder offen (%s, %s)" % [gs.mode, w2])
	if ok:
		var st2: Dictionary = w2.state()
		print("  Handel nachher: net=%s target=%s index=%s kind=%s" % [st2.net, st2.target, st2.index, w2.kind])
		check(st2.net == st.net and st2.target == st.target, "klassisch Handel: Entwurf bleibt (%s / %s)" % [st.net, st2.net])
		check(int(st2.index) == int(st.index), "klassisch Handel: Auswahl bleibt (%s / %s)" % [st.index, st2.index])
		check(w2.kind == "keyboard", "klassisch Handel: Tastenbilder der Tastatur (%s)" % w2.kind)
		check(_glyph_kinds(gs.hud).keys() == ["keyboard"], "klassisch Handel: alle Tastenbilder gewechselt (%s)" % _glyph_kinds(gs.hud))

	# Abwurf bei 7: Ben wirft ab, sein Controller fällt mitten in der Auswahl weg, Controller 3 übernimmt.
	g.players[1].res = [3, 3, 2, 0, 0]
	g.phase = Game.Phase.DISCARD
	g.discard_needed = {1: 4}
	g.discard_queue = [1]
	g.return_phase = Game.Phase.MAIN
	gs._set_widget(null)
	gs._trade_open = false
	gs._advance()
	_pass_cover(gs, 1)
	var pk = gs._widget
	check(pk is GameScreen.ResPicker and gs.mode_player == 1, "klassisch Abwurf: Auswahl offen für Ben (%s)" % gs.mode)
	for c in [&"up", &"up", &"right", &"up"]:
		press(1, c)
	var counts: Array = pk._counts.duplicate() if pk is GameScreen.ResPicker else []
	var idx: int = pk._index if pk is GameScreen.ResPicker else -1
	print("  Abwurf vorher: counts=%s index=%d kind=%s" % [counts, idx, pk.kind if pk is GameScreen.ResPicker else "-"])
	snap = var_to_str(g.snapshot())
	InputRouter.device_connection.emit(1, false)
	check(gs.mode == "lost", "klassisch Abwurf: Trennung hält an")
	await guard()
	press(3, &"accept")
	_pass_cover(gs, 3)
	check(var_to_str(g.snapshot()) == snap, "klassisch Abwurf: nichts abgeworfen")
	var pk2 = gs._widget
	ok = pk2 is GameScreen.ResPicker
	check(ok and gs.mode_player == 1, "klassisch Abwurf: Auswahl wieder offen (%s)" % gs.mode)
	if ok:
		print("  Abwurf nachher: counts=%s index=%d kind=%s" % [pk2._counts, pk2._index, pk2.kind])
		check(pk2._counts == counts, "klassisch Abwurf: gewählte Karten bleiben (%s / %s)" % [counts, pk2._counts])
		check(pk2._index == idx, "klassisch Abwurf: Auswahl bleibt (%d / %d)" % [idx, pk2._index])

	# Angebot an Ben: sein Controller fällt weg, Hämmern auf A danach nimmt nichts an.
	g.phase = Game.Phase.MAIN
	g.discard_needed = {}
	g.discard_queue = []
	g.players[1].res = [2, 2, 2, 2, 2]
	gs._set_widget(null)
	gs.revealed_for = -1
	gs._offer_to([1], [1, 0, 0, 0, 0], [0, 1, 0, 0, 0])
	_pass_cover(gs, 3)
	check(gs.mode == "offer", "klassisch Angebot: Ben sieht das Angebot (%s)" % gs.mode)
	snap = var_to_str(g.snapshot())
	InputRouter.device_connection.emit(3, false)
	for k in 4:
		press(3, &"accept")
		press(InputRouter.KEYBOARD, &"accept")
	check(gs.mode == "lost" and var_to_str(g.snapshot()) == snap, "klassisch Angebot: nichts angenommen (%s)" % gs.mode)
	await guard()
	InputRouter._kinds[2] = "xbox"
	press(2, &"accept")
	_pass_cover(gs, 2)
	check(_glyph_kinds(gs.hud).has("xbox") and not _glyph_kinds(gs.hud).has("generic"), "klassisch Angebot: Tastenbilder des neuen Controllers (%s)" % _glyph_kinds(gs.hud))
	InputRouter._kinds.erase(2)
	check(gs.mode == "offer" and int(gs.seats[1].device) == 2 and var_to_str(g.snapshot()) == snap, "klassisch Angebot: steht wieder da (%s)" % gs.mode)
	gs.queue_free()
	await frames(2)


## Arten der sichtbaren Tastenbilder unter root {Art: Anzahl}.
func _glyph_kinds(root: Node) -> Dictionary:
	var out := {}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		# Vorgemerkte Knoten verschwinden noch in diesem Bild.
		if n.is_queued_for_deletion() or (n is CanvasItem and not (n as CanvasItem).is_visible_in_tree()):
			continue
		if n.get_script() == ButtonGlyph:
			out[n.kind] = int(out.get(n.kind, 0)) + 1
		stack.append_array(n.get_children())
	return out


## Archipel: Handel offen bzw. Angebot an Ben, Controller weg, ein Gerät anderer Art übernimmt: Entwurf bleibt,
## alle Tastenbilder wechseln sofort auf das neue Gerät.
func test_mid_action_archipel() -> void:
	InputRouter._kinds[5] = "playstation"
	var s = AScreen.new()
	s.bot_delay = 0.0
	add_child(s)
	s.start(_archipel_seats(), {"mode": "archipel"}, 17)
	await frames(3)
	var g = s.game
	g.current = 0
	g.phase = g.Phase.MAIN
	for p in 2:
		for i in AScreen.AGame.RAW:
			g.players[p].stock[i] = 3
	s.show_main()
	s.trade.open()
	check(s.mode == "trade" and s.trade.panel != null, "Archipel Handel: Fenster offen (%s)" % s.mode)
	for c in [&"up", &"right", &"down", &"right"]:
		press(0, c)
	var st: Dictionary = s.trade.panel.state()
	var snap := var_to_str(g.to_dict())
	InputRouter.device_connection.emit(0, false)
	check(s.is_paused() and s._lost == [0], "Archipel Handel: Trennung hält an")
	await guard()
	press(5, &"accept")
	check(not s.is_paused() and int(s.seats[0].device) == 5, "Archipel Handel: Controller 5 übernimmt")
	check(var_to_str(g.to_dict()) == snap, "Archipel Handel: nichts ausgelöst")
	var ok: bool = s.mode == "trade" and s.trade.panel != null
	check(ok, "Archipel Handel: Fenster wieder offen (%s)" % s.mode)
	if ok:
		var st2: Dictionary = s.trade.panel.state()
		print("  Archipel Handel: vorher %s/%s nachher %s/%s, kind %s, Tasten %s" % [st.net, st.index, st2.net, st2.index, s.trade.panel.kind, _glyph_kinds(s.hud)])
		check(st2.net == st.net and int(st2.index) == int(st.index), "Archipel Handel: Entwurf und Auswahl bleiben")
		check(s.trade.panel.kind == "playstation", "Archipel Handel: Tastenbilder des neuen Controllers (%s)" % s.trade.panel.kind)
		check(_glyph_kinds(s.hud).keys() == ["playstation"], "Archipel Handel: alle Tastenbilder gewechselt (%s)" % _glyph_kinds(s.hud))

	# Angebot an Ben, Bens Controller fällt weg, die Tastatur übernimmt.
	var give: Array = []
	var want: Array = []
	give.resize(s.trade.panel.net.size())
	give.fill(0)
	want.resize(give.size())
	want.fill(0)
	give[0] = 1
	want[1] = 1
	s.trade.panel.offered.emit([1], give, want)
	check(s.mode == "offer" and s.trade.asked == 1, "Archipel Angebot: Ben wird gefragt (%s)" % s.mode)
	snap = var_to_str(g.to_dict())
	InputRouter.device_connection.emit(1, false)
	for k in 4:
		press(1, &"accept")
		press(InputRouter.KEYBOARD, &"accept")
	check(s.is_paused() and var_to_str(g.to_dict()) == snap, "Archipel Angebot: nichts angenommen")
	await guard()
	press(InputRouter.KEYBOARD, &"accept")
	check(not s.is_paused() and s.mode == "offer" and int(s.seats[1].device) == InputRouter.KEYBOARD, "Archipel Angebot: steht wieder da (%s)" % s.mode)
	print("  Archipel Angebot: Tasten %s" % _glyph_kinds(s.hud))
	check(_glyph_kinds(s.hud).has("keyboard") and not _glyph_kinds(s.hud).has("generic"), "Archipel Angebot: Tastenbilder der Tastatur (%s)" % _glyph_kinds(s.hud))
	press(InputRouter.KEYBOARD, &"back")
	check(s.mode != "offer" and var_to_str(g.to_dict()) == snap, "Archipel Angebot: Tastatur lehnt ab (%s)" % s.mode)
	InputRouter._kinds.erase(5)
	s.queue_free()
	await frames(2)


## Schein-Verbindung eines Gasts: zählt, was vom Host übernommen wird; Wünsche gehen nirgendwohin.
class FakeClient extends RefCounted:
	signal rejected(why)
	signal note(text)
	signal pointer(seat: int, kind: String, id: int)
	var seat := 1
	var game
	var recap := {}
	var inbox: Array = []
	var applied := 0

	func waiting() -> bool:
		return false

	## Verbindung steht nicht (Zeiger werden dann nicht gesendet).
	func is_up() -> bool:
		return false

	func apply_batch(_item: Dictionary) -> bool:
		applied += 1
		return true


## Online-Gast mit Controller: Akku leer mitten im eigenen Handel. Am eigenen Bildschirm hält alles an (auch die
## Schritte des Hosts werden erst danach gezeigt), ein anderer Controller übernimmt, der Entwurf bleibt.
func test_online_guest() -> void:
	var g = Game.new()
	g.setup(Game.load_config("res://data/balance.json", ""), ["handelsliga", "bergvolk", "waldlaeufer"], 51)
	var me := Bot.new(6)
	while g.phase == Game.Phase.START_ROLL:
		g.roll_for_order()
	while g.is_setup():
		me.step(g)
	g.phase = Game.Phase.MAIN
	g.active = 1
	g.players[1].res = [3, 3, 3, 3, 3]
	var c := FakeClient.new()
	c.game = g
	var gs = GameScreen.new()
	gs.bot_delay = 0.0
	add_child(gs)
	var seats := [{"device": -20, "people": "handelsliga", "name": "Host", "net": true}, {"device": 0, "people": "bergvolk", "name": "Gast"},
		{"device": -21, "people": "waldlaeufer", "net": true}]
	gs.start_net(seats, {}, c)
	await frames(3)
	gs._player_trade_flow(1)
	for cmd in [&"up", &"right", &"right"]:
		press(0, cmd)
	var st: Dictionary = gs._widget.state() if gs._widget is GameScreen.TradePanel else {}
	check(not st.is_empty(), "Gast: Handel offen (%s)" % gs.mode)
	InputRouter.device_connection.emit(0, false)
	check(gs.mode == "lost" and gs._lost_seats == [1], "Gast: eigener Controller getrennt hält an (%s)" % gs.mode)
	# Andere Geräte am Host (negative Platzhalter) gelten nie als getrennt.
	InputRouter.device_connection.emit(-20, false)
	check(gs._lost_seats == [1], "Gast: Plätze der Mitspieler bleiben (%s)" % str(gs._lost_seats))
	c.inbox.append({"t": "batch", "re": 0})
	await frames(4)
	check(c.applied == 0, "Gast: Host-Schritte warten, solange der Hinweis steht (%d)" % c.applied)
	for k in 4:
		press(0, &"accept")
		press(3, &"accept")
	check(gs.mode == "lost", "Gast: Hämmern in der Schutzzeit übernimmt nicht")
	await guard()
	press(3, &"accept")
	check(gs.mode != "lost" and int(gs.seats[1].device) == 3, "Gast: Controller 3 übernimmt (%s)" % gs.mode)
	var w = gs._widget
	check(w is GameScreen.TradePanel and w.state().net == st.get("net"), "Gast: Handelsentwurf bleibt (%s)" % gs.mode)
	gs.queue_free()
	await frames(2)
