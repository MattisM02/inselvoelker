extends SceneTree
## Tests des Archipels online (Regelkern über die Leitung, ohne Bildschirm). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/archipel_net_test.gd
## Host und Gast laufen im selben Prozess über echte, verschlüsselte Verbindungen auf 127.0.0.1. Den Platz des
## Gastes spielt ein Computer über den Spiegel des Gastes: Jede seiner Aktionen geht als Wunsch an den Host.
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ANetDesk = preload("res://scripts/archipel/a_net_desk.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PORT := 24761

var passed := 0
var failed := 0
var _port := PORT


const ErrorGuard = preload("res://tests/error_guard.gd")


func _initialize() -> void:
	ErrorGuard.install()
	for t in ["test_actions", "test_state", "test_fog", "test_bad_input", "test_desk", "test_full_game", "test_reconnect"]:
		var before := failed
		call(t)
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	print("ARCHIPEL_NET_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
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


## Ereignis abwarten; die Grenze ist nur die Notbremse (Schlüsselaustausch beider Seiten im selben Prozess,
## unter Last mit anderen Tests mehrere Sekunden; siehe net_test.gd).
func _pump(nodes: Array, cond: Callable, ms := 30000) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		for n in nodes:
			n.poll()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


func _new_game(seed_value: int, count := 4) -> AGame:
	var g := AGame.new()
	var err := g.setup(AGame.load_config(), P4.slice(0, count), seed_value, ["Anna", "Ben", "Cleo", "Dora"].slice(0, count))
	eq(err, "", "Partie angelegt")
	return g


## Nächster freier Port: belegte (paralleler Testlauf, anderes Programm) still überspringen.
static func _free_port_after(p: int) -> int:
	while true:
		p += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(p, "127.0.0.1") == OK:
			probe.close()
			return p
	return p


## Host mit echter Partie, ein Gast auf Platz seat. bots: Plätze, die am Handelstisch ein Computer beantwortet.
func _session(seat: int, seed_value := 11, count := 4) -> Dictionary:
	_port = _free_port_after(_port)
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(_port, secret, "127.0.0.1"), OK, "Host gestartet")
	var client := NetClient.new()
	client.pump = func():
		host.poll()
		client.poll()
	eq(client.join(NetCode.encode("127.0.0.1", _port, secret), "Anna"), "", "Gast verbindet sich")
	check(_pump([host, client], func(): return client.is_up()), "Gast ist in der Lobby")
	var g := _new_game(seed_value, count)
	var kit := NetArchipel.new(g)
	var desk := ANetDesk.new(g)
	var hbot := ABot.new(seed_value + 1)
	var s := {"host": host, "client": client, "game": g, "kit": kit, "desk": desk, "seat": seat, "hbot": hbot, "bots": [], "leak": false,
		"requests": 0, "secret": secret}
	desk.is_bot = func(p: int) -> bool: return s.bots.has(p)
	desk.bot_of = func(): return hbot
	kit.desk = desk
	host.kit = kit
	var seats: Array = []
	for i in count:
		seats.append({"people": P4[i], "bot": i != seat, "level": ""})
	var gid: int = host.guests.keys()[0] if not host.guests.is_empty() else -1
	s["gid"] = gid
	host.begin_game(g, {gid: seat}, {"seats": seats, "options": {"mode": "archipel"}})
	check(_pump([host, client], func(): return client.game != null), "Gast hat die Partie")
	eq(client.kind, "archipel", "Gast weiß: Archipel")
	return s


## Stimmt alles, was der Gast sehen darf, mit dem Host überein?
func _same(g: AGame, m) -> String:
	for n in NetArchipel.fields():
		if NetArchipel.plain(g.get(n)) != NetArchipel.plain(m.get(n)):
			return n
	return ""


## Kennt der Gast etwas, das im Nebel liegt? (Gelände, Zahl oder den Handelshafen vor seiner Entdeckung.)
func _leaks(g: AGame, m) -> bool:
	for hi in g.board.hexes.size():
		var h: Dictionary = g.board.hexes[hi]
		var mh: Dictionary = m.board.hexes[hi]
		if not h.land:
			continue
		if g.visible.has(hi):
			if str(mh.terrain) != str(h.terrain) or int(mh.number) != int(h.number):
				return true
		elif str(mh.terrain) != NetArchipel.FOG or int(mh.number) != 0:
			return true
	if not g.port_visible() and not m.board.trade_port.is_empty():
		return true
	return false


## Aktion über den Spiegel des Gastes: Er schickt sie ohne zu warten; hier bis zur Antwort des Hosts pumpen.
## true = geschickt und vom Host angenommen.
func _by_host(s: Dictionary, act: Callable) -> bool:
	var c: NetClient = s.client
	var rej := [false]
	var f := func(_id, _err): rej[0] = true
	c.rejected.connect(f)
	var sent = act.call()
	var answered := _pump([s.host, c], func(): return not c.waiting())
	c.rejected.disconnect(f)
	return (sent is bool and sent or sent is Dictionary and not sent.is_empty()) and answered and not rej[0]


func _synced(s: Dictionary) -> bool:
	var g: AGame = s.game
	var m = s.client.game
	# Der Spiegel schickt Wünsche, ohne zu warten: Erst wenn alle beantwortet sind, gilt sein Stand als der des Hosts.
	return m != null and not s.client.waiting() and m.turn == g.turn and m.phase == g.phase and m.current == g.current and _same(g, m) == ""


## Spielt weiter, bis die Partie endet oder until_turn erreicht ist. Der Gast spielt über seinen Spiegel.
func _play(s: Dictionary, until_turn := 100000, max_steps := 60000) -> int:
	var g: AGame = s.game
	var gbot: ABot = s.get("gbot", ABot.new(77))
	s["gbot"] = gbot
	var steps := 0
	while g.phase != AGame.Phase.GAME_OVER and g.turn < until_turn and steps < max_steps:
		steps += 1
		if g.current == int(s.seat):
			if not _pump([s.host, s.client], func(): return _synced(s)):
				check(false, "Gast kommt nicht auf den Stand des Hosts (Feld %s, Zug %d)" % [_same(g, s.client.game), g.turn])
				break
			if _leaks(g, s.client.game):
				s.leak = true
			var before: int = s.client._next_id
			gbot.step(s.client.game)
			s.requests += int(s.client._next_id) - before
		else:
			s.hbot.step(g)
			s.host.poll()
			s.client.poll()
	return steps


# ---------------------------------------------------------------- Aktionen und Zustand

func test_actions() -> void:
	var all := NetArchipel.actions()
	for a in ["roll", "move_storm", "end_turn", "build_road", "build_village", "build_sealane", "build_workshop", "upgrade", "build_harbor",
			"build_post", "build_monument", "bank_trade", "craft", "uncraft"]:
		check(all.has(a), "Aktion geht über die Leitung: %s" % a)
	for a in ["player_trade", "roll_with", "setup", "from_dict", "to_dict", "can_build_road", "_give", "_add_stock", "_pay", "_reveal", "craft_best",
			"buy_ship", "assign_ship", "set_sail", "provision", "cross", "demolish", "build_prod"]:
		check(not all.has(a), "keine Aktion: %s" % a)
	for a in ["extra_build"]:
		check(all.has(a), "Aktion geht über die Leitung: %s" % a)
	# Wächter für neue Regeln: Jede öffentliche Methode des Regelkerns, die selbst ein Ereignis meldet, ändert
	# die Partie und muss deshalb über die Leitung gehen. Schlägt das fehl: der Methode eine Prüfung can_<name>
	# oder <name>_block geben oder sie in NetArchipel.EXTRA eintragen – sonst rechnet der Gast sie nur bei sich.
	var name := ""
	for line in FileAccess.get_file_as_string("res://scripts/archipel/a_game.gd").split("\n"):
		if line.begins_with("func ") or line.begins_with("static func "):
			name = line.trim_prefix("static ").trim_prefix("func ").get_slice("(", 0)
		elif line.contains("event.emit(") and not name.begins_with("_") and name != "":
			check(all.has(name) or NetArchipel.DENY.has(name), "Regel '%s' meldet ein Ereignis und geht über die Leitung" % name)
			name = ""
	# Jede Zahl-Angabe muss am Namen einem Bereich zugeordnet sein (NetArchipel.limit_of). Schlägt das hier fehl:
	# den neuen Namen dort eintragen oder die Angabe wie üblich nennen (hi, vi, ei, s, island, ware …).
	var g := _new_game(3)
	for a in all:
		for arg in all[a].args:
			if int(arg[1]) == TYPE_INT:
				check(NetArchipel.limit_of(g, str(arg[0])) > 0, "Bereich bekannt für %s(%s)" % [a, arg[0]])
			else:
				check(int(arg[1]) in [TYPE_BOOL, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_STRING], "Typ übertragbar für %s(%s)" % [a, arg[0]])
	check(NetArchipel.mirror_script() != null, "Spiegel des Gastes lässt sich bauen")
	var m = NetArchipel.mirror_script().new()
	check(m is AGame, "Spiegel ist ein Regelkern")
	eq(m.build_road(0, 1), false, "Spiegel ohne Leitung führt nichts aus")
	eq(NetProto.check_client({"t": "do", "id": 1, "a": "build_road", "args": [0, 5]}), "", "Form eines Archipel-Wunschs")
	for bad in [{"t": "do", "a": "roll", "args": []}, {"t": "do", "id": 1, "a": "", "args": []}, {"t": "do", "id": 1, "a": "x y", "args": []},
			{"t": "do", "id": 1, "a": "roll"}, {"t": "do", "id": 1, "a": "roll", "args": [1, 2, 3, 4, 5, 6, 7, 8, 9]}, {"t": "do", "id": 1, "a": 5, "args": []}]:
		check(NetProto.check_client(bad) != "", "abgelehnt: %s" % JSON.stringify(bad))


func test_state() -> void:
	var g := _new_game(5)
	var bot := ABot.new(9)
	for i in 400:
		if g.turn > 12 or g.phase == AGame.Phase.GAME_OVER:
			break
		bot.step(g)
	var kit := NetArchipel.new(g)
	var snap := kit.snap()
	for n in NetArchipel.fields():
		check(snap.has(n) and snap[n] != null, "Feld wird übertragen: %s" % n)
	for n in ["rng", "seed_value", "board", "cfg", "rules"]:
		check(not snap.has(n), "bleibt am Host: %s" % n)
	var text := JSON.stringify(snap)
	check(not text.contains(str(g.seed_value)) or str(g.seed_value).length() < 4, "Seed steht nicht im Zustand")
	var packed := NetArchipel.pack(snap)
	eq(NetArchipel.unpack(packed), snap, "Zustand übersteht die Leitung unverändert")
	check(JSON.stringify(packed).length() < 20000, "Zustand ist klein (%d Zeichen, ungepackt %d)" % [JSON.stringify(packed).length(), text.length()])
	eq(NetArchipel.unpack({"z": 5, "n": 5}), {}, "kaputter Zustand wird verworfen")
	eq(NetArchipel.unpack({"z": packed.z, "n": NetArchipel.MAX_STATE_BYTES + 1}), {}, "zu großer Zustand wird verworfen")
	# Spiegel aus dem Anfangszustand: gleiche Karte (Ecken und Kanten in derselben Reihenfolge), gleicher Stand.
	var made: Array = NetArchipel.mirror_from(NetProto.decode(NetProto.encode({"t": "x", "s": kit.full_for(0, true)}), NetProto.MAX_HOST_BYTES).s)
	if not check(made[0] != null, "Spiegel entsteht aus dem Anfangszustand (%s)" % str(made[1])):
		return
	var m = made[0]
	eq(m.board.vertices.size(), g.board.vertices.size(), "gleiche Ecken")
	eq(m.board.edges.size(), g.board.edges.size(), "gleiche Kanten")
	var same_topo := true
	for vi in g.board.vertices.size():
		same_topo = same_topo and m.board.vertices[vi].pos.is_equal_approx(g.board.vertices[vi].pos) and m.board.vertex_island[vi] == g.board.vertex_island[vi]
	for ei in g.board.edges.size():
		same_topo = same_topo and int(m.board.edges[ei].a) == int(g.board.edges[ei].a) and int(m.board.edges[ei].b) == int(g.board.edges[ei].b)
	check(same_topo, "Ecken und Kanten liegen gleich")
	eq(_same(g, m), "", "Spiegel hat den Stand des Hosts")
	eq(m.legal_roads(g.current), g.legal_roads(g.current), "Spiegel sieht dieselben Bauplätze für Wege")
	eq(m.bank_rate(g.current), g.bank_rate(g.current), "Spiegel kennt denselben Tauschkurs")
	check(not NetArchipel.apply_state(m, {"n": 3}), "ungültiger Zustand ändert den Spiegel nicht")
	var broken := snap.duplicate(true)
	broken.village = [1, 2, 3]
	check(not NetArchipel.apply_state(m, NetArchipel.pack(broken)), "Zustand mit falscher Karte wird verworfen")
	broken = snap.duplicate(true)
	broken.current = 9
	check(not NetArchipel.apply_state(m, NetArchipel.pack(broken)), "Zustand mit unmöglichem Spieler wird verworfen")
	eq(_same(g, m), "", "Spiegel ist danach unverändert")


func test_fog() -> void:
	var g := _new_game(7)
	var kit := NetArchipel.new(g)
	var hidden := 0
	for hi in g.board.hexes.size():
		if g.board.hexes[hi].land and not g.visible.has(hi):
			hidden += 1
	check(hidden > 3, "zu Beginn liegt Land im Nebel (%d Felder)" % hidden)
	var full := kit.full_for(1, true)
	var st := NetArchipel.unpack(full.state)
	# Was hinausgeht: je verdecktem Feld nur Lage und Insel (beides steht in der öffentlichen Kartenvorlage).
	for e in full.board.land:
		eq(e.size(), 4, "Feld der Karte ohne Gelände und Zahl")
	for hi in st.seen:
		check(g.visible.has(hi), "aufgedeckt gemeldet nur, was aufgedeckt ist (Feld %d)" % hi)
	eq(st.seen.size(), g.board.hexes.size() - hidden - g.board.hexes.filter(func(h): return not h.land).size(), "alle aufgedeckten Landfelder gemeldet")
	check(not st.has("rng") and not st.has("seed_value") and not JSON.stringify(full.board).contains("seed"), "kein Zufall, kein Seed")
	if not g.port_visible():
		eq(st.port, {}, "Handelshafen im Nebel bleibt geheim")
	var made: Array = NetArchipel.mirror_from(full)
	if not check(made[0] != null, "Spiegel entsteht"):
		return
	check(not _leaks(g, made[0]), "Spiegel kennt nichts aus dem Nebel")
	# Aus dem, was der Gast hat, lässt sich die Karte nicht nachrechnen: Ohne Seed weicht eine neu gezogene ab.
	var again := AGame.new()
	again.setup(AGame.load_config(), P4, 0, [])
	var differs := false
	for hi in g.board.hexes.size():
		if g.board.hexes[hi].land and not g.visible.has(hi) and (again.board.hexes[hi].terrain != g.board.hexes[hi].terrain or again.board.hexes[hi].number != g.board.hexes[hi].number):
			differs = true
	check(differs, "verdecktes Land hängt am Seed, den der Gast nicht bekommt")


# ---------------------------------------------------------------- falsche Eingaben

func test_bad_input() -> void:
	var s := _session(1, 21)
	var g: AGame = s.game
	var client: NetClient = s.client
	var m = client.game
	var rejected := [0]
	client.rejected.connect(func(_id, _err): rejected[0] += 1)
	# Nicht am Zug: alles wird abgelehnt.
	eq(g.current, 0, "Platz 0 beginnt")
	var before: int = s.kit.snap().hash()
	eq(_by_host(s, m.roll), false, "würfeln, wenn ein anderer dran ist")
	eq(_by_host(s, m.end_turn), false, "fremden Zug beenden")
	eq(_by_host(s, func(): return m.build_road(1, 0)), false, "bauen, wenn ein anderer dran ist")
	eq(s.kit.snap().hash(), before, "Zustand unverändert")
	# Zum Zug des Gastes vorspielen (bis er würfeln darf).
	var hbot: ABot = s.hbot
	for i in 500:
		if g.current == 1:
			break
		hbot.step(g)
	check(_pump([s.host, client], func(): return _synced(s)), "Gast ist auf dem Stand")
	eq(_by_host(s, m.roll), true, "eigener Wurf")
	if g.phase == AGame.Phase.STORM:
		eq(_by_host(s, func(): return m.move_storm(g.storm_targets()[0])), true, "Sturm versetzen")
	eq(g.phase, AGame.Phase.MAIN, "Gast ist im Zug")
	for i in AGame.GOODS:
		g.players[1].stock[i] = 9
	g.players[0].stock[0] = 9
	s.host.poll()
	before = s.kit.snap().hash()
	var bad: Array = [
		["build_road", [0, 0]], ["build_road", [1, -1]], ["build_road", [1, 999999]], ["build_road", [1, "3"]], ["build_road", [1]],
		["build_road", [1, 2, 3]], ["build_road", [1, 2.5]], ["build_road", [1, [2]]], ["build_workshop", [1, 0, 99]], ["build_workshop", [1, 99999, 0]],
		["bank_trade", [1, 0, 77]], ["bank_trade", [1, 0, 1, 5]], ["bank_trade", [0, 0, 1]], ["craft", [1, 0, 0, -3]],
		["uncraft", [{"player": 1, "hex": 0, "slot": 0, "ware": 0, "made": 0, "used": 50, "bonus": 0}]], ["uncraft", [{}]], ["uncraft", ["x"]],
		["player_trade", [1, [9, 0, 0, 0, 0, 0, 0, 0, 0, 0], 0, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]]],
		["roll_with", [6, 6]], ["setup", [{}, [], 1]], ["from_dict", [{}, {}]], ["_add_stock", [1, 0, 50]], ["_give", [1, 0, 0, 5]],
		["can_build_road", [1, 0]], ["to_dict", []], ["free", []], ["set", ["winner", 1]], ["call", ["end_turn"]], ["callv", ["end_turn", []]],
		["move_storm", [0]], ["roll", []], ["build_sealane", [1, 0, 999999]], ["build_sealane", [1, 999999, 0]],
		["trade_answer", [true]], ["trade_counter", [0, [1, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]], ["trade_cancel", []],
		["trade_offer", [[1], [1, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]],
		["trade_offer", [[0], [99, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]],
		["trade_offer", [[0], [1, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]], ["trade_offer", [[0, 0], [1, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]],
		["trade_offer", [[7], [1, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]], ["trade_offer", ["x", 1, 2]],
	]
	for b in bad:
		var r = client.call_sync(b[0], b[1])
		check(r == null, "abgelehnt: %s %s" % [b[0], JSON.stringify(b[1])])
	eq(s.kit.snap().hash(), before, "nach allen falschen Wünschen ist der Zustand unverändert")
	check(client.is_up(), "Gast ist noch verbunden")
	eq(_same(g, m), "", "Spiegel stimmt weiter")
	# Danach geht alles Erlaubte weiter.
	var roads: Array = m.legal_roads(1)
	if check(not roads.is_empty(), "Gast sieht Bauplätze"):
		eq(_by_host(s, func(): return m.build_road(1, roads[0])), true, "gültiger Bau wird ausgeführt")
		eq(g.road[roads[0]], 1, "der Weg steht am Host")
		eq(m.road[roads[0]], 1, "und im Spiegel")
	# Beleg: Eine Herstellung nimmt nur zurück, wer genau den Beleg des Hosts vorlegt.
	var shops: Array = g.workshops_of(1)
	if shops.is_empty():
		for ware in AGame.RAW:
			if g.can_build_workshop(1, g.home_field(1), ware):
				_by_host(s, func(): return m.build_workshop(1, g.home_field(1), ware))
				break
		shops = g.workshops_of(1)
	if check(not shops.is_empty(), "Gast hat eine Werkstatt"):
		var w: Dictionary = shops[0]
		# Der Spiegel sagt die Herstellung sofort selbst voraus; die Antwort ersetzt den Beleg durch den des Hosts.
		var rec: Dictionary = m.craft(1, w.hex, w.slot, w.ware)
		var guess := rec.duplicate()
		check(not rec.is_empty() and m.players[1].stock[AGame.RAW + int(w.ware)] > 0, "Herstellung erscheint beim Gast sofort")
		_pump([s.host, client], func(): return not client.waiting())
		if check(not rec.is_empty() and s.kit._receipts.has(rec), "Herstellung über die Leitung liefert den Beleg"):
			eq(rec, guess, "die Vorhersage stimmt mit dem Beleg des Hosts überein")
			var forged := rec.duplicate()
			forged.used = 40
			eq(_by_host(s, func(): return m.uncraft(forged)), false, "gefälschter Beleg wird abgelehnt")
			eq(_by_host(s, func(): return m.uncraft(rec)), true, "echter Beleg nimmt die Herstellung zurück")
			eq(_by_host(s, func(): return m.uncraft(rec)), false, "derselbe Beleg gilt nur einmal")
	# Tausch mit der Bank: Der Spiegel sagt ihn sofort voraus; lehnt der Host ab (sein Stand ist ein anderer, als
	# der Gast glaubt), fällt der Gast auf den letzten Stand des Hosts zurück.
	var give := 0
	var get_good := 1
	g.players[1].stock[give] = 9
	s.host.flush()
	_pump([s.host, client], func(): return _same(g, m) == "")
	eq(_by_host(s, func(): return m.bank_trade(1, give, get_good, false)), true, "Tausch mit der Bank geht durch")
	eq(_same(g, m), "", "Spiegel stimmt nach dem Tausch")
	g.players[1].stock[give] = 0
	s.host.flush()
	_pump([s.host, client], func(): return m.players[1].stock[give] == 0)
	m.players[1].stock[give] = 9
	eq(_by_host(s, func(): return m.bank_trade(1, give, get_good, false)), false, "der Host lehnt den vorhergesagten Tausch ab")
	eq(m.players[1].stock[give], 0, "der Gast fällt auf den Stand des Hosts zurück")
	eq(_same(g, m), "", "Spiegel stimmt am Ende")
	s.host.close()


# ---------------------------------------------------------------- Handel zwischen Spielern

func _to_main(s: Dictionary, seat: int) -> void:
	var g: AGame = s.game
	for i in 2000:
		if g.current == seat and g.phase == AGame.Phase.MAIN:
			break
		if g.current == seat and g.phase == AGame.Phase.ROLL:
			g.roll_with(2, 3)
		else:
			s.hbot.step(g)
	_pump([s.host, s.client], func(): return _synced(s))


func _goods(pairs: Dictionary) -> Array:
	var a := AGame.empty()
	for k in pairs:
		a[k] = pairs[k]
	return a


func test_desk() -> void:
	var s := _session(1, 31)
	var g: AGame = s.game
	var client: NetClient = s.client
	var m = client.game
	var desk: ANetDesk = s.desk
	_to_main(s, 1)
	eq(g.current, 1, "Gast ist im Zug")
	for p in 4:
		g.players[p].stock = _goods({0: 4, 1: 4, 2: 4, 3: 4, 4: 4})
	s.host.poll()
	# Gast bietet einem Menschen am Host (Platz 0) an: Der Host fragt, der Mensch sagt ja.
	var give := _goods({0: 1})
	var want := _goods({1: 1})
	eq(client.call_sync("trade_offer", [[0], give, want]), true, "Gast bietet an")
	eq(int(m.desk.asked), 0, "Gast sieht: Platz 0 überlegt")
	eq(int(m.desk.from), 1, "Gast sieht sein Angebot offen")
	eq(client.call_sync("trade_offer", [[2], give, want]), null, "kein zweites Angebot, solange eines läuft")
	eq(desk.answer(2, true), false, "wer nicht gefragt ist, kann nicht antworten")
	eq(desk.answer(0, true), true, "der Gefragte nimmt an")
	check(_pump([s.host, client], func(): return _synced(s) and int(m.desk.from) < 0), "Gast sieht das Ergebnis")
	eq(str(m.desk.done), "trade", "der Tausch hat stattgefunden")
	eq([m.players[1].stock[0], m.players[1].stock[1], m.players[0].stock[0], m.players[0].stock[1]], [3, 5, 5, 3], "Güter haben gewechselt")
	# Ablehnung und Rückzug.
	eq(client.call_sync("trade_offer", [[0, 2], give, want]), true, "Angebot an zwei")
	var first := int(m.desk.asked)
	eq(desk.answer(first, false), true, "der erste lehnt ab")
	check(_pump([s.host, client], func(): return int(m.desk.asked) != first), "der nächste ist gefragt")
	eq(client.call_sync("trade_cancel", []), true, "Gast zieht das Angebot zurück")
	eq(str(m.desk.done), "none", "kein Tausch")
	eq(m.desk.answers.size(), 1, "die Absage steht beim Gast")
	# Computer antworten von selbst (auch mit Gegenangebot); nur genau dieses Gegenangebot lässt sich annehmen.
	s.bots = [2, 3]
	var before: Array = g.players[1].stock.duplicate()
	eq(client.call_sync("trade_offer", [[2, 3], _goods({0: 1}), _goods({1: 3, 2: 1})]), true, "Angebot an zwei Computer")
	check(_pump([s.host, client, desk], func(): return int(m.desk.from) < 0, 6000), "beide Computer haben geantwortet")
	if str(m.desk.done) == "none":
		eq(m.desk.answers.size(), 2, "beide Absagen stehen beim Gast")
		eq(g.players[1].stock, before, "ohne Zusage kein Tausch")
		eq(client.call_sync("trade_counter", [2, _goods({0: 9}), _goods({1: 1})]), null, "erfundenes Gegenangebot wird abgelehnt")
		for to in m.desk.answers:
			var c: Dictionary = m.desk.answers[to].counter
			if not c.is_empty():
				eq(client.call_sync("trade_counter", [to, c.give, c.want]), true, "echtes Gegenangebot wird angenommen")
				break
	# Der Gast wird gefragt (ein Mensch am Host ist dran) und antwortet über die Leitung.
	s.bots = []
	g.end_turn()
	_to_main(s, 2)
	eq(desk.offer(2, [1], _goods({2: 1}), _goods({3: 1})), true, "Platz 2 bietet dem Gast an")
	check(_pump([s.host, client], func(): return int(m.desk.asked) == 1), "Gast sieht: Er ist gefragt")
	var wool: int = g.players[1].stock[2]
	eq(client.call_sync("trade_answer", [true]), true, "Gast nimmt an")
	eq(g.players[1].stock[2], wool + 1, "der Gast hat die Wolle")
	eq(client.call_sync("trade_answer", [true]), null, "zweite Antwort gilt nicht")
	# Zurückgezogen und neu angeboten: Ein Ja mit der Nummer des alten Angebots gilt nicht fürs neue.
	eq(desk.offer(2, [1], _goods({2: 1}), _goods({3: 1})), true, "Angebot A")
	var old_n := int(desk.n)
	eq(desk.cancel(2), true, "Platz 2 zieht zurück")
	eq(desk.offer(2, [1], _goods({2: 1}), _goods({3: 2})), true, "Angebot B, teurer")
	check(_pump([s.host, client], func(): return int(m.desk.n) == old_n + 1 and int(m.desk.asked) == 1), "Gast sieht Angebot B")
	var grain: int = g.players[1].stock[3]
	eq(client.call_sync("trade_answer", [true, old_n]), null, "Ja zu Angebot A gilt nicht für B")
	eq(int(desk.from), 2, "Angebot B bleibt offen")
	eq(client.call_sync("trade_answer", [false, old_n + 1]), true, "Nein zu Angebot B")
	eq(g.players[1].stock[3], grain, "nichts getauscht")
	# Ein Angebot verfällt mit dem Zugende.
	eq(desk.offer(2, [1], _goods({2: 1}), _goods({3: 1})), true, "noch ein Angebot")
	g.end_turn()
	desk.poll()
	eq(desk.from, -1, "nach dem Zugende ist kein Angebot mehr offen")
	eq(client.call_sync("trade_answer", [true]), null, "ein verfallenes Angebot lässt sich nicht annehmen")
	s.host.close()


# ---------------------------------------------------------------- ganze Partie

func test_full_game() -> void:
	var s := _session(2, 41)
	var g: AGame = s.game
	var client: NetClient = s.client
	var events := {"host": 0, "guest": 0}
	g.event.connect(func(_k, _d): events.host += 1)
	client.game.event.connect(func(_k, _d): events.guest += 1)
	var steps := _play(s)
	eq(g.phase, AGame.Phase.GAME_OVER, "Partie zu Ende gespielt (Zug %d, %d Schritte)" % [g.turn, steps])
	check(s.requests > 40, "der Gast hat über die Leitung gespielt (%d Wünsche)" % s.requests)
	check(not s.leak, "der Gast kannte nie etwas aus dem Nebel")
	check(_pump([s.host, client], func(): return client.game.phase == AGame.Phase.GAME_OVER and _same(g, client.game) == ""), "Gast sieht das Spielende")
	eq(client.game.winner, g.winner, "Gast kennt den Sieger")
	eq(events.guest, events.host, "der Gast hat jedes Ereignis genau einmal bekommt")
	check(client.is_up(), "Verbindung steht bis zum Schluss")
	print("    Partie: Zug %d, Sieger Platz %d, %d Wünsche des Gastes, %d Ereignisse" % [g.turn, g.winner, s.requests, events.host])
	s.host.close()


func test_reconnect() -> void:
	var s := _session(1, 51)
	var g: AGame = s.game
	var host: NetHost = s.host
	var client: NetClient = s.client
	_play(s, 6)
	check(g.turn >= 6 and g.phase != AGame.Phase.GAME_OVER, "Partie läuft (Zug %d)" % g.turn)
	var left := [-1]
	host.guest_left.connect(func(gid, _w): left[0] = gid)
	client.link.close()
	check(_pump([host], func(): return left[0] == int(s.gid), 20000), "Host bemerkt den Abbruch")
	check(host.guests.has(int(s.gid)) and not host.is_online(int(s.gid)), "Platz bleibt reserviert")
	# Inzwischen spielt am Host ein Computer für den Platz weiter.
	var turn := g.turn
	for i in 4000:
		if g.turn >= turn + 5 or g.phase == AGame.Phase.GAME_OVER:
			break
		s.hbot.step(g)
		host.poll()
	check(g.turn >= turn + 5, "Partie ging ohne den Gast weiter")
	var old = client.game
	eq(client.rejoin(), "", "Gast verbindet sich neu")
	check(_pump([host, client], func(): return client.is_up() and client.game != null and client.game != old, 20000), "Gast hat die Partie wieder")
	eq(client.seat, 1, "derselbe Platz")
	check(_pump([host, client], func(): return _synced(s)), "Stand nach dem Wiederverbinden stimmt")
	check(not _leaks(g, client.game), "auch danach kennt der Gast nichts aus dem Nebel")
	_play(s)
	eq(g.phase, AGame.Phase.GAME_OVER, "Partie nach dem Wiederverbinden zu Ende gespielt (Zug %d)" % g.turn)
	check(_pump([host, client], func(): return client.game.phase == AGame.Phase.GAME_OVER), "Gast sieht das Spielende")
	eq(_same(g, client.game), "", "Stand beim Gast stimmt am Ende")
	check(not s.leak, "nie etwas aus dem Nebel")
	host.close()
