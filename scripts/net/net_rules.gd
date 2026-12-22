extends RefCounted
## Host-Seite: Wendet den Aktionswunsch eines Gastes auf die echte Partie an – aber nur, wenn die Angaben
## gültig sind (NetProto.check_action), der Gast gerade dran ist und der Regelkern die Aktion erlaubt.
## Alles andere wird abgelehnt; der Zustand bleibt dann unverändert.

const Game = preload("res://scripts/core/game.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")

const ERR_NOT_YOU := "Du bist gerade nicht dran."


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "err": msg}


## Wer darf Aktion a jetzt ausführen? "" oder der Ablehnungsgrund.
static func may(game, seat: int, a: String) -> String:
	if seat < 0 or seat >= game.players.size():
		return ERR_NOT_YOU
	var P := Game.Phase
	if game.phase == P.GAME_OVER:
		return "Die Partie ist vorbei."
	match a:
		"discard":
			return "" if game.phase == P.DISCARD and game.discard_queue.has(seat) else ERR_NOT_YOU
		"respond_trade":
			return "" if game.phase == P.TRADE_PENDING and int(game.pending_trade.get("to", -1)) == seat else ERR_NOT_YOU
		"cancel_trade":
			# Nur der Anbieter zieht zurück, jederzeit, auch wenn der Gefragte schweigt.
			return "" if game.phase == P.TRADE_PENDING and int(game.pending_trade.get("from", -1)) == seat else ERR_NOT_YOU
		"roll":
			return "" if (game.phase == P.ROLL or game.phase == P.START_ROLL) and int(game.active) == seat else ERR_NOT_YOU
	if int(game.active) != seat or game.phase in [P.DISCARD, P.TRADE_PENDING, P.START_ROLL, P.ROLL]:
		return ERR_NOT_YOU
	return ""


## Aktion prüfen und ausführen. Liefert das Ergebnis des Regelkerns ({ok, err}).
static func apply(game, seat: int, a: String, args: Array) -> Dictionary:
	var bad := NetProto.check_action(a, args)
	if bad != "":
		return _fail(bad)
	var no := may(game, seat, a)
	if no != "":
		return _fail(no)
	match a:
		"discard":
			# Online werfen alle gleichzeitig ab: Der Regelkern kennt eine Reihenfolge, also diesen Platz vorziehen.
			game.discard_queue.erase(seat)
			game.discard_queue.push_front(seat)
			return game.discard(seat, args[0])
		"roll":
			return game.roll_for_order() if game.phase == Game.Phase.START_ROLL else game.roll()
		"respond_trade":
			return game.respond_trade(args[0], "", int(args[1]) if args.size() > 1 else -1)
	var r = game.callv(a, args)
	return r if r is Dictionary and r.has("ok") else _fail("Das geht gerade nicht.")
