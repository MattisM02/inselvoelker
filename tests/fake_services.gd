extends RefCounted
## Nachgebaute Dienste für die Tests des Online-Spiels, nur auf 127.0.0.1: ein Vermittlungsdienst, der wie ein
## ntfy-Server spricht (Zuhören mit GET /name/json, Ablegen mit POST /name), und ein STUN-Server.
## poll() muss regelmäßig laufen.

class Board:
	var port := 0
	## Alles, was der Dienst je zu sehen bekam: Namen der Treffpunkte und abgelegte Texte.
	var topics: Array = []
	var bodies: Array = []
	var headers: Array = []
	var _server := TCPServer.new()
	var _conns: Array = []

	func start(p: int) -> bool:
		port = p
		return _server.listen(p, "127.0.0.1") == OK

	func stop() -> void:
		for c in _conns:
			c.peer.disconnect_from_host()
		_conns.clear()
		_server.stop()

	func poll() -> void:
		while _server.is_connection_available():
			_conns.append({"peer": _server.take_connection(), "buf": PackedByteArray(), "topic": ""})
		for c in _conns.duplicate():
			var peer: StreamPeerTCP = c.peer
			peer.poll()
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_conns.erase(c)
				continue
			var n := peer.get_available_bytes()
			if n > 0:
				c.buf.append_array(peer.get_data(n)[1])
				_parse(c)

	func _parse(c: Dictionary) -> void:
		while true:
			var text: String = c.buf.get_string_from_utf8()
			var cut := text.find("\r\n\r\n")
			if cut < 0:
				return
			var head := text.left(cut).split("\r\n")
			var length := 0
			for h in head:
				if h.to_lower().begins_with("content-length:"):
					length = int(h.get_slice(":", 1).strip_edges())
			var head_bytes := text.left(cut + 4).to_utf8_buffer().size()
			if c.buf.size() < head_bytes + length:
				return
			var body: String = c.buf.slice(head_bytes, head_bytes + length).get_string_from_utf8()
			c.buf = c.buf.slice(head_bytes + length)
			var req := head[0].split(" ")
			var path := req[1].trim_prefix("/")
			if req[0] == "GET" and path.ends_with("/json"):
				c.topic = path.trim_suffix("/json")
				topics.append(c.topic)
				_send(c.peer, "HTTP/1.1 200 OK\r\nContent-Type: application/x-ndjson; charset=utf-8\r\nTransfer-Encoding: chunked\r\n\r\n")
				_chunk(c.peer, JSON.stringify({"id": "a", "event": "open", "topic": c.topic}) + "\n")
			elif req[0] == "POST":
				topics.append(path)
				bodies.append(body)
				headers.append(head)
				var answer := JSON.stringify({"id": "m", "event": "message", "topic": path, "message": body})
				for other in _conns:
					if other.topic == path:
						_chunk(other.peer, answer + "\n")
				_send(c.peer, "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n%s" % [answer.to_utf8_buffer().size(), answer])
			else:
				_send(c.peer, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n")

	func _send(peer: StreamPeerTCP, text: String) -> void:
		peer.put_data(text.to_utf8_buffer())

	func _chunk(peer: StreamPeerTCP, text: String) -> void:
		var data := text.to_utf8_buffer()
		_send(peer, "%x\r\n" % data.size())
		peer.put_data(data)
		_send(peer, "\r\n")


class Stun:
	var port := 0
	var asked := 0
	var _udp := PacketPeerUDP.new()

	func start(p: int) -> bool:
		port = p
		return _udp.bind(p, "127.0.0.1") == OK

	func stop() -> void:
		_udp.close()

	func poll() -> void:
		while _udp.get_available_packet_count() > 0:
			var req := _udp.get_packet()
			var ip := _udp.get_packet_ip()
			var sport := _udp.get_packet_port()
			if req.size() != 20 or req[0] != 0 or req[1] != 1:
				continue
			asked += 1
			var out := PackedByteArray([1, 1, 0, 12])
			out.append_array(req.slice(4, 20))
			out.append_array(PackedByteArray([0, 0x20, 0, 8, 0, 1, (sport >> 8) ^ 0x21, (sport & 0xff) ^ 0x12]))
			var parts := ip.split(".")
			for i in 4:
				out.append(int(parts[i]) ^ req[4 + i])
			_udp.set_dest_address(ip, sport)
			_udp.put_packet(out)
