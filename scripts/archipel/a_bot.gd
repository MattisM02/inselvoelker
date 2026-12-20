extends RefCounted
## Computergegner für den Testmodus Archipel: einfach, aber vollständig.
## Er führt eine Wunschliste (Werkstätten für die nächste Monument-Stufe, Bedingungen der Stufe,
## mehr Ertrag beim knappsten Rohstoff, Seewege) und baut den obersten Wunsch, den er bezahlen kann.
## step() führt genau eine Handlung aus, damit die Ansicht jede einzeln zeigen kann.

const AGame = preload("res://scripts/archipel/a_game.gd")
const Board = preload("res://scripts/archipel/a_board.gd")

const RAW := 5
const GOODS := 10
## Ab so vielen Runden Wartezeit auf einen Rohstoff baut der Bot mehr Ertrag.
const WAIT_OK := 3.0
## Ab so vielen eigenen Zügen Arbeit für eine Ware baut er eine zweite Werkstatt.
const WORK_OK := 7.0
## Ab so vielen Runden Wartezeit gilt ein Rohstoff als Engpass, dem alles andere nachsteht.
const SEVERE_WAIT := 12.0
## Bis zu so vielen Produktionsgebäuden geht Ertrag vor Werkstätten.
const EARLY_PRODS := 4
## Dauert das Monument beim heutigen Ertrag noch länger als so viele Runden, geht Ertrag vor.
const GROW_ROUNDS := 8.0
## Ab so vielen Runden lohnen auch neue Dörfer, Ausbau und Überfahrten für mehr Ertrag.
const EXPAND_ROUNDS := 12.0
## Ab so vielen Stück wird ein Rohstoff auch dann verarbeitet, wenn der nächsten Stufe noch anderes fehlt.
const SPARE_RAW := 8
## Dauert das Monument noch länger als so viele Runden, geht Tuch zuerst in Segel.
const SAIL_ROUNDS := 4.0

var rng := RandomNumberGenerator.new()
var _reach_cache := {}


func _init(seed_value := 1) -> void:
	rng.seed = seed_value


## Spielt den ganzen Zug des aktiven Spielers.
func play_turn(g: AGame) -> void:
	for i in 80:
		var kind := step(g)
		if kind == "end" or kind == "over":
			return
	if g.phase == AGame.Phase.MAIN:
		g.end_turn()


## Eine Handlung. Liefert ihre Art ("roll", "storm", "trade", "end", "over" oder die Bauart).
func step(g: AGame) -> String:
	var p := g.current
	match g.phase:
		AGame.Phase.ROLL:
			g.roll()
			return "roll"
		AGame.Phase.STORM:
			g.move_storm(_storm_target(g, p))
			return "storm"
		AGame.Phase.MAIN:
			return _main_step(g, p)
	return "over"


func _main_step(g: AGame, p: int) -> String:
	if g.can_build_monument(p):
		g.build_monument(p)
		return "monument"
	var stock: Array = g.players[p].stock
	var info := _info(g, p)
	# Proviant: Brot, das die nächste Stufe nicht braucht, gegen Rohstoffe; ab 2 lohnt sich auch, dafür zu backen.
	var extra := 0
	for moved in g.provision_gain(p).values():
		extra += AGame.total(moved)
	if extra >= 1 and stock[AGame.BREAD] > info.stage_need[3] and g.provision(p):
		return "provision"
	if extra >= 2 and not bool(g.players[p].get("provisioned", false)):
		info.extra_wares[3] = 1
	if _use_wares(g, p, info):
		return "ware"
	if g.builds_left > 0 or (stock[AGame.ASHLAR] > info.stage_need[4] and g.extra_build_block(p) == ""):
		var wishes := _wishes(g, p, info)
		var reserved := AGame.empty()
		# Nach dem Aufbau zuerst die Waren der nächsten Stufe herstellen, erst der Rest wird verbaut.
		if not info.growing:
			if _craft(g, p, info, false):
				return "craft"
			for r in RAW:
				var open: int = info.stage_need[r] - stock[RAW + r]
				if open > 0 and info.work_levels[r] > 0:
					reserved[r] = 2 * mini(info.work_levels[r], open)
		var blocked := false
		for w in wishes:
			var cost: Array = w.cost
			var ok := true
			for i in GOODS:
				if cost[i] > maxi(0, stock[i] - reserved[i]):
					ok = false
			if ok and g.builds_left <= 0:
				# Alle Bauaktionen verbraucht, aber noch ein Bau bezahlbar: 1 Quader gibt eine mehr.
				if g.extra_build(p):
					return "extra"
			elif ok and w.run.call():
				return str(w.kind)
			if not blocked:
				if _trade_for(g, p, cost, info):
					return "trade"
				for i in GOODS:
					reserved[i] += cost[i]
				blocked = true
	# Freie Schiffe verstärken den vollsten Seeweg, wenn keine Überfahrt ansteht.
	if g.players[p].ships_free > 0 and not info.wants_cross and not g.players[p].routes.is_empty():
		var best := -1
		var most := -1
		var islands: Array = g.players[p].routes.keys()
		islands.sort()
		for island in islands:
			var n := AGame.total(g.players[p].depots.get(island, AGame.empty()))
			if n > most:
				most = n
				best = island
		if g.assign_ship(p, best):
			return "assign"
	# Überschuss gegen den knappsten Rohstoff tauschen: was reichlich da ist und wenig gebraucht wird.
	for r in RAW:
		var rate := g.bank_rate(p, r)
		if stock[r] - info.reserve[r] < rate + 1:
			continue
		var get := _most_wanted(g, p, info, r)
		if get >= 0 and info.wait[r] * 2.0 < info.wait[get] and g.bank_trade(p, r, get):
			return "trade"
	# Zum Schluss die übrige Kraft der Werkstätten nutzen: sie verfällt sonst.
	if _craft(g, p, info, true):
		return "craft"
	g.end_turn()
	return "end"


## Tuch als Segel setzen und vormerken, dass 1 Tuch und 1 Quader über das Monument hinaus nützlich sind.
func _use_wares(g: AGame, p: int, info: Dictionary) -> bool:
	var stock: Array = g.players[p].stock
	# Ein Segel bringt jeden Zug etwas: dafür geht auch Tuch der nächsten Stufe, solange das Monument noch dauert.
	var spare_cloth: int = stock[AGame.CLOTH] - (0 if info.remaining > SAIL_ROUNDS else info.stage_need[2])
	var islands: Array = g.players[p].routes.keys()
	islands.sort()
	for island in islands:
		var why := g.sail_block(p, island)
		if why == "" and spare_cloth >= 1 and g.set_sail(p, island):
			return true
		if why == "cloth" or why == "":
			info.extra_wares[2] = 1
	if g.extra_build_block(p) != "off":
		info.extra_wares[4] = 1
	return false


# ---------------------------------------------------------------- Lage

func _info(g: AGame, p: int) -> Dictionary:
	var pl: Dictionary = g.players[p]
	var stock: Array = pl.stock
	var income: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var work_levels: Array = [0, 0, 0, 0, 0]
	var work_rate: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var buildings := g.buildings_of(p)
	var prods := 0
	for b in buildings:
		if b.kind == "prod":
			prods += 1
			income[b.ware] += float(b.level) * Board.pips(int(g.board.hexes[b.hex].number)) / 36.0 * g.players.size()
		else:
			work_levels[b.ware] += g.workshop_capacity(int(b.level))
			work_rate[b.ware] += float(g.workshop_capacity(int(b.level))) + (1.0 if g.workshop_bonus(p, b.hex, b.ware) else 0.0)
	# Waren, die für das Monument noch fehlen (alle Stufen) und für die nächste Stufe.
	var ware_need: Array = [0, 0, 0, 0, 0]
	var stage_need: Array = [0, 0, 0, 0, 0]
	for st in range(pl.monument, g.monument_stages(p)):
		var c := g.monument_cost(p, st)
		for w in RAW:
			ware_need[w] += c[RAW + w]
			if st == pl.monument:
				stage_need[w] = c[RAW + w]
	# Bedarf: Holz und Lehm zum Bauen, dazu die Waren der nächsten Stufe voll und spätere halb.
	var demand: Array = [6.0, 4.0, 0.0, 0.0, 0.0]
	var wait: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	var reserve: Array = [0, 0, 0, 0, 0]
	for r in RAW:
		var open := maxi(0, ware_need[r] - stock[RAW + r])
		var open_now := maxi(0, stage_need[r] - stock[RAW + r])
		demand[r] += 2.0 * open_now + 1.0 * (open - open_now)
		reserve[r] = mini(4, 2 * open)
		wait[r] = maxf(0.0, demand[r] - stock[r]) / (income[r] + 0.04)
	# Runden bis zum fertigen Monument beim heutigen Ertrag: solange das lang ist, lohnt mehr Ertrag.
	var remaining := 0.0
	for r in RAW:
		var raw_need: float = 2.0 * maxi(0, int(ware_need[r]) - int(stock[RAW + r])) - float(stock[r])
		if raw_need > 0.0:
			remaining = maxf(remaining, raw_need / (income[r] + 0.04))
	var growing := prods < EARLY_PRODS or remaining > GROW_ROUNDS
	return {
		"remaining": remaining, "growing": growing,
		"buildings": buildings, "income": income, "work_levels": work_levels, "work_rate": work_rate,
		"ware_need": ware_need, "stage_need": stage_need, "demand": demand, "wait": wait, "reserve": reserve,
		"wants_cross": false, "opening": {}, "extra_wares": [0, 0, 0, 0, 0], "prods": prods,
	}


# ---------------------------------------------------------------- Wünsche

func _wishes(g: AGame, p: int, info: Dictionary) -> Array:
	var out: Array = []
	var pl: Dictionary = g.players[p]
	var stock: Array = pl.stock
	var stage: Dictionary = g.monument_stage_cfg(p, pl.monument)
	var order: Array = [0, 1, 2, 3, 4]
	order.sort_custom(func(a, b): return info.wait[a] > info.wait[b])
	var severe: bool = info.wait[order[0]] > SEVERE_WAIT
	var prods: int = info.prods
	# Am Anfang zuerst Ertrag aufbauen, dann Werkstätten.
	if info.growing:
		_wish_income(g, p, info, order, severe, out)
	# 1. Werkstätten für die Waren der nächsten Stufe.
	for r in RAW:
		if info.stage_need[r] > stock[RAW + r] and info.work_levels[r] == 0 and (info.income[r] > 0.0 or stock[r] >= 2):
			_wish_workshop(g, p, info, r, out)
	# 2. Bedingungen der nächsten Stufe.
	_wish_needs(g, p, info, stage.get("need", {}), out)
	# 3. Mehr Ertrag beim knappsten Rohstoff.
	if not info.growing:
		_wish_income(g, p, info, order, severe, out)
	# 4. Werkstätten für spätere Stufen und mehr Durchsatz, sobald die nächste Stufe versorgt ist.
	var stage_ready := true
	for r in RAW:
		if info.stage_need[r] > stock[RAW + r] and info.work_levels[r] == 0:
			stage_ready = false
	for r in RAW:
		var open: int = info.ware_need[r] - stock[RAW + r]
		if open <= 0 or not stage_ready:
			continue
		if info.stage_need[r] <= stock[RAW + r] and info.wait[0] > WAIT_OK and info.work_levels[r] == 0 and info.stage_need != info.ware_need and _stage_open(info, stock) > 2:
			continue
		if info.work_levels[r] == 0:
			if info.income[r] > 0.0 or stock[r] >= 2:
				_wish_workshop(g, p, info, r, out)
		elif float(open) / maxf(1.0, info.work_rate[r]) > WORK_OK and info.income[r] * 0.5 > info.work_levels[r]:
			_wish_workshop(g, p, info, r, out)
	# 5. Bedingungen der übernächsten Stufe schon vorbereiten.
	if pl.monument + 1 < g.monument_stages(p):
		_wish_needs(g, p, info, g.monument_stage_cfg(p, pl.monument + 1).get("need", {}), out)
	# 6. Handelsposten als günstige Zugabe.
	for isl in g.board.islands:
		if not severe and g.post_spot_ok(p, isl.id):
			var island: int = isl.id
			_add(g, p, info, out, "post", g.cost_of("post"), func(): return g.build_post(p, island))
	return out


## Wie viele Waren der nächsten Stufe noch fehlen.
func _stage_open(info: Dictionary, stock: Array) -> int:
	var n := 0
	for r in RAW:
		n += maxi(0, info.stage_need[r] - stock[RAW + r])
	return n


func _wish_income(g: AGame, p: int, info: Dictionary, order: Array, severe: bool, out: Array) -> void:
	for i in 2:
		var r: int = order[i]
		# Fehlt ein Rohstoff sehr, geht alles zuerst in ihn.
		if info.wait[r] > WAIT_OK and (i == 0 or not severe):
			_wish_more(g, p, info, r, out)


## Hängt einen Wunsch an. Fehlt für seine Waren die Werkstatt, kommt diese davor.
func _add(g: AGame, p: int, info: Dictionary, out: Array, kind: String, cost: Array, run: Callable) -> void:
	var stock: Array = g.players[p].stock
	for r in RAW:
		if cost[RAW + r] > 0:
			info.extra_wares[r] = maxi(info.extra_wares[r], cost[RAW + r])
			if cost[RAW + r] > stock[RAW + r] and info.work_levels[r] == 0 and not _has_kind(out, "workshop%d" % r):
				_wish_workshop(g, p, info, r, out)
	out.append({"kind": kind, "cost": cost, "run": run})


func _has_kind(out: Array, kind: String) -> bool:
	for w in out:
		if w.kind == kind:
			return true
	return false


## Eine Werkstatt für Ware raw braucht ein erschlossenes Feld mit diesem Rohstoff; sonst kommt erst das Dorf dorthin.
func _wish_workshop(g: AGame, p: int, info: Dictionary, raw: int, out: Array) -> void:
	if _has_kind(out, "workshop%d" % raw) or info.opening.has(raw):
		return
	var best := -1
	var best_score := -999.0
	for hi in _access_hexes(g, p):
		if g.board.hex_res(hi) != raw or g.free_slot(p, hi) < 0:
			continue
		var score := 0.0
		if g.workshop_bonus(p, hi, raw):
			score += 50.0
		# Plätze auf guten Zahlen lieber für Produktionsgebäude frei lassen.
		if g.prod_count(p, hi) < g.prod_cap(p):
			score -= Board.pips(int(g.board.hexes[hi].number))
		if hi != -1 and int(g.board.hexes[hi].island) != g.players[p].home:
			score -= 1.0
		if score > best_score:
			best_score = score
			best = hi
	if best < 0:
		info.opening[raw] = true  # Ein Schiff kostet selbst Waren: nicht im Kreis wünschen.
		if not _wish_open(g, p, info, raw, out):
			_wish_cross(g, p, info, raw, "", out)
			_wish_demolish(g, p, raw, out)
		return
	var hi2 := best
	out.append({"kind": "workshop%d" % raw, "cost": g.cost_of("workshop"), "run": func(): return g.build_workshop(p, hi2, g.free_slot(p, hi2))})


## Festgebaut: Die Werkstatt für raw hat keinen Platz, und es geht weder über Land noch übers Meer weiter (oder das
## Schiff dorthin braucht selbst diese Ware). Dann weicht das schwächste eigene Gebäude auf einem solchen Feld, aber
## nur, wenn die Werkstatt im selben Zug noch folgen kann.
func _wish_demolish(g: AGame, p: int, raw: int, out: Array) -> void:
	if g.builds_left < 2 or not g.can_afford(p, g.cost_of("workshop")):
		return
	for w in out:
		if w.kind in ["cross", "harbor"] or (w.kind == "ship" and (w.cost[RAW + raw] == 0 or g.can_afford(p, w.cost))):
			return
	var best := {}
	var best_worth := INF
	for b in g.buildings_of(p):
		if int(b.ware) != raw or not g.has_access(p, b.hex) or not g.slot_allowed(p, b.hex, b.slot):
			continue
		var worth := float(b.level) * Board.pips(int(g.board.hexes[b.hex].number))
		if worth < best_worth:
			best_worth = worth
			best = b
	if not best.is_empty():
		var hi: int = best.hex
		var s: int = best.slot
		out.append({"kind": "demolish", "cost": AGame.empty(), "run": func(): return g.demolish(p, hi, s)})


func _wish_needs(g: AGame, p: int, info: Dictionary, need: Dictionary, out: Array) -> void:
	for k in need:
		if g.need_value(p, str(k)) >= int(need[k]):
			continue
		match str(k):
			"level3":
				var best := {}
				for b in info.buildings:
					if b.level < 3 and (best.is_empty() or b.level > best.level or (b.level == best.level and b.kind == "prod" and best.kind != "prod")):
						best = b
				if not best.is_empty():
					var hi: int = best.hex
					var s: int = best.slot
					_add(g, p, info, out, "upgrade", g.upgrade_cost(p, hi, s), func(): return g.upgrade(p, hi, s))
			"built_hexes":
				var done := false
				for hi in _access_hexes(g, p):
					if _own_count(g, p, hi) == 0 and g.free_slot(p, hi) >= 0 and g.board.hex_res(hi) >= 0:
						var h2: int = hi
						_add(g, p, info, out, "prod", g.cost_of("prod"), func(): return g.build_prod(p, h2, g.free_slot(p, h2)))
						done = true
						break
				if not done:
					_wish_open(g, p, info, -1, out)
			"main_village":
				_wish_cross(g, p, info, -1, "main", out)
			"harbor_islands", "routes":
				_wish_cross(g, p, info, -1, "", out)


func _own_count(g: AGame, p: int, hi: int) -> int:
	var n := 0
	for b in g.slots[hi]:
		if b != null and b.owner == p:
			n += 1
	return n


func _access_hexes(g: AGame, p: int) -> Array:
	var seen := {}
	for v in g.villages_of(p):
		for hi in g.board.land_hexes_of_vertex(v):
			if g.board.hex_res(hi) >= 0:
				seen[hi] = true
	return seen.keys()


## Mehr Ertrag für Rohstoff r: neues Gebäude, neues Dorf, Ausbau, Weg oder Überfahrt.
func _wish_more(g: AGame, p: int, info: Dictionary, r: int, out: Array) -> void:
	# a) Neues Produktionsgebäude auf dem besten offenen Feld.
	var best := -1
	var best_pips := 0
	for hi in _access_hexes(g, p):
		if g.board.hex_res(hi) != r or g.free_slot(p, hi) < 0 or g.prod_count(p, hi) >= g.prod_cap(p):
			continue
		# Den letzten Platz für die Werkstatt lassen, die nur hier die Ware herstellen kann.
		if info.work_levels[r] == 0 and info.ware_need[r] > 0 and g.slots[hi].count(null) <= 1:
			continue
		var pips := Board.pips(int(g.board.hexes[hi].number))
		if pips > best_pips:
			best_pips = pips
			best = hi
	if best >= 0:
		var hi2 := best
		_add(g, p, info, out, "prod", g.cost_of("prod"), func(): return g.build_prod(p, hi2, g.free_slot(p, hi2)))
		return
	# Teurere Wege zu mehr Ertrag nur, wenn die Partie noch lange genug dauert (oder der Rohstoff ganz fehlt).
	if info.income[r] > 0.0 and info.remaining < EXPAND_ROUNDS:
		return
	# b) Dorf oder Weg zu einem Feld mit dem Rohstoff, das noch nicht offen ist.
	if _wish_open(g, p, info, r, out):
		return
	# c) Ausbau des besten Gebäudes.
	var up := {}
	var up_pips := 0
	for b in info.buildings:
		if b.kind != "prod" or b.ware != r or b.level >= 3:
			continue
		var pips: int = Board.pips(int(g.board.hexes[b.hex].number)) * 10 - int(b.level)
		if pips > up_pips:
			up_pips = pips
			up = b
	# Nur ausbauen, wenn die Waren dafür nicht dem Monument fehlen.
	var spare := true
	if not up.is_empty():
		var uc := g.upgrade_cost(p, up.hex, up.slot)
		for w in RAW:
			if uc[RAW + w] > 0 and g.players[p].stock[RAW + w] < uc[RAW + w] + info.stage_need[w]:
				spare = false
	if not up.is_empty() and info.income[r] > 0.0 and spare:
		var hi3: int = up.hex
		var s3: int = up.slot
		_add(g, p, info, out, "upgrade", g.upgrade_cost(p, hi3, s3), func(): return g.upgrade(p, hi3, s3))
		if info.income[r] > 0.3:
			return
	# d) Über das Meer zu einem Feld mit dem Rohstoff.
	_wish_cross(g, p, info, r, "", out)


## Wunsch: Dorf (oder der nächste Weg dorthin) an einem Feld mit Rohstoff r, das noch nicht offen ist.
## r = -1: irgendein noch nicht offenes Feld. Liefert true, wenn ein Wunsch entstand.
func _wish_open(g: AGame, p: int, info: Dictionary, r: int, out: Array) -> bool:
	var access := {}
	for hi in _access_hexes(g, p):
		access[hi] = true
	var targets := {}
	for vi in g.board.vertices.size():
		if not g.village_spot_free(vi):
			continue
		var value := 0
		for hi in g.board.land_hexes_of_vertex(vi):
			if (access.has(hi) and g.free_slot(p, hi) >= 0) or g.board.hex_res(hi) < 0 or not g.slots[hi].has(null):
				continue
			if r < 0 or g.board.hex_res(hi) == r:
				value += Board.pips(int(g.board.hexes[hi].number))
		if value > 0:
			targets[vi] = value
	return _wish_path(g, p, info, targets, out)


## Sucht den kürzesten Weg vom eigenen Netz zu einer der Ziel-Ecken und wünscht den nächsten Schritt.
func _wish_path(g: AGame, p: int, info: Dictionary, targets: Dictionary, out: Array) -> bool:
	if targets.is_empty():
		return false
	var dist := {}
	var first := {}
	var queue: Array = []
	for vi in g.board.vertices.size():
		var mine := g.village[vi] == p
		if not mine and g.village[vi] < 0:
			for ei in g.board.vertices[vi].edges:
				if g.road[ei] == p:
					mine = true
		if mine:
			dist[vi] = 0
			first[vi] = -1
			queue.append(vi)
	var best_v := -1
	var best_score := -999.0
	var head := 0
	while head < queue.size():
		var v: int = queue[head]
		head += 1
		if targets.has(v) and g.village[v] < 0:
			var score: float = float(targets[v]) - 4.0 * float(dist[v])
			if score > best_score:
				best_score = score
				best_v = v
		if dist[v] >= 3:
			continue
		for ei in g.board.vertices[v].edges:
			if g.road[ei] >= 0 and g.road[ei] != p:
				continue
			var o := g.board.other_end(ei, v)
			if dist.has(o) or (g.village[o] >= 0 and g.village[o] != p):
				continue
			dist[o] = dist[v] + (0 if g.road[ei] == p else 1)
			first[o] = ei if first[v] < 0 and g.road[ei] != p else first[v]
			queue.append(o)
	if best_v < 0:
		return false
	if dist[best_v] == 0:
		var has_road := false
		for ei in g.board.vertices[best_v].edges:
			if g.road[ei] == p:
				has_road = true
		if has_road:
			var v2 := best_v
			_add(g, p, info, out, "village", g.cost_of("village"), func(): return g.build_village(p, v2))
			return true
		return false
	var e2: int = first[best_v]
	if e2 < 0:
		return false
	_add(g, p, info, out, "road", g.cost_of("road"), func(): return g.build_road(p, e2))
	return true


## Inseln, die von einer Ecke aus in Reichweite liegen (nach der Karte, ohne Nebel).
func _reach(g: AGame, vi: int, reach: int) -> Array:
	var key := vi * 100 + reach
	if _reach_cache.has(key):
		return _reach_cache[key]
	var out: Array = []
	var own := g.board.vertex_island[vi]
	for isl in g.board.islands:
		if isl.id == own:
			continue
		var ok := false
		for w in g.island_vertices(isl.id):
			if g.board.vertices[w].coastal and g.board.sea_between(vi, w) <= reach:
				ok = true
				break
		if ok:
			out.append(isl.id)
	_reach_cache[key] = out
	return out


func _island_has(g: AGame, island: int, r: int, kind: String) -> bool:
	var isl: Dictionary = g.board.islands[island]
	if kind != "" and isl.kind != kind:
		return false
	if r < 0:
		return true
	for hi in isl.hexes:
		if g.board.hex_res(hi) == r:
			return true
	return false


## Wunsch: Überfahrt zu einer Insel mit Rohstoff r (oder der Art kind). Fehlen Hafen oder Schiff,
## kommt stattdessen der Wunsch danach.
func _wish_cross(g: AGame, p: int, info: Dictionary, r: int, kind: String, out: Array) -> void:
	if _has_kind(out, "cross") or _has_kind(out, "harbor") or _has_kind(out, "ship"):
		return
	info.wants_cross = true
	var pl: Dictionary = g.players[p]
	var reach := g.range_of(p)
	var harbors := g.harbors_of(p)
	var have := {}
	for v in harbors:
		have[g.board.vertex_island[v]] = true
	# Beste erlaubte Überfahrt.
	var best_from := -1
	var best_to := -1
	var best_score := -999.0
	for from_v in harbors:
		for to_v in g.board.vertices.size():
			if not g.board.vertices[to_v].coastal or have.has(g.board.vertex_island[to_v]):
				continue
			if not g.cross_spot_ok(p, from_v, to_v):
				continue
			var score := _spot_value(g, p, to_v, r, kind)
			if score > best_score:
				best_score = score
				best_from = from_v
				best_to = to_v
	if best_to >= 0 and (best_score >= 100.0 or not _harbor_helps(g, p, r, kind, have)):
		if pl.ships_free <= 0:
			_add(g, p, info, out, "ship", g.cost_of("ship"), func(): return g.buy_ship(p))
			return
		var f := best_from
		var t := best_to
		_add(g, p, info, out, "cross", g.cost_of("village"), func(): return g.cross(p, f, t))
		return
	# Kein passendes Ziel in Reichweite: neuer Hafen an einer besseren Küste.
	var hv := -1
	var hv_score := 0.0
	for v in g.villages_of(p):
		if g.harbor[v] or not g.board.vertices[v].coastal:
			continue
		var score := _harbor_value(g, p, v, r, kind, have)
		if score > hv_score:
			hv_score = score
			hv = v
	if hv >= 0:
		var v3 := hv
		_add(g, p, info, out, "harbor", g.cost_of("harbor"), func(): return g.build_harbor(p, v3))
		return
	# Kein Küstendorf mit Reichweite: Dorf an einer passenden Küste anstreben.
	var targets := {}
	for vi in g.board.vertices.size():
		if g.village[vi] >= 0 or not g.board.vertices[vi].coastal or not g.village_spot_free(vi):
			continue
		var score := _harbor_value(g, p, vi, r, kind, have)
		if score > 0.0:
			targets[vi] = score
	if not _wish_path(g, p, info, targets, out) and best_to >= 0:
		if pl.ships_free <= 0:
			_add(g, p, info, out, "ship", g.cost_of("ship"), func(): return g.buy_ship(p))
			return
		var f2 := best_from
		var t2 := best_to
		_add(g, p, info, out, "cross", g.cost_of("village"), func(): return g.cross(p, f2, t2))


## Wert einer Küsten-Ecke als Ziel: passt die Insel zum Wunsch, zählt sie ab 100.
func _spot_value(g: AGame, p: int, vi: int, r: int, kind: String) -> float:
	var island := g.board.vertex_island[vi]
	var score := 0.0
	# Passt die Insel zum Wunsch? Bei einem Rohstoff muss die Ecke selbst an einem solchen Feld liegen.
	var fits := _island_has(g, island, r, kind)
	if fits and r >= 0:
		fits = false
		for hi in g.board.land_hexes_of_vertex(vi):
			if g.board.hex_res(hi) == r and g.free_slot(p, hi) >= 0:
				fits = true
	if fits:
		score += 100.0
	for hi in g.board.land_hexes_of_vertex(vi):
		var pips := Board.pips(int(g.board.hexes[hi].number))
		score += pips * (3.0 if g.board.hex_res(hi) == r else 1.0)
		if hi == g.board.market_hex:
			score += 6.0
		if g.board.hex_res(hi) >= 0 and g.free_slot(p, hi) < 0:
			score -= pips
	# Ecke am Handelshafen: günstiger Tausch.
	if g.board.trade_port.get("vertices", []).has(vi):
		score += 6.0
	return score + rng.randf()


## Würde ein neuer Hafen eine Insel erreichen, die zum Wunsch passt und die noch kein eigener Hafen erreicht?
func _harbor_helps(g: AGame, p: int, r: int, kind: String, have: Dictionary) -> bool:
	for v in g.villages_of(p):
		if not g.harbor[v] and g.board.vertices[v].coastal and _harbor_value(g, p, v, r, kind, have) >= 100.0:
			return true
	return false


func _harbor_value(g: AGame, p: int, vi: int, r: int, kind: String, have: Dictionary) -> float:
	var score := 0.0
	for island in _reach(g, vi, g.range_of(p)):
		if have.has(island):
			continue
		score += 1.0
		if _island_has(g, island, r, kind):
			score += 100.0
	return score


# ---------------------------------------------------------------- Tausch, Werkstätten, Sturm

## Tauscht mit der Bank, wenn der Überschuss alle fehlenden Rohstoffe für cost decken kann.
func _trade_for(g: AGame, p: int, cost: Array, info: Dictionary) -> bool:
	var stock: Array = g.players[p].stock
	var needed := 0
	var get := -1
	for i in GOODS:
		if cost[i] > stock[i]:
			if i >= RAW:
				return false
			needed += cost[i] - stock[i]
			if get < 0:
				get = i
	if needed == 0 or needed > 3:
		return false
	var avail := 0
	var give := -1
	var most := 0.0
	for r in RAW:
		if cost[r] > stock[r]:
			continue
		var rate := g.bank_rate(p, r)
		var spare: int = stock[r] - cost[r] - info.reserve[r]
		if spare >= rate:
			avail += spare / rate
			# Günstiger Kurs (Handelshafen) zählt mehr als bloßer Überschuss.
			var worth := float(spare) / float(rate)
			if worth > most:
				most = worth
				give = r
	if give < 0 or avail < needed:
		return false
	return g.bank_trade(p, give, get)


func _most_wanted(g: AGame, p: int, info: Dictionary, not_this: int) -> int:
	var best := -1
	var worst := 0.0
	for r in RAW:
		if r != not_this and info.wait[r] > worst and info.wait[r] > WAIT_OK and g.players[p].stock[r] < 4:
			worst = info.wait[r]
			best = r
	return best


## Stellt eine Ware von Hand her. final = false: nur, was der nächsten Monument-Stufe fehlt.
## final = true (vor dem Zugende): auch Waren für spätere Stufen und geplante Bauten; ein Grundvorrat
## an Holz und Lehm zum Bauen bleibt dabei liegen. Liefert true, wenn hergestellt wurde.
func _craft(g: AGame, p: int, info: Dictionary, final: bool) -> bool:
	var stock: Array = g.players[p].stock
	var shops := g.workshops_of(p)
	if shops.is_empty():
		return false
	var keep: Array = [2, 1, 0, 0, 0]
	var best := {}
	var best_score := 0.0
	var stage_left := _stage_open(info, stock)
	for r in RAW:
		var stage_open: int = maxi(0, info.stage_need[r] - stock[RAW + r])
		var open: int = info.ware_need[r] + info.extra_wares[r] - stock[RAW + r]
		if stage_open <= 0 and (not final or open <= 0):
			continue
		if stock[r] - (0 if stage_open > 0 else keep[r]) < 2:
			continue
		# Fehlt der nächsten Stufe noch etwas, bleiben Rohstoffe für später zum Tauschen liegen,
		# außer das Lager läuft sonst über.
		if stage_open <= 0 and stage_left > 0 and stock[r] < SPARE_RAW and g.bank_rate(p, r) <= 2:
			continue
		for w in shops:
			if w.left <= 0 or not g.can_craft(p, w.hex, w.slot, r):
				continue
			var score := (1000.0 if stage_open > 0 else 0.0) + 10.0 * mini(9, maxi(open, stage_open))
			if g.craft_bonus(p, w.hex, w.slot, r) > 0:
				score += 5.0
			if score > best_score:
				best_score = score
				best = {"hex": w.hex, "slot": w.slot, "ware": r}
	if best.is_empty():
		return false
	return not g.craft(p, best.hex, best.slot, best.ware).is_empty()


## Sturm: auf das Feld, das den anderen am meisten nimmt, vorrangig dem Führenden (Monument-Stufe), und dem Bot
## selbst nichts. Wer gerade schon im Sturm steht, zählt nur halb: So trifft es nicht immer denselben.
func _storm_target(g: AGame, p: int) -> int:
	var lead := 0
	for q in g.players.size():
		if q != p:
			lead = maxi(lead, int(g.players[q].monument))
	var weight: Array = []
	var now := g.storm_harm(g.storm_hex)
	for q in g.players.size():
		var stage := int(g.players[q].monument)
		weight.append((1.0 + stage) * (1.5 if stage == lead else 1.0) * (0.5 if now.has(q) else 1.0))
	var best := -1
	var best_score := -INF
	for hi in g.storm_targets():
		var harm := g.storm_harm(hi)
		var score := 0.0
		for q in harm:
			score += harm[q] * weight[q] if q != p else 0.0
		score = score * rng.randf_range(0.75, 1.25) + rng.randf()
		if harm.has(p):
			score -= 1000.0 + harm[p]
		if score > best_score:
			best_score = score
			best = hi
	return best
