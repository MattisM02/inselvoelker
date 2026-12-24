extends Node
## Aufbau (dritter Modus, Vorschau): eine laufende Partie – ein Mensch gegen Computer, am Tisch oder online.
## Online führt der Host die Partie; Gäste spielen seine Mitschrift nach (scripts/net/net_aufbau.gd), ihre Befehle
## gehen als Wünsche an ihn. Die Uhr läuft online für alle weiter, auch wenn jemand das Menü offen hat.
## Verbindet den Regelkern (b_game.gd) mit dem Brett (BoardView), den Insulanern (b_people.gd), den Baustellen
## (b_sites.gd) und der Oberfläche (b_hud.gd). Die Uhr läuft in festen Schritten; die Spielgeschwindigkeit
## dehnt und kürzt sie. Bedienung: Cursor rastet auf Ecken, Kanten und Feldern, an denen etwas geht;
## A baut (Ecke: Bauring) bzw. schickt einen Insulaner, X ruft ab, Y Fähigkeit, LT/H Handel, Esc zurück/Pause.

signal finished
signal quit_to_menu
signal rematch_requested
signal settings_changed(values: Dictionary)

const BSave = preload("res://scripts/aufbau/b_save.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const BPeople = preload("res://scripts/aufbau/b_people.gd")
const BSites = preload("res://scripts/aufbau/b_sites.gd")
const BHud = preload("res://scripts/aufbau/b_hud.gd")
const BFields = preload("res://scripts/aufbau/b_fields.gd")
const KtArt = preload("res://scripts/ui/kt_art.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Tempo = preload("res://scripts/core/tempo.gd")
const NetAufbau = preload("res://scripts/net/net_aufbau.gd")
const NetHost = preload("res://scripts/net/net_host.gd")

const STEP := 1.0 / BGame.TICKS_PER_SECOND
## So lange zeigt ein Computer seinen Startplatz, bevor der nächste setzt.
const SETUP_PAUSE := 0.7
## Online: Setzt ein Gast seinen Startplatz so lange nicht, setzt der Computer für ihn (Sekunden).
const SETUP_AFK := 45.0
## Gast: Liegen mehr Zeitschritte des Hosts an, holt er sie ohne Anzeige nach (nach einem Aussetzer).
const CATCH_UP := 15
## Reichweite des Mauszeigers um einen Bauplatz (Bildpunkte bei 720 Zeilen).
const POINTER_REACH := 34.0
const MORNING := Color("#ffe6c2")
const NOON := Color("#ffdcae")
const EVENING := Color("#ffc089")

var settings := {}
var settings_path := ""
var save_slot := 0
var fly_in := false
var net_host = null
## Gast: Verbindung zum Host (net_client.gd); game ist dann das Abbild (b_replica.gd).
var net_client = null
## Host: Übertragung der Partie (net_aufbau.gd).
var kit: NetAufbau = null
## Host: Plätze, deren Gast gerade getrennt ist (der Computer vertritt sie).
var away := {}
var seats: Array = []
var options := {}
var game: BGame
var view: BoardView
var people: BPeople
var sites: BSites
var fields: BFields
var hud: BHud
var bots := {}
## Platz des Menschen, dessen Hand gerade geladen ist (-1: nur Computer, Zuschauen).
var me := 0
## Menschen an diesem Gerät, jeder mit eigenem Cursor, Bauring und Handel: [{seat, device, cursor_kind, …}].
## cursor_kind, cursor_id, spots, _setup_vertex und _setup_sent dieses Bildschirms sowie ring_* und trade_* der
## Oberfläche gehören immer der gerade geladenen Hand (_use). Bei einem einzigen Menschen ist das stets dieselbe.
var hands: Array = []
var _hand := -1
## Teilen sich mehrere Plätze ein Gerät: welche Hand es gerade führt (Gerät -> Index in hands; RT wechselt).
var _lead := {}
const HAND_SCREEN: Array[String] = ["cursor_kind", "cursor_id", "spots", "_setup_vertex", "_setup_sent"]
const HAND_HUD: Array[String] = ["ring_open", "ring_at", "ring_sel", "ring_items", "trade_open", "trade_row", "trade_give",
	"trade_get", "trade_slot", "device_kind"]
## "setup" (Startplätze), "play", "over".
var mode := "setup"
var cursor_kind := ""
var cursor_id := -1
## Wo der Cursor rasten kann: [[kind, id], …]
var spots: Array = []
var _acc := 0.0
var _setup_vertex := -1
var _setup_wait := SETUP_PAUSE
var _spots_dirty := true
var _view_dirty := false
var _sun: DirectionalLight3D = null
## Startplatz gewünscht, die Antwort des Hosts steht noch aus (Gast).
var _setup_sent := false
var _setup_dirty := false
var _afk := 0.0
var _afk_step := -1
var _resync_sent := false
var _canvas: CanvasLayer
## Angebot unter dem Mauszeiger (Platz des Anbieters): Ein Klick nimmt es an.
var _pointer_offer := -1
var pause_menu: PauseMenu
var _pause_layer: CanvasLayer
var _exit_unsaved := false
var _saved_day := -1
## Brettgröße (Name aus data/balance.json), für den Spielstand und die Leitung.
var preset := "standard"

## „Regeln kurz“ im Pausemenü.
const HELP_LINES: Array = [
	"Ziel: Wer zuerst die Siegpunkte erreicht, gewinnt. Siedlung 1, Stadt 2, Wahrzeichen 2, Längster Handelsweg 2, Stärkste Wache 2.",
	"Insulaner: Jede Siedlung beherbergt 2, jede Stadt 4. Sie ernten auf den Feldern an ihrer Siedlung, je höher die Punkte des Zahlenchips, desto schneller.",
	"Bauen: Cursor auf einen Platz, dann wählen. Bezahlt wird sofort, ein Insulaner baut fertig.",
	"Wachsen: 1 Getreide und 1 Wolle für einen weiteren Insulaner, solange ein Schlafplatz frei ist.",
	"Sturm: Er zieht jeden zweiten Tag weiter, ein Pfeil zeigt wohin. Unter dem Sturm wird nicht geerntet. Wächter lenken ihn von ihren Feldern ab.",
	"Handel: Bank 4:1, Häfen 3:1 und 2:1. Mit Mitspielern 1:1: ein Angebot an alle, wer zuerst annimmt, bekommt es.",
]


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	preset = str(opts.get("board", "standard"))
	var cfg: Dictionary = Game.load_config("res://data/balance.json", preset).duplicate()
	if opts.get("win_points") is int:
		cfg["win_points"] = int(opts.win_points)
	var ids: Array = seats.map(func(s): return str(s.people))
	game = BGame.new()
	game.setup(cfg, BGame.load_aufbau(), ids, seed_value if seed_value >= 0 else int(randi()))
	_seat_up()
	# Die neue Partie ersetzt den alten Spielstand sofort (sonst setzte „Fortsetzen“ nach einem Neustart die alte fort).
	save_now()


## Gespeicherte Partie fortsetzen (main.gd): g kommt geprüft aus b_save.gd, seat_list trägt die Geräte von heute.
func start_loaded(seat_list: Array, opts: Dictionary, g: BGame, board_preset: String) -> void:
	seats = seat_list
	options = opts
	preset = board_preset
	game = g
	mode = "setup" if game.phase == "setup" else "play"
	_seat_up()


func _seat_up() -> void:
	me = -1
	for p in seats.size():
		var bot := bool(seats[p].get("bot", false))
		game.players[p].player_name = PlayerState.BOT_NAME if bot else str(seats[p].get("name", ""))
		if bot:
			bots[p] = BBot.new(game, p, str(seats[p].get("level", "medium")))
		elif bool(seats[p].get("net", false)):
			pass  # Gast: spielt an seinem Rechner
		else:
			_add_hand(p, int(seats[p].get("device", InputRouter.KEYBOARD)))
	if not hands.is_empty():
		me = int(hands[0].seat)
	if net_host != null:
		kit = NetAufbau.new(game, preset)
	_begin()


## Gast einer Online-Partie: client.game ist das Abbild, das die Mitschrift des Hosts nachspielt.
func start_net(seat_list: Array, opts: Dictionary, client) -> void:
	seats = seat_list
	options = opts
	net_client = client
	game = client.game
	me = int(client.seat)
	_add_hand(me, int(seats[me].get("device", InputRouter.KEYBOARD)) if me >= 0 and me < seats.size() else InputRouter.KEYBOARD)
	mode = "setup" if game.phase == "setup" else "play"
	_begin()
	client.inbox_changed.connect(_drain_inbox)
	client.rejected.connect(_on_rejected)
	_drain_inbox()
	if game.phase == "over":
		_on_game_event("win", {"player": game.winner, "vp": game.vp(game.winner) if game.winner >= 0 else 0})


func online() -> bool:
	return net_host != null or net_client != null


# --- Hände (Menschen an diesem Gerät) ----------------------------------------------

func _add_hand(seat: int, device: int) -> void:
	hands.append({"seat": seat, "device": device, "idle": false, "cursor_kind": "", "cursor_id": -1, "spots": [],
		"_setup_vertex": -1, "_setup_sent": false, "ring_open": false, "ring_at": -1, "ring_sel": 0, "ring_items": [],
		"trade_open": false, "trade_row": 0, "trade_give": 0, "trade_get": 1, "trade_slot": 0,
		"device_kind": "keyboard" if device == InputRouter.KEYBOARD else "pad"})


func is_local(p: int) -> bool:
	return _hand_of(p) >= 0


func _hand_of(seat: int) -> int:
	for i in hands.size():
		if int(hands[i].seat) == seat:
			return i
	return -1


## Hand, die dieses Gerät führt (-1: keine). Ein einziger Mensch wird von jedem Gerät geführt.
func _hand_for(device: int) -> int:
	if hands.size() <= 1:
		return hands.size() - 1
	# Startplätze: Wer dran ist, führt sein Gerät, auch wenn es sich mehrere teilen.
	if mode == "setup" and game != null and game.phase == "setup":
		var sp := _hand_of(game.setup_player())
		if sp >= 0 and int(hands[sp].device) == device:
			return sp
	if _lead.has(device):
		return int(_lead[device])
	for i in hands.size():
		if int(hands[i].device) == device:
			return i
	return -1


## Mehrere Plätze an einem Gerät: Die erste Hand führt es, die übrigen ruhen (blasser Cursor), RT wechselt weiter.
func _mark_leads() -> void:
	for i in hands.size():
		var d := int(hands[i].device)
		if not _lead.has(d):
			_lead[d] = i
		hands[i].idle = int(_lead[d]) != i


func _next_on_device(device: int) -> bool:
	var mine: Array = range(hands.size()).filter(func(i): return int(hands[i].device) == device)
	if mine.size() < 2:
		return false
	_lead[device] = mine[(mine.find(_hand_for(device)) + 1) % mine.size()]
	for i in mine:
		hands[i].idle = int(_lead[device]) != i
	return true


## Stand der Hand i (für Tests und Bildwerkzeuge): der Eintrag aus hands, auf dem Laufenden.
func hand_state(i: int) -> Dictionary:
	_store()
	return hands[i]


func _store() -> void:
	if _hand < 0 or hud == null:
		return
	var h: Dictionary = hands[_hand]
	for k in HAND_SCREEN:
		h[k] = get(k)
	for k in HAND_HUD:
		h[k] = hud.get(k)


## Hand i laden: Ab jetzt meinen me, der Cursor, der Bauring und der Handel diesen Platz.
func _use(i: int) -> void:
	if i == _hand or i < 0 or i >= hands.size():
		return
	_store()
	_hand = i
	var h: Dictionary = hands[i]
	me = int(h.seat)
	hud.me = me
	for k in HAND_SCREEN:
		set(k, h[k])
	for k in HAND_HUD:
		hud.set(k, h[k])


## f für jede Hand ausführen (ohne Menschen: einmal), danach ist wieder die bisherige geladen.
func _all(f: Callable) -> void:
	if hands.is_empty():
		f.call()
		return
	var keep := _hand
	for i in hands.size():
		_use(i)
		f.call()
	_use(keep)


func _close_panels() -> void:
	hud.ring_open = false
	hud.trade_open = false


func _reset_cursor() -> void:
	cursor_kind = ""
	cursor_id = -1


func _begin() -> void:
	Tempo.catch_up = false
	Settings.apply_speed({"bot_speed": settings.get("bot_speed", options.get("speed", "normal"))})
	view = BoardView.new()
	# Mehrere Menschen am Gerät: rechts bleibt eine Spalte für ihre Fähigkeiten frei.
	view.fit_margins = [262, 52, 20 if hands.size() <= 1 else 128, 76]
	view.piece_symbols = bool(settings.get("piece_symbols", false))
	add_child(view)
	view.build(game)
	var dice := view.get_node_or_null("Dice")
	if dice != null:
		dice.visible = false
	_sun = view.find_child("Sun", true, false) as DirectionalLight3D
	var colors: Array = []
	var names: Array = []
	for ps in game.players:
		colors.append(ps.board_color())
		names.append(ps.people_name() if ps.is_computer() else ps.short_name())
	people = BPeople.new()
	people.reduced = bool(settings.get("reduce_motion", false))
	view.add_child(people)
	people.setup(game, colors)
	sites = BSites.new()
	sites.game = game
	sites.colors = colors
	view.add_child(sites)
	fields = BFields.new()
	fields.reduced = people.reduced
	fields.locals = hands.map(func(h): return int(h.seat))
	view.add_child(fields)
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	hud = BHud.new()
	hud.game = game
	hud.view = view
	hud.me = maxi(me, 0)
	hud.names = names
	hud.reduced = people.reduced
	if net_client != null:
		hud.over_rows = ["Hauptmenü"]
	elif not bool(options.get("test", false)):
		hud.over_rows = ["Revanche", "Lobby"]
	hud.menu_only = online()
	hud.hands = hands
	hud.locals = hands.map(func(h): return int(h.seat))
	if not hands.is_empty():
		_hand = 0
		hud.device_kind = str(hands[0].device_kind)
		_mark_leads()
	_canvas.add_child(hud)
	hud.coin_landed.connect(_on_coin_landed)
	game.event.connect(_on_game_event)
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	Audio.attach(null)
	Audio.set_music("game")
	view.sync(game)
	# Erst jetzt hören die Felder zu: Was beim Start (oder Laden) schon steht, federt nicht nach.
	fields.setup(game, view, people, colors)
	sites.raised.connect(func(node: Node3D): fields._on_piece(node, "landmark"))
	_setup_targets()


func _exit_tree() -> void:
	if game != null and game.event.is_connected(_on_game_event):
		game.event.disconnect(_on_game_event)
	for pair in [[InputRouter.pressed, _on_pressed], [InputRouter.pointer_moved, _on_pointer], [InputRouter.wheel, _on_wheel],
			[InputRouter.pointer_drag, _on_drag]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])
	if net_client != null:
		if net_client.inbox_changed.is_connected(_drain_inbox):
			net_client.inbox_changed.disconnect(_drain_inbox)
		if net_client.rejected.is_connected(_on_rejected):
			net_client.rejected.disconnect(_on_rejected)


## Für main.gd (Meldungen am Bildrand schweigen über der Siegtafel).
func victory_open() -> bool:
	return mode == "over"


func ending() -> bool:
	return false


func is_paused() -> bool:
	return pause_menu != null


func _color() -> Color:
	return game.players[maxi(me, 0)].color()


# --- Zeit -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or view == null:
		return
	# Online läuft die Uhr für alle weiter, auch mit offenem Menü.
	var running := mode == "play" and (online() or not is_paused())
	if net_client != null:
		_guest_time(delta)
	if mode == "setup":
		_setup_tick(delta)
	elif running and net_client == null:
		_acc += delta * Tempo.rate()
		var steps := 0
		while _acc >= STEP and steps < 20 and game.phase == "run":
			_acc -= STEP
			steps += 1
			game.step()
			for p in bots:
				bots[p].think()
		_acc = minf(_acc, STEP)
		# Jeden neuen Tag sichern: Ein Absturz kostet höchstens einen Tag.
		if game.phase == "run" and game.day() != _saved_day:
			save_now()
	if _setup_dirty:
		_setup_dirty = false
		_setup_targets()
	if _view_dirty:
		_view_dirty = false
		view.sync(game)
	if _spots_dirty:
		_spots_dirty = false
		_all(_refresh_spots)
	people.update(_acc / STEP, delta, running)
	sites.sync()
	_daylight()
	_fields_tick(delta)
	hud.show_spots = mode == "play"
	if hands.is_empty():
		hud.cursor_kind = cursor_kind
		hud.cursor_id = cursor_id
		hud.spots = spots
	_store()


## Reagierende Felder: Spuren und Bewegungen weiterführen; das Feld unter jedem Cursor trägt den Saum seines Volks.
func _fields_tick(delta: float) -> void:
	fields.update(delta)
	_store()
	var show := mode == "play" and not is_paused()
	for i in hands.size():
		var h: Dictionary = hands[i]
		var on: bool = show and str(h.cursor_kind) == "hex" and not bool(h.idle) and not bool(h.ring_open) and not bool(h.trade_open)
		fields.select_hex(i, int(h.cursor_id) if on else -1, Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[int(h.seat)].people_id), "#f1e6c8"))))


## Tageslicht wandert warm über die Insel: morgens hell, abends golden, nie dunkel.
func _daylight() -> void:
	if _sun == null or people.reduced:
		return
	var f := game.day_fraction() if game.phase != "setup" else 0.3
	var col := MORNING.lerp(NOON, smoothstep(0.0, 0.45, f)).lerp(EVENING, smoothstep(0.55, 1.0, f))
	_sun.light_color = col
	_sun.light_energy = 2.15 * (1.0 - 0.14 * smoothstep(0.6, 1.0, f))


# --- Startplätze ----------------------------------------------------------------

func _setup_targets() -> void:
	if game.phase != "setup":
		return
	var keep := _hand
	var shown := false
	for i in maxi(hands.size(), 1):
		_use(i)
		if game.setup_player() != me or _setup_sent:
			spots = []
			cursor_kind = ""
			cursor_id = -1
			continue
		shown = true
		hud.hint = i
		if _setup_vertex < 0:
			var ids: Array = game.setup_spots()
			view.set_targets("vertex", ids, _color())
			spots = ids.map(func(v): return ["vertex", int(v)])
		else:
			var ids: Array = game.setup_roads(_setup_vertex)
			view.set_targets("edge", ids, _color())
			spots = ids.map(func(e): return ["edge", int(e)])
		_spots_dirty = false
		_snap_cursor()
	if not shown:
		view.set_targets("", [], _color())
	_use(keep)


func _setup_tick(delta: float) -> void:
	if game.phase != "setup":
		_start_play()
		return
	var p := game.setup_player()
	if is_local(p) or net_client != null:
		return
	var bot = bots.get(p)
	if bot == null:
		# Gast am Zug: Er setzt selbst. Tut er lange nichts, setzt der Computer für ihn.
		if _afk_step != game.setup_step:
			_afk_step = game.setup_step
			_afk = 0.0
		_afk += delta
		if _afk < SETUP_AFK:
			return
		bot = BBot.new(game, p, "medium")
	else:
		_setup_wait -= delta * Tempo.rate()
		if _setup_wait > 0.0:
			return
	_setup_wait = SETUP_PAUSE
	var c: Array = bot.setup_choice()
	game.setup_place(p, int(c[0]), int(c[1]))
	_view_dirty = true
	if game.phase == "setup":
		_setup_targets()
	else:
		_start_play()


func _start_play() -> void:
	mode = "play"
	view.set_targets("", [], _color())
	_view_dirty = true
	_spots_dirty = true
	_all(_reset_cursor)


# --- Cursor ---------------------------------------------------------------------

func _refresh_spots() -> void:
	_spots_dirty = false
	if mode != "play" or me < 0:
		if mode != "setup":
			spots = []
		return
	spots = []
	for v in game.buildings:
		if int(game.buildings[v].player) == me:
			spots.append(["vertex", int(v)])
	for v in game.valid_spots(me, "settlement"):
		spots.append(["vertex", int(v)])
	for e in game.valid_spots(me, "road"):
		spots.append(["edge", int(e)])
	for hi in game.board.hexes.size():
		if game.slots(me, hi) > 0:
			spots.append(["hex", hi])
	if not _has_spot(cursor_kind, cursor_id):
		_snap_cursor()


func _has_spot(kind: String, id: int) -> bool:
	for s in spots:
		if s[0] == kind and int(s[1]) == id:
			return true
	return false


func _spot_px(s: Array) -> Vector2:
	return view.screen_pos(str(s[0]), int(s[1]))


## Cursor auf den Platz, der dem bisherigen am nächsten liegt (sonst der Bildmitte).
func _snap_cursor() -> void:
	if spots.is_empty():
		cursor_kind = ""
		cursor_id = -1
		return
	var from: Vector2 = view.screen_pos(cursor_kind, cursor_id) if cursor_id >= 0 and cursor_kind != "" else hud.size * 0.5
	var best: Array = spots[0]
	var best_d := INF
	for s in spots:
		var d := _spot_px(s).distance_to(from)
		if d < best_d:
			best_d = d
			best = s
	cursor_kind = str(best[0])
	cursor_id = int(best[1])


## Ein Schritt in Richtung dir: der nächste Platz im Kegel dieser Richtung.
func _step(dir: Vector2) -> bool:
	if cursor_id < 0:
		_snap_cursor()
		return cursor_id >= 0
	var from: Vector2 = view.screen_pos(cursor_kind, cursor_id)
	var best: Array = []
	var best_score := INF
	for s in spots:
		if s[0] == cursor_kind and int(s[1]) == cursor_id:
			continue
		var d := _spot_px(s) - from
		var along := d.dot(dir)
		var side := absf(d.cross(dir))
		if along < 4.0 or side > along * 1.7:
			continue
		var score := along + side * 2.0
		if score < best_score:
			best_score = score
			best = s
	if best.is_empty():
		return false
	cursor_kind = str(best[0])
	cursor_id = int(best[1])
	return true


# --- Eingaben -------------------------------------------------------------------

func _on_pointer(pos: Vector2) -> void:
	if hud == null or game == null:
		return
	# Die Maus gehört zur Tastatur: Sie führt deren Hand (sitzt dort niemand, bleibt ihr nur Menü und Siegtafel).
	if pause_menu != null:
		var pc: StringName = pause_menu.hover(pos)
		if pc != &"":
			InputRouter.claim_pointer(pc)
		return
	var hi := _hand_for(InputRouter.KEYBOARD)
	_use(hi)
	hud.mouse_hand = hi >= 0 or hands.is_empty()
	_pointer_offer = -1
	var h: Dictionary = hud.hit(pos)
	if not h.is_empty():
		match str(h.what):
			"ring":
				hud.ring_sel = int(h.i)
				InputRouter.claim_pointer(&"accept")
			"over":
				hud.over_sel = int(h.i)
				InputRouter.claim_pointer(&"accept")
			"trade_give":
				hud.trade_row = 0
				hud.trade_give = int(h.i)
				InputRouter.claim_pointer(&"b_give")
			"trade_get":
				hud.trade_row = 1
				hud.trade_get = int(h.i)
				InputRouter.claim_pointer(&"accept")
			"trade_slot":
				hud.trade_row = 2
				hud.trade_slot = int(h.i)
				InputRouter.claim_pointer(&"accept")
			"offer":
				_pointer_offer = int(h.i)
				InputRouter.claim_pointer(&"b_take")
			"ability":
				InputRouter.claim_pointer(&"y")
			"trade":
				InputRouter.claim_pointer(&"lt")
			_:
				InputRouter.claim_pointer(&"b_none")
		return
	if is_paused() or mode == "over" or hud.ring_open or hud.trade_open or hi < 0:
		return
	var best: Array = []
	var best_d := POINTER_REACH
	for s in spots:
		var d := _spot_px(s).distance_to(pos)
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return
	cursor_kind = str(best[0])
	cursor_id = int(best[1])
	InputRouter.claim_pointer(&"accept", &"x" if cursor_kind == "hex" else &"")


func _on_wheel(step: int, pos: Vector2) -> void:
	if view != null and not is_paused() and mode != "over":
		view.zoom_at(pos, -0.1 * step)


func _on_drag(_button: int, rel: Vector2, pos: Vector2) -> void:
	if view != null and not is_paused() and mode != "over":
		view.pan_screen(pos - rel, pos)


static func _dir(cmd: StringName) -> Vector2:
	match cmd:
		&"up":
			return Vector2.UP
		&"down":
			return Vector2.DOWN
		&"left":
			return Vector2.LEFT
		&"right":
			return Vector2.RIGHT
	return Vector2.ZERO


func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null or hud == null:
		return
	var dir := _dir(cmd)
	if mode == "over":
		if dir.x != 0.0:
			hud.over_sel = posmod(hud.over_sel + int(dir.x), hud.over_rows.size())
			Audio.play("ui_move")
		elif cmd == &"accept":
			Audio.play("ui_confirm")
			match str(hud.over_rows[hud.over_sel]):
				"Revanche":
					rematch_requested.emit()
				"Hauptmenü":
					# Gast: verlässt die Runde. Sonst nimmt ihn die Wahl des Gastgebers mit (Revanche oder Lobby).
					if net_client != null:
						quit_to_menu.emit()
					else:
						finished.emit()
				_:
					finished.emit()
		return
	if pause_menu != null:
		# Jedes Gerät am Tisch bedient das Menü (wer es öffnete, hat vielleicht den Raum verlassen).
		pause_menu.handle(cmd)
		return
	if cmd == &"start":
		open_pause(device)
		return
	var hi := _hand_for(device)
	if hi < 0:
		if cmd == &"back" and hands.is_empty():
			open_pause(device)
		return
	_use(hi)
	hud.hint = hi
	hud.device_kind = "keyboard" if device == InputRouter.KEYBOARD else "pad"
	if cmd == &"rt" and _next_on_device(device):
		Audio.play("ui_move")
		return
	if cmd == &"b_take":
		if mode == "play" and _pointer_offer >= 0:
			_cmd("accept", [_pointer_offer], "")
		return
	if hud.trade_open:
		_trade_input(cmd, dir)
		return
	if hud.ring_open:
		_ring_input(cmd, dir)
		return
	if dir != Vector2.ZERO:
		if _step(dir):
			Audio.play("ui_move")
		return
	match cmd:
		&"accept":
			_act()
		&"x":
			if mode == "play" and cursor_kind == "hex":
				_cmd("recall", [cursor_id], "ui_back")
				_spots_dirty = true
		&"y":
			if mode == "play":
				_cmd("use_ability", [], "")
		&"lt":
			if mode == "play":
				hud.trade_open = true
				hud.trade_row = 0
				Audio.play("ui_confirm")
		&"lb":
			view.zoom_by(0.12)
		&"rb":
			view.zoom_by(-0.12)
		&"back":
			if mode == "setup" and _setup_vertex >= 0:
				_setup_vertex = -1
				_setup_targets()
				Audio.play("ui_back")
			else:
				open_pause(device)


# --- Pause ------------------------------------------------------------------------

## Dasselbe Pausemenü wie in den anderen Modi (mittig): Weiter, Regeln kurz, Optionen, Speichern, Neu starten,
## Hauptmenü, Spiel beenden. Am eigenen Gerät steht die Uhr, online läuft die Partie weiter.
func open_pause(device: int) -> void:
	if pause_menu != null or mode == "over":
		return
	_all(_close_panels)
	hud.paused = true
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.kind = InputRouter.device_kind(device)
	pause_menu.settings = settings
	pause_menu.settings_path = settings_path
	pause_menu.show_history = false
	var rules: Array = []
	for line in HELP_LINES:
		rules.append(tr(line))
	pause_menu.rules_override = "\n".join(rules)
	pause_menu.can_save = saves()
	if pause_menu.can_save:
		pause_menu.quit_question = "Partie wirklich verlassen? Die Partie wird gespeichert."
		pause_menu.exit_question = "Spiel beenden? Die Partie wird gespeichert."
	pause_menu.can_restart = can_restart()
	pause_menu.show_main()
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.restart_confirmed.connect(func():
		close_pause()
		rematch_requested.emit())
	pause_menu.exit_confirmed.connect(exit_game)
	pause_menu.options_changed.connect(func(v: Dictionary):
		settings = v
		people.reduced = bool(v.get("reduce_motion", false))
		hud.reduced = people.reduced
		fields.reduced = people.reduced
		view.piece_symbols = bool(v.get("piece_symbols", false))
		options["speed"] = str(v.get("bot_speed", Tempo.stage))
		Settings.apply_speed({"bot_speed": options.speed})
		_view_dirty = true
		settings_changed.emit(v))
	pause_menu.save_requested.connect(func():
		var err := save_now()
		pause_menu.show_saved("Gespeichert. Fortsetzen über das Hauptmenü." if err == "" else "✗ " + tr(err)))
	pause_menu.quit_confirmed.connect(func():
		save_now()
		close_pause()
		quit_to_menu.emit())
	Audio.play("pause", -8.0)


func close_pause() -> void:
	if pause_menu == null:
		return
	Audio.play("pause", -10.0, 0.9)
	_pause_layer.queue_free()
	_pause_layer = null
	pause_menu = null
	hud.paused = false


## „Neu starten“: nur am eigenen Gerät und wenn main.gd eine Revanche starten kann.
func can_restart() -> bool:
	return not online() and game != null and game.phase != "over" and not rematch_requested.get_connections().is_empty()


## „Spiel beenden“ bestätigt: erst speichern (schlägt es fehl, beendet erst die zweite Bestätigung), dann schließen.
func exit_game() -> void:
	if saves():
		var err := save_now()
		if err != "" and pause_menu != null and not _exit_unsaved:
			_exit_unsaved = true
			pause_menu.show_saved("✗ %s Erneut beenden geht ohne Speichern." % tr(err))
			return
	close_pause()
	if online():
		quit_to_menu.emit()
	Audio.quit_game()


# --- Spielstand -------------------------------------------------------------------

## Wird diese Partie gespeichert? Am eigenen Gerät ja (auch mit mehreren Menschen); online führt der Host die Partie,
## dort gibt es den Wiedereinstieg über die Leitung.
func saves() -> bool:
	return not online() and BSave.enabled() and game != null and game.phase != "over"


## Schreibt den Spielstand ("" oder Fehlermeldung). Ohne Speichern (Tests, online) geschieht nichts.
func save_now() -> String:
	if not saves():
		return ""
	var plain: Array = []
	for st in seats:
		var e := {"people": str(st.get("people", "")), "bot": bool(st.get("bot", false)), "name": str(st.get("name", ""))}
		if e.bot:
			e["level"] = str(st.get("level", "medium"))
		plain.append(e)
	var keep := {"mode": "aufbau", "board": preset, "speed": str(options.get("speed", "normal"))}
	for k in ["test", "menu_return", "win_points"]:
		if options.has(k):
			keep[k] = options[k]
	_saved_day = game.day()
	return BSave.write(game, preset, plain, keep)


## Befehl des Menschen an diesem Gerät: am Tisch und am Host sofort, beim Gast als Wunsch an den Host (das Ergebnis
## kommt mit dessen Mitschrift zurück). true = ausgeführt bzw. unterwegs; false = geht nicht (mit Ton).
func _cmd(a: String, args: Array, ok_sound := "ui_confirm") -> bool:
	var ok := game.why_not(me, a, args) == ""
	if ok and net_client != null:
		ok = net_client.request(a, args) >= 0
	elif ok:
		ok = bool(game.command(me, a, args).ok)
	if not ok:
		Audio.play("not_allowed")
	elif ok_sound != "":
		Audio.play(ok_sound)
	return ok


func _act() -> void:
	if cursor_id < 0:
		return
	if mode == "setup":
		if game.setup_player() != me:
			return
		if cursor_kind == "vertex":
			_setup_vertex = cursor_id
			Audio.play("ui_confirm")
			_setup_targets()
		elif cursor_kind == "edge" and _setup_vertex >= 0:
			if _cmd("setup_place", [_setup_vertex, cursor_id], ""):
				_setup_sent = net_client != null
				_setup_vertex = -1
				_setup_wait = SETUP_PAUSE
				_view_dirty = true
				_setup_targets()
		return
	match cursor_kind:
		"edge":
			var cost: Array = game.cost_of(me, "road", cursor_id)
			if not _cmd("order", ["road", cursor_id]):
				hud.deny(view.screen_pos("edge", cursor_id), cost, me)
		"hex":
			_cmd("assign", [cursor_id])
		"vertex":
			_open_ring(cursor_id)
	_spots_dirty = true


# --- Bauring --------------------------------------------------------------------

func _ring_state(why: String) -> String:
	return "ok" if why == "" else ("cost" if why == "cost" else "lock")


func ring_items(v: int) -> Array:
	return [
		{"state": _ring_state(game.can_order(me, "settlement", v)), "cost": game.cost_of(me, "settlement", v)},
		{"state": _ring_state(game.can_order(me, "city", v)), "cost": game.cost_of(me, "city", v)},
		{"state": _ring_state(game.can_grow(me, v)), "cost": game.cost_of(me, "grow")},
		{"state": _ring_state(game.can_guard(me, v)), "cost": game.cost_of(me, "guard")},
		{"state": _ring_state(game.can_order(me, "landmark", v)), "cost": game.cost_of(me, "landmark", v)},
	]


func _open_ring(v: int) -> void:
	hud.ring_at = v
	hud.ring_items = ring_items(v)
	hud.ring_sel = 0
	for i in hud.ring_items.size():
		if hud.ring_items[i].state == "ok":
			hud.ring_sel = i
			break
	hud.ring_open = true
	Audio.play("ui_confirm")


func _ring_input(cmd: StringName, dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		# Der Platz, der in dieser Richtung am nächsten liegt.
		var best := hud.ring_sel
		var best_dot := 0.3
		var here: Vector2 = hud.ring_rect(hud.ring_sel).get_center()
		for i in BHud.RING.size():
			if i == hud.ring_sel:
				continue
			var d: Vector2 = (hud.ring_rect(i).get_center() - here).normalized()
			if d.dot(dir) > best_dot:
				best_dot = d.dot(dir)
				best = i
		if best != hud.ring_sel:
			hud.ring_sel = best
			Audio.play("ui_move")
		return
	if cmd == &"back" or cmd == &"b_none":
		hud.ring_open = false
		Audio.play("ui_back")
		return
	if cmd != &"accept":
		return
	var v: int = hud.ring_at
	hud.ring_items = ring_items(v)
	var it: Dictionary = hud.ring_items[hud.ring_sel]
	if it.state != "ok":
		Audio.play("not_allowed")
		return
	match str(BHud.RING[hud.ring_sel].id):
		"grow":
			_cmd("grow", [v])
		"guard":
			_cmd("make_guard", [v])
		var kind:
			_cmd("order", [kind, v])
	hud.ring_open = false
	_spots_dirty = true


# --- Handel ---------------------------------------------------------------------

func _trade_input(cmd: StringName, dir: Vector2) -> void:
	if dir.x != 0.0:
		if hud.trade_row == 0:
			hud.trade_give = posmod(hud.trade_give + int(dir.x), Res.COUNT)
		elif hud.trade_row == 1:
			hud.trade_get = posmod(hud.trade_get + int(dir.x), Res.COUNT)
		else:
			hud.trade_slot = posmod(hud.trade_slot + int(dir.x), hud.others().size() + 1)
		Audio.play("ui_move")
	elif dir.y != 0.0:
		hud.trade_row = clampi(hud.trade_row + (1 if dir.y > 0.0 else -1), 0, 2)
		Audio.play("ui_move")
	elif cmd == &"b_give":
		Audio.play("ui_move")
	elif cmd == &"accept":
		if hud.trade_row == 0:
			hud.trade_row = 1
			if hud.trade_get == hud.trade_give:
				hud.trade_get = (hud.trade_give + 1) % Res.COUNT
			Audio.play("ui_move")
		elif hud.trade_row == 1:
			_cmd("trade", [hud.trade_give, hud.trade_get], "")
		elif hud.trade_slot == 0:
			# Mit den Mitspielern: anbieten, was oben gewählt ist (1 gegen 1); steht schon eins, zieht A es zurück.
			if game.has_offer(me):
				_cmd("withdraw", [], "ui_back")
			else:
				_cmd("offer", [hud.trade_give, hud.trade_get], "ui_confirm")
		else:
			_cmd("accept", [int(hud.others()[hud.trade_slot - 1])], "")
	elif cmd in [&"back", &"lt"]:
		hud.trade_open = false
		Audio.play("ui_back")


# --- Ereignisse des Regelkerns ---------------------------------------------------

func _on_game_event(kind: String, d: Dictionary) -> void:
	match kind:
		"harvest":
			# Der Ton kommt, wenn die Münze in ihrem Symbol aufgeht (_on_coin_landed).
			hud.fly(view.screen_pos("vertex", int(d.home)), int(d.player), int(d.res), ["vertex", int(d.home)])
		"fish":
			hud.fly(view.screen_pos("vertex", int(d.at)), int(d.player), int(d.res), ["vertex", int(d.at)])
		"built":
			_view_dirty = true
			_spots_dirty = true
			if bool(d.get("setup", false)):
				_setup_sent = false
				for h in hands:
					h["_setup_sent"] = false
				_setup_dirty = true
			Audio.play({"road": "build_road", "settlement": "build_settlement", "city": "build_city"}.get(str(d.kind), "bonus"),
				0.0 if is_local(int(d.player)) else -8.0)
		"assigned", "recalled":
			_spots_dirty = true
			# Geschickt oder abgerufen: Der Saum des Felds leuchtet kurz in der Farbe des Volks.
			if is_local(int(d.player)):
				fields.flash_hex(int(d.hex), Color(str(KtArt.PEOPLE_LIGHT.get(str(game.players[int(d.player)].people_id), "#f1e6c8"))))
		"site", "grown", "guard":
			_spots_dirty = true
		"storm":
			_view_dirty = true
			Audio.play_storm_sting()
		"ability":
			Audio.play_ability(str(d.id))
			if is_local(int(d.player)):
				hud.pulse("ability%d" % int(d.player))
			if d.has("from"):
				hud.fly_between(int(d.from), int(d.player), int(d.res))
		"trade":
			if is_local(int(d.player)):
				Audio.play_trade()
		"offer":
			# Ein Angebot an alle: Das Schild am Anbieter blinkt kurz auf.
			hud.pulse("offer%d" % int(d.player))
			if not is_local(int(d.player)):
				Audio.play("notify", -12.0)
		"deal":
			# Getauscht: Die beiden Rohstoffe fliegen zwischen den Tafeln hin und her.
			hud.fly_between(int(d.from), int(d.to), int(d.give))
			hud.fly_between(int(d.to), int(d.from), int(d.get))
			if is_local(int(d.from)) or is_local(int(d.to)):
				Audio.play_trade()
		"longest_road", "guard_title":
			if int(d.player) >= 0:
				Audio.play("bonus", 0.0 if is_local(int(d.player)) else -8.0)
		"win":
			# Die Partie ist entschieden: Es gibt nichts mehr fortzusetzen.
			if not online():
				BSave.delete()
			mode = "over"
			hud.over = true
			hud.over_sel = 0
			_all(_close_panels)
			_view_dirty = true
			Audio.play("win" if is_local(int(d.player)) else "notify")


## Eine Münze ist an der Tafel angekommen: leiser Ton für die Menschen an diesem Gerät, bei mehreren kurz
## hintereinander ansteigend.
func _on_coin_landed(player: int, r: int, streak: int) -> void:
	if is_local(player) and mode != "over":
		Audio.play("res_%s" % Res.KEYS[r], -10.0, 1.0 + 0.05 * mini(streak, 6))


# --- Online -----------------------------------------------------------------------

## Gast: Schritte des Hosts aus dem Postfach ins Abbild (dort warten sie auf ihren Takt).
func _drain_inbox() -> void:
	while net_client != null and net_client.game == game and not net_client.inbox.is_empty():
		var item: Dictionary = net_client.inbox.pop_front()
		if str(item.get("t", "")) == "ev" and not net_client.apply_batch(item):
			return


## Gast: die Mitschrift des Hosts nachspielen – Befehle sofort, Zeitschritte im Takt des Hosts. Liegt er zurück,
## läuft die Uhr etwas schneller; nach einem Aussetzer holt er ohne Anzeige auf.
func _guest_time(delta: float) -> void:
	var waiting: int = game.steps_waiting()
	if waiting > CATCH_UP:
		while game.steps_waiting() > 2 and game.play_next():
			pass
		_acc = 0.0
		waiting = game.steps_waiting()
		_view_dirty = true
		_spots_dirty = true
	_acc += delta * float(game.host_rate) * (1.0 + 0.3 * maxf(0.0, waiting - 1.0))
	var n := 0
	while not game.ops.is_empty() and n < 60:
		if game.step_next():
			if _acc < STEP:
				break
			_acc -= STEP
		if not game.play_next():
			break
		n += 1
	if not game.step_next():
		_acc = minf(_acc, STEP)  # der nächste Zeitschritt ist noch unterwegs: so lange steht die Uhr
	if game.desync and not _resync_sent:
		# Das Abbild weicht ab (Prüfsumme): den ganzen Stand neu holen. Der Host schickt ihn wie nach einem Abbruch.
		_resync_sent = true
		net_client.request(NetAufbau.RESYNC, [])


## Gast: Der Host hat einen Wunsch abgelehnt (z. B. war ein anderer schneller am Bauplatz).
func _on_rejected(_id: int, _err: String) -> void:
	Audio.play("not_allowed")
	if _setup_sent:
		_setup_sent = false
		for h in hands:
			h["_setup_sent"] = false
		_setup_dirty = true
	_spots_dirty = true


## Host (online_session.gd): Wünsche der Gäste kommen sofort dran, die Regeln prüft net_apply.
func net_gate(_seat: int, _a: String) -> int:
	return NetHost.Gate.APPLY


func net_apply(seat: int, a: String, args: Array) -> Dictionary:
	var r: Dictionary = kit.apply(seat, a, args)
	if bool(r.get("resync", false)) and net_host != null:
		net_host._send_init(net_host.gid_of_seat(seat))
	_spots_dirty = true
	return r


func net_kit() -> NetAufbau:
	return kit


func recap_data(_seat: int) -> Dictionary:
	return {}


func player_name(seat: int) -> String:
	return str(hud.names[seat]) if hud != null and seat >= 0 and seat < hud.names.size() else ""


## Host: Der Gast auf diesem Platz ist getrennt – bis er zurück ist, spielt der Computer für ihn.
func net_away(seat: int) -> void:
	away[seat] = true
	bots[seat] = BBot.new(game, seat, "medium")
	if hud != null:
		hud.away = away


func net_back(seat: int) -> void:
	away.erase(seat)
	if not bool(seats[seat].get("bot", false)):
		bots.erase(seat)
	if hud != null:
		hud.away = away


## Gast: Die Verbindung ist abgerissen und wird neu aufgebaut bzw. vom Host kommt gerade nichts.
func net_reconnecting() -> void:
	if hud != null:
		hud.net_wait = true


func net_stalled(active: bool) -> void:
	if hud != null:
		hud.net_wait = active
