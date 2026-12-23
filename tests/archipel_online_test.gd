extends Node
## Archipel online mit zwei echten Instanzen des Spiels auf diesem Rechner: Dieser Prozess ist der Host, er
## startet einen zweiten Prozess als Gast (--guest=CODE). Beide laufen mit dem echten Hauptprogramm (Lobby,
## Archipel-Bildschirm) und spielen über die verschlüsselte Verbindung auf 127.0.0.1 eine ganze Partie:
## Host-Mensch, Gast und zwei Computer. Die Menschen steuert je ein Computer über dieselben Wege wie ein Spieler
## (beim Gast geht jede Aktion als Wunsch an den Host). Dabei: Modus in der Lobby wählen, Handel mit Angebot
## und Antwort in beide Richtungen, Verbindung des Gastes reißt einmal ab (der Computer vertritt ihn), Nebel.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/archipel_online_test.tscn
## Mit Fenster und Bildern: … --screen 1 res://tests/archipel_online_test.tscn -- --shots=ORDNER

const ABot = preload("res://scripts/archipel/a_bot.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const ASave = preload("res://scripts/archipel/a_save.gd")
const BoardSig = preload("res://tests/board_sig.gd")
const SeatAssign = preload("res://scripts/ui/seat_assign.gd")
## Ab diesem Zug speichert der Host in seinem eigenen Zug, beendet die Sitzung und setzt den Spielstand unter
## „Online fortsetzen“ mit neuem Code fort; der Gast kommt damit auf seinen alten Platz (Code über _out.code).
const RESUME_TURN := 12
var _guest_out := ""

const KEYBOARD := -1
const TIME_SCALE := 6.0
const LIMIT_MS := 420000
## So lange darf sich am Spielstand nichts tun (echte Zeit), bevor der Test aufgibt.
const STUCK_MS := 40000
## Der Gast trennt in diesem Zug einmal die Verbindung und kommt nach ein paar Sekunden zurück.
const CUT_TURN := 9
## Bis zu diesem Zug läuft alles mit Würfeln und Wartezeiten wie im Spiel, danach ohne (sonst dauert es zu lang).
const ANIM_TURNS := 5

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
## Online-Zeiger: So viele Platzwahlen je Seite fahren sichtbar über ein paar Plätze und werden dann abgebrochen.
const POINT_PICKS := 4
## Zeiger beider Seiten: gesehen (Bilder), eigener Platz (Fehler), längste Zeit mit Zeiger eines Platzes, der nicht
## am Zug ist (Bilder), Platzwahlen mit Zeigen, Bilder mit Zeiger nach dem Abbruch der Wahl.
var _ptr := {"seen": 0, "own": 0, "stale": 0, "run": 0, "picks": 0}
var _stats := {"requests": 0, "leak": false, "rolls": 0, "reconnects": 0, "offers": 0, "answers": 0, "events": 0, "landed": 0, "resumed": 0}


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
	_saves = TestSaves.isolate("archipel_online_guest_saves" if guest else "archipel_online_host_saves")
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
	say("ARCHIPEL_ONLINE_TEST%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" (Gast)" if guest else "", passed, failed])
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
	var stages: Array = []
	var stock: Array = []
	for pl in g.players:
		stages.append(int(pl.monument))
		stock.append(Array(pl.stock))
	return {"winner": int(g.winner), "turn": int(g.turn), "stages": stages, "stock": stock, "storm": int(g.storm_hex),
		"villages": Array(g.village).filter(func(v): return v >= 0).size(), "roads": Array(g.road).filter(func(v): return v >= 0).size(),
		"visible": g.visible.size()}


func _sig(gs, g) -> String:
	return "%d|%d|%s|%d|%d|%d" % [g.turn, g.phase, gs.mode, g.current, Array(g.road).count(-1), AGame.total(g.players[g.current].stock)]


## Ein Mensch am Zug, gespielt von einem Computer über dieselben Aufrufe wie die Bedienung. Ab und zu bietet er
## dem Mitspieler am anderen Gerät einen Tausch an (über das Handelsfenster und den Handelstisch des Hosts).
func _play_main(gs, g, me: ABot, seat: int, other: int, offered: Dictionary) -> void:
	if g.turn >= 4 and not offered.has(g.turn) and AGame.total(g.players[seat].stock.slice(0, AGame.RAW)) > 0 and AGame.total(g.players[other].stock.slice(0, AGame.RAW)) > 0:
		offered[g.turn] = true
		var give := AGame.empty()
		var want := AGame.empty()
		for i in AGame.RAW:
			if AGame.total(give) == 0 and g.players[seat].stock[i] > 0:
				give[i] = 1
		for i in range(AGame.RAW - 1, -1, -1):
			if AGame.total(want) == 0 and g.players[other].stock[i] > 0 and give[i] == 0:
				want[i] = 1
		if AGame.total(want) > 0:
			gs.trade.open()
			gs.trade._on_offered([other], give, want)
			_stats.offers += 1
			return
	var what := me.step(g)
	_stats.requests += 1
	if what == "end" or what == "over" or g.phase != AGame.Phase.MAIN:
		gs._advance()
	else:
		gs._refresh()


## Online-Zeiger: Der Mensch am Zug öffnet die Dorf-Wahl, fährt über drei Ecken (echte Zeit) und bricht ab.
func _point(gs, g, seat: int, other: int) -> void:
	var ids: Array = range(mini(24, g.board.vertices.size()))
	_ptr.picks += 1
	gs.pick_board("vertex", ids, "", func(_v): pass, gs.show_main)
	for k in 3:
		gs.view.set_selected(int(ids[(k * 7) % ids.size()]))
		var t := Time.get_ticks_msec() + 220
		while Time.get_ticks_msec() < t and is_instance_valid(gs):
			await get_tree().process_frame
			watch_pointer(gs, other, seat)
	if is_instance_valid(gs) and gs.mode == "pick":
		press(&"back")


## Was dieser Bildschirm an fremden Zeigern zeigt: nur den Platz am Zug, nie den eigenen.
func watch_pointer(gs, other: int, own: int) -> void:
	if not is_instance_valid(gs) or gs.pointer == null or gs.view == null or gs.game == null:
		return
	var marks: Dictionary = gs.view.peer_marks()
	if marks.has(other):
		_ptr.seen += 1
	if marks.has(own):
		_ptr.own += 1
	if marks.keys().any(func(seat): return seat != gs.game.current):
		_ptr.run += 1
		_ptr.stale = maxi(_ptr.stale, _ptr.run)
	else:
		_ptr.run = 0


## Eine Runde Bedienung für den Menschen auf Platz seat. true, wenn etwas getan wurde.
func _drive(gs, g, me: ABot, seat: int, other: int, offered: Dictionary, i: int) -> void:
	watch_pointer(gs, other, seat)
	# Wie am Gerät: Solange ein eigener Wunsch unterwegs ist, ruht die Bedienung (der Bildschirm zeigt „wartet“).
	if gs.net != null and gs.net.pending():
		return
	match gs.mode:
		"cover", "summary", "yield", "arrive":
			press(&"accept")
		"roll":
			if g.current == seat:
				press(&"accept")
				_stats.rolls += 1
		"offer":
			press(&"back" if i % 3 == 0 else &"accept")
			_stats.answers += 1
		"trade":
			# Antwort auf das eigene Angebot ist da (abgelehnt): Fenster schließen.
			if gs.trade._net_n < 0:
				gs.trade.close()
		"pick":
			if g.current == seat and g.phase == AGame.Phase.STORM:
				gs.hud.base.hide_cue()
				me.step(g)
				gs._advance()
		"main":
			if g.current == seat and g.phase == AGame.Phase.MAIN:
				if _ptr.picks < POINT_PICKS and g.turn >= 2 and gs.pointer != null and not gs.is_paused():
					await _point(gs, g, seat, other)
					return
				_play_main(gs, g, me, seat, other, offered)


# --- Host -------------------------------------------------------------------------

func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	if not await strangers(s):
		return

	var out := ProjectSettings.globalize_path("user://archipel_online_guest_%d.json" % OS.get_process_id())
	_guest_out = out
	var args: Array = ["--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/archipel_online_test.tscn", "--", "--guest=" + s.code(), "--out=" + out]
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
	check(lb.mode_choice and not lb.archipel, "Host darf den Modus wählen; vorbelegt ist das klassische Spiel")
	press(&"accept")
	# Platz 1 ist bereit: ◀ ▶ wechseln Brett und Modus, nach den Brettgrößen kommt Archipel.
	for k in 8:
		if lb.archipel:
			break
		press(&"right")
		await frames(2)
	check(lb.archipel, "Host hat in der Lobby den Modus Archipel gewählt")
	await shot("a1_host_lobby_archipel")
	press(&"x")
	press(&"x")
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 30000), "alle vier Plätze bereit (Host, Gast, zwei Computer)")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null), "Host: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is AScreen, "Host: Archipel-Bildschirm"):
		OS.kill(pid)
		return
	var gs = main._game
	var g: AGame = gs.game
	var remote := -1
	var mine := -1
	for i in gs.seats.size():
		if gs.net.watching(i):
			remote = i
		elif gs._is_local(i):
			mine = i
	check(remote >= 0 and mine >= 0, "ein Platz gehört dem Gast, einer dem Host")
	eq(range(gs.seats.size()).filter(func(i): return bool(gs.seats[i].get("bot", false))).size(), 2, "zwei Computerplätze")
	# Der Host speichert auf einem eigenen Platz: Die Partie vom Tisch bleibt unberührt, Gäste sind im Spielstand Menschen.
	var table_before := FileAccess.get_file_as_string(ASave.path()) if ASave.exists() else ""
	eq(gs.save_now(), "", "der Host speichert die Online-Partie")
	check(ASave.exists(true), "eigener Spielstandplatz für die Online-Partie")
	eq(FileAccess.get_file_as_string(ASave.path()) if ASave.exists() else "", table_before, "online überschreibt nie den Spielstand vom Tisch")
	var saved: Dictionary = ASave.read(true)
	var saved_seats: Array = saved.get("seats", [])
	eq(saved_seats.size(), gs.seats.size(), "alle Plätze im Spielstand")
	check(saved_seats.all(func(st): return not st.has("net") and not st.has("gid") and not st.has("away")), "Spielstand ohne Leitungsdaten")
	check(not bool(saved_seats[remote].get("bot", false)), "der Platz des Gastes bleibt ein Mensch")
	eq(range(saved_seats.size()).filter(func(i): return bool(saved_seats[i].get("online", false))), [remote], "im Spielstand ist nur der Platz des Gastes ein Online-Platz")
	var seen := {"net": false, "remote_roll": 0, "away": false, "away_turns": 0, "trades": 0, "resumed": false}
	_watch_game(gs, seen, remote)
	var ok := await drive_host(gs, seen, mine, remote)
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
	eq(g.phase, AGame.Phase.GAME_OVER, "Host: Spielende (Zug %d)" % g.turn)
	check(seen.net, "der Host hat Zügen des Gastes zugesehen")
	check(seen.remote_roll > 5, "der Gast hat am Host gewürfelt (%d-mal)" % seen.remote_roll)
	check(seen.away, "Verbindung des Gastes riss ab: Der Computer hat den Platz vertreten")
	check(not bool(gs.seats[remote].get("away", false)), "danach gehört der Platz wieder dem Gast")
	check(s.host.is_online(s.host.gid_of_seat(remote)), "Verbindung steht am Ende")
	check(_stats.offers > 0 and _stats.answers > 0, "Handel am Host: %d Angebote gemacht, %d beantwortet" % [_stats.offers, _stats.answers])
	check(seen.trades > 0, "es wurde zwischen den Geräten getauscht (%d-mal)" % seen.trades)
	check(await wait_for(func(): return gs.mode == "over", 20000), "Host: Siegtafel")
	await shot("a5_host_siegtafel")
	check(await wait_for(func(): return FileAccess.file_exists(out), 60000), "Gast meldet sein Ergebnis")
	await frames(10)
	var data = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
	if data is Dictionary:
		var own := summary(g)
		for k in own:
			eq(JSON.stringify(data.summary.get(k)), JSON.stringify(JSON.parse_string(JSON.stringify(own[k]))), "Gast sieht dasselbe Ende: %s" % k)
		eq(int(data.failed), 0, "Prüfungen beim Gast bestanden (%d)" % int(data.passed))
		check(int(data.requests) > 30, "der Gast hat über die Leitung gespielt (%d Aktionen)" % int(data.requests))
		check(int(data.rolls) > 5, "der Gast hat gewürfelt (%d-mal)" % int(data.rolls))
		check(int(data.landed) >= ANIM_TURNS and _stats.landed >= ANIM_TURNS, "auf beiden Seiten flogen die Würfel (Host %d, Gast %d Würfe mit Animation)" % [_stats.landed, int(data.landed)])
		check(not bool(data.leak), "der Gast kannte nie etwas aus dem Nebel")
		eq(int(data.reconnects), 1, "der Gast war einmal getrennt und kam auf seinen Platz zurück")
		eq(int(data.get("resumed", 0)), 1, "der Gast kam mit dem neuen Code in die fortgesetzte Partie")
		check(int(data.offers) > 0 and int(data.answers) > 0, "Handel beim Gast: %d Angebote gemacht, %d beantwortet" % [int(data.offers), int(data.answers)])
		var gp: Dictionary = data.get("ptr", {})
		say("    Zeiger: Host %d Platzwahlen, sieht %d Bilder; Gast %d Platzwahlen, sieht %d Bilder" % [_ptr.picks, _ptr.seen, int(gp.get("picks", 0)), int(gp.get("seen", 0))])
		check(_ptr.picks > 0 and int(gp.get("seen", 0)) > 0, "Gast sieht den Zeiger des Hosts (%d Bilder, %d Platzwahlen)" % [int(gp.get("seen", 0)), _ptr.picks])
		check(int(gp.get("picks", 0)) > 0 and _ptr.seen > 0, "Host sieht den Zeiger des Gastes (%d Bilder, %d Platzwahlen)" % [_ptr.seen, int(gp.get("picks", 0))])
		eq(_ptr.own + int(gp.get("own", 0)), 0, "niemand sieht seinen eigenen Platz als fremden Zeiger")
		check(_ptr.stale <= 10 and int(gp.get("stale", 0)) <= 10, "Zeiger verschwinden beim Zugwechsel (Host %d, Gast %d Bilder)" % [_ptr.stale, int(gp.get("stale", 0))])
		say("    Partie: Zug %d, Sieger Platz %d; Gast: %d Aktionen, %d Würfe; Tausche zwischen Spielern: %d; Züge des Computers für den Gast: %d" % [
			g.turn, g.winner, int(data.requests), int(data.rolls), seen.trades, seen.away_turns])
		DirAccess.remove_absolute(out)
		if FileAccess.file_exists(out + ".code"):
			DirAccess.remove_absolute(out + ".code")
	else:
		check(false, "Ergebnis des Gastes lesbar")
		OS.kill(pid)
	main._show_lobby()
	await frames(5)
	check(main.online() != null and main.online().is_open() and lobby() != null, "nach der Partie zurück in der Online-Lobby")
	check(lobby() != null and lobby().archipel, "die Lobby merkt sich den Modus Archipel")


func drive_host(gs, seen: Dictionary, mine: int, remote: int) -> bool:
	gs.view.dice_landed.connect(func(): _stats.landed += 1)
	var me := ABot.new(21)
	var g: AGame = gs.game
	var offered := {}
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	var held := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		if not is_instance_valid(gs):
			return false
		var now_sig := _sig(gs, g)
		if now_sig != sig:
			sig = now_sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if g.phase == AGame.Phase.GAME_OVER:
			return true
		if gs.bot_delay > 0.0 and g.turn > ANIM_TURNS:
			gs.bot_delay = 0.0
		if gs.mode == "net":
			seen.net = true
			if _shots != "" and g.turn >= 4 and g.phase == AGame.Phase.MAIN:
				shot("a3_host_sieht_gast_zu")
		if bool(gs.seats[remote].get("away", false)):
			if not seen.away:
				shot("a4_host_gast_getrennt")
			seen.away = true
		# Ohne Wartezeiten wäre die Partie vorbei, bevor der Gast zurück ist: Nach zwei Zügen des Vertreters
		# wartet der Mensch am Host mit seinem Zug, bis der Gast wieder selbst spielt.
		if bool(gs.seats[remote].get("away", false)) and seen.away_turns >= 2 and g.current == mine:
			changed = Time.get_ticks_msec() if Time.get_ticks_msec() - held < 30000 else changed
			continue
		held = Time.get_ticks_msec()
		# Speichern → Laden → Hosten: in der Aktionsphase des eigenen Zugs, wenn der Gast verbunden ist.
		if not seen.resumed and seen.away and g.turn >= RESUME_TURN and g.current == mine and g.phase == AGame.Phase.MAIN \
				and gs.mode == "main" and not bool(gs.seats[remote].get("away", false)) and not gs.net.pending():
			seen.resumed = true
			if not await resume_host(gs, remote, mine):
				return false
			gs = main._game
			g = gs.game
			gs.bot_delay = 0.0
			gs.view.dice_landed.connect(func(): _stats.landed += 1)
			_watch_game(gs, seen, remote)
			changed = Time.get_ticks_msec()
			continue
		await _drive(gs, g, me, mine, remote, offered, i)
	say("  Host hängt: Zug %d, Phase %d, Modus %s, Platz %d, Handel %s" % [g.turn, g.phase, gs.mode, g.current, str(gs.net.desk_state())])
	return false


## Host: Würfe und Züge des Gastes sowie Tausche zählen (nach dem Fortsetzen auch in der neuen Partie).
func _watch_game(gs, seen: Dictionary, remote: int) -> void:
	gs.game.event.connect(func(kind: String, d: Dictionary):
		if kind == "rolled" and int(d.player) == remote and not gs.is_bot(remote):
			seen.remote_roll += 1
		if kind == "turn_ended" and int(d.player) == remote and gs.is_bot(remote):
			seen.away_turns += 1
		if kind == "player_trade":
			seen.trades += 1)


## Host speichert mitten in der Partie, beendet die Sitzung und setzt den Spielstand unter „Online fortsetzen“ fort:
## Der Platz des Gastes wartet, bis er mit dem neuen Code anfragt.
func resume_host(gs, remote: int, mine: int) -> bool:
	var before := summary(gs.game)
	eq(gs.save_now(), "", "Host speichert mitten in der Online-Partie (Zug %d)" % int(before.turn))
	main._show_menu()
	await frames(5)
	check(MainMenu.resumable().has(0), "„Online fortsetzen“ bietet das Online-Archipel an")
	main._resume_online(KEYBOARD, 0)
	await frames(5)
	var assign = lobby()
	if not check(assign is SeatAssign and assign.net and main.online() != null and main.online().role == "host", "Platzwahl zum Fortsetzen offen"):
		return false
	var s: OnlineSession = main.online()
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	eq(assign.net_seats(), [remote], "der Platz des Gastes wartet auf ihn")
	press(&"accept")
	press(&"accept")
	await frames(3)
	check(not is_instance_valid(main._game), "ohne den Gast startet die fortgesetzte Partie nicht")
	await shot("a7_host_fortsetzen_wartet")
	var f := FileAccess.open(_guest_out + ".code", FileAccess.WRITE)
	f.store_string(s.code())
	f.close()
	check(await wait_for(func(): return is_instance_valid(assign) and assign.asking() != "", 60000), "Gast fragt mit dem neuen Code an")
	eq(assign.asked_seat(), remote, "die Anfrage zeigt den alten Platz des Gastes")
	await shot("a8_host_fortsetzen_anfrage")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000), "fortgesetzte Partie läuft")
	if not is_instance_valid(main._game) or not check(main._game is AScreen, "fortgesetzt: Archipel-Bildschirm"):
		return false
	var gs2 = main._game
	eq(int(gs2.game.turn), int(before.turn), "es geht im gespeicherten Zug weiter")
	eq(JSON.stringify(summary(gs2.game).stages), JSON.stringify(before.stages), "Stufen wie beim Speichern")
	check(gs2.net != null and gs2.net.watching(remote) and gs2._is_local(mine), "der Platz gehört wieder dem Gast, der eigene dem Host")
	check(await wait_for(func(): return s.host.is_online(s.host.gid_of_seat(remote)), 10000), "Gast ist in der fortgesetzten Partie verbunden")
	return true


# --- Gast -------------------------------------------------------------------------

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
	check(await wait_for(func(): return lb.archipel, 30000), "Gast sieht in der Lobby: Der Host hat Archipel gewählt")
	check(not lb.mode_choice, "der Gast kann den Modus nicht ändern")
	await shot("a2_gast_lobby_archipel")
	press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 60000), "Gast: Partie gestartet")
	if not is_instance_valid(main._game) or not check(main._game is AScreen, "Gast: Archipel-Bildschirm"):
		_report({})
		return
	var gs = main._game
	var c = main.online().client
	var seat := int(c.seat)
	check(gs._is_local(seat), "Gast kennt seinen Platz")
	eq(range(gs.seats.size()).filter(func(i): return gs.net.watching(i)).size(), gs.seats.size() - 1, "alle anderen Plätze sind entfernt")
	eq(gs.save_now(), "Online-Partien werden nicht gespeichert", "der Gast speichert nicht")
	check(not c.game.get("rng") == null and c.game.seed_value == 0, "der Gast kennt den Seed der Karte nicht")
	_watch_client(c)
	var ok := await drive_guest(c, seat)
	if main.online() != null:
		c = main.online().client
	check(ok, "Gast: Partie läuft bis zum Ende durch")
	gs = main._game
	# Beim Gast wurde Land entdeckt: Jedes Mal zeigte seine ergänzte Ansicht dasselbe Brett wie eine frisch gebaute.
	check(_ext_seen > 0, "Gast: entdecktes Land hat das Brett ergänzt (%d-mal)" % _ext_seen)
	check(_ext_bad == "", "Gast: ergänztes Brett gleicht einem frisch gebauten: %s" % _ext_bad.left(1500))
	var g = c.game
	check(gs != null and g != null and g.phase == AGame.Phase.GAME_OVER, "Gast: Spielende")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.mode == "over", 60000), "Gast: Siegtafel")
	await shot("a6_gast_siegtafel")
	_report(summary(g) if g != null else {})
	# Kurz bleiben: Der Host prüft noch, dass die Verbindung bis zum Schluss steht.
	await wait_for(func(): return false, 3000)


func _watch_client(c) -> void:
	c.applied.connect(func(_m):
		_stats.events += 1
		if _leaks(c):
			_stats.leak = true)


## Gast: Der Host hat die Partie beendet, um sie online fortzusetzen. Mit dem neuen Code (Datei vom Host) beitreten;
## nach dem Annehmen geht es auf dem alten Platz weiter. Liefert den neuen Client oder null.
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
	check(main._game._is_local(seat), "Gast sitzt in der fortgesetzten Partie auf seinem alten Platz")
	check(not _leaks(c), "fortgesetzt: nichts aus dem Nebel")
	_watch_client(c)
	await shot("a9_gast_fortgesetzt")
	return c


func _report(sum: Dictionary) -> void:
	if _out == "":
		return
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"summary": sum, "passed": passed, "failed": failed + (1 if sum.is_empty() else 0), "requests": _stats.requests,
			"leak": _stats.leak, "rolls": _stats.rolls, "landed": _stats.landed, "reconnects": _stats.reconnects, "offers": _stats.offers, "answers": _stats.answers,
			"resumed": _stats.resumed,
			"ptr": {"seen": _ptr.seen, "own": _ptr.own, "stale": _ptr.stale, "picks": _ptr.picks}}))
		f.close()


## Kennt der Gast etwas, das im Nebel liegt? Jedes Landfeld, das nicht aufgedeckt ist, hat weder Gelände noch Zahl.
func _leaks(c) -> bool:
	var g = c.game
	if g == null:
		return false
	for hi in g.board.hexes.size():
		var h: Dictionary = g.board.hexes[hi]
		if h.land and not g.visible.has(hi) and (str(h.terrain) != NetArchipel.FOG or int(h.number) != 0):
			return true
	return not g.port_visible() and not g.board.trade_port.is_empty()


## Gast: wie oft entdecktes Land das Brett ergänzt hat, und der letzte Unterschied zu einem frisch gebauten Brett.
var _ext_seen := 0
var _ext_bad := ""


func drive_guest(c, seat: int) -> bool:
	var gs = main._game
	gs.view.dice_landed.connect(func(): _stats.landed += 1)
	var me := ABot.new(22)
	var g = gs.game
	var host_seat := 0
	for i in gs.seats.size():
		if i != seat and not bool(gs.seats[i].get("bot", false)):
			host_seat = i
	var offered := {}
	var cut := false
	var ext_n := 0
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		var now_sig := "getrennt" if not is_instance_valid(gs) else _sig(gs, g)
		if now_sig != sig:
			sig = now_sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if main.online() == null and _stats.resumed == 0 and g != null and g.turn >= RESUME_TURN:
			# Der Host setzt die Partie online fort: mit dem neuen Code zurück.
			c = await guest_resume(seat)
			if c == null:
				return false
			gs = main._game
			gs.bot_delay = 0.0
			g = gs.game
			ext_n = 0
			gs.view.dice_landed.connect(func(): _stats.landed += 1)
			changed = Time.get_ticks_msec()
			continue
		if main.online() == null:
			say("  Gast: Verbindung weg")
			return false
		if is_instance_valid(gs) and gs.view != null and gs.view.extended != ext_n:
			ext_n = gs.view.extended
			_ext_seen += 1
			var board_diff: String = BoardSig.live_diff(gs)
			if board_diff != "":
				_ext_bad = board_diff
		if main.online().is_reconnecting() or not c.is_up() or not is_instance_valid(gs) or c.game != g:
			# Getrennt: warten, bis die Sitzung von selbst zurück ist und der Bildschirm neu steht.
			if is_instance_valid(main._game) and main._game != gs and main._game.game != null and c.is_up():
				gs = main._game
				gs.bot_delay = 0.0
				g = gs.game
				ext_n = 0
				_stats.reconnects += 1
				check(gs._is_local(seat), "nach dem Wiederverbinden derselbe Platz")
				check(not _leaks(c), "nach dem Wiederverbinden nichts aus dem Nebel")
				changed = Time.get_ticks_msec()
			continue
		if not cut and g.turn >= CUT_TURN and g.phase == AGame.Phase.MAIN and g.current == seat and gs.mode == "main":
			# Verbindung mitten im eigenen Zug kappen (wie ein WLAN-Aussetzer); die Sitzung verbindet sich selbst neu.
			cut = true
			c.close()
			c._on_down("Die Verbindung wurde getrennt.")
			await shot("a4_gast_verbindet_neu")
			check(main.online().is_reconnecting(), "Gast: Sitzung versucht neu zu verbinden")
			eq(g.build_road(seat, 0), false, "ohne Verbindung führt der Gast nichts aus")
			main.online()._retry_next = Time.get_ticks_msec() + 6000
			continue
		if g.phase == AGame.Phase.GAME_OVER:
			return true
		if gs.bot_delay > 0.0 and g.turn > ANIM_TURNS:
			gs.bot_delay = 0.0
		if gs.is_paused():
			continue
		if _shots != "" and g.turn >= 4 and g.phase == AGame.Phase.MAIN:
			if gs.mode == "main" and g.current == seat:
				await shot("a3_gast_am_zug")
			elif gs.mode == "net":
				shot("a3_gast_sieht_zu")
		await _drive(gs, g, me, seat, host_seat, offered, i)
	say("  Gast hängt: Zug %d, Phase %d, Modus %s, Platz %d, Eingang %d, Handel %s" % [g.turn, g.phase, gs.mode, g.current, c.inbox.size(), str(g.desk)])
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
