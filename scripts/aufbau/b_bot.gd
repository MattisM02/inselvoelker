extends RefCounted
## Aufbau: Computergegner. Ein einfacher Plan auf dem Regelkern (b_game.gd): wachsen, Stadt, Siedlung, Weg zum
## besten freien Platz, Wahrzeichen; was fehlt, tauscht er aus dem Überschuss.
## Die drei Stufen unterscheiden sich in Werten aus aufbau.json (bot.<Wert>.<Stufe>), gemessen mit
## tests/aufbau_sim.gd -- stufen und geprüft in tests/aufbau_stufen_test.gd:
##   think_seconds  wie oft er nachdenkt
##   actions        wie viel er je Nachdenken baut
##   trade_gap      Wartezeit zwischen zwei Tauschen (Leicht lässt seine Rohstoffe lange liegen)
##   trade_finish   tauscht erst, wenn das Ziel damit bezahlt ist, dann alles auf einmal (Schwer)
##   storm_guards   so viele Wächter stellt er gegen den Sturm (Mittel; bringt die Stärkste Wache)
##   offer_gap      Wartezeit zwischen zwei Angeboten an die Mitspieler (1:1; b_game.gd offer/accept); 0 = bietet nie an

const BGame = preload("res://scripts/aufbau/b_game.gd")
const Res = preload("res://scripts/core/res.gd")

var game: BGame
var player := 0
var level := "medium"
var _next := 0
var _trade_next := 0
var _offer_next := 0
## Online am Gast (Tests): (Befehl, Angaben) geht als Wunsch an den Host statt direkt in die Partie.
var act := Callable()


func _init(g: BGame, p: int, lv := "medium") -> void:
	game = g
	player = p
	level = lv


## Wert der Stufe aus aufbau.json (bot.<key>.<Stufe>).
func _opt(key: String, fallback: float) -> float:
	return float(game.acfg.get("bot", {}).get(key, {}).get(level, fallback))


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


func _buy(goal: Array) -> bool:
	return _try(str(goal[0]), int(goal[1]))


func _goal_cost(goal: Array) -> Array:
	return game.cost_of(player, str(goal[0]), int(goal[1]))


## Nachdenken, wenn es wieder so weit ist: die Fähigkeit, dann so viele Handlungen, wie die Stufe erlaubt.
func think() -> void:
	if game.phase != "run" or game.tick < _next:
		return
	_next = game.tick + game.ticks(_opt("think_seconds", 4.0))
	var pl = game.players[player]
	if game.ability_block(player) == "":
		var id := game.ability_id(player)
		if id == "pathfinder":
			if _road_choice() >= 0 and game.valid_spots(player, "settlement").is_empty():
				_do("use_ability", [])
				_try("road", _road_choice())
		elif id != "market_day" or pl.card_count() >= 5:
			_do("use_ability", [])
	# Als Wunsch an den Host (act) zeigt sich das Ergebnis erst später: dann eine Handlung je Nachdenken.
	for n in (1 if act.is_valid() else int(_opt("actions", 1.0))):
		if not _turn():
			break


## Eine Handlung: wachsen, Wächter gegen den Sturm, bauen; sonst fürs nächste Ziel tauschen. true = es wurde
## gebaut oder gewachsen (Schwer denkt dann gleich weiter).
func _turn() -> bool:
	if game.phase != "run":
		return false
	var pl = game.players[player]
	# Wachsen ist billig und lohnt immer.
	for v in _own(-1):
		if game.can_grow(player, v) == "":
			return _do("grow", [v])
	var threat := _storm_threat()
	if threat >= 0 and game.guards_of(player) < int(_opt("storm_guards", 0.0)):
		return _do("make_guard", [threat])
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
		if _buy(goal):
			return true
	if goals.is_empty():
		# Nichts mehr zu bauen: Wege für den Längsten Handelsweg.
		if pl.roads_left > 0 and game.longest_road_holder != player:
			return _try("road", _road_choice())
		return false
	# Sparziel: das Ziel, dem am wenigsten fehlt.
	var goal: Array = []
	var least := 999
	for g in goals:
		if int(g[1]) < 0:
			continue
		var cost: Array = _goal_cost(g)
		var miss := 0
		for r in Res.COUNT:
			miss += maxi(0, int(cost[r]) - int(pl.res[r]))
		if miss < least:
			least = miss
			goal = g
	if goal.is_empty():
		return false
	var cost := _goal_cost(goal)
	# Mit Mitspielern tauscht es sich 1:1, also zuerst dort: ein passendes Angebot annehmen, sonst selbst anbieten.
	if _take_offer(cost):
		return _buy(goal)
	_post_offer(cost)
	if _opt("trade_finish", 0.0) > 0.0:
		# Nur tauschen, wenn das Ziel damit bezahlt ist: erst rechnen, dann alles auf einmal.
		if not _can_finish(cost):
			return false
		# Als Wunsch an den Host (act) ändert ein Tausch hier noch nichts: dann je Nachdenken nur einer.
		while _trade_for(cost) and not act.is_valid():
			pass
		return _buy(goal)
	# Tauschen kostet (4:1): Zwischen zwei Tauschen liegt je Stufe eine Wartezeit (aufbau.json bot.trade_gap).
	# Am Markttag (1:1) kostet es nichts: dann ohne Wartezeit (Leicht nutzt das nicht).
	var market: bool = level != "easy" and game.market_open(player)
	if (market or game.tick >= _trade_next) and _trade_for(cost):
		if not market:
			_trade_next = game.tick + game.ticks(_opt("trade_gap", 0.0))
		return _buy(goal)
	return false


## Angebot eines Mitspielers annehmen, wenn ihm das Gebotene fürs Ziel fehlt und er das Verlangte übrig hat.
## Mittel und Schwer geben nichts an den, der kurz vor dem Sieg steht.
func _take_offer(cost: Array) -> bool:
	var res: Array = game.players[player].res
	for from in game.players.size():
		if from == player or not game.has_offer(from):
			continue
		var o: Dictionary = game.offer_of(from)
		if int(res[o.give]) >= int(cost[o.give]) or int(res[o.get]) - int(cost[o.get]) < 1:
			continue
		if level != "easy" and game.vp(from) >= game.win_points() - 2:
			continue
		if _do("accept", [from]):
			return true
	return false


## Den Mitspielern anbieten: gibt, wovon nach Abzug des Bedarfs am meisten übrig ist, für das, was am meisten fehlt.
func _post_offer(cost: Array) -> void:
	var gap := _opt("offer_gap", 45.0)
	if gap <= 0.0 or game.tick < _offer_next or game.has_offer(player):
		return
	var res: Array = game.players[player].res
	var want := -1
	var lack := 0
	var give := -1
	var spare := 0
	for r in Res.COUNT:
		var d := int(res[r]) - int(cost[r])
		if -d > lack:
			lack = -d
			want = r
		if d > spare:
			spare = d
			give = r
	if want < 0 or give < 0:
		return
	if _do("offer", [give, want]):
		_offer_next = game.tick + game.ticks(gap)


## Reicht der Überschuss, um alles Fehlende für cost einzutauschen?
func _can_finish(cost: Array) -> bool:
	var res: Array = game.players[player].res
	var need := 0
	var can := 0
	for r in Res.COUNT:
		var d := int(res[r]) - int(cost[r])
		if d < 0:
			need -= d
		else:
			can += d / game.trade_rate(player, r)
	return need > 0 and can >= need
