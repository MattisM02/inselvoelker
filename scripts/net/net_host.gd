extends RefCounted
## Host eines Online-Spiels: führt die echte Partie (Regelkern) und ist allein maßgeblich.
## Gäste schicken nur Wünsche; jeder Wunsch wird geprüft (NetRules) und sonst verworfen. Nach jeder
## Änderung bekommt jeder Gast die Ereignisse und den Zustand aus seiner Sicht (NetView).
## Ein Gast, dessen Verbindung abreißt, behält seinen Platz und kommt mit seiner Kennung zurück.
## Mit ask_first bestätigt der Gastgeber jeden Neuen (join_asked → answer); wer mit gültiger Kennung
## zurückkommt, braucht keine Bestätigung.
## Fortgesetzter Spielstand (reserve): Die Plätze der früheren Gäste warten als Gäste ohne Verbindung; ein Neuer
## kommt nur nach Bestätigung auf einen davon (answer mit gid), sonst ist die Partie voll.

const Game = preload("res://scripts/core/game.gd")
const NetLink = preload("res://scripts/net/net_link.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")
const NetRules = preload("res://scripts/net/net_rules.gd")
const NetView = preload("res://scripts/net/net_view.gd")
const PlayerNames = preload("res://scripts/core/player_names.gd")

## Neuer Gast in der Lobby / Gast weg (Lobby: Platz frei; Partie: Platz bleibt reserviert) / Gast wieder da.
signal guest_joined(gid: int)
signal guest_left(gid: int, why: String)
signal guest_back(gid: int)
## Befehl eines Gastes in der Lobby (left, right, accept, back, pick mit Volk v).
signal guest_lobby(gid: int, cmd: String, v: int)
## Jemand Neues möchte mitspielen (key für answer) / die Anfrage ist erledigt (abgelehnt, getrennt, angenommen).
signal join_asked(key: int, guest_name: String)
signal join_gone(key: int)
## Ein Wunsch eines Gastes wurde ausgeführt: Platz, Aktion, Ereignisse [[Art, Daten], …].
signal remote_action(seat: int, action: String, events: Array)
## Zeiger eines Gastes in der Partie (geprüfte Form; ob er am Zug ist und wie oft, prüft NetPointer).
signal remote_pointer(gid: int, seat: int, kind: String, id: int)
## Chatzeile eines Gastes (net_chat.gd prüft und verteilt; geht nicht ins Spiel).
signal remote_chat(gid: int, seat: int, text: String)
## Leitung eines Gastes hakt (true: seit NetProto.STALL_MS nichts von ihm) bzw. läuft wieder; getrennt ist er erst mit guest_left.
signal guest_stall(gid: int, active: bool)

## Antworten des Bildschirms auf „Darf der Wunsch jetzt ausgeführt werden?“ (gate).
enum Gate { APPLY, HOLD, REJECT, TAKEN }
const MAX_GUESTS := 7
## So viele Wünsche darf ein Gast höchstens offen haben; so lange wartet ein Wunsch auf den Bildschirm.
const MAX_QUEUE := 16
const HOLD_MS := 20000
## Nach dem Anfangsstand darf ein Gast so lange schweigen (er baut den Spielbildschirm), bevor es „hakt“.
const INIT_GRACE_MS := 8000
## So viele Anfragen dürfen gleichzeitig warten.
const MAX_ASKS := 3
const WHY_REFUSED := "Der Gastgeber hat abgelehnt."

var link := NetLink.new()
## gid -> {name, token, peer (-1 = getrennt), seat (-1 = Lobby), people, ready}
var guests := {}
var state := "lobby"
var game = null
var open_res := true
## Was jeder Gast zum Partiestart erfährt: {seats: [{people, name, bot, level}], options}.
var info := {}
## (Platz, Aktion) -> Gate: der Spielbildschirm bestimmt, wann ein Wunsch drankommt (Animationen, Würfel).
var gate := Callable()
## (Platz, Aktion, Argumente) -> {ok, err}: führt einen Wunsch aus. Der Spielbildschirm setzt das, um die
## Ereignisse des Schritts mitzubekommen; ohne ihn gilt NetRules.apply.
var apply_fn := Callable()
## (Platz) -> Merkliste „Seit deinem Zug“ dieses Platzes; geht beim (Wieder-)Verbinden mit, nur an ihn selbst.
var recap_fn := Callable()
## Wunsch, den der Bildschirm selbst ausführt (Würfeln): Die Antwort geht mit der nächsten Änderung hinaus.
var _re_next := {}
## Archipel: allgemeine Übertragung (NetArchipel) statt NetRules/NetView; null = klassisches Spiel.
var kit = null
## Rückgabe des Regelkerns zum Wunsch eines Gastes (Archipel), geht mit der Antwort hinaus.
var _ret := {}
var max_guests := MAX_GUESTS
## Fortgesetzter Spielstand: Neue Gäste gibt es nur für die reservierten Plätze (reserve).
var resume := false
## Neue Gäste erst nach Bestätigung durch den Gastgeber (OnlineSession: an; Tests ohne Bildschirm: aus).
var ask_first := false
## Wartende Anfragen: Verbindung (peer) -> {name}
var asks := {}
## Kennungen der Gäste, die der Gastgeber in dieser Lobby schon angenommen hat (kommen ohne Nachfrage zurück).
var _known := {}
## Partie: wann von welchem Gast zuletzt etwas kam (gid -> ms) und wessen Leitung gerade hakt (gid -> true).
var _rx := {}
var stalled := {}
## gid -> bis wann er nach dem Anfangsstand schweigen darf (ms).
var _quiet_until := {}
## Nur für Tests: sieht jede Nachricht an einen Gast (gid, msg), z. B. um Prüfsummen mit dem Gast zu vergleichen.
var tap := Callable()
var _gid_of_peer := {}
var _next_gid := 1
var _events: Array = []
var _queue: Array = []
var _last_hash := 0
var _n := 0


func _init() -> void:
	link.peer_left.connect(_on_peer_left)
	link.received.connect(_on_received)


func start(port: int, code: String, bind := "*") -> int:
	return link.start_host(port, code, bind)


func close() -> void:
	_detach_game()
	link.farewell(NetLink.WHY_HOST_GONE)
	link.close()
	guests.clear()
	asks.clear()
	_known.clear()
	_gid_of_peer.clear()
	_queue.clear()
	state = "lobby"
	resume = false


func poll() -> void:
	link.poll()
	_process_queue()
	flush()
	if state != "game":
		return
	# Gäste fragen in der Partie jede Sekunde nach (ping): Bleibt das aus, hakt ihre Leitung.
	var now := Time.get_ticks_msec()
	for gid in _rx:
		if not stalled.has(gid) and is_online(gid) and now - int(_rx[gid]) > NetProto.STALL_MS and now > int(_quiet_until.get(gid, 0)):
			stalled[gid] = true
			guest_stall.emit(gid, true)


# --- Gäste ------------------------------------------------------------------------

func gid_of_seat(seat: int) -> int:
	for gid in guests:
		if int(guests[gid].seat) == seat:
			return gid
	return -1


func is_online(gid: int) -> bool:
	return guests.has(gid) and int(guests[gid].peer) >= 0


func _send(gid: int, msg: Dictionary) -> void:
	if tap.is_valid():
		tap.call(gid, msg)
	if is_online(gid):
		link.send(int(guests[gid].peer), msg)


func broadcast(msg: Dictionary) -> void:
	for gid in guests:
		_send(gid, msg)


## Gast entfernen (Lobby: „Platz räumen“; Partie: Platz wird frei für einen Computer).
func kick(gid: int, why: String) -> void:
	if not guests.has(gid):
		return
	var peer := int(guests[gid].peer)
	guests.erase(gid)
	_drop_queue(gid)
	if peer >= 0:
		_gid_of_peer.erase(peer)
		link.kick(peer, why)


func _drop_queue(gid: int) -> void:
	_queue = _queue.filter(func(q): return int(q.gid) != gid)


func _on_peer_left(peer: int, why: String) -> void:
	if asks.has(peer):
		asks.erase(peer)
		join_gone.emit(peer)
	if not _gid_of_peer.has(peer):
		return
	var gid: int = _gid_of_peer[peer]
	_gid_of_peer.erase(peer)
	if not guests.has(gid) or int(guests[gid].peer) != peer:
		return
	guests[gid].peer = -1
	_drop_queue(gid)
	_rx.erase(gid)
	stalled.erase(gid)
	if state == "lobby" and not bool(guests[gid].get("saved", false)):
		guests.erase(gid)
	guest_left.emit(gid, why)


func _on_received(peer: int, msg: Dictionary) -> void:
	var from: int = _gid_of_peer.get(peer, -1)
	if from >= 0 and state == "game":
		_rx[from] = Time.get_ticks_msec()
		if stalled.has(from):
			stalled.erase(from)
			guest_stall.emit(from, false)
	match str(msg.t):
		"join":
			_join(peer, msg)
		"lobby":
			var gid: int = _gid_of_peer.get(peer, -1)
			if gid >= 0 and state == "lobby":
				guest_lobby.emit(gid, str(msg.cmd), int(msg.get("v", 0)))
		"act", "do":
			var gid: int = _gid_of_peer.get(peer, -1)
			if gid < 0 or state != "game" or game == null:
				link.send(peer, {"t": "rej", "id": int(msg.id), "err": "Es läuft keine Partie."})
				return
			var open := 0
			for q in _queue:
				if int(q.gid) == gid:
					open += 1
			if open >= MAX_QUEUE:
				kick(gid, "Zu viele offene Aktionen.")
				guest_left.emit(gid, "Zu viele offene Aktionen.")
				return
			_queue.append({"gid": gid, "id": int(msg.id), "a": str(msg.a), "args": msg.args, "t": Time.get_ticks_msec()})
		"ptr":
			var gid: int = _gid_of_peer.get(peer, -1)
			if gid >= 0 and state == "game" and game != null:
				remote_pointer.emit(gid, int(guests[gid].seat), str(msg.k), int(msg.i))
		"chat":
			var gid: int = _gid_of_peer.get(peer, -1)
			if gid >= 0 and state == "game" and game != null:
				remote_chat.emit(gid, int(guests[gid].seat), str(msg.m))
		"ping":
			link.send(peer, {"t": "pong", "n": int(msg.get("n", 0))})
		"bye":
			var gid: int = _gid_of_peer.get(peer, -1)
			if gid >= 0:
				# Ausdrücklich gegangen: in der Lobby wie getrennt; in der Partie bleibt der Platz reserviert.
				link.kick(peer, "")


func _join(peer: int, msg: Dictionary) -> void:
	if _gid_of_peer.has(peer):
		return
	if int(msg.v) != NetProto.VERSION:
		link.kick(peer, NetLink.WHY_VERSION)
		return
	var token := str(msg.get("token", ""))
	var gid := -1
	if token != "":
		for g in guests:
			if str(guests[g].token) == token:
				gid = g
	var back := gid >= 0
	if asks.has(peer):
		return
	if not back and resume and (state != "lobby" or free_reserved().is_empty()):
		link.kick(peer, "Die Partie läuft schon." if state != "lobby" else "Die Lobby ist voll.")
		return
	var room: bool = not free_reserved().is_empty() if resume else guests.size() < max_guests
	if not back and state == "lobby" and room and (ask_first or resume) and not _known.has(token):
		# Neu: Der Gastgeber entscheidet. Bis dahin wartet der Gast (eine Nachricht, keine Lobby).
		if asks.size() >= MAX_ASKS:
			link.kick(peer, "Gerade fragen schon andere – gleich noch einmal versuchen.")
			return
		var name := PlayerNames.clean(str(msg.get("name", "")))
		asks[peer] = {"name": name if name != "" else "Gast", "token": ""}
		link.send(peer, {"t": "wait"})
		join_asked.emit(peer, str(asks[peer].name))
		return
	_admit(peer, msg, gid)


## Gastgeber: Anfrage annehmen (true) oder ablehnen. Fortgesetzter Spielstand: gid = reservierter Platz, den der
## Neue bekommt (er kommt dann wie ein Zurückkehrender mit dessen Kennung hinein).
func answer(key: int, yes: bool, gid := -1) -> void:
	if not asks.has(key):
		return
	var a: Dictionary = asks[key]
	asks.erase(key)
	join_gone.emit(key)
	if not yes:
		link.kick(key, WHY_REFUSED)
		return
	if resume:
		if state != "lobby" or not free_reserved().has(gid):
			link.kick(key, "Die Partie läuft schon." if state != "lobby" else "Die Lobby ist voll.")
			return
		_admit(key, {"name": a.name, "token": ""}, gid)
		return
	if state != "lobby" or guests.size() >= max_guests:
		link.kick(key, "Die Partie läuft schon." if state != "lobby" else "Die Lobby ist voll.")
		return
	_admit(key, {"name": a.name, "token": ""}, -1)


## Fortgesetzter Spielstand: Platz eines früheren Gastes freihalten (ohne Verbindung, mit neuer Kennung).
func reserve(guest_name: String) -> int:
	resume = true
	var gid := _next_gid
	_next_gid += 1
	guests[gid] = {"name": PlayerNames.clean(guest_name), "seat": -1, "peer": -1, "saved": true,
		"token": Crypto.new().generate_random_bytes(16).hex_encode()}
	return gid


## Reservierte Plätze, auf denen noch niemand sitzt.
func free_reserved() -> Array:
	var out: Array = []
	for gid in guests:
		if bool(guests[gid].get("saved", false)) and not is_online(gid):
			out.append(gid)
	return out


func _admit(peer: int, msg: Dictionary, gid: int) -> void:
	var back := gid >= 0
	var token := str(msg.get("token", ""))
	if back:
		# Wiederverbinden: derselbe Gast auf demselben Platz; eine alte Verbindung wird ersetzt.
		var old := int(guests[gid].peer)
		if old >= 0 and old != peer:
			_gid_of_peer.erase(old)
			link.kick(old, "Von einem anderen Gerät neu verbunden.")
	elif state != "lobby":
		link.kick(peer, "Die Partie läuft schon.")
		return
	elif guests.size() >= max_guests:
		link.kick(peer, "Die Lobby ist voll.")
		return
	else:
		gid = _next_gid
		_next_gid += 1
		var name := PlayerNames.clean(str(msg.get("name", "")))
		guests[gid] = {"name": name if name != "" else "Gast %d" % gid, "seat": -1,
			"token": token if _known.has(token) else Crypto.new().generate_random_bytes(16).hex_encode()}
		_known[str(guests[gid].token)] = true
	guests[gid].peer = peer
	_gid_of_peer[peer] = gid
	link.send(peer, {"t": "welcome", "gid": gid, "token": str(guests[gid].token), "name": str(guests[gid].name)})
	if back:
		if state == "game" and game != null:
			flush()  # der Stand im init enthält dann alles Bisherige
			_send_init(gid)
		guest_back.emit(gid)
	else:
		guest_joined.emit(gid)


# --- Partie -----------------------------------------------------------------------

## Partie beginnen: seat_of_gid {gid: Platz}; game_info siehe info. Jeder Gast bekommt seine Sicht.
func begin_game(g, seat_of_gid: Dictionary, game_info: Dictionary, res_open := true) -> void:
	for peer in asks.keys():
		asks.erase(peer)
		join_gone.emit(peer)
		link.kick(peer, "Die Partie läuft schon.")
	_detach_game()
	game = g
	info = game_info.duplicate(true)
	open_res = res_open
	# Verdeckte Rohstoffe: Angebote gehen auch an wen nicht zahlen kann (sonst verriete das Anbieten die Hand).
	if "hidden_hands" in game:
		game.hidden_hands = not res_open
	state = "game"
	for gid in guests:
		guests[gid].seat = int(seat_of_gid.get(gid, -1))
	game.event.connect(_on_event)
	_events.clear()
	_queue.clear()
	_last_hash = _change_hash(_snap())
	for gid in guests:
		_send_init(gid)


## Partie vorbei oder abgebrochen: zurück in die Lobby (Gäste bleiben verbunden).
func end_game(note := "") -> void:
	_detach_game()
	state = "lobby"
	resume = false
	for gid in guests.keys():
		if not is_online(gid):
			guests.erase(gid)
		else:
			guests[gid].seat = -1
			guests[gid].erase("saved")
	broadcast({"t": "end", "note": note})


func _detach_game() -> void:
	if game != null and game.event.is_connected(_on_event):
		game.event.disconnect(_on_event)
	game = null
	_events.clear()
	_rx.clear()
	stalled.clear()
	_quiet_until.clear()


func _snap() -> Dictionary:
	if kit != null:
		return kit.snap()
	var d: Dictionary = game.snapshot()
	d["undo"] = game.undo_kind()
	return d


## Prüfsumme, an der eine Änderung erkannt wird. Die schon gezogenen Augen (pending_dice) zählen nicht:
## Sie gehen als eigene Nachricht hinaus (send_dice), und das Ergebnis folgt mit dem Wurf.
func _change_hash(snap: Dictionary) -> int:
	if kit != null:
		return kit.change_hash(snap)
	var d := snap.duplicate(false)
	d.erase("pending_dice")
	d.erase("rng_state")
	return d.hash()


func _send_init(gid: int) -> void:
	var seat := int(guests[gid].seat)
	var full: Dictionary = kit.full_for(seat, open_res) if kit != null else NetView.full_for(game, seat, open_res)
	if kit == null:
		full["undo"] = game.undo_kind()
	# Der Gast baut jetzt den Spielbildschirm und schweigt dabei ein paar Sekunden: kein Aussetzer.
	_rx[gid] = Time.get_ticks_msec()
	_quiet_until[gid] = Time.get_ticks_msec() + INIT_GRACE_MS
	_send(gid, {"t": "init", "seat": seat, "info": info, "state": full, "n": _n, "open_res": open_res,
		"recap": recap_fn.call(seat) if recap_fn.is_valid() and seat >= 0 else {}})


func _on_event(kind: String, data: Dictionary) -> void:
	if kit != null and kit.has_method("wants_events") and not kit.wants_events():
		return  # Aufbau: Der Gast spielt die Mitschrift nach, die Ereignisse entstehen bei ihm selbst
	# Archipel: ein Zustand je Schritt (der Endstand), nicht einer je Ereignis.
	_events.append([kind, data.duplicate(true), null if kit != null else _snap()])


## Würfel fliegen: Augen an alle Gäste (die Animation läuft überall, gewertet wird bei der Landung am Host).
func send_dice(seat: int, d1: int, d2: int) -> void:
	flush()  # erst alles Bisherige: Die Reihenfolge beim Gast ist die des Hosts
	broadcast({"t": "dice", "p": seat, "d": [d1, d2]})


## Kurzer Hinweis an alle Gäste (z. B. „Anna ist getrennt – der Computer übernimmt“).
func send_note(text: String, data := {}) -> void:
	broadcast({"t": "note", "text": text, "data": data})


## Angesammelte Ereignisse und den Zustand an alle Gäste schicken (jedem seine Sicht). re_gid/re_id:
## Antwort auf den Wunsch dieses Gastes. Ohne Änderung und ohne Antwort passiert nichts.
func flush(re_gid := -1, re_id := -1) -> void:
	if game == null:
		return
	var fin := _snap()
	var h := _change_hash(fin)
	if _events.is_empty() and h == _last_hash and re_gid < 0:
		return
	_last_hash = h
	_n += 1
	for gid in guests:
		if not is_online(gid):
			continue
		var seat := int(guests[gid].seat)
		var states: Array = []
		var index := {}
		var evs: Array = []
		for e in _events:
			var ed: Dictionary = kit.event_for(e[0], e[1], seat, open_res) if kit != null else NetView.event_for(e[0], e[1], seat, open_res)
			evs.append([e[0], ed, _state_index(e[2] if e[2] != null else fin, seat, states, index)])
		var msg := {"t": "ev", "n": _n, "ev": evs, "fin": _state_index(fin, seat, states, index), "st": states}
		if gid == re_gid:
			msg["re"] = re_id
			if _ret.has(gid):
				msg["ret"] = _ret[gid]
		elif _re_next.has(gid):
			msg["re"] = int(_re_next[gid])
		_re_next.erase(gid)
		_ret.erase(gid)
		_send(gid, msg)
	_events.clear()


## Gleiche Zustände nur einmal je Nachricht verschicken.
func _state_index(snap: Dictionary, seat: int, states: Array, index: Dictionary) -> int:
	var h := snap.hash()
	if not index.has(h):
		index[h] = states.size()
		states.append(kit.state_for(snap, seat, open_res) if kit != null else NetView.state_for(snap, seat, open_res))
	return index[h]


func _reject(gid: int, id: int, err: String) -> void:
	_send(gid, {"t": "rej", "id": id, "err": err})


func _process_queue() -> void:
	if game == null or _queue.is_empty():
		return
	var held := {}
	var rest: Array = []
	var now := Time.get_ticks_msec()
	for q in _queue:
		var gid := int(q.gid)
		if not guests.has(gid) or game == null:
			continue
		if held.has(gid):
			rest.append(q)
			continue
		var seat := int(guests[gid].seat)
		var verdict: int = gate.call(seat, str(q.a)) if gate.is_valid() else Gate.APPLY
		if verdict == Gate.HOLD and (kit.may(seat, str(q.a)) if kit != null else NetRules.may(game, seat, str(q.a))) != "":
			verdict = Gate.APPLY  # ohnehin nicht erlaubt: gleich ablehnen statt warten
		match verdict:
			Gate.HOLD:
				if now - int(q.t) > HOLD_MS:
					_reject(gid, int(q.id), "Zeit abgelaufen – bitte noch einmal.")
				else:
					held[gid] = true
					rest.append(q)
			Gate.REJECT:
				_reject(gid, int(q.id), "Das geht gerade nicht.")
			Gate.TAKEN:
				_re_next[gid] = int(q.id)
			_:
				flush()
				var r: Dictionary
				if apply_fn.is_valid():
					r = apply_fn.call(seat, str(q.a), q.args)
				elif kit != null:
					r = kit.apply(seat, str(q.a), q.args)
				else:
					r = NetRules.apply(game, seat, str(q.a), q.args)
				if r.ok:
					if r.has("ret"):
						_ret[gid] = r.ret
					var evs: Array = _events.map(func(e): return [e[0], e[1]])
					flush(gid, int(q.id))
					remote_action.emit(seat, str(q.a), evs)
				else:
					# Ein abgelehnter Wunsch ändert fast nie etwas; tut er es doch (geplatzter Handel), geht es an alle.
					_reject(gid, int(q.id), str(r.err))
					flush()
	_queue = rest
