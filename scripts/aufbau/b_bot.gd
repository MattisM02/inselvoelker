extends RefCounted
## Aufbau: Computergegner. Ein einfacher Plan auf dem Regelkern (b_game.gd): wachsen, Stadt, Siedlung, Weg zum
## besten freien Platz, Wahrzeichen; was fehlt, tauscht er aus dem Überschuss. Die Stufe bestimmt, wie oft er
## nachdenkt (aufbau.json bot.think_seconds); Leicht tauscht nicht und stellt keine Wächter.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const Res = preload("res://scripts/core/res.gd")

var game: BGame
var player := 0
var level := "medium"
var _next := 0
## Online am Gast (Tests): (Befehl, Angaben) geht als Wunsch an den Host statt direkt in die Partie.
var act := Callable()


func _init(g: BGame, p: int, lv := "medium") -> void:
	game = g
	player = p
	level = lv


func _vertex_score(v: int) -> float:
	var score := 0.0
	var seen := {}
	for hi in game.board.vertices[v].hexes:
		var r := game.hex_res(hi)
		if r < 0:
			continue
		score += game.pips(hi)
		if not seen.has(r):
			seen[r] = true
			score += 0.6
			if game.slots(player, hi) == 0 and _own_pips(r) == 0:
				score += 1.2
	if int(game.board.vertices[v].harbor) >= 0:
		score += 0.8
	return score


func _own_pips(r: int) -> int:
	var n := 0
	for v in game.buildings:
		if int(game.buildings[v].player) == player:
			for hi in game.board.vertices[v].hexes:
				if game.hex_res(hi) == r:
					n += game.pips(hi)
	return n


## Startplatz: [Ecke, Kante] – die ergiebigste freie Ecke, der Weg in Richtung der besten Nachbarschaft.
func setup_choice() -> Array:
	var best := -1
	var best_score := -1.0
	for v in game.setup_spots():
		var s := _vertex_score(v)
		if s > best_score:
			best_score = s
			best = v
	var edge := -1
	var edge_score := -1.0
	for ei in game.setup_roads(best):
		var o: int = game.board.other_end(ei, best)
		var s := 0.0
		for n in game.board.vertices[o].neighbors:
			if n != best:
				s = maxf(s, _vertex_score(n))
		if s > edge_score:
			edge_score = s
			edge = ei
	return [best, edge]


func _own(kind_city: int) -> Array:
	var out: Array = []
	for v in game.buildings:
		var b: Dictionary = game.buildings[v]
		if int(b.player) == player and (kind_city < 0 or int(bool(b.city)) == kind_city):
			out.append(int(v))
	return out


func _best(ids: Array) -> int:
	var best := -1
	var best_score := -INF
	for v in ids:
		var s := _vertex_score(int(v))
		if s > best_score:
			best_score = s
			best = int(v)
	return best


## Weg, der dem besten noch freien Bauplatz am nächsten kommt (-1: keiner).
func _road_choice() -> int:
	var spots: Array = game.valid_spots(player, "road")
	if spots.is_empty():
		return -1
	var goals: Array = []
	for v in game.board.vertices.size():
		if game._distance_ok(v):
			goals.append(v)
	if goals.is_empty():
		return int(spots[0])
	# Abstand jeder Ecke zum nächsten freien Bauplatz (in Kanten), gewichtet mit dessen Güte.
	var best := -1
	var best_score := -INF
	for ei in spots:
		var e = game.board.edges[int(ei)]
		for end in [e.a, e.b]:
			var dist := _hops(int(end), goals)
			for g in dist:
				var s: float = _vertex_score(int(g)) - 2.5 * float(dist[g])
				if s > best_score:
					best_score = s
					best = int(ei)
	return best


## Kantenabstand von v zu jedem Ziel aus goals (höchstens 3 Schritte; fremde Gebäude versperren den Weg).
func _hops(v: int, goals: Array) -> Dictionary:
	var out := {}
	var seen := {v: 0}
	var queue: Array = [v]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		var d: int = seen[cur]
		if goals.has(cur):
			out[cur] = d
		if d >= 3 or game._blocked_for(player, cur):
			continue
		for n in game.board.vertices[cur].neighbors:
			if not seen.has(n):
				seen[n] = d + 1
				queue.append(n)
	return out


## Befehl geben; true = ausgeführt (online: als Wunsch unterwegs, nur wenn er hier erlaubt aussieht).
func _do(a: String, args: Array) -> bool:
	if act.is_valid():
		if game.why_not(player, a, args) != "":
			return false
		act.call(a, args)
		return true
	return bool(game.command(player, a, args).ok)


func _try(kind: String, at: int) -> bool:
	return at >= 0 and _do("order", [kind, at])


## Tauscht für cost: gibt, wovon nach Abzug des Bedarfs am meisten übrig ist, und nimmt, was am meisten fehlt.
func _trade_for(cost: Array) -> bool:
	var res: Array = game.players[player].res
	var want := -1
	var lack := 0
	for r in Res.COUNT:
		var miss := int(cost[r]) - int(res[r])
		if miss > lack:
			lack = miss
			want = r
	if want < 0:
		return false
	var give := -1
	var spare := 0
	for r in Res.COUNT:
		var extra := int(res[r]) - int(cost[r]) - game.trade_rate(player, r) + 1
		if r != want and extra > spare:
			spare = extra
			give = r
	return give >= 0 and _do("trade", [give, want])


func _storm_threat() -> int:
	var to := game.storm_target()
	if to < 0 or game.slots(player, to) <= 0 or game.workers(player, to) <= 0:
		return -1
	for v in game.board.hexes[to].vertices:
		if v >= 0 and game.buildings.has(v) and int(game.buildings[v].player) == player and game.can_guard(player, v) == "":
			return int(v)
	return -1


## Nachdenken, wenn es wieder so weit ist. Höchstens eine Handlung je Nachdenken (plus Tausch und Fähigkeit).
func think() -> void:
	if game.phase != "run" or game.tick < _next:
		return
	_next = game.tick + game.ticks(float(game.acfg.get("bot", {}).get("think_seconds", {}).get(level, 4.0)))
	var pl = game.players[player]
	if game.ability_block(player) == "":
		var id := game.ability_id(player)
		if id == "pathfinder":
			if _road_choice() >= 0 and game.valid_spots(player, "settlement").is_empty():
				_do("use_ability", [])
				_try("road", _road_choice())
		elif id != "market_day" or pl.card_count() >= 5:
			_do("use_ability", [])
	# Wachsen ist billig und lohnt immer.
	for v in _own(-1):
		if game.can_grow(player, v) == "":
			_do("grow", [v])
			return
	if level != "easy":
		var threat := _storm_threat()
		if threat >= 0 and (level == "hard" or game.guards_of(player) < 3):
			_do("make_guard", [threat])
			return
	var cities: Array = _own(1)
	var villages: Array = _own(0)
	var spots: Array = game.valid_spots(player, "settlement")
	# Ziele in der Reihenfolge, in der er sie bezahlt; das erste, das er sich nicht leisten kann, ist das Sparziel.
	var goals: Array = []
	if not spots.is_empty() and pl.settlements_left > 0:
		goals.append(["settlement", _best(spots)])
	if not villages.is_empty() and pl.cities_left > 0:
		goals.append(["city", _best(villages)])
	if not cities.is_empty() and game.can_order(player, "landmark", int(cities[0])) in ["", "cost"]:
		goals.append(["landmark", int(cities[0])])
	if spots.is_empty() and pl.settlements_left > 0 and game._pending(player, "road") == 0:
		goals.append(["road", _road_choice()])
	for goal in goals:
		if _try(str(goal[0]), int(goal[1])):
			return
	if goals.is_empty():
		# Nichts mehr zu bauen: Wege für den Längsten Handelsweg.
		if pl.roads_left > 0 and game.longest_road_holder != player:
			_try("road", _road_choice())
		return
	if level == "easy":
		return
	# Sparziel: das Ziel, dem am wenigsten fehlt.
	var goal: Array = []
	var least := 999
	for g in goals:
		if int(g[1]) < 0:
			continue
		var cost: Array = game.cost_of(player, str(g[0]), int(g[1]))
		var miss := 0
		for r in Res.COUNT:
			miss += maxi(0, int(cost[r]) - int(pl.res[r]))
		if miss < least:
			least = miss
			goal = g
	if not goal.is_empty():
		_trade_for(game.cost_of(player, str(goal[0]), int(goal[1])))
