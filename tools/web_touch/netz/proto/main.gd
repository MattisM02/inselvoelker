extends Node
## Netz-Prototyp: prüft im Web-Export (und am Desktop), welche Netzklassen es gibt, und baut eine Verbindung
## Host <-> Gast über einen WebRTC-Datenkanal oder ein WebSocket-Relay. Darüber läuft dieselbe Anmeldung wie im
## Spiel (NetLink: Kennung + Version + Sitzungskennung + CPace-Wert, dann Sitzung aus net_crypto.gd) mit den
## unveränderten Spiel-Skripten. Ausgabe: Zeilen "PROTO ..." (Browser: Konsole, Desktop: stdout).
## Aufruf Web: index.html?role=host&tr=rtc&room=r1   Desktop: godot --headless --path . -- role=guest tr=relay room=r1

const NetCrypto = preload("res://scripts/net/net_crypto.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const Pipe = preload("res://pipe.gd")

var args := {}
var role := ""
var code := "K7P2QX"
var pipe = null
var ws_sig: WebSocketPeer = null
var _sig_open := false
var _t0 := 0
var _done := false
# Anmeldung wie NetLink
var _pake = null
var _session = null
var _state := ""
# Messungen
var _ping_i := 0
var _ping_sent := 0
var _rtts: Array = []
var _urtts: Array = []
var _u_sent := {}
var _u_i := 0
var _u_next := 0
var _sizes_got: Array = []
var _phase := ""
var _phase_since := 0


func log_line(s: String) -> void:
	var line := "PROTO %6d %s %s" % [Time.get_ticks_msec() - _t0, role if role != "" else "-", s]
	print(line)


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_parse_args()
	role = str(args.get("role", ""))
	code = str(args.get("code", code))
	var plat := "web" if OS.has_feature("web") else OS.get_name()
	log_line("start %s godot=%s nothreads=%s threads=%s args=%s" % [plat, Engine.get_version_info().string,
		OS.has_feature("nothreads"), OS.has_feature("threads"), JSON.stringify(args)])
	if args.has("probe"):
		await _probe()
	if args.has("ntfy"):
		await _ntfy_check()
	if args.has("stun"):
		await _stun_check()
	if role == "":
		log_line("DONE")
		_finish()
		return
	_start_sig()


func _parse_args() -> void:
	var raw: Array = []
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("location.search", true)).trim_prefix("?")
		for part in q.split("&", false):
			raw.append(part.uri_decode())
	else:
		raw = Array(OS.get_cmdline_user_args())
	for a in raw:
		var kv := str(a).split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _finish() -> void:
	_done = true
	if not OS.has_feature("web"):
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()


# --- 1) Was gibt es im Export? --------------------------------------------------------

func _probe() -> void:
	var classes := ["ENetConnection", "ENetPacketPeer", "ENetMultiplayerPeer", "PacketPeerUDP", "PacketPeerDTLS",
		"DTLSServer", "UDPServer", "TCPServer", "StreamPeerTCP", "StreamPeerTLS", "HTTPClient", "HTTPRequest",
		"WebSocketPeer", "WebSocketMultiplayerPeer", "WebRTCPeerConnection", "WebRTCDataChannel",
		"WebRTCMultiplayerPeer", "Crypto", "CryptoKey", "X509Certificate", "TLSOptions", "AESContext",
		"HashingContext", "HMACContext", "StreamPeerGZIP", "Thread", "Mutex", "Semaphore", "WorkerThreadPool",
		"UPNP", "IP", "JavaScriptBridge"]
	var have: Array = []
	var miss: Array = []
	for c in classes:
		if ClassDB.class_exists(c) or Engine.has_singleton(c):
			have.append(c)
		else:
			miss.append(c)
	log_line("probe classes have=%s" % ",".join(have))
	log_line("probe classes MISSING=%s" % ",".join(miss))
	# Skripte des Spiels, die diese Klassen nennen: laden sie?
	for f in ["net_link", "net_wire", "net_punch", "net_board", "net_meet", "net_code", "net_proto", "net_crypto", "net_pake", "net_transport"]:
		var s = load("res://scripts/net/%s.gd" % f)
		var ok: bool = s != null and s.can_instantiate()
		log_line("probe script %s load=%s" % [f, "ok" if ok else "FAIL"])
	# Instanzen der kritischen Klassen: lassen sie sich anlegen und benutzen?
	var e = ClassDB.instantiate("ENetConnection") if ClassDB.class_exists("ENetConnection") else null
	if e != null:
		log_line("probe ENetConnection.create_host -> %s" % error_string(e.create_host(1, 1)))
	var u = ClassDB.instantiate("PacketPeerUDP") if ClassDB.class_exists("PacketPeerUDP") else null
	if u != null:
		log_line("probe PacketPeerUDP.bind(0) -> %s" % error_string(u.bind(0, "*")))
	var tcp = ClassDB.instantiate("TCPServer") if ClassDB.class_exists("TCPServer") else null
	if tcp != null:
		log_line("probe TCPServer.listen(24999,127.0.0.1) -> %s" % error_string(tcp.listen(24999, "127.0.0.1")))
		tcp.stop()
	var hc = HTTPClient.new()
	log_line("probe HTTPClient.connect_to_host(127.0.0.1:8378) -> %s" % error_string(hc.connect_to_host("127.0.0.1", 8378)))
	hc.close()
	var rtc := WebRTCPeerConnection.new()
	log_line("probe WebRTCPeerConnection.initialize -> %s" % error_string(rtc.initialize({"iceServers": []})))
	rtc.close()
	var up = ClassDB.instantiate("UPNP") if ClassDB.class_exists("UPNP") else null
	log_line("probe UPNP instance=%s" % (up != null))
	log_line("probe IP.get_local_addresses=%s" % str(IP.get_local_addresses()).left(120))
	# Krypto-Bausteine von net_pake / net_crypto
	var cr := Crypto.new()
	var rnd := cr.generate_random_bytes(32)
	var hm := cr.hmac_digest(HashingContext.HASH_SHA256, rnd, "x".to_utf8_buffer())
	var aes := AESContext.new()
	var iv := cr.generate_random_bytes(16)
	aes.start(AESContext.MODE_CBC_ENCRYPT, rnd, iv)
	var ct := aes.update("0123456789abcdef".to_utf8_buffer())
	aes.finish()
	aes.start(AESContext.MODE_CBC_DECRYPT, rnd, iv)
	var pt := aes.update(ct)
	aes.finish()
	log_line("probe crypto random=%d hmac=%d aes_roundtrip=%s ct_compare=%s" % [rnd.size(), hm.size(),
		pt.get_string_from_utf8() == "0123456789abcdef", cr.constant_time_compare(hm, hm)])
	var z := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa".to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	log_line("probe deflate=%d bytes" % z.size())
	# RFC 7748 Testvektor für die X25519-Rechnung in GDScript (wie tests/net_test.gd)
	var k := "a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4".hex_decode()
	var uu := "e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c".hex_decode()
	var t := Time.get_ticks_usec()
	var out: PackedByteArray = NetPake.scalarmult(k, uu)
	var dt := (Time.get_ticks_usec() - t) / 1000.0
	log_line("probe x25519 rfc7748=%s %.1f ms" % [out.hex_encode() == "c3da55379de9c6908e94ea4df28d084f32eccf03491c71f754b4075577a28552", dt])
	t = Time.get_ticks_usec()
	var a = NetPake.new(code, PackedByteArray([1, 2, 3]))
	var b = NetPake.new(code, PackedByteArray([1, 2, 3]))
	var ka: PackedByteArray = a.shared(b.public, true)
	var kb: PackedByteArray = b.shared(a.public, false)
	log_line("probe cpace same_code_same_key=%s full_exchange_both_sides=%.0f ms" % [ka == kb and not ka.is_empty(), (Time.get_ticks_usec() - t) / 1000.0])
	# Fäden: Thread und WorkerThreadPool
	var box := {"thread": false, "pool": false}
	var th := Thread.new()
	var err := th.start(func(): box.thread = true)
	var task := WorkerThreadPool.add_task(func(): box.pool = true)
	await get_tree().create_timer(0.5).timeout
	log_line("probe Thread.start -> %s ran_after_500ms=%s is_started=%s" % [error_string(err), box.thread, th.is_started()])
	log_line("probe WorkerThreadPool task ran_after_500ms=%s completed=%s" % [box.pool, WorkerThreadPool.is_task_completed(task)])
	if not OS.has_feature("web"):
		if th.is_started():
			th.wait_to_finish()
	WorkerThreadPool.wait_for_task_completion(task)
	log_line("probe WorkerThreadPool after wait ran=%s" % box.pool)


# --- Treffpunkt des Spiels (ntfy.sh) aus dem Browser: ein Abo, eine Nachricht ---------

func _ntfy_check() -> void:
	var Board = load("res://scripts/net/net_board.gd")
	var b = Board.new()
	var topic := "ivproto" + Crypto.new().generate_random_bytes(10).hex_encode()
	b.start(str(args.get("ntfy_url", "https://ntfy.sh")), topic)
	var t := Time.get_ticks_msec()
	var sent := false
	var got := false
	while Time.get_ticks_msec() - t < 15000:
		var msgs: Array = b.poll(Time.get_ticks_msec())
		if b.online and not sent:
			log_line("ntfy subscribe online after %d ms" % (Time.get_ticks_msec() - t))
			b.publish("proto-hallo")
			sent = true
		for m in msgs:
			if str(m) == "proto-hallo":
				got = true
		if got:
			break
		await get_tree().process_frame
	log_line("ntfy online=%s published=%s echo_received=%s fails=%d after %d ms" % [b.online, sent, got, b.fails, Time.get_ticks_msec() - t])
	b.close()


# --- STUN über WebRTC (Browser macht STUN selbst) --------------------------------------

func _stun_check() -> void:
	var pc := WebRTCPeerConnection.new()
	var err := pc.initialize({"iceServers": [{"urls": ["stun:stun.cloudflare.com:3478"]}]})
	var kinds := {}
	pc.ice_candidate_created.connect(func(_m, _i, name: String):
		var parts := name.split(" ")
		var typ := "?"
		for i in parts.size() - 1:
			if parts[i] == "typ":
				typ = parts[i + 1]
		kinds[typ] = int(kinds.get(typ, 0)) + 1
		log_line("stun cand %s" % name.left(70)))
	pc.session_description_created.connect(func(type, sdp):
		log_line("stun local %s -> %s" % [type, error_string(pc.set_local_description(type, sdp))]))
	# Kanal festhalten: Ein verworfener WebRTCDataChannel wird sofort freigegeben (im Browser fehlt dann der Datenteil im Angebot).
	var _keep := pc.create_data_channel("x", {"negotiated": true, "id": 1})
	log_line("stun create_offer -> %s" % error_string(pc.create_offer()))
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 8000 and not kinds.has("srflx"):
		pc.poll()
		await get_tree().process_frame
	log_line("stun init=%s candidates=%s (srflx = öffentliche Adresse über STUN) after %d ms" % [error_string(err), JSON.stringify(kinds), Time.get_ticks_msec() - t])
	pc.close()


# --- Signalisierung (lokales Skript sig.mjs) -------------------------------------------

func _start_sig() -> void:
	ws_sig = WebSocketPeer.new()
	# Relay trägt auch große Spielstände (bis 512 KB): Puffer anheben (Vorgabe 64 KB).
	ws_sig.inbound_buffer_size = 2 * 1024 * 1024
	ws_sig.outbound_buffer_size = 2 * 1024 * 1024
	ws_sig.max_queued_packets = 4096
	var url := str(args.get("sig", "ws://127.0.0.1:8378/ws"))
	log_line("sig connect %s -> %s" % [url, error_string(ws_sig.connect_to_url(url))])


func _sig_send(d: Dictionary) -> void:
	ws_sig.send_text(JSON.stringify(d))


func _process(_dt: float) -> void:
	if _done or ws_sig == null:
		return
	ws_sig.poll()
	var st := ws_sig.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN and not _sig_open:
		_sig_open = true
		log_line("sig open")
		_sig_send({"t": "join", "room": str(args.get("room", "r1")), "role": role})
	elif st == WebSocketPeer.STATE_CLOSED and _sig_open:
		log_line("sig closed code=%d" % ws_sig.get_close_code())
		_sig_open = false
	while ws_sig.get_available_packet_count() > 0:
		var pkt := ws_sig.get_packet()
		if ws_sig.was_string_packet():
			_on_sig(JSON.parse_string(pkt.get_string_from_utf8()))
		elif pipe != null:
			pipe.relay_in(pkt)
	if pipe != null:
		pipe.poll()
		if pipe.just_opened():
			log_line("pipe OPEN %s after %d ms (seit Start)" % [pipe.kind, Time.get_ticks_msec() - _t0])
			if role == "guest":
				_guest_hello()
		for p in pipe.take():
			_on_packet(int(p[0]), p[1])
		_tick_tests()
		pipe.flush()


func _on_sig(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	match str(d.get("t", "")):
		"peer":
			log_line("sig peer present")
			var tr := str(args.get("tr", "rtc"))
			pipe = Pipe.new(tr, role == "host", self, str(args.get("frag", "1")) != "0")
			if tr == "rtc":
				var ice: Array = []
				if args.has("stunsrv"):
					ice = [{"urls": [str(args.stunsrv)]}]
				var e: int = pipe.rtc_start(ice)
				log_line("rtc initialize -> %s" % error_string(e))
				if e != OK:
					log_line("FAIL rtc not available on this platform")
					_finish()
		"sig":
			if pipe != null:
				pipe.on_signal(d.get("d", {}))
		"gone":
			log_line("sig peer gone")


func sig_out(d: Dictionary) -> void:
	_sig_send({"t": "sig", "d": d})


func relay_out(data: PackedByteArray) -> void:
	ws_sig.send(data, WebSocketPeer.WRITE_MODE_BINARY)


# --- Anmeldung genau wie NetLink (Kennung | Version | sid | CPace-Wert) ---------------

func _plain(c: int, extra := PackedByteArray()) -> PackedByteArray:
	var out := NetProto.MAGIC.to_ascii_buffer()
	out.append(c)
	out.append_array(extra)
	return out


func _guest_hello() -> void:
	var t := Time.get_ticks_usec()
	var sid := Crypto.new().generate_random_bytes(16)
	_pake = NetPake.new(code, sid)
	var hello := NetProto.MAGIC.to_ascii_buffer()
	hello.append(NetProto.VERSION)
	hello.append_array(sid)
	hello.append_array(_pake.public)
	pipe.send_rel(hello)
	_state = "hello"
	log_line("guest hello sent (%d B, CPace %.0f ms)" % [hello.size(), (Time.get_ticks_usec() - t) / 1000.0])


func _seal(msg: Dictionary) -> PackedByteArray:
	# Wie NetLink.send: NetProto.encode -> _pack (ein Byte Art, ab 200 B Deflate) -> Session.seal
	var data := NetProto.encode(msg)
	var packed: PackedByteArray
	if data.size() >= 200:
		packed = data.compress(FileAccess.COMPRESSION_DEFLATE)
		packed.insert(0, 1)
	else:
		packed = data.duplicate()
		packed.insert(0, 0)
	return _session.seal(packed)


func _open(pkt: PackedByteArray) -> Dictionary:
	var o: Dictionary = _session.open(pkt)
	if not o.ok:
		return {}
	var body: PackedByteArray = o.data
	var raw := body.slice(1)
	if body[0] == 1:
		raw = raw.decompress_dynamic(NetProto.MAX_HOST_BYTES, FileAccess.COMPRESSION_DEFLATE)
	return NetProto.decode(raw, NetProto.MAX_HOST_BYTES)


func _on_packet(chan: int, pkt: PackedByteArray) -> void:
	if chan == 1:
		_on_unrel(pkt)
		return
	var magic := NetProto.MAGIC.to_ascii_buffer()
	if role == "host":
		if _state == "":
			if pkt.size() != magic.size() + 1 + 16 + 32 or pkt.slice(0, 4) != magic:
				log_line("host bad hello")
				return
			var t := Time.get_ticks_usec()
			var sid := pkt.slice(5, 21)
			var theirs := pkt.slice(21)
			var pake = NetPake.new(code, sid)
			var isk: PackedByteArray = pake.shared(theirs, false)
			var salt := sid.duplicate()
			salt.append_array(theirs)
			_session = NetCrypto.Session.new(isk, salt, pake.public, true)
			_state = "auth"
			pipe.send_rel(_plain(0, pake.public))
			log_line("host hello ok version=%d (CPace %.0f ms)" % [pkt[4], (Time.get_ticks_usec() - t) / 1000.0])
			return
		var msg := _open(pkt)
		if msg.is_empty():
			log_line("host OPEN FAILED -> Hello.BAD_CODE (falscher Code oder verändert)")
			pipe.send_rel(_plain(2))
			_finish_later()
			return
		match str(msg.get("t", "")):
			"join":
				_state = "ready"
				log_line("host join from '%s' (verschlüsselt geprüft)" % str(msg.get("name", "")))
				pipe.send_rel(_seal({"t": "welcome", "v": NetProto.VERSION}))
			"ping":
				pipe.send_rel(_seal({"t": "pong", "i": msg.get("i", 0)}))
			"sizes":
				for n in [1000, 16000, 60000, 200000, 500000]:
					var blob := Crypto.new().generate_random_bytes(int(n * 0.75)).hex_encode().left(n)
					var sealed := _seal({"t": "blob", "n": n, "s": blob})
					var e: int = pipe.send_rel(sealed)
					log_line("host blob %d B Klartext -> %d B auf der Leitung, send=%s" % [n, sealed.size(), error_string(e)])
			"bye":
				log_line("host got bye -> DONE")
				log_line("DONE")
				_finish_later()
		return
	# Gast
	if pkt.size() >= 5 and pkt.slice(0, 4) == magic and (_state == "hello" or pkt.size() == 5):
		match int(pkt[4]):
			0:
				var isk: PackedByteArray = _pake.shared(pkt.slice(5), true)
				var salt: PackedByteArray = _pake.sid.duplicate()
				salt.append_array(_pake.public)
				_session = NetCrypto.Session.new(isk, salt, pkt.slice(5), false)
				_state = "auth"
				log_line("guest key exchange done, sending sealed join")
				pipe.send_rel(_seal({"t": "join", "name": "Proto-Gast", "v": NetProto.VERSION}))
			2:
				log_line("guest got BAD_CODE (Host konnte nicht öffnen) -> DONE")
				log_line("DONE")
				_finish_later()
		return
	var m := _open(pkt)
	if m.is_empty():
		log_line("guest OPEN FAILED")
		return
	match str(m.get("t", "")):
		"welcome":
			_state = "ready"
			log_line("guest welcome v=%s -> Sitzung steht" % str(m.get("v")))
			_phase = "ping"
			_send_ping()
		"pong":
			_rtts.append(Time.get_ticks_usec() - _ping_sent)
			if _rtts.size() < 30:
				_send_ping()
			else:
				log_line("RTT zuverlässig+verschlüsselt n=%d %s" % [_rtts.size(), _stats(_rtts)])
				_phase = "unrel"
				_phase_since = Time.get_ticks_msec()
		"blob":
			_sizes_got.append(int(m.get("n", 0)))
			log_line("guest blob %d B ok (Inhalt %d Zeichen)" % [int(m.get("n", 0)), str(m.get("s", "")).length()])
			if _sizes_got.size() == 5:
				_end_guest()


func _send_ping() -> void:
	_ping_sent = Time.get_ticks_usec()
	pipe.send_rel(_seal({"t": "ping", "i": _rtts.size()}))


func _on_unrel(pkt: PackedByteArray) -> void:
	if role == "host":
		pipe.send_unrel(pkt)  # Echo
		return
	var i := pkt.decode_u32(0)
	if _u_sent.has(i):
		_urtts.append(Time.get_ticks_usec() - int(_u_sent[i]))
		_u_sent.erase(i)


func _tick_tests() -> void:
	if role != "guest":
		return
	var now := Time.get_ticks_msec()
	if _phase == "unrel":
		if _u_i < 30 and now >= _u_next:
			var b := PackedByteArray()
			b.resize(8)
			b.encode_u32(0, _u_i)
			_u_sent[_u_i] = Time.get_ticks_usec()
			pipe.send_unrel(b)
			_u_i += 1
			_u_next = now + 30
		if _u_i >= 30 and (_u_sent.is_empty() or now - _phase_since > 4000):
			log_line("RTT unzuverlässig (ohne Wiederholung, ungeordnet) n=%d verloren=%d %s" % [_urtts.size(), _u_sent.size(), _stats(_urtts)])
			_phase = "sizes"
			_phase_since = now
			log_line("guest asks for big messages (1 KB .. 500 KB)")
			pipe.send_rel(_seal({"t": "sizes"}))
	elif _phase == "sizes" and now - _phase_since > 15000:
		log_line("guest sizes TIMEOUT got=%s" % str(_sizes_got))
		_end_guest()


func _end_guest() -> void:
	_phase = "end"
	log_line("guest sizes received=%s" % str(_sizes_got))
	pipe.send_rel(_seal({"t": "bye"}))
	log_line("DONE")
	_finish_later()


func _finish_later() -> void:
	await get_tree().create_timer(1.0).timeout
	if pipe != null:
		pipe.close()
	_finish()


func _stats(us: Array) -> String:
	if us.is_empty():
		return "-"
	var s := us.duplicate()
	s.sort()
	var sum := 0
	for v in s:
		sum += int(v)
	return "min=%.2f median=%.2f mittel=%.2f max=%.2f ms" % [s[0] / 1000.0, s[s.size() / 2] / 1000.0, sum / 1000.0 / s.size(), s[-1] / 1000.0]
