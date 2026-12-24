extends SceneTree
## Fuzz-Test der Online-Nachrichten: Ein Test-Gast schickt dem eigenen Host zufällige, zu große, abgeschnittene,
## falsch gepackte Nachrichten, alte Protokollversionen, Aktionen außerhalb seines Zugs, ungültige Rohstoff-Nummern,
## Felder und Ids, sehr viele Nachrichten je Sekunde und sehr lange Namen. Erwartet wird: Der Host stürzt nicht ab und
## hängt nicht, sein Zustand bleibt gültig, der Gast bekommt eine Ablehnung oder wird getrennt, und der Speicher wächst
## nicht. Alles läuft im selben Prozess über echte, verschlüsselte Verbindungen auf 127.0.0.1 (kein fremder Dienst).
## Aufruf (unter 3 Minuten):
##   godot --headless --audio-driver Dummy --path . -s res://tests/net_fuzz_test.gd [-- --seed=N]
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const Game = preload("res://scripts/core/game.gd")
const Bot = preload("res://scripts/ai/bot.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const NetPake = preload("res://scripts/net/net_pake.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetSicher = preload("res://scripts/net/net_sicher.gd")
const NetRules = preload("res://scripts/net/net_rules.gd")
const NetHost = preload("res://scripts/net/net_host.gd")
const NetClient = preload("res://scripts/net/net_client.gd")
const NetTransport = preload("res://scripts/net/net_transport.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const ABot = preload("res://scripts/archipel/a_bot.gd")
const ANetDesk = preload("res://scripts/archipel/a_net_desk.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
## Im Bereich, den der Einladungscode abbildet (NetCode.DEFAULT_PORT + 0..255), abseits von net_test.gd.
const PORT := 24850
const WAIT_MS := 30000


## Zählt jede Fehlerzeile im Log (auch Fehler der Engine, nicht nur Skriptfehler): Böswillige Eingaben dürfen
## das Log nicht füllen, sonst schreibt ein Angreifer mit jeder Nachricht eine Zeile auf die Platte des Hosts.
## Zwei Arten kommen aus der Engine und lassen sich aus dem Spiel heraus nicht verhindern; sie werden getrennt
## gezählt und dürfen je böswilliger Verbindung höchstens einmal auftreten (der Gast wird dabei getrennt):
## abgebrochene DTLS-Handschläge und kaputter Inhalt hinter einem gültigen zlib-Kopf.
class LogCount extends Logger:
	var count := 0
	var engine := 0
	var first := ""
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		if file.contains("mbed") or file.contains("stream_peer_gzip"):
			engine += 1
			_mutex.unlock()
			return
		count += 1
		if first == "":
			first = "%s (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function]
		_mutex.unlock()


var cfg: Dictionary
var passed := 0
var failed := 0
var rng := RandomNumberGenerator.new()
var _port := PORT
var _log := LogCount.new()


func _initialize() -> void:
	ErrorGuard.install()
	OS.add_logger(_log)
	cfg = Game.load_config()
	var seed_value := 20261223
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		if a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
	rng.seed = seed_value
	print("Seed %d" % seed_value)
	var t0 := Time.get_ticks_msec()
	for t in ["test_decode_fuzz", "test_unpack", "test_check_fuzz", "test_names", "test_rules_fuzz", "test_archipel_fuzz",
			"test_hello_fuzz", "test_hello_flood", "test_wire_fuzz", "test_acts_fuzz", "test_flood", "test_memory"]:
		var before := failed
		if only != "" and not t.contains(only):
			continue
		var logs := _log.count
		var engine := _log.engine
		_log.first = ""
		var t1 := Time.get_ticks_msec()
		call(t)
		eq(_log.count - logs, 0, "%s: keine Fehlerzeilen im Log (zuerst: %s)" % [t, _log.first])
		print("%s  %s  (%d ms, %d Engine-Zeilen)" % ["PASS" if failed == before else "FAIL", t, Time.get_ticks_msec() - t1, _log.engine - engine])
	print("NET_FUZZ Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen, %d s" % [passed, failed, (Time.get_ticks_msec() - t0) / 1000])
	OS.remove_logger(_log)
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
	while true:
		_port += 1
		var probe := PacketPeerUDP.new()
		if probe.bind(_port, "127.0.0.1") == OK:
			probe.close()
			return _port
	return _port


func _pump(nodes: Array, cond: Callable, ms := WAIT_MS) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		for n in nodes:
			n.poll()
		if cond.call():
			return true
		OS.delay_msec(1)
	return cond.call()


# --- Zufallsdaten -------------------------------------------------------------------

func _rand_bytes(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n)
	for i in n:
		out[i] = rng.randi() & 0xff
	return out


func _rand_int() -> int:
	match rng.randi() % 6:
		0:
			return rng.randi_range(-3, 8)
		1:
			return rng.randi_range(0, 200)
		2:
			return -rng.randi_range(1, 1 << 30)
		3:
			return rng.randi_range(0, 1 << 30)
		4:
			return [1 << 31, -(1 << 31), 1 << 62, 9007199254740993][rng.randi() % 4]
	return rng.randi_range(0, 100000)


func _rand_str() -> String:
	match rng.randi() % 5:
		0:
			return ""
		1:
			return "x".repeat(rng.randi_range(25, 400))
		2:
			return ["build_road", "roll", "end_turn", "guard", "monopoly", "debug_win", "restore", "_ready", "free", "queue_free",
				"set_script", "call", "callv", "get", "set"][rng.randi() % 15]
		3:
			return "\n\t\u0000[b]ä€😀\u202e"
	return str(rng.randi())


func _rand_val(depth := 0):
	match rng.randi() % (9 if depth < 3 else 6):
		0:
			return _rand_int()
		1:
			return rng.randf_range(-1e6, 1e6)
		2:
			return _rand_str()
		3:
			return rng.randi() % 2 == 0
		4:
			return null
		5:
			return [1.5, -0.0, 1e300, -1e300][rng.randi() % 4]
		6, 7:
			var a: Array = []
			for i in rng.randi() % 7:
				a.append(_rand_val(depth + 1))
			return a
	var d := {}
	for i in rng.randi() % 5:
		d[["give", "get", "victim", "res", "x", "1", "t"][rng.randi() % 7]] = _rand_val(depth + 1)
	return d


## Werte, wie sie ein Gast mit Absicht knapp neben die Regeln setzt (Typ meist richtig, Bereich oft nicht).
func _near_args(a: String) -> Array:
	var res := func(): return [rng.randi_range(-1, 3), rng.randi_range(0, 3), rng.randi_range(0, 3), rng.randi_range(0, 3), rng.randi_range(0, 99)]
	match a:
		"place_setup_settlement", "place_setup_road", "move_storm", "build_road", "build_settlement", "build_city", "build_free_road":
			return [rng.randi_range(-2, 400) if rng.randi() % 4 else rng.randi_range(0, 100000)]
		"steal":
			return [rng.randi_range(-1, 8)]
		"discard":
			return [res.call()]
		"bank_trade":
			return [rng.randi_range(-1, 5), rng.randi_range(-1, 5)]
		"propose_trade":
			return [rng.randi_range(-1, 8), res.call(), res.call()]
		"respond_trade":
			return [rng.randi() % 2 == 0] if rng.randi() % 2 else [rng.randi() % 2 == 0, rng.randi_range(-1, 40)]
		"play_dev":
			var t: String = NetProto.DEV_TYPES[rng.randi() % NetProto.DEV_TYPES.size()]
			var d := {}
			if t == "discovery":
				d = {"res": [rng.randi_range(-1, 5), rng.randi_range(-1, 5)]}
			elif t == "monopoly":
				d = {"res": rng.randi_range(-1, 5)}
			return [t, d]
		"use_ability":
			var d := {}
			for k in ["give", "get", "victim"]:
				if rng.randi() % 2:
					d[k] = rng.randi_range(-1, 8)
			return [d]
	return []


func _rand_action() -> Array:
	var a: String = NetProto.ACTIONS[rng.randi() % NetProto.ACTIONS.size()]
	if rng.randi() % 5 == 0:
		var args: Array = []
		for i in rng.randi() % 4:
			args.append(_rand_val())
		return [_rand_str() if rng.randi() % 3 == 0 else a, args]
	return [a, _near_args(a)]


# --- Ohne Leitung: Entpacken, Lesen, Prüfen ------------------------------------------

## Zufällige und verstümmelte Bytes: Lesen liefert ein Wörterbuch (leer = unbrauchbar), nie einen Absturz,
## und braucht für die größte Gast-Nachricht nur Bruchteile einer Millisekunde.
func test_decode_fuzz() -> void:
	var valid: Array = [
		{"t": "join", "v": NetProto.VERSION, "name": "Anna", "token": ""},
		{"t": "act", "id": 7, "a": "build_road", "args": [17]},
		{"t": "act", "id": 8, "a": "propose_trade", "args": [2, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]]},
		{"t": "do", "id": 9, "a": "build", "args": [3, "road"]},
		{"t": "lobby", "cmd": "pick", "v": 2},
		{"t": "ptr", "k": "vertex", "i": 12},
		{"t": "ping", "n": 4},
	]
	var bad := 0
	var slow := 0
	var t0 := Time.get_ticks_usec()
	var n := 6000
	for i in n:
		var data: PackedByteArray
		match i % 4:
			0:
				data = _rand_bytes(rng.randi_range(0, NetProto.MAX_CLIENT_BYTES + 64))
			1:
				data = NetLink._pack(NetProto.encode(valid[rng.randi() % valid.size()]))
				data = data.slice(0, rng.randi_range(0, data.size()))
			2:
				data = NetLink._pack(NetProto.encode(valid[rng.randi() % valid.size()]))
				for k in rng.randi_range(1, 6):
					if not data.is_empty():
						data[rng.randi() % data.size()] = rng.randi() & 0xff
			3:
				var m := {"t": _rand_str() if rng.randi() % 3 == 0 else ["act", "do", "join", "lobby", "ptr", "ping", "bye"][rng.randi() % 7]}
				for k in rng.randi() % 6:
					m[["id", "a", "args", "name", "v", "k", "i", "n", "token", "cmd"][rng.randi() % 10]] = _rand_val()
				data = NetLink._pack(NetProto.encode(m))
		var u0 := Time.get_ticks_usec()
		var msg := NetProto.decode(NetLink._unpack(data, NetProto.MAX_CLIENT_BYTES), NetProto.MAX_CLIENT_BYTES)
		if not msg.is_empty():
			var err := NetProto.check_client(msg)
			if err == "" and str(msg.t) == "act":
				NetProto.check_action(str(msg.a), msg.args)
		if Time.get_ticks_usec() - u0 > 20000:
			slow += 1
		if not msg is Dictionary:
			bad += 1
	var per := float(Time.get_ticks_usec() - t0) / n
	eq(bad, 0, "Lesen liefert immer ein Wörterbuch")
	eq(slow, 0, "keine Nachricht braucht über 20 ms zum Lesen")
	check(per < 2000.0, "im Mittel unter 2 ms je Nachricht (%.0f µs)" % per)
	# Grenzfälle der Verschachtelung und Zahlen.
	for text in ["[".repeat(1500), "{\"t\":\"x\",\"a\":" + "[".repeat(900) + "]".repeat(900) + "}",
			"{\"t\":\"x\",\"a\":" + "{\"a\":".repeat(300) + "1" + "}".repeat(300) + "}", "{\"t\":\"x\",\"n\":1e400}",
			"{\"t\":\"x\",\"n\":-1e400}", "{\"t\":\"x\",\"n\":NaN}", "{\"t\":1}", "{\"t\":\"" + "\\u0000".repeat(300) + "\"}",
			"{\"t\":\"act\",\"id\":1e20,\"a\":\"roll\",\"args\":[]}", "{\"t\":\"act\",\"id\":-0.0,\"a\":\"roll\",\"args\":[]}"]:
		var data: PackedByteArray = text.to_utf8_buffer()
		var msg := NetProto.decode(data, NetProto.MAX_CLIENT_BYTES)
		check(msg.is_empty() or NetProto.check_client(msg) != "" or msg.t == "act", "Grenzfall wird verworfen: %s…" % text.left(30))
	# Ungültiges UTF-8 (abgeschnittene Zeichen, Ersatzbytes) ist unbrauchbar, ohne das Log zu füllen.
	for raw in [PackedByteArray([0x7b, 0x22, 0x74, 0x22, 0x3a, 0x22, 0xc3, 0x22, 0x7d]), PackedByteArray([0xff, 0xfe, 0xfd]),
			PackedByteArray([0xed, 0xa0, 0x80]), PackedByteArray([0xf4, 0x90, 0x80, 0x80])]:
		eq(NetProto.decode(raw, NetProto.MAX_CLIENT_BYTES), {}, "ungültiges UTF-8 wird verworfen")


## Gepackte Nachrichten: Packbomben (kleines Paket, riesiger Inhalt) werden nach der Grenze abgebrochen,
## kaputte Pakete ergeben „unbrauchbar“, unbekannte Pack-Arten auch.
func test_unpack() -> void:
	for size in [NetProto.MAX_CLIENT_BYTES + 1, 64 * 1024, 4 * 1024 * 1024]:
		var big := PackedByteArray()
		big.resize(size)
		big.fill(0x20)
		var z := big.compress(FileAccess.COMPRESSION_DEFLATE)
		z.insert(0, NetLink.Pack.DEFLATE)
		var u0 := Time.get_ticks_usec()
		var out := NetLink._unpack(z, NetProto.MAX_CLIENT_BYTES)
		var us := Time.get_ticks_usec() - u0
		check(out.is_empty(), "Packbombe %d Bytes (gepackt %d): verworfen" % [size, z.size()])
		check(us < 50000, "Packbombe %d Bytes: schnell abgebrochen (%d µs)" % [size, us])
	var fit := PackedByteArray()
	fit.resize(NetProto.MAX_CLIENT_BYTES)
	fit.fill(0x20)
	var zf := fit.compress(FileAccess.COMPRESSION_DEFLATE)
	zf.insert(0, NetLink.Pack.DEFLATE)
	eq(NetLink._unpack(zf, NetProto.MAX_CLIENT_BYTES).size(), NetProto.MAX_CLIENT_BYTES, "genau an der Grenze: noch gültig")
	var good := NetLink._pack(NetProto.encode({"t": "act", "id": 1, "a": "propose_trade", "args": [2, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]], "pad": "a".repeat(300)}))
	eq(int(good[0]), NetLink.Pack.DEFLATE, "lange Nachricht wird gepackt")
	var plain := NetProto.encode({"t": "act", "id": 1, "a": "propose_trade", "args": [2, [1, 0, 0, 0, 0], [0, 1, 0, 0, 0]], "pad": "a".repeat(300)})
	for cut in [1, 2, 5, good.size() / 2, good.size() - 1]:
		var part := good.slice(0, cut)
		var o := NetLink._unpack(part, NetProto.MAX_CLIENT_BYTES)
		# Fehlt nur die Prüfsumme am Ende, ist der Inhalt vollständig (die Leitung ist ohnehin verschlüsselt und signiert).
		check(o.is_empty() or o == plain or NetProto.decode(o, NetProto.MAX_CLIENT_BYTES).is_empty(), "abgeschnitten nach %d Bytes: unbrauchbar oder vollständig" % cut)
	for kind in [2, 3, 127, 255]:
		var p := PackedByteArray([kind, 0x7b, 0x7d])
		check(NetLink._unpack(p, NetProto.MAX_CLIENT_BYTES).is_empty(), "unbekannte Pack-Art %d: unbrauchbar" % kind)
	for i in 400:
		var junk := _rand_bytes(rng.randi_range(0, 300))
		junk.insert(0, NetLink.Pack.DEFLATE)
		if NetLink._unpack(junk, NetProto.MAX_CLIENT_BYTES).size() > NetProto.MAX_CLIENT_BYTES:
			check(false, "zufällige Packdaten: höchstens die Grenze")


## Feldprüfung: nichts, was durchgeht, darf eine Form haben, die der Host nicht erwartet.
func test_check_fuzz() -> void:
	var leaks := 0
	for i in 20000:
		var act := _rand_action()
		var a: String = act[0]
		var args: Array = act[1]
		if NetProto.check_action(a, args) != "":
			continue
		if not a in NetProto.ACTIONS:
			leaks += 1
		for v in args:
			if v is float or v is String and a != "play_dev":
				leaks += 1
	eq(leaks, 0, "durchgelassene Aktionen haben nur erwartete Angaben")
	for m in [{"t": "join", "v": NetProto.VERSION - 1, "name": "Alt"}, {"t": "join", "v": 0, "name": "Alt"},
			{"t": "join", "v": NetProto.VERSION, "name": "x".repeat(NetProto.MAX_NAME + 1)},
			{"t": "join", "v": NetProto.VERSION, "name": "Anna", "token": "t".repeat(65)},
			{"t": "join", "v": NetProto.VERSION, "name": 5}, {"t": "join", "v": NetProto.VERSION, "name": ["Anna"]},
			{"t": "ptr", "k": "vertex", "i": 100001}, {"t": "ptr", "k": "vertex", "i": 3, "x": 1},
			{"t": "ping", "n": -1}, {"t": "do", "id": 1, "a": "a".repeat(41), "args": []}]:
		var err := NetProto.check_client(m)
		if m.t == "join" and m.get("v") is int and int(m.v) != NetProto.VERSION and err == "":
			continue  # alte Version: Form stimmt, der Host antwortet mit „verschiedene Spielversionen“
		check(err != "", "abgelehnt: %s" % JSON.stringify(m).left(80))


## Namen: Steuerzeichen, Zeilenumbrüche und unsichtbare Zeichen kommen nicht in die Lobby (sie würden Zeilen
## verschieben oder den Namen verstecken); was übrig bleibt, ist höchstens MAX_LEN Zeichen lang.
func test_names() -> void:
	for raw in ["Anna\nBen", "\n\n\n\nX", "A\tB", "\u0000Eve", "\u200b\u200b", "\u202eanna", "Bob\r\n", " \u3000 ", "Z\u0007"]:
		var c := PlayerNames.clean(raw)
		var bad := false
		for ch in c:
			var u := ch.unicode_at(0)
			if u < 32 or (u >= 127 and u < 160) or u in [0x200b, 0x200c, 0x200d, 0x200e, 0x200f, 0x2028, 0x2029, 0x202a, 0x202b, 0x202c, 0x202d, 0x202e, 0x2060, 0xfeff, 0x3000]:
				bad = true
		check(not bad, "Name ohne Steuerzeichen: %s -> %s" % [raw.c_escape(), c.c_escape()])
	eq(PlayerNames.clean("Anna\nBen"), "Anna Ben", "Zeilenumbruch wird zum Leerzeichen")
	eq(PlayerNames.clean("Jörg Ü"), "Jörg Ü", "Umlaute bleiben")
	check(PlayerNames.clean("x".repeat(500)).length() <= PlayerNames.MAX_LEN, "lange Namen werden gekürzt")


# --- Ohne Leitung: Regelkern gegen zufällige Wünsche -----------------------------------

## Zustand gültig: keine negativen Rohstoffe, Platz am Zug vorhanden.
func _valid(g: Game) -> String:
	if int(g.active) < 0 or int(g.active) >= g.players.size():
		return "Platz am Zug %d" % g.active
	for x in g.bank:
		if int(x) < 0:
			return "Bank %s" % str(g.bank)
	for p in g.players:
		for x in p.res:
			if int(x) < 0:
				return "Rohstoffe %s" % str(p.res)
	return ""


## Klassisch: Zufällige und knapp danebengesetzte Wünsche aller Plätze zwischen echten Zügen eines Computers.
## Abgelehnt heißt: Zustand unverändert. Der Zustand bleibt in jedem Schritt gültig.
func test_rules_fuzz() -> void:
	var tries := 0
	var accepted := 0
	var changed := 0
	var invalid := ""
	for game_no in 3:
		var g := Game.new()
		g.setup(cfg, P4, 300 + game_no)
		var bot := Bot.new(7 + game_no)
		for step in 260:
			if g.phase == Game.Phase.GAME_OVER:
				break
			for k in 8:
				var act := _rand_action()
				var seat := rng.randi_range(-1, 4)
				var before := SaveGame.state_hash(g)
				tries += 1
				var r: Dictionary = NetRules.apply(g, seat, str(act[0]), act[1])
				if r.ok:
					accepted += 1
				elif SaveGame.state_hash(g) != before and str(act[0]) != "respond_trade":
					changed += 1
					if changed <= 3:
						print("    abgelehnt, aber verändert: Platz %d %s %s (%s)" % [seat, act[0], str(act[1]), r.err])
				var v := _valid(g)
				if v != "" and invalid == "":
					invalid = "%s nach %s %s" % [v, act[0], str(act[1])]
			bot.step(g)
	check(tries > 5000, "viele Wünsche geprüft (%d, davon %d ausgeführt)" % [tries, accepted])
	eq(changed, 0, "abgelehnte Wünsche ändern nichts")
	eq(invalid, "", "Zustand bleibt gültig")


## Archipel: Name und Angaben kommen aus der Liste des Regelkerns; zufällige Wünsche aller Plätze.
func test_archipel_fuzz() -> void:
	var names: Array = NetArchipel.actions().keys()
	names.append_array(NetArchipel.DESK.keys())
	names.append_array(["restore", "debug_win", "setup", "_init", "free", "set_script", "call"])
	var tries := 0
	var changed := 0
	for game_no in 2:
		var g := AGame.new()
		g.setup(AGame.load_config(), P4, 40 + game_no, ["Anna", "Ben", "Cleo", "Dora"])
		var kit := NetArchipel.new(g)
		kit.desk = ANetDesk.new(g)
		var bot := ABot.new(3 + game_no)
		for step in 160:
			if g.phase == AGame.Phase.GAME_OVER:
				break
			for k in 8:
				var a: String = names[rng.randi() % names.size()]
				var args: Array = []
				var info: Dictionary = NetArchipel.actions().get(a, {})
				if not info.is_empty() and rng.randi() % 2:
					for spec in info.args:
						match int(spec[1]):
							TYPE_INT:
								args.append(rng.randi_range(-1, 60) if rng.randi() % 3 else _rand_int())
							TYPE_BOOL:
								args.append(rng.randi() % 2 == 0)
							TYPE_ARRAY:
								args.append([rng.randi_range(-1, 3), rng.randi_range(0, 3), rng.randi_range(0, 3), rng.randi_range(0, 3), rng.randi_range(0, 3)])
							_:
								args.append(_rand_val())
				else:
					for i in rng.randi() % 4:
						args.append(_rand_val())
				var seat := g.current if rng.randi() % 2 else rng.randi_range(-1, 4)
				var before := JSON.stringify(kit.snap())
				tries += 1
				var r: Dictionary = kit.apply(seat, a, args)
				if not r.ok and JSON.stringify(kit.snap()) != before:
					changed += 1
					if changed <= 3:
						print("    abgelehnt, aber verändert: Platz %d %s %s (%s)" % [seat, a, str(args), r.err])
			bot.step(g)
	check(tries > 1500, "viele Archipel-Wünsche geprüft (%d)" % tries)
	eq(changed, 0, "abgelehnte Archipel-Wünsche ändern nichts")


# --- Über die Leitung -----------------------------------------------------------------

## Host mit klassischer Partie und ein angemeldeter Gast auf Platz 3 (nicht am Zug: Platz 0 setzt gerade).
func _session() -> Dictionary:
	var port := _next_port()
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(port, secret, "127.0.0.1"), OK, "Host gestartet")
	var client := NetClient.new()
	eq(client.join(NetCode.encode("127.0.0.1", port, secret), "Anna"), "", "Gast verbindet sich")
	check(_pump([host, client], func(): return client.is_up()), "Gast ist in der Lobby")
	var g := Game.new()
	g.setup(cfg, P4, 11)
	var seats: Array = []
	for i in 4:
		seats.append({"people": P4[i], "name": "Anna" if i == 3 else "", "bot": i != 3, "level": "medium"})
	var gid: int = host.guests.keys()[0] if not host.guests.is_empty() else -1
	host.begin_game(g, {gid: 3}, {"seats": seats, "options": {"board": "standard"}})
	check(_pump([host, client], func(): return client.game != null), "Gast hat die Partie")
	return {"host": host, "client": client, "game": g, "secret": secret, "port": port, "gid": gid}


## Rohe Verbindung (DTLS + ENet) ohne Anmeldung: Was darüber kommt, bestimmt der Test.
## Zustellsicherung je roher Verbindung (wie ein echter Gast: Teile, Quittungen), Schlüssel: die Verbindung.
var _raw_rel := {}


## Nachricht über die Zustellsicherung schicken (so kommt seit Version 4 alles beim Host an).
func _raw_send(raw: Array, data: PackedByteArray) -> void:
	for f in _raw_rel[raw[0]].sende(data, Time.get_ticks_msec()):
		raw[1].send(0, f, NetLink.ROH)


func _raw_enet(port: int) -> Array:
	var conn := ENetConnection.new()
	_raw_rel[conn] = NetSicher.new(8 * 1024 * 1024)
	conn.create_host(1, 1)
	conn.dtls_client_setup("inselvoelker", TLSOptions.client_unsafe(NetTransport.cert()))
	var peer := conn.connect_to_host("127.0.0.1", port, 1)
	return [conn, peer]


## Rohe Verbindung bis zur Antwort des Hosts abarbeiten: liefert die Antwort (leer) und ob getrennt wurde.
func _raw_run(host: NetHost, raw: Array, cond: Callable, ms := 8000) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		host.poll()
		_raw_service(raw)
		if cond.call(raw):
			return
		OS.delay_msec(1)


## Ereignisse der rohen Verbindung abholen (Art, bei Empfang danach das Paket).
func _raw_service(raw: Array) -> void:
	var conn: ENetConnection = raw[0]
	for i in 32:
		var ev: Array = conn.service(0)
		if ev[0] == ENetConnection.EVENT_NONE or ev[0] == ENetConnection.EVENT_ERROR:
			break
		raw.append(ev[0])
		if ev[0] == ENetConnection.EVENT_RECEIVE:
			var pkt: PackedByteArray = ev[1].get_packet()
			var magic := NetProto.MAGIC.to_ascii_buffer()
			if pkt.size() == magic.size() + 1 and pkt.slice(0, magic.size()) == magic:
				raw.append(pkt)  # Absage im alten Format
			else:
				raw.append_array(_raw_rel[conn].empfange(pkt, Time.get_ticks_msec()))
	if raw[1].get_state() == ENetPacketPeer.STATE_CONNECTED:
		for f in _raw_rel[conn].takt(Time.get_ticks_msec()):
			raw[1].send(0, f, NetLink.ROH)


func _connected(raw: Array) -> bool:
	return raw.has(ENetConnection.EVENT_CONNECT)


func _done(raw: Array) -> bool:
	return raw.has(ENetConnection.EVENT_DISCONNECT)


## Anmeldung von Hand: falsche Kennung, alte Protokollversionen, abgeschnittene und zu lange Pakete, Unsinn
## statt des Schlüsselwerts. Jeder Versuch wird abgewiesen, der echte Gast spielt weiter.
func test_hello_fuzz() -> void:
	var s := _session()
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	var before := SaveGame.state_hash(g)
	var magic := NetProto.MAGIC.to_ascii_buffer()
	var sid := _rand_bytes(NetLink.SID_BYTES)
	var pake = NetPake.new(s.secret, sid)
	var cases := {}
	var old := magic.duplicate()
	old.append(NetProto.VERSION - 1)
	old.append_array(sid)
	old.append_array(pake.public)
	# Ein Gast mit älterer Version kennt die Zustellsicherung nicht: Er schickt roh und bekommt die Absage roh.
	cases["alte Version %d" % (NetProto.VERSION - 1)] = [old, NetLink.Hello.VERSION, true]
	cases["roh: abgeschnitten"] = [magic.duplicate(), -1, true]
	cases["roh: Unsinn"] = [PackedByteArray([1, 2, 3, 4, 5, 6, 7]), -1, true]
	var half := PackedByteArray([NetSicher.Art.TEIL, 0, 0])
	cases["roh: halbes Teil"] = [half, -1, true]
	var future := magic.duplicate()
	future.append(NetProto.VERSION + 1)
	future.append_array(sid)
	future.append_array(pake.public)
	cases["neuere Version"] = [future, NetLink.Hello.VERSION]
	var wrong := "IVO0".to_ascii_buffer()
	wrong.append(NetProto.VERSION)
	wrong.append_array(sid)
	wrong.append_array(pake.public)
	cases["falsche Kennung"] = [wrong, -1]
	var short := magic.duplicate()
	short.append(NetProto.VERSION)
	short.append_array(sid.slice(0, 5))
	cases["abgeschnitten"] = [short, -1]
	var junk_point := magic.duplicate()
	junk_point.append(NetProto.VERSION)
	junk_point.append_array(sid)
	var zeros := PackedByteArray()
	zeros.resize(NetPake.POINT_BYTES)
	junk_point.append_array(zeros)
	cases["Schlüsselwert null"] = [junk_point, -1]
	var junk2 := magic.duplicate()
	junk2.append(NetProto.VERSION)
	junk2.append_array(sid)
	var ff := PackedByteArray()
	ff.resize(NetPake.POINT_BYTES)
	ff.fill(0xff)
	junk2.append_array(ff)
	# Bei X25519 ist jeder 32-Byte-Wert ein Punkt: Der Host antwortet, der Gast kann danach nichts entschlüsseln.
	cases["Schlüsselwert ungültig"] = [junk2, NetLink.Hello.OK]
	cases["zu lang"] = [_rand_bytes(NetProto.MAX_CLIENT_BYTES + 500), -1]
	var huge := PackedByteArray()
	huge.resize(4 * 1024 * 1024)
	cases["riesig 4 MB"] = [huge, -1]
	cases["leer"] = [PackedByteArray(), -1]
	for i in 3:
		cases["Zufall %d" % i] = [_rand_bytes(rng.randi_range(1, 200)), -1]
	for name in cases:
		var raw := _raw_enet(int(s.port))
		_raw_run(host, raw, _connected)
		if not check(_connected(raw), "%s: Verbindung steht" % name):
			continue
		var m0 := OS.get_static_memory_usage()
		if cases[name].size() > 2:
			raw[1].send(0, cases[name][0], ENetPacketPeer.FLAG_RELIABLE)
		else:
			_raw_send(raw, cases[name][0])
		var want: int = cases[name][1]
		if want == NetLink.Hello.OK:
			_raw_run(host, raw, func(r): return r.any(func(x): return x is PackedByteArray), 10000)
		else:
			_raw_run(host, raw, _done, 10000)
			check(_done(raw), "%s: Host trennt" % name)
		if cases[name][0].size() > 100000:
			print("    %s: Speicher danach %+d KB" % [name, (OS.get_static_memory_usage() - m0) / 1024])
		if want >= 0:
			var got := -1
			for x in raw:
				if x is PackedByteArray and x.size() > magic.size() and x.slice(0, magic.size()) == magic:
					got = int(x[magic.size()])
			eq(got, want, "%s: klare Antwort" % name)
		if not _done(raw):
			raw[1].peer_disconnect_now()
		raw[0].flush()
		raw[0].destroy()
	# Eine Leitung, die Pakete verdoppelt (Relay): Die alte Anmeldung kommt nach der Anmeldung noch einmal an.
	# Das trennte den Gast; jetzt bleibt es ohne Folgen.
	_pump([host, client], func(): return host.link._peers.size() == 1, 3000)
	for id in host.link._peers.keys():
		var late := magic.duplicate()
		late.append(NetProto.VERSION)
		late.append_array(sid)
		late.append_array(pake.public)
		host.link._host_frame(id, host.link._peers[id], late)
	_pump([host, client], func(): return false, 300)
	check(client.is_up() and host.link._peers.size() == 1, "verdoppelte alte Anmeldung trennt den angemeldeten Gast nicht")
	eq(SaveGame.state_hash(g), before, "Zustand unverändert")
	check(client.is_up(), "der echte Gast ist noch verbunden")
	_pump([host, client], func(): return host.link._peers.size() == 1, 3000)
	eq(host.link._peers.size(), 1, "am Host nur der echte Gast")
	client.close()
	host.close()


## Viele Anmeldungen ohne Code, schnell hintereinander: Jede kostet den Host einen Schlüsselaustausch (Rechenzeit).
## Erwartet: Ab einer Grenze antwortet er „gerade keine Anmeldung“, ohne zu rechnen; er hängt nicht.
func test_hello_flood() -> void:
	var port := _next_port()
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(port, secret, "127.0.0.1"), OK, "Host gestartet")
	var magic := NetProto.MAGIC.to_ascii_buffer()
	var busy := 0
	var answered := 0
	var spent := 0
	var worst := 0
	var t0 := Time.get_ticks_msec()
	for i in 40:
		var raw := _raw_enet(port)
		_raw_run(host, raw, _connected, 4000)
		var sid := _rand_bytes(NetLink.SID_BYTES)
		var hello := magic.duplicate()
		hello.append(NetProto.VERSION)
		hello.append_array(sid)
		hello.append_array(_rand_bytes(NetPake.POINT_BYTES))
		_raw_send(raw, hello)
		var answer := func(r: Array) -> bool: return r.any(func(x): return x is PackedByteArray)
		var until := Time.get_ticks_msec() + 4000
		while Time.get_ticks_msec() < until and not answer.call(raw):
			var p0 := Time.get_ticks_usec()
			host.poll()
			var d := Time.get_ticks_usec() - p0
			spent += d
			worst = maxi(worst, d)
			_raw_service(raw)
			OS.delay_msec(1)
		for x in raw:
			if x is PackedByteArray and x.size() >= magic.size() + 1 and x.slice(0, magic.size()) == magic:
				answered += 1
				if int(x[magic.size()]) == NetLink.Hello.BUSY:
					busy += 1
		if not _done(raw):
			raw[1].peer_disconnect_now()
		raw[0].flush()
		raw[0].destroy()
	print("    40 Anmeldungen ohne Code: %d beantwortet, %d abgewiesen, Host rechnete %d ms (längster Durchlauf %d ms), %d ms gesamt" % [answered, busy, spent / 1000, worst / 1000, Time.get_ticks_msec() - t0])
	var secs := float(Time.get_ticks_msec() - t0) / 1000.0
	var limit := int(NetLink.HELLO_BURST + NetLink.HELLO_PER_SEC * secs) + 1
	eq(answered, 40, "jede Anmeldung bekommt eine Antwort")
	check(answered - busy <= limit, "höchstens %d durchgerechnet (Grenze), es waren %d" % [limit, answered - busy])
	check(busy > 0, "ab der Grenze: „gerade keine Anmeldung“ (%d von 40)" % busy)
	# Ein echter Gast kommt nach der Wartezeit wieder an.
	if "_hellos" in host.link:
		host.link._hellos.clear()
	var c := NetClient.new()
	c.join(NetCode.encode("127.0.0.1", port, secret), "Anna")
	check(_pump([host, c], func(): return c.is_up()), "danach kommt ein echter Gast an")
	c.close()
	host.close()


## Verschlüsselt verbunden und angemeldet, dann Unsinn: zufällige Bytes, verstümmelte und falsch gepackte
## Nachrichten, Packbomben, Nachrichten des Hosts. Jede trennt nur diesen Gast; der Host läuft weiter.
func test_wire_fuzz() -> void:
	var s := _session()
	var host: NetHost = s.host
	var g: Game = s.game
	var before := SaveGame.state_hash(g)
	var bomb := PackedByteArray()
	bomb.resize(1 << 20)
	bomb.fill(0x5b)
	var zb := bomb.compress(FileAccess.COMPRESSION_DEFLATE)
	zb.insert(0, NetLink.Pack.DEFLATE)
	var payloads := {
		"Packbombe 1 MB": zb,
		"unbekannte Pack-Art": PackedByteArray([7, 0x7b, 0x7d]),
		"leer": PackedByteArray(),
		"nur Pack-Byte": PackedByteArray([NetLink.Pack.DEFLATE]),
		"kein JSON": NetLink._pack("{\"t\":\"act\",".to_utf8_buffer()),
		"JSON-Liste": NetLink._pack("[1,2,3]".to_utf8_buffer()),
		"Host-Nachricht": NetLink._pack(NetProto.encode({"t": "init", "state": {}})),
		"Ereignisse": NetLink._pack(NetProto.encode({"t": "ev", "ev": [], "st": {}})),
		"Lobby mit Unsinn": NetLink._pack(NetProto.encode({"t": "lobby", "cmd": "start", "v": 999})),
		"Aktion mit Kommazahl": NetLink._pack(NetProto.encode({"t": "act", "id": 1, "a": "build_road", "args": [1.5]})),
		"Aktion mit Riesenzahl": NetLink._pack(NetProto.encode({"t": "act", "id": 1, "a": "build_road", "args": [1e18]})),
		"Zeiger mit Extra": NetLink._pack(NetProto.encode({"t": "ptr", "k": "edge", "i": 1, "z": 1})),
	}
	for i in 3:
		payloads["Zufall %d" % i] = _rand_bytes(rng.randi_range(1, 1500))
	for name in payloads:
		# Statt der Anmeldung kommt gleich der Unsinn (verschlüsselt mit dem richtigen Code).
		var raw := NetLink.new()
		raw.start_client("127.0.0.1", int(s.port), s.secret)
		var why := [""]
		raw.link_down.connect(func(w): why[0] = w if w != "" else "getrennt")
		var payload: PackedByteArray = payloads[name]
		raw.link_up.connect(func(): raw._out(raw._server, raw._rel, raw._session.seal(payload)))
		_pump([host, raw, s.client], func(): return why[0] != "", 15000)
		check(why[0] != "", "%s: Gast wird getrennt (%s)" % [name, why[0]])
		raw.close()
	eq(SaveGame.state_hash(g), before, "Zustand unverändert")
	check(s.client.is_up(), "der echte Gast ist noch verbunden")
	_pump([host, s.client], func(): return host.link._peers.size() == 1, 3000)
	eq(host.link._peers.size(), 1, "am Host nur der echte Gast")
	s.client.close()
	host.close()


## Der angemeldete Gast (Platz 3, nicht am Zug) schickt viele gültig geformte Wünsche mit zufälligen Angaben:
## jeder bekommt eine Antwort (abgelehnt), der Zustand bleibt gleich, die Verbindung bleibt.
func test_acts_fuzz() -> void:
	var s := _session()
	var host: NetHost = s.host
	var client: NetClient = s.client
	var g: Game = s.game
	var before := SaveGame.state_hash(g)
	var rej := [0]
	var bad := [0]
	var why := [""]
	client.rejected.connect(func(_id, _err): rej[0] += 1)
	client.closed.connect(func(w): bad[0] += 1; why[0] = w)
	# 10 Wünsche je halbe Sekunde: unter dem Ratenlimit und unter der Grenze offener Wünsche (NetHost.MAX_QUEUE).
	var sent := 0
	for round in 14:
		var t0 := Time.get_ticks_msec()
		var n := 0
		while n < 10:
			var act := _rand_action()
			if NetProto.check_action(str(act[0]), act[1]) != "":
				continue
			client.request(str(act[0]), act[1])
			sent += 1
			n += 1
		_pump([host, client], func(): return rej[0] >= sent and Time.get_ticks_msec() - t0 >= 500, 6000)
	eq(rej[0], sent, "jeder Wunsch außerhalb des eigenen Zugs wird abgelehnt (%d)" % sent)
	eq(bad[0], 0, "Verbindung bleibt dabei bestehen (%s)" % why[0])
	eq(SaveGame.state_hash(g), before, "Zustand unverändert")
	# Fremde Zeiger und Lobby-Befehle in der Partie: still verworfen.
	for i in 10:
		client.link.send(0, {"t": "ptr", "k": "vertex", "i": rng.randi_range(-1, 100000)})
		client.link.send(0, {"t": "lobby", "cmd": "accept", "v": 1})
	_pump([host, client], func(): return false, 300)
	check(client.is_up(), "Zeiger und Lobby-Befehle trennen nicht")
	eq(SaveGame.state_hash(g), before, "Zustand weiter unverändert")
	client.close()
	host.close()


## Viele Nachrichten je Sekunde: Bis zur Grenze bleibt der Gast, darüber wird er getrennt; der Host hängt nicht.
func test_flood() -> void:
	var s := _session()
	var host: NetHost = s.host
	var client: NetClient = s.client
	var why := [""]
	client.closed.connect(func(w): why[0] = w)
	# Unter der Grenze: 20 je Sekunde, 2 s lang.
	for i in 40:
		client.link.send(0, {"t": "ping", "n": i})
		_pump([host, client], func(): return false, 50)
	check(why[0] == "" and client.is_up(), "20 Nachrichten je Sekunde: Gast bleibt (%s)" % why[0])
	# Flut: 2000 Nachrichten auf einmal.
	var t0 := Time.get_ticks_msec()
	for i in 2000:
		client.link.send(0, {"t": "ping", "n": i})
	var max_poll := 0
	var until := Time.get_ticks_msec() + 15000
	while why[0] == "" and Time.get_ticks_msec() < until:
		var p0 := Time.get_ticks_usec()
		host.poll()
		max_poll = maxi(max_poll, Time.get_ticks_usec() - p0)
		client.poll()
		OS.delay_msec(1)
	check(why[0] != "", "Flut wird getrennt (%s)" % why[0])
	check(max_poll < 100000, "Host hängt dabei nicht (längster Durchlauf %d ms)" % (max_poll / 1000))
	check(Time.get_ticks_msec() - t0 < 15000, "Trennung kommt rasch")
	_pump([host], func(): return host.link._peers.is_empty(), 3000)
	eq(host.link._peers.size(), 0, "Host hat den Gast vergessen")
	host.close()


## Viele kurze Verbindungen mit falschem Code, halbe Anmeldungen und Abbrüche: Danach hält der Host nichts mehr
## davon fest, und der Speicher wächst nicht.
func test_memory() -> void:
	var port := _next_port()
	var secret := NetCode.new_code()
	var host := NetHost.new()
	eq(host.start(port, secret, "127.0.0.1"), OK, "Host gestartet")
	var rounds := func(n: int):
		for i in n:
			var raw := _raw_enet(port)
			_raw_run(host, raw, _connected, 4000)
			if i % 2 == 0:
				raw[1].send(0, _rand_bytes(rng.randi_range(1, 60)), ENetPacketPeer.FLAG_RELIABLE)
				_raw_run(host, raw, _done, 4000)
			else:
				raw[1].peer_disconnect_now()
				_raw_run(host, raw, func(_r): return false, 30)
			raw[0].destroy()
		_pump([host], func(): return host.link._peers.is_empty(), 4000)
	rounds.call(10)
	var mem0 := OS.get_static_memory_usage()
	var engine0 := _log.engine
	rounds.call(40)
	check(_log.engine - engine0 <= 40, "höchstens eine Engine-Zeile je abgebrochener Verbindung (%d bei 40)" % (_log.engine - engine0))
	var grew := OS.get_static_memory_usage() - mem0
	eq(host.link._peers.size(), 0, "keine Verbindung bleibt hängen")
	check(host.link._fails.size() <= 2, "Liste falscher Versuche bleibt klein (%d)" % host.link._fails.size())
	eq(host.guests.size(), 0, "keine Gäste")
	eq(host.asks.size(), 0, "keine Anfragen")
	check(grew < 2 * 1024 * 1024, "Speicher wächst nicht nennenswert (%d KB)" % (grew / 1024))
	# Viele Gäste melden sich an und wieder ab: am Ende ist die Lobby leer.
	for i in 6:
		var c := NetClient.new()
		c.join(NetCode.encode("127.0.0.1", port, secret), "Gast%d" % i)
		_pump([host, c], func(): return c.is_up())
		c.close()
		_pump([host], func(): return host.guests.is_empty(), 4000)
	eq(host.guests.size(), 0, "Lobby nach An- und Abmelden leer")
	eq(host.link._peers.size(), 0, "keine Verbindung bleibt hängen")
	host.close()
