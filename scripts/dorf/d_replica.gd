extends "res://scripts/dorf/d_game.gd"
## Dorf online: Abbild der Partie beim Gast. Es entscheidet nichts selbst, sondern spielt die Mitschrift des Hosts
## nach (scripts/net/net_dorf.gd): Befehle sofort, Zeitschritte im Takt des Hosts. Der Bildschirm (d_screen.gd)
## entscheidet, wann der nächste Zeitschritt dran ist. Die Ereignisse (Ton, Anzeige) entstehen beim Nachspielen.

## Mehr wartet nie: Ein Gast, der so weit zurückliegt, holt sich den Stand neu.
const MAX_WAITING := 20000

## Wartende Einträge der Mitschrift.
var ops: Array = []
## Spielgeschwindigkeit des Hosts (1 = normal): so schnell kommen seine Zeitschritte.
var host_rate := 1.0
## Das Abbild weicht vom Host ab (Prüfsumme oder ein Befehl, der hier nicht ging): den Stand neu holen.
var desync := false
## So viele Prüfsummen des Hosts stimmten hier schon.
var checked := 0
var _steps := 0


## Neue Einträge vom Host ({ops, rate}). false: passt nicht (die Verbindung wird dann getrennt).
func apply_state(d: Dictionary) -> bool:
	var list = d.get("ops")
	if not list is Array or ops.size() + list.size() > MAX_WAITING:
		return false
	for op in list:
		if not op is Array or op.is_empty() or not op[0] is String:
			return false
	ops.append_array(list)
	for op in list:
		if op[0] == "s":
			_steps += 1
	if d.get("rate") is int:
		host_rate = clampf(d.rate / 1000.0, 0.1, 8.0)
	return true


## Über die Leitung kommen keine Ereignisse (sie entstehen hier beim Nachspielen).
func emit_event(_kind: String, _data: Dictionary) -> void:
	pass


func steps_waiting() -> int:
	return _steps


func step_next() -> bool:
	return not ops.is_empty() and ops[0][0] == "s"


## Nächsten Eintrag nachspielen. false: nichts da oder nicht mehr gleich dem Host.
func play_next() -> bool:
	if ops.is_empty() or desync:
		return false
	var op: Array = ops.pop_front()
	if op[0] == "s":
		_steps -= 1
	return play(op)


func play(op: Array) -> bool:
	match str(op[0]):
		"c":
			if op.size() != 4 or not (op[1] is int or op[1] is float) or not op[2] is String or not op[3] is Array:
				desync = true
			elif not cmd(int(op[1]), str(op[2]), op[3]):
				desync = true
		"s":
			step()
		"a":
			if op.size() != 3 or not (op[1] is int or op[1] is float) or not op[2] is bool:
				desync = true
			else:
				set_auto(int(op[1]), op[2])
		"y":
			if op.size() != 3 or not (op[1] is int or op[1] is float) or not (op[2] is int or op[2] is float):
				desync = true
			else:
				set_bonus(int(op[1]), int(op[2]))
		"h":
			if op.size() != 3 or int(op[1]) != tick or int(op[2]) != checksum():
				desync = true
			else:
				checked += 1
		_:
			desync = true
	return not desync
