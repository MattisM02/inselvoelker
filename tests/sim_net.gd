extends RefCounted
## Nachgebautes Internet für die Tests des Lochstanzens (tests/punch_test.gd): Rechner, Router mit
## Adressumsetzung (NAT) in den üblichen Arten, auch hintereinander (Anschluss hinter dem Netz des Anbieters),
## und STUN-Server. Nichts davon berührt das echte Netz.
## Router-Arten: "full" (lässt nach dem ersten eigenen Paket jeden herein), "addr" (nur Adressen, an die
## schon gesendet wurde), "port" (nur genau Adresse und Port, an die gesendet wurde; die meisten Heimrouter),
## "sym" (wie "port", und für jedes Ziel ein anderer Port nach außen: Mobilfunk, manche Firmen- und Anbieternetze).

const STUN_A := "198.51.100.1"
const STUN_B := "198.51.100.2"
const STUN6 := "2001:db8:ffff::1"
const STUN_PORT := 3478


class Nat:
	var kind := "port"
	var wan_ip := ""
	## Netz, in dem die Außenseite hängt (null = Internet).
	var parent: Nat = null
	## Leitet ein Router Pakete an seine eigene Außenadresse zurück ins eigene Netz?
	var hairpin := false
	var _maps := {}
	var _by_port := {}
	var _next_port := 40000

	func out(sip: String, sport: int, dip: String, dport: int) -> int:
		var key := "%s:%d" % [sip, sport] if kind != "sym" else "%s:%d>%s:%d" % [sip, sport, dip, dport]
		if not _maps.has(key):
			_next_port += 7
			_maps[key] = _next_port
			_by_port[_next_port] = {"ip": sip, "port": sport, "sent": {}}
		var m: Dictionary = _by_port[_maps[key]]
		m.sent[dip] = true
		m.sent["%s:%d" % [dip, dport]] = true
		return _maps[key]

	## Wohin geht ein Paket von außen an Port wport? [] = verworfen.
	func inn(wport: int, sip: String, sport: int) -> Array:
		if not _by_port.has(wport):
			return []
		var m: Dictionary = _by_port[wport]
		var ok: bool = kind == "full" or (kind == "addr" and m.sent.has(sip)) or m.sent.has("%s:%d" % [sip, sport])
		return [m.ip, m.port] if ok else []


class Wire:
	var net
	var realm: Nat = null
	var ip := ""
	var ip6 := ""
	var port := 0
	## Firewall ohne Adressumsetzung (IPv6 am Heimrouter): herein kommt nur, wohin schon gesendet wurde.
	var _sent := {}
	var inbox: Array = []
	var closed := false

	func open() -> void:
		pass

	func send(dip: String, dport: int, data: PackedByteArray) -> bool:
		if closed:
			return false
		if dip.contains(":"):
			if ip6 == "":
				return false
			var d6: String = net.n6(dip)
			_sent["%s:%d" % [d6, dport]] = true
			net.route6(ip6, port, d6, dport, data)
			return true
		net.route(realm, ip, port, dip, dport, data)
		return true

	func poll() -> Array:
		var out := inbox
		inbox = []
		return out

	func local_port(_v6 := false) -> int:
		return port

	func close() -> void:
		closed = true


var _wires: Array = []
var _nats: Array = []
var _next_port := 50000
## Pakete unterwegs: Sie kommen erst beim nächsten step() an (wie im echten Netz nie sofort).
var _flying: Array = []
var sent := 0


func nat(kind: String, wan_ip: String, parent: Nat = null) -> Nat:
	var n := Nat.new()
	n.kind = kind
	n.wan_ip = wan_ip
	n.parent = parent
	_nats.append(n)
	return n


## Rechner im Netz hinter realm (null = direkt im Internet), wahlweise mit IPv6-Adresse.
func wire(realm: Nat, ip: String, ip6 := "") -> Wire:
	var w := Wire.new()
	w.net = self
	w.realm = realm
	w.ip = ip
	w.ip6 = n6(ip6) if ip6 != "" else ""
	_next_port += 3
	w.port = _next_port
	_wires.append(w)
	return w


func step() -> void:
	var now := _flying
	_flying = []
	for f in now:
		f.call()


func route(realm: Nat, sip: String, sport: int, dip: String, dport: int, data: PackedByteArray) -> void:
	sent += 1
	_flying.append(func(): _route(realm, sip, sport, dip, dport, data))


func route6(sip: String, sport: int, dip: String, dport: int, data: PackedByteArray) -> void:
	sent += 1
	_flying.append(func():
		if dip == n6(STUN6) and dport == STUN_PORT:
			_stun_reply(null, dip, sip, sport, data)
			return
		for w in _wires:
			if w.ip6 == dip and w.port == dport and not w.closed and w._sent.has("%s:%d" % [sip, sport]):
				w.inbox.append([sip, sport, data]))


func _route(realm: Nat, sip: String, sport: int, dip: String, dport: int, data: PackedByteArray) -> void:
	# Ziel im selben Netz?
	for w in _wires:
		if w.realm == realm and w.ip == dip:
			if w.port == dport and not w.closed:
				w.inbox.append([sip, sport, data])
			return
	for n in _nats:
		if n.parent == realm and n.wan_ip == dip:
			var to: Array = n.inn(dport, sip, sport)
			if not to.is_empty():
				_route_in(n, sip, sport, str(to[0]), int(to[1]), data)
			return
	if realm == null:
		if (dip == STUN_A or dip == STUN_B) and dport == STUN_PORT:
			_stun_reply(null, dip, sip, sport, data)
		return
	if dip == realm.wan_ip and not realm.hairpin:
		return
	var wport := realm.out(sip, sport, dip, dport)
	_route(realm.parent, realm.wan_ip, wport, dip, dport, data)


## Paket von außen im Netz hinter n zustellen (an einen Rechner oder den nächsten Router).
func _route_in(n: Nat, sip: String, sport: int, dip: String, dport: int, data: PackedByteArray) -> void:
	for w in _wires:
		if w.realm == n and w.ip == dip and w.port == dport and not w.closed:
			w.inbox.append([sip, sport, data])
			return
	for inner in _nats:
		if inner.parent == n and inner.wan_ip == dip:
			var to: Array = inner.inn(dport, sip, sport)
			if not to.is_empty():
				_route_in(inner, sip, sport, str(to[0]), int(to[1]), data)
			return


## STUN-Server: antwortet mit der Adresse, von der die Anfrage kam (XOR-MAPPED-ADDRESS).
func _stun_reply(_realm, server_ip: String, sip: String, sport: int, req: PackedByteArray) -> void:
	if req.size() != 20 or req[0] != 0 or req[1] != 1:
		return
	var v6 := sip.contains(":")
	var out := PackedByteArray([1, 1, 0, 20 if v6 else 12])
	out.append_array(req.slice(4, 20))
	out.append_array(PackedByteArray([0, 0x20, 0, 20 if v6 else 8, 0, 2 if v6 else 1, (sport >> 8) ^ 0x21, (sport & 0xff) ^ 0x12]))
	if v6:
		var bytes := _ip6_bytes(sip)
		for i in 16:
			out.append(bytes[i] ^ req[4 + i])
	else:
		var parts := sip.split(".")
		for i in 4:
			out.append(int(parts[i]) ^ req[4 + i])
	if v6:
		route6(server_ip, STUN_PORT, sip, sport, out)
		# Die Antwort eines Servers darf immer herein (der Rechner hat ihn gefragt): schon in route6 geprüft.
	else:
		_flying.append(func(): _route(null, server_ip, STUN_PORT, sip, sport, out))


## Einheitliche Schreibweise (alle acht Gruppen), wie sie auch das Spiel aus einer STUN-Antwort liest.
static func n6(ip: String) -> String:
	var b := _ip6_bytes(ip)
	var groups: PackedStringArray = []
	for i in 8:
		groups.append("%x" % ((b[i * 2] << 8) | b[i * 2 + 1]))
	return ":".join(groups)


## "2001:db8::5" -> 16 Bytes (nur für die Testadressen: ausgeschrieben oder mit einem "::").
static func _ip6_bytes(ip: String) -> PackedByteArray:
	var halves := ip.split("::")
	var head: Array = Array(halves[0].split(":", false))
	var tail: Array = Array(halves[1].split(":", false)) if halves.size() > 1 else []
	var groups: Array = head.duplicate()
	for i in 8 - head.size() - tail.size():
		groups.append("0")
	groups.append_array(tail)
	var out := PackedByteArray()
	for g in groups:
		var v := str(g).hex_to_int()
		out.append(v >> 8)
		out.append(v & 0xff)
	return out
