extends Node
## Probespieler für den Archipel: spielt vom Hauptmenü bis zur Siegtafel eine ganze Partie, jeder Schritt als echte
## Eingabe (Input.parse_input_event), nie über Regelaufrufe. Was zu tun ist, überlegt die Computer-Logik auf einer
## Kopie der Partie; hier wird nur bedient. Nebenbei: Menüs, Hilfe, Erklärung, Verlauf, Handel, Speichern und Laden
## mitten in Seewegen, dazu Wächter für Hänger, stehen gebliebene Bänder und Ruckler.
## Start (mit Fenster für Bilder; mit --headless ohne Bilder):
##   Godot --audio-driver Dummy --screen 1 --path . --resolution 1280x720 res://tools/probe_partie.tscn --
##     --geraet=ps5|xbox|maus|tasten --out=<ordner> [--menschen=1] [--plaetze=4] [--volk=0..3] [--seed=N]
##     [--lang=en] [--text=130] [--tempo=3] [--runden=N]
##     [--online=host [--gast-geraet=ps5] [--abriss=ZUG]]  (Gast als zweites Fenster, seine Ausgabe in <out>/gast.log)
## Ausgabe: „PROBE OK …“ oder „PROBE FEHLER …“, davor je Befund eine Zeile.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const Settings = preload("res://scripts/core/settings.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const TradePanel = preload("res://scripts/ui/trade_panel.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const ErrorLog = preload("res://tests/error_log.gd")
const DIRS := {&"up": Vector2.UP, &"down": Vector2.DOWN, &"left": Vector2.LEFT, &"right": Vector2.RIGHT}
const KEYS := {&"up": KEY_UP, &"down": KEY_DOWN, &"left": KEY_LEFT, &"right": KEY_RIGHT, &"accept": KEY_ENTER, &"back": KEY_BACKSPACE,
	&"x": KEY_X, &"y": KEY_Y, &"lb": KEY_Q, &"rb": KEY_E, &"lt": KEY_H, &"rt": KEY_N, &"start": KEY_TAB, &"info": KEY_I, &"help": KEY_F1,
	&"history": KEY_V, &"esc": KEY_ESCAPE}
const PADS := {&"up": JOY_BUTTON_DPAD_UP, &"down": JOY_BUTTON_DPAD_DOWN, &"left": JOY_BUTTON_DPAD_LEFT, &"right": JOY_BUTTON_DPAD_RIGHT,
	&"accept": JOY_BUTTON_A, &"back": JOY_BUTTON_B, &"x": JOY_BUTTON_X, &"y": JOY_BUTTON_Y, &"lb": JOY_BUTTON_LEFT_SHOULDER,
	&"rb": JOY_BUTTON_RIGHT_SHOULDER, &"start": JOY_BUTTON_BACK, &"info": JOY_BUTTON_START, &"help": JOY_BUTTON_Y}

var dev := "ps5"
var out := "user://probe"
var humans := 1
var places := 4
var people := 0
var seed_value := 5
var lang := "de"
var text := 100
var tempo := 3.0
var max_rounds := 60
var tag := ""
## "" = am Tisch, "host" = online hosten und den Gast als zweite Instanz starten, "gast" = mit code beitreten.
var online := ""
var code := ""
var guest_dev := "ps5"
## Gast: ab diesem Zug reißt im eigenen Zug einmal die Verbindung (0 = nie).
var cut_turn := 0
var main
var gs
var plan := {}
var presses := 0
var errors: Array = []
var _saves := ""
var _shots := {}
var _hints := {}
var _done := {}
var _turn := -1
var _in_turn := 0
var _sig := ""
var _sig_at := 0
var _band_since := {}
var _slow: Array = []
var _last_us := 0
var _busy := false
## Eigene Rechenzeit des Probespielers (Überlegen, Bilder speichern): zählt nicht als Ruckler des Spiels.
var _own_us := 0
var _offers := 0
var _loaded := 0
## Skriptfehler und Warnungen der Engine zählen als Befund (sonst stand „PROBE OK“ trotz Abbruch im Menü).
var _log := ErrorLog.new()


func _ready() -> void:
	OS.add_logger(_log)
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--geraet": dev = v
			"--out": out = v
			"--menschen": humans = int(v)
			"--plaetze": places = int(v)
			"--volk": people = int(v)
			"--seed": seed_value = int(v)
			"--lang": lang = v
			"--text": text = int(v)
			"--tempo": tempo = float(v)
			"--runden": max_rounds = int(v)
			"--online": online = v
			"--code": code = v
			"--gast-geraet": guest_dev = v
			"--abriss": cut_turn = int(v)
	# Das Fenster nimmt nie den Fokus: Wer am Rechner tippt, tippt nicht in die Probepartie.
	get_window().unfocusable = true
	DirAccess.make_dir_recursive_absolute(out)
	tag = "%s_%dp_%s%s" % [dev, humans, lang, "" if text == 100 else "_%d" % text]
	if online != "":
		tag = "online_%s_%s_%s" % [online, dev, lang]
		OnlineSession.internet_enabled = false
		OnlineSession.bind_address = "127.0.0.1"
	if dev in ["ps5", "xbox"]:
		InputRouter._kinds[0] = "playstation" if dev == "ps5" else "xbox"
	_saves = TestSaves.isolate("probe_" + tag)
	_run.call_deferred()


# ---------------------------------------------------------------- Eingaben

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Wartet Spielsekunden.
func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _win(pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * pos


func move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _win(pos)
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func click(pos: Vector2, button := MOUSE_BUTTON_LEFT, hold := 0.0) -> void:
	move(pos)
	await frames(2)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.position = _win(pos)
		ev.global_position = ev.position
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(1)
		if down and hold > 0.0:
			await secs(hold)
	presses += 1
	await frames(3)


func wheel(up: bool) -> void:
	await click(Vector2(700, 330), MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN)


## Taste oder Knopf des Geräts; hold in Spielsekunden.
func press(cmd: StringName, hold := 0.0) -> void:
	for down in [true, false]:
		var ev: InputEvent
		if dev in ["ps5", "xbox"]:
			if cmd in [&"lt", &"rt"]:
				ev = InputEventJoypadMotion.new()
				ev.axis = JOY_AXIS_TRIGGER_LEFT if cmd == &"lt" else JOY_AXIS_TRIGGER_RIGHT
				ev.axis_value = 1.0 if down else 0.0
			else:
				ev = InputEventJoypadButton.new()
				ev.button_index = PADS[cmd]
				ev.pressed = down
			ev.device = 0
		else:
			ev = InputEventKey.new()
			ev.physical_keycode = KEYS[cmd]
			ev.keycode = KEYS[cmd]
			ev.pressed = down
		Input.parse_input_event(ev)
		await frames(1)
		if down and hold > 0.0:
			await secs(hold)
	presses += 1
	await frames(2)


func mouse() -> bool:
	return dev == "maus"


func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


## Bestätigen, wo ein Klick irgendwo genügt.
func confirm() -> void:
	if mouse():
		await click(Vector2(700, 250))
	else:
		await press(&"accept")


func back() -> void:
	if mouse():
		await click(Vector2(700, 60), MOUSE_BUTTON_RIGHT)
	else:
		await press(&"back")


# ---------------------------------------------------------------- Befunde und Bilder

func shot(name: String, limit := 1) -> void:
	var n := int(_shots.get(name, 0))
	if n >= limit:
		return
	_shots[name] = n + 1
	# Ohne Fenster (--headless, z. B. Dauertest bei schlafendem Zweitbildschirm) gibt es kein Bild zu speichern.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var t := Time.get_ticks_usec()
	get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%s%s.jpg" % [tag, name, "" if n == 0 else "_%d" % n]), 0.9)
	_own_us += Time.get_ticks_usec() - t


func fail(msg: String) -> void:
	errors.append(msg)
	print("PROBE Befund: ", msg)
	if errors.size() < 30:
		await shot("befund_%d" % errors.size())


func g() -> AGame:
	return gs.game


func me() -> int:
	return gs._acting()


## Läuft jedes Bild mit: Ruckler, stehen gebliebene Bänder, gezeigte Tastenhinweise.
func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_us - _own_us) / 1000.0
	_last_us = now
	_own_us = 0
	if gs == null or not is_instance_valid(gs) or gs.game == null or gs.hud == null:
		return
	if ms > 120.0 and not _busy:
		_slow.append([int(ms), gs.mode, g().turn, g().current])
	var base = gs.hud.base
	for key in ["_cue", "_banner", "_turn_band", "_summary", "_dice_call"]:
		var c = base.get(key)
		var on: bool = c is CanvasItem and is_instance_valid(c) and c.is_visible_in_tree() and c.modulate.a > 0.05
		_band_since[key] = float(_band_since.get(key, 0.0)) + delta if on else 0.0
		if key in ["_cue", "_banner", "_turn_band"] and _band_since[key] > 9.0 and gs.mode != "pick" and not gs.is_paused():
			_band_since[key] = -60.0
			fail("Band %s steht seit 9 s (mode %s, Zug %d)" % [key, gs.mode, g().turn])


## Alles, was unten als Tastenhinweis steht, je Zustand einmal in die Ausgabe.
func note_hints() -> void:
	var parts: Array = []
	_collect_text(gs.hud, parts)
	var key := "%s|%s" % [gs.mode, gs.pause_menu.page if gs.is_paused() else ""]
	if _hints.has(key):
		return
	_hints[key] = true
	print("PROBE Texte [%s]: %s" % [key, " | ".join(parts).left(600)])


func _collect_text(n: Node, parts: Array) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is Label and n.text.strip_edges() != "":
		parts.append(n.text.replace("\n", " "))
	for c in n.get_children():
		_collect_text(c, parts)


# ---------------------------------------------------------------- Ablauf

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = _saves
	main.game_seed = seed_value
	add_child(main)
	await frames(5)
	main.settings.language = lang
	main.settings.text_size = text
	load("res://scripts/ui/ui_theme.gd").text_scale = text / 100.0
	I18n.apply(lang)
	main._show_menu()
	await secs(1.0)
	var ok := false
	if online != "":
		ok = await start_online()
	else:
		ok = await start_from_menu("archipel")
	if ok:
		await play()
	_finish()


func menu():
	return main._menu_layer.get_child(0)


func lobby():
	return main._lobby_layer.get_child(0)


## Hauptmenü → Neues Spiel → Modus wählen → Lobby → Partie (bzw. gespeicherte Partie fortsetzen).
func start_from_menu(mode: String) -> bool:
	Engine.time_scale = 1.0
	var m = menu()
	var ids: Array = m._items.map(func(it): return it.id)
	if mouse():
		await click(center(m._buttons[ids.find("new")]))
	else:
		await press(&"accept")
	await secs(0.4)
	if m.page != "new":
		await fail("„Neues Spiel“ öffnet nicht (Seite %s)" % m.page)
		return false
	var t = m._widget
	await shot("menue_neues_spiel")
	var goal := {"mode": mode, "controllers": 1, "players": humans}
	for key in goal:
		if mode == "archipel_load" and key != "mode":
			continue
		for i in 8:
			if (t.mode if key == "mode" else t.values[key]) == goal[key]:
				break
			var row: int = t.rows.find(key)
			if mouse():
				var r: Rect2 = t._list.get_child(row).get_global_rect()
				await click(Vector2(r.end.x - 30.0, r.get_center().y))
			else:
				for k in 12:
					if t._index == row:
						break
					await press(&"up" if t._index > row else &"down")
				await press(&"right")
		if (t.mode if key == "mode" else t.values[key]) != goal[key]:
			await fail("„Neues Spiel“: %s lässt sich nicht auf %s stellen" % [key, goal[key]])
			return false
	await shot("menue_modus_" + mode)
	if mouse():
		await click(center(t._list.get_child(t.rows.find("start"))))
	else:
		for k in 12:
			if t.current_row() == "start":
				break
			await press(&"down")
		await press(&"accept")
	await secs(1.0)
	if main.screen() == "lobby" and not await through_lobby():
		return false
	return await game_up()


## Wartet auf die Partie und hängt sich an sie.
func game_up(tries := 900) -> bool:
	for i in tries:
		if main.screen() == "game" and main._game.hud != null:
			break
		await frames(1)
	if main.screen() != "game":
		await fail("Partie startet nicht (Bildschirm %s)" % main.screen())
		return false
	gs = main._game
	plan = {}
	gs.game.event.connect(func(_k, _d): plan = {})
	print("PROBE Partie läuft: %s" % [gs.seats.map(func(s): return "%s%s" % [s.people, " (Computer)" if s.bot else ""])])
	return true


func through_lobby() -> bool:
	var l = lobby()
	await shot("lobby_1")
	if l._seats.is_empty():
		await confirm()
	for k in people:
		if mouse():
			await click(center(l._cards[0].arrow_r))
		else:
			await press(&"right")
	for k in humans:
		if mouse():
			await click(center(l._cards[k].panel))
		else:
			await press(&"accept")
		await secs(0.3)
	if l._humans_ready() == false:
		await fail("Lobby: Mensch lässt sich nicht bereit melden")
		return false
	for k in places * 3:
		if l._seats.size() >= places:
			break
		if mouse():
			await footer(&"x")
			await secs(0.2)
			await click(center(l._cards[l._seats.size() - 1].panel))
		else:
			await press(&"x")
			await secs(0.2)
			await press(&"accept")
	await secs(0.4)
	await shot("lobby_2")
	if mouse():
		await footer(&"start")
	else:
		await press(&"start")
	await secs(1.0)
	return true


## Hauptmenü → Online spielen → hosten oder beitreten → Lobby → Partie.
func start_online() -> bool:
	await menu_pick(menu()._items.find_custom(func(it): return it.id == "online"))
	await secs(0.5)
	if menu().page != "online":
		await fail("„Online spielen“ öffnet nicht (Seite %s)" % menu().page)
		return false
	await shot("menue")
	await menu_pick(0 if online == "host" else 1)
	await secs(0.5)
	if online == "gast":
		var e = menu()._widget
		for ch in code.replace("-", ""):
			await code_key(e, ch)
		await shot("code_eingabe")
		await code_key(e, "Verbinden")
	for i in 1200:
		if main.screen() == "lobby":
			break
		await frames(1)
	if main.screen() != "lobby":
		await fail("Online-Lobby öffnet nicht")
		return false
	var l = lobby()
	await secs(1.0)
	await shot("lobby_1")
	if online == "gast":
		if l._seats.size() < 2:
			await frames(120)
		for k in people:
			await press(&"right")
			await secs(0.3)
		await press(&"accept")
		await secs(1.0)
		await shot("lobby_2")
		return await game_up(6000)
	var args: Array = ["--log-file", out.path_join("gast.log"), "--screen", "1", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"--resolution", "1280x720", "res://tools/probe_partie.tscn", "--", "--online=gast", "--code=" + main.online().code(),
		"--geraet=" + guest_dev, "--out=" + out, "--lang=" + ("en" if lang == "de" else "de"), "--tempo=%s" % tempo, "--volk=1", "--abriss=%d" % cut_turn]
	OS.create_process(OS.get_executable_path(), args)
	for i in 3000:
		if l._seats.size() == 2:
			break
		await frames(1)
	if l._seats.size() != 2:
		await fail("Gast kommt nicht in die Lobby")
		return false
	await confirm()
	for i in 8:
		if l.archipel:
			break
		await press(&"right")
		await secs(0.2)
	if not l.archipel:
		await fail("Host kann Archipel nicht wählen")
	await shot("lobby_2")
	for k in places * 3:
		if l._seats.size() >= places:
			break
		await press(&"x")
		await secs(0.4)
		await press(&"accept")
		await secs(0.2)
	await shot("lobby_3")
	for i in 1200:
		if main.screen() == "game" or l._humans_ready():
			break
		await frames(1)
	if main.screen() != "game":
		await press(&"start")
	return await game_up()


## Eintrag i der offenen Menüliste wählen.
func menu_pick(i: int) -> void:
	var m = menu()
	if m.page == "main":
		if mouse():
			await click(center(m._buttons[i]))
			return
		for k in 12:
			if m._index == i:
				break
			await press(&"down")
	elif mouse():
		await click(center(m._widget._list.get_child(i)))
		return
	else:
		for k in 12:
			if m._widget._index == i:
				break
			await press(&"down")
	await press(&"accept")


## Code-Eingabe: zum Zeichen k laufen (oder klicken) und drücken.
func code_key(e, k: String) -> void:
	var r: int = e.KEY_ROWS.find_custom(func(line): return k in line)
	var c: int = e.KEY_ROWS[r].find(k)
	if mouse():
		await click(center(e._rows[r].get_child(c)))
		return
	for i in 8:
		if e.row == r:
			break
		await press(&"down")
	for i in 8:
		if e.col == c:
			break
		await press(&"right")
	await press(&"accept")


## Lobby: Klick auf den Eintrag der Tastenzeile.
func footer(cmd: StringName) -> void:
	for c in lobby()._footer.get_children():
		if c is Label and c.has_meta("cmd") and c.get_meta("cmd") == cmd and not c.is_queued_for_deletion():
			await click(center(c))
			return
	await fail("Lobby: Tastenzeile ohne %s" % cmd)


func play() -> void:
	Engine.time_scale = tempo
	_sig_at = Time.get_ticks_msec()
	while is_instance_valid(gs) and gs.mode != "over" and g().turn < max_rounds * gs.seats.size():
		await frames(2)
		if online == "gast" and cut_turn > 0 and g().turn >= cut_turn and gs.mode == "main" and gs._is_local(g().current):
			await cut_and_return()
			continue
		if online == "host" and gs.seats.any(func(s): return bool(s.get("away", false))):
			await shot("gast_weg")
		if await _stuck():
			return
		await step()
	if gs.mode != "over":
		await fail("Partie nach %d Runden nicht zu Ende" % max_rounds)
		return
	Engine.time_scale = 1.0
	await secs(2.0)
	await shot("sieg_feier")
	await secs(5.0)
	await shot("sieg_tafel")
	note_hints()
	if online != "":
		return
	# Revanche: startet gleich die nächste Partie.
	var board = gs._victory
	if not is_instance_valid(board):
		await fail("Siegtafel erscheint nicht")
		return
	if mouse():
		await click(center(board.buttons[0]))
	else:
		await press(&"accept")
	await secs(2.5)
	if main.screen() != "game" or main._game == gs:
		await fail("Revanche startet keine neue Partie")
		return
	gs = main._game
	await shot("revanche")
	# Über die Pause zurück ins Hauptmenü.
	await to_menu()


## Verbindung wie bei einem WLAN-Aussetzer kappen; die Sitzung muss von selbst auf denselben Platz zurückfinden.
func cut_and_return() -> void:
	cut_turn = 0
	var session = main.online()
	var seat: int = g().current
	var before := g().turn
	var old = gs
	session.client.close()
	session.client._on_down("Die Verbindung wurde getrennt.")
	session._retry_next = Time.get_ticks_msec() + 8000
	await secs(1.5)
	await shot("getrennt")
	if not session.is_reconnecting():
		await fail("Nach dem Abriss versucht die Sitzung keine neue Verbindung")
	for i in 6000:
		if is_instance_valid(main._game) and main._game != old and main._game.game != null and main._game.hud != null:
			break
		await frames(1)
	if not is_instance_valid(main._game) or main._game == old:
		await fail("Gast kommt nach dem Abriss nicht zurück (Bildschirm %s)" % main.screen())
		return
	await game_up()
	_sig_at = Time.get_ticks_msec()
	await shot("wieder_da")
	if not gs._is_local(seat):
		await fail("Nach der Rückkehr gehört Platz %d nicht mehr dem Gast" % seat)
	print("PROBE Abriss in Zug %d, zurück in Zug %d" % [before, g().turn])


func to_menu() -> void:
	if mouse():
		# Nur mit der Maus: „Pause“ in der Tastenzeile anklicken.
		for c in gs.hud.base._hint_row.get_children():
			if c is Label and c.get_meta("cmd", &"") == &"start":
				await click(center(c))
				break
	else:
		await press(&"start")
	if not gs.is_paused():
		await fail("Pause öffnet nicht (mode %s)" % gs.mode)
		return
	await pause_pick("quit")
	await shot("pause_verlassen")
	await pause_pick("yes")
	await secs(1.0)
	if main.screen() != "menu":
		await fail("Verlassen führt nicht ins Hauptmenü (%s)" % main.screen())


## Wählt in der offenen Pauseliste den Eintrag id.
func pause_pick(id: String) -> void:
	var w = gs.pause_menu._widget
	var i: int = w._items.find_custom(func(it): return str(it.id) == id)
	if i < 0:
		await fail("Pausemenü ohne Eintrag %s" % id)
		return
	if mouse():
		await click(center(w._list.get_child(i)))
		return
	for k in 12:
		if w._index == i:
			break
		await press(&"down")
	await press(&"accept")


func _stuck() -> bool:
	var sig := "%s|%d|%d|%d|%d|%s" % [gs.mode, g().turn, g().phase, g().current, g().builds_left, plan.get("kind", "")]
	if sig != _sig:
		_sig = sig
		_sig_at = Time.get_ticks_msec()
		return false
	var waited := Time.get_ticks_msec() - _sig_at
	if waited > 25000:
		_sig_at = Time.get_ticks_msec()
		await fail("Hänger: mode %s, Zug %d, Plan %s" % [gs.mode, g().turn, plan])
		_done["stuck"] = int(_done.get("stuck", 0)) + 1
		plan = {"kind": "end"}
		await back()
		return int(_done.stuck) > 4
	return false


## Überlegt den nächsten Schritt auf einer Kopie der Partie: {kind, d}.
func think() -> Dictionary:
	if plan.is_empty():
		var t := Time.get_ticks_usec()
		_think()
		_own_us += Time.get_ticks_usec() - t
	return plan


func _think() -> void:
	var copy := AGame.new()
	var err: String = copy.from_dict(AGame.load_config(), JSON.parse_string(JSON.stringify(g().to_dict())))
	if err != "":
		fail("Kopie der Partie lädt nicht: " + err)
		plan = {"kind": "end", "d": {}}
		return
	var seen: Array = []
	copy.event.connect(func(kind: String, d: Dictionary): seen.append({"kind": kind, "d": d.duplicate()}))
	var what := ABot.new(g().turn * 7 + 1).step(copy)
	plan = {"kind": "end", "d": {}}
	if what != "end" and what != "over":
		for e in seen:
			if e.kind in ["built", "crafted", "bank_trade", "ship_assigned", "provisioned", "sail_set", "extra_build", "demolished", "storm_moved"]:
				plan = {"kind": str(e.d.what) if e.kind == "built" else e.kind, "d": e.d}
				break


## Kachel der Leiste, mit der ein Plan beginnt.
func tile_of(kind: String) -> String:
	return {"workshop": "work", "ship": "ships", "cross": "ships", "ship_assigned": "ships", "provisioned": "ships", "sail_set": "ships",
		"crafted": "craft", "bank_trade": "trade", "demolished": "upgrade", "offer": "trade"}.get(kind, kind)


func step() -> void:
	if g().turn != _turn:
		_turn = g().turn
		_in_turn = 0
	if gs.is_paused():
		print("PROBE Hinweis: Pause von außen geöffnet (echte Taste?)")
		gs.close_pause()
		return
	note_hints()
	if gs.mode in ["bot", "yield", "dice"] and gs.is_bot(g().current):
		await shot("computer_%s" % gs.mode, 2)
		return
	match gs.mode:
		"cover", "summary", "arrive":
			await secs(0.5)
			await shot(gs.mode, 4)
			await confirm()
		"roll":
			if gs._is_local(g().current):
				await secs(0.4)
				await shot("wurf", 2)
				await confirm()
		"yield":
			await secs(0.5)
			await shot("ertrag", 3)
		"offer":
			await secs(0.3)
			await shot("angebot", 3)
			_offers += 1
			if _offers % 2 == 1:
				await confirm_offer()
			else:
				await back()
		"pick":
			await on_pick()
		"slot":
			await on_slot()
		"main":
			await on_main()
		"craft":
			await on_craft()
		"sea":
			await on_sea()
		"trade":
			await on_trade()
		"trade_wait":
			await shot("angebot_wartet", 2)
		"help", "list":
			await back()


func confirm_offer() -> void:
	if mouse():
		for y in range(200, 700, 8):
			for x in range(400, 1000, 20):
				if gs.hud.offer_hover(Vector2(x, y)) == &"accept":
					await click(Vector2(x, y))
					return
		await fail("Angebotstafel: kein Knopf zum Annehmen unter der Maus")
	else:
		await press(&"accept")


func on_main() -> void:
	_in_turn += 1
	if _in_turn > 70:
		plan = {"kind": "end", "d": {}}
	if _in_turn == 1:
		await secs(0.8)
		await shot("zug_%03d" % g().turn)
		if await extras():
			return
	var p := think()
	if p.kind == "extra_build":
		if mouse():
			await click(gs.bar.global_position + gs.bar._o + gs.bar.EXTRA.get_center())
		else:
			await press(&"x")
		if plan == p:
			await fail("Quader-Knopf ohne Wirkung")
			plan = {"kind": "end", "d": {}}
		else:
			await shot("quader_genutzt")
		return
	if p.kind == "end" and _in_turn > 1 and not _done.has("offer_%d" % g().turn) and g().turn % 3 == 0 and can_offer():
		_done["offer_%d" % g().turn] = true
		plan = {"kind": "offer", "d": {}}
		p = plan
	await choose_tile(tile_of(p.kind))


func can_offer() -> bool:
	return AGame.total(g().players[me()].stock.slice(0, 5)) > 2


func tile_index(id: String) -> int:
	return gs.bar.items.find_custom(func(it): return str(it.id) == id)


func choose_tile(id: String) -> void:
	var i := tile_index(id)
	if not bool(gs.bar.items[i].get("enabled", true)):
		await fail("Kachel %s gesperrt („%s“), obwohl der Zug erlaubt ist (Plan %s)" % [id, gs.bar.items[i].get("reason", ""), plan])
		plan = {"kind": "end", "d": {}}
		return
	if mouse():
		await click(gs.bar.global_position + gs.bar._o + gs.bar.tile_rect(i).get_center())
		return
	if id == "end" and dev != "maus" and g().turn % 2 == 0:
		await press(&"rt")
	for k in 14:
		if gs.bar.index == i or gs.mode != "main":
			break
		var n: int = gs.bar.items.size()
		await press(&"right" if posmod(i - gs.bar.index, n) <= n / 2 else &"left")
	await press(&"accept")


# ---------------------------------------------------------------- Brett

func on_pick() -> void:
	var p := think()
	var want := -1
	match p.kind:
		"road": want = int(p.d.edge)
		"village", "harbor", "sealane": want = int(p.d.vertex)
		"prod", "workshop", "upgrade", "demolished": want = int(p.d.hex)
		"storm_moved": want = int(p.d.to)
		"post":
			var map: Dictionary = gs.builder.post_hexes()
			for hi in map:
				if map[hi] == int(p.d.island):
					want = hi
	await secs(0.5)
	await shot("wahl_" + str(p.kind), 2)
	if want < 0 or not gs._pick_ids.has(want):
		await fail("Auswahl %s ohne das Ziel %d (Plan %s)" % [gs._pick_kind, want, p])
		plan = {"kind": "end", "d": {}}
		await back()
		return
	if mouse():
		await mouse_pick(want)
		return
	for k in 60:
		if gs._sel == want:
			break
		await press(next_dir(want))
		await secs(0.14 * Engine.time_scale)
	if gs._sel != want:
		await fail("Ziel %d in der Auswahl %s nicht erreichbar" % [want, gs._pick_kind])
		if p.kind == "storm_moved":
			await press(&"accept")  # kein Zurück beim Sturm: dann eben dieses Feld
			return
		plan = {"kind": "end", "d": {}}
		await back()
		return
	# Liegt das gewählte Feld im Bild und nicht unter einer Tafel?
	await secs(0.6)
	var px: Vector2 = gs.view.screen_pos(gs._pick_kind, want)
	if px.x < 240 or px.x > 1270 or px.y < 20 or px.y > 700:
		await fail("Gewähltes Ziel (%s %d) liegt außerhalb des Bilds bei %s" % [gs._pick_kind, want, px])
	await press(&"accept")


## Nächste Richtung auf dem kürzesten Weg der Cursor-Sprünge; ohne Weg X (nächster Platz).
func next_dir(want: int) -> StringName:
	var start: int = gs._sel
	var first := {start: &""}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		for dir in DIRS:
			var n: int = gs.view.step_selection(gs._pick_kind, gs._pick_ids, at, DIRS[dir])
			if n == at:
				n = gs.lost_target(gs.view, gs._pick_kind, gs._pick_ids, at)
			if not first.has(n):
				first[n] = first[at] if at != start else dir
				if n == want:
					return first[n]
				todo.append(n)
	return &"x"


func free_px(p: Vector2) -> bool:
	return Rect2(236, 6, 1280 - 242, 700).has_point(p) and not gs.hud.base.log_rect().has_point(p) and not gs.bar.covers(p)


func mouse_pick(want: int) -> void:
	for tries in 14:
		var base: Vector2 = gs.view.screen_pos(gs._pick_kind, want)
		for r in [0.0, 8.0, 16.0]:
			for k in 8:
				var p: Vector2 = base + Vector2.from_angle(TAU * k / 8.0) * r
				if free_px(p) and gs.view.target_at(p) == want:
					await click(p)
					return
		# Nicht im Bild: wie ein Mensch herauszoomen.
		await wheel(false)
		await secs(0.5)
	await fail("Ziel %s %d mit der Maus nicht erreichbar (auch herausgezoomt), Lage %s" % [gs._pick_kind, want, gs.view.screen_pos(gs._pick_kind, want)])
	plan = {"kind": "end", "d": {}}
	await back()


func on_slot() -> void:
	var p := think()
	await secs(0.9)
	await shot("platz_" + str(p.kind), 2)
	var slot := int(p.d.get("slot", -1))
	var i: int = gs._slot_ids.find(slot)
	if i < 0:
		await fail("Bauplatz %d fehlt in der Feld-Ansicht (Plan %s)" % [slot, p])
		plan = {"kind": "end", "d": {}}
		await back()
		return
	var px: Vector2 = gs._world_px(gs.extras.slot_pos(gs._slot_hex, slot))
	if mouse():
		if p.kind == "demolished":
			move(px)
			await secs(1.2)
			await hold_demolish()
			return
		await click(px)
	else:
		for k in 8:
			if gs._slot_i == i:
				break
			await press(&"right")
		if p.kind == "demolished":
			await press(&"info")
			await secs(0.3)
			await hold_demolish()
			return
		await press(&"accept")


func hold_demolish() -> void:
	await shot("abreissen", 2)
	if not gs.explain.is_open():
		await fail("Erklärung zum Abreißen öffnet nicht")
	if mouse():
		for y in range(20, 700, 8):
			for x in range(240, 1270, 16):
				if gs.explain.covers(Vector2(x, y)) and gs.explain.on_button(Vector2(x, y)):
					await click(Vector2(x, y), MOUSE_BUTTON_LEFT, 1.3)
					return
		await fail("Knopf „Abreißen“ nicht unter der Maus")
	else:
		await press(&"x", 1.3)


# ---------------------------------------------------------------- Werkbank, Seekarte, Handel

func on_craft() -> void:
	var p := think()
	var wb = gs.workbench
	await shot("werkbank", 3)
	if p.kind != "crafted":
		if mouse():
			await click(wb.global_position + wb._origin() + wb._button_rect(1).get_center())
		else:
			await press(&"back")
		return
	var ware := int(p.d.ware)
	if mouse():
		await click(wb.global_position + wb._origin() + wb._card_rect(ware).get_center())
	else:
		for k in 8:
			if wb.focus == ware:
				break
			await press(&"right" if posmod(ware - wb.focus, 5) <= 2 else &"left")
		await press(&"accept")
	if plan == p:
		await fail("Werkbank stellt Ware %d nicht her (%s)" % [ware, wb.block(ware)])
		plan = {"kind": "end", "d": {}}
	# Einmal je Partie: Rückgängig ausprobieren.
	elif not _done.has("undo"):
		_done["undo"] = true
		var before: int = g().players[me()].stock[5 + ware]
		if mouse():
			await click(wb.global_position + wb._origin() + wb._button_rect(0).get_center())
		else:
			await press(&"y")
		if g().players[me()].stock[5 + ware] >= before:
			await fail("Werkbank: Rückgängig nimmt die Herstellung nicht zurück")


func on_sea() -> void:
	var p := think()
	var sm = gs.seamap
	await secs(0.9)
	await shot("seekarte_" + str(p.kind), 2)
	if not p.kind in ["ship", "cross", "ship_assigned", "provisioned", "sail_set"]:
		await back()
		return
	if p.kind == "ship" or p.kind == "provisioned":
		await sea_button(&"x" if p.kind == "ship" else &"y")
	else:
		var want := -1
		for t in sm.targets:
			if p.kind == "cross" and int(t.v) == int(p.d.vertex) or p.kind != "cross" and t.kind == "route" and int(t.island) == int(p.d.island):
				want = int(t.v)
		if want < 0:
			await fail("Seekarte ohne Ziel für %s" % p)
			plan = {"kind": "end", "d": {}}
			return
		if mouse():
			var px: Vector2 = sm.px(sm.berth(want)) if int(sm.shown[sm.target(want).island]) == want else sm.px(gs.extras.vertex_pos(want))
			if p.kind == "sail_set":
				move(px)
				await frames(3)
				await sea_button(&"lt")
			else:
				await click(px)
				if sm.sel != want and plan == p:
					await fail("Seekarte: Klick auf Ziel %d trifft %d (%s)" % [want, sm.sel, px])
		else:
			for k in 40:
				if sm.sel == want:
					break
				await press(sea_dir(want))
				await secs(0.14 * Engine.time_scale)
			if sm.sel != want:
				await fail("Seekarte: Ziel %d nicht erreichbar" % want)
			await press(&"lt" if p.kind == "sail_set" else &"accept")
	if plan == p:
		await fail("Seekarte: %s ohne Wirkung (%s)" % [p.kind, p.d])
		plan = {"kind": "end", "d": {}}
	else:
		await secs(0.8)
		await shot("seekarte_nach_" + str(p.kind), 2)


func sea_button(cmd: StringName) -> void:
	if mouse():
		await click(gs.seamap.marks.global_position + gs.seamap.marks.button_rect(cmd).get_center())
	else:
		await press(cmd)


func sea_dir(want: int) -> StringName:
	var sm = gs.seamap
	var ids: Array = sm.targets.map(func(t): return int(t.v))
	var first := {sm.sel: &""}
	var todo: Array = [sm.sel]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		for dir in DIRS:
			var n: int = sm.step_selection("", ids, at, DIRS[dir])
			if not first.has(n):
				first[n] = first[at] if at != sm.sel else dir
				if n == want:
					return first[n]
				todo.append(n)
	return &"rb"


func on_trade() -> void:
	var p := think()
	var t = gs.trade.panel
	await secs(0.3)
	await shot("handel_" + str(p.kind), 3)
	if p.kind == "bank_trade":
		var to: int = TradePanel.BANK
		if t._ids().has(TradePanel.TRADER) and int(t._trader.rates[int(p.d.give)]) == int(p.d.rate):
			to = TradePanel.TRADER
		await trade_target(to)
		await trade_card(int(p.d.get), true)
		if t._given_good() != int(p.d.give):
			await trade_card(int(p.d.give), false)
		await shot("handel_eingestellt", 2)
		await trade_key(&"accept")
		if plan == p:
			await fail("Handel mit der Bank ohne Wirkung: %s (%s)" % [p.d, t.block_reason()])
			plan = {"kind": "end", "d": {}}
			await back()
		return
	if p.kind == "offer" and not _done.has("sent_%d" % g().turn):
		_done["sent_%d" % g().turn] = true
		var mine: Array = g().players[me()].stock
		var give := 0
		var want := 0
		for r in 5:
			if mine[r] > mine[give]:
				give = r
			if mine[r] < mine[want]:
				want = r
		await trade_target(TradePanel.ALL if t._partners.size() > 1 else int(t._partners[0].id))
		await trade_card(give, false)
		await trade_card(want, true)
		await shot("handel_angebot", 2)
		if t.can_offer():
			await trade_key(&"accept")
			return
	elif p.kind == "offer" and not t.counter().is_empty():
		await shot("handel_gegenvorschlag", 3)
		await secs(1.2)
		await trade_key(&"x")
		if gs.mode == "trade" and gs.trade.panel == t:
			await fail("Gegenvorschlag lässt sich nicht annehmen")
			await trade_key(&"back")
		plan = {}
		return
	elif p.kind == "offer":
		await shot("handel_abgelehnt", 2)
	plan = {}
	await trade_key(&"back")


func trade_target(id: int) -> void:
	var t = gs.trade.panel
	if mouse():
		await click(center(t.tile(id)))
	else:
		for k in 8:
			if t.target == id:
				break
			await press(&"rb")
	if t.target != id:
		await fail("Handel: Partner %d nicht wählbar" % id)


func trade_card(good: int, incoming: bool) -> void:
	var t = gs.trade.panel
	if mouse():
		for c in t._give_cards + t._want_cards:
			if c.good == good and c.incoming == incoming:
				await click(center(c))
				return
	var i: int = t._index_of(good, incoming)
	for k in 24:
		if t.index == i:
			break
		await press(&"right")
	await press(&"up")


func trade_key(cmd: StringName) -> void:
	var t = gs.trade.panel
	if mouse():
		await click(center({&"accept": t._offer_btn, &"back": t._back_btn, &"x": t._x_btn}[cmd]))
	else:
		await press(cmd)


# ---------------------------------------------------------------- Abstecher, die ein neugieriger Mensch macht

## Zu Zugbeginn: Hilfe, Erklärung, Verlauf, Pause, Laden. true = Bildschirm ist jetzt ein anderer.
func extras() -> bool:
	var round_no: int = g().turn / gs.seats.size()
	if round_no == 1 and not _done.has("help"):
		_done["help"] = true
		if not mouse():
			await press(&"help")
			await secs(0.4)
			await shot("hilfe")
			if gs.mode != "help":
				await fail("Anleitung öffnet nicht (mode %s)" % gs.mode)
			await press(&"help")
			if gs.mode != "main":
				await fail("Anleitung schließt nicht (mode %s)" % gs.mode)
	if round_no == 2 and not _done.has("explain"):
		_done["explain"] = true
		for id in ["prod", "work", "ships", "monument", "craft"]:
			# Die Leiste ändert sich mit den Regeln (Archipel 2.0: kein „prod“ mehr): Was fehlt, wird übersprungen.
			if tile_index(id) < 0:
				continue
			if mouse():
				move(gs.bar.global_position + gs.bar._o + gs.bar.tile_rect(tile_index(id)).get_center())
				await secs(1.5)
			else:
				gs.explain.close()
				for k in gs.bar.items.size() + 1:
					if gs.bar.current() == id:
						break
					await press(&"right")
				if gs.bar.current() != id:
					await fail("Leiste: Kachel %s mit Rechts nicht erreichbar" % id)
					continue
				await press(&"info")
			await secs(0.4)
			await shot("erklaerung_" + id)
			if not gs.explain.is_open() and id != "craft" and not mouse():
				await fail("Erklärung zu %s öffnet nicht" % id)
		if not mouse():
			await press(&"back")
	if round_no == 3 and not _done.has("pause"):
		_done["pause"] = true
		if mouse():
			await click(gs.hud.base.log_rect().get_center())
			await secs(0.4)
			await shot("verlauf")
			await click(Vector2(700, 60), MOUSE_BUTTON_RIGHT)
		else:
			await press(&"start")
			await secs(0.3)
			await shot("pause")
			note_hints()
			await pause_pick("rules")
			await shot("pause_regeln")
			await press(&"back")
			await pause_pick("options")
			await secs(0.3)
			await shot("pause_optionen")
			await press(&"back")
			await pause_pick("history")
			await secs(0.4)
			await shot("verlauf")
			await press(&"back")
		if gs.is_paused() or gs.hud.base.is_history_open() or gs.mode != "main":
			await fail("Nach Pause und Verlauf nicht zurück im Zug (mode %s)" % gs.mode)
	# Speichern und Laden, sobald Seewege laufen; später noch einmal mit Segel oder Proviant.
	var pl: Dictionary = g().players[g().current]
	var sails: bool = pl.routes.values().any(func(r): return int(r.get("sails", 0)) > 0)
	if online != "":
		return false
	if _loaded == 0 and not pl.routes.is_empty() or _loaded == 1 and (sails or bool(pl.get("provisioned", false))):
		_loaded += 1
		return await save_and_load()
	return false


func state_text() -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(g().to_dict())), "", true)


func save_and_load() -> bool:
	_busy = true
	var before := state_text()
	await shot("vor_laden", 2)
	if mouse():
		dev = "tasten"
		await press(&"esc")
		dev = "maus"
	else:
		await press(&"start")
	await pause_pick("save")
	await secs(0.3)
	await shot("gespeichert")
	await pause_pick("quit")
	await pause_pick("yes")
	gs = null
	await secs(1.0)
	if main.screen() != "menu":
		await fail("Verlassen nach dem Speichern führt nicht ins Menü")
		return true
	var ok: bool = await start_from_menu("archipel_load")
	Engine.time_scale = tempo
	_busy = false
	if not ok:
		return true
	if state_text() != before:
		await fail("Geladene Partie weicht vom gespeicherten Stand ab")
		FileAccess.open(out.path_join(tag + "_vorher.json"), FileAccess.WRITE).store_string(before)
		FileAccess.open(out.path_join(tag + "_nachher.json"), FileAccess.WRITE).store_string(state_text())
	await secs(1.0)
	await shot("nach_laden", 2)
	return true


func _finish() -> void:
	Engine.time_scale = 1.0
	for e in _log.take():
		errors.append("Log: " + e)
	_slow.sort_custom(func(a, b): return a[0] > b[0])
	print("PROBE Ruckler über 120 ms: %d, größte [ms, mode, Zug, Spieler]: %s" % [_slow.size(), _slow.slice(0, 12)])
	print("PROBE %s %s: %d Eingaben, %d Befunde, geladen %d×, Handelsangebote %d" % ["OK" if errors.is_empty() else "FEHLER", tag, presses, errors.size(), _loaded, _offers])
	for e in errors:
		print("  - ", e)
	main.queue_free()
	await frames(3)
	ASave.delete()
	TestSaves.clear(_saves)
	get_tree().quit(0 if errors.is_empty() else 1)
