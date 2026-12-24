extends SceneTree
## Tests des Aufbaus online (Regelkern über die Leitung, ohne Bildschirm). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_net_test.gd
## Host und Gast laufen im selben Prozess über echte, verschlüsselte Verbindungen auf 127.0.0.1. Den Platz des
## Gastes spielt ein Computer auf dem Abbild des Gastes: Jeder seiner Befehle geht als Wunsch an den Host.
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const BReplica = preload("res://scripts/aufbau/b_replica.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const NetAufbau = preload("res://scripts/net/net_aufbau.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PORT := 24861

var passed := 0
var failed := 0
var _port := PORT
var _cfg := {}


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = Game.load_config("res://data/balance.json", "standard")
	var tests: Array[String] = ["test_replay", "test_no_random", "test_state_check", "test_setup_online", "test_full_game",
		"test_bad_input", "test_reconnect", "test_resync"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			tests.assign(arg.trim_prefix("--only=").split(","))
	for t in tests:
		var before := failed
		call(t)
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	print("AUFBAU_NET_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func _pump(nodes: Array, cond: Callable, ms := 30000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		for n in nodes:
			n.poll()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


static func _free_port_after(p: int) -> int:
	while true:
		p += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(p, "127.0.0.1") == OK:
			probe.close()
			return p
	return p


## Partie mit Mitschrift. setup_done: Die Computer haben die Startplätze schon gesetzt.
func _new_game(seed_value: int, count := 4, setup_done := true) -> BGame:
	var g := BGame.new()
	g.setup(_cfg, BGame.load_aufbau(), P4.slice(0, count), seed_value, 0)
	for i in count:
		g.players[i].player_name = ["Anna", "Ben", "Cleo", "Dora"][i]
	while setup_done and g.phase == "setup":
		var p := g.setup_player()
		var c: Array = BBot.new(g, p).setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	return g


## Einmal über die Leitung: so, wie die Nachricht beim Gast ankommt (JSON, ganze Zahlen wiederhergestellt).
func _wire(d: Dictionary) -> Dictionary:
	var out: Dictionary = NetProto.decode(NetProto.encode({"t": "x", "d": d}), NetProto.MAX_HOST_BYTES)
	return out.get("d", {})


func _all_text(v) -> String:
	return JSON.stringify(v)


# ------------------------------------------------------------------ ohne Leitung

## Die Mitschrift des Hosts, nachgespielt auf dem Anfangsstand, ergibt Schritt für Schritt denselben Stand.
func test_replay() -> void:
	for seed_value in [5, 12]:
		var g := _new_game(seed_value)
		var kit := NetAufbau.new(g)
		var made: Array = NetAufbau.mirror_from(_wire(kit.full_for(0, true)))
		if not check(made[0] != null, "Abbild aus dem Anfangsstand: %s" % str(made[1])):
			return
		var r: BReplica = made[0]
		eq(r.checksum(), g.checksum(), "Anfangsstand gleich")
		var events := {"harvest": 0, "built": 0, "storm": 0, "win": 0}
		r.event.connect(func(kind: String, _d: Dictionary):
			if events.has(kind):
				events[kind] += 1)
		var bots: Array = []
		for p in 4:
			bots.append(BBot.new(g, p, "hard" if p == 0 else "medium"))
		var sums := 0
		var bad := ""
		var bytes := 0
		var batches := 0
		for n in 12000:
			if g.phase != "run":
				break
			g.step()
			for b in bots:
				b.think()
			if n % 7 != 6 and g.phase == "run":
				continue
			var s := kit.snap()
			var st := _wire(kit.state_for(s, 1, true))
			bytes += NetProto.encode(st).size()
			batches += 1
			for op in st.ops:
				if op[0] == "h":
					sums += 1
			check(r.apply_state(st), "Mitschrift angenommen")
			while r.play_next():
				pass
			if bad == "" and (r.desync or r.checksum() != g.checksum()):
				bad = "Tag %d, Schritt %d" % [g.day(), g.tick]
		eq(bad, "", "Abbild bleibt gleich dem Host (Startwert %d)" % seed_value)
		eq(g.phase, "over", "Partie zu Ende")
		eq(r.phase, "over", "auch beim Gast")
		eq(r.winner, g.winner, "derselbe Sieger")
		eq(events.win, 1, "Gast erlebt das Spielende als Ereignis")
		check(events.harvest > 100 and events.built > 10 and events.storm > 1, "Gast erlebt Ernte, Bau und Sturm selbst (%s)" % str(events))
		check(sums > 10, "Prüfsummen gingen mit (%d)" % sums)
		for p in 4:
			eq(r.vp(p), g.vp(p), "Punkte Platz %d" % p)
			eq(Array(r.players[p].res), Array(g.players[p].res), "Vorrat Platz %d" % p)
		eq(JSON.stringify(_wire(r.snapshot()).get("islanders")), JSON.stringify(_wire(g.snapshot()).get("islanders")), "Insulaner gleich")
		print("  Startwert %d: %d Schritte, %d Nachrichten, %.1f Bytes je Sekunde Spielzeit" % [seed_value, g.tick, batches,
			bytes / (g.tick / float(BGame.TICKS_PER_SECOND))])
		check(bytes / (g.tick / float(BGame.TICKS_PER_SECOND)) < 400.0, "Mitschrift bleibt klein")


## Der Gast erfährt nie den Zufall des Hosts im Voraus und zieht selbst nie welchen.
func test_no_random() -> void:
	var g := _new_game(8)
	var kit := NetAufbau.new(g)
	var full := _wire(kit.full_for(0, true))
	var state := NetArchipel.unpack(full.state)
	check(not state.has("rng") and not _all_text(state).contains(str(g.rng.state)), "Anfangsstand ohne Zufall")
	check(not full.has("seed"), "kein Startwert")
	var r: BReplica = NetAufbau.mirror_from(full)[0]
	r.rng.seed = 4711
	var before := r.rng.state
	var bots: Array = []
	for p in 4:
		bots.append(BBot.new(g, p))
	var draws := 0
	var future := false
	for n in 4000:
		g.step()
		for b in bots:
			b.think()
		var st := _wire(kit.state_for(kit.snap(), 1, true))
		for op in st.ops:
			if op[0] in ["s", "c"]:
				draws += (op[op.size() - 1] as Array).size()
		r.apply_state(st)
		while r.play_next():
			pass
		# Vom Sturm kennt der Gast nur die Vorhersage, die alle sehen: Sie entsteht erst einen Tag vor dem Zug.
		if not r.storm_plan.is_empty() and r.storm_move_tick - r.tick > r.ticks_per_day():
			future = true
	check(draws > 4, "Zufall kam mit der Mitschrift (%d Zahlen)" % draws)
	check(not future, "Gast kennt vom Sturm nur die sichtbare Vorhersage")
	eq(r.rng.state, before, "Gast zieht selbst keinen Zufall")
	eq(r.checksum(), g.checksum(), "Stand gleich")
	# Fehlt der Zufall in der Mitschrift, merkt es das Abbild sofort.
	var r2: BReplica = NetAufbau.mirror_from(_wire(kit.full_for(0, true)))[0]
	var g2 := g
	var need := 0
	while need == 0 and g2.phase == "run":
		g2.step()
		for op in g2.journal:
			if op[0] == "s" and not (op[1] as Array).is_empty():
				need += 1
				op[1] = []
		r2.apply_state(_wire({"ops": kit.snap().ops}))
		while r2.play_next():
			pass
	check(r2.desync, "fehlender Zufall wird bemerkt")


## Ein verformter Anfangsstand wird abgewiesen, bevor er übernommen wird.
func test_state_check() -> void:
	var g := _new_game(9)
	var kit := NetAufbau.new(g)
	g.run(120.0)
	kit.snap()
	var good := _wire(kit.full_for(0, true))
	check(NetAufbau.mirror_from(good)[0] != null, "richtiger Stand wird angenommen")
	var cases := {
		"kein Brett": func(f: Dictionary): f.erase("board"),
		"fremdes Volk": func(f: Dictionary): f.people[1] = "niemand",
		"Volk doppelt": func(f: Dictionary): f.people[1] = f.people[0],
		"unbekanntes Brett": func(f: Dictionary): f.preset = "gibtsnicht",
		"Brett passt nicht": func(f: Dictionary): f.board.terrains.pop_back(),
	}
	for name in cases:
		var f: Dictionary = good.duplicate(true)
		cases[name].call(f)
		check(NetAufbau.mirror_from(f)[0] == null, "abgewiesen: %s" % name)
	var edits := {
		"Insulaner auf fremdem Feld": func(d: Dictionary): d.islanders[0].hex = 99999,
		"Insulaner ohne Zuhause": func(d: Dictionary): d.islanders[0].home = 0 if not d.buildings.has(0) else 1,
		"unbekannte Tätigkeit": func(d: Dictionary): d.islanders[0].act = "fliegen",
		"Dauer null": func(d: Dictionary): d.islanders[0].dur = 0,
		"Gebäude außerhalb": func(d: Dictionary): d.buildings[99999] = {"player": 0, "city": false},
		"Weg eines Fremden": func(d: Dictionary): d.roads[d.roads.keys()[0]] = 7,
		"Phase unbekannt": func(d: Dictionary): d.phase = "pause",
		"Sturm außerhalb": func(d: Dictionary): d.storm_hex = 99999,
		"Vorrat negativ": func(d: Dictionary): d.players[0].res[0] = -3,
		"Spieler fehlt": func(d: Dictionary): d.players.pop_back(),
		"Feld fehlt": func(d: Dictionary): d.erase("tick"),
	}
	for name in edits:
		var f: Dictionary = good.duplicate(true)
		var d := NetArchipel.unpack(f.state)
		edits[name].call(d)
		f.state = NetArchipel.pack(d)
		check(NetAufbau.mirror_from(f)[0] == null, "abgewiesen: %s" % name)
	var r := BReplica.new()
	check(not r.apply_state({"ops": "x"}) and not r.apply_state({"ops": [[]]}) and not r.apply_state({"ops": [[1, 2]]}), "verformte Mitschrift abgewiesen")
	var r2: BReplica = NetAufbau.mirror_from(good)[0]
	for op in [["c", 0, "order"], ["c", 0, "kaputt", [], []], ["c", 0, "order", ["road", 99999], []], ["s"], ["q", 1], ["h", 0, 0]]:
		var rr: BReplica = NetAufbau.mirror_from(good)[0]
		rr.apply_state({"ops": [op]})
		rr.play_next()
		check(rr.desync, "falscher Eintrag wird bemerkt: %s" % str(op))
	check(not r2.desync, "unberührtes Abbild bleibt gültig")


# ------------------------------------------------------------------ über die Leitung

## Host mit echter Partie, ein Gast auf Platz seat; die übrigen Plätze spielen Computer am Host.
func _session(seat: int, seed_value := 11, setup_done := true) -> Dictionary:
	_port = _free_port_after(_port)
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(_port, secret, "127.0.0.1"), OK, "Host gestartet")
	var client := NetClient.new()
	client.pump = func():
		host.poll()
		client.poll()
	eq(client.join(NetCode.encode("127.0.0.1", _port, secret), "Ben"), "", "Gast verbindet sich")
	check(_pump([host, client], func(): return client.is_up()), "Gast ist in der Lobby")
	var g := _new_game(seed_value, 4, setup_done)
	var kit := NetAufbau.new(g)
	var s := {"host": host, "client": client, "game": g, "kit": kit, "seat": seat, "bots": {}, "gbot": null, "requests": 0,
		"answers": 0, "rejects": 0, "away": false, "inits": 0}
	for p in 4:
		if p != seat:
			s.bots[p] = BBot.new(g, p)
	host.kit = kit
	host.apply_fn = func(st: int, a: String, args: Array) -> Dictionary:
		var r: Dictionary = kit.apply(st, a, args)
		if bool(r.get("resync", false)):
			host._send_init(host.gid_of_seat(st))
		return r
	client.started.connect(func():
		s.inits += 1
		_guest_bot(s))
	client.applied.connect(func(msg: Dictionary):
		if msg.get("re") is int:
			s.answers += 1)
	client.rejected.connect(func(_id: int, _err: String): s.rejects += 1)
	var seats: Array = []
	for i in 4:
		seats.append({"people": P4[i], "bot": i != seat, "level": ""})
	var gid: int = host.guests.keys()[0] if not host.guests.is_empty() else -1
	s["gid"] = gid
	host.begin_game(g, {gid: seat}, {"seats": seats, "options": {"mode": "aufbau"}})
	check(_pump([host, client], func(): return client.game != null), "Gast hat die Partie")
	eq(str(client.kind), "aufbau", "Gast weiß: Aufbau")
	eq(int(client.seat), seat, "Gast sitzt auf seinem Platz")
	return s


## Computer für den Platz des Gastes: denkt auf dem Abbild, jeder Befehl geht als Wunsch an den Host.
func _guest_bot(s: Dictionary) -> void:
	var client: NetClient = s.client
	var bot := BBot.new(client.game, int(s.seat))
	bot.act = func(a: String, args: Array):
		if client.request(a, args) >= 0:
			s.requests += 1
	s.gbot = bot


## Ein Zeitschritt am Host samt Computern, dann beide Seiten der Leitung; der Gast spielt nach und denkt.
func _tick(s: Dictionary, host_steps := true) -> void:
	var g: BGame = s.game
	var client: NetClient = s.client
	if host_steps and g.phase == "run":
		g.step()
		for p in s.bots:
			s.bots[p].think()
		if s.away:
			s.hbot.think()
	s.host.poll()
	client.poll()
	var r = client.game
	if r != null:
		while r.play_next():
			pass
		if client.is_up() and s.gbot != null and s.gbot.game == r and not r.desync:
			s.gbot.think()


func _synced(s: Dictionary) -> bool:
	var r = s.client.game
	return r != null and r.ops.is_empty() and not r.desync and r.tick == s.game.tick and r.checksum() == s.game.checksum()


func _play(s: Dictionary, until: Callable, limit := 20000) -> void:
	for n in limit:
		if until.call():
			return
		_tick(s)
		OS.delay_usec(300)


## Startplätze über die Leitung: Der Gast setzt selbst, außer der Reihe wird er abgewiesen.
func test_setup_online() -> void:
	var s := _session(1, 21, false)
	var g: BGame = s.game
	var client: NetClient = s.client
	var r: BReplica = client.game
	eq(r.phase, "setup", "Gast beginnt mit den Startplätzen")
	eq(g.setup_player(), 0, "Platz 0 beginnt")
	var spot: int = r.setup_spots()[0]
	var id := client.request("setup_place", [spot, r.setup_roads(spot)[0]])
	check(_pump([s.host, client], func(): return s.rejects == 1), "außer der Reihe: abgewiesen")
	check(id >= 0 and g.buildings.is_empty(), "nichts gesetzt")
	var guard := 0
	while g.phase == "setup" and guard < 4000:
		guard += 1
		var p := g.setup_player()
		if p != 1:
			var c: Array = BBot.new(g, p).setup_choice()
			g.setup_place(p, int(c[0]), int(c[1]))
		else:
			_pump([s.host, client], func():
				while r.play_next():
					pass
				return r.setup_player() == 1, 5000)
			var c: Array = BBot.new(r, 1).setup_choice()
			var before := g.setup_step
			client.request("setup_place", [int(c[0]), int(c[1])])
			check(_pump([s.host, client], func(): return g.setup_step > before, 5000), "Startplatz des Gastes gesetzt")
	eq(g.phase, "run", "Startplätze fertig")
	_pump([s.host, client], func():
		while r.play_next():
			pass
		return r.phase == "run", 5000)
	eq(r.phase, "run", "auch beim Gast")
	eq(r.checksum(), g.checksum(), "Stand gleich")
	var mine := 0
	for v in g.buildings:
		if int(g.buildings[v].player) == 1:
			mine += 1
	eq(mine, 2, "zwei Siedlungen des Gastes")
	s.host.close()


## Ganze Partie: drei Computer am Host, den Platz des Gastes spielt sein eigener Computer über die Leitung.
func test_full_game() -> void:
	var s := _session(1, 31)
	var g: BGame = s.game
	var client: NetClient = s.client
	var worst := 0
	var t0 := Time.get_ticks_msec()
	for n in 30000:
		if g.phase != "run":
			break
		_tick(s)
		if client.game != null:
			worst = maxi(worst, g.tick - int(client.game.tick))
		OS.delay_usec(300)
	eq(g.phase, "over", "Partie zu Ende (Tag %d)" % g.day())
	check(_pump([s.host, client], func():
		_tick(s, false)
		return _synced(s), 10000), "Gast am Ende auf dem Stand des Hosts")
	eq(str(client.game.phase), "over", "Gast sieht das Spielende")
	eq(int(client.game.winner), g.winner, "derselbe Sieger")
	check(s.requests > 20, "Gast hat über die Leitung gespielt (%d Wünsche)" % s.requests)
	check(_pump([s.host, client], func(): return s.answers + s.rejects == s.requests, 5000),
		"jeder Wunsch genau einmal beantwortet (%d + %d von %d)" % [s.answers, s.rejects, s.requests])
	check(g.vp(1) >= 4, "der Gast hat mitgebaut (%d Punkte)" % g.vp(1))
	eq(s.inits, 1, "kein Neuabgleich nötig")
	print("  %d Wünsche, %d abgelehnt, größter Rückstand %d Schritte, %d ms" % [s.requests, s.rejects, worst, Time.get_ticks_msec() - t0])
	s.host.close()


## Falsche Wünsche ändern nichts: unbekannter Name, falsche Angaben, fremde Plätze gibt es gar nicht.
func test_bad_input() -> void:
	var s := _session(2, 41)
	var g: BGame = s.game
	var client: NetClient = s.client
	_play(s, func(): return g.tick >= 200)
	s.gbot = null
	_pump([s.host, client], func():
		_tick(s, false)
		return _synced(s) and not client.waiting(), 5000)
	var sum := g.checksum()
	var rejects: int = s.rejects
	var bad: Array = [
		["zaubern", []], ["order", []], ["order", ["road"]], ["order", ["palast", 3]], ["order", ["road", -1]], ["order", ["road", 99999]],
		["order", [3, "road"]], ["order", ["road", 3, 4]], ["assign", [99999]], ["assign", ["x"]], ["grow", [-5]], ["trade", [0, 9]],
		["trade", [7, 1]], ["trade", [0]], ["use_ability", [1]], ["setup_place", [0, 0]], ["resync", [1]], ["step", []], ["restore", []],
		["setup", []], ["_finish", []], ["command", []], ["play", []], ["make_guard", [99999]], ["recall", [true]],
		["offer", [0, 0]], ["offer", [0, 9]], ["offer", [0]], ["accept", [99]], ["accept", [-1]], ["accept", []], ["withdraw", [1]],
		["_end_offer", [0]],
	]
	for b in bad:
		var n: int = s.rejects
		client.request(str(b[0]), b[1])
		check(_pump([s.host, client], func(): return s.rejects == n + 1, 4000), "abgewiesen: %s" % str(b))
	eq(s.rejects - rejects, bad.size(), "alle falschen Wünsche abgewiesen")
	eq(s.answers + s.rejects, s.requests + bad.size(), "keiner wurde ausgeführt")
	eq(g.checksum(), sum, "Stand des Hosts unverändert")
	check(client.is_up(), "Gast bleibt verbunden")
	# Handel unter Spielern über die Leitung: Der Gast bietet an (Wunsch), ein Platz am Host nimmt an.
	var seat := int(s.seat)
	var other := (seat + 1) % g.players.size()
	var give := -1
	var want := -1
	for r in Res.COUNT:
		if give < 0 and int(g.players[seat].res[r]) >= 1:
			give = r
	for r in Res.COUNT:
		if r != give and int(g.players[other].res[r]) >= 1:
			want = r
	if give >= 0 and want >= 0:
		g.command(seat, "withdraw", [])
		client.request("offer", [give, want])
		check(_pump([s.host, client], func():
			_tick(s, false)
			return g.has_offer(seat) and _synced(s), 5000), "Angebot des Gastes steht am Host")
		eq(client.game.offer_of(seat).get("give", -1), give, "der Gast sieht sein Angebot")
		var mine := int(g.players[seat].res[want])
		check(g.command(other, "accept", [seat]).ok, "ein Platz am Host nimmt an")
		check(_pump([s.host, client], func():
			_tick(s, false)
			return _synced(s) and not client.game.has_offer(seat), 5000), "der Tausch kommt beim Gast an")
		eq(int(client.game.players[seat].res[want]), mine + 1, "der Gast hat das Verlangte bekommen")
		eq(client.game.checksum(), g.checksum(), "beide Seiten gleich nach dem Tausch")
	else:
		check(false, "Vorräte für den Handelstest vorhanden")
	# Form, die schon die Leitung abweist (Gast wird getrennt): kein Text als Name, zu viele Angaben.
	check(NetProto.check_client({"t": "do", "id": 1, "a": "order", "args": [1, 2, 3, 4, 5, 6, 7, 8, 9]}) != "", "zu viele Angaben: Form abgewiesen")
	eq(NetProto.check_client({"t": "do", "id": 1, "a": "order", "args": ["road", 5]}), "", "Form eines Aufbau-Wunschs")
	# Ein erlaubter Wunsch geht danach wie immer.
	var r: BReplica = client.game
	var hi := -1
	for h in g.board.hexes.size():
		if g.workers(2, h) > 0:
			hi = h
	var ans: int = s.answers
	client.request("recall", [hi])
	check(_pump([s.host, client], func(): return s.answers == ans + 1, 5000), "richtiger Wunsch wird ausgeführt")
	_pump([s.host, client], func():
		_tick(s, false)
		return _synced(s), 5000)
	eq(r.checksum(), g.checksum(), "Gast danach auf dem Stand des Hosts")
	s.host.close()


## Abbruch mitten in der Partie: Der Computer vertritt den Gast, er kommt zurück und spielt weiter.
func test_reconnect() -> void:
	var s := _session(1, 51)
	var g: BGame = s.game
	var host: NetHost = s.host
	var client: NetClient = s.client
	_play(s, func(): return g.tick >= 600)
	check(g.phase == "run", "Partie läuft (Tag %d)" % g.day())
	var left := [-1]
	host.guest_left.connect(func(gid, _w): left[0] = gid)
	client.link.close()
	check(_pump([host], func(): return left[0] == int(s.gid), 20000), "Host bemerkt den Abbruch")
	check(host.guests.has(int(s.gid)) and not host.is_online(int(s.gid)), "Platz bleibt reserviert")
	s["hbot"] = BBot.new(g, 1)
	s.away = true
	var built := g.vp(1)
	var from := g.tick
	for n in 3000:
		g.step()
		for p in s.bots:
			s.bots[p].think()
		s.hbot.think()
		host.poll()
	check(g.tick == from + 3000 and g.phase == "run", "Partie ging ohne den Gast weiter")
	var old = client.game
	eq(client.rejoin(), "", "Gast verbindet sich neu")
	check(_pump([host, client], func(): return client.is_up() and client.game != null and client.game != old, 20000), "Gast hat die Partie wieder")
	s.away = false
	eq(int(client.seat), 1, "derselbe Platz")
	eq(int(client.game.checksum()), g.checksum(), "Stand nach dem Wiederverbinden stimmt sofort")
	check(g.vp(1) >= built, "der Platz hat nichts verloren")
	_play(s, func(): return g.phase != "run")
	eq(g.phase, "over", "Partie nach dem Wiederverbinden zu Ende gespielt")
	check(_pump([host, client], func():
		_tick(s, false)
		return _synced(s), 10000), "Gast am Ende auf dem Stand des Hosts")
	eq(s.inits, 2, "genau ein neuer Anfangsstand")
	host.close()


## Weicht das Abbild ab, fällt es an der nächsten Prüfsumme auf, und der Gast holt sich den Stand neu.
func test_resync() -> void:
	var s := _session(1, 61)
	var g: BGame = s.game
	var client: NetClient = s.client
	_play(s, func(): return g.tick >= 300)
	var old = client.game
	old.players[0].res[Res.WOOD] += 5
	var asked := [false]
	_play(s, func():
		if old.desync and not asked[0]:
			asked[0] = true
			client.request(NetAufbau.RESYNC, [])
		return client.game != old, 4000)
	check(old.desync, "Abweichung an der Prüfsumme bemerkt")
	check(client.game != old, "Gast hat einen neuen Stand")
	check(g.tick - 300 <= 2 * NetAufbau.CHECK_EVERY + 20, "innerhalb weniger Sekunden (%d Schritte)" % (g.tick - 300))
	check(_pump([s.host, client], func():
		_tick(s, false)
		return _synced(s), 5000), "neuer Stand gleich dem Host")
	_play(s, func(): return g.tick >= 900)
	check(_pump([s.host, client], func():
		_tick(s, false)
		return _synced(s), 5000), "danach bleibt er gleich")
	eq(s.inits, 2, "genau ein Neuabgleich")
	s.host.close()
