extends Node
## Archipel ganz ohne Maus: je eine ganze Partie vom Hauptmenü bis zur Siegtafel nur mit Controllern (ein Xbox- und
## ein PlayStation-Controller, je ein Mensch) und nur mit der Tastatur (ein Mensch gegen den Computer). Eingegeben
## wird über echte Eingabeereignisse (Tasten, Knöpfe, Steuerkreuz, Stick, Trigger), die der InputRouter übersetzt.
## Was die Menschen spielen, entscheidet der Archipel-Computer auf einer Kopie des Spiels; der Test setzt jede seiner
## Handlungen in Tastendrücke um: Leiste, Kartenwahl (Wege, Dörfer, Häfen, Seewege, Ausbau, Handelsposten),
## Werkstattplätze, Werkbank, Bank und Händler, Sturm, Angebote an den anderen Menschen. Dazu einmal je Lauf: Zoom,
## Volkskarte, Erklärung, Verlauf, Pausemenü (Regeln, Optionen), Speichern, zurück ins Hauptmenü, „Archipel
## fortsetzen“ (mit Platzwahl der Controller), weiter bis zum Sieg und die Siegtafel.
## Geprüft wird bei jedem Halt eines Menschen: Es ist etwas angewählt (Leiste, Feld, Platz, Fenster), jede Taste der
## Tastenzeile ist ein bekanntes Tastenbild, alle sichtbaren Tastenbilder zeigen das Gerät des Gefragten, und jede
## gewollte Handlung kommt per Eingabe zustande.
##   godot --headless --audio-driver Dummy --path . res://tests/archipel_input_test.tscn [-- --only=pads|keys]

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const Thinker = preload("res://scripts/archipel/a_bot_thinker.gd")
const ControllerType = preload("res://scripts/ui/controller_type.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const ButtonGlyph = preload("res://scripts/ui/button_glyph.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")
const TestSaves = preload("res://tests/test_saves.gd")

const KB := -1
## Bilder je Lauf höchstens (eine Partie dauert einige zehntausend).
const FRAME_CAP := 150000
## Bis zu dieser Runde mit Abdeckbild, Würfeln in der Hand und Ertragsschildern; danach ohne Wartezeiten.
const SLOW_ROUNDS := 4
## In dieser Runde wird gespeichert, ins Hauptmenü gewechselt und fortgesetzt.
const SAVE_ROUND := 7
## So viele Tastendrücke darf eine einzelne Handlung brauchen (Leiste, Karte, Handel), bevor sie als unerreichbar gilt.
const STEP_CAP := 60
## Steht ein Mensch so viele Bilder ohne Fortschritt, hängt die Bedienung.
const STALL_FRAMES := 3000

const KEYS := {
	&"up": [KEY_UP, KEY_W], &"down": [KEY_DOWN, KEY_S], &"left": [KEY_LEFT, KEY_A], &"right": [KEY_RIGHT, KEY_D],
	&"accept": [KEY_ENTER, KEY_SPACE], &"back": [KEY_ESCAPE], &"esc": [KEY_ESCAPE], &"x": [KEY_X], &"y": [KEY_Y, KEY_Z],
	&"lb": [KEY_Q], &"rb": [KEY_E], &"lt": [KEY_H], &"rt": [KEY_N], &"start": [KEY_TAB], &"explain": [KEY_I],
	&"volk": [KEY_K], &"history": [KEY_V],
}
const BUTTONS := {
	&"accept": JOY_BUTTON_A, &"back": JOY_BUTTON_B, &"x": JOY_BUTTON_X, &"y": JOY_BUTTON_Y,
	&"lb": JOY_BUTTON_LEFT_SHOULDER, &"rb": JOY_BUTTON_RIGHT_SHOULDER,
	# Im Archipel ist Ansicht/Create die Pause, Menü/Options die Erklärung.
	&"start": JOY_BUTTON_BACK, &"explain": JOY_BUTTON_START, &"volk": JOY_BUTTON_RIGHT_STICK,
	&"up": JOY_BUTTON_DPAD_UP, &"down": JOY_BUTTON_DPAD_DOWN, &"left": JOY_BUTTON_DPAD_LEFT, &"right": JOY_BUTTON_DPAD_RIGHT,
}

var passed := 0
var failed := 0
var _main: Node
var _saves := ""
## Lauf: Name, Geräte der Menschen (Sitzreihenfolge), Geräteart je Gerät.
var _name := ""
var _devices: Array = []
var _planner: ABot
## Laufende Handlung eines Menschen (siehe _plan).
var _cur := {}
var _steps := 0
var _flip := 0
## Einmalige Prüfungen je Lauf: Name -> erledigt.
var _done := {}
## Befunde: Text -> Anzahl.
var _bad := {}
var _offers := 0
var _actions := {}
## --verbose: Fortschritt alle 1000 Bilder.
var _verbose := false
## Beginn des laufenden Laufs (ms), für die Dauer je Lauf in der Ausgabe.
var _t0 := 0
var _script_log = preload("res://tests/error_log.gd").new()


func _ready() -> void:
	preload("res://tests/error_log.gd").add(_script_log)
	_run.call_deferred()


func _run() -> void:
	MainMenu.online_enabled = false
	_saves = TestSaves.isolate("archipel_input_saves")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a == "--verbose":
			_verbose = true
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
	if only != "keys":
		await _variant("Controller", [0, 1], {0: "xbox", 1: "playstation"})
	if only != "pads":
		await _variant("Tastatur", [KB], {})
	InputRouter._kinds.clear()
	Engine.time_scale = 1.0
	TestSaves.clear(_saves)
	var errs: Array = _script_log.take().filter(func(l: String) -> bool: return l.begins_with("SCRIPT ERROR"))
	check(errs.is_empty(), "keine Skriptfehler: %s" % str(errs.slice(0, 3)))
	print("ARCHIPEL_INPUT_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	preload("res://tests/error_log.gd").release_all()
	get_tree().quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - FEHLER [%s]: %s" % [_name, msg])
	return cond


## Befund sammeln (einmal je Text gemeldet, am Ende geprüft).
func bad(text: String) -> void:
	_bad[text] = int(_bad.get(text, 0)) + 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ---------------------------------------------------------------- Eingaben

func _kind(device: int) -> String:
	return "keyboard" if device == KB else InputRouter.device_kind(device)


## Ereignisse eines Befehls am Gerät (gedrückt oder losgelassen). Tastatur wechselt zwischen Haupt- und Nebentaste.
func _events(device: int, cmd: StringName, down: bool) -> Array:
	if device == KB:
		var list: Array = KEYS.get(cmd, [])
		if list.is_empty():
			push_error("keine Taste für %s" % cmd)
			return []
		var e := InputEventKey.new()
		e.physical_keycode = list[_flip % list.size()]
		e.keycode = e.physical_keycode
		e.pressed = down
		return [e]
	if cmd == &"lt" or cmd == &"rt":
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = JOY_AXIS_TRIGGER_LEFT if cmd == &"lt" else JOY_AXIS_TRIGGER_RIGHT
		m.axis_value = 1.0 if down else 0.0
		return [m]
	if not BUTTONS.has(cmd):
		push_error("kein Knopf für %s" % cmd)
		return []
	var b := InputEventJoypadButton.new()
	b.device = device
	b.button_index = BUTTONS[cmd]
	b.pressed = down
	return [b]


func press(device: int, cmd: StringName) -> void:
	_flip += 1
	for e in _events(device, cmd, true):
		get_viewport().push_input(e)
	for e in _events(device, cmd, false):
		get_viewport().push_input(e)


## Linker Stick in Richtung dir (Bildschirm: x rechts, y unten), danach zurück in die Mitte.
func stick(device: int, dir: Vector2) -> void:
	for pair in [[JOY_AXIS_LEFT_X, dir.x], [JOY_AXIS_LEFT_Y, dir.y], [JOY_AXIS_LEFT_X, 0.0], [JOY_AXIS_LEFT_Y, 0.0]]:
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = pair[0]
		m.axis_value = pair[1]
		get_viewport().push_input(m)


# ---------------------------------------------------------------- Ablauf eines Laufs

func _variant(name: String, devices: Array, kinds: Dictionary) -> void:
	_name = name
	_devices = devices
	_t0 = Time.get_ticks_msec()
	_done = {}
	_bad = {}
	_offers = 0
	_actions = {}
	_cur = {}
	InputRouter._kinds.clear()
	for d in kinds:
		InputRouter._kinds[d] = kinds[d]
	_main = load("res://scenes/main.tscn").instantiate()
	_main.settings_path = ""
	_main.saves_dir = _saves
	_main.game_seed = 4711 if devices.size() > 1 else 815
	add_child(_main)
	_planner = ABot.new(7)
	await frames(5)
	if not await _menu_new_game(devices, "archipel"):
		await _end_variant()
		return
	if not await _lobby(devices):
		await _end_variant()
		return
	if not await _wait_screen("game"):
		await _end_variant()
		return
	_slow(true)
	if not await _play(SAVE_ROUND):
		await _end_variant()
		return
	if not await _save_and_leave():
		await _end_variant()
		return
	if not await _menu_new_game([devices[-1]] + devices.slice(0, devices.size() - 1), "archipel_load"):
		await _end_variant()
		return
	if not await _assign_seats(devices):
		await _end_variant()
		return
	if not await _wait_screen("game"):
		await _end_variant()
		return
	check(_main._game.game.round_no >= SAVE_ROUND, "fortgesetzte Partie steht in Runde %d (gespeichert ab %d)" % [_main._game.game.round_no, SAVE_ROUND])
	for i in devices.size():
		check(int(_main._game.seats[i].device) == int(devices[i]), "nach dem Laden spielt Platz %d wieder an seinem Gerät (%s statt %s)" % [i, _main._game.seats[i].device, devices[i]])
	_slow(false)
	if not await _play(-1):
		await _end_variant()
		return
	await _victory()
	await _end_variant()


func _end_variant() -> void:
	for text in _bad:
		check(false, "%s (%d×)" % [text, _bad[text]])
	if _bad.is_empty():
		check(true, "keine Befunde")
	for k in ["zoom", "volk", "explain", "history", "pause", "offer", "craft", "trade", "storm", "monument"]:
		if k == "offer" and _devices.size() < 2:
			continue
		check(_done.has(k) or _actions.has(k), "einmal geprüft: %s" % k)
	print("  %s: Handlungen %s, Angebote %d, %.1f s" % [_name, str(_actions), _offers, (Time.get_ticks_msec() - _t0) / 1000.0])
	if is_instance_valid(_main):
		_main.queue_free()
	_main = null
	await frames(3)


func _wait_screen(screen: String, cap := 600) -> bool:
	if _verbose:
		print("  [%s] warte auf %s (ist %s)" % [_name, screen, _main.screen()])
	for i in cap:
		if _main.screen() == screen:
			return true
		await get_tree().process_frame
	return check(false, "Bildschirm „%s“ nicht erreicht (ist %s)" % [screen, _main.screen()])


func _menu() -> Node:
	var layer = _main.get("_menu_layer")
	if layer == null or not is_instance_valid(layer) or layer.get_child_count() == 0:
		return null
	return layer.get_child(0)


## Hauptmenü -> „Neues Spiel“ -> Tafel (Modus, Controller, Spieler) -> Weiter. Bedient vom ersten Gerät.
func _menu_new_game(devices: Array, mode: String) -> bool:
	if not await _wait_screen("menu"):
		return false
	var dev: int = devices[0]
	var menu: Node = null
	for i in 120:
		menu = _menu()
		if menu != null and menu.page in ["main", "welcome"]:
			break
		await get_tree().process_frame
	if not check(menu != null, "Hauptmenü bedienbar"):
		return false
	for i in STEP_CAP:
		await frames(2)
		if menu.page == "new":
			break
		if menu.page == "welcome":
			var w = menu._widget
			if str(w.current().get("id", "")) == "new":
				press(dev, &"accept")
			else:
				press(dev, &"down")
		elif menu.page == "mode":
			# Modus-Karten: jede außer „Aufbau“ führt zur Tafel (den Modus stellt die Tafel unten ein).
			press(dev, &"left" if str(menu._widget.current()) == "aufbau" else &"accept")
		elif menu.page == "main":
			if str(menu._items[menu._index].id) == "new":
				press(dev, &"accept")
			else:
				press(dev, &"up")
	if not check(menu.page == "new", "„Neues Spiel“ per %s erreicht (Seite %s)" % [_kind(dev), menu.page]):
		return false
	var setup = menu._widget
	var want := {"mode": mode, "controllers": devices.size(), "players": devices.size()}
	for row in ["mode", "controllers", "players"]:
		if row != "mode" and mode != "archipel":
			continue
		for i in STEP_CAP:
			if setup.current_row() == row:
				break
			press(dev, &"up")
			await frames(1)
		var have = func(): return setup.mode if row == "mode" else int(setup.values[row])
		for i in STEP_CAP:
			if str(have.call()) == str(want[row]):
				break
			press(dev, &"right")
			await frames(1)
		check(str(have.call()) == str(want[row]), "Tafel: %s = %s per Eingabe (ist %s)" % [row, want[row], have.call()])
	for i in STEP_CAP:
		if setup.current_row() == "start":
			break
		press(dev, &"down")
		await frames(1)
	press(dev, &"accept")
	await frames(4)
	return true


## Lobby: das erste Gerät ist beigetreten, die übrigen treten mit A bei; jeder meldet sich bereit, Start beginnt.
func _lobby(devices: Array) -> bool:
	if not await _wait_screen("lobby"):
		return false
	await frames(5)
	var lobby = _main._lobby_layer.get_child(0)
	check(lobby.archipel, "Lobby im Archipel")
	for d in devices.slice(1):
		press(d, &"accept")
		await frames(2)
	for d in devices:
		press(d, &"accept")
		await frames(2)
	if devices.size() == 1:
		# Ein Mensch: der Computer füllt auf.
		pass
	for i in 200:
		if _main.screen() == "game":
			return true
		if i % 20 == 0:
			press(devices[0], &"start")
		await get_tree().process_frame
	return check(false, "Lobby startet die Partie nicht per %s" % _kind(devices[0]))


## Geladene Partie mit mehreren Menschen: jedes Gerät nimmt mit A seinen alten Platz (Platzwahl wie klassisch).
func _assign_seats(devices: Array) -> bool:
	for i in 60:
		if _main.screen() == "game":
			break
		var layer = _main.get("_lobby_layer")
		var assign = layer.get_child(0) if layer != null and is_instance_valid(layer) and layer.get_child_count() > 0 else null
		if assign != null and assign.get_script() == SeatAssign:
			for k in devices.size():
				var d: int = devices[k]
				# Erstes freies Volk nehmen, mit ⯇ ⯈ zum eigenen Platz, A bestätigt.
				press(d, &"accept")
				await frames(2)
				for n in 6:
					var mine: Array = assign._mine(d)
					if not mine.is_empty() and int(mine[-1]) == k:
						break
					press(d, &"right")
					await frames(1)
				press(d, &"accept")
				await frames(2)
			break
		await get_tree().process_frame
	return true


## Mit (slow) oder ohne Wartezeiten spielen.
func _slow(on: bool) -> void:
	var s = _main._game
	if s == null:
		return
	if on:
		Engine.time_scale = 8.0
	else:
		Engine.time_scale = 1.0
		s.bot_delay = 0.0


# ---------------------------------------------------------------- Partie

func _seat_of(s, device: int) -> int:
	for i in s.seats.size():
		if s._is_local(i) and int(s.seats[i].device) == device:
			return i
	return -1


## Spielt, bis Runde until erreicht ist (-1: bis zur Siegtafel). false = Lauf abgebrochen.
func _play(until: int) -> bool:
	var s = _main._game
	var still := 0
	var last_sig := ""
	var frame := 0
	var slow := Engine.time_scale > 1.0
	while frame < FRAME_CAP:
		frame += 1
		await get_tree().process_frame
		if _verbose and frame % 1000 == 0:
			print("  [%s] Bild %d: Runde %d, Ansicht %s, Handlung %s, %d ms" % [_name, frame, s.game.round_no, s.mode, str(_cur.get("what", "")), Time.get_ticks_msec()])
		if _main.screen() != "game" or _main._game != s:
			return check(false, "Partie unerwartet verlassen (Bildschirm %s)" % _main.screen())
		if s.game == null:
			continue
		if until > 0 and s.game.round_no >= until and s.mode == "main" and s.pause_menu == null:
			if not _cur.is_empty() and _cur.get("left", false):
				_verify(s)
			_cur = {}
			return true
		if until > 0 and s.mode == "over":
			return check(false, "Partie schon vor Runde %d entschieden (Runde %d, Handlungen %s)" % [until, s.game.round_no, str(_actions)])
		if until < 0 and s.mode == "over" and is_instance_valid(s._victory):
			return true
		if slow and s.game.round_no > SLOW_ROUNDS:
			slow = false
			_slow(false)
		var p: int = s._acting()
		var human: bool = s._is_local(p)
		var sig := "%d|%d|%s|%d|%s|%s" % [s.game.turn, s.game.phase, s.mode, p, str(s.game.players[p].stock), str(_cur.get("step", ""))]
		if sig == last_sig and human and not s.mode in ["dice", "yield", "over", "bot"]:
			still += 1
			if still > STALL_FRAMES:
				return check(false, "Bedienung hängt: %s, Handlung %s" % [sig, str(_cur)])
		else:
			still = 0
			last_sig = sig
		if s.pause_menu != null or not human:
			continue
		var dev := int(s.seats[p].device)
		_observe(s, dev)
		await _act(s, p, dev)
	return check(false, "Partie nach %d Bildern nicht fertig (Runde %d, Ansicht %s)" % [frame, s.game.round_no, s.mode])


## Prüft den Halt eines Menschen: etwas angewählt, Tastenzeile bekannt, Tastenbilder seines Geräts.
func _observe(s, dev: int) -> void:
	var kind := _kind(dev)
	match s.mode:
		"main":
			if not (s.bar.visible and s.bar.current() != ""):
				bad("Leiste ohne Auswahl")
		"pick":
			if int(s._sel) < 0 and not s._pick_ids.is_empty():
				bad("Kartenwahl ohne angewähltes Ziel (%s)" % s._pick_kind)
		"trade":
			if s.trade.panel == null or not s.trade.panel.is_visible_in_tree():
				bad("Handelsfenster nicht sichtbar")
			elif s.trade.panel.kind != kind:
				bad("Handelsfenster zeigt Tasten von %s statt %s" % [s.trade.panel.kind, kind])
		"craft":
			if not s.workbench.is_open():
				bad("Werkbank nicht offen")
	if s.mode in ["main", "pick", "slot", "roll", "yield", "summary"]:
		var base: String = s.hud.base._hint_base
		if s.hud.base._hint_kind != kind:
			bad("Tastenzeile (%s) zeigt %s statt %s" % [s.mode, s.hud.base._hint_kind, kind])
		for part in ControllerType.hint_pairs(base):
			var t: String = part.text
			var colon := t.find(": ")
			if part.keys.is_empty() and colon > 0 and colon <= 12:
				bad("Tastenzeile (%s): unbekannte Taste „%s“" % [s.mode, t.substr(0, colon)])
	# Alle sichtbaren Tastenbilder: Gerät des Gefragten (eine Angebotstafel zeigt das Gerät des Empfängers).
	if Engine.get_process_frames() % 7 == 0:
		var seen := {}
		_glyph_kinds(s, seen)
		var ok := [kind]
		if s.mode == "offer":
			# Angebot: Tafel mit den Tasten des Gefragten, Tastenzeile mit denen des Anbieters (Zurückziehen).
			ok.append(_kind(int(s.seats[s.game.current].device)))
		for k in seen:
			if not k in ok:
				bad("Tastenbild für %s statt %s (%s: %s)" % [k, kind, s.mode, seen[k]])


func _glyph_kinds(n: Node, out: Dictionary) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n.get_script() == ButtonGlyph:
		out[str(n.kind)] = str(n.cmd)
	for c in n.get_children():
		_glyph_kinds(c, out)


## Ein Schritt des Menschen am Zug (bzw. des Gefragten).
func _act(s, p: int, dev: int) -> void:
	match s.mode:
		"cover", "summary", "yield", "help":
			press(dev, &"accept")
		"roll":
			await _extras(s, dev)
			if s.mode == "roll" and s.pause_menu == null:
				press(dev, &"accept")
		"offer":
			# Der gefragte Mensch antwortet mit seinem eigenen Gerät.
			var yes: bool = AGame.covers(s.game.players[p].stock, s.trade._offer.get("want", AGame.empty()))
			press(dev, &"accept" if yes else &"back")
			_done["offer"] = true
		"main":
			if _cur.is_empty() or _cur.get("left", false):
				if not _cur.is_empty():
					_verify(s)
				await _extras(s, dev)
				if s.mode != "main" or s.pause_menu != null:
					return
				_cur = _plan(s)
				_steps = 0
			_main_step(s, dev)
		"pick":
			if _cur.is_empty() or not _cur.has("pick"):
				_cur = _plan(s)
				_steps = 0
				_cur["left"] = true
			_pick_step(s, dev)
		"slot":
			_slot_step(s, dev)
		"craft":
			_craft_step(s, dev)
		"trade":
			_trade_step(s, dev)
		"list":
			press(dev, &"back")


## Was der Computer an Stelle des Menschen täte, als Handlung für die Eingabe.
func _plan(s) -> Dictionary:
	var g: AGame = s.game
	var copy = Thinker._copy_of(g, null)
	copy.rec.clear()
	_planner.step(copy)
	if copy.rec.is_empty():
		return {"tile": "end", "what": "end"}
	var a: Array = copy.rec[0]
	var args: Array = a[1]
	var st := {"what": str(a[0]), "before": _state_sig(g)}
	match str(a[0]):
		"end_turn":
			st["tile"] = "end"
		"build_monument":
			st["tile"] = "monument"
		"extra_build":
			st["x"] = true
		"build_road":
			st.merge({"tile": "road", "pick": int(args[1])})
		"build_village":
			st.merge({"tile": "village", "pick": int(args[1])})
		"build_harbor":
			st.merge({"tile": "harbor", "pick": int(args[1])})
		"build_sealane":
			st.merge({"tile": "sealane", "pick": int(args[2])})
		"build_post":
			var hexes: Dictionary = s.builder.post_hexes()
			var hx := -1
			for h in hexes:
				if int(hexes[h]) == int(args[1]):
					hx = int(h)
			st.merge({"tile": "post", "pick": hx})
		"upgrade":
			st.merge({"tile": "upgrade", "pick": int(args[1])})
			if int(args[2]) != AGame.CENTER_SLOT:
				st["slot_wanted"] = int(args[2])
		"build_workshop":
			st.merge({"tile": "work", "slot": int(args[2])})
		"craft":
			st.merge({"tile": "craft", "ware": int(args[3])})
		"bank_trade":
			var merchant: bool = (args.size() < 4 or bool(args[3])) and g.merchant_left > 0
			st.merge({"trade": true, "give": int(args[1]), "get": int(args[2]), "to": TradePanel.TRADER if merchant else TradePanel.BANK})
		"move_storm":
			st.merge({"pick": int(args[0])})
		_:
			st["tile"] = "end"
	# Ab und zu statt einer Handlung ein Angebot an den anderen Menschen (nur am Sofa).
	if _offers < 3 and st.what != "build_monument" and g.round_no >= 3 and g.phase == AGame.Phase.MAIN and _devices.size() > 1 \
			and (g.round_no + g.current) % 3 == 0 and not _done.has("offer_round_%d" % g.round_no):
		var offer := _offer_plan(s)
		if not offer.is_empty():
			_done["offer_round_%d" % g.round_no] = true
			_offers += 1
			return offer
	return st


func _state_sig(g: AGame) -> String:
	return str(str(g.to_dict()).hash())


## Angebot an den anderen Menschen: 1 Rohstoff, den ich habe, gegen 1, den er hat.
func _offer_plan(s) -> Dictionary:
	var g: AGame = s.game
	var me := g.current
	for o in g.players.size():
		if o == me or not s._is_local(o):
			continue
		for give in AGame.RAW:
			for want in AGame.RAW:
				if give != want and int(g.players[me].stock[give]) > 0 and int(g.players[o].stock[want]) > 0 and s.game.room_for(me, want) > 0:
					return {"trade": true, "offer": true, "to": o, "give": give, "get": want, "what": "offer", "before": _state_sig(g)}
	return {}


## Hat die letzte Handlung per Eingabe etwas bewirkt?
func _verify(s) -> void:
	var what := str(_cur.get("what", ""))
	_actions[what] = int(_actions.get(what, 0)) + 1
	if what in ["end_turn", "move_storm", "offer"]:
		return
	if _state_sig(s.game) == str(_cur.before):
		bad("Handlung „%s“ per Eingabe ohne Wirkung" % what)


func _main_step(s, dev: int) -> void:
	_steps += 1
	if _steps > STEP_CAP:
		bad("Leiste: „%s“ nicht erreichbar" % str(_cur.get("tile", _cur.get("what", ""))))
		_cur = {"tile": "end", "what": "end_turn", "before": ""}
		_steps = 0
		return
	if _cur.get("x", false):
		_cur["left"] = true
		_actions["extra"] = int(_actions.get("extra", 0)) + 1
		press(dev, &"x")
		return
	if _cur.get("trade", false):
		# Handeln: Schnelltaste LT (Tastatur H) oder über die Kachel.
		if _flip % 2 == 0:
			press(dev, &"lt")
			_cur["left"] = true
			return
		_cur["tile"] = "trade"
	var tile := str(_cur.get("tile", "end"))
	if tile == "end" and s.bar.current() != "end" and _flip % 3 == 0:
		press(dev, &"rt")
		return
	if s.bar.current() != tile:
		var ids: Array = s.bar.items.map(func(it): return str(it.id))
		var at: int = ids.find(tile)
		if at < 0:
			bad("Leiste ohne Kachel „%s“" % tile)
			_cur = {"tile": "end", "what": "end_turn", "before": ""}
			return
		var d: int = posmod(at - int(s.bar.index), ids.size())
		press(dev, &"right" if d <= ids.size() / 2 else &"left")
		return
	if not bool(s.bar.item().get("enabled", true)):
		bad("Kachel „%s“ gesperrt, obwohl der Computer sie nutzen würde" % tile)
		_cur = {"tile": "end", "what": "end_turn", "before": ""}
		return
	_cur["left"] = true
	press(dev, &"accept")


func _pick_step(s, dev: int) -> void:
	var target := int(_cur.get("pick", -1))
	if s.game.phase == AGame.Phase.STORM:
		_done["storm"] = true
	if str(_cur.get("tile", "")) == "sealane" and s._pick_kind == "hex":
		# Erster Seeweg: erst die Insel (ihr Feld), dann die Küste.
		_done["sea_island"] = true
		var hexes: Dictionary = s.builder.sea_island_hexes()
		var want := -1
		for h in hexes:
			if int(hexes[h]) == int(s.game.board.vertex_island[target]):
				want = int(h)
		if want >= 0 and s._pick_ids.has(want):
			target = want
		else:
			bad("Inselwahl: Insel des Ziels %d nicht wählbar" % target)
			target = int(s._sel)
		if int(s._sel) == target:
			_steps = 0  # die Küste danach zählt neu
	if target < 0 or not s._pick_ids.has(target):
		bad("Kartenwahl: Ziel %d nicht unter den wählbaren (%s, %s)" % [target, s._pick_kind, _cur.get("what", "")])
		_cur["pick"] = int(s._sel)
		target = int(s._sel)
	if int(s._sel) == target:
		press(dev, &"accept")
		return
	_steps += 1
	if _steps > STEP_CAP:
		bad("Kartenwahl: Ziel nicht per Richtung oder X erreichbar (%s)" % s._pick_kind)
		_cur["pick"] = int(s._sel)
		return
	if _steps > STEP_CAP / 2:
		# Richtung kommt nicht hin: X geht der Reihe nach durch alle Ziele.
		_done["pick_x"] = true
		press(dev, &"x")
		return
	var v: Vector2 = s.view.nav_pos(s._pick_kind, target) - s.view.nav_pos(s._pick_kind, int(s._sel))
	if dev != KB and _flip % 2 == 0:
		stick(dev, v.normalized())
		_flip += 1
		return
	var cmd: StringName
	if absf(v.x) > absf(v.y):
		cmd = &"right" if v.x > 0 else &"left"
	else:
		cmd = &"down" if v.y > 0 else &"up"
	press(dev, cmd)


func _slot_step(s, dev: int) -> void:
	var target := int(_cur.get("slot", -1))
	if not s._slot_ids.has(target):
		bad("Bauplatz %d nicht wählbar" % target)
		press(dev, &"back")
		_cur = {}
		return
	if int(s._slot_ids[s._slot_i]) == target:
		press(dev, &"accept")
	else:
		press(dev, &"right")


func _craft_step(s, dev: int) -> void:
	var wb = s.workbench
	_done["craft"] = true
	if _cur.get("crafted", false) or not _cur.has("ware"):
		press(dev, &"back")
		return
	var ware := int(_cur.ware)
	if int(wb.focus) != ware:
		press(dev, &"right")
		return
	_cur["crafted"] = true
	press(dev, &"accept")


func _trade_step(s, dev: int) -> void:
	var panel = s.trade.panel
	if panel == null:
		return
	_done["trade"] = true
	if not _cur.get("trade", false) or _cur.get("traded", false):
		press(dev, &"back")
		return
	_steps += 1
	if _steps > STEP_CAP:
		bad("Handel: Tausch %s nicht einstellbar (Ziel %d, net %s)" % [_cur.get("what", ""), panel.target, str(panel.net)])
		_cur["traded"] = true
		return
	var to := int(_cur.to)
	if int(panel.target) != to:
		press(dev, &"rb")
		return
	var give := int(_cur.give)
	var want := int(_cur.get)
	var net: Array = panel.net
	if int(net[want]) < 1:
		_cursor(panel, dev, panel._index_of(want, true))
		return
	if int(net[give]) >= 0 or (panel._is_shop(to) and panel._given_good() != give):
		_cursor(panel, dev, panel._index_of(give, false))
		return
	_cur["traded"] = true
	press(dev, &"accept")


## Cursor des Handelsfensters auf Stelle i, dort einmal „mehr“.
func _cursor(panel, dev: int, i: int) -> void:
	if int(panel.index) == i:
		press(dev, &"up")
		return
	var n: int = panel._goods * 2
	var d := posmod(i - int(panel.index), n)
	press(dev, &"right" if d <= n / 2 else &"left")


# ---------------------------------------------------------------- Einmalige Prüfungen

## Am Zugbeginn (Würfeln) bzw. an der Leiste: Zoom, Volkskarte, Erklärung, Verlauf und Pausemenü per Eingabe.
func _extras(s, dev: int) -> void:
	if s.game.round_no < 2:
		return
	if not _done.has("zoom"):
		_done["zoom"] = true
		var z: float = s.view.zoom()
		press(dev, &"rb")
		await frames(2)
		check(s.view.zoom() < z, "RB/E zoomt heran")
		z = s.view.zoom()
		press(dev, &"lb")
		await frames(2)
		check(s.view.zoom() > z and s.view.zoom() < 1.0, "LB/Q kurz zoomt nur einen Schritt weg")
		# LB/Q halten: Gesamtansicht (wie im klassischen Spiel).
		s.view.zoom_by(-1.0)
		for e in _events(dev, &"lb", true):
			get_viewport().push_input(e)
		var home: float = s.view.default_zoom(s.view._board.radius if s.view._board != null else 2)
		var until := Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			if is_equal_approx(s.view.zoom(), home) and s.view.pan() == Vector3.ZERO:
				break
		for e in _events(dev, &"lb", false):
			get_viewport().push_input(e)
		check(is_equal_approx(s.view.zoom(), home) and s.view.pan() == Vector3.ZERO, "LB/Q halten: Gesamtansicht (%s)" % _kind(dev))
		return
	if not _done.has("volk") and s.mode == "main":
		_done["volk"] = true
		press(dev, &"volk")
		await frames(2)
		check(s.volk.is_open(), "Volkskarte öffnet per %s (%s)" % [ControllerType.volk_label(_kind(dev)), _kind(dev)])
		press(dev, &"volk")
		await frames(2)
		check(not s.volk.is_open(), "Volkskarte schließt per %s" % ControllerType.volk_label(_kind(dev)))
		return
	if not _done.has("explain") and s.mode == "main":
		_done["explain"] = true
		press(dev, &"explain")
		await frames(2)
		var open: bool = s.explain.is_open()
		check(open, "Erklärung öffnet per %s (%s)" % [ControllerType.explain_label(_kind(dev)), _kind(dev)])
		if s.pause_menu != null:
			s.close_pause()
		press(dev, &"back")
		await frames(2)
		check(not s.explain.is_open(), "Erklärung schließt mit Zurück")
		return
	if not _done.has("history") and s.mode == "main":
		_done["history"] = true
		if dev == KB:
			press(dev, &"history")
		else:
			# Am Controller über das Pausemenü.
			press(dev, &"start")
			await frames(2)
			if check(s.pause_menu != null, "Pause per %s" % ControllerType.start_label(_kind(dev))):
				await _menu_pick(s.pause_menu._widget, dev, "history")
		await frames(2)
		check(s.hud.base.is_history_open(), "Verlauf öffnet (%s)" % _kind(dev))
		press(dev, &"down")
		press(dev, &"back")
		await frames(2)
		check(not s.hud.base.is_history_open(), "Verlauf schließt mit Zurück")
		return
	if not _done.has("pause") and s.mode == "main":
		_done["pause"] = true
		press(dev, &"esc" if dev == KB else &"start")
		await frames(2)
		if not check(s.pause_menu != null, "Pause per %s" % ("Esc" if dev == KB else ControllerType.start_label(_kind(dev)))):
			return
		await _menu_pick(s.pause_menu._widget, dev, "rules")
		await frames(2)
		check(s.pause_menu.page == "rules", "Regeln kurz per Eingabe")
		press(dev, &"accept")
		await frames(2)
		await _menu_pick(s.pause_menu._widget, dev, "options")
		await frames(2)
		check(s.pause_menu.page == "options", "Optionen per Eingabe")
		press(dev, &"down")
		press(dev, &"back")
		await frames(2)
		check(s.pause_menu.page == "main", "Optionen schließen mit Zurück")
		await _menu_pick(s.pause_menu._widget, dev, "resume")
		await frames(2)
		check(s.pause_menu == null, "Weiter schließt die Pause")
		return


## Menüliste: mit Hoch/Runter auf Eintrag id, dann A.
func _menu_pick(m, dev: int, id: String) -> bool:
	for i in STEP_CAP:
		if not is_instance_valid(m):
			return false
		if str(m.current().get("id", "")) == id:
			press(dev, &"accept")
			return true
		press(dev, &"down")
		await frames(1)
	return check(false, "Menüeintrag „%s“ nicht erreichbar" % id)


## Pause -> Speichern -> Zurück zum Hauptmenü (Sicherheitsfrage: Ja).
func _save_and_leave() -> bool:
	var s = _main._game
	var dev: int = int(s.seats[s.game.current].device)
	press(dev, &"esc" if dev == KB else &"start")
	await frames(2)
	if not check(s.pause_menu != null, "Pause zum Speichern"):
		return false
	await _menu_pick(s.pause_menu._widget, dev, "save")
	await frames(3)
	check(s.pause_menu != null and s.pause_menu._saved_text.begins_with("Gespeichert"), "Speichern per Eingabe: %s" % (s.pause_menu._saved_text if s.pause_menu != null else "-"))
	await _menu_pick(s.pause_menu._widget, dev, "quit")
	await frames(2)
	check(s.pause_menu.page == "confirm", "Sicherheitsfrage vor dem Verlassen")
	await _menu_pick(s.pause_menu._widget, dev, "yes")
	return await _wait_screen("menu")


func _victory() -> void:
	var s = _main._game
	check(s.mode == "over" and is_instance_valid(s._victory), "Siegtafel erreicht")
	var winner: int = s.game.winner
	_actions["monument"] = 1 if winner >= 0 else 0
	var dev := -99
	for i in s.seats.size():
		if s._is_local(i):
			dev = int(s.seats[i].device)
	var kind := _kind(dev)
	var seen := {}
	_glyph_kinds(s, seen)
	for k in seen:
		check(k in _devices.map(func(d): return _kind(d)), "Siegtafel: Tastenbild für %s" % k)
	# Links/Rechts zu „Hauptmenü“, A.
	for i in STEP_CAP:
		if str(s._victory.focused_id()) == "menu":
			break
		press(dev, &"right")
		await frames(1)
	press(dev, &"accept")
	check(await _wait_screen("menu"), "Siegtafel -> Hauptmenü per %s" % kind)
