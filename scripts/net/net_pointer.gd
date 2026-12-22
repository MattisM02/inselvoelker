extends RefCounted
## Online: Zeiger des Spielers am Zug. Wählt ein Mensch einen Bauplatz (Ecke, Kante, Feld) oder fährt mit der
## Maus darüber, sehen alle anderen Rechner dieselbe Stelle als durchsichtige Markierung in seiner Volksfarbe
## mit Namensschild (BoardView.set_peer_mark). Klassisch und Archipel gleich: Es geht nur um die Stelle.
##
## Leitung: nur bei Änderung, höchstens alle GAP_MS eine Nachricht {"t": "ptr", "k": Art, "i": Stelle}
## (k = "" heißt: keine Auswahl mehr). Gast → Host ohne Platz (der Host kennt ihn), Host → Gäste mit "p".
## Der Host leitet nur Zeiger des Platzes am Zug weiter, höchstens alle MIN_MS je Gast (das Neueste gewinnt).
## Verschwindet bei Abbruch der Auswahl, beim Zugwechsel und bei Verbindungsverlust.

const KINDS: Array[String] = ["", "vertex", "edge", "hex"]
const MAX_ID := 100000
## Senden: höchstens 10 Nachrichten je Sekunde.
const GAP_MS := 100
## Host: Was ein Gast schneller schickt, wird still verworfen (Toleranz für Schwankungen der Leitung).
const MIN_MS := 50

var view = null
var host = null
var client = null
## () -> Platz, der gerade am Brett auswählt (-1 = niemand).
var picker := Callable()
## (Platz) -> sitzt dort ein Mensch an diesem Rechner?
var local := Callable()
## () -> Platz am Zug.
var turn := Callable()
## (Platz) -> [Farbe, Name] für die Markierung.
var look := Callable()
## Gesendete Nachrichten (Tests).
var sent := 0

var _want := [-1, "", -1]
var _sent := [-1, "", -1]
var _last_ms := -100000
var _turn := -1
var _shown := {}
## Zuletzt gemeldete Stelle je Platz: Beim Gast hinkt der Spiegel dem Host nach; ein Zeiger, der vor dem
## Zugwechsel hier ankommt, erscheint, sobald der Zug auch hier gewechselt hat.
var _last := {}
## Host: letzte angenommene Nachricht je Gast; was zu früh kam, wartet (nur die neueste) bis MIN_MS um ist.
var _guest_ms := {}
var _guest_wait := {}


func _init(board_view, net_host, net_client) -> void:
	view = board_view
	host = net_host
	client = net_client
	if view != null and view.has_signal("selection_changed"):
		view.selection_changed.connect(_on_selection)
	if host != null:
		host.remote_pointer.connect(_on_guest_pointer)
		host.guest_left.connect(_on_guest_left)
	if client != null:
		client.pointer.connect(_on_host_pointer)


func close() -> void:
	clear_all()
	if view != null and is_instance_valid(view) and view.selection_changed.is_connected(_on_selection):
		view.selection_changed.disconnect(_on_selection)
	if host != null and host.remote_pointer.is_connected(_on_guest_pointer):
		host.remote_pointer.disconnect(_on_guest_pointer)
		host.guest_left.disconnect(_on_guest_left)
	if client != null and client.pointer.is_connected(_on_host_pointer):
		client.pointer.disconnect(_on_host_pointer)


static func valid(kind, id) -> bool:
	return kind is String and kind in KINDS and id is int and id >= -1 and id <= MAX_ID


## Eine Auswahl, die nicht über das Brett läuft (Archipel: Werkstattwahl zeigt das Heimatfeld).
func point(kind: String, id: int) -> void:
	_on_selection(kind, id)


## Das Brett meldet eine neue Auswahl (auch Hovern mit der Maus). Nur Menschen an diesem Rechner zählen.
func _on_selection(kind: String, id: int) -> void:
	var p: int = picker.call() if picker.is_valid() else -1
	if kind == "" or id < 0 or p < 0 or not local.call(p):
		_want = [_sent[0], "", -1]
		return
	_want = [p, kind, id]


## Einmal je Bild: Zugwechsel und Verbindung prüfen, eine geänderte Auswahl senden (gedrosselt).
func tick(now := -1) -> void:
	if now < 0:
		now = Time.get_ticks_msec()
	var t: int = turn.call() if turn.is_valid() else -1
	if t != _turn:
		_last.erase(_turn)
		_turn = t
		clear_all()
		if _last.has(t):
			show(t, _last[t][0], _last[t][1])
	for gid in _guest_wait.keys():
		if now - int(_guest_ms.get(gid, -100000)) >= MIN_MS:
			var w: Array = _guest_wait[gid]
			_guest_wait.erase(gid)
			_on_guest_pointer(gid, w[0], w[1], w[2], now)
	if client != null and not client.is_up():
		clear_all()
		_last.clear()
		_sent = [-1, "", -1]
		return
	if _want == _sent or now - _last_ms < GAP_MS:
		return
	if _want[0] < 0:
		_sent = _want.duplicate()
		return
	_last_ms = now
	_sent = _want.duplicate()
	sent += 1
	var msg := {"t": "ptr", "k": _want[1], "i": _want[2]}
	if client != null:
		client.link.send(0, msg)
	elif host != null:
		msg["p"] = _want[0]
		host.broadcast(msg)


## Host: Zeiger eines Gastes. Nur der Platz am Zug, nicht öfter als alle MIN_MS (sonst wartet das Neueste
## bis tick); dann an alle anderen Gäste.
func _on_guest_pointer(gid: int, seat: int, kind: String, id: int, now := -1) -> void:
	if now < 0:
		now = Time.get_ticks_msec()
	if seat < 0 or (turn.is_valid() and seat != turn.call()):
		return
	if now - int(_guest_ms.get(gid, -100000)) < MIN_MS:
		_guest_wait[gid] = [seat, kind, id]
		return
	_guest_ms[gid] = now
	_remember(seat, kind, id)
	var msg := {"t": "ptr", "p": seat, "k": kind, "i": id}
	for g in host.guests:
		if g != gid:
			host._send(g, msg)


func _on_guest_left(gid: int, _why: String) -> void:
	_guest_wait.erase(gid)
	if not host.guests.has(gid):
		return
	var seat := int(host.guests[gid].seat)
	if seat >= 0 and (_shown.has(seat) or _last.has(seat)):
		_remember(seat, "", -1)
		host.broadcast({"t": "ptr", "p": seat, "k": "", "i": -1})


## Gast: Zeiger vom Host (Host selbst, ein anderer Gast oder ein Spieler am Host-Rechner).
func _on_host_pointer(seat: int, kind: String, id: int) -> void:
	_remember(seat, kind, id)


func _remember(seat: int, kind: String, id: int) -> void:
	if kind == "" or id < 0:
		_last.erase(seat)
	else:
		_last[seat] = [kind, id]
	if not turn.is_valid() or seat == turn.call():
		show(seat, kind, id)


## Zeigt (oder entfernt, kind = "") den Zeiger eines fremden Platzes. Eigene Plätze zeigt das Brett schon selbst.
func show(seat: int, kind: String, id: int) -> void:
	if view == null or not is_instance_valid(view) or (local.is_valid() and local.call(seat)):
		return
	if kind == "" or id < 0:
		_shown.erase(seat)
		view.clear_peer_mark(seat)
		return
	var lk: Array = look.call(seat) if look.is_valid() else [Color.WHITE, ""]
	if view.set_peer_mark(seat, kind, id, lk[0], str(lk[1])):
		_shown[seat] = true
	else:
		_shown.erase(seat)


func clear_all() -> void:
	if view != null and is_instance_valid(view):
		for seat in _shown.keys():
			view.clear_peer_mark(seat)
	_shown.clear()


func showing() -> Array:
	return _shown.keys()
