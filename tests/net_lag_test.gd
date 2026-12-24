extends SceneTree
## Online unter schlechter Leitung, schnell und ohne Bildschirm (< 3 Minuten). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/net_lag_test.gd
## Jeder Fall läuft in einem eigenen Prozess, alle zugleich (einzeln: -- --case=N, mit Ablauf: -- --log).
## Host und ein Gast laufen im selben Prozess über echte, verschlüsselte Verbindungen; dazwischen sitzt der Störer
## tests/lossy_link.gd (Verzögerung mit Schwankung, Paketverlust, Ausfall). Je Fall spielen Computer einige Züge,
## klassisch und Archipel; der Platz des Gastes wird über seinen Spiegel gespielt (jede Aktion ein Wunsch).
## Ausfälle (2–10 s) kommen einmal, während ein Wunsch des Gastes unterwegs ist (Gast), und einmal, während der Host
## Ereignisse verschickt (Host). Ist der Gast getrennt, spielt am Host ein Computer seinen Platz, der Gast versucht
## es alle 3 Sekunden neu (wie OnlineSession).
## Gemessen und geprüft: nichts hängt; jeder Wunsch wird genau einmal beantwortet; die Schritte des Hosts kommen
## lückenlos und in Reihenfolge an; der Spiegel gleicht dem Host bei jeder Entscheidung des Gastes und am Ende;
## während eines Ausfalls zeigen beide Seiten „hakt“ (oder sind getrennt) und danach geht es von selbst weiter.
## Exit-Code 0 = alles bestanden.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ANetDesk = preload("res://scripts/archipel/a_net_desk.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetView = preload("res://scripts/net/net_view.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const LossyLink = preload("res://tests/lossy_link.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PORT := 24800
## Ohne jeden Fortschritt am Host so lange: hängt.
## (Bei 15 % Verlust kann die Rückkehr nach einem Ausfall so lange dauern: 3 s bis „hakt“, 10 s bis der Gast die
## stumme Verbindung aufgibt, bis 20 s für einen Aufbau, der am Verlust scheitert, dann der nächste.)
const HANG_MS := 50000
## Notbremse je Fall.
const CASE_MS := 70000
## Der Gast versucht es nach einer Trennung so oft neu (OnlineSession: alle 3 s).
const RETRY_MS := 3000
const HOST_STEP_MS := 60

## Fälle: Modus, Verzögerung, Schwankung (ms), Verlust, Ausfälle [[ab Zug, Dauer ms, wann]], so viele Züge.
const CASES := [
	{"name": "klassisch 100 ms, 5 %", "mode": "classic", "delay": 100, "jitter": 30, "loss": 0.05, "cuts": [[3, 2000, "guest"]], "turns": 9},
	{"name": "klassisch 300 ms, 5 %", "mode": "classic", "delay": 300, "jitter": 60, "loss": 0.05, "cuts": [[3, 5000, "host"]], "turns": 5},
	{"name": "klassisch 800 ms, 15 %", "mode": "classic", "delay": 800, "jitter": 100, "loss": 0.15, "cuts": [], "turns": 1},
	{"name": "klassisch 100 ms, 15 %, 10 s weg", "mode": "classic", "delay": 100, "jitter": 30, "loss": 0.15, "cuts": [[3, 10000, "guest"], [6, 2000, "host"]], "turns": 9},
	{"name": "Archipel 100 ms, 5 %", "mode": "archipel", "delay": 100, "jitter": 30, "loss": 0.05, "cuts": [[2, 2000, "guest"]], "turns": 5},
	{"name": "Archipel 300 ms, 15 %", "mode": "archipel", "delay": 300, "jitter": 60, "loss": 0.15, "cuts": [[2, 5000, "host"]], "turns": 4},
	{"name": "Archipel 800 ms, 5 %, 10 s weg", "mode": "archipel", "delay": 800, "jitter": 100, "loss": 0.05, "cuts": [[2, 10000, "guest"]], "turns": 4},
]

var passed := 0
var failed := 0
var _port := PORT
## -- --log: Ablauf jedes Falls ausgeben, nicht nur bei Fehlern.
var _verbose := false


func _initialize() -> void:
	ErrorGuard.install()
	var t0 := Time.get_ticks_msec()
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			only = int(a.get_slice("=", 1))
		elif a == "--log":
			_verbose = true
	if only < 0:
		_run_all(t0)
		return
	# Ein Fall in diesem Prozess (eigene Ports je Fall, damit alle Fälle zugleich laufen können).
	_port = PORT + 10 * only
	var c: Dictionary = CASES[only]
	var row := _run(c)
	row["s"] = (Time.get_ticks_msec() - t0) / 1000.0
	print("%s  %s (%.1f s)" % ["PASS" if failed == 0 else "FAIL", c.name, row.s])
	print("ROW|%s | %d | %d | %d/%d | %d | %d/%d | %s | %s | %.1f" % [row.name, row.turns, row.requests, row.answer_avg, row.answer_max,
		row.drops, row.stall_guest, row.stall_host, str(row.back), row.bytes, row.s])
	print("NET_LAG_CASE %d %d" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))


## Alle Fälle zugleich, je einer in einem eigenen Prozess (sie warten fast nur auf die Leitung): so dauert die Reihe
## so lange wie ihr längster Fall statt wie alle zusammen.
func _run_all(t0: int) -> void:
	var jobs: Array = []
	for ci in CASES.size():
		var args := ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tests/net_lag_test.gd", "--", "--case=%d" % ci]
		if _verbose:
			args.append("--log")
		var job := {"args": args, "out": [], "code": -1, "thread": Thread.new()}
		job.thread.start(func():
			var out: Array = []
			job.code = OS.execute(OS.get_executable_path(), job.args, out, true)
			job.out = out)
		jobs.append(job)
	var rows: Array = []
	for ci in jobs.size():
		var job: Dictionary = jobs[ci]
		job.thread.wait_to_finish()
		var text := _utf8("\n".join(job.out))
		var got := false
		for line in text.split("\n"):
			if line.begins_with("ROW|"):
				rows.append(line.substr(4))
			elif line.begins_with("NET_LAG_CASE "):
				passed += int(line.get_slice(" ", 1))
				failed += int(line.get_slice(" ", 2))
				got = true
			elif line.begins_with("PASS") or line.begins_with("FAIL") or line.begins_with("  - ") or line.begins_with("    ") \
					or line.begins_with("SCRIPT ERROR") or line.begins_with("ERROR") or line.begins_with("FEHLER"):
				print(line)
		if not got or int(job.code) != 0:
			check(got and int(job.code) == 0, "%s: Prozess endet sauber (Exit %d)" % [CASES[ci].name, job.code])
	print("")
	print("Fall | Züge | Wünsche | Antwort Mittel/max ms | Trennungen | Aussetzer Gast/Host | zurück nach ms | Bytes Mittel/max (gepackt) | s")
	for r in rows:
		print(r)
	print("NET_LAG_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen (%.0f s)" % [passed, failed, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(ErrorGuard.code(failed == 0))


## Unter Windows kommt die Ausgabe der Kindprozesse Byte für Byte als Zeichen an: wieder als UTF-8 lesen.
static func _utf8(text: String) -> String:
	var b := PackedByteArray()
	for i in text.length():
		var u := text.unicode_at(i)
		if u > 255:
			return text
		b.append(u)
	var fixed := b.get_string_from_utf8()
	return fixed if fixed != "" else text


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


static func _free_port_after(p: int) -> int:
	while true:
		p += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(p, "127.0.0.1") == OK:
			probe.close()
			return p
	return p


## Öffentlicher Zustand am Host und beim Gast gleich?
func _same(s: Dictionary) -> bool:
	var m = s.client.game
	if m == null:
		return false
	if s.archipel:
		for n in NetArchipel.fields():
			if NetArchipel.plain(s.game.get(n)) != NetArchipel.plain(m.get(n)):
				return false
		return true
	var a: Dictionary = NetView.state_for(s.game.snapshot(), -1, true)
	var b: Dictionary = NetView.state_for(m.snapshot(), -1, true)
	a.erase("undo")
	b.erase("undo")
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)


func _tick(s: Dictionary) -> void:
	if _verbose and Time.get_ticks_msec() >= int(s.get("stat_at", 0)):
		s["stat_at"] = Time.get_ticks_msec() + 1000
		var sv = s.client.link._server
		var hp := []
		for id in s.host.link._peers:
			var pe: ENetPacketPeer = s.host.link._peers[id].peer
			hp.append("%d:%s rtt %d dr %d var %d" % [id, s.host.link._peers[id].state, pe.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), pe.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE),
				pe.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)])
		_note(s, "  Gast %s rtt %d var %d | Host %s | Störer %s" % [s.client.link._state, sv.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if sv != null else -1,
			sv.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE) if sv != null else -1, ", ".join(hp), str(s.lossy.stats)])
	s.lossy.pump()
	s.host.poll()
	s.client.poll()
	s.lossy.pump()


func _pump(s: Dictionary, cond: Callable, ms: int) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		_tick(s)
		_retry(s)
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


## Gast getrennt: alle 3 Sekunden ein neuer Versuch mit seiner Kennung.
func _retry(s: Dictionary) -> void:
	var c: NetClient = s.client
	if c.is_up() or not s.down or Time.get_ticks_msec() < int(s.retry_at):
		return
	s.down = false
	s.retry_at = Time.get_ticks_msec() + RETRY_MS
	s.tries += 1
	_note(s, "Gast versucht es neu")
	c.rejoin()


func _session(c: Dictionary) -> Dictionary:
	_port = _free_port_after(_port)
	var archipel: bool = c.mode == "archipel"
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(_port, secret, "127.0.0.1"), OK, "Host gestartet")
	var lossy := LossyLink.new()
	var lport := lossy.start(_port, hash(c.name))
	check(lport > 0, "Störer gestartet")
	var client := NetClient.new()
	var s := {"host": host, "client": client, "lossy": lossy, "archipel": archipel, "seat": 1, "down": false, "retry_at": 0,
		"tries": 0, "drops": 0, "sent": {}, "answered": {}, "dup": [], "late": [], "gaps": [], "last_n": -1,
		"answer_sum": 0, "answer_n": 0, "answer_max": 0, "stall_guest": 0, "stall_host": 0, "requests": 0, "mismatch": [],
		"back": [], "log": [], "host_next": 0, "bytes_n": 0, "bytes_sum": 0, "bytes_max": 0, "z_sum": 0, "z_max": 0, "t0": Time.get_ticks_msec()}
	client.pump = func(): _tick(s)
	# Größe jeder Nachricht an den Gast, so wie sie über die Leitung geht.
	host.tap = func(_gid, msg):
		var n := NetProto.encode(msg).size()
		var z := NetLink._pack(NetProto.encode(msg)).size()
		s.bytes_n += 1
		s.bytes_sum += n
		s.bytes_max = maxi(int(s.bytes_max), n)
		s.z_sum += z
		s.z_max = maxi(int(s.z_max), z)
	eq(client.join(NetCode.encode("127.0.0.1", lport, secret), "Anna"), "", "Gast verbindet sich")
	# Zwei Computer spielen schneller, als das Ratenlimit für Menschen erlaubt.
	host.link.rate_burst = 1000000.0
	host.link.rate_per_sec = 1000000.0
	check(_pump(s, func(): return client.is_up(), 30000), "Gast ist in der Lobby")
	client.closed.connect(func(why):
		_note(s, "Gast getrennt: %s" % why)
		s.down = true
		s.drops += 1
		s.retry_at = maxi(int(s.retry_at), Time.get_ticks_msec() + 200))
	client.stall.connect(func(on):
		_note(s, "Gast: hakt" if on else "Gast: wieder Nachrichten")
		if on: s.stall_guest += 1)
	host.guest_stall.connect(func(_gid, on):
		_note(s, "Host: Gast hakt" if on else "Host: Gast wieder da (hakt nicht mehr)")
		if on: s.stall_host += 1)
	host.guest_left.connect(func(_gid, why): _note(s, "Host: Gast weg (%s)" % why))
	host.guest_back.connect(func(_gid): _note(s, "Host: Gast wieder da"))
	client.started.connect(func(): _note(s, "Gast hat den Stand"))
	client.joined.connect(func(): _note(s, "Gast angemeldet"))
	# Lückenlos und in Reihenfolge: Nach dem Anfangsstand (n) kommt n+1, n+2, …
	client.link.received.connect(_on_guest_msg.bind(s))
	var seats: Array = []
	var g
	if archipel:
		g = AGame.new()
		eq(g.setup(AGame.load_config(), P4, 31, ["Anna", "Ben", "Cleo", "Dora"]), "", "Partie angelegt")
		var kit := NetArchipel.new(g)
		var desk := ANetDesk.new(g)
		var hbot := ABot.new(32)
		desk.is_bot = func(_p: int) -> bool: return false
		desk.bot_of = func(): return hbot
		kit.desk = desk
		host.kit = kit
		s["hbot"] = hbot
		s["gbot"] = ABot.new(77)
		for i in 4:
			seats.append({"people": P4[i], "bot": i != 1, "level": ""})
	else:
		g = Game.new()
		g.setup(Game.load_config(), P4, 23)
		s["hbot"] = Bot.new(77, Bot.load_weights())
		s["gbot"] = Bot.new(78, Bot.load_weights())
		for i in 4:
			seats.append({"people": P4[i], "name": "Anna" if i == 1 else "", "bot": i != 1, "level": "medium"})
	s["game"] = g
	s["gid"] = host.guests.keys()[0] if not host.guests.is_empty() else -1
	host.begin_game(g, {s.gid: 1}, {"seats": seats, "options": {"mode": "archipel"} if archipel else {"board": "standard"}})
	check(_pump(s, func(): return client.game != null, 30000), "Gast hat die Partie")
	return s


func _on_guest_msg(_id: int, msg: Dictionary, s: Dictionary) -> void:
	match str(msg.get("t", "")):
		"init":
			s.last_n = int(msg.get("n", -1))
		"ev":
			if int(msg.n) != int(s.last_n) + 1:
				s.gaps.append([s.last_n, msg.n])
			s.last_n = int(msg.n)
			if msg.get("re") is int:
				_answered(s, int(msg.re))
		"rej":
			if msg.get("id") is int:
				_answered(s, int(msg.id))


func _note(s: Dictionary, text: String) -> void:
	s.log.append("%6.1f s  %s" % [(Time.get_ticks_msec() - int(s.t0)) / 1000.0, text])


## Was beim Gast anders ist als am Host (Fehlersuche).
func _why(s: Dictionary) -> String:
	var c: NetClient = s.client
	var parts := ["up %s" % c.is_up(), "offen %s" % str(c._open.keys()), "inbox %d" % c.inbox.size(),
		"Host online %s" % s.host.is_online(int(s.gid)), "Warteschlange %d" % s.host._queue.size(),
		"n %d/%d" % [s.last_n, s.host._n], "hakt %s/%s" % [c.stalled, s.host.stalled.has(int(s.gid))]]
	var m = c.game
	if m != null and s.archipel:
		parts.append("Zug %d/%d Phase %d/%d am Zug %d/%d" % [m.turn, s.game.turn, m.phase, s.game.phase, m.current, s.game.current])
		for n in NetArchipel.fields():
			if NetArchipel.plain(s.game.get(n)) != NetArchipel.plain(m.get(n)):
				parts.append("Feld %s" % n)
	elif m != null:
		parts.append("Zug %d/%d Phase %d/%d am Zug %d/%d" % [m.turn_number, s.game.turn_number, m.phase, s.game.phase, Bot.actor(m), Bot.actor(s.game)])
	return ", ".join(parts)


func _answered(s: Dictionary, id: int) -> void:
	if s.answered.has(id):
		s.dup.append(id)
		return
	s.answered[id] = true
	if s.sent.has(id):
		var ms: int = Time.get_ticks_msec() - int(s.sent[id])
		s.answer_sum += ms
		s.answer_n += 1
		s.answer_max = maxi(int(s.answer_max), ms)


func _turn(s: Dictionary) -> int:
	return int(s.game.turn) if s.archipel else int(s.game.turn_number)


func _over(s: Dictionary) -> bool:
	return s.game.phase == (AGame.Phase.GAME_OVER if s.archipel else Game.Phase.GAME_OVER)


## Wer muss am Host gerade handeln?
func _actor(s: Dictionary) -> int:
	return int(s.game.current) if s.archipel else Bot.actor(s.game)


## Spiegel des Gastes auf dem Stand des Hosts, kein eigener Wunsch offen?
func _synced(s: Dictionary) -> bool:
	var c: NetClient = s.client
	var m = c.game
	if m == null or not c.is_up() or c.waiting() or not c.inbox.is_empty():
		return false
	if s.archipel:
		return m.turn == s.game.turn and m.phase == s.game.phase and m.current == s.game.current
	return Bot.actor(m) == Bot.actor(s.game) and m.phase == s.game.phase and m.turn_number == s.game.turn_number


## Nach einem Ausfall wieder da: verbunden, keine Meldung „hakt“, und der Gast hat den letzten Schritt des Hosts.
func _caught_up(s: Dictionary) -> bool:
	var gid := int(s.gid)
	return s.client.is_up() and s.host.is_online(gid) and not s.client.stalled and not s.host.stalled.has(gid) \
		and int(s.last_n) == int(s.host._n)


func _run(c: Dictionary) -> Dictionary:
	var s := _session(c)
	var host: NetHost = s.host
	var client: NetClient = s.client
	var lossy: LossyLink = s.lossy
	lossy.delay_ms = int(c.delay)
	lossy.jitter_ms = int(c.jitter)
	lossy.loss = float(c.loss)
	var cuts: Array = c.cuts.duplicate(true)
	var cut_info := {}  # laufender Ausfall: {end, ms, seen_guest, seen_host}
	var start := Time.get_ticks_msec()
	var last_change := start
	var last_key := ""
	var hung := false
	while not _over(s) and (_turn(s) < int(c.turns) or not cut_info.is_empty() or not cuts.is_empty()) and Time.get_ticks_msec() - start < CASE_MS:
		_tick(s)
		_retry(s)
		var now := Time.get_ticks_msec()
		var key := "%d/%d/%d" % [host._n, _turn(s), _actor(s)]
		if key != last_key:
			last_key = key
			last_change = now
		elif now - last_change > HANG_MS:
			hung = true
			break
		# Laufender Ausfall: sehen beide Seiten ihn (ab 3 s)? Danach: wann geht es wieder?
		if not cut_info.is_empty():
			if lossy.is_cut():
				if client.stalled or not client.is_up():
					cut_info.seen_guest = true
				if host.stalled.has(int(s.gid)) or not host.is_online(int(s.gid)):
					cut_info.seen_host = true
			elif _caught_up(s):
				cut_info.ok = now - int(cut_info.end)
				_note(s, "weiter nach %d ms" % cut_info.ok)
				s.back.append(cut_info.ok)
				if int(cut_info.ms) >= 3500:
					check(cut_info.seen_guest, "%s: Gast zeigt den Ausfall von %d ms" % [c.name, cut_info.ms])
					check(cut_info.seen_host, "%s: Host zeigt den Ausfall von %d ms" % [c.name, cut_info.ms])
				cut_info = {}
		var who := _actor(s)
		var guest_turn: bool = who == 1
		var guest_here: bool = host.is_online(int(s.gid))
		# Ausfall „Host“: während ein Computer am Host handelt und Ereignisse hinausgehen.
		if cut_info.is_empty() and not cuts.is_empty() and _turn(s) >= int(cuts[0][0]) and cuts[0][2] == "host" and not guest_turn:
			_start_cut(s, cuts.pop_front(), cut_info)
		if not guest_turn or not guest_here:
			# Ist der Gast getrennt, spielt am Host ein Computer für ihn (GameScreen.net_away). Computer handeln am
			# Bildschirm mit Pausen; hier ein Schritt je HOST_STEP_MS (sonst wäre die Partie vorbei, bevor der Gast zurück ist).
			if now >= int(s.host_next):
				s.host_next = now + HOST_STEP_MS
				s.hbot.step(s.game)
			else:
				OS.delay_msec(1)
			continue
		if not _synced(s):
			OS.delay_msec(1)
			continue
		if not _same(s):
			s.mismatch.append(_turn(s))
			if not _pump(s, func(): return _same(s), 5000):
				break
		var before: int = client._next_id
		s.gbot.step(client.game)
		var now2 := Time.get_ticks_msec()
		for id in range(before, client._next_id):
			s.sent[id] = now2
			s.requests += 1
		# Ausfall „Gast“: gleich nachdem ein Wunsch losgeschickt ist.
		if cut_info.is_empty() and not cuts.is_empty() and _turn(s) >= int(cuts[0][0]) and cuts[0][2] == "guest" and client._next_id > before:
			_start_cut(s, cuts.pop_front(), cut_info)
	var turns := _turn(s)
	var before_fail := failed
	check(not hung, "%s: hängt nicht (Zug %d, %s)" % [c.name, turns, last_key])
	check(Time.get_ticks_msec() - start < CASE_MS or turns >= int(c.turns), "%s: %d Züge in der Zeit (nur Zug %d)" % [c.name, c.turns, turns])
	eq(cuts.size(), 0, "%s: alle Ausfälle durchgespielt" % c.name)
	# Ausklingen: Leitung wieder ruhig, alles muss ankommen.
	check(_pump(s, func(): return _synced(s) and host.is_online(int(s.gid)) and _same(s), 30000),
		"%s: am Ende sieht der Gast den Stand des Hosts" % c.name)
	if not cut_info.is_empty() and not cut_info.has("ok"):
		check(false, "%s: nach dem Ausfall von %d ms geht es nicht weiter" % [c.name, cut_info.ms])
	check(s.requests > 1, "%s: der Gast hat über die Leitung gespielt (%d Wünsche)" % [c.name, s.requests])
	eq(s.dup, [], "%s: kein Wunsch doppelt beantwortet" % c.name)
	eq(s.gaps, [], "%s: Schritte des Hosts lückenlos und in Reihenfolge" % c.name)
	eq(s.mismatch, [], "%s: Spiegel gleicht dem Host bei jeder Entscheidung" % c.name)
	# Jeder Wunsch bekommt eine Antwort, außer er war unterwegs, als die Verbindung riss.
	var open := 0
	for id in s.sent:
		if not s.answered.has(id):
			open += 1
	check(open <= int(s.drops), "%s: jeder Wunsch beantwortet (%d offen, %d Trennungen)" % [c.name, open, s.drops])
	if failed > before_fail or _verbose:
		print("    Stand: ", _why(s))
		for l in s.log:
			print("    ", l)
	var row := {"name": c.name, "turns": turns, "requests": s.requests, "answer_avg": int(s.answer_sum) / maxi(1, int(s.answer_n)),
		"answer_max": s.answer_max, "drops": s.drops, "stall_guest": s.stall_guest, "stall_host": s.stall_host, "back": s.back,
		"bytes": "%d/%d (gepackt %d/%d)" % [int(s.bytes_sum) / maxi(1, int(s.bytes_n)), s.bytes_max, int(s.z_sum) / maxi(1, int(s.bytes_n)), s.z_max]}
	client.close()
	host.close()
	lossy._exit_tree()
	lossy.free()
	return row


func _start_cut(s: Dictionary, cut: Array, info: Dictionary) -> void:
	_note(s, "Ausfall %d ms (%s), Zug %d" % [cut[1], cut[2], _turn(s)])
	s.lossy.cut(int(cut[1]))
	info.end = Time.get_ticks_msec() + int(cut[1])
	info.ms = int(cut[1])
	info.seen_guest = false
	info.seen_host = false
