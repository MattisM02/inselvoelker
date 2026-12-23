extends RefCounted
## Ein Verbindungsversuch zwischen Host und einem Gast durch beide Router hindurch („Lochstanzen“).
## Ablauf: 1. eigene Adressen sammeln (so, wie das Internet diesen Anschluss sieht: Anfrage an öffentliche
## STUN-Server; dazu die Adressen im eigenen Netz). 2. Die andere Seite bekommt sie über den Treffpunkt
## (online_session.gd). 3. Beide schicken sich gleichzeitig kleine, signierte Pakete an alle Adressen; die
## Router lassen danach die Antworten durch. Der erste Weg, der in beide Richtungen steht, gewinnt.
## 4. Über diesen Weg läuft die gewohnte Verbindung (ENet mit DTLS): Dieses Objekt reicht ihre Pakete
## unverändert zwischen dem Internet und einem Anschluss am eigenen Rechner (127.0.0.1) durch.
## Kein Paket ohne den Schlüssel aus dem Schlüsselaustausch (Einladungscode) wird beantwortet oder weitergereicht.
## poll(jetzt) muss regelmäßig laufen. Zeit kommt von außen (Tests mit nachgebautem Netz).

const NetMeet = preload("res://scripts/net/net_meet.gd")

const MAGIC := "IVP1"
const CTRL_BYTES := 30
enum { PROBE = 1, ACK = 2, GO = 3, GO_ACK = 4 }
const GATHER_MS := 1500
const STUN_RESEND_MS := 400
const PROBE_EVERY_MS := 150
const PROBE_MS := 10000
const GO_EVERY_MS := 100
const GO_MS := 3000
## Ohne Pakete der anderen Seite gilt der Weg als tot (ENet schickt von sich aus zweimal je Sekunde).
const IDLE_MS := 20000
const MAX_REMOTE := 16
const STUN_COOKIE: Array = [0x21, 0x12, 0xA4, 0x42]

var wire
var is_host := false
## "gather", "wait", "probe", "go", "up", "failed", "closed"
var state := ""
## Eigene Adressen ("ip:port"), fertig nach dem Sammeln.
var local: Array = []
## Der Router vergibt je Ziel einen anderen Port (dann klappt es nur, wenn die andere Seite offen genug ist).
var symmetric := false
var peer_ip := ""
var peer_port := 0
## Fremde Pakete vor dem Aufbau (Antwort des Hosts bei der Suche im eigenen Netz): [[ip, port, daten], …].
var misc: Array = []
var _key := PackedByteArray()
var _nonce := ""
var _crypto := Crypto.new()
var _stun: Array = []
var _local_ips: Array = []
var _remote: Array = []
var _t0 := 0
var _next := 0
var _last_rx := 0
var _inner: PacketPeerUDP = null
var _inner_known := false


## wire: Anschluss (net_wire.gd), probe_key: aus dem Schlüsselaustausch am Treffpunkt (NetMeet.keys), nonce:
## Kennung des Versuchs. Der Gast sammelt seine Adressen schon vorher; er setzt den Schlüssel mit set_key nach.
func setup(p_wire, probe_key: PackedByteArray, nonce: String, host: bool) -> void:
	wire = p_wire
	is_host = host
	_nonce = nonce
	set_key(probe_key)


func set_key(probe_key: PackedByteArray) -> void:
	# Noch kein Schlüssel (Gast vor dem Austausch): leer lassen, statt HMAC mit leerem Schlüssel (Engine-Fehler).
	_key = PackedByteArray() if probe_key.is_empty() else _crypto.hmac_digest(HashingContext.HASH_SHA256, probe_key, _nonce.to_utf8_buffer())


## Eigene Adressen sammeln. stun: [[ip, port], …] (schon aufgelöst), local_ips: Adressen im eigenen Netz.
func gather(stun: Array, local_ips: Array, now: int) -> void:
	_local_ips = local_ips
	wire.open()
	for s in stun:
		var txid := _crypto.generate_random_bytes(12)
		_stun.append({"ip": str(s[0]), "port": int(s[1]), "txid": txid, "got": ""})
	state = "gather"
	_t0 = now
	_next = now
	if _stun.is_empty():
		_gathered()


func set_remote(candidates: Array, now: int) -> void:
	for a in candidates:
		var p := NetMeet.parse_addr(str(a))
		if not p.is_empty() and _remote.size() < MAX_REMOTE and not _remote.has(p):
			_remote.append(p)
	if state == "wait" or state == "gather":
		if state == "gather":
			_gathered()
		state = "probe"
		_t0 = now
		_next = now


func is_up() -> bool:
	return state == "up"


func is_over() -> bool:
	return state == "failed" or state == "closed"


## Host: Pakete des Gastes an die eigene Lobby (ENet am eigenen Rechner) weiterreichen.
func relay_to(port: int) -> void:
	_inner = PacketPeerUDP.new()
	_inner.connect_to_host("127.0.0.1", port)
	_inner_known = true


## Gast: Anschluss am eigenen Rechner öffnen, mit dem sich das Spiel verbindet. Liefert den Port (0 = Fehler).
func relay_listen() -> int:
	_inner = PacketPeerUDP.new()
	if _inner.bind(0, "127.0.0.1") != OK:
		_inner = null
		return 0
	return _inner.get_local_port()


func close() -> void:
	if wire != null:
		wire.close()
	if _inner != null:
		_inner.close()
		_inner = null
	if not is_over():
		state = "closed"


func poll(now: int) -> void:
	if wire == null or is_over() or state == "":
		return
	for p in wire.poll():
		_on_packet(str(p[0]), int(p[1]), p[2], now)
	match state:
		"gather":
			if now >= _next:
				_next = now + STUN_RESEND_MS
				for s in _stun:
					if s.got == "":
						var req := PackedByteArray([0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xA4, 0x42])
						req.append_array(s.txid)
						wire.send(s.ip, s.port, req)
			if now - _t0 > GATHER_MS or _stun.all(func(s): return s.got != ""):
				_gathered()
		"probe":
			if now - _t0 > PROBE_MS:
				state = "failed"
			elif now >= _next:
				_next = now + PROBE_EVERY_MS
				for r in _remote:
					wire.send(r[0], r[1], _ctrl(PROBE))
		"go":
			if now - _t0 > GO_MS:
				state = "failed"
			elif now >= _next:
				_next = now + GO_EVERY_MS
				wire.send(peer_ip, peer_port, _ctrl(GO))
		"up":
			_pump()
			if now - _last_rx > IDLE_MS:
				close()


func _gathered() -> void:
	local = []
	var ports := {}
	for s in _stun:
		if s.got != "":
			var a: Array = NetMeet.parse_addr(s.got)
			if not a[0].contains(":"):
				ports[a[1]] = true
			if not local.has(s.got):
				local.append(s.got)
	symmetric = ports.size() > 1
	var port: int = wire.local_port()
	for ip in _local_ips:
		var a := NetMeet.addr(str(ip), port)
		if port > 0 and not local.has(a) and local.size() < NetMeet.MAX_CANDIDATES:
			local.append(a)
	if state == "gather":
		state = "wait"


func _ctrl(type: int) -> PackedByteArray:
	var p := MAGIC.to_ascii_buffer()
	p.append(type)
	p.append(1 if is_host else 0)
	p.append_array(_crypto.generate_random_bytes(8))
	p.append_array(_crypto.hmac_digest(HashingContext.HASH_SHA256, _key, p).slice(0, 16))
	return p


## Art eines Steuerpakets der anderen Seite; 0 = keines oder nicht echt.
func _ctrl_type(data: PackedByteArray) -> int:
	if data.size() != CTRL_BYTES or data.slice(0, 4) != MAGIC.to_ascii_buffer():
		return 0
	# Nur Pakete der anderen Rolle: Ein eigenes, zurückgespieltes Paket zählt nicht.
	if data[5] != (0 if is_host else 1):
		return 0
	var want := _crypto.hmac_digest(HashingContext.HASH_SHA256, _key, data.slice(0, 14)).slice(0, 16)
	return int(data[4]) if _crypto.constant_time_compare(want, data.slice(14)) else 0


func _on_packet(ip: String, port: int, data: PackedByteArray, now: int) -> void:
	if state == "gather" and data.size() >= 20 and data[0] == 0x01 and data[1] == 0x01:
		for s in _stun:
			if s.ip == ip and s.port == port and data.slice(8, 20) == s.txid:
				s.got = stun_mapped(data)
		return
	if data.size() == CTRL_BYTES and data[0] == 0x49:
		var type := _ctrl_type(data)
		var from_peer := ip == peer_ip and port == peer_port
		match type:
			PROBE:
				if state in ["wait", "probe", "go"] or (state == "up" and from_peer):
					wire.send(ip, port, _ctrl(ACK))
					# Die andere Seite kommt von einer Adresse, die sie selbst nicht kannte: auch dorthin senden.
					if state == "probe" and not _remote.has([ip, port]) and _remote.size() < MAX_REMOTE:
						_remote.append([ip, port])
			ACK:
				if not is_host and state == "probe":
					peer_ip = ip
					peer_port = port
					state = "go"
					_t0 = now
					_next = now
			GO:
				if is_host and state == "probe":
					peer_ip = ip
					peer_port = port
					state = "up"
					_last_rx = now
					from_peer = true
				if is_host and state == "up" and from_peer:
					wire.send(ip, port, _ctrl(GO_ACK))
			GO_ACK:
				if not is_host and state == "go" and from_peer:
					state = "up"
					_last_rx = now
		return
	if state == "up":
		if ip == peer_ip and port == peer_port:
			_last_rx = now
			if _inner != null and _inner_known:
				_inner.put_packet(data)
	elif misc.size() < 16:
		misc.append([ip, port, data])


## Pakete des Spiels (ENet am eigenen Rechner) hinaus zur anderen Seite.
func _pump() -> void:
	if _inner == null:
		return
	var n := 0
	while _inner.get_available_packet_count() > 0 and n < 1024:
		n += 1
		var data := _inner.get_packet()
		if _inner.get_packet_error() != OK:
			continue
		if not is_host:
			# Das Spiel am eigenen Rechner meldet sich zuerst; dorthin gehen die Antworten.
			_inner.set_dest_address(_inner.get_packet_ip(), _inner.get_packet_port())
			_inner_known = true
		wire.send(peer_ip, peer_port, data)


## Adresse aus einer STUN-Antwort ("ip:port", "" = keine): XOR-MAPPED-ADDRESS oder MAPPED-ADDRESS, IPv4 und IPv6.
static func stun_mapped(data: PackedByteArray) -> String:
	var i := 20
	while i + 4 <= data.size():
		var type := (data[i] << 8) | data[i + 1]
		var length := (data[i + 2] << 8) | data[i + 3]
		var v := i + 4
		if v + length > data.size():
			break
		if (type == 0x0020 or type == 0x0001) and length >= 8:
			var x := type == 0x0020
			var port := (data[v + 2] << 8) | data[v + 3]
			if x:
				port ^= 0x2112
			if data[v + 1] == 0x01:
				var o: Array = []
				for k in 4:
					o.append(data[v + 4 + k] ^ (data[4 + k] if x else 0))
				return NetMeet.addr("%d.%d.%d.%d" % o, port)
			if data[v + 1] == 0x02 and length >= 20:
				var groups: PackedStringArray = []
				for g in 8:
					var hi := data[v + 4 + g * 2] ^ (data[4 + g * 2] if x else 0)
					var lo := data[v + 5 + g * 2] ^ (data[5 + g * 2] if x else 0)
					groups.append("%x" % ((hi << 8) | lo))
				return NetMeet.addr(":".join(groups), port)
		i = v + length + ((4 - length % 4) % 4)
	return ""
