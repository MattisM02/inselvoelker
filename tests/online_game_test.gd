extends Node
## Online-Partie mit zwei echten Instanzen des Spiels auf diesem Rechner: Dieser Prozess ist der Host, er
## startet einen zweiten Prozess als Gast (--guest=CODE). Beide laufen mit dem echten Hauptprogramm
## (Lobby, Spielbildschirm, Würfel, Banner) und spielen über die verschlüsselte Verbindung auf 127.0.0.1
## eine ganze Partie: Host-Mensch, Gast und zwei Computer. Die Menschen steuert je ein Bot über dieselben
## Wege wie ein Spieler.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/online_game_test.tscn

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const Settings = preload("res://scripts/core/settings.gd")
const SaveSlots = preload("res://scripts/core/save_slots.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")

const KEYBOARD := -1
## Animationen laufen im Test schneller (die Verbindung selbst misst echte Zeit).
const TIME_SCALE := 6.0
const LIMIT_MS := 420000
## So lange darf sich am Spielstand nichts tun (echte Zeit), bevor der Test aufgibt.
const STUCK_MS := 40000

var passed := 0
var failed := 0
var router: Node
var main
var _code := ""
var _out := ""
var _saves := ""
## --shots=ORDNER (nur mit Fenster, ohne --headless): Bilder beider Seiten für die Abnahme.
var _shots := ""
var _shot_done := {}
var _stats := {"requests": 0, "rejects": 0, "leak": false, "dice": 0, "discards": 0, "reconnects": 0, "summaries": 0, "resumed": 0}
## Ab diesem Zug speichert der Host in seinem eigenen Zug, beendet die Sitzung und setzt den Spielstand unter
## „Online fortsetzen“ mit neuem Code fort; der Gast kommt damit auf seinen alten Platz (Code über _out.code).
const RESUME_TURN := 12
## Host: Ergebnisdatei des Gastes (daneben .code mit dem neuen Code beim Fortsetzen).
var _guest_out := ""
## Der Gast trennt in diesem Zug einmal die Verbindung und kommt nach ein paar Sekunden zurück.
const CUT_TURN := 8
## Host tabbt in diesen Zügen raus (vor dem Abriss des Gastes).
const AWAY_FROM := 3
const AWAY_TO := 6
## Online-Zeiger: So viele Platzwahlen je Seite fahren sichtbar über ein paar Plätze, bevor gewählt wird.
const POINT_PICKS := 6
## Zeiger beider Seiten: gesehen (Bilder mit Zeiger des anderen), eigener Platz gezeigt (Fehler), längste Zeit
## mit einem Zeiger eines Platzes, der nicht am Zug ist (Bilder), Platzwahlen mit Zeigen.
var _ptr := {"seen": 0, "own": 0, "stale": 0, "run": 0, "picks": 0, "kinds": {}}


const ErrorGuard = preload("res://tests/error_guard.gd")


func _ready() -> void:
	ErrorGuard.install()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--guest="):
			_code = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--shots="):
			_shots = a.get_slice("=", 1)
	var guest := _code != ""
	_saves = TestSaves.isolate("online_game_guest_saves" if guest else "online_game_host_saves")
	OnlineSession.internet_enabled = false
	OnlineSession.bind_address = "127.0.0.1"
	MainMenu.online_enabled = true
	PlayerNames.path = ""
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = _saves
	main.game_seed = 9
	add_child(main)
	await frames(5)
	Engine.time_scale = TIME_SCALE
	if guest:
		await run_guest()
	else:
		await run_host()
	Engine.time_scale = 1.0
	main.queue_free()
	await frames(3)
	TestSaves.clear(_saves)
	say("ONLINE_GAME_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" (Gast)" if guest else "", passed, failed])
	get_tree().quit(ErrorGuard.code(failed == 0))


## Ausgabe; die zweite Instanz schreibt zusätzlich in eine Datei neben ihrem Ergebnis (ihr Fenster sieht niemand).
func say(a = "", b = "", c = "") -> void:
	var text := str(a) + str(b) + str(c)
	print(text)
	if _out != "":
		var f := FileAccess.open(_out + ".log", FileAccess.READ_WRITE if FileAccess.file_exists(_out + ".log") else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(text)
			f.close()


## Bild des Fensters speichern (je Name einmal).
func shot(name: String) -> void:
	if _shots == "" or _shot_done.has(name):
		return
	_shot_done[name] = true
	await frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		say("  - FEHLER: ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func wait_for(cond: Callable, ms := 8000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func press(cmd: StringName) -> void:
	router.pressed.emit(KEYBOARD, cmd)
	router.released.emit(KEYBOARD, cmd)


func lobby():
	return main._lobby_layer.get_child(0) if is_instance_valid(main._lobby_layer) and main._lobby_layer.get_child_count() > 0 else null


## Was beide Seiten am Ende gleich sehen müssen.
func summary(g) -> Dictionary:
	var vp: Array = []
	var built: Array = []
	for i in g.players.size():
		vp.append(int(g.total_vp(i)))
		built.append(g.players[i].card_count())
	return {"winner": int(g.winner), "turn": int(g.turn_number), "vp": vp, "cards": built,
		"buildings": g.buildings.size(), "roads": g.roads.size(), "storm": int(g.storm_hex)}


# --- Host -------------------------------------------------------------------------

func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	# Zwei Bots spielen schneller, als das Ratenlimit für Menschen erlaubt.
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	if not await strangers(s):
		return

	var out := ProjectSettings.globalize_path("user://online_game_guest_%d.json" % OS.get_process_id())
	_guest_out = out
	var args: Array = ["--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/online_game_test.tscn", "--", "--guest=" + s.code(), "--out=" + out]
	if _shots == "":
		args.push_front("--headless")
	else:
		args.push_front("1")
		args.push_front("--screen")
		args.append("--shots=" + _shots)
	var pid := OS.create_process(OS.get_executable_path(), args)
	say("    Protokoll des Gastes: ", out, ".log")
	if not check(pid > 0, "zweite Instanz (Gast) gestartet"):
		return
	# Der echte Gast: Der Gastgeber wird gefragt und nimmt an.
	check(await wait_for(func(): return lobby() != null and lobby().asking() != "", 30000), "Anfrage des Gastes beim Gastgeber")
	await frames(3)
	await shot("host_lobby_anfrage")
	press(&"accept")
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._seats.size() == 2, 30000), "Gast sitzt in der Lobby des Hosts")
	press(&"accept")
	press(&"x")
	press(&"x")
	# Sind alle bereit, startet die Lobby von selbst (Balken) – oder sofort mit Start.
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 20000), "alle vier Plätze bereit (Host, Gast, zwei Computer)")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null), "Host: Partie gestartet")
	if not is_instance_valid(main._game):
		OS.kill(pid)
		return
	var gs = main._game
	var g = gs.game
	var remote := -1
	for i in gs.seats.size():
		if gs.is_remote(i):
			remote = i
	check(remote >= 0 and not gs.is_cpu(remote), "ein Platz gehört dem Gast")
	_remote = remote
	eq(range(gs.seats.size()).filter(func(i): return gs.is_cpu(i)).size(), 2, "zwei Computerplätze")
	check(gs.can_save(), "der Host speichert die Partie")
	var seen := {"net": false, "remote_roll": false, "away": false, "away_moves": 0, "host_away": false,
		"host_back": false, "away_guest_steps": 0, "away_guest_roll": false, "resumed": false}
	var ok := await drive_host(gs, seen)
	# Nach dem Fortsetzen laufen Partie und Sitzung neu.
	check(seen.resumed, "Partie online gespeichert, mit neuem Code fortgesetzt und weitergespielt")
	if is_instance_valid(main._game) and main._game.game != null:
		gs = main._game
		g = gs.game
	if main.online() != null:
		s = main.online()
	check(ok, "Host: Partie läuft bis zum Ende durch")
	if not ok:
		OS.kill(pid)
		return
	eq(g.phase, Game.Phase.GAME_OVER, "Host: Spielende (Zug %d)" % g.turn_number)
	check(seen.net, "der Host hat auf Züge des Gastes gewartet")
	check(seen.remote_roll, "der Gast hat am Host gewürfelt")
	check(seen.host_back, "Host war rausgetabbt und ist zurück")
	check(seen.away_guest_roll, "Gast würfelt, während der Host rausgetabbt ist")
	check(seen.away_guest_steps >= 3, "Gast spielt weiter, während der Host rausgetabbt ist (%d Schritte)" % seen.away_guest_steps)
	check(seen.away, "Verbindung des Gastes riss ab: Der Computer hat den Platz vertreten")
	check(gs.is_remote(remote) and not gs.is_cpu(remote), "danach gehört der Platz wieder dem Gast")
	check(s.host.is_online(s.host.gid_of_seat(remote)), "Verbindung hält die ganze Partie")
	# Ergebnis der zweiten Instanz.
	check(await wait_for(func(): return FileAccess.file_exists(out), 60000), "Gast meldet sein Ergebnis")
	await frames(10)
	var data = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
	if data is Dictionary:
		var mine := summary(g)
		for k in mine:
			eq(JSON.stringify(data.summary.get(k)), JSON.stringify(JSON.parse_string(JSON.stringify(mine[k]))), "Gast sieht dasselbe Ende: %s" % k)
		eq(int(data.failed), 0, "Prüfungen beim Gast bestanden (%d)" % int(data.passed))
		check(int(data.requests) > 30, "der Gast hat über das Netz gespielt (%d Wünsche)" % int(data.requests))
		check(int(data.dice) > 10, "beim Gast liefen die Würfel (%d Würfe)" % int(data.dice))
		check(not bool(data.leak), "der Gast hat nie fremde Karten oder den Stapel gesehen")
		eq(int(data.reconnects), 1, "der Gast war einmal getrennt und kam auf seinen Platz zurück")
		eq(int(data.get("resumed", 0)), 1, "der Gast kam mit dem neuen Code in die fortgesetzte Partie")
		var gp: Dictionary = data.get("ptr", {})
		say("    Zeiger: Host %d Platzwahlen, sieht %d Bilder; Gast %d Platzwahlen, sieht %d Bilder" % [_ptr.picks, _ptr.seen, int(gp.get("picks", 0)), int(gp.get("seen", 0))])
		check(_ptr.picks > 0 and int(gp.get("seen", 0)) > 0, "Gast sieht den Zeiger des Hosts (%d Bilder, %d Platzwahlen)" % [int(gp.get("seen", 0)), _ptr.picks])
		check(int(gp.get("picks", 0)) > 0 and _ptr.seen > 0, "Host sieht den Zeiger des Gastes (%d Bilder, %d Platzwahlen)" % [_ptr.seen, int(gp.get("picks", 0))])
		eq(_ptr.own + int(gp.get("own", 0)), 0, "niemand sieht seinen eigenen Platz als fremden Zeiger")
		check(_ptr.stale <= 10 and int(gp.get("stale", 0)) <= 10, "Zeiger verschwinden beim Zugwechsel (Host %d, Gast %d Bilder)" % [_ptr.stale, int(gp.get("stale", 0))])
		say("    Partie: Zug %d, Sieger Platz %d; Gast: %d Wünsche, %d abgelehnt, %d Würfe, %d× abgeworfen" % [
			g.turn_number, g.winner, int(data.requests), int(data.rejects), int(data.dice), int(data.discards)])
		DirAccess.remove_absolute(out)
		if FileAccess.file_exists(out + ".code"):
			DirAccess.remove_absolute(out + ".code")
	else:
		check(false, "Ergebnis des Gastes lesbar")
		OS.kill(pid)
	# Zurück in die Lobby: Die Sitzung bleibt offen.
	main._show_lobby()
	await frames(5)
	check(main.online() != null and main.online().is_open() and lobby() != null, "nach der Partie zurück in der Online-Lobby")


## Online-Zeiger: Der Mensch am Zug fährt wie mit dem Stick über drei Plätze und hält jeden kurz (echte Zeit).
func point(gs, other: int) -> void:
	var ids: Array = gs._board_ids
	if ids.is_empty() or _ptr.picks >= POINT_PICKS or gs.pointer == null:
		return
	_ptr.picks += 1
	for k in 3:
		gs.view.set_selected(int(ids[(k * 7) % ids.size()]))
		var t := Time.get_ticks_msec() + 220
		while Time.get_ticks_msec() < t and is_instance_valid(gs):
			await get_tree().process_frame
			watch_pointer(gs, other)


## Was dieser Bildschirm an fremden Zeigern zeigt: nur den Platz am Zug, nie den eigenen.
func watch_pointer(gs, other: int) -> void:
	if not is_instance_valid(gs) or gs.pointer == null or gs.view == null:
		return
	var marks: Dictionary = gs.view.peer_marks()
	if marks.has(other):
		_ptr.seen += 1
		_ptr.kinds[str(marks[other][0])] = true
	var own: int = gs.net_seat if gs.net_client != null else range(gs.seats.size()).filter(func(i): return not gs.is_bot(i)).front()
	if marks.has(own):
		_ptr.own += 1
	if marks.keys().any(func(seat): return seat != gs.game.active):
		_ptr.run += 1
		_ptr.stale = maxi(_ptr.stale, _ptr.run)
	else:
		_ptr.run = 0


func drive_host(gs, seen: Dictionary) -> bool:
	gs.bot_delay = 0.0
	var me := Bot.new(21, Bot.load_weights())
	var g = gs.game
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		var now_sig := "%d|%d|%s|%d|%d" % [g.turn_number, g.phase, gs.mode, g.active, g.buildings.size() + g.roads.size()]
		if now_sig != sig:
			sig = now_sig
			changed = Time.get_ticks_msec()
			if seen.host_away and g.active == _remote:
				seen.away_guest_steps += 1
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		# Host tabbt raus (Züge AWAY_FROM bis AWAY_TO): Fokusverlust wie vom Betriebssystem, mit Fenster
		# zusätzlich echt minimiert. Der Gast muss in der Zeit weiter würfeln, bauen und handeln können.
		if not seen.host_away and not seen.host_back and g.turn_number >= AWAY_FROM:
			seen.host_away = true
			main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			check(Settings.background, "Host im Hintergrund: Fokusverlust erkannt")
			check(not get_tree().paused, "Host im Hintergrund: Online nie pausiert")
			check(Engine.max_fps >= 30, "Host im Hintergrund: Takt mindestens 30 Bilder (ist %d)" % Engine.max_fps)
			if DisplayServer.get_name() != "headless":
				check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "Host im Hintergrund: ohne Vsync")
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		elif seen.host_away and g.turn_number >= AWAY_TO:
			seen.host_away = false
			seen.host_back = true
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			main.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
			check(not Settings.background, "Host wieder im Vordergrund")
		# Speichern → Laden → Hosten: in der Aktionsphase des eigenen Zugs, wenn der Gast verbunden ist.
		if not seen.resumed and seen.host_back and g.turn_number >= RESUME_TURN and g.phase == Game.Phase.MAIN \
				and gs.mode == "widget" and not gs.is_remote(g.active) and not gs.is_cpu(g.active) \
				and not gs.seats.any(func(e): return bool(e.get("away", false))):
			seen.resumed = true
			if not await resume_host(gs):
				return false
			gs = main._game
			gs.bot_delay = 0.0
			g = gs.game
			changed = Time.get_ticks_msec()
			continue
		if g.phase == Game.Phase.GAME_OVER:
			return true
		if not is_instance_valid(gs):
			return false
		watch_pointer(gs, _remote)
		if gs.mode == "net":
			seen.net = true
		if gs.mode == "throwing" and gs.is_remote(gs.mode_player):
			seen.remote_roll = true
			if seen.host_away:
				seen.away_guest_roll = true
		if gs.seats.any(func(e): return bool(e.get("away", false))):
			if not seen.away:
				shot("s4_01_host_gast_getrennt")
			seen.away = true
		if _shots != "" and g.turn_number >= 3 and gs.mode == "net" and g.phase == Game.Phase.MAIN:
			shot("s3_01_host_wartet_auf_gast")
		match gs.mode:
			"intro":
				router.pressed.emit(gs.intro_device(), &"accept")
				router.released.emit(gs.intro_device(), &"accept")
			"rolling":
				if not gs.is_ai(gs.mode_player):
					press(&"accept")
			"cover":
				press(&"accept")
			"offer":
				press(&"back" if i % 3 else &"accept")
			"board", "widget":
				var who := Bot.actor(g)
				if not gs.is_bot(who):
					if gs.mode == "board" and g.phase != Game.Phase.DISCARD:
						await point(gs, _remote)
						if not is_instance_valid(gs) or gs.mode != "board":
							continue
					me.step(g)
					gs._advance()
	say("  Host hängt: Zug %d, Phase %d, Modus %s, Platz %d" % [g.turn_number, g.phase, gs.mode, gs.mode_player])
	return false


## Host speichert mitten in der Partie, beendet die Sitzung (die Gäste landen in der Code-Eingabe) und setzt den
## Spielstand unter „Online fortsetzen“ fort: Der Platz des Gastes wartet, bis er mit dem neuen Code anfragt.
func resume_host(gs) -> bool:
	var before := summary(gs.game)
	var slot: int = gs.save_slot
	check(gs.save_now() == "", "Host speichert mitten in der Online-Partie (Zug %d)" % before.turn)
	var info: Dictionary = SaveSlots.read(slot)
	check(bool(info.meta.get("online", false)), "Spielstand ist als Online-Partie gekennzeichnet")
	var marked: Array = range(info.data.seats.size()).filter(func(i): return bool(info.data.seats[i].get("online", false)))
	eq(marked, [_remote], "im Spielstand ist nur der Platz des Gastes ein Online-Platz")
	main._show_menu()
	await frames(5)
	check(MainMenu.resumable().has(slot), "„Online fortsetzen“ bietet den Spielstand an")
	main._resume_online(KEYBOARD, slot)
	await frames(5)
	var assign = lobby()
	if not check(assign is SeatAssign and assign.net and main.online() != null and main.online().role == "host", "Platzwahl zum Fortsetzen offen"):
		return false
	var s: OnlineSession = main.online()
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	eq(assign.net_seats(), [_remote], "der Platz des Gastes wartet auf ihn")
	# Der Host nimmt seinen eigenen Platz; ohne den Gast geht es noch nicht los.
	press(&"accept")
	press(&"accept")
	await frames(3)
	check(not is_instance_valid(main._game), "ohne den Gast startet die fortgesetzte Partie nicht")
	await shot("s5_01_host_fortsetzen_wartet")
	var f := FileAccess.open(_guest_out + ".code", FileAccess.WRITE)
	f.store_string(s.code())
	f.close()
	check(await wait_for(func(): return is_instance_valid(assign) and assign.asking() != "", 60000), "Gast fragt mit dem neuen Code an")
	eq(assign.asked_seat(), _remote, "die Anfrage zeigt den alten Platz des Gastes")
	await shot("s5_02_host_fortsetzen_anfrage")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000), "fortgesetzte Partie läuft")
	if not is_instance_valid(main._game):
		return false
	var g = main._game.game
	eq(int(g.turn_number), int(before.turn), "es geht im gespeicherten Zug weiter")
	eq(JSON.stringify(summary(g).vp), JSON.stringify(before.vp), "Siegpunkte wie beim Speichern")
	check(main._game.is_remote(_remote) and not main._game.is_cpu(_remote), "der Platz gehört wieder dem Gast")
	check(await wait_for(func(): return s.host.is_online(s.host.gid_of_seat(_remote)), 10000), "Gast ist in der fortgesetzten Partie verbunden")
	return true


# --- Gast -------------------------------------------------------------------------

## So oft leuchtete beim Gast eine Volksfähigkeit auf (auch nach dem Wiederverbinden, dann neuer Bildschirm).
var _flashes := 0
## Host: Platz des Gastes (für die Zeiger-Prüfung).
var _remote := -1


func run_guest() -> void:
	main._show_menu()
	await frames(3)
	main._join_online(KEYBOARD, _code)
	check(await wait_for(func(): return lobby() != null and lobby().net_role == "guest", 20000), "Gast: Lobby des Hosts offen")
	if lobby() == null:
		_report({})
		return
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._net_seat_mine() >= 0), "Gast: eigener Platz bekannt")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000), "Gast: Partie gestartet")
	if not is_instance_valid(main._game):
		_report({})
		return
	var gs = main._game
	var g = gs.game
	var c = main.online().client
	eq(gs.net_seat, int(c.seat), "Gast kennt seinen Platz")
	check(gs.is_remote(0) and not gs.is_remote(gs.net_seat), "alle anderen Plätze sind entfernt")
	check(not gs.can_save(), "der Gast speichert nicht (das macht der Host)")
	_watch_client(c)
	gs.hud.ability_ready.connect(func(_p): _flashes += 1)
	var ok := await drive_guest(c)
	if main.online() != null:
		c = main.online().client
	check(_flashes > 0, "Gast: Volksfähigkeit leuchtet beim Bereitwerden auf (%d-mal)" % _flashes)
	check(ok, "Gast: Partie läuft bis zum Ende durch")
	gs = main._game
	g = c.game
	check(gs != null and g != null and g.phase == Game.Phase.GAME_OVER, "Gast: Spielende")
	if gs != null and g != null:
		eq(g.players.map(func(p): return gs.hud._players_row.get_child(p.index).get_node("AbilityMark").charge), g.players.map(func(p): return p.ability_charge),
			"Gast: Laderinge aller Spieler stimmen")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.mode == "gameover", 60000), "Gast: Siegbildschirm")
	if _shots != "":
		await get_tree().create_timer(20.0).timeout
		await shot("s3_04_gast_sieg")
	_report(summary(g) if g != null else {})


func _watch_client(c) -> void:
	c.applied.connect(func(_m):
		if _leaks(c):
			_stats.leak = true)
	c.rejected.connect(func(_id, err):
		_stats.rejects += 1
		say("    abgelehnt: ", err))
	c.dice.connect(func(_p, _d): _stats.dice += 1)


## Gast: Der Host hat die Partie beendet, um sie online fortzusetzen. Mit dem neuen Code (Datei vom Host) beitreten;
## der Host nimmt an, und es geht auf dem alten Platz weiter. Liefert den neuen Client oder null.
func guest_resume(seat: int):
	_stats.resumed += 1
	check(await wait_for(func(): return FileAccess.file_exists(_out + ".code"), 90000), "Gast: neuer Code vom Host")
	if not FileAccess.file_exists(_out + ".code"):
		return null
	await frames(5)
	main._join_online(KEYBOARD, FileAccess.get_file_as_string(_out + ".code").strip_edges())
	var back := func() -> bool:
		var o = main.online()
		return o != null and o.client != null and o.client.game != null and is_instance_valid(main._game) \
			and main._game.game != null and main._game.game == o.client.game
	if not check(await wait_for(back, 90000), "Gast: mit dem neuen Code zurück in der Partie"):
		return null
	var c = main.online().client
	check(main._game.net_seat == seat, "Gast sitzt in der fortgesetzten Partie auf seinem alten Platz")
	_watch_client(c)
	main._game.hud.ability_ready.connect(func(_p): _flashes += 1)
	await shot("s5_03_gast_fortgesetzt")
	return c


## Gast: Platz des Menschen am Host (kein Computer, nicht der eigene).
func _host_seat(gs) -> int:
	for i in gs.seats.size():
		if i != gs.net_seat and not gs._computer_seat(i):
			return i
	return -1


func _report(sum: Dictionary) -> void:
	if _out == "":
		return
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"summary": sum, "passed": passed, "failed": failed + (1 if sum.is_empty() else 0), "requests": _stats.requests,
			"rejects": _stats.rejects, "leak": _stats.leak, "dice": _stats.dice, "discards": _stats.discards, "reconnects": _stats.reconnects,
			"resumed": _stats.resumed,
			"ptr": {"seen": _ptr.seen, "own": _ptr.own, "stale": _ptr.stale, "picks": _ptr.picks}}))
		f.close()


func _leaks(c) -> bool:
	var g = c.game
	if g == null or g.phase == Game.Phase.GAME_OVER:
		return false
	for i in g.players.size():
		if i == c.seat:
			continue
		for card in g.players[i].dev_cards:
			if card.type != "hidden":
				return true
	return g.dev_deck.any(func(card): return card != "hidden")


func drive_guest(c) -> bool:
	var gs = main._game
	gs.bot_delay = 0.0
	var me := Bot.new(22, Bot.load_weights())
	var g = gs.game
	var seat: int = gs.net_seat
	var cut := false
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		var now_sig := "getrennt" if not is_instance_valid(gs) else "%d|%d|%s|%d|%d" % [g.turn_number, g.phase, gs.mode, g.active, g.buildings.size() + g.roads.size()]
		if now_sig != sig:
			sig = now_sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if main.online() == null and _stats.resumed == 0 and g != null and g.turn_number >= RESUME_TURN:
			# Der Host setzt die Partie online fort: mit dem neuen Code zurück.
			c = await guest_resume(seat)
			if c == null:
				return false
			gs = main._game
			gs.bot_delay = 0.0
			g = gs.game
			changed = Time.get_ticks_msec()
			continue
		if main.online() == null:
			say("  Gast: Verbindung weg")
			return false
		if main.online().is_reconnecting() or not c.is_up() or not is_instance_valid(gs) or c.game != g:
			# Getrennt: warten, bis die Sitzung von selbst zurück ist und der Bildschirm neu steht.
			if is_instance_valid(main._game) and main._game != gs and main._game.game != null and c.is_up():
				gs = main._game
				gs.bot_delay = 0.0
				g = gs.game
				_stats.reconnects += 1
				gs.hud.ability_ready.connect(func(_p): _flashes += 1)
				check(gs.net_seat == seat, "nach dem Wiederverbinden derselbe Platz")
				changed = Time.get_ticks_msec()
			continue
		if not cut and g.turn_number >= CUT_TURN and g.phase == Game.Phase.MAIN and g.active != seat and not c.waiting():
			# Verbindung kappen (wie ein WLAN-Aussetzer); die Sitzung verbindet sich selbst neu.
			cut = true
			c.close()
			c._on_down("Die Verbindung wurde getrennt.")
			shot("s4_02_gast_verbindet_neu")
			check(main.online().is_reconnecting(), "Gast: Sitzung versucht neu zu verbinden")
			main.online()._retry_next = Time.get_ticks_msec() + 4000
			continue
		if g.phase == Game.Phase.GAME_OVER:
			return true
		watch_pointer(gs, _host_seat(gs))
		if c.waiting() or gs.is_paused():
			continue
		if _shots != "" and g.turn_number >= 3 and g.phase == Game.Phase.MAIN:
			if gs.mode == "widget" and gs.mode_player == seat:
				await shot("s3_02_gast_am_zug")
			elif gs.mode == "net":
				shot("s3_03_gast_wartet_auf_mitspieler")
		match gs.mode:
			"intro":
				router.pressed.emit(gs.intro_device(), &"accept")
				router.released.emit(gs.intro_device(), &"accept")
			"rolling":
				if gs.mode_player == seat:
					press(&"accept")
					if c.waiting():
						_stats.requests += 1
			"cover":
				press(&"accept")
			"summary":
				# Tafel „Seit deinem Zug“: Nach dem Wiederverbinden steht der neue Spielbildschirm kurz im
				# gewöhnlichen Tempo da und kann sie vor dem eigenen Wurf zeigen. Weiter wie ein Spieler mit A.
				press(&"accept")
				_stats.summaries += 1
			"offer":
				press(&"back" if i % 3 else &"accept")
				if c.waiting():
					_stats.requests += 1
			"board", "widget":
				if gs.mode_player != seat:
					continue
				var r := {}
				if g.phase == Game.Phase.DISCARD:
					# Abwerfen, auch wenn am Host gerade ein anderer an der Reihe ist (alle gleichzeitig).
					if not g.discard_queue.has(seat):
						continue
					var need: int = g.discard_needed[seat]
					var counts: Array = [0, 0, 0, 0, 0]
					for k in 5:
						var take: int = mini(need, int(g.players[seat].res[k]))
						counts[k] = take
						need -= take
					r = g.discard(seat, counts)
					_stats.discards += 1
				elif Bot.actor(g) == seat:
					if gs.mode == "board":
						await point(gs, _host_seat(gs))
						if not is_instance_valid(gs) or gs.mode != "board" or c.waiting() or not c.is_up():
							continue
					r = me.step(g)
				else:
					continue
				if r.get("pending", false):
					_stats.requests += 1
				gs._advance()
	say("  Gast hängt: Zug %d, Phase %d, Modus %s, Platz %d, offen %s, Eingang %d" % [g.turn_number, g.phase, gs.mode, gs.mode_player, c.waiting(), c.inbox.size()])
	say("    gelandet %s, Würfel %s, Eingang: %s" % [gs._landed_pending, gs.view.dice_mode(), str(c.inbox.slice(0, 5).map(func(m): return [m.t, m.get("re", ""), m.get("ev", []).map(func(e): return e[0])]))])
	return false


## Vor dem echten Gast: ein falscher Code (niemand wird gefragt) und ein Fremder mit dem richtigen Code, den der
## Gastgeber ablehnt. Beide laufen als zweite Sitzung in diesem Prozess über den Rundruf im eigenen Netz.
func strangers(s: OnlineSession) -> bool:
	var lb = lobby()
	var seats: int = lb._seats.size()
	var wrong := OnlineSession.new()
	add_child(wrong)
	var w_why := [""]
	wrong.guest_closed.connect(func(w): w_why[0] = w)
	# Gleicher Treffpunkt (erste drei Zeichen), Rest falsch: Der Host antwortet, aber ohne den Code öffnet der
	# Fremde die Antwort nicht.
	var rest := ""
	for ch in s.code_text.substr(3):
		rest += NetCode.ALPHABET[(NetCode.ALPHABET.find(ch) + 1) % NetCode.ALPHABET.length()]
	eq(wrong.join(s.code_text.left(3) + rest, "Rater"), "", "Fremder versucht einen falschen Code")
	check(await wait_for(func(): return w_why[0] != "", 30000), "falscher Code: der Versuch endet")
	eq(w_why[0], OnlineSession.WHY_NOBODY, "Meldung: Code stimmt nicht oder Spiel nicht mehr offen")
	eq(lb.asking(), "", "beim falschen Code wird der Gastgeber nicht gefragt")
	eq(lb._seats.size(), seats, "niemand Neues in der Lobby")
	wrong.close()
	wrong.queue_free()
	var eve := OnlineSession.new()
	add_child(eve)
	var e_why := [""]
	eve.guest_closed.connect(func(w): e_why[0] = w)
	eve.join(s.code(), "Fremd")
	if not check(await wait_for(func(): return lb.asking() == "Fremd", 30000), "Anfrage „Fremd möchte mitspielen“"):
		return false
	await frames(3)
	await shot("host_lobby_fremd")
	press(&"back")
	check(await wait_for(func(): return e_why[0] != "", 15000), "abgelehnt: die Verbindung endet")
	eq(e_why[0], NetHost.WHY_REFUSED, "der Fremde erfährt: der Gastgeber hat abgelehnt")
	eq(lb._seats.size(), seats, "die Lobby bleibt, wie sie war")
	eve.close()
	eve.queue_free()
	await frames(2)
	return true
