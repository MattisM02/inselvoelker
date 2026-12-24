extends Node
## Eine laufende Partie: verbindet Spiellogik, 3D-Brett, Anzeige und die Controller der Spieler.
## Jede Eingabe zählt nur vom Gerät des Spielers, der gerade gefragt ist.

signal finished
## Pausemenü: „Zurück zum Hauptmenü“ bestätigt.
signal quit_to_menu
## Siegtafel: „Revanche“ (gleiche Runde, neue Insel).
signal rematch_requested
## Optionen im Pausemenü geändert (schon gespeichert).
signal settings_changed(values: Dictionary)

const Tempo = preload("res://scripts/core/tempo.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const MenuList = preload("res://scripts/ui/menu_list.gd")
const ActionBar = preload("res://scripts/ui/action_bar.gd")
const AbilityMark = preload("res://scripts/ui/ability_mark.gd")
const SymbolIcon = preload("res://scripts/ui/symbol_icon.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const BoardNav = preload("res://scripts/game/board_nav.gd")
const TurnActions = preload("res://scripts/game/turn_actions.gd")
const ResPicker = preload("res://scripts/ui/res_picker.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const ShipSounds = preload("res://scripts/view/ship_sounds.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const LostSeats = preload("res://scripts/ui/lost_seats.gd")
const Fx = preload("res://scripts/view/fx.gd")
const Warmup = preload("res://scripts/view/warmup.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const BotThinker = preload("res://scripts/ai/bot_thinker.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetPointer = preload("res://scripts/net/net_pointer.gd")
const NetRules = preload("res://scripts/net/net_rules.gd")
const TradeCounter = preload("res://scripts/ai/trade_counter.gd")
const Achievements = preload("res://scripts/platform/achievements.gd")
const DiceInput = preload("res://scripts/game/dice_input.gd")
const DiceHand = preload("res://scripts/game/dice_hand.gd")
const DevCardsView = preload("res://scripts/ui/dev_cards_view.gd")
const StealFan = preload("res://scripts/ui/steal_fan.gd")
const StealShow = preload("res://scripts/ui/steal_show.gd")
const Recap = preload("res://scripts/game/recap.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const IntroBoard = preload("res://scripts/ui/intro_board.gd")
const VolkCard = preload("res://scripts/ui/volk_card.gd")
const VolkCardHost = preload("res://scripts/ui/volk_card_host.gd")
const NO_DEVICE := -2
## Gerätenummer eines Computerplatzes (kein echtes Gerät hat sie).
const BOT_DEVICE := -10
## Siegpause vor der Siegtafel (Sekunden): das Brett bleibt sichtbar.
const FINALE_SECONDS := 5.5
## Gast: ab so vielen wartenden Schritten des Hosts läuft alles im schnellsten Tempo.
const CATCH_UP_STEPS := 5
## Siegpause bei „Bewegung reduzieren“ (ohne Kamerafahrt und Konfetti).
const FINALE_SECONDS_CALM := 2.5
const VictoryFx = preload("res://scripts/view/victory_fx.gd")
## So lange nach dem Öffnen nimmt die Siegtafel noch kein A an (Millisekunden).
const VICTORY_LOCK_MS := 400
const IntroFlight = preload("res://scripts/view/intro_flight.gd")
## Oberfläche nach dem Kameraflug einblenden (Sekunden).
const HUD_FADE := 0.25
const HINT_START_WAIT := "A: weiter · +: Pause"
const HINT_YIELD := "A: weiter · +: Pause"
const HINT_BOT := "Der Computer spielt … · +: Pause"
const HINT_NET := "Warten auf den Mitspieler … · +: Pause"
## Gast: In diesen Zuständen darf der nächste Schritt des Hosts übernommen werden.
const NET_PUMP_MODES: Array = ["net", "board", "widget", "offer", "rolling"]
## Gast: Meldungen bei einem Aussetzer der Verbindung (siehe NetClient.stall).
const NET_STALL := "Verbindung hakt – warte auf den Host …"
const NET_BACK := "Verbindung wieder da."
const NET_SEAT_STALL := "Verbindung zu %s hakt …"
## Laufende Meldung zu einem Aussetzer ("" = keiner).
var _stall_text := ""
const HINT_DEBUG := "X / F8: Testhilfen"

const P := Game.Phase
const HINT_BOARD := "Stick/Kreuz: Platz wählen · X: nächster Platz · A: setzen · LB/RB: Zoom · +: Pause"
const HINT_MENU := "Hoch/Runter: wählen · A: bestätigen · B: zurück · +: Pause"
## Aktionsleiste im eigenen Zug; LT/RT sind Schnelltasten zu „Handeln“ und „Zug beenden“.
const HINT_BAR := "Links/Rechts: Aktion wählen · A: ausführen · LT: Handeln · RT: Zugende · LB/RB: Zoom · +: Pause"
const HINT_BAR_UNDO := "Links/Rechts: wählen · A: ausführen · B: zurück · LT: Handeln · RT: Zugende · LB/RB: Zoom · +: Pause"
## Quer gehaltener Joy-Con: keine Trigger, also ohne Schnelltasten.
const HINT_BAR_SIDEWAYS := "Links/Rechts: Aktion wählen · A: ausführen · LB/RB: Zoom · +: Pause"
const HINT_BAR_SIDEWAYS_UNDO := "Links/Rechts: Aktion wählen · A: ausführen · B: zurück · LB/RB: Zoom · +: Pause"
## Rückgängig: was zurückgenommen wird (Knopf-Hinweis).
const HINT_ROLL := "A: Würfeln · LB/RB: Zoom · +: Pause"

var game
var seats: Array = []  # [{device, people}]
## Volkskarte (Taste K / rechter Stickdruck, Maus über dem eigenen Porträt).
var volk := VolkCardHost.new()
var options := {}
var _yield_result := {}
var _start_result := {}
var _start_left := 0.0
## Computerzug-Bühne: Ereignisse des laufenden Bot-Schritts, Restzeit der Anzeige, danach kurzer Abstand.
var _bot_events: Array = []
var _bot_stepping := false
var _bot_show_left := 0.0
var _bot_quick := false
## Bündel kleiner Bot-Aktionen (Straße, Bankhandel): Banner wächst statt neu zu starten.
var _small_actor := -1
var _small_items: Array = []
var _small_count := 0
const SMALL_PACES := ["road", "bank", "decline"]
## „Seit deinem Zug“: Merkliste je Platz (Recap); beim Gast nur die eigene.
var _since := {}
var _start_ties := 0
var _yield_log := ""
var _yield_tally := {}
var _rolling_now := false
## Zählt Würfelwürfe, damit ein alter KI-Timer nach einem Zugwechsel nichts mehr auslöst.
var _roll_token := 0
## Schütteln zum Würfeln: Gerät mit Bewegungssensor des aktiven Spielers (NO_DEVICE = keins) und
## geglättete Beschleunigung (Schwerkraftanteil), gegen die ein Ruck gemessen wird.
## Würfel in der Hand: A halten schüttelt, Loslassen wirft; Schütteln des Controllers (scripts/game/dice_hand.gd).
var _hand := DiceHand.new()
## Kraft des eigenen letzten Wurfs (Gast: fliegt erst mit den Augen des Hosts).
var _own_force := 0.0
## Würfel sind gelandet, während das Pausemenü offen war: Ergebnis beim Schließen übernehmen.
var _landed_pending := false
## A/Klick während des Würfelflugs: beschleunigt die folgende Ertragsanzeige (Eingabe nicht verwerfen).
var _hurry_buffered := false
var _ship_sounds: ShipSounds
var view
var hud
## Kurze Effekte (Bauen, Ertrag, Sturm, Handel, Jubel, Zugwechsel).
var fx
var _canvas: CanvasLayer
## Klau-Minispiel: Ebene der gezogenen Karte (bis sie umgedreht ist) und wer zieht.
var _steal_show = null
var _steal_thief := -1

## Wessen Handkarten gerade aufgedeckt sind (-1 = niemand).
var revealed_for := -1
## Zuletzt aktiver Mensch (Du-Schild in der Spielerleiste).
var _you := -1
## Zu zweit an einem Gerät mit offenen Rohstoffen: dieser Mensch sieht gerade nur Öffentliches (Angebot,
## Abwerfen) ohne Abdeckbild; seine Entwicklungskarten bleiben verdeckt, vor seinem Zug kommt das Abdeckbild.
var _res_only_for := -1
## Wer gerade Eingaben machen darf und was er bedient.
var mode := ""  # flight, cover, board, widget, offer, gameover
## Kameraflug zum Partiestart (setzt main.gd); läuft er, ist _flight gesetzt.
var fly_in := false
var _flight = null
var mode_player := -1
var _cover_then: Callable
var _widget: Control
var _widget_bar := false
var _board_kind := ""
var _board_ids: Array = []
var _board_sel := -1
## Zuletzt gewählte Aktion der Leiste {turn, player, id}: Im selben Zug bleibt die Auswahl dort stehen, solange
## die Aktion noch geht (zwei Karten kaufen, mehrmals handeln), statt jedes Mal nach vorn zu springen.
var _bar_last := {}
## Spieler -> zuletzt selbst gebaute Straße (Kante): Die nächste Straßenwahl beginnt an ihrem offenen Ende.
var _road_last := {}
var _board_pick: Callable
var _board_back: Callable
## Geräte, die Y gerade halten (pro Gerät, damit ein Loslassen nie verloren geht).
var _y_devices := {}
## Cursor-Navigation auf dem Brett (Stick 360°, Diagonalen).
var _nav = BoardNav.new()
## Ob der aktuelle Hinweis private Kartendetails zeigt.
var _private_toast := false
## Sitzplätze, deren Controller getrennt wurde.
var _lost_seats: Array = []
## Im Abdeckbild gewählter Platz (Index in _lost_seats) und Zeitpunkt der letzten Trennung.
var _lost_pick := 0
var _lost_since := 0
## Abwurfauswahl beim Trennen {player, turn, counts, index}: nach dem Übernehmen geht es dort weiter.
var _discard_draft := {}
## Pausemenü (nur das Gerät, das pausiert hat, bedient es).
var pause_menu: Control
var _pause_device := NO_DEVICE
var _pause_layer: CanvasLayer
## Heuristik-Bot für alle Computerplätze (null, wenn alle Plätze Menschen sind).
var bot
## Erfolge dieser Partie (nur für Menschen).
var achievements
## Pause zwischen Bot-Aktionen; < 0 = aus der Spielgeschwindigkeit. Tests setzen 0.
var bot_delay := -1.0
## Stufe, mit der die laufenden Wartezeiten berechnet sind.
var _speed_used := "normal"
## Zählt geplante Bot-Aktionen, damit ein alter Timer nichts mehr auslöst.
var _bot_token := 0
## Nachdenken des Computers im Hintergrund und der Zug, zu dem es gehört.
var _thinker = BotThinker.new()
var _think_token := -1
var _think_game = null
var _bot_fails := 0
## Testpartie: erzwungene Augenzahl für den nächsten Wurf (0 = Zufall).
var forced_roll := 0
## Speicherplatz dieser Partie (1..4); 0 = nicht speichern (Tutorial, Tests, Speichern abgeschaltet).
var save_slot := 0
## Letzter Fehler beim automatischen Speichern ("" = zuletzt geklappt).
var _autosave_err := ""
## Spieler wurde beim Verlassen schon gewarnt, dass nicht gespeichert werden konnte.
var _quit_unsaved := false
## Optionen für das Pausemenü (setzt main.gd); leerer Pfad = nicht speichern.
var settings: Dictionary = {}
var settings_path := ""
## Vorstellungs-Tafel vor dem Startwurf (einmal je Partie); null = nicht offen.
var intro = null
## Statistik fürs Spielende: rolls[Summe] = Anzahl, gained[Spieler] = erhaltene Rohstoffe (Ertrag).
## vp = Punkteverlauf [[Zug, Punkte je Spieler …], …], ein Eintrag je Zugbeginn und einer am Ende.
var stats := {"rolls": [], "gained": [], "vp": []}
## Statistik aus dem Spielstand, die _begin übernimmt.
var _saved_stats := {}
## Merklisten „Seit deinem Zug“ aus dem Spielstand (je Platz) bzw. vom Host ({Platz: Merkliste}).
var _saved_recap = []
## Offene Siegtafel (victory_board.gd) und ab wann A dort zählt (Ticks ms).
var _victory = null
var _victory_from := 0
## Siegpause: Ende (Ticks ms); vorher zeigt das Spielende nur das Brett mit den Gebäuden des Siegers.
var _finale_until := 0
## Siegmoment (victory_fx.gd): Kamerafahrt, Abendlicht, Feuerwerk oder Laternen; bleibt hinter der Siegtafel bestehen.
var _party = null
## Gerät, das den Verlauf geöffnet hat (bedient ihn allein).
var _history_device := NO_DEVICE
## Aktionsleiste des eigenen Zugs (B nimmt dort die letzte Aktion zurück).
var _main_bar = null
var _intro_done := false
var _debug_device := NO_DEVICE
## Handelsfenster: Stand dieses Zugs {turn, player, res, state}; offen (kommt nach einer Absage wieder);
## wer bei „An alle“ noch gefragt wird; das laufende Angebot {give, want}.
var _trade := {}
var _trade_open := false
## Letztes abgeschicktes Angebot je Spieler {net, target} (X im Handelsfenster holt es zurück).
var _trade_last := {}
var _trade_queue: Array = []
var _trade_offer := {}
## Online: Host dieser Partie (NetHost) bzw. Verbindung zum Host (NetClient) und der eigene Platz als Gast.
var net_host = null
var net_client = null
var net_seat := -1
## Online: Zeiger des Spielers am Zug auf allen Rechnern (net_pointer.gd).
var pointer = null


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	var cfg: Dictionary = Game.load_config("res://data/balance.json", str(opts.get("board", "")))
	if cfg.is_empty():
		# Ladefehler (Meldung steht schon im Log): keine Partie auf leerem Brett, zurück zur Auswahl.
		push_error("Partie nicht gestartet: Konfiguration fehlerhaft")
		finished.emit.call_deferred()
		return
	# Siegpunkt-Ziel aus der Lobby (sonst die Vorgabe der Brettgröße).
	cfg = SaveGame.with_win_points(cfg, opts)
	game = Game.new()
	game.event.connect(_on_event)
	Audio.attach(game)
	achievements = Achievements.Tracker.new(game, func(i): return not is_bot(i), opts)
	var ids: Array = []
	for s in seats:
		ids.append(s.people)
	var real_seed: int = seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system()) ^ randi()
	game.setup(cfg, ids, real_seed)
	_apply_names()
	# Vor der Startaufstellung würfeln alle um die Reihenfolge (abschaltbar, z. B. für Tests).
	if bool(opts.get("start_roll", true)):
		game.begin_start_roll()
	for i in seats.size():
		if is_cpu(i):
			bot = Bot.new(real_seed * 31 + 7, Bot.load_weights())
			bot.set_levels_from_seats(seats)
			break
	_begin()
	# Neue Partie belegt ihren Platz sofort (main.gd hat ihn vorher gewählt).
	if can_save():
		_autosave()


## Partie aus einem Spielstand fortsetzen. data = {state, options, extra} (SaveSlots.read().data),
## seat_list mit neu zugeordneten Geräten. Liefert "" oder eine Fehlermeldung (dann finished).
func start_loaded(seat_list: Array, data: Dictionary, slot: int) -> String:
	seats = seat_list
	options = data.get("options", {}).duplicate()
	var cfg: Dictionary = Game.load_config("res://data/balance.json", str(options.get("board", "")))
	var r: Dictionary = SaveGame.from_dict(data.get("state", {}), cfg) if not cfg.is_empty() else {"game": null, "err": "Konfiguration fehlerhaft."}
	if r.game == null or r.game.players.size() != seats.size():
		push_warning("Spielstand nicht ladbar: %s" % r.get("err", "Plätze passen nicht"))
		finished.emit.call_deferred()
		return str(r.get("err", "Plätze passen nicht."))
	game = r.game
	# Gespeichert mit offenem Angebot (Pausemenü, Hauptmenü): Wer hätte geantwortet, sitzt jetzt vielleicht woanders;
	# das Angebot ist zurückgezogen, die Karten lagen nie in der Mitte und bleiben, wo sie sind.
	var offer_dropped: bool = game.phase == P.TRADE_PENDING
	if offer_dropped:
		game.cancel_trade()  # vor dem Verbinden der Ereignisse: kein Protokolleintrag, nur der Hinweis unten
	_apply_names()
	game.event.connect(_on_event)
	Audio.attach(game)
	achievements = Achievements.Tracker.new(game, func(i): return not is_bot(i), options)
	save_slot = slot
	var extra: Dictionary = data.get("extra", {})
	for i in seats.size():
		if is_cpu(i):
			bot = Bot.new(int(extra.get("bot_seed", 7)), Bot.load_weights())
			bot.rng.state = int(extra.get("bot_state", bot.rng.state))
			bot.set_levels_from_seats(seats)
			break
	_saved_stats = extra.get("stats", {})
	_saved_recap = extra.get("recap", [])
	# Testhilfen vor dem Speichern: zählt auch nach dem Laden nicht für Erfolge und Statistik.
	achievements.tainted = bool(extra.get("tainted", false))
	_begin()
	if offer_dropped and hud != null:
		hud.toast("Das offene Angebot wurde beim Laden zurückgezogen.", 4.0)
	return ""


## Gemeinsamer Teil von start/start_loaded: Ansicht, HUD, Effekte, Eingaben, erster Schritt.
func _begin() -> void:
	# Rückgängig (B / Rechtsklick / Knopf „Zurück“) für Bauen und Bankhandel im eigenen Zug.
	game.undo_enabled = true
	# Aufzeichnende Spielklasse fürs Nachdenken im Hintergrund jetzt übersetzen (sonst ruckelt der erste Computerzug).
	BotThinker.recorder_script()
	# Weichzeichner des Klau-Minispiels einmal unsichtbar zeichnen (sonst ruckelt der erste Klau).
	if DisplayServer.get_name() != "headless":
		(func(): if is_instance_valid(hud): StealShow.warm(hud)).call_deferred()
	# Klau-Minispiel (K-05): Menschen ziehen selbst eine Karte aus dem Fächer, Computer sofort.
	# Online-Gäste ziehen auch selbst (ihr Platz ist hier „net“, kein Computer).
	game.steal_pick = []
	for i in seats.size():
		if not _computer_seat(i) and not bool(seats[i].get("ai", false)):
			game.steal_pick.append(i)
	stats = {"rolls": [], "gained": [], "vp": []}
	for k in 13:
		stats.rolls.append(0)
	for p in game.players:
		stats.gained.append(0)
	# Geladene Partie: Statistik weiterzählen (ältere Spielstände haben keine).
	for k in _saved_stats:
		if k in stats and _saved_stats[k] is Array and (k == "vp" or _saved_stats[k].size() == stats[k].size()):
			stats[k] = _saved_stats[k].duplicate(true)
	for p in seats.size():
		if net_client != null and p != net_seat:
			continue
		_since[p] = Recap.new()
		_since[p].from_dict(_saved_recap[p] if _saved_recap is Array and p < _saved_recap.size() else {}, game, p, _res_open())
	Tempo.catch_up = false
	Settings.apply_speed({"bot_speed": settings.get("bot_speed", options.get("speed", "normal"))})
	_speed_used = Tempo.stage
	if bot_delay < 0.0:
		bot_delay = _auto_delay()

	view = BoardView.new()
	view.fit_margins = Hud.BOARD_MARGINS
	view.fit_blocks = Hud.BOARD_BLOCKS
	view.dice_rest = Hud.DICE_REST
	view.piece_symbols = bool(settings.get("piece_symbols", true))
	add_child(view)
	_ship_sounds = ShipSounds.new()
	_ship_sounds.sparse = true
	add_child(_ship_sounds)
	view.build(game)
	if is_online():
		pointer = NetPointer.new(view, net_host, net_client)
		pointer.picker = func() -> int: return mode_player if mode == "board" else -1
		pointer.local = func(p: int) -> bool: return p >= 0 and p < seats.size() and not is_bot(p) and (net_client == null or p == net_seat)
		pointer.turn = func() -> int: return int(game.active) if game != null else -1
		pointer.look = func(p: int) -> Array: return [game.players[p].color(), _name(p)]
	# Rechter Stick verschiebt die Kamera (wie Ziehen mit der Maus); Klick auf den Stick öffnet die Volkskarte.
	view.stick_vector = func() -> Vector2: return InputRouter.camera_vector_all() if _mouse_camera() else Vector2.ZERO
	view.dice_hit.connect(_on_dice_hit)
	view.dice_landed.connect(_on_dice_landed)
	Audio.quiet_accept = _accept_throws_dice
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	hud = Hud.new()
	hud.open_res = bool(options.get("open_res", true))
	_sync_hands()
	hud.theme = UiTheme.make_theme()
	_canvas.add_child(hud)
	hud.ability_ready.connect(func(p): if not is_bot(p): Audio.play("bonus", -14.0))
	fx = Fx.new()
	add_child(fx)
	fx.attach(game, view, hud)
	fx.ability_shown.connect(Audio.play_ability)
	fx.covered_fn = _fx_covered
	fx.gains_hidden_fn = func() -> bool: return hud.overlay_visible() or is_paused()
	fx.can_see = can_see_cards
	# Figuren, Markierungen und Sturm einmal verdeckt zeichnen: keine Shader-Ruckler beim ersten Auftauchen.
	Warmup.start(view, game)
	hud.prewarm(game)

	InputRouter.pressed.connect(_on_pressed)
	InputRouter.released.connect(_on_released)
	InputRouter.device_connection.connect(_on_device_connection)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.any_button.connect(_on_any_button_volk)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.camera_home.connect(_on_camera_home)
	InputRouter.touch_mode_changed.connect(_on_touch_mode)
	InputRouter.touch_gesture.connect(_on_touch_gesture)
	InputRouter.focus_changed.connect(_on_focus_changed)
	InputRouter.woke.connect(_on_woke)
	if fly_in and not bool(settings.get("reduce_motion", false)):
		_start_flight()
	else:
		_advance()


## Kamera fliegt zur Insel, Felder und Zahlen fallen an ihren Platz; A, Start oder Zurück überspringt.
func _start_flight() -> void:
	mode = "flight"
	# Fast durchsichtig statt unsichtbar: Schrift und Bilder der Oberfläche werden schon jetzt geladen.
	hud.modulate.a = 0.01
	_flight = IntroFlight.new()
	add_child(_flight)
	_flight.done.connect(_advance)
	_flight.start(view)
	var row := HBoxContainer.new()
	row.name = "flight_hint"
	row.theme = hud.theme
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -52.0
	row.offset_bottom = -22.0
	Hud.key_row(row, _kind_for(), "A: überspringen", UiTheme.KEY_GLYPH, UiTheme.FS_BODY)
	_canvas.add_child(row)


func _end_flight() -> void:
	var f = _flight
	_flight = null
	f.stop()
	f.queue_free()
	_canvas.get_node("flight_hint").queue_free()
	create_tween().tween_property(hud, "modulate:a", 1.0, HUD_FADE)


## Auf dem Brett (ControllerType.on_board).
func _enter_tree() -> void:
	ControllerType.on_board = not is_paused()


func _exit_tree() -> void:
	_thinker.cancel()
	# Partie verlassen: Was nur noch rücknehmbar zurückgehalten war, gilt jetzt (nach dem Laden gibt es kein Rückgängig).
	if achievements != null:
		achievements.flush()
	# Die Aktionsleiste wartet außerhalb des Baums auf ihren nächsten Einsatz (_main_menu): mit freigeben.
	if is_instance_valid(_main_bar) and _main_bar.get_parent() == null:
		_main_bar.free()
	_main_bar = null
	if pointer != null:
		pointer.close()
		pointer = null
	Tempo.catch_up = false
	ControllerType.on_board = false
	if Audio.quiet_accept == _accept_throws_dice:
		Audio.quiet_accept = Callable()
	if InputRouter.pressed.is_connected(_on_pressed):
		InputRouter.pressed.disconnect(_on_pressed)
		InputRouter.released.disconnect(_on_released)
		InputRouter.device_connection.disconnect(_on_device_connection)
		InputRouter.pointer_moved.disconnect(_on_pointer)
		InputRouter.any_button.disconnect(_on_any_button_volk)
		InputRouter.wheel.disconnect(_on_wheel)
		InputRouter.pointer_drag.disconnect(_on_drag)
		InputRouter.camera_home.disconnect(_on_camera_home)
		if InputRouter.touch_mode_changed.is_connected(_on_touch_mode):
			InputRouter.touch_mode_changed.disconnect(_on_touch_mode)
			InputRouter.touch_gesture.disconnect(_on_touch_gesture)
		InputRouter.focus_changed.disconnect(_on_focus_changed)
		InputRouter.woke.disconnect(_on_woke)
	Engine.time_scale = 1.0


# --- Fokusverlust, Minimieren, Standby ---------------------------------------------------

## Fenster verliert den Fokus oder wird minimiert: Die Partie pausiert (Pausemenü), alles Bewegte steht still,
## bis das Fenster zurück ist; weiter geht es erst mit „Fortsetzen“. Online laufen die anderen weiter.
func _on_focus_changed(focused: bool) -> void:
	if not focused:
		_hand.drop()  # gehaltene Würfel nicht durch das Loslassen beim Fokusverlust werfen
	if not _blur_pauses():
		Engine.time_scale = 1.0
		return
	Engine.time_scale = 1.0 if focused else 0.0
	if not focused:
		_pause_for_blur()


## Nach Standby/Ruhezustand: pausieren, damit niemand mitten im Zug überrascht wird.
func _on_woke() -> void:
	_hand.drop()
	if _blur_pauses():
		_pause_for_blur()


func _blur_pauses() -> bool:
	return InputRouter.pause_on_blur() and game != null and net_host == null and net_client == null


func _pause_for_blur() -> void:
	if is_paused() or mode in ["lost", "flight", "gameover"]:
		return
	open_pause(_blur_device())


## Wer bedient das Pausemenü nach Fokusverlust: der Mensch am Zug, sonst der erste Mensch, sonst die Tastatur.
func _blur_device() -> int:
	for p in [mode_player, game.active]:
		if int(p) >= 0 and int(p) < seats.size() and not is_bot(int(p)) and not _lost_seats.has(int(p)):
			return int(seats[int(p)].device)
	for i in seats.size():
		if not is_bot(i) and not _lost_seats.has(i):
			return int(seats[i].device)
	return InputRouter.KEYBOARD


# --- Hilfen ---------------------------------------------------------------------

## Spielernamen aus den Plätzen übernehmen: Menschen ihren Namen (sonst „Spieler N“), Computer „Computer“.
## Ohne Namen in den Plätzen (Tutorial, ältere Tests) bleibt es beim Volksnamen, außer bei Computern.
func _apply_names() -> void:
	for i in mini(seats.size(), game.players.size()):
		if is_cpu(i):
			# Aufgegebener Platz: Name des Menschen bleibt („Anna (Computer)“ in „… ist am Zug“).
			var kept := PlayerNames.clean(str(seats[i].get("name", ""))) if bool(seats[i].get("resigned", false)) else ""
			game.players[i].player_name = kept if kept != "" else PlayerState.BOT_NAME
		elif seats[i].has("name"):
			var n := PlayerNames.clean(str(seats[i].name))
			game.players[i].player_name = n if n != "" else PlayerNames.default_name(i)


## Gerät von Platz p in Worten: „Controller 1“, „Tastatur“, „Computer“.
func device_text(p: int) -> String:
	if is_cpu(p) or (is_remote(p) and bool(seats[p].get("cpu", false))):
		return "Computer"
	if is_remote(p):
		return "Online"
	var dev := int(seats[p].device)
	if dev == InputRouter.KEYBOARD:
		return "Tastatur"
	var pads: Array = InputRouter.connected_joypads()
	var k := pads.find(dev)
	return "Controller %d" % ((k if k >= 0 else dev) + 1)

func _name(p: int) -> String:
	return game.players[p].display_name() if p >= 0 else "niemand"


## Protokollzeile zu einem Spieler bei einer 7 (h aus dem Ereignis „seven“: player, cards, limit, discard).
## base: Grenze der Regel; wer früher abwerfen muss (Handelsliga), wirft „schon“ ab, wer später muss „erst“.
static func seven_line(who: String, h: Dictionary, base := 7) -> String:
	var cards := UiTheme.cards(int(h.cards))
	if int(h.discard) > 0:
		return "%s: %s, wirft %d ab." % [who, cards, int(h.discard)]
	if int(h.limit) < base:
		return "%s: %s, wirft schon ab %d ab." % [who, cards, int(h.limit) + 1]
	return "%s: %s, wirft erst ab %d ab." % [who, cards, int(h.limit) + 1]


func _device_owns(p: int, device: int) -> bool:
	return p >= 0 and p < seats.size() and not is_bot(p) and int(seats[p].device) == device


## Teilt sich Platz p sein Gerät mit einem anderen Menschen (zu zweit an einem Controller)?
func _shared_device(p: int) -> bool:
	if p < 0 or p >= seats.size() or is_bot(p):
		return false
	for i in seats.size():
		if i != p and not is_bot(i) and int(seats[i].device) == int(seats[p].device):
			return true
	return false


## Kann diese Partie gespeichert werden?
func can_save() -> bool:
	return save_slot > 0 and SaveSlots.enabled() and game != null and game.phase != P.GAME_OVER


## Speichert die Partie auf ihrem Platz. Liefert "" oder eine Fehlermeldung.
func save_now() -> String:
	if not can_save():
		return "Speichern nicht möglich."
	var plain: Array = []
	for i in seats.size():
		# Ein Platz, den der Computer nur vertritt (Gast getrennt), bleibt im Spielstand ein Mensch.
		var cpu := is_cpu(i) and not bool(seats[i].get("away", false))
		# Aufgegeben: Der Computer spielt, der Name des Menschen bleibt (K-06).
		var resigned := cpu and bool(seats[i].get("resigned", false))
		plain.append({"people": str(seats[i].people), "bot": cpu, "name": "" if cpu and not resigned else game.players[i].player_name})
		if resigned:
			plain[-1]["resigned"] = true
		if cpu:
			plain[-1]["level"] = str(seats[i].get("level", Bot.DEFAULT_LEVEL))
		elif seats[i].has("gid"):
			# Platz eines Online-Gastes: „Online fortsetzen“ hält ihn für ihn frei.
			plain[-1]["online"] = true
	var extra := {"stats": stats.duplicate(true), "tainted": achievements.tainted,
		"recap": range(seats.size()).map(recap_data)}
	if bot != null:
		extra.merge({"bot_seed": bot.rng.seed, "bot_state": bot.rng.state})
	return SaveSlots.write(save_slot, {"meta": SaveSlots.make_meta(game, seats), "state": SaveGame.to_dict(game),
		"seats": plain, "options": options, "extra": extra})


## Automatisch speichern. Ein Fehler erscheint als Hinweis, aber nicht jeden Zug derselbe.
func _autosave() -> void:
	if not can_save():
		return
	var err := save_now()
	if err != "" and err != _autosave_err:
		hud.toast("⚠ Nicht gespeichert: %s" % err, 6.0)
	_autosave_err = err
	if err == "":
		_quit_unsaved = false


## Darf der Bildschirm die Karten von Spieler p offen zeigen? Ja für den einzigen Menschen (die Karten
## bleiben dann ohnehin sichtbar) und für den Menschen am Zug (seine Hand ist offen). Sonst nur Anzahlen.
func can_see_cards(p: int) -> bool:
	if game == null or p < 0 or is_bot(p):
		return false
	return single_human() == p or p == int(game.active)


## Hinweis zum Diebstahl für Dieb oder Opfer (Mensch). Mit Rohstoff bei „Rohstoffe offen“ oder wenn der
## Bildschirm ihm gehört (can_see_cards); sonst nur die Anzahl, wie im Protokoll. Zwischen Computern: kein Hinweis.
func stolen_toast(thief: int, victim: int, count: int, cards: Array) -> String:
	if is_bot(thief) and is_bot(victim):
		return ""
	var what := "%d %s" % [count, "Karte" if count == 1 else "Karten"]
	if count <= 0:
		what = "nichts"
	if hud.open_res or can_see_cards(thief) or can_see_cards(victim):
		var counts := Res.empty()
		for r in cards:
			counts[int(r)] += 1
		if not cards.is_empty():
			what = Res.describe(counts)
	if can_see_cards(thief):
		return "Du ziehst bei %s: %s" % [hud.player_name(victim), what]
	if can_see_cards(victim):
		return "%s hat dir %s gestohlen" % [hud.player_name(thief), what]
	return "%s hat %s %s gestohlen" % [hud.player_name(thief), hud.player_name(victim), what]


## Spielt an Platz p kein Mensch an diesem Rechner (Computer oder Online-Mitspieler)?
func is_bot(p: int) -> bool:
	return is_cpu(p) or is_remote(p)


# --- Online -----------------------------------------------------------------------
# Plätze mit "net": true spielt ein Mensch an einem anderen Rechner. Für diesen Bildschirm verhalten sie sich
# wie Computer (kein Abdeckbild, keine Eingabe, Karten verdeckt), nur kommen ihre Züge aus dem Netz:
# Beim Host als geprüfter Wunsch (net_gate/net_apply), beim Gast als Schritt des Hosts (_net_pump).

## Sitzt an Platz p ein Mitspieler an einem anderen Rechner?
func is_remote(p: int) -> bool:
	return p >= 0 and p < seats.size() and bool(seats[p].get("net", false))


## Spielt an Platz p der Computer dieses Rechners?
func is_cpu(p: int) -> bool:
	return p >= 0 and p < seats.size() and bool(seats[p].get("bot", false))


## Computerplatz, egal an welchem Rechner (beim Gast sind die Computer des Hosts entfernte Plätze).
func _computer_seat(p: int) -> bool:
	return is_cpu(p) or (p >= 0 and p < seats.size() and bool(seats[p].get("cpu", false)))


func is_online() -> bool:
	return net_host != null or net_client != null


## Name für „… ist am Zug“: Computer mit eigenem Namen bekommen den Zusatz, Mitspieler nicht.
func _who(p: int) -> String:
	return _name(p) if game.players[p].is_computer() or not _computer_seat(p) else "%s (Computer)" % _name(p)


## Partie als Gast: game ist der Spiegel des Hosts (client.game), seat der eigene Platz.
func start_net(seat_list: Array, opts: Dictionary, client) -> void:
	seats = seat_list
	options = opts
	net_client = client
	net_seat = int(client.seat)
	game = client.game
	# Wiederverbunden: Der Host schickt die eigene Merkliste mit (schon gefiltert auf das, was dieser Platz sehen darf).
	_saved_recap = range(seats.size()).map(func(p): return client.recap if p == net_seat else {})
	game.event.connect(_on_event)
	Audio.attach(game)
	achievements = Achievements.Tracker.new(game, func(i): return not is_bot(i), opts)
	client.rejected.connect(_net_rejected)
	client.note.connect(_net_note)
	# Mitten in eine laufende Partie (Wiederverbinden): keine Vorstellung mehr.
	_intro_done = game.phase != P.START_ROLL
	_begin()


## Abwerfen nach einer 7: online werfen alle gleichzeitig ab, also diesen Platz in der Reihe vorziehen.
func _discard(p: int, counts: Array) -> Dictionary:
	if net_host != null and game.discard_queue.has(p):
		game.discard_queue.erase(p)
		game.discard_queue.push_front(p)
	return game.discard(p, counts)


## Online: Wer an diesem Rechner sitzt, wirft zuerst ab, dann die Computer; auf andere Rechner wird gewartet.
func _net_sort_discards() -> void:
	if net_host == null or game.phase != P.DISCARD or game.discard_queue.size() < 2:
		return
	var rank := func(q: int) -> int: return 0 if not is_bot(q) else (1 if is_cpu(q) else 2)
	var sorted: Array = game.discard_queue.duplicate()
	sorted.sort_custom(func(a, b): return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else game.discard_queue.find(a) < game.discard_queue.find(b))
	if sorted != game.discard_queue:
		game.discard_queue = sorted


## Host: Darf der Wunsch eines Gastes jetzt drankommen? (NetHost.Gate)
func net_gate(seat: int, a: String) -> int:
	if game == null or is_paused():
		return NetHost.Gate.HOLD
	if a == "roll":
		if mode == "rolling" and mode_player == seat and is_remote(seat):
			_throw()
			return NetHost.Gate.TAKEN if mode == "throwing" else NetHost.Gate.HOLD
		return NetHost.Gate.HOLD
	if mode == "net":
		return NetHost.Gate.APPLY
	# Gleichzeitiges Abwerfen: Ein Gast wirft ab, während hier noch jemand wählt oder ein Computer abwirft.
	if a == "discard" and game.phase == P.DISCARD and mode in ["widget", "board", "cover", "bot"]:
		return NetHost.Gate.APPLY
	return NetHost.Gate.HOLD


## Host: Wunsch eines Gastes ausführen (geprüft durch NetRules) und die Ereignisse des Schritts festhalten.
func net_apply(seat: int, a: String, args: Array) -> Dictionary:
	var waited := mode == "net"
	var before: Array = _bot_events.duplicate()
	_bot_events.clear()
	_bot_stepping = true
	var r: Dictionary = NetRules.apply(game, seat, a, args)
	_bot_stepping = false
	if r.ok and waited:
		_net_after.call_deferred(_bot_events.duplicate())
	elif r.ok and mode != "bot":
		_refresh.call_deferred()
	if not waited:
		_bot_events = before
	return r


func _net_after(events: Array) -> void:
	if mode != "net" or game == null:
		return
	_net_banner(events)
	_advance()


## Banner „… baut eine Straße“ für den Zug eines Mitspielers; hält das Spiel nicht an.
func _net_banner(events: Array) -> void:
	var k := _pace_scale()
	if k <= 0.0 or fx == null or fx.bot_stage == null:
		return
	var info := bot_stage_info(events)
	if info.is_empty() or bool(info.get("band", false)):
		return
	fx.bot_stage.show_action(int(info.actor), info.items, info.target, maxf(float(_pace().get(str(info.pace), 1.2)) * k, 0.8))


## Gast: nächsten Schritt des Hosts übernehmen, sobald hier nichts mehr abläuft (Würfel, Banner, Tafeln).
func _net_pump() -> void:
	if game == null or is_paused() or net_client.inbox.is_empty():
		return
	if _landed_pending and mode == "throwing":
		if _net_roll_ready():
			_land()
		return
	if not mode in NET_PUMP_MODES or hud.overlay_visible():
		return
	var item: Dictionary = net_client.inbox[0]
	if item.t == "dice":
		if game.phase != P.ROLL and game.phase != P.START_ROLL:
			net_client.inbox.pop_front()  # passt zu keinem Wurf mehr (z. B. nach dem Wiederverbinden)
		elif mode == "rolling":
			net_client.inbox.pop_front()
			_net_throw(item.d)
		return
	net_client.inbox.pop_front()
	var mine: bool = item.has("re")
	var keep := _net_keep_ui()
	_bot_events.clear()
	_bot_stepping = true
	var ok: bool = net_client.apply_batch(item)
	_bot_stepping = false
	if not ok or game == null:
		return
	if mine:
		for e in _bot_events:
			# Eigene Entwicklungskarte gekauft: zeigen, was es ist (lokal macht das der Kauf selbst).
			if str(e[0]) == "dev_bought" and int(e[1].get("player", -1)) == net_seat and not game.players[net_seat].dev_cards.is_empty():
				var t: String = game.players[net_seat].dev_cards[-1].type
				if _cards_hidden():
					hud.toast(ControllerType.hint_text(_kind_for(net_seat), "Entwicklungskarte gekauft – Y halten, um sie zu sehen."), 3.5)
				elif Res.DEV_NAMES.has(t):
					hud.toast("Gezogen: %s – %s" % [Res.DEV_NAMES[t], Res.DEV_TEXTS[t]], 3.5)
					_private_toast = true
		if game.phase == P.MAIN and game.active != revealed_for:
			revealed_for = -1
		_advance()
		return
	if keep and _net_keep_ui():
		_refresh()
		return
	var events: Array = _bot_events.duplicate()
	var info := bot_stage_info(events)
	# Züge der Computer im Takt des Hosts zeigen; Züge von Mitspielern und ein Rückstand halten nicht auf.
	if not info.is_empty() and _computer_seat(int(info.actor)) and net_client.inbox.size() < 3 and _stage_bot_action():
		return
	_net_banner(events)
	_advance()


## Gast: Bleibt die eigene Auswahl stehen, wenn inzwischen ein anderer etwas getan hat? (gleichzeitiges Abwerfen)
func _net_keep_ui() -> bool:
	return mode in ["widget", "board"] and game.phase == P.DISCARD and mode_player == net_seat and game.discard_queue.has(net_seat)


## Gast: Die Würfel fliegen mit den Augen des Hosts; gewertet wird bei der Landung mit dem Schritt des Hosts.
func _net_throw(d: Array) -> void:
	_roll_token += 1
	mode = "throwing"
	_hurry_buffered = false
	_stop_shake()
	hud.hide_dice_call()
	hud.set_hint("")
	view.throw_dice(int(d[0]), int(d[1]), _throw_speed(_bot_quick_throw(mode_player)), _own_force if mode_player == net_seat else 0.0)
	_own_force = 0.0
	Audio.play_dice_shake()


## Würfelergebnis übernehmen: lokal und beim Host würfelt der Regelkern, beim Gast kommt der Schritt des Hosts.
func _roll_apply() -> Dictionary:
	if net_client == null:
		return game.roll_for_order() if game.phase == P.START_ROLL else game.roll()
	var ok := false
	while not net_client.inbox.is_empty() and net_client.inbox[0].t == "ev":
		var item: Dictionary = net_client.inbox.pop_front()
		var rolled := _has_roll(item)
		ok = net_client.apply_batch(item)
		if rolled or not ok:
			break
	return {"ok": ok, "err": "" if ok else "Keine Verbindung zum Host."}


static func _has_roll(item: Dictionary) -> bool:
	for e in item.get("ev", []):
		if str(e[0]) == "rolled" or str(e[0]) == "start_rolled":
			return true
	return false


## Gast: Ist das Ergebnis des laufenden Wurfs schon vom Host da?
func _net_roll_ready() -> bool:
	for item in net_client.inbox:
		if item.t != "ev":
			return false
		if _has_roll(item):
			return true
	return false


## Host: Der Gast an Platz p ist getrennt. Der Platz bleibt seiner; bis er zurück ist, spielt der Computer.
func net_away(p: int) -> void:
	if not is_remote(p) or game == null:
		return
	seats[p]["net"] = false
	seats[p]["bot"] = true
	seats[p]["away"] = true
	_stall_text = ""  # getrennt: Ab hier gilt die Meldung dazu
	seats[p].erase("back")
	if bot == null:
		bot = Bot.new(int(game.turn_number) * 31 + 7, Bot.load_weights())
	_thinker.hold()  # Der Bot denkt evtl. gerade im Hintergrund: erst warten, dann Stufen ändern.
	bot.set_levels_from_seats(seats)
	if hud != null:
		hud.toast("%s ist getrennt – der Computer übernimmt." % _name(p), 4.0)
	if mode == "net" or (mode == "rolling" and mode_player == p):
		_advance()


## Host: Der Gast ist wieder da. Er übernimmt, sobald der laufende Schritt des Computers fertig ist.
func net_back(p: int) -> void:
	if p < 0 or p >= seats.size() or not bool(seats[p].get("away", false)):
		return
	seats[p]["back"] = true
	if hud != null:
		hud.toast("%s ist wieder da." % _name(p), 3.0)
	if mode in ["widget", "board", "cover", "offer", "net"]:
		_net_returns()


func _net_returns() -> void:
	for s in seats:
		if bool(s.get("back", false)):
			s.erase("back")
			s.erase("away")
			s["bot"] = false
			s["net"] = true


## Gast: Hinweis des Hosts (jemand ist getrennt oder wieder da).
func _net_note(text: String, _data: Dictionary) -> void:
	if hud != null and text != "":
		hud.toast(text, 4.0)


## Gast: Die Verbindung ist abgerissen; die Sitzung versucht es von selbst weiter.
func net_reconnecting() -> void:
	_stall_text = ""
	if hud == null:
		return
	hud.set_prompt("Verbindung verloren – neuer Versuch läuft …")
	hud.toast("Verbindung verloren. Das Spiel verbindet sich neu, dein Platz bleibt reserviert.", 8.0)


## Gast: Vom Host kommt gerade nichts (Aussetzer, noch keine Trennung) bzw. wieder etwas.
func net_stalled(active: bool) -> void:
	_show_stall(NET_STALL, active)


## Host: Von einem Gast kommt gerade nichts (Aussetzer) bzw. wieder etwas.
func net_seat_stalled(_p: int, active: bool, who: String) -> void:
	_show_stall(NET_SEAT_STALL % who, active)


## Meldung zum Aussetzer an (bleibt stehen, siehe _process) bzw. aus mit „Verbindung wieder da.“
func _show_stall(text: String, active: bool) -> void:
	if active:
		_stall_text = text
	elif _stall_text == text:
		_stall_text = ""
	else:
		return
	if hud != null:
		hud.toast(text if active else NET_BACK, 4.0 if active else 1.5, true)


func _net_rejected(_id: int, err: String) -> void:
	if hud == null or game == null:
		return
	if err != "":
		hud.toast(err)
	if mode in NET_PUMP_MODES:
		_advance()


## Einziger menschlicher Platz (Testpartie oder Lobby mit Bots), sonst -1. Dann braucht es keine
## Abdeckbilder: Die eigenen Karten bleiben sichtbar, auch während die Computer ziehen.
func single_human() -> int:
	var found := -1
	for i in seats.size():
		if not is_bot(i):
			if found >= 0:
				return -1
			found = i
	return found


## Controller-Typ, dessen Beschriftung Hinweise für Platz p zeigen (Bots/kein Platz: der einzige Mensch).
func _kind_for(p := -1) -> String:
	if p < 0 or is_bot(p) or p >= seats.size():
		p = single_human() if single_human() >= 0 else mode_player
	# Mehrere Menschen und gerade ein Computer dran: Tastenbilder des zuletzt aktiven Menschen
	# (nicht „generic“ vom Computerplatz, sonst zeigt die Tastatur ein Steuerkreuz und „Start“).
	if p >= 0 and p < seats.size() and is_bot(p):
		p = _you if _you >= 0 and _you < seats.size() and not is_bot(_you) else _first_human()
	if p < 0 or p >= seats.size():
		return "generic"
	return InputRouter.device_kind(int(seats[p].device))


## Zu zweit an einem Gerät mitten im eigenen Zug: Mit offenen Rohstoffen und ohne Entwicklungskarten gibt es
## nichts, was der andere Mensch nicht sehen dürfte. Zugbeginn (Würfeln) behält das Abdeckbild als Übergabe.
func _nothing_secret(p: int) -> bool:
	return hud.open_res and _shared_device(p) and int(game.active) == p and _mid_turn() \
		and game.players[p].dev_cards.is_empty()


## Mitten im Zug des aktiven Spielers (nach dem Würfeln): Hauptphase oder Sturm versetzen und ziehen nach einer 7.
func _mid_turn() -> bool:
	return game.phase in [P.MAIN, P.MOVE_STORM, P.STEAL]


func _first_human() -> int:
	for i in seats.size():
		if not is_bot(i):
			return i
	return -1


## Hinweiszeile in der Beschriftung des Controllers, der gerade gefragt ist.
func _hint(text: String) -> void:
	_hint_owner(mode_player)
	hud.set_hint_keys(_kind_for(mode_player), text)


## Sofa: Mehrere Menschen an diesem Rechner?
func sofa() -> bool:
	var n := 0
	for i in seats.size():
		if not is_bot(i):
			n += 1
	return n >= 2


## Wappen vor der Tastenzeile: Sofa und ein Mensch an diesem Rechner ist gefragt (sonst keins).
func _hint_owner(p: int) -> void:
	if sofa() and p >= 0 and p < seats.size() and not is_bot(p) and game != null:
		hud.set_hint_owner(game.players[p].people_id, game.players[p].color())
	else:
		hud.set_hint_owner("")


func is_test() -> bool:
	return bool(options.get("test", false))


func _required_player() -> int:
	match game.phase:
		P.DISCARD:
			# Gast: Der eigene Platz wirft ab, sobald er in der Reihe steht (alle gleichzeitig).
			if net_client != null and game.discard_queue.has(net_seat):
				return net_seat
			return game.discarding_player()
		P.TRADE_PENDING:
			return int(game.pending_trade.to)
	return game.active


func _result(r: Dictionary) -> bool:
	if not r.ok:
		hud.toast(r.err)
	return r.ok


func _refresh() -> void:
	view.sync(game)
	# „Wer bin ich?“: der Mensch, dessen Karten gerade gelten; bei Computerzügen bleibt der letzte Mensch markiert.
	if revealed_for >= 0 and not is_bot(revealed_for):
		_you = revealed_for
	elif mode == "cover" and mode_player >= 0 and not is_bot(mode_player):
		_you = mode_player  # zu zweit an einem Gerät: schon beim Abdeckbild der Mensch, der gleich dran ist
	elif _you < 0:
		_you = single_human()
	hud.you = _you
	hud.update_players(game)
	# Rohstoffe offen: die Option „nur beim Halten“ verdeckt nur noch die Entwicklungskarten.
	var hidden := _cards_hidden()
	var show: bool = revealed_for >= 0 and mode != "cover" and (hud.open_res or not hidden)
	if show:
		hud.show_hand(game, revealed_for, not hidden and revealed_for != _res_only_for)
	else:
		hud.hide_hand()
	_apply_privacy()


## Finger bzw. Taste/Maus gewechselt: „nur beim Halten“ gilt für Finger nicht, die Hand neu zeigen.
func _on_touch_mode(_on: bool) -> void:
	if game != null and hud != null:
		_refresh()


## Option "Karten nur beim Halten zeigen": verdeckt, solange der aufgedeckte Spieler Y nicht hält.
func _cards_hidden() -> bool:
	if not options.get("hold_to_show", false):
		return false
	# Finger: Es gibt kein Y zum Halten (Mattis 24.12.2026: am Handy aus), die Karten bleiben sichtbar.
	if revealed_for >= 0 and revealed_for < seats.size() and int(seats[revealed_for].device) == InputRouter.KEYBOARD \
			and InputRouter.touch_mode:
		return false
	return not (revealed_for >= 0 and revealed_for < seats.size() and _y_devices.has(int(seats[revealed_for].device)))


## Auswahlfenster mit eigenen Karten (Kartentypen, Bestände) gelten als privat.
## Mit offenen Rohstoffen sind Rohstoff-Auswahlen öffentlich; privat bleibt nur, was Entwicklungskarten zeigt.
func _mark_private(w: Control, dev := false) -> void:
	if hud.open_res and not dev:
		return
	w.set_meta("private", true)
	_apply_privacy()


func _apply_privacy() -> void:
	var hidden := _cards_hidden()
	if is_instance_valid(_widget) and _widget.get_meta("private", false):
		_widget.visible = not hidden
	if hidden and _private_toast:
		hud.hide_toast()
		_private_toast = false


## Effekte ruhen, solange ein Abdeckbild offen ist: Zugwechsel/Angebot, Pause oder ein Dialog
## (Menü, Rohstoffwahl). Beim Spielende laufen Jubel und Banner weiter.
func _fx_covered() -> bool:
	if mode == "gameover":
		return false
	return hud.overlay_visible() or is_paused() or (is_instance_valid(_widget) and not _widget_bar)


func _set_widget(w: Control, bar := false) -> void:
	_widget = w
	_widget_bar = bar
	# Während der Platzwahl auf dem Brett läuft die Umgebung (Wind, Schafe, Möwen) halb so stark.
	if view:
		_set_calm(1.0)
	hud.set_action(w, bar)


func _clear_interaction() -> void:
	_set_widget(null)
	hud.hide_dice_call()
	_stop_shake()
	view.set_targets("", [], Color.WHITE)
	_board_kind = ""
	_board_ids = []
	_board_sel = -1


# --- Ablauf -----------------------------------------------------------------------

## Leitet aus dem Spielzustand ab, wer was als Nächstes tun muss, und zeigt es an.
func _advance() -> void:
	# Gast: Solange der Host einen eigenen Wunsch noch nicht beantwortet hat, bleibt alles stehen
	# (die Antwort ruft _advance erneut auf; _net_pump/_net_rejected).
	if net_client != null and net_client.waiting() and _flight == null and mode in NET_PUMP_MODES:
		return
	if _flight != null:
		_end_flight()
	_net_returns()
	_clear_interaction()
	if not _lost_seats.is_empty():
		_show_lost()
		return
	if game.phase == P.GAME_OVER:
		_show_game_over()
		return
	_net_sort_discards()
	if game.phase == P.MAIN and not _trade_queue.is_empty():
		# „An alle“: nach einer Absage gleich den Nächsten fragen (ohne Abdeckbild dazwischen).
		_bot_quick = true
		_offer_next()
		return
	if game.phase == P.TRADE_PENDING:
		var to := int(game.pending_trade.to)
		if is_bot(to):
			_bot_act(to)
			if _trade_open and revealed_for == int(game.active):
				_player_trade_flow(int(game.active), to)
			return
		if _shared_device(to):
			# Zu zweit an einem Gerät: Mit offenen Rohstoffen ist am Angebot nichts geheim – der Empfänger
			# antwortet ohne Abdeckbild (Entwicklungskarten bleiben verdeckt). Sonst erst das Abdeckbild.
			if revealed_for != to:
				if hud.open_res:
					revealed_for = to
					_res_only_for = to
				else:
					_cover(to)
					return
		else:
			revealed_for = -1
		_show_offer()
		return
	var p := _required_player()
	if game.phase == P.START_ROLL and not _intro_done:
		if _needs_intro():
			_show_intro()
			return
		_intro_done = true
	if game.phase == P.START_ROLL:
		# Startwurf: reihum mit dem echten Würfelablauf, ohne Abdeckbild (nichts Geheimes zu sehen).
		hud.hide_overlay()
		if revealed_for < 0:
			revealed_for = single_human()
		mode_player = p
		_start_roll(p)
		_refresh()
		return
	if is_bot(p) and game.phase != P.ROLL:
		_bot_act(p)
		return
	if is_bot(p):
		# Computer würfeln wie alle anderen (schwebende Würfel, Wurf von selbst nach ai_delay).
		revealed_for = single_human()
		hud.hide_overlay()
		mode_player = p
		_start_roll(p)
		_refresh()
		return
	# Abwerfen zu zweit an einem Gerät mit offenen Rohstoffen: nichts Geheimes, also ohne Abdeckbild.
	var res_only_ok: bool = hud.open_res and game.phase == P.DISCARD and _shared_device(p)
	if revealed_for != p or (_res_only_for == p and not res_only_ok):
		if single_human() == p:
			revealed_for = p
			_res_only_for = -1
		elif res_only_ok:
			revealed_for = p
			_res_only_for = p
		elif _nothing_secret(p):
			# Mitten im eigenen Zug zurück (z. B. nach einem Angebot) und keine Entwicklungskarten: nichts zu verdecken.
			revealed_for = p
			_res_only_for = -1
		else:
			_cover(p)
			return
	hud.hide_overlay()
	mode_player = p
	var pl = game.players[p]
	match game.phase:
		P.SETUP_SETTLEMENT:
			var round_no := 1 if game.setup_step < game.players.size() else 2
			var what := "%s: Setze deine %s Siedlung." % [_name(p), "erste" if round_no == 1 else "zweite"]
			var spots: Array = game.valid_settlement_spots(p)
			_pick_board("vertex", spots, what, func(v): _do(game.place_setup_settlement(v)), Callable(),
				best_setup_spot(game, spots))
			hud.cue(what, p)
		P.SETUP_ROAD:
			var what := "%s: Setze eine Straße an die neue Siedlung." % _name(p)
			_pick_board("edge", game.valid_road_spots(p), what, func(e): _do(game.place_setup_road(e)))
			hud.cue(what, p)
		P.ROLL:
			if _show_since(p):
				return
			_start_roll(p)
		P.DISCARD:
			var need: int = game.discard_needed[p]
			var picker = _picker()
			picker.title_icon = "sturm"
			picker.setup_counts("Wirf %d Karten ab" % need, pl.res.duplicate(), need, false)
			# Immer klar, wer gerade abwirft: Porträt des Volks und Name (K-08).
			picker.set_chooser(pl.people_id, pl.color(), _name(p))
			picker.confirmed.connect(func(counts): _do(_discard(p, counts)))
			if int(_discard_draft.get("player", -1)) == p and int(_discard_draft.get("turn", -1)) == int(game.turn_number):
				picker.restore(_discard_draft.counts, int(_discard_draft.index))
			else:
				# Vorschlag schon eingestellt (vom größten Stapel): A genügt, ändern geht wie immer.
				var plan: Array = TurnActions.discard_suggestion(pl.res, need)
				var at := 0
				for r in Res.COUNT:
					if int(plan[r]) > int(plan[at]):
						at = r
				picker.restore(plan, at)
			_discard_draft = {}
			hud.set_prompt("Eine 7! %s wirft %d Karten ab." % [_name(p), need])
			hud.cue(hud._prompt.text, p)
		P.MOVE_STORM:
			var what := "%s: Versetze den Sturm auf ein anderes Feld." % _name(p)
			_pick_board("hex", game.valid_storm_hexes(), what, func(h): _do(game.move_storm(h)))
			hud.cue(what, p)
		P.STEAL:
			# Mehrere Gegner: im Fächer selbst wählbar (Hoch/Runter oder Klick aufs Medaillon).
			_steal_fan(p, game.steal_candidates)
		P.ROAD_BUILDING:
			var src: String = "Wegebau" if game.free_roads_source == "dev" else "Pfadfinder"
			var what := ControllerType.hint_text(_kind_for(p), "%s: Gratis-Straße (%s), noch %d. B beendet." % [_name(p), src, game.free_roads])
			var free_spots: Array = game.valid_road_spots(p)
			var on_free := func(e):
				_road_last[p] = int(e)
				_do(game.build_free_road(e))
			_pick_board("edge", free_spots, what, on_free, func(): _do(game.finish_free_roads()),
				TurnActions.road_start_spot(game, p, free_spots, int(_road_last.get(p, -1))))
			hud.cue(what, p)
		P.MAIN:
			# Nach einer Absage steht das Handelsfenster mit dem letzten Angebot wieder da.
			if _trade_open and int(_trade.player) == p and int(_trade.turn) == int(game.turn_number):
				_player_trade_flow(p)
			else:
				_trade_open = false
				_main_menu()
	_refresh()


## Vorstellung vor dem Startwurf: nur wenn Menschen mitspielen (abschaltbar mit options.intro = false).
func _needs_intro() -> bool:
	return bool(options.get("intro", true)) and _has_human()


func _has_human() -> bool:
	for i in seats.size():
		if not is_bot(i):
			return true
	return false


func _show_intro() -> void:
	mode = "intro"
	mode_player = -1
	hud.hide_overlay()
	var list: Array = []
	for i in game.players.size():
		var pl = game.players[i]
		var shared := _shared_device(i)
		var dt := device_text(i)
		list.append({"name": "Computer" if pl.is_computer() else pl.short_name(), "people": pl.people_id,
			"people_name": pl.people_name(), "color": pl.color(), "device": int(seats[i].device), "bot": is_bot(i),
			"shared": shared, "device_text": ("teilen sich %s" % ("die Tastatur" if dt == "Tastatur" else dt)) if shared else dt,
			"accept_key": ControllerType.button_text(InputRouter.device_kind(int(seats[i].device)), &"accept"),
			"touch": ControllerType.eff(InputRouter.device_kind(int(seats[i].device))) == "touch"})
	if intro == null:
		intro = IntroBoard.new()
		_canvas.add_child(intro)
	intro.visible = true
	intro.setup(list)
	# Tastenbilder des gefragten Geräts (Tastatur: Enter), nicht fest „A“.
	hud.set_prompt(ControllerType.hint_text(_kind_for(-1), "Wer spielt mit? Jeder bestätigt mit A."))
	_hint("A: bestätigen · +: Pause")
	_refresh()


## Gerät des nächsten Menschen, der die Vorstellung noch bestätigen muss (Tests, Werkzeuge); sonst NO_DEVICE.
func intro_device() -> int:
	if intro == null or intro.next_open() < 0:
		return NO_DEVICE
	return int(intro.entries[intro.next_open()].device)


func _intro_confirm(device: int) -> void:
	if intro == null or intro.confirm_device(device) < 0:
		return
	Audio.play("ready", -4.0)
	if intro.all_confirmed():
		_intro_done = true
		var board = intro
		intro = null
		mode = ""
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(board):
				board.queue_free()
			if is_inside_tree() and game != null:
				_advance())


## Zugbeginn: die Würfel schweben groß in der Bildmitte, bis der aktive Spieler mit A würfelt (Tastatur:
## Leertaste/Enter) oder den Controller schüttelt; KI-Plätze würfeln nach kurzer Pause von selbst.
func _start_roll(p: int) -> void:
	mode = "rolling"
	_roll_token += 1
	var token := _roll_token
	var dev := int(seats[p].device)
	_hand.view = view
	_hand.cfg = _dice_cfg()
	_hand.drop()
	if is_ai(p):
		_hand.stop_shake()
	else:
		_hand.start_shake(dev)
	view.await_dice()
	var order_roll: bool = game.phase == P.START_ROLL
	# Bühne: wer würfelt (Banner mit Wappen, Würfel in Volksfarbe gerahmt); die alte Plakette des letzten Wurfs weicht.
	if fx != null and fx.stage != null:
		fx.stage.clear_pin()
		fx.stage.show_who(p, is_ai(p) and _computer_seat(p), order_roll)
	if is_ai(p):
		# Der Computer würfelt selbst: kein „A: Würfeln“ für den Menschen; das Banner sagt „Computer würfelt“.
		var who := _who(p)
		hud.set_prompt(("%s würfelt um die Reihenfolge\u00a0…" if order_roll else "%s würfelt\u00a0…") % who)
		_hint((HINT_NET if is_remote(p) else HINT_BOT) + (" · " + HINT_DEBUG if is_test() else ""))
	else:
		hud.set_prompt(("%s: Würfle um die Reihenfolge – wer am höchsten würfelt, beginnt!" if order_roll else "%s ist am Zug – würfle!") % _name(p))
		_hint(HINT_ROLL)
		hud.show_dice_call(DiceInput.roll_call(dev, _hand.can_shake(), InputRouter.device_kind(dev)), view.dice_call_pos, InputRouter.device_kind(dev))
	if is_ai(p) and not is_remote(p):
		var delay: float = bot_delay if is_bot(p) else float(_dice_cfg().get("ai_delay", 0.9))
		# Mit Bühne (nicht in schnellen Tests): das Banner „Computer würfelt“ lange genug lesbar lassen.
		if delay > 0.0:
			delay = maxf(delay, float(_dice_cfg().get("yield", {}).get("who", 1.2)) * _yield_scale(p))
			# Computer im Spiel: kurzes Banner „würfelt“, dann gleich werfen (kein langes Schweben).
			if _bot_quick_roll(p):
				delay = float(_bot_throw_cfg().get("wait", 0.35)) * Tempo.scale()
		get_tree().create_timer(maxf(delay, 0.0)).timeout.connect(func():
			if token == _roll_token:
				_throw())


## KI-Platz (würfelt von selbst)? Computerplätze und Sitzplätze ohne Controller mit "ai": true.
func is_ai(p: int) -> bool:
	return is_bot(p) or (p >= 0 and p < seats.size() and bool(seats[p].get("ai", false)))


## Kurzer Computerwurf (balance.json dice.bot_throw): nur Computerplätze im normalen Spiel, nicht beim Startwurf.
func _bot_quick_roll(p: int) -> bool:
	return _computer_seat(p) and bot_delay > 0.0 and game != null and game.phase == P.ROLL and not _bot_throw_cfg().is_empty()


## Schneller Würfelflug (dice.bot_throw.speed) für Computerplätze, auch beim Startwurf um die Reihenfolge:
## Lesezeiten (Banner „würfelt“, Augen, Reihenfolge) bleiben wie sie sind, nur der Flug ist kürzer.
func _bot_quick_throw(p: int) -> bool:
	return _computer_seat(p) and bot_delay > 0.0 and game != null and (game.phase == P.ROLL or game.phase == P.START_ROLL) \
		and not _bot_throw_cfg().is_empty()


func _bot_throw_cfg() -> Dictionary:
	return _dice_cfg().get("bot_throw", {})


## Wurftempo: Computer werfen schneller als Menschen; nach oben begrenzt (Würfel bleiben erkennbar).
## Unabhängig von der Spielgeschwindigkeit (Mattis 23.12.2026: „Die Würfel sollen sich immer gleich schnell würfeln“):
## Der Flug dauert immer wie bei „Normal“, Host und Gast werfen gleich lang. Das Tempo kürzt nur Pausen davor und danach.
func _throw_speed(quick: bool) -> float:
	var c := _bot_throw_cfg()
	return minf(float(c.get("speed", 1.0)) if quick else 1.0, float(c.get("max_speed", 3.6)))

func _dice_cfg() -> Dictionary:
	return game.cfg.get("dice", {}) if game != null else {}


## Wurf: Augen kommen aus der Spiellogik (draw_dice), die Würfel fliegen; game.roll() erst bei der Landung.
## force (0..1, Halten der Taste): nur die Flugbahn, das Ergebnis bleibt Zufall.
func _throw(force := 0.0) -> void:
	if mode != "rolling" or game == null or (game.phase != P.ROLL and game.phase != P.START_ROLL) or is_paused():
		return
	if net_client != null:
		# Gast: Der Wurf ist ein Wunsch an den Host; die Würfel fliegen, sobald er die Augen schickt.
		if mode_player == net_seat and not net_client.waiting():
			_own_force = force
			game.roll()
			_stop_shake()
			hud.hide_dice_call()
		return
	_roll_token += 1
	mode = "throwing"
	_hurry_buffered = false
	_stop_shake()
	hud.hide_dice_call()
	hud.set_hint("")
	var dd: Array = game.draw_dice(_take_forced_roll())
	if net_host != null:
		net_host.send_dice(mode_player, int(dd[0]), int(dd[1]))
	# Computer werfen ohne Schweben schneller (Ergebnis sofort lesbar).
	view.throw_dice(dd[0], dd[1], _throw_speed(_bot_quick_throw(game.active)), force)
	Audio.play_dice_shake()


## Wirft A gerade die Würfel? Dann spielt Audio keinen Bestätigungston (kein Piepen beim Würfeln).
func _accept_throws_dice() -> bool:
	return (mode == "rolling" or mode == "throwing") and not is_paused()


func _stop_shake() -> void:
	_hand.stop_shake()
	_hand.drop()


func _on_dice_hit(strength: float) -> void:
	Audio.play_dice_hit(strength)


func _on_dice_landed() -> void:
	if mode != "throwing":
		return
	if is_paused() or (net_client != null and not _net_roll_ready()):
		# Pause, oder (Gast) das Ergebnis des Hosts ist noch unterwegs: gleich danach übernehmen.
		_landed_pending = true
		return
	_land()


func _land() -> void:
	_landed_pending = false
	mode = ""
	if game.phase == P.START_ROLL:
		if fx.stage != null:
			fx.stage.hide_who()
			fx.stage.hide_frame()
		_land_start_roll()
		return
	var p: int = game.active
	fx.yield_seq.scale = _yield_scale(p)
	# Tafel bestätigt der aktive Mensch (Tastenbild seines Geräts); Computer bestätigen von selbst.
	fx.yield_seq.confirm_kind = "" if is_ai(p) else InputRouter.device_kind(int(seats[p].device))
	fx.yield_seq.auto_confirm = _yield_auto(p)
	fx.yield_seq.table_mode = str(settings.get("yield_table", "storm"))
	fx.yield_seq.quiet_scale = float(_dice_cfg().get("yield", {}).get("quiet_scale", 0.25)) * Tempo.scale()
	fx.yield_seq.watchers = range(seats.size()).filter(func(i): return not is_ai(i))
	_rolling_now = true
	var r: Dictionary = _roll_apply()
	_rolling_now = false
	if fx.yield_seq.busy:
		hud.set_prompt("%s hat eine %d gewürfelt." % [_name(p), int(game.last_roll[0]) + int(game.last_roll[1])])
		# Zahl, Felder nacheinander, Ertrags- bzw. Sturm-Tafel; erst nach der Bestätigung geht der Zug weiter.
		mode = "yielding"
		mode_player = p
		_yield_result = r
		_hint(HINT_YIELD)
		if not fx.yield_done.is_connected(_on_yield_done):
			fx.yield_done.connect(_on_yield_done)
		# Während des Würfelflugs geklickt bzw. A gedrückt: nicht verwerfen, die Ertragsanzeige läuft gleich schneller.
		if _hurry_buffered:
			_hurry_buffered = false
			fx.yield_seq.skip()
		return
	if fx.stage != null:
		fx.stage.clear_sequence()
	_do(r)


## Option „Ertragstafel: immer“: ausführliche Anzeige, die eigene Tafel wartet auf A.
func _yield_detail() -> bool:
	return str(settings.get("yield_table", "storm")) == "always"

## Sekunden, nach denen die Ertrags-Tafel von selbst weitergeht (< 0 = Mensch bestätigt, nur „immer“).
## Die Spielgeschwindigkeit kürzt die Lesezeit der eigenen Tafel nie.
func _yield_auto(p: int) -> float:
	var y: Dictionary = _dice_cfg().get("yield", {})
	if not is_ai(p):
		return -1.0 if _yield_detail() else float(y.get("own_confirm", 2.0)) * Tempo.read_scale()
	return float(y.get("bot_confirm", 1.6)) * Tempo.scale()


## Startwurf gelandet: Summe beim Spieler stehen lassen, nach der letzten Entscheidung die Reihenfolge zeigen.
func _land_start_roll() -> void:
	var r: Dictionary = _roll_apply()
	var cfg: Dictionary = _dice_cfg().get("start_roll", {})
	var secs := float(cfg.get("show", 1.0)) * Tempo.scale()
	if game.phase != P.START_ROLL:
		# Die ganze Reihenfolge muss man lesen können.
		secs = maxf(float(cfg.get("order", 3.0)) * Tempo.scale(), float(cfg.get("order_min", 1.2)))
	elif fx.start_seq != null and fx.start_seq.started.get("tie", 0) > _start_ties:
		_start_ties = int(fx.start_seq.started.tie)
		secs = float(cfg.get("tie", 2.0)) * Tempo.scale()
	_start_wait(r, secs if bot_delay > 0.0 else 0.0)


func _start_wait(r: Dictionary, secs: float) -> void:
	_start_result = r
	if secs <= 0.0:
		_start_done()
		return
	mode = "start_wait"
	_start_left = secs
	_hint(HINT_START_WAIT)


func _start_done() -> void:
	mode = ""
	if game.phase != P.START_ROLL and fx.start_seq != null:
		fx.start_seq.clear()
	_do(_start_result)


func _on_yield_done() -> void:
	if mode != "yielding":
		return
	mode = ""
	if _yield_log != "" and hud:
		hud.add_log(_yield_log, -1, int(game.turn_number), "", _yield_tally)
	_yield_log = ""
	_yield_tally = {}
	_do(_yield_result)


## Zeitfaktor der Ertrags-Sequenz nach Option „Ertragstafel“, Werfer und Tempo; ohne Bot-Pause (Tests) keine.
func _yield_scale(p: int) -> float:
	if bot_delay <= 0.0:
		return 0.0
	var y: Dictionary = _dice_cfg().get("yield", {})
	var k := 1.0
	if _yield_detail():
		k = float(y.get("bot_scale", 0.45)) if is_ai(p) else 1.0
	else:
		k = float(y.get("bot_short_scale", 0.35)) if is_ai(p) else float(y.get("own_short_scale", 0.4))
	return k * Tempo.scale()


func _take_forced_roll() -> int:
	var f := forced_roll
	forced_roll = 0
	return f


# --- Computergegner ---------------------------------------------------------------

## Ein Computerplatz ist dran: anzeigen, wer handelt, und nach kurzer Pause eine Aktion ausführen.
func _bot_act(p: int) -> void:
	mode = "bot"
	mode_player = p
	# Antwortet der Computer auf das Angebot eines Menschen, bleibt dessen Hand offen: Er ist weiter am Zug,
	# sonst käme zu zweit an einem Gerät nach jeder Antwort ein unnötiges Abdeckbild.
	var asker := int(game.pending_trade.from) if game.phase == P.TRADE_PENDING else -1
	if asker >= 0 and not is_bot(asker) and asker == game.active and revealed_for == asker:
		pass
	else:
		revealed_for = single_human()
	hud.hide_overlay()
	var what := "ist am Zug"
	match game.phase:
		P.DISCARD:
			what = "wirft Karten ab"
		P.TRADE_PENDING:
			what = "prüft das Angebot"
		P.MOVE_STORM:
			what = "versetzt den Sturm"
	# Computerplätze heißen schon „Computer – Volk“: dann kein zweites „(Computer)“.
	var who := _who(p)
	hud.set_prompt("%s %s\u00a0…" % [who, what])
	if is_remote(p):
		# Mitspieler an einem anderen Rechner: Sein Zug kommt aus dem Netz.
		mode = "net"
		_hint(HINT_NET)
		_refresh()
		return
	_hint(HINT_BOT + (" · " + HINT_DEBUG if is_test() else ""))
	_refresh()
	_schedule_bot()


func _schedule_bot() -> void:
	_bot_token += 1
	var token := _bot_token
	var delay := bot_delay
	if _bot_quick:
		# Direkt nach einer Bühne: nur ein kurzer Abstand, die Mindestzeit lief schon.
		delay = minf(bot_delay, float(_pace().get("gap", 0.35)))
		_bot_quick = false
	if delay <= 0.0:
		_bot_step.call_deferred(token)
	else:
		get_tree().create_timer(delay).timeout.connect(func(): _bot_step(token))


func _bot_step(token: int) -> void:
	if token != _bot_token or mode != "bot" or game == null or bot == null or is_paused():
		return
	_bot_token += 1
	if bot_delay > 0.0:
		# Im Spieltempo denkt der Computer im Hintergrund (bot_thinker.gd), das Bild läuft weiter;
		# _process führt den gewählten Schritt aus. Sofort-Modus (Tests, Simulation) bleibt direkt.
		_thinker.start(bot, game)
		_think_token = _bot_token
		_think_game = game
		return
	_bot_events.clear()
	_bot_stepping = true
	var r: Dictionary = bot.step(game)
	_bot_stepping = false
	_bot_stepped(r)


## Fertig gedachten Schritt aus dem Hintergrund ausführen, sobald er da ist und das Spiel weiterläuft.
func _bot_think_poll() -> void:
	if not _thinker.done() or is_paused():
		return
	if _think_token != _bot_token or mode != "bot" or game == null or game != _think_game:
		_thinker.cancel()
		return
	if _thinker.stale():
		_thinker.start(bot, game)
		return
	_bot_events.clear()
	_bot_stepping = true
	var r: Dictionary = _thinker.finish(game)
	_bot_stepping = false
	_bot_stepped(r)


func _bot_stepped(r: Dictionary) -> void:
	if r.ok:
		_bot_fails = 0
	else:
		_bot_fails += 1
		# Sicherung gegen Hänger: Findet der Bot lange nichts Gültiges, beendet er seinen Zug.
		if _bot_fails > 60 and game.phase == P.MAIN:
			_bot_fails = 0
			game.end_turn()
		elif _bot_fails > 60:
			push_error("Bot hängt in Phase %d: %s" % [game.phase, r.err])
			return
	# Absage auf ein Angebot aus dem Handelsfenster: Grund und Gegenvorschlag stehen dort, kein Banner.
	var in_panel: bool = _trade_open and not _bot_events.is_empty() and str(_bot_events[0][0]) == "trade_declined"
	if r.ok and not in_panel and _stage_bot_action():
		return
	_advance()


## Takt der Computerzüge (balance.json, bot_pace): Mindestdauer je Aktionsart.
func _pace() -> Dictionary:
	return game.cfg.get("bot_pace", {}) if game != null else {}


## Pause zwischen zwei Bot-Aktionen: bot_pace.delay im Tempo der Spielgeschwindigkeit.
func _auto_delay() -> float:
	return float(_pace().get("delay", 0.9)) * Tempo.scale()


## Spielgeschwindigkeit mitten in der Partie wechseln: Auch laufende Wartezeiten stellen sich gleich um.
func _set_speed(stage: String) -> void:
	options["speed"] = stage
	var before := Tempo.SCALES.get(_speed_used, 1.0) as float
	Settings.apply_speed({"bot_speed": stage})
	_speed_used = Tempo.stage
	var k := (Tempo.SCALES[Tempo.stage] as float) / before
	if is_equal_approx(k, 1.0):
		return
	_bot_show_left *= k
	_start_left *= k
	if bot_delay > 0.0:
		bot_delay = _auto_delay()


## Faktor für die Bühnenzeiten; ohne Bot-Pause (Tests) keine Bühne.
func _pace_scale() -> float:
	if bot_delay <= 0.0:
		return 0.0
	return Tempo.scale()


## Bühne für den gerade ausgeführten Bot-Schritt: Banner, Ring am Platz, Kamera folgt; true = läuft.
func _stage_bot_action() -> bool:
	var k := _pace_scale()
	if k <= 0.0 or fx == null or fx.bot_stage == null:
		return false
	var info := bot_stage_info(_bot_events)
	if info.is_empty():
		_small_count = 0
		return false
	var actor := int(info.actor)
	var secs := float(_pace().get(str(info.pace), 1.2)) * k
	var items: Array = info.items
	# Kleine Aktionen desselben Computers bündeln: ein Banner, das wächst, mit kürzerer Zusatzzeit.
	if str(info.pace) in SMALL_PACES:
		if _small_count > 0 and _small_actor == actor and _small_count < 3:
			var more: Array = info.items.duplicate()
			if not more.is_empty() and more[0] is String:
				more[0] = "· " + str(more[0])
			items = _small_items + more
			secs *= float(_pace().get("bundle_scale", 0.6))
		_small_actor = actor
		_small_items = items
		_small_count += 1
	else:
		_small_count = 0
	if _concerns_human(info):
		# Was einen Menschen trifft (Diebstahl, Sturm auf seinem Feld, Handel mit ihm), bleibt immer lesbar.
		secs = maxf(float(_pace().get("human_show", 1.6)) * minf(k, 1.4), float(_pace().get("human_min", 0.9)))
	elif not str(info.pace) in ["turn", "end"]:
		# Untergrenze, damit man jede Aktion sieht; Zugwechsel dürfen kürzer sein. Verpasstes zeigen Protokoll
		# und die Tafel „Seit deinem Zug“.
		secs = maxf(secs, float(_pace().get("min_show", 0.5)) * clampf(k * 1.4, 0.5, 1.0))
	# Spielstand, Brett, Protokoll und Hinweis zeigen jetzt genau den Stand, den das Banner beschreibt.
	_refresh()
	hud.set_prompt(_stage_prompt(info))
	# Zugwechsel zu einem Computer: das Farbband zeigt schon _on_event („turn“), hier nur die Haltezeit.
	if not bool(info.get("band", false)):
		fx.bot_stage.show_action(actor, items, info.target, secs)
	var tg: Dictionary = info.target
	if not tg.is_empty() and str(tg.kind) != "player" and view != null:
		view.set_focus(view.world_pos(str(tg.kind), int(tg.id)))
	mode = "bot_show"
	mode_player = actor
	_bot_show_left = secs
	_hint("A: weiter · +: Pause")
	return true


## Trifft dieser Computer-Schritt einen Menschen: Ring auf seiner Tafel oder Sturm auf einem Feld mit seinem Gebäude?
func _concerns_human(info: Dictionary) -> bool:
	var tg: Dictionary = info.target
	match str(tg.get("kind", "")):
		"player":
			return int(tg.id) != int(info.actor) and not is_ai(int(tg.id))
		"hex":
			for v in game.board.hexes[int(tg.id)].vertices:
				if game.buildings.has(v) and not is_ai(int(game.buildings[v].player)):
					return true
	return false


## Hinweiszeile passend zum Banner: wer handelt gerade (nicht mehr der Stand vor dem Schritt).
func _stage_prompt(info: Dictionary) -> String:
	var a := int(info.actor)
	var who := _who(a)
	if str(info.pace) == "end":
		return "%s beendet den Zug." % who
	# Abwerfen bei einer 7 im Zug eines anderen: Nicht „ist am Zug“, sonst wirkt es wie ein Zugwechsel (K-01).
	if str(info.pace) == "discard":
		return "%s wirft Karten ab\u00a0…" % who
	if a != int(game.active):
		return "%s ist am Zug\u00a0…" % _who(int(game.active))
	return "%s ist am Zug\u00a0…" % who


func _bot_show_done() -> void:
	if mode != "bot_show":
		return
	mode = ""
	_bot_quick = true
	_advance()


## Welche Aktion ein Bot-Schritt war (aus seinen Spielereignissen): {actor, items, target, pace} oder {}.
## items: Text und Symbole fürs Banner; target: Platz für den Ring; pace: Schlüssel in bot_pace.
func bot_stage_info(events: Array) -> Dictionary:
	var by := {}
	for e in events:
		if not by.has(e[0]):
			by[e[0]] = e[1]
	var Stage = fx.bot_stage if fx != null else null
	var icon := func(key: String) -> Texture2D: return Stage.icon_tex(key) if Stage != null else null
	var res_items := func(counts: Array) -> Array:
		var out: Array = []
		for r in Res.COUNT:
			if r < counts.size() and int(counts[r]) > 0:
				out.append([Res.icon(r), int(counts[r])])
		return out
	if by.has("dev_played"):
		var d: Dictionary = by.dev_played
		return {"actor": int(d.player), "items": ["spielt", icon.call("dev_played"), str(Res.DEV_NAMES.get(int(d.type), "eine Karte"))],
			"target": {"kind": "player", "id": int(d.player)}, "pace": "dev"}
	if by.has("ability"):
		var d: Dictionary = by.ability
		var nm := str(game.players[int(d.player)].ability().get("name", "Fähigkeit"))
		return {"actor": int(d.player), "items": ["nutzt", nm], "target": {"kind": "player", "id": int(d.player)}, "pace": "ability"}
	if by.has("ability_level"):
		var d: Dictionary = by.ability_level
		var nm := str(game.players[int(d.player)].ability().get("name", "Fähigkeit"))
		return {"actor": int(d.player), "items": ["verbessert", nm, "Stufe %d" % int(d.level)], "target": {"kind": "player", "id": int(d.player)}, "pace": "ability"}
	if by.has("stolen"):
		var d: Dictionary = by.stolen
		var c := int(d.get("count", 1))
		return {"actor": int(d.player), "items": ["zieht %d %s bei" % [c, "Karte" if c == 1 else "Karten"], _short(int(d.victim))],
			"target": {"kind": "player", "id": int(d.victim)}, "pace": "steal"}
	if by.has("storm"):
		var d: Dictionary = by.storm
		return {"actor": int(d.player), "items": ["versetzt den Sturm"], "target": {"kind": "hex", "id": int(d.hex)}, "pace": "storm"}
	if by.has("built"):
		var d: Dictionary = by.built
		var kind := str(d.kind)
		var what: String = {"road": "baut eine Straße", "settlement": "baut eine Siedlung", "city": "baut eine Stadt"}[kind]
		var tg := {"kind": "edge", "id": int(d.edge)} if kind == "road" else {"kind": "vertex", "id": int(d.vertex)}
		return {"actor": int(d.player), "items": [what, icon.call(kind)], "target": tg, "pace": "road" if kind == "road" else "build"}
	if by.has("trade_done"):
		var d: Dictionary = by.trade_done
		var items: Array = ["handelt mit", _short(int(d.from)) + ":", icon.call("trade")]
		items.append_array(res_items.call(d.want))
		items.append("gegen")
		items.append_array(res_items.call(d.give))
		# Zwischen zwei Computern nur kurz (das Angebot selbst wurde nicht gezeigt).
		var bots := is_bot(int(d.from)) and is_bot(int(d.to))
		return {"actor": int(d.to), "items": items, "target": {"kind": "player", "id": int(d.from)}, "pace": "trade_bot" if bots else "trade"}
	if by.has("trade_offer"):
		var d: Dictionary = by.trade_offer
		# Angebote zwischen Computern bleiben unsichtbar; nur ein Abschluss zählt.
		if is_bot(int(d.from)) and is_bot(int(d.to)):
			return {}
		var items: Array = ["bietet", _short(int(d.to)) + ":"]
		items.append_array(res_items.call(d.give))
		items.append("für")
		items.append_array(res_items.call(d.want))
		return {"actor": int(d.from), "items": items, "target": {"kind": "player", "id": int(d.to)}, "pace": "offer"}
	if by.has("bank_trade"):
		var d: Dictionary = by.bank_trade
		return {"actor": int(d.player), "items": ["tauscht", [Res.icon(int(d.give)), int(d.rate)], "gegen", Res.icon(int(d.get))],
			"target": {}, "pace": "bank"}
	if by.has("dev_bought"):
		var d: Dictionary = by.dev_bought
		return {"actor": int(d.player), "items": ["kauft eine Entwicklungskarte", icon.call("dev_bought")],
			"target": {"kind": "player", "id": int(d.player)}, "pace": "dev"}
	if by.has("discarded"):
		var d: Dictionary = by.discarded
		return {"actor": int(d.player), "items": ["wirft %d Karten ab" % int(d.count)], "target": {"kind": "player", "id": int(d.player)}, "pace": "discard"}
	if by.has("trade_declined"):
		var d: Dictionary = by.trade_declined
		if is_bot(int(d.from)) and is_bot(int(d.to)):
			return {}
		var why := str(d.get("reason", ""))
		return {"actor": int(d.to), "items": ["lehnt ab: " + why if why != "" else "lehnt das Angebot ab"], "target": {}, "pace": "decline"}
	if by.has("turn"):
		var nxt := int(by.turn.player)
		if is_bot(nxt):
			# Zugwechsel zu einem Computer: Farbband mit Medaillon und Name (zeigt _on_event), kurz halten.
			return {"actor": nxt, "items": [], "target": {}, "pace": "turn", "band": true}
		# Zugende vor einem Menschen: wer fertig ist (der Zug davor, in Zugreihenfolge – nicht Sitzreihenfolge).
		var prev: int = game.prev_in_turn(nxt)
		return {"actor": prev, "items": ["beendet den Zug"], "target": {}, "pace": "end"}
	return {}


## Kurzname zum Anzeigen (HUD-Regel: hud.player_name).
func _short(p: int) -> String:
	if hud != null and hud.has_method("player_name"):
		var n: String = hud.player_name(p)
		if n != "":
			return n
	return _name(p)


# --- Seit deinem Zug ---------------------------------------------------------------

func _res_open() -> bool:
	return bool(options.get("open_res", true))


## Merkliste von Platz p für Spielstand und Wiederverbinden.
func recap_data(p: int) -> Dictionary:
	return _since[p].to_dict() if _since.has(p) else {}


## Ereignis in alle Merklisten eintragen. Am Zugende beginnt die des Spielers neu, der gerade fertig ist
## (nach dem Aufbau die aller Spieler).
func _note_since(kind: String, d: Dictionary) -> void:
	for p in _since:
		_since[p].note(kind, d, game)
	if kind == "turn":
		for p in _since:
			if int(d.turn) <= 1 or p == game.prev_in_turn(int(d.player)):
				_since_reset(p)


func _since_reset(p: int) -> void:
	_since[p].begin(game, p, _res_open())


## Daten der Tafel „Seit deinem Zug“ für p ({} = nichts passiert, schon gezeigt oder abgeschaltet).
func since_board(p: int) -> Dictionary:
	if not _since.has(p) or _since[p].shown or _pace_scale() <= 0.0 or fx == null or fx.bot_stage == null:
		return {}
	return _since[p].board(game)


## Vor dem eigenen Wurf: Tafel zeigen, wenn seit dem letzten eigenen Zug etwas passiert ist; true = offen.
func _show_since(p: int) -> bool:
	var data := since_board(p)
	if data.is_empty():
		return false
	mode = "summary"
	mode_player = p
	fx.bot_stage.show_summary(data, _kind_for(p))
	hud.set_prompt("%s: Das ist seit deinem letzten Zug passiert." % _short(p))
	# Die Tafel trägt „Weiter“ selbst; unten steht nur, was sie nicht zeigt (eine Tastenzeile je Taste).
	_hint("+: Pause")
	return true


func _since_done() -> void:
	if mode != "summary":
		return
	_since[mode_player].shown = true
	fx.bot_stage.hide_summary()
	mode = ""
	_start_roll(mode_player)
	_refresh()


## Schütteln erkennen: Ruck = Abweichung der Beschleunigung von ihrem geglätteten Wert, in g
## (Schwelle dice.shake_g in balance.json).
func _process(delta: float) -> void:
	if _thinker.busy():
		_bot_think_poll()
	if _ship_sounds != null and view != null:
		_ship_sounds.quiet = is_paused()
		_ship_sounds.advance(delta, view.camera(), view.sail_voices())
	if net_client != null:
		# Steht hier eine langsamere Stufe als beim Host, staut es sich: dann im schnellsten Tempo aufholen.
		Tempo.catch_up = net_client.inbox.size() >= CATCH_UP_STEPS
		_net_pump()
	# Aussetzer der Verbindung: Die Meldung bleibt, bis er vorbei ist.
	if _stall_text != "" and hud != null and not hud._toast.visible:
		hud.toast(_stall_text, 4.0, true)
	if pointer != null:
		pointer.tick()
	if mode == "bot_show" and not is_paused() and not _fx_covered():
		_bot_show_left -= delta
		if _bot_show_left <= 0.0:
			_bot_show_done()
		return
	if mode == "start_wait" and not is_paused() and not _fx_covered():
		_start_left -= delta
		if _start_left <= 0.0:
			_start_done()
		return
	# Würfel in der Hand schütteln; zu lange gehalten oder Controller geschüttelt: werfen.
	var f := _hand.tick(delta, mode == "rolling" and not is_paused())
	if f >= 0.0:
		_throw(f)


## Abdeckbild: Karten verstecken, bis der richtige Controller A drückt.
func _cover(p: int) -> void:
	revealed_for = -1
	hud.hide_toast()
	mode = "cover"
	mode_player = p
	_refresh()
	var pl = game.players[p]
	var title := "%s ist am Zug" % _name(p)
	if game.phase == P.DISCARD:
		title = "%s muss %d Karten abwerfen" % [_name(p), game.discard_needed[p]]
	elif game.phase == P.TRADE_PENDING:
		title = "Angebot an %s" % _name(p)
	elif game.phase in [P.MOVE_STORM, P.STEAL] and p == int(game.active):
		# Nach dem Abwerfen zurück zum Werfer der 7: derselbe Zug, kein Zugwechsel (K-01).
		title = "%s versetzt den Sturm" % _name(p)
	hud.show_overlay(title, "", str(pl.people.get("symbol", "")), pl.color(), pl.people_id)
	# Vor dem Wurf steht „Seit deinem Zug“ gleich im Abdeckbild: eine Bestätigung statt zwei. Nur bei offenen
	# Rohstoffen: Sonst sähen die anderen die eigene Hand, dann kommt die Tafel erst nach dem Bestätigen.
	var since := since_board(p) if game.phase == P.ROLL and int(game.active) == p and _res_open() else {}
	if not since.is_empty():
		hud.overlay_summary(func(add, room): fx.bot_stage.cover_summary(since, add, room))
	hud.overlay_keys(_kind_for(p), "A: weiter")
	hud.set_prompt(title)
	hud.set_hint("")
	_cover_then = func():
		revealed_for = p
		_res_only_for = -1
		if not since.is_empty():
			_since[p].shown = true
		_advance()


## Siedlung auf v bauen; reicht das Geld für diesen Platz nicht (Aufpreis abseits der Küste), Hinweis und
## weiter wählen statt eines stillen Fehlschlags.
func _pick_settlement(p: int, v: int) -> void:
	var cost: Array = game.cost_of(p, "settlement", v)
	if not game.can_afford(p, cost):
		var extra := " (abseits der Küste +1 Holz)" if game.players[p].mod("inland_settlement_extra", null) != null and not game.board.vertices[v].coastal else ""
		hud.toast("Hier zu teuer%s: %s" % [extra, CostChip.missing_text(game.players[p].res, cost)])
		return
	_do(game.build_settlement(v))


## Nimmt die letzte Bau- oder Bankhandelsaktion zurück (nur im eigenen Zug, solange nichts aufgedeckt wurde).
func _undo() -> void:
	if not game.can_undo():
		hud.toast("Nichts zum Zurücknehmen.")
		return
	_do(game.undo())


func _do(r: Dictionary) -> void:
	_result(r)
	# Die Aufforderung ist erledigt: ihr Band verschwindet sofort, statt noch bis zu 3 s über den
	# Bändern der nächsten Spieler zu stehen. Die nächste Aufforderung bringt _advance() selbst.
	if r.ok and hud != null:
		hud.hide_cue()
	if r.ok and game.phase == P.MAIN and game.active != revealed_for:
		revealed_for = -1
	_advance()


# --- Brettauswahl ------------------------------------------------------------------

## start: Platz, auf dem der Cursor beginnt (sonst der Platz nahe der Bildmitte); dim: blass markierte Plätze.
## Vorauswahl im Aufbau: der Bauplatz mit dem meisten Ertrag (Summe der Zahlenpunkte, je verschiedenem
## Rohstoff 1 dazu). Wer nur bestätigt, bekommt so einen brauchbaren Start statt des Platzes in der Bildmitte.
static func best_setup_spot(g, ids: Array) -> int:
	var best := -1
	var best_score := -1
	for v in ids:
		var score := 0
		var kinds := {}
		for hi in g.board.vertices[int(v)].hexes:
			var h = g.board.hexes[hi]
			if h.land and Res.TERRAIN_RES.has(h.terrain):
				score += g.board.pips(int(h.number))
				kinds[h.terrain] = true
		score += kinds.size()
		if score > best_score:
			best_score = score
			best = int(v)
	return best


func _pick_board(kind: String, ids: Array, prompt: String, on_pick: Callable, on_back := Callable(), start := -1, dim: Array = []) -> void:
	mode = "board"
	_set_widget(null)
	_board_kind = kind
	_board_ids = ids
	_board_pick = on_pick
	_board_back = on_back
	hud.set_prompt(prompt)
	_hint(HINT_BOARD + (" · B: zurück" if on_back.is_valid() else ""))
	view.set_targets(kind, ids, game.players[mode_player].color(), dim)
	_set_calm(0.5)
	_board_sel = view.step_selection(kind, ids, -1, Vector2.ZERO) if not ids.is_empty() else -1
	if ids.has(start):
		_board_sel = start
	view.set_selected(_board_sel)
	if ids.is_empty():
		hud.toast("Kein gültiger Platz.")


func _board_input(cmd: StringName, device := InputRouter.KEYBOARD) -> void:
	if BoardNav.is_dir(cmd):
		_board_sel = _nav.step(view, _board_kind, _board_ids, _board_sel, device, InputRouter.nav_vector(device, cmd))
		view.set_selected(_board_sel)
	elif cmd == &"x":
		# Weiterschalten durch alle Plätze in fester Reihenfolge: jeder Platz ist garantiert erreichbar.
		_board_sel = view.cycle_selection(_board_kind, _board_ids, _board_sel)
		view.set_selected(_board_sel)
	elif cmd == &"accept" and _board_sel >= 0:
		_board_pick.call(_board_sel)
	elif cmd == &"back" and _board_back.is_valid():
		_board_back.call()


# --- Menüs -------------------------------------------------------------------------

func _menu(title: String, items: Array, cancel := true):
	mode = "widget"
	var m = MenuList.new()
	m.setup(title, items, cancel)
	m.cancelled.connect(_advance)
	_set_widget(m)
	_hint(HINT_MENU if cancel else "Hoch/Runter: wählen · A: bestätigen · +: Pause")
	return m


func _picker():
	mode = "widget"
	var pk = ResPicker.new()
	pk.kind = _kind_for(mode_player)
	pk.cancelled.connect(_advance)
	_set_widget(pk)
	hud.set_hint("")
	return pk


## Aktionsleiste des Zugs: alle Aktionen nebeneinander; gesperrte grau mit Grund.
func _main_menu() -> void:
	var p: int = game.active
	var items: Array = TurnActions.items(game, p)
	var undo_kind: String = game.undo_kind()
	mode = "widget"
	# Dieselbe Leiste wie eben (nach einer Eingabe im Zug): nur geänderte Knöpfe neu, statt alles (rund 10 ms).
	var bar = _main_bar if is_instance_valid(_main_bar) and (hud.is_detached(_main_bar) or _main_bar.get_parent() == null) \
		and _main_bar.kind == _kind_for(p) else null
	if bar == null:
		if is_instance_valid(_main_bar):
			_main_bar.remove_meta("hud_keep")  # liegt sie noch zum Freigeben bereit, gibt hud sie frei
			if _main_bar.get_parent() == null:
				_main_bar.free()
		bar = ActionBar.new()
		bar.kind = _kind_for(p)
		# Nach einer Brett-Auswahl oder einem Fenster kommt dieselbe Leiste zurück: nicht freigeben, nur abhängen.
		bar.set_meta("hud_keep", true)
		bar.confirmed.connect(_on_main_choice)
		bar.blocked.connect(_on_blocked)
	bar.setup("", items, false)
	if int(_bar_last.get("turn", -1)) == int(game.turn_number) and int(_bar_last.get("player", -1)) == p:
		for it in items:
			if str(it.get("id", "")) == str(_bar_last.id) and it.get("enabled", true):
				bar.select(it.id)
	_set_widget(bar, true)
	_main_bar = bar
	if ControllerType.is_sideways(_kind_for(p)):
		_hint(HINT_BAR_SIDEWAYS_UNDO if undo_kind != "" else HINT_BAR_SIDEWAYS)
	else:
		_hint(HINT_BAR_UNDO if undo_kind != "" else HINT_BAR)
	hud.set_prompt("%s: Bauen, handeln, Karten spielen – dann Zug beenden." % _name(p))


## Schnelltasten auf der Aktionsleiste: LT/H öffnet „Handeln“ sofort (B führt zurück), RT/N springt nur
## auf „Zug beenden“ – bestätigt wird mit A, damit kein Zug versehentlich endet.
func _bar_shortcut(cmd: StringName) -> void:
	var id := "trade_menu" if cmd == &"lt" else "end"
	_widget.select(id)
	if id == "trade_menu":
		var it: Dictionary = _widget.current()
		if it.get("id") != id:
			return
		if it.get("enabled", true):
			Audio.play("ui_confirm")
			_on_main_choice(id)
		else:
			_on_blocked(id, str(it.get("reason", "")))
	else:
		Audio.play("ui_move")


## A/Klick auf eine gesperrte Aktion: Grund als Meldung, statt dass nichts passiert.
func _on_blocked(id, reason: String) -> void:
	var what := "Das"
	if is_instance_valid(_widget) and _widget.has_method("current") and _widget.current().get("id") == id:
		what = str(_widget.current().get("text", what))
	hud.toast("✗ %s geht gerade nicht: %s" % [what, reason], 3.0)
	Audio.play("not_allowed", -8.0)


## Menüeintrag für einen Mitspieler: Medaillon, Name, Kartenrücken mit Kartenzahl.
## Klau-Minispiel (K-05): Die Karten der Gegner liegen verdeckt aufgefächert auf weichem Blur, p zieht selbst eine.
## Gezogen wird erst, wenn die Karte aus dem Fächer heraus ist; welche, entscheidet game.steal (Zufall wie bisher).
## Das Ereignis „stolen“ dreht sie dann um (fx.steal_handoff -> _steal_reveal), sie fliegt zur Hand.
func _steal_fan(p: int, victims: Array) -> void:
	mode = "widget"
	var list: Array = []
	for v in victims:
		var o = game.players[int(v)]
		list.append({"id": int(v), "people": o.people_id, "color": o.color(), "name": o.display_name(), "cards": o.card_count()})
	var f = StealFan.new()
	f.kind = _kind_for(p)
	f.reduced = bool(settings.get("reduce_motion", false))
	f.setup_victims(list)
	f.picked.connect(func(_i): _do(game.steal(f.victim())))
	f.show_layer.victim_changed.connect(func(v): _steal_prompt(p, v))
	_steal_show = f.show_layer
	_steal_thief = p
	if fx != null:
		fx.steal_handoff = _steal_reveal
	Audio.quiet_steal = _steal_revealing
	_set_widget(f)
	hud.set_hint("")
	_steal_prompt(p, f.victim())


func _steal_prompt(p: int, victim: int) -> void:
	hud.set_prompt("%s: Zieh eine Karte von %s." % [_name(p), game.players[victim].display_name()])
	hud.cue(hud._prompt.text, p)


## Wartet die gezogene Karte des Klau-Minispiels auf diesen Diebstahl?
func _steal_revealing(d: Dictionary) -> bool:
	return _steal_show != null and is_instance_valid(_steal_show) and _steal_show.revealing() \
		and int(d.get("player", -1)) == _steal_thief and str(d.get("by", "")) == ""


## Diebstahl aus dem Klau-Minispiel: die gezogene Karte dreht sich um (der Rohstoff, wenn ihn der Bildschirm sehen
## darf) und fliegt zur Hand. Gibt zurück, wann sie ankommt (fx lässt die Münze dann hochzählen), sonst -1.
func _steal_reveal(d: Dictionary) -> float:
	if not _steal_revealing(d):
		return -1.0
	var cards: Array = d.get("cards", [])
	var thief := int(d.player)
	var r := int(cards[0]) if not cards.is_empty() and (hud.open_res or can_see_cards(thief)) else -1
	return _steal_show.reveal(r, fx.steal_target(thief, r))


func _player_item(v: int) -> Dictionary:
	var o = game.players[v]
	return {"id": v, "text": o.display_name(), "people": o.people_id, "color": o.color(), "cards": o.card_count()}


func _on_main_choice(id) -> void:
	var p: int = game.active
	_bar_last = {"turn": int(game.turn_number), "player": p, "id": str(id)}
	match id:
		"undo":
			_undo()
		"road":
			var spots: Array = game.valid_road_spots(p)
			var on_road := func(e):
				_road_last[p] = int(e)
				_do(game.build_road(e))
			_pick_board("edge", spots, "Wo soll die Straße hin?", on_road, _advance,
				TurnActions.road_start_spot(game, p, spots, int(_road_last.get(p, -1))))
		"settlement":
			# Alle gültigen Plätze zeigen; nicht bezahlbare (Aufpreis abseits der Küste) blass, mit Hinweis beim
			# Wählen. Der Cursor beginnt am Ende der Straßenkette (nicht mitten in der Kette).
			var spots: Array = game.valid_settlement_spots(p)
			var aff: Array = game.affordable_settlement_spots(p)
			var dim: Array = spots.filter(func(v): return not aff.has(v))
			_pick_board("vertex", spots, "Wo soll die Siedlung hin?", func(v): _pick_settlement(p, v), _advance,
				game.settlement_start_spot(p, aff), dim)
		"city":
			_pick_board("vertex", game.valid_city_spots(p), "Welche Siedlung wird zur Stadt?",
				func(v): _do(game.build_city(v)), _advance)
		"dev":
			var before: int = game.players[p].dev_cards.size()
			var r: Dictionary = game.buy_dev()
			if r.ok and game.players[p].dev_cards.size() > before:
				var t: String = game.players[p].dev_cards[-1].type
				if _cards_hidden():
					hud.toast(ControllerType.hint_text(_kind_for(p), "Entwicklungskarte gekauft – Y halten, um sie zu sehen."), 3.5)
				else:
					hud.toast("Gezogen: %s – %s" % [Res.DEV_NAMES[t], Res.DEV_TEXTS[t]], 3.5)
					_private_toast = true
			_do(r)
		"trade_menu", "trade":
			_player_trade_flow(p)
		"play":
			_play_dev_flow(p)
		"ability":
			_ability_flow(p)
		"end":
			_do(game.end_turn())


## Bank im Handelsfenster: Kurs je Rohstoff und woher er kommt.
func _bank_info(p: int) -> Dictionary:
	var rates: Array = []
	var from: Array = []
	var plain := int(game.players[p].mod("bank_rate", game.cfg.get("trade", {}).get("bank_rate", 4)))
	for r in Res.COUNT:
		rates.append(game.trade_rate(p, r))
		from.append("Hafen" if rates[r] < plain else "")
	return {"rates": rates, "from": from, "stock": game.bank.duplicate()}


## Handelsfenster (trade_panel.gd) für Bank, Häfen und Mitspieler. Das letzte Angebot des Zugs bleibt stehen.
## waiting: Computer, der das Angebot gerade prüft (Fenster nur Anzeige).
func _player_trade_flow(p: int, waiting := -1) -> void:
	if int(_trade.get("turn", -1)) != int(game.turn_number) or int(_trade.get("player", -1)) != p:
		_trade = {"turn": int(game.turn_number), "player": p, "state": {}, "res": _all_res()}
	elif _trade.res != _all_res():
		# Karten haben sich geändert (Bau, Bank, Handel): alte Antworten und Gegenvorschläge gelten nicht mehr.
		_trade.res = _all_res()
		_trade.state["answers"] = {}
	_trade_open = true
	var partners: Array = []
	for o in game.players:
		if o.index == p or game.has_left(o.index):
			continue
		# Offene Rohstoffe: höchstens, was einer wirklich hat; verdeckt nur die Kartenzahl als Grenze.
		var cap: Array = o.res.duplicate() if hud.open_res else o.res.map(func(_n): return mini(9, o.card_count()))
		var id: int = o.index
		partners.append({"id": id, "name": o.people_name() if o.is_computer() else o.short_name(), "people": o.people_id,
			"color": o.color(), "cap": cap, "can_pay": func(want: Array) -> bool: return game.hidden_hands or game.can_afford(id, want)})
	_trade.state["last"] = _trade_last.get(p, {})
	var w = TradePanel.new()
	w.kind = _kind_for(p)
	w.setup(game.players[p].res.duplicate(), partners, _trade.state, {"bank": _bank_info(p), "waiting": waiting, "multi": true})
	_trade.state = w.state()
	w.offered.connect(func(to: Array, give: Array, want: Array):
		_trade.state = w.state()
		_trade_last[p] = _trade.state.last
		_offer_to(to, give, want))
	w.banked.connect(func(_to: int, give: int, get_res: int):
		_trade_last[p] = w.state().last
		_trade_open = false
		_trade.state = {}
		# Mehrfachtausch (8:2 …): derselbe Tausch so oft wie gewählt; online geht jeder einzeln an den Host.
		var r: Dictionary = {}
		for i in w.shop_times():
			r = game.bank_trade(give, get_res)
			if not r.ok:
				break
		_do(r))
	w.counter_taken.connect(func(to: int, give: Array, want: Array):
		_trade.state = w.state()
		_take_counter(to, give, want))
	w.refused.connect(func(_why): Audio.play("not_allowed", -8.0))
	w.cancelled.connect(func():
		_trade.state = w.state()
		_trade_open = false
		_advance())
	_set_widget(w)
	_mark_private(w)
	if waiting < 0:
		mode = "widget"
		hud.set_hint("")
		hud.set_prompt("%s: Was möchtest du tauschen, und mit wem?" % _name(p))


## Verdeckte Rohstoffe: Angebote gehen an alle, auch an wen nicht zahlen kann (game.gd, hidden_hands).
func _sync_hands() -> void:
	if game != null:
		game.hidden_hands = not hud.open_res


func _all_res() -> Array:
	return game.players.map(func(o): return o.res.duplicate())


## Angebot nacheinander an die Spieler to; der Erste, der annimmt, tauscht. Wer weniger Siegpunkte hat, wird
## zuerst gefragt (hilft dem Führenden nicht unnötig).
func _offer_to(to: Array, give: Array, want: Array) -> void:
	_trade_queue = to.duplicate()
	_trade_queue.sort_custom(func(a, b):
		var va: int = game.public_vp(a)
		var vb: int = game.public_vp(b)
		return va < vb or (va == vb and a < b))
	_trade_offer = {"give": give, "want": want}
	_bot_quick = false
	_offer_next()


func _offer_next() -> void:
	while not _trade_queue.is_empty():
		var r: Dictionary = game.propose_trade(_trade_queue.pop_front(), _trade_offer.give, _trade_offer.want)
		if r.ok:
			break
	_advance()


## Gegenvorschlag eines Computers annehmen: Er hat ihn selbst gemacht, also gilt er ohne neue Prüfung.
func _take_counter(to: int, give: Array, want: Array) -> void:
	_trade_queue = []
	var r: Dictionary = game.propose_trade(to, give, want)
	if r.ok:
		r = game.respond_trade(true, "hat das vorgeschlagen")
	_do(r)


## Antwort auf ein Angebot aus dem Handelsfenster merken (aus _on_event).
func _note_answer(kind: String, d: Dictionary) -> void:
	if not _trade_open or int(d.from) != int(_trade.player):
		return
	if kind == "trade_done":
		_trade_queue = []
		_trade_open = false
		_trade.state = {}
		_set_widget(null)
		return
	var a := {"give": _trade_offer.give, "want": _trade_offer.want, "reason": str(d.get("reason", "")), "counter": {}}
	# Hört der Computer in diesem Zug nicht mehr zu, macht er auch keinen Gegenvorschlag.
	if is_cpu(int(d.to)) and bot != null and a.reason != Bot.REASON_NO_MORE:
		a.counter = TradeCounter.find(game, bot, int(d.to), int(d.from), a.give, a.want)
	var answers: Dictionary = _trade.state.get("answers", {})
	answers[int(d.to)] = a
	_trade.state["answers"] = answers


## Kartenansicht (K-09): eigene Entwicklungskarten groß durchblättern, A spielt die gezeigte aus (wenn erlaubt).
func _play_dev_flow(p: int) -> void:
	mode = "widget"
	var pl = game.players[p]
	var v = DevCardsView.new()
	v.kind = _kind_for(p)
	var playable: Array = game.playable_dev_types(p)
	var blocked := {}
	for t in playable:
		var why: String = game.dev_block_reason(p, str(t))
		if why != "":
			blocked[t] = why
	v.setup(pl.dev_cards, game.turn_number, playable, "diesen Zug schon eine Karte ausgespielt" if pl.dev_played_this_turn else "", blocked)
	v.cancelled.connect(_advance)
	v.confirmed.connect(_on_dev_chosen)
	_set_widget(v)
	hud.set_hint("")
	_mark_private(v, true)
	hud.set_prompt("Entwicklungskarte ausspielen.")


func _on_dev_chosen(t: String) -> void:
	match t:
		"discovery":
			var cap: Array = []
			for r in Res.COUNT:
				cap.append(mini(2, game.bank[r]))
			var pk = _picker()
			pk.setup_counts("Fund: 2 Rohstoffe aus der Bank", cap, 2)
			pk.confirmed.connect(_on_discovery_chosen)
		"monopoly":
			var pk = _picker()
			pk.setup_single("Handelsmonopol: Welcher Rohstoff?", [true, true, true, true, true], ["", "", "", "", ""])
			pk.confirmed.connect(func(r: int): _do(game.play_dev("monopoly", {"res": r})))
		_:
			_do(game.play_dev(t))


func _on_discovery_chosen(counts: Array) -> void:
	var picks: Array = []
	for r in Res.COUNT:
		for n in counts[r]:
			picks.append(r)
	_do(game.play_dev("discovery", {"res": picks}))


## Fähigkeits-Kachel: ist eine höhere Stufe zu haben, erst die Wahl zwischen Nutzen und Stufe kaufen.
func _ability_flow(p: int) -> void:
	var pl = game.players[p]
	var cost: Array = game.ability_level_cost(p)
	if cost.is_empty():
		_use_ability_flow(p)
		return
	var use_why: String = game.ability_block_reason(p)
	var buy_why: String = game.ability_level_block_reason(p)
	var name := str(pl.ability().get("name", ""))
	var items: Array = [
		{"id": "use", "text": "%s nutzen" % name, "enabled": use_why == "",
			"hint": str(pl.ability().get("text", "")) if use_why == "" else use_why},
		{"id": "level", "text": "Stufe %d kaufen" % (pl.ability_level() + 1), "enabled": buy_why == "",
			"hint": "Kostet %s" % Res.describe(cost) if buy_why == "" else CostChip.missing_text(pl.res, cost)},
	]
	var m = _menu(name, items)
	m.confirmed.connect(func(id: String):
		if id == "level":
			_do(game.buy_ability_level())
		else:
			_use_ability_flow(p))


func _use_ability_flow(p: int) -> void:
	var pl = game.players[p]
	match pl.ability().get("id", ""):
		"market_day":
			var n: int = game.ability_amount(p)
			var en: Array = []
			var info: Array = []
			for r in Res.COUNT:
				en.append(pl.res[r] >= n)
				info.append("hast %d" % pl.res[r])
			var give_pk = _picker()
			give_pk.setup_single("Markttag: 1 Rohstoff abgeben" if n == 1 else "Markttag: %d gleiche Rohstoffe abgeben" % n, en, info)
			_mark_private(give_pk)
			give_pk.confirmed.connect(_on_market_give)
		"privateer":
			var items: Array = []
			for v in game.privateer_targets(p):
				var it := _player_item(v)
				it["vp"] = game.public_vp(v)
				items.append(it)
			var m = _menu("Kaperfahrt: Von wem ziehen?", items)
			m.confirmed.connect(func(v: int): _do(game.use_ability({"victim": v})))
		_:
			_do(game.use_ability())


func _on_market_give(give: int) -> void:
	var n: int = game.ability_amount(game.active)
	var en2: Array = []
	var info2: Array = []
	for r in Res.COUNT:
		en2.append(r != give and game.bank[r] >= n)
		info2.append("Bank %d" % game.bank[r])
	var get_pk = _picker()
	get_pk.setup_single("Markttag: %d %s gegen\u00a0…" % [n, Res.NAMES[give]], en2, info2)
	get_pk.confirmed.connect(func(get_res: int): _do(game.use_ability({"give": give, "get": get_res})))


# --- Handelsangebot ---------------------------------------------------------------

func _show_offer() -> void:
	hud.hide_toast()
	var t: Dictionary = game.pending_trade
	mode = "offer"
	mode_player = int(t.to)
	_set_widget(null)  # nie eine zweite Leiste (z. B. Abwurf) neben dem Angebot
	_refresh()
	var can_pay: bool = game.trade_target_can_pay()
	hud.show_offer(game.players[t.from], game.players[t.to], t.give, t.want, can_pay, _kind_for(int(t.to)), sofa())
	# Antwortet der Gefragte nicht, zieht der Anbieter mit B (Rechtsklick) zurück – nur mit eigenem Gerät,
	# sonst wäre B am geteilten Controller schon das Ablehnen.
	if _can_withdraw_offer():
		hud.set_prompt(ControllerType.hint_text(_kind_for(int(t.from)), "Warte auf die Antwort von %s. B: Angebot zurückziehen." % _name(t.to)))
		_hint_owner(int(t.from))
		hud.set_hint_keys(_kind_for(int(t.from)), "B: Angebot zurückziehen")
	else:
		hud.set_prompt("Warte auf die Antwort von %s." % _name(t.to))
		hud.set_hint("")


## Darf der Anbieter das offene Angebot mit seinem Gerät zurückziehen (eigenes Gerät, nicht das des Gefragten)?
func _can_withdraw_offer(device := -1) -> bool:
	if game.phase != P.TRADE_PENDING:
		return false
	var from := int(game.pending_trade.get("from", -1))
	var to := int(game.pending_trade.get("to", -1))
	if is_bot(from) or from < 0 or from >= seats.size():
		return false
	if device < 0:
		device = int(seats[from].device)
	return _device_owns(from, device) and not _device_owns(to, device)


func _withdraw_offer() -> void:
	_trade_queue = []
	hud.hide_overlay()
	_do(game.cancel_trade())


# --- Spielende -----------------------------------------------------------------------

func _show_game_over() -> void:
	if mode == "gameover":
		return  # schon angezeigt (Siegpause oder Siegtafel)
	# Fertige Partie: Platz wird frei.
	if save_slot > 0 and SaveSlots.enabled():
		SaveSlots.delete(save_slot)
		save_slot = 0
	hud.hide_toast()
	hud.set_hint("")
	mode = "gameover"
	mode_player = -1
	revealed_for = -1
	_refresh()
	# Siegpause: erst das Brett mit den Gebäuden des Siegers (Marker in Volksfarbe), dann die Siegtafel.
	var w = game.players[game.winner]
	hud.set_prompt("Sieg für %s!" % w.display_name())
	hud.hide_overlay()
	hud.close_history()
	if fx != null:
		fx.clear_showcase()
		fx.gains.dismiss()
		if fx.stage != null:
			fx.stage.clear_pin()
	var mine: Array = []
	for v in game.buildings:
		if int(game.buildings[v].player) == game.winner:
			mine.append(v)
	view.set_highlight(mine, w.color())
	_start_party()
	var calm := bool(settings.get("reduce_motion", false))
	var seconds := FINALE_SECONDS_CALM if calm else FINALE_SECONDS
	_finale_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	get_tree().create_timer(seconds).timeout.connect(_show_victory_board)


## Siegmoment statt der Spieloberfläche (victory_fx.gd): Feuerwerk, wenn ein Mensch gewinnt, sonst Laternenfest.
func _start_party() -> void:
	_end_party()
	_party = VictoryFx.new()
	_canvas.add_child(_party)
	_canvas.move_child(_party, 0)  # unter dem HUD, damit die Siegtafel davor liegt
	_party.start(view, game, game.winner, {
		"bot": is_bot(game.winner),
		"reduced": bool(settings.get("reduce_motion", false)),
		"kind": _kind_for(),
		"theme": hud.theme,
	})
	hud.modulate.a = 0.0


func _end_party() -> void:
	if is_instance_valid(_party):
		_canvas.remove_child(_party)
		_party.queue_free()
	_party = null
	hud.modulate.a = 1.0


## Siegtafel mit Punkten, Verlauf und Statistik; dort Revanche, Lobby oder Hauptmenü wählen.
func _show_victory_board() -> void:
	if _finale_until == 0 or game == null:
		return
	_finale_until = 0
	if is_instance_valid(_party):
		_party.end_title()
	create_tween().tween_property(hud, "modulate:a", 1.0, HUD_FADE)
	view.set_highlight([], Color.WHITE)
	hud.set_prompt("Spielende")
	hud.set_hint("")
	var humans := range(seats.size()).filter(func(i): return not is_bot(i))
	# Testpartien und „Zu zweit“ kommen aus dem Hauptmenü: dort keine Lobby.
	var from_menu := is_test() or bool(options.get("menu_return", false))
	_victory = hud.show_victory(game, game.winner, "", stats, {
		"humans": humans,
		"choices": ["lobby", "menu"] if is_online() else (["rematch", "menu"] if from_menu else ["rematch", "lobby", "menu"]),
		"unlocked": achievements.unlocked_now if achievements != null else [],
		"count_up": not bool(settings.get("reduce_motion", false)),
	})
	_victory.chosen.connect(_on_victory_choice)
	# Wer in der Siegpause gerade A drückt, soll nicht aus Versehen die Revanche starten.
	_victory_from = Time.get_ticks_msec() + VICTORY_LOCK_MS
	hud.overlay_keys(_kind_for(), "Links/Rechts: wählen · A: bestätigen")


func _on_victory_choice(id: String) -> void:
	_flush_before_leave()
	match id:
		"rematch":
			rematch_requested.emit()
		"lobby":
			finished.emit()
		"menu":
			quit_to_menu.emit()


func victory_open() -> bool:
	return is_instance_valid(_victory)


## Partie entschieden (Siegfeier oder Siegtafel)? Neue Erfolge nennt dann die Siegtafel.
func ending() -> bool:
	return game != null and game.phase == P.GAME_OVER


## Eine Tafel mit Titelband ist offen: Erfolgsmeldungen warten (achievement_toast.gd).
func toast_held() -> bool:
	return is_paused() or mode in ["intro", "cover", "summary", "offer", "lost"]


func in_finale() -> bool:
	return _finale_until > 0


# --- Getrennte Controller ------------------------------------------------------------

func _on_device_connection(device: int, connected: bool) -> void:
	if connected:
		return
	_y_devices.erase(device)
	if device == _pause_device:
		close_pause()
	var added := false
	for i in seats.size():
		if int(seats[i].device) == device and not is_bot(i) and not _lost_seats.has(i):
			_lost_seats.append(i)
			added = true
	if added:
		_hand.drop()
		_keep_drafts()
		_lost_since = Time.get_ticks_msec()
		if mode == "lost":
			_show_lost()  # schon angehalten: nur die Liste wächst
		else:
			_advance()


## Merkt halb ausgefüllte Eingaben (Handelsentwurf, Abwurfauswahl), bevor das Abdeckbild sie schließt.
func _keep_drafts() -> void:
	if mode != "widget" or not is_instance_valid(_widget):
		return
	if _widget is TradePanel and _trade_open:
		_trade.state = _widget.state()
	elif _widget is ResPicker and game.phase == P.DISCARD:
		_discard_draft = {"player": mode_player, "turn": int(game.turn_number), "counts": _widget._counts.duplicate(),
			"index": _widget._index}


## Abdeckbild „Controller von X getrennt“; mehrere getrennt: „Wer bist du?“, Links/Rechts wählt den Platz.
func _show_lost() -> void:
	_end_party()
	_finale_until = 0  # sonst öffnet sich die Siegtafel über dem Hinweis
	hud.hide_toast()
	mode = "lost"
	if intro != null:
		intro.visible = false  # die Tafel „Wer spielt mit?“ läge sonst über dem Hinweis
	_lost_pick = clampi(_lost_pick, 0, _lost_seats.size() - 1)
	var i: int = _lost_seats[_lost_pick]
	var pl = game.players[i]
	hud.hide_hand()
	hud.set_hint("")
	LostSeats.show(hud, _name(i), pl.color(), pl.people_id, _lost_seats.size())


## Eingabe im Abdeckbild: Links/Rechts wählt den Platz, A übernimmt ihn mit diesem Gerät (auch einem schon
## benutzten: mehrere Spieler dürfen sich einen Controller teilen).
func _lost_input(device: int, cmd: StringName) -> void:
	if Time.get_ticks_msec() - _lost_since < LostSeats.GUARD_MS:
		return
	if (cmd == &"left" or cmd == &"right") and _lost_seats.size() > 1:
		_lost_pick = posmod(_lost_pick + (1 if cmd == &"right" else -1), _lost_seats.size())
		Audio.play("ui_move")
		_show_lost()
		return
	if cmd != &"accept":
		return
	var i: int = _lost_seats.pop_at(_lost_pick)
	seats[i].device = device
	Audio.play("ui_confirm")
	hud.add_log(I18n.fill(LostSeats.TAKEN, [_name(i), tr(InputRouter.device_name(device))]), i, int(game.turn_number))
	_lost_pick = 0
	if not _lost_seats.is_empty():
		_lost_since = Time.get_ticks_msec()
		_show_lost()
		return
	hud.hide_overlay()
	revealed_for = -1
	_advance()


func _device_in_use(device: int) -> bool:
	for i in seats.size():
		if int(seats[i].device) == device and not _lost_seats.has(i):
			return true
	return false


# --- Volkskarte -----------------------------------------------------------------------

## Spieler, dessen Volk die Karte für dieses Gerät zeigt: wer gerade dran ist, wenn das Gerät ihm gehört, sonst
## der erste eigene Platz (mehrere Menschen an einem Gerät: jeder sieht in seinem Zug sein Volk). -1 = keiner.
func volk_player(device: int) -> int:
	if game == null:
		return -1
	for p in [mode_player, game.active]:
		if _device_owns(int(p), device):
			return int(p)
	for i in seats.size():
		if _device_owns(i, device):
			return i
	return -1


## Inhalt der Karte für Spieler p: Werte des Spielers (mit Anpassungen für Brett und Spielerzahl), Ladestand.
func volk_content(p: int) -> Dictionary:
	var pl = game.players[p]
	var c := VolkCard.classic(pl.people, game.cfg, str(pl.people_id), int(pl.ability_charge), pl.ability_level())
	# Fähigkeit auf der gekauften Stufe (K-07): Wirkung und Abklingzeit wie im Spiel.
	var ab: Dictionary = pl.ability()
	c.tile.text = str(ab.get("text", c.tile.text))
	c.tile.cooldown = int(ab.get("cooldown", c.tile.cooldown))
	return c


func toggle_volk(device: int, mouse := false) -> void:
	if volk.is_open() and volk.device == device:
		volk.close()
		return
	var p := volk_player(device)
	if p < 0 or mode in ["lost", "flight"]:
		return
	volk.open(self, volk_content(p), device, p, InputRouter.device_kind(device), mouse)


## Einzelner Joy-Con: sein Stickdruck öffnet und schließt die Volkskarte (er hat keinen zweiten Stick).
func _on_any_button_volk(device: int) -> void:
	if device != InputRouter.KEYBOARD and InputRouter.last_button == JOY_BUTTON_LEFT_STICK \
			and ControllerType.is_sideways(InputRouter.device_kind(device)) and not is_paused() and game != null:
		toggle_volk(device)


## Maus über der eigenen Spielertafel zeigt die Karte, solange der Zeiger dort bleibt.
func _volk_hover(pos: Vector2) -> void:
	if hud == null or game == null:
		return
	var kb := InputRouter.KEYBOARD
	var p := volk_player(kb)
	var over: bool = p >= 0 and hud.player_rect(p).has_point(pos)
	if over and not volk.is_open():
		toggle_volk(kb, true)
	elif not over and volk.is_open() and volk.by_mouse:
		volk.close()


# --- Pause ----------------------------------------------------------------------------

func is_paused() -> bool:
	return _pause_device != NO_DEVICE


## Öffnet das Pausemenü; nur dieses Gerät bedient es, alle anderen Eingaben ruhen.
func open_pause(device: int) -> void:
	if is_paused():
		return
	ControllerType.on_board = false
	volk.close()
	hud.cover_hints(true)
	_pause_device = device
	Audio.play("pause", -8.0)
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.cfg = game.cfg
	pause_menu.can_save = can_save()
	if can_save():
		pause_menu.quit_question = "Zum Hauptmenü? Die Partie wird gespeichert (Platz %d)." % save_slot
	pause_menu.kind = InputRouter.device_kind(device)
	pause_menu.show_main()  # Hinweise in der Beschriftung dieses Controllers
	for i in seats.size():
		if int(seats[i].device) == device:
			pause_menu.owner_name = _name(i)
			break
	_offer_resign(device)
	pause_menu.resign_confirmed.connect(resign)
	pause_menu.can_restart = can_restart()
	if can_save():
		pause_menu.exit_question = "Spiel beenden? Die Partie wird gespeichert (Platz %d)." % save_slot
	pause_menu.restart_confirmed.connect(restart)
	pause_menu.exit_confirmed.connect(exit_game)
	pause_menu.show_main()
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.history_requested.connect(func():
		var dev := _pause_device
		close_pause()
		toggle_history(dev))
	pause_menu.settings = settings
	pause_menu.settings_path = settings_path
	pause_menu.options_changed.connect(apply_settings)
	pause_menu.save_requested.connect(func():
		var err := save_now()
		pause_menu.show_saved("Gespeichert auf Platz %d." % save_slot if err == "" else "✗ " + err))
	pause_menu.quit_confirmed.connect(func():
		# Schlägt das Speichern fehl, erst warnen; nochmals bestätigt verlässt die Partie trotzdem.
		var err := save_now() if can_save() else ""
		if err != "" and not _quit_unsaved:
			_quit_unsaved = true
			pause_menu.show_saved("✗ %s Erneut verlassen geht ohne Speichern." % err)
			return
		close_pause()
		_flush_before_leave()
		quit_to_menu.emit())


## „Neu starten“ im Pausemenü: nur am eigenen Tisch und wenn main.gd eine Revanche starten kann.
func can_restart() -> bool:
	return not is_online() and game != null and game.phase != P.GAME_OVER and not rematch_requested.get_connections().is_empty()


## „Neu starten“ bestätigt: Der Spielstand dieser Partie wird verworfen, main.gd startet sie mit denselben
## Plätzen und Einstellungen neu (wie die Revanche von der Siegtafel).
func restart() -> void:
	close_pause()
	if save_slot > 0 and SaveSlots.enabled():
		SaveSlots.delete(save_slot)
	save_slot = 0
	_flush_before_leave()
	rematch_requested.emit()


## Vor dem Abbau der Partie (Revanche, Neustart, Lobby, Hauptmenü): Zurückgehaltene Erfolge gelten jetzt und
## sind geschrieben (safe_file.gd), bevor Knoten freigegeben werden. Stürzt die Engine beim Abbau ab, geht so
## nichts verloren; _exit_tree findet dann nichts mehr vor.
func _flush_before_leave() -> void:
	if achievements != null:
		achievements.flush()


## „Spiel beenden“ bestätigt: erst speichern (schlägt das fehl, erst warnen; nochmals bestätigt beendet ohne
## Speichern), online die Partie verlassen wie über das Hauptmenü, dann das Programm schließen.
func exit_game() -> void:
	var err := save_now() if can_save() else ""
	if err != "" and not _quit_unsaved:
		_quit_unsaved = true
		pause_menu.show_saved("✗ %s Erneut beenden geht ohne Speichern." % err)
		return
	close_pause()
	if is_online():
		quit_to_menu.emit()
	Audio.quit_game()


## „Aufgeben“ im Pausemenü (K-06): die Menschen an diesem Gerät. Ein aufgegebener Platz wird vom Computer
## weitergespielt (Stufe Mittel); Siegtafel, Spielstand und Online-Partie bleiben so vollständig. Online-Gast:
## Aufgeben heißt Partie verlassen, der Host lässt den Computer übernehmen. Gibt der letzte Mensch auf, endet
## die Partie (Spielstand gelöscht, zurück zum Hauptmenü).
func _offer_resign(device: int) -> void:
	pause_menu.resign_seats = []
	if game == null or game.phase == P.GAME_OVER:
		return
	if net_client != null:
		if not is_cpu(net_seat):
			pause_menu.resign_seats = [{"seat": net_seat, "name": _name(net_seat)}]
			pause_menu.resign_note = "Du verlässt die Partie, der Computer spielt deinen Platz weiter."
		return
	for i in seats.size():
		if not is_bot(i) and int(seats[i].device) == device:
			pause_menu.resign_seats.append({"seat": i, "name": _name(i)})
	if pause_menu.resign_seats.size() == 1 and _humans_besides(int(pause_menu.resign_seats[0].seat)) == 0:
		pause_menu.resign_note = "Die Partie endet."
	elif net_host == null:
		# Am eigenen Tisch: Pausieren / Computer übernimmt / ohne ihn weiter.
		pause_menu.leave_choice = true
		pause_menu.leave_block = func(seat: int) -> String: return game.leave_block(seat)
		pause_menu.leave_confirmed.connect(leave)


## Menschen außer Platz p (hier und online).
func _humans_besides(p: int) -> int:
	var n := 0
	for i in seats.size():
		if i != p and (not is_cpu(i) or bool(seats[i].get("away", false))):
			n += 1
	return n


## Platz p gibt auf: Der Computer spielt ihn weiter (K-06).
func resign(p: int) -> void:
	if p < 0 or p >= seats.size() or game == null:
		return
	if net_client != null or _humans_besides(p) == 0:
		# Gast: Partie verlassen (der Host übernimmt mit dem Computer). Letzter Mensch: Die Partie endet.
		close_pause()
		if net_client == null and save_slot > 0 and SaveSlots.enabled():
			SaveSlots.delete(save_slot)
			save_slot = 0
		quit_to_menu.emit()
		return
	seats[p]["bot"] = true
	seats[p]["resigned"] = true
	seats[p]["level"] = str(seats[p].get("level", Bot.DEFAULT_LEVEL))
	if bot == null:
		bot = Bot.new(int(game.turn_number) * 31 + 7, Bot.load_weights())
	_thinker.hold()  # Der Bot denkt evtl. gerade im Hintergrund: erst warten, dann Stufen ändern.
	bot.set_levels_from_seats(seats)
	if revealed_for == p:
		revealed_for = -1
	var note := "%s gibt auf – der Computer spielt weiter." % _name(p)
	hud.toast(note, 4.0)
	hud.add_log(note, p, int(game.turn_number))
	if net_host != null:
		net_host.send_note(note)
	close_pause()
	if mode in ["widget", "board", "cover", "offer", "rolling", "summary", ""]:
		_advance()
	_autosave()


## Platz p verlässt die Partie, ohne dass jemand übernimmt: Er ist nie mehr am Zug, seine Figuren bleiben,
## seine Karten gehen zurück in den Vorrat (Game.leave).
func leave(p: int) -> void:
	if p < 0 or p >= seats.size() or game == null:
		return
	var was_active: bool = game.active == p
	var r: Dictionary = game.leave(p)
	if not r.ok:
		if pause_menu != null:
			pause_menu.show_saved("✗ " + tr(str(r.err)))
		return
	seats[p]["bot"] = true
	seats[p]["left"] = true
	seats[p]["level"] = str(seats[p].get("level", Bot.DEFAULT_LEVEL))
	if revealed_for == p:
		revealed_for = -1
	var note := I18n.fill("%s verlässt die Partie – es geht ohne ihn weiter.", [_name(p)])
	hud.toast(note, 4.0)
	hud.add_log(note, p, int(game.turn_number))
	close_pause()
	if was_active or mode in ["widget", "board", "cover", "offer", "rolling", "summary", ""]:
		_advance()
	_refresh()
	_autosave()


## Umgebungsbewegung setzen; Option „Bewegung reduzieren“ hält alles still (0).
func _set_calm(v: float) -> void:
	view.set_calm(0.0 if bool(settings.get("reduce_motion", false)) else v)
	hud.motion_reduced = bool(settings.get("reduce_motion", false))
	AbilityMark.still = hud.motion_reduced


## Optionen aus dem Pausemenü sofort anwenden (Lautstärke wendet die Optionsliste selbst an).
## Nur die Brettgröße gilt für die ganze Partie.
func apply_settings(values: Dictionary) -> void:
	settings = values
	options["open_res"] = bool(values.get("open_res", true))
	options["hold_to_show"] = bool(values.get("hold_to_show", false))
	hud.open_res = options.open_res
	_sync_hands()
	_set_speed(str(values.get("bot_speed", Tempo.stage)))
	if view:
		view.set_piece_symbols(bool(values.get("piece_symbols", true)))
		_set_calm(1.0)
	_refresh()
	settings_changed.emit(values)


func close_pause() -> void:
	if is_paused():
		Audio.play("pause", -10.0, 0.9)
	ControllerType.on_board = is_inside_tree()
	_pause_device = NO_DEVICE
	if is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
	pause_menu = null
	if hud != null:
		hud.cover_hints(false)
	# Während der Pause gedrücktes/losgelassenes Y gilt sofort (Option „Karten nur beim Halten“).
	if game != null and hud != null and mode != "lost":
		_refresh()
	# Landeten die Würfel während der Pause, jetzt das Ergebnis übernehmen.
	if _landed_pending and mode == "throwing":
		_land()
	elif mode == "bot":
		_schedule_bot()
	elif mode == "rolling" and is_ai(mode_player):
		# Der automatische Wurf fiel in die Pause: jetzt werfen.
		_throw()


# --- Eingaben --------------------------------------------------------------------------

func _on_pressed(device: int, cmd: StringName) -> void:
	if cmd == &"y":
		_y_devices[device] = true
	if mode == "flight":
		if cmd in [&"accept", &"back", &"start"] and _device_in_use(device):
			_advance()
		return
	if is_paused():
		if device == _pause_device:
			pause_menu.handle(cmd)
		return
	if hud != null and hud.is_history_open():
		# Verlauf offen: Hoch/Runter blättert, B/A/+ schließt; das Spiel läuft darunter weiter.
		if device == _history_device or cmd == &"history":
			match cmd:
				&"up", &"down":
					hud.scroll_history(-1 if cmd == &"up" else 1)
				&"back", &"accept", &"start", &"history":
					close_history()
		return
	if cmd == &"history":
		toggle_history(device)
		return
	# Volkskarte: offen ruhen die übrigen Tasten ihres Geräts; V öffnet sie für den eigenen Spieler.
	if volk.handle(device, cmd):
		return
	if cmd == &"volk":
		toggle_volk(device)
		return
	# Gast: Solange der Host einen eigenen Wunsch noch nicht beantwortet hat, zählt nur die Pause-Taste.
	var host_busy: bool = net_client != null and net_client.waiting()
	# Esc ist Zurück (Mattis 23.12.): bricht die laufende Auswahl ab bzw. schließt das oberste Fenster.
	# Gibt es nichts zurückzunehmen, öffnet Esc die Pause (wie Tab/+).
	if InputRouter.is_escape(device, cmd) and mode != "lost" and mode != "gameover" and (host_busy or not _esc_backs(device)):
		cmd = &"start"
	if host_busy and cmd != &"start":
		return
	if cmd == &"start" and mode != "lost" and mode != "gameover" and _device_in_use(device):
		open_pause(device)
		return
	if mode == "debug":
		if device == _debug_device and is_instance_valid(_widget):
			_widget.handle(cmd)
		return
	# Testhilfen per X (auf dem Brett schaltet X durch die Plätze; dort bleibt F8).
	var in_trade: bool = mode == "widget" and _widget is TradePanel
	if cmd == &"x" and is_test() and not (in_trade and _widget.has_x()) and _device_in_use(device) and mode not in ["lost", "gameover", "cover", "offer", "throwing", "yielding", "start_wait", "board"]:
		open_debug(device)
		return
	if mode == "lost":
		_lost_input(device, cmd)
		return
	if cmd == &"y" and revealed_for >= 0 and _device_owns(revealed_for, device):
		_refresh()
		return
	# Zoom: wer gerade am Zug ist, zoomt die Insel heran (die Kamera folgt der Auswahl) oder wieder weg.
	# Im Handelsfenster wechseln LB/RB den Partner.
	if (cmd == &"lb" or cmd == &"rb") and not in_trade and mode != "cover" and mode != "offer" and _device_owns(mode_player, device):
		view.zoom_by(-BoardView.ZOOM_STEP if cmd == &"rb" else BoardView.ZOOM_STEP)
		return
	# B nimmt stehende Ertragsschilder weg, solange B sonst nichts tut.
	if cmd == &"back" and mode in ["rolling", "throwing", "yielding", "bot", "bot_show"] and _device_in_use(device) and fx != null and fx.gains.dismiss():
		return
	match mode:
		"throwing":
			# Würfel fliegen noch: A/Klick merken (Eingabepuffer), die Ertragsanzeige danach beschleunigen.
			if cmd == &"accept" and _device_in_use(device):
				_hurry_buffered = true
		"intro":
			if cmd == &"accept":
				_intro_confirm(device)
		"bot_show":
			# Computerzug: A zeigt sofort die nächste Aktion.
			if cmd == &"accept" and _device_in_use(device):
				_bot_show_done()
		"summary":
			if cmd == &"accept" and _device_owns(mode_player, device):
				_since_done()
		"yielding":
			# Animation: jeder darf beschleunigen. Offene Tafel: nur der aktive Mensch bestätigt (Computer: jeder).
			if cmd == &"accept" and _device_in_use(device):
				if fx.yield_seq.table_open() and not is_ai(mode_player) and not _device_owns(mode_player, device):
					return
				fx.yield_seq.skip()
		"start_wait":
			if cmd == &"accept" and _device_in_use(device):
				_start_done()
		"gameover":
			if not _device_in_use(device):
				return
			# In der Siegpause zeigt A sofort die Siegtafel, erst dort wird gewählt, wie es weitergeht.
			if in_finale():
				if cmd == &"accept":
					_show_victory_board()
			elif is_instance_valid(_victory) and (cmd != &"accept" or Time.get_ticks_msec() >= _victory_from):
				_victory.handle(cmd)
		"cover":
			if cmd == &"accept" and _device_owns(mode_player, device):
				hud.hide_overlay()
				_cover_then.call()
		"offer":
			if _device_owns(mode_player, device):
				if cmd == &"accept":
					if game.trade_target_can_pay():
						hud.hide_overlay()
						_do(game.respond_trade(true))
					else:
						hud.toast("Du kannst das nicht bezahlen.")
				elif cmd == &"back":
					hud.hide_overlay()
					_do(game.respond_trade(false))
			elif cmd == &"back" and _can_withdraw_offer(device):
				_withdraw_offer()
		"board":
			if _device_owns(mode_player, device):
				_board_input(cmd, device)
		"widget":
			if not _device_owns(mode_player, device) or not _widget:
				return
			# B (oder Rechtsklick) in der Aktionsleiste des eigenen Zugs: letzte Aktion zurücknehmen.
			if cmd == &"back" and _widget == _main_bar and game.can_undo():
				_undo()
			elif (cmd == &"lt" or cmd == &"rt") and _widget == _main_bar:
				_bar_shortcut(cmd)
			elif _widget.has_method("handle"):
				_widget.handle(cmd)
		"rolling":
			# Nur der aktive Spieler würfelt: A halten schüttelt die Würfel in der Hand, Loslassen wirft.
			if cmd == &"accept" and _device_owns(mode_player, device):
				_hand.grab(device)


## Hätte „Zurück“ von device jetzt eine Wirkung (abbrechen, schließen, zurücknehmen)? Sonst öffnet Esc die Pause.
func _esc_backs(device: int) -> bool:
	match mode:
		"offer":
			return _device_owns(mode_player, device) or _can_withdraw_offer(device)
		"board":
			return _device_owns(mode_player, device) and _board_back.is_valid()
		"debug":
			return device == _debug_device and is_instance_valid(_widget)
		"widget":
			if not _device_owns(mode_player, device) or not is_instance_valid(_widget):
				return false
			return (_widget == _main_bar and game.can_undo()) or ControllerType.widget_backs(_widget)
	return false


## Testpartie: F8 öffnet die Testhilfen auch per Tastatur.
func _unhandled_input(event: InputEvent) -> void:
	# V: Verlauf auf/zu (Tastatur).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V and game != null and not is_paused():
		toggle_history(InputRouter.KEYBOARD)
		Audio.play("ui_confirm")
		get_viewport().set_input_as_handled()
		return
	if not is_test() or is_paused() or game == null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		if mode not in ["lost", "gameover", "cover", "offer", "debug", "throwing"]:
			open_debug(InputRouter.KEYBOARD)
			get_viewport().set_input_as_handled()


# --- Testhilfen (nur Testpartie) ---------------------------------------------------------

## Für wen die Testhilfen gelten: den einzigen Menschen, sonst den, der gerade gefragt ist.
func _debug_target() -> int:
	var h := single_human()
	return h if h >= 0 else _required_player()


func open_debug(device: int) -> void:
	if not is_test() or game == null or game.phase == P.GAME_OVER:
		return
	# Laufende Würfel und geplante Bot-Aktionen ruhen, bis das Menü zu ist.
	_roll_token += 1
	_bot_token += 1
	mode = "debug"
	_debug_device = device
	var who := _debug_target()
	var m = MenuList.new()
	m.setup("Testhilfen", [
		{"id": "res", "text": "+3 von jedem Rohstoff für %s" % _name(who)},
		{"id": "roll", "text": "Nächster Wurf: %s" % (str(forced_roll) if forced_roll > 0 else "Zufall")},
		{"id": "win", "text": "Sieg für %s auslösen" % _name(who)},
		{"id": "close", "text": "Schließen"},
	])
	m.confirmed.connect(_on_debug_choice)
	m.cancelled.connect(close_debug)
	_set_widget(m)
	_hint("Hoch/Runter: wählen · A: bestätigen · B: schließen")


func _on_debug_choice(id) -> void:
	match str(id):
		"res":
			game.debug_give(_debug_target(), 3)
			close_debug()
		"roll":
			var items: Array = [{"id": 0, "text": "Zufall"}]
			for n in range(2, 13):
				items.append({"id": n, "text": str(n)})
			var m = MenuList.new()
			m.setup("Nächster Wurf", items)
			m.confirmed.connect(func(n):
				forced_roll = int(n)
				hud.toast("Nächster Wurf: %s" % (str(forced_roll) if forced_roll > 0 else "Zufall"))
				close_debug())
			m.cancelled.connect(close_debug)
			_set_widget(m)
		"win":
			game.debug_win(_debug_target())
			close_debug()
		_:
			close_debug()


func close_debug() -> void:
	if mode != "debug":
		return
	mode = ""
	_debug_device = NO_DEVICE
	_advance()


## Maus (gehört zur Tastatur): markiert, was unter dem Zeiger liegt, und meldet es als klickbar. Nur der
## Spieler, dem die Tastatur gehört, kann so handeln: in seinem Zug, auf seinem Abdeckbild oder Angebot.
func _on_pointer(pos: Vector2) -> void:
	var kb := InputRouter.KEYBOARD
	if is_paused():
		if _pause_device == kb:
			_claim(pause_menu.hover(pos))
		return
	# Klick aufs Protokoll öffnet den Verlauf, ein Klick bei offenem Verlauf schließt ihn.
	if hud != null and (hud.is_history_open() or hud.log_rect().has_point(pos)):
		InputRouter.claim_pointer(&"history")
		return
	_volk_hover(pos)
	if hud != null:
		var key: StringName = hud.hint_hover(pos)
		if key != &"":
			InputRouter.claim_pointer(key)
			return
	match mode:
		"lost":
			# Wie A auf der Tastatur: übernimmt den getrennten Platz.
			InputRouter.claim_pointer()
		"gameover":
			if _device_in_use(kb):
				if in_finale():
					InputRouter.claim_pointer()
				elif is_instance_valid(_victory):
					_claim(_victory.hover(pos))
		"offer":
			# Angebot: Linksklick auf Annehmen/Ablehnen; Rechtsklick lehnt überall ab. Kein „irgendwo annehmen“,
			# damit ein Klick neben Ablehnen nicht versehentlich tauscht.
			if _device_owns(mode_player, kb):
				var hit: StringName = hud.offer_hover(pos)
				InputRouter.claim_pointer(hit, &"back")
			elif _can_withdraw_offer(kb):
				# Anbieter an der Maus: Rechtsklick oder Klick auf den Tastenhinweis zieht zurück.
				InputRouter.claim_pointer(hud.hint_hover(pos), &"back")
		"cover", "rolling":
			# Bestätigen oder würfeln: ein Klick irgendwo genügt.
			if _device_owns(mode_player, kb):
				InputRouter.claim_pointer()
		"bot_show", "start_wait":
			if _device_in_use(kb):
				InputRouter.claim_pointer()
		"throwing":
			# Würfel im Flug: der Klick wird gemerkt und beschleunigt die Ertragsanzeige (nicht verworfen).
			if _device_in_use(kb):
				InputRouter.claim_pointer()
		"intro":
			# Vorstellung: ein Klick bestätigt den Platz der Tastatur (wie A); ohne ihn käme ein Mausspieler nicht weiter.
			if _device_in_use(kb):
				InputRouter.claim_pointer()
		"summary":
			if _device_owns(mode_player, kb):
				InputRouter.claim_pointer()
		"yielding":
			# Würfel-Sequenz: Klick beschleunigt bzw. bestätigt die Tafel (wie A).
			if _device_owns(mode_player, kb) or (is_ai(mode_player) and _device_in_use(kb)):
				InputRouter.claim_pointer()
		"board":
			if not _device_owns(mode_player, kb):
				return
			var id: int = view.target_at(pos, InputRouter.touch_radius())
			if id < 0:
				return
			# Finger: erstes Tippen markiert (Vorschau), zweites Tippen auf denselben Platz baut (claim_board).
			if InputRouter.claim_board("%s:%d:%d" % [view.target_kind(), id, int(game.phase)]) and id != _board_sel:
				_board_sel = id
				view.set_selected(id, false)
		"widget":
			if _device_owns(mode_player, kb) and _widget and _widget.has_method("hover"):
				_claim_widget(_widget, pos)
		"debug":
			if _debug_device == kb and is_instance_valid(_widget) and _widget.has_method("hover"):
				_claim_widget(_widget, pos)


func _claim(cmd: StringName) -> void:
	if cmd != &"":
		InputRouter.claim_pointer(cmd)


## Maus über einem Widget: Linksklick-Befehl aus hover(), Rechtsklick-Befehl aus hover_alt() (falls vorhanden).
func _claim_widget(w: Control, pos: Vector2) -> void:
	var cmd: StringName = w.hover(pos)
	var alt: StringName = w.hover_alt(pos) if w.has_method("hover_alt") else &""
	if cmd != &"" or alt != &"":
		InputRouter.claim_pointer(cmd, alt)


## Kamera per Maus (Tastatur/Maus-Spieler, auch beim Zuschauen): nicht in der Pause und nicht, solange
## ein getrennter Controller die Partie anhält.
func _mouse_camera() -> bool:
	return view != null and not is_paused() and mode != "lost"


## Mausrad: zoomt zur Mausposition hin.
func _on_wheel(step: int, pos: Vector2) -> void:
	if hud != null and hud.is_history_open():
		hud.scroll_history(step)
		return
	if _mouse_camera():
		view.zoom_at(pos, -BoardView.ZOOM_STEP * step)


## Ziehen: links (freie Fläche) oder mittlere Taste verschiebt das Brett, rechts dreht leicht um die Insel.
func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if not _mouse_camera():
		return
	if button == MOUSE_BUTTON_RIGHT:
		view.rotate_by(-rel.x * BoardView.YAW_PER_PX)
	else:
		view.pan_screen(pos - rel, pos)


## Zwei Finger: zoomen, drehen, verschieben (wie Mausrad und Ziehen; nicht in der Pause).
func _on_touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	if _mouse_camera():
		view.touch_gesture(from_center, to_center, scale, angle)


## Gesamtansicht (LB halten, Pos1, Doppelklick Mitte): überall, wo LB/RB zoomen; im Handel wechseln sie den Partner.
func _on_camera_home(_device: int) -> void:
	if _mouse_camera() and not (mode == "widget" and _widget is TradePanel):
		view.reset_view()


func _on_released(device: int, cmd: StringName) -> void:
	# Pause, getrennter Controller: Wer die Würfel hielt, legt sie ab statt zu werfen.
	if is_paused() or mode == "lost":
		_hand.drop()
	var f := _hand.release(device, cmd)
	if f >= 0.0:
		_throw(f)
		return
	if cmd != &"y":
		return
	_y_devices.erase(device)
	if revealed_for >= 0 and _device_owns(revealed_for, device):
		_refresh()


# --- Protokoll ------------------------------------------------------------------------------

## Wessen Wappen vor einer Protokollzeile steht.
func _event_player(kind: String, d: Dictionary) -> int:
	match kind:
		"trade_offer", "trade_done", "trade_withdrawn":
			return int(d.get("from", -1))
		"trade_declined":
			return int(d.get("to", -1))
		"start_order":
			return int(d.order[0]) if not d.order.is_empty() else -1
	return int(d.get("player", -1))


## Verlauf öffnen/schließen (Taste V, Klick aufs Protokoll, Pausemenü „Verlauf“). Bedient vom Gerät device.
## Töne: Eingaben über den InputRouter klingen von selbst, nur die Taste V spielt ihren Ton selbst.
func toggle_history(device: int) -> void:
	if hud == null:
		return
	if hud.is_history_open():
		close_history()
		return
	_history_device = device
	hud.open_history(InputRouter.device_kind(device))


func close_history() -> void:
	if hud != null and hud.is_history_open():
		hud.close_history()
	_history_device = NO_DEVICE


## Punktestand für den Verlauf auf der Siegtafel merken (auch verdeckte Siegpunktkarten: gezeigt wird er erst am Ende).
func _note_vp() -> void:
	var row: Array = [int(game.turn_number)]
	for i in game.players.size():
		row.append(int(game.total_vp(i)))
	stats.vp.append(row)


## Controller-Vibration (Option „Vibration“): kurz beim eigenen Zug, spürbar bei einer 7 (alle
## Menschen am Controller), lang beim Sieg (Sieger). Tastatur und Computer vibrieren nicht.
func _rumble_for(kind: String, d: Dictionary) -> void:
	if not bool(settings.get("vibration", true)):
		return
	match kind:
		"turn":
			_rumble(int(d.player), 0.25, 0.0, 0.12)
		"rolled":
			if int(d.sum) == 7:
				for p in seats.size():
					_rumble(p, 0.4, 0.6, 0.35)
		"win":
			_rumble(int(d.player), 0.5, 0.8, 0.7)


func _rumble(p: int, weak: float, strong: float, duration: float) -> void:
	if p < 0 or p >= seats.size() or is_bot(p):
		return
	var dev := int(seats[p].get("device", InputRouter.KEYBOARD))
	if dev != InputRouter.KEYBOARD:
		Input.start_joy_vibration(dev, weak, strong, duration)


func _on_event(kind: String, d: Dictionary) -> void:
	if _bot_stepping:
		_bot_events.append([kind, d])
	_note_since(kind, d)
	if kind == "trade_done" or kind == "trade_declined":
		_note_answer(kind, d)
	var text := ""
	var tally := {}
	match kind:
		"start":
			text = "%s beginnt mit dem Aufbau." % _name(d.player)
		"turn":
			_note_vp()
			text = "Zug %d: %s" % [d.turn, _name(d.player)]
			# Zugwechsel zu einem Computer: kurzes Farbband (Menschen bekommen ihr Abdeckbild bzw. die Würfel).
			if is_bot(int(d.player)) and _pace_scale() > 0.0 and fx != null and fx.bot_stage != null:
				fx.bot_stage.show_turn(int(d.player), float(_pace().get("turn", 0.8)) * _pace_scale())
			# Zugwechsel hörbar: Glocke, wenn ein Mensch dran ist, sonst leises Sanduhr-Klacken.
			if is_bot(int(d.player)):
				Audio.play("end_turn", -7.0)
			else:
				Audio.play("your_turn", -6.0)
			if fx != null and fx.stage != null:
				fx.stage.clear_pin()
			# Am Ende jedes Zugs (= Beginn des nächsten) automatisch speichern, nach dem Zugwechsel.
			_autosave.call_deferred()
		"rolled":
			text = "%s würfelt %d + %d = %d." % [_name(d.player), d.dice[0], d.dice[1], d.sum]
			if view:
				view.set_dice(d.dice[0], d.dice[1])
		"start_rolled":
			text = "Startwurf %s: %d" % [_name(d.player), d.sum]
			if view:
				view.set_dice(d.dice[0], d.dice[1])
		"start_tie":
			var names: Array[String] = []
			for g in d.groups:
				for q in g:
					names.append(_name(int(q)))
			text = "Gleichstand: %s würfeln neu." % " und ".join(names)
			if hud:
				hud.set_prompt("Gleichstand! %s würfeln noch einmal." % " und ".join(names))
		"start_order":
			text = "%s beginnt." % _name(int(d.order[0]))
			if hud:
				hud.set_prompt("Reihenfolge steht fest – %s setzt zuerst und beginnt." % _name(int(d.order[0])))
		"produced":
			var parts: Array[String] = []
			var got: Array = []
			for i in d.gains.size():
				if Res.total(d.gains[i]) > 0:
					parts.append("%s: %s" % [_name(i), Res.describe(d.gains[i])])
					got.append({"player": i, "amounts": d.gains[i]})
			tally = {"head": "Ertrag: ", "gains": got}
			text = "Ertrag: " + ("; ".join(parts) if not parts.is_empty() else "nichts")
		"shortage":
			text = ("Die Bank hat nicht genug %s – es gibt nur den Rest." if d.get("part", false) else "Die Bank hat zu wenig %s – niemand bekommt etwas.") % Res.NAMES[d.resource]
		"undo":
			text = "%s nimmt %s zurück." % [_name(d.player), {"road": "die Straße", "settlement": "die Siedlung", "city": "die Stadt", "bank_trade": "den Tausch mit der Bank"}.get(str(d.kind), "die letzte Aktion")]
		"built":
			var what: String = {"road": "eine Straße", "settlement": "eine Siedlung", "city": "eine Stadt"}[d.kind]
			text = "%s baut %s." % [_name(d.player), what]
			if d.has("gained") and Res.total(d.gained) > 0:
				text += " Erhält %s." % Res.describe(d.gained)
		"seven":
			# Bei jeder 7 im Protokoll: wer wie viele Karten abwirft und bei wem nichts passiert (und warum).
			if hud:
				var turn_no := int(game.turn_number)
				hud.add_log("Eine 7! Wer zu viele Karten hat, wirft die Hälfte ab.", int(game.active), turn_no, kind)
				for h in d.hands:
					hud.add_log(seven_line(_name(int(h.player)), h, int(game.cfg.get("discard_more_than", 7))), int(h.player), turn_no, kind)
		"discarded":
			text = "%s wirft %d Karten ab." % [_name(d.player), d.count]
		"storm":
			var h = game.board.hexes[d.hex]
			text = "%s versetzt den Sturm auf %s%s." % [_name(d.player), Res.TERRAIN_NAMES[h.terrain], (" (%d)" % h.number) if h.number > 0 else ""]
		"stolen":
			var c: int = d.get("count", 1)
			if hud.open_res and not d.get("cards", []).is_empty():
				var names := PackedStringArray()
				for r in d.cards:
					names.append("1 " + Res.NAMES[int(r)])
				text = "%s zieht %s von %s." % [_name(d.player), ", ".join(names), _name(d.victim)]
			else:
				text = "%s zieht %d %s von %s." % [_name(d.player), c, "Karte" if c == 1 else "Karten", _name(d.victim)]
			if hud:
				var st := stolen_toast(int(d.player), int(d.victim), c, d.get("cards", []))
				if st != "":
					hud.toast(st, 3.0)
		"dev_bought":
			text = "%s kauft eine Entwicklungskarte." % _name(d.player)
		"dev_played":
			text = "%s spielt %s aus." % [_name(d.player), Res.DEV_NAMES[d.type]]
		"monopoly":
			text = "%s erhält %d %s." % [_name(d.player), d.count, Res.NAMES[d.resource]]
		"bank_trade":
			text = "%s tauscht %d %s gegen 1 %s." % [_name(d.player), d.rate, Res.NAMES[d.give], Res.NAMES[d.get]]
		"trade_offer":
			text = "%s macht %s ein Angebot." % [_name(d.from), _name(d.to)]
		"trade_done":
			text = "Handel: %s gibt %s, %s gibt %s." % [_name(d.from), Res.describe(d.give), _name(d.to), Res.describe(d.want)]
			if str(d.get("reason", "")) != "":
				text = "Handel: %s gibt %s, %s gibt %s (%s %s)." % [_name(d.from), Res.describe(d.give), _name(d.to), Res.describe(d.want), _name(d.to), d.reason]
		"trade_withdrawn":
			text = "%s zieht das Angebot an %s zurück." % [_name(d.from), _name(d.to)]
		"trade_declined":
			text = "%s lehnt das Angebot ab." % _name(d.to)
			if str(d.get("reason", "")) != "":
				text = "%s lehnt das Angebot ab (%s)." % [_name(d.to), d.reason]
		"ability":
			text = "%s nutzt %s." % [_name(d.player), game.players[d.player].ability().get("name", "")]
		"ability_level":
			text = "%s bringt %s auf Stufe %d." % [_name(d.player), game.players[d.player].ability().get("name", ""), int(d.level)]
		"longest_road":
			text = ("%s hat jetzt den Längsten Handelsweg (%d)." % [_name(d.player), d.length]) if d.player >= 0 else "Niemand hat mehr den Längsten Handelsweg."
		"largest_army":
			text = "%s hat jetzt die Stärkste Wache (%d)." % [_name(d.player), d.count]
		"win":
			_note_vp()
			if d.get("no_points_left", false):
				text = "Keine Punkte mehr zu holen: %s gewinnt mit %d Siegpunkten." % [_name(d.player), d.vp]
			else:
				text = "%s erreicht %d Siegpunkte!" % [_name(d.player), d.vp]
		"win_waiting":
			text = "%s hat %d Siegpunkte – Sieg erst zu Beginn des eigenen Zugs." % [_name(d.player), d.vp]
		"debug_give":
			text = "Testhilfe: %s erhält %s." % [_name(d.player), Res.describe(d.gained)]
	_rumble_for(kind, d)
	if kind == "produced" and _rolling_now and fx != null and fx.yield_seq.busy:
		_yield_log = text  # erst nach der Ertrags-Sequenz verraten
		_yield_tally = tally
		text = ""
	match kind:
		"rolled":
			stats.rolls[clampi(int(d.sum), 0, 12)] += 1
		"produced":
			for i in mini(d.gains.size(), stats.gained.size()):
				stats.gained[i] += Res.total(d.gains[i])
	if text != "" and hud:
		hud.add_log(text, _event_player(kind, d), int(game.turn_number) if not game.is_setup() else 0, kind, tally)
