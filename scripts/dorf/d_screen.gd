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
const HELP_LINES: Array = [
	"Aufbau (Vorschau): Baue auf der Lichtung ein Dorf. Zeige auf Baum, Fels, Lehmgrube oder Korn und schicke einen freien Insulaner; er trägt den Rohstoff ins Lager.",
	"Bauen: Gebäude in der Leiste wählen, Platz zeigen, setzen. Bezahlt wird sofort, ein Insulaner baut fertig.",
	"Hütten geben Schlafplätze. Ein weiterer Insulaner kostet 1 Getreide und 1 Wolle. Acker und Pferch liefern Getreide und Wolle ohne Ende.",
]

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


func start(seat_list: Array, opts: Dictionary, seed_value := -1) -> void:
	seats = seat_list
	options = opts
	# Jeder Platz gründet sein eigenes Dorf; Computer bauen ihres selbst (d_bot.gd). Der erste Mensch spielt hier.
	var human := {}
	for s in seats:
		if not bool(s.get("bot", false)):
			human = s
			_device = int(s.get("device", InputRouter.KEYBOARD))
			break
	# Liegt ein Dorf im Spielstand, geht es dort weiter („Neu starten“ in der Pause beginnt ein neues).
	var doc: Dictionary = {} if bool(opts.get("fresh", false)) else DSave.read()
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
	else:
		if seats.is_empty():
			seats = [{"people": "bergvolk", "bot": false}]
		var peoples: Array = []
		for s in seats:
			peoples.append(str(s.get("people", "bergvolk")))
		game = DGame.new()
		game.setup(DGame.load_config(), peoples, seed_value if seed_value >= 0 else int(randi()))
	me = 0
	bots = {}
	for p in mini(seats.size(), game.players.size()):
		if bool(seats[p].get("bot", false)):
			bots[p] = DBot.new(game, p, str(seats[p].get("level", "medium")))
	for p in mini(seats.size(), game.players.size()):
		if not bool(seats[p].get("bot", false)):
			me = p
			break
	_saved_tick = game.tick
	_begin()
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


## Darf dieses Dorf gespeichert werden?
func saves() -> bool:
	return DSave.enabled() and game != null and not online()


## Schreibt den Spielstand; "" oder eine Fehlermeldung.
func save_now() -> String:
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
	hud = DHud.new()
	hud.game = game
	hud.me = me
	hud.device_kind = "keyboard" if _device == InputRouter.KEYBOARD else "pad"
	hud.pad_kind = InputRouter.device_kind(_device)
	hud.reticle = true
	_canvas.add_child(hud)
	steuerung = DSteuerung.new()
	steuerung.kam = world.kam
	steuerung.view = func() -> Vector2: return hud.size
	steuerung.covered = _no_ground_click
	steuerung.ground_at = world.ground_at
	add_child(steuerung)
	game.event.connect(_on_game_event)
	ton = DorfTon.new()
	add_child(ton)
	ton.verbinde(game, me)
	world.figur.connect(ton.melde_figur)
	InputRouter.pressed.connect(_on_pressed)
	InputRouter.released.connect(_on_released)
	InputRouter.pointer_moved.connect(_on_pointer)
	InputRouter.wheel.connect(_on_wheel)
	InputRouter.pointer_drag.connect(_on_drag)
	InputRouter.camera_home.connect(_on_camera_home)
	InputRouter.touch_gesture.connect(_on_touch_gesture)
	Audio.attach(null)
	Audio.set_music(music_mood())


func _exit_tree() -> void:
	if game != null and game.event.is_connected(_on_game_event):
		game.event.disconnect(_on_game_event)
	for pair in [[InputRouter.pressed, _on_pressed], [InputRouter.released, _on_released], [InputRouter.pointer_moved, _on_pointer], [InputRouter.wheel, _on_wheel],
			[InputRouter.pointer_drag, _on_drag], [InputRouter.camera_home, _on_camera_home], [InputRouter.touch_gesture, _on_touch_gesture]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


## Musik nach dem Stand des Dorfs: ruhig am Anfang (Morgennebel), belebt ab MARKET_BUILDINGS fertigen Gebäuden
## (Markttag), mit Wächtern die Wehr (Wettstreit der Völker). Die Stücke wechseln ohne harten Schnitt (audio.gd).
const MARKET_BUILDINGS := 5


func music_mood() -> String:
	if not game.guards(me).is_empty():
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
	return pause_menu != null


func online() -> bool:
	return false


# --- Zeit -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or world == null:
		return
	var running := not is_paused()
	if running:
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
			save_now()
		_camera_input(delta)
	else:
		steuerung.rest()
	_aim()
	ton.ohr = world.cam_at
	# Atmosphäre: Wind beim Rauszoomen, Vögel am Tag, Grillen abends, Regen und Sturm; Boden-Geräusche weiter weg dumpfer.
	var w: Dictionary = world.wetter.stand()
	ton.umgebung(world.cam_dist, world.hour, str(w.get("art", "klar")), float(w.get("staerke", 1.0)), game.biome_at(world.cam_at.x, world.cam_at.y))
	world.update(_acc / STEP, delta, running)


## Kamerafahrt je Bild (d_steuerung.gd). Die Leiste hält die Richtungstasten fest.
func _camera_input(delta: float) -> void:
	steuerung.tick(delta, hud.bar_sel < 0 and not (hud.pal_open and hud.pal_sel >= 0) and not (hud.tr_open and hud.tr_sel >= 0))


## Gilt ein Klick an dieser Stelle nicht dem freien Boden? (Oberfläche, Bauteil am Zeiger, Ziel, Pause.)
func _no_ground_click(pos: Vector2) -> bool:
	if is_paused() or hud.ghost != "" or hud.covers(pos):
		return true
	var at = world.ground_at(pos)
	return at == null or not world.target_at(at, 1.6).is_empty()


func _cursor() -> Vector2:
	return InputRouter.mouse_pos if _mouse else hud.size * 0.5


## Bestimmt, worauf der Zeiger zeigt: beim Bauen der Bauplatz, sonst das Ziel (Quelle, Baustelle, Acker).
func _aim() -> void:
	hud.reticle = not _mouse
	hud.paused = is_paused()
	var px := _cursor()
	var at = null if (_mouse and hud.covers(px)) or is_paused() else world.ground_at(px)
	if hud.ghost != "":
		hud.hover = {}
		world.mark("", -1)
		if at == null:
			_ghost_valid = false
			world.ghost("")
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
			else:
				_ghost_at = game.snap_decor(hud.ghost, at.x, at.y, _ghost_rot)
				_ghost_valid = game.why_not_decor(me, hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot) == ""
			# Gedrückt halten und ziehen: Wege und Abschnitte legen sich fort.
			if _painting and _ghost_valid and _ghost_at.distance_to(_painted) > 0.5 and _paintable(hud.ghost):
				_place()
		elif hud.ghost == "banner":
			_ghost_valid = game.why_not(me, "rally", [_ghost_at.x, _ghost_at.y]) == ""
		else:
			_ghost_valid = game.why_not_place(me, hud.ghost, _ghost_at.x, _ghost_at.y) == ""
		hud.ghost_ok = _ghost_valid
		world.ghost(hud.ghost, _ghost_at, _ghost_rot, _ghost_valid, me)
		return
	world.ghost("")
	var target: Dictionary = {} if at == null else world.target_at(at, 1.6 if _mouse else 2.2)
	if not target.is_empty() and str(target.tk) == "b":
		var b := game.building(int(target.t))
		if int(b.p) != me or (bool(b.done) and not game.btype(b).has("res") and not game.btype(b).has("craft")):
			target = {}
	if target != hud.hover and not target.is_empty() and str(target.tk) == "b":
		# Neues eigenes Gebäude unter dem Zeiger.
		ton.melde("gebaeude_gewaehlt", {"p": me, "art": str(game.building(int(target.t)).type)})
	hud.hover = target
	if target.is_empty():
		world.mark("", -1)
	else:
		world.mark(str(target.tk), int(target.t))
		hud.hover_px = world.screen_of(game.target_pos(str(target.tk), int(target.t)), 3.2 if str(target.tk) == "b" else 4.5)


# --- Eingaben ---------------------------------------------------------------------

func _on_pointer(pos: Vector2) -> void:
	if hud == null or game == null:
		return
	if pause_menu != null:
		var pc: StringName = pause_menu.hover(pos)
		if pc != &"":
			InputRouter.claim_pointer(pc)
		return
	_mouse = true
	hud.tr_hover = hud.tr_hit(pos)
	if hud.tr_hover >= 0:
		hud.tr_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_tr")
		return
	hud.pal_hover = hud.pal_hit(pos)
	if hud.pal_hover >= 0:
		hud.pal_sel = -1
		hud.bar_hover = -1
		InputRouter.claim_pointer(&"d_pal")
		return
	hud.bar_hover = hud.hit(pos)
	if hud.bar_hover >= 0:
		hud.bar_sel = -1
		InputRouter.claim_pointer(&"d_slot")
		return
	if hud.covers(pos):
		InputRouter.claim_pointer(&"d_none")
		return
	if hud.ghost != "":
		InputRouter.claim_pointer(&"accept")
		return
	var at = world.ground_at(pos)
	if at != null and not world.target_at(at, 1.6).is_empty():
		InputRouter.claim_pointer(&"accept", &"x")


func _on_wheel(step: int, pos: Vector2) -> void:
	if world != null and not is_paused():
		steuerung.on_wheel(step, pos)


## Linksziehen greift den Boden unter dem Zeiger, Rechts- oder Mittelziehen dreht und neigt die Kamera.
func _on_drag(button: int, rel: Vector2, pos: Vector2) -> void:
	if world != null and not is_paused():
		steuerung.on_drag(button, rel, pos)


func _on_touch_gesture(from_center: Vector2, to_center: Vector2, scale: float, angle: float) -> void:
	if world != null and not is_paused():
		steuerung.on_gesture(from_center, to_center, scale, angle)


## Zurück zum Dorf (Pos1, Doppelklick Mitte, LB halten, Doppeltippen). Mit einem Bauteil am Zeiger drehen
## LB/RB das Bauteil: Dann fährt das Halten nicht heim.
func _on_camera_home(device: int) -> void:
	if world == null or is_paused():
		return
	if hud.ghost != "" and steuerung._is_held(device, &"lb"):
		return
	steuerung.go_home()


func _on_pressed(device: int, cmd: StringName) -> void:
	if game == null or hud == null:
		return
	if pause_menu != null:
		pause_menu.handle(cmd)
		return
	if cmd == &"start":
		open_pause(device)
		return
	# Der Zeiger bleibt bei der Maus, solange sie klickt oder nur die Kamera geschwenkt wird; jede andere Taste und
	# jeder Controller zeigt mit dem Fadenkreuz in der Bildmitte.
	var by_mouse := device == InputRouter.KEYBOARD and (InputRouter.mouse_active or cmd in InputRouter.DIRECTIONS or cmd in [&"lb", &"rb", &"lt", &"rt"])
	if cmd != &"d_slot" and cmd != &"d_none" and cmd != &"d_pal" and cmd != &"d_tr" and not by_mouse:
		_mouse = false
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
		&"y":
			# Bauleiste mit Tasten: Y öffnet, links/rechts wählt.
			if hud.ghost != "":
				_stop_ghost()
			var was_open: bool = hud.bar_sel >= 0 or hud.pal_open or hud.tr_open
			hud.pal_open = false
			hud.pal_sel = -1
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
			elif hud.bar_sel >= 0:
				_choose(hud.bar_sel)
			elif hud.ghost != "":
				_painting = true
				_place()
			else:
				_send()
		&"x":
			if hud.ghost == "" and hud.bar_sel < 0:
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
				_stop_ghost()
				if from_pal:
					hud.pal_open = true
					hud.pal_sel = -1 if _mouse else _pal_home()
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
			elif hud.bar_sel >= 0:
				hud.bar_sel = -1
				Audio.play("ui_back")
			elif InputRouter.is_escape(device, cmd) or device != InputRouter.KEYBOARD:
				open_pause(device)


## Platz der Bauleiste gewählt: Gebäude an den Zeiger nehmen oder einen Insulaner rufen.
func _choose(i: int) -> void:
	if i < 0 or i >= hud.slots.size():
		return
	var kind := str(hud.slots[i])
	if hud.slot_locked(i):
		hud.deny(i)
		Audio.play("not_allowed")
		return
	if kind == "insulaner":
		if game.cmd(me, "train", []):
			ton.melde("ausbildung_start", {"p": me, "volk": str(game.players[me].people), "art": "bewohner"})
		return
	if kind == "waechter":
		# Klingt über den Bus (enlisted → ausbildung_start).
		game.cmd(me, "enlist", [])
		return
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
	hud.pal_open = false
	hud.pal_sel = -1
	_ghost_rot = 0
	_painted = Vector2(1e9, 1e9)
	Audio.play("ui_confirm")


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
		if game.cmd(me, "accept", [int(hud.tr_offers()[i])]):
			Audio.play("ui_confirm")
	elif i == cols - 1:
		if game.cmd(me, "withdraw", []):
			Audio.play("ui_back")
	elif i < cols * 2:
		hud.tr_give = i - cols
		if not _mouse:
			hud.tr_sel = cols * 2 + (hud.tr_give + 1) % cols
		Audio.play("ui_move")
	else:
		if game.cmd(me, "offer", [hud.tr_give, i - cols * 2]):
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
	if cmd == &"accept":
		_painting = false
	if steuerung != null and steuerung.on_released(device, cmd, hud.ghost == "" and not is_paused()):
		Audio.play("ui_move")


func _stop_ghost() -> void:
	hud.ghost = ""
	_painting = false
	_raze = {}
	world.ghost("")


func _place() -> void:
	if hud.ghost == "banner":
		# Sammelbanner: Alle Wächter ziehen dorthin.
		if _ghost_valid and game.cmd(me, "rally", [_ghost_at.x, _ghost_at.y]):
			_stop_ghost()
		else:
			hud.deny(hud.slots.find("banner"))
			Audio.play("not_allowed")
		return
	if hud.ghost == "abriss":
		var args: Array = []
		if not _raze.is_empty():
			args = ["d", int(_raze.id)] if str(_raze.k) == "d" else ["w", (_raze.c as Vector2i).x, (_raze.c as Vector2i).y]
		if not args.is_empty() and game.cmd(me, "raze", args):
			_raze = {}
		else:
			Audio.play("not_allowed")
		return
	if hud.ghost_decor():
		var done := false
		if _ghost_valid:
			if bool(game.decor_spec(hud.ghost).get("path", false)):
				var cell: Vector2i = game.path_cell(_ghost_at.x, _ghost_at.y)
				done = game.cmd(me, "path", [hud.ghost, cell.x, cell.y])
			else:
				done = game.cmd(me, "decor", [hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot])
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
	if not _ghost_valid or not game.cmd(me, "build", [hud.ghost, _ghost_at.x, _ghost_at.y, _ghost_rot]):
		hud.deny(hud.slots.find(hud.ghost))
		Audio.play("not_allowed")
		return
	world.sync()
	# Reicht der Vorrat, bleibt dasselbe Gebäude am Zeiger (mehrere Hütten hintereinander setzen).
	if game.why_not_place(me, hud.ghost, 0.0, 0.0) == "cost" or not hud.slots.has(hud.ghost) or hud.slot_locked(hud.slots.find(hud.ghost)):
		_stop_ghost()


func _send() -> void:
	if hud.hover.is_empty():
		return
	if game.cmd(me, "send", [str(hud.hover.tk), int(hud.hover.t)]):
		# Der Insulaner, der losgeht, antwortet (der Befehl selbst klingt über den Bus: sent).
		ton.melde("bewohner_gewaehlt", {"p": me, "volk": str(game.players[me].people)})
	else:
		Audio.play("not_allowed")


func _recall() -> void:
	if hud.hover.is_empty():
		return
	game.cmd(me, "recall", [str(hud.hover.tk), int(hud.hover.t)])


func _on_game_event(kind: String, data: Dictionary) -> void:
	match kind:
		"gone":
			world.fell(int(data.node))
			world.sync()
		"built", "canceled":
			world.sync()
			Audio.set_music(music_mood())
		"guard":
			Audio.set_music(music_mood())
		"deal":
			if int(data.from) == me or int(data.to) == me:
				Audio.play("trade_ok", -6.0)


# --- Pause ------------------------------------------------------------------------

func open_pause(device: int) -> void:
	if pause_menu != null:
		return
	_stop_ghost()
	hud.bar_sel = -1
	hud.pal_open = false
	hud.pal_sel = -1
	_close_trade()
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
	pause_menu.save_requested.connect(func():
		var err := save_now()
		pause_menu.show_saved("Gespeichert. Fortsetzen über das Hauptmenü." if err == "" else "✗ " + tr(err)))
	pause_menu.can_restart = not rematch_requested.get_connections().is_empty()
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
