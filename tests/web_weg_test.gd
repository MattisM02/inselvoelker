extends SceneTree
## Spielprotokoll über den Browser-Weg (docs/security.md, Teil 3): Host und Gast sprechen nicht über ENet, sondern über
## einen Relay-Dienst wie web/dienst (src/raum.js). Die Test-Leitung RelayPipe bietet dieselbe Schnittstelle wie
## net_pipe_enet.gd und verhält sich wie der Dienst: alle Gäste kommen beim Host unter derselben Adresse an, höchstens
## 4 Gäste je Raum, Stücke über 16 KB + 1 Byte trennen den Absender, kein DTLS darunter (der Dienst sieht genau das, was
## NetLink schickt). Zusätzlich kann die Leitung wie ein böswilliger oder schlechter Weg Pakete verdoppeln, vertauschen,
## verlieren, verändern und mitschneiden.
## Geprüft wird, was über diesen Weg anders ist als exe↔exe (tests/net_fuzz_test.gd deckt den Rest über ENet ab):
## Mitschnitt verrät nichts, falscher Code, Sperre bei gemeinsamer Adresse, Wiederholung alter Pakete, Reihenfolge,
## veränderte Pakete, Müll, Flut, Züge außerhalb des eigenen Zugs, Kartenleck an den Gast.
## Alles im selben Prozess, ohne Netz.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://tests/web_weg_test.gd [-- --seed=N] [-- --only=NAME]
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const Game = preload("res://scripts/core/game.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const NetPipeEnet = preload("res://scripts/net/net_pipe_enet.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const WAIT_MS := 8000

var passed := 0
var failed := 0
var cfg: Dictionary
var rng := RandomNumberGenerator.new()


## Ein Raum des Dienstes (wie web/dienst/src/raum.js): ein Host, bis zu 4 Gäste mit Kennung g.
class Relay:
	const MAX_BYTES := 16 * 1024 + 1
	const GAESTE := 4
	const ADRESSE := "dienst"
	var host_pipe = null
	## g -> Gast-Leitung; g -> Ende auf der Host-Seite.
	var guests := {}
	var ends := {}
	## Alles, was über den Dienst lief (Mitschnitt): [von_host, g, Bytes].
	var wire: Array = []
	## Böser/schlechter Weg: Anteil verdoppelter, vertauschter, verlorener Pakete.
	var dup := 0.0
	var swap := 0.0
	var lose := 0.0
	## Einmal ein Byte in einem Paket vom Gast verändern (nach so vielen Paketen; -1 = nie).
	var tamper_after := -1
	var rng: RandomNumberGenerator

	func _init(r: RandomNumberGenerator) -> void:
		rng = r

	func join(p) -> bool:
		if host_pipe == null or guests.size() >= GAESTE:
			return false
		var g := 1
		while guests.has(g):
			g += 1
		p.g = g
		guests[g] = p
		var e := Ende.new()
		e.g = g
		ends[g] = e
		host_pipe.inbox.append([NetPipeEnet.EV_CONNECT, e, null])
		p.inbox.append([NetPipeEnet.EV_CONNECT, "host", null])
		return true

	func carry(from_host: bool, g: int, packet: PackedByteArray) -> bool:
		if packet.size() > MAX_BYTES:
			# Dienst: zu groß → Absender getrennt (1009).
			if from_host:
				host_gone()
			else:
				guest_gone(g, true)
			return false
		wire.append([from_host, g, packet])
		if not from_host and tamper_after >= 0:
			if tamper_after == 0 and packet.size() > 8:
				packet = packet.duplicate()
				packet[packet.size() - 3] ^= 0x20
				tamper_after = -1
			else:
				tamper_after -= 1
		if rng.randf() < lose:
			return true
		var target = guests.get(g) if from_host else host_pipe
		if target == null:
			return true
		var ev := [NetPipeEnet.EV_RECEIVE, "host" if from_host else ends[g], packet]
		var copies := 2 if rng.randf() < dup else 1
		for i in copies:
			if rng.randf() < swap and target.inbox.size() > 0:
				target.inbox.insert(rng.randi_range(maxi(0, target.inbox.size() - 3), target.inbox.size() - 1), ev)
			else:
				target.inbox.append(ev)
		return true

	## Gast weg (er selbst oder der Dienst trennt ihn): Host bekommt die Trennung.
	func guest_gone(g: int, tell_guest: bool) -> void:
		if not guests.has(g):
			return
		var p = guests[g]
		guests.erase(g)
		if host_pipe != null:
			host_pipe.inbox.append([NetPipeEnet.EV_DISCONNECT, ends[g], 0])
		ends.erase(g)
		if tell_guest:
			p.inbox.append([NetPipeEnet.EV_DISCONNECT, "host", 0])
		p.open_end = false

	## Host trennt einen Gast (kick) mit Kennzahl.
	func host_drops(g: int, code: int) -> void:
		if not guests.has(g):
			return
		var p = guests[g]
		guests.erase(g)
		ends.erase(g)
		p.inbox.append([NetPipeEnet.EV_DISCONNECT, "host", code])
		p.open_end = false

	func host_gone() -> void:
		for g in guests.keys():
			host_drops(g, NetLink.BYE_HOST_GONE)
		host_pipe = null


class Ende:
	extends RefCounted
	var g := 0


## Leitung über den Relay-Dienst, Schnittstelle wie net_pipe_enet.gd.
class RelayPipe:
	extends NetPipeEnet
	var relay: Relay
	var host_side := false
	var g := 0
	var inbox: Array = []
	var opened := false
	var open_end := false

	func _init(r: Relay, as_host: bool) -> void:
		relay = r
		host_side = as_host

	func is_open() -> bool:
		return opened

	func listen(_port: int, _bind: String, _max_ends: int) -> int:
		opened = true
		relay.host_pipe = self
		return OK

	func connect_to(_ip: String, _port: int):
		opened = true
		open_end = relay.join(self)
		if not open_end:
			inbox.append([EV_DISCONNECT, "host", 4404])
		return "host"

	func next_event() -> Array:
		if not opened or inbox.is_empty():
			return [EV_NONE, null, null]
		return inbox.pop_front()

	func send(end, packet: PackedByteArray) -> bool:
		if not opened:
			return false
		if host_side:
			return relay.carry(true, int(end.g), packet)
		if not open_end:
			return false
		return relay.carry(false, g, packet)

	func send_legacy(end, packet: PackedByteArray) -> void:
		send(end, packet)

	func drop(end, _later := false, code := 0) -> void:
		if host_side:
			relay.host_drops(int(end.g), code)
		else:
			relay.guest_gone(g, false)
			open_end = false

	func connected(end) -> bool:
		if host_side:
			return end != null and relay.guests.has(int(end.g))
		return open_end

	func address(_end) -> String:
		return Relay.ADRESSE

	func flush() -> void:
		pass

	func close() -> void:
		if not opened:
			return
		opened = false
		if host_side:
			relay.host_gone()
		elif open_end:
			relay.guest_gone(g, false)
			open_end = false
		inbox.clear()


func _initialize() -> void:
	ErrorGuard.install()
	cfg = Game.load_config()
	var seed_value := 20261224
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		if a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
	rng.seed = seed_value
	print("Seed %d" % seed_value)
	var t0 := Time.get_ticks_msec()
	for t in ["test_normal_and_sniff", "test_wrong_code", "test_bad_weg", "test_replay", "test_tamper",
			"test_garbage", "test_forged", "test_flood", "test_room_full"]:
		if only != "" and not t.contains(only):
			continue
		var before := failed
		var t1 := Time.get_ticks_msec()
		call(t)
		print("%s  %s  (%d ms)" % ["PASS" if failed == before else "FAIL", t, Time.get_ticks_msec() - t1])
	print("WEB_WEG Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen, %d s" % [passed, failed, (Time.get_ticks_msec() - t0) / 1000])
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


func _pump(nodes: Array, cond: Callable, ms := WAIT_MS) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		for n in nodes:
			n.poll()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


# --- Aufbau über den Relay-Weg ---------------------------------------------------------

## Host am Dienst (wie start_host, nur mit der Relay-Leitung).
func _host(relay: Relay, code: String) -> NetHost:
	var host := NetHost.new()
	var p := RelayPipe.new(relay, true)
	p.listen(0, "", NetLink.MAX_PEERS)
	host.link._pipe = p
	host.link.is_host = true
	host.link._code = code
	return host


## Gast über den Dienst (wie start_client): erst den Aufbau wie gewohnt, dann die Leitung tauschen.
func _guest(relay: Relay, code: String, name := "Anna") -> NetClient:
	var c := NetClient.new()
	c.prepare(name)
	c.connect_route("127.0.0.1", 9, code)
	var l: NetLink = c.link
	if l._pipe != null:
		l._pipe.close()
	var p := RelayPipe.new(relay, false)
	l._pipe = p
	l._server = p.connect_to("", 0)
	return c


## Host, ein Gast in der Partie (Platz 3, die anderen Bots). Bot 0 hat Entwicklungskarten (Kartenleck-Probe).
func _session(relay: Relay) -> Dictionary:
	var secret := NetCode.new_code()
	var host := _host(relay, secret)
	var seen: Array = []
	host.link.received.connect(func(_id, m): seen.append(JSON.stringify(m)))
	var client := _guest(relay, secret)
	check(_pump([host, client], func(): return client.is_up()), "Gast ist über den Dienst in der Lobby")
	var g := Game.new()
	g.setup(cfg, P4, 11)
	g.players[0].dev_cards = [{"type": "victory_point", "turn": 0}, {"type": "monopoly", "turn": 0}]
	var seats: Array = []
	for i in 4:
		seats.append({"people": P4[i], "name": "Anna" if i == 3 else "", "bot": i != 3, "level": "medium"})
	var gid: int = host.guests.keys()[0] if not host.guests.is_empty() else -1
	host.begin_game(g, {gid: 3}, {"seats": seats, "options": {"board": "standard"}})
	check(_pump([host, client], func(): return client.game != null), "Gast hat die Partie über den Dienst")
	return {"host": host, "client": client, "game": g, "secret": secret, "seen": seen}


func _end(s: Dictionary) -> void:
	s.client.close()
	s.host.close()


func _rand_bytes(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	for i in n:
		b[i] = rng.randi() & 0xFF
	return b


# --- Tests -----------------------------------------------------------------------------

## Normalfall über den Dienst; was der Dienst mitschneidet, enthält keinen Klartext; fremde Karten bleiben verdeckt.
func test_normal_and_sniff() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	var c: NetClient = s.client
	var hidden: Array = c.game.players[0].dev_cards.map(func(d): return str(d.type))
	check(hidden.size() == 2 and hidden.all(func(t): return t == "hidden"), "Fremde Entwicklungskarten kommen nur verdeckt an (%s)" % str(hidden))
	check(not JSON.stringify(c.game.snapshot()).contains("victory_point"), "Keine fremde Kartenart beim Gast")
	var all := PackedByteArray()
	for w in relay.wire:
		all.append_array(w[2])
	var text := all.get_string_from_ascii()
	check(relay.wire.size() > 4 and all.size() > 1000, "Mitschnitt hat Verkehr (%d Pakete, %d Bytes)" % [relay.wire.size(), all.size()])
	for needle in ["Anna", "welcome", "\"t\"", "victory_point", "handelsliga", str(s.secret)]:
		check(not all.hex_encode().contains(needle.to_utf8_buffer().hex_encode()) and not text.contains(needle), "Mitschnitt des Dienstes enthält nicht „%s“" % needle)
	_end(s)


## Falscher Code über den Dienst: Absage, nach MAX_FAILS Fehlversuchen ist die gemeinsame Adresse gesperrt
## (auch für ehrliche Gäste, bis FAIL_BLOCK_MS um ist: bewusst, siehe docs/security.md, Restrisiko).
func test_wrong_code() -> void:
	var relay := Relay.new(rng)
	var secret := NetCode.new_code()
	var host := _host(relay, secret)
	var whys: Array = []
	for i in NetLink.MAX_FAILS:
		var bad := _guest(relay, NetCode.new_code())
		var why := [""]
		bad.closed.connect(func(w): why[0] = w)
		_pump([host, bad], func(): return why[0] != "", WAIT_MS)
		whys.append(why[0])
		bad.close()
		_pump([host], func(): return relay.guests.is_empty(), 1000)
	check(whys.all(func(w): return w == NetLink.WHY_BAD_CODE), "jeder falsche Code bekommt die Absage (%s)" % str(whys))
	eq(host.guests.size(), 0, "kein falscher Gast in der Lobby")
	check(host.link._blocked(Relay.ADRESSE), "Adresse des Dienstes nach %d Fehlversuchen gesperrt" % NetLink.MAX_FAILS)
	var good := _guest(relay, secret)
	var why2 := [""]
	good.closed.connect(func(w): why2[0] = w)
	_pump([host, good], func(): return why2[0] != "" or good.is_up(), WAIT_MS)
	eq(why2[0], NetLink.WHY_BUSY, "während der Sperre: auch der richtige Code wartet („gleich noch einmal“)")
	good.close()
	# Nach der Sperre (hier vorgespult) kommt der richtige Code durch.
	for k in host.link._fails.keys():
		host.link._fails[k][1] = Time.get_ticks_msec() - 1
	var later := _guest(relay, secret)
	check(_pump([host, later], func(): return later.is_up()), "nach der Sperre kommt der richtige Code durch")
	later.close()
	host.close()


## Schlechter oder böser Weg in der laufenden Partie: verdoppelte, vertauschte, verlorene Pakete. Jede Nachricht kommt
## genau einmal und in Reihenfolge an (Zustellsicherung). Die Anmeldung selbst läuft sauber: Ein WebSocket-Dienst
## verdoppelt und vertauscht nie; ein Dienst, der es mit Absicht tut, kann den Beitritt nur verhindern (eine doppelte
## alte Anmeldung trennt den Gast), aber nichts fälschen – das kann er durch Wegwerfen ohnehin (docs/security.md).
func test_bad_weg() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	relay.dup = 0.25
	relay.swap = 0.3
	relay.lose = 0.1
	var host: NetHost = s.host
	var pings: Array = []
	# Nur die eigenen Proben (n ab 1000); der Gast schickt nebenbei seine regelmäßigen ping mit kleinen n.
	host.link.received.connect(func(_id, m): if str(m.get("t", "")) == "ping" and int(m.n) >= 1000: pings.append(int(m.n)))
	for i in 40:
		s.client.link.send(0, {"t": "ping", "n": 1000 + i})
		_pump([host, s.client], func(): return false, 20)
	_pump([host, s.client], func(): return pings.size() >= 40, 15000)
	var want: Array = range(1000, 1040)
	eq(pings, want, "jede Nachricht genau einmal und in Reihenfolge trotz Verdoppeln/Vertauschen/Verlust")
	check(s.client.is_up(), "Verbindung hält")
	_end(s)


## Alte Pakete erneut einspielen (Wiederholungsangriff durch den Dienst oder einen Mithörer): keine doppelte Nachricht,
## kein Zug zweimal, Zustand unverändert.
func test_replay() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	var host: NetHost = s.host
	var g: Game = s.game
	# Was schon einmal ankam; neue regelmäßige ping des Gastes (anderes n) zählen nicht.
	var old_msgs: Array = s.seen.duplicate()
	var got := [0]
	host.link.received.connect(func(_id, m): if JSON.stringify(m) in old_msgs: got[0] += 1)
	var before := SaveGame.state_hash(g)
	var old: Array = relay.wire.filter(func(w): return not w[0])
	var g_id: int = int(relay.guests.keys()[0])
	for w in old:
		host.link._pipe.inbox.append([NetPipeEnet.EV_RECEIVE, relay.ends[g_id], w[2]])
	for w in old:
		host.link._pipe.inbox.append([NetPipeEnet.EV_RECEIVE, relay.ends[g_id], w[2]])
	_pump([host, s.client], func(): return false, 800)
	eq(got[0], 0, "%d alte Pakete doppelt eingespielt: keine der %d Nachrichten kommt ein zweites Mal an" % [old.size(), old_msgs.size()])
	eq(SaveGame.state_hash(g), before, "Zustand unverändert")
	check(s.client.is_up() or host.guests.size() <= 1, "Host bleibt stabil")
	_end(s)


## Der Dienst verändert ein Byte in einem Paket des Gastes: Die Prüfsumme der Sitzung fällt durch, der Gast wird
## getrennt, beim Host kommt nichts Verändertes an.
func test_tamper() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	var host: NetHost = s.host
	var got: Array = []
	host.link.received.connect(func(_id, m): got.append(m))
	var why := [""]
	s.client.closed.connect(func(w): why[0] = w)
	relay.tamper_after = 0
	s.client.link.send(0, {"t": "ping", "n": 4242})
	_pump([host, s.client], func(): return why[0] != "", 15000)
	check(not got.any(func(m): return int(m.get("n", -1)) == 4242), "verändertes Paket kommt beim Host nicht an")
	check(why[0] != "", "verändertes Paket: Gast wird getrennt (%s)" % why[0])
	check(not host.link._peers.values().any(func(r): return r.state == "ready"), "Host hält keine Verbindung mit verändertem Verkehr")
	host.close()


## Müll über den Dienst (Zufallsbytes, leer, bis an die Grenze des Dienstes): Host stürzt nicht ab, trennt, und ein
## ehrlicher Gast kommt danach herein.
func test_garbage() -> void:
	var relay := Relay.new(rng)
	var secret := NetCode.new_code()
	var host := _host(relay, secret)
	var sizes := [0, 1, 7, 64, 500, 1400, 4000, 16 * 1024, Relay.MAX_BYTES]
	for n in sizes:
		var p := RelayPipe.new(relay, false)
		p.connect_to("", 0)
		_pump([host], func(): return false, 30)
		for k in 5:
			p.send("host", _rand_bytes(n))
		_pump([host], func(): return false, 60)
		p.close()
	_pump([host], func(): return host.link._peers.is_empty(), 3000)
	eq(host.link._peers.size(), 0, "keine Müll-Verbindung bleibt beim Host hängen")
	var big := RelayPipe.new(relay, false)
	big.connect_to("", 0)
	check(not big.send("host", _rand_bytes(Relay.MAX_BYTES + 1)) and not big.connected("host"), "über der Grenze des Dienstes: Absender getrennt")
	_pump([host], func(): return false, 50)
	var good := _guest(relay, secret)
	check(_pump([host, good], func(): return good.is_up()), "ehrlicher Gast kommt nach dem Müll herein")
	good.close()
	host.close()


## Züge außerhalb des eigenen Zugs und Unsinn über den Dienst: abgelehnt, Zustand unverändert, Verbindung bleibt.
func test_forged() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	var before := SaveGame.state_hash(g)
	var rej := [0]
	client.rejected.connect(func(_id, _err): rej[0] += 1)
	var acts := [["roll", []], ["end_turn", []], ["build_road", [0]], ["build_settlement", [0]], ["buy_dev", []],
		["bank_trade", [0, 1]], ["play_dev", ["monopoly", 0]], ["move_robber", [0, -1]]]
	var sent := 0
	for a in acts:
		if NetProto.check_action(str(a[0]), a[1]) != "":
			continue
		client.request(str(a[0]), a[1])
		sent += 1
	_pump([host, client], func(): return rej[0] >= sent, 6000)
	check(sent >= 3, "mindestens drei gefälschte Züge geschickt (%d)" % sent)
	eq(rej[0], sent, "jeder Zug außerhalb des eigenen Zugs abgelehnt")
	eq(SaveGame.state_hash(g), before, "Zustand unverändert")
	check(client.is_up(), "Verbindung bleibt")
	_end(s)


## Flut über den Dienst: getrennt, der Host hängt nicht.
func test_flood() -> void:
	var relay := Relay.new(rng)
	var s := _session(relay)
	if s.client.game == null:
		_end(s)
		return
	var host: NetHost = s.host
	var why := [""]
	s.client.closed.connect(func(w): why[0] = w)
	for i in 2000:
		s.client.link.send(0, {"t": "ping", "n": i})
	var max_poll := 0
	var until := Time.get_ticks_msec() + 15000
	while why[0] == "" and Time.get_ticks_msec() < until:
		var p0 := Time.get_ticks_usec()
		host.poll()
		max_poll = maxi(max_poll, Time.get_ticks_usec() - p0)
		s.client.poll()
		OS.delay_msec(1)
	check(why[0] != "", "Flut wird getrennt (%s)" % why[0])
	check(max_poll < 200000, "Host hängt dabei nicht (längster Durchlauf %d ms)" % (max_poll / 1000))
	host.close()


## Raum voll (Dienst: 4 Gäste): der fünfte kommt nicht an den Host; Anmeldungen ohne Code halten den Host nicht auf.
func test_room_full() -> void:
	var relay := Relay.new(rng)
	var secret := NetCode.new_code()
	var host := _host(relay, secret)
	var idle: Array = []
	for i in Relay.GAESTE:
		var p := RelayPipe.new(relay, false)
		p.connect_to("", 0)
		idle.append(p)
	var fifth := _guest(relay, secret)
	var why := [""]
	fifth.closed.connect(func(w): why[0] = w)
	_pump([host, fifth], func(): return why[0] != "", WAIT_MS)
	check(why[0] != "" and not fifth.is_up(), "fünfter Gast im vollen Raum abgewiesen (%s)" % why[0])
	for p in idle:
		p.close()
	_pump([host], func(): return host.link._peers.is_empty(), 3000)
	var good := _guest(relay, secret)
	check(_pump([host, good], func(): return good.is_up()), "danach kommt ein ehrlicher Gast herein")
	good.close()
	host.close()
