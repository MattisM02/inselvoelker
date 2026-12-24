extends Node
## Dorf (Aufbau NEU) online mit zwei echten Instanzen des Spiels auf diesem Rechner: Dieser Prozess ist der Host, er
## startet einen zweiten Prozess als Gast (--guest=CODE). Beide laufen mit dem echten Hauptprogramm (Lobby,
## Dorf-Bildschirm) und spielen über die verschlüsselte Verbindung auf 127.0.0.1: Host-Mensch, Gast und zwei
## Computer. Die Menschen steuert je ein Computer über denselben Weg wie die Bedienung (beim Gast geht jeder Befehl
## als Wunsch an den Host). Dabei: Modus in der Lobby wählen, das Menü hält die Uhr nicht an, die Verbindung des
## Gastes reißt einmal ab (der Computer vertritt ihn), die Prüfsummen des Hosts stimmen beim Gast.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/dorf_online_test.tscn

const DBot = preload("res://scripts/dorf/d_bot.gd")
const DScreen = preload("res://scripts/dorf/d_screen.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KEYBOARD := -1
const TIME_SCALE := 8.0
const LIMIT_MS := 150000
const STUCK_MS := 40000
## So weit spielt der Gast (Zeitschritte), dann schreibt er seinen Bericht.
const UNTIL_TICK := 2400
## Hier trennt der Gast einmal die Verbindung.
const CUT_TICK := 1000

var passed := 0
var failed := 0
var router: Node
var main
var _code := ""
var _out := ""
var _saves := ""
var _stats := {"requests": 0, "reconnects": 0, "rejected": 0}
var _next_note := 0


func _ready() -> void:
	ErrorGuard.install()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--guest="):
			_code = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	var guest := _code != ""
	_saves = TestSaves.isolate("dorf_online_guest_saves" if guest else "dorf_online_host_saves")
	OnlineSession.internet_enabled = false
	OnlineSession.bind_address = "127.0.0.1"
	MainMenu.online_enabled = true
	MainMenu.force_dev = true
	PlayerNames.path = ""
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = _saves
	main.game_seed = 9
	add_child(main)
	await frames(5)
	if guest:
		await run_guest()
	else:
		await run_host()
	Engine.time_scale = 1.0
	main.queue_free()
	await frames(3)
	TestSaves.clear(_saves)
	say("DORF_ONLINE_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" (Gast)" if guest else "", passed, failed])
	get_tree().quit(ErrorGuard.code(failed == 0))


func say(a = "", b = "", c = "") -> void:
	var text := str(a) + str(b) + str(c)
	print(text)
	if _out != "":
		var f := FileAccess.open(_out + ".log", FileAccess.READ_WRITE if FileAccess.file_exists(_out + ".log") else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(text)
			f.close()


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


## Der Mensch an diesem Gerät, gespielt von einem Computer über den Weg der Bedienung (DScreen._cmd).
func _pilot(gs) -> DBot:
	var bot := DBot.new(gs.game, gs.me, "hard")
	if "ops" in gs.game:
		# Beim Gast ist der Pilot nur Hand am Gerät: Am Abbild ändert er nichts (der Host kennt ihn nicht).
		gs.game.players[gs.me].auto = false
	bot.act = func(a: String, args: Array):
		if gs._cmd(a, args):
			_stats.requests += 1
	return bot


# ------------------------------------------------------------------ Host

func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	var out := ProjectSettings.globalize_path("user://dorf_online_guest_%d.json" % OS.get_process_id())
	var args: Array = ["--headless", "--audio-driver", "Dummy", "--log-file", out + ".godot.log", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/dorf_online_test.tscn", "--", "--guest=" + s.code(), "--out=" + out]
	var pid := OS.create_process(OS.get_executable_path(), args)
	say("    Protokoll des Gastes: ", out, ".log")
	if not check(pid > 0, "zweite Instanz (Gast) gestartet"):
		return
	check(await wait_for(func(): return lobby() != null and lobby().asking() != "", 30000), "Anfrage des Gastes beim Gastgeber")
	await frames(3)
	press(&"accept")
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._seats.size() == 2, 30000), "Gast sitzt in der Lobby des Hosts")
	press(&"accept")
	for k in 8:
		if lb.dorf:
			break
		press(&"right")
		await frames(2)
	check(lb.dorf and not lb.aufbau and not lb.archipel, "Host hat in der Lobby Aufbau NEU gewählt")
	eq(str(lb.net_state().get("mode", "")), "dorf", "die Lobby meldet den Modus an die Gäste")
	press(&"x")
	press(&"x")
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 30000), "alle vier Plätze bereit (Host, Gast, zwei Computer)")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null), "Host: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is DScreen, "Host: Dorf-Bildschirm"):
		OS.kill(pid)
		return
	var gs = main._game
	var g = gs.game
	var remote := -1
	for i in gs.seats.size():
		if bool(gs.seats[i].get("net", false)):
			remote = i
	check(remote >= 0 and remote != gs.me, "ein Platz gehört dem Gast, einer dem Host")
	eq(gs.bots.size(), 2, "zwei Computerplätze")
	check(gs.kit != null and g.journal != null, "Host schreibt mit")
	check(gs.pane == null, "online kein geteilter Bildschirm")
	check(not gs.saves(), "online wird nicht gespeichert")
	Engine.time_scale = TIME_SCALE
	var bot := _pilot(gs)
	var until := Time.get_ticks_msec() + LIMIT_MS
	var seen_away := false
	var paused_at := -1
	while Time.get_ticks_msec() < until and not FileAccess.file_exists(out):
		await get_tree().process_frame
		if not is_instance_valid(gs) or main.online() == null:
			check(false, "Host: Partie weg")
			break
		if g.tick > 300 and paused_at < 0:
			press(&"start")
			await frames(2)
			check(gs.is_paused(), "Host: Menü offen")
			paused_at = g.tick
			await wait_for(func(): return g.tick >= paused_at + 15, 20000)
			check(g.tick >= paused_at + 15, "die Partie läuft mit offenem Menü weiter")
			gs.close_pause()
			await frames(2)
		if Time.get_ticks_msec() >= _next_note:
			_next_note = Time.get_ticks_msec() + 5000
			say("    Host: Schritt %d, Gäste-Puffer %s" % [g.tick, str(gs.away)])
		if not gs.away.is_empty() and not seen_away:
			seen_away = true
			check(gs.away.has(remote) and gs.bots.has(remote), "Host: Der Computer vertritt den getrennten Gast")
		bot.tick()
	Engine.time_scale = 1.0
	check(seen_away, "Host hat gesehen, dass der Gast getrennt war")
	check(await wait_for(func(): return gs.away.is_empty() and not gs.bots.has(remote), 5000), "nach der Rückkehr spielt der Gast wieder selbst")
	var rep = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
	if not check(rep is Dictionary, "Bericht des Gastes lesbar"):
		OS.kill(pid)
		return
	eq(int(rep.failed), 0, "beim Gast ist nichts fehlgeschlagen (siehe %s.log)" % out)
	check(int(rep.checked) >= 30, "Prüfsummen des Hosts stimmten beim Gast (%d)" % int(rep.checked))
	check(int(rep.requests) > 10, "der Gast hat über die Leitung gespielt (%d Wünsche)" % int(rep.requests))
	eq(int(rep.reconnects), 1, "der Gast war einmal getrennt und kam von selbst zurück")
	check(g.buildings.filter(func(b): return int(b.p) == remote).size() > 1, "der Gast hat mitgebaut")
	say("    Host %d Befehle, Gast %d Wünsche (%d abgelehnt), %d Prüfsummen, Schritt %d" % [_stats.requests, int(rep.requests),
		int(rep.rejected), int(rep.checked), g.tick])
	await wait_for(func(): return not OS.is_process_running(pid), 15000)
	if OS.is_process_running(pid):
		OS.kill(pid)


# ------------------------------------------------------------------ Gast

func run_guest() -> void:
	main._show_menu()
	await frames(3)
	main._join_online(KEYBOARD, _code)
	check(await wait_for(func(): return lobby() != null and lobby().net_role == "guest", 20000), "Gast: Lobby des Hosts offen")
	if lobby() == null:
		_report(0, false)
		return
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._net_seat_mine() >= 0), "Gast: eigener Platz bekannt")
	check(await wait_for(func(): return lb.dorf, 30000), "Gast sieht in der Lobby: Der Host hat Aufbau NEU gewählt")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000), "Gast: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is DScreen, "Gast: Dorf-Bildschirm"):
		_report(0, false)
		return
	var gs = main._game
	var c = main.online().client
	eq(gs.me, int(c.seat), "Gast kennt seinen Platz")
	check("ops" in gs.game and gs.kit == null, "Gast spielt ein Abbild nach")
	eq(gs.bots.size(), 0, "beim Gast denkt kein Computer")
	c.rejected.connect(func(_id, _err): _stats.rejected += 1)
	say("    Gast: Partie läuft (Platz %d, Schritt %d)" % [gs.me, gs.game.tick])
	Engine.time_scale = TIME_SCALE
	var g = gs.game
	var bot := _pilot(gs)
	var cut := false
	var paused := false
	var checked := 0
	var until := Time.get_ticks_msec() + LIMIT_MS
	var tick := -1
	var changed := Time.get_ticks_msec()
	var done := false
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if main.online() == null:
			check(false, "Gast: Verbindung weg")
			break
		if is_instance_valid(gs) and g.tick != tick:
			tick = g.tick
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			say("  Gast hängt: Schritt %d, Eingang %d, wartend %d" % [g.tick, c.inbox.size(), g.ops.size()])
			break
		if main.online().is_reconnecting() or not c.is_up() or not is_instance_valid(gs) or c.game != g:
			if Time.get_ticks_msec() >= _next_note:
				_next_note = Time.get_ticks_msec() + 5000
				say("    Gast wartet: neu %s, oben %s, Bild %s, gleiche Partie %s, Schritt %d" % [str(main.online().is_reconnecting()), str(c.is_up()),
					str(is_instance_valid(gs)), str(c.game == g), g.tick])
				say("      Bildschirm %s, dessen Partie = Client %s, Client-Schritt %s, Wünsche-Abbild %s" % [str(main._game), str(is_instance_valid(main._game) and main._game.game == c.game),
					str(c.game.tick if c.game != null else -1), str(c.game.desync if c.game != null else null)])
			if is_instance_valid(main._game) and main._game != gs and main._game.game != null and c.is_up() and main._game.game == c.game:
				checked += g.checked
				gs = main._game
				g = gs.game
				bot = _pilot(gs)
				_stats.reconnects += 1
				eq(gs.me, int(c.seat), "nach dem Wiederverbinden derselbe Platz")
				changed = Time.get_ticks_msec()
			continue
		if g.desync:
			continue
		if Time.get_ticks_msec() >= _next_note:
			_next_note = Time.get_ticks_msec() + 5000
			say("    Gast: Schritt %d, wartend %d, Eingang %d, Prüfsummen %d" % [g.tick, g.ops.size(), c.inbox.size(), g.checked])
		if g.tick >= UNTIL_TICK:
			done = true
			break
		if not paused and g.tick > 400:
			paused = true
			press(&"start")
			await frames(2)
			check(gs.is_paused(), "Gast: Menü offen")
			var at: int = g.tick
			await wait_for(func(): return g.tick >= at + 15, 20000)
			check(g.tick >= at + 15, "Gast: die Partie läuft mit offenem Menü weiter")
			gs.close_pause()
			await frames(2)
			continue
		if not cut and g.tick >= CUT_TICK:
			# Verbindung mitten in der Partie kappen (wie ein WLAN-Aussetzer); die Sitzung verbindet sich selbst neu.
			cut = true
			c.close()
			c._on_down("Die Verbindung wurde getrennt.")
			await frames(3)
			check(main.online().is_reconnecting(), "Gast: Sitzung versucht neu zu verbinden")
			var before: int = g.checksum()
			gs._cmd("train", [])
			eq(int(g.checksum()), before, "ohne Verbindung ändert der Gast nichts am Stand")
			main.online()._retry_next = Time.get_ticks_msec() + 5000
			continue
		bot.tick()
	Engine.time_scale = 1.0
	check(done, "Gast: bis Schritt %d gespielt" % UNTIL_TICK)
	check(is_instance_valid(gs) and not g.desync, "Abbild des Gastes blieb gleich dem Host")
	_report(checked + (g.checked if g != null else 0), done)
	await wait_for(func(): return false, 1500)


func _report(checked: int, done: bool) -> void:
	if _out == "":
		return
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"checked": checked, "passed": passed, "failed": failed + (0 if done else 1),
			"requests": _stats.requests, "reconnects": _stats.reconnects, "rejected": _stats.rejected}))
		f.close()
