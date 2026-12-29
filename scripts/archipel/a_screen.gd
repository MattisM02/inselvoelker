extends Node3D
## Spielbildschirm des Testmodus Archipel (Inselvölker 2.0). Eigene Steuerung neben dem heutigen
## game_screen.gd: gleiche Signale und Eigenschaften, damit main.gd beide gleich startet.
## Die Karte zeigt die heutige Brett-Ansicht (über a_view_model.gd), alles Zusätzliche a_extras.gd.

signal finished
signal quit_to_menu
signal rematch_requested
signal settings_changed(values: Dictionary)

const Tempo = preload("res://scripts/core/tempo.gd")
const Settings = preload("res://scripts/core/settings.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AThinker = preload("res://scripts/archipel/a_bot_thinker.gd")
const AViewModel = preload("res://scripts/archipel/a_view_model.gd")
const AExtras = preload("res://scripts/archipel/a_extras.gd")
const AHud = preload("res://scripts/archipel/a_hud.gd")
const AFieldMarks = preload("res://scripts/archipel/a_field_marks.gd")
const AWarmup = preload("res://scripts/archipel/a_warmup.gd")
const AShipping = preload("res://scripts/archipel/a_shipping.gd")
const ABuild = preload("res://scripts/archipel/a_build.gd")
const AActionBar = preload("res://scripts/archipel/a_action_bar.gd")
const AWorkbench = preload("res://scripts/archipel/a_workbench.gd")
const AMerchant = preload("res://scripts/archipel/a_merchant.gd")
const ATrade = preload("res://scripts/archipel/a_trade.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const AGains = preload("res://scripts/archipel/a_gains.gd")
const ALog = preload("res://scripts/archipel/a_log.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const AExplain = preload("res://scripts/archipel/a_explain.gd")
const ARecap = preload("res://scripts/archipel/a_recap.gd")
const ANet = preload("res://scripts/archipel/a_net.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const ARules = preload("res://scripts/archipel/a_rules.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")
const NetPointer = preload("res://scripts/net/net_pointer.gd")
const DiceInput = preload("res://scripts/game/dice_input.gd")
const DiceHand = preload("res://scripts/game/dice_hand.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Fx = preload("res://scripts/view/fx.gd")
const VictoryFx = preload("res://scripts/view/victory_fx.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const LostSeats = preload("res://scripts/ui/lost_seats.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const VolkCard = preload("res://scripts/ui/volk_card.gd")
const VolkCardHost = preload("res://scripts/ui/volk_card_host.gd")
const WoodButton = preload("res://scripts/ui/wood_button.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")

## Sekunden, die der Ertrag nach dem Wurf stehen bleibt.
## Zoom der Kamerafahrt zu Zugbeginn (1 = Gesamtansicht): maßvoll, Nachbarinseln und Meer bleiben sichtbar.
const TURN_ZOOM := 0.72
## Zoom beim Wählen eines Bauplatzes (nur näher, nie weiter weg): Umgebung bleibt im Bild.
const PICK_ZOOM := 0.72
## Schwebeplatz der Würfel so weit unter der Bildmitte (Zeilen bei 720), dass die Heimatinsel bei TURN_ZOOM frei bleibt.
const DICE_HOVER_DROP := 180.0
## Suchraster für den Zugbeginn-Fokus (Welteinheiten, Feldradius 1): 19 × 19 Punkte um die Inselmitte.
const FOCUS_STEP := 0.5
const FOCUS_REACH := 9
## So nah (px) darf ein fremdes Feld der Tafelunterkante kommen, ohne sie zu berühren.
const TOUCH_GAP := 6.0
## Eckradius bis zur Wasserlinie: Der Strand reicht über die Feldecken hinaus (BoardView.BEACH_FOOT_H).
const SHORE_R := 1.25
## Computer versetzt den Sturm außerhalb des Bilds: Kamerafahrt (s), Blick aufs Feld (s) und Zoom dabei.
const STORM_GLIDE := 0.9
const STORM_LOOK := 0.9
const STORM_LOOK_ZOOM := 0.62
## Farbband „… ist am Zug“ vor dem Zug eines Computers (s, mal Spielgeschwindigkeit), wie im klassischen Spiel.
const TURN_BAND := 0.8
const YIELD_SECONDS := 1.7
## Computer am Zug: weiter, sobald die Ertragsmarken an der Tafel angekommen sind (Aufblenden und Flug, s, plus
## YIELD_STAGGER je Marke); Rast und Ausblenden laufen neben dem nächsten Schritt weiter, die Schilder bleiben lesbar.
const YIELD_BOT := 1.05
const YIELD_STAGGER := 0.06
## Wurf ohne sichtbare Marke (nichts gebracht oder alles im Nebel): nur kurz die Augen lesen.
const YIELD_QUIET := 0.45
## Computerwurf wie im klassischen Spiel (balance.json dice.bot_throw): kurz wackeln, schneller fliegen.
const BOT_THROW_WAIT := 0.35
const BOT_THROW_SPEED := 1.8
## Höchstes Wurftempo: Die Würfel bleiben erkennbar.
const THROW_MAX := 3.6
const BOT_STEP := 0.55
const BOT_BUILD := 0.9
## Sekunden Siegfeier vor der Siegtafel.
const FINALE_SECONDS := 5.5
## Namen der Monumente (stehen in data/archipel.json; hier für die Übersetzung aufgeführt).
const MONUMENT_NAMES: Array = ["Bergfried", "Baumhalle", "Großes Kontor", "Leuchtturm"]

var settings := {}
var settings_path := ""
var save_slot := 0
var fly_in := false
var seats: Array = []
var options := {}
var game: AGame
var vm: AViewModel
var view: BoardView
var extras: AExtras
var hud: AHud
var bot: ABot
## Computer denkt im Spieltempo im Hintergrund (a_bot_thinker.gd); _process führt den Schritt aus, wenn er da ist.
var _thinker = AThinker.new()
var _think := {}
## Online (a_net.gd): net_host setzt main.gd vor start(); der Gast startet mit start_net(). net = null: Partie am Tisch.
var net_host = null
var net_client = null
## Diese Partie gehört auf den Spielstandplatz für Online-Partien (als Host gestartet oder von dort geladen).
var online_save := false
var net: ANet = null
## Online: Zeiger des Spielers am Zug auf allen Rechnern (net_pointer.gd).
var pointer = null
## "roll", "dice", "yield", "pick", "slot", "list", "main", "trade", "trade_wait", "offer", "bot", "over"
var mode := ""
## Tests setzen 0: dann läuft alles ohne Wartezeiten und ohne Würfel-Animation.
var bot_delay := -1.0
## Marken des letzten eigenen Wurfs (_show_yield); -1 = unbekannt (z. B. online gewertet).
var _yield_marks := -1
var pause_menu: PauseMenu
## „Spiel beenden“: Speichern schlug fehl, die nächste Bestätigung beendet ohne Speichern.
var _exit_unsaved := false
var _pause_layer: CanvasLayer
var _pause_device := 0
var _history_device := -1000
var _canvas: CanvasLayer
var _token := 0
## Laufende Meldung zu einem Aussetzer der Verbindung ("" = keiner).
var _stall_text := ""
var _pending := Callable()
## Plätze, deren Controller getrennt wurde; bis ein Gerät übernimmt, ruht die Partie.
var _lost: Array = []
## Im Abdeckbild gewählter Platz (Index in _lost) und Zeitpunkt der letzten Trennung.
var _lost_pick := 0
var _lost_since := 0
var _nav := BoardNav.new()
var _pick_kind := ""
var _pick_ids: Array = []
var _pick_fn := Callable()
var _pick_back := Callable()
## Feldwahl: {Feld: {"text", "blocked", "used", "total"}}; gesperrte Felder sind anwählbar und nennen den Grund.
var _pick_info := {}
var _pick_prompt := ""
## Sturmwahl: Felder je Insel in Kartenreihenfolge (LB/RB springen), leer bei jeder anderen Auswahl.
var _pick_islands: Array = []
var _marks: AFieldMarks
## Seewege, Hafenschilder und Ladung auf der Karte.
var shipping: AShipping
## Gerade legen Schiffe eines Menschen ab: Die Kamera bleibt noch kurz bei ihnen.
var _sel := -1
var _throwing: Array = []
## Würfel in der Hand: A halten schüttelt, Loslassen wirft; Schütteln des Controllers (wie im klassischen Spiel).
var _hand := DiceHand.new()
## Siegtafel (victory_board.gd) im Abdeckbild des gemeinsamen HUD.
var _victory: Control
## Erfolge dieser Partie (allgemeine Erfolge, nur für Menschen an diesem Gerät).
var achievements
## Für die Siegtafel: wie oft jede Summe fiel und wie viele Güter jeder Spieler bekam.
var _stats := {"rolls": [], "gained": []}
## „Seit deinem Zug“: Merkliste je Mensch am Tisch (ARecap), wie im klassischen Spiel.
var _since := {}
## Zugänge dieses Bildes je Spieler (Zeilen wie AGains.of); _flush_gains macht daraus je Spieler ein Schild.
var _fresh := {}
var builder: ABuild
## Aktionsleiste des Zugs; _bar_last ist die zuletzt gewählte Kachel dieses Zugs.
var bar: AActionBar
var _bar_last := ""
var _shop_before := ""
var workbench: AWorkbench
## Kleine Erklärung zum gewählten Gebäude (Options bzw. I).
var explain: AExplain
## Volkskarte (Taste K / rechter Stickdruck, Maus über dem eigenen Porträt), wie im klassischen Spiel.
var volk := VolkCardHost.new()
## Eigene Werkstatt unter dem Mauszeiger ({hex, slot}), solange die Aktionsleiste offen ist.
var _map_shop := {}
## Zeiger auf der eigenen Monument-Baustelle: Ein Klick springt zur Monument-Kachel, gebaut wird erst mit dem nächsten.
var _map_site := false
var trade: ATrade
var merchant: AMerchant
var _bot_seed := 1
var _help_back := Callable()
var _party: Node
var _list_pick := Callable()
var _list_back := Callable()
var _slot_hex := -1
var _slot_ids: Array = []
var _slot_i := 0
var _slot_ghost := Callable()
var _slot_allowed := Callable()
## Text zum gewählten Platz (z. B. welche Werkstatt dort entsteht).
var _slot_text := Callable()
## Feld-Ansicht: Kamera fährt auf ein Feld (-1 = Kartenansicht).
var _field_hex := -1
var _cam_p := Vector3.ZERO
var _cam_t := Vector3.ZERO
var _goal_p := Vector3.ZERO
var _goal_t := Vector3.ZERO
var _zoom_before := -1.0
var _pan_before := Vector3.ZERO


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	var peoples: Array = []
	var names: Array = []
	for s in seats:
		peoples.append(str(s.people))
		names.append(str(s.get("name", "")))
	var sd: int = seed_value if seed_value >= 0 else int(randi() >> 1)
	game = AGame.new()
	var err := game.setup(opts.get("config", AGame.load_config()), peoples, sd, names)
	if err != "":
		push_error("Archipel: " + err)
		finished.emit.call_deferred()
		return
	_bot_seed = sd + 1
	bot = ABot.new(_bot_seed)
	if net_host != null:
		net = ANet.new(self, net_host, null)
		online_save = true
	_begin()


## Online als Gast: Die Partie ist der Spiegel des Hosts (client.game); fremde Plätze tragen "net".
func start_net(seat_list: Array, opts: Dictionary, client) -> void:
	seats = seat_list
	options = opts
	net_client = client
	game = client.game
	net = ANet.new(self, null, client)
	_begin()


## Setzt eine gespeicherte Partie fort (doc aus a_save.gd). Alle Menschen spielen an device, außer die Platzwahl
## (assigned, Plätze in Sitzreihenfolge) hat jedem sein Gerät gegeben.
func start_loaded(doc: Dictionary, device: int, online := false, assigned: Array = []) -> void:
	online_save = online
	seats = (doc.get("seats", []) as Array).duplicate(true)
	options = (doc.get("options", {}) as Dictionary).duplicate(true)
	for i in seats.size():
		var s: Dictionary = seats[i]
		s["bot"] = bool(s.get("bot", false))
		s["device"] = -10 if s.bot else (int(assigned[i].get("device", device)) if i < assigned.size() else device)
		# Online fortsetzen (main.gd): Platz eines Gastes, der mit dem neuen Code zurückkommt.
		if i < assigned.size() and assigned[i].has("gid") and not s.bot:
			s["gid"] = int(assigned[i].gid)
			s["net"] = true
			s["device"] = -10
	game = AGame.new()
	var err := game.from_dict(AGame.load_config(), doc.get("state", {}))
	if err != "":
		push_warning("Archipel: " + err)
		finished.emit.call_deferred()
		return
	_bot_seed = int(doc.get("bot_seed", 1))
	# Zufall des Computers wie beim Speichern (ältere Stände ohne ihn: wie bisher je Zug neu).
	if str(doc.get("bot_state", "")).is_valid_int():
		bot = ABot.new(_bot_seed)
		bot.rng.state = int(str(doc.bot_state))
	else:
		bot = ABot.new(_bot_seed + game.turn)
	if net_host != null:
		net = ANet.new(self, net_host, null)
	_begin()
	# Zahlen der Siegtafel (aus JSON kommen sie als Kommazahlen); ältere Stände haben keine.
	var st = doc.get("stats")
	if st is Dictionary and st.get("rolls") is Array and st.get("gained") is Array:
		_restore_stats({"rolls": st.rolls.map(func(v): return int(v)), "gained": st.gained.map(func(v): return int(v))})


## Speichert die Partie; liefert "" oder eine Fehlermeldung. later: über die nächsten Bilder verteilt, ohne Meldung.
func save_now(later := false) -> String:
	if game == null or game.phase == AGame.Phase.GAME_OVER:
		return "Partie ist beendet"
	if net_client != null:
		return "Online-Partien werden nicht gespeichert"
	# Online speichert nur der Host, auf einem eigenen Platz. Im Spielstand ist jeder Gast ein Mensch ohne Leitung
	# ("online": Platz eines Gastes): Geladen geht die Partie an einem Gerät weiter oder unter „Online fortsetzen“
	# wieder online, dann wartet der Platz auf seinen Gast.
	var plain: Array = []
	for st in seats:
		var c: Dictionary = (st as Dictionary).duplicate(true)
		if c.has("gid") and not bool(c.get("bot", false)):
			c["online"] = true
		for key in ["net", "gid", "away"]:
			c.erase(key)
		plain.append(c)
	var luck := str(bot.rng.state) if bot != null else ""
	if later:
		ASave.write_later(game.to_dict(), plain, options, _bot_seed, _stats, online_save, luck)
		return ""
	return ASave.write(game.to_dict(), plain, options, _bot_seed, _stats, online_save, luck)


## Speichert diese Partie an diesem Gerät? Am Tisch immer, online nur beim Host.
func saves() -> bool:
	return net_client == null and ASave.enabled() and not bool(options.get("test", false))


func _begin() -> void:
	Tempo.catch_up = false
	# Aufzeichnende Spielklasse fürs Nachdenken im Hintergrund jetzt übersetzen (sonst ruckelt der erste Computerzug).
	AThinker.recorder_script()
	achievements = Achievements.ArchipelTracker.new(game, _is_local, bool(options.get("test", false)))
	Settings.apply_speed({"bot_speed": settings.get("bot_speed", options.get("speed", "normal"))})
	if bot_delay < 0.0:
		bot_delay = Tempo.scale()
	vm = AViewModel.new()
	vm.setup(game)
	for p in seats.size():
		# Aufgegebener Platz (K-06): Der Computer spielt, der Name des Menschen bleibt, auch nach dem Laden.
		var kept: bool = bool(seats[p].get("resigned", false)) and str(seats[p].get("name", "")) != ""
		vm.players[p].player_name = PlayerState.BOT_NAME if bool(seats[p].get("bot", false)) and not kept else str(seats[p].get("name", ""))
	view = BoardView.new()
	view.fit_margins = [AHud.LEFT_UI, 56, 12, 150]
	# Im Archipel tragen Straßen und Dörfer nie ein Volkssymbol (Mattis 22.12., A-20): Farbe und Modell genügen.
	view.piece_symbols = false
	view.archipel_props = true
	add_child(view)
	# Protokoll oben rechts freihalten; die Würfel ruhen wie im klassischen Spiel links unter den Spielertafeln.
	view.fit_blocks = [AHud.ABaseHud.BLOCK]
	view.dice_rest = AHud.ABaseHud.DICE_REST_ARCHIPEL
	# Zu Zugbeginn steht die Heimatinsel in der Mitte: die Würfel schweben darunter, nicht auf ihr.
	view.dice_hover_drop = DICE_HOVER_DROP
	view.build(vm)
	if net_host != null or net_client != null:
		pointer = NetPointer.new(view, net_host, net_client)
		pointer.picker = func() -> int: return game.current if mode in ["pick", "slot"] and game != null else -1
		pointer.local = func(p: int) -> bool: return _is_local(p)
		pointer.turn = func() -> int: return game.current if game != null else -1
		pointer.look = func(p: int) -> Array: return [color_of(p), player_name(p)]
	# Rechter Stick verschiebt die Kamera (nicht in der Nahansicht eines Felds).
	view.stick_vector = func() -> Vector2: return InputRouter.camera_vector_all() if not is_paused() and _field_hex < 0 else Vector2.ZERO
	view.dice_landed.connect(_land)
	view.dice_hit.connect(func(strength: float): Audio.play_dice_hit(strength))
	var colors: Array = []
	var board_colors: Array = []
	var names: Array = []
	for ps in vm.players:
		colors.append(ps.color())
		board_colors.append(ps.board_color())
		names.append(ps.people_name() if ps.is_computer() else ps.short_name())
	extras = AExtras.new()
	extras.reduced = bool(settings.get("reduce_motion", false))
	extras.view = view
	extras.setup(game, board_colors)
	merchant = AMerchant.new()
	merchant.reduced = extras.reduced
	merchant.setup(game, extras)
	add_child(extras)
	add_child(merchant)
	extras.sync()
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	_marks = AFieldMarks.new()
	_marks.to_px = _world_px
	_canvas.add_child(_marks)
	shipping = AShipping.new(self)
	add_child(shipping)
	view.add_child(AWarmup.new(view, view.world_pos("hex", game.home_field(0)), board_colors[0]))
	hud = AHud.new()
	hud.hint_owner = _hint_owner
	_canvas.add_child(hud)
	hud.setup(game, colors, names, vm)
	_stats.rolls.resize(13)
	_stats.rolls.fill(0)
	_stats.gained.resize(seats.size())
	_stats.gained.fill(0)
	hud.base.add_log(tr("Zug %d: %s") % [game.turn, shown_name(game.current)], game.current, game.turn, "turn")
	for p in seats.size():
		# Online merkt der Host für jeden Menschen mit (er schickt es beim Wiederverbinden), der Gast nur für sich.
		if not is_bot(p) and (net_client == null or _is_local(p)):
			_since[p] = ARecap.new()
			_since[p].at_sea = hud.base.at_sea
			_since[p].begin(game, p)
	if net_client != null:
		_restore_recap(net_client.recap)
	builder = ABuild.new(self)
	bar = AActionBar.new()
	hud.add_under_bar(bar)
	for p in seats.size():
		if _is_local(p):
			AActionBar.warm_up(str(seats[p].people))
	workbench = AWorkbench.new()
	workbench.reduce_motion = bool(settings.get("reduce_motion", false))
	hud.add_under_bar(workbench)
	workbench.changed.connect(_workbench_changed)
	workbench.closed.connect(show_main)
	explain = AExplain.new(self)
	hud.add_child(explain)
	trade = ATrade.new(self)
	hud.reduced = bool(settings.get("reduce_motion", false))
	game.event.connect(_on_game_event)
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.released.connect(_on_released)
	InputRouter.any_button.connect(_on_any_button)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.pointer_click.connect(_on_click)
	InputRouter.camera_home.connect(_on_camera_home)
	InputRouter.touch_gesture.connect(_on_touch_gesture)
	InputRouter.device_connection.connect(_on_device_connection)
	InputRouter.focus_changed.connect(_on_focus_changed)
	InputRouter.woke.connect(_on_woke)
	Audio.attach(null)
	Audio.set_music("game")
	if game.phase != AGame.Phase.ROLL:
		_turn_camera()
	_advance()


## Auf der Karte (ControllerType.on_board), wie klassisch.
func _enter_tree() -> void:
	ControllerType.on_board = not is_paused()
	ControllerType.split_start = true


func _exit_tree() -> void:
	_thinker.cancel()
	ASave.finish()
	ControllerType.on_board = false
	ControllerType.split_start = false
	if net != null:
		net.close()
	if pointer != null:
		pointer.close()
		pointer = null
	if game != null and game.event.is_connected(_on_game_event):
		game.event.disconnect(_on_game_event)
	for pair in [[InputRouter.any_button, _on_any_button], [InputRouter.pressed, _on_pressed], [InputRouter.released, _on_released], [InputRouter.pointer_moved, _on_pointer], [InputRouter.wheel, _on_wheel],
			[InputRouter.pointer_drag, _on_drag], [InputRouter.pointer_click, _on_click], [InputRouter.camera_home, _on_camera_home], [InputRouter.touch_gesture, _on_touch_gesture],
			[InputRouter.device_connection, _on_device_connection], [InputRouter.focus_changed, _on_focus_changed], [InputRouter.woke, _on_woke]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])
	Engine.time_scale = 1.0


# ---------------------------------------------------------------- Hilfen

## Spielt den Platz ein Computer? Auch für einen Gast, der gerade getrennt ist ("away", nur am Host).
func is_bot(p: int) -> bool:
	return p >= 0 and p < seats.size() and (bool(seats[p].get("bot", false)) or bool(seats[p].get("away", false)))


## Sitzt an diesem Gerät ein Mensch auf Platz p? (Online: nicht die Plätze an anderen Geräten.)
func _is_local(p: int) -> bool:
	return p >= 0 and p < seats.size() and not is_bot(p) and not bool(seats[p].get("net", false))


## Spielt den Platz jemand anderes als ein Mensch an diesem Gerät (Computer oder Mitspieler online)?
func _is_other(p: int) -> bool:
	return not _is_local(p)


func instant() -> bool:
	return bot_delay <= 0.0


func victory_open() -> bool:
	return mode == "over"


func ending() -> bool:
	return mode == "over" or (game != null and game.phase == AGame.Phase.GAME_OVER)


## Eine Tafel mit Titelband ist offen: Erfolgsmeldungen warten (achievement_toast.gd).
func toast_held() -> bool:
	return is_paused() or mode in ["cover", "summary", "help"]


func player_name(p: int) -> String:
	var ps = vm.players[p]
	if ps.is_computer():
		return ps.people_name()
	# Aufgegeben: „Anna (Computer)“ (K-06).
	return "%s (Computer)" % ps.short_name() if bool(seats[p].get("resigned", false)) else ps.short_name()


## Name für fertig übersetzte Sätze (tr(…) % …): Volksnamen der Computer, „Spieler 1“ und „Gast 1“ in der eingestellten Sprache,
## eigene Namen unverändert.
func shown_name(p: int) -> String:
	var who := player_name(p)
	var guest := who.begins_with("Gast ") and who.trim_prefix("Gast ").is_valid_int()  # i18n: aus
	return tr(who) if vm.players[p].is_computer() or PlayerNames.is_default(who) or guest else who


## Wer gerade bedient: der Spieler am Zug oder der Mensch, der ein Angebot beantwortet.
func _acting() -> int:
	return trade.asked if mode == "offer" and trade.asked >= 0 else game.current


func _owns(device: int) -> bool:
	var p := _acting()
	if mode == "over":
		for i in seats.size():
			if _is_local(i) and int(seats[i].device) == device:
				return true
		return false
	return _is_local(p) and int(seats[p].device) == device


func _kind() -> String:
	var p := _acting()
	if _is_other(p):
		for i in seats.size():
			if _is_local(i):
				return InputRouter.device_kind(int(seats[i].device))
		return "keyboard"
	return InputRouter.device_kind(int(seats[p].device))


## Führt fn nach secs aus; ein neuer Aufruf verdrängt den alten. Während der Pause wartet der Schritt.
func _after(secs: float, fn: Callable) -> void:
	_token += 1
	var token := _token
	var run := func():
		if token != _token or not is_inside_tree():
			return
		if is_paused():
			_pending = fn
			return
		fn.call()
	if secs <= 0.0:
		run.call_deferred()
	else:
		get_tree().create_timer(secs).timeout.connect(run)


func _world_px(pos: Vector3) -> Vector2:
	var cam := view.camera()
	if cam == null or not cam.is_inside_tree():
		return get_viewport().get_visible_rect().size * 0.5
	return cam.unproject_position(pos)


## Gleicht Karte, Figuren und HUD mit dem Spielstand ab; neu entdecktes Land kommt auf der Karte dazu
## (BoardView.extend: nur die neuen Felder, über einige Bilder verteilt; das Ergebnis ist dasselbe Brett wie nach
## einem vollen Neuaufbau).
func _refresh() -> void:
	if vm.refresh(game):
		var z := view.zoom()
		view.extend(vm, not instant())
		view.zoom_by(z - view.zoom())
	else:
		view.sync(vm)
	extras.sync()
	merchant.sync()
	hud.check_trader(game.current, game.merchant_left)
	hud.refresh()


# ---------------------------------------------------------------- Ablauf

func _advance() -> void:
	_refresh()
	view.set_targets("", [], Color.WHITE)
	bar.close()
	hud.hide_window()
	_leave_field()
	if net_client != null and net.pending():
		# Gast: Ein eigener Wunsch ist beim Host unterwegs; seine Antwort ruft _advance wieder (a_net.after_step).
		net.wait()
		return
	if net != null and game.phase != AGame.Phase.GAME_OVER and net.watching(game.current):
		# Online: Ein Mitspieler an einem anderen Gerät ist dran. Der Host speichert auch zu Beginn seines Zugs.
		if game.phase == AGame.Phase.ROLL and saves():
			save_now(true)
		net.watch()
		return
	match game.phase:
		AGame.Phase.GAME_OVER:
			_show_over()
		AGame.Phase.ROLL:
			_start_roll()
		AGame.Phase.STORM:
			_start_storm()
		AGame.Phase.MAIN:
			if is_bot(game.current):
				mode = "bot"
				hud.set_hints(_kind(), "LB/RB: Zoom · +: Pause")
				_after(BOT_STEP * bot_delay, _bot_step)
			else:
				show_main()


## Mitte der Heimatinsel von Spieler p auf dem Brett.
func home_center(p: int) -> Vector3:
	var home := int(game.players[p].home)
	if home < 0 or home >= game.board.islands.size():
		return Vector3.INF
	var sum := Vector2.ZERO
	var n := 0
	for hi in game.board.islands[home].hexes:
		sum += game.board.hexes[hi].pos
		n += 1
	return Vector3(sum.x / n, 0.0, sum.y / n) if n > 0 else Vector3.INF


## Zugbeginn: Die Kamera fährt von selbst zur Heimatinsel des Spielers, der dran ist (Mattis 18.12.).
func _turn_camera() -> void:
	if instant() or game.phase == AGame.Phase.GAME_OVER:
		return
	var c := home_center(game.current)
	if c == Vector3.INF:
		return
	_zoom_before = -1.0
	_turn_home = c
	_turn_focus = _turn_rest(game.current, c)
	view.glide_to(_turn_focus, TURN_ZOOM, 0.0 if bool(settings.get("reduce_motion", false)) else 1.6)


## clear_focus für den Zugbeginn, je Spieler gemerkt: Solange sich weder Bild noch entdecktes Land ändern, kommt
## jede Runde derselbe Punkt heraus, und die Suche kostet im Browser mehrere ms genau im Bild des Zugwechsels.
func _turn_rest(p: int, c: Vector3) -> Vector3:
	var key := [c, game.board, int(game.players[p].home), panels_rect(), view.goal_key(), _foreign_fields(p)]
	var known: Array = _rest_known.get(p, [])
	if known.is_empty() or known[0] != key:
		known = [key, clear_focus(p, c)]
		_rest_known[p] = known
	return known[1]


## Spieler -> [Schlüssel, Punkt], siehe _turn_rest().
var _rest_known := {}


## Mitte der Heimatinsel und Ruhepunkt der Kamera seit dem letzten Zugbeginn (INF = keiner).
var _turn_home := Vector3.INF
var _turn_focus := Vector3.INF


## Schultertasten, solange die Kamera noch auf dem Zugbeginn-Punkt ruht: Der Ruhepunkt weicht auch in der neuen
## Zoomstufe den Spielertafeln aus (wie zu Zugbeginn). Verschoben, mit Auswahl oder nach einer anderen Fahrt: nichts.
func _reclear_focus() -> void:
	if _turn_home == Vector3.INF or view.home_focus != _turn_focus or not view.resting():
		return
	_turn_focus = clear_focus(game.current, _turn_home, view.zoom())
	view.home_focus = _turn_focus
	view.soften(0.0 if bool(settings.get("reduce_motion", false)) else 0.5)


## Fläche der Spielertafeln links oben (bis zur linken Leiste breit); leer, solange keine Tafel steht.
func panels_rect() -> Rect2:
	var panels := Rect2()
	for i in game.players.size():
		var r: Rect2 = hud.base.player_rect(i)
		if r.size != Vector2.ZERO:
			panels = r if panels.size == Vector2.ZERO else panels.merge(r)
	if panels.size == Vector2.ZERO:
		return panels
	return Rect2(0.0, 0.0, maxf(panels.end.x, AHud.LEFT_UI), panels.end.y)


## Zugbeginn-Fokus nahe der Heimatinsel, bei dem kein Feld einer anderen Insel halb unter den Spielertafeln
## hervorschaut oder mit einer Kante an ihre Unterkante stößt (ganz darunter oder ganz daneben ist ruhig).
## Die Heimatinsel bleibt ganz im freien Bereich. Gesucht wird auf einem Raster um die Inselmitte c; die nächste
## ruhige Lage gewinnt.
func clear_focus(p: int, c: Vector3, zoom_to := TURN_ZOOM) -> Vector3:
	var home: int = int(game.players[p].home) if p < game.players.size() else -1
	if panels_rect().size == Vector2.ZERO or home < 0 or home >= game.board.islands.size():
		return c
	var best := c
	var best_score := INF
	var best_nr := 0
	# Weg von c kostet wenig (bis zum Rasterrand 0,9), jedes halb verdeckte Feld 1, ein Heimatfeld am Bildrand 100.
	var per_step := 0.9 / (FOCUS_REACH * sqrt(2.0))
	var fields := _foreign_fields(p)
	# Von innen nach außen: Sobald der Weg allein mehr kostet als die beste Lage, ist Schluss.
	for spot in _focus_grid():
		var score := float(spot[0]) * per_step
		if score > best_score:
			break
		var f := c + Vector3(spot[2] * FOCUS_STEP, 0.0, spot[3] * FOCUS_STEP)
		var goal := view.goal_for(f, zoom_to)
		if goal.is_empty():
			return c
		# Etwas Luft am Limit, damit ein Gleichstand genau gezählt wird; dann gewinnt die kleinere Rasternummer.
		score += focus_trouble(p, goal, best_score - score + 0.5, fields)
		if score < best_score or (score == best_score and int(spot[1]) < best_nr):
			best_score = score
			best_nr = spot[1]
			best = f
	return best


## Raster von clear_focus, nach Abstand sortiert: [Abstand, Rasternummer, dx, dz].
static var _focus_spots: Array = []


static func _focus_grid() -> Array:
	if _focus_spots.is_empty():
		for dx in range(-FOCUS_REACH, FOCUS_REACH + 1):
			for dz in range(-FOCUS_REACH, FOCUS_REACH + 1):
				_focus_spots.append([Vector2(dx, dz).length(), _focus_spots.size(), dx, dz])
		_focus_spots.sort()
	return _focus_spots


## Wie unruhig die Kamera goal zu Zugbeginn von p ist: 100 je Heimatfeld, das nicht ganz im freien Bereich liegt
## oder unter den schwebenden Würfeln, 1 je fremdem Feld halb unter den Tafeln (panel_straddles). Hört auf, sobald
## limit erreicht ist. fields: _foreign_fields(p), wenn schon bekannt.
func focus_trouble(p: int, goal: Dictionary, limit := INF, fields: Variant = null) -> float:
	var size := view.view_size()
	var m: Array = view.fit_margins
	var free := Rect2(m[0], m[1], size.x - m[0] - m[2], size.y - m[1] - m[3])
	var dice := view.dice_hover_rect()
	var trouble := 0.0
	for hi in game.board.islands[int(game.players[p].home)].hexes:
		var pts := _hex_on_screen(hi, goal, 1.0)
		var r := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			r = r.expand(q)
		if not free.encloses(r) or dice.intersects(r):
			trouble += 100.0
		if trouble >= limit:
			return trouble
	return trouble + panel_straddles(p, goal, limit - trouble, fields).size()


## Felder, die unter den Tafeln stören können: sichtbares Land fremder Inseln. Felder im Nebel sieht man nicht, sie
## dürfen halb unter den Tafeln liegen.
func _foreign_fields(p: int) -> PackedInt32Array:
	var mine: Array = game.board.islands[int(game.players[p].home)].hexes
	var out := PackedInt32Array()
	for hi in game.board.hexes.size():
		if bool(game.board.hexes[hi].land) and game.visible.has(hi) and not mine.has(hi):
			out.append(hi)
	return out


## Sichtbare Landfelder fremder Inseln (nicht die von p), die im Bild liegen und die Tafeln, um TOUCH_GAP vergrößert, nur zum
## Teil überdecken: Sie schauen halb hervor oder stoßen mit einer Kante an die Tafelunterkante.
func panel_straddles(p: int, goal: Dictionary, limit := INF, fields: Variant = null) -> Array:
	var panels := panels_rect().grow(TOUCH_GAP)
	var screen := Rect2(Vector2.ZERO, view.view_size())
	var out: Array = []
	# Nur Felder, deren Mitte höchstens einen Eckradius neben dem Boden unter den Tafeln liegt, können hineinragen.
	var zone := view.ground_under(panels, goal).grow(SHORE_R + 0.01)
	for hi in (_foreign_fields(p) if fields == null else fields):
		var pos: Vector2 = game.board.hexes[hi].pos
		if not zone.has_point(pos) or view.clear_of_edge(Vector3(pos.x, 0.0, pos.y), SHORE_R, panels, goal):
			continue
		var inside := 0
		var seen := false
		for q in _hex_on_screen(hi, goal):
			seen = seen or screen.has_point(q)
			if panels.has_point(q):
				inside += 1
		if seen and inside > 0 and inside < 6:
			out.append(hi)
			if out.size() >= limit:
				break
	return out


## Bildpunkte der sechs Ecken von Feld hi für die Kamera goal, mit Strand bis zur Wasserlinie (Eckradius SHORE_R).
func _hex_on_screen(hi: int, goal: Dictionary, radius := SHORE_R) -> PackedVector2Array:
	var pos: Vector2 = game.board.hexes[hi].pos
	var corners := PackedVector3Array()
	for k in 6:
		var cp := pos + _corner_dirs[k] * radius
		corners.append(Vector3(cp.x, 0.0, cp.y))
	return view.project_goal_all(corners, goal)


## Die sechs Eckrichtungen eines Felds, einmal berechnet: clear_focus braucht sie zu Zugbeginn zehntausendfach.
static var _corner_dirs := PackedVector2Array(range(6).map(func(k: int) -> Vector2: return HexBoard.corner(Vector2.ZERO, k)))


func _start_roll() -> void:
	mode = "roll"
	_bar_last = ""
	_turn_camera()
	# Zu Beginn jedes Zugs von selbst speichern.
	if saves():
		save_now(true)
	# Zugwechsel wie im klassischen Spiel: Computer mit kurzem Farbband und leisem Klacken, Menschen mit Glocke.
	# Sitzen mehrere Menschen am Tisch, wartet das Abdeckbild auf A des Spielers, der dran ist.
	var p := game.current
	if is_bot(p):
		if not instant():
			hud.base.show_turn(p, TURN_BAND * bot_delay)
		Audio.play("end_turn", -10.0)
	else:
		Audio.play("your_turn", -6.0)
		if not instant() and _humans() > 1:
			_cover()
			return
		if _show_since(p):
			return
	_await_roll()


## Vor dem eigenen Wurf: Tafel „Seit deinem Zug“, wenn seit dem letzten eigenen Zug etwas passiert ist; true = offen.
func _show_since(p: int) -> bool:
	if instant() or not _since.has(p) or _since[p].shown:
		return false
	var data: Dictionary = _since[p].board(game)
	if data.is_empty():
		return false
	mode = "summary"
	hud.base.hide_overlay()
	hud.set_info("")
	hud.base.show_summary(data, _kind(), AHud.good_icon)
	# Die Tafel trägt „Weiter“ selbst; unten steht nur, was sie nicht zeigt.
	hud.set_hints(_kind(), "+: Pause")
	return true


func _since_done() -> void:
	_since[game.current].shown = true
	hud.base.hide_summary()
	_await_roll()


func _humans() -> int:
	return range(seats.size()).filter(_is_local).size()


## Sofa: mehrere Menschen an diesem Rechner.
func sofa() -> bool:
	return _humans() >= 2


## Wappen vor der Tastenzeile: auf dem Sofa der Mensch, der gerade gefragt ist (sonst keins).
func _hint_owner() -> Dictionary:
	if game == null or vm == null or not sofa():
		return {}
	var p := _acting()
	if not _is_local(p):
		return {}
	return {"people": str(vm.players[p].people_id), "color": color_of(p)}


## Abdeckbild „… ist am Zug“ (Übergabe zwischen Menschen), bis der Spieler A drückt.
func _cover() -> void:
	mode = "cover"
	var p := game.current
	hud.set_info("")
	hud.set_hints(_kind(), "")
	hud.base.show_overlay(player_name(p), "ist am Zug", "", color_of(p), str(vm.players[p].people_id))
	hud.base.overlay_keys(_kind(), "A: weiter")


func _await_roll() -> void:
	hud.base.hide_overlay()
	_ask_roll()


func _ask_roll() -> void:
	mode = "roll"
	if not instant():
		view.await_dice()
	if is_bot(game.current):
		hud.set_info("")
		hud.set_hints(_kind(), "LB/RB: Zoom · +: Pause")
		_after(BOT_THROW_WAIT * bot_delay, _throw)
	else:
		# Aufforderung an den Würfeln, wie im klassischen Spiel.
		hud.set_info("")
		if not instant():
			var dev := int(seats[game.current].device)
			_hand.view = view
			_hand.cfg = game.cfg.get("dice", {})
			_hand.drop()
			_hand.start_shake(dev)
			hud.base.show_dice_call(DiceInput.roll_call(dev, _hand.can_shake(), _kind()), view.dice_call_pos, _kind())
		hud.set_hints(_kind(), "A: würfeln · LB/RB: Zoom · +: Pause")


## force (0..1, Halten der Taste): nur die Flugbahn, das Ergebnis bleibt Zufall.
func _throw(force := 0.0) -> void:
	_hand.drop()
	if mode != "roll":
		return
	if net_client != null:
		# Online als Gast würfelt der Host: Die Würfel wackeln sofort, seine Augen kommen mit der Antwort (a_net).
		_hand.stop_shake()
		hud.base.hide_dice_call()
		if not net.roll():
			Audio.play("not_allowed", -8.0)
			_start_roll()
		return
	mode = "dice"
	_hand.stop_shake()
	hud.base.hide_dice_call()
	hud.set_info("")
	_throwing = game.dice.duplicate() if net_client != null else game.draw_dice()
	if instant():
		_land()
		return
	Audio.play_dice_shake()
	view.throw_dice(_throwing[0], _throwing[1], throw_speed(), force)


## Wurftempo: Computer werfen schneller als Menschen, nie abhängig von der Spielgeschwindigkeit
## (Mattis 23.12.2026: Würfel immer gleich schnell; online werfen Host und Gast dadurch gleich lang).
func throw_speed() -> float:
	return minf(BOT_THROW_SPEED if is_bot(game.current) else 1.0, THROW_MAX)


func _land() -> void:
	if mode != "dice":
		return
	mode = "yield"
	if net != null and (net_client != null or net.holding()):
		# Online: Der Wurf ist am Host schon gewertet; jetzt erscheint, was er gebracht hat.
		net.release()
	else:
		_yield_marks = 0
		game.roll_with(_throwing[0], _throwing[1])
	hud.refresh()
	if game.phase == AGame.Phase.STORM:
		_advance()
		return
	hud.set_hints(_kind(), "A: weiter · LB/RB: Zoom · +: Pause")
	_after(_yield_wait(), _advance)


## Pause nach dem Wurf bis zum Weiterspielen. Den eigenen Ertrag liest der Mensch: nie kürzer als bei „Normal“.
## Ein Computer wartet nur den Flug der Marken ab; ohne Marke (oder online, Zahl unbekannt) gilt die volle Zeit bzw.
## nur die kurze Lesezeit der Augen.
func _yield_wait() -> float:
	if instant():
		return 0.0
	var marks := _yield_marks
	_yield_marks = -1
	if marks == 0:
		return YIELD_QUIET * (bot_delay if is_bot(game.current) else Tempo.read_scale())
	if not is_bot(game.current):
		return YIELD_SECONDS * Tempo.read_scale()
	if marks < 0:
		return YIELD_SECONDS * bot_delay
	return minf(YIELD_BOT + YIELD_STAGGER * (marks - 1), YIELD_SECONDS) * bot_delay


func _start_storm() -> void:
	var p := game.current
	if is_bot(p):
		mode = "bot"
		hud.set_info("")
		_after(BOT_BUILD * bot_delay, _bot_storm)
		return
	var ids := game.storm_targets()
	# Danach zurück zur Ansicht, die der Spieler vorher hatte.
	_zoom_before = view.zoom()
	_pan_before = view.pan()
	# Aufforderung kurz als Band oben, wie im klassischen Spiel; keine stehende Zeile.
	if not instant():
		hud.base.cue("Versetze den Sturm.", p)
	pick_board("hex", ids, "", func(hi: int):
		_pick_islands = []
		hud.base.hide_cue()
		_restore_zoom()
		_soft_camera()
		game.move_storm(hi)
		_advance())
	_pick_islands = _storm_islands(ids)
	hud.set_hints(_kind(), "A: wählen · LB/RB: nächste Insel · +: Pause")
	# Start auf dem nächsten Land neben dem jetzigen Sturm, nie auf der eigenen Heimatinsel.
	var home := int(game.players[p].home)
	_select_storm(_nearest(ids.filter(func(hi): return int(game.board.hexes[hi].island) != home), game.board.hexes[game.storm_hex].pos))


## Wählbare Felder je Insel, im Uhrzeigersinn um die Kartenmitte, die Hauptinsel zuerst.
func _storm_islands(ids: Array) -> Array:
	var by := {}
	for hi in ids:
		var island := int(game.board.hexes[hi].island)
		if island >= 0:
			by.get_or_add(island, []).append(hi)
	var order: Array = by.keys()
	var key := func(island: int) -> float:
		var isl: Dictionary = game.board.islands[island]
		return -10.0 if isl.kind == "main" else _island_center(island).angle()
	order.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return order.map(func(island): return by[island])


func _island_center(island: int) -> Vector2:
	var sum := Vector2.ZERO
	for hi in game.board.islands[island].hexes:
		sum += game.board.hexes[hi].pos
	return sum / game.board.islands[island].hexes.size()


func _nearest(ids: Array, pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	for hi in ids:
		var d: float = game.board.hexes[hi].pos.distance_to(pos)
		if d < best_d:
			best_d = d
			best = hi
	return best


func _soft_camera() -> void:
	if not bool(settings.get("reduce_motion", false)):
		view.soften(0.9)


func _select_storm(hi: int) -> void:
	_soft_camera()
	_sel = hi
	view.set_selected(hi)


## Schultertasten in der Sturmwahl: zur nächsten Insel (Mitte).
func _jump_island(step: int) -> void:
	var at := -1
	for i in _pick_islands.size():
		if _pick_islands[i].has(_sel):
			at = i
	var list: Array = _pick_islands[wrapi(at + step, 0, _pick_islands.size())]
	_select_storm(_nearest(list, _island_center(int(game.board.hexes[list[0]].island))))


## Ein Computer versetzt den Sturm. Liegt das Zielfeld nicht im Bild, fährt die Kamera weich hin und danach genau
## zurück zur Ansicht des Spielers („Bewegung reduzieren“: ohne Fahrt, nur Hin- und Rücksprung).
func _bot_storm() -> void:
	if mode != "bot" or game.phase != AGame.Phase.STORM:
		return
	bot.set_levels_from_seats(seats)
	bot.step(game)
	hud.set_info("")
	var h: Dictionary = game.board.hexes[game.storm_hex]
	var at := Vector3(h.pos.x, 0.0, h.pos.y)
	if instant() or game.phase == AGame.Phase.GAME_OVER or _in_view(at):
		_advance()
		return
	var calm := bool(settings.get("reduce_motion", false))
	var zoom_back := view.zoom()
	var pan_back := view.pan()
	var focus_back: Vector3 = view.home_focus
	_refresh()
	view.glide_to(at, minf(zoom_back, STORM_LOOK_ZOOM), 0.0 if calm else STORM_GLIDE)
	_after((STORM_GLIDE + STORM_LOOK) * maxf(bot_delay, 0.6), func():
		if focus_back == Vector3.INF:
			view.home_focus = Vector3.INF
			view.zoom_by(zoom_back - view.zoom())
			if not calm:
				view.soften(STORM_GLIDE)
		else:
			view.glide_to(focus_back, zoom_back, 0.0 if calm else STORM_GLIDE)
		view.set_pan(pan_back)
		_after((0.0 if calm else STORM_GLIDE * 0.6) * maxf(bot_delay, 0.6), _advance))


## Liegt der Brettpunkt im freien Bildbereich (nicht unter Spielertafeln, Protokoll oder Leiste)?
func _in_view(at: Vector3) -> bool:
	var size := get_viewport().get_visible_rect().size
	var px := _world_px(at)
	var inset := UITheme.hud_inset(size)
	return px.x > AHud.LEFT_UI + inset + 30.0 and px.x < size.x - inset - 60.0 and px.y > 70.0 and px.y < size.y - 170.0


func _bot_step() -> void:
	if mode != "bot" or game.phase != AGame.Phase.MAIN:
		return
	var seen := game.visible.size()
	# Stufen je Schritt aus den Plätzen: auch nach „Computer übernimmt“ oder einem geladenen Stand aktuell.
	bot.set_levels_from_seats(seats)
	if not instant():
		# Im Spieltempo rechnet der Computer auf einer Kopie im Arbeitsthread, das Bild läuft weiter (bis zu
		# 13 ms je Schritt). Sofort-Modus (Tests, Simulation) bleibt direkt.
		_thinker.start(bot, game)
		_think = {"game": game, "token": _token, "seen": seen}
		return
	_bot_stepped(bot.step(game), seen)


## Fertig gedachten Schritt ausführen, sobald er da ist und nichts anderes dazwischengekommen ist.
func _bot_think_poll() -> void:
	if not _thinker.done() or is_paused():
		return
	if mode != "bot" or game == null or game != _think.get("game") or _token != int(_think.get("token", -1)) \
			or game.phase != AGame.Phase.MAIN:
		_thinker.cancel()
		return
	if _thinker.stale():
		_thinker.start(bot, game)
		return
	_bot_stepped(_thinker.finish(game), int(_think.seen))


func _bot_stepped(what: String, seen: int) -> void:
	if what == "end" or what == "over" or game.phase != AGame.Phase.MAIN:
		_advance()
		return
	if game.visible.size() != seen and not instant():
		# Der Computer hat Land entdeckt: Überlegen und Ziehen liefen in diesem Bild, Karte und Nebel folgen im
		# nächsten, damit kein Bild beides trägt.
		await get_tree().process_frame
		if mode != "bot":
			return
	_refresh()
	var slow := what != "trade" and what != "assign" and what != "craft"
	_after((BOT_BUILD if slow else BOT_STEP) * bot_delay, _bot_step)


func show_main() -> void:
	mode = "main"
	_look = false
	_map_site = false
	view.set_targets("", [], Color.WHITE)
	bar.close()
	_leave_field()
	_restore_zoom()
	_refresh()
	hud.set_info("")
	# Tastenhinweise unter der Leiste, wie im klassischen Spiel.
	hud.set_hints(_kind(), KeyHints.for_round("Links/Rechts: Aktion wählen · A: ausführen · LB/RB: Zoom · +: Pause", game.round_no), true)
	bar.open(_main_actions(), _bar_last, [game.builds_left, maxi(int(game.rules.get("builds_per_turn", 3)), game.builds_left)], _kind(),
		{"have": int(game.players[game.current].stock[AGame.ASHLAR]), "why": game.extra_build_block(game.current)}, game.current)


## Alles, was im eigenen Zug geht, immer dieselben Kacheln in derselben Reihenfolge: bauen, Werkbank, handeln, beenden.
func _main_actions() -> Array:
	var p := game.current
	var people := str(game.players[p].people)
	var shops := game.workshops_of(p).size()
	# Herstellen ist nicht begrenzt: Die Marke nennt, wie oft das Lager es gerade hergibt.
	var free := game.crafts_possible(p)
	return builder.items() + [
		{"id": "craft", "text": "Werkbank", "picture": AActionBar.picture(people, "craft"), "enabled": shops > 0,
			"reason": "" if shops > 0 else "erst Werkstatt bauen", "badge": str(free) if free > 0 else ""},
		{"id": "trade", "text": "Handeln", "picture": AActionBar.picture(people, "trade"),
			"badge": "%d:1 ×%d" % [game.bank_rate(p), game.merchant_left] if game.merchant_left > 0 else "", "badge_kind": "trader"},
		{"id": "end", "text": "Zug beenden", "icon": "sanduhr", "primary": true},
	]


## 1 Quader gegen eine Bauaktion mehr (Knopf neben den Bauaktionen über der Leiste).
func _extra_build() -> void:
	if not game.extra_build(game.current):
		Audio.play("not_allowed", -8.0)
		return
	_bar_last = bar.current()
	_refresh()
	show_main()


func _do_action(id: String) -> void:
	_bar_last = id
	match id:
		"craft":
			# Eine Meldung von eben läge sonst quer über Werkbank oder Handel.
			hud.base.hide_toast()
			open_workbench()
		"trade":
			hud.base.hide_toast()
			trade.open()
		"end":
			_restore_zoom()
			game.end_turn()
			_advance()
		_:
			builder.choose({"id": id})


# ---------------------------------------------------------------- Werkbank

## Öffnet die Werkbank des aktiven Spielers.
func open_workbench() -> void:
	if game.workshops_of(game.current).is_empty():
		Audio.play("not_allowed", -8.0)
		return
	mode = "craft"
	_map_shop = {}
	# Die Würfel-Aufforderung gehört zum Wurf; über der offenen Werkbank steht sie nie.
	hud.base.hide_dice_call()
	view.set_targets("", [], Color.WHITE)
	bar.close()
	_leave_field()
	hud.set_hints(_kind(), "")
	Audio.play("ui_confirm")
	workbench.open(game, game.current, _kind())


func _workbench_changed() -> void:
	if mode != "craft":
		return
	extras.sync()
	hud.refresh()


## Eigene Werkstatt des aktiven Spielers nahe am Zeiger: {hex, slot} oder {}.
func _shop_at(pos: Vector2) -> Dictionary:
	var best := {}
	# Das Monument steht mitten zwischen den Werkstätten: Was dem Zeiger näher ist, gewinnt.
	var best_d := minf(44.0, _site_dist(pos))
	for w in game.workshops_of(game.current):
		var d := _world_px(extras.slot_pos(int(w.hex), int(w.slot)) + Vector3(0, 0.2, 0)).distance_to(pos)
		if d < best_d:
			best_d = d
			best = {"hex": int(w.hex), "slot": int(w.slot)}
	return best


## Liegt der Zeiger auf der Monument-Baustelle des aktiven Spielers?
func _site_at(pos: Vector2) -> bool:
	return _site_dist(pos) < INF


## Abstand des Zeigers zur Mitte der Baustelle in Bildpunkten; INF, wenn er nicht auf ihr liegt.
func _site_dist(pos: Vector2) -> float:
	var at := extras.monument_pos(game.current) + Vector3(0, 0.3, 0)
	var px := _world_px(at)
	var d := px.distance_to(pos)
	return d if d < maxf(30.0, _world_px(at + Vector3(0.45, 0, 0)).distance_to(px)) else INF


# ---------------------------------------------------------------- Auswahl auf der Karte

## info (nur Feldwahl): siehe _pick_info; seine gesperrten Felder kommen zu den wählbaren ids dazu.
func pick_board(kind: String, ids: Array, prompt: String, on_pick: Callable, on_back := Callable(), info := {}) -> void:
	mode = "pick"
	_look = false
	bar.close()
	_leave_field()
	# Automatische Kamerafahrt: näher heran, die Kamera folgt dann der Auswahl.
	if view.zoom() > PICK_ZOOM + 0.04:
		if _zoom_before < 0.0:
			_zoom_before = view.zoom()
			_pan_before = view.pan()
		view.zoom_by(PICK_ZOOM - view.zoom())
	_pick_islands = []
	_pick_kind = kind
	_pick_info = info
	_pick_prompt = prompt
	var blocked: Array = info.keys().filter(func(id): return bool(info[id].blocked))
	_pick_ids = ids + blocked.filter(func(id): return not ids.has(id))
	_pick_fn = on_pick
	_pick_back = on_back
	_nav.reset()
	hud.set_info(prompt)
	hud.set_hints(_kind(), "A: wählen · X: nächster Platz · B: zurück · LB/RB: Zoom" if on_back.is_valid() else "A: wählen · LB/RB: Zoom · +: Pause", true)
	view.set_targets(kind, _pick_ids, vm.players[game.current].color(), blocked)
	var marks: Array = []
	for id in info:
		if not info[id].has("used"):
			continue
		var h: Dictionary = game.board.hexes[id]
		marks.append({"pos": Vector3(h.pos.x, 0.3, h.pos.y + 0.62), "used": info[id].used, "total": info[id].total, "blocked": info[id].blocked})
	_marks.show_items(marks)
	_sel = view.step_selection(kind, ids, -1, Vector2.ZERO) if not ids.is_empty() else -1
	view.set_selected(_sel)
	_pick_note()
	if ids.is_empty() and on_back.is_valid():
		on_back.call()


## Feld-Cursor (Controller/Tastatur im eigenen Zug): die Feldwahl "pick" über alle sichtbaren Felder. A öffnet die
## Karte des Felds (a_explain.gd, wie Klick/Tipp), X baut aus, B schließt die Karte, dann den Cursor.
var _look := false


func looking() -> bool:
	return _look and mode == "pick"


## Taste Feld-Cursor (Tastatur F, linker Stickdruck): ein- und ausschalten. false, wenn es gerade nichts zu tun gibt.
func toggle_look(device: int) -> bool:
	if looking():
		if not _owns(device):
			return false
		_look_exit()
		return true
	if mode != "main" or not _owns(device) or is_paused() or hud.base.is_history_open() or explain.is_open():
		return false
	var ids: Array = game.visible.keys()
	if ids.is_empty():
		return false
	pick_board("hex", ids, "Feld ansehen", _look_open, _look_exit)
	_look = true
	_look_device = device
	hud.set_hints(_kind(), "A: Karte des Felds · B: zurück · LB/RB: Zoom", true)
	Audio.play("ui_confirm", -6.0)
	return true


var _look_device := InputRouter.KEYBOARD


## X auf der offenen Karte: Feld ausbauen (derselbe Weg wie Klick), danach bleibt der Cursor auf dem Feld.
func _look_upgrade() -> void:
	var hi := _sel
	if not explain.upgrade():
		return
	explain.close()
	if mode == "main" and toggle_look(_look_device):
		_sel = hi
		view.set_selected(_sel)
		_look_open(hi)


func _look_exit() -> void:
	explain.close()
	_look = false
	_marks.show_items([])
	show_main()


## A auf einem Feld: seine Karte (wie Klick/Tipp); der Cursor bleibt sichtbar und führt die offene Karte weiter.
func _look_open(hi: int) -> void:
	explain.open_target(explain._field_target(hi), _look_device)
	view.set_targets("hex", _pick_ids, vm.players[game.current].color(), [])
	view.set_selected(_sel)
	hud.set_hints(_kind(), "Links/Rechts: Feld · X: ausbauen · B: Karte zu", true)


## Cursor weitergewandert: eine offene Karte zeigt das neue Feld.
func _look_moved() -> void:
	if explain.is_open():
		explain.open_target(explain._field_target(_sel), _look_device)


## Infozeile der Feldwahl: Aufforderung und Belegung des gewählten Felds, bei gesperrten Feldern der Grund.
func _pick_note() -> void:
	if not _pick_info.has(_sel):
		hud.set_info(_pick_prompt)
	elif bool(_pick_info[_sel].blocked):
		hud.set_info(_pick_info[_sel].text)
	else:
		hud.set_info("%s  ·  %s" % [tr(_pick_prompt), _pick_info[_sel].text])


## Am Rand (kein Ziel in dieser Richtung) springt der Cursor zum nächsten Ziel, das per Richtung sonst nie
## erreichbar wäre. Bei fast jeder Lage gibt es keines; dann bleibt er stehen.
static func lost_target(v: BoardView, kind: String, ids: Array, from: int) -> int:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for dir in BoardNav.DIRS.values():
			var next: int = v.step_selection(kind, ids, at, dir)
			if not seen.has(next):
				seen[next] = true
				todo.append(next)
	var best := from
	var best_d := INF
	for id in ids:
		var d := v.nav_pos(kind, int(id)).distance_to(v.nav_pos(kind, from))
		if not seen.has(int(id)) and d < best_d:
			best_d = d
			best = int(id)
	return best


func _pick_input(cmd: StringName, device: int) -> void:
	if BoardNav.is_dir(cmd):
		var vec := InputRouter.nav_vector(device, cmd)
		var edge: bool = _sel >= 0 and view.step_selection(_pick_kind, _pick_ids, _sel, vec) == _sel
		_sel = _nav.step(view, _pick_kind, _pick_ids, _sel, device, vec)
		if edge:
			_sel = lost_target(view, _pick_kind, _pick_ids, _sel)
		view.set_selected(_sel)
		_pick_note()
		if _look:
			_look_moved()
	elif cmd == &"x":
		_sel = view.cycle_selection(_pick_kind, _pick_ids, _sel)
		view.set_selected(_sel)
		_pick_note()
		if _look:
			_look_moved()
	elif cmd == &"accept" and _sel >= 0:
		if _pick_info.has(_sel) and bool(_pick_info[_sel].blocked) and not _pick_info[_sel].has("open"):
			Audio.play("not_allowed", -8.0)
			return
		var fn := _pick_fn
		_marks.show_items([])
		view.set_targets("", [], Color.WHITE)
		fn.call(_sel)
	elif cmd == &"back" and _pick_back.is_valid():
		_marks.show_items([])
		view.set_targets("", [], Color.WHITE)
		_pick_back.call()


# ---------------------------------------------------------------- Liste, Feld-Ansicht und Bauplätze

func color_of(p: int) -> Color:
	return vm.players[p].color()


## Nach jedem Bau: Karte und HUD abgleichen; bei Spielende weiter zur Siegtafel.
func after_build() -> void:
	_refresh()
	if game.phase != AGame.Phase.MAIN:
		_advance()


func _restore_zoom() -> void:
	if _zoom_before >= 0.0:
		view.zoom_by(_zoom_before - view.zoom())
		view.set_pan(_pan_before)
		view.set_focus(Vector3.INF)
		_zoom_before = -1.0


## Feld-Ansicht: zeigt die Bauplätze von Feld hi; ids sind die wählbaren Plätze, ghost(slot) liefert die Vorschau.
## allowed(slot) = false: ansehen ja, bestätigen nein. text(slot) ersetzt den Hinweis je Auswahl.
func pick_slot(hi: int, ids: Array, prompt: String, ghost: Callable, on_pick: Callable, on_back: Callable, allowed := Callable(), text := Callable()) -> void:
	if ids.is_empty():
		on_back.call()
		return
	mode = "slot"
	_slot_hex = hi
	_slot_ids = ids
	_slot_i = 0
	_slot_ghost = ghost
	_slot_allowed = allowed
	_slot_text = text
	_pick_fn = on_pick
	_pick_back = on_back
	view.set_targets("", [], Color.WHITE)
	if pointer != null:
		pointer.point("hex", hi)
	bar.close()
	hud.set_info(prompt)
	hud.set_hints(_kind(), KeyHints.SUB_BAR, true)
	_enter_field(hi)
	extras.show_pads(hi, game.current)
	_slot_update()


func _slot_update() -> void:
	var id: int = _slot_ids[_slot_i]
	extras.select_pad(_slot_hex, id, _slot_ghost.call(id) if _slot_ghost.is_valid() else null)
	if _slot_text.is_valid():
		hud.set_info(str(_slot_text.call(id)))


func _slot_input(cmd: StringName) -> void:
	match cmd:
		&"left", &"up":
			_slot_i = wrapi(_slot_i - 1, 0, _slot_ids.size())
			_slot_update()
		&"right", &"down", &"x":
			_slot_i = wrapi(_slot_i + 1, 0, _slot_ids.size())
			_slot_update()
		&"accept":
			var fn := _pick_fn
			var id: int = _slot_ids[_slot_i]
			if _slot_allowed.is_valid() and not _slot_allowed.call(id):
				Audio.play("not_allowed", -8.0)
				return
			extras.show_pads(-1)
			fn.call(id)
		&"back":
			_leave_field()
			_pick_back.call()


func _enter_field(hi: int) -> void:
	var h: Dictionary = game.board.hexes[hi]
	_goal_t = Vector3(h.pos.x, 0.2, h.pos.y)
	_goal_p = _goal_t + BoardView.CAMERA_DIR.normalized() * 6.4
	if _field_hex < 0:
		var cam := view.camera()
		var goal: Dictionary = view.camera_goal()
		_cam_p = cam.global_position if cam != null and cam.is_inside_tree() else _goal_p
		_cam_t = goal.get("target", _goal_t)
	if bool(settings.get("reduce_motion", false)) or instant():
		_cam_p = _goal_p
		_cam_t = _goal_t
	_field_hex = hi


func _leave_field() -> void:
	if extras != null:
		extras.show_pads(-1)
	if _field_hex < 0:
		return
	_field_hex = -1
	view.cam_override = {}


func _process(delta: float) -> void:
	ASave.advance()
	if _thinker.busy():
		_bot_think_poll()
	if net != null and game != null and hud != null:
		net.tick()
	# Aussetzer der Verbindung: Die Meldung bleibt, bis er vorbei ist.
	if _stall_text != "" and hud != null and not hud.base._toast.visible:
		hud.toast(_stall_text, 4.0)
	if pointer != null:
		pointer.tick()
	# Würfel in der Hand schütteln; zu lange gehalten oder Controller geschüttelt: werfen.
	var f := _hand.tick(delta, game != null and mode == "roll" and not is_paused() and not is_bot(game.current))
	if f >= 0.0:
		_throw(f)
	if hud != null:
		# Unter der Werkbank ruhen die Ertragsschilder und zeigen sich danach zu Ende.
		hud.gains.visible = mode != "craft"
	if hud != null and game != null and not is_paused() and mode != "craft":
		hud.tick_gains(delta, float(game.cfg.get("display", {}).get("read_fade", 0.3)))
	if explain != null:
		explain.update(delta)
		hud.base.show_explain_hint(not explain.current(_hint_device()).is_empty())
	if extras != null:
		# Baustelle und Monument-Kachel gehören zusammen: Ist eine gewählt, leuchtet der Ring auf der Karte.
		extras.sites.mark(game.current if mode == "main" and (_map_site or bar.current() == "monument") else -1)
		extras.sounds.quiet = is_paused()
	if _field_hex < 0 or view == null:
		return
	var k := 1.0 - exp(-delta * 7.0 * Tempo.rate())
	_cam_p = _cam_p.lerp(_goal_p, k)
	_cam_t = _cam_t.lerp(_goal_t, k)
	view.cam_override = {"position": _cam_p, "target": _cam_t}


# ---------------------------------------------------------------- Anleitung

## Hotkey (F1 / Controller Y): Anleitung über der aktuellen Ansicht öffnen, dieselbe Taste (oder A/B) schließt
## sie wieder an derselben Stelle. true, wenn die Taste hier etwas bewirkt hat.
func _toggle_help() -> bool:
	if mode == "help":
		hud.hide_help()
		_help_back.call()
		return true
	if not ["main", "list", "pick", "slot"].has(mode):
		return false
	var back_mode := mode
	_help_back = func() -> void: mode = back_mode
	mode = "help"
	hud.show_help(_rules_columns(), _kind())
	return true


## Regeltafel für F1 und die Pause, mit den Bildern des Volks, das am Zug ist.
func _rules_columns() -> Array:
	return ARules.columns(game, str(game.players[game.current].people))


# ---------------------------------------------------------------- Handel

## Kurs des Handelshafens als Text, etwa „3:1 beliebig“ oder „2:1 für Holz“.
func port_text() -> String:
	var tp: Dictionary = game.board.trade_port
	if tp.is_empty():
		return ""
	if int(tp.resource) < 0:
		return tr("%d:1 beliebig") % int(tp.rate)
	return tr("%d:1 für %s") % [int(tp.rate), tr(AGame.NAMES[int(tp.resource)])]


# ---------------------------------------------------------------- Ereignisse des Regelkerns

## Ereignis des Regelkerns; online wartet es, solange ein Wurf noch fliegt (a_net.gd).
func _on_game_event(kind: String, d: Dictionary) -> void:
	if net == null or not net.hold(kind, d):
		_on_event(kind, d)


func _on_event(kind: String, d: Dictionary) -> void:
	for p in _since:
		_since[p].note(kind, d, game)
	if kind == "turn_ended" and _since.has(int(d.player)):
		_since[int(d.player)].begin(game, int(d.player))
	if kind == "rolled":
		_stats.rolls[clampi(int(d.sum), 0, 12)] += 1
	var gains := AGains.of(game, kind, d)
	if kind in AGains.FREE:
		for e in gains:
			_stats.gained[int(e.player)] += AGame.total(e.stock)
	_collect_gains(kind, gains)
	var entry := ALog.line(game, kind, d, shown_name, self)
	if not entry.is_empty():
		hud.base.add_log(entry.text, int(entry.player), game.turn, entry.kind)
	for row in ALog.gain_rows(kind, gains, shown_name, self):
		hud.base.add_log(row.text, int(d.get("player", -1)), game.turn, kind, row.tally)
	if kind == "yield":
		var storm := ALog.storm_row(d, shown_name, self)
		if not storm.is_empty():
			hud.base.add_log(storm.text, -1, game.turn, kind, storm.tally)
	match kind:
		"yield":
			_show_yield(d)
		"storm_pending":
			Audio.play_storm_sting()
			if not instant():
				hud.base.banner("Sturm! Eine 7", "", Fx.STORM_CLOTH, "sturm", -1, Fx.BANNER_HOLD, 0.24)
		"storm_moved":
			hud.base.hide_cue()
			Audio.play("storm")
		"merchant":
			merchant.sync()
			Audio.play("merchant", -9.0 if _is_other(int(d.player)) else -3.0)
			if _is_other(int(d.player)):
				hud.show_trader(tr("Pasch! Der Händler ist bei %s.") % shown_name(int(d.player)), 1.8, int(d.player))
			else:
				hud.show_trader(tr("Pasch! Der Händler ist da: %d Tausche zum Kurs %d:1") % [int(d.trades), int(game.rules.get("merchant_rate", 2))], 4.0, int(d.player), int(d.trades))
		"extra_build":
			Audio.play("bonus")
		"bank_trade":
			Audio.play_trade()
			hud.fly_trade(int(d.player), -1, range(int(d.rate)).map(func(_i): return int(d.give)), [int(d.get)])
		"player_trade":
			Audio.play_trade()
			hud.fly_trade(int(d.player), int(d.other), _units(d.give), _units(d.get))
		"built":
			_show_built(d)
		"crafted":
			_show_crafted(d)
		"revealed":
			if bool(d.get("port", false)):
				hud.toast(I18n.fill("%s entdeckt den Handelshafen der Hauptinsel (%s).", [shown_name(int(d.player)), port_text()]))
				Audio.play("bonus")
			elif not (d.get("islands", []) as Array).is_empty():
				Audio.play("bonus")
		"game_over":
			if int(d.winner) >= 0:
				Audio.play("win")


## Mengen je Gut als Liste einzelner Karten.
func _units(amounts: Array) -> Array:
	var out: Array = []
	for i in amounts.size():
		for n in int(amounts[i]):
			out.append(i)
	return out


## Alles, was im selben Bild ankommt (Wurf, Fleiß, Schiffe), steht zusammen auf einem Schild: genau der Zuwachs im Lager.
## Tausch und Herstellung zeigen sich selbst; hier steht davon nur, was verfallen ist.
func _collect_gains(kind: String, gains: Array) -> void:
	if instant() or gains.is_empty():
		return
	for e in gains:
		var sum := _fresh_of(int(e.player))
		if kind in AGains.FREE:
			# Posten und Fleiß stehen in eigener Zeile mit ihrem Namen, nicht beim Wurf.
			var plain: Array = e.stock.duplicate()
			for key in e.extra:
				AGains._add(AGains._harbor(sum.extra, key), e.extra[key])
				for i in plain.size():
					plain[i] -= int(e.extra[key][i])
			AGains._add(sum.stock, plain)
		AGains._add(sum.lost, e.lost)
		for key in ["harbor", "harbor_lost"]:
			for island in e[key]:
				AGains._add(AGains._harbor(sum[key], island), e[key][island])


func _fresh_of(p: int) -> Dictionary:
	if _fresh.is_empty():
		_flush_gains.call_deferred()
	if not _fresh.has(p):
		_fresh[p] = {"stock": AGame.empty(), "lost": AGame.empty(), "harbor": {}, "harbor_lost": {}, "extra": {}}
	return _fresh[p]


func _flush_gains() -> void:
	var read := float(game.cfg.get("display", {}).get("read_seconds", 3.0)) * Tempo.read_scale()
	for p in _fresh:
		var sum: Dictionary = _fresh[p]
		var extra_n := 0
		for key in sum.extra:
			extra_n += AGame.total(sum.extra[key])
		if AGame.total(sum.stock) + AGame.total(sum.lost) + extra_n > 0:
			hud.show_gain(p, sum.stock, sum.lost, read, -1, Callable(), sum.extra)
		for island in sum.harbor:
			# Auch am eigenen Hafen: „+n“, was gerade dazukam (A-05); die dauerhafte Marke rückt dafür beiseite.
			if AGame.total(sum.harbor[island]) + AGame.total(sum.harbor_lost[island]) > 0:
				hud.show_gain(p, sum.harbor[island], sum.harbor_lost[island], read, island, _harbor_px.bind(p, island))
	_fresh.clear()


## Bildpunkt neben dem Hafen von Spieler p auf einer fremden Insel (ohne Hafen dort: neben dem Dorf); INF = nicht im Bild.
func _harbor_px(p: int, island: int) -> Vector2:
	var spot := -1
	for v in game.villages_of(p):
		if game.board.vertex_island[v] == island and (spot < 0 or game.harbor[v]):
			spot = v
	var px := _world_px(extras.vertex_pos(spot)) if spot >= 0 else Vector2.INF
	# Nur am Hafen selbst: Am Bildrand oder bei den Spielertafeln sähe es aus, als gehörte es dorthin.
	var area := get_viewport().get_visible_rect()
	var inset := UITheme.hud_inset(area.size)
	var free := area.grow_side(SIDE_LEFT, -AHud.LEFT_UI - inset).grow_side(SIDE_RIGHT, -inset)
	return px + Vector2(26, 0) if free.has_point(px) else Vector2.INF


func _show_yield(d: Dictionary) -> void:
	var gains: Array = d.get("gains", [])
	if (gains.is_empty() and d.get("blocked", []).is_empty()) or instant():
		return
	var shown := 0
	for g in gains:
		var hi := int(g.get("hex", -1))
		var n := int(g.get("kept", g.get("n", 0)))
		if hi < 0 or n <= 0 or not game.visible.has(hi):
			continue
		var s := int(g.get("slot", AGame.CENTER_SLOT))
		var pos := extras.slot_pos(hi, s if s >= 0 else AGame.CENTER_SLOT) + Vector3(0, 0.25, 0)
		# Zur Tafel fliegt nur, was auch dort ankommt; was im fremden Hafen wartet, fliegt zu diesem Hafen (A-05).
		var to := Vector2(-1, -1)
		if bool(g.get("depot", false)):
			to = _harbor_px(int(g.player), int(game.board.hexes[hi].island))
		hud.pop(_world_px(pos), int(g.good), n, int(g.player), 0.06 * shown, to)
		shown += 1
	# Der Sturm sperrt sein Feld: Was es gebracht hätte, springt durchgestrichen auf (A-03).
	for g in d.get("blocked", []):
		var hi := int(g.hex)
		if not game.visible.has(hi):
			continue
		var pos := extras.slot_pos(hi, int(g.slot)) + Vector3(0, 0.25, 0)
		hud.pop(_world_px(pos), int(g.good), int(g.n), int(g.player), 0.06 * shown, Vector2.INF, true)
		shown += 1
	_yield_marks = shown
	if shown > 0:
		Audio.play("card_gain")


## Computer stellen sichtbar her: Ware springt kurz über der Werkstatt auf, dazu eine Zeile.
func _show_crafted(d: Dictionary) -> void:
	var p := int(d.player)
	if _is_local(p) or instant():
		return
	var good := AGame.RAW + int(d.ware)
	if game.visible.has(int(d.hex)):
		hud.pop(_world_px(extras.slot_pos(int(d.hex), int(d.slot)) + Vector3(0, 0.3, 0)), good, int(d.made), p)
	Audio.play(["res_wood", "res_brick", "res_wool", "res_grain", "res_ore"][int(d.ware)], -4.0)


func _show_built(d: Dictionary) -> void:
	var p := int(d.get("player", game.current))
	var what := str(d.get("what", ""))
	match what:
		"road":
			Audio.play("build_road")
		"monument":
			Audio.play("vp")
		_:
			Audio.play("build_settlement")
	if what == "monument" and not instant():
		# Großes Band wie bei „Längster Handelsweg“: Wappen, Name des Monuments, darunter der Spieler.
		hud.base.banner(tr(game.monument_name(p)), player_name(p), color_of(p), "", p)


# ---------------------------------------------------------------- Spielende

func _show_over() -> void:
	if mode == "over":
		return
	mode = "over"
	_token += 1
	hud.set_hints(_kind(), "")
	# Fertige Partie: der Spielstand wird nicht mehr gebraucht.
	if saves():
		ASave.delete(online_save)
	var w := game.winner
	if w < 0 or instant():
		_show_over_panel()
		return
	# Siegmoment wie im klassischen Spiel (victory_fx.gd), hier am Monument des Siegers.
	vm.refresh(game)
	var mine: Array = []
	for v in vm.buildings:
		if int(vm.buildings[v].player) == w:
			mine.append(v)
	view.set_highlight(mine, color_of(w))
	var calm := bool(settings.get("reduce_motion", false))
	_party = VictoryFx.new()
	_canvas.add_child(_party)
	_canvas.move_child(_party, 0)
	# Ziel ist das Monument des Siegers; Seewege und Schiffe ruhen während der Feier.
	_party.start(view, vm, w, {"bot": is_bot(w), "reduced": calm, "kind": _kind(), "theme": hud.theme,
		"target": extras.monument_pos(w), "big": true, "hide": [extras.fleet]})
	hud.modulate.a = 0.0
	get_tree().create_timer(2.5 if calm else FINALE_SECONDS).timeout.connect(_show_over_panel)


## Siegtafel wie im klassischen Spiel: Abdeckbild mit Porträt, Tabelle und den Knöpfen nebeneinander.
func _show_over_panel() -> void:
	if is_instance_valid(_victory) or not is_inside_tree():
		return
	if is_instance_valid(_party):
		_party.end_title()
	hud.modulate.a = 1.0
	hud.set_info("")
	hud.set_hints(_kind(), "")
	view.set_highlight([], Color.WHITE)
	vm.refresh(game)
	var humans: Array = range(seats.size()).filter(func(i): return not is_bot(i))
	# Testpartien kommen aus dem Hauptmenü: dort keine Lobby.
	var choices: Array = ["rematch", "menu"] if bool(options.get("test", false)) else ["rematch", "lobby", "menu"]
	if net_client != null:
		# Als Gast: Eine neue Partie startet der Host.
		choices = ["lobby", "menu"]
	_victory = hud.base.show_victory_archipel(game.winner, humans, _stats, choices,
		achievements.unlocked_now if achievements != null else [])
	_victory.chosen.connect(_over_choose)
	hud.base.overlay_keys(_kind(), "A: auswählen")


func _over_choose(id: String) -> void:
	match id:
		"rematch":
			rematch_requested.emit()
		"lobby":
			finished.emit()
		"menu":
			quit_to_menu.emit()


# ---------------------------------------------------------------- Volkskarte

## Spieler, dessen Volk die Karte für dieses Gerät zeigt: der am Zug, wenn das Gerät ihm gehört, sonst der erste
## eigene Platz (mehrere Menschen an einem Gerät: jeder sieht in seinem Zug sein Volk). -1 = keiner.
func volk_player(device: int) -> int:
	if game == null:
		return -1
	for p in [_acting(), game.current]:
		if _is_local(int(p)) and int(seats[int(p)].device) == device:
			return int(p)
	for i in seats.size():
		if _is_local(i) and int(seats[i].device) == device:
			return i
	return -1


## Inhalt der Karte für Spieler p: die eigenen Volkswerte des Archipels, das Monument mit seinem Stand.
## Name, Form und Grundfarbe aus balance.json, die Farbe selbst wie überall im Archipel (color_of).
func volk_content(p: int) -> Dictionary:
	var id := str(game.players[p].people)
	var c := VolkCard.archipel(VolkCard.balance().get("peoples", {}).get(id, {}), game.cfg.get("peoples", {}).get(id, {}),
		game.rules, game.cfg.get("monuments", {}).get(id, {}), id, int(game.players[p].monument))
	c.color = color_of(p)
	return c


func toggle_volk(device: int, mouse := false) -> void:
	if volk.is_open() and volk.device == device:
		volk.close()
		return
	var p := volk_player(device)
	if p < 0:
		return
	explain.close()
	volk.open(self, volk_content(p), device, p, InputRouter.device_kind(device), mouse)


## Maus über der eigenen Spielertafel zeigt die Karte, solange der Zeiger dort bleibt.
func _volk_hover(pos: Vector2) -> void:
	var kb := InputRouter.KEYBOARD
	var p := volk_player(kb)
	var over: bool = p >= 0 and hud.base.player_rect(p).has_point(pos)
	if over and not volk.is_open():
		toggle_volk(kb, true)
	elif not over and volk.is_open() and volk.by_mouse:
		volk.close()


# ---------------------------------------------------------------- Pause

## Pausemenü offen oder ein Controller getrennt: Computer, Zeitschritte und Eingaben ruhen.
func is_paused() -> bool:
	return pause_menu != null or not _lost.is_empty()


func open_pause(device: int) -> void:
	if is_paused():
		return
	ControllerType.on_board = false
	volk.close()
	hud.base.cover_hints(true)
	_pause_device = device
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.can_save = saves()
	pause_menu.leaving_loses = true  # gespeichert ist der Stand vom Zugbeginn
	if pause_menu.can_save:
		pause_menu.quit_question = "Partie wirklich verlassen? Der Stand vom Zugbeginn bleibt gespeichert."
	pause_menu.kind = InputRouter.device_kind(device)
	pause_menu.rules_columns = _rules_columns()
	pause_menu.settings = settings
	pause_menu.settings_path = settings_path
	_offer_resign(device)
	pause_menu.resign_confirmed.connect(resign)
	pause_menu.can_restart = can_restart()
	if pause_menu.can_save:
		pause_menu.exit_question = "Spiel beenden? Die Partie wird gespeichert."
	pause_menu.restart_confirmed.connect(restart)
	pause_menu.exit_confirmed.connect(exit_game)
	pause_menu.show_main()
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.history_requested.connect(func():
		var dev := _pause_device
		close_pause()
		toggle_history(dev))
	pause_menu.options_changed.connect(func(v: Dictionary):
		settings = v
		extras.reduced = bool(v.get("reduce_motion", false))
		hud.reduced = extras.reduced
		merchant.reduced = extras.reduced
		options["speed"] = str(v.get("bot_speed", Tempo.stage))
		Settings.apply_speed({"bot_speed": options.speed})
		if bot_delay > 0.0:
			bot_delay = Tempo.scale()
		settings_changed.emit(v))
	pause_menu.save_requested.connect(func():
		var err := save_now()
		pause_menu.show_saved("Gespeichert. Fortsetzen über „Neues Spiel“." if err == "" else "✗ " + err))
	pause_menu.quit_confirmed.connect(func():
		close_pause()
		quit_to_menu.emit())
	Audio.play("pause", -8.0)


## „Neu starten“ im Pausemenü: nur am eigenen Tisch und wenn main.gd eine Revanche starten kann.
func can_restart() -> bool:
	return net_host == null and net_client == null and game != null and game.phase != AGame.Phase.GAME_OVER \
		and not rematch_requested.get_connections().is_empty()


## „Neu starten“ bestätigt: main.gd startet die Partie mit denselben Plätzen und Einstellungen neu (wie die
## Revanche); die neue Partie überschreibt den Spielstand beim ersten Speichern.
func restart() -> void:
	close_pause()
	rematch_requested.emit()


## „Spiel beenden“ bestätigt: erst speichern, online die Partie verlassen wie über das Hauptmenü, dann das
## Programm schließen.
func exit_game() -> void:
	if saves():
		var err := save_now()
		if err != "" and pause_menu != null and not _exit_unsaved:
			_exit_unsaved = true
			pause_menu.show_saved("✗ %s Erneut beenden geht ohne Speichern." % tr(err))
			return
	close_pause()
	if net_host != null or net_client != null:
		quit_to_menu.emit()
	Audio.quit_game()


## „Aufgeben“ im Pausemenü (K-06), wie im klassischen Spiel: die Menschen an diesem Gerät; der Computer spielt
## den Platz weiter. Online-Gast: Partie verlassen (der Host übernimmt mit dem Computer). Letzter Mensch: Ende.
func _offer_resign(device: int) -> void:
	pause_menu.resign_seats = []
	if game == null or game.phase == AGame.Phase.GAME_OVER:
		return
	if net_client != null:
		var me := int(net_client.seat)
		pause_menu.resign_seats = [{"seat": me, "name": shown_name(me)}]
		return
	for i in seats.size():
		if _is_local(i) and int(seats[i].device) == device:
			pause_menu.resign_seats.append({"seat": i, "name": shown_name(i)})
	if pause_menu.resign_seats.size() == 1 and _humans_besides(int(pause_menu.resign_seats[0].seat)) == 0:
		pause_menu.resign_note = "Die Partie endet."
	elif net == null:
		# Am eigenen Tisch: Pausieren / Computer übernimmt / ohne ihn weiter.
		pause_menu.leave_choice = true
		pause_menu.leave_block = func(seat: int) -> String: return game.leave_block(seat)
		pause_menu.leave_confirmed.connect(leave)


## Platz p verlässt die Partie, ohne dass jemand übernimmt: nie mehr dran, Bauten bleiben, Waren zurück (AGame.leave).
func leave(p: int) -> void:
	if p < 0 or p >= seats.size() or game == null:
		return
	var was_current: bool = game.current == p
	var why: String = game.leave_block(p)
	if why != "" or not game.leave(p):
		if pause_menu != null:
			pause_menu.show_saved("✗ " + tr(why))
		return
	seats[p]["bot"] = true
	seats[p]["left"] = true
	var note := I18n.fill("%s verlässt die Partie – es geht ohne ihn weiter.", [shown_name(p)])
	hud.toast(note)
	hud.base.add_log(note, p, game.turn)
	close_pause()
	_since.erase(p)
	if mode == "offer" and trade.asked == p:
		trade.answer(false)
	if was_current:
		_turn_camera()
		_advance()
	_refresh()
	if saves():
		save_now()


## Menschen außer Platz p (am Tisch und online, auch getrennte Gäste).
func _humans_besides(p: int) -> int:
	var n := 0
	for i in seats.size():
		if i != p and not bool(seats[i].get("bot", false)):
			n += 1
	return n


## Platz p gibt auf: Der Computer spielt ihn weiter (K-06).
func resign(p: int) -> void:
	if p < 0 or p >= seats.size() or game == null:
		return
	if net_client != null or _humans_besides(p) == 0:
		close_pause()
		if net_client == null and saves():
			ASave.delete(online_save)
		quit_to_menu.emit()
		return
	var note := I18n.fill("%s gibt auf – der Computer spielt weiter.", [shown_name(p)])
	seats[p]["bot"] = true
	seats[p]["resigned"] = true
	hud.toast(note)
	hud.base.add_log(note, p, game.turn)
	close_pause()
	_since.erase(p)
	# Wartete ein Angebot auf seine Antwort: abgelehnt, der Handel geht weiter.
	if mode == "offer" and trade.asked == p and net == null:
		trade.answer(false)
	if (game.current == p and mode in ["main", "cover", "list", "pick", "slot", "craft", "help", "summary"]) \
			or (game.current == p and mode == "roll" and _throwing.is_empty()):
		_advance()
	if saves():
		save_now()


func close_pause() -> void:
	if pause_menu == null:
		return
	Audio.play("pause", -10.0, 0.9)
	_pause_layer.queue_free()
	_pause_layer = null
	pause_menu = null
	hud.base.cover_hints(false)
	ControllerType.on_board = is_inside_tree()
	_resume_pending()


## Der Schritt, der in die Pause fiel, läuft weiter, sobald nichts mehr anhält.
func _resume_pending() -> void:
	if not is_paused() and _pending.is_valid():
		var fn := _pending
		_pending = Callable()
		_after(0.2, fn)


# ---------------------------------------------------------------- Getrennte Controller, Fokus

## Controller getrennt (Akku leer, Kabel): Die Partie hält an, bis ein Gerät den Platz übernimmt (wie klassisch).
func _on_device_connection(device: int, connected: bool) -> void:
	if connected or game == null or mode == "over":
		return
	if volk.is_open() and volk.device == device:
		volk.close()
	if _history_device == device:
		close_history()
	if pause_menu != null and _pause_device == device:
		close_pause()
	var added := false
	for i in seats.size():
		if _is_local(i) and int(seats[i].device) == device and not _lost.has(i):
			_lost.append(i)
			added = true
	if added:
		_hand.drop()
		_lost_since = Time.get_ticks_msec()
		_show_lost()


## Hinweis „Controller von X getrennt“. Mehrere getrennt: „Wer bist du?“ – Links/Rechts wählt den Platz.
func _show_lost() -> void:
	_lost_pick = clampi(_lost_pick, 0, _lost.size() - 1)
	var p: int = _lost[_lost_pick]
	LostSeats.show(hud.base, shown_name(p), color_of(p), str(vm.players[p].people_id), _lost.size())


func _lost_input(device: int, cmd: StringName) -> void:
	# Kurz nach der Trennung zählt kein Druck: wer gerade hämmert, übernimmt nicht aus Versehen.
	if Time.get_ticks_msec() - _lost_since < LostSeats.GUARD_MS:
		return
	if (cmd == &"left" or cmd == &"right") and _lost.size() > 1:
		_lost_pick = posmod(_lost_pick + (1 if cmd == &"right" else -1), _lost.size())
		Audio.play("ui_move")
		_show_lost()
		return
	if cmd != &"accept":
		return
	var p: int = _lost.pop_at(_lost_pick)
	seats[p].device = device
	Audio.play("ui_confirm")
	var note := I18n.fill(LostSeats.TAKEN, [shown_name(p), tr(InputRouter.device_name(device))])
	hud.base.add_log(note, p, game.turn)
	if not _lost.is_empty():
		_lost_pick = 0
		_lost_since = Time.get_ticks_msec()
		_show_lost()
		return
	hud.base.hide_overlay()
	# Was vorher offen war, mit den Tastenbildern des neuen Geräts wieder zeigen.
	if mode == "cover":
		_cover()
	elif mode == "main":
		show_main()
	elif mode == "trade" or mode == "offer":
		trade.reshow()
	_refresh()
	_resume_pending()


## Fenster verliert den Fokus oder wird minimiert: Pause, alles Bewegte steht still, bis das Fenster zurück ist.
## Nur am eigenen Tisch; online laufen die anderen weiter.
func _on_focus_changed(focused: bool) -> void:
	if not focused:
		_hand.drop()  # gehaltene Würfel nicht durch das Loslassen beim Fokusverlust werfen
	if not _blur_pauses():
		Engine.time_scale = 1.0
		return
	Engine.time_scale = 1.0 if focused else 0.0
	if not focused:
		_pause_for_blur()


func _on_woke() -> void:
	_hand.drop()
	if _blur_pauses():
		_pause_for_blur()


func _blur_pauses() -> bool:
	return InputRouter.pause_on_blur() and game != null and net == null and net_client == null


func _pause_for_blur() -> void:
	if is_paused() or mode == "over":
		return
	var dev := InputRouter.KEYBOARD
	if _is_local(_acting()):
		dev = int(seats[_acting()].device)
	else:
		for i in seats.size():
			if _is_local(i):
				dev = int(seats[i].device)
				break
	open_pause(dev)


## Verlauf öffnen/schließen (Taste V, Klick aufs Protokoll, Pausemenü „Verlauf“) – wie game_screen.toggle_history.
func toggle_history(device: int) -> void:
	if hud == null:
		return
	if hud.base.is_history_open():
		close_history()
		return
	_history_device = device
	hud.base.open_history(InputRouter.device_kind(device))


func close_history() -> void:
	if hud != null:
		hud.base.close_history()
	_history_device = -1000


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V and game != null and not is_paused():
		toggle_history(InputRouter.KEYBOARD)
		Audio.play("ui_confirm")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Eingabe

func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null or hud == null:
		return
	if not _lost.is_empty():
		_lost_input(device, cmd)
		return
	if is_paused():
		if device == _pause_device:
			pause_menu.handle(cmd)
		return
	if hud.base.is_history_open():
		# Verlauf offen: blättern oder schließen, sonst nichts (wie im klassischen Spiel).
		if device == _history_device or cmd == &"history":
			match cmd:
				&"up", &"down":
					hud.base.scroll_history(-1 if cmd == &"up" else 1)
				&"back", &"accept", &"start", &"history":
					close_history()
		return
	if cmd == &"history":
		toggle_history(device)
		return
	if cmd == &"explain_up":
		explain.upgrade()
		return
	if looking() and cmd == &"x" and explain.is_open() and _owns(device):
		_look_upgrade()
		return
	if cmd == &"look" and toggle_look(device):
		return
	# Volkskarte: offen ruhen die übrigen Tasten ihres Geräts; K öffnet sie für den eigenen Spieler.
	if volk.handle(device, cmd):
		return
	if cmd == &"volk":
		toggle_volk(device)
		return
	if _is_explain(device, cmd):
		if explain.toggle(device) or device == InputRouter.KEYBOARD:
			return
	# Esc ist Zurück (wie im klassischen Spiel); gibt es nichts abzubrechen oder zu schließen, öffnet es die Pause.
	if cmd == &"start" or (InputRouter.is_escape(device, cmd) and mode != "over" and not _esc_backs(device)):
		open_pause(device)
		return
	if cmd == &"back" and explain.is_open() and device == explain.device:
		explain.close()
		return
	# Karte eines eigenen Gebäudes offen: X halten reißt es ab.
	if cmd == &"x" and explain.press(device):
		return
	# Steuerkreuz oder Stick der Tastatur gehen vor: der ruhende Zeiger zählt nicht mehr.
	if device == InputRouter.KEYBOARD and BoardNav.is_dir(cmd):
		explain.hovered = {}
		# Auch die Werkstatt bzw. Baustelle unter dem Zeiger gilt nicht mehr: Die Leiste wandert von der leuchtenden
		# Werkbank weiter, Karte und A folgen ihr (statt weiter die Werkbank zu öffnen).
		_map_shop = {}
		_map_site = false
	# B nimmt stehende Ertragsschilder weg, solange B sonst nichts tut.
	if cmd == &"back" and mode in ["roll", "dice", "yield", "bot", "main"] and hud.gains.dismiss():
		return
	# Gast: Solange der Host einen eigenen Wunsch noch nicht beantwortet hat, ruht die Bedienung (Zoom geht).
	if net_client != null and net.pending() and not (mode != "trade" and (cmd == &"lb" or cmd == &"rb")):
		return
	if mode == "trade":
		# Hier wechseln LB/RB den Partner.
		if _owns(device) and trade.panel != null:
			trade.panel.handle(cmd)
		return
	if mode == "pick" and not _pick_islands.is_empty() and (cmd == &"lb" or cmd == &"rb"):
		if _owns(device):
			_jump_island(-1 if cmd == &"lb" else 1)
		return
	# Wie im klassischen Spiel: LB zoomt weg (halten: Gesamtansicht), RB heran.
	if cmd == &"lb":
		view.zoom_by(BoardView.ZOOM_STEP)
		_reclear_focus()
		return
	if cmd == &"rb":
		view.zoom_by(-BoardView.ZOOM_STEP)
		_reclear_focus()
		return
	# Angebot wartet auf einen Menschen an einem anderen Gerät: Der Anbieter zieht es mit B zurück.
	if mode == "offer" and cmd == &"back" and trade.can_withdraw(device):
		trade.withdraw()
		return
	if not _owns(device):
		return
	if cmd == (&"info" if device == InputRouter.KEYBOARD else &"y") and _toggle_help():
		return
	match mode:
		"cover":
			if cmd == &"accept" and not _show_since(game.current):
				_await_roll()
		"summary":
			if cmd == &"accept" or cmd == &"back":
				_since_done()
		"roll":
			# A halten schüttelt die Würfel in der Hand, Loslassen wirft (sofort, wenn ohne Animation).
			if cmd == &"accept":
				if instant():
					_throw()
				else:
					_hand.grab(device)
		"yield":
			if cmd == &"accept":
				_token += 1
				_advance()
		"pick":
			_pick_input(cmd, device)
		"slot":
			_slot_input(cmd)
		"offer":
			if cmd == &"accept" or cmd == &"back":
				trade.answer(cmd == &"accept")
		"trade_wait":
			# Online wartet das Angebot auf einen Menschen an einem anderen Gerät: B zieht es zurück.
			if net != null and cmd == &"back":
				trade.net_cancel()
		"help":
			if cmd == &"accept" or cmd == &"back":
				hud.hide_help()
				_help_back.call()
		"craft":
			workbench.handle(cmd)
		"list":
			match cmd:
				&"up", &"down", &"left", &"right":
					bar.handle(cmd)
				&"accept":
					if bool(bar.item().get("enabled", true)):
						_list_pick.call(bar.item())
					else:
						bar.deny()
				&"back":
					_list_back.call()
		"main":
			if cmd != &"accept":
				_map_site = false
			match cmd:
				&"left", &"right", &"up", &"down":
					bar.handle(cmd)
				&"x":
					_extra_build()
				&"lt":
					# Schnelltasten wie im klassischen Spiel: Handeln sofort, „Zug beenden“ nur anwählen.
					bar.select("trade")
					_do_action("trade")
				&"rt":
					bar.select("end")
					Audio.play("ui_move")
				&"accept":
					if _map_site and bar.current() != "monument":
						bar.select("monument")
					elif not _map_shop.is_empty():
						# Werkstatt auf der Karte angewählt: gleich die Werkbank öffnen.
						_bar_last = "craft"
						open_workbench()
					elif bool(bar.item().get("enabled", true)):
						bar.press()
						_do_action(bar.current())
					else:
						bar.deny()
		"over":
			if is_instance_valid(_victory):
				_victory.handle(cmd)
			elif cmd == &"accept":
				_show_over_panel()


## Hätte „Zurück“ von device jetzt eine Wirkung (abbrechen, schließen)? Sonst öffnet Esc die Pause.
func _esc_backs(device: int) -> bool:
	if explain.is_open() and device == explain.device:
		return true
	if net_client != null and net.pending():
		return false
	if mode == "offer" and trade.can_withdraw(device):
		return true
	if not _owns(device):
		return false
	match mode:
		"trade":
			return trade.panel != null and trade.panel.backs()
		"summary", "help", "offer", "craft", "slot":
			return true
		"trade_wait":
			return net != null
		"pick":
			return _pick_back.is_valid()
		"list":
			return _list_back.is_valid()
	return false


## Ist das die Taste für die Erklärung? Options/Menü (Create/Ansicht bleibt immer Pause), Tastatur I. In der Anleitung
## schließt I wie bisher.
func _is_explain(device: int, cmd: StringName) -> bool:
	if device == InputRouter.KEYBOARD:
		return cmd == &"info" and InputRouter.last_key == KEY_I and mode != "help"
	return cmd == &"start" and InputRouter.last_button == JOY_BUTTON_START and not ControllerType.is_sideways(InputRouter.device_kind(device))


## Einzelner Joy-Con: seine einzige Mitteltaste ist die Pause, die Erklärung liegt auf dem Stickdruck.
func _on_any_button(device: int) -> void:
	if game != null and device != InputRouter.KEYBOARD and InputRouter.last_button == JOY_BUTTON_LEFT_STICK \
			and not ControllerType.is_sideways(InputRouter.device_kind(device)) and toggle_look(device):
		return
	if explain != null and device != InputRouter.KEYBOARD and InputRouter.last_button == JOY_BUTTON_LEFT_STICK \
			and ControllerType.is_sideways(InputRouter.device_kind(device)) and not is_paused():
		# Reihum: Erklärung, Volkskarte, zu (der einzelne Joy-Con hat nur diesen einen Stickdruck).
		if volk.is_open() and volk.device == device:
			volk.close()
		elif explain.is_open() and explain.device == device:
			explain.close()
			toggle_volk(device)
		elif not explain.toggle(device):
			toggle_volk(device)


## Gerät, dessen Tasten die Tastenzeile gerade zeigt (siehe _kind).
func _hint_device() -> int:
	var p := _acting()
	if not is_bot(p):
		return int(seats[p].device)
	for st in seats:
		if not bool(st.get("bot", false)):
			return int(st.device)
	return InputRouter.KEYBOARD


func _on_released(device: int, cmd: StringName) -> void:
	# Pause, getrennter Controller: Wer die Würfel hielt, legt sie ab statt zu werfen.
	if is_paused() or not _lost.is_empty():
		_hand.drop()
	var f := _hand.release(device, cmd)
	if f >= 0.0:
		_throw(f)
		return
	if cmd == &"x" and explain != null:
		explain.release(device)
	if mode == "craft" and workbench != null and (device == InputRouter.KEYBOARD or _owns(device)):
		workbench.release(cmd)


func _on_pointer(pos: Vector2) -> void:
	if game == null or hud == null:
		return
	explain.point(pos, not is_paused() and not hud.base.is_history_open() and not hud.base.log_rect().has_point(pos) and not bar.covers(pos))
	if is_paused():
		var cmd: StringName = pause_menu.hover(pos) if pause_menu != null else &""
		if cmd != &"":
			InputRouter.claim_pointer(cmd)
		return
	# Bei offener Werkbank liegt das Protokoll unter ihrer Tafel: dort öffnet ein Klick den Verlauf nicht.
	if hud.base.is_history_open() or (mode != "craft" and hud.base.log_rect().has_point(pos)):
		InputRouter.claim_pointer(&"history")
		return
	_volk_hover(pos)
	var key: StringName = hud.base.hint_hover(pos)
	if key != &"" and mode != "help":
		InputRouter.claim_pointer(key)
		return
	if explain.covers(pos):
		# Ein Klick auf die Karte gilt nie dem Feld dahinter; ihr Knopf „Ausbauen“ baut das Feld aus.
		InputRouter.claim_pointer(&"explain_up" if explain.on_button(pos) else &"wb_none")
		return
	match mode:
		"trade":
			if _owns(InputRouter.KEYBOARD) and trade.panel != null:
				var cmd: StringName = trade.panel.hover(pos)
				var alt: StringName = trade.panel.hover_alt(pos)
				if cmd != &"" or alt != &"":
					InputRouter.claim_pointer(cmd, alt)
		"offer":
			if _owns(InputRouter.KEYBOARD):
				InputRouter.claim_pointer(hud.offer_hover(pos), &"back")
		"help":
			InputRouter.claim_pointer()
		"roll", "cover", "summary":
			# Würfeln oder bestätigen: ein Klick irgendwo genügt.
			if not is_bot(game.current):
				InputRouter.claim_pointer()
		"main":
			var had_shop := not _map_shop.is_empty()
			_map_shop = {}
			_map_site = false
			if bar.hover(pos):
				InputRouter.claim_pointer()
			elif bar.on_extra(pos):
				InputRouter.claim_pointer(&"x")
			elif bar.covers(pos):
				InputRouter.claim_pointer(&"wb_none")
			else:
				_map_shop = _shop_at(pos)
				if not _map_shop.is_empty():
					# Eigene Werkstatt unter dem Zeiger: die Werkbank leuchtet in der Leiste, ein Klick öffnet sie.
					if not had_shop:
						_shop_before = bar.current()
					bar.select("craft")
					InputRouter.claim_pointer()
				elif _site_at(pos):
					_map_site = true
					InputRouter.claim_pointer()
			if had_shop and _map_shop.is_empty() and bar.current() == "craft":
				bar.select(_shop_before)
		"craft":
			var wb_cmd: StringName = workbench.hover(pos)
			if wb_cmd != &"":
				InputRouter.claim_pointer(wb_cmd)
		"pick":
			var id: int = view.target_at(pos, InputRouter.touch_radius())
			# Finger: erstes Tippen markiert, zweites Tippen auf denselben Platz wählt (claim_board).
			if id >= 0 and InputRouter.claim_board("pick:%s:%d" % [view.target_kind(), id]) and id != _sel:  # i18n: aus
				_sel = id
				view.set_selected(id, false)
				_pick_note()
		"list":
			if bar.hover(pos):
				InputRouter.claim_pointer()
			elif bar.covers(pos):
				InputRouter.claim_pointer(&"wb_none")
		"slot":
			var best := -1
			var best_d := maxf(52.0, InputRouter.touch_radius())
			for i in _slot_ids.size():
				var d := _world_px(extras.slot_pos(_slot_hex, _slot_ids[i])).distance_to(pos)
				if d < best_d:
					best_d = d
					best = i
			if best >= 0 and InputRouter.claim_board("slot:%d:%d" % [_slot_hex, best]) and best != _slot_i:  # i18n: aus
				_slot_i = best
				_slot_update()
		"over":
			if is_instance_valid(_victory):
				var hit: StringName = _victory.hover(pos)
				if hit != &"":
					InputRouter.claim_pointer(hit)


## Einfacher Klick oder Tipp aufs Brett: zeigt die Karte des Felds (a_explain.gd), baut nie.
func _on_click(pos: Vector2) -> void:
	if game != null and hud != null and explain != null:
		explain.click(pos)


func _on_wheel(step: int, pos: Vector2) -> void:
	if hud != null and hud.base.is_history_open():
		hud.base.scroll_history(step)
		return
	if view != null and not is_paused():
		view.zoom_at(pos, -BoardView.ZOOM_STEP * step)


func _on_touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	if view != null and not is_paused():
		view.touch_gesture(from_center, to_center, scale, angle)


func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if view == null or is_paused():
		return
	if button == MOUSE_BUTTON_RIGHT:
		view.rotate_by(-rel.x * BoardView.YAW_PER_PX)
	else:
		view.pan_screen(pos - rel, pos)


## Gesamtansicht (LB halten, Pos1, Doppelklick Mitte): überall, wo LB/RB zoomen; im Handel und in der
## Inselwahl springen sie stattdessen.
func _on_camera_home(_device: int) -> void:
	if view == null or is_paused() or mode == "trade" or (mode == "pick" and not _pick_islands.is_empty()):
		return
	view.reset_view()


# ---------------------------------------------------------------- Online (a_net.gd)

## Host: Prüfer und Zustand für die Gäste (NetArchipel).
func net_kit():
	return net.kit if net != null else null


func net_gate(seat: int, a: String) -> int:
	return net.gate(seat, a)


func net_apply(seat: int, a: String, args: Array) -> Dictionary:
	return net.apply(seat, a, args)


func net_away(p: int) -> void:
	_stall_text = ""  # getrennt: Ab hier gilt die Meldung dazu
	if net != null:
		net.away(p)


func net_back(p: int) -> void:
	if net != null:
		net.back(p)


## Gast: Die Verbindung ist abgerissen und wird neu aufgebaut.
func net_reconnecting() -> void:
	_stall_text = ""
	if hud != null:
		hud.toast(tr("Verbindung unterbrochen – verbinde neu …"))


## Gast: Vom Host kommt gerade nichts (Aussetzer, noch keine Trennung) bzw. wieder etwas.
func net_stalled(active: bool) -> void:
	_show_stall(tr("Verbindung hakt – warte auf den Host …"), active)


## Host: Von einem Gast kommt gerade nichts (Aussetzer) bzw. wieder etwas.
func net_seat_stalled(_p: int, active: bool, who: String) -> void:
	_show_stall(tr("Verbindung zu %s hakt …") % who, active)


## Meldung zum Aussetzer an (bleibt stehen, siehe _process) bzw. aus mit „Verbindung wieder da.“
func _show_stall(text: String, active: bool) -> void:
	if active:
		_stall_text = text
	elif _stall_text == text:
		_stall_text = ""
	else:
		return
	if hud != null:
		hud.toast(text if active else tr("Verbindung wieder da."), 4.0 if active else 1.5)


## Host: was ein Gast nach dem Wiederverbinden zurückbekommt (Merkliste „Seit deinem Zug“, Zahlen der Siegtafel).
func recap_data(p: int) -> Dictionary:
	var d := {"stats": _stats.duplicate(true)}
	if _since.has(p):
		var r: ARecap = _since[p]
		d["since"] = {"shown": r.shown, "stock": r.stock.duplicate(true), "stage": r.stage.duplicate(), "acts": r.acts.duplicate(true),
			"ledger": r.ledger.duplicate(true)}
	return d


## Zahlen der Siegtafel übernehmen; Unpassendes bleibt weg.
func _restore_stats(st) -> void:
	if not (st is Dictionary and st.get("rolls") is Array and st.rolls.size() == 13 and st.get("gained") is Array and st.gained.size() == seats.size()):
		return
	for v in st.rolls + st.gained:
		if not (v is int and v >= 0):
			return
	_stats = {"rolls": st.rolls.duplicate(), "gained": st.gained.duplicate()}


## Gast: Gegenstück zu recap_data; Unpassendes bleibt weg.
func _restore_recap(d: Dictionary) -> void:
	var n := seats.size()
	_restore_stats(d.get("stats"))
	var si = d.get("since")
	var me: int = net_client.seat
	if not si is Dictionary or not _since.has(me):
		return
	if not si.get("stock") is Array or si.stock.size() != n or not si.get("stage") is Array or si.stage.size() != n \
			or not si.get("acts") is Dictionary or not si.get("ledger") is Array or si.ledger.size() > 400:
		return
	for row in si.stock:
		if not _goods_row(row):
			return
	for v in si.stage:
		if not v is int:
			return
	for k in si.acts:
		if not k is int or not si.acts[k] is Dictionary:
			return
	for e in si.ledger:
		if not e is Dictionary or not e.get("why") is String or not e.get("who") is int or not e.get("sum") is int \
				or not _goods_row(e.get("plus")) or not _goods_row(e.get("minus")):
			return
	var r: ARecap = _since[me]
	r.shown = bool(si.get("shown", false))
	r.stock = si.stock
	r.stage = si.stage
	r.acts = si.acts
	r.ledger = si.ledger


static func _goods_row(v) -> bool:
	if not v is Array or v.size() != AGame.GOODS:
		return false
	for x in v:
		if not x is int:
			return false
	return true
