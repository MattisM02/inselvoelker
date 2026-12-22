extends RefCounted
## Merkliste „Seit deinem Zug“ im Archipel-Modus: was seit dem letzten eigenen Zugende passiert ist. Gleiche Tafel
## wie im klassischen Spiel (scripts/ui/recap_board.gd), gleiche Datenform wie scripts/game/recap.gd, nur mit den
## zehn Gütern des Archipels. begin() am eigenen Zugende, note() bei jedem Spielereignis, board() liefert die Tafel.
## Güter liegen im Archipel offen, also zeigt die Tafel auch die der Mitspieler.

const AGame = preload("res://scripts/archipel/a_game.gd")
const AGains = preload("res://scripts/archipel/a_gains.gd")

## Bauten der Mitspieler, die als Symbol auf der Tafel stehen (Schlüssel wie in recap_board.gd, ACTS).
const ACT_OF := {"village": "settlement", "cross": "settlement", "road": "road", "ship": "ship", "harbor": "ship"}
const ACTS: Array[String] = ["settlement", "road", "ship", "trade"]

var me := -1
## Güter je Spieler, die noch auf dem einlaufenden Schiff liegen (a_base_hud.gd): Sie zählen erst nach dem Anlegen.
var at_sea := {}
## Tafel wurde schon gezeigt (bis zum nächsten eigenen Zugende nicht noch einmal).
var shown := false
var stock: Array = []
var stage: Array = []
var acts := {}
## [{why, who, sum, plus: [10], minus: [10], hidden}]
var ledger: Array = []


func begin(g: AGame, seat: int) -> void:
	me = seat
	shown = false
	acts = {}
	ledger = []
	stock = []
	stage = []
	for p in g.players.size():
		stock.append(g.players[p].stock.duplicate())
		stage.append(int(g.players[p].monument))


func note(kind: String, d: Dictionary, g: AGame) -> void:
	if me < 0:
		return
	var actor := int(d.get("player", -1))
	# Nur, was wirklich ins Lager kam: Im fremden Hafen Wartendes bucht erst die Ankunft des Schiffs.
	for e in AGains.of(g, kind, d):
		# Schiffsladung liegt beim Öffnen der Tafel noch an Bord (at_sea) und gehört zum neuen Zug.
		if int(e.player) != me or kind == "ship_arrived":
			continue
		if kind in AGains.FREE:
			_book("yield" if kind == "yield" else "found", -1, e.stock, g.empty(), int(d.get("sum", 0)))
			# Was im fremden Hafen auf das Schiff wartet, steht als eigene Zeile „Hafen“ da (A-05); im Lager ist es noch nicht.
			var there := g.empty()
			for island in e.harbor:
				AGains._add(there, e.harbor[island])
			_book("harbor", -1, there, g.empty())
		elif kind == "player_trade":
			_book("trade", int(d.other) if actor == me else actor, e.stock, AGains.paid(kind, d, me))
	match kind:
		"player_trade":
			_act(actor, "trade")
			_act(int(d.other), "trade")
		"bank_trade":
			_act(actor, "trade")
		"built":
			if ACT_OF.has(str(d.what)):
				_act(actor, ACT_OF[str(d.what)])


func _act(p: int, key: String) -> void:
	if p < 0 or p == me:
		return
	var a: Dictionary = acts.get(p, {})
	a[key] = int(a.get(key, 0)) + 1
	acts[p] = a


func _book(why: String, who: int, plus: Array, minus: Array, sum := 0) -> void:
	if AGame.total(plus) + AGame.total(minus) > 0:
		ledger.append({"why": why, "who": who, "sum": sum, "plus": plus.duplicate(), "minus": minus.duplicate(), "hidden": 0})


static func _minus(a: Array, b: Array) -> Array:
	var out: Array = []
	for i in a.size():
		out.append(int(a[i]) - int(b[i]))
	return out


func _seen(g: AGame, p: int) -> Array:
	return _minus(g.players[p].stock, at_sea.get(p, g.empty()))


## Gleiche Gründe zusammengefasst (gleicher Wurf, gleicher Spieler); was keine Buchung erklärt, steht als
## „Sonstiges“ da, damit die Gründe immer zum Bestand passen.
func reasons(g: AGame) -> Array:
	var all: Array = ledger.duplicate(true)
	var rest := _minus(_seen(g, me), stock[me])
	for e in all:
		if e.why != "harbor":
			rest = _minus(rest, _minus(e.plus, e.minus))
	if rest.any(func(x): return int(x) != 0):
		all.append({"why": "other", "who": -1, "sum": 0, "hidden": 0,
			"plus": rest.map(func(x): return maxi(x, 0)), "minus": rest.map(func(x): return maxi(-x, 0))})
	var out: Array = []
	for why in ["trade", "found", "other", "yield", "harbor"]:
		var groups := {}
		for e in all:
			if e.why != why:
				continue
			var key := int(e.sum) if why == "yield" else int(e.who)
			if not groups.has(key):
				groups[key] = e
				out.append(e)
				continue
			var grp: Dictionary = groups[key]
			for i in grp.plus.size():
				grp.plus[i] = int(grp.plus[i]) + int(e.plus[i])
				grp.minus[i] = int(grp.minus[i]) + int(e.minus[i])
	return out


## Daten der Tafel wie Recap.board(); {} = nichts Nennenswertes passiert (dann keine Tafel).
func board(g: AGame) -> Dictionary:
	if me < 0 or stock.size() != g.players.size():
		return {}
	var others: Array = []
	for q in g.players.size():
		if q == me:
			continue
		var diff := _minus(_seen(g, q), stock[q])
		var row := {"player": q, "acts": {}, "res": diff, "cards": 0, "vp": int(g.players[q].monument) - int(stage[q]), "won": [], "lost": []}
		for k in ACTS:
			if int(acts.get(q, {}).get(k, 0)) > 0:
				row.acts[k] = int(acts[q][k])
		if int(row.vp) != 0 or not row.acts.is_empty():
			others.append(row)
	var n := g.players.size()
	others.sort_custom(func(a, b):
		if int(a.vp) != int(b.vp):
			return int(a.vp) > int(b.vp)
		return posmod(int(a.player) - me, n) < posmod(int(b.player) - me, n))
	var mine := {"player": me, "now": _seen(g, me), "diff": _minus(_seen(g, me), stock[me]),
		"reasons": reasons(g), "vp": int(g.players[me].monument) - int(stage[me]), "won": [], "lost": []}
	if others.is_empty() and mine.reasons.is_empty():
		return {}
	return {"me": mine, "others": others}
