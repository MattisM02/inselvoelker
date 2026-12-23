extends Node
## Ladezeiten messen (mit Fenster, ein Fall je Prozess, damit jeder Lauf kalt startet wie beim Spieler).
## Aufruf: godot --path . --audio-driver Dummy --screen 1 res://tools/ladezeit.tscn -- --case=<fall> [--board=standard]
##   [--quality=low|medium|high] [--settle=2.0] [--fps=60] (Bildratenlimit wie mit VSync; sonst unbegrenzt)
##   [--frames] (jedes Bild über 33 ms ausgeben)
## Fälle: menu (Programmstart bis erstes Bild des Hauptmenüs), new (Neues Spiel), load (Spielstand mitten in der
##   Partie), archipel (neue Archipel-Partie), archipel_load (Archipel-Spielstand).
## Ausgabe eine Zeile: LADEZEIT|fall|brett|menu=..|engine=..|main_ready=..|call=..|block=..|ready=..|worst=..|slow=..
##   menu: Programmstart bis zum ersten Bild des Menüs; engine: bis zu diesem Werkzeug (Engine, Autoloads);
##   main_ready: main.tscn einhängen; call: Aufruf der Partie selbst
##   block: Aufruf bis zum ersten gezeigten Bild des Spiels (so lange steht das Bild still)
##   ready: Aufruf bis der Spieler handeln kann (Einflug aus, damit nur Laden zählt)
##   worst: längstes Einzelbild in den 3 s nach dem ersten Bild (Ruckler, z. B. Shader beim ersten Auftauchen);
##   slow: Bilder über 33 ms darin
## Exportiertes Spiel: Inselvoelker.exe -- --ladezeit (main.gd) gibt Menüzeit, Hintergrund-Übersetzen und Bildzeiten aus.
## Übersetzungszeit einzelner Skripte: tools/ladezeit_compile.tscn.
## Schreibt keine Dateien: keine Optionsdatei, keine Spielstände.

const Settings = preload("res://scripts/core/settings.gd")
const TestSetup = preload("res://scripts/ui/test_setup.gd")
const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")

const WATCH_SEC := 3.0

var _main: Node
var _case := "menu"
var _board := "standard"
var _settle := 2.0
var _menu_ms := 0


func _ready() -> void:
	var tool_ms := Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.get_slice("=", 1)
		elif a.begins_with("--board="):
			_board = a.get_slice("=", 1)
		elif a.begins_with("--settle="):
			_settle = float(a.get_slice("=", 1))
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = 11
	_main.settings_path = ""
	_main.saves_dir = ""
	_main.fly_in = 0
	# Ohne VSync: Der Zweitbildschirm bremst sonst jedes Bild auf seinen Takt, das verdeckt die Ladezeit.
	_main.settings.vsync = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps="):
			_main.settings.fps_limit = int(a.get_slice("=", 1))
		elif a.begins_with("--quality="):
			Settings.set_quality(_main.settings, a.get_slice("=", 1))
	var t_add := Time.get_ticks_usec()
	add_child(_main)
	var ready_ms := (Time.get_ticks_usec() - t_add) / 1000.0
	await RenderingServer.frame_post_draw
	_menu_ms = Time.get_ticks_msec()
	if _case == "menu":
		var worst := await _worst_frame(WATCH_SEC)
		_report({"menu": _menu_ms, "engine": tool_ms, "main_ready": ready_ms, "worst": worst[0], "slow": worst[1]})
		return
	# Spieler schauen erst ins Menü: Hintergrund-Laden (Figurenmodelle, Kartenbilder) darf vorher fertig werden.
	await get_tree().create_timer(_settle).timeout
	# Bis dahin hat LateLoad Lobby, Partie und Archipel übersetzt (sonst wartet der Start darauf).
	var LateLoad = load("res://scripts/core/late_load.gd")
	while not LateLoad.idle():
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	match _case:
		"new":
			var built: Array = TestSetup.build(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "board": _board})
			built[1]["intro"] = false
			_main._launch(built[0], built[1], 0)
		"load":
			var built: Array = TestSetup.build(InputRouter.KEYBOARD, {"mode": "bots", "opponents": 3, "board": _board})
			var data := _classic_midgame(built[0], built[1])
			t0 = Time.get_ticks_usec()  # Partie vorspielen zählt nicht
			_main._start_loaded(built[0], data, 0)
		"archipel":
			_main._launch(_archipel_seats(), {"mode": "archipel", "test": true, "intro": false}, 0)
		"archipel_load":
			var doc := _archipel_midgame()
			t0 = Time.get_ticks_usec()
			_main._clear_screens()
			_main._free_backdrop()
			_main._game = load("res://scripts/archipel/a_screen.gd").new()
			_main.add_child(_main._game)
			_main._game.settings = _main.settings
			_main._game.start_loaded(doc, InputRouter.KEYBOARD)
		_:
			push_error("unbekannter Fall " + _case)
			get_tree().quit(1)
			return
	var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
	await RenderingServer.frame_post_draw
	var block := (Time.get_ticks_usec() - t0) / 1000.0
	var ready := -1.0
	var worst := 0.0
	var slow := 0
	var last := Time.get_ticks_usec()
	var end := last + int(WATCH_SEC * 1e6)
	while Time.get_ticks_usec() < end or ready < 0.0:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		worst = maxf(worst, dt)
		slow += 1 if dt > 33.4 else 0
		if ready < 0.0 and _can_act():
			ready = (now - t0) / 1000.0
		if now - t0 > 30e6:
			break
	_report({"menu": _menu_ms, "call": call_ms, "block": block, "ready": ready, "worst": worst, "slow": slow})


## Der Mensch kann handeln: kein Einflug, kein Computerzug, kein Zwischenzustand.
func _can_act() -> bool:
	var gs = _main.get("_game")
	if gs == null or not is_instance_valid(gs):
		return false
	return not (str(gs.mode) in ["", "flight", "bot", "bot_show", "throwing", "yielding", "start_wait", "net"])


func _worst_frame(sec: float) -> Array:
	var worst := 0.0
	var slow := 0
	var last := Time.get_ticks_usec()
	var end := last + int(sec * 1e6)
	while Time.get_ticks_usec() < end:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		worst = maxf(worst, dt)
		slow += 1 if dt > 33.4 else 0
		if dt > 33.4 and "--frames" in OS.get_cmdline_user_args():
			print("  langsames Bild %d ms bei %d ms (Prozess %.0f ms, Physik %.0f ms, max_fps %d, Fokus %s)" % [dt, now / 1000,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Engine.max_fps, get_window().has_focus()])
	return [worst, slow]


func _report(v: Dictionary) -> void:
	var parts: Array = ["LADEZEIT", _case, _board]
	for k in v:
		parts.append("%s=%d" % [k, roundi(float(v[k]))])
	print("|".join(parts))
	get_tree().quit()


## Klassische Partie headless vorspielen (Computer für alle), bis viele Figuren stehen: Spielstand wie nach ~1 Stunde.
func _classic_midgame(seats: Array, options: Dictionary) -> Dictionary:
	var cfg: Dictionary = Game.load_config("res://data/balance.json", _board)
	var g = Game.new()
	g.setup(cfg, seats.map(func(s): return s.people), 5)
	var bot := Bot.new(5)
	for i in 20000:
		if g.phase == Game.Phase.GAME_OVER or g.turn_number >= 40:
			break
		bot.step(g)
	options["intro"] = false
	return {"state": SaveGame.to_dict(g), "options": options, "extra": {}}


func _archipel_seats() -> Array:
	var out: Array = []
	var peoples := ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
	for i in 4:
		var bot := i >= 1
		out.append({"device": -10 if bot else InputRouter.KEYBOARD, "people": peoples[i], "bot": bot,
			"name": "" if bot else "Test"})
	return out


func _archipel_midgame() -> Dictionary:
	var seats := _archipel_seats()
	var g = AGame.new()
	g.setup(AGame.load_config(), seats.map(func(s): return s.people), 5, seats.map(func(s): return s.name))
	var bot := ABot.new(6)
	for i in 20000:
		if g.phase == AGame.Phase.GAME_OVER or g.round_no >= 8:
			break
		bot.step(g)
	return {"state": g.to_dict(), "seats": seats, "options": {"mode": "archipel", "test": true}, "bot_seed": 7}
