extends SceneTree
## Zustellsicherung (scripts/net/net_sicher.gd) ohne Netz und ohne Wartezeit: zwei Enden, dazwischen eine gedachte
## Leitung mit eigener Uhr, die Pakete verliert, verdoppelt, vertauscht und zeitweise ganz ausfällt. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/net_sicher_test.gd
## Geprüft: Jede Nachricht kommt genau einmal, vollständig und in der Reihenfolge des Absenders an; nach einem
## Ausfall geht es binnen gut einer Sekunde weiter; unsinnige Pakete melden einen Fehler statt Schaden anzurichten.
## Exit-Code 0 = alles bestanden.

const NetSicher = preload("res://scripts/net/net_sicher.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_case("ohne Störung", {"loss": 0.0, "dup": 0.0, "delay": 20, "jitter": 0}, 1)
	_case("5 % Verlust, vertauscht", {"loss": 0.05, "dup": 0.02, "delay": 100, "jitter": 80}, 2)
	_case("15 % Verlust, 800 ms", {"loss": 0.15, "dup": 0.05, "delay": 800, "jitter": 100}, 3)
	_case("40 % Verlust", {"loss": 0.4, "dup": 0.1, "delay": 50, "jitter": 50}, 4)
	_case("10 s Ausfall", {"loss": 0.05, "dup": 0.0, "delay": 100, "jitter": 30, "cut": [2000, 12000]}, 5)
	_case("800 ms, 10 s Ausfall", {"loss": 0.15, "dup": 0.0, "delay": 800, "jitter": 100, "cut": [3000, 13000]}, 6)
	_big()
	_bad()
	# Die Verbindung (net_link.gd) kennt den Transport nur über die Leitung: kein ENet-Aufruf mehr dort.
	var link_src := FileAccess.get_file_as_string("res://scripts/net/net_link.gd")
	for word in ["ENetConnection", "ENetPacketPeer", "peer_disconnect", "TLSOptions"]:
		check(link_src != "" and not (word in link_src), "net_link.gd ohne %s (steckt in net_pipe_enet.gd)" % word)
	print("\nErgebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FEHLER: ", msg)
	return cond


## Beide Richtungen zugleich: a schickt 120 Nachrichten, b 60, verschieden groß, in Schüben.
func _case(name: String, link: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var a := NetSicher.new()
	var b := NetSicher.new()
	var want_b: Array = []  # was b bekommen soll (von a)
	var want_a: Array = []
	var got_b: Array = []
	var got_a: Array = []
	var q: Array = []  # [fällig, an b?, paket]
	var cut: Array = link.get("cut", [0, 0])
	var now := 1000
	var last_progress := now
	var worst_gap := 0  # längste Zeit ohne neue Nachricht NACH einem Ausfall, solange noch etwas fehlt
	var to_send_a := 120
	var to_send_b := 60
	# (Lambdas halten lokale Zahlen als Kopie fest: Uhr und Warteschlange gehen als Argumente hinein.)
	var put := func(to_b: bool, frames: Array, at: int, queue: Array) -> void:
		for f in frames:
			var down: bool = at >= int(cut[0]) and at < int(cut[1])
			if down or rng.randf() < float(link.loss):
				continue
			var n := 2 if rng.randf() < float(link.dup) else 1
			for i in n:
				queue.append([at + int(link.delay) + rng.randi_range(0, int(link.jitter)), to_b, f])
	while now < 200000:
		now += 16
		if to_send_a > 0 and rng.randf() < 0.3:
			var m := _msg(rng, 120 - to_send_a)
			want_b.append(m)
			to_send_a -= 1
			put.call(true, a.sende(m, now), now, q)
		if to_send_b > 0 and rng.randf() < 0.15:
			var m2 := _msg(rng, 1000 + 60 - to_send_b)
			want_a.append(m2)
			to_send_b -= 1
			put.call(false, b.sende(m2, now), now, q)
		var rest: Array = []
		var before := got_a.size() + got_b.size()
		for e in q:
			if int(e[0]) > now:
				rest.append(e)
			elif e[1]:
				got_b.append_array(b.empfange(e[2], now))
			else:
				got_a.append_array(a.empfange(e[2], now))
		q = rest
		put.call(true, a.takt(now), now, q)
		put.call(false, b.takt(now), now, q)
		if got_a.size() + got_b.size() > before:
			last_progress = now
		elif now >= int(cut[1]) and (a.offen() > 0 or b.offen() > 0):
			worst_gap = maxi(worst_gap, now - maxi(last_progress, int(cut[1])))
		if to_send_a == 0 and to_send_b == 0 and a.offen() == 0 and b.offen() == 0 and q.is_empty():
			break
	check(a.fehler == "" and b.fehler == "", "%s: kein Fehler (%s / %s)" % [name, a.fehler, b.fehler])
	check(got_b == want_b, "%s: b bekam %d von %d Nachrichten, genau einmal und in Reihenfolge" % [name, got_b.size(), want_b.size()])
	check(got_a == want_a, "%s: a bekam %d von %d Nachrichten, genau einmal und in Reihenfolge" % [name, got_a.size(), want_a.size()])
	check(a.offen() == 0 and b.offen() == 0, "%s: alles quittiert" % name)
	# Nach dem Ausfall: eine Wiederholung (höchstens 1 s) plus Laufzeit hin, bei Verlust ein paar Versuche mehr.
	var limit: int = 1000 + 2 * (int(link.delay) + int(link.jitter)) + (8000 if float(link.loss) >= 0.3 else (3000 if float(link.loss) >= 0.15 else 1000))
	check(worst_gap <= limit, "%s: längste Stille mit offenen Nachrichten %d ms (Grenze %d)" % [name, worst_gap, limit])
	print("%s: %d ms, %d Wiederholungen, %d doppelte verworfen, längste Stille %d ms" % [name, now - 1000, a.wiederholt + b.wiederholt, a.doppelt + b.doppelt, worst_gap])


static func _msg(rng: RandomNumberGenerator, n: int) -> PackedByteArray:
	var size: int = [1, 40, 300, 999, 1000, 1001, 2500, 9000][rng.randi_range(0, 7)]
	var m := PackedByteArray()
	m.resize(size)
	for i in size:
		m[i] = (n * 31 + i * 7) & 0xFF
	return m


## Ein Spielstand (300 KB) bei Verlust: kommt ganz an, das Fenster begrenzt, was gleichzeitig unterwegs ist.
func _big() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var a := NetSicher.new()
	var b := NetSicher.new(512 * 1024)
	var m := PackedByteArray()
	m.resize(300 * 1024)
	for i in m.size():
		m[i] = (i * 13) & 0xFF
	var now := 1000
	var q: Array = []
	var got: Array = []
	var first: Array = a.sende(m, now)
	check(first.size() == NetSicher.FENSTER, "großer Spielstand: nur ein Fenster (%d Teile) geht sofort hinaus" % first.size())
	for f in first:
		q.append([now + 50, true, f])
	while now < 120000 and got.is_empty():
		now += 16
		var rest: Array = []
		for e in q:
			if int(e[0]) > now:
				rest.append(e)
			elif e[1]:
				got.append_array(b.empfange(e[2], now))
			else:
				a.empfange(e[2], now)
		q = rest
		for f in a.takt(now):
			if rng.randf() >= 0.1:
				q.append([now + 50, true, f])
		for f in b.takt(now):
			if rng.randf() >= 0.1:
				q.append([now + 50, false, f])
	check(got.size() == 1 and got[0] == m, "großer Spielstand kommt bei 10 %% Verlust ganz an (%d ms)" % (now - 1000))


## Unsinnige und böswillige Pakete: Fehler melden, nichts ausliefern, nicht abstürzen.
func _bad() -> void:
	var r := NetSicher.new(2000)
	check(r.empfange(PackedByteArray(), 1).is_empty() and r.fehler == "", "leeres Paket wird übergangen")
	r.empfange(PackedByteArray([0x55, 1, 2, 3]), 1)
	check(r.fehler != "", "unbekannte Art meldet einen Fehler")
	r = NetSicher.new(2000)
	r.empfange(PackedByteArray([NetSicher.Art.TEIL, 0, 0]), 1)
	check(r.fehler != "", "zu kurzes Teil meldet einen Fehler")
	r = NetSicher.new(2000)
	var q := PackedByteArray()
	q.resize(NetSicher.KOPF_QUITTUNG)
	q[0] = NetSicher.Art.QUITTUNG
	q.encode_u32(1, 5)
	r.empfange(q, 1)
	check(r.fehler != "", "Quittung für nie gesendete Teile meldet einen Fehler")
	# Lebenszeichen: Ohne Nachrichten geht jede Sekunde eine Quittung hinaus; kommt nichts an, wächst die Stille.
	var x := NetSicher.new()
	var y := NetSicher.new()
	var frames := 0
	for t in range(1000, 11000, 16):
		for f in x.takt(t):
			frames += 1
			y.empfange(f, t)
		y.takt(t)
	check(frames >= 9 and frames <= 11, "Lebenszeichen: %d Pakete in 10 s Ruhe" % frames)
	check(y.still(11000) <= NetSicher.LEBENSZEICHEN_MS + 32, "wer Lebenszeichen bekommt, ist nicht still (%d ms)" % y.still(11000))
	check(x.still(11000) >= 9900, "wer nichts bekommt, ist still (%d ms)" % x.still(11000))
	# Zu große Nachricht: drei volle Teile ohne Ende bei einer Grenze von 2000 Bytes.
	r = NetSicher.new(2000)
	var s := NetSicher.new()
	var big := PackedByteArray()
	big.resize(5000)
	var out: Array = []
	for f in s.sende(big, 1):
		out.append_array(r.empfange(f, 1))
	check(out.is_empty() and r.fehler != "", "zu große Nachricht wird abgelehnt")
	# Dasselbe Teil hundertmal: genau eine Nachricht.
	r = NetSicher.new(2000)
	s = NetSicher.new()
	var one: PackedByteArray = s.sende(PackedByteArray([1, 2, 3]), 1)[0]
	var n := 0
	for i in 100:
		n += r.empfange(one, 1).size()
	check(n == 1 and r.doppelt == 99, "hundertfach wiederholtes Teil ergibt genau eine Nachricht")
	# Weit voraus liegende Nummer: wird verworfen, kein Speicher belegt.
	r = NetSicher.new(2000)
	var far := one.duplicate()
	far.encode_u32(1, 5000000)
	check(r.empfange(far, 1).is_empty() and r.fehler == "", "Teil weit voraus wird verworfen")
