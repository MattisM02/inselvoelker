extends Node
## Aufbau NEU („Dorf“, Vorschau): der Spielbildschirm. Bodenkamera über der Lichtung, Eingaben, Uhr.
## Bedienung nach dem Grundsatz „zeigen statt einzeln führen“: Auf ein Ziel zeigen und schicken – das Dorf schickt
## den nächsten freien Insulaner. Maus zeigt mit dem Zeiger, Controller und Tastatur mit dem Fadenkreuz in der
## Bildmitte. Regelkern: d_game.gd, Welt: d_world.gd, Oberfläche: d_hud.gd. Konzept: docs/aufbau_neu.md.

signal finished
signal quit_to_menu
signal rematch_requested
signal settings_changed(values: Dictionary)

const DGame = preload("res://scripts/dorf/d_game.gd")
const DWorld = preload("res://scripts/dorf/d_world.gd")
const DHud = preload("res://scripts/dorf/d_hud.gd")
const DRules = preload("res://scripts/dorf/d_rules.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const DSave = preload("res://scripts/dorf/d_save.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")
const Settings = preload("res://scripts/core/settings.gd")
const Tempo = preload("res://scripts/core/tempo.gd")
const Res = preload("res://scripts/core/res.gd")

const STEP := 1.0 / DGame.TICKS_PER_SECOND
## Gerät eines Platzes, den niemand an diesem Rechner spielt (wie test_setup.gd).
const BOT_DEVICE := -10
## Kamera: Rechenmodell in d_kamera.gd (world.kam), Eingaben in d_steuerung.gd.
const DSteuerung = preload("res://scripts/dorf/d_steuerung.gd")
## Ton-Bus des Dorfs: Der Kern meldet, was geschieht; der Bus entscheidet, wie es klingt (scripts/dorf/ton/LIESMICH.md).
const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")

var settings := {}
var settings_path := ""
var save_slot := 0
var fly_in := false
var net_host = null
var seats: Array = []
var options := {}
var game: DGame
var world: DWorld
var hud: DHud
var steuerung: DSteuerung
var ton: DorfTon
var me := 0
## Computer-Dörfer: Platz -> DBot (d_bot.gd).
var bots := {}
var mode := "play"
var pause_menu: PauseMenu
var _pause_layer: CanvasLayer
var _canvas: CanvasLayer
var _acc := 0.0
var _device := InputRouter.KEYBOARD
## Zeigt die Maus (true) oder das Fadenkreuz in der Bildmitte?
var _mouse := false
var _ghost_rot := 0
## Finger: zuletzt angetippter Ort am Boden (dort zeigen Ring und Grundriss, bis der nächste Tipp kommt; Knöpfe
## der Oberfläche ändern ihn nicht). null = noch nichts angetippt.
var _finger_at = null
var _finger_key := ""
## Finger mit Bauteil in der Hand: 0 = Kontakt noch nicht entschieden, 1 = schiebt das Bauteil, -1 = fährt die Kamera.
var _grab := 0
var _grab_off := Vector2.ZERO
var _ghost_at := Vector2.ZERO
var _ghost_valid := false
## Abriss: das Teil unter dem Zeiger ({} = nichts).
var _raze := {}
## Hält der Spieler „Setzen“ gedrückt? Dann legen sich Wege und Zäune im Ziehen von selbst weiter.
var _painting := false
var _painted := Vector2(1e9, 1e9)
## Spielzeit (Takte) beim letzten Speichern; alle AUTOSAVE_TICKS wird von selbst gespeichert.
const AUTOSAVE_TICKS := 1200
var _saved_tick := 0
## Wurde dieses Dorf aus dem Spielstand fortgesetzt?
var resumed := false
## Zuletzt gewähltes Schmuckteil (dort steht die Wahl, wenn die Tafel wieder aufgeht).
var _last_decor := ""
## Zuletzt aus dem Bau-Panel gewähltes Gebäude (dort steht die Wahl beim nächsten Öffnen mit Tasten).
var _last_house := ""

# --- Geteilter Bildschirm (zwei Menschen an einem Rechner) --------------------------
# Die zweite Bildhälfte ist ein eigener DScreen („pane“), der Partie, Welt und Ton dieses Bildschirms mitbenutzt:
# eigener Blick in der Welt (world.add_view), eigene Leiste, eigene Kamerasteuerung, eigene Geräte.
## Gerät der zweiten Hälfte, solange noch niemand beigetreten ist: Die erste Taste eines anderen Geräts übernimmt.
const WAITING := -20
## Bei der zweiten Hälfte: der Bildschirm, der die Partie führt (sonst null).
var host = null
## Beim führenden Bildschirm: die zweite Hälfte (sonst null).
var pane = null
## Blick in der Welt (0 = der erste).
var blick := 0
## Geräte dieser Hälfte; leer = alle (allein am Rechner).
var devices: Array = []
## Bildhälfte: Fläche im Fenster und Maßstab der Oberfläche darin (leer = ganzes Fenster).
var _half := {}
var _split_layer: CanvasLayer

# --- Online (scripts/net/net_dorf.gd) ------------------------------------------------
# Der Host rechnet die Partie und schreibt mit; der Gast spielt die Mitschrift auf seinem Abbild nach (d_replica.gd).
# Befehle des Gastes gehen als Wunsch an den Host. Die Uhr steht online nie still, auch nicht im Menü.
const NetDorf = preload("res://scripts/net/net_dorf.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
## Liegt der Gast so viele Zeitschritte zurück, holt er ohne Anzeige auf.
const CATCH_UP := 50
## Host: Leitung zu den Gästen (net_host.gd): main.gd setzt sie vor start (oben bei save_slot).
## Gast: Verbindung zum Host (net_client.gd); game ist dann das Abbild.
var net_client = null
var kit = null
## Host: Plätze getrennter Gäste (der Computer vertritt sie bis zur Rückkehr).
var away := {}
var _resync_sent := false


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	# Jeder Platz gründet sein eigenes Dorf; Computer bauen ihres selbst (d_bot.gd). Der erste Mensch spielt hier.
	var human := {}
	for s in seats:
		if not bool(s.get("bot", false)) and not s.has("net"):
			human = s
			_device = int(s.get("device", InputRouter.KEYBOARD))
			break
	# Ein zweiter Mensch am selben Rechner spielt in der anderen Bildhälfte (sein Gerät meldet sich mit einer Taste).
	# Liegt ein Dorf im Spielstand, geht es dort weiter („Neu starten“ in der Pause beginnt ein neues).
	var doc: Dictionary = {} if bool(opts.get("fresh", false)) or net_host != null else DSave.read()
	var view: Dictionary = {}
	game = null if doc.is_empty() else DSave.build(doc)
	resumed = game != null
	if resumed:
		view = doc.get("view", {})
		# Die Plätze gehören zum Spielstand (wer Computer ist und wie stark); das Gerät ist das von heute.
		var saved: Array = doc.get("seats", [])
		if saved.size() == game.players.size():
			seats = []
			for s in saved:
				var seat: Dictionary = (s as Dictionary).duplicate()
				seat["device"] = BOT_DEVICE if bool(seat.get("bot", false)) else _device
				seats.append(seat)
			var humans := 0
			for seat in seats:
				if not bool(seat.bot):
					humans += 1
					if humans == 2:
						seat["device"] = WAITING
	else:
		if seats.is_empty():
			seats = [{"people": "bergvolk", "bot": false}]
		var peoples: Array = []
		for s in seats:
			peoples.append(str(s.get("people", "bergvolk")))
		game = DGame.new()
		var goal := str(options.get("goal", "frei"))
		var fight := str(options.get("fight", "raeuber"))
		game.setup(DGame.load_config(), peoples, seed_value if seed_value >= 0 else int(randi()), str(options.get("wild", "mittel")),
			goal.get_slice(":", 0), int(goal.get_slice(":", 1)) if ":" in goal else 0, fight, fight != "friedlich",
			str(options.get("karte", DGame.MAP_DEFAULT)))
	me = 0
	bots = {}
	for p in mini(seats.size(), game.players.size()):
		if bool(seats[p].get("bot", false)):
			bots[p] = DBot.new(game, p, str(seats[p].get("level", "medium")))
	var me2 := -1
	for p in mini(seats.size(), game.players.size()):
		if not bool(seats[p].get("bot", false)) and not seats[p].has("net"):
			if me2 == -2:
				me2 = p
				break
			me = p
			me2 = -2
	_saved_tick = game.tick
	if net_host != null:
		kit = NetDorf.new(game)
	_begin()
	if me2 >= 0 and not online():
		_open_pane(me2, int(seats[me2].get("device", WAITING)))
	steuerung.home = game.players[me].start
	world.cam_at = game.players[me].start
	world._place_camera(true)
	if resumed and view.has("x"):
		world.cam_at = Vector2(float(view.x), float(view.z))
		world.cam_yaw = float(view.get("yaw", world.cam_yaw))
		world.cam_pitch = float(view.get("pitch", world.cam_pitch))
		world.cam_dist = float(view.get("dist", world.cam_dist))
		world._place_camera(true)
	if resumed and view.get("weather") is Dictionary:
		world.weather_load(view.weather)


## Gast einer Online-Partie: client.game ist das Abbild, das die Mitschrift des Hosts nachspielt.
func start_net(seat_list: Array, opts: Dictionary, client) -> void:
	seats = seat_list
	options = opts
	net_client = client
	game = client.game
	me = clampi(int(client.seat), 0, game.players.size() - 1)
	if me < seats.size():
		_device = int(seats[me].get("device", InputRouter.KEYBOARD))
	bots = {}
	_begin()
	steuerung.home = game.players[me].start
	world.cam_at = game.players[me].start
	world._place_camera(true)
	client.inbox_changed.connect(_drain_inbox)
	client.rejected.connect(_on_rejected)
	_drain_inbox()


## Darf dieses Dorf gespeichert werden?
func saves() -> bool:
	return DSave.enabled() and game != null and not online()


## Schreibt den Spielstand; "" oder eine Fehlermeldung. later: nebenher, ohne das Spiel anzuhalten.
func save_now(later := false) -> String:
	if not saves():
		return "Speichern ist abgeschaltet"
	var plain: Array = []
	for s in seats:
		plain.append({"people": str(s.get("people", "")), "bot": bool(s.get("bot", false)), "name": str(s.get("name", "")),
			"level": str(s.get("level", "medium"))})
	var keep := {"speed": str(options.get("speed", "normal"))}
	var view := {"x": world.cam_at.x, "z": world.cam_at.y, "yaw": world.cam_yaw, "pitch": world.cam_pitch, "dist": world.cam_dist,
		"weather": world.weather_state()}
	_saved_tick = game.tick
	if later:
		DSave.write_later(game, plain, keep, view)
		return ""
	return DSave.write(game, plain, keep, view)


func _begin() -> void:
	Tempo.catch_up = false
	Settings.apply_speed({"bot_speed": settings.get("bot_speed", options.get("speed", "normal"))})
	world = DWorld.new()
	world.reduced = bool(settings.get("reduce_motion", false))
	add_child(world)
	world.build(game)
	_canvas = CanvasLayer.new()
	add_child(_canvas)
	_make_ui(_canvas)
	game.event.connect(_on_game_event)
	ton = DorfTon.new()
	add_child(ton)
	ton.verbinde(game, me)
	world.fog_for = [me]
	hud.names = _names()
	world.figur.connect(ton.melde_figur)
	_listen()
	if online():
		_chat_setup()


# --- Chat (online, scripts/net/net_chat.gd) ---------------------------------------
const NetChat = preload("res://scripts/net/net_chat.gd")
const DChat = preload("res://scripts/dorf/d_chat.gd")
## Chat der Partie (nur online; offline null).
var chat: NetChat
var chat_view: DChat


func _chat_setup() -> void:
	chat = NetChat.new(net_host, net_client, me)
	chat_view = DChat.new(chat)
	chat_view.name_of = func(p: int) -> String: return player_name(p)
	chat_view.people_of = func(p: int) -> String: return str(game.players[p].people) if p >= 0 and p < game.players.size() else ""
	chat_view.active = func() -> bool: return not is_paused()
	chat_view.hud = hud
	_canvas.add_child(chat_view)


## Leiste und Kamerasteuerung dieser Bildhälfte (unter parent: CanvasLayer oder die Bildhälfte).
func _make_ui(parent: Node) -> void:
	hud = DHud.new()
	hud.game = game
	hud.me = me
	hud.device_kind = "keyboard" if _device == InputRouter.KEYBOARD else "pad"
	hud.pad_kind = InputRouter.device_kind(_device)
	hud.reticle = true
	parent.add_child(hud)
	steuerung = DSteuerung.new()
	steuerung.kam = world.view_kam(blick)
	steuerung.view = func() -> Vector2: return hud.size
	steuerung.covered = func(pos: Vector2) -> bool: return _no_ground_click(_local(pos))
	steuerung.ground_at = func(pos: Vector2) -> Variant: return world.ground_at(_local(pos), blick)
	steuerung.devices = devices
	add_child(steuerung)


func _listen() -> void:
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.released.connect(_on_released)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.pointer_click.connect(_on_click)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.camera_home.connect(_on_camera_home)
	InputRouter.touch_gesture.connect(_on_touch_gesture)
	if host == null:
		Audio.attach(null)
		Audio.set_music(music_mood())


# --- Geteilter Bildschirm -------------------------------------------------------------

## Öffnet die zweite Bildhälfte für den Platz p (Gerät device oder WAITING) und teilt das Bild.
func _open_pane(p: int, device: int) -> void:
	if device == _device:
		device = WAITING
	devices = [_device]
	steuerung.devices = devices
	pane = get_script().new()
	pane.host = self
	pane.game = game
	pane.world = world
	pane.ton = ton
	pane.me = p
	if not world.fog_for.has(p):
		world.fog_for.append(p)
	pane.settings = settings
	pane._device = device
	pane.devices = [device]
	pane.blick = world.add_view(game.players[p].start)
	pane.name = &"Pane"
	add_child(pane)
	pane._make_ui(pane)
	pane.steuerung.home = game.players[p].start
	pane.hud.waiting = device == WAITING
	pane._listen()
	_split()


## Zwei Bildhälften nebeneinander: Jede zeigt ihren Blick und ihre Leiste. Die Oberfläche wird so verkleinert, dass
## die feste Leiste ganz hineinpasst (Knöpfe bleiben in der Hälfte, wo sie sind).
func _split() -> void:
	var full: Vector2 = get_viewport().get_visible_rect().size
	var w := floorf(full.x * 0.5) - 2.0
	var n := hud.slots.size()
	var bar := n * DHud.SLOT.x + (n - 1) * DHud.SLOT_GAP + 40.0
	var top := DHud.PAUSE.end.x + 8.0 + DHud.MAP + 14.0
	# Die Tafeln über der Leiste stehen mittig und lassen rechts die Fingerknöpfe frei.
	var panels := maxf(hud.bm_panel().size.x, hud.pal_panel().size.x) + 2.0 * (20.0 + 3.0 * DHud.FINGER_BTN.x + 2.0 * 10.0)
	var need := maxf(maxf(bar, top), panels)
	var scale := minf(1.0, w / need)
	_split_layer = CanvasLayer.new()
	_split_layer.layer = -1
	add_child(_split_layer)
	var back := ColorRect.new()
	back.color = Color("#2a2219")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(back)
	var k := 0
	for half in [self, pane]:
		var rect := Rect2(Vector2(k * (w + 4.0), 0.0), Vector2(w, full.y))
		var vp := SubViewport.new()
		vp.size = Vector2i(roundi(w / scale), roundi(full.y / scale))
		vp.world_3d = get_viewport().find_world_3d()
		vp.msaa_3d = Viewport.MSAA_2X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_split_layer.add_child(vp)
		world.view_camera(half.blick).reparent(vp, false)
		world.view_camera(half.blick).current = true
		half.hud.reparent(vp, false)
		half.hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tex := TextureRect.new()
		tex.texture = vp.get_texture()
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_split_layer.add_child(tex)
		# Das Bild der Hälfte ist größer gerechnet und wird auf die Hälfte verkleinert.
		tex.position = rect.position
		tex.size = Vector2(vp.size)
		tex.scale = Vector2(scale, scale)
		half._half = {"rect": rect, "scale": scale, "vp": vp}
		half.steuerung.edge_scroll = false
		k += 1
	world._place_camera(true)


## Fensterpunkt → Punkt in dieser Bildhälfte (ohne Teilung unverändert).
## Finger (Mattis 26.12.2026): Häkchen und ✕ schweben direkt am Bauteil. Die HUD-Fläche, die sein Grundriss am Boden
## einnimmt, geht an die Leiste; dort richtet sie die Knöpfe aus.
func _anchor_ghost(at: Vector2) -> void:
	var r := 1.0
	var spec = game.cfg.buildings.get(hud.ghost)
	if spec is Dictionary:
		r = float((spec as Dictionary).get("radius", 1.0))
		if game.is_wall(hud.ghost):
			r = _wall_span() * 0.5
	var box := Rect2(_local(world.screen_of(at, 0.0, blick)), Vector2.ZERO)
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		box = box.expand(_local(world.screen_of(at + d, 0.0, blick)))
	# Die Höhe zählt mit (Dach), damit die Knöpfe über dem Haus nicht das Dach verdecken, wenn unten kein Platz ist.
	box = box.expand(_local(world.screen_of(at, r * 2.2, blick)))
	hud.ghost_box = box


func _local(pos: Vector2) -> Vector2:
	if _half.is_empty():
		return pos
	return (pos - (_half.rect as Rect2).position) / float(_half.scale)


## Liegt der Fensterpunkt in dieser Bildhälfte?
func _inside(pos: Vector2) -> bool:
	return _half.is_empty() or (_half.rect as Rect2).has_point(pos)


## Gehört das Gerät dieser Bildhälfte? (Allein am Rechner: jedes.)
func _mine(device: int) -> bool:
	return devices.is_empty() or devices.has(device)


## Wartet die zweite Hälfte noch auf ihr Gerät? Dann übernimmt es die erste Taste eines anderen Geräts.
func _join(device: int, cmd: StringName) -> bool:
	if pane == null or not pane.devices.has(WAITING) or devices.has(device) or cmd in [&"back", &"start"]:
		return false
	pane._device = device
	pane.devices.clear()
	pane.devices.append(device)
	pane.hud.device_kind = "keyboard" if device == InputRouter.KEYBOARD else "pad"
	pane.hud.pad_kind = InputRouter.device_kind(device)
	pane.hud.waiting = false
	Audio.play("ui_confirm")
	return true


func _exit_tree() -> void:
	if host == null:
		DSave.finish()
		Audio.sea_level = 1.0
	if game != null and game.event.is_connected(_on_game_event):
		game.event.disconnect(_on_game_event)
	if chat != null:
		chat.close()
	if net_client != null:
		if net_client.inbox_changed.is_connected(_drain_inbox):
			net_client.inbox_changed.disconnect(_drain_inbox)
		if net_client.rejected.is_connected(_on_rejected):
			net_client.rejected.disconnect(_on_rejected)
	for pair in [[InputRouter.pressed, _on_pressed], [InputRouter.released, _on_released], [InputRouter.pointer_moved, _on_pointer], [InputRouter.pointer_click, _on_click], [InputRouter.wheel, _on_wheel],
			[InputRouter.pointer_drag, _on_drag], [InputRouter.camera_home, _on_camera_home], [InputRouter.touch_gesture, _on_touch_gesture]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


## Musik nach dem Stand des Dorfs: ruhig am Anfang (Morgennebel), belebt ab MARKET_BUILDINGS fertigen Gebäuden
## (Markttag), mit Wächtern die Wehr (Wettstreit der Völker). Die Stücke wechseln ohne harten Schnitt (audio.gd).
const MARKET_BUILDINGS := 5


func music_mood() -> String:
	# Wehrmusik erst mit eigenen Wächtern (der Anführer allein zählt nicht).
	if game.guards(me).any(func(i): return not bool(i.get("hero", false))):
		return "dorf_wehr"
	var done := 0
	for b in game.buildings:
		if int(b.p) == me and bool(b.done):
			done += 1
	return "dorf_markt" if done >= MARKET_BUILDINGS else "dorf"


## Für main.gd.
func victory_open() -> bool:
	return false


func ending() -> bool:
	return false


func is_paused() -> bool:
	return host.is_paused() if host != null else pause_menu != null


func online() -> bool:
	return net_host != null or net_client != null


# --- Zeit -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or world == null or hud == null:
		return
	hud.mouse = _mouse
	_watch_raids(delta)
	if host != null:
		# Zweite Bildhälfte: Uhr, Welt und Ton führt der erste Bildschirm.
		if not is_paused():
			_camera_input(delta)
		else:
			steuerung.rest()
		if _aim_due(delta):
			_aim()
		return
	DSave.advance()
	var running := online() or not is_paused()
	if net_client != null:
		_guest_time(delta)
	elif running:
		_acc += delta * Tempo.rate()
		var steps := 0
		while _acc >= STEP and steps < 20:
			_acc -= STEP
			steps += 1
			world.remember()
			game.step()
			for p in bots:
				bots[p].tick()
		_acc = minf(_acc, STEP)
		if game.tick - _saved_tick >= AUTOSAVE_TICKS and saves():
			save_now(true)
	if not is_paused():
		_camera_input(delta)
	else:
		steuerung.rest()
	if _aim_due(delta):
		_aim()
	_box_tick()
	if pane != null:
		pane._box_tick()
	ton.ohr = world.cam_at
	_sea_tick(delta)
	# Atmosphäre: Wind beim Rauszoomen, Vögel am Tag, Grillen abends, Regen und Sturm; Boden-Geräusche weiter weg dumpfer.
	var w: Dictionary = world.wetter.stand()
	ton.umgebung(world.cam_dist, world.hour, str(w.get("art", "klar")), float(w.get("staerke", 1.0)), game.biome_at(world.cam_at.x, world.cam_at.y))
	world.update(_acc / STEP, delta, running)


## Meeresrauschen nur nah am Wasser: Meer voll, große Seen halb, Teiche gar nicht; ab SEA_HEAR m vom Blickpunkt still.
## Alle SEA_EVERY s geprüft, der Pegel gleitet in Audio weich.
const SEA_HEAR := 45.0
const SEA_EVERY := 0.5
var _sea_t := 0.0


func _sea_tick(delta: float) -> void:
	_sea_t -= delta
	if _sea_t > 0.0:
		return
	_sea_t = SEA_EVERY
	Audio.sea_level = sea_near(world.cam_at)


## Wie nah Wasser mit Rauschen ist (0 … 1) um den Blickpunkt at.
func sea_near(at: Vector2) -> float:
	var lakes: Array = game.patches.filter(func(pt): return str(pt.kind) == "teich" and float(pt.r) >= DGame.LAKE_R)
	if game._coast <= 0.0 and lakes.is_empty():
		return 0.0
	var best := 0.0
	for ring in 5:
		var near := 1.0 - float(ring) / 5.0
		if near <= best:
			break
		for k in (1 if ring == 0 else 12):
			var pt := at + Vector2.from_angle(TAU * k / 12.0 + ring * 0.3) * SEA_HEAR * ring / 4.0
			if game._coast > 0.0 and game.at_sea(pt.x, pt.y):
				best = maxf(best, near)
			for lk in lakes:
				if pt.distance_to(Vector2(float(lk.x), float(lk.z))) < float(lk.r) * 0.8:
					best = maxf(best, near * 0.5)
	return best


## Befehl des Menschen an dieser Hälfte: allein und am Host sofort, beim Gast als Wunsch an den Host (das Ergebnis
## kommt mit dessen Mitschrift zurück). true = ausgeführt bzw. unterwegs.
func _cmd(name: String, args: Array) -> bool:
	var c = host.net_client if host != null else net_client
	if c != null:
		return game.why_not(me, name, args) == "" and c.request(name, args) >= 0
	return game.cmd(me, name, args)


## Kamerafahrt je Bild (d_steuerung.gd). Die Leiste hält die Richtungstasten fest.
func _camera_input(delta: float) -> void:
	steuerung.tick(delta, hud.bar_sel < 0 and not (hud.pal_open and hud.pal_sel >= 0) and not (hud.tr_open and hud.tr_sel >= 0) and not (hud.bm_open and hud.bm_sel >= 0) and hud.prof_sel < 0)


## Gilt ein Klick an dieser Stelle nicht dem freien Boden? (Oberfläche, Bauteil am Zeiger, Ziel, Pause.)
func _no_ground_click(pos: Vector2) -> bool:
	if is_paused() or hud.ghost != "" or hud.covers(pos):
		return true
	var at = world.ground_at(pos, blick)
	return at == null or not world.target_at(at, 1.6).is_empty()


func _cursor() -> Vector2:
	return _local(InputRouter.mouse_pos) if _mouse else hud.size * 0.5


## Ruhen Zeiger und Kamera, schaut _aim() nur so oft (s) nach, ob sich darunter etwas geändert hat.
const AIM_EVERY := 0.1
var _aim_t := 0.0
var _aim_seen: Array = []


## Muss _aim() in diesem Bild laufen? Sofort, wenn sich Zeiger, Kamera, Auswahl oder der Bestand an Gebäuden und Leuten
## ändert, und immer mit einem Bauteil am Zeiger; sonst alle AIM_EVERY Sekunden.
func _aim_due(delta: float) -> bool:
	_aim_t -= delta
	var cam := world.view_camera(blick)
	var seen := [_mouse, _cursor(), is_paused(), hud.ghost, hud.sel, hud.pick, hud.units.size(), InputRouter.touch_mode,
		InputRouter.finger_down(), _finger_at, cam.global_transform if cam != null else null, game.buildings.size(),
		game.islanders.size()]
	if _aim_t > 0.0 and hud.ghost == "" and seen == _aim_seen and not _pick_gone():
		return false
	_aim_t = AIM_EVERY
	_aim_seen = seen
	return true


## Gibt es das, wozu die Karte offen ist, nicht mehr (abgerissen, leer abgebaut, Tier fort)?
func _pick_gone() -> bool:
	return not hud.pick.is_empty() and (hud.picked().is_empty()
			or (str(hud.pick.k) == "t" and not world.leben.gibt(int(hud.pick.id))))


## Bestimmt, worauf der Zeiger zeigt: beim Bauen der Bauplatz, sonst das Ziel (Quelle, Baustelle, Acker).
func _aim() -> void:
	hud.reticle = not _mouse
	hud.paused = is_paused()
	if steuerung != null and steuerung.kam != null:
		hud.map_view = steuerung.kam.at
	hud.finger = InputRouter.touch_mode and _mine(InputRouter.KEYBOARD)
	var px := _cursor()
	var at = null if (_mouse and hud.covers(px)) or is_paused() else world.ground_at(px, blick)
	if hud.finger and _mouse and not is_paused():
		at = _finger_at
	if not InputRouter.finger_down():
		_grab = 0
	if hud.finger and hud.ghost != "" and not is_paused():
		# Finger: Das Bauteil liegt, wo es zuletzt hingelegt wurde (nie am Zeiger), bis Häkchen oder X.
		if _finger_at == null:
			_finger_at = world.ground_at(hud.size * 0.5, blick)
		at = _finger_at
	if hud.ghost != "":
		hud.hover = {}
		world.mark("", -1, blick)
		if at == null:
			_ghost_valid = false
			world.ghost("", Vector2.ZERO, 0, true, 0, blick)
			return
		_ghost_at = at
		if hud.ghost == "abriss":
			_raze = world.raze_at(at, me)
			_ghost_valid = not _raze.is_empty()
			if _ghost_valid:
				_ghost_at = Vector2(float(_raze.x), float(_raze.z))
		elif hud.ghost_decor():
			if bool(game.decor_spec(hud.ghost).get("path", false)):
				var cell: Vector2i = game.path_cell(at.x, at.y)
				_ghost_at = game.path_mid(cell)
				_ghost_valid = game.why_not_path(me, hud.ghost, cell.x, cell.y) == ""
			elif bool(game.decor_spec(hud.ghost).get("wallpiece", false)):
				# Boden an der Mauer rastet bündig an die nächste Mauer, auf die Seite des Zeigers.
				var snap: Dictionary = game.wallpiece_snap(hud.ghost, at.x, at.y, _ghost_rot, me)
				_ghost_at = Vector2(float(snap.x), float(snap.z))
				_ghost_rot = int(snap.rot)
				_ghost_valid = game.why_not_decor(me, hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot) == ""
			else:
				_ghost_at = game.snap_decor(hud.ghost, at.x, at.y, _ghost_rot)
				_ghost_valid = game.why_not_decor(me, hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot) == ""
			# Gedrückt halten und ziehen: Wege und Abschnitte legen sich fort.
			if _painting and _ghost_valid and _ghost_at.distance_to(_painted) > 0.5 and _paintable(hud.ghost):
				_place()
		elif hud.ghost == "banner":
			# Das Banner darf in den Nebel: Wächter erkunden.
			_ghost_valid = game.why_not(me, "rally", [_ghost_at.x, _ghost_at.y]) == ""
		else:
			if game.is_wall(hud.ghost):
				# Mauern und Tore rasten bündig an Mauerenden und Türme an.
				_ghost_at = game.snap_wall(hud.ghost, at.x, at.y, _ghost_rot, me)
			_ghost_valid = game.why_not_place(me, hud.ghost, _ghost_at.x, _ghost_at.y, true, _ghost_rot) == "" and game.explored(me, _ghost_at.x, _ghost_at.y)
			# Mauer ziehen: vom Anfang bis zum Zeiger eine ganze Linie, mit Vorschau und Gesamtkosten.
			if _line_from.x < 1e8 and _line_type(hud.ghost):
				_line_segs = _wall_line(at)
				var oks: Array = []
				for sg in _line_segs:
					oks.append(game.why_not_place(me, hud.ghost, float(sg.x), float(sg.z), true, int(sg.rot)) == "" and game.explored(me, float(sg.x), float(sg.z)))
				hud.line_n = _line_segs.size()
				var cost := game.cost_of(hud.ghost)
				for r in cost.size():
					cost[r] = int(cost[r]) * _line_segs.size()
				hud.line_cost = cost
				hud.ghost_ok = oks.has(true)
				world.ghost("", Vector2.ZERO, 0, true, 0, blick)
				world.ghost_line(hud.ghost, _line_segs, oks, me)
				var last: Dictionary = _line_segs[-1]
				_anchor_ghost(Vector2(float(last.x), float(last.z)))
				return
		hud.ghost_ok = _ghost_valid
		hud.ghost_bonus = game.field_bonus_pct(hud.ghost, _ghost_at) if not hud.ghost_decor() and hud.ghost != "banner" else 0
		world.ghost(hud.ghost, _ghost_at, _ghost_rot, _ghost_valid, me, blick, hud.ghost_house())
		_anchor_ghost(_ghost_at)
		return
	world.ghost("", Vector2.ZERO, 0, true, 0, blick)
	if hud.sel >= 0 and hud.selected().is_empty():
		_deselect()
	if _pick_gone():
		# Abgerissen, geräumt, leer abgebaut, Tier fort: Die Karte schließt.
		hud.pick = {}
	if not hud.units.is_empty():
		hud.units = hud.units.filter(func(u): return not game.islander(int(u)).is_empty())
	world.show_units(hud.units, blick)
	var target: Dictionary = {} if at == null or not game.explored(me, at.x, at.y) else world.target_at(at, (_touch_reach(at) if InputRouter.touch_mode else 1.6) if _mouse else 2.2)
	if _mouse and at != null:
		target = _tall_pick(px, at, target)
	if not target.is_empty() and str(target.tk) == "b":
		var b := game.building(int(target.t))
		# Eigene Gebäude sind Ziele (Schicken oder Auswählen), auch das Rathaus (Mattis 26.12.2026: per Linksklick
		# anwählbar wie jedes Gebäude; früher war der fertige Dorfplatz ausgenommen).
		if int(b.p) != me:
			target = {}
	# Mauerecke unter dem Zeiger: Sie geht den Abschnitten daneben vor.
	var corner: Dictionary = {} if at == null else _corner_under(px, at)
	if not corner.is_empty():
		target = {}
	if target != hud.hover and not target.is_empty() and str(target.tk) == "b":
		# Neues eigenes Gebäude unter dem Zeiger.
		ton.melde("gebaeude_gewaehlt", {"p": me, "art": str(game.building(int(target.t)).type)})
	hud.hover = target
	var pk: Dictionary = hud.picked()
	if corner.is_empty() and target.is_empty() and str(pk.get("k", "")) == "e":
		corner = pk
	if not corner.is_empty():
		world.mark_spot(Vector2(float(corner.x), float(corner.z)), CORNER_RING, blick)
	elif target.is_empty() and not hud.selected().is_empty():
		# Das gewählte Gebäude bleibt markiert, solange der Zeiger nichts anderes zeigt.
		world.mark("b", hud.sel, blick)
	elif target.is_empty() and str(pk.get("k", "")) in ["n", "f"]:
		# Gewählte Quelle oder Nachbarhaus: ebenso markiert.
		world.mark("n" if str(pk.k) == "n" else "b", int(pk.id), blick)
	elif target.is_empty():
		world.mark("", -1, blick)
	else:
		world.mark(str(target.tk), int(target.t), blick)
		hud.hover_px = world.screen_of(game.target_pos(str(target.tk), int(target.t)), 3.2 if str(target.tk) == "b" else 4.5, blick)


# --- Eingaben ---------------------------------------------------------------------

func _on_pointer(pos: Vector2) -> void:
	if hud == null or game == null:
		return
	_ground_click = &""
	if pause_menu != null:
		var pc: StringName = pause_menu.hover(pos)
		if pc != &"":
			InputRouter.claim_pointer(pc)
		return
	# Die Maus gehört der Hälfte mit der Tastatur, und nur in ihrem Bild.
	if is_paused() or not _mine(InputRouter.KEYBOARD) or not _inside(pos):
		return
	pos = _local(pos)
	_mouse = true
	# Die Siegertafel nimmt jeden Klick: Knopf oder nichts.
	if hud.won >= 0:
		hud.won_hover = hud.won_hit(pos)
		InputRouter.claim_pointer(&"d_won" if hud.won_hover >= 0 else &"d_none")
		return
	hud.pause_hover = DHud.PAUSE.has_point(pos)
	if hud.pause_hover:
		InputRouter.claim_pointer(&"start")
		return
	hud.bm_tab_hover = -1
	hud.pal_tab_hover = -1
	var fb := hud.finger_hit(pos)
	if fb >= 0:
		# Häkchen bei ungültigem Platz: gesperrt.
		var fc: StringName = DHud.FINGER_CMDS[fb]
		InputRouter.claim_pointer(&"d_none" if fc == &"accept" and not hud.ghost_ok else fc)
		return
	hud.tr_hover = hud.tr_hit(pos)
	if hud.tr_hover >= 0:
		hud.tr_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_tr")
		return
	hud.prof_hover = hud.prof_hit(pos)
	if hud.prof_hover >= 0:
		hud.prof_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_prof" if hud.prof_act(hud.prof_hover) != "" else &"d_none")
		return
	hud.bm_hover = hud.bm_hit(pos)
	if hud.bm_hover >= 0:
		hud.bm_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_bm")
		return
	hud.bm_tab_hover = hud.bm_tab_hit(pos)
	if hud.bm_tab_hover >= 0:
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_bmtab")
		return
	hud.pal_hover = hud.pal_hit(pos)
	if hud.pal_hover >= 0:
		hud.pal_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_pal")
		return
	hud.pal_tab_hover = hud.pal_tab_hit(pos)
	if hud.pal_tab_hover >= 0:
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_paltab")
		return
	if hud.map_rect().has_point(pos) and not hud.paused:
		hud.bar_hover = -1
		_map_at = pos
		InputRouter.claim_pointer(&"d_map")
		return
	hud.alarm_hover = hud.alarm_on() and hud.ALARM.has_point(pos)
	if hud.alarm_hover:
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_alarm")
		return
	hud.idle_hover = hud.idle_rect().has_point(pos)
	if hud.idle_hover:
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_idle")
		return
	hud.bar_hover = hud.hit(pos)
	if hud.bar_hover >= 0:
		hud.bar_sel = -1
		InputRouter.claim_pointer(&"d_slot", &"d_drop" if hud.ghost != "" else &"")
		return
	if hud.covers(pos):
		InputRouter.claim_pointer(&"d_none", &"d_drop" if hud.ghost != "" else &"")
		return
	var at = world.ground_at(pos, blick)
	if InputRouter.touch_pointer:
		# Finger: Das erste Tippen zeigt (Grundriss bzw. Ring am Ziel), erst ein zweites Tippen auf dieselbe Stelle
		# baut oder schickt. Aufsetzen und Ziehen (Kamera) lösen nie etwas aus.
		if at == null:
			return
		var key := ""
		if hud.ghost != "":
			# Bauteil in der Hand: Tippen legt es nur dorthin, gebaut wird erst mit dem Häkchen (wie Clash of Clans).
			if not InputRouter.touch_probe:
				_finger_at = at
			return
		else:
			# Einheiten: Tippen auf eine Figur nimmt sie dazu (oder wieder heraus); mit Auswahl befiehlt das Tippen.
			# Ausgelöst wird beim Loslassen (genau einmal), nicht beim Abtasten der Fingerkuppe.
			var u := _unit_under(at, UNIT_REACH_TOUCH)
			if u >= 0:
				_ptr_unit = u
				InputRouter.claim_pointer(&"d_unit")
				return
			if not hud.units.is_empty():
				# Mit Auswahl: Tippen auf ein Ziel befiehlt, Tippen auf leeren Boden wählt ab (nie ein Lauf-Befehl).
				if _order_target(at, _touch_reach(at)):
					_go_at = at
					InputRouter.claim_pointer(&"d_go")
				else:
					InputRouter.claim_pointer(&"d_unsel")
				return
			var corner := _corner_under(pos, at)
			var hit: Dictionary = _tall_pick(pos, at, world.target_at(at, _touch_reach(at))) if corner.is_empty() else {}
			if not hit.is_empty():
				key = "dorf_ziel:%s:%d" % [str(hit.tk), int(hit.t)]  # i18n: aus
			if not InputRouter.touch_probe:
				# Tippen auf ein eigenes Gebäude wählt es gleich (Profil). Tippen ins Leere schließt eine offene Karte
				# (Mattis 26.12.2026, zweite Runde: ins Leere tippen soll die Karte zumachen); ein Ziel daneben (Baum,
				# Schaf) zeigt nur sein Schild, die Karte bleibt.
				var own := _own_building(hit)
				var pk: Dictionary = corner if not corner.is_empty() else (world.pick_at(at, me) if hit.is_empty() else {})
				if own >= 0:
					_select(own)
				elif not hit.is_empty():
					# Quelle oder Haus eines Nachbarn: Die Karte zeigt es (das zweite Tippen schickt wie bisher).
					_pick_target(hit)
				elif not pk.is_empty():
					_pick(pk)
				elif _open_panel():
					_close_panels()
					Audio.play("ui_back")
		var show := not InputRouter.touch_probe
		if key != "":
			# Was schon gezeigt ist (auch nach einem Fingerknopf wie Drehen), bestätigt das nächste Tippen.
			if key == _finger_key:
				InputRouter.touch_mark = key
			show = InputRouter.claim_board(key)
		if show:
			_finger_at = at
			_finger_key = key
		return
	if hud.ghost != "":
		# Rechtsklick mit einem Bauteil am Zeiger: Bauen abbrechen, ohne das Bau-Panel wieder zu öffnen.
		InputRouter.claim_pointer(&"accept", &"d_drop")
		return
	if at != null and _unit_under(at, 1.1) >= 0:
		_ptr_unit = _unit_under(at, 1.1)
		InputRouter.claim_pointer(&"d_unit")
		return
	if at != null and not hud.units.is_empty():
		# Mit Auswahl: Klick auf ein Ziel befiehlt, Klick auf leeren Boden wählt ab (nie ein Lauf-Befehl).
		if _order_target(at, 1.6):
			_go_at = at
			InputRouter.claim_pointer(&"d_go", &"back")
		else:
			# Leerer Boden: erst beim Loslassen ohne Ziehen abwählen, Ziehen zieht den Auswahlrahmen auf.
			_ground_click = &"d_unsel"
		return
	_pick_corner = {} if at == null else _corner_under(pos, at)
	if not _pick_corner.is_empty():
		# Mauerecke: Klick (ohne Ziehen) zeigt ihre Karte.
		_ground_click = &"d_pick"
	elif at != null and not _tall_pick(pos, at, world.target_at(at, 1.6)).is_empty():
		InputRouter.claim_pointer(&"accept", &"x")
	elif at != null and not world.pick_at(at, me).is_empty():
		# Schmuck, Weg oder Beiwerk: Klick (ohne Ziehen) zeigt seine Karte.
		_pick_at = at
		_ground_click = &"d_pick"
	elif at != null and _open_panel():
		# Klick ins Leere schließt eine offene Karte oder Tafel (Gebäude, Bauen, Schmuck, Handel), beim Loslassen
		# ohne Ziehen (Ziehen schiebt die Kamera; Mattis 26.12.2026: auch Linksklick, nicht nur Tippen).
		_ground_click = &"d_unsel"


## Finger: Bauplätze zählen als dieselbe Stelle, wenn sie in derselben Zelle dieser Größe liegen (Meter).
const TOUCH_CELL := 1.5
## Finger: so weit (Meter) um den Finger sucht das Tippen ein Ziel (Maus: 1,6).
const TOUCH_REACH := 2.6
## Finger: mindestens so weit (Bildpunkte) um den Finger, damit jedes Ziel – auch ein Schaf von weit oben – eine
## Trefferfläche von 44 pt hat (Mattis 25.12.2026: Schafe auf dem iPad antippbar).
const TOUCH_PX := 22.0


## Reichweite fürs Tippen an dieser Stelle: TOUCH_REACH, weiter herausgezoomt so viel, wie TOUCH_PX am Boden sind.
func _touch_reach(at: Vector2) -> float:
	var sp: Vector2 = world.screen_of(at, 0.0, blick)
	var side = world.ground_at(sp + Vector2(TOUCH_PX, 0.0), blick)
	if side == null:
		return TOUCH_REACH
	return maxf(TOUCH_REACH, at.distance_to(side))


func _on_wheel(step: int, pos: Vector2) -> void:
	if world != null and not is_paused() and _inside(pos):
		if wheel_turns():
			# Mit einem Bauteil am Zeiger dreht das Mausrad das Teil (Kern 6, Mattis); gezoomt wird dann mit den Tasten.
			_ghost_rot = posmod(_ghost_rot + (1 if step > 0 else -1), 8)
			Audio.play("ui_move")
			return
		steuerung.on_wheel(step, _local(pos))


## Dreht das Mausrad gerade das Bauteil (statt zu zoomen)? Nur mit einem drehbaren Teil am Zeiger.
func wheel_turns() -> bool:
	return hud.ghost != "" and not (hud.ghost in ["abriss", "banner"])


## Maus: Linksziehen zieht den Auswahlrahmen auf, Mittelziehen greift den Boden, Rechtsziehen dreht und neigt.
## Finger: Wischen greift den Boden.
func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if world != null and not is_paused() and _inside(pos):
		var sc := 1.0 if _half.is_empty() else float(_half.scale)
		if button == MOUSE_BUTTON_LEFT and InputRouter.touch_mode and hud.finger and hud.ghost != "":
			# Finger mit Bauteil (wie bei Tower-Defense-Spielen): Ziehen irgendwo schiebt das Bauteil um denselben Weg
			# mit, der Abstand zum Finger bleibt – so verdeckt der Finger nie den Platz. Die Kamera fährt dann mit
			# zwei Fingern; Loslassen baut nie, das tut nur das Häkchen.
			var here := _local(pos)
			if _grab == 0:
				var start := here - rel / sc
				var from = _finger_at
				var sp = world.screen_of(from, 0.0, blick) if from != null else null
				_grab = 1 if sp != null else -1
				if _grab == 1:
					_grab_off = (sp as Vector2) - start
			if _grab == 1:
				var to = world.ground_at(here + _grab_off, blick)
				if to != null:
					_finger_at = to
				return
		if button == MOUSE_BUTTON_LEFT and hud.ghost == "" and (hud.lasso or not InputRouter.touch_mode):
			# Auswahlrahmen (Mattis 25.12.2026, „wie Windows“): Linksziehen mit der Maus zieht ihn auf, die Kamera fährt
			# mit Mittelziehen, Tasten und Bildrand. Am Finger nur nach dem Knopf „Rahmen“, sonst fährt Wischen die Kamera.
			var here2 := _local(pos)
			if hud.box.size == Vector2.ZERO and hud.box.position == Vector2.ZERO:
				if hud.covers(here2 - rel / sc):
					return
				hud.box = Rect2(here2 - rel / sc, Vector2.ZERO)
			hud.box.size = here2 - hud.box.position
			if hud.box.size == Vector2.ZERO:
				hud.box.size = Vector2(0.01, 0.01)
			return
		steuerung.on_drag(button, rel / sc, _local(pos))


func _on_touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	if world != null and not is_paused() and _inside(to_center):
		steuerung.on_gesture(_local(from_center), _local(to_center), scale, angle)


## Zurück zum Dorf (Pos1, Doppelklick Mitte, LB halten). Mit einem Bauteil am Zeiger drehen LB/RB das Bauteil: Dann
## fährt das Halten nicht heim. Doppeltippen mit dem Finger fährt nicht mehr heim (Mattis 26.12.2026: beim Antippen
## von Dingen sprang die Kamera ungewollt weg); der Router meldet es weiter, der Aufbau überhört es.
func _on_camera_home(device: int) -> void:
	if world == null or is_paused() or not _mine(device):
		return
	if InputRouter.touch_mode and not Input.is_key_pressed(KEY_HOME):
		return
	if hud.ghost != "" and steuerung._is_held(device, &"lb"):
		return
	steuerung.go_home()


## Maus: Linksklick auf leeren Boden ohne Ziehen (der Router meldet ihn beim Loslassen).
var _ground_click := &""
## Bodenpunkt des letzten Klicks auf Schmuck, Weg oder Beiwerk (d_pick).
var _pick_at := Vector2.ZERO
var _pick_corner := {}


func _on_click(pos: Vector2) -> void:
	if hud == null or game == null or InputRouter.touch_mode or is_paused():
		return
	_on_pointer(pos)
	if _ground_click != &"":
		_on_pressed(InputRouter.KEYBOARD, _ground_click)


## Zuletzt auf der Minikarte gezeigte Stelle (Bildpunkt).
var _map_at := Vector2.ZERO
## Letzte Fahrt von der Minikarte (Zeit, Ziel): dasselbe Ziel kurz danach noch einmal wird nicht neu gestartet.
const MAP_REPEAT_MS := 250
var _map_ms := -100000
var _map_to := Vector2(INF, INF)


func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null or hud == null:
		return
	if pause_menu != null:
		pause_menu.handle(cmd)
		return
	if is_paused() or _join(device, cmd):
		return
	# Zeiger-Befehle (d_slot, d_pal, d_tr, d_none) kommen von der Maus, also von der Tastatur.
	if not _mine(device):
		return
	if cmd == &"start":
		open_pause(device)
		return
	if hud.won >= 0:
		_won_pressed(cmd)
		return
	# Der Zeiger bleibt bei der Maus, solange sie klickt oder nur die Kamera geschwenkt wird; jede andere Taste und
	# jeder Controller zeigt mit dem Fadenkreuz in der Bildmitte.
	var by_mouse := device == InputRouter.KEYBOARD and (InputRouter.mouse_active or cmd in InputRouter.DIRECTIONS or cmd in [&"lb", &"rb", &"lt", &"rt"])
	if not (cmd in [&"d_slot", &"d_none", &"d_pal", &"d_tr", &"d_bm", &"d_bmtab", &"d_paltab", &"d_prof", &"d_unsel", &"d_pick", &"d_unit", &"d_go", &"d_drop", &"d_map", &"d_idle", &"d_alarm"]) and not by_mouse:
		_mouse = false
		hud.bm_hover = -1
		hud.bm_tab_hover = -1
		hud.pal_tab_hover = -1
		hud.prof_hover = -1
		hud.bar_hover = -1
		hud.pal_hover = -1
		hud.tr_hover = -1
	hud.device_kind = "keyboard" if device == InputRouter.KEYBOARD else "pad"
	hud.pad_kind = InputRouter.device_kind(device)
	match cmd:
		&"d_slot":
			_choose(hud.bar_hover)
		&"d_none":
			pass
		&"d_pal":
			_choose_pal(hud.pal_hover)
		&"d_tr":
			_choose_tr(hud.tr_hover)
		&"d_bm":
			if InputRouter.touch_mode:
				# Finger: erst beim Heben wählen; langes Drücken zeigt nur den Tooltip.
				hud.bm_press = hud.bm_hover
			else:
				_choose_bm(hud.bm_hover)
		&"d_bmtab":
			# Reiter des Bau-Panels: zeigt die Gebäude dieser Art.
			if hud.bm_tab_hover >= 0 and hud.bm_tab_hover != hud.bm_tab:
				hud.bm_show_tab(hud.bm_tab_hover)
				Audio.play("ui_move")
		&"d_paltab":
			# Reiter der Schmucktafel: zeigt die Teile dieser Gruppe.
			if hud.pal_tab_hover >= 0 and hud.pal_tab_hover != hud.pal_tab:
				hud.pal_show_tab(hud.pal_tab_hover)
				Audio.play("ui_move")
		&"d_prof":
			_choose_prof(hud.prof_hover)
		&"d_pick":
			_pick(_pick_corner if not _pick_corner.is_empty() else world.pick_at(_pick_at, me))
		&"d_unsel":
			# Klick oder Tippen ins Leere: Einheiten abwählen, sonst eine offene Gebäudekarte schließen.
			if not hud.units.is_empty():
				_clear_units()
				Audio.play("ui_back")
			elif _open_panel():
				_close_panels()
				Audio.play("ui_back")
		&"d_map":
			# Minikarte: die Kamera fährt an die angetippte Stelle. Ein zweites Signal für dasselbe Tippen (Maus und
			# Finger, Doppeltippen) startet die Fahrt nicht neu.
			if steuerung != null and steuerung.kam != null and is_instance_valid(steuerung.kam) and game != null:
				var to := hud.map_to_world(_map_at)
				if to.length() > game.play_r:
					to = to.normalized() * game.play_r
				var now := Time.get_ticks_msec()
				if now - _map_ms > MAP_REPEAT_MS or to.distance_to(_map_to) > 1.0:
					_map_ms = now
					_map_to = to
					steuerung.kam.ride_to(to)
					Audio.play("ui_move")
		&"d_alarm":
			# Alarm: die Kamera fährt dorthin, wo gekämpft wird.
			if steuerung.kam != null and hud.alarm_on():
				steuerung.kam.ride_to(hud.alarm.at)
				Audio.play("ui_move")
		&"d_idle", &"volk":
			# Freie Insulaner: reihum einen wählen und die Kamera zu ihm fahren (Maus, Finger; Controller: Stick drücken).
			_next_idle()
		&"d_drop":
			# Rechtsklick im Bau-Modus: Bauteil weglegen, zurück zum normalen Spiel (kein Panel).
			if hud.ghost != "":
				_stop_ghost()
				Audio.play("ui_back")
		&"d_unit":
			# Klick auf eine Figur: allein wählen; mit Umschalt dazunehmen oder herausnehmen.
			if InputRouter.touch_mode or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL):
				_toggle_unit(_ptr_unit)
			else:
				_clear_units()
				_toggle_unit(_ptr_unit)
		&"d_go":
			if _go_at != null:
				_command(_go_at)
		&"lasso":
			hud.lasso = not hud.lasso
			Audio.play("ui_move")
		&"y":
			# Bauleiste mit Tasten: Y öffnet, links/rechts wählt.
			if hud.ghost != "":
				_stop_ghost()
			_deselect()
			_clear_units()
			var was_open: bool = hud.bar_sel >= 0 or hud.pal_open or hud.tr_open or hud.bm_open
			hud.pal_open = false
			hud.pal_sel = -1
			_close_menu()
			_close_trade()
			hud.bar_sel = -1 if was_open else 0
			Audio.play("ui_move")
		&"left", &"right", &"up", &"down":
			if hud.tr_open and hud.tr_sel >= 0:
				hud.tr_move(int(cmd == &"right") - int(cmd == &"left"), int(cmd == &"down") - int(cmd == &"up"))
				Audio.play("ui_move")
			elif hud.pal_open and hud.pal_sel >= 0:
				hud.pal_move(int(cmd == &"right") - int(cmd == &"left"), int(cmd == &"down") - int(cmd == &"up"))
				Audio.play("ui_move")
			elif hud.bm_open and hud.bm_sel >= 0:
				hud.bm_move(int(cmd == &"right") - int(cmd == &"left"), int(cmd == &"down") - int(cmd == &"up"))
				Audio.play("ui_move")
			elif hud.prof_sel >= 0:
				# Knöpfe des Profils: links/rechts wählt, runter verlässt sie.
				if cmd == &"down":
					hud.prof_sel = -1
				elif cmd != &"up":
					hud.prof_sel = posmod(hud.prof_sel + (1 if cmd == &"right" else -1), 3)
				Audio.play("ui_move")
			elif cmd == &"up" and hud.ghost == "" and hud.bar_sel < 0 and (not hud.selected().is_empty() or not hud.picked().is_empty()):
				hud.prof_sel = 0
				Audio.play("ui_move")
			elif cmd in [&"up", &"down"]:
				pass
			elif hud.bar_sel >= 0:
				hud.bar_sel = posmod(hud.bar_sel + (1 if cmd == &"right" else -1), hud.slots.size())
				Audio.play("ui_move")
		&"accept":
			if hud.tr_open and hud.tr_sel >= 0:
				_choose_tr(hud.tr_sel)
			elif hud.pal_open and hud.pal_sel >= 0:
				_choose_pal(hud.pal_sel)
			elif hud.bm_open and hud.bm_sel >= 0:
				_choose_bm(hud.bm_sel)
			elif hud.prof_sel >= 0:
				_choose_prof(hud.prof_sel)
			elif hud.bar_sel >= 0:
				_choose(hud.bar_sel)
			elif hud.ghost == "" and _keys_unit() >= 0:
				_toggle_unit(_keys_unit())
			elif hud.ghost == "" and not hud.units.is_empty():
				var to = world.ground_at(_cursor(), blick)
				if to != null:
					_command(to)
			elif hud.ghost != "" and _line_type(hud.ghost):
				# Mauer: mit der Maus drücken, ziehen, loslassen; am Finger und Controller Anfang tippen, dann Ende.
				if _line_from.x > 1e8:
					_line_from = _ghost_at - DGame.DIRS[posmod(_ghost_rot, 8)] * _wall_span() * 0.5
					_line_segs = [{"x": _ghost_at.x, "z": _ghost_at.y, "rot": _ghost_rot}]
					_painting = _mouse
				elif not _mouse:
					_place_line()
			elif hud.ghost != "":
				_painting = true
				_place()
			else:
				_send()
		&"x":
			if hud.ghost == "" and hud.bar_sel < 0:
				if hud.hover.is_empty() and hud.units.is_empty():
					# Ohne Ziel: alle eigenen Einheiten im Kreis um das Fadenkreuz wählen.
					var c = world.ground_at(_cursor(), blick)
					if c != null:
						for isl in game.islanders:
							if int(isl.p) == me and Vector2(isl.x, isl.z).distance_to(c) <= CIRCLE_R:
								hud.units.append(int(isl.id))
						if not hud.units.is_empty():
							_deselect()
							Audio.play("ui_confirm")
				else:
					_recall()
		&"lb", &"rb":
			var dir := 1 if cmd == &"rb" else -1
			var moved := steuerung.on_pressed(device, cmd, hud.ghost == "")
			if hud.ghost != "":
				_ghost_rot = posmod(_ghost_rot + dir, 8)
				moved = true
			if moved:
				Audio.play("ui_move")
		&"lt", &"rt":
			steuerung.on_pressed(device, cmd)
		&"back":
			if hud.ghost != "":
				# Schmuck kommt aus der Tafel: Zurück führt wieder dorthin.
				var from_pal := hud.ghost_decor()
				var from_menu := hud.ghost_house()
				_stop_ghost()
				if from_pal:
					hud.pal_open = true
					hud.pal_sel = -1 if _mouse else _pal_home()
				elif from_menu:
					# Gebäude kommen aus dem Bau-Panel: Zurück führt wieder dorthin.
					hud.bm_open = true
					hud.bm_sel = -1 if _mouse else _bm_home()
				Audio.play("ui_back")
			elif hud.tr_open:
				# Erst die gewählte Gabe zurücknehmen, dann die Tafel schließen.
				if hud.tr_give >= 0:
					hud.tr_give = -1
				else:
					_close_trade()
					hud.bar_sel = -1 if _mouse else hud.slots.find("handel")
				Audio.play("ui_back")
			elif hud.pal_open:
				hud.pal_open = false
				hud.pal_sel = -1
				hud.bar_sel = -1 if _mouse else hud.slots.find("schmuck")
				Audio.play("ui_back")
			elif hud.bm_open:
				_close_menu()
				hud.bar_sel = -1 if _mouse else hud.slots.find("bauen")
				Audio.play("ui_back")
			elif hud.bar_sel >= 0:
				hud.bar_sel = -1
				Audio.play("ui_back")
			elif hud.prof_sel >= 0:
				hud.prof_sel = -1
				hud.prof_armed = false
				Audio.play("ui_back")
			elif hud.lasso or not hud.units.is_empty():
				hud.lasso = false
				_clear_units()
				Audio.play("ui_back")
			elif hud.sel >= 0:
				_deselect()
				Audio.play("ui_back")
			elif InputRouter.is_escape(device, cmd) or device != InputRouter.KEYBOARD:
				open_pause(device)


## Platz der Bauleiste gewählt: Gebäude an den Zeiger nehmen oder einen Insulaner rufen.
func _choose(i: int) -> void:
	if i < 0 or i >= hud.slots.size():
		return
	var kind := str(hud.slots[i])
	_deselect()
	if hud.slot_locked(i):
		hud.deny(i)
		Audio.play("not_allowed")
		return
	if kind == "insulaner":
		if _cmd("train", []):
			ton.melde("ausbildung_start", {"p": me, "volk": str(game.players[me].people), "art": "bewohner"})
		return
	if kind == "waechter":
		# Klingt über den Bus (enlisted → ausbildung_start). Ausgebildet wird die in der Kaserne gewählte Truppe.
		_cmd("enlist", hud.enlist_args())
		return
	if kind == "bauen":
		# Öffnet das Bau-Panel (noch einmal: schließt es). Mit Tasten steht die Wahl gleich im Raster.
		_stop_ghost()
		_close_trade()
		hud.pal_open = false
		hud.pal_sel = -1
		var showing: bool = not hud.bm_open
		_close_menu()
		hud.bm_open = showing
		hud.bm_sel = -1 if _mouse or not showing else _bm_home()
		hud.bar_sel = -1
		Audio.play("ui_confirm" if showing else "ui_back")
		return
	_close_menu()
	if kind == "handel":
		# Öffnet die Handelstafel (noch einmal: schließt sie). Mit Tasten steht die Wahl auf der ersten Gabe.
		_stop_ghost()
		hud.pal_open = false
		hud.pal_sel = -1
		var opening: bool = not hud.tr_open
		_close_trade()
		hud.tr_open = opening
		hud.tr_sel = -1 if _mouse or not opening else (0 if not hud.tr_offers().is_empty() else DHud.TR_COLS)
		hud.bar_sel = -1
		Audio.play("ui_confirm" if opening else "ui_back")
		return
	_close_trade()
	if kind == "schmuck":
		# Öffnet die Schmucktafel (noch einmal: schließt sie). Mit Tasten steht die Wahl gleich im Raster.
		_stop_ghost()
		hud.pal_open = not hud.pal_open
		hud.pal_sel = -1 if _mouse or not hud.pal_open else _pal_home()
		hud.bar_sel = -1
		Audio.play("ui_confirm" if hud.pal_open else "ui_back")
		return
	hud.pal_open = false
	hud.pal_sel = -1
	hud.ghost = kind
	hud.ghost_pal = false
	_ghost_start()
	hud.bar_sel = -1
	if kind == "banner":
		ton.melde("einheit_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
	_ghost_rot = 0
	Audio.play("ui_confirm")


## Platz der Schmucktafel gewählt: das Teil an den Zeiger nehmen (die Tafel schließt und gibt den Blick frei).
func _choose_pal(i: int) -> void:
	if i < 0 or i >= hud.palette.size() or str(hud.palette[i]) == "":
		return
	if hud.pal_locked(i):
		hud.deny_pal(i)
		Audio.play("not_allowed")
		return
	_last_decor = str(hud.palette[i])
	hud.ghost = _last_decor
	hud.ghost_pal = true
	_ghost_start()
	hud.pal_open = false
	hud.pal_sel = -1
	_ghost_rot = 0
	_painted = Vector2(1e9, 1e9)
	Audio.play("ui_confirm")


## Platz des Bau-Panels gewählt: das Gebäude an den Zeiger nehmen (das Panel schließt und gibt den Blick frei).
func _choose_bm(i: int) -> void:
	var type := hud.bm_kind(i)
	if type == "":
		return
	if hud.bm_locked(i):
		hud.deny_bm(i)
		Audio.play("not_allowed")
		return
	_last_house = type
	_close_menu()
	hud.ghost = type
	hud.ghost_pal = false
	_ghost_start()
	_ghost_rot = 0
	Audio.play("ui_confirm")


## Finger: so weit (Meter) um den Finger greift das Tippen eine Figur; Kreis um das Fadenkreuz (X ohne Ziel).
const UNIT_REACH_TOUCH := 1.3
const CIRCLE_R := 9.0
var _ptr_unit := -1
var _go_at = null


## Figur im Fadenkreuz (Tasten, Controller): nur, wenn dort kein anderes Ziel ist (sonst schickt A wie gewohnt).
func _keys_unit() -> int:
	if not hud.hover.is_empty() and hud.units.is_empty():
		return -1
	var at = world.ground_at(_cursor(), blick)
	return _unit_under(at, 1.4) if at != null else -1


## Figur am Bodenpunkt; steht dort auch ein Ziel (Haus, Baum), zählt die Figur nur, wenn man sie genau trifft.
func _unit_under(at: Vector2, reach: float) -> int:
	if world.target_at(at, 1.6).is_empty():
		return world.unit_at(at, me, reach)
	return world.unit_at(at, me, minf(reach, 0.55))


## Liegt am Bodenpunkt ein Ziel für die gewählten Einheiten (Quelle, Gebäude, Baustelle, Räuberlager)? Sonst ist es
## leerer Boden: Klick oder Tippen dort wählt ab.
func _order_target(at: Vector2, reach: float) -> bool:
	if not world.target_at(at, reach).is_empty():
		return true
	for c in game.camps:
		if at.distance_to(Vector2(c.x, c.z)) <= float(game.cfg.bandits.siege_r) * 0.7:
			return true
	return false


func _toggle_unit(id: int) -> void:
	if id < 0:
		return
	_deselect()
	_close_menu()
	if hud.units.has(id):
		hud.units.erase(id)
		Audio.play("ui_back")
	else:
		hud.units.append(id)
		_feel_tap()
		world.poke_figure(id)
		ton.melde("bewohner_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
	world.show_units(hud.units, blick)


## Wählt den nächsten freien Insulaner (ohne Arbeit), reihum nach Nummer, und fährt die Kamera zu ihm.
var _idle_last := -1


func _next_idle() -> void:
	var free: Array = game.islanders.filter(func(i): return int(i.p) == me and str(i.task) == "idle" and not bool(i.get("hero", false)))
	if free.is_empty():
		Audio.play("not_allowed")
		return
	free.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var pick: Dictionary = free[0]
	for i in free:
		if int(i.id) > _idle_last:
			pick = i
			break
	_idle_last = int(pick.id)
	if hud.ghost != "":
		_stop_ghost()
	_close_menu()
	_clear_units()
	_toggle_unit(int(pick.id))
	if steuerung.kam != null:
		steuerung.kam.ride_to(Vector2(float(pick.x), float(pick.z)))


func _clear_units() -> void:
	hud.units = []
	hud.lasso = false
	hud.box = Rect2()
	world.show_units([], blick)


## Befehl an die gewählten Einheiten am Bodenpunkt: Räuberlager → Wächter greifen an; Quelle oder eigene Baustelle →
## Insulaner arbeiten dort; sonst gehen alle dorthin.
func _command(at: Vector2) -> void:
	var ids: Array = hud.units.duplicate()
	for c in game.camps:
		if game.why_not(me, "order", [ids, "c", int(c.id)]) == "" and at.distance_to(Vector2(c.x, c.z)) <= float(game.cfg.bandits.siege_r) * 0.7:
			if _cmd("order", [ids, "c", int(c.id)]):
				ton.melde("befehl_bestaetigt", {"p": me})
				return
	var hit: Dictionary = world.target_at(at, _touch_reach(at) if InputRouter.touch_mode else 1.6)
	if not hit.is_empty() and game.why_not(me, "order", [ids, str(hit.tk), int(hit.t)]) == "":
		_cmd("order", [ids, str(hit.tk), int(hit.t)])
		return
	if not _cmd("move", [ids, at.x, at.y]):
		Audio.play("not_allowed")


## Auswahlrahmen: Linksziehen (Maus; mit Umschalt kommt dazu) oder nach dem Fingerknopf „Rahmen“ zieht ihn auf; beim
## Loslassen sind die Figuren darin gewählt.
func _box_tick() -> void:
	if hud == null or (hud.box.size.x == 0.0 and hud.box.size.y == 0.0):
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or InputRouter.finger_down():
		return
	var ids := world.units_in(hud.box.abs(), me, blick)
	var keep := Input.is_key_pressed(KEY_SHIFT) and not hud.lasso
	hud.box = Rect2()
	hud.lasso = false
	if not keep:
		hud.units = []
	for id in ids:
		if not hud.units.has(id):
			hud.units.append(id)
	if not hud.units.is_empty():
		_deselect()
		Audio.play("ui_confirm")
	world.show_units(hud.units, blick)


## Ziel unter dem Zeiger mit hohen Gebäuden: Steht im Bild ein eigenes Gebäude über der Stelle (Dach, Turm) und ist
## es näher als das, was am Boden dahinter liegt, gilt das Gebäude (Mattis 26.12.2026: Rathaus per Klick anwählbar).
func _tall_pick(px: Vector2, at: Vector2, ground_hit: Dictionary) -> Dictionary:
	var up := world.building_at_screen(px, me, blick)
	if up.is_empty():
		return ground_hit
	if not ground_hit.is_empty():
		if str(ground_hit.tk) == "b" and int(ground_hit.t) == int(up.id):
			return ground_hit
		var t := int(ground_hit.t)
		var o: Dictionary = game.building(t) if str(ground_hit.tk) == "b" else (game.nodes[t] if t >= 0 and t < game.nodes.size() else {})
		var cam := world.view_camera(blick)
		if not o.is_empty() and cam != null:
			var there := Vector3(float(o.x), world.ground(float(o.x), float(o.z)), float(o.z))
			if cam.project_ray_origin(px).distance_to(there) < float(up.depth):
				return ground_hit
	return {"tk": "b", "t": int(up.id)}


## Halbmesser des Rings um eine Mauerecke.
const CORNER_RING := 1.3


## Eigene Mauerecke unter dem Zeiger ({} = keine).
func _corner_under(px: Vector2, at: Vector2) -> Dictionary:
	if not game.explored(me, at.x, at.y):
		return {}
	return world.corner_at_screen(px, me, blick, InputRouter.touch_mode and _mouse)


## Eigenes Gebäude unter einem Ziel (Nummer; -1 = keins).
func _own_building(target: Dictionary) -> int:
	if target.is_empty() or str(target.tk) != "b":
		return -1
	var b := game.building(int(target.t))
	return int(b.id) if not b.is_empty() and int(b.p) == me else -1


## Kurzer Ruck in der Hand beim Antippen (nur mit dem Finger; Richtwert in Millisekunden).
const TAP_BUZZ_MS := 12


func _feel_tap() -> void:
	if InputRouter.touch_mode:
		Input.vibrate_handheld(TAP_BUZZ_MS)


## Wählt ein eigenes Gebäude: Das Profil erscheint links über der Leiste, offene Tafeln schließen.
func _select(id: int) -> void:
	if not hud.units.is_empty():
		_clear_units()
	hud.pick = {}
	if hud.sel != id:
		hud.prof_armed = false
		hud.prof_sel = -1
		_feel_tap()
		world.poke_building(id)
	hud.sel = id
	_close_menu()
	_close_trade()
	hud.pal_open = false
	hud.pal_sel = -1


func _deselect() -> void:
	hud.sel = -1
	hud.pick = {}
	hud.prof_sel = -1
	hud.prof_hover = -1
	hud.prof_armed = false


## Auswahl-System (Kern 6): Zeigt die Karte von etwas, das kein eigenes Gebäude ist (hud.pick); leer tut nichts.
func _pick(pk: Dictionary) -> void:
	if pk.is_empty():
		return
	if not hud.units.is_empty():
		_clear_units()
	_deselect()
	hud.pick = pk
	_close_menu()
	_close_trade()
	hud.pal_open = false
	hud.pal_sel = -1
	_feel_tap()
	Audio.play("ui_move")
	if str(pk.k) in ["d", "w", "p"]:
		hud.want_thumb(hud.pick_type(pk))


## Ziel unter dem Zeiger als Auswahl: Quelle oder Haus eines Nachbarn (eigene Häuser wählt _select).
func _pick_target(target: Dictionary) -> void:
	if target.is_empty():
		return
	var t := int(target.t)
	if str(target.tk) == "n":
		_pick({"k": "n", "id": t})
	elif str(target.tk) == "b" and not game.building(t).is_empty() and int(game.building(t).p) != me:
		_pick({"k": "f", "id": t})


## Knopf des Profils gedrückt: Ausbauen, Einsatz, Abreißen (zweimal) oder Schließen.
func _choose_prof(k: int) -> void:
	var b := hud.selected()
	var act := hud.prof_act(k)
	if act == "close":
		_deselect()
		_clear_units()
		Audio.play("ui_back")
		return
	if b.is_empty() and act in ["remove", "clear", "send_n", "recall_n", "corner"]:
		if hud.prof_locked(k):
			hud.deny_prof(k)
			Audio.play("not_allowed")
			return
		var c: Array = hud.pick_cmd(act)
		if _cmd(str(c[0]), c[1]):
			if act in ["remove", "clear", "corner"]:
				_deselect()
				world.sync(world.TRAIL_BUDGET_USEC)
				Audio.play("ui_confirm")
			elif act == "send_n":
				ton.melde("bewohner_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
		return
	if b.is_empty() or act == "":
		return
	if hud.prof_locked(k):
		hud.deny_prof(k)
		Audio.play("not_allowed")
		return
	if k != 2:
		hud.prof_armed = false
	match act:
		"upgrade":
			if _cmd("upgrade", [int(b.id)]):
				world.sync(world.TRAIL_BUDGET_USEC)
				Audio.play("ui_confirm")
		"gate":
			# Mauer → Tor: gleich ausgerichtet an derselben Stelle; ein Weg darf hindurch.
			if _cmd("gate", [int(b.id), hud.gate_of(b)]):
				_deselect()
				world.sync(world.TRAIL_BUDGET_USEC)
				Audio.play("ui_confirm")
		"tower":
			# Mauer → Turm: der Abschnitt weicht, an seiner Stelle entsteht die Baustelle des Turms.
			if _cmd("tower", [int(b.id), hud.tower_of(b)]):
				_deselect()
				world.sync(world.TRAIL_BUDGET_USEC)
				Audio.play("ui_confirm")
		"enlist":
			_cmd("enlist", hud.enlist_args())
		"troop":
			hud.next_troop()
			Audio.play("ui_move")
		"send":
			if _cmd("send", ["b", int(b.id)]):
				ton.melde("bewohner_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
		"raze":
			if not hud.prof_armed:
				hud.prof_armed = true
				Audio.play("ui_move")
			elif _cmd("raze", ["b", int(b.id)]):
				_deselect()
				world.sync(world.TRAIL_BUDGET_USEC)


## Ist eine Karte oder Tafel offen, die ein Klick oder Tippen ins Leere schließt?
func _open_panel() -> bool:
	return hud.sel >= 0 or not hud.picked().is_empty() or hud.bm_open or hud.pal_open or hud.tr_open


## Schließt, was _open_panel() meldet; die Leiste wählt danach nichts (wie mit der Maus üblich).
func _close_panels() -> void:
	if hud.sel >= 0 or not hud.pick.is_empty():
		_deselect()
	if hud.bm_open:
		_close_menu()
	if hud.pal_open:
		hud.pal_open = false
		hud.pal_sel = -1
	if hud.tr_open:
		_close_trade()
	hud.bar_sel = -1


func _close_menu() -> void:
	hud.bm_open = false
	hud.bm_sel = -1
	hud.bm_hover = -1
	hud.bm_tab_hover = -1


## Wo die Wahl steht, wenn das Bau-Panel mit Tasten aufgeht: beim zuletzt gewählten Gebäude, sonst vorn.
func _bm_home() -> int:
	var i := hud.bm_index(_last_house)
	return i if i >= 0 else hud.bm_first()


func _close_trade() -> void:
	hud.tr_open = false
	hud.tr_sel = -1
	hud.tr_hover = -1
	hud.tr_give = -1


## Platz der Handelstafel gewählt: oben ein Angebot annehmen (rechts das eigene zurückziehen), Mitte die Gabe,
## unten den Wunsch – dann steht das eigene Angebot für alle Nachbarn.
func _choose_tr(i: int) -> void:
	if not hud.tr_used(i):
		return
	var cols := DHud.TR_COLS
	if hud.tr_locked(i):
		hud.deny_tr(i)
		Audio.play("not_allowed")
		return
	if i < cols - 1:
		if _cmd("accept", [int(hud.tr_offers()[i])]):
			Audio.play("ui_confirm")
	elif i == cols - 1:
		if _cmd("withdraw", []):
			Audio.play("ui_back")
	elif i < cols * 2:
		hud.tr_give = i - cols
		if not _mouse:
			hud.tr_sel = cols * 2 + (hud.tr_give + 1) % cols
		Audio.play("ui_move")
	else:
		if _cmd("offer", [hud.tr_give, i - cols * 2]):
			hud.tr_give = -1
			if not _mouse:
				hud.tr_sel = cols - 1
			Audio.play("ui_confirm")
		else:
			Audio.play("not_allowed")
	if not hud.tr_used(hud.tr_sel) and hud.tr_sel >= 0:
		hud.tr_sel = cols


## Wo die Wahl steht, wenn die Schmucktafel mit Tasten aufgeht: beim zuletzt gewählten Teil, sonst vorn.
func _pal_home() -> int:
	return maxi(0, hud.palette.find(_last_decor)) if _last_decor != "" else 0


## Legt sich dieses Teil im Ziehen fort? (Wege und Abschnitte, keine Einzelteile.)
func _paintable(type: String) -> bool:
	var spec: Dictionary = game.decor_spec(type)
	return bool(spec.get("path", false)) or float(spec.get("len", 0.0)) > 0.0


func _on_released(device: int, cmd: StringName) -> void:
	if not _mine(device):
		return
	if cmd == &"d_bm" and hud.bm_press >= 0:
		var i: int = hud.bm_press
		var long: bool = hud.bm_tip == i
		hud.bm_press = -1
		if not long and hud.bm_hover == i:
			_choose_bm(i)
	if cmd == &"accept":
		if _painting and _line_from.x < 1e8:
			_place_line()
		_painting = false
	if steuerung != null and steuerung.on_released(device, cmd, hud.ghost == "" and not is_paused()):
		Audio.play("ui_move")


# --- Mauer ziehen ---------------------------------------------------------------------

## Anfang einer gezogenen Mauerlinie (Welt); INF = keine Linie.
var _line_from := Vector2.INF
var _line_segs: Array = []


## Gezogen werden Mauern, keine Tore (die sitzen einzeln in der Linie).
func _line_type(type: String) -> bool:
	return game.is_wall(type) and not bool((game.cfg.buildings.get(type, {}) as Dictionary).get("gate", false))


func _wall_span() -> float:
	return float((game.cfg.buildings[hud.ghost] as Dictionary).get("len", 4.0))


## Abschnitte vom Anfang bis zum Zeiger; nah am Anfang bleibt es der eine Abschnitt am Zeiger, wie gedreht.
func _wall_line(to: Vector2) -> Array:
	if to.distance_to(_line_from) < _wall_span() * 0.75:
		return [{"x": _ghost_at.x, "z": _ghost_at.y, "rot": _ghost_rot}]
	return game.wall_line(hud.ghost, _line_from, to, me)


## Setzt die ganze Linie: jeden Abschnitt, der geht, der Reihe nach, bis der Vorrat nicht mehr reicht.
func _place_line() -> void:
	var placed := 0
	for sg in _line_segs:
		if not Res.covers(game.players[me].res, game.cost_of(hud.ghost)):
			break
		if game.why_not_place(me, hud.ghost, float(sg.x), float(sg.z), true, int(sg.rot)) != "" or not game.explored(me, float(sg.x), float(sg.z)):
			continue
		if _cmd("build", [hud.ghost, float(sg.x), float(sg.z), int(sg.rot)]):
			placed += 1
	_end_line()
	if placed == 0:
		hud.deny_bm(hud.bm_index(hud.ghost))
		Audio.play("not_allowed")
		return
	world.sync(world.TRAIL_BUDGET_USEC)
	if game.why_not_place(me, hud.ghost, 0.0, 0.0) == "cost" or hud.bm_locked(hud.bm_index(hud.ghost)):
		_stop_ghost()


func _end_line() -> void:
	_line_from = Vector2.INF
	_line_segs = []
	hud.line_n = 0
	hud.line_cost = []
	world.ghost_line("", [], [])


## Finger: Das Bauteil erscheint in der Bildmitte und lässt sich von dort verschieben.
func _ghost_start() -> void:
	if InputRouter.touch_mode:
		_finger_at = world.ground_at(hud.size * 0.5, blick)


func _stop_ghost() -> void:
	_end_line()
	hud.ghost = ""
	_finger_at = null
	_finger_key = ""
	_painting = false
	_raze = {}
	world.ghost("", Vector2.ZERO, 0, true, 0, blick)


func _place() -> void:
	if hud.ghost == "banner":
		# Sammelbanner: Alle Wächter ziehen dorthin.
		if _ghost_valid and _cmd("rally", [_ghost_at.x, _ghost_at.y]):
			_stop_ghost()
		else:
			hud.deny(hud.slots.find("banner"))
			Audio.play("not_allowed")
		return
	if hud.ghost == "abriss":
		var args: Array = []
		if not _raze.is_empty():
			args = ["d", int(_raze.id)] if str(_raze.k) == "d" else ["w", (_raze.c as Vector2i).x, (_raze.c as Vector2i).y]
		if not args.is_empty() and _cmd("raze", args):
			_raze = {}
		else:
			Audio.play("not_allowed")
		return
	if hud.ghost_decor():
		var done := false
		if _ghost_valid:
			if bool(game.decor_spec(hud.ghost).get("path", false)):
				var cell: Vector2i = game.path_cell(_ghost_at.x, _ghost_at.y)
				done = _cmd("path", [hud.ghost, cell.x, cell.y])
			else:
				done = _cmd("decor", [hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot])
		if not done:
			# Im Ziehen bleibt es still; nur der einzelne Klick meldet, dass es hier nicht geht.
			if _painted.x > 1e8 or not _painting:
				hud.deny_pal(hud.palette.find(hud.ghost))
				Audio.play("not_allowed")
			return
		_painted = _ghost_at
		# Reicht der Vorrat nicht mehr, legt der Zeiger das Teil ab.
		if not Res.covers(game.players[me].res, game.decor_cost(hud.ghost)):
			_stop_ghost()
		return
	if not _ghost_valid or not _cmd("build", [hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot]):
		if not (_painting and game.is_wall(hud.ghost) and _painted.x < 1e8):
			hud.deny_bm(hud.bm_index(hud.ghost))
			Audio.play("not_allowed")
		return
	_painted = _ghost_at
	world.sync(world.TRAIL_BUDGET_USEC)
	# Reicht der Vorrat, bleibt dasselbe Gebäude am Zeiger (mehrere Hütten hintereinander setzen).
	if game.why_not_place(me, hud.ghost, 0.0, 0.0) == "cost" or hud.bm_locked(hud.bm_index(hud.ghost)):
		_stop_ghost()


func _send() -> void:
	if hud.hover.is_empty():
		# A (Enter) ohne Ziel unter dem Fadenkreuz: Schmuck, Weg oder Beiwerk dort zeigt seine Karte; sonst wie Tippen
		# ins Leere, eine offene Karte schließt.
		var at = world.ground_at(_cursor(), blick)
		var pk: Dictionary = {} if at == null else _corner_under(_cursor(), at)
		if pk.is_empty() and at != null:
			pk = world.pick_at(at, me)
		if not pk.is_empty():
			_pick(pk)
		elif hud.sel >= 0 or not hud.pick.is_empty():
			_deselect()
			Audio.play("ui_back")
		return
	var own := _own_building(hud.hover)
	if own >= 0:
		_select(own)
		# Fertige Häuser ohne Arbeitsplätze werden nur gewählt.
		if game.slots_at("b", own) <= 0:
			Audio.play("ui_confirm")
			return
	else:
		_deselect()
		_pick_target(hud.hover)
		# Haus eines Nachbarn: nur ansehen.
		if str(hud.hover.tk) == "b":
			return
	if _cmd("send", [str(hud.hover.tk), int(hud.hover.t)]):
		# Der Insulaner, der losgeht, antwortet (der Befehl selbst klingt über den Bus: sent).
		ton.melde("bewohner_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
	else:
		Audio.play("not_allowed")


func _recall() -> void:
	if hud.hover.is_empty():
		return
	_cmd("recall", [str(hud.hover.tk), int(hud.hover.t)])


## Namen der Plätze für die Siegertafel (Computer bleiben ohne Namen, sie zeigen nur ihr Wappen).
func _names() -> Array:
	var out: Array = []
	for p in game.players.size():
		var bot := p < seats.size() and bool(seats[p].get("bot", false))
		out.append("" if bot else player_name(p))
	return out


## Jemand hat das Ziel erreicht: Siegertafel für jede Hälfte, Töne, offene Tafeln zu.
func _show_won(p: int) -> void:
	for scr in [self, pane]:
		if scr == null or scr.hud == null:
			continue
		scr._stop_ghost()
		scr._close_trade()
		scr.hud.bar_sel = -1
		scr.hud.pal_open = false
		scr.hud.pal_sel = -1
		scr._close_menu()
		scr._deselect()
		scr._clear_units()
		scr.hud.names = _names()
		scr.hud.won = p
		scr.hud.won_sel = -1 if scr._mouse else 0
	Audio.play("win" if _mine_p(p) else "notify")
	if _mine_p(p):
		ton.melde("sieg", {"p": p})


func _won_pressed(cmd: StringName) -> void:
	match cmd:
		&"left", &"right":
			hud.won_sel = 1 - maxi(0, hud.won_sel) if hud.won_sel >= 0 else 0
			Audio.play("ui_move")
		&"accept":
			_choose_won(maxi(0, hud.won_sel))
		&"d_won":
			_choose_won(hud.won_hover)
		&"back":
			_choose_won(0)


## 0: Weiterbauen (die Partie läuft frei weiter), 1: Hauptmenü (das Dorf bleibt gespeichert).
func _choose_won(i: int) -> void:
	if i < 0:
		return
	if host != null:
		host._choose_won(i)
		return
	Audio.play("ui_confirm")
	if i == 1:
		if saves():
			save_now()
		quit_to_menu.emit()
		return
	for scr in [self, pane]:
		if scr != null and scr.hud != null:
			scr.hud.won = -1
			scr.hud.won_hover = -1


## Gehört der Platz einem Menschen an diesem Bildschirm (auch der zweiten Hälfte)?
func _mine_p(p: int) -> bool:
	return p == me or (pane != null and p == pane.me)


func _on_game_event(kind: String, data: Dictionary) -> void:
	match kind:
		"gone":
			world.fell(int(data.node))
			world.sync(world.TRAIL_BUDGET_USEC)
		"regrow":
			world.sync(world.TRAIL_BUDGET_USEC)
		"built", "canceled", "upgraded", "razed":
			world.sync(world.TRAIL_BUDGET_USEC)
			Audio.set_music(music_mood())
		"guard":
			Audio.set_music(music_mood())
		"deal":
			if int(data.from) == me or int(data.to) == me:
				Audio.play("trade_ok", -6.0)
		# Räuber: Warnung, wenn ein Trupp auf das eigene Dorf zieht; Abwehr und Räumen klingen nach Sieg.
		"raid_out":
			if _mine_p(int(data.p)):
				ton.melde("warnung", {"p": int(data.p)})
		"raided":
			if _mine_p(int(data.p)):
				ton.melde("rueckzug", {"p": int(data.p)})
				_alarm_camp(int(data.camp))
		"tower_shot":
			var tb := game.building(int(data.b))
			if not tb.is_empty():
				world.tower_arrow(tb, Vector2(float(data.x), float(data.z)), int(data.camp))
		"raid_repelled", "raid_broken":
			# Abgewehrt am Dorf oder unterwegs gestellt und zerschlagen.
			if _mine_p(int(data.p)):
				ton.melde("sieg", {"p": int(data.p)})
				_alarm_camp(int(data.camp))
		"wall_hit":
			var wb := game.building(int(data.b))
			if not wb.is_empty():
				world.wall_hit(wb, int(data.camp), int(data.n))
				if int(data.p) == me:
					hud.alarm_ping(Vector2(float(wb.x), float(wb.z)))
		"wall_broken":
			world.wall_broken(data)
			if int(data.p) == me:
				hud.alarm_ping(Vector2(float(data.x), float(data.z)))
		"camp_hit":
			world.camp_hit(int(data.camp), bool(data.party))
		"guard_hit":
			world.guard_hit(int(data.isl))
		"won":
			_show_won(int(data.p))
		# Kampf: Wer einen Wächter verliert oder geplündert wird, hört es.
		"guard_lost":
			if _mine_p(int(data.p)):
				ton.melde("rueckzug", {"p": int(data.p)})
				if data.has("x"):
					hud.alarm_ping(Vector2(float(data.x), float(data.z)))
		"plundered":
			if _mine_p(int(data.from)):
				ton.melde("warnung", {"p": int(data.from)})
			elif _mine_p(int(data.p)):
				ton.melde("sieg", {"p": int(data.p)})
		"camp_cleared":
			var c := game.camp(int(data.camp))
			if not c.is_empty():
				world.puff(Vector3(float(c.x), world.ground(float(c.x), float(c.z)) + 0.8, float(c.z)), Color("#d8d0c4"), 12)
			if _mine_p(int(data.p)):
				ton.melde("sieg", {"p": int(data.p)})


## Mattis 25.12.2026: Ein Angriff wird angezeigt, auch wenn man woanders hinschaut. Der Alarm steht, solange ein
## Trupp nah am eigenen Dorf ist oder eigene Leute mit Räubern kämpfen, und ALARM_SHOW Sekunden darüber hinaus.
const ALARM_NEAR := 30.0


func _watch_raids(delta: float) -> void:
	if not hud.alarm.is_empty():
		hud.alarm.t = float(hud.alarm.t) - delta
		if float(hud.alarm.t) <= 0.0:
			hud.alarm = {}
			hud.alarm_hover = false
	var home: Vector2 = game.players[me].start
	for c in game.camps:
		if bool(c.gone):
			continue
		var at := Vector2(float(c.px), float(c.pz))
		var near := int(c.pt) == me and not bool(c.pb) and at.distance_to(home) <= ALARM_NEAR
		var held := (int(c.pt) >= 0 or int(c.get("ro", 0)) > 0) and _fighting_mine(at)
		if near or held:
			hud.alarm_ping(at)


## Stehen eigene Wächter oder der Anführer im Kampf mit einem Trupp an dieser Stelle?
func _fighting_mine(at: Vector2) -> bool:
	for isl in game.islanders:
		if int(isl.p) != me or not (bool(isl.get("hero", false)) or str(isl.task) == "guard"):
			continue
		if Vector2(float(isl.x), float(isl.z)).distance_to(at) <= DGame.INTERCEPT_R + float(game.unit_of(isl).range):
			return true
	return false


func _alarm_camp(camp: int) -> void:
	var c := game.camp(camp)
	if not c.is_empty():
		hud.alarm_ping(Vector2(float(c.px), float(c.pz)))


# --- Pause ------------------------------------------------------------------------

func open_pause(device: int) -> void:
	if host != null:
		host.open_pause(device)
		return
	if pause_menu != null:
		return
	if pane != null:
		pane._stop_ghost()
		pane.hud.bar_sel = -1
		pane.hud.pal_open = false
		pane.hud.pal_sel = -1
		pane._close_trade()
		pane._close_menu()
	_stop_ghost()
	hud.bar_sel = -1
	hud.pal_open = false
	hud.pal_sel = -1
	_close_trade()
	_close_menu()
	_deselect()
	_clear_units()
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 10
	add_child(_pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.kind = InputRouter.device_kind(device)
	pause_menu.settings = settings
	pause_menu.settings_path = settings_path
	pause_menu.show_history = false
	pause_menu.rules_columns = DRules.columns(game, hud)
	pause_menu.can_save = saves()
	pause_menu.save_requested.connect(func():
		var err := save_now()
		pause_menu.show_saved(tr("Gespeichert. Fortsetzen über das Hauptmenü.") if err == "" else "✗ " + tr(err)))
	pause_menu.can_restart = not online() and not rematch_requested.get_connections().is_empty()
	pause_menu.show_main()
	_pause_layer.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.restart_confirmed.connect(func():
		close_pause()
		# Neu starten heißt: neues Dorf. Der alte Spielstand weicht.
		DSave.delete()
		rematch_requested.emit())
	pause_menu.exit_confirmed.connect(func():
		if saves():
			save_now()
		close_pause()
		Audio.quit_game())
	pause_menu.options_changed.connect(func(v: Dictionary):
		settings = v
		world.reduced = bool(v.get("reduce_motion", false))
		options["speed"] = str(v.get("bot_speed", Tempo.stage))
		Settings.apply_speed({"bot_speed": options.speed})
		settings_changed.emit(v))
	pause_menu.quit_confirmed.connect(func():
		# Zurück ins Hauptmenü: Das Dorf bleibt erhalten und geht beim nächsten Mal weiter.
		if saves():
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


# --- Online -----------------------------------------------------------------------

## Gast: Schritte des Hosts aus dem Postfach ins Abbild (dort warten sie auf ihren Takt).
func _drain_inbox() -> void:
	while net_client != null and net_client.game == game and not net_client.inbox.is_empty():
		var item: Dictionary = net_client.inbox.pop_front()
		if str(item.get("t", "")) == "ev" and not net_client.apply_batch(item):
			return


## Gast: die Mitschrift nachspielen – Befehle sofort, Zeitschritte im Takt des Hosts. Liegt er zurück, läuft die
## Uhr etwas schneller; nach einem Aussetzer holt er ohne Anzeige auf.
func _guest_time(delta: float) -> void:
	var waiting: int = game.steps_waiting()
	if waiting > CATCH_UP:
		while game.steps_waiting() > 2 and game.play_next():
			pass
		_acc = 0.0
		waiting = game.steps_waiting()
	_acc += delta * float(game.host_rate) * (1.0 + 0.3 * maxf(0.0, waiting - 1.0))
	var n := 0
	while not game.ops.is_empty() and n < 60:
		if game.step_next():
			if _acc < STEP:
				break
			_acc -= STEP
			world.remember()
		if not game.play_next():
			break
		n += 1
	if not game.step_next():
		_acc = minf(_acc, STEP)
	if game.desync and not _resync_sent:
		# Das Abbild weicht ab: den ganzen Stand neu holen (der Host schickt ihn wie nach einem Abbruch).
		_resync_sent = true
		net_client.request(NetDorf.RESYNC, [])


## Gast: Der Host hat einen Wunsch abgelehnt (z. B. war ein anderer schneller).
func _on_rejected(_id: int, _err: String) -> void:
	Audio.play("not_allowed")


## Host (online_session.gd): Wünsche der Gäste kommen sofort dran, die Regeln prüft net_apply.
func net_gate(_seat: int, _a: String) -> int:
	return NetHost.Gate.APPLY


func net_apply(seat: int, a: String, args: Array) -> Dictionary:
	var r: Dictionary = kit.apply(seat, a, args)
	if bool(r.get("resync", false)) and net_host != null:
		# Erst alles Bisherige hinaus (sonst käme es nach dem neuen Stand ein zweites Mal), dann der ganze Stand.
		net_host.flush()
		net_host._send_init(net_host.gid_of_seat(seat))
	return r


func net_kit():
	return kit


func recap_data(_seat: int) -> Dictionary:
	return {}


func player_name(seat: int) -> String:
	return str(seats[seat].get("name", "")) if seat >= 0 and seat < seats.size() else ""


## Host: Der Gast auf diesem Platz ist getrennt – bis er zurück ist, baut der Computer sein Dorf weiter.
func net_away(seat: int) -> void:
	away[seat] = true
	bots[seat] = DBot.new(game, seat, "medium")


func net_back(seat: int) -> void:
	away.erase(seat)
	if not bool(seats[seat].get("bot", false)):
		bots.erase(seat)
		game.set_auto(seat, false)


func net_reconnecting() -> void:
	pass


func net_stalled(_active: bool) -> void:
	pass
