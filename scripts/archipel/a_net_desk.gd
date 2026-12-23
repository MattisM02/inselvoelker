extends RefCounted
## Handel zwischen Spielern im Online-Archipel, geführt am Host: Der Spieler am Zug bietet an, die Gefragten
## antworten reihum (Menschen an ihrem Gerät, Computer nach kurzem Überlegen, auch mit Gegenangebot).
## Erst wenn der Gefragte zustimmt, tauscht der Regelkern. Gleiche Reihenfolge und gleiche Antworten wie am
## Tisch (a_trade.gd); der Stand (state) geht mit dem Spielzustand an alle Gäste.

const AGame = preload("res://scripts/archipel/a_game.gd")
const ATradeAI = preload("res://scripts/archipel/a_trade_ai.gd")

## Wie am Tisch (a_trade.gd): Bedenkzeit eines Computers (s bei normalem Tempo), Absagen je Zug, Grund danach.
const THINK := 0.9
const MAX_REFUSALS := 3
const REASON_NO_MORE := "handelt in diesem Zug nicht mehr"

var game: AGame
## (Platz) -> spielt gerade ein Computer? / () -> Computer (ABot) / () -> Tempo.
var is_bot := Callable()
var bot_of := Callable()
var delay_of := Callable()

## Laufende Nummer des Angebots, wer bietet (-1 = kein Angebot offen), wer zuletzt bot.
var n := 0
var from := -1
var last_from := -1
var give: Array = []
var want: Array = []
var asked := -1
var queue: Array = []
## Antworten auf das letzte Angebot: Platz -> {give, want, reason, counter}.
var answers := {}
## "" (läuft), "trade" (getauscht) oder "none" (alle haben abgelehnt oder abgebrochen).
var done := ""
var _think_at := 0
var _refusals := {}
var _turn := -1


func _init(g: AGame) -> void:
	game = g


## Stand für die Gäste (einfache Daten).
func state() -> Dictionary:
	return {"n": n, "from": from, "last": last_from, "give": give.duplicate(), "want": want.duplicate(), "asked": asked,
		"answers": answers.duplicate(true), "done": done}


static func _goods(v) -> bool:
	if not v is Array or v.size() != AGame.GOODS:
		return false
	for x in v:
		if not x is int or x < 0 or x > 99:
			return false
	return true


## Wunsch eines Platzes: true, wenn er ausgeführt wurde.
func act(seat: int, a: String, args: Array) -> bool:
	match a:
		"trade_offer":
			return args.size() == 3 and args[0] is Array and _goods(args[1]) and _goods(args[2]) and offer(seat, args[0], args[1], args[2])
		"trade_answer":
			# [ja/nein] oder [ja/nein, Nummer des Angebots]: dann gilt die Antwort nur für genau dieses.
			return args.size() in [1, 2] and args[0] is bool and (args.size() == 1 or args[1] is int) \
				and answer(seat, args[0], int(args[1]) if args.size() == 2 else -1)
		"trade_counter":
			return args.size() == 3 and args[0] is int and _goods(args[1]) and _goods(args[2]) and take_counter(seat, args[0], args[1], args[2])
		"trade_cancel":
			return args.is_empty() and cancel(seat)
	return false


func _sync_turn() -> void:
	if _turn != game.turn:
		_turn = game.turn
		_refusals = {}
		answers = {}
		last_from = -1
		_stop("none" if from >= 0 else done)


func _stop(result: String) -> void:
	from = -1
	asked = -1
	queue = []
	done = result


func offer(seat: int, to: Array, g: Array, w: Array) -> bool:
	_sync_turn()
	if from >= 0 or game.phase != AGame.Phase.MAIN or seat != game.current or to.is_empty() or to.size() > game.players.size():
		return false
	var list: Array = []
	for t in to:
		if not t is int or t < 0 or t >= game.players.size() or t == seat or list.has(t):
			return false
		list.append(t)
	if AGame.total(g) == 0 or AGame.total(w) == 0 or not AGame.covers(game.players[seat].stock, g):
		return false
	var players: Array = game.players
	list.sort_custom(func(a, b): return players[a].monument < players[b].monument or (players[a].monument == players[b].monument and a < b))
	n += 1
	from = seat
	last_from = seat
	give = g.duplicate()
	want = w.duplicate()
	queue = list
	answers = {}
	done = ""
	_next()
	return true


func _next() -> void:
	if queue.is_empty():
		_stop("none")
		return
	asked = queue.pop_front()
	_think_at = Time.get_ticks_msec() + int(THINK * 1000.0 * (float(delay_of.call()) if delay_of.is_valid() else 0.0))


## Computer antworten nach kurzem Überlegen; endet der Zug, verfällt das Angebot.
func poll() -> void:
	_sync_turn()
	if from < 0:
		return
	if game.phase != AGame.Phase.MAIN or game.current != from:
		_stop("none")
		return
	if asked >= 0 and is_bot.is_valid() and is_bot.call(asked) and Time.get_ticks_msec() >= _think_at:
		_bot_answer(asked)


func _bot_answer(to: int) -> void:
	if int(_refusals.get(to, 0)) >= MAX_REFUSALS:
		_decline(to, REASON_NO_MORE, {})
		return
	var bot = bot_of.call() if bot_of.is_valid() else null
	var v: Dictionary = ATradeAI.verdict(game, bot, to, from, give, want)
	if v.yes:
		_trade(to, give, want)
		return
	_refusals[to] = int(_refusals.get(to, 0)) + 1
	_decline(to, str(v.reason), ATradeAI.find_counter(game, bot, to, from, give, want))


## Antwort des gefragten Menschen.
func answer(seat: int, yes: bool, offer_n := -1) -> bool:
	_sync_turn()
	if from < 0 or seat != asked or (offer_n >= 0 and offer_n != n):
		return false
	if yes:
		_trade(seat, give, want)
	else:
		_decline(seat, "", {})
	return true


func _decline(to: int, reason: String, counter: Dictionary) -> void:
	answers[to] = {"give": give.duplicate(), "want": want.duplicate(), "reason": reason, "counter": counter.duplicate(true)}
	_next()


func _trade(to: int, g: Array, w: Array) -> void:
	var seat := from if from >= 0 else last_from
	var ok := game.player_trade(seat, g, to, w)
	answers = {}
	_stop("trade" if ok else "none")


## Der Bietende nimmt das Gegenangebot eines Computers an (nur genau das, das dieser gemacht hat).
func take_counter(seat: int, to: int, g: Array, w: Array) -> bool:
	_sync_turn()
	if from >= 0 or seat != game.current or seat != last_from or game.phase != AGame.Phase.MAIN or not answers.has(to):
		return false
	var c: Dictionary = answers[to].get("counter", {})
	if c.is_empty() or c.give != g or c.want != w:
		return false
	n += 1
	_trade(to, g, w)
	return done == "trade"


func cancel(seat: int) -> bool:
	_sync_turn()
	if from < 0 or seat != from:
		return false
	_stop("none")
	return true
