extends RefCounted
## Online-Chat (Kern 6): kurze Textzeilen zwischen den Spielern einer Partie. Ein Nebenkanal neben der Partie: Er geht
## nicht durch den Regelkern, nicht in die Mitschrift (d_game.gd journal), nicht in die Prüfsumme und nicht in
## Spielstände oder Wiedergaben – eine Zeile ändert am Spiel nichts.
##
## Leitung: Gast → Host {"t": "chat", "m": Text}; der Host prüft (Länge, Drossel) und schickt an alle
## {"t": "chat", "p": Platz, "m": Text} – auch an den Absender zurück, damit alle dieselbe Reihenfolge sehen.
## Der Host selbst schreibt direkt (say) und verteilt genauso.

## Höchstlänge einer Zeile (Zeichen, nach dem Säubern).
const MAX_LEN := 120
## So viele Zeilen behält das Protokoll.
const LOG_MAX := 40
## Drossel je Platz: mindestens GAP_MS zwischen zwei Zeilen, höchstens BURST Zeilen in WINDOW_MS.
const GAP_MS := 700
const BURST := 4
const WINDOW_MS := 10000

## Neue Zeile im Protokoll (bei allen, auch der eigenen).
signal received(seat: int, text: String)

var host = null
var client = null
## Eigener Platz (Absender beim Host).
var me := -1
## Protokoll: [{"p": Platz, "m": Text, "ms": Ankunft}], älteste zuerst.
var lines: Array = []
## Verworfene Zeilen (Drossel, leer, zu lang) – für Tests.
var dropped := 0
## Gesendete Nachrichten (Tests).
var sent := 0
## Uhr in Millisekunden (Tests stellen sie).
var clock := Callable(Time, "get_ticks_msec")

var _times := {}


func _init(net_host = null, net_client = null, my_seat := -1) -> void:
	host = net_host
	client = net_client
	me = my_seat
	if host != null and host.has_signal("remote_chat"):
		host.remote_chat.connect(_on_guest_chat)
	if client != null and client.has_signal("chat"):
		client.chat.connect(_on_host_chat)


func close() -> void:
	if host != null and host.has_signal("remote_chat") and host.remote_chat.is_connected(_on_guest_chat):
		host.remote_chat.disconnect(_on_guest_chat)
	if client != null and client.has_signal("chat") and client.chat.is_connected(_on_host_chat):
		client.chat.disconnect(_on_host_chat)


## Text säubern: Steuerzeichen raus, Leerraum zusammenfassen, auf MAX_LEN kürzen.
static func clean(text) -> String:
	if not text is String:
		return ""
	var out := ""
	var space := false
	for ch in (text as String):
		var c := ch.unicode_at(0)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or (c >= 0x2028 and c <= 0x202E):
			c = 32
		if c == 32:
			space = true
			continue
		if space and out != "":
			out += " "
		space = false
		out += ch
		if out.length() >= MAX_LEN:
			break
	return out.substr(0, MAX_LEN)


## Darf dieser Platz jetzt eine Zeile schreiben (Drossel)? Merkt sich die Zeit, wenn ja.
func allow(seat: int) -> bool:
	var now: int = clock.call()
	var past: Array = (_times.get(seat, []) as Array).filter(func(t): return now - int(t) < WINDOW_MS)
	if not past.is_empty() and now - int(past[-1]) < GAP_MS:
		_times[seat] = past
		return false
	if past.size() >= BURST:
		_times[seat] = past
		return false
	past.append(now)
	_times[seat] = past
	return true


## Eigene Zeile schreiben. false, wenn leer, gedrosselt oder ohne Leitung.
func say(text: String) -> bool:
	var t := clean(text)
	if t == "" or not allow(me):
		dropped += 1
		return false
	if host != null:
		_accept(me, t)
		return true
	if client != null and client.has_method("send_chat") and client.send_chat(t):
		sent += 1
		return true
	return false


## Host: Zeile eines Gastes – prüfen und an alle.
func _on_guest_chat(_gid: int, seat: int, text: String) -> void:
	var t := clean(text)
	if t == "" or not allow(seat):
		dropped += 1
		return
	_accept(seat, t)


func _accept(seat: int, t: String) -> void:
	_add(seat, t)
	if host != null and host.has_method("broadcast"):
		host.broadcast({"t": "chat", "p": seat, "m": t})
		sent += 1


## Gast: Zeile vom Host (schon geprüft; trotzdem gesäubert).
func _on_host_chat(seat: int, text: String) -> void:
	var t := clean(text)
	if t != "":
		_add(seat, t)


func _add(seat: int, t: String) -> void:
	lines.append({"p": seat, "m": t, "ms": int(clock.call())})
	while lines.size() > LOG_MAX:
		lines.pop_front()
	received.emit(seat, t)
