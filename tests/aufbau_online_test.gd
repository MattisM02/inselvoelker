extends Node
## Aufbau online mit zwei echten Instanzen des Spiels auf diesem Rechner: Dieser Prozess ist der Host, er startet
## einen zweiten Prozess als Gast (--guest=CODE). Beide laufen mit dem echten Hauptprogramm (Lobby, Aufbau-Bildschirm)
## und spielen über die verschlüsselte Verbindung auf 127.0.0.1 eine ganze Partie: Host-Mensch, Gast und zwei
## Computer. Die Menschen steuert je ein Computer über denselben Weg wie die Bedienung (beim Gast geht jeder Befehl
## als Wunsch an den Host). Dabei: Modus in der Lobby wählen, Startplätze über die Leitung, das Menü hält die Uhr
## nicht an, die Verbindung des Gastes reißt einmal ab (der Computer vertritt ihn), am Ende zurück in die Lobby.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/aufbau_online_test.tscn
## Mit Fenster und Bildern: … --screen 1 res://tests/aufbau_online_test.tscn -- --shots=ORDNER

const BBot = preload("res://scripts/aufbau/b_bot.gd")
const BScreen = preload("res://scripts/aufbau/b_screen.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const KEYBOARD := -1
const TIME_SCALE := 10.0
const LIMIT_MS := 420000
## So lange darf sich am Spielstand nichts tun (echte Zeit), bevor der Test aufgibt.
const STUCK_MS := 40000
## Der Gast trennt an diesem Tag einmal die Verbindung und kommt nach ein paar Sekunden zurück.
const CUT_DAY := 4

var passed := 0
var failed := 0
var router: Node
var main
var _code := ""
var _out := ""
var _saves := ""
## --shots=ORDNER (nur mit Fenster, ohne --headless): Bilder beider Seiten.
var _shots := ""
var _shot_done := {}
var _stats := {"requests": 0, "reconnects": 0, "rejected": 0}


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
	_saves = TestSaves.isolate("aufbau_online_guest_saves" if guest else "aufbau_online_host_saves")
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
	say("AUFBAU_ONLINE_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" (Gast)" if guest else "", passed, failed])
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


## Bild des Fensters speichern (je Name einmal).
func shot(name: String) -> void:
	if _shots == "" or _shot_done.has(name):
		return
	_shot_done[name] = true
	var scale := Engine.time_scale
	Engine.time_scale = 1.0
	await frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))
	Engine.time_scale = scale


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
	var out := {"tick": int(g.tick), "sum": int(g.checksum()), "winner": int(g.winner), "phase": str(g.phase), "vp": [], "res": [], "names": []}
	for p in g.players.size():
		out.vp.append(int(g.vp(p)))
		out.res.append(Array(g.players[p].res).map(func(x): return int(x)))
		out.names.append(str(g.players[p].player_name))
	return out


## Der Mensch an diesem Gerät, gespielt von einem Computer über den Weg der Bedienung (BScreen._cmd).
func _pilot(gs) -> BBot:
	var bot := BBot.new(gs.game, gs.me, "hard")
	bot.act = func(a: String, args: Array):
		if gs._cmd(a, args, ""):
			_stats.requests += 1
	return bot


## Startplatz setzen, wenn dieser Mensch dran ist.
func _setup_step(gs, bot: BBot) -> void:
	if gs.mode == "setup" and gs.game.phase == "setup" and gs.game.setup_player() == gs.me and not gs._setup_sent:
		var c: Array = bot.setup_choice()
		if gs._cmd("setup_place", [int(c[0]), int(c[1])], ""):
			_stats.requests += 1


# ------------------------------------------------------------------ Host

func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	var out := ProjectSettings.globalize_path("user://aufbau_online_guest_%d.json" % OS.get_process_id())
	var args: Array = ["--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/aufbau_online_test.tscn", "--", "--guest=" + s.code(), "--out=" + out]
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
	check(await wait_for(func(): return lobby() != null and lobby().asking() != "", 30000), "Anfrage des Gastes beim Gastgeber")
	await frames(3)
	press(&"accept")
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._seats.size() == 2, 30000), "Gast sitzt in der Lobby des Hosts")
	check(lb.mode_choice and lb.aufbau_choice and not lb.aufbau, "Host darf den Modus wählen; Aufbau steht zur Wahl")
	press(&"accept")
	for k in 6:
		if lb.aufbau:
			break
		press(&"right")
		await frames(2)
	check(lb.aufbau and not lb.archipel, "Host hat in der Lobby den Modus Aufbau gewählt")
	eq(str(lb.net_state().get("mode", "")), "aufbau", "die Lobby meldet den Modus an die Gäste")
	await shot("b1_host_lobby_aufbau")
	press(&"x")
	press(&"x")
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 30000), "alle vier Plätze bereit (Host, Gast, zwei Computer)")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null), "Host: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is BScreen, "Host: Aufbau-Bildschirm"):
		OS.kill(pid)
		return
	var gs = main._game
	var g = gs.game
	var remote := -1
	for i in gs.seats.size():
		if bool(gs.seats[i].get("net", false)):
			remote = i
	check(remote >= 0 and gs.me >= 0 and remote != gs.me, "ein Platz gehört dem Gast, einer dem Host")
	eq(gs.bots.size(), 2, "zwei Computerplätze")
	check(gs.kit != null and g.journal != null, "Host schreibt mit")
	check(gs.hud.menu_only and gs.hud.over_rows == ["Revanche", "Lobby"], "Host: Menü ohne Pause, am Ende Revanche oder Lobby")
	Engine.time_scale = TIME_SCALE
	var ok := await drive_host(gs, remote)
	Engine.time_scale = 1.0
	check(ok, "Host: Partie läuft bis zum Ende durch")
	eq(str(g.phase), "over", "Host: Spielende")
	check(await wait_for(func(): return gs.mode == "over" and gs.hud.over, 20000), "Host: Siegtafel")
	await shot("b6_host_siegtafel")
	check(s.host.is_online(s.host.gid_of_seat(remote)), "der Gast ist bis zum Schluss verbunden")
	# Kurz warten (der Gast liest das Ende), dann geht der Gastgeber mit allen zurück in die Lobby.
	await wait_for(func(): return false, 2500)
	var mine := summary(g)
	gs.hud.over_sel = 1
	press(&"accept")
	check(await wait_for(func(): return lobby() != null and not is_instance_valid(main._game), 20000), "Host: zurück in der Lobby")
	check(lobby() != null and lobby().aufbau, "die Lobby steht wieder auf Aufbau")
	check(await wait_for(func(): return FileAccess.file_exists(out), 90000), "Bericht des Gastes liegt vor")
	var rep = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
	if not check(rep is Dictionary, "Bericht des Gastes lesbar"):
		OS.kill(pid)
		return
	eq(int(rep.failed), 0, "beim Gast ist nichts fehlgeschlagen (siehe %s.log)" % out)
	var theirs: Dictionary = rep.summary
	# Der Bericht kam als JSON (Zahlen als Kommazahlen): den eigenen Stand für den Vergleich genauso schicken.
	var same: Dictionary = JSON.parse_string(JSON.stringify(mine))
	for k in ["tick", "sum", "winner", "phase", "vp", "res", "names"]:
		eq(JSON.stringify(theirs.get(k)), JSON.stringify(same[k]), "Gast und Host am Ende gleich: %s" % k)
	check(int(rep.requests) > 15, "der Gast hat über die Leitung gespielt (%d Wünsche)" % int(rep.requests))
	eq(int(rep.reconnects), 1, "der Gast war einmal getrennt und kam von selbst zurück")
	check(bool(rep.lobby), "auch der Gast ist zurück in der Lobby")
	check(mine.vp[remote] >= 3, "der Gast hat mitgebaut (%d Punkte)" % mine.vp[remote])
	say("    Host %d Befehle, Gast %d Wünsche (%d abgelehnt), %d Schritte, Punkte %s" % [_stats.requests, int(rep.requests),
		int(rep.rejected), mine.tick, str(mine.vp)])
	await wait_for(func(): return not OS.is_process_running(pid), 15000)
	if OS.is_process_running(pid):
		OS.kill(pid)


func drive_host(gs, remote: int) -> bool:
	var g = gs.game
	var bot := _pilot(gs)
	var until := Time.get_ticks_msec() + LIMIT_MS
	var tick := -1
	var changed := Time.get_ticks_msec()
	var seen_away := false
	var away_vp := -1
	var paused_at := -1
	var setup_seen := false
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if not is_instance_valid(gs) or main.online() == null:
			say("  Host: Partie weg")
			return false
		var sig: int = g.tick * 100 + g.setup_step
		if sig != tick:
			tick = sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if g.phase == "over":
			check(setup_seen, "Startplätze: Der Gast hat selbst gesetzt")
			check(seen_away, "Host hat gesehen, dass der Gast getrennt war")
			check(gs.away.is_empty() and not gs.bots.has(remote), "nach der Rückkehr spielt der Gast wieder selbst")
			check(paused_at >= 0, "das Menü des Hosts wurde geprüft")
			return true
		if g.phase == "setup":
			if g.setup_player() == remote and gs._afk < 5.0:
				setup_seen = true
			_setup_step(gs, bot)
			continue
		if g.day() == 2 and paused_at < 0 and not gs.is_paused():
			# Online hält das Menü die Uhr nicht an.
			press(&"start")
			await frames(2)
			check(gs.is_paused(), "Host: Menü offen")
			paused_at = g.tick
			await shot("b3_host_menue")
			await wait_for(func(): return g.tick >= paused_at + 15, 20000)
			check(g.tick >= paused_at + 15, "die Partie läuft mit offenem Menü weiter")
			press(&"start")
			await frames(2)
			check(not gs.is_paused(), "Host: Menü wieder zu")
		if not gs.away.is_empty() and not seen_away:
			seen_away = true
			away_vp = g.vp(remote)
			check(gs.away.has(remote) and gs.bots.has(remote), "Host: Der Computer vertritt den getrennten Gast")
			check(gs.hud.away.has(remote), "Host: Tafel des Gastes zeigt die Sanduhr")
			await shot("b4_host_gast_getrennt")
		if _shots != "" and g.day() >= 6:
			await shot("b2_host_partie")
		bot.think()
	say("  Host hängt: Schritt %d, Phase %s, Modus %s" % [g.tick, g.phase, gs.mode])
	return false


# ------------------------------------------------------------------ Gast

func run_guest() -> void:
	main._show_menu()
	await frames(3)
	main._join_online(KEYBOARD, _code)
	check(await wait_for(func(): return lobby() != null and lobby().net_role == "guest", 20000), "Gast: Lobby des Hosts offen")
	if lobby() == null:
		_report({}, false)
		return
	var lb: Lobby = lobby()
	check(await wait_for(func(): return lb._net_seat_mine() >= 0), "Gast: eigener Platz bekannt")
	check(await wait_for(func(): return lb.aufbau, 30000), "Gast sieht in der Lobby: Der Host hat Aufbau gewählt")
	check(not lb.mode_choice, "der Gast kann den Modus nicht ändern")
	await shot("b1_gast_lobby_aufbau")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000), "Gast: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is BScreen, "Gast: Aufbau-Bildschirm"):
		_report({}, false)
		return
	var gs = main._game
	var c = main.online().client
	eq(gs.me, int(c.seat), "Gast kennt seinen Platz")
	check(gs.game.replica and gs.kit == null, "Gast spielt ein Abbild nach")
	eq(gs.hud.over_rows, ["Hauptmenü"], "Gast: am Ende nur das Hauptmenü")
	eq(gs.bots.size(), 0, "beim Gast denkt kein Computer")
	c.rejected.connect(func(_id, _err): _stats.rejected += 1)
	Engine.time_scale = TIME_SCALE
	var ok := await drive_guest(c)
	Engine.time_scale = 1.0
	check(ok, "Gast: Partie läuft bis zum Ende durch")
	gs = main._game
	var g = c.game
	check(is_instance_valid(gs) and g != null and str(g.phase) == "over", "Gast: Spielende")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.mode == "over", 30000), "Gast: Siegtafel")
	check(g != null and not g.desync, "Abbild des Gastes blieb gleich dem Host")
	await shot("b6_gast_siegtafel")
	var sum := summary(g) if g != null else {}
	var back := await wait_for(func(): return lobby() != null and not is_instance_valid(main._game), 40000)
	check(back, "Gast: mit dem Gastgeber zurück in der Lobby")
	_report(sum, back)
	await wait_for(func(): return false, 1500)


func _report(sum: Dictionary, back: bool) -> void:
	if _out == "":
		return
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"summary": sum, "passed": passed, "failed": failed + (1 if sum.is_empty() else 0),
			"requests": _stats.requests, "reconnects": _stats.reconnects, "rejected": _stats.rejected, "lobby": back}))
		f.close()


func drive_guest(c) -> bool:
	var gs = main._game
	var g = gs.game
	var bot := _pilot(gs)
	var cut := false
	var paused := false
	var until := Time.get_ticks_msec() + LIMIT_MS
	var tick := -1
	var changed := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var sig: int = -1 if not is_instance_valid(gs) else g.tick * 100 + g.setup_step
		if sig != tick:
			tick = sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if main.online() == null:
			say("  Gast: Verbindung weg")
			return false
		if main.online().is_reconnecting() or not c.is_up() or not is_instance_valid(gs) or c.game != g:
			# Getrennt: warten, bis die Sitzung von selbst zurück ist und der Bildschirm neu steht.
			if is_instance_valid(main._game) and main._game != gs and main._game.game != null and c.is_up() and main._game.game == c.game:
				gs = main._game
				g = gs.game
				bot = _pilot(gs)
				_stats.reconnects += 1
				eq(gs.me, int(c.seat), "nach dem Wiederverbinden derselbe Platz")
				check(not gs.hud.net_wait, "nach dem Wiederverbinden ist die Meldung weg")
				changed = Time.get_ticks_msec()
			continue
		if str(g.phase) == "over" and g.ops.is_empty():
			return true
		if g.desync:
			continue
		if str(g.phase) == "setup":
			_setup_step(gs, bot)
			continue
		if not paused and g.day() == 3:
			paused = true
			press(&"start")
			await frames(2)
			check(gs.is_paused(), "Gast: Menü offen")
			var at: int = g.tick
			await wait_for(func(): return g.tick >= at + 15, 20000)
			check(g.tick >= at + 15, "Gast: die Partie läuft mit offenem Menü weiter")
			press(&"start")
			await frames(2)
			continue
		if not cut and g.day() >= CUT_DAY:
			# Verbindung mitten in der Partie kappen (wie ein WLAN-Aussetzer); die Sitzung verbindet sich selbst neu.
			cut = true
			c.close()
			c._on_down("Die Verbindung wurde getrennt.")
			await frames(3)
			check(main.online().is_reconnecting(), "Gast: Sitzung versucht neu zu verbinden")
			check(gs.hud.net_wait, "Gast: Meldung „Verbindung unterbrochen“")
			await shot("b4_gast_verbindet_neu")
			var before: int = g.checksum()
			check(not gs._cmd("use_ability", [], "") or true, "Befehl ohne Verbindung stürzt nicht ab")
			eq(int(g.checksum()), before, "ohne Verbindung ändert der Gast nichts am Stand")
			main.online()._retry_next = Time.get_ticks_msec() + 5000
			continue
		if _shots != "" and g.day() >= 6:
			await shot("b2_gast_partie")
		bot.think()
	say("  Gast hängt: Schritt %d, Phase %s, Modus %s, Eingang %d, wartend %d, Abweichung %s" % [g.tick, g.phase, gs.mode, c.inbox.size(), g.ops.size(), str(g.desync)])
	return false
