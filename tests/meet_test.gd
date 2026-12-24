extends SceneTree
## Online-Spiel mit dem kurzen Code, echt verbunden auf 127.0.0.1: Host und Gast finden sich über einen
## nachgebauten Vermittlungsdienst und einen nachgebauten STUN-Server (tests/fake_services.gd) oder über den
## Rundruf im eigenen Netz, stanzen den Weg und sprechen darüber wie gewohnt (ENet mit DTLS, Sitzung aus
## dem Code). Kein Paket verlässt diesen Rechner. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/meet_test.gd

const Fake = preload("res://tests/fake_services.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetMeet = preload("res://scripts/net/net_meet.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")

## Erste Wahl der Ports; belegt (andere Reihe zugleich, etwa net_lag_test.gd ab 24860), geht es in Hunderter-
## schritten weiter. BOARD_PORT + 5 bleibt frei: dort antwortet absichtlich niemand.
const PORT_BASE := 24851
var BOARD_PORT := PORT_BASE
var STUN_PORT := PORT_BASE + 10

var passed := 0
var failed := 0
var board := Fake.Board.new()
var stun := Fake.Stun.new()
var _sessions: Array = []


const ErrorGuard = preload("res://tests/error_guard.gd")


func _initialize() -> void:
	ErrorGuard.install()
	OnlineSession.bind_address = "127.0.0.1"
	OnlineSession.upnp_enabled = false
	var up := false
	for k in 40:
		BOARD_PORT = PORT_BASE + 100 * k
		STUN_PORT = BOARD_PORT + 10
		if not _free_tcp(BOARD_PORT + 5):
			continue
		if board.start(BOARD_PORT):
			if stun.start(STUN_PORT):
				up = true
				break
			board.stop()
	check(up, "nachgebauter Vermittlungsdienst und STUN-Server laufen (Port %d/%d)" % [BOARD_PORT, STUN_PORT])
	for t in ["test_board", "test_lan", "test_spare_server", "test_long_code", "test_wrong_code", "test_board_down"]:
		var before := failed
		await call(t)
		for s in _sessions:
			s.close()
			s.free()
		_sessions.clear()
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	board.stop()
	stun.stop()
	print("MEET_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))


## Hört dort niemand? (Gegenprobe mit einem eigenen Server, der sofort wieder schließt.)
func _free_tcp(port: int) -> bool:
	var probe := TCPServer.new()
	var ok := probe.listen(port, "127.0.0.1") == OK
	probe.stop()
	return ok


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func session() -> OnlineSession:
	var s := OnlineSession.new()
	_sessions.append(s)
	return s


## Wartet, bis cond stimmt; Dienste und Sitzungen laufen dabei weiter.
func wait_for(cond: Callable, ms := 6000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		board.poll()
		stun.poll()
		for s in _sessions:
			s.poll()
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _setup(internet: bool, lan: bool, servers: Array) -> void:
	OnlineSession.internet_enabled = internet
	OnlineSession.lan_enabled = lan
	OnlineSession.meet_servers = servers
	OnlineSession.stun_servers = [["127.0.0.1", STUN_PORT]]
	board.topics.clear()
	board.bodies.clear()
	board.headers.clear()


## Host öffnen, Gast tritt mit dem Code bei; liefert [host, gast, grund] (grund: warum der Gast scheiterte).
func _pair(code_of: Callable, ms := 8000) -> Array:
	var h := session()
	eq(h.start_host(), OK, "Host öffnet die Lobby")
	var joined := [0]
	h.host.guest_joined.connect(func(_gid): joined[0] += 1)
	# Der Gastgeber nimmt jede Anfrage an (abgelehnt wird in tests/net_test.gd und online_game_test.gd).
	h.join_asked.connect(func(k, _n): h.answer_join(k, true))
	var g := session()
	var why := [""]
	g.guest_closed.connect(func(w): why[0] = w)
	eq(g.join(code_of.call(h), "Anna"), "", "Gast beginnt den Beitritt")
	await wait_for(func(): return (g.client != null and g.client.is_up() and joined[0] > 0) or why[0] != "", ms)
	return [h, g, why[0]]


func _up(r: Array) -> bool:
	return r[1].client != null and r[1].client.is_up() and r[0].host.guests.size() == 1


## Über den Treffpunkt im Internet (hier: nachgebaut), ohne Rundruf.
func test_board() -> void:
	_setup(true, false, ["http://127.0.0.1:%d" % BOARD_PORT])
	var r: Array = await _pair(func(h): return h.code())
	var h: OnlineSession = r[0]
	var g: OnlineSession = r[1]
	eq(NetCode.normalize(h.code()).length(), 6, "der Host zeigt einen Code aus 6 Zeichen")
	eq(h.best_code(), h.code(), "und nur diesen")
	if not check(_up(r), "Gast ist über den Treffpunkt beim Host angekommen (%s)" % r[2]):
		return
	eq(str(h.host.guests.values()[0].name), "Anna", "mit seinem Namen")
	check(stun.asked >= 2, "beide Seiten haben ihre Adresse erfragt")
	eq(g._g_state, "linked", "der Gast spricht über den gestanzten Weg")
	check(g._boards.is_empty(), "der Gast hat den Treffpunkt wieder verlassen")
	# Was der Dienst zu sehen bekam: einen zufälligen Namen und Unlesbares.
	var topic: String = NetMeet.keys(NetMeet.room_master(h.code_text)).topic
	check(board.topics.size() >= 3 and board.topics.all(func(t): return t == topic), "ein Treffpunkt, dessen Name aus dem Code folgt")
	check(not topic.contains(NetCode.normalize(h.code()).to_lower()) and not topic.to_upper().contains(NetCode.normalize(h.code())), "der Name verrät den Code nicht")
	check(board.bodies.size() >= 2, "Gast und Host haben je eine Nachricht abgelegt")
	var leak := false
	for b in board.bodies:
		var raw := Marshalls.base64_to_raw(str(b)).get_string_from_ascii()
		leak = leak or str(b).contains("127.0.0.1") or raw.contains("127.0.0.1") or str(b).contains("Anna") or raw.contains("Anna") or raw.contains("\"c\"")
	check(not leak, "keine Adresse und kein Name lesbar beim Dienst")
	check(board.headers.all(func(hd): return hd.has("X-Cache: no") and hd.has("X-Firebase: no")), "der Dienst soll nichts speichern und nichts weiterreichen")
	# Die Verbindung trägt: Der Host schickt den Stand der Lobby, der Gast bekommt ihn.
	var got := [false]
	g.client.lobby.connect(func(_m): got[0] = true)
	h.host.broadcast({"t": "lobby", "seats": [], "x": "y".repeat(20000)})
	check(await wait_for(func(): return got[0]), "große Nachricht des Hosts kommt beim Gast an")
	# Wiederverbinden: neuer Weg über den Treffpunkt (derselbe Platz in der Partie: tests/online_game_test.gd).
	g._in_game = true
	g.client.link.close()
	g.client._on_down(NetLink.WHY_CLOSED)
	check(g.is_reconnecting(), "nach dem Abriss versucht der Gast es neu")
	check(await wait_for(func(): return g.client.is_up(), 12000), "und ist wieder verbunden")
	eq(g._g_state, "linked", "wieder über einen gestanzten Weg")


## Ohne Internet: Rundruf im eigenen Netz.
func test_lan() -> void:
	_setup(false, true, [])
	var r: Array = await _pair(func(h): return h.code())
	check(_up(r), "Gast findet den Host im eigenen Netz (%s)" % r[2])
	eq(board.topics.size(), 0, "ohne jeden Dienst")


## Der erste Dienst ist tot: Der zweite reicht.
func test_spare_server() -> void:
	_setup(true, false, ["http://127.0.0.1:%d" % (BOARD_PORT + 5), "http://127.0.0.1:%d" % BOARD_PORT])
	var r: Array = await _pair(func(h): return h.code())
	check(_up(r), "ein Dienst fällt aus, der andere vermittelt (%s)" % r[2])


## Der lange Code mit Adresse gilt weiter.
func test_long_code() -> void:
	_setup(false, false, [])
	var r: Array = await _pair(func(h): return h.code_lan())
	check(_up(r), "Beitritt mit dem langen Code (%s)" % r[2])


## Gültig aussehender Code, aber kein Spiel darunter: sauberes Ende mit Meldung.
func test_wrong_code() -> void:
	_setup(true, true, ["http://127.0.0.1:%d" % BOARD_PORT])
	var r: Array = await _pair(func(h): return _other_room(h.code_text), 20000)
	check(not _up(r), "falscher Code: keine Verbindung")
	eq(r[2], OnlineSession.WHY_NOBODY, "Meldung: Code stimmt nicht oder Spiel nicht mehr offen")
	eq(r[0].host.guests.size(), 0, "beim Host kommt niemand an")
	eq(r[0]._pairs.size(), 0, "und er beginnt keinen Verbindungsversuch")
	for s in _sessions:
		s.close()
	# Derselbe Treffpunkt (erste drei Zeichen gleich), Rest falsch: Der Host antwortet, aber der Gast kann die
	# Antwort nicht öffnen – keine Adresse, kein Weg, dieselbe Meldung.
	var r2: Array = await _pair(func(h): return h.code_text.left(3) + _other_room(h.code_text.substr(3) + "AAA").left(3), 20000)
	check(not _up(r2), "falscher Code am selben Treffpunkt: keine Verbindung")
	eq(r2[2], OnlineSession.WHY_NOBODY, "Meldung wie bei einem fremden Code")
	eq(r2[0].host.guests.size(), 0, "beim Host kommt niemand an")
	check(r2[0]._pairs.values().all(func(p): return not p.got_c), "der Host bekommt keine Adressen des Gastes")


## Ein Code, der sich in den ersten drei Zeichen sicher unterscheidet.
func _other_room(code: String) -> String:
	var out := ""
	for i in 3:
		var k := NetCode.ALPHABET.find(code[i])
		out += NetCode.ALPHABET[(k + 1) % NetCode.ALPHABET.length()]
	return out + code.substr(3)


## Der Treffpunkt ist nicht erreichbar: Der Host merkt es, im eigenen Netz geht es weiter.
func test_board_down() -> void:
	_setup(true, true, ["http://127.0.0.1:%d" % (BOARD_PORT + 5)])
	var h := session()
	eq(h.start_host(), OK, "Host öffnet die Lobby")
	check(not h.meet_online() and not h.meet_failed(), "zuerst: wird freigeschaltet")
	check(await wait_for(func(): return h.meet_failed(), 15000), "dann: Treffpunkt nicht erreichbar")
	h.join_asked.connect(func(k, _n): h.answer_join(k, true))
	var g := session()
	eq(g.join(h.code(), "Ben"), "", "Gast beginnt den Beitritt")
	check(await wait_for(func(): return g.client.is_up()), "im eigenen Netz klappt es trotzdem")
