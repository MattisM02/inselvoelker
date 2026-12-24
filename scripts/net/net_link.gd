extends RefCounted
## Verbindung des Online-Spiels: ENet über DTLS (verschlüsseltes UDP), darüber die Sitzung aus net_crypto.gd.
## Deren Schlüssel kommt aus einem Schlüsselaustausch mit dem Einladungscode als Passwort (net_pake.gd).
## Host: nimmt Gäste an, die den Einladungscode kennen. Gast: verbindet sich mit einem Host.
## Schutz auf dieser Ebene: Größengrenze je Nachricht, Ratenlimit je Gast, Zeitlimit für die Anmeldung,
## Sperre nach mehreren falschen Codes von derselben Adresse, strenge Prüfung jeder Gast-Nachricht.
## poll() muss regelmäßig laufen (jedes Bild).

const NetCrypto = preload("res://scripts/net/net_crypto.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetTransport = preload("res://scripts/net/net_transport.gd")
const NetSicher = preload("res://scripts/net/net_sicher.gd")

## Host: ein Gast hat sich mit dem richtigen Code ausgewiesen.
signal peer_ready(id: int)
signal peer_left(id: int, why: String)
## Geprüfte Nachricht (Host: von Gast id; Gast: id = 0, vom Host).
signal received(id: int, msg: Dictionary)
## Gast: verschlüsselt verbunden / Verbindung beendet oder gescheitert.
signal link_up
signal link_down(why: String)

const MAX_PEERS := 16
## Gäste, die gleichzeitig noch in der Anmeldung stecken dürfen.
const MAX_PENDING := 6
## Anmeldung und Verbindungsaufbau dürfen so lange dauern. Der Aufbau braucht etwa acht Wege über die Leitung
## (DTLS, ENet, Schlüsselaustausch): bei 300 ms Verzögerung 6–10 s, bei 800 ms gut 12 s (tests/net_lag_test.gd).
## Ohne bekannte Laufzeit (erster Beitritt) gilt die längste Grenze; beim Wiederverbinden richtet sie sich nach der
## zuletzt gemessenen Laufzeit (connect_timeout), damit ein gescheiterter Versuch nicht unnötig lange wartet:
## Scheitert der DTLS-Handschlag einmal (Paketverlust), wird er nie fertig, erst ein neuer Versuch hilft.
const HELLO_TIMEOUT_MS := 20000
const CONNECT_TIMEOUT_MS := 20000
const CONNECT_TIMEOUT_MIN_MS := 12000
## Zeitablauf von ENet ohne Antwort der Gegenseite (Grenze für Wiederholungen, mindestens, höchstens; ms).
## Die Grenze für Wiederholungen ist so hoch, dass nur die Höchstzeit zählt (mit 32 trennte ENet bei kurzer
## Leitung schon nach 5–8 s Ausfall). Der Gast gibt vor dem Host auf: Er verbindet sich dann selbst neu, und der Host
## ersetzt die alte Verbindung (kein „Computer übernimmt“). In der Partie trennt der Gast schon nach 10 s Stille
## (NetClient.DEAD_MS): ENet wartet nach Verlusten mit jeder Wiederholung doppelt so lange, ohne zu trennen, und eine
## Richtung kann minutenlang stumm bleiben.
const PEER_TIMEOUT_LIMIT := 256
const PEER_TIMEOUT_MIN_MS := 4000
const GUEST_TIMEOUT_MAX_MS := 12000
const HOST_TIMEOUT_MAX_MS := 15000
## ENet-Drossel (Abstand ms, schneller, langsamer): ENet verkleinert nach Laufzeitsprüngen (jede Wiederholung bei
## Paketverlust ist einer) das Sendefenster bis auf ein Paket; dann geht nur noch eines je Laufzeit hinaus, und nach
## einem Aussetzer schaffte die Richtung zum Gast ein Paket je Sekunde (tests/net_lag_test.gd). Das Spiel schickt
## nur wenige kleine Nachrichten, es gibt nichts zu stauen: nie langsamer werden.
const THROTTLE_INTERVAL_MS := 5000
const THROTTLE_ACCEL := 2
const THROTTLE_DECEL := 0
## Ratenlimit je Gast: so viele Nachrichten auf einmal, so viele je Sekunde dauerhaft.
const RATE_BURST := 60.0
const RATE_PER_SEC := 30.0
## Falsche Codes je Adresse, bevor sie eine Weile gesperrt wird.
const MAX_FAILS := 5
## Falsche Codes insgesamt (alle Adressen; über den Treffpunkt kommen alle Gäste von 127.0.0.1).
const MAX_FAILS_ALL := 10
const FAIL_BLOCK_MS := 60000
## Anmeldungen, die der Host durchrechnet (Schlüsselaustausch, je ~0,1 s Rechenzeit): je Adresse so viele auf einmal
## und so viele je Sekunde dauerhaft, dazu eine Grenze für alle Adressen zusammen. Darüber antwortet er „gerade keine
## Anmeldung“ (BUSY), ohne zu rechnen; sonst hielte eine Flut von Anmeldungen ohne Code das Spiel des Hosts an
## (tests/net_fuzz_test.gd). Über den Treffpunkt kommen alle Gäste von 127.0.0.1: Sieben Gäste, die nach einem
## Aussetzer gleichzeitig zurückkommen, passen weit unter die Grenze.
const HELLO_BURST := 12.0
const HELLO_PER_SEC := 0.5
const HELLO_BURST_ALL := 24.0
const HELLO_PER_SEC_ALL := 1.0
const SID_BYTES := 16
## Zustellung: ENet trägt die Pakete nur noch ohne Garantie und ohne Reihenfolge; Nummern, Quittungen und
## Wiederholungen macht net_sicher.gd (nach einem Ausfall läuft die Leitung binnen einer Sekunde wieder, statt dass
## ENet die Wartezeit mit jeder Wiederholung verdoppelt). So passt dieselbe Sicherung später auf jeden Transport.
const ROH := ENetPacketPeer.FLAG_UNSEQUENCED
## Pakete der Zustellsicherung je Gast (Teile, Quittungen): so viele auf einmal, so viele je Sekunde dauerhaft.
## Weit über dem, was ein ehrlicher Gast schickt; die Grenze für Nachrichten (RATE_*) gilt unverändert.
const FRAME_BURST := 600.0
const FRAME_PER_SEC := 300.0
## Wer gehen muss (Absage, Rauswurf), bleibt so lange verbunden, bis die Begründung quittiert ist, höchstens so lange.
const LEAVE_MS := 3000
## Zeitablauf von ENet selbst: weit über den eigenen Grenzen. ENet schickt seine Lebenszeichen mit Zustellgarantie
## und verdoppelter Wartezeit; nach einem Ausfall von 10 s trennte es deshalb kurz NACH der Rückkehr der Leitung.
## Ob die Gegenseite noch da ist, misst die Zustellsicherung (NetSicher.still): GUEST_/HOST_TIMEOUT_MAX_MS.
const ENET_TIMEOUT_MAX_MS := 60000
## Verschlüsselung plus ein Byte, ob gepackt (_pack).
const SEAL_OVERHEAD := 16 + 32 + 16 + 1
## Ab dieser Länge wird eine Nachricht vor dem Verschlüsseln gepackt (Deflate): Ein Spielstand passt dann meist in
## ein einziges UDP-Paket statt in drei bis fünf Teile. Bei Paketverlust zählt das doppelt: Geht ein Teil verloren,
## wartet die ganze Nachricht auf seine Wiederholung (ENet verdoppelt die Wartezeit jedes Mal), gemessen in
## tests/net_lag_test.gd.
const PACK_FROM := 200
enum Pack { PLAIN, DEFLATE }
## Antworten auf die Anmeldung (unverschlüsselt, ein Byte nach der Kennung).
enum Hello { OK, VERSION, BAD_CODE, BUSY }

const WHY_CLOSED := "Die Verbindung wurde getrennt."
const WHY_UNREACHABLE := "Der Host ist nicht erreichbar."
const WHY_VERSION := "Host und Gast haben verschiedene Spielversionen."
const WHY_BAD_CODE := "Der Code passt nicht zu diesem Spiel (abgelaufen oder falsch)."
const WHY_HOST_GONE := "Der Host hat das Spiel beendet."
const WHY_BUSY := "Der Host nimmt gerade keine Anmeldung an – gleich noch einmal versuchen."
## Kennzahl in der Trennung von ENet: Der Host hat sich verabschiedet. Die Trennung verwirft beim Gast den
## Abschied (kick), wenn beide im selben Paket ankommen; die Zahl kommt trotzdem an.
const BYE_HOST_GONE := 1

var is_host := false
## Ratenlimit (Tests mit Computern auf beiden Seiten spielen schneller als jeder Mensch und heben es an).
var rate_burst := RATE_BURST
var rate_per_sec := RATE_PER_SEC
var _conn: ENetConnection
var _code := ""
## Host: id -> {peer, state ("hello", "auth", "ready"), session, since, tokens, stamp, ip}
var _peers := {}
## Verbindungen, die nur noch ihre letzte Nachricht zustellen: [{peer, rel, until}]
var _leaving: Array = []
var _next_id := 1
var _fails := {}
## Host: Marken für Anmeldungen je Adresse und "*" (alle): key -> [Marken, Zeitpunkt ms].
var _hellos := {}
var _swept := 0
## Gast
var _server: ENetPacketPeer
var _session
var _rel: NetSicher
var _pake = null
var _state := ""
var _since := 0
var _down_sent := false
## Host: farewell() ist gelaufen, die Trennung trägt BYE_HOST_GONE.
var _bye := false
## Host: belegter Port (für _retire).
var _port := 0
## So lange wird eine geschlossene Verbindung noch bedient, bevor destroy() das DTLS-Ende schickt (_retire).
const DYING_MS := 500
## Geschlossene Verbindungen, die noch bedient werden: {conn, until (ms), port}.
static var _dying: Array = []
## Gast: zuletzt gemessene Laufzeit hin und zurück (ms, 0 = unbekannt) und die Grenze des laufenden Aufbaus.
var last_rtt := 0
var _connect_ms := CONNECT_TIMEOUT_MS


func is_open() -> bool:
	return _conn != null


## Host starten. Liefert OK oder einen Fehler (Port belegt).
func start_host(port: int, code: String, bind := "*") -> int:
	close()
	# Belegten Port vorher still prüfen: ENet meldet sonst bei jedem Fehlversuch einen Engine-Fehler ins Log
	# (OnlineSession probiert mehrere Ports der Reihe nach).
	var probe := PacketPeerUDP.new()
	if probe.bind(port, bind) != OK:
		# Belegt vielleicht noch die eigene, gerade geschlossene Verbindung (_retire): die sofort zerstören.
		_reap(true, port)
		if probe.bind(port, bind) != OK:
			return ERR_ALREADY_IN_USE
	probe.close()
	_conn = ENetConnection.new()
	var err := _conn.create_host_bound(bind, port, MAX_PEERS, 1)
	if err == OK:
		err = _conn.dtls_server_setup(TLSOptions.server(NetTransport.key(), NetTransport.cert()))
	if err != OK:
		_conn = null
		return err
	is_host = true
	_code = code
	_port = port
	return OK


## Als Gast verbinden; das Ergebnis kommt als link_up oder link_down.
func start_client(ip: String, port: int, code: String) -> int:
	close()
	# Das Transport-Zertifikat ist für alle gleich (net_transport.gd): DTLS verschlüsselt den Datenstrom,
	# Echtheit und Vertraulichkeit gegenüber dem richtigen Host sichert der Schlüsselaustausch mit dem Code.
	_conn = ENetConnection.new()
	var err := _conn.create_host(1, 1)
	if err == OK:
		err = _conn.dtls_client_setup("inselvoelker", TLSOptions.client_unsafe(NetTransport.cert()))
	if err != OK:
		_conn = null
		return err
	is_host = false
	_code = code
	_server = _conn.connect_to_host(ip, port, 1)
	if _server == null:
		_conn.destroy()
		_conn = null
		return ERR_CANT_CONNECT
	_state = "connecting"
	_since = Time.get_ticks_msec()
	_connect_ms = connect_timeout(last_rtt)
	_down_sent = false
	return OK


## Grenze für den Verbindungsaufbau bei dieser Laufzeit (ms; 0 = unbekannt): gut acht Wege über die Leitung
## (gemessen: 300 ms je Richtung bis 10 s, 800 ms gut 12 s) plus Rechenzeit, mindestens 12 s, höchstens 20 s.
static func connect_timeout(rtt_ms: int) -> int:
	if rtt_ms <= 0:
		return CONNECT_TIMEOUT_MS
	return clampi(8 * rtt_ms + 5000, CONNECT_TIMEOUT_MIN_MS, CONNECT_TIMEOUT_MS)


## Host: allen Verbundenen den Grund sagen, bevor die Verbindung endet (sonst versuchen Gäste es weiter).
func farewell(why: String) -> void:
	if _conn == null:
		return
	for id in _peers:
		if _peers[id].state == "ready":
			send(id, {"t": "kick", "why": why})
	_conn.flush()
	_bye = why == WHY_HOST_GONE


func close() -> void:
	if _conn != null:
		# Was noch wartet (z. B. der Abschied des Gastes), erst hinausschicken: Trennen verwirft sonst die Warteschlange.
		_conn.flush()
		for id in _peers:
			_peers[id].peer.peer_disconnect_now(BYE_HOST_GONE if _bye else 0)
		for l in _leaving:
			l.peer.peer_disconnect_now()
		if _server != null and _server.get_state() != ENetPacketPeer.STATE_DISCONNECTED:
			_server.peer_disconnect_now()
		_conn.flush()
		_retire(_conn, _port)
	_conn = null
	_port = 0
	_bye = false
	_peers.clear()
	_leaving.clear()
	_rel = null
	_server = null
	_session = null
	_state = ""


## Geschlossene Verbindungen erst nach DYING_MS zerstören und bis dahin weiter bedienen. destroy() schickt das
## DTLS-Ende (close_notify) sofort hinterher; unter Linux kam es im Nachtlauf in derselben Abfrage an wie Abschied
## und Trennung, und der DTLS-Gast verwarf dann alles: Statt „Der Host hat das Spiel beendet.“ stand dort nur
## „Die Verbindung wurde getrennt.“, und ein Gast, der auf den neuen Code wartete, hing (tests/online_test.gd,
## tests/online_game_test.gd). Mit dem Abstand liegt das DTLS-Ende eine halbe Sekunde hinter der Trennung.
static func _retire(conn: ENetConnection, port: int) -> void:
	_dying.append({"conn": conn, "until": Time.get_ticks_msec() + DYING_MS, "port": port})
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		_reap(true)
	elif not tree.process_frame.is_connected(_reap_frame):
		tree.process_frame.connect(_reap_frame)


static func _reap_frame() -> void:
	_reap(false)


## Sterbende Verbindungen bedienen (Ereignisse verwerfen, neue Verbindungen gleich abweisen); fällige oder alle
## (all) zerstören. port > 0: nur die, die diesen Port belegen (start_host braucht ihn sofort wieder).
static func _reap(all: bool, port := 0) -> void:
	var now := Time.get_ticks_msec()
	for k in range(_dying.size() - 1, -1, -1):
		var d: Dictionary = _dying[k]
		var conn: ENetConnection = d.conn
		var due: bool = (all and (port == 0 or int(d.port) == port)) or now >= int(d.until)
		if not due:
			for i in 64:
				var ev: Array = conn.service(0)
				if ev[0] == ENetConnection.EVENT_NONE or ev[0] == ENetConnection.EVENT_ERROR:
					break
				if ev[0] == ENetConnection.EVENT_CONNECT and ev[1] != null:
					ev[1].peer_disconnect_now()
			continue
		conn.flush()
		conn.destroy()
		_dying.remove_at(k)
	var tree := Engine.get_main_loop() as SceneTree
	if _dying.is_empty() and tree != null and tree.process_frame.is_connected(_reap_frame):
		tree.process_frame.disconnect(_reap_frame)


## Nachricht senden (Host: an Gast id; Gast: an den Host, id egal). false, wenn nicht verbunden.
func send(id: int, msg: Dictionary) -> bool:
	var data := NetProto.encode(msg)
	if is_host:
		if not _peers.has(id) or _peers[id].state != "ready" or data.size() > NetProto.MAX_HOST_BYTES:
			return false
		return _out(_peers[id].peer, _peers[id].rel, _peers[id].session.seal(_pack(data)))
	if _state != "ready" or data.size() > NetProto.MAX_CLIENT_BYTES:
		return false
	return _out(_server, _rel, _session.seal(_pack(data)))


## Nachricht über die Zustellsicherung auf die Leitung geben.
func _out(peer: ENetPacketPeer, rel: NetSicher, data: PackedByteArray) -> bool:
	var ok := true
	for frame in rel.sende(data, Time.get_ticks_msec()):
		ok = peer.send(0, frame, ROH) == OK and ok
	return ok


## Wiederholungen und Quittungen, die jetzt fällig sind.
func _tick(peer: ENetPacketPeer, rel: NetSicher, now: int) -> void:
	for frame in rel.takt(now):
		peer.send(0, frame, ROH)


## Verbindung beenden, sobald ihre letzte Nachricht (Absage, Rauswurf) angekommen ist.
func _leave(rec: Dictionary) -> void:
	_leaving.append({"peer": rec.peer, "rel": rec.rel, "until": Time.get_ticks_msec() + LEAVE_MS})


## Nachricht für die Leitung: ein Byte Art (Pack), dann der Text, ab PACK_FROM Bytes gepackt, wenn das kürzer ist.
static func _pack(data: PackedByteArray) -> PackedByteArray:
	if data.size() >= PACK_FROM:
		var z := data.compress(FileAccess.COMPRESSION_DEFLATE)
		if z.size() < data.size():
			z.insert(0, Pack.DEFLATE)
			return z
	var out := data.duplicate()
	out.insert(0, Pack.PLAIN)
	return out


## Gegenstück zu _pack; entpackt höchstens max_bytes (keine Bombe aus winzigen Paketen). Leer = unbrauchbar.
static func _unpack(data: PackedByteArray, max_bytes: int) -> PackedByteArray:
	if data.is_empty():
		return PackedByteArray()
	var body := data.slice(1)
	match int(data[0]):
		Pack.PLAIN:
			return body
		Pack.DEFLATE:
			return _inflate(body, max_bytes)
	return PackedByteArray()


## Entpacken in Schritten: hört auf, sobald mehr als max_bytes herauskämen (decompress_dynamic packt dagegen erst
## alles aus und schreibt bei Überlänge oder abgeschnittenen Daten eine Fehlerzeile der Engine ins Log). Den Kopf des
## zlib-Stroms prüft es vorab (Verfahren 8, Prüfsumme, kein Wörterbuch); kaputter Inhalt hinter einem gültigen Kopf
## schreibt weiterhin eine Zeile, trennt den Gast aber sofort (tests/net_fuzz_test.gd).
static func _inflate(body: PackedByteArray, max_bytes: int) -> PackedByteArray:
	if body.size() < 6 or (body[0] & 0x0f) != 8 or (body[0] >> 4) > 7 or (body[1] & 0x20) != 0 or (body[0] * 256 + body[1]) % 31 != 0:
		return PackedByteArray()
	var z := StreamPeerGZIP.new()
	if z.start_decompression(true, 16384) != OK:
		return PackedByteArray()
	var out := PackedByteArray()
	var pos := 0
	var idle := 0
	while idle < 2:
		var moved := false
		if pos < body.size():
			var r: Array = z.put_partial_data(body.slice(pos))
			if int(r[0]) != OK:
				return PackedByteArray()
			pos += int(r[1])
			moved = int(r[1]) > 0
		var n := z.get_available_bytes()
		if n > 0:
			out.append_array(z.get_partial_data(n)[1])
			moved = true
			if out.size() > max_bytes:
				return PackedByteArray()
		idle = 0 if moved else idle + 1
	return out if pos == body.size() else PackedByteArray()


## Host: Gast mit Begründung trennen.
func kick(id: int, why: String) -> void:
	if not _peers.has(id):
		return
	var rec: Dictionary = _peers[id]
	if rec.state == "ready":
		send(id, {"t": "kick", "why": why})
		_leave(rec)
	else:
		rec.peer.peer_disconnect_now()
	var announced := bool(rec.get("announced", false))
	_peers.erase(id)
	if announced:
		peer_left.emit(id, why)


func poll() -> void:
	if _conn == null:
		return
	for i in 256:
		var ev: Array = _conn.service(0)
		if _conn == null or ev[0] == ENetConnection.EVENT_NONE or ev[0] == ENetConnection.EVENT_ERROR:
			break
		if is_host:
			_host_event(ev)
		else:
			_client_event(ev)
		if _conn == null:
			return
	var now := Time.get_ticks_msec()
	if is_host:
		for id in _peers.keys():
			var rec: Dictionary = _peers[id]
			_tick(rec.peer, rec.rel, now)
			if rec.state == "ready" and rec.rel.still(now) > HOST_TIMEOUT_MAX_MS:
				# Leitung tot (wie ein Zeitablauf von ENet): trennen und melden.
				rec.peer.peer_disconnect_now()
				_peers.erase(id)
				if bool(rec.get("announced", false)):
					peer_left.emit(id, WHY_CLOSED)
		for i in range(_leaving.size() - 1, -1, -1):
			var l: Dictionary = _leaving[i]
			_tick(l.peer, l.rel, now)
			if l.rel.offen() == 0 or now > int(l.until):
				l.peer.peer_disconnect_later()
				_leaving.remove_at(i)
		if now - _swept > 5000:
			_sweep(now)
		for id in _peers.keys():
			if _peers[id].state != "ready" and now - int(_peers[id].since) > HELLO_TIMEOUT_MS:
				_peers[id].peer.peer_disconnect_now()
				_peers.erase(id)
	else:
		if _rel != null and _server != null:
			_tick(_server, _rel, now)
			if _state == "ready" and _rel.still(now) > GUEST_TIMEOUT_MAX_MS:
				_down(WHY_CLOSED)
				return
		if (_state == "connecting" or _state == "hello") and now - _since > _connect_ms:
			_down(WHY_UNREACHABLE)


# --- Host -------------------------------------------------------------------------

func _id_of(peer: ENetPacketPeer) -> int:
	for id in _peers:
		if _peers[id].peer == peer:
			return id
	return -1


## Gesperrt: zu viele falsche Codes von dieser Adresse oder insgesamt in der letzten Minute.
func _blocked(ip: String) -> bool:
	return _over(ip, MAX_FAILS) or _over("*", MAX_FAILS_ALL)


func _over(key: String, limit: int) -> bool:
	if not _fails.has(key):
		return false
	var f: Array = _fails[key]
	if Time.get_ticks_msec() >= int(f[1]):
		_fails.erase(key)
		return false
	return int(f[0]) >= limit


## Darf von dieser Adresse jetzt eine Anmeldung durchgerechnet werden? Zieht dann je eine Marke ab.
func _hello_ok(ip: String) -> bool:
	var now := Time.get_ticks_msec()
	var mine := _refill(ip, HELLO_BURST, HELLO_PER_SEC, now)
	var all := _refill("*", HELLO_BURST_ALL, HELLO_PER_SEC_ALL, now)
	if mine < 1.0 or all < 1.0:
		return false
	_hellos[ip][0] = mine - 1.0
	_hellos["*"][0] = all - 1.0
	return true


func _refill(key: String, burst: float, per_sec: float, now: int) -> float:
	var b: Array = _hellos.get(key, [burst, now])
	var tokens := minf(burst, float(b[0]) + float(now - int(b[1])) * per_sec / 1000.0)
	_hellos[key] = [tokens, now]
	return tokens


## Abgelaufene Sperren und volle Marken-Eimer vergessen: Die Listen wachsen nicht mit jeder fremden Adresse.
func _sweep(now: int) -> void:
	_swept = now
	for key in _fails.keys():
		if now >= int(_fails[key][1]):
			_fails.erase(key)
	for key in _hellos.keys():
		var burst := HELLO_BURST_ALL if key == "*" else HELLO_BURST
		var per := HELLO_PER_SEC_ALL if key == "*" else HELLO_PER_SEC
		if float(_hellos[key][0]) + float(now - int(_hellos[key][1])) * per / 1000.0 >= burst:
			_hellos.erase(key)


func _note_fail(ip: String) -> void:
	for key in [ip, "*"]:
		var f: Array = _fails.get(key, [0, 0])
		_fails[key] = [int(f[0]) + 1, Time.get_ticks_msec() + FAIL_BLOCK_MS]


func _plain(code: int, extra := PackedByteArray()) -> PackedByteArray:
	var out := NetProto.MAGIC.to_ascii_buffer()
	out.append(code)
	out.append_array(extra)
	return out


func _host_event(ev: Array) -> void:
	var peer: ENetPacketPeer = ev[1]
	match ev[0]:
		ENetConnection.EVENT_CONNECT:
			var ip := peer.get_remote_address()
			var pending := 0
			for id in _peers:
				if _peers[id].state != "ready":
					pending += 1
			var rel := NetSicher.new(NetProto.MAX_CLIENT_BYTES + SEAL_OVERHEAD)
			if _blocked(ip) or pending >= MAX_PENDING:
				_out(peer, rel, _plain(Hello.BUSY))
				_leave({"peer": peer, "rel": rel})
				return
			peer.set_timeout(PEER_TIMEOUT_LIMIT, ENET_TIMEOUT_MAX_MS, ENET_TIMEOUT_MAX_MS)
			peer.throttle_configure(THROTTLE_INTERVAL_MS, THROTTLE_ACCEL, THROTTLE_DECEL)
			_peers[_next_id] = {"peer": peer, "state": "hello", "session": null, "since": Time.get_ticks_msec(),
				"tokens": rate_burst, "stamp": Time.get_ticks_msec(), "ip": ip,
				"rel": rel, "ftokens": FRAME_BURST, "fstamp": Time.get_ticks_msec()}
			_next_id += 1
		ENetConnection.EVENT_DISCONNECT:
			var id := _id_of(peer)
			if id >= 0:
				var announced := bool(_peers[id].get("announced", false))
				_peers.erase(id)
				if announced:
					peer_left.emit(id, WHY_CLOSED)
			for i in range(_leaving.size() - 1, -1, -1):
				if _leaving[i].peer == peer:
					_leaving.remove_at(i)
		ENetConnection.EVENT_RECEIVE:
			var data := peer.get_packet()
			var id := _id_of(peer)
			if id < 0:
				# Wer nur noch seine Absage bekommt: Quittungen annehmen, sonst nichts.
				for l in _leaving:
					if l.peer == peer:
						l.rel.empfange(data, Time.get_ticks_msec())
						return
				peer.peer_disconnect_now()
				return
			_host_frame(id, _peers[id], data)


## Paket von der Leitung: durch die Zustellsicherung, fertige Nachrichten weiter an _host_packet.
func _host_frame(id: int, rec: Dictionary, data: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	rec.ftokens = minf(FRAME_BURST, float(rec.ftokens) + float(now - int(rec.fstamp)) * FRAME_PER_SEC / 1000.0) - 1.0
	rec.fstamp = now
	if float(rec.ftokens) < 0.0:
		kick(id, "Zu viele Nachrichten.")
		return
	var magic := NetProto.MAGIC.to_ascii_buffer()
	if data.size() > magic.size() and data.slice(0, magic.size()) == magic:
		# Anmeldung im alten Format (ohne Zustellsicherung): Ein Gast mit anderer Version bekommt die Absage so, wie
		# er sie versteht. Dieselbe Version schickt sie nur zusätzlich (für alte Hosts) – übergehen.
		if rec.state != "hello" or data.size() != magic.size() + 1 + SID_BYTES + NetPake.POINT_BYTES:
			kick(id, "")
		elif int(data[magic.size()]) != NetProto.VERSION:
			rec.peer.send(0, _plain(Hello.VERSION), ENetPacketPeer.FLAG_RELIABLE)
			rec.peer.peer_disconnect_later()
			_peers.erase(id)
		return
	var msgs: Array = rec.rel.empfange(data, now)
	if rec.rel.fehler != "":
		kick(id, "Ungültige Nachricht.")
		return
	for m in msgs:
		if not _peers.has(id):
			return
		_host_packet(id, rec, m)


func _host_packet(id: int, rec: Dictionary, data: PackedByteArray) -> void:
	# Ratenlimit (Eimer mit Marken): wer dauerhaft zu viel schickt, fliegt raus.
	var now := Time.get_ticks_msec()
	rec.tokens = minf(rate_burst, float(rec.tokens) + float(now - int(rec.stamp)) * rate_per_sec / 1000.0) - 1.0
	rec.stamp = now
	if float(rec.tokens) < 0.0:
		kick(id, "Zu viele Nachrichten.")
		return
	if data.size() > NetProto.MAX_CLIENT_BYTES + SEAL_OVERHEAD:
		kick(id, "Nachricht zu groß.")
		return
	if rec.state == "hello":
		# Anmeldung: Kennung, Version, Sitzungskennung und Wert des Gastes für den Schlüsselaustausch.
		var magic := NetProto.MAGIC.to_ascii_buffer()
		if data.size() != magic.size() + 1 + SID_BYTES + NetPake.POINT_BYTES or data.slice(0, magic.size()) != magic:
			kick(id, "")
			return
		if int(data[magic.size()]) != NetProto.VERSION:
			_out(rec.peer, rec.rel, _plain(Hello.VERSION))
			_leave(rec)
			_peers.erase(id)
			return
		if not _hello_ok(str(rec.ip)):
			_out(rec.peer, rec.rel, _plain(Hello.BUSY))
			_leave(rec)
			_peers.erase(id)
			return
		var sid := data.slice(magic.size() + 1, magic.size() + 1 + SID_BYTES)
		var theirs := data.slice(magic.size() + 1 + SID_BYTES)
		var pake = NetPake.new(_code, sid)
		var isk: PackedByteArray = pake.shared(theirs, false)
		if isk.is_empty():
			kick(id, "")
			return
		var salt := sid.duplicate()
		salt.append_array(theirs)
		rec.session = NetCrypto.Session.new(isk, salt, pake.public, true)
		rec.state = "auth"
		_out(rec.peer, rec.rel, _plain(Hello.OK, pake.public))
		return
	var opened: Dictionary = rec.session.open(data)
	if not opened.ok:
		# Falscher Code oder veränderte Nachricht: sofort trennen, Adresse merken.
		if rec.state == "auth":
			_note_fail(str(rec.ip))
			_out(rec.peer, rec.rel, _plain(Hello.BAD_CODE))
			_leave(rec)
			_peers.erase(id)
		else:
			kick(id, "Ungültige Nachricht.")
		return
	var msg := NetProto.decode(_unpack(opened.data, NetProto.MAX_CLIENT_BYTES), NetProto.MAX_CLIENT_BYTES)
	var err := NetProto.check_client(msg) if not msg.is_empty() else "Unlesbare Nachricht"
	if err == "" and rec.state == "auth" and str(msg.t) != "join":
		err = "Anmeldung fehlt"
	if err != "":
		rec.state = "ready"  # der Code stimmte: die Begründung darf verschlüsselt zurück
		kick(id, "Ungültige Nachricht (%s)." % err)
		return
	if rec.state == "auth":
		rec.state = "ready"
		rec["announced"] = true
		peer_ready.emit(id)
	if _peers.has(id):
		received.emit(id, msg)


# --- Gast -------------------------------------------------------------------------

func _down(why: String) -> void:
	var first := not _down_sent
	_down_sent = true
	close()
	if first:
		link_down.emit(why)


func _client_event(ev: Array) -> void:
	match ev[0]:
		ENetConnection.EVENT_CONNECT:
			_server.set_timeout(PEER_TIMEOUT_LIMIT, ENET_TIMEOUT_MAX_MS, ENET_TIMEOUT_MAX_MS)
			_server.throttle_configure(THROTTLE_INTERVAL_MS, THROTTLE_ACCEL, THROTTLE_DECEL)
			var sid := Crypto.new().generate_random_bytes(SID_BYTES)
			_pake = NetPake.new(_code, sid)
			var hello := NetProto.MAGIC.to_ascii_buffer()
			hello.append(NetProto.VERSION)
			hello.append_array(sid)
			hello.append_array(_pake.public)
			# Einmal im alten Format (ein Host mit älterer Version antwortet darauf „verschiedene Versionen“), dann
			# über die Zustellsicherung.
			_server.send(0, hello, ENetPacketPeer.FLAG_RELIABLE)
			_rel = NetSicher.new(NetProto.MAX_HOST_BYTES + SEAL_OVERHEAD)
			_out(_server, _rel, hello)
			_state = "hello"
		ENetConnection.EVENT_DISCONNECT:
			if _state == "ready" and int(ev[2]) == BYE_HOST_GONE:
				_down(WHY_HOST_GONE)
				return
			_down(WHY_UNREACHABLE if _state == "connecting" else WHY_CLOSED)
		ENetConnection.EVENT_RECEIVE:
			var frame := _server.get_packet()
			var magic0 := NetProto.MAGIC.to_ascii_buffer()
			if frame.size() == magic0.size() + 1 and frame.slice(0, magic0.size()) == magic0:
				# Absage eines Hosts mit älterer Version (ohne Zustellsicherung).
				if _state == "hello":
					_client_hello(frame.slice(magic0.size()))
				return
			if _rel == null:
				return
			var msgs: Array = _rel.empfange(frame, Time.get_ticks_msec())
			if _rel.fehler != "":
				_down(WHY_CLOSED)
				return
			for m in msgs:
				if _conn == null:
					return
				_client_packet(m)


## Fertige Nachricht des Hosts (Antwort auf die Anmeldung oder verschlüsselte Nachricht).
func _client_packet(data: PackedByteArray) -> void:
	if data.size() > NetProto.MAX_HOST_BYTES + SEAL_OVERHEAD:
		_down(WHY_CLOSED)
		return
	var magic := NetProto.MAGIC.to_ascii_buffer()
	if data.size() > magic.size() and data.slice(0, magic.size()) == magic and (_state == "hello" or data.size() == magic.size() + 1):
		_client_hello(data.slice(magic.size()))
		return
	if _state != "ready":
		_down(WHY_CLOSED)
		return
	var opened: Dictionary = _session.open(data)
	var msg := NetProto.decode(_unpack(opened.data, NetProto.MAX_HOST_BYTES), NetProto.MAX_HOST_BYTES) if opened.ok else {}
	if msg.is_empty():
		_down("Ungültige Nachricht vom Host.")
		return
	if str(msg.t) == "kick":
		var why := str(msg.get("why", ""))
		_down(why if why != "" else WHY_CLOSED)
		return
	received.emit(0, msg)


func _client_hello(body: PackedByteArray) -> void:
	match int(body[0]):
		Hello.OK:
			var isk: PackedByteArray = _pake.shared(body.slice(1), true) if _state == "hello" and body.size() == 1 + NetPake.POINT_BYTES else PackedByteArray()
			if isk.is_empty():
				_down(WHY_CLOSED)
				return
			var salt: PackedByteArray = _pake.sid.duplicate()
			salt.append_array(_pake.public)
			_session = NetCrypto.Session.new(isk, salt, body.slice(1), false)
			_state = "ready"
			link_up.emit()
		Hello.VERSION:
			_down(WHY_VERSION)
		Hello.BAD_CODE:
			_down(WHY_BAD_CODE)
		_:
			_down(WHY_BUSY)
