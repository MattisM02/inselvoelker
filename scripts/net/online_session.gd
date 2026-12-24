extends Node
## Eine Online-Sitzung von der Lobby bis zum Ende: Host (mit Portfreigabe und Einladungscode) oder Gast.
## Hängt unter dem Hauptprogramm und überdauert den Wechsel zwischen Lobby und Partie.
## Der Host zeigt EINEN kurzen Code. Damit finden sich beide Seiten ohne jede Einstellung am Router:
## über einen Rundruf im eigenen Netz und über den Treffpunkt im Internet (net_meet.gd, net_board.gd);
## dann bauen sie die Verbindung durch beide Router hindurch auf (net_punch.gd). Nebenher versucht der Host
## wie bisher die automatische Portfreigabe (UPnP) – als Ersatzweg. Der lange Code mit Adresse gilt weiter.
## Siehe docs/online.md.

const NetCode = preload("res://scripts/net/net_code.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const NetMeet = preload("res://scripts/net/net_meet.gd")
const NetBoard = preload("res://scripts/net/net_board.gd")
const NetWire = preload("res://scripts/net/net_wire.gd")
const NetPunch = preload("res://scripts/net/net_punch.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const SafeFile = preload("res://scripts/core/safe_file.gd")

## Code oder Erreichbarkeit haben sich geändert (Tafel in der Lobby neu zeichnen).
signal status_changed
## Gast: Verbindung steht und der erste Stand der Lobby ist da.
signal guest_ready
## Gast: Verbindung gescheitert oder beendet.
signal guest_closed(why: String)
## Gast: verbunden, der Gastgeber muss ihn noch annehmen.
signal guest_waiting
## Host: Jemand möchte mitspielen (Gastgeber nimmt an oder lehnt ab: answer_join) / Anfrage erledigt.
signal join_asked(key: int, guest_name: String)
signal join_gone(key: int)
## Gast: Die Verbindung ist mitten in der Partie abgerissen (true) bzw. wieder da (false).
signal reconnecting(active: bool)

## Gast: Abstand zwischen zwei Versuchen und wie lange insgesamt neu verbunden wird.
const RETRY_MS := 3000
const RECONNECT_MS := 90000

## Erreichbarkeit des Hosts über das Internet.
enum Reach { TRYING, OPEN, MANUAL, LAN_ONLY }
const PORT_TRIES := 8
const STUN_HOST := "stun.l.google.com"
const STUN_PORT := 19302

## Rundruf im eigenen Netz: Der Host hört auf LAN_PORT (+ Nummer seines Spielports), der Gast ruft dorthin.
const LAN_PORT := 24670
## Gast: Abstände zwischen den Rufen nach dem Host; danach gilt: kein Spiel unter diesem Code.
const HELLO_MS: Array = [1500, 2500, 3000, 3000]
## Host: so viele Verbindungsversuche von Gästen gleichzeitig.
const MAX_PAIRS := 8
## Host: so viele neue Rufe je Minute (jeder Ruf ist höchstens ein Rateversuch für den Code).
const MAX_HELLOS_PER_MIN := 20
## Gast: so oft (und in diesem Abstand) schickt er seine Adressen, bis der Weg steht.
const ADDR_TRIES := 3
const ADDR_MS := 1500
const WHY_NOBODY := "Der Code stimmt nicht oder das Spiel ist nicht mehr offen."
const WHY_NO_PATH := "Zwischen euren Internetanschlüssen klappt die direkte Verbindung nicht – versucht einen anderen Anschluss oder Steam Remote Play Together."

## Internet überhaupt benutzen: Treffpunkt, Adressabfrage, Portfreigabe (Tests: aus).
static var internet_enabled := true
## Automatische Portfreigabe im Router versuchen (Ersatzweg).
static var upnp_enabled := true
## Rundruf im eigenen Netz benutzen.
static var lan_enabled := true
## Vermittlungsdienste für den Treffpunkt (net_board.gd); alle werden gleichzeitig benutzt.
static var meet_servers: Array = ["https://ntfy.sh"]
## Server, die sagen, unter welcher Adresse das Internet diesen Anschluss sieht (STUN).
static var stun_servers: Array = [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302]]
## Tests: liefert statt eines echten UDP-Anschlusses einen aus einem nachgebauten Netz.
static var wire_factory := Callable()
## Adresse, an die der Host bindet ("*" = alle; Tests: "127.0.0.1").
static var bind_address := "*"
## Gast: Kennung beim Host je Einladungscode, auf der Platte. Wer das Spiel schließt (oder es abstürzt) und mit
## demselben Code wieder beitritt, bekommt seinen Platz zurück. "" = nicht speichern (Tests).
static var rejoin_path := "user://online_rejoin.json"
## So lange gilt eine gemerkte Kennung; ältere werden beim Speichern verworfen.
const REJOIN_S := 12 * 3600

var role := ""
var host: NetHost = null
var client: NetClient = null
var port := 0
## Der Einladungscode (6 Zeichen, ohne Bindestrich).
var code_text := ""
var lan_ip := ""
var public_ip := ""
var reach := Reach.LAN_ONLY
## Letzter Stand der Lobby vom Host (Gast).
var lobby_state := {}
var _lobby = null
## Host, gespeicherte Online-Partie fortsetzen: Platzwahl (seat_assign.gd) und {Platz: gid} der reservierten Gäste.
var _resume = null
var resume_gids := {}
var _lobby_dirty := false
var _lobby_sent := ""
var _thread: Thread = null
## Freigaben, die nach dem Schließen im Hintergrund aus dem Router entfernt werden (UPnP braucht bis zu 2 s): Der
## Hauptthread wartet nicht darauf. Fertige sammelt das nächste Schließen ein, den Rest finish_cleanup beim Beenden.
static var _cleanup: Array[Thread] = []
var _mapped := false
var _got_lobby := false
var _screen = null
var _in_game := false
var _retry_until := 0
var _retry_next := 0
## Treffpunkt (beide Rollen): Schlüssel aus dem kurzen Code, Dienste, aufgelöste STUN-Server.
var _keys := {}
var _boards: Array = []
var _stun: Array = []
var _meet_seen := false
## Host: Rundruf-Empfang und laufende Verbindungsversuche
## (Kennung -> {punch, inner, y, sent, replied, lan, relay, got_c}); Zeitpunkte der letzten neuen Rufe.
var _lan: PacketPeerUDP = null
var _pairs := {}
var _done := {}
var _hellos: Array = []
## Gast mit kurzem Code: Stand des Versuchs ("", "resolve", "gather", "hello", "probe", "linked", "direct").
var _short := false
var _g_state := ""
var _g_punch: NetPunch = null
var _g_nonce := ""
var _g_hello := 0
var _g_next := 0
var _g_direct := ""
var _g_pake = null
var _g_inner := {}
var _g_addr := 0
var _g_lan_host: Array = []


func _process(_delta: float) -> void:
	poll()


func poll() -> void:
	var now := Time.get_ticks_msec()
	if host != null:
		_poll_host_meet(now)
		host.poll()
		for n in _pairs:
			_pairs[n].punch.poll(now)
		if _lobby_dirty and is_instance_valid(_lobby) and host.state == "lobby":
			_lobby_dirty = false
			var st: Dictionary = _lobby.net_state()
			st["t"] = "lobby"
			var key := JSON.stringify(st)
			if key != _lobby_sent:
				_lobby_sent = key
				host.broadcast(st)
	if client != null:
		_poll_guest_meet(now)
		client.poll()
		if _g_punch != null:
			_g_punch.poll(now)
		if _retry_until > 0 and _retry_next > 0 and Time.get_ticks_msec() >= _retry_next:
			_retry_next = 0
			if (_guest_begin() if _short else client.rejoin()) != "":
				_retry_next = Time.get_ticks_msec() + RETRY_MS


func _exit_tree() -> void:
	close()


func is_open() -> bool:
	return role != ""


func close() -> void:
	if client != null:
		# Erst Abschied und Trennung hinausschicken, dann den Weg schließen: Über den gestanzten Weg (kurzer Code)
		# gingen sie sonst verloren, und der Host merkte erst nach dem Zeitablauf von ENet (bis 20 s), dass man weg ist.
		client.close()
		if _g_punch != null:
			_g_punch.poll(Time.get_ticks_msec())
		client = null
	if host != null:
		# Ebenso beim Host: Abschied und Trennung erst über die gestanzten Wege der Gäste weiterreichen, dann diese schließen.
		host.close()
		host = null
		for n in _pairs:
			_pairs[n].punch.poll(Time.get_ticks_msec())
	_close_meet()
	_join_thread()
	if _mapped and port > 0:
		# Freigabe im Router wieder entfernen, im Hintergrund und ohne darauf zu warten (das Menü bleibt flüssig).
		# Statisch: Der Faden hängt an keiner Sitzung, die inzwischen freigegeben sein könnte.
		_mapped = false
		var t := Thread.new()
		if t.start(Callable(get_script(), "_upnp_remove").bind(port)) == OK:
			_cleanup.append(t)
	finish_cleanup()
	role = ""
	_lobby = null
	_resume = null
	resume_gids = {}
	_screen = null
	_in_game = false
	_retry_until = 0
	lobby_state = {}


## Wird die Sitzung ohne close() freigegeben (Programmende, Hauptszene weg), läuft der Faden sonst auf einem
## freigegebenen Knoten weiter (Speicherzugriffsfehler): vorher auf ihn warten.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_join_thread()


func _join_thread() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null


# --- Host -------------------------------------------------------------------------

## Lobby als Host öffnen. Liefert OK oder einen Fehler (kein Port frei).
func start_host() -> int:
	close()
	code_text = NetCode.new_code()
	host = NetHost.new()
	host.ask_first = true
	var err := ERR_CANT_CREATE
	for k in PORT_TRIES:
		port = NetCode.DEFAULT_PORT + k
		err = host.start(port, code_text, bind_address)
		if err == OK:
			break
	if err != OK:
		host = null
		return err
	role = "host"
	host.max_guests = 3
	host.guest_joined.connect(_on_guest_joined)
	host.guest_left.connect(_on_guest_left)
	host.guest_back.connect(_on_guest_back)
	host.guest_stall.connect(_on_guest_stall)
	host.guest_lobby.connect(_on_guest_lobby)
	host.join_asked.connect(func(k: int, n: String): join_asked.emit(k, n))
	host.join_gone.connect(func(k: int): join_gone.emit(k))
	lan_ip = local_ip() if bind_address == "*" else bind_address
	public_ip = ""
	reach = Reach.LAN_ONLY
	_keys = NetMeet.keys(NetMeet.room_master(code_text))
	_hellos.clear()
	_open_boards()
	if lan_enabled:
		_lan = PacketPeerUDP.new()
		if _lan.bind(LAN_PORT + port - NetCode.DEFAULT_PORT, bind_address) != OK:
			_lan = null
	if internet_enabled:
		reach = Reach.TRYING if upnp_enabled and bind_address == "*" else Reach.LAN_ONLY
		_thread = Thread.new()
		_thread.start(_prepare_host.bind(port, reach == Reach.TRYING))
	status_changed.emit()
	return OK


## Der Einladungscode ("K7P-2QX", ohne Adresse).
func code() -> String:
	return NetCode.pretty(code_text) if role == "host" else ""


## Host: Anfrage beantworten (true = mitspielen lassen).
func answer_join(key: int, yes: bool) -> void:
	if host != null:
		host.answer(key, yes)


## Steht der Treffpunkt im Internet? (true auch, wenn das Internet gar nicht benutzt wird.)
func meet_online() -> bool:
	return _boards.is_empty() or _boards.any(func(b): return b.online)


## Der Treffpunkt ist nicht erreichbar (kein Dienst nimmt die Verbindung an; es wird weiter versucht).
func meet_failed() -> bool:
	return not _boards.is_empty() and _boards.all(func(b): return not b.online and b.fails >= 1)


## Code für Mitspieler im selben Netz.
func code_lan() -> String:
	return NetCode.encode(lan_ip, port, code_text) if role == "host" and lan_ip != "" else ""


## Code für Mitspieler über das Internet ("" = noch keine öffentliche Adresse bekannt).
func code_public() -> String:
	return NetCode.encode(public_ip, port, code_text) if role == "host" and public_ip != "" and public_ip != lan_ip else ""


## Der Code, den man weitergibt.
func best_code() -> String:
	return code()


## Erste private IPv4-Adresse dieses Rechners (192.168.x bevorzugt).
static func local_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		var s := str(a)
		if s.count(".") != 3 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168."):
			return s
		if best == "" or s.begins_with("10."):
			best = s
	return best if best != "" else "127.0.0.1"


## Hintergrund (Host): Namen der STUN-Server auflösen, dann die Portfreigabe versuchen.
func _prepare_host(p: int, upnp: bool) -> void:
	_stun_found.call_deferred(_resolve_stun())
	if upnp:
		_find_route(p)


## Hintergrund: Port im Router freigeben (UPnP); sonst wenigstens die öffentliche Adresse erfragen (STUN).
func _find_route(p: int) -> void:
	var ip := ""
	var mapped := false
	var upnp := UPNP.new()
	if upnp.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
		var gw := upnp.get_gateway()
		if gw != null and gw.is_valid_gateway():
			mapped = upnp.add_port_mapping(p, p, "Inselvoelker", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
			ip = upnp.query_external_address()
	if not _is_public(ip):
		ip = stun_address()
		# Router hinter einem weiteren Router: Die Freigabe erreicht das Internet nicht.
		mapped = false if not _is_public(ip) else mapped
	_route_found.call_deferred(ip if _is_public(ip) else "", mapped)


func _route_found(ip: String, mapped: bool) -> void:
	if role != "host":
		return
	public_ip = ip
	_mapped = mapped
	reach = Reach.OPEN if mapped and ip != "" else (Reach.MANUAL if ip != "" else Reach.LAN_ONLY)
	status_changed.emit()


## Fertige Aufräum-Fäden einsammeln; all = auf alle warten (beim Beenden des Spiels).
static func finish_cleanup(all := false) -> void:
	for t in _cleanup.duplicate():
		if all or not t.is_alive():
			t.wait_to_finish()
			_cleanup.erase(t)


static func _upnp_remove(p: int) -> void:
	var upnp := UPNP.new()
	if upnp.discover(1500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
		upnp.delete_port_mapping(p, "UDP")


static func _is_public(ip: String) -> bool:
	if ip.count(".") != 3 or not ip.is_valid_ip_address():
		return false
	var a := ip.split(".")
	var x := int(a[0])
	var y := int(a[1])
	return not (x == 10 or x == 127 or x == 0 or (x == 192 and y == 168) or (x == 172 and y >= 16 and y <= 31)
		or (x == 169 and y == 254) or (x == 100 and y >= 64 and y <= 127))


## Öffentliche Adresse über einen STUN-Server erfragen ("" = keine Antwort). Blockiert bis zu 2 Sekunden.
static func stun_address() -> String:
	var addr := IP.resolve_hostname(STUN_HOST, IP.TYPE_IPV4)
	if addr == "":
		return ""
	var udp := PacketPeerUDP.new()
	if udp.connect_to_host(addr, STUN_PORT) != OK:
		return ""
	var req := PackedByteArray([0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xA4, 0x42])
	req.append_array(Crypto.new().generate_random_bytes(12))
	udp.put_packet(req)
	var until := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < until:
		if udp.get_available_packet_count() > 0:
			var ip := _stun_parse(udp.get_packet(), req)
			udp.close()
			return ip
		OS.delay_msec(20)
	udp.close()
	return ""


## XOR-MAPPED-ADDRESS (oder MAPPED-ADDRESS) aus einer STUN-Antwort lesen.
static func _stun_parse(data: PackedByteArray, req: PackedByteArray) -> String:
	if data.size() < 20 or data[0] != 0x01 or data[1] != 0x01 or data.slice(8, 20) != req.slice(8, 20):
		return ""
	var i := 20
	while i + 4 <= data.size():
		var type := (data[i] << 8) | data[i + 1]
		var length := (data[i + 2] << 8) | data[i + 3]
		var v := i + 4
		if v + length > data.size():
			break
		if (type == 0x0020 or type == 0x0001) and length >= 8 and data[v + 1] == 0x01:
			var o: Array = []
			for k in 4:
				o.append(data[v + 4 + k] ^ (data[4 + k] if type == 0x0020 else 0))
			return "%d.%d.%d.%d" % o
		i = v + length + ((4 - length % 4) % 4)
	return ""


# --- Treffpunkt und Lochstanzen ---------------------------------------------------

## Hintergrund: Adressen der STUN-Server ([[ip, port], …]); IPv6 nur, wenn dieser Rechner eine solche Adresse hat.
static func _resolve_stun() -> Array:
	var out: Array = []
	var v6 := false
	for a in IP.get_local_addresses():
		var s := str(a)
		v6 = v6 or (s.contains(":") and (s.begins_with("2") or s.begins_with("3")))
	for srv in stun_servers:
		var a4 := IP.resolve_hostname(str(srv[0]), IP.TYPE_IPV4)
		if a4 != "":
			out.append([a4, int(srv[1])])
		if v6:
			var a6 := IP.resolve_hostname(str(srv[0]), IP.TYPE_IPV6)
			if a6 != "":
				out.append([a6, int(srv[1])])
	return out


func _stun_found(list: Array) -> void:
	_stun = list
	if role == "guest" and _g_state == "resolve":
		_guest_begin()


func _open_boards() -> void:
	if not internet_enabled or not _boards.is_empty():
		return
	for url in meet_servers:
		var b := NetBoard.new()
		if b.start(str(url), str(_keys.topic)):
			_boards.append(b)


func _close_boards() -> void:
	for b in _boards:
		b.close()
	_boards.clear()


func _close_meet() -> void:
	_close_boards()
	if _lan != null:
		_lan.close()
		_lan = null
	for n in _pairs:
		_pairs[n].punch.close()
	_pairs.clear()
	_done.clear()
	if _g_punch != null:
		_g_punch.close()
		_g_punch = null
	_g_state = ""
	_short = false


## Adressen dieses Rechners im eigenen Netz.
static func _local_ips() -> Array:
	if bind_address != "*":
		return [bind_address]
	var out: Array = []
	for a in IP.get_local_addresses():
		var s := str(a)
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254.") and out.size() < 4:
			out.append(s)
	return out


func _new_punch(nonce: String, as_host: bool, now: int, probe_key: PackedByteArray) -> NetPunch:
	var p := NetPunch.new()
	p.setup(wire_factory.call() if wire_factory.is_valid() else NetWire.new(), probe_key, nonce, as_host)
	p.gather(_stun, _local_ips(), now)
	return p


func _poll_host_meet(now: int) -> void:
	var was := meet_online()
	for b in _boards:
		for text in b.poll(now):
			_on_hello(NetMeet.from_text(str(text)), [], now)
	if was != meet_online() or (not _meet_seen and meet_failed()):
		_meet_seen = meet_failed()
		status_changed.emit()
	if _lan != null:
		while _lan.get_available_packet_count() > 0:
			var data := _lan.get_packet()
			if _lan.get_packet_error() == OK:
				_on_hello(data, [_lan.get_packet_ip(), _lan.get_packet_port()], now)
	for n in _pairs.keys():
		var pr: Dictionary = _pairs[n]
		var punch: NetPunch = pr.punch
		punch.poll(now)
		if not pr.sent and punch.state != "gather":
			pr.sent = true
			_reply(n, now)
		if punch.is_up() and not pr.relay:
			pr.relay = true
			punch.relay_to(port)
		if punch.is_over():
			punch.close()
			_pairs.erase(n)
			_done[n] = true


## Ein Gast meldet sich am Treffpunkt (lan = [ip, port], wenn der Ruf aus dem eigenen Netz kam): erst mit
## seinem Wert für den Schlüsselaustausch (y), nach der Antwort mit seinen Adressen (s, verschlüsselt).
func _on_hello(packet: PackedByteArray, lan: Array, now: int) -> void:
	var msg := NetMeet.open(_keys, false, packet)
	if msg.is_empty() or _done.has(msg.n):
		return
	var n: String = msg.n
	if _pairs.has(n):
		var pr: Dictionary = _pairs[n]
		if not lan.is_empty():
			pr.lan = lan
		if msg.has("s") and not pr.got_c:
			var inner := NetMeet.open(pr.inner, false, NetMeet.from_text(str(msg.s)))
			if inner.get("n", "") == n and inner.has("c"):
				pr.got_c = true
				pr.punch.set_remote(inner.c, now)
		elif msg.has("y") and pr.sent and now - int(pr.replied) > 1000:
			_reply(n, now)
		return
	if not msg.has("y") or _pairs.size() >= MAX_PAIRS:
		return
	# Jeder neue Ruf ist ein möglicher Rateversuch: höchstens MAX_HELLOS_PER_MIN je Minute.
	_hellos = _hellos.filter(func(t): return now - int(t) < 60000)
	if _hellos.size() >= MAX_HELLOS_PER_MIN:
		return
	_hellos.append(now)
	var pake = NetPake.new(code_text, n.hex_decode())
	var isk: PackedByteArray = pake.shared(str(msg.y).hex_decode(), false)
	if isk.is_empty():
		return
	if _done.size() > 500:
		_done.clear()
	var inner_keys := NetMeet.keys(isk)
	_pairs[n] = {"punch": _new_punch(n, true, now, inner_keys.probe), "inner": inner_keys, "y": pake.public,
		"sent": false, "replied": 0, "lan": lan, "relay": false, "got_c": false}


func _reply(n: String, now: int) -> void:
	var pr: Dictionary = _pairs[n]
	pr.replied = now
	# d: Ersatzweg, wenn der Port des Hosts von außen offen ist (UPnP oder von Hand freigegeben).
	var inner := NetMeet.seal(pr.inner, true, {"n": n, "c": pr.punch.local, "d": NetMeet.addr(public_ip, port) if public_ip != "" else ""})
	var packet := NetMeet.seal(_keys, true, {"n": n, "y": PackedByteArray(pr.y).hex_encode(), "s": NetMeet.to_text(inner)})
	for b in _boards:
		b.publish(NetMeet.to_text(packet))
	if not pr.lan.is_empty() and _lan != null:
		_lan.set_dest_address(str(pr.lan[0]), int(pr.lan[1]))
		_lan.put_packet(packet)


## Gast: neuen Verbindungsversuch über den Treffpunkt beginnen (auch beim Wiederverbinden).
func _guest_begin() -> String:
	var now := Time.get_ticks_msec()
	if _g_punch != null:
		_g_punch.close()
	_g_nonce = Crypto.new().generate_random_bytes(16).hex_encode()
	_g_pake = NetPake.new(code_text, _g_nonce.hex_decode())
	_g_inner = {}
	_g_lan_host = []
	_g_addr = 0
	# Schlüssel für das Lochstanzen erst nach dem Austausch (set_key); Adressen sammeln geht schon.
	_g_punch = _new_punch(_g_nonce, false, now, PackedByteArray())
	_g_direct = ""
	_g_hello = 0
	_g_next = now
	_g_state = "gather"
	_open_boards()
	return ""


func _poll_guest_meet(now: int) -> void:
	if _g_punch == null or _g_state == "" or _g_state == "resolve":
		return
	# [Paket, Absender (nur im eigenen Netz)]
	var packets: Array = []
	for b in _boards:
		for text in b.poll(now):
			packets.append([NetMeet.from_text(str(text)), []])
	_g_punch.poll(now)
	for m in _g_punch.misc:
		packets.append([m[2], [m[0], m[1]]])
	_g_punch.misc.clear()
	match _g_state:
		"gather":
			if _g_punch.state != "gather":
				_g_state = "hello"
		"hello":
			for p in packets:
				var msg := NetMeet.open(_keys, true, p[0])
				if msg.is_empty() or msg.n != _g_nonce or not msg.has("y") or not msg.has("s"):
					continue
				# Antwort eines Hosts: Nur wer denselben Code hat, kommt auf denselben Schlüssel. Eine Antwort,
				# die sich nicht öffnen lässt (anderes Spiel am selben Treffpunkt, Fremder), zählt nicht.
				var isk: PackedByteArray = _g_pake.shared(str(msg.y).hex_decode(), true)
				var inner_keys := NetMeet.keys(isk) if not isk.is_empty() else {}
				var inner := NetMeet.open(inner_keys, true, NetMeet.from_text(str(msg.s))) if not inner_keys.is_empty() else {}
				if inner.get("n", "") != _g_nonce or not inner.has("c"):
					continue
				_g_inner = inner_keys
				_g_lan_host = p[1]
				_g_punch.set_key(inner_keys.probe)
				_g_punch.set_remote(inner.c, now)
				_g_direct = str(inner.get("d", ""))
				_g_state = "probe"
				_g_next = now
				return
			if now >= _g_next:
				if _g_hello >= HELLO_MS.size():
					_guest_failed(WHY_NOBODY)
					return
				_g_next = now + int(HELLO_MS[_g_hello])
				_g_hello += 1
				var hello := NetMeet.seal(_keys, false, {"n": _g_nonce, "y": PackedByteArray(_g_pake.public).hex_encode()})
				for b in _boards:
					b.publish(NetMeet.to_text(hello))
				if lan_enabled:
					for k in PORT_TRIES:
						_g_punch.wire.send(bind_address if bind_address != "*" else "255.255.255.255", LAN_PORT + k, hello)
		"probe":
			# Eigene Adressen an den Host (verschlüsselt mit dem Schlüssel aus dem Austausch), einige Male.
			if _g_addr < ADDR_TRIES and now >= _g_next and not _g_punch.is_up():
				_g_addr += 1
				_g_next = now + ADDR_MS
				var inner := NetMeet.seal(_g_inner, false, {"n": _g_nonce, "c": _g_punch.local})
				var addrs := NetMeet.seal(_keys, false, {"n": _g_nonce, "s": NetMeet.to_text(inner)})
				for b in _boards:
					b.publish(NetMeet.to_text(addrs))
				if not _g_lan_host.is_empty():
					_g_punch.wire.send(str(_g_lan_host[0]), int(_g_lan_host[1]), addrs)
			if _g_punch.is_up():
				var p := _g_punch.relay_listen()
				_close_boards()
				_g_state = "linked"
				if p == 0 or client.connect_route("127.0.0.1", p, code_text) != "":
					_guest_failed(NetLink.WHY_UNREACHABLE)
			elif _g_punch.is_over():
				var d := NetMeet.parse_addr(_g_direct)
				_close_boards()
				_g_state = "direct"
				if d.is_empty() or str(d[0]).contains(":") or client.connect_route(str(d[0]), int(d[1]), code_text) != "":
					_guest_failed(WHY_NO_PATH)


func _guest_failed(why: String) -> void:
	_g_state = ""
	_close_boards()
	if _g_punch != null:
		_g_punch.close()
		_g_punch = null
	_on_client_closed(why)


## Lobby anschließen: Gäste sitzen als eigene Plätze dabei.
func attach_lobby(lobby) -> void:
	_lobby = lobby
	if role == "host":
		lobby.net_role = "host"
		for gid in host.guests:
			if host.is_online(gid) and not lobby.net_add(gid, str(host.guests[gid].name)):
				host.kick(gid, "Die Lobby ist voll.")
		lobby.net_changed.connect(func(): _lobby_dirty = true)
		# Beitrittsanfragen: Tafel in der Lobby, Antwort zurück an den Host.
		lobby.net_answer.connect(answer_join)
		join_asked.connect(lobby.net_ask)
		join_gone.connect(lobby.net_ask_gone)
		for key in host.asks:
			lobby.net_ask(key, str(host.asks[key].name))
		_lobby_sent = ""
		_lobby_dirty = true
	elif role == "guest":
		lobby.net_role = "guest"
		lobby.net_gid = client.gid
		lobby.net_send = client.send_lobby
		lobby.net_apply(lobby_state)


## Host: gespeicherte Online-Partie fortsetzen. Jeder Platz eines früheren Gastes wartet als reservierter Gast;
## Neue fragen an (wie in der Lobby), der Gastgeber nimmt sie auf einen dieser Plätze an. Liefert {Platz: gid}.
func attach_resume(assign) -> Dictionary:
	_lobby = null
	_resume = assign
	resume_gids = {}
	for i in assign.net_seats():
		resume_gids[i] = host.reserve(assign.seat_name(i))
	join_asked.connect(assign.net_ask)
	join_gone.connect(assign.net_ask_gone)
	assign.net_answer.connect(_answer_resume)
	for key in host.asks:
		assign.net_ask(key, str(host.asks[key].name))
	return resume_gids


func _answer_resume(key: int, yes: bool, seat: int) -> void:
	if host != null:
		host.answer(key, yes, int(resume_gids.get(seat, -1)))


## Platzwahl beim Fortsetzen: Gast gid ist da (name) bzw. wieder weg ("").
func _resume_guest(gid: int, guest_name: String) -> void:
	if not is_instance_valid(_resume) or host.state != "lobby":
		return
	for seat in resume_gids:
		if int(resume_gids[seat]) == gid:
			_resume.net_guest(int(seat), guest_name)


func _on_guest_joined(gid: int) -> void:
	if is_instance_valid(_lobby) and host.state == "lobby":
		if not _lobby.net_add(gid, str(host.guests[gid].name)):
			host.kick(gid, "Die Lobby ist voll.")
			return
		_lobby_sent = ""
		_lobby_dirty = true


func _on_guest_left(gid: int, _why: String) -> void:
	_resume_guest(gid, "")
	if is_instance_valid(_lobby) and host.state == "lobby":
		_lobby.net_remove(gid)
	var seat := _game_seat(gid)
	if seat >= 0:
		# Mitten in der Partie: Der Platz bleibt reserviert, bis dahin spielt der Computer.
		host.send_note("%s ist getrennt – der Computer übernimmt." % _seat_name(seat))
		_screen.net_away(seat)


func _on_guest_back(gid: int) -> void:
	if host.guests.has(gid):
		_resume_guest(gid, str(host.guests[gid].name))
	_lobby_sent = ""
	_lobby_dirty = true
	var seat := _game_seat(gid)
	if seat >= 0:
		host.send_note("%s ist wieder da." % _seat_name(seat))
		_screen.net_back(seat)


## Leitung eines Gastes hakt (noch keine Trennung) bzw. läuft wieder: kurz am Host anzeigen.
func _on_guest_stall(gid: int, active: bool) -> void:
	var seat := _game_seat(gid)
	if seat >= 0 and _screen.has_method("net_seat_stalled"):
		_screen.net_seat_stalled(seat, active, _seat_name(seat))


## Name des Spielers auf einem Platz (klassisch: PlayerState; Archipel: der Bildschirm kennt ihn).
func _seat_name(seat: int) -> String:
	if _screen.has_method("net_kit"):
		return str(_screen.player_name(seat))
	return str(_screen.game.players[seat].short_name())


## Platz eines Gastes in der laufenden Partie (-1: keine Partie oder kein Platz).
func _game_seat(gid: int) -> int:
	if host == null or host.state != "game" or not is_instance_valid(_screen) or _screen.game == null:
		return -1
	for i in _screen.seats.size():
		if int(_screen.seats[i].get("gid", -1)) == gid:
			return i
	return -1


func _on_guest_lobby(gid: int, cmd: String, v: int) -> void:
	if is_instance_valid(_lobby):
		_lobby.net_cmd(gid, cmd, v)


## Host: Partie beginnt. screen = Spielbildschirm, seats = Plätze der Partie (Gäste mit "gid").
func begin_game(screen, seats: Array, options: Dictionary) -> void:
	var seat_of := {}
	var list: Array = []
	for i in seats.size():
		var s: Dictionary = seats[i]
		if s.has("gid"):
			seat_of[int(s.gid)] = i
		list.append({"people": str(s.people), "bot": bool(s.get("bot", false)), "level": str(s.get("level", ""))})
	var opts := {}
	for k in ["board", "speed", "hold_to_show", "mode"]:
		if options.has(k):
			opts[k] = options[k]
	_lobby = null
	_resume = null
	_screen = screen
	host.gate = screen.net_gate
	host.apply_fn = screen.net_apply
	host.recap_fn = screen.recap_data
	# Archipel: allgemeine Übertragung statt der Regeln und Sichten des klassischen Spiels.
	host.kit = screen.net_kit() if screen.has_method("net_kit") else null
	host.begin_game(screen.game, seat_of, {"seats": list, "options": opts}, bool(options.get("open_res", true)))


## Host: Partie vorbei oder abgebrochen; die Gäste gehen mit zurück in die Lobby.
func end_game() -> void:
	if host != null and host.state == "game":
		host.gate = Callable()
		host.apply_fn = Callable()
		host.recap_fn = Callable()
		host.end_game()
	_screen = null


# --- Gast -------------------------------------------------------------------------

## Mit einem Einladungscode beitreten. Liefert "" oder gleich einen Fehler (Tippfehler im Code).
func join(code: String, player_name: String) -> String:
	close()
	var d: Dictionary = NetCode.decode(code)
	if not d.ok:
		return str(d.err)
	client = NetClient.new()
	client.auto_apply = false
	client.pump = poll
	if d.short:
		# Kurzer Code: erst den Host über den Treffpunkt finden, dann verbinden (_poll_guest_meet).
		_short = true
		code_text = d.code
		_keys = NetMeet.keys(NetMeet.room_master(code_text))
		client.prepare(player_name)
		if internet_enabled:
			_g_state = "resolve"
			_thread = Thread.new()
			_thread.start(func(): _stun_found.call_deferred(_resolve_stun()))
		else:
			_guest_begin()
	else:
		var err := client.join(code, player_name)
		if err != "":
			client = null
			return err
	role = "guest"
	_got_lobby = false
	# Schon einmal mit diesem Code dabei gewesen: mit der alten Kennung zurück auf den eigenen Platz.
	var room := str(d.code)
	client.token = token_for(room)
	client.joined.connect(func(): remember_token(room, client.token))
	client.lobby.connect(_on_lobby)
	client.wait_host.connect(func(): guest_waiting.emit())
	client.closed.connect(_on_client_closed)
	client.started.connect(_on_client_started)
	client.ended.connect(func(_note: String): _in_game = false)
	return ""


static func _rejoin_list() -> Dictionary:
	if rejoin_path == "":
		return {}
	# Abgeschnitten (Absturz beim Schreiben): Zwischendatei bzw. Sicherung (safe_file.gd).
	var json := JSON.new()
	if json.parse(SafeFile.read_text(rejoin_path, _rejoin_readable)) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	var now := int(Time.get_unix_time_from_system())
	var out := {}
	for k in d:
		var e = d[k]
		if e is Dictionary and e.get("token") is String and str(e.token).length() <= 64 and now - int(e.get("at", 0)) < REJOIN_S:
			out[str(k)] = e
	return out


## Code, mit dem dieser Rechner zuletzt als Gast dabei war (höchstens REJOIN_S alt), "" = keiner.
static func last_room() -> String:
	var d := _rejoin_list()
	var best := ""
	for k in d:
		if best == "" or int(d[k].get("at", 0)) > int(d[best].get("at", 0)):
			best = str(k)
	return best


## Gemerkte Kennung für diesen Code ("" = keine).
static func token_for(room: String) -> String:
	return str(_rejoin_list().get(room, {}).get("token", ""))


static func remember_token(room: String, token: String) -> void:
	if rejoin_path == "" or room == "" or token == "":
		return
	var d := _rejoin_list()
	d[room] = {"token": token, "at": int(Time.get_unix_time_from_system())}
	# Atomar wie Spielstände und Optionen: Ein Absturz beim Schreiben lässt die alte Datei stehen.
	SafeFile.write_text(rejoin_path, JSON.stringify(d), _rejoin_readable)


static func _rejoin_readable(text: String) -> bool:
	var j := JSON.new()
	return j.parse(text) == OK and j.data is Dictionary


func _on_lobby(msg: Dictionary) -> void:
	lobby_state = msg
	if is_instance_valid(_lobby):
		_lobby.net_apply(msg)
	if not _got_lobby:
		_got_lobby = true
		guest_ready.emit()


func _on_client_started() -> void:
	_in_game = true
	if _retry_until > 0:
		_retry_until = 0
		reconnecting.emit(false)


func is_reconnecting() -> bool:
	return _retry_until > 0


func _on_client_closed(why: String) -> void:
	var now := Time.get_ticks_msec()
	# Mitten in der Partie abgerissen: Der Platz bleibt am Host reserviert – eine Zeit lang neu verbinden.
	if _in_game and why in [NetLink.WHY_CLOSED, NetLink.WHY_UNREACHABLE, NetLink.WHY_BUSY, WHY_NOBODY, WHY_NO_PATH]:
		if _retry_until == 0:
			_retry_until = now + RECONNECT_MS
			_retry_next = now + 500
			reconnecting.emit(true)
			return
		if now < _retry_until:
			_retry_next = now + RETRY_MS
			return
	_retry_until = 0
	guest_closed.emit(why)
