extends Node
## Online unter schlechter Leitung: drei echte Instanzen des Spiels auf diesem Rechner (Host und zwei Gäste) spielen
## eine ganze Partie bis zum Sieg, klassisch oder Archipel. Jeder Gast verbindet über einen eigenen Störer
## (tests/lossy_link.gd) mit Verzögerung, Schwankung und Paketverlust. Unterwegs: kurze Aussetzer (ENet wartet),
## ein langer Ausfall (beide Seiten trennen, der Computer vertritt, der Gast kommt von selbst zurück), ein Gast geht
## und kommt wieder, eine Zeit lang hoher Paketverlust, ein Gast schließt das Spiel und tritt mit demselben Code neu bei (übernimmt seinen Platz),
## das Host-Fenster verliert den Fokus und läuft gedrosselt.
## Geprüft: nichts hängt; jeder Stand, den der Host einem Gast schickt, kommt dort unverändert und lückenlos an
## (Prüfsumme je Schritt), der Spiegel des Gastes gleicht dem empfangenen Stand, am Ende sehen alle dasselbe;
## klare Anzeige beim Gast, solange die Verbindung weg ist.
## Aufruf: godot --headless --audio-driver Dummy --path . res://tests/online_stress_test.tscn [-- --archipel]

const Bot = preload("res://scripts/ai/bot.gd")
const Game = preload("res://scripts/core/game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const AScreen = preload("res://scripts/archipel/a_screen.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const MainMenu = preload("res://scripts/ui/main_menu.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetView = preload("res://scripts/net/net_view.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const TestSaves = preload("res://tests/test_saves.gd")
const LossyLink = preload("res://tests/lossy_link.gd")

const KEYBOARD := -1
const TIME_SCALE := 6.0
const LIMIT_MS := 1200000
const STUCK_MS := 60000
## Leitungen der beiden Gäste: [Verzögerung, Schwankung (ms), Verlust].
const PROFILES := [[70, 110, 0.06], [25, 40, 0.03]]
## Ablauf der Störungen (Zug -> was). Der Host löst die Leitungsstörungen aus, die Gäste ihr Gehen und Neustarten.
const SHORT_CUT_TURN := 3     # Gast 0: 4,5 s nichts (ENet wartet, keine Trennung; der Gast zeigt „hakt“)
## Länger als NetProto.STALL_MS (3 s), sonst zeigt der Gast nur manchmal „hakt“ (mit 2,5 s je nach Verzögerung und
## ENet-Wiederholung); weit unter der ENet-Grenze (NetLink.GUEST_TIMEOUT_MAX_MS, 12 s), also keine Trennung.
const SHORT_CUT_MS := 4500
const LONG_CUT_TURN := 5      # Gast 1: 20 s nichts (beide Seiten trennen, Gast verbindet selbst neu)
const BLUR_TURN := 7          # Host-Fenster ohne Fokus, 12 s auf 6 Bilder je Sekunde gedrosselt
const LEAVE_TURN := 9         # Gast 0 geht (wie WLAN aus) und kommt nach 20 s zurück
const BURST_TURN := 11        # Gast 1: 10 s lang 35 % Verlust
const RESTART_TURN := 13      # Gast 1 schließt das Spiel; eine neue Instanz tritt mit demselben Code bei

var passed := 0
var failed := 0
var router: Node
var main
var _archipel := false
var _guest := -1
var _code := ""
var _out := ""
var _saves := ""
var _second := false
## Host: gid -> {n: Prüfsumme} der verschickten Stände; gid -> letzte Nummer.
var _sent := {}
var _links: Array = []
var _stats := {"requests": 0, "rejects": 0, "reconnects": 0, "hashes": {}, "mirror_bad": 0, "mirror_first": "", "gaps": 0,
	"last_n": -1, "inits": 0, "banner": 0, "gid": -1, "order_bad": 0, "stalls": 0, "stall_shown": 0, "frame_max": 0, "frames_slow": 0, "stall_events": 0,
	"input_max": 0, "input_n": 0, "answer_max": 0, "answer_sum": 0, "answer_n": 0}
## Archipel-Gast: Nummer eigener Wunsch -> Zeitpunkt des Schickens (für die Antwortzeit des Hosts).
var _asked := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--guest="):
			_guest = int(a.get_slice("=", 1))
		elif a.begins_with("--code="):
			_code = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a == "--archipel":
			_archipel = true
		elif a == "--second":
			_second = true
	var guest := _guest >= 0
	_saves = TestSaves.isolate("stress_guest%d%s_saves" % [_guest, "b" if _second else ""] if guest else "stress_host_saves")
	OnlineSession.internet_enabled = false
	OnlineSession.bind_address = "127.0.0.1"
	if guest:
		# Jeder Gast merkt sich seine Kennung wie auf einem eigenen Rechner; die neu gestartete Instanz liest sie.
		OnlineSession.rejoin_path = "user://stress_rejoin_%d.json" % _guest
		if not _second:
			# Samt Zwischendatei und Sicherung (safe_file.gd), sonst gälte eine Kennung vom letzten Lauf.
			load("res://scripts/core/safe_file.gd").delete(OnlineSession.rejoin_path)
	MainMenu.online_enabled = true
	PlayerNames.path = ""
	router = get_tree().root.get_node_or_null("InputRouter")
	main = load("res://scenes/main.tscn").instantiate()
	main.settings_path = ""
	main.saves_dir = _saves
	main.game_seed = 13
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
	say("ONLINE_STRESS_TEST%s%s Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [" Archipel" if _archipel else "",
		" (Gast %d)" % _guest if guest else "", passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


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


## Uhrzeit (s) für die Protokolle, gleich in allen Instanzen.
func clock() -> float:
	return fmod(Time.get_unix_time_from_system(), 10000.0)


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


## Prüfsumme eines Stands, wie er über die Leitung geht (JSON, Schlüssel sortiert).
static func digest(st) -> String:
	return JSON.stringify(wire(st), "", true).md5_text()


## Wie über die Leitung: JSON, ganze Zahlen als int (so liest NetProto sie beim Gast).
static func wire(st) -> Variant:
	return _ints(JSON.parse_string(JSON.stringify(st)))


static func _ints(v) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 9.0e15:
		return int(v)
	if v is Array:
		return v.map(func(x): return _ints(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ints(v[k])
		return d
	return v


func turn_of(g) -> int:
	return int(g.turn) if _archipel else int(g.turn_number)


func over(g) -> bool:
	return g.phase == (AGame.Phase.GAME_OVER if _archipel else Game.Phase.GAME_OVER)


func summary(g) -> Dictionary:
	if _archipel:
		var stages: Array = []
		var stock: Array = []
		for pl in g.players:
			stages.append(int(pl.monument))
			stock.append(Array(pl.stock))
		return {"winner": int(g.winner), "turn": int(g.turn), "stages": stages, "stock": stock, "storm": int(g.storm_hex),
			"villages": Array(g.village).filter(func(v): return v >= 0).size(), "roads": Array(g.road).filter(func(v): return v >= 0).size()}
	var vp: Array = []
	var cards: Array = []
	for i in g.players.size():
		vp.append(int(g.total_vp(i)))
		cards.append(g.players[i].card_count())
	return {"winner": int(g.winner), "turn": int(g.turn_number), "vp": vp, "cards": cards,
		"buildings": g.buildings.size(), "roads": g.roads.size(), "storm": int(g.storm_hex)}


# --- Host -------------------------------------------------------------------------

func _tap(gid: int, msg: Dictionary) -> void:
	var t := str(msg.get("t", ""))
	if t != "ev" and t != "init":
		return
	if not _sent.has(gid):
		_sent[gid] = {}
	var st = msg.st[msg.fin] if t == "ev" else msg.state
	_sent[gid][("%d" if t == "ev" else "i%d") % int(msg.n)] = digest(st)


func spawn(k: int, code: String, extra: Array = []) -> Array:
	var out := ProjectSettings.globalize_path("user://stress_guest%d_%d%s.json" % [k, OS.get_process_id(), "b" if extra.has("--second") else ""])
	if FileAccess.file_exists(out):
		DirAccess.remove_absolute(out)
	if FileAccess.file_exists(out + ".log"):
		DirAccess.remove_absolute(out + ".log")
	var args: Array = ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/online_stress_test.tscn", "--", "--guest=%d" % k, "--code=" + code, "--out=" + out]
	if _archipel:
		args.append("--archipel")
	args.append_array(extra)
	var pid := OS.create_process(OS.get_executable_path(), args)
	say("    Protokoll Gast %d: %s.log" % [k, out])
	return [pid, out]


func run_host() -> void:
	main._host_online(KEYBOARD)
	await frames(3)
	var s: OnlineSession = main.online()
	if not check(s != null and s.role == "host" and lobby() != null, "Host: Lobby offen"):
		return
	s.host.link.rate_burst = 1000000.0
	s.host.link.rate_per_sec = 1000000.0
	s.host.tap = _tap
	s.host.guest_left.connect(func(gid, why): say("    Host: Gast-Kennung %d getrennt (%.1f s): %s" % [gid, clock(), why]))
	s.host.guest_stall.connect(func(gid, a): say("    Host: Gast-Kennung %d %s (%.1f s)" % [gid, "hakt" if a else "wieder da", clock()]))
	var guests: Array = []
	var lb: Lobby = lobby()
	for k in PROFILES.size():
		var ln := LossyLink.new()
		add_child(ln)
		check(ln.start(s.port, 100 + k) > 0, "Störer %d bereit" % k)
		ln.delay_ms = PROFILES[k][0]
		ln.jitter_ms = PROFILES[k][1]
		ln.loss = PROFILES[k][2]
		_links.append(ln)
		var code := NetCode.encode("127.0.0.1", ln.port, s.code_text)
		guests.append(spawn(k, code))
		check(await wait_for(func(): return lobby() != null and lobby().asking() != "", 60000), "Anfrage von Gast %d" % k)
		press(&"accept")
		check(await wait_for(func(): return lb._seats.size() == 2 + k, 30000), "Gast %d sitzt in der Lobby" % k)
	press(&"accept")
	if _archipel:
		for k in 8:
			if lb.archipel:
				break
			press(&"right")
			await frames(2)
		check(lb.archipel, "Host hat Archipel gewählt")
	press(&"x")
	check(await wait_for(func(): return is_instance_valid(main._game) or (lb._seats.size() == 4 and lb._humans_ready()), 60000), "alle vier Plätze bereit")
	if not is_instance_valid(main._game):
		press(&"start")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 30000), "Host: Partie gestartet")
	if not is_instance_valid(main._game):
		for gu in guests:
			OS.kill(gu[0])
		return
	var gs = main._game
	var remote: Array = []
	var mine := -1
	for i in gs.seats.size():
		if _archipel:
			if gs.net.watching(i):
				remote.append(i)
			elif gs._is_local(i) and not bool(gs.seats[i].get("bot", false)):
				mine = i
		else:
			if gs.is_remote(i):
				remote.append(i)
			elif not gs.is_cpu(i):
				mine = i
	eq(remote.size(), 2, "zwei Plätze gehören Gästen")
	for r in remote:
		say("    Platz %d: Gast-Kennung %d" % [r, int(gs.seats[r].get("gid", -1))])
	var seen := {"away": {}, "blur": false, "restart": false, "short": false, "long": false, "burst": false}
	var ok := await drive_host(gs, s, mine, remote, seen, guests)
	check(ok, "Host: Partie läuft bis zum Sieg durch")
	var g = gs.game if is_instance_valid(gs) else null
	if g != null:
		check(over(g), "Host: Spielende (Zug %d)" % turn_of(g))
	for k in remote.size():
		check(seen.away.has(remote[k]), "Platz %d war getrennt und wurde vertreten" % remote[k])
		if is_instance_valid(gs):
			check(not bool(gs.seats[remote[k]].get("away", false)), "am Ende spielt Platz %d wieder selbst" % remote[k])
	check(seen.short and seen.long and seen.blur and seen.burst, "alle Störungen liefen (%s)" % str(seen))
	# Ergebnisse der Gäste (die neu gestartete Instanz ersetzt Gast 1).
	var mine_sum := summary(g) if g != null else {}
	for k in guests.size():
		var out: String = guests[k][1]
		check(await wait_for(func(): return FileAccess.file_exists(out), 90000), "Gast %d meldet sein Ergebnis" % k)
		await frames(5)
		var data = JSON.parse_string(FileAccess.get_file_as_string(out)) if FileAccess.file_exists(out) else null
		if not check(data is Dictionary, "Ergebnis von Gast %d lesbar" % k):
			OS.kill(guests[k][0])
			continue
		for key in mine_sum:
			eq(JSON.stringify(_ints(data.summary.get(key))), JSON.stringify(wire(mine_sum[key])), "Gast %d sieht dasselbe Ende: %s" % [k, key])
		eq(int(data.failed), 0, "Prüfungen bei Gast %d bestanden (%d)" % [k, int(data.passed)])
		var gid := int(data.gid)
		var sent: Dictionary = _sent.get(gid, {})
		var got: Dictionary = data.hashes
		var bad := 0
		var first := ""
		for n in got:
			if not sent.has(n) or sent[n] != got[n]:
				bad += 1
				if first == "":
					first = n
		eq(bad, 0, "Gast %d: jeder empfangene Stand gleicht dem verschickten (%d Stände, erster Unterschied %s)" % [k, got.size(), first])
		check(got.size() > 50, "Gast %d hat viele Stände bekommen (%d)" % [k, got.size()])
		eq(int(data.last_n), _last_ev(sent), "Gast %d hat den letzten Stand des Hosts" % k)
		if k == 0:
			check(int(data.reconnects) >= 1 and int(data.banner) > 0, "Gast 0: kam zurück und sah solange eine Meldung (%d Bilder)" % int(data.banner))
			check(int(data.stalls) > 0 and int(data.stall_shown) * 2 >= int(data.stalls), "Gast 0: Aussetzer gemeldet (%d von %d Bildern)" % [int(data.stall_shown), int(data.stalls)])
		say("    Gast %d: %d Stände, %d Wünsche, %d abgelehnt, %d-mal neu verbunden, %d Anfangsstände, Anzeige getrennt %d Bilder, %d Aussetzer (Meldung %d/%d Bilder), längstes Bild %d ms, %d Bilder über 250 ms" % [
			k, got.size(), int(data.requests), int(data.rejects), int(data.reconnects), int(data.inits), int(data.banner), int(data.get("stall_events", 0)), int(data.stall_shown), int(data.stalls),
			int(data.get("frame_max", 0)), int(data.get("frames_slow", 0))])
		if _archipel:
			# Eingabe-Latenz am Gast: Eine eigene Aktion hält den Bildschirm nie auf die Antwort des Hosts an.
			var an := maxi(1, int(data.get("answer_n", 0)))
			say("    Gast %d: %d Eingaben, längste %.1f ms bis zur Rückmeldung; %d Antworten des Hosts, im Schnitt %d ms, längste %d ms" % [
				k, int(data.get("input_n", 0)), float(data.get("input_max", 0)) / 1000.0, int(data.get("answer_n", 0)),
				int(data.get("answer_sum", 0)) / an, int(data.get("answer_max", 0))])
			check(int(data.get("input_n", 0)) > 20, "Gast %d: viele eigene Eingaben gemessen" % k)
			check(int(data.get("input_max", 0)) < 100000, "Gast %d: keine Eingabe wartet auf den Host (längste %.1f ms)" % [k, float(data.get("input_max", 0)) / 1000.0])
		DirAccess.remove_absolute(out)
	for k in _links.size():
		say("    Störer %d: %s" % [k, str(_links[k].stats)])
	if g != null:
		say("    Partie: Zug %d, Sieger Platz %d" % [turn_of(g), int(g.winner)])


func _last_ev(sent: Dictionary) -> int:
	var best := -1
	for n in sent:
		if not str(n).begins_with("i"):
			best = maxi(best, int(n))
	return best


## Host spielt seinen Menschen mit einem Computer und löst die Leitungsstörungen aus.
func drive_host(gs, s: OnlineSession, mine: int, remote: Array, seen: Dictionary, guests: Array) -> bool:
	gs.bot_delay = 0.0
	var g = gs.game
	var me = ABot.new(21) if _archipel else Bot.new(21, Bot.load_weights())
	var offered := {}
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	var blur_until := 0
	var burst_until := 0
	var held := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		if not is_instance_valid(gs):
			return false
		var now := Time.get_ticks_msec()
		var now_sig := _sig(gs, g)
		if now_sig != sig:
			sig = now_sig
			changed = now
		elif now - changed > STUCK_MS:
			break
		if over(g):
			Engine.max_fps = 0
			return true
		var t := turn_of(g)
		for r in remote:
			var away := bool(gs.seats[r].get("away", false))
			if away != bool(seen.get("now_%d" % r, false)):
				seen["now_%d" % r] = away
				say("    Zug %d: Platz %d %s (%.1f s)" % [t, r, "getrennt, Computer vertritt" if away else "spielt wieder selbst", clock()])
			if away:
				seen.away[r] = true
		for gid in s.host.stalled:
			if not seen.has("stall_%d" % gid):
				seen["stall_%d" % gid] = true
				say("    Zug %d: Host meldet Aussetzer bei Gast-Kennung %d" % [t, gid])
		if not seen.short and t >= SHORT_CUT_TURN:
			seen.short = true
			_links[0].cut(SHORT_CUT_MS)
			say("    Zug %d: Gast 0 kurz ohne Leitung (%.1f s)" % [t, SHORT_CUT_MS / 1000.0])
		if not seen.long and t >= LONG_CUT_TURN:
			seen.long = true
			_links[1].cut(20000)
			say("    Zug %d: Gast 1 lange ohne Leitung (20 s)" % t)
		if not seen.blur and t >= BLUR_TURN:
			seen.blur = true
			blur_until = now + 12000
			get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			Engine.max_fps = 6
			say("    Zug %d: Host-Fenster ohne Fokus, gedrosselt" % t)
		if blur_until > 0 and now >= blur_until:
			blur_until = 0
			Engine.max_fps = 0
			get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		if not seen.burst and t >= BURST_TURN:
			seen.burst = true
			burst_until = now + 10000
			_links[1].loss = 0.35
			say("    Zug %d: Gast 1 mit 35 %% Verlust" % t)
		if burst_until > 0 and now >= burst_until:
			burst_until = 0
			_links[1].loss = PROFILES[1][2]
		if not seen.restart and FileAccess.file_exists(guests[1][1] + ".restart"):
			# Gast 1 hat sein Spiel geschlossen: neue Instanz mit demselben Code (über denselben Störer).
			seen.restart = true
			DirAccess.remove_absolute(guests[1][1] + ".restart")
			var code := NetCode.encode("127.0.0.1", _links[1].port, s.code_text)
			guests[1] = spawn(1, code, ["--second"])
			say("    Zug %d: Gast 1 startet neu" % t)
		# Ohne Wartezeiten wäre die Partie vorbei, bevor ein getrennter Gast zurück ist: Der Mensch am Host wartet
		# mit seinem Zug (höchstens 45 s), solange ein Gast fehlt.
		var cur: int = g.current if _archipel else g.active
		if remote.any(func(r): return bool(gs.seats[r].get("away", false))) and cur == mine:
			if now - held < 45000:
				changed = now
				continue
		else:
			held = now
		if _archipel:
			await _drive_a(gs, g, me, mine, remote[0], offered, i)
		else:
			_drive_c(gs, g, me, i, func(): return not gs.is_bot(Bot.actor(g)))
	say("  Host hängt: Zug %d, Phase %d, Modus %s" % [turn_of(g), g.phase, gs.mode])
	Engine.max_fps = 0
	return false


func _sig(gs, g) -> String:
	if _archipel:
		return "%d|%d|%s|%d|%d|%d" % [g.turn, g.phase, gs.mode, g.current, Array(g.road).count(-1), AGame.total(g.players[g.current].stock)]
	return "%d|%d|%s|%d|%d" % [g.turn_number, g.phase, gs.mode, g.active, g.buildings.size() + g.roads.size()]


## Klassisch: eine Bedienung für den Menschen dieses Bildschirms (mine: ist der Handelnde ein Mensch hier?).
func _drive_c(gs, g, me, i: int, mine: Callable) -> Dictionary:
	match gs.mode:
		"intro":
			router.pressed.emit(gs.intro_device(), &"accept")
			router.released.emit(gs.intro_device(), &"accept")
		"rolling":
			if not gs.is_ai(gs.mode_player):
				press(&"accept")
		"cover", "summary":
			press(&"accept")
		"offer":
			press(&"back" if i % 3 else &"accept")
		"board", "widget":
			if mine.call():
				var r: Dictionary = me.step(g)
				gs._advance()
				return r
	return {}


## Archipel: eine Bedienung für den Menschen auf Platz seat (wie tests/archipel_online_test.gd, ohne Zeiger).
func _drive_a(gs, g, me, seat: int, other: int, offered: Dictionary, i: int) -> void:
	# Wie am Gerät: Solange ein eigener Wunsch unterwegs ist, ruht die Bedienung (der Bildschirm zeigt „wartet“).
	if gs.net != null and gs.net.pending():
		return
	var c = gs.net_client
	var t0 := Time.get_ticks_usec()
	var sent: int = c._next_id if c != null else 0
	_drive_a_step(gs, g, me, seat, other, offered, i)
	if c != null and c._next_id != sent:
		# Eine Eingabe, die einen Wunsch schickte: so lange stand der Bildschirm bis zur Rückmeldung.
		_stats.input_max = maxi(_stats.input_max, Time.get_ticks_usec() - t0)
		_stats.input_n += 1
		for id in range(sent, c._next_id):
			_asked[id] = Time.get_ticks_msec()


func _drive_a_step(gs, g, me, seat: int, other: int, offered: Dictionary, i: int) -> void:
	match gs.mode:
		"cover", "summary", "yield", "arrive":
			press(&"accept")
		"roll":
			if g.current == seat:
				press(&"accept")
		"offer":
			press(&"back" if i % 3 == 0 else &"accept")
		"trade":
			if gs.trade._net_n < 0:
				gs.trade.close()
		"pick":
			if g.current == seat and g.phase == AGame.Phase.STORM:
				gs.hud.base.hide_cue()
				me.step(g)
				gs._advance()
		"main":
			if g.current == seat and g.phase == AGame.Phase.MAIN:
				if g.turn >= 3 and not offered.has(g.turn) and AGame.total(g.players[seat].stock.slice(0, AGame.RAW)) > 0 \
						and AGame.total(g.players[other].stock.slice(0, AGame.RAW)) > 0:
					offered[g.turn] = true
					var give := AGame.empty()
					var want := AGame.empty()
					for k in AGame.RAW:
						if AGame.total(give) == 0 and g.players[seat].stock[k] > 0:
							give[k] = 1
					for k in range(AGame.RAW - 1, -1, -1):
						if AGame.total(want) == 0 and g.players[other].stock[k] > 0 and give[k] == 0:
							want[k] = 1
					if AGame.total(want) > 0:
						gs.trade.open()
						gs.trade._on_offered([other], give, want)
						return
				var what: String = me.step(g)
				_stats.requests += 1
				if what == "end" or what == "over" or g.phase != AGame.Phase.MAIN:
					gs._advance()
				else:
					gs._refresh()


# --- Gast -------------------------------------------------------------------------

func run_guest() -> void:
	main._show_menu()
	await frames(3)
	main._join_online(KEYBOARD, _code)
	var ok_lobby := await wait_for(func(): return (lobby() != null and lobby().net_role == "guest") or (is_instance_valid(main._game) and main._game.game != null), 60000)
	check(ok_lobby, "Gast %d: beim Host angekommen" % _guest)
	if not ok_lobby:
		_report({})
		return
	if not _second:
		var lb: Lobby = lobby()
		check(await wait_for(func(): return lb._net_seat_mine() >= 0, 20000), "Gast: eigener Platz bekannt")
		if _archipel:
			check(await wait_for(func(): return lb.archipel, 60000), "Gast sieht Archipel in der Lobby")
		press(&"accept")
	check(await wait_for(func(): return is_instance_valid(main._game) and main._game.game != null, 90000), "Gast: Partie läuft")
	if not is_instance_valid(main._game):
		_report({})
		return
	var c = main.online().client
	_stats.gid = int(c.gid)
	if _second:
		check(int(c.seat) >= 0, "neu gestartet: wieder auf dem eigenen Platz (%d)" % int(c.seat))
	c.applied.connect(_on_applied.bind(c))
	c.closed.connect(func(why): say("    Gast %d: getrennt (%.1f s): %s" % [_guest, clock(), why]))
	c.stall.connect(func(a):
		if a:
			_stats.stall_events += 1
		say("    Gast %d: %s (%.1f s)" % [_guest, "hakt" if a else "wieder da", clock()]))
	c.started.connect(func(): _stats.inits += 1; _stats.last_n = -1)
	c.applied.connect(func(msg):
		# Antwortzeit des Hosts auf eigene Wünsche (vom Schicken bis zum Anwenden am Bildschirm).
		if msg.get("re") is int and _asked.has(msg.re):
			var ms := Time.get_ticks_msec() - int(_asked[msg.re])
			_asked.erase(msg.re)
			_stats.answer_max = maxi(_stats.answer_max, ms)
			_stats.answer_sum += ms
			_stats.answer_n += 1)
	c.rejected.connect(func(_id, err):
		_stats.rejects += 1
		say("    abgelehnt: ", err))
	var ok := await drive_guest(c)
	check(ok, "Gast: Partie läuft bis zum Ende durch")
	var g = c.game
	if g != null:
		check(over(g), "Gast: Spielende")
	eq(_stats.mirror_bad, 0, "Spiegel des Gastes gleicht jedem empfangenen Stand (erster Unterschied: %s)" % _stats.mirror_first)
	eq(_stats.order_bad, 0, "Stände kommen in Reihenfolge an")
	_report(summary(g) if g != null else {})
	await wait_for(func(): return false, 3000)


func _on_applied(msg: Dictionary, c) -> void:
	var n := int(msg.n)
	if _stats.last_n >= 0 and n <= _stats.last_n:
		_stats.order_bad += 1
	_stats.last_n = n
	var st = msg.st[msg.fin]
	_stats.hashes["%d" % n] = digest(st)
	if _archipel or c.game == null:
		return
	# Klassisch: Der Spiegel muss danach genau den empfangenen Stand zeigen (aus Sicht dieses Platzes).
	var mirror: Dictionary = wire(NetView.state_for(c.game.snapshot(), int(c.seat), bool(c.open_res)))
	var got: Dictionary = wire(st)
	for key in got:
		if key == "undo":
			continue
		if JSON.stringify(mirror.get(key), "", true) != JSON.stringify(got[key], "", true):
			_stats.mirror_bad += 1
			if _stats.mirror_first == "":
				_stats.mirror_first = "%s bei Stand %d" % [key, n]
			break


func _report(sum: Dictionary) -> void:
	if _out == "":
		return
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"summary": sum, "passed": passed, "failed": failed + (1 if sum.is_empty() else 0), "gid": _stats.gid,
			"hashes": _stats.hashes, "last_n": _stats.last_n, "requests": _stats.requests, "rejects": _stats.rejects,
			"reconnects": _stats.reconnects, "inits": _stats.inits, "banner": _stats.banner, "stalls": _stats.stalls,
			"stall_shown": _stats.stall_shown, "frame_max": _stats.frame_max, "frames_slow": _stats.frames_slow,
			"stall_events": _stats.stall_events, "input_max": _stats.input_max, "input_n": _stats.input_n,
			"answer_max": _stats.answer_max, "answer_sum": _stats.answer_sum, "answer_n": _stats.answer_n}))
		f.close()


func drive_guest(c) -> bool:
	var gs = main._game
	gs.bot_delay = 0.0
	var g = gs.game
	var seat := int(c.seat)
	var me = ABot.new(22 + _guest) if _archipel else Bot.new(22 + _guest, Bot.load_weights())
	var host_seat := 0
	for k in gs.seats.size():
		if k != seat and not bool(gs.seats[k].get("bot", false)) and (not _archipel or true):
			host_seat = k
			break
	var offered := {}
	var left := false
	var until := Time.get_ticks_msec() + LIMIT_MS
	var i := 0
	var sig := ""
	var changed := Time.get_ticks_msec()
	var last_frame := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		i += 1
		# Wie lange stand das Bild? (Archipel: Eigene Aktionen warten nie auf den Host, siehe input_max.)
		var gap := Time.get_ticks_msec() - last_frame
		last_frame = Time.get_ticks_msec()
		_stats.frame_max = maxi(_stats.frame_max, gap)
		if gap > 250:
			_stats.frames_slow += 1
		var s: OnlineSession = main.online()
		if s == null:
			say("  Gast: Sitzung weg")
			return false
		var now_sig := "getrennt" if not is_instance_valid(gs) else _sig(gs, g)
		if now_sig != sig:
			sig = now_sig
			changed = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - changed > STUCK_MS:
			break
		if s.is_reconnecting() or not c.is_up() or not is_instance_valid(gs) or c.game != g:
			if _banner_shown():
				_stats.banner += 1
			if is_instance_valid(main._game) and main._game != gs and main._game.game != null and c.is_up():
				gs = main._game
				gs.bot_delay = 0.0
				g = gs.game
				_stats.reconnects += 1
				check(int(c.seat) == seat, "nach dem Wiederverbinden derselbe Platz")
				changed = Time.get_ticks_msec()
			continue
		if c.stalled:
			_stats.stalls += 1
			if _banner_shown():
				_stats.stall_shown += 1
		if over(g):
			return true
		var t := turn_of(g)
		var cur: int = g.current if _archipel else g.active
		if _guest == 0 and not left and t >= LEAVE_TURN and cur != seat and not c.waiting():
			# Weg (wie WLAN aus) und nach 20 s zurück: Die Sitzung verbindet sich selbst neu.
			left = true
			c.close()
			c._on_down("Die Verbindung wurde getrennt.")
			check(s.is_reconnecting(), "Gast: Sitzung versucht neu zu verbinden")
			# Deutlich länger weg als der Zeitablauf von ENet am Host (NetLink.HOST_TIMEOUT_MAX_MS): Auch wenn der
			# Abschied in der schlechten Leitung verloren geht, merkt der Host es und lässt den Computer vertreten.
			# (Mit genau 15 s kam der Gast manchmal zurück, bevor der Host ihn aufgab: dann ersetzte er nur die Verbindung.)
			s._retry_next = Time.get_ticks_msec() + preload("res://scripts/net/net_link.gd").HOST_TIMEOUT_MAX_MS + 5000
			continue
		if _guest == 1 and not _second and t >= RESTART_TURN and cur != seat:
			# Spiel schließen; der Host startet eine neue Instanz mit demselben Code.
			say("    Gast 1 schließt das Spiel in Zug %d" % t)
			var f := FileAccess.open(_out + ".restart", FileAccess.WRITE)
			f.store_string("1")
			f.close()
			_report(summary(g))
			get_tree().quit(0 if failed == 0 else 1)
			await frames(1000000)
			return false
		if gs.is_paused():
			continue
		if _archipel:
			await _drive_a(gs, g, me, seat, host_seat, offered, i)
			continue
		if c.waiting():
			continue
		if gs.mode in ["board", "widget"] and gs.mode_player == seat and g.phase == Game.Phase.DISCARD:
			if g.discard_queue.has(seat):
				var need: int = g.discard_needed[seat]
				var counts: Array = [0, 0, 0, 0, 0]
				for k in 5:
					var take: int = mini(need, int(g.players[seat].res[k]))
					counts[k] = take
					need -= take
				g.discard(seat, counts)
				gs._advance()
			continue
		var r: Dictionary = _drive_c(gs, g, me, i, func(): return gs.mode_player == seat and Bot.actor(g) == seat)
		if r.get("pending", false) or c.waiting():
			_stats.requests += 1
	say("  Gast hängt: Zug %d, Phase %d, Modus %s, Eingang %d" % [turn_of(g), g.phase, gs.mode, c.inbox.size()])
	return false


## Zeigt der Bildschirm gerade eine Meldung zur Verbindung?
func _banner_shown() -> bool:
	for n in main.find_children("*", "CanvasItem", true, false):
		var t = n.get("text")
		if t is String and t.contains("Verbind") and n.is_visible_in_tree():
			return true
	return false
