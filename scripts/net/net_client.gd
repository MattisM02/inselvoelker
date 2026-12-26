extends RefCounted
## Gast eines Online-Spiels: verbindet sich mit dem Einladungscode, hält den Spiegel der Partie (NetGame)
## und reicht die Nachrichten des Hosts weiter. Nachrichten des Hosts werden auf ihre Form geprüft, bevor
## sie den Spiegel ändern; eine unpassende Nachricht trennt die Verbindung.

const Game = preload("res://scripts/core/game.gd")
const NetGame = preload("res://scripts/net/net_game.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetCode = preload("res://scripts/net/net_code.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const NetAufbau = preload("res://scripts/net/net_aufbau.gd")
const NetDorf = preload("res://scripts/net/net_dorf.gd")

## In der Lobby angekommen (auch nach dem Wiederverbinden).
signal joined
## Verbunden; der Gastgeber muss den Beitritt noch bestätigen.
signal wait_host
## Verbindung gescheitert oder beendet.
signal closed(why: String)
## Lobby-Stand vom Host.
signal lobby(data: Dictionary)
## Partie beginnt oder wurde nach dem Wiederverbinden neu geladen: game, seat und info sind gesetzt.
signal started
## Partie vorbei oder abgebrochen: zurück in die Lobby.
signal ended(note: String)
## Würfel fliegen (Platz, Augen).
signal dice(seat: int, d: Array)
## Wunsch abgelehnt.
signal rejected(id: int, err: String)
## Neue Schritte warten in inbox (nur ohne auto_apply).
signal inbox_changed
signal note(text: String, data: Dictionary)
## Ein Schritt des Hosts wurde angewandt (msg.re = Nummer des eigenen Wunschs, falls es die Antwort darauf ist).
signal applied(msg: Dictionary)
## Zeiger des Spielers am Zug auf dem Brett (NetPointer); kind "" = keine Auswahl mehr.
signal pointer(seat: int, kind: String, id: int)
## Chatzeile vom Host (net_chat.gd).
signal chat(seat: int, text: String)
## Verbindung hakt (true: seit STALL_MS nichts vom Host) bzw. läuft wieder (false).
signal stall(active: bool)

const BALANCE := "res://data/balance.json"
## So lange wartet call_sync auf die Antwort des Hosts (nur Tests ohne Bildschirm; das Spiel wartet nie).
const SYNC_MS := 3000
## In der Partie fragt der Gast so oft nach, ob der Host noch antwortet, und meldet „hakt“, wenn so lange gar
## nichts mehr kam (getrennt wird erst nach DEAD_MS oder dem Zeitablauf von ENet).
const PING_MS := NetProto.PING_MS
const STALL_MS := NetProto.STALL_MS
## Kommt so lange gar nichts (der Host antwortet sonst jede Sekunde), gilt die Verbindung als tot, auch wenn ENet
## noch nicht getrennt hat: Nach Verlusten wartet ENet mit jeder Wiederholung doppelt so lange und eine Richtung
## kann minutenlang stumm bleiben (gemessen in tests/net_lag_test.gd). Der Gast trennt dann selbst; OnlineSession
## verbindet neu, der Host ersetzt die alte Verbindung und schickt den aktuellen Stand.
const DEAD_MS := 10000
## Nach dem Anfangsstand baut auch der Host seinen Spielbildschirm und antwortet so lange nicht: so viel länger warten.
const DEAD_GRACE_MS := 10000

var link := NetLink.new()
## Spiegel der Partie: NetGame (klassisch) oder der Archipel-Spiegel (NetArchipel.mirror_script).
var game = null
## "classic" oder "archipel".
var kind := "classic"
## Archipel: Alles abfragen, was zur Verbindung gehört (OnlineSession.poll); call_sync (Tests) wartet damit auf die Antwort.
var pump := Callable()
## Grund, aus dem der letzte call_sync scheiterte.
var sync_error := ""
var seat := -1
var gid := -1
var token := ""
var player_name := ""
var info := {}
var open_res := true
## Eigene Merkliste „Seit deinem Zug“ vom Host (beim Wiederverbinden); geprüft wird sie in Recap.from_dict.
var recap := {}
## Schritte des Hosts, die noch nicht angewandt sind ({ev, st, fin, re}).
var inbox: Array = []
## Schritte sofort anwenden (Tests, ohne Bildschirm). Der Spielbildschirm holt sie selbst ab (Animationen).
var auto_apply := true
var _code := {}
## Nummern der eigenen Wünsche, auf die der Host noch nicht geantwortet hat.
var _open := {}
## Archipel: Wünsche, deren Ergebnis der Spiegel schon selbst angewandt hat (Herstellen, Tausch mit der Bank):
## Nummer -> vorhergesagte Rückgabe. Ein vorhergesagter Beleg wird beim Eintreffen durch den des Hosts ersetzt.
var _guess := {}
## Archipel: letzter Endzustand vom Host. Lehnt er eine Vorhersage ab, gilt wieder dieser Stand.
var _confirmed := {}
var _next_id := 1
## Nummer des zuletzt geschickten Wunschs.
var last_id := -1
var _up := false
var _sync_id := -1
var _sync_ret = null
var _sync_done := false
var stalled := false
var _rx_at := 0
var _ping_at := 0
var _ping_n := 0
var _grace_until := 0
## Seit dem (Wieder-)Verbinden kam noch kein Anfangsstand: Schritte davor gehören zur alten Verbindung.
var _fresh := true


func _init() -> void:
	link.link_up.connect(_on_up)
	link.link_down.connect(_on_down)
	link.received.connect(_on_received)


## Mit einem Einladungscode beitreten. Liefert "" oder gleich einen Fehler (Tippfehler im Code).
func join(code_text: String, name: String) -> String:
	var c: Dictionary = NetCode.decode(code_text)
	if not c.ok:
		return str(c.err)
	_code = c
	player_name = name
	token = ""
	return _connect()


## Beitritt über einen Weg, der erst noch gefunden wird (kurzer Code): Name merken, verbunden wird später.
func prepare(name: String) -> void:
	player_name = name
	token = ""


## Über einen gefundenen Weg verbinden (auch erneut nach einem Abbruch; die Kennung bleibt).
func connect_route(ip: String, port: int, code: String) -> String:
	_code = {"ip": ip, "port": port, "code": code}
	return _connect()


## Nach einem Abbruch mit derselben Kennung zurück auf den eigenen Platz.
func rejoin() -> String:
	if _code.is_empty():
		return "Kein Code."
	return _connect()


func _connect() -> String:
	_up = false
	_fresh = true
	inbox.clear()
	_open.clear()
	_guess.clear()
	_confirmed = {}
	if link.start_client(str(_code.ip), int(_code.port), str(_code.code)) != OK:
		return NetLink.WHY_UNREACHABLE
	return ""


func is_up() -> bool:
	return _up


func close() -> void:
	if _up:
		link.send(0, {"t": "bye"})
	_up = false
	link.close()


func poll() -> void:
	link.poll()
	if not _up or game == null:
		return
	var now := Time.get_ticks_msec()
	if now - _ping_at >= PING_MS:
		_ping_at = now
		_ping_n += 1
		link.send(0, {"t": "ping", "n": _ping_n})
	if not stalled and _rx_at > 0 and now - _rx_at > STALL_MS:
		stalled = true
		stall.emit(true)
	if _rx_at > 0 and now - _rx_at > DEAD_MS and now > _grace_until:
		link.close()
		_on_down(NetLink.WHY_CLOSED)


## Aktionswunsch an den Host. Liefert die Nummer des Wunschs oder -1 ohne Verbindung.
func request(a: String, args: Array) -> int:
	if not _up:
		return -1
	var id := _next_id
	_next_id += 1
	if not link.send(0, {"t": "do" if kind != "classic" else "act", "id": id, "a": a, "args": args}):
		return -1
	_open[id] = Time.get_ticks_msec()
	last_id = id
	return id


## Archipel: Wunsch schicken, ohne auf die Antwort zu warten: Der Bildschirm bleibt flüssig, die Antwort kommt
## wie jeder Schritt des Hosts über inbox. true = unterwegs. guess: Rückgabe, die der Spiegel schon selbst
## vorhergesagt und angewandt hat; null = keine Vorhersage, der Bildschirm wartet auf die Antwort (busy).
func call_async(a: String, args: Array, guess = null) -> bool:
	var id := request(a, args)
	if id < 0:
		return false
	if guess != null:
		_guess[id] = guess
	return true


## Wartet der Bildschirm auf eine Antwort des Hosts (ein Wunsch ohne eigene Vorhersage ist unterwegs)?
func busy() -> bool:
	for id in _open:
		if not _guess.has(id):
			return true
	return false


## Archipel, nur Tests ohne Bildschirm: Wunsch schicken und die Antwort abwarten (höchstens SYNC_MS; der
## Hauptthread steht so lange). Liefert die Rückgabe des Regelkerns am Host (true oder ein Beleg) oder null,
## wenn der Host ablehnt oder nicht antwortet (sync_error). Danach ist der Spiegel auf dem Stand der Antwort.
func call_sync(a: String, args: Array, _guess_unused = null):
	sync_error = NetArchipel.NO_REPLY
	if _sync_id >= 0 or game == null:
		return null
	_drain()
	var id := request(a, args)
	if id < 0:
		return null
	_sync_id = id
	_sync_ret = null
	_sync_done = false
	var until := Time.get_ticks_msec() + SYNC_MS
	while not _sync_done and _up and Time.get_ticks_msec() < until:
		if pump.is_valid():
			pump.call()
		else:
			link.poll()
		if not _sync_done:
			OS.delay_usec(300)
	_sync_id = -1
	_open.erase(id)
	return _sync_ret if _sync_done else null


## Wartende Schritte des Hosts sofort anwenden.
func _drain() -> void:
	while game != null and not inbox.is_empty():
		var item: Dictionary = inbox.pop_front()
		if str(item.get("t", "")) == "ev" and not apply_batch(item):
			return


## Wartet noch ein eigener Wunsch auf die Antwort des Hosts?
func waiting() -> bool:
	return not _open.is_empty()


## Chatzeile an den Host (net_chat.gd). false ohne Leitung.
func send_chat(text: String) -> bool:
	return link != null and is_up() and link.send(0, {"t": "chat", "m": text})


static func _is_seat(v) -> bool:
	return (v is int or v is float) and int(v) >= 0 and int(v) < 8


func send_lobby(cmd: String, v := 0) -> void:
	if _up:
		link.send(0, {"t": "lobby", "cmd": cmd, "v": v})


func _on_up() -> void:
	link.send(0, {"t": "join", "v": NetProto.VERSION, "name": player_name, "token": token})


func _on_down(why: String) -> void:
	_up = false
	# Ab hier zeigt das Neuverbinden an, was los ist.
	stalled = false
	_rx_at = 0
	closed.emit(why)


func _fatal(why: String) -> void:
	_up = false
	link.close()
	closed.emit(why)


func _on_received(_id: int, msg: Dictionary) -> void:
	_rx_at = Time.get_ticks_msec()
	if stalled:
		stalled = false
		stall.emit(false)
	match str(msg.t):
		"welcome":
			if not msg.get("token") is String or not msg.get("gid") is int:
				_fatal("Ungültige Nachricht vom Host.")
				return
			token = msg.token
			gid = msg.gid
			player_name = str(msg.get("name", player_name))
			_up = true
			joined.emit()
		"wait":
			wait_host.emit()
		"lobby":
			lobby.emit(msg)
		"init":
			var err := _init_game(msg)
			if err != "":
				_fatal(err)
				return
			_fresh = false
			inbox.clear()
			_open.clear()
			_guess.clear()
			_confirmed = {}
			_grace_until = Time.get_ticks_msec() + DEAD_MS + DEAD_GRACE_MS
			started.emit()
		"ev":
			if _fresh:
				return  # vor dem Anfangsstand dieser Verbindung: Der bringt alles Bisherige mit
			if game == null or not _batch_ok(msg):
				_fatal("Ungültige Nachricht vom Host.")
				return
			inbox.append(msg)
			if _sync_id >= 0:
				# call_sync wartet: alles sofort anwenden; die Antwort auf den eigenen Wunsch beendet das Warten.
				_drain()
				if msg.get("re") is int and msg.re == _sync_id:
					sync_error = ""
					_sync_ret = msg.get("ret", true)
					_sync_done = true
			elif auto_apply:
				while not inbox.is_empty():
					if not apply_batch(inbox.pop_front()):
						return
			else:
				inbox_changed.emit()
		"dice":
			var d = msg.get("d")
			if d is Array and d.size() == 2 and d[0] is int and d[1] is int and msg.get("p") is int:
				var dd := [clampi(d[0], 1, 6), clampi(d[1], 1, 6)]
				dice.emit(int(msg.p), dd)
				# Der Spielbildschirm spielt den Wurf an der richtigen Stelle der Reihenfolge ab.
				if not auto_apply:
					inbox.append({"t": "dice", "p": int(msg.p), "d": dd})
					inbox_changed.emit()
		"rej":
			if msg.get("id") is int:
				_open.erase(msg.id)
				if _guess.has(msg.id):
					# Vorhersage abgelehnt: zurück auf den letzten Stand des Hosts (spätere Antworten bringen ihn ohnehin mit).
					_guess.erase(msg.id)
					if game != null and kind == "archipel" and not _confirmed.is_empty():
						game.apply_state(_confirmed)
				if msg.id == _sync_id:
					sync_error = str(msg.get("err", ""))
					_sync_done = true
			rejected.emit(int(msg.get("id", -1)) if msg.get("id") is int else -1, str(msg.get("err", "")))
		"end":
			game = null
			inbox.clear()
			ended.emit(str(msg.get("note", "")))
		"chat":
			if msg.get("m") is String and _is_seat(msg.get("p")):
				chat.emit(int(msg.p), str(msg.m))
		"ptr":
			var k = msg.get("k")
			if game != null and msg.get("p") is int and msg.p >= 0 and msg.p < 8 and k is String and k in ["", "vertex", "edge", "hex"] \
					and msg.get("i") is int and msg.i >= -1 and msg.i <= 100000:
				pointer.emit(int(msg.p), k, int(msg.i))
		"note":
			var data = msg.get("data", {})
			note.emit(str(msg.get("text", "")), data if data is Dictionary else {})


func _batch_ok(msg: Dictionary) -> bool:
	var st = msg.get("st")
	var ev = msg.get("ev")
	if not st is Array or not ev is Array or not msg.get("fin") is int or msg.fin < 0 or msg.fin >= st.size():
		return false
	for s in st:
		if not s is Dictionary:
			return false
	for e in ev:
		if not e is Array or e.size() != 3 or not e[0] is String or not e[1] is Dictionary or not e[2] is int \
				or e[2] < 0 or e[2] >= st.size():
			return false
	return true


## Einen Schritt des Hosts anwenden: je Ereignis erst der Zustand zu diesem Zeitpunkt, dann das Ereignis
## (Anzeige und Ton sehen genau, was sie lokal sähen); am Ende der Endzustand.
func apply_batch(msg: Dictionary) -> bool:
	if game == null:
		return false
	if msg.get("re") is int:
		_open.erase(msg.re)
		var g = _guess.get(msg.re)
		_guess.erase(msg.re)
		var ret = msg.get("ret")
		if g is Dictionary and ret is Dictionary:
			# Der vorhergesagte Beleg (z. B. in der Rückgängig-Liste der Werkbank) gilt jetzt so, wie der Host ihn ausstellte.
			g.clear()
			g.merge(ret)
	if kind != "classic":
		# Ein Zustand je Schritt: erst der neue Stand, dann die Ereignisse (Anzeige und Ton lesen ihn).
		# Aufbau: Der „Zustand“ ist die Mitschrift des Hosts seit dem letzten Schritt (b_replica.gd).
		if not game.apply_state(msg.st[msg.fin]):
			_fatal("Ungültiger Spielzustand vom Host.")
			return false
		_confirmed = msg.st[msg.fin]
		for e in msg.ev:
			game.emit_event(e[0], e[1])
		applied.emit(msg)
		return true
	for e in msg.ev:
		if not game.apply_state(msg.st[e[2]]):
			_fatal("Ungültiger Spielzustand vom Host.")
			return false
		game.emit_event(e[0], e[1])
	if not game.apply_state(msg.st[msg.fin]):
		_fatal("Ungültiger Spielzustand vom Host.")
		return false
	applied.emit(msg)
	return true


## Spiegel der Partie aus dem Anfangszustand bauen (Brett, Spieler, Zustand). "" oder Fehler.
func _init_game(msg: Dictionary) -> String:
	var st = msg.get("state")
	var inf = msg.get("info")
	if not st is Dictionary or not inf is Dictionary or not msg.get("seat") is int:
		return "Ungültige Nachricht vom Host."
	if str(st.get("mode", "")) == "dorf":
		var made: Array = NetDorf.mirror_from(st)
		if made[0] == null:
			return str(made[1])
		var count: int = made[0].players.size()
		if not inf.get("seats") is Array or inf.seats.size() != count or msg.seat < -1 or msg.seat >= count:
			return "Ungültige Nachricht vom Host."
		kind = "dorf"
		game = made[0]
		seat = msg.seat
		info = inf
		recap = {}
		return ""
	if str(st.get("mode", "")) == "aufbau":
		var made: Array = NetAufbau.mirror_from(st)
		if made[0] == null:
			return str(made[1])
		var count: int = made[0].players.size()
		if not inf.get("seats") is Array or inf.seats.size() != count or msg.seat < -1 or msg.seat >= count:
			return "Ungültige Nachricht vom Host."
		kind = "aufbau"
		game = made[0]
		seat = msg.seat
		info = inf
		recap = {}
		return ""
	if str(st.get("mode", "")) == "archipel":
		var made: Array = NetArchipel.mirror_from(st)
		if made[0] == null:
			return str(made[1])
		var count: int = made[0].players.size()
		if not inf.get("seats") is Array or inf.seats.size() != count or msg.seat < -1 or msg.seat >= count:
			return "Ungültige Nachricht vom Host."
		kind = "archipel"
		game = made[0]
		game.rpc = call_async
		seat = msg.seat
		info = inf
		recap = msg.recap if msg.get("recap") is Dictionary else {}
		return ""
	kind = "classic"
	var opts = inf.get("options", {})
	var seats = inf.get("seats", [])
	if not opts is Dictionary or not seats is Array or not st.get("players") is Array or not st.get("board") is Dictionary:
		return "Ungültige Nachricht vom Host."
	var n: int = st.players.size()
	if n < 2 or n > 8 or seats.size() != n or msg.seat < -1 or msg.seat >= n:
		return "Ungültige Nachricht vom Host."
	var cfg: Dictionary = Game.load_config(BALANCE, str(opts.get("board", "standard")))
	if cfg.is_empty():
		return "Konfiguration fehlerhaft."
	var g := NetGame.new()
	# Siegziel vom Host (z. B. alter Spielstand auf großem Brett: 10 statt 15).
	g.cfg = SaveGame.with_win_points(cfg, st)
	var err: String = SaveGame._restore_board(g.board, st.board)
	if err != "":
		return err
	for i in n:
		g.players.append(PlayerState.new())
	if not g.apply_state(st):
		return "Ungültiger Spielzustand vom Host."
	for i in n:
		var p = g.players[i]
		if int(p.index) != i or not cfg.get("peoples", {}).has(p.people_id):
			return "Ungültiger Spielzustand vom Host."
		p.people = Game.people_for(cfg, p.people_id, n, {"name": "Spieler %d" % (i + 1)})
	if g.active < 0 or g.active >= n:
		return "Ungültiger Spielzustand vom Host."
	g.send_request = request
	game = g
	seat = msg.seat
	info = inf
	open_res = bool(msg.get("open_res", true))
	recap = msg.recap if msg.get("recap") is Dictionary else {}
	return ""
