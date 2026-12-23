extends RefCounted
## Computergegner fürs Archipel: einfach, aber vollständig.
## Er führt eine Wunschliste (Werkstätten für die nächste Monument-Stufe, Bedingungen der Stufe,
## mehr Ertrag beim knappsten Rohstoff über neue Felder, Feldausbau und Seewege) und baut den obersten
## Wunsch, den er bezahlen kann.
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
## Bis zu so vielen eigenen Feldern geht Ertrag vor Werkstätten.
const EARLY_PRODS := 4
## Dauert das Monument beim heutigen Ertrag noch länger als so viele Runden, geht Ertrag vor.
const GROW_ROUNDS := 8.0
## Ab so vielen Runden lohnen auch neue Dörfer, Ausbau und Überfahrten für mehr Ertrag.
const EXPAND_ROUNDS := 12.0
## Ab so vielen Stück wird ein Rohstoff auch dann verarbeitet, wenn der nächsten Stufe noch anderes fehlt.
const SPARE_RAW := 8

## Stufen wie im klassischen Spiel (scripts/ai/bot.gd, LEVELS). Schwer spielt den vollen Plan; darunter bleiben
## nachvollziehbare Lücken, die kein Volk stärker treffen als ein anderes (weniger Bankhandel kostete die
## Handelsliga doppelt, liegen gelassene Werkstattkraft das Bergvolk, eine andere Reihenfolge der Wünsche half
## manchen Völkern sogar, ein Zugende vor jedem Bau traf die Völker mit vielen kleinen Bauten): Mit HESITATE_CHANCE
## zögert er einen ganzen Zug lang und baut nichts (Herstellen und Handel wie sonst), und den Sturm zielt er
## grober (Streuung der Bewertung).
const HESITATE_CHANCE := {"easy": 0.75, "medium": 0.5, "hard": 0.0}
## Langsamere Partien nützen der Handelsliga und schaden dem Seefahrerbund (Messung 23.12.2026 mit
## tests/a_level_sim.gd): je Stufe und Volk ein Zuschlag auf HESITATE_CHANCE, damit auch bei vier Leichten oder
## Mittleren jedes Volk etwa gleich oft gewinnt.
const HESITATE_PEOPLE := {
	"easy": {"handelsliga": 0.06, "waldlaeufer": -0.08, "seefahrerbund": -0.1},
	"medium": {"handelsliga": 0.11, "waldlaeufer": -0.05, "seefahrerbund": -0.125},
}
const STORM_NOISE := {"easy": 1.0, "medium": 0.5, "hard": 0.25}

var rng := RandomNumberGenerator.new()
var _reach_cache := {}
## Platz → Stufe ("easy", "medium", "hard"); ohne Eintrag spielt der Computer wie Schwer (Simulation, Tests).
var levels := {}
var _hesitate_turn := -1
var _hesitate := false


func _init(seed_value := 1) -> void:
	rng.seed = seed_value


## Stufen aus den Plätzen übernehmen ({"bot": bool, "level": String}); Computer ohne Stufe: Mittel.
func set_levels_from_seats(seats: Array) -> void:
	levels = {}
	for i in seats.size():
		if bool(seats[i].get("bot", false)):
			var lv := str(seats[i].get("level", "medium"))
			levels[i] = lv if HESITATE_CHANCE.has(lv) else "medium"


func _level(p: int) -> String:
	return str(levels.get(p, "hard"))


## Würfelt, ob Platz p diese Gelegenheit nutzt (Schwer immer, ohne Zufall zu verbrauchen).
## Zögert Platz p in diesem Zug? Einmal je Zug gewürfelt (Schwer nie, ohne Zufall zu verbrauchen).
func _hesitates(g: AGame, p: int) -> bool:
	var lv := _level(p)
	var q := float(HESITATE_CHANCE.get(lv, 0.0))
	if q <= 0.0:
		return false
	if _hesitate_turn != g.turn:
		_hesitate_turn = g.turn
		q += float(HESITATE_PEOPLE.get(lv, {}).get(str(g.players[p].people), 0.0))
		_hesitate = rng.randf() < q
	return _hesitate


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
			if ok and _hesitates(g, p):
				g.end_turn()
				return "end"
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


## Vormerken, dass 1 Quader über das Monument hinaus nützlich ist (eine Bauaktion mehr).
func _use_wares(g: AGame, p: int, info: Dictionary) -> bool:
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
			income[b.ware] += float(g.field_yield(p, b.hex)) * Board.pips(int(g.board.hexes[b.hex].number)) / 36.0 * g.players.size()
		else:
			work_levels[b.ware] += g.workshop_capacity(int(b.level))
			work_rate[b.ware] += float(g.workshop_capacity(int(b.level)))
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


## Die Werkstatt für Ware raw steht auf dem Heimatfeld; jede weitere kostet etwas mehr.
func _wish_workshop(g: AGame, p: int, _info_unused: Dictionary, raw: int, out: Array) -> void:
	if _has_kind(out, "workshop%d" % raw) or g.has_workshop(p, raw):
		return
	out.append({"kind": "workshop%d" % raw, "cost": g.workshop_cost(p), "run": func(): return g.build_workshop(p, g.home_field(p), raw)})


func _wish_needs(g: AGame, p: int, info: Dictionary, need: Dictionary, out: Array) -> void:
	for k in need:
		if g.need_value(p, str(k)) >= int(need[k]):
			continue
		match str(k):
			"level3":
				var best := {}
				for b in info.buildings:
					if b.kind != "prod" or b.level >= AGame.MAX_LEVEL:
						continue
					if best.is_empty() or b.level > best.level or (b.level == best.level and Board.pips(int(g.board.hexes[b.hex].number)) > Board.pips(int(g.board.hexes[best.hex].number))):
						best = b
				if not best.is_empty():
					var hi: int = best.hex
					var s: int = best.slot
					_add(g, p, info, out, "upgrade", g.upgrade_cost(p, hi, s), func(): return g.upgrade(p, hi, s))
			"fields", "built_hexes":
				if not _wish_open(g, p, info, -1, out):
					_wish_cross(g, p, info, -1, "", out)
			"main_village":
				_wish_cross(g, p, info, -1, "main", out)
			"harbor_islands", "routes":
				_wish_cross(g, p, info, -1, "", out)


## Mehr Ertrag für Rohstoff r: neues Dorf an einem freien Feld, Feldausbau, Weg oder Überfahrt.
func _wish_more(g: AGame, p: int, info: Dictionary, r: int, out: Array) -> void:
	# Teurere Wege zu mehr Ertrag nur, wenn die Partie noch lange genug dauert (oder der Rohstoff ganz fehlt).
	if info.income[r] > 0.0 and info.remaining < EXPAND_ROUNDS:
		return
	# a) Dorf oder Weg zu einem freien Feld mit dem Rohstoff.
	if _wish_open(g, p, info, r, out):
		return
	# b) Ausbau des besten eigenen Felds.
	var up := {}
	var up_pips := 0
	for b in info.buildings:
		if b.kind != "prod" or b.ware != r or b.level >= AGame.MAX_LEVEL:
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
	if not up.is_empty() and info.income[r] > 0.0 and (spare or info.growing):
		var hi3: int = up.hex
		var s3: int = up.slot
		_add(g, p, info, out, "upgrade", g.upgrade_cost(p, hi3, s3), func(): return g.upgrade(p, hi3, s3))
		if info.income[r] > 0.3:
			return
	# c) Über das Meer zu einem freien Feld mit dem Rohstoff (zuerst die eigene kleine Insel).
	_wish_cross(g, p, info, r, "", out)


## Wunsch: Dorf (oder der nächste Weg dorthin) an einem freien Feld mit Rohstoff r.
## r = -1: irgendein freies Feld. Liefert true, wenn ein Wunsch entstand.
func _wish_open(g: AGame, p: int, info: Dictionary, r: int, out: Array) -> bool:
	var targets := {}
	for vi in g.board.vertices.size():
		if not g.village_spot_free(vi):
			continue
		var value := 0
		var hit := r < 0
		for hi in g.claimable(p, vi):
			if r < 0 or g.board.hex_res(hi) == r:
				value += Board.pips(int(g.board.hexes[hi].number)) * 2
				hit = true
			else:
				value += 1
		if hit and value > 0:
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
		if g.board.hex_res(hi) == r and g.field_owner(hi) < 0:
			return true
	return false


## Wunsch: Seeweg zu einer Insel mit Rohstoff r (oder der Art kind). Fehlt der Hafen, kommt stattdessen
## der Wunsch danach.
func _wish_cross(g: AGame, p: int, info: Dictionary, r: int, kind: String, out: Array) -> void:
	if _has_kind(out, "sealane") or _has_kind(out, "harbor"):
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
		var f := best_from
		var t := best_to
		_add(g, p, info, out, "sealane", g.sealane_cost(p), func(): return g.build_sealane(p, f, t))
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
		var f2 := best_from
		var t2 := best_to
		_add(g, p, info, out, "sealane", g.sealane_cost(p), func(): return g.build_sealane(p, f2, t2))


## Wert einer Küsten-Ecke als Ziel: passt die Insel zum Wunsch, zählt sie ab 100.
func _spot_value(g: AGame, p: int, vi: int, r: int, kind: String) -> float:
	var island := g.board.vertex_island[vi]
	var score := 0.0
	# Passt die Insel zum Wunsch? Bei einem Rohstoff muss die Ecke selbst an einem solchen Feld liegen.
	var fits := _island_has(g, island, r, kind)
	if fits and r >= 0:
		fits = false
		for hi in g.claimable(p, vi):
			if g.board.hex_res(hi) == r:
				fits = true
	if fits:
		score += 100.0
	for hi in g.board.land_hexes_of_vertex(vi):
		var pips := Board.pips(int(g.board.hexes[hi].number))
		score += pips * (3.0 if g.board.hex_res(hi) == r else 1.0)
		if hi == g.board.market_hex:
			score += 6.0
		if g.board.hex_res(hi) >= 0 and g.field_owner(hi) >= 0:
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
		if have.has(island) or not g.island_open(p, island):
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
		var noise := float(STORM_NOISE.get(_level(p), 0.25))
		score = score * rng.randf_range(1.0 - noise, 1.0 + noise) + rng.randf()
		if harm.has(p):
			score -= 1000.0 + harm[p]
		if score > best_score:
			best_score = score
			best = hi
	return best
