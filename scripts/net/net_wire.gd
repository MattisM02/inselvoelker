extends RefCounted
## Ein UDP-Anschluss für das Lochstanzen (net_punch.gd): je ein Socket für IPv4 und IPv6, beide ohne festen
## Port. Die Sockets binden sich erst beim ersten Senden von selbst – das Spiel „lauscht“ damit nicht, und
## alles, was hereinkommt, ist Antwort auf etwas Gesendetes. Tests ersetzen diese Klasse durch ein
## nachgebautes Netz mit Routern (tests/sim_net.gd).

var _s4: PacketPeerUDP = null
var _s6: PacketPeerUDP = null


## IPv4-Socket binden (der Port steht danach fest), ohne dass etwas ins Netz geht.
func open() -> void:
	if local_port() == 0:
		send("127.0.0.1", 9, PackedByteArray([0]))


## Paket senden; false, wenn es nicht hinausging (z. B. kein IPv6 an diesem Rechner).
func send(ip: String, port: int, data: PackedByteArray) -> bool:
	var s := _sock(ip.contains(":"))
	if s.set_dest_address(ip, port) != OK:
		return false
	return s.put_packet(data) == OK


## Alles Angekommene: [[ip, port, daten], …].
func poll() -> Array:
	var out: Array = []
	for s in [_s4, _s6]:
		if s == null or not s.is_bound():
			continue
		while s.get_available_packet_count() > 0 and out.size() < 1024:
			var data: PackedByteArray = s.get_packet()
			if s.get_packet_error() == OK:
				out.append([s.get_packet_ip(), s.get_packet_port(), data])
	return out


## Eigener Port (0 = noch nichts gesendet).
func local_port(v6 := false) -> int:
	var s := _s6 if v6 else _s4
	return s.get_local_port() if s != null and s.is_bound() else 0


func close() -> void:
	for s in [_s4, _s6]:
		if s != null:
			s.close()
	_s4 = null
	_s6 = null


func _sock(v6: bool) -> PacketPeerUDP:
	if v6:
		if _s6 == null:
			_s6 = PacketPeerUDP.new()
		return _s6
	if _s4 == null:
		_s4 = PacketPeerUDP.new()
		# Für die Suche im eigenen Netz (Rundruf).
		_s4.set_broadcast_enabled(true)
	return _s4
