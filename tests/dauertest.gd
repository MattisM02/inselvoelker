extends Node
## Dauertest: viele komplette Partien mit der echten Hauptszene und echter Oberfläche bis zum Sieg, je Modus
## (klassisch Normal/Groß/Sehr groß, Archipel) und Spielerzahl. Platz 1 ist ein „Mensch“, den ein eigener Bot über
## die Spiellogik spielt (dazu echte Tastendrücke für Würfeln, Bestätigen und Angebote), die übrigen Plätze sind
## Computer. Nebenbei drückt ein Fuzz zufällige harmlose Tasten (Verlauf, Pause auf/zu, Volkskarte, Zoom …).
## Gesucht: Hänger, offene Tafeln, Anzeigen, die nicht zum Zustand passen (Punkte, Karten, Am-Zug), wachsender
## Speicher und Fehler auf Siegtafel und Neustart (Revanche oder zurück ins Hauptmenü).
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dauertest.tscn -- [--partien=N] [--seed=N]
##   [--modus=klassisch|archipel|alle] [--groesse=0|1|2] [--spieler=2..4] [--fuzz=0..1] [--zeit=4]
##   [--tempo=very_fast|fast|normal|slow] (sonst je Partie zufällig, ebenso Ertragstafel, offene Rohstoffe, ruhige Bewegung)
##   [--sprache=de|en|wechsel] (wechsel: Deutsch und Englisch abwechselnd je Partie)
##   [--siegpunkte=N] (3..99, klassisch: kurze Partien, um Siegtafel und Neustart oft zu durchlaufen)
##   [--weg=lobby|menu|revanche] (klassisch: immer dieser Weg ab der Siegtafel statt je Partie wechselnd)
##   [--teil=K/N] (nur jede N-te Kombination ab K, 0 ≤ K < N: tools/alle_tests.py startet die Teile zugleich)
## Ohne Angaben: je Kombination eine Partie (kurz, für die Testreihe). Ausgabe: „DAUERTEST Ergebnis: …“.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const ErrorLog = preload("res://tests/error_log.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const I18n = preload("res://scripts/core/i18n.gd")
const KB := -1
const BOT_DEVICE := -10
const BOARDS: Array = ["standard", "gross", "riesig"]
## Ohne Fortschritt (Zug, Phase, Spieler am Zug, Ansicht, Rohstoffe) länger als so viele Frames = Hänger.
const STALL_FRAMES := 3000
## Obergrenze je Partie (Frames).
const GAME_CAP := 200000
const FUZZ_KEYS: Array = [&"history", &"history", &"info", &"lb", &"rb", &"up", &"down", &"left", &"right"]

var failed := 0
var passed := 0
var games := 0
var _main: Node
var _rng := RandomNumberGenerator.new()
var _fuzz := 0.15
var _time := 4.0
var _findings: Array = []
var _log := ErrorLog.new()
## Spielbildschirm am Ende von _play_classic (nach Speichern/Fortsetzen ist es ein neuer).
var _cur = null
## Bilder je Ansicht der laufenden Partie („*“ = ein Computer ist am Zug): zeigt, wo die Zeit hingeht.
var _mode_frames := {}
var _lang := "de"
## --siegpunkte=N (0 = Vorgabe des Bretts) und --weg=lobby|menu|revanche (leer = je Partie wechselnd).
var _win_points := 0
var _path := ""
## Schwache Verweise auf Spielzustand, Denker und Bot jeder Partie: Im Hauptmenü muss jeder freigegeben sein (sonst hält
## etwa ein Ringverweis die ganze alte Partie fest).
var _old_games: Array = []


func _ready() -> void:
	ErrorLog.add(_log)
	var saves := TestSaves.isolate("dauertest_saves")
	load("res://scripts/ui/main_menu.gd").force_dev = true
	load("res://scripts/core/player_names.gd").path = ""
	var count := 1
	var seed_value := 1
	var modes := "alle"
	var only_size := -1
	var only_players := -1
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--partien": count = int(v)
			"--seed": seed_value = int(v)
			"--modus": modes = v
			"--groesse": only_size = int(v)
			"--spieler": only_players = int(v)
			"--fuzz": _fuzz = float(v)
			"--zeit": _time = float(v)
			"--tempo": _force_speed = v
			"--sprache": _lang = v
			"--siegpunkte": _win_points = int(v)
			"--weg": _path = v
			"--teil":
				part = int(v.get_slice("/", 0))
				parts = maxi(1, int(v.get_slice("/", 1)))
	_rng.seed = seed_value
	var runs: Array = []
	if modes in ["alle", "klassisch"]:
		for size in 3:
			for n in [3, 4]:
				runs.append({"mode": "klassisch", "size": size, "players": n})
	if modes in ["alle", "archipel"]:
		for n in [2, 3, 4]:
			runs.append({"mode": "archipel", "size": 0, "players": n})
	runs = runs.filter(func(r): return (only_size < 0 or r.size == only_size) and (only_players < 0 or r.players == only_players))
	if parts > 1:
		var picked: Array = []
		for i in runs.size():
			if i % parts == part:
				picked.append(runs[i])
		runs = picked
	var t0 := Time.get_ticks_msec()
	# Eine Hauptszene für alle Partien: Neustart geht wie bei Spielern über Siegtafel und Hauptmenü, und
	# was eine Partie liegen lässt, sammelt sich hier an (Speicher-Messung im Hauptmenü nach jeder Partie).
	await _new_main(seed_value)
	var mem: Array = []
	for k in count:
		for r in runs:
			var s := _rng.randi()
			_main.game_seed = s
			# Sprache im Hauptmenü wechseln wie in den Optionen (die Hauptszene setzt ohne Optionsdatei Deutsch).
			var lang := ("en" if games % 2 == 1 else "de") if _lang == "wechsel" else _lang
			I18n.apply(lang)
			if r.mode == "klassisch":
				var rematch := k % 2 == 1 if _path == "" else _path == "revanche"
				await _classic(r.size, r.players, s, rematch, k % 3 == 2 if _path == "" else _path == "lobby")
			else:
				await _archipel(r.players, s, k % 2 == 1, k % 3 == 2)
			var errs := _log.take()
			for e in errs.slice(0, 10):
				check(false, "%s %d Spieler Größe %d (Seed %d, %s): %s" % [r.mode, r.players, r.size, s, lang, e])
			if errs.size() > 10:
				check(false, "… und %d weitere Meldungen" % (errs.size() - 10))
			if not is_instance_valid(_main) or _main.screen() != "menu":
				check(false, "nach der Partie nicht im Hauptmenü (%s) – neue Hauptszene" % (_main.screen() if is_instance_valid(_main) else "-"))
				await _new_main(s)
			await frames(5)
			_check_old_games("%s %d Spieler Größe %d (Seed %d)" % [r.mode, r.players, r.size, s])
			mem.append([int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
			print("DAUERTEST Speicher im Hauptmenü nach Partie %d: %d Objekte, %d Knoten, %d verwaiste Knoten, %.1f MB" % [games, mem[-1][0],
				mem[-1][1], mem[-1][2], mem[-1][3]])
	_report_memory(mem)
	await _free_main()
	for f in _findings:
		print("  FUND: ", f)
	print("DAUERTEST Ergebnis: %d Partien in %d s, %d Prüfungen bestanden, %d fehlgeschlagen" % [games,
		(Time.get_ticks_msec() - t0) / 1000, passed, failed])
	TestSaves.clear(saves)
	Engine.time_scale = 1.0
	ErrorLog.release_all()
	Audio.quit_game(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		_findings.append(msg)
		print("  - FEHLER: ", msg)
	return cond


func press(cmd: StringName, device := KB) -> void:
	InputRouter.pressed.emit(device, cmd)
	InputRouter.released.emit(device, cmd)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait_screen(name: String, n := 600) -> bool:
	for i in n:
		if is_instance_valid(_main) and _main.screen() == name:
			return true
		await get_tree().process_frame
	return false


func _free_main() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await frames(3)
	_main = null


func _new_main(seed_value: int) -> void:
	await _free_main()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.game_seed = seed_value
	_main.settings_path = ""
	# Spielstände wie beim Spieler (Autospeichern, Pause → Hauptmenü), aber im eigenen Testordner.
	_main.saves_dir = SaveSlots.dir
	add_child(_main)
	await frames(2)


## Speicher über viele Partien: Knoten im Hauptmenü dürfen nicht von Partie zu Partie wachsen (ab der zweiten,
## die erste füllt Zwischenspeicher), verwaiste Knoten (aus dem Baum genommen, nie freigegeben) gar nicht.
func _report_memory(mem: Array) -> void:
	if mem.is_empty():
		return
	check(int(mem[-1][2]) == 0, "verwaiste Knoten im Hauptmenü: %d" % int(mem[-1][2]))
	if mem.size() < 4:
		return
	var base: int = int(mem[1][1])
	var last: int = int(mem[-1][1])
	check(last - base <= 50, "Knoten im Hauptmenü wachsen über %d Partien von %d auf %d" % [mem.size() - 1, base, last])
	var obj_base: int = int(mem[1][0])
	check(int(mem[-1][0]) - obj_base <= maxi(500, obj_base / 10), "Objekte im Hauptmenü wachsen von %d auf %d" % [obj_base, int(mem[-1][0])])


var _opts_text := ""
## --tempo=very_fast|fast|normal|slow: Spielgeschwindigkeit für alle Partien statt zufällig.
var _force_speed := ""


## Zufällige Optionen je Partie, wie Spieler sie einstellen: Tempo, Ertragstafel, offene Rohstoffe, ruhige Bewegung.
## Liefert das Tempo für die Partie.
func _random_options() -> String:
	var speeds: Array = ["very_fast", "very_fast", "fast", "normal"]
	var speed: String = speeds[_rng.randi() % speeds.size()]
	if _force_speed != "":
		speed = _force_speed
	var yields: Array = ["storm", "always", "never"]
	var st: Dictionary = _main.settings
	st["yield_table"] = yields[_rng.randi() % yields.size()]
	st["open_res"] = _rng.randf() < 0.7
	st["reduce_motion"] = _rng.randf() < 0.25
	_opts_text = "[%s, Ertrag %s, Rohstoffe %s%s]" % [speed, st.yield_table, "offen" if st.open_res else "verdeckt",
		", ruhig" if st.reduce_motion else ""]
	return speed


func _seats(n: int, archipel: bool) -> Array:
	var ids: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrer"]
	var peoples: Dictionary = load("res://scripts/ui/test_setup.gd").load_peoples()
	ids = peoples.keys()
	ids.shuffle()
	var levels: Array = ["easy", "medium", "hard"]
	var seats: Array = []
	for i in n:
		var bot := i > 0
		var s := {"device": BOT_DEVICE if bot else KB, "people": ids[i % ids.size()], "bot": bot, "name": "" if bot else "Testerin"}
		if bot:
			s["level"] = levels[_rng.randi() % levels.size()]
		seats.append(s)
	return seats


# --- Klassisch ---------------------------------------------------------------------------------

func _classic(size: int, n: int, seed_value: int, via_rematch: bool, to_lobby := false) -> void:
	var tag := "klassisch %s %d Spieler (Seed %d)" % [BOARDS[size], n, seed_value]
	if not check(await wait_screen("menu"), "%s: Hauptmenü" % tag):
		return
	var speed := _random_options()
	tag += " " + _opts_text
	# to_lobby: echte Partie wie aus der Lobby (ohne Testkennung), Siegtafel mit „Revanche · Lobby · Hauptmenü“.
	var opts := {"test": not to_lobby, "menu_return": not to_lobby, "hold_to_show": false, "board": BOARDS[size], "speed": speed}
	if _win_points > 0:
		opts["win_points"] = _win_points
	_main._start_game(_seats(n, false), opts)
	if not check(await wait_screen("game"), "%s: Partie startet" % tag):
		return
	var gs = _main.get("_game")
	if not await _play_classic(gs, tag):
		return
	gs = _cur
	if via_rematch:
		# Revanche aus der Siegtafel und gleich noch eine Partie mit denselben Plätzen (eigener, fester Startwert:
		# im Spiel ist er zufällig, hier bleibt der Lauf wiederholbar).
		_main.game_seed = seed_value ^ 0x5bd1
		await _victory_choose(gs, "rematch")
		var re = null
		for i in 120:
			re = _main.get("_game")
			if re != null and re != gs and is_instance_valid(re):
				break
			await get_tree().process_frame
		if not check(re != null and re != gs, "%s: Revanche startet" % tag):
			return
		check(re.seats.size() == n, "%s: Revanche mit %d Plätzen" % [tag, n])
		if not await _play_classic(re, tag + " Revanche"):
			return
		gs = _cur
	if to_lobby:
		await _victory_choose(gs, "lobby")
		await _lobby_to_menu(tag)
		return
	await _victory_choose(gs, "menu")
	check(await wait_screen("menu"), "%s: Siegtafel → Hauptmenü" % tag)


## Siegtafel „Lobby“: Die Lobby muss kommen, B führt von dort zurück ins Hauptmenü.
func _lobby_to_menu(tag: String) -> void:
	if not check(await wait_screen("lobby"), "%s: Siegtafel → Lobby (Bildschirm %s)" % [tag, _main.screen()]):
		return
	await frames(10)
	for i in 20:
		if _main.screen() == "menu":
			break
		press(&"back")
		await frames(5)
	check(await wait_screen("menu", 60), "%s: Lobby → Hauptmenü mit B (Bildschirm %s)" % [tag, _main.screen()])


## Knopf der Siegtafel mit echten Tasten wählen (Links/Rechts, A).
func _victory_choose(gs, id: String) -> void:
	var v = gs._victory
	if not check(v != null and is_instance_valid(v), "Siegtafel fehlt"):
		return
	var ids: Array = v.buttons.map(func(b): return b.id)
	if not check(id in ids, "Siegtafel ohne „%s“ (%s)" % [id, str(ids)]):
		return
	for i in 8:
		if v.focused_id() == id:
			break
		press(&"right")
		await frames(1)
	check(v.focused_id() == id, "Siegtafel: „%s“ mit Rechts erreichbar" % id)
	gs._victory_from = 0
	press(&"accept")
	await frames(2)


func _play_classic(gs, tag: String) -> bool:
	_track(gs)
	games += 1
	Engine.time_scale = _time
	var me := Bot.new(_rng.randi())
	var g = gs.game
	var frame := 0
	var sig := ""
	var sig_at := 0
	var t0 := Time.get_ticks_msec()
	_mode_frames = {}
	# Einmal je Partie speichern und fortsetzen, in einem zufälligen eigenen Zug.
	var resume_at := _rng.randi_range(8, 30)
	while is_instance_valid(gs) and gs.game.phase != Game.Phase.GAME_OVER and frame < GAME_CAP:
		frame += 1
		await get_tree().process_frame
		if not is_instance_valid(gs):
			break
		g = gs.game
		var mk := "%s%s" % [gs.mode, "*" if gs.is_bot(int(g.active)) else ""]
		_mode_frames[mk] = int(_mode_frames.get(mk, 0)) + 1
		if resume_at > 0 and g.turn_number >= resume_at and gs.mode == "widget" and g.phase == Game.Phase.MAIN and int(g.active) == 0 \
				and not gs.is_paused():
			resume_at = 0
			gs = await _save_resume(gs, tag)
			_track(gs)
			if gs == null:
				return false
			g = gs.game
			me = Bot.new(_rng.randi())
			# Das Verlassen der Partie stellt die Zeit auf 1 zurück (game_screen._exit_tree).
			Engine.time_scale = _time
			continue
		var s := "%d|%d|%d|%s|%s|%s" % [g.turn_number, g.phase, g.active, gs.mode, str(g.players.map(func(p): return p.res)), str(g.buildings.size())]
		if s != sig:
			sig = s
			sig_at = frame
		elif frame - sig_at > STALL_FRAMES:
			check(false, "%s: Hänger in Ansicht „%s“, Phase %d, Zug %d" % [tag, gs.mode, g.phase, g.turn_number])
			break
		if frame % 30 == 0:
			_check_hud(gs, tag)
		if _fuzz > 0.0 and gs.mode in ["bot", "rolling", "throwing", "bot_show", "yielding"] and _rng.randf() < _fuzz * 0.1:
			_fuzz_key(gs)
		match gs.mode:
			"intro":
				press(&"accept", gs.intro_device())
			"cover":
				press(&"accept")
			"board":
				if gs._board_sel >= 0:
					press(&"accept")
				else:
					me.step(g)
					gs._advance()
			"rolling":
				if not gs.is_bot(gs.mode_player):
					press(&"accept")
			"offer":
				press(&"back" if _rng.randf() < 0.6 else &"accept")
			"summary":
				press(&"accept")
			"yielding":
				# Ertragstafel „immer“: die eigene Tafel wartet auf A.
				if not gs.is_bot(gs.mode_player) and frame % 20 == 0:
					press(&"accept")
			"widget":
				if gs.is_paused():
					press(&"back")
				elif gs.hud.is_history_open():
					press(&"back")
				elif _fuzz > 0.0 and _rng.randf() < _fuzz:
					# Eigener Zug: in der Aktionsleiste herumfahren, Volkskarte und Verlauf auf und zu.
					press([&"left", &"right", &"up", &"down", &"lb", &"rb", &"info", &"history"][_rng.randi() % 8])
				else:
					me.step(g)
					gs._advance()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	if not is_instance_valid(gs):
		check(false, "%s: Partie verschwand vor dem Sieg" % tag)
		return false
	if not check(gs.game.phase == Game.Phase.GAME_OVER, "%s: Partie bis zum Sieg (Frames %d, Zug %d)" % [tag, frame, gs.game.turn_number]):
		return false
	print("DAUERTEST %s: Sieger %s nach %d Zügen, %d Frames, %.1f s" % [tag, gs.game.players[gs.game.winner].display_name(),
		gs.game.turn_number, frame, secs])
	_cur = gs
	print("DAUERTEST %s: Bilder je Ansicht %s" % [tag, str(_mode_frames)])
	await _check_victory(gs, tag)
	return true


## Speichern und Fortsetzen mitten in der Partie, nur über die Oberfläche: Pause → „Zurück zum Hauptmenü“ → Ja
## (speichert) → „Spiel laden“ → Platz → Völker zuordnen → weiter. Liefert den neuen Spielbildschirm oder null.
func _save_resume(gs, tag: String):
	var g = gs.game
	gs.open_pause(KB)
	await frames(2)
	if not check(gs.is_paused(), "%s: Pause öffnet" % tag):
		return null
	for id in ["quit", "yes"]:
		gs.pause_menu._widget.select(id)
		press(&"accept")
		await frames(2)
	if not check(await wait_screen("menu"), "%s: Pause → Hauptmenü" % tag):
		return null
	var slot := SaveSlots.latest()
	var info: Dictionary = SaveSlots.read(slot)
	if not check(info.status == "ok", "%s: Spielstand nach Pause → Hauptmenü lesbar (%s)" % [tag, info.status]):
		return null
	var cfg: Dictionary = Game.load_config("res://data/balance.json", str(info.data.options.get("board", "")))
	var want := SaveGame.state_hash(SaveGame.from_dict(info.data.state, cfg).game)
	check(want == SaveGame.state_hash(g), "%s: gespeicherter Stand = Stand beim Verlassen" % tag)
	await frames(3)
	var menu = _main.get("_menu_layer").get_child(0)
	for i in 10:
		if str(menu._items[menu._index].id) == "load":
			break
		press(&"down")
		await frames(1)
	press(&"accept")
	await frames(3)
	if not check(menu.page == "load", "%s: „Spiel laden“ öffnet (Seite %s)" % [tag, menu.page]):
		return null
	press(&"accept")
	for i in 40:
		await frames(3)
		if _main.screen() == "game":
			break
		press(&"accept")
	if not check(_main.screen() == "game", "%s: Fortsetzen startet die Partie (Bildschirm %s)" % [tag, _main.screen()]):
		return null
	var ngs = _main.get("_game")
	check(SaveGame.state_hash(ngs.game) == want, "%s: geladener Stand = gespeicherter Stand" % tag)
	print("DAUERTEST %s: gespeichert und fortgesetzt in Zug %d" % [tag, ngs.game.turn_number])
	return ngs


func _fuzz_key(gs) -> void:
	var k: StringName = FUZZ_KEYS[_rng.randi() % FUZZ_KEYS.size()]
	press(k)
	if gs.hud.is_history_open() and _rng.randf() < 0.7:
		press(&"back")


## Spielertafeln passen zum Zustand: Siegpunkte, Kartenzahl, wer am Zug ist. Anzeigen ziehen einen Moment nach
## (fliegende Karten, Neuaufbau im nächsten Bild): Ein Unterschied zählt erst, wenn er bei der nächsten Prüfung
## (30 Bilder später) bei gleichem Spielstand noch besteht.
var _hud_prev := {}


func _check_hud(gs, tag: String) -> void:
	var hud = gs.hud
	if hud == null or gs.in_finale():
		return
	var g = gs.game
	var row: Control = hud._players_row
	var now := {}
	if row.get_child_count() != g.players.size():
		now["tafeln"] = "%d Spielertafeln für %d Spieler" % [row.get_child_count(), g.players.size()]
	else:
		for i in g.players.size():
			var tile := row.get_child(i)
			var plaque := tile.find_child("VpPlaque", true, false)
			var label := _first_label(plaque) if plaque != null else null
			if label != null and label.text != str(g.public_vp(i)):
				now["vp%d" % i] = "Tafel %d zeigt %s Siegpunkte, Zustand %d" % [i, label.text, g.public_vp(i)]
			# Nach dem Startwurf steht kurz das Ergebnis (start_wait), erst danach rückt der Beginner ein.
			if g.phase != Game.Phase.START_ROLL and gs.mode != "start_wait" and (tile.position.x > 0.0) != (i == int(g.active)):
				now["zug%d" % i] = "Tafel %d eingerückt=%s, am Zug ist %d" % [i, str(tile.position.x > 0.0), g.active]
			var card = tile.get_node_or_null("CardBack")
			if card != null and int(card.count) != hud.shown_cards(i):
				now["karten%d" % i] = "Tafel %d zeigt %d Karten, erwartet %d" % [i, int(card.count), hud.shown_cards(i)]
	# Im Zug eines Computers bleibt keine Tafel für Menschen offen (Angebot, Abdeckbild).
	if gs.mode == "bot" and not gs.is_paused():
		if hud._offer != null and is_instance_valid(hud._offer) and hud._offer.is_visible_in_tree():
			now["angebot"] = "Angebotskarte offen im Computerzug"
		if hud.overlay_visible():
			now["abdeck"] = "Abdeckbild/Tafel „%s“ offen im Computerzug" % hud._overlay_title.text
	var state := "%d|%d|%d|%s" % [g.turn_number, g.phase, g.active, str(g.players.map(func(p): return [p.res, p.dev_cards.size()]))]
	_persist(now, state, "%s (Zug %d, Ansicht %s)" % [tag, g.turn_number, gs.mode])


## Ein Unterschied zählt erst, wenn er bei gleichem Spielstand auch bei der nächsten Prüfung noch besteht.
func _persist(now: Dictionary, state: String, where: String) -> void:
	for k in now:
		if _hud_prev.get(k, "") == now[k] and _hud_prev.get("_state", "") == state:
			check(false, "%s: %s" % [where, now[k]])
			now.erase(k)
			break
	passed += 1
	now["_state"] = state
	_hud_prev = now


## Archipel: Tafeln zeigen Monument-Stufen und Seewege (und Schiffe, falls angezeigt) des Zustands, eingerückt ist, wer am Zug ist.
func _check_hud_archipel(s, tag: String) -> void:
	if s.hud == null or s.mode == "over":
		return
	var base = s.hud.base
	var a = s.game
	var row: Control = base._players_row
	var now := {}
	if row.get_child_count() != a.players.size():
		now["tafeln"] = "%d Spielertafeln für %d Spieler" % [row.get_child_count(), a.players.size()]
	else:
		for i in a.players.size():
			var tile := row.get_child(i)
			var plaque := tile.find_child("VpPlaque", true, false)
			var label := _first_label(plaque) if plaque != null else null
			var want := "%d/%d" % [int(a.players[i].monument), a.monument_stages(i)]
			if label != null and label.text != want:
				now["stufe%d" % i] = "Tafel %d zeigt Monument %s, Zustand %s" % [i, label.text, want]
			var labels: Array = plaque.get_parent().find_children("*", "Label", true, false) if plaque != null else []
			var nums: Array = labels.map(func(l): return l.text)
			# Stufe, dann Seewege (seit #303 ohne eigenes Schiffsschild; steht eins da, liegt es dazwischen).
			if nums.size() < 2:
				now["aufbau%d" % i] = "Tafel %d ohne Stufe/Seewege (%s)" % [i, str(nums)]
			elif nums[-1] != str(a.players[i].routes.size()):
				now["wege%d" % i] = "Tafel %d zeigt %s Seewege, Zustand %d" % [i, nums[-1], a.players[i].routes.size()]
			elif nums.size() >= 3 and nums[1] != str(a.ship_count(i)):
				now["flotte%d" % i] = "Tafel %d zeigt %s Schiffe, Zustand %d" % [i, nums[1], a.ship_count(i)]
			if (tile.position.x > 0.0) != (i == base._active_of(a)):
				now["zug%d" % i] = "Tafel %d eingerückt=%s, am Zug ist %d" % [i, str(tile.position.x > 0.0), a.current]
	var state := "%d|%d|%d|%d" % [a.turn, a.phase, a.current, str(a.players).hash()]
	_persist(now, state, "%s (Runde %d, Ansicht %s)" % [tag, a.round_no, s.mode])


func _first_label(n: Node) -> Label:
	for c in n.get_children():
		if c is Label:
			return c
		var l := _first_label(c)
		if l != null:
			return l
	return null


# --- Archipel ----------------------------------------------------------------------------------

func _archipel(n: int, seed_value: int, via_rematch: bool, to_lobby := false) -> void:
	var tag := "Archipel %d Spieler (Seed %d)" % [n, seed_value]
	if not check(await wait_screen("menu"), "%s: Hauptmenü" % tag):
		return
	var seats := _seats(n, true)
	for s in seats:
		s.bot = true
		s.device = BOT_DEVICE
		s.name = ""
	var speed := _random_options()
	tag += " " + _opts_text
	_main._start_game(seats, {"mode": "archipel", "test": not to_lobby, "menu_return": not to_lobby, "speed": speed})
	if not check(await wait_screen("game"), "%s: Partie startet" % tag):
		return
	var s = _main.get("_game")
	if not await _play_archipel(s, tag):
		return
	if via_rematch:
		_main.game_seed = seed_value ^ 0x5bd1
		check(s._victory.focused_id() == "rematch", "%s: Siegtafel steht auf „Revanche“" % tag)
		s._victory.handle(&"accept")
		var re = null
		for i in 120:
			re = _main.get("_game")
			if re != null and re != s and is_instance_valid(re):
				break
			await get_tree().process_frame
		if not check(re != null and re != s, "%s: Revanche startet" % tag):
			return
		if not await _play_archipel(re, tag + " Revanche"):
			return
		s = re
	# Siegtafel → Hauptmenü. Ohne Menschen am Tisch nimmt das Spiel keine Tasten an: die Tafel selbst bedienen.
	var target := "lobby" if to_lobby else "menu"
	for i in 6:
		if s._victory.focused_id() == target:
			break
		s._victory.handle(&"right")
	check(s._victory.focused_id() == target, "%s: Siegtafel „%s“ erreichbar" % [tag, target])
	s._victory.handle(&"accept")
	if to_lobby:
		await _lobby_to_menu(tag)
		return
	check(await wait_screen("menu"), "%s: Siegtafel → Hauptmenü" % tag)


func _play_archipel(s, tag: String) -> bool:
	_track(s)
	games += 1
	Engine.time_scale = _time
	var frame := 0
	var sig := ""
	var sig_at := 0
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(s) and s.mode != "over" and frame < GAME_CAP:
		frame += 1
		await get_tree().process_frame
		if not is_instance_valid(s):
			break
		var g = s.game
		var st := "%d|%d|%d|%s|%s" % [g.turn, g.phase, g.current, s.mode, str(g.players).hash()]
		if st != sig:
			sig = st
			sig_at = frame
		elif frame - sig_at > STALL_FRAMES:
			check(false, "%s: Hänger in Ansicht „%s“, Phase %d, Runde %d" % [tag, s.mode, g.phase, g.round_no])
			break
		if frame % 30 == 0:
			_check_hud_archipel(s, tag)
		if _fuzz > 0.0 and _rng.randf() < _fuzz * 0.1:
			press(FUZZ_KEYS[_rng.randi() % FUZZ_KEYS.size()])
			if _rng.randf() < 0.5:
				press(&"back")
		if s.is_paused():
			s.close_pause()
	if not is_instance_valid(s):
		check(false, "%s: Partie verschwand vor dem Sieg" % tag)
		return false
	if not check(s.mode == "over", "%s: Partie bis zum Sieg (Ansicht %s, Frames %d, Runde %d)" % [tag, s.mode, frame, s.game.round_no]):
		return false
	print("DAUERTEST %s: Sieger %s in Runde %d, %d Frames, %.1f s" % [tag, s.shown_name(maxi(0, s.game.winner)), s.game.round_no, frame,
		(Time.get_ticks_msec() - t0) / 1000.0])
	# Siegmoment läuft einige Sekunden, dann die Tafel.
	for i in 1200:
		if is_instance_valid(s._victory):
			break
		await get_tree().process_frame
	var open := is_instance_valid(s._victory)
	check(open, "%s: Siegtafel offen" % tag)
	check(not s.is_paused(), "%s: keine Pause über der Siegtafel" % tag)
	return open


func _check_victory(gs, tag: String) -> void:
	# Die letzte Aktion des Siegers wird noch gezeigt (bot_show), dann kommt das Spielende.
	var waited := 0
	for i in 900:
		if gs.mode == "gameover":
			break
		waited += 1
		await get_tree().process_frame
	if not check(gs.mode == "gameover", "%s: Spielende angezeigt (Ansicht %s nach %d Bildern)" % [tag, gs.mode, waited]):
		return
	press(&"accept")  # Siegpause überspringen
	await frames(5)
	check(gs.hud._overlay.visible, "%s: Siegtafel sichtbar" % tag)
	check(not gs.is_paused() and not gs.hud.is_history_open(), "%s: keine Tafel offen über der Siegtafel" % tag)
	check(gs._victory != null and gs._victory.buttons.size() >= 2, "%s: Siegtafel mit Knöpfen" % tag)
	var g = gs.game
	# Sieg mit dem Ziel oder (sehr selten) Ende, weil niemand mehr Punkte holen kann (dann der Punktbeste).
	var goal := int(g.cfg.get("win_points", 10))
	check(g.total_vp(g.winner) >= goal or g.no_points_left(), "%s: Sieger hat %d Punkte, Ziel %d" % [tag, g.total_vp(g.winner), goal])
	for i in g.players.size():
		check(int(Hud.vp_breakdown(g, i).total) == g.total_vp(i), "%s: Siegtafel-Aufschlüsselung Spieler %d ergibt %d statt %d" % [tag, i,
			int(Hud.vp_breakdown(g, i).total), g.total_vp(i)])
	var shown: Array = gs._victory._rows.map(func(r): return int(r.values[-1]))
	gs._victory.show_points(99.0)
	var sums: Array = gs._victory._rows.map(func(r): return int(r.labels[-1].text))
	check(sums == shown, "%s: Siegtafel zählt bis zur Summe hoch (%s, erwartet %s)" % [tag, str(sums), str(shown)])
	await frames(5)


func _track(gs) -> void:
	if not is_instance_valid(gs):
		return
	for key in ["game", "_thinker", "bot"]:
		if gs.get(key) is Object:
			_old_games.append([key, weakref(gs.get(key))])


func _check_old_games(tag: String) -> void:
	var alive := _old_games.filter(func(e): return e[1].get_ref() != null).map(func(e): return e[0])
	check(alive.is_empty(), "%s: %s bleiben nach der Partie im Speicher (von %d)" % [tag, ", ".join(alive), _old_games.size()])
	_old_games.clear()

