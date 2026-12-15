extends RefCounted
## Einfacher Heuristik-Bot, nur für Tests und die Balancing-Simulation (keine spielbaren Gegner).
## step(g) führt genau eine Aktion für den Spieler aus, der gerade handeln muss.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")

const PIPS := {2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 8: 5, 9: 4, 10: 3, 11: 2, 12: 1}
const MAX_ACTIONS_PER_TURN := 40

var rng := RandomNumberGenerator.new()
var actions_this_turn := 0
var traded_this_turn := false
var _turn_seen := -1


func _init(seed_value := 0) -> void:
	rng.seed = seed_value


## Welcher Spieler muss gerade entscheiden.
static func actor(g) -> int:
	match g.phase:
		Game.Phase.DISCARD:
			return g.discarding_player()
		Game.Phase.TRADE_PENDING:
			return int(g.pending_trade.to)
	return g.active


func step(g) -> Dictionary:
	if g.turn_number != _turn_seen:
		_turn_seen = g.turn_number
		actions_this_turn = 0
		traded_this_turn = false
	match g.phase:
		Game.Phase.SETUP_SETTLEMENT:
			return g.place_setup_settlement(_best_vertex(g, g.active, g.valid_settlement_spots(g.active)))
		Game.Phase.SETUP_ROAD:
			return g.place_setup_road(_best_road(g, g.active))
		Game.Phase.ROLL:
			return g.roll()
		Game.Phase.DISCARD:
			var p: int = g.discarding_player()
			return g.discard(p, _discard_choice(g, p, int(g.discard_needed[p])))
		Game.Phase.MOVE_STORM:
			return g.move_storm(_storm_target(g))
		Game.Phase.STEAL:
			var best: int = g.steal_candidates[0]
			for c in g.steal_candidates:
				if g.public_vp(c) > g.public_vp(best):
					best = c
			return g.steal(best)
		Game.Phase.ROAD_BUILDING:
			var spots: Array = g.valid_road_spots(g.active)
			if spots.is_empty():
				return g.finish_free_roads()
			return g.build_free_road(_best_road(g, g.active))
		Game.Phase.TRADE_PENDING:
			return g.respond_trade(_accept_trade(g))
		Game.Phase.MAIN:
			actions_this_turn += 1
			if actions_this_turn > MAX_ACTIONS_PER_TURN:
				return g.end_turn()
			return _main_action(g)
	return {"ok": false, "err": "Bot: nichts zu tun"}


# --- Bewertung -----------------------------------------------------------------

func _vertex_score(g, v: int, p: int) -> float:
	var s := 0.0
	var seen := {}
	for hi in g.board.vertices[v].hexes:
		var h = g.board.hexes[hi]
		if not h.land or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var pip: int = PIPS.get(int(h.number), 0)
		if hi == g.storm_hex:
			pip = int(pip / 2)
		s += pip
		var r: int = Res.TERRAIN_RES[h.terrain]
		if not seen.has(r):
			s += 1.0
			seen[r] = true
	if g.board.vertices[v].harbor >= 0:
		s += 1.0
	if g.players[p].people_id == "seefahrerbund" and g.board.vertices[v].coastal:
		s += 1.5
	if g.players[p].people_id == "bergvolk":
		for hi in g.board.vertices[v].hexes:
			if g.board.hexes[hi].terrain == "mountains":
				s += 1.5
	return s + rng.randf() * 0.5


func _best_vertex(g, p: int, spots: Array) -> int:
	var best := -1
	var best_s := -1.0
	for v in spots:
		var s := _vertex_score(g, v, p)
		if s > best_s:
			best_s = s
			best = v
	return best


## Kante, deren freies Ende zu einem guten künftigen Bauplatz führt.
func _best_road(g, p: int) -> int:
	var spots: Array = g.valid_road_spots(p)
	var best: int = spots[0] if not spots.is_empty() else -1
	var best_s := -1.0
	for ei in spots:
		var e = g.board.edges[ei]
		var s := 0.0
		for v in [e.a, e.b]:
			if g._distance_ok(v):
				s = maxf(s, _vertex_score(g, v, p))
			for n in g.board.vertices[v].neighbors:
				if g._distance_ok(n):
					s = maxf(s, _vertex_score(g, n, p) * 0.7)
		s += rng.randf()
		if s > best_s:
			best_s = s
			best = ei
	return best


func _storm_target(g) -> int:
	var me: int = g.active
	var best: int = g.valid_storm_hexes()[0]
	var best_s := -1000.0
	for hi in g.valid_storm_hexes():
		var h = g.board.hexes[hi]
		var s := 0.0
		for v in h.vertices:
			if v < 0 or not g.buildings.has(v):
				continue
			var b = g.buildings[v]
			var w: float = (2.0 if b.city else 1.0) * float(PIPS.get(int(h.number), 0))
			if b.player == me:
				s -= w * 3.0
			else:
				s += w * (1.0 + g.public_vp(b.player) * 0.2)
		s += rng.randf() * 0.1
		if s > best_s:
			best_s = s
			best = hi
	return best


func _discard_choice(g, p: int, n: int) -> Array:
	var hand: Array = g.players[p].res.duplicate()
	var out := Res.empty()
	for k in n:
		var top := 0
		for r in Res.COUNT:
			if hand[r] > hand[top]:
				top = r
		hand[top] -= 1
		out[top] += 1
	return out


## Was der Spieler als Nächstes bauen will (Kosten-Array) oder leer.
func _target_cost(g, p: int) -> Array:
	var pl = g.players[p]
	if pl.cities_left > 0 and not g.valid_city_spots(p).is_empty():
		return g.cost_of(p, "city")
	if pl.settlements_left > 0:
		var spots: Array = g.valid_settlement_spots(p)
		if not spots.is_empty():
			return g.cost_of(p, "settlement", spots[0])
	if not g.dev_deck.is_empty():
		return g.cost_of(p, "dev")
	if pl.roads_left > 0:
		return g.cost_of(p, "road")
	return Res.empty()


func _missing(have: Array, need: Array) -> Array:
	var m := Res.empty()
	for r in Res.COUNT:
		m[r] = maxi(0, need[r] - have[r])
	return m


func _accept_trade(g) -> bool:
	var t: Dictionary = g.pending_trade
	if not g.trade_target_can_pay():
		return false
	if g.total_vp(t.from) >= 8:
		return false
	var me: int = t.to
	var need := _missing(g.players[me].res, _target_cost(g, me))
	for r in Res.COUNT:
		if t.give[r] > 0 and need[r] > 0:
			return true
	return rng.randf() < 0.2


# --- Hauptphase ----------------------------------------------------------------

func _main_action(g) -> Dictionary:
	var p: int = g.active
	var pl = g.players[p]

	# Entwicklungskarte ausspielen
	var playable: Array = g.playable_dev_types(p)
	if not playable.is_empty():
		var r := _try_dev(g, p, playable)
		if not r.is_empty():
			return r

	# Volksfähigkeit
	if g.ability_block_reason(p) == "":
		var r2 := _try_ability(g, p)
		if r2.ok:
			return r2

	# Bauen: Stadt > Siedlung > Entwicklung > Straße
	if pl.cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")):
		var cs: Array = g.valid_city_spots(p)
		if not cs.is_empty():
			return g.build_city(_best_vertex(g, p, cs))
	var aff: Array = g.affordable_settlement_spots(p)
	if not aff.is_empty():
		return g.build_settlement(_best_vertex(g, p, aff))
	var target := _target_cost(g, p)
	var want_settlement: bool = pl.settlements_left > 0 and not g.valid_settlement_spots(p).is_empty()
	if not g.dev_deck.is_empty() and g.can_afford(p, g.cost_of(p, "dev")) and not want_settlement:
		return g.buy_dev()
	if pl.roads_left > 0 and g.can_afford(p, g.cost_of(p, "road")) and not g.valid_road_spots(p).is_empty():
		if not want_settlement or rng.randf() < 0.3:
			return g.build_road(_best_road(g, p))

	# Handel Richtung Ziel
	var need := _missing(pl.res, target)
	if Res.total(need) > 0:
		var want := -1
		for r in Res.COUNT:
			if need[r] > 0 and g.bank[r] > 0:
				want = r
				break
		if want >= 0:
			for r in Res.COUNT:
				var spare: int = pl.res[r] - target[r]
				if r != want and spare >= g.trade_rate(p, r):
					return g.bank_trade(r, want)
			# Ein einfaches 1:1-Angebot an den nächsten Spieler, einmal pro Zug.
			if not traded_this_turn:
				traded_this_turn = true
				for r in Res.COUNT:
					if r != want and pl.res[r] - target[r] >= 1:
						var give := Res.empty()
						give[r] = 1
						var get_arr := Res.empty()
						get_arr[want] = 1
						var to: int = (p + 1 + rng.randi_range(0, g.players.size() - 2)) % g.players.size()
						return g.propose_trade(to, give, get_arr)
	return g.end_turn()


func _try_dev(g, p: int, playable: Array) -> Dictionary:
	if playable.has("guard"):
		var hurt := false
		var h = g.board.hexes[g.storm_hex]
		for v in h.vertices:
			if v >= 0 and g.buildings.has(v) and g.buildings[v].player == p:
				hurt = true
		if hurt or rng.randf() < 0.5:
			return g.play_dev("guard")
	if playable.has("monopoly"):
		var best := 0
		var best_n := 0
		for r in Res.COUNT:
			var n := 0
			for o in g.players:
				if o.index != p:
					n += o.res[r]
			if n > best_n:
				best_n = n
				best = r
		if best_n >= 3:
			return g.play_dev("monopoly", {"res": best})
	if playable.has("discovery"):
		var need := _missing(g.players[p].res, _target_cost(g, p))
		var picks: Array = []
		for r in Res.COUNT:
			for k in need[r]:
				if picks.size() < 2:
					picks.append(r)
		while picks.size() < 2:
			picks.append(rng.randi_range(0, Res.COUNT - 1))
		var res: Dictionary = g.play_dev("discovery", {"res": picks})
		if res.ok:
			return res
	if playable.has("road_building") and g.players[p].roads_left > 0 and not g.valid_road_spots(p).is_empty():
		return g.play_dev("road_building")
	return {}


func _try_ability(g, p: int) -> Dictionary:
	var pl = g.players[p]
	match pl.ability().get("id", ""):
		"market_day":
			var target := _target_cost(g, p)
			var need := _missing(pl.res, target)
			var n: int = g.ability_amount(p)
			var want := -1
			for r in Res.COUNT:
				if need[r] > 0 and g.bank[r] >= n:
					want = r
					break
			if want < 0:
				return {"ok": false}
			for r in Res.COUNT:
				if r != want and pl.res[r] - target[r] >= n:
					return g.use_ability({"give": r, "get": want})
			return {"ok": false}
		"privateer":
			var targets: Array = g.privateer_targets(p)
			var best: int = targets[0]
			for t in targets:
				if g.public_vp(t) > g.public_vp(best):
					best = t
			return g.use_ability({"victim": best})
		_:
			return g.use_ability({})
