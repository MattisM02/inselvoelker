extends RefCounted
## Leitung zwischen Host und Gast, so wie sie eine künftige Transport-Schnittstelle unter NetLink anbieten könnte:
## Kanal 0 zuverlässig + geordnet (trägt alles, was NetLink heute über ENet Kanal 0 FLAG_RELIABLE schickt),
## Kanal 1 unzuverlässig + ungeordnet (für Zeiger o. Ä.; heute ungenutzt).
## kind "rtc": WebRTC-Datenkanäle (Browser eingebaut, Desktop über webrtc-native), Signalisierung über das Relay-Skript.
## kind "relay": alles als Binärnachricht über die WebSocket-Verbindung zum Relay (ein Byte Kanal davor).

var kind := ""
var is_host := false
var _owner = null
var _pc: WebRTCPeerConnection = null
var _rel: WebRTCDataChannel = null
var _unrel: WebRTCDataChannel = null
var _open := false
var _was_open := false
var _in: Array = []
var _pending_ice: Array = []
var _have_remote := false
## Zerlegen auf dem zuverlässigen Datenkanal (gemessen ohne: > 64 KB je Bild beim Empfänger im Browser
## "Buffer full! Dropping data", > 256 KB wirft Chrome max-message-size). Ein Byte davor: 1 = es folgt mehr, 0 = Ende.
const CHUNK := 16000
## Höchstens so viele Stücke je Bild hinaus: Der Browser-Empfänger puffert nur ~64 KB zwischen zwei Bildern.
const CHUNKS_PER_FRAME := 3
var frag := true
var _outq: Array = []
var _acc := PackedByteArray()
var chunks_sent := 0
var _sent_this_frame := 0


func _init(p_kind: String, p_host: bool, owner, p_frag := true) -> void:
	kind = p_kind
	is_host = p_host
	_owner = owner
	frag = p_frag
	if kind == "relay":
		_open = true


func rtc_start(ice: Array) -> int:
	_pc = WebRTCPeerConnection.new()
	var err := _pc.initialize({"iceServers": ice})
	if err != OK:
		return err
	_pc.session_description_created.connect(_on_sdp)
	_pc.ice_candidate_created.connect(_on_ice)
	# Ausgehandelte Kanäle (gleiche id auf beiden Seiten): kein Warten auf "Kanal angekündigt".
	_rel = _pc.create_data_channel("rel", {"negotiated": true, "id": 1})
	_unrel = _pc.create_data_channel("unrel", {"negotiated": true, "id": 2, "ordered": false, "maxRetransmits": 0})
	if _rel == null or _unrel == null:
		return ERR_CANT_CREATE
	_rel.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY
	_unrel.write_mode = WebRTCDataChannel.WRITE_MODE_BINARY
	if is_host:
		return _pc.create_offer()
	return OK


func _on_sdp(type: String, sdp: String) -> void:
	_pc.set_local_description(type, sdp)
	_owner.sig_out({"k": "sdp", "type": type, "sdp": sdp})
	_owner.log_line("rtc local %s (%d Zeichen SDP)" % [type, sdp.length()])


func _on_ice(media: String, index: int, cand: String) -> void:
	_owner.sig_out({"k": "ice", "m": media, "i": index, "c": cand})
	_owner.log_line("rtc ice out: %s" % cand.left(90))


func on_signal(d: Dictionary) -> void:
	if _pc == null:
		return
	match str(d.get("k", "")):
		"sdp":
			_pc.set_remote_description(str(d.type), str(d.sdp))
			_have_remote = true
			for c in _pending_ice:
				_pc.add_ice_candidate(c[0], c[1], c[2])
			_pending_ice.clear()
		"ice":
			var c := [str(d.m), int(d.i), str(d.c)]
			if _have_remote:
				_pc.add_ice_candidate(c[0], c[1], c[2])
			else:
				_pending_ice.append(c)


func relay_in(pkt: PackedByteArray) -> void:
	if kind == "relay" and pkt.size() >= 1:
		_in.append([int(pkt[0]), pkt.slice(1)])


func poll() -> void:
	if _pc != null:
		_pc.poll()
		_open = _rel.get_ready_state() == WebRTCDataChannel.STATE_OPEN and _unrel.get_ready_state() == WebRTCDataChannel.STATE_OPEN
		_sent_this_frame = 0
		flush()
		for pair in [[0, _rel], [1, _unrel]]:
			var ch: WebRTCDataChannel = pair[1]
			while ch.get_available_packet_count() > 0:
				var p := ch.get_packet()
				if pair[0] == 0 and frag:
					if p.is_empty():
						continue
					_acc.append_array(p.slice(1))
					if p[0] == 0:
						_in.append([0, _acc])
						_acc = PackedByteArray()
				else:
					_in.append([pair[0], p])


## Wartende Stücke hinaus (je Bild höchstens CHUNKS_PER_FRAME).
func flush() -> void:
	while _open and _pc != null and not _outq.is_empty() and _sent_this_frame < CHUNKS_PER_FRAME:
		_rel.put_packet(_outq.pop_front())
		_sent_this_frame += 1


func just_opened() -> bool:
	if _open and not _was_open:
		_was_open = true
		return true
	return false


func take() -> Array:
	var out := _in
	_in = []
	return out


func send_rel(data: PackedByteArray) -> int:
	return _send(0, data)


func send_unrel(data: PackedByteArray) -> int:
	return _send(1, data)


func _send(ch: int, data: PackedByteArray) -> int:
	if kind == "relay":
		var b := PackedByteArray([ch])
		b.append_array(data)
		_owner.relay_out(b)
		return OK
	if ch == 0 and frag:
		var pos := 0
		while true:
			var part := data.slice(pos, pos + CHUNK)
			pos += CHUNK
			var more := pos < data.size()
			part.insert(0, 1 if more else 0)
			_outq.append(part)
			chunks_sent += 1
			if not more:
				break
		return OK
	return (_rel if ch == 0 else _unrel).put_packet(data)


func close() -> void:
	if _pc != null:
		_pc.close()
