extends SceneTree
## Tests des Lochstanzens (scripts/net/net_punch.gd) in einem nachgebauten Internet (tests/sim_net.gd):
## Heimrouter aller üblichen Arten, Anschlüsse hinter dem Netz des Anbieters, IPv6, gleiches WLAN.
## Geprüft wird, bei welchen Paarungen die Verbindung zustande kommt – und dass sie ohne den Schlüssel aus
## dem Einladungscode nie zustande kommt. Zeit läuft künstlich, nichts berührt das echte Netz. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/punch_test.gd

const SimNet = preload("res://tests/sim_net.gd")
const NetPunch = preload("res://scripts/net/net_punch.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const NetMeet = preload("res://scripts/net/net_meet.gd")
const NetCode = preload("res://scripts/net/net_code.gd")

var passed := 0
var failed := 0


const ErrorGuard = preload("res://tests/error_guard.gd")


func _initialize() -> void:
	ErrorGuard.install()
	for t in ["test_code", "test_meet", "test_stun", "test_matrix", "test_same_lan", "test_carrier", "test_ipv6",
			"test_no_stun", "test_wrong_key", "test_late_reply"]:
		var before := failed
		call(t)
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	print("PUNCH_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


func _stun4() -> Array:
	return [[SimNet.STUN_A, SimNet.STUN_PORT], [SimNet.STUN_B, SimNet.STUN_PORT]]


## Ein Heimanschluss: Rechner hinter einem Router der Art kind ("open" = direkt im Internet).
func _home(net: SimNet, kind: String, n: int) -> SimNet.Wire:
	if kind == "open":
		return net.wire(null, "203.0.113.%d" % (10 + n))
	return net.wire(net.nat(kind, "203.0.113.%d" % (10 + n)), "192.168.178.%d" % (20 + n))


## Ganzer Versuch zwischen zwei Anschlüssen. opt: stun, key_g (falscher Schlüssel beim Gast), delay (ms bis
## die Adressen der anderen Seite ankommen). Liefert {up, host, guest, ms}.
func _run(net: SimNet, wh: SimNet.Wire, wg: SimNet.Wire, opt := {}) -> Dictionary:
	var keys := NetMeet.keys(Crypto.new().generate_random_bytes(32))
	var stun: Array = opt.get("stun", _stun4())
	var host := NetPunch.new()
	host.setup(wh, keys.probe, "ab".repeat(16), true)
	var guest := NetPunch.new()
	guest.setup(wg, opt.get("key_g", keys.probe), "ab".repeat(16), false)
	var now := 1000
	guest.gather(stun, [wg.ip], now)
	var host_started := false
	var told_guest := -1
	var told := false
	while now < 30000:
		now += 20
		net.step()
		host.poll(now)
		guest.poll(now)
		# Treffpunkt: Der Gast meldet seine Adressen, der Host sammelt seine und antwortet (mit Verzögerung).
		if not host_started and guest.state == "wait":
			host_started = true
			host.gather(stun, [wh.ip], now)
		if host_started and told_guest < 0 and host.state == "wait":
			host.set_remote(guest.local, now)
			told_guest = now + int(opt.get("delay", 300))
		if told_guest > 0 and not told and now >= told_guest:
			told = true
			guest.set_remote(host.local, now)
		if (host.is_up() and guest.is_up()) or (host.is_over() and guest.is_over()):
			break
	return {"up": host.is_up() and guest.is_up(), "host": host, "guest": guest, "ms": now - 1000}


func test_code() -> void:
	var code := NetCode.new_code()
	var d: Dictionary = NetCode.decode(NetCode.pretty(code).to_lower().replace("-", " "))
	check(d.ok and d.short and d.code == code, "kurzer Code wird gelesen (klein, mit Leerzeichen)")
	var long_d: Dictionary = NetCode.decode(NetCode.encode("192.168.1.5", 24680, code))
	check(long_d.ok and not long_d.short and long_d.ip == "192.168.1.5" and long_d.code == code, "der lange Code gilt weiter")
	check(not NetCode.decode("ABCD").ok and not NetCode.decode(code + "A").ok, "falsche Länge: ungültig")


func test_meet() -> void:
	var code := "K7P2QX"
	var k := NetMeet.keys(NetMeet.room_master(code))
	var k2 := NetMeet.keys(NetMeet.room_master("ABC2QX"))
	check(str(k.topic).length() == 42 and k.topic != k2.topic, "Name des Treffpunkts folgt aus dem Code")
	eq(NetMeet.keys(NetMeet.room_master("K7PZZZ")).topic, k.topic, "Treffpunkt: nur die ersten drei Zeichen")
	# Austausch am Treffpunkt: Gast ruft mit seinem Wert, Host antwortet mit Wert und verschlüsselten Adressen.
	var n := "0123456789abcdef0123456789abcdef"
	var g = NetPake.new(code, n.hex_decode())
	var hello := NetMeet.seal(k, false, {"n": n, "y": PackedByteArray(g.public).hex_encode()})
	var got := NetMeet.open(k, false, NetMeet.from_text(NetMeet.to_text(hello)))
	eq(got.get("y", ""), PackedByteArray(g.public).hex_encode(), "Host liest den Ruf")
	var h = NetPake.new(code, n.hex_decode())
	var hk := NetMeet.keys(h.shared(str(got.y).hex_decode(), false))
	var msg := {"n": n, "c": ["203.0.113.7:40001", "[2001:db8::7]:40001"], "d": ""}
	var inner := NetMeet.seal(hk, true, msg)
	var reply := NetMeet.seal(k, true, {"n": n, "y": PackedByteArray(h.public).hex_encode(), "s": NetMeet.to_text(inner)})
	var text := NetMeet.to_text(reply)
	check(not text.contains("203.0.113.7") and not reply.get_string_from_ascii().contains("203.0"), "Adressen stehen nicht lesbar in der Nachricht")
	var outer := NetMeet.open(k, true, reply)
	var gk := NetMeet.keys(g.shared(str(outer.y).hex_decode(), true))
	eq(NetMeet.open(gk, true, NetMeet.from_text(str(outer.s))).get("c"), msg.c, "der Gast liest die Adressen des Hosts")
	# Wer nur den Treffpunkt kennt (oder einen falschen Code), liest die Hülle, aber keine Adresse.
	var w = NetPake.new("K7PZZZ", n.hex_decode())
	var wk := NetMeet.keys(w.shared(str(outer.y).hex_decode(), true))
	check(NetMeet.open(wk, true, NetMeet.from_text(str(outer.s))).is_empty(), "falscher Code: Adressen bleiben verschlossen")
	check(NetMeet.open(k2, false, hello).is_empty(), "anderer Treffpunkt: Nachricht wird verworfen")
	check(NetMeet.open(k, true, hello).is_empty(), "Nachricht des Gastes gilt nicht als Antwort des Hosts")
	var bent := hello.duplicate()
	bent[20] ^= 1
	check(NetMeet.open(k, false, bent).is_empty(), "veränderte Nachricht wird verworfen")
	check(NetMeet.open(k, false, PackedByteArray([1, 2, 3])).is_empty() and NetMeet.from_text("<html>").is_empty(), "Müll wird verworfen")
	for bad in [{"n": "kurz", "c": []}, {"n": n, "c": ["keine adresse"]}, {"n": n, "c": ["255.255.255.255:9"]},
			{"n": n, "c": ["1.2.3.4:0"]}, {"n": n, "y": "zz"}, {"n": n, "s": "kurz"}, {"n": n, "x": 1},
			{"n": n, "c": ["1.2.3.4:5"].duplicate().map(func(_x): return 5)}]:
		check(NetMeet.open(k, false, NetMeet.seal(k, false, bad)).is_empty(), "verformte Nachricht wird verworfen: %s" % str(bad))
	var many: Array = []
	for i in 13:
		many.append("10.0.0.%d:5000" % (i + 1))
	check(NetMeet.open(k, false, NetMeet.seal(k, false, {"n": n, "c": many})).is_empty(), "zu viele Adressen: verworfen")
	eq(NetMeet.parse_addr("[2001:db8::7]:40001"), ["2001:db8::7", 40001], "IPv6-Adresse wird gelesen")


func test_stun() -> void:
	var head := PackedByteArray([1, 1, 0, 12, 0x21, 0x12, 0xA4, 0x42, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
	var v4 := head.duplicate()
	v4.append_array(PackedByteArray([0, 0x20, 0, 8, 0, 1, 0xD4 ^ 0x21, 0x31 ^ 0x12, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 7 ^ 0x42]))
	eq(NetPunch.stun_mapped(v4), "203.0.113.7:54321", "Adresse und Port aus der STUN-Antwort")
	var plain := head.duplicate()
	plain.append_array(PackedByteArray([0, 1, 0, 8, 0, 1, 0xD4, 0x31, 203, 0, 113, 7]))
	eq(NetPunch.stun_mapped(plain), "203.0.113.7:54321", "auch in der alten Form (MAPPED-ADDRESS)")
	eq(NetPunch.stun_mapped(head), "", "Antwort ohne Adresse")
	eq(NetPunch.stun_mapped(v4.slice(0, 27)), "", "abgeschnittene Antwort")


## Alle Paarungen von Routern: Es klappt immer, außer wenn eine Seite je Ziel andere Ports vergibt ("sym")
## und die andere nur genau bekannte Absender hereinlässt ("port" oder ebenfalls "sym").
func test_matrix() -> void:
	var kinds := ["open", "full", "addr", "port", "sym"]
	for a in kinds:
		for b in kinds:
			var net := SimNet.new()
			var r := _run(net, _home(net, a, 1), _home(net, b, 2))
			var strict := ["port", "sym"]
			var want: bool = not ((a == "sym" and b in strict) or (b == "sym" and a in strict))
			eq(r.up, want, "Host hinter „%s“, Gast hinter „%s“" % [a, b])
			if r.up:
				check(r.ms < 3000, "„%s“/„%s“: Verbindung steht schnell (%d ms)" % [a, b, r.ms])
			if a == "sym":
				check(r.host.symmetric, "Host erkennt: Router vergibt je Ziel andere Ports")


## Zwei Rechner hinter demselben Router, der Pakete an die eigene Außenadresse nicht zurückleitet:
## Es klappt über die Adressen im eigenen Netz.
func test_same_lan() -> void:
	var net := SimNet.new()
	var router := net.nat("port", "203.0.113.50")
	var r := _run(net, net.wire(router, "192.168.178.20"), net.wire(router, "192.168.178.21"))
	check(r.up, "gleiches WLAN: Verbindung steht")
	eq(r.guest.peer_ip, "192.168.178.20", "über die Adresse im eigenen Netz")


## Anschluss hinter dem Netz des Anbieters (zwei Router hintereinander, z. B. Kabel oder Mobilfunk).
func test_carrier() -> void:
	var net := SimNet.new()
	var carrier := net.nat("full", "198.51.100.77")
	var home := net.nat("port", "100.64.3.9", carrier)
	check(_run(net, net.wire(home, "192.168.0.5"), _home(net, "port", 2)).up, "Host hinter Anbieter-NAT (offen) und Heimrouter: klappt")
	net = SimNet.new()
	carrier = net.nat("sym", "198.51.100.77")
	home = net.nat("port", "100.64.3.9", carrier)
	check(not _run(net, _home(net, "port", 2), net.wire(home, "192.168.0.5")).up, "Gast hinter strengem Anbieter-NAT, Host hinter üblichem Router: klappt nicht")
	check(_run(net, _home(net, "full", 3), net.wire(home, "192.168.0.6")).up, "derselbe Gast zu einem offenen Host: klappt")


## Beide haben IPv6: Es klappt auch dann, wenn es über IPv4 nicht ginge.
func test_ipv6() -> void:
	var net := SimNet.new()
	var stun := _stun4()
	stun.append([SimNet.n6(SimNet.STUN6), SimNet.STUN_PORT])
	var wh := net.wire(net.nat("sym", "203.0.113.60"), "192.168.1.2", "2001:db8:1::2")
	var wg := net.wire(net.nat("sym", "203.0.113.61"), "192.168.1.2", "2001:db8:2::2")
	var r := _run(net, wh, wg, {"stun": stun})
	check(r.up, "zweimal strenger Router, aber beide mit IPv6: Verbindung steht")
	check(str(r.guest.peer_ip).contains(":"), "über IPv6")
	net = SimNet.new()
	wh = net.wire(net.nat("sym", "203.0.113.60"), "192.168.1.2", "2001:db8:1::2")
	wg = net.wire(net.nat("sym", "203.0.113.61"), "192.168.1.2")
	check(not _run(net, wh, wg, {"stun": stun}).up, "nur eine Seite mit IPv6: hilft nicht")


## Ohne Internet (kein STUN-Server antwortet): Im eigenen Netz geht es trotzdem.
func test_no_stun() -> void:
	var net := SimNet.new()
	var router := net.nat("port", "203.0.113.50")
	var r := _run(net, net.wire(router, "192.168.178.20"), net.wire(router, "192.168.178.21"), {"stun": [["192.0.2.1", 3478]]})
	check(r.up, "STUN-Server schweigt: gleiches WLAN klappt")
	net = SimNet.new()
	router = net.nat("port", "203.0.113.50")
	check(_run(net, net.wire(router, "192.168.178.20"), net.wire(router, "192.168.178.21"), {"stun": []}).up, "ganz ohne STUN-Server: gleiches WLAN klappt")


## Wer den Code nicht hat, bekommt keine Antwort und keine Verbindung.
func test_wrong_key() -> void:
	var net := SimNet.new()
	var other := NetMeet.keys(Crypto.new().generate_random_bytes(32))
	var wh := _home(net, "open", 1)
	var wg := _home(net, "open", 2)
	var r := _run(net, wh, wg, {"key_g": other.probe})
	check(not r.up and not r.host.is_up() and not r.guest.is_up(), "falscher Schlüssel: keine Verbindung")
	eq(r.guest.state, "failed", "der Versuch endet von selbst")
	# Fremde Pakete an einen wartenden Host: keine einzige Antwort.
	net = SimNet.new()
	wh = _home(net, "open", 1)
	var stranger := _home(net, "open", 2)
	var keys := NetMeet.keys(Crypto.new().generate_random_bytes(32))
	var host := NetPunch.new()
	host.setup(wh, keys.probe, "cd".repeat(16), true)
	host.gather([], [wh.ip], 1000)
	host.set_remote(["203.0.113.99:1"], 1000)
	var junk := "IVP1".to_ascii_buffer()
	junk.append_array(PackedByteArray([1, 0]))
	junk.append_array(Crypto.new().generate_random_bytes(24))
	for i in 50:
		stranger.send(wh.ip, wh.port, junk)
		stranger.send(wh.ip, wh.port, Crypto.new().generate_random_bytes(40))
		net.step()
		host.poll(1000 + i * 20)
		net.step()
	eq(stranger.poll().size(), 0, "ein Fremder bekommt vom Host keine Antwort")
	check(not host.is_up(), "und keine Verbindung")


## Die Antwort des Hosts kommt spät beim Gast an (langsamer Treffpunkt): Es klappt trotzdem.
func test_late_reply() -> void:
	var net := SimNet.new()
	var r := _run(net, _home(net, "port", 1), _home(net, "port", 2), {"delay": 6000})
	check(r.up, "Antwort nach 6 Sekunden: Verbindung steht")
