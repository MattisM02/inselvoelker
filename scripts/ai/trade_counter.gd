extends RefCounted
## Gegenvorschlag eines Computers auf ein abgelehntes Angebot: das ähnlichste Angebot, das er annehmen würde.
## Was er annimmt, entscheidet weiter allein Bot.trade_verdict – hier wird nur gesucht, nicht bewertet.

const Res = preload("res://scripts/core/res.gd")
const Bot = preload("res://scripts/ai/bot.gd")

## So viele Karten mehr als angeboten darf der Vorschlag höchstens verlangen.
const MAX_EXTRA := 1
## Höchstens so viele Varianten bewerten (kein Ruckler).
const MAX_TRIES := 40


## Vorschlag des Computers me auf „from gibt give und will want“: {"give", "want"} aus Sicht von from, {} = keiner.
static func find(g, bot, me: int, from: int, give: Array, want: Array) -> Dictionary:
	if not g.can_afford(me, want):
		return {}
	var judge = _judge(bot, me)
	var need: Array = judge._missing(g.players[me].res, judge._target_cost(g, me))
	for c in candidates(g.players[from].res, need, give, want).slice(0, MAX_TRIES):
		if judge.trade_verdict(g, me, {"from": from, "to": me, "give": c.give, "want": c.want}).yes:
			return {"give": c.give, "want": c.want}
	return {}


## Eigener Bot zum Bewerten: gleiche Gewichte, kein Zufall der Stufe Leicht und unberührter Zufall der Partie.
static func _judge(bot, me: int):
	var lv := str(bot.levels.get(me, Bot.DEFAULT_LEVEL))
	var judge = Bot.new(1, bot.weights)
	judge.levels = {me: Bot.DEFAULT_LEVEL if lv == "easy" else lv}
	return judge


## Varianten, ähnlichste zuerst. Verlangt wird nur, was from hat (hand), mit mindestens einer Karte, die der
## Computer braucht (need); from bekommt höchstens, was er wollte, und zahlt nie weniger als 1:1.
static func candidates(hand: Array, need: Array, give: Array, want: Array) -> Array:
	var out: Array = []
	var wants: Array = [want.duplicate()]
	if Res.total(want) > 1:
		for r in Res.COUNT:
			if want[r] > 0:
				var less: Array = want.duplicate()
				less[r] -= 1
				wants.append(less)
	var most := Res.total(give) + MAX_EXTRA
	for gv in _hands(hand, want, most):
		var useful := false
		for r in Res.COUNT:
			useful = useful or (gv[r] > 0 and need[r] > 0)
		if not useful:
			continue
		for w in wants:
			if Res.total(gv) < Res.total(w) or (gv == give and w == want):
				continue
			out.append({"give": gv, "want": w, "score": _score(hand, give, want, gv, w)})
	out.sort_custom(func(a, b): return a.score < b.score)
	return out


## Alle Mengen mit 1 bis most Karten aus hand, ohne die gewünschten Rohstoffe.
static func _hands(hand: Array, want: Array, most: int) -> Array:
	var out: Array = [Res.empty()]
	for r in Res.COUNT:
		if want[r] > 0:
			continue
		var next: Array = []
		for base in out:
			for n in range(0, mini(int(hand[r]), most - Res.total(base)) + 1):
				var v: Array = base.duplicate()
				v[r] = n
				next.append(v)
		out = next
	return out.filter(func(v): return Res.total(v) > 0)


## Kleiner = besser für from: wenig Aufpreis, wenig Änderung, lieber Karten, von denen er viele hat.
static func _score(hand: Array, give: Array, want: Array, gv: Array, w: Array) -> float:
	var s := 2.0 * (Res.total(gv) - Res.total(give)) + 3.0 * (Res.total(want) - Res.total(w))
	for r in Res.COUNT:
		s += 0.5 * absi(gv[r] - give[r])
		s -= 0.05 * gv[r] * hand[r]
	return s
