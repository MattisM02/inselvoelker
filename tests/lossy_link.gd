extends Node
## Schlechte Leitung zwischen einem Gast und dem Host (nur Tests): Ein UDP-Weiterleiter auf 127.0.0.1, über den der
## Gast statt direkt zum Host verbindet. Er verzögert Pakete (mit Schwankung, auch in anderer Reihenfolge), verliert
## einen Anteil und kann die Leitung eine Zeit lang ganz kappen (kurz: ENet wartet; lang: beide Seiten trennen).
## Verbindet der Gast neu (neuer Absender), bekommt die Leitung zum Host ebenfalls einen neuen Absender, wie hinter
## einem Router, der die Zuordnung verloren hat.

var port := 0
var delay_ms := 0
var jitter_ms := 0
## Anteil verlorener Pakete je Richtung (0..1).
var loss := 0.0
var stats := {"to_host": 0, "to_guest": 0, "lost": 0, "cut": 0, "routes": 0}

var _host_port := 0
var _front := PacketPeerUDP.new()
var _back: PacketPeerUDP = null
var _guest := ""
var _down_until := 0
## Warteschlange: [fällig (ms), zum Host?, Daten]
var _q: Array = []
var _rng := RandomNumberGenerator.new()


func start(host_port: int, seed_value: int) -> int:
	_host_port = host_port
	_rng.seed = seed_value
	# Der lange Code kennt nur Ports bis 255 über dem Standardport: oben in diesem Bereich, fern vom Host.
	for p in range(24935, 24880, -1):
		if _front.bind(p, "127.0.0.1") == OK:
			port = p
			break
	process_priority = -100
	return port


## Leitung für ms Millisekunden kappen: Alles, was in dieser Zeit ankommt, geht verloren.
func cut(ms: int) -> void:
	_down_until = Time.get_ticks_msec() + ms


func is_cut() -> bool:
	return Time.get_ticks_msec() < _down_until


func _new_back() -> void:
	if _back != null:
		_back.close()
	_back = PacketPeerUDP.new()
	_back.bind(0, "127.0.0.1")
	_back.set_dest_address("127.0.0.1", _host_port)
	stats.routes += 1


func _process(_delta: float) -> void:
	pump()


func pump() -> void:
	var now := Time.get_ticks_msec()
	while _front.get_available_packet_count() > 0:
		var data := _front.get_packet()
		var from := "%s:%d" % [_front.get_packet_ip(), _front.get_packet_port()]
		if from != _guest:
			_guest = from
			_new_back()
			_front.set_dest_address(_front.get_packet_ip(), _front.get_packet_port())
		_enqueue(now, true, data)
	if _back != null:
		while _back.get_available_packet_count() > 0:
			_enqueue(now, false, _back.get_packet())
	var rest: Array = []
	for item in _q:
		if int(item[0]) > now:
			rest.append(item)
		elif bool(item[1]):
			if _back != null:
				_back.put_packet(item[2])
		elif _guest != "":
			_front.put_packet(item[2])
	_q = rest


func _enqueue(now: int, to_host: bool, data: PackedByteArray) -> void:
	stats["to_host" if to_host else "to_guest"] += 1
	if now < _down_until:
		stats.cut += 1
		return
	if loss > 0.0 and _rng.randf() < loss:
		stats.lost += 1
		return
	var wait := delay_ms + (_rng.randi_range(0, jitter_ms) if jitter_ms > 0 else 0)
	_q.append([now + wait, to_host, data])


func _exit_tree() -> void:
	_front.close()
	if _back != null:
		_back.close()
