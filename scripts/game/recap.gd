extends RefCounted
## Merkliste „Seit deinem Zug“ für einen Spieler (me): was seit seinem letzten Zugende passiert ist.
## Beginnt mit begin() am eigenen Zugende, sammelt mit note() jedes Spielereignis und liefert mit board() die
## Daten der Tafel (scripts/ui/recap_board.gd). Merkt sich nur, was me laut Regeln sehen darf: Jedes Ereignis
## geht vorher durch NetView.event_for (wie online beim Gast); bei „Rohstoffe offen: aus“ gibt es von den
## anderen nur die Kartenzahl, Entwicklungskarten anderer nie.

const Res = preload("res://scripts/core/res.gd")
const NetView = preload("res://scripts/net/net_view.gd")

## Gründe für Änderungen der eigenen Hand, Wichtiges (Verluste) zuerst.
const WHY: Array[String] = ["monopoly", "raid", "stolen", "discard", "trade", "ability", "bank", "found", "other", "yield"]
const ACTS: Array[String] = ["settlement", "city", "road", "trade", "dev_bought", "dev_played"]

var me := -1
var open_res := true
## Tafel wurde schon gezeigt und geschlossen (bis zum nächsten eigenen Zugende nicht noch einmal).
var shown := false
## Stand am eigenen Zugende: Hand je Spieler (verdeckt: [Kartenzahl, 0, 0, 0, 0]), Siegpunkte, Titelhalter.
var res: Array = []
var vp: Array = []
var road_holder := -1
var army_holder := -1
## Spieler -> {Art: Anzahl}
var acts := {}
## Gründe für Änderungen der eigenen Hand: [{why, who, sum, plus: [5], minus: [5], hidden}] (hidden = Karten, deren
## Art nicht bekannt ist).
var ledger: Array = []


func begin(game, seat: int, res_open: bool) -> void:
	me = seat
	open_res = res_open
	shown = false
	acts = {}
	ledger = []
	road_holder = int(game.longest_road_holder)
	army_holder = int(game.largest_army_holder)
	res = []
	vp = []
	for p in game.players.size():
		res.append(_hand(game, p))
		vp.append(int(game.public_vp(p)))


## Hand von Spieler p, wie me sie sehen darf.
func _hand(game, p: int) -> Array:
	var h: Array = game.players[p].res
	if p == me or open_res:
		return h.duplicate()
	return [Res.total(h), 0, 0, 0, 0]


## Ereignis eintragen (game: Stand zum Zeitpunkt des Ereignisses).
func note(kind: String, data: Dictionary, game) -> void:
	var d: Dictionary = NetView.event_for(kind, data, me, open_res)
	var actor := int(d.get("player", d.get("from", -1)))
	match kind:
		"built":
			_act(actor, str(d.kind))
		"bank_trade":
			_act(actor, "trade")
		"trade_done":
			_act(int(d.from), "trade")
			_act(int(d.to), "trade")
		"dev_bought", "dev_played":
			_act(actor, kind)
		"undo":
			_act(actor, "trade" if str(d.kind) == "bank_trade" else str(d.kind), -1)
	_note_hand(kind, d, actor, game)


func _act(p: int, key: String, n := 1) -> void:
	if p < 0 or p == me:
		return
	var a: Dictionary = acts.get(p, {})
	a[key] = maxi(0, int(a.get(key, 0)) + n)
	acts[p] = a


## Änderungen der eigenen Hand durch dieses Ereignis.
func _note_hand(kind: String, d: Dictionary, actor: int, game) -> void:
	var mine := actor == me
	match kind:
		"produced":
			if me < d.gains.size():
				_book("yield", actor, d.gains[me], Res.empty(), int(game.last_roll[0]) + int(game.last_roll[1]))
		"stolen":
			var victim := int(d.victim)
			if not mine and victim != me:
				return
			var cards := Res.empty()
			for r in d.get("cards", []):
				cards[int(r)] += 1
			var hidden := maxi(0, int(d.get("count", 1)) - Res.total(cards))
			if mine:
				_book("found", victim, cards, Res.empty(), 0, hidden)
			else:
				_book("stolen", actor, Res.empty(), cards, 0, hidden)
		"discarded":
			if mine:
				_book("discard", -1, Res.empty(), d.get("amounts", Res.empty()))
		"monopoly":
			var c := Res.empty()
			if mine:
				c[int(d.resource)] = int(d.count)
				_book("found", -1, c, Res.empty())
			elif me < d.taken.size():
				c[int(d.resource)] = int(d.taken[me])
				_book("monopoly", actor, Res.empty(), c)
		"trade_done":
			if mine:
				_book("trade", int(d.to), d.want, d.give)
			elif int(d.to) == me:
				_book("trade", actor, d.give, d.want)
		"bank_trade":
			if mine:
				var get_c := Res.empty()
				var give_c := Res.empty()
				get_c[int(d.get("get"))] = 1
				give_c[int(d.give)] = int(d.rate)
				_book("bank", -1, get_c, give_c)
		"discovered", "debug_give", "built":
			if mine and d.has("gained"):
				_book("found", -1, d.gained, Res.empty())
		"ability":
			if mine:
				_book("ability", -1, d.get("gained", Res.empty()), d.get("paid", Res.empty()))
			elif str(d.get("id", "")) == "privateer" and not ledger.is_empty() and ledger[-1].why == "stolen" and int(ledger[-1].who) == actor:
				# Die Kaperfahrt meldet erst den Diebstahl, dann die Fähigkeit: Grund nachtragen.
				ledger[-1].why = "raid"


func _book(why: String, who: int, get_c: Array, give_c: Array, sum := 0, hidden := 0) -> void:
	if Res.total(get_c) + Res.total(give_c) + hidden > 0:
		ledger.append({"why": why, "who": who, "sum": sum, "plus": get_c.duplicate(), "minus": give_c.duplicate(), "hidden": hidden})


## Summe aller Buchungen je Rohstoff.
func booked() -> Array:
	var out := Res.empty()
	for e in ledger:
		for r in Res.COUNT:
			out[r] += int(e.plus[r]) - int(e.minus[r])
	return out


static func _minus(a: Array, b: Array) -> Array:
	var out: Array = []
	for i in a.size():
		out.append(int(a[i]) - int(b[i]))
	return out


static func _any(a: Array) -> bool:
	return a.any(func(x): return int(x) != 0)


## Gleiche Gründe zusammengefasst (gleiche Art, gleicher Spieler, gleiche Zahl), Wichtiges zuerst.
func reasons(game) -> Array:
	var all: Array = ledger.duplicate(true)
	# Was keine Buchung erklärt (z. B. Ereignisse, die ein Gast während einer Trennung verpasst hat), steht als
	# „Sonstiges“ da, damit die Gründe immer zur Hand passen. Unbekannte Karten erklären den Rest schon.
	var rest := _minus(_minus(game.players[me].res, res[me]), booked())
	if _any(rest) and not all.any(func(e): return int(e.hidden) > 0):
		all.append({"why": "other", "who": -1, "sum": 0, "hidden": 0,
			"plus": rest.map(func(x): return maxi(x, 0)), "minus": rest.map(func(x): return maxi(-x, 0))})
	var out: Array = []
	for why in WHY:
		var groups := {}
		for e in all:
			if e.why != why:
				continue
			var key := int(e.sum) if why == "yield" else int(e.who)
			if not groups.has(key):
				groups[key] = e
				out.append(e)
				continue
			var g: Dictionary = groups[key]
			g.plus = Res.add(g.plus, e.plus)
			g.minus = Res.add(g.minus, e.minus)
			g.hidden = int(g.hidden) + int(e.hidden)
	return out


## Daten der Tafel; {} = nichts Nennenswertes passiert (dann keine Tafel).
##   me: {player, now, diff, reasons, vp, won: [Titel], lost: [Titel]}
##   others: [{player, vp, won, lost, acts, res: [5] oder [], cards}], Wichtiges zuerst.
func board(game) -> Dictionary:
	if me < 0 or me >= res.size() or res.size() != game.players.size():
		return {}
	var others: Array = []
	for q in game.players.size():
		if q == me:
			continue
		var diff := _minus(_hand(game, q), res[q])
		var row := {"player": q, "acts": {}, "res": diff if open_res else [], "cards": Res.total(diff)}
		row.merge(_points(game, q))
		for k in ACTS:
			if int(acts.get(q, {}).get(k, 0)) > 0:
				row.acts[k] = int(acts[q][k])
		# Nur Karten dazu oder weg ist nebensächlich: eigene Zeile nur, wenn sonst etwas war.
		if int(row.vp) != 0 or not row.acts.is_empty() or not row.won.is_empty() or not row.lost.is_empty():
			others.append(row)
	var order: Array = game.turn_order if game.turn_order.size() == game.players.size() else range(game.players.size())
	var at := func(r: Dictionary) -> int: return posmod(order.find(int(r.player)) - order.find(me), order.size())
	others.sort_custom(func(a, b):
		var wa := _weight(a)
		var wb := _weight(b)
		return wa > wb if wa != wb else at.call(a) < at.call(b))
	var mine := {"player": me, "now": game.players[me].res.duplicate(), "diff": _minus(game.players[me].res, res[me]),
		"reasons": reasons(game)}
	mine.merge(_points(game, me))
	if others.is_empty() and mine.reasons.is_empty() and int(mine.vp) == 0:
		return {}
	return {"me": mine, "others": others}


func _points(game, q: int) -> Dictionary:
	var out := {"vp": int(game.public_vp(q)) - int(vp[q]), "won": [], "lost": []}
	for t in [["road", road_holder, int(game.longest_road_holder)], ["army", army_holder, int(game.largest_army_holder)]]:
		if t[1] == t[2]:
			continue
		if t[2] == q:
			out.won.append(t[0])
		elif t[1] == q:
			out.lost.append(t[0])
	return out


static func _weight(r: Dictionary) -> int:
	return absi(int(r.vp)) * 10 + (r.won.size() + r.lost.size()) * 5


# --- Speichern (Spielstand, Wiederverbinden) ---------------------------------------

func to_dict() -> Dictionary:
	var a: Array = []
	for p in acts:
		for k in acts[p]:
			a.append([int(p), k, int(acts[p][k])])
	return {"shown": shown, "res": res.duplicate(true), "vp": vp.duplicate(), "road": road_holder, "army": army_holder,
		"acts": a, "ledger": ledger.duplicate(true)}


## Aus Spielstand oder Netz lesen. Passt etwas nicht, beginnt die Merkliste einfach neu (false).
func from_dict(d, game, seat: int, res_open: bool) -> bool:
	begin(game, seat, res_open)
	if not d is Dictionary or d.is_empty():
		return false
	var n: int = game.players.size()
	var r = d.get("res")
	var v = d.get("vp")
	if not r is Array or r.size() != n or not r.all(_is_amounts) or not _is_numbers(v, n) \
			or not d.get("acts") is Array or not d.get("ledger") is Array or d.ledger.size() > 500:
		return false
	var a := {}
	for x in d.acts:
		if not x is Array or x.size() != 3 or not _is_num(x[0]) or not str(x[1]) in ACTS or not _is_num(x[2]) or int(x[0]) < 0 or int(x[0]) >= n:
			return false
		a.get_or_add(int(x[0]), {})[str(x[1])] = int(x[2])
	var l: Array = []
	for e in d.ledger:
		if not e is Dictionary or not str(e.get("why", "")) in WHY or not _is_amounts(e.get("plus")) or not _is_amounts(e.get("minus")) \
				or not _is_num(e.get("who")) or not _is_num(e.get("sum")) or not _is_num(e.get("hidden")) or int(e.who) < -1 or int(e.who) >= n:
			return false
		l.append({"why": str(e.why), "who": int(e.who), "sum": int(e.sum), "plus": _ints(e.plus), "minus": _ints(e.minus), "hidden": int(e.hidden)})
	res = r.map(_ints)
	vp = _ints(v)
	road_holder = int(d.get("road", -1)) if _is_num(d.get("road")) else -1
	army_holder = int(d.get("army", -1)) if _is_num(d.get("army")) else -1
	shown = d.get("shown") == true
	acts = a
	ledger = l
	return true


static func _is_num(x) -> bool:
	return x is int or x is float


static func _is_numbers(a, n: int) -> bool:
	return a is Array and a.size() == n and a.all(_is_num)


static func _is_amounts(a) -> bool:
	return _is_numbers(a, Res.COUNT)


static func _ints(a: Array) -> Array:
	return a.map(func(x): return int(x))
