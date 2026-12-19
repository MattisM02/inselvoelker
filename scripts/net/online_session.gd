extends Node
## Eine Online-Sitzung von der Lobby bis zum Ende: Host (mit Portfreigabe und Einladungscode) oder Gast.
## Hängt unter dem Hauptprogramm und überdauert den Wechsel zwischen Lobby und Partie.
## Erreichbarkeit des Hosts: zuerst automatische Portfreigabe (UPnP). Klappt sie nicht, wird nur noch die
## öffentliche Adresse erfragt (STUN, eine einzelne Anfrage ohne Spieldaten), damit der Code nach einer
## Freigabe von Hand trotzdem stimmt. Im selben Netz geht immer der zweite Code. Siehe docs/online.md.

const NetCode = preload("res://scripts/net/net_code.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")

## Code oder Erreichbarkeit haben sich geändert (Tafel in der Lobby neu zeichnen).
signal status_changed
## Gast: Verbindung steht und der erste Stand der Lobby ist da.
signal guest_ready
## Gast: Verbindung gescheitert oder beendet.
signal guest_closed(why: String)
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

## Portfreigabe und Adressabfrage überhaupt versuchen (Tests: aus).
static var internet_enabled := true
## Adresse, an die der Host bindet ("*" = alle; Tests: "127.0.0.1").
static var bind_address := "*"

var role := ""
var host: NetHost = null
var client: NetClient = null
var port := 0
var secret := PackedByteArray()
var lan_ip := ""
var public_ip := ""
var reach := Reach.LAN_ONLY
## Letzter Stand der Lobby vom Host (Gast).
var lobby_state := {}
var _lobby = null
var _lobby_dirty := false
var _lobby_sent := ""
var _thread: Thread = null
var _mapped := false
var _got_lobby := false
var _screen = null
var _in_game := false
var _retry_until := 0
var _retry_next := 0


func _process(_delta: float) -> void:
	poll()


func poll() -> void:
	if host != null:
		host.poll()
		if _lobby_dirty and is_instance_valid(_lobby) and host.state == "lobby":
			_lobby_dirty = false
			var st: Dictionary = _lobby.net_state()
			st["t"] = "lobby"
			var key := JSON.stringify(st)
			if key != _lobby_sent:
				_lobby_sent = key
				host.broadcast(st)
	if client != null:
		client.poll()
		if _retry_until > 0 and _retry_next > 0 and Time.get_ticks_msec() >= _retry_next:
			_retry_next = 0
			if client.rejoin() != "":
				_retry_next = Time.get_ticks_msec() + RETRY_MS


func _exit_tree() -> void:
	close()


func is_open() -> bool:
	return role != ""


func close() -> void:
	if client != null:
		client.close()
		client = null
	if host != null:
		host.close()
		host = null
	_join_thread()
	if _mapped and port > 0:
		# Freigabe im Router wieder entfernen (kurz, im Hintergrund).
		_mapped = false
		_thread = Thread.new()
		_thread.start(_upnp_remove.bind(port))
		_join_thread()
	role = ""
	_lobby = null
	_screen = null
	_in_game = false
	_retry_until = 0
	lobby_state = {}


func _join_thread() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


# --- Host -------------------------------------------------------------------------

## Lobby als Host öffnen. Liefert OK oder einen Fehler (kein Port frei).
func start_host() -> int:
	close()
	secret = NetCode.new_secret()
	host = NetHost.new()
	var err := ERR_CANT_CREATE
	for k in PORT_TRIES:
		port = NetCode.DEFAULT_PORT + k
		err = host.start(port, secret, bind_address)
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
	host.guest_lobby.connect(_on_guest_lobby)
	lan_ip = local_ip() if bind_address == "*" else bind_address
	public_ip = ""
	reach = Reach.LAN_ONLY
	if internet_enabled and bind_address == "*":
		reach = Reach.TRYING
		_thread = Thread.new()
		_thread.start(_find_route.bind(port))
	status_changed.emit()
	return OK


## Code für Mitspieler im selben Netz.
func code_lan() -> String:
	return NetCode.encode(lan_ip, port, secret) if role == "host" and lan_ip != "" else ""


## Code für Mitspieler über das Internet ("" = noch keine öffentliche Adresse bekannt).
func code_public() -> String:
	return NetCode.encode(public_ip, port, secret) if role == "host" and public_ip != "" and public_ip != lan_ip else ""


## Der Code, den man weitergibt: über das Internet, wenn möglich, sonst der für dasselbe Netz.
func best_code() -> String:
	var c := code_public()
	return c if c != "" and reach != Reach.LAN_ONLY else code_lan()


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


func _upnp_remove(p: int) -> void:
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


## Lobby anschließen: Gäste sitzen als eigene Plätze dabei.
func attach_lobby(lobby) -> void:
	_lobby = lobby
	if role == "host":
		lobby.net_role = "host"
		for gid in host.guests:
			if host.is_online(gid) and not lobby.net_add(gid, str(host.guests[gid].name)):
				host.kick(gid, "Die Lobby ist voll.")
		lobby.net_changed.connect(func(): _lobby_dirty = true)
		_lobby_sent = ""
		_lobby_dirty = true
	elif role == "guest":
		lobby.net_role = "guest"
		lobby.net_gid = client.gid
		lobby.net_send = client.send_lobby
		lobby.net_apply(lobby_state)


func _on_guest_joined(gid: int) -> void:
	if is_instance_valid(_lobby) and host.state == "lobby":
		if not _lobby.net_add(gid, str(host.guests[gid].name)):
			host.kick(gid, "Die Lobby ist voll.")
			return
		_lobby_sent = ""
		_lobby_dirty = true


func _on_guest_left(gid: int, _why: String) -> void:
	if is_instance_valid(_lobby) and host.state == "lobby":
		_lobby.net_remove(gid)
	var seat := _game_seat(gid)
	if seat >= 0:
		# Mitten in der Partie: Der Platz bleibt reserviert, bis dahin spielt der Computer.
		host.send_note("%s ist getrennt – der Computer übernimmt." % _screen.game.players[seat].short_name())
		_screen.net_away(seat)


func _on_guest_back(gid: int) -> void:
	_lobby_sent = ""
	_lobby_dirty = true
	var seat := _game_seat(gid)
	if seat >= 0:
		host.send_note("%s ist wieder da." % _screen.game.players[seat].short_name())
		_screen.net_back(seat)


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
	for k in ["board", "speed", "hold_to_show"]:
		if options.has(k):
			opts[k] = options[k]
	_lobby = null
	_screen = screen
	host.gate = screen.net_gate
	host.apply_fn = screen.net_apply
	host.recap_fn = screen.recap_data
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
	client = NetClient.new()
	client.auto_apply = false
	var err := client.join(code, player_name)
	if err != "":
		client = null
		return err
	role = "guest"
	_got_lobby = false
	client.lobby.connect(_on_lobby)
	client.closed.connect(_on_client_closed)
	client.started.connect(_on_client_started)
	client.ended.connect(func(_note: String): _in_game = false)
	return ""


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
	if _in_game and why in [NetLink.WHY_CLOSED, NetLink.WHY_UNREACHABLE, NetLink.WHY_BUSY]:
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
