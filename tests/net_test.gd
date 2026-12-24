extends SceneTree
## Tests des Online-Spiels (Netzwerkschicht, Protokoll, Regelprüfung am Host). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/net_test.gd
## Host und Gast laufen im selben Prozess über echte, verschlüsselte Verbindungen auf 127.0.0.1.
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetCrypto = preload("res://scripts/net/net_crypto.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetView = preload("res://scripts/net/net_view.gd")
const NetRules = preload("res://scripts/net/net_rules.gd")
const Recap = preload("res://scripts/game/recap.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const NetPointer = preload("res://scripts/net/net_pointer.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const PORT := 24731

var cfg: Dictionary
var passed := 0
var failed := 0
var _port := PORT


const ErrorGuard = preload("res://tests/error_guard.gd")


func _initialize() -> void:
	ErrorGuard.install()
	cfg = Game.load_config()
	for t in ["test_code", "test_crypto", "test_pake", "test_proto", "test_view", "test_rules", "test_wrong_code",
			"test_bad_messages", "test_pointer", "test_full_game", "test_reconnect", "test_ask", "test_stall", "test_rejoin_token"]:
		var before := failed
		call(t)
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	print("NET_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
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


func _next_port() -> int:
	_port = _free_port_after(_port)
	return _port


## Nächster freier Port: belegte (paralleler Testlauf, anderes Programm) still überspringen.
static func _free_port_after(p: int) -> int:
	while true:
		p += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(p, "127.0.0.1") == OK:
			probe.close()
			return p
	return p


func _new_game(seed_value := 11) -> Game:
	var g := Game.new()
	g.setup(cfg, P4, seed_value)
	return g


## Beide Seiten abarbeiten, bis cond stimmt (höchstens ms Millisekunden). Gewartet wird auf das Ereignis, die
## Grenze ist nur die Notbremse: Jede Anmeldung rechnet den Schlüsselaustausch für Host und Gast hier im selben
## Prozess (allein ~0,7 s, unter Last mit anderen Tests gemessen bis über 2 s); feste 4 s ließen ganze Testreihen
## an Zeitüberschreitungen scheitern. Wo der Test auf das Ausbleiben eines Ereignisses wartet, steht ms ausdrücklich.
const WAIT_MS := 30000


func _pump(nodes: Array, cond: Callable, ms := WAIT_MS) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		for n in nodes:
			n.poll()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


func test_code() -> void:
	var code := NetCode.new_code()
	eq(code.length(), 6, "Code hat 6 Zeichen")
	eq(NetCode.pretty(code).length(), 7, "angezeigt als zwei Dreiergruppen")
	for ch in "01OILU":
		check(not NetCode.ALPHABET.contains(ch), "kein verwechselbares Zeichen: %s" % ch)
	eq(NetCode.ALPHABET.length(), 30, "30 Zeichen zur Auswahl")
	var d := NetCode.decode(NetCode.pretty(code).to_lower())
	check(d.ok and d.short and d.code == code, "kurzer Code hin und zurück (auch klein)")
	eq(NetCode.room(code), code.left(3), "die ersten drei Zeichen nennen den Treffpunkt")
	var long := NetCode.encode("192.168.178.23", 24681, code)
	eq(NetCode.normalize(long).length(), 15, "langer Code: 15 Zeichen")
	var dl := NetCode.decode(long)
	check(dl.ok and not dl.short and dl.ip == "192.168.178.23" and dl.port == 24681 and dl.code == code, "langer Code hin und zurück")
	check(NetCode.decode(long.replace("-", " ")).ok, "Leerzeichen sind erlaubt")
	check(not NetCode.decode("ABCD").ok, "zu kurzer Code")
	eq(NetCode.encode("300.1.1.1", 24680, code), "", "ungültige Adresse")
	eq(NetCode.pretty("k7p2qx"), "K7P-2QX", "Eingabe wird gruppiert")
	eq(NetCode.find_in("Hier der Code: k7p-2qx – bis gleich!"), "K7P2QX", "Code in einer Nachricht gefunden")
	eq(NetCode.find_in("K7P2QX"), "K7P2QX", "nur der Code")
	eq(NetCode.find_in("Hallo du"), "", "kein Code im Text")
	# Eingefügt aus Messengern: Gedankenstriche, geschützte Leerzeichen, Leerzeichen statt Strich, Zeilenumbruch.
	for t in ["K7P–2QX", "K7P—2QX", "K7P\u00a02QX", "k7p 2qx", "Mein Code ist K7P 2QX bis gleich", "Code:\nK7P-2QX\n",
			" k7p-2qx ", "»K7P-2QX«", "K7P - 2QX", "Abc def K7P-2QX"]:
		eq(NetCode.find_in(t), "K7P2QX", "Code gefunden in %s" % JSON.stringify(t))
	var lp := NetCode.pretty(long)
	eq(NetCode.find_in("Langer Code: " + lp.to_lower() + " (falls es hakt)"), NetCode.normalize(long), "langer Code in einer Nachricht")
	eq(NetCode.find_in(lp.replace("-", "–")), NetCode.normalize(long), "langer Code mit Gedankenstrichen")
	eq(NetCode.find_in("Kurz K7P-2QX, lang " + lp), NetCode.normalize(long), "der lange Code geht vor")
	var seen := {}
	for i in 200:
		seen[NetCode.new_code()] = true
	check(seen.size() >= 199, "jeder Code ist neu")


func test_crypto() -> void:
	var master := Crypto.new().generate_random_bytes(32)
	var nc := NetCrypto.nonce()
	var nh := NetCrypto.nonce()
	var host := NetCrypto.Session.new(master, nc, nh, true)
	var guest := NetCrypto.Session.new(master, nc, nh, false)
	var text := "Hallo Insel äöü".to_utf8_buffer()
	var p1 := guest.seal(text)
	check(p1.size() >= text.size() + 48 and not p1.hex_encode().contains(text.hex_encode()), "Paket ist verschlüsselt und signiert")
	var o1: Dictionary = host.open(p1)
	check(o1.ok and o1.data == text, "Host liest die Nachricht des Gastes")
	check(not host.open(p1).ok, "dieselbe Nachricht noch einmal wird abgelehnt (Wiederholung)")
	var p2 := guest.seal(text)
	var bent := p2.duplicate()
	bent[20] = bent[20] ^ 1
	check(not host.open(bent).ok, "veränderte Nachricht wird abgelehnt")
	check(host.open(p2).ok, "die echte Nachricht danach gilt")
	var p3 := host.seal(text)
	check(not host.open(p3).ok, "eigene Nachricht zurückgespielt wird abgelehnt")
	check(guest.open(p3).ok, "Gast liest die Nachricht des Hosts")
	var other := NetCrypto.Session.new(Crypto.new().generate_random_bytes(32), nc, nh, true)
	check(not other.open(guest.seal(text)).ok, "falscher Schlüssel: Nachricht nicht lesbar")
	var later := NetCrypto.Session.new(master, nc, NetCrypto.nonce(), true)
	check(not later.open(guest.seal(text)).ok, "andere Sitzung: aufgezeichnete Nachrichten gelten nicht")
	check(not host.open(PackedByteArray([1, 2, 3])).ok, "Datenmüll wird abgelehnt")


func test_pake() -> void:
	# X25519 nach RFC 7748 (Testvektor 1).
	var r := NetPake.scalarmult("a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4".hex_decode(),
		"e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c".hex_decode())
	eq(r.hex_encode(), "c3da55379de9c6908e94ea4df28d084f32eccf03491c71f754b4075577a28552", "X25519 rechnet richtig (RFC 7748)")
	var sid := NetCrypto.nonce()
	var g = NetPake.new("K7P2QX", sid)
	var h = NetPake.new("K7P2QX", sid)
	var k1: PackedByteArray = g.shared(h.public, true)
	var k2: PackedByteArray = h.shared(g.public, false)
	check(k1.size() == 32 and k1 == k2, "gleicher Code: beide Seiten haben denselben Schlüssel")
	var w = NetPake.new("K7P2QY", sid)
	check(w.shared(g.public, false) != k1, "ein Zeichen anders: anderer Schlüssel")
	var g2 = NetPake.new("K7P2QX", sid)
	check(g2.public != g.public and g2.shared(h.public, true) != k1, "jeder Austausch hat frische Werte")
	check(NetPake.generator("K7P2QX", sid) != NetPake.generator("K7P2QX", NetCrypto.nonce()), "Punkt hängt an der Sitzung")
	check(g.shared(PackedByteArray(), true).is_empty(), "leerer Wert wird abgelehnt")
	var zero := PackedByteArray()
	zero.resize(32)
	check(g.shared(zero, true).is_empty(), "Punkt kleiner Ordnung wird abgelehnt")
	# Was ein Mithörer sieht, sind zwei Kurvenpunkte; ohne den geheimen Zufall einer Seite folgt daraus kein
	# Schlüssel – auch nicht, wenn er alle Codes durchprobiert (nur ein Rateversuch je Austausch).
	var t0 := Time.get_ticks_msec()
	NetPake.new("ABCDEF", sid).shared(h.public, true)
	check(Time.get_ticks_msec() - t0 < 2000, "ein Austausch dauert unter 2 s (%d ms)" % (Time.get_ticks_msec() - t0))


func test_proto() -> void:
	var msg := {"t": "act", "id": 3, "a": "build_road", "args": [17]}
	eq(NetProto.decode(NetProto.encode(msg), 2048), msg, "Nachricht hin und zurück (ganze Zahlen bleiben ganz)")
	eq(NetProto.decode(NetProto.encode({"t": "x", "m": {3: {"city": true}}}), 2048), {"t": "x", "m": {3: {"city": true}}}, "Zahl-Schlüssel bleiben Zahlen")
	eq(NetProto.decode(NetProto.encode(msg), 10), {}, "zu große Nachricht")
	eq(NetProto.decode("kein json".to_utf8_buffer(), 2048), {}, "kein JSON")
	eq(NetProto.decode("[1,2]".to_utf8_buffer(), 2048), {}, "kein Wörterbuch")
	eq(NetProto.decode("{\"a\":1}".to_utf8_buffer(), 2048), {}, "ohne Art")
	var deep := "{\"t\":\"x\",\"d\":" + "[".repeat(40) + "]".repeat(40) + "}"
	eq(NetProto.decode(deep.to_utf8_buffer(), 2048), {}, "zu tief verschachtelt")
	eq(NetProto.check_client(msg), "", "gültige Aktion")
	eq(NetProto.check_client({"t": "lobby", "cmd": "pick", "v": 3}), "", "gültiger Lobby-Befehl")
	for bad in [
		{"t": "act", "id": 1, "a": "debug_win", "args": [0]},
		{"t": "act", "id": 1, "a": "restore", "args": [{}]},
		{"t": "act", "id": 1, "a": "build_road", "args": ["17"]},
		{"t": "act", "id": 1, "a": "build_road", "args": [-1]},
		{"t": "act", "id": 1, "a": "build_road", "args": [1, 2]},
		{"t": "act", "id": 1, "a": "bank_trade", "args": [0, 5]},
		{"t": "act", "id": 1, "a": "discard", "args": [[1, 1, 1, 1]]},
		{"t": "act", "id": 1, "a": "discard", "args": [[1, -1, 1, 1, 1]]},
		{"t": "act", "id": 1, "a": "discard", "args": [[1.5, 0, 0, 0, 0]]},
		{"t": "act", "id": 1, "a": "propose_trade", "args": [1, [1, 0, 0, 0, 0], "x"]},
		{"t": "act", "id": 1, "a": "play_dev", "args": ["victory_point", {}]},
		{"t": "act", "id": 1, "a": "play_dev", "args": ["monopoly", {"res": 9}]},
		{"t": "act", "id": 1, "a": "play_dev", "args": ["discovery", {"res": [1]}]},
		{"t": "act", "id": 1, "a": "use_ability", "args": [{"give": 0, "seed": 1}]},
		{"t": "act", "id": 1, "a": "respond_trade", "args": [1]},
		{"t": "act", "a": "roll", "args": []},
		{"t": "act", "id": 1, "a": "roll"},
		{"t": "join", "v": 1, "name": "x".repeat(40)},
		{"t": "join", "name": "Anna"},
		{"t": "lobby", "people": 3},
		{"t": "lobby", "cmd": "start"},
		{"t": "lobby", "cmd": "pick", "v": -1},
		{"t": "init", "state": {}},
		{"t": "ev"},
	]:
		check(NetProto.check_client(bad) != "", "abgelehnt: %s" % JSON.stringify(bad))
	for good in [["roll", []], ["discard", [[1, 0, 2, 0, 0]]], ["bank_trade", [0, 4]], ["respond_trade", [false]],
			["propose_trade", [2, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]]], ["play_dev", ["guard", {}]],
			["play_dev", ["discovery", {"res": [0, 4]}]], ["use_ability", [{"victim": 2}]], ["use_ability", [{}]]]:
		eq(NetProto.check_action(good[0], good[1]), "", "gültig: %s" % good[0])


func test_view() -> void:
	var g := _new_game()
	g.players[0].dev_cards = [{"type": "guard", "turn": 1}]
	g.players[1].dev_cards = [{"type": "victory_point", "turn": 2}, {"type": "monopoly", "turn": 2}]
	g.players[1].res = [1, 2, 3, 0, 0]
	var v: Dictionary = NetView.state_for(g.snapshot(), 0, true)
	check(not v.has("rng_state"), "kein Zufallsgenerator in der Sicht")
	eq(v.players[0].dev_cards, [{"type": "guard", "turn": 1}], "eigene Entwicklungskarten sichtbar")
	eq(v.players[1].dev_cards, [{"type": "hidden", "turn": 2}, {"type": "hidden", "turn": 2}], "fremde nur als Anzahl")
	eq(v.players[1].res, [1, 2, 3, 0, 0], "Rohstoffe offen")
	check(v.dev_deck.size() == g.dev_deck.size() and v.dev_deck.all(func(c): return c == "hidden"), "Stapel nur als Anzahl")
	var closed: Dictionary = NetView.state_for(g.snapshot(), 0, false)
	eq(closed.players[1].res, [6, 0, 0, 0, 0], "Rohstoffe verdeckt: nur die Kartenzahl")
	eq(closed.players[0].res, g.players[0].res, "eigene Rohstoffe bleiben")
	var full: Dictionary = NetView.full_for(g, 2, true)
	check(not full.has("rng_state") and not full.has("rng_seed") and full.has("board"), "Anfangszustand mit Brett, ohne Zufall")
	check(not JSON.stringify(full).contains("victory_point") and not JSON.stringify(full).contains("monopoly"), "keine fremde Kartenart im Anfangszustand")
	var st := {"player": 1, "victim": 2, "count": 1, "cards": [3]}
	eq(NetView.event_for("stolen", st, 0, false).cards, [], "Diebstahl verdeckt: Unbeteiligte sehen die Karte nicht")
	eq(NetView.event_for("stolen", st, 2, false).cards, [3], "das Opfer sieht sie")
	eq(NetView.event_for("stolen", st, 0, true).cards, [3], "offen: alle sehen sie")
	check(not NetView.event_for("discarded", {"player": 1, "count": 2, "amounts": [2, 0, 0, 0, 0]}, 0, false).has("amounts"), "Abwurf verdeckt")
	g.phase = Game.Phase.GAME_OVER
	eq(NetView.state_for(g.snapshot(), 0, true).players[1].dev_cards[0].type, "victory_point", "nach Spielende ist alles offen")


## Spielt die Startaufstellung mit dem Bot, bis gewürfelt wird.
func _to_first_roll(g: Game, bot: Bot) -> void:
	for i in 100:
		if g.phase == Game.Phase.ROLL:
			return
		bot.step(g)


func test_rules() -> void:
	var g := _new_game()
	var bot := Bot.new(5)
	_to_first_roll(g, bot)
	var a: int = g.active
	var other := (a + 1) % 4
	var before := SaveGame.state_hash(g)
	check(not NetRules.apply(g, other, "roll", []).ok, "Würfeln, ohne dran zu sein: abgelehnt")
	check(not NetRules.apply(g, a, "end_turn", []).ok, "Zug beenden vor dem Würfeln: abgelehnt")
	check(not NetRules.apply(g, a, "debug_win", [a]).ok, "Testhilfe über das Netz: abgelehnt")
	check(not NetRules.apply(g, a, "restore", [{}]).ok, "interne Funktion über das Netz: abgelehnt")
	check(not NetRules.apply(g, a, "build_road", ["x"]).ok, "falscher Typ: abgelehnt")
	check(not NetRules.apply(g, 9, "roll", []).ok, "unbekannter Platz: abgelehnt")
	eq(SaveGame.state_hash(g), before, "abgelehnte Wünsche ändern nichts")
	g.pending_dice = [3, 1]
	check(NetRules.apply(g, a, "roll", []).ok, "Würfeln am Zug")
	eq(g.phase, Game.Phase.MAIN, "nach dem Wurf: Hauptphase")
	before = SaveGame.state_hash(g)
	check(not NetRules.apply(g, other, "end_turn", []).ok, "fremder Zug beenden: abgelehnt")
	check(not NetRules.apply(g, other, "buy_dev", []).ok, "fremd einkaufen: abgelehnt")
	g.players[a].res = [0, 0, 0, 0, 0]
	before = SaveGame.state_hash(g)
	check(not NetRules.apply(g, a, "build_city", [0]).ok, "Stadt ohne Rohstoffe: abgelehnt")
	check(not NetRules.apply(g, a, "buy_dev", []).ok, "Karte ohne Rohstoffe: abgelehnt")
	check(not NetRules.apply(g, a, "bank_trade", [0, 1]).ok, "Bankhandel ohne Rohstoffe: abgelehnt")
	check(not NetRules.apply(g, a, "play_dev", ["monopoly", {"res": 0}]).ok, "Karte, die man nicht hat: abgelehnt")
	eq(SaveGame.state_hash(g), before, "abgelehnte Aktionen ändern nichts")
	# Angebot: nur der Empfänger darf antworten.
	g.players[a].res = [2, 0, 0, 0, 0]
	g.players[other].res = [0, 2, 0, 0, 0]
	check(NetRules.apply(g, a, "propose_trade", [other, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]]).ok, "Angebot machen")
	var third := (a + 2) % 4
	check(not NetRules.apply(g, third, "respond_trade", [true]).ok, "fremdes Angebot annehmen: abgelehnt")
	check(not NetRules.apply(g, a, "respond_trade", [true]).ok, "eigenes Angebot annehmen: abgelehnt")
	check(not NetRules.apply(g, a, "end_turn", []).ok, "Zug beenden bei offenem Angebot: abgelehnt")
	check(NetRules.apply(g, other, "respond_trade", [true]).ok, "Empfänger nimmt an")
	eq([g.players[a].res, g.players[other].res], [[1, 1, 0, 0, 0], [1, 1, 0, 0, 0]], "Handel ausgeführt")
	# Funkstille: Der Anbieter zieht zurück; nur er. Ein spätes Ja zum alten Angebot gilt nicht.
	check(NetRules.apply(g, a, "propose_trade", [other, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]]).ok, "Angebot 2")
	var old_n := int(g.pending_trade.n)
	check(not NetRules.apply(g, other, "cancel_trade", []).ok, "Gefragter kann nicht zurückziehen")
	check(not NetRules.apply(g, third, "cancel_trade", []).ok, "Dritter kann nicht zurückziehen")
	check(NetRules.apply(g, a, "cancel_trade", []).ok, "Anbieter zieht zurück")
	check(not NetRules.apply(g, other, "respond_trade", [true, old_n]).ok, "spätes Ja: kein Angebot mehr")
	check(NetRules.apply(g, a, "propose_trade", [other, [1, 1, 0, 0, 0], [0, 1, 0, 0, 0]]).ok, "Angebot 3, anders")
	check(not NetRules.apply(g, other, "respond_trade", [true, old_n]).ok, "Ja zum alten Angebot gilt nicht fürs neue")
	eq(g.phase, Game.Phase.TRADE_PENDING, "neues Angebot noch offen")
	check(not NetRules.apply(g, other, "respond_trade", [true, "x"]).ok, "Nummer muss eine Zahl sein")
	check(NetRules.apply(g, other, "respond_trade", [false, int(g.pending_trade.n)]).ok, "Nein zum richtigen Angebot")
	eq([g.players[a].res, g.players[other].res], [[1, 1, 0, 0, 0], [1, 1, 0, 0, 0]], "nichts doppelt getauscht")
	# Abwerfen: gleichzeitig, in beliebiger Reihenfolge; nur wer muss, und nur die richtige Zahl.
	check(NetRules.apply(g, a, "end_turn", []).ok, "Zug beenden")
	var b: int = g.active
	for i in 4:
		g.players[i].res = [2, 2, 2, 2, 2] if i != third else [1, 0, 0, 0, 0]
	g.pending_dice = [3, 4]
	check(NetRules.apply(g, b, "roll", []).ok, "eine 7")
	eq(g.phase, Game.Phase.DISCARD, "Abwurfphase")
	check(not NetRules.apply(g, third, "discard", [[1, 0, 0, 0, 0]]).ok, "wer nicht abwerfen muss, darf nicht")
	var last: int = g.discard_queue[-1]
	check(not NetRules.apply(g, last, "discard", [[1, 0, 0, 0, 0]]).ok, "falsche Kartenzahl: abgelehnt")
	check(not NetRules.apply(g, last, "discard", [[5, 0, 0, 0, 0]]).ok, "Karten, die man nicht hat: abgelehnt")
	check(not NetRules.apply(g, b, "move_storm", [0]).ok, "Sturm versetzen vor dem Abwerfen: abgelehnt")
	check(NetRules.apply(g, last, "discard", [[1, 1, 1, 1, 1]]).ok, "der Letzte der Reihe wirft zuerst ab")
	check(not NetRules.apply(g, last, "discard", [[1, 1, 1, 1, 1]]).ok, "zweimal abwerfen: abgelehnt")
	for p in g.discard_queue.duplicate():
		check(NetRules.apply(g, p, "discard", [[1, 1, 1, 1, 1]]).ok, "Platz %d wirft ab" % p)
	eq(g.phase, Game.Phase.MOVE_STORM, "danach wird der Sturm versetzt")
	check(not NetRules.apply(g, (b + 1) % 4, "move_storm", [g.valid_storm_hexes()[0]]).ok, "fremder Sturm: abgelehnt")
	check(not NetRules.apply(g, b, "move_storm", [g.storm_hex]).ok, "Sturm aufs selbe Feld: abgelehnt")
	check(not NetRules.apply(g, b, "move_storm", [99999]).ok, "Sturm auf ein Feld, das es nicht gibt: abgelehnt")


## Host mit Partie und ein Gast; liefert {host, client, game, code}.
func _session(seat_for_guest: int, seed_value := 11) -> Dictionary:
	var port := _next_port()
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(port, secret, "127.0.0.1"), OK, "Host gestartet")
	var client := NetClient.new()
	var code := NetCode.encode("127.0.0.1", port, secret)
	eq(client.join(code, "  Anna  "), "", "Gast verbindet sich")
	check(_pump([host, client], func(): return client.is_up()), "Gast ist in der Lobby")
	var g := _new_game(seed_value)
	var seats: Array = []
	for i in 4:
		seats.append({"people": P4[i], "name": "Anna" if i == seat_for_guest else "", "bot": i != seat_for_guest, "level": "medium"})
	var gid: int = host.guests.keys()[0] if not host.guests.is_empty() else -1
	host.begin_game(g, {gid: seat_for_guest}, {"seats": seats, "options": {"board": "standard"}})
	check(_pump([host, client], func(): return client.game != null), "Gast hat die Partie")
	return {"host": host, "client": client, "game": g, "code": code, "secret": secret, "port": port, "gid": gid}


## Kommt vom Host eine Weile nichts (Leitung hängt, noch keine Trennung), meldet der Gast „hakt“; mit der
## nächsten Nachricht ist es vorbei. Der Gast fragt dafür in der Partie jede Sekunde nach (ping/pong).
func test_stall() -> void:
	var s := _session(1, 41)
	var host: NetHost = s.host
	var client: NetClient = s.client
	var ev: Array = []
	client.stall.connect(func(a): ev.append(a))
	check(_pump([host, client], func(): return false, 2200) == false and ev.is_empty(), "Host antwortet: kein Aussetzer")
	# Nur der Gast arbeitet: Der Host schweigt.
	check(_pump([client], func(): return client.stalled, NetProto.STALL_MS + WAIT_MS), "Gast meldet den Aussetzer")
	check(client.is_up(), "dabei noch keine Trennung")
	check(_pump([host, client], func(): return not client.stalled), "nächste Nachricht: Aussetzer vorbei")
	eq(ev, [true, false], "je eine Meldung an und aus")
	# Umgekehrt: Der Gast schweigt, der Host merkt es.
	var hev: Array = []
	host.guest_stall.connect(func(gid, a): hev.append([gid, a]))
	check(host._quiet_until.has(int(s.gid)), "nach dem Anfangsstand darf der Gast kurz schweigen (Bildschirm bauen)")
	host._quiet_until.clear()
	check(_pump([host], func(): return host.stalled.has(int(s.gid)), NetProto.STALL_MS + WAIT_MS), "Host meldet den Aussetzer des Gastes")
	check(host.is_online(int(s.gid)), "Gast gilt noch als verbunden")
	check(_pump([host, client], func(): return host.stalled.is_empty()), "Gast meldet sich wieder: vorbei")
	eq(hev, [[int(s.gid), true], [int(s.gid), false]], "Host: je eine Meldung an und aus")
	client.close()
	host.close()


## Gemerkte Kennung je Code: Wer das Spiel neu startet und denselben Code eingibt, kommt auf seinen Platz zurück.
func test_rejoin_token() -> void:
	var OnlineSession = load("res://scripts/net/online_session.gd")
	var old: String = OnlineSession.rejoin_path
	OnlineSession.rejoin_path = "user://net_test_rejoin_%d.json" % OS.get_process_id()
	eq(OnlineSession.token_for("ABCDEF"), "", "anfangs nichts gemerkt")
	OnlineSession.remember_token("ABCDEF", "t1")
	OnlineSession.remember_token("GHJKMN", "t2")
	eq(OnlineSession.token_for("ABCDEF"), "t1", "Kennung zum Code")
	eq(OnlineSession.token_for("GHJKMN"), "t2", "zweiter Code eigene Kennung")
	OnlineSession.remember_token("ABCDEF", "t3")
	eq(OnlineSession.token_for("ABCDEF"), "t3", "neue Kennung ersetzt die alte")
	# Alte Einträge und kaputte Dateien verfallen.
	var f := FileAccess.open(OnlineSession.rejoin_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"ABCDEF": {"token": "alt", "at": 0}, "X": "kaputt"}))
	f.close()
	eq(OnlineSession.token_for("ABCDEF"), "", "abgelaufene Kennung gilt nicht")
	eq(OnlineSession.last_room(), "", "abgelaufen: kein Code vom letzten Mal")
	# Code vom letzten Mal (Vorschlag in „Online beitreten“): der zuletzt benutzte, solange er gilt.
	var now := int(Time.get_unix_time_from_system())
	f = FileAccess.open(OnlineSession.rejoin_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"ABCDEF": {"token": "a", "at": now - 500}, "GHJKMN": {"token": "b", "at": now - 20}, "PQRSTV": {"token": "c", "at": now - 90}}))
	f.close()
	eq(OnlineSession.last_room(), "GHJKMN", "Code vom letzten Mal: der jüngste")
	# Atomar (safe_file.gd): Bricht ein Absturz das Schreiben ab, gilt die Sicherung bzw. die Zwischendatei.
	var SafeFile = load("res://scripts/core/safe_file.gd")
	SafeFile.delete(OnlineSession.rejoin_path)
	OnlineSession.remember_token("ABCDEF", "t5")
	OnlineSession.remember_token("GHJKMN", "t6")
	f = FileAccess.open(OnlineSession.rejoin_path, FileAccess.WRITE)
	f.store_string("{kein json")
	f.close()
	eq(OnlineSession.token_for("ABCDEF"), "t5", "abgeschnittene Datei: Sicherung gilt")
	SafeFile.delete(OnlineSession.rejoin_path)
	f = FileAccess.open(OnlineSession.rejoin_path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"ABCDEF": {"token": "t7", "at": now}}))
	f.close()
	eq(OnlineSession.token_for("ABCDEF"), "t7", "Absturz zwischen den Umbenennungen: Zwischendatei gilt")
	SafeFile.delete(OnlineSession.rejoin_path)
	f = FileAccess.open(OnlineSession.rejoin_path, FileAccess.WRITE)
	f.store_string("{kein json")
	f.close()
	eq(OnlineSession.token_for("ABCDEF"), "", "kaputte Datei ohne Sicherung: nichts gemerkt")
	SafeFile.delete(OnlineSession.rejoin_path)
	OnlineSession.rejoin_path = ""
	OnlineSession.remember_token("ABCDEF", "t4")
	eq(OnlineSession.token_for("ABCDEF"), "", "ohne Pfad wird nichts gespeichert")
	OnlineSession.rejoin_path = old


func test_wrong_code() -> void:
	var port := _next_port()
	var host := NetHost.new()
	eq(host.start(port, NetCode.new_code(), "127.0.0.1"), OK, "Host gestartet")
	var client := NetClient.new()
	var why := [""]
	client.closed.connect(func(w): why[0] = w)
	eq(client.join(NetCode.encode("127.0.0.1", port, NetCode.new_code()), "Eve"), "", "Verbindungsversuch mit falschem Code")
	check(_pump([host, client], func(): return why[0] != ""), "Verbindung wird beendet")
	eq(why[0], NetLink.WHY_BAD_CODE, "Grund: falscher Code")
	check(host.guests.is_empty() and not client.is_up(), "niemand ist in der Lobby")
	# Mehrere falsche Codes: Die Adresse wird gesperrt.
	for i in NetLink.MAX_FAILS:
		var c := NetClient.new()
		var done := [false]
		c.closed.connect(func(_w): done[0] = true)
		c.join(NetCode.encode("127.0.0.1", port, NetCode.new_code()), "Eve")
		_pump([host, c], func(): return done[0])
	var good := NetClient.new()
	var w2 := [""]
	good.closed.connect(func(w): w2[0] = w)
	good.join(NetCode.encode("127.0.0.1", port, NetCode.new_code()), "Eve")
	check(_pump([host, good], func(): return w2[0] != ""), "nach vielen falschen Codes: abgewiesen")
	eq(w2[0], NetLink.WHY_BUSY, "Adresse ist gesperrt")
	host.close()
	# Kein Host unter der Adresse.
	var lost := NetClient.new()
	var w3 := [""]
	lost.closed.connect(func(w): w3[0] = w)
	lost.join(NetCode.encode("127.0.0.1", _next_port(), NetCode.new_code()), "Niemand")
	check(_pump([lost], func(): return w3[0] != "", NetLink.CONNECT_TIMEOUT_MS + 3000), "ohne Host: Fehlermeldung statt Hängen")


## Ein Gast, der sich nicht ans Protokoll hält: rohe Verbindung mit dem richtigen Code.
func _raw_client(s: Dictionary) -> NetLink:
	var raw := NetLink.new()
	raw.start_client("127.0.0.1", int(s.port), s.secret)
	return raw


func test_bad_messages() -> void:
	var s := _session(3)
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	# Gültig geformte, aber unerlaubte Wünsche: abgelehnt, Zustand unverändert, Verbindung bleibt.
	var rej: Array = []
	client.rejected.connect(func(id, err): rej.append([id, err]))
	var before := SaveGame.state_hash(g)
	var not_me: bool = g.active != 3
	var ids: Array = []
	for a in [["end_turn", []], ["buy_dev", []], ["build_city", [0]], ["respond_trade", [true]], ["discard", [[9, 9, 9, 9, 9]]],
			["steal", [0]], ["play_dev", ["monopoly", {"res": 1}]], ["undo", []]]:
		ids.append(client.request(a[0], a[1]))
	check(_pump([host, client], func(): return rej.size() == ids.size()), "alle unerlaubten Wünsche werden abgelehnt (%d von %d)" % [rej.size(), ids.size()])
	eq(SaveGame.state_hash(g), before, "Zustand am Host unverändert")
	check(client.is_up() and not_me or client.is_up(), "Verbindung bleibt bestehen")
	# Verformte Nachrichten: sofort getrennt.
	for bad in [
		{"t": "act", "id": 1, "a": "debug_win", "args": [3]},
		{"t": "act", "id": 1, "a": "build_road", "args": [{"x": 1}]},
		{"t": "ev", "ev": [], "st": [], "fin": 0},
		{"t": "act", "id": 1, "a": "discard", "args": [[1, 1, 1, 1, 1, 1]]},
	]:
		var raw := _raw_client(s)
		var down := [""]
		var up := [false]
		raw.link_up.connect(func(): up[0] = true)
		raw.link_down.connect(func(w): down[0] = w)
		_pump([host, raw], func(): return up[0])
		# Erste Nachricht muss die Anmeldung sein: gleich die verformte schicken.
		raw._state = "ready"
		raw.send(0, bad)
		check(_pump([host, raw, client], func(): return down[0] != ""), "verformte Nachricht trennt: %s" % str(bad.get("a", bad.t)))
	eq(SaveGame.state_hash(g), before, "Zustand nach verformten Nachrichten unverändert")
	eq(host.guests.size(), 1, "nur der echte Gast ist da")
	# Partie läuft schon: ein weiterer Gast mit richtigem Code wird abgewiesen.
	var late := NetClient.new()
	var why := [""]
	late.closed.connect(func(w): why[0] = w)
	late.join(s.code, "Spät")
	check(_pump([host, late, client], func(): return why[0] != ""), "später Gast wird abgewiesen")
	eq(why[0], "Die Partie läuft schon.", "Grund: Partie läuft")
	# Flut: Ratenlimit trennt.
	var flood := _raw_client(s)
	var fdown := [""]
	var fup := [false]
	flood.link_up.connect(func(): fup[0] = true)
	flood.link_down.connect(func(w): fdown[0] = w)
	_pump([host, flood], func(): return fup[0])
	for i in 200:
		flood.send(0, {"t": "ping", "n": i})
	check(_pump([host, flood, client], func(): return fdown[0] != ""), "Nachrichtenflut wird getrennt")
	# Zu große Nachricht.
	var big := _raw_client(s)
	var bdown := [""]
	var bup := [false]
	big.link_up.connect(func(): bup[0] = true)
	big.link_down.connect(func(w): bdown[0] = w)
	_pump([host, big], func(): return bup[0])
	check(not big.send(0, {"t": "join", "v": 1, "name": "x".repeat(5000)}), "zu große Nachricht verlässt den Gast gar nicht")
	big._server.send(0, big._session.seal("x".repeat(5000).to_utf8_buffer()), ENetPacketPeer.FLAG_RELIABLE)
	check(_pump([host, big, client], func(): return bdown[0] != ""), "zu großes Paket wird getrennt")
	eq(SaveGame.state_hash(g), before, "Zustand nach allem unverändert")
	check(client.is_up(), "der echte Gast ist noch verbunden")
	host.close()


## Der Gast sieht nie fremde Kartenarten (außer nach Spielende).
func _leaks(client: NetClient) -> bool:
	var g = client.game
	if g.phase == Game.Phase.GAME_OVER:
		return false
	for i in g.players.size():
		if i == client.seat:
			continue
		for c in g.players[i].dev_cards:
			if c.type != "hidden":
				return true
	return g.dev_deck.any(func(c): return c != "hidden")


## Ganze Partie: drei Computer am Host, der Gast (Platz gs) spielt über das Netz mit einem eigenen Bot.
## stop_turn > 0: in diesem Zug anhalten (für den Wiederverbinden-Test).
func _play(s: Dictionary, gs: int, stop_turn := 0) -> Dictionary:
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	var hbot := Bot.new(77, Bot.load_weights())
	var gbot := Bot.new(78, Bot.load_weights())
	var st := {"waiting": false, "rejects": 0, "leak": false, "requests": 0, "steps": 0, "closed": ""}
	# Zwei Computer spielen über das Netz schneller, als das Ratenlimit für Menschen erlaubt.
	host.link.rate_burst = 1000000.0
	host.link.rate_per_sec = 1000000.0
	var on_closed := func(w): st.closed = w
	client.closed.connect(on_closed)
	var on_applied := func(msg):
		if msg.has("re"):
			st.waiting = false
		if _leaks(client):
			st.leak = true
	var on_rejected := func(_id, _err):
		st.waiting = false
		st.rejects += 1
	client.applied.connect(on_applied)
	client.rejected.connect(on_rejected)
	var until := Time.get_ticks_msec() + 120000
	while g.phase != Game.Phase.GAME_OVER and Time.get_ticks_msec() < until and client.is_up():
		if stop_turn > 0 and g.turn_number >= stop_turn and g.phase == Game.Phase.ROLL:
			break
		host.poll()
		client.poll()
		st.steps += 1
		var who := Bot.actor(g)
		if who != gs:
			hbot.step(g)
			continue
		if st.waiting:
			OS.delay_msec(1)
			continue
		# Der Gast entscheidet erst, wenn sein Spiegel den Stand des Hosts hat.
		if Bot.actor(client.game) != gs or client.game.phase != g.phase or client.game.turn_number != g.turn_number:
			OS.delay_msec(1)
			continue
		var r: Dictionary = gbot.step(client.game)
		if r.get("pending", false):
			st.waiting = true
			st.requests += 1
	_pump([host, client], func(): return _same_public(g, client.game))
	client.applied.disconnect(on_applied)
	client.closed.disconnect(on_closed)
	host.link.rate_burst = NetLink.RATE_BURST
	host.link.rate_per_sec = NetLink.RATE_PER_SEC
	eq(st.closed, "", "Verbindung hält die ganze Partie")
	client.rejected.disconnect(on_rejected)
	return st


## Öffentlicher Zustand am Host und beim Gast stimmen überein.
func _same_public(g: Game, m) -> bool:
	var a: Dictionary = NetView.state_for(g.snapshot(), -1, true)
	var b: Dictionary = NetView.state_for(m.snapshot(), -1, true)
	a.erase("undo")
	b.erase("undo")
	# Vergleich über sortiertes JSON: Die Reihenfolge der Schlüssel ist nach der Übertragung eine andere.
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)


func test_full_game() -> void:
	var s := _session(2, 23)
	var g: Game = s.game
	var client: NetClient = s.client
	eq(client.seat, 2, "Gast sitzt auf Platz 2")
	eq(client.game.players[2].people_id, P4[2], "Gast kennt sein Volk")
	eq(client.game.board.hexes.size(), g.board.hexes.size(), "Gast hat das Brett")
	# „Seit deinem Zug“ beim Gast: Aus den gefilterten Nachrichten passen die Gründe genau zur eigenen Hand.
	var rec := Recap.new()
	rec.begin(client.game, 2, client.open_res)
	var recap := {"boards": 0, "bad": []}
	# Ertrag beim Gast: Das Ereignis (Schild, Protokoll) nennt genau, was seine Hand und die der anderen dazubekam.
	var hands := func(): return client.game.players.map(func(p): return p.res.duplicate())
	var gain := {"last": hands.call(), "n": 0, "bad": []}
	client.game.event.connect(func(kind: String, d: Dictionary):
		var now: Array = hands.call()
		if kind == "produced":
			gain.n += 1
			for p in 4:
				if Res.add(gain.last[p], d.gains[p]) != now[p]:
					gain.bad.append([p, d.gains[p], gain.last[p], now[p]])
		if kind != "shortage":
			gain.last = now
		rec.note(kind, d, client.game)
		if kind != "turn":
			return
		if int(d.player) == 2 and int(d.turn) > 1:
			var b: Dictionary = rec.board(client.game)
			if not b.is_empty():
				recap.boards += 1
				if b.me.reasons.any(func(e): return e.why == "other") or Res.add(rec.res[2], rec.booked()) != client.game.players[2].res:
					recap.bad.append([d.turn, b.me])
		if int(d.turn) <= 1 or client.game.prev_in_turn(int(d.player)) == 2:
			rec.begin(client.game, 2, client.open_res))
	var st := _play(s, 2)
	check(recap.boards > 5, "Gast bekommt die Tafel „Seit deinem Zug“ (%d)" % recap.boards)
	eq(recap.bad.slice(0, 2), [], "Gast: Gründe passen zur eigenen Hand")
	check(gain.n > 10, "Gast sieht Erträge (%d)" % gain.n)
	eq(gain.bad.slice(0, 2), [], "Gast: angezeigter Ertrag = Hand")
	eq(g.phase, Game.Phase.GAME_OVER, "Partie zu Ende gespielt (Zug %d, %d Schritte)" % [g.turn_number, st.steps])
	check(g.winner >= 0, "es gibt einen Sieger")
	check(st.requests > 30, "der Gast hat über das Netz gespielt (%d Wünsche)" % st.requests)
	check(not st.leak, "der Gast hat nie fremde Karten oder den Stapel gesehen")
	check(_pump([s.host, client], func(): return client.game.phase == Game.Phase.GAME_OVER), "Gast sieht das Spielende")
	eq(client.game.winner, g.winner, "Gast kennt den Sieger")
	check(_same_public(g, client.game), "Zustand beim Gast stimmt mit dem Host überein")
	eq(client.game.total_vp(g.winner), g.total_vp(g.winner), "nach Spielende sieht der Gast alle Siegpunkte")
	print("    Partie: Zug %d, Sieger Platz %d, %d Wünsche des Gastes, %d abgelehnt" % [g.turn_number, g.winner, st.requests, st.rejects])
	s.host.close()


## Brett ohne Bild für den Online-Zeiger: merkt sich, was gezeigt wird.
class FakeView extends RefCounted:
	signal selection_changed(kind: String, id: int)
	var marks := {}

	func set_peer_mark(seat: int, kind: String, id: int, _c: Color, _label: String) -> bool:
		marks[seat] = [kind, id]
		return true

	func clear_peer_mark(seat: int) -> void:
		marks.erase(seat)


## Online-Zeiger: Gast wählt einen Platz → Host sieht ihn und umgekehrt; Drossel, Formprüfung, Aufräumen.
func test_pointer() -> void:
	eq(NetProto.check_client({"t": "ptr", "k": "vertex", "i": 3}), "", "Zeiger: gültige Nachricht")
	eq(NetProto.check_client({"t": "ptr", "k": "", "i": -1}), "", "Zeiger: keine Auswahl")
	for bad in [{"t": "ptr", "k": "city", "i": 3}, {"t": "ptr", "k": "vertex", "i": 200000}, {"t": "ptr", "k": "vertex", "i": "3"},
			{"t": "ptr", "k": "vertex", "i": 3, "p": 0}, {"t": "ptr", "k": "edge"}]:
		check(NetProto.check_client(bad) != "", "Zeiger abgelehnt: %s" % JSON.stringify(bad))
	var s := _session(1, 41)
	var host: NetHost = s.host
	var client: NetClient = s.client
	var turn := [1]
	var hv := FakeView.new()
	var cv := FakeView.new()
	var hp := NetPointer.new(hv, host, null)
	var cp := NetPointer.new(cv, null, client)
	hp.picker = func() -> int: return 0
	hp.local = func(p: int) -> bool: return p == 0
	cp.picker = func() -> int: return 1
	cp.local = func(p: int) -> bool: return p == 1
	for np in [hp, cp]:
		np.turn = func() -> int: return turn[0]
		np.look = func(p: int) -> Array: return [Color.WHITE, "P%d" % p]
	var both := func(): hp.tick(); cp.tick()
	# Gast am Zug wählt eine Ecke: Der Host zeigt sie.
	both.call()
	cv.selection_changed.emit("vertex", 5)
	cp.tick()
	check(_pump([host, client], func(): return hv.marks.get(1) == ["vertex", 5]), "Host sieht den Zeiger des Gastes")
	check(not cv.marks.has(1), "der Gast zeigt sich selbst keinen fremden Zeiger")
	# Drossel: 50 Wechsel in einer halben Sekunde → höchstens 6 Nachrichten (alle 100 ms), die letzte Stelle zählt.
	var sent0 := cp.sent
	var t0 := Time.get_ticks_msec() + 1000
	for k in 50:
		cv.selection_changed.emit("edge", k)
		cp.tick(t0 + k * 10)
	cp.tick(t0 + 600)
	check(cp.sent - sent0 <= 7, "Zeiger gedrosselt: %d Nachrichten für 50 Wechsel" % (cp.sent - sent0))
	check(_pump([host, client], func(): hp.tick(); return hv.marks.get(1) == ["edge", 49]), "die letzte Stelle kommt an (zu frühe wartet am Host)")
	# Nichts senden ohne Änderung.
	var sent1 := cp.sent
	for k in 5:
		cp.tick(t0 + 1000 + k * 200)
	eq(cp.sent, sent1, "ohne Änderung keine Nachricht")
	# Host verwirft, was zu schnell kommt, und Zeiger eines Platzes, der nicht am Zug ist.
	hp._guest_ms.clear()
	var now := Time.get_ticks_msec() + 20000
	hp._on_guest_pointer(int(s.gid), 1, "hex", 2, now)
	hp._on_guest_pointer(int(s.gid), 1, "hex", 3, now + 5)
	hp._on_guest_pointer(int(s.gid), 1, "hex", 5, now + 10)
	eq(hv.marks.get(1), ["hex", 2], "Host: zu schnelle Zeiger warten")
	hp.tick(now + 30)
	eq(hv.marks.get(1), ["hex", 2], "Host: vor Ablauf von MIN_MS bleibt es")
	hp.tick(now + NetPointer.MIN_MS)
	eq(hv.marks.get(1), ["hex", 5], "Host: danach gilt die neueste Stelle")
	turn[0] = 0
	hp.tick()
	check(not hv.marks.has(1), "Zugwechsel: Zeiger des Gastes verschwindet am Host")
	hp._guest_ms.clear()
	hp._on_guest_pointer(int(s.gid), 1, "hex", 4)
	check(not hv.marks.has(1), "Host zeigt keinen Zeiger eines Platzes, der nicht am Zug ist")
	# Der Mensch am Host wählt: Der Gast zeigt es.
	hv.selection_changed.emit("hex", 4)
	hp.tick(Time.get_ticks_msec() + 5000)
	check(_pump([host, client], func(): cp.tick(); return cv.marks.get(0) == ["hex", 4]), "Gast sieht den Zeiger des Hosts")
	hp.show(0, "hex", 4)
	check(not hv.marks.has(0), "der Host zeigt sich selbst keinen fremden Zeiger")
	# Abbruch der Auswahl: Der Zeiger verschwindet beim Gast.
	hv.selection_changed.emit("", -1)
	hp.tick(Time.get_ticks_msec() + 10000)
	check(_pump([host, client], func(): cp.tick(); return not cv.marks.has(0)), "Abbruch: Zeiger verschwindet beim Gast")
	# Zeiger vor dem Zugwechsel beim Gast (Spiegel hinkt nach): erscheint, sobald der Zug auch dort wechselt.
	cp._on_host_pointer(2, "vertex", 7)
	check(not cv.marks.has(2), "Zeiger eines Platzes, der hier noch nicht am Zug ist, wartet")
	turn[0] = 2
	cp.tick()
	eq(cv.marks.get(2), ["vertex", 7], "nach dem Zugwechsel erscheint er")
	# Verbindungsverlust: Der Host räumt den Zeiger des Gastes weg, der Gast alle.
	turn[0] = 1
	both.call()
	hp._guest_ms.clear()
	hp._on_guest_pointer(int(s.gid), 1, "vertex", 9)
	check(hv.marks.has(1), "Host zeigt den Zeiger des Gastes")
	cv.marks[0] = ["hex", 1]
	cp._shown[0] = true
	# Wie ein WLAN-Aussetzer: Leitung zu, die Sitzung des Gastes meldet den Abbruch.
	client.link.close()
	client._on_down("Die Verbindung wurde getrennt.")
	check(_pump([host], func(): return not hv.marks.has(1)), "Verbindung weg: Host räumt den Zeiger des Gastes")
	check(_pump([host, client], func(): cp.tick(); return cv.marks.is_empty()), "Verbindung weg: Gast räumt alle Zeiger")
	hp.close()
	cp.close()
	host.close()


func test_reconnect() -> void:
	var s := _session(1, 31)
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	_play(s, 1, 6)
	check(g.turn_number >= 6 and g.phase != Game.Phase.GAME_OVER, "Partie läuft (Zug %d)" % g.turn_number)
	var token := client.token
	var left := [-1]
	var back := [-1]
	host.guest_left.connect(func(gid, _w): left[0] = gid)
	host.guest_back.connect(func(gid): back[0] = gid)
	# Verbindung reißt ab (kein Abschied).
	client.link.close()
	check(_pump([host], func(): return left[0] == int(s.gid)), "Host bemerkt den Abbruch")
	check(host.guests.has(int(s.gid)) and not host.is_online(int(s.gid)), "Platz bleibt reserviert")
	eq(int(host.guests[int(s.gid)].seat), 1, "es ist derselbe Platz")
	# Inzwischen geht die Partie weiter (hier: ein Computer übernimmt den Platz für zwei Züge).
	var hbot := Bot.new(5, Bot.load_weights())
	var turn: int = g.turn_number
	for i in 3000:
		if g.turn_number >= turn + 2 or g.phase == Game.Phase.GAME_OVER:
			break
		hbot.step(g)
		host.poll()
	# Ein Fremder mit richtigem Code, aber ohne Kennung bekommt den Platz nicht.
	var thief := NetClient.new()
	var why := [""]
	thief.closed.connect(func(w): why[0] = w)
	thief.join(s.code, "Anna")
	check(_pump([host, thief], func(): return why[0] != ""), "Fremder ohne Kennung wird abgewiesen")
	check(not host.is_online(int(s.gid)), "Platz ist weiter frei für den echten Gast")
	# Der echte Gast kommt zurück. Der Host gibt ihm die Merkliste seines Platzes mit.
	var rec := Recap.new()
	rec.begin(g, 1, false)
	rec.note("built", {"player": 2, "kind": "road", "edge": 0}, g)
	host.recap_fn = func(seat): return rec.to_dict() if seat == 1 else {"falsch": seat}
	var started := [0]
	client.started.connect(func(): started[0] += 1)
	eq(client.rejoin(), "", "Gast verbindet sich neu")
	check(_pump([host, client], func(): return started[0] > 0), "Gast bekommt den aktuellen Stand")
	eq(back[0], int(s.gid), "Host erkennt den Gast wieder")
	eq([client.seat, client.token], [1, token], "gleicher Platz, gleiche Kennung")
	eq(client.game.turn_number, g.turn_number, "Stand ist aktuell")
	var back_rec := Recap.new()
	check(back_rec.from_dict(client.recap, client.game, 1, false), "Merkliste „Seit deinem Zug“ kommt mit")
	eq(back_rec.board(client.game).others.map(func(r): return [r.player, r.acts, r.res]), [[2, {"road": 1}, []]], "Merkliste: Straße, keine fremden Rohstoffe")
	check(_same_public(g, client.game), "Zustand stimmt nach dem Wiederverbinden")
	eq(client.game.players[1].dev_cards.size(), g.players[1].dev_cards.size(), "eigene Karten wieder da")
	var st := _play(s, 1)
	eq(g.phase, Game.Phase.GAME_OVER, "Partie nach dem Wiederverbinden zu Ende gespielt")
	check(not st.leak, "auch danach keine fremden Karten")
	check(_same_public(g, client.game), "Endzustand stimmt überein")
	host.close()


## Der Gastgeber bestätigt jeden Neuen: Ablehnen trennt, Annehmen lässt in die Lobby; wer schon angenommen
## war, kommt mit seiner Kennung ohne neue Nachfrage zurück.
func test_ask() -> void:
	var port := _next_port()
	var code := NetCode.new_code()
	var host := NetHost.new()
	host.ask_first = true
	eq(host.start(port, code, "127.0.0.1"), OK, "Host gestartet")
	var asked := []
	host.join_asked.connect(func(k, n): asked.append([k, n]))
	var eve := NetClient.new()
	var why := [""]
	var waits := [0]
	eve.closed.connect(func(w): why[0] = w)
	eve.wait_host.connect(func(): waits[0] += 1)
	eq(eve.join(NetCode.encode("127.0.0.1", port, code), "Eve"), "", "Fremde mit dem richtigen Code")
	check(_pump([host, eve], func(): return asked.size() == 1 and waits[0] == 1), "Gastgeber wird gefragt, Gast wartet")
	eq(str(asked[0][1]) if not asked.is_empty() else "", "Eve", "Name in der Anfrage")
	check(host.guests.is_empty() and not eve.is_up(), "vor der Antwort ist niemand in der Lobby")
	host.answer(int(asked[0][0]) if not asked.is_empty() else -1, false)
	check(_pump([host, eve], func(): return why[0] != ""), "abgelehnt: Verbindung endet")
	eq(why[0], NetHost.WHY_REFUSED, "Grund: der Gastgeber hat abgelehnt")
	check(host.guests.is_empty() and host.asks.is_empty(), "abgelehnter Gast ist nirgends")
	var anna := NetClient.new()
	anna.join(NetCode.encode("127.0.0.1", port, code), "Anna")
	check(_pump([host, anna], func(): return asked.size() == 2), "zweite Anfrage")
	host.answer(int(asked[1][0]) if asked.size() > 1 else -1, true)
	check(_pump([host, anna], func(): return anna.is_up()), "angenommen: Gast ist in der Lobby")
	eq(host.guests.size(), 1, "ein Gast in der Lobby")
	# Verbindung reißt in der Lobby ab: mit der Kennung zurück, ohne neue Nachfrage.
	anna.link.close()
	check(_pump([host], func(): return host.guests.is_empty()), "Lobby merkt den Abbruch")
	eq(anna.rejoin(), "", "Gast verbindet sich neu")
	check(_pump([host, anna], func(): return anna.is_up()), "zurück in der Lobby")
	eq(asked.size(), 2, "keine neue Nachfrage für einen schon angenommenen Gast")
	# Partie läuft: Neue kommen nicht hinein, auch nicht über eine Anfrage.
	var g := _new_game()
	var seats: Array = []
	for i in 4:
		seats.append({"people": P4[i], "name": "", "bot": i != 0, "level": "medium"})
	host.begin_game(g, {host.guests.keys()[0]: 0}, {"seats": seats, "options": {"board": "standard"}})
	var late := NetClient.new()
	var w2 := [""]
	late.closed.connect(func(w): w2[0] = w)
	late.join(NetCode.encode("127.0.0.1", port, code), "Spät")
	check(_pump([host, late, anna], func(): return w2[0] != ""), "während der Partie: abgewiesen")
	eq(asked.size(), 2, "während der Partie keine Anfrage")
	host.close()
