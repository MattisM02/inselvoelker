extends RefCounted
## Leitung des Online-Spiels über ENet mit DTLS (verschlüsseltes UDP): alles, was ENet-eigen ist, steckt hier.
## NetLink kennt von der Leitung nur diese Schnittstelle; eine andere Leitung (WebRTC, Relay) bietet dieselbe:
##   listen(port, bind) / connect_to(ip, port)   öffnen (Host / Gast)
##   next_event() -> [Ereignis, Ende, Daten]     EV_CONNECT, EV_DISCONNECT (Daten = Zahl der Gegenseite), EV_RECEIVE
##   send(ende, paket)                           ein Paket OHNE Zustellgarantie und ohne Reihenfolge
##   drop(ende, later, code)                     Ende trennen (later: erst Wartendes hinausschicken)
##   address(ende), flush(), close(), is_open()
## Ein „Ende“ ist die Gegenseite einer Verbindung (hier ein ENetPacketPeer); NetLink reicht es nur durch.
## Zustellung (Nummern, Quittungen, Wiederholungen) macht net_sicher.gd darüber, nicht ENet.

const NetTransport = preload("res://scripts/net/net_transport.gd")

enum { EV_NONE, EV_CONNECT, EV_DISCONNECT, EV_RECEIVE }

## Pakete gehen ohne Garantie und ohne Reihenfolge hinaus.
const ROH := ENetPacketPeer.FLAG_UNSEQUENCED
## Zeitablauf von ENet selbst (Grenze für Wiederholungen, mindestens, höchstens; ms): weit über den Grenzen des
## Spiels. ENet schickt seine Lebenszeichen mit Zustellgarantie und verdoppelter Wartezeit; nach einem Ausfall von
## 10 s trennte es deshalb kurz NACH der Rückkehr der Leitung. Ob die Gegenseite noch da ist, misst die
## Zustellsicherung (NetSicher.still, NetLink.GUEST_/HOST_TIMEOUT_MAX_MS).
const TIMEOUT_LIMIT := 256
const TIMEOUT_MS := 60000
## ENet-Drossel (Abstand ms, schneller, langsamer): ENet verkleinert nach Laufzeitsprüngen (jede Wiederholung bei
## Paketverlust ist einer) das Sendefenster und lässt Pakete ohne Garantie dann fallen. Das Spiel schickt nur wenige
## kleine Nachrichten, es gibt nichts zu stauen: nie langsamer werden (tests/net_lag_test.gd).
const THROTTLE_INTERVAL_MS := 5000
const THROTTLE_ACCEL := 2
const THROTTLE_DECEL := 0
## So lange wird eine geschlossene Verbindung noch bedient, bevor destroy() das DTLS-Ende schickt (_retire).
const DYING_MS := 500

## Geschlossene Verbindungen, die noch bedient werden: {conn, until (ms), port}.
static var _dying: Array = []

var _conn: ENetConnection
## Host: belegter Port (für _retire).
var _port := 0


func is_open() -> bool:
	return _conn != null


## Host: auf port lauschen. Liefert OK oder einen Fehler (ERR_ALREADY_IN_USE: Port belegt).
func listen(port: int, bind: String, max_ends: int) -> int:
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
	var err := _conn.create_host_bound(bind, port, max_ends, 1)
	if err == OK:
		err = _conn.dtls_server_setup(TLSOptions.server(NetTransport.key(), NetTransport.cert()))
	if err != OK:
		_conn = null
		return err
	_port = port
	return OK


## Gast: verbinden. Liefert das Ende (den Host) oder null; ob es klappt, meldet EV_CONNECT / EV_DISCONNECT.
func connect_to(ip: String, port: int):
	close()
	# Das Transport-Zertifikat ist für alle gleich (net_transport.gd): DTLS verschlüsselt den Datenstrom,
	# Echtheit und Vertraulichkeit gegenüber dem richtigen Host sichert der Schlüsselaustausch mit dem Code.
	_conn = ENetConnection.new()
	var err := _conn.create_host(1, 1)
	if err == OK:
		err = _conn.dtls_client_setup("inselvoelker", TLSOptions.client_unsafe(NetTransport.cert()))
	if err != OK:
		_conn = null
		return null
	var end: ENetPacketPeer = _conn.connect_to_host(ip, port, 1)
	if end == null:
		_conn.destroy()
		_conn = null
	return end


## Nächstes Ereignis: [EV_*, Ende, Daten]. EV_NONE, wenn nichts ansteht (oder die Leitung zu ist).
func next_event() -> Array:
	if _conn == null:
		return [EV_NONE, null, null]
	var ev: Array = _conn.service(0)
	match ev[0]:
		ENetConnection.EVENT_CONNECT:
			var end: ENetPacketPeer = ev[1]
			end.set_timeout(TIMEOUT_LIMIT, TIMEOUT_MS, TIMEOUT_MS)
			end.throttle_configure(THROTTLE_INTERVAL_MS, THROTTLE_ACCEL, THROTTLE_DECEL)
			return [EV_CONNECT, end, null]
		ENetConnection.EVENT_DISCONNECT:
			return [EV_DISCONNECT, ev[1], int(ev[2])]
		ENetConnection.EVENT_RECEIVE:
			return [EV_RECEIVE, ev[1], ev[1].get_packet()]
	return [EV_NONE, null, null]


## Ein Paket ohne Zustellgarantie.
func send(end, packet: PackedByteArray) -> bool:
	return end.send(0, packet, ROH) == OK


## Gibt es auf dieser Leitung Gegenseiten mit Protokoll 3 (nur ENet)? Eine andere Leitung überschreibt das mit false;
## der Gast schickt dann keine Anmeldung im alten Format.
func has_legacy() -> bool:
	return true


## Nur ENet: ein Paket MIT Zustellgarantie von ENet, außerhalb der Zustellsicherung. Einziger Zweck: die Anmeldung
## und ihre Absage im Format von Protokoll 3, damit alte und neue Versionen einander „verschiedene Versionen“ sagen.
func send_legacy(end, packet: PackedByteArray) -> void:
	end.send(0, packet, ENetPacketPeer.FLAG_RELIABLE)


## Ende trennen: sofort, oder (later) nachdem Wartendes hinausgegangen ist. code bekommt die Gegenseite mit.
func drop(end, later := false, code := 0) -> void:
	if later:
		end.peer_disconnect_later(code)
	else:
		end.peer_disconnect_now(code)


func connected(end) -> bool:
	return end != null and end.get_state() != ENetPacketPeer.STATE_DISCONNECTED


func address(end) -> String:
	return end.get_remote_address()


## Was wartet, jetzt hinausschicken.
func flush() -> void:
	if _conn != null:
		_conn.flush()


## Leitung schließen. Die Enden sind vorher zu trennen (drop).
func close() -> void:
	if _conn != null:
		_conn.flush()
		_retire(_conn, _port)
	_conn = null
	_port = 0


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
## (all) zerstören. port > 0: nur die, die diesen Port belegen (listen braucht ihn sofort wieder).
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
