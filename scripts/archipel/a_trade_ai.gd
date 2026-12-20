extends RefCounted
## Antworten der Computer auf Handelsangebote im Archipel (nur Rechnen, keine Oberfläche).

const AGame = preload("res://scripts/archipel/a_game.gd")

## Ab so vielen Runden Wartezeit gilt ein Rohstoff dem Computer als dringend.
const URGENT := 3.0


## Nimmt Computer me das Angebot von from an (er bekommt give, er gibt want)? {yes, reason}.
## Jede Karte zählt doppelt, wenn er sie dringend braucht, Waren so viel wie ihre zwei Rohstoffe. Er gibt nie mehr
## her, als er bekommt, und hilft niemandem mit Waren über die letzte Stufe des Monuments.
static func verdict(g: AGame, bot, me: int, from: int, give: Array, want: Array) -> Dictionary:
	var info: Dictionary = bot._info(g, me)
	var have: Array = g.players[me].stock
	var last_stage: bool = int(g.players[from].monument) >= g.monument_stages(from) - 1
	if last_stage and AGame.total(want.slice(AGame.RAW)) > 0:
		return {"yes": false, "reason": "hilft niemandem kurz vor dem Sieg"}
	for i in AGame.GOODS:
		if int(give[i]) > g.room_for(me, i) or int(want[i]) > g.room_for(from, i):
			return {"yes": false, "reason": "braucht nichts davon"}
	var gain := 0.0
	var loss := 0.0
	var fair := 0
	var wanted: Array = []
	for i in AGame.GOODS:
		var plain := 1.0 if i < AGame.RAW else 2.0
		fair += int(plain) * (int(give[i]) - int(want[i]))
		var useful := mini(int(give[i]), _missing(info, have, i))
		gain += 2.0 * plain * useful + 0.75 * plain * (int(give[i]) - useful)
		if useful > 0:
			wanted.append(AGame.NAMES[i])
		var cheap := mini(int(want[i]), _spare(info, have, i))
		loss += plain * cheap + 2.0 * plain * (int(want[i]) - cheap)
	if wanted.is_empty():
		return {"yes": false, "reason": "braucht nichts davon"}
	if fair < 0 or gain <= loss:
		return {"yes": false, "reason": "will dafür nicht so viel hergeben"}
	return {"yes": true, "reason": "braucht " + ", ".join(wanted)}


## Wie viele Einheiten von Gut i dem Computer gerade fehlen.
static func _missing(info: Dictionary, have: Array, i: int) -> int:
	if i >= AGame.RAW:
		return maxi(0, int(info.ware_need[i - AGame.RAW]) - int(have[i]))
	return maxi(0, 4 - int(have[i])) if info.wait[i] > URGENT else 0


## Wie viele Einheiten von Gut i er leicht entbehren kann.
static func _spare(info: Dictionary, have: Array, i: int) -> int:
	if i >= AGame.RAW:
		return maxi(0, int(have[i]) - int(info.ware_need[i - AGame.RAW]))
	return maxi(0, int(have[i]) - (4 if info.wait[i] > URGENT else maxi(1, int(info.reserve[i]))))


## Ähnlichstes Angebot, das me annähme: höchstens eine Karte mehr oder ein anderes Gut. {give, want} oder {}.
static func find_counter(g: AGame, bot, me: int, from: int, give: Array, want: Array) -> Dictionary:
	var hand: Array = g.players[from].stock
	var limit := maxi(_cost(give), _cost(want)) + 1
	var tries: Array = []
	for i in AGame.GOODS:
		if int(want[i]) > 0:
			continue
		for n in [1, 2, 3]:
			var only := AGame.empty()
			only[i] = n
			var more: Array = give.duplicate()
			more[i] += n
			for a in [only, more]:
				if a != give and _cost(a) <= limit and AGame.covers(hand, a):
					tries.append(a)
	# Billigstes zuerst, bei Gleichstand das ähnlichste.
	var score := func(a: Array) -> float:
		var d := 0.0
		for i in AGame.GOODS:
			d += 0.01 * absi(int(a[i]) - int(give[i]))
		return _cost(a) + d
	tries.sort_custom(func(a, b): return score.call(a) < score.call(b))
	for a in tries:
		if verdict(g, bot, me, from, a, want).yes:
			return {"give": a, "want": want.duplicate()}
	return {}


## Nennwert: Rohstoff 1, Ware 2 (so viel kostet sie in der Werkstatt).
static func _cost(a: Array) -> int:
	return AGame.total(a) + AGame.total(a.slice(AGame.RAW))
