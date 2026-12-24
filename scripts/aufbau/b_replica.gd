extends "res://scripts/aufbau/b_game.gd"
## Aufbau online: Abbild der Partie beim Gast. Es rechnet nichts selbst aus, sondern spielt die Mitschrift des Hosts
## nach (scripts/net/net_aufbau.gd): Befehle sofort, Zeitschritte im Takt des Hosts. Der Bildschirm holt die
## Einträge mit next_op ab und entscheidet, wann der nächste Zeitschritt dran ist.

## Mehr wartet nie: Ein Gast, der so weit zurückliegt, holt sich den Stand neu.
const MAX_WAITING := 20000

## Wartende Einträge der Mitschrift.
var ops: Array = []
## Spielgeschwindigkeit des Hosts (1 = normal): so schnell kommen seine Zeitschritte.
var host_rate := 1.0


## Neue Einträge vom Host ({ops, rate}). false: passt nicht (die Verbindung wird dann getrennt).
func apply_state(d: Dictionary) -> bool:
	var list = d.get("ops")
	if not list is Array or ops.size() + list.size() > MAX_WAITING:
		return false
	for op in list:
		if not op is Array or op.is_empty() or not op[0] is String:
			return false
	ops.append_array(list)
	if d.get("rate") is int:
		host_rate = clampf(d.rate / 1000.0, 0.1, 8.0)
	return true


## Die Ereignisse entstehen hier beim Nachspielen; über die Leitung kommen keine.
func emit_event(_kind: String, _data: Dictionary) -> void:
	pass


## Wartende Zeitschritte.
func steps_waiting() -> int:
	var n := 0
	for op in ops:
		if op[0] == "s":
			n += 1
	return n


## Ist der nächste Eintrag ein Zeitschritt?
func step_next() -> bool:
	return not ops.is_empty() and ops[0][0] == "s"


## Nächsten Eintrag nachspielen. false: nichts da oder nicht mehr gleich dem Host (desync).
func play_next() -> bool:
	if ops.is_empty() or desync:
		return false
	return play(ops.pop_front())
