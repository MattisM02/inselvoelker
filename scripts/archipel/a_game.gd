extends RefCounted
## Regelkern des Testmodus Archipel (Inselvölker 2.0, Fassung 3). Reine Logik ohne Grafik.
## Eigener Kern neben scripts/core/game.gd: das heutige Spiel bleibt unberührt.
##
## Güter stehen überall als Array mit 10 Zahlen: 0–4 Rohstoffe (Holz, Lehm, Wolle, Getreide, Stein),
## 5–9 die Ware aus dem Rohstoff (Bretter, Ziegel, Tuch, Brot, Quader). Ware von Rohstoff r = 5 + r.
##
## Vereinfachungen gegenüber dem Konzept stehen in docs/archipel_testmodus.md.

const Board = preload("res://scripts/archipel/a_board.gd")

signal event(kind: String, data: Dictionary)

enum Phase { ROLL, STORM, MAIN, GAME_OVER }

const GOODS := 10
const RAW := 5
const KEYS: Array[String] = ["wood", "brick", "wool", "grain", "ore", "planks", "tiles", "cloth", "bread", "ashlar"]
const NAMES: Array[String] = ["Holz", "Lehm", "Wolle", "Getreide", "Stein", "Bretter", "Ziegel", "Tuch", "Brot", "Quader"]
const WORKSHOP_NAMES: Array[String] = ["Zimmerei", "Ziegelei", "Weberei", "Backhaus", "Steinmetz"]
const PROD_NAMES: Array[String] = ["Sägemühle", "Lehmgrube", "Schäferei", "Bauernhof", "Stollen"]
const CENTER_SLOT := 6
## Brot: Proviant für die Schiffe (siehe provision).
const CLOTH := 7
const BREAD := 8
const ASHLAR := 9

var cfg: Dictionary = {}
var rules: Dictionary = {}
var board: Board
var rng := RandomNumberGenerator.new()
var seed_value := 0
## Spieler: {index, people, name, stock, depots, fleiss, ships_free, routes, posts, monument, home}
var players: Array = []
var current := 0
var phase: int = Phase.ROLL
var turn := 1
var round_no := 1
var dice: Array = [0, 0]
var builds_left := 0
var merchant_left := 0
var storm_hex := -1
## Ganze Züge, die der Sturm schon auf derselben Heimatinsel liegt (der Zug der Ankunft zählt nicht).
var storm_turns := 0
var winner := -1
## true, wenn die Partie an der Rundengrenze abgebrochen wurde (Sackgasse).
var stalled := false

## Dorf je Ecke (Spielerindex oder -1), Hafen je Ecke, Weg je Kante (Spielerindex oder -1).
var village: Array[int] = []
var harbor: Array[bool] = []
var road: Array[int] = []
## Bauplätze je Feld: 7 Einträge, null oder {owner, kind ("prod"/"work"), level, ware, paused}.
var slots: Array = []
## Aufgedeckte Felder (für alle gleich): Feldindex -> true.
var visible := {}
## Schon entdeckte Inseln: Insel-Nummer -> true.
var discovered := {}


static func load_config(path := "res://data/archipel.json") -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## Werte für eine Partie: cfg, darüber jede passende Anpassung der Liste "tuning" (in Reihenfolge, tief zusammengeführt).
## Eine Anpassung passt, wenn ihre "players" (Spielerzahl) fehlen oder stimmen. Ohne passende bleibt cfg selbst.
static func config_for(config: Dictionary, player_count: int) -> Dictionary:
	var out := config
	for t in config.get("tuning", []):
		if not t.has("players") or int(t.players) == player_count:
			var part: Dictionary = t.duplicate()
			part.erase("players")
			out = _merged(out, part)
	return out


## Wörterbücher verschmelzen; in einer Liste ändert {"2": …} nur den Eintrag 2. Alles andere ersetzt den alten Wert.
static func _merged(a, b):
	if b is Dictionary and (a is Dictionary or a is Array):
		var out = a.duplicate(true)
		for k in b:
			if a is Array:
				out[int(k)] = _merged(a[int(k)], b[k])
			else:
				out[k] = _merged(a.get(k), b[k])
		return out
	return b.duplicate(true) if (b is Dictionary or b is Array) else b


static func empty() -> Array:
	var a: Array = []
	a.resize(GOODS)
	a.fill(0)
	return a


static func from_cost(d: Dictionary) -> Array:
	var a := empty()
	for i in GOODS:
		a[i] = int(d.get(KEYS[i], 0))
	return a


static func covers(have: Array, need: Array) -> bool:
	for i in GOODS:
		if have[i] < need[i]:
			return false
	return true


static func total(a: Array) -> int:
	var t := 0
	for v in a:
		t += int(v)
	return t


static func describe(a: Array) -> String:
	var parts: Array[String] = []
	for i in GOODS:
		if a[i] > 0:
			parts.append("%d %s" % [a[i], NAMES[i]])
	return "nichts" if parts.is_empty() else ", ".join(parts)


# ---------------------------------------------------------------- Aufbau

## Legt eine Partie an. peoples: Volk je Sitzplatz. Liefert "" oder eine Fehlermeldung.
func setup(config: Dictionary, peoples: Array, seed_val: int, names: Array = []) -> String:
	cfg = config_for(config, peoples.size())
	rules = cfg.get("rules", {})
	seed_value = seed_val
	rng.seed = seed_val
	board = Board.new()
	var err := board.build(cfg, peoples, rng)
	if err != "":
		return err
	# Eigener Zufall für den Handelshafen, damit alle übrigen Würfe je Seed gleich bleiben.
	var port_rng := RandomNumberGenerator.new()
	port_rng.seed = seed_val ^ 0x5DEECE66D
	board.place_trade_port(cfg.get("trade_port", {}), port_rng)
	village.resize(board.vertices.size())
	village.fill(-1)
	harbor.resize(board.vertices.size())
	harbor.fill(false)
	road.resize(board.edges.size())
	road.fill(-1)
	slots.clear()
	for hi in board.hexes.size():
		var s: Array = []
		s.resize(int(rules.get("slots_per_hex", 7)))
		slots.append(s)
	players.clear()
	for p in peoples.size():
		var home := -1
		for isl in board.islands:
			if isl.home_of == p:
				home = isl.id
		players.append({
			"index": p, "people": str(peoples[p]), "name": str(names[p]) if p < names.size() else "",
			"stock": from_cost(cfg.get("start", {}).get("stock", {})), "depots": {}, "fleiss": 0,
			"ships_free": 0, "routes": {}, "posts": {}, "monument": 0, "home": home,
		})
	# Vom Rohstoff, der zu Hause fehlt, gibt es einen kleinen Startvorrat.
	var bonus := int(cfg.get("start", {}).get("missing_bonus", 0))
	for pl in players:
		var missing: int = board.islands[pl.home].missing
		if missing >= 0:
			pl.stock[missing] += bonus
	# Ausgleich für spätere Sitzplätze: ein paar Rohstoffe mehr zum Start.
	var seat_bonus: Array = cfg.get("start", {}).get("seat_bonus", [])
	for p in players.size():
		for n in int(seat_bonus[p]) if p < seat_bonus.size() else 0:
			players[p].stock[scarcest_raw(p)] += 1
	storm_hex = board.market_hex
	for isl in board.islands:
		if isl.kind == "home":
			discovered[isl.id] = true
			for hi in isl.hexes:
				for h2 in board.hexes_within(hi, 1):
					visible[h2] = true
	for p in players.size():
		_place_start(p)
	current = 0
	phase = Phase.ROLL
	turn = 1
	round_no = 1
	winner = -1
	stalled = false
	return ""


## Startaufstellung von selbst: 2 Dörfer, die zusammen möglichst viele Heimatfelder öffnen, je 1 Weg und
## je Dorf die Gratis-Gebäude. Seefahrer beginnen mit Hafen und Schiff.
func _place_start(p: int) -> void:
	var isl: Dictionary = board.islands[players[p].home]
	var verts := island_vertices(isl.id)
	var best_a := -1
	var best_b := -1
	var best := -1.0
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			var a: int = verts[i]
			var b: int = verts[j]
			if board.vertices[a].neighbors.has(b):
				continue
			var cover := {}
			var pips := 0
			for v in [a, b]:
				for hi in board.land_hexes_of_vertex(v):
					if not cover.has(hi):
						cover[hi] = true
						pips += Board.pips(int(board.hexes[hi].number))
			var score := cover.size() * 100.0 + pips + rng.randf()
			# Ein Dorf an der Küste, damit dort später ein Hafen entstehen kann.
			if board.vertices[a].coastal or board.vertices[b].coastal:
				score += 50.0
			if score > best:
				best = score
				best_a = a
				best_b = b
	var free := int(cfg.get("start", {}).get("free_buildings_per_village", 1))
	var have := {}
	for v in [best_a, best_b]:
		village[v] = p
		var road_edge := -1
		var road_score := -1.0
		for ei in board.vertices[v].edges:
			var o := board.other_end(ei, v)
			if road[ei] >= 0 or village[o] >= 0:
				continue
			var sc := board.land_hexes_of_vertex(o).size() + rng.randf() * 0.5
			if sc > road_score:
				road_score = sc
				road_edge = ei
		if road_edge >= 0:
			road[road_edge] = p
		for n in free:
			# Zuerst Holz und Lehm (damit überhaupt gebaut werden kann), sonst das Feld mit der besten Zahl.
			var pick := -1
			var pick_score := -1.0
			for hi in board.land_hexes_of_vertex(v):
				var r := board.hex_res(hi)
				if r < 0 or _free_slot(p, hi) < 0 or _prod_count(p, hi) >= prod_cap(p):
					continue
				var sc := float(Board.pips(int(board.hexes[hi].number))) - 30.0 * _prod_count(p, hi)
				if not have.has(r):
					sc += 20.0 if r <= 1 else 6.0
				if sc > pick_score:
					pick_score = sc
					pick = hi
			if pick >= 0:
				have[board.hex_res(pick)] = true
				var s: int = board.hexes[pick].vertices.find(v)
				if slots[pick][s] != null:
					s = _free_slot(p, pick)
				slots[pick][s] = {"owner": p, "kind": "prod", "level": 1, "ware": board.hex_res(pick), "paused": false}
	if bool(people_rule(p, "start_harbor", false)):
		var hv := -1
		var hd := 999
		for v in [best_a, best_b]:
			if not board.vertices[v].coastal:
				continue
			var d := board.hex_dist(board.land_hexes_of_vertex(v)[0], board.market_hex)
			if d < hd:
				hd = d
				hv = v
		if hv >= 0:
			harbor[hv] = true
			players[p].ships_free = 1
			# Zu Beginn liegt die Ferne noch im Nebel: der Starthafen zeigt nur die nahe See.
			_reveal(p, hv, false, int(rules.get("start_reveal", 3)))


# ---------------------------------------------------------------- Abfragen

func people_rule(p: int, key: String, default_value = null):
	var d: Dictionary = cfg.get("peoples", {}).get(players[p].people, {})
	if d.has(key):
		return d[key]
	return rules.get(key, default_value)


func cost_of(what: String, p := -1) -> Array:
	var c := from_cost(cfg.get("costs", {}).get(what, {}))
	if p >= 0 and what.begins_with("upgrade"):
		var disc = people_rule(p, "upgrade_discount", {})
		if disc is Dictionary:
			var d := from_cost(disc)
			for i in GOODS:
				c[i] = maxi(0, c[i] - d[i])
	return c


func can_afford(p: int, cost: Array) -> bool:
	return covers(players[p].stock, cost)


func prod_cap(p: int) -> int:
	return int(people_rule(p, "prod_per_hex", 2))


func range_of(p: int) -> int:
	return int(people_rule(p, "range", 4))


func cargo_of(p: int) -> int:
	return int(people_rule(p, "cargo", 4))


func island_vertices(island: int) -> Array[int]:
	var out: Array[int] = []
	for vi in board.vertices.size():
		if board.vertex_island[vi] == island:
			out.append(vi)
	return out


func has_access(p: int, hi: int) -> bool:
	for v in board.hexes[hi].vertices:
		if v >= 0 and village[v] == p:
			return true
	return false


## Der Platz vor einem Dorf gehört dessen Besitzer; die Mitte und Plätze ohne Dorf sind frei.
func slot_allowed(p: int, hi: int, s: int) -> bool:
	if s < 0 or s >= slots[hi].size():
		return false
	if s >= 6:
		return true
	var v: int = board.hexes[hi].vertices[s]
	return v < 0 or village[v] < 0 or village[v] == p


func _free_slot(p: int, hi: int) -> int:
	# Erst der Platz vor dem eigenen Dorf, dann andere freie Plätze.
	for s in slots[hi].size():
		if slots[hi][s] == null and s < 6 and village[board.hexes[hi].vertices[s]] == p:
			return s
	for s in slots[hi].size():
		if slots[hi][s] == null and slot_allowed(p, hi, s):
			return s
	return -1


func free_slot(p: int, hi: int) -> int:
	return _free_slot(p, hi)


func _prod_count(p: int, hi: int) -> int:
	var n := 0
	for b in slots[hi]:
		if b != null and b.owner == p and b.kind == "prod":
			n += 1
	return n


func prod_count(p: int, hi: int) -> int:
	return _prod_count(p, hi)


## Alle Gebäude eines Spielers: [{hex, slot, kind, level, ware, paused}].
func buildings_of(p: int) -> Array:
	var out: Array = []
	for hi in slots.size():
		for s in slots[hi].size():
			var b = slots[hi][s]
			if b != null and b.owner == p:
				out.append({"hex": hi, "slot": s, "kind": b.kind, "level": b.level, "ware": b.ware, "paused": b.paused})
	return out


func villages_of(p: int) -> Array[int]:
	var out: Array[int] = []
	for vi in village.size():
		if village[vi] == p:
			out.append(vi)
	return out


func harbors_of(p: int) -> Array[int]:
	var out: Array[int] = []
	for vi in village.size():
		if village[vi] == p and harbor[vi]:
			out.append(vi)
	return out


func ship_count(p: int) -> int:
	var n: int = players[p].ships_free
	for isl in players[p].routes:
		n += int(players[p].routes[isl].ships)
	return n


func has_market_village(p: int) -> bool:
	for v in board.hexes[board.market_hex].vertices:
		if v >= 0 and village[v] == p:
			return true
	return false


## Hat p ein Dorf an einer der beiden Ecken des Handelshafens?
func has_port_village(p: int) -> bool:
	for v in board.trade_port.get("vertices", []):
		if village[int(v)] == p:
			return true
	return false


## Liegt der Handelshafen schon offen (nicht mehr im Nebel)?
func port_visible() -> bool:
	return not board.trade_port.is_empty() and visible.has(int(board.trade_port.land_hex))


## Gilt der Handelshafen für p beim Abgeben von give? give < 0: Kurs ohne bestimmten Rohstoff.
func port_applies(p: int, give: int) -> bool:
	if board.trade_port.is_empty() or not has_port_village(p):
		return false
	var res := int(board.trade_port.resource)
	return res < 0 or res == give


## Kurs ohne den Fahrenden Händler: Volk, Marktplatz-Dorf und Handelshafen.
func base_rate(p: int, give: int) -> int:
	return _base_rate(p, give)


func _base_rate(p: int, give: int) -> int:
	var rate := int(people_rule(p, "bank_rate", 4))
	if has_market_village(p):
		rate = mini(rate, int(rules.get("market_rate", 2)))
	if port_applies(p, give):
		rate = mini(rate, int(board.trade_port.rate))
	return rate


## Tauschkurs mit der Bank für den Rohstoff give (give < 0: allgemeiner Kurs). Volk, Marktplatz-Dorf,
## Handelshafen und der Fahrende Händler senken ihn.
func bank_rate(p: int, give := -1) -> int:
	var rate := _base_rate(p, give)
	if p == current and merchant_left > 0:
		rate = mini(rate, int(rules.get("merchant_rate", 2)))
	return rate


func hex_visible(hi: int) -> bool:
	return visible.has(hi)


func vertex_visible(vi: int) -> bool:
	for hi in board.land_hexes_of_vertex(vi):
		if visible.has(hi):
			return true
	return false


## Prüft die Zusatzbedingungen einer Monument-Stufe ({level3, built_hexes, main_village, harbor_islands, routes}).
func need_ok(p: int, need: Dictionary) -> bool:
	for k in need:
		if need_value(p, str(k)) < int(need[k]):
			return false
	return true


func need_value(p: int, key: String) -> int:
	match key:
		"level3":
			var n := 0
			for b in buildings_of(p):
				if b.level >= 3:
					n += 1
			return n
		"built_hexes":
			var seen := {}
			for b in buildings_of(p):
				seen[b.hex] = true
			return seen.size()
		"main_village":
			var n := 0
			for v in villages_of(p):
				if board.islands[board.vertex_island[v]].kind == "main":
					n += 1
			return n
		"harbor_islands":
			var seen := {}
			for v in harbors_of(p):
				seen[board.vertex_island[v]] = true
			return seen.size()
		"routes":
			return players[p].routes.size()
	return 0


func monument_stage_cfg(p: int, stage: int) -> Dictionary:
	var stages: Array = cfg.get("monuments", {}).get(players[p].people, {}).get("stages", [])
	return stages[stage] if stage < stages.size() else {}


func monument_stages(p: int) -> int:
	return cfg.get("monuments", {}).get(players[p].people, {}).get("stages", []).size()


func monument_name(p: int) -> String:
	return str(cfg.get("monuments", {}).get(players[p].people, {}).get("name", "Monument"))


func monument_cost(p: int, stage := -1) -> Array:
	var st: int = players[p].monument if stage < 0 else stage
	return from_cost(monument_stage_cfg(p, st).get("cost", {}))


# ---------------------------------------------------------------- Zug

func roll() -> bool:
	return roll_with(rng.randi_range(1, 6), rng.randi_range(1, 6))


func roll_with(a: int, b: int) -> bool:
	if phase != Phase.ROLL:
		return false
	dice = [a, b]
	var sum := a + b
	event.emit("rolled", {"player": current, "a": a, "b": b, "sum": sum})
	merchant_left = int(rules.get("merchant_trades", 2)) if a == b else 0
	if sum == 7:
		phase = Phase.STORM
		event.emit("storm_pending", {"player": current})
		return true
	_produce(sum)
	_start_main()
	return true


func _produce(sum: int) -> void:
	var gains: Array = []
	## Was der Sturm verhindert hat (nur zur Anzeige, A-03): [{player, hex, slot, good, n}].
	var blocked: Array = []
	var got := {}
	var near := int(rules.get("level3_neighbor_yield", 1))
	for hi in board.hexes.size():
		var h: Dictionary = board.hexes[hi]
		if not h.land or int(h.number) == 0:
			continue
		var exact := int(h.number) == sum
		var beside := absi(int(h.number) - sum) == 1
		if not exact and not beside:
			continue
		var r := board.hex_res(hi)
		for s in slots[hi].size():
			var b = slots[hi][s]
			if b == null or b.kind != "prod":
				continue
			var n: int = int(b.level) if exact else (near if int(b.level) >= 3 else 0)
			if n <= 0:
				continue
			if hi == storm_hex and not bool(people_rule(b.owner, "storm_proof", false)):
				blocked.append({"player": b.owner, "hex": hi, "slot": s, "good": r, "n": n})
				continue
			var kept := _give(b.owner, int(h.island), r, n)
			got[b.owner] = true
			gains.append({"player": b.owner, "hex": hi, "slot": s, "good": r, "n": n, "kept": kept, "depot": int(h.island) != players[b.owner].home})
	# Handelsposten: Gast und Gastgeber bekommen je vom Stärke-Rohstoff.
	for isl in board.islands:
		if isl.kind != "home":
			continue
		for hi in isl.hexes:
			if int(board.hexes[hi].number) != sum or board.hex_res(hi) != isl.strength or hi == storm_hex:
				continue
			for q in players.size():
				if not players[q].posts.has(isl.id):
					continue
				var n := int(people_rule(q, "post_yield", 1))
				var kept := _add_stock(q, isl.strength, n)
				got[q] = true
				gains.append({"player": q, "hex": hi, "slot": -1, "good": isl.strength, "n": n, "kept": kept, "depot": false, "post": true})
				var host: int = isl.home_of
				var bonus := int(rules.get("post_host_bonus", 1))
				kept = _add_stock(host, isl.strength, bonus)
				got[host] = true
				gains.append({"player": host, "hex": hi, "slot": -1, "good": isl.strength, "n": bonus, "kept": kept, "depot": false, "post": true})
	event.emit("yield", {"sum": sum, "gains": gains, "blocked": blocked})
	# Fleiß: wer leer ausgeht, sammelt; genug Fleiß gibt den knappsten Rohstoff.
	var limit := int(rules.get("fleiss_for_resource", 3))
	for p in players.size():
		if got.has(p):
			continue
		players[p].fleiss += 1
		if players[p].fleiss >= limit:
			players[p].fleiss = 0
			var r := scarcest_raw(p)
			if _add_stock(p, r, 1) > 0:
				event.emit("fleiss", {"player": p, "good": r})


## Knappster Rohstoff im Lager; bei Gleichstand der, der auf der Heimatinsel fehlt.
func scarcest_raw(p: int) -> int:
	var missing: int = board.islands[players[p].home].missing
	var best := missing if missing >= 0 else 0
	for r in RAW:
		if players[p].stock[r] < players[p].stock[best]:
			best = r
	return best


func _add_stock(p: int, good: int, n: int) -> int:
	var limit := int(rules.get("stock_limit", 12))
	var before: int = players[p].stock[good]
	players[p].stock[good] = mini(limit, before + n) if before < limit else before
	return players[p].stock[good] - before


## Ertrag: auf der Heimatinsel ins Lager, sonst ins Hafenlager der Insel. Liefert, wie viel Platz fand.
func _give(p: int, island: int, good: int, n: int) -> int:
	if island == players[p].home:
		return _add_stock(p, good, n)
	if not players[p].depots.has(island):
		players[p].depots[island] = empty()
	var depot: Array = players[p].depots[island]
	var room := maxi(0, int(rules.get("depot_limit", 6)) - total(depot))
	var k := mini(room, n)
	depot[good] += k
	return k


## Felder, auf die der Sturm jetzt wandern darf: alle Landfelder ohne Nebel, Heimatinseln immer. Meer nie.
## storm_range 0 = überall, sonst höchstens so viele Felder weit.
func storm_targets() -> Array[int]:
	var out: Array[int] = []
	var dist := int(rules.get("storm_range", 0))
	for hi in board.hexes.size():
		if hi == storm_hex or not board.hexes[hi].land or (dist > 0 and board.hex_dist(hi, storm_hex) > dist):
			continue
		if visible.has(hi) or board.hexes[hi].kind == "home":
			out.append(hi)
	return out


## Wem ein Sturm auf Feld hi schadet: {Spieler: Gewicht}. Ertrag zählt Stufe mal Augen der Zahl; wer im Sturm
## erntet (storm_proof), verliert dort nichts. Dazu Handelsposten (Gast und Gastgeber).
func storm_harm(hi: int) -> Dictionary:
	var out := {}
	var h: Dictionary = board.hexes[hi]
	if not h.land:
		return out
	var pips := float(Board.pips(int(h.number)))
	for b in slots[hi]:
		if b != null and b.kind == "prod" and not bool(people_rule(b.owner, "storm_proof", false)):
			out[b.owner] = float(out.get(b.owner, 0.0)) + float(b.level) * pips
	var isl: Dictionary = board.islands[int(h.island)]
	if isl.kind == "home" and board.hex_res(hi) == isl.strength:
		for q in players.size():
			if players[q].posts.has(isl.id):
				out[q] = float(out.get(q, 0.0)) + pips * int(people_rule(q, "post_yield", 1))
				out[isl.home_of] = float(out.get(isl.home_of, 0.0)) + pips * int(rules.get("post_host_bonus", 1))
	return out


func move_storm(hi: int) -> bool:
	if phase != Phase.STORM or not storm_targets().has(hi):
		return false
	var from := storm_hex
	if _storm_home(hi) != _storm_home(from):
		storm_turns = -1
	storm_hex = hi
	event.emit("storm_moved", {"player": current, "from": from, "to": hi})
	_start_main()
	return true


## Heimatinsel, zu der ein Feld gehört, sonst -1.
func _storm_home(hi: int) -> int:
	return int(board.hexes[hi].island) if board.hexes[hi].kind == "home" else -1


## Am Zugende: Nach storm_home_rounds vollen Runden auf derselben Heimatinsel (egal auf welchen ihrer Felder)
## zieht der Sturm von selbst zum Marktplatz. 0 = nie.
func _storm_tick() -> void:
	var rounds := int(rules.get("storm_home_rounds", 0))
	if _storm_home(storm_hex) < 0:
		storm_turns = 0
		return
	storm_turns += 1
	if rounds > 0 and storm_turns >= rounds * players.size():
		var from := storm_hex
		storm_hex = board.market_hex
		storm_turns = 0
		event.emit("storm_moved", {"player": -1, "from": from, "to": storm_hex})


func _start_main() -> void:
	phase = Phase.MAIN
	builds_left = int(rules.get("builds_per_turn", 3))
	_reset_workshops(current)
	players[current].extra_built = false
	if merchant_left > 0:
		event.emit("merchant", {"player": current, "trades": merchant_left})
	event.emit("main_started", {"player": current})


# ---------------------------------------------------------------- Seewege
# Eine Rundreise je Runde: Am Ende des eigenen Zugs fährt jedes Schiff mit Seeweg los ("ship_departed"), zu Beginn
# des nächsten eigenen Zugs legt es an und bringt seine Ladung ("ship_arrived"). Dazwischen kommt nichts über See.
# routes[insel].out: Das Schiff ist gerade unterwegs.

func _depart(p: int) -> void:
	for island in _route_islands(p):
		var route: Dictionary = players[p].routes[island]
		route["out"] = true
		event.emit("ship_departed", {"player": p, "island": island, "ships": int(route.ships), "sails": int(route.get("sails", 0)),
			"provision": bool(players[p].get("provisioned", false))})


## Ankunft: je Schiff ein Laderaum voll aus dem Hafenlager der Insel, dazu je Segel und mit Proviant je Schiff
## 1 Rohstoff der Insel. Wofür daheim kein Platz ist, bleibt im Hafenlager. Das Ereignis nennt genau das, was ins
## Lager kam: {player, island, ships, goods: alles zusammen, sail und provision: Anteile davon, left: Rest im
## Hafenlager, full: Güter im Rest, für die daheim kein Platz war}; Güter immer als Liste mit 10 Mengen.
func _arrive(p: int) -> void:
	var fed := bool(players[p].get("provisioned", false))
	players[p].provisioned = false
	var stock: Array = players[p].stock
	var limit := int(rules.get("stock_limit", 12))
	for island in _route_islands(p):
		var route: Dictionary = players[p].routes[island]
		route["out"] = false
		var depot: Array = players[p].depots.get(island, empty())
		var goods := empty()
		for n in cargo_of(p) * int(route.ships):
			var g := -1
			for i in GOODS:
				if depot[i] > 0 and stock[i] < limit and (g < 0 or depot[i] > depot[g]):
					g = i
			if g < 0:
				break
			depot[g] -= 1
			stock[g] += 1
			goods[g] += 1
		var sail := _island_raws(island, int(rules.get("sail_yield", 0)) * int(route.get("sails", 0)), stock)
		var bread := _island_raws(island, int(rules.get("provision_bonus", 1)) * int(route.ships) if fed else 0, stock)
		for i in GOODS:
			goods[i] += sail[i] + bread[i]
		event.emit("ship_arrived", {"player": p, "island": island, "ships": int(route.ships), "goods": goods, "sail": sail, "provision": bread,
			"left": depot.duplicate(), "full": range(GOODS).filter(func(i): return depot[i] > 0 and stock[i] >= limit)})


## Inseln mit eigenem Seeweg, in fester Reihenfolge (damit es nach dem Laden gleich weitergeht).
func _route_islands(p: int) -> Array:
	var out: Array = players[p].routes.keys()
	out.sort()
	return out


## Was im Hafen der Insel auf das nächste Schiff wartet (10 Mengen).
func waiting_at(p: int, island: int) -> Array:
	return players[p].depots.get(island, empty()).duplicate()


## Bis zu n Rohstoffe der Insel, jeweils den, von dem in stock am wenigsten liegt; legt sie gleich in stock.
func _island_raws(island: int, n: int, stock: Array) -> Array:
	var out := empty()
	for k in n:
		var r := -1
		for hi in board.islands[island].hexes:
			var res := board.hex_res(hi)
			if res >= 0 and stock[res] < int(rules.get("stock_limit", 12)) and (r < 0 or stock[res] < stock[r]):
				r = res
		if r < 0:
			break
		stock[r] += 1
		out[r] += 1
	return out


# ---------------------------------------------------------------- Proviant

## Vorschau nach heutigem Lager, was Proviant bei der nächsten Ankunft zusätzlich brächte: {Insel: Güter}.
## Je Schiff auf einem Seeweg provision_bonus Rohstoffe der angefahrenen Insel.
func provision_gain(p: int) -> Dictionary:
	var out := {}
	var stock: Array = players[p].stock.duplicate()
	for island in _route_islands(p):
		var gain := _island_raws(island, int(rules.get("provision_bonus", 1)) * int(players[p].routes[island].ships), stock)
		if total(gain) > 0:
			out[island] = gain
	return out


## Warum Proviant nicht geht: "" (geht), "turn", "used" (die Schiffe haben ihn schon), "bread" (kein Brot), "empty" (kein Seeweg oder Lager voll).
func provision_block(p: int) -> String:
	if phase != Phase.MAIN or p != current:
		return "turn"
	if bool(players[p].get("provisioned", false)):
		return "used"
	if players[p].stock[BREAD] < 1:
		return "bread"
	return "empty" if provision_gain(p).is_empty() else ""


func can_provision(p: int) -> bool:
	return provision_block(p) == ""


## 1 Brot ausgeben, einmal je Zug, keine Bauaktion. Wirkt bei der nächsten Ankunft; jetzt kommt nichts ins Lager.
## Meldet "provisioned" {player}.
func provision(p: int) -> bool:
	if not can_provision(p):
		return false
	players[p].stock[BREAD] -= 1
	players[p].provisioned = true
	event.emit("provisioned", {"player": p})
	return true


# ---------------------------------------------------------------- Segel und Quader

## Segel: 1 Tuch, einmal je Schiff auf einem Seeweg, keine Bauaktion. Bei jeder Ankunft bringt das Schiff
## sail_yield Rohstoffe der Insel mehr, bei mehreren den knappsten. "" = geht, sonst "turn", "route", "done", "cloth".
func sail_block(p: int, island: int) -> String:
	if int(rules.get("sail_yield", 0)) <= 0 or not players[p].routes.has(island):
		return "route"
	if phase != Phase.MAIN or p != current:
		return "turn"
	var route: Dictionary = players[p].routes[island]
	if int(route.get("sails", 0)) >= int(route.ships):
		return "done"
	return "" if players[p].stock[CLOTH] >= 1 else "cloth"


func set_sail(p: int, island: int) -> bool:
	if sail_block(p, island) != "":
		return false
	players[p].stock[CLOTH] -= 1
	players[p].routes[island]["sails"] = int(players[p].routes[island].get("sails", 0)) + 1
	event.emit("sail_set", {"player": p, "island": island})
	return true


## 1 Quader gibt einmal je Zug eine Bauaktion mehr. "" = geht, sonst "off", "turn", "used", "ashlar".
func extra_build_block(p: int) -> String:
	if int(rules.get("ashlar_builds", 0)) <= 0:
		return "off"
	if phase != Phase.MAIN or p != current:
		return "turn"
	if bool(players[p].get("extra_built", false)):
		return "used"
	return "" if players[p].stock[ASHLAR] >= 1 else "ashlar"


func extra_build(p: int) -> bool:
	if extra_build_block(p) != "":
		return false
	players[p].stock[ASHLAR] -= 1
	players[p].extra_built = true
	builds_left += int(rules.ashlar_builds)
	event.emit("extra_build", {"player": p})
	return true


func end_turn() -> bool:
	if phase != Phase.MAIN:
		return false
	event.emit("turn_ended", {"player": current})
	_depart(current)
	_storm_tick()
	current = (current + 1) % players.size()
	turn += 1
	if current == 0:
		round_no += 1
		if round_no > int(rules.get("round_cap", 150)):
			stalled = true
			phase = Phase.GAME_OVER
			event.emit("game_over", {"winner": -1})
			return true
	merchant_left = 0
	phase = Phase.ROLL
	event.emit("turn_started", {"player": current})
	_arrive(current)
	return true


# ---------------------------------------------------------------- Herstellen von Hand

## Macht diese Werkstatt (Eintrag aus slots oder workshops_of) diese Ware? Die eine Stelle für diese Regel.
func workshop_makes(w: Dictionary, ware: int) -> bool:
	return int(w.ware) == ware


## Herstellungen je Zug nach Ausbaustufe (rules.workshop_capacity, sonst die Stufe selbst).
func workshop_capacity(level: int) -> int:
	var caps: Array = rules.get("workshop_capacity", [])
	if caps.is_empty():
		return level
	return int(caps[clampi(level, 1, caps.size()) - 1])


func _workshop(p: int, hi: int, s: int):
	if hi < 0 or hi >= slots.size() or s < 0 or s >= slots[hi].size():
		return null
	var b = slots[hi][s]
	if b == null or b.owner != p or b.kind != "work":
		return null
	return b


## Wie oft diese Werkstatt in diesem Zug noch herstellen kann.
func crafts_left(p: int, hi: int, s: int) -> int:
	var b = _workshop(p, hi, s)
	if b == null:
		return 0
	return maxi(0, workshop_capacity(int(b.level)) - int(b.get("used", 0)))


## Alle Werkstätten eines Spielers: [{hex, slot, level, ware, left, cap}], in fester Reihenfolge.
func workshops_of(p: int) -> Array:
	var out: Array = []
	for hi in slots.size():
		for s in slots[hi].size():
			var b = slots[hi][s]
			if b == null or b.owner != p or b.kind != "work":
				continue
			var cap := workshop_capacity(int(b.level))
			out.append({"hex": hi, "slot": s, "level": int(b.level), "ware": int(b.ware), "cap": cap,
				"left": maxi(0, cap - int(b.get("used", 0)))})
	return out


## Freie Herstellungen aller Werkstätten zusammen (ohne Blick aufs Lager).
func crafts_free(p: int) -> int:
	var n := 0
	for w in workshops_of(p):
		n += int(w.left)
	return n


## Herstellungen einer Ware in diesem Zug: x = noch frei, y = insgesamt (0: keine passende Werkstatt).
func crafts_for(p: int, ware: int) -> Vector2i:
	var n := Vector2i.ZERO
	for w in workshops_of(p):
		if workshop_makes(w, ware):
			n += Vector2i(int(w.left), int(w.cap))
	return n


## Kurze Wege: Werkstatt im selben Feld wie ein eigenes passendes Ertragsgebäude.
func workshop_bonus(p: int, hi: int, raw: int) -> bool:
	return board.hex_res(hi) == raw and _prod_count(p, hi) > 0


## Zugabe, die diese Herstellung jetzt bringt: einmal je Werkstatt und Zug, wenn die Ware zum Feld passt.
func craft_bonus(p: int, hi: int, s: int, ware: int) -> int:
	var b = _workshop(p, hi, s)
	if b == null or bool(b.get("bonus_used", false)) or not workshop_bonus(p, hi, ware):
		return 0
	return int(rules.get("workshop_neighbor_bonus", 1))


## Warum eine Herstellung nicht geht: "" (geht), "turn", "none", "done", "ware", "raw", "full".
func craft_block(p: int, hi: int, s: int, ware: int) -> String:
	if phase != Phase.MAIN or p != current:
		return "turn"
	var b = _workshop(p, hi, s)
	if b == null or ware < 0 or ware >= RAW:
		return "none"
	if crafts_left(p, hi, s) <= 0:
		return "done"
	if not workshop_makes(b, ware):
		return "ware"
	if players[p].stock[ware] < int(rules.get("workshop_in", 2)):
		return "raw"
	if players[p].stock[RAW + ware] >= int(rules.get("stock_limit", 12)):
		return "full"
	return ""


func can_craft(p: int, hi: int, s: int, ware: int) -> bool:
	return craft_block(p, hi, s, ware) == ""


## Stellt in einer Werkstatt von Hand eine Ware her (keine Bauaktion). ware: 0 Bretter … 4 Quader.
## Liefert den Beleg {player, hex, slot, ware, made, used, bonus} oder {} bei Misserfolg.
func craft(p: int, hi: int, s: int, ware: int) -> Dictionary:
	if not can_craft(p, hi, s, ware):
		return {}
	var b = slots[hi][s]
	var need := int(rules.get("workshop_in", 2))
	var bonus := craft_bonus(p, hi, s, ware)
	players[p].stock[ware] -= need
	var made := _add_stock(p, RAW + ware, int(rules.get("workshop_out", 1)) + bonus)
	var rec := {"player": p, "hex": hi, "slot": s, "ware": ware, "made": made, "used": need,
		"bonus": bonus, "lost": int(rules.get("workshop_out", 1)) + bonus - made}
	b["used"] = int(b.get("used", 0)) + 1
	if bonus > 0:
		b["bonus_used"] = true
	event.emit("crafted", rec)
	return rec


## Nimmt eine Herstellung zurück (nur die jeweils letzte, solange die Waren noch im Lager liegen).
func uncraft(rec: Dictionary) -> bool:
	if rec.is_empty() or phase != Phase.MAIN or int(rec.player) != current:
		return false
	var p: int = rec.player
	var b = _workshop(p, int(rec.hex), int(rec.slot))
	if b == null or int(b.get("used", 0)) <= 0 or players[p].stock[RAW + int(rec.ware)] < int(rec.made):
		return false
	players[p].stock[RAW + int(rec.ware)] -= int(rec.made)
	players[p].stock[int(rec.ware)] += int(rec.used)
	b["used"] = int(b.used) - 1
	if int(rec.bonus) > 0:
		b["bonus_used"] = false
	event.emit("uncrafted", rec)
	return true


## Wie viele Herstellungen mit dem heutigen Lager noch möglich wären (für die Markierung am Knopf).
func crafts_possible(p: int) -> int:
	if phase != Phase.MAIN or p != current:
		return 0
	var need := int(rules.get("workshop_in", 2))
	var limit := int(rules.get("stock_limit", 12))
	var stock: Array = players[p].stock
	var n := 0
	var left: Array = stock.slice(0, RAW)
	for w in workshops_of(p):
		var r: int = w.ware
		var k := mini(int(w.left), mini(left[r] / need, maxi(0, limit - stock[RAW + r])))
		left[r] -= k * need
		n += k
	return n


## Die Werkstatt, die diese Ware jetzt am besten herstellt: {hex, slot, …} oder {}. Zuerst eine mit Zugabe.
func pick_workshop(p: int, ware: int) -> Dictionary:
	var best := {}
	var best_score := -1
	for w in workshops_of(p):
		if int(w.left) <= 0 or not workshop_makes(w, ware):
			continue
		var score := 1000
		if craft_bonus(p, w.hex, w.slot, ware) > 0:
			score = 2000
		if score > best_score:
			best_score = score
			best = w
	return best


## Stellt Ware in der besten Werkstatt her und hängt den Beleg an done an; liefert ihn (oder {}).
func craft_best(p: int, ware: int, done: Array) -> Dictionary:
	var w := pick_workshop(p, ware)
	var rec := {} if w.is_empty() else craft(p, w.hex, w.slot, ware)
	if not rec.is_empty():
		done.append(rec)
	return rec


func _reset_workshops(p: int) -> void:
	for hi in slots.size():
		for b in slots[hi]:
			if b != null and b.owner == p and b.kind == "work":
				b["used"] = 0
				b["bonus_used"] = false


# ---------------------------------------------------------------- Bauen

func _can_build(p: int) -> bool:
	return phase == Phase.MAIN and p == current and builds_left > 0


func _pay(p: int, cost: Array) -> void:
	for i in GOODS:
		players[p].stock[i] -= cost[i]


func _built(p: int, what: String, data: Dictionary) -> void:
	builds_left -= 1
	data["player"] = p
	data["what"] = what
	event.emit("built", data)


func can_build_road(p: int, ei: int) -> bool:
	if not _can_build(p) or ei < 0 or ei >= road.size() or road[ei] >= 0:
		return false
	if not can_afford(p, cost_of("road")):
		return false
	return _road_connects(p, ei)


func _road_connects(p: int, ei: int) -> bool:
	for v in [board.edges[ei].a, board.edges[ei].b]:
		if village[v] == p:
			return true
		if village[v] >= 0:
			continue
		for e2 in board.vertices[v].edges:
			if e2 != ei and road[e2] == p:
				return true
	return false


func build_road(p: int, ei: int) -> bool:
	if not can_build_road(p, ei):
		return false
	_pay(p, cost_of("road"))
	road[ei] = p
	_built(p, "road", {"edge": ei})
	return true


func village_spot_free(vi: int) -> bool:
	if village[vi] >= 0:
		return false
	for n in board.vertices[vi].neighbors:
		if village[n] >= 0:
			return false
	return true


func can_build_village(p: int, vi: int) -> bool:
	if not _can_build(p) or vi < 0 or vi >= village.size() or not village_spot_free(vi):
		return false
	if not can_afford(p, cost_of("village")):
		return false
	for ei in board.vertices[vi].edges:
		if road[ei] == p:
			return true
	return false


func build_village(p: int, vi: int) -> bool:
	if not can_build_village(p, vi):
		return false
	_pay(p, cost_of("village"))
	village[vi] = p
	_built(p, "village", {"vertex": vi})
	return true


func can_build_prod(p: int, hi: int, s: int) -> bool:
	if not _can_build(p) or hi < 0 or hi >= slots.size() or board.hex_res(hi) < 0:
		return false
	if not has_access(p, hi) or not slot_allowed(p, hi, s) or slots[hi][s] != null:
		return false
	return _prod_count(p, hi) < prod_cap(p) and can_afford(p, cost_of("prod"))


func build_prod(p: int, hi: int, s: int) -> bool:
	if not can_build_prod(p, hi, s):
		return false
	_pay(p, cost_of("prod"))
	slots[hi][s] = {"owner": p, "kind": "prod", "level": 1, "ware": board.hex_res(hi), "paused": false}
	_built(p, "prod", {"hex": hi, "slot": s})
	return true


## Eine Werkstatt stellt nur die Ware ihres Feldes her und braucht dort ein eigenes Dorf.
func can_build_workshop(p: int, hi: int, s: int) -> bool:
	if not _can_build(p) or hi < 0 or hi >= slots.size() or board.hex_res(hi) < 0:
		return false
	if not has_access(p, hi) or not slot_allowed(p, hi, s) or slots[hi][s] != null:
		return false
	return can_afford(p, cost_of("workshop"))


func build_workshop(p: int, hi: int, s: int) -> bool:
	if not can_build_workshop(p, hi, s):
		return false
	var raw := board.hex_res(hi)
	_pay(p, cost_of("workshop"))
	slots[hi][s] = {"owner": p, "kind": "work", "level": 1, "ware": raw, "paused": false, "used": 0, "bonus_used": false}
	_built(p, "workshop", {"hex": hi, "slot": s, "ware": raw})
	return true


func upgrade_cost(p: int, hi: int, s: int) -> Array:
	var b = slots[hi][s]
	if b == null:
		return empty()
	return cost_of("upgrade%d" % (int(b.level) + 1), p)


func can_upgrade(p: int, hi: int, s: int) -> bool:
	if not _can_build(p) or hi < 0 or hi >= slots.size() or s < 0 or s >= slots[hi].size():
		return false
	var b = slots[hi][s]
	if b == null or b.owner != p or int(b.level) >= 3:
		return false
	return can_afford(p, upgrade_cost(p, hi, s))


func upgrade(p: int, hi: int, s: int) -> bool:
	if not can_upgrade(p, hi, s):
		return false
	_pay(p, upgrade_cost(p, hi, s))
	slots[hi][s].level += 1
	_built(p, "upgrade", {"hex": hi, "slot": s, "level": slots[hi][s].level})
	return true


## Abreißen (Mattis 20.12.2026): eigenes Ertragsgebäude oder eigene Werkstatt, kostet eine Bauaktion, keine Erstattung.
func can_demolish(p: int, hi: int, s: int) -> bool:
	if not _can_build(p) or hi < 0 or hi >= slots.size() or s < 0 or s >= slots[hi].size():
		return false
	return slots[hi][s] != null and slots[hi][s].owner == p


func demolish(p: int, hi: int, s: int) -> bool:
	if not can_demolish(p, hi, s):
		return false
	var b: Dictionary = slots[hi][s]
	slots[hi][s] = null
	builds_left -= 1
	event.emit("demolished", {"player": p, "hex": hi, "slot": s, "kind": b.kind, "ware": b.ware, "level": b.level})
	return true


func can_build_harbor(p: int, vi: int) -> bool:
	if not _can_build(p) or vi < 0 or vi >= village.size():
		return false
	if village[vi] != p or harbor[vi] or not board.vertices[vi].coastal:
		return false
	return can_afford(p, cost_of("harbor"))


func build_harbor(p: int, vi: int) -> bool:
	if not can_build_harbor(p, vi):
		return false
	_pay(p, cost_of("harbor"))
	var first := harbors_of(p).is_empty()
	harbor[vi] = true
	if first:
		players[p].ships_free += 1
	_built(p, "harbor", {"vertex": vi, "ship": first})
	_reveal(p, vi, true)
	return true


func can_buy_ship(p: int) -> bool:
	return _can_build(p) and not harbors_of(p).is_empty() and can_afford(p, cost_of("ship"))


func buy_ship(p: int) -> bool:
	if not can_buy_ship(p):
		return false
	_pay(p, cost_of("ship"))
	players[p].ships_free += 1
	_built(p, "ship", {})
	return true


## Freies Schiff einem bestehenden Seeweg zuteilen (keine Bauaktion).
func assign_ship(p: int, island: int) -> bool:
	if phase != Phase.MAIN or p != current or players[p].ships_free <= 0 or not players[p].routes.has(island):
		return false
	players[p].ships_free -= 1
	players[p].routes[island].ships += 1
	event.emit("ship_assigned", {"player": p, "island": island})
	return true


func _has_harbor_on(p: int, island: int) -> bool:
	for v in harbors_of(p):
		if board.vertex_island[v] == island:
			return true
	return false


## Überfahrt: von einem eigenen Hafen zu einer sichtbaren Küste in Reichweite, dort entsteht ein Dorf mit Hafen.
func can_cross(p: int, from_v: int, to_v: int) -> bool:
	if not _can_build(p) or players[p].ships_free <= 0:
		return false
	if from_v < 0 or to_v < 0 or from_v >= village.size() or to_v >= village.size():
		return false
	if village[from_v] != p or not harbor[from_v]:
		return false
	return cross_spot_ok(p, from_v, to_v) and can_afford(p, cost_of("village"))


## Wie can_cross, aber ohne Bauaktion, Schiff und Kosten (für Anzeige und Planung).
func cross_spot_ok(p: int, from_v: int, to_v: int) -> bool:
	var island := board.vertex_island[to_v]
	if island == board.vertex_island[from_v] or _has_harbor_on(p, island):
		return false
	if not board.vertices[to_v].coastal or not village_spot_free(to_v) or not vertex_visible(to_v):
		return false
	return board.sea_between(from_v, to_v) <= range_of(p)


func cross(p: int, from_v: int, to_v: int) -> bool:
	if not can_cross(p, from_v, to_v):
		return false
	_pay(p, cost_of("village"))
	var island := board.vertex_island[to_v]
	village[to_v] = p
	harbor[to_v] = true
	players[p].ships_free -= 1
	var home_v := _nearest_home_harbor(p, to_v)
	players[p].routes[island] = {"ships": 1, "home_v": home_v, "far_v": to_v, "sails": 0, "out": false}
	if not players[p].depots.has(island):
		players[p].depots[island] = empty()
	_built(p, "cross", {"from": from_v, "vertex": to_v, "island": island})
	_reveal(p, to_v, true)
	return true


func _nearest_home_harbor(p: int, to_v: int) -> int:
	var best := -1
	var best_d := 9999
	for v in harbors_of(p):
		if board.vertex_island[v] != players[p].home:
			continue
		var d := board.sea_between(v, to_v)
		if d < best_d:
			best_d = d
			best = v
	return best


func can_build_post(p: int, island: int) -> bool:
	if not _can_build(p) or not post_spot_ok(p, island):
		return false
	return can_afford(p, cost_of("post"))


func post_spot_ok(p: int, island: int) -> bool:
	if island < 0 or island >= board.islands.size():
		return false
	var isl: Dictionary = board.islands[island]
	if isl.kind != "home" or isl.home_of == p or players[p].posts.has(island) or ship_count(p) <= 0:
		return false
	var reach := range_of(p)
	for v in harbors_of(p):
		for w in island_vertices(island):
			if board.vertices[w].coastal and board.sea_between(v, w) <= reach:
				return true
	return false


func build_post(p: int, island: int) -> bool:
	if not can_build_post(p, island):
		return false
	_pay(p, cost_of("post"))
	players[p].posts[island] = true
	_built(p, "post", {"island": island})
	return true


func can_build_monument(p: int) -> bool:
	if not _can_build(p) or players[p].monument >= monument_stages(p):
		return false
	var st := monument_stage_cfg(p, players[p].monument)
	return need_ok(p, st.get("need", {})) and can_afford(p, monument_cost(p))


func build_monument(p: int) -> bool:
	if not can_build_monument(p):
		return false
	_pay(p, monument_cost(p))
	players[p].monument += 1
	_built(p, "monument", {"stage": players[p].monument})
	if players[p].monument >= monument_stages(p):
		# Nur für die Simulation (rules.play_on): weiterspielen, bis alle fertig sind, und die Runde merken.
		if bool(rules.get("play_on", false)):
			players[p]["finished_round"] = round_no
			if winner < 0:
				winner = p
			for pl in players:
				if not pl.has("finished_round"):
					return true
		else:
			winner = p
		phase = Phase.GAME_OVER
		event.emit("game_over", {"winner": winner})
	return true


## Wie viele Güter good noch ins Lager von p passen.
func room_for(p: int, good: int) -> int:
	return maxi(0, int(rules.get("stock_limit", 12)) - int(players[p].stock[good]))


## use_merchant = false: zum normalen Kurs, obwohl der Fahrende Händler da ist (seine Tausche bleiben übrig).
func can_bank_trade(p: int, give: int, get: int, use_merchant := true) -> bool:
	if phase != Phase.MAIN or p != current or give == get:
		return false
	if give < 0 or give >= RAW or get < 0 or get >= RAW or room_for(p, get) < 1:
		return false
	return players[p].stock[give] >= (bank_rate(p, give) if use_merchant else _base_rate(p, give))


func bank_trade(p: int, give: int, get: int, use_merchant := true) -> bool:
	if not can_bank_trade(p, give, get, use_merchant):
		return false
	var normal := _base_rate(p, give)
	var rate := bank_rate(p, give) if use_merchant else normal
	if merchant_left > 0 and rate < normal:
		merchant_left -= 1
	players[p].stock[give] -= rate
	_add_stock(p, get, 1)
	event.emit("bank_trade", {"player": p, "give": give, "get": get, "rate": rate})
	return true


# ---------------------------------------------------------------- Nebel

## Deckt alles in Reichweite eines Hafens auf. Neue Inseln bringen dem Entdecker einen Rohstoff.
## dist < 0: so weit, wie die Schiffe des Volks reichen, plus ein Feld.
func _reveal(p: int, vi: int, announce: bool, dist := -1) -> void:
	if dist < 0:
		dist = range_of(p) + 1
	var fresh: Array = []
	for hi in board.land_hexes_of_vertex(vi):
		for h2 in board.hexes_within(hi, dist):
			if not visible.has(h2):
				visible[h2] = true
				fresh.append(h2)
	var found: Array = []
	var got := empty()
	var lost := empty()
	for hi in fresh:
		var island := int(board.hexes[hi].island)
		if island >= 0 and not discovered.has(island):
			discovered[island] = true
			found.append(island)
			# Die ganze Insel wird sichtbar, sobald ein Feld von ihr entdeckt ist.
			for h2 in board.islands[island].hexes:
				if not visible.has(h2):
					visible[h2] = true
					fresh.append(h2)
			var bonus := int(rules.get("discovery_bonus", 1))
			if bonus > 0:
				var r := scarcest_raw(p)
				var kept := _add_stock(p, r, bonus)
				got[r] += kept
				lost[r] += bonus - kept
	if announce and not fresh.is_empty():
		var port := not board.trade_port.is_empty() and fresh.has(int(board.trade_port.land_hex))
		event.emit("revealed", {"player": p, "hexes": fresh, "islands": found, "port": port, "bonus": got, "bonus_lost": lost})


# ---------------------------------------------------------------- Listen für Bedienung und Bot

func legal_roads(p: int) -> Array[int]:
	var out: Array[int] = []
	for ei in road.size():
		if road[ei] < 0 and _road_connects(p, ei):
			out.append(ei)
	return out


func legal_villages(p: int) -> Array[int]:
	var out: Array[int] = []
	for vi in village.size():
		if not village_spot_free(vi):
			continue
		for ei in board.vertices[vi].edges:
			if road[ei] == p:
				out.append(vi)
				break
	return out


func legal_harbors(p: int) -> Array[int]:
	var out: Array[int] = []
	for vi in villages_of(p):
		if not harbor[vi] and board.vertices[vi].coastal:
			out.append(vi)
	return out


## Mögliche Überfahrten: Ziel-Ecke -> Start-Hafen (der nächste eigene Hafen in Reichweite).
func cross_targets(p: int) -> Dictionary:
	var out := {}
	var harbors := harbors_of(p)
	if harbors.is_empty():
		return out
	for to_v in village.size():
		if not board.vertices[to_v].coastal or village[to_v] >= 0:
			continue
		var best := -1
		var best_d := 999
		for from_v in harbors:
			if cross_spot_ok(p, from_v, to_v):
				var d := board.sea_between(from_v, to_v)
				if d < best_d:
					best_d = d
					best = from_v
		if best >= 0:
			out[to_v] = best
	return out


func post_islands(p: int) -> Array[int]:
	var out: Array[int] = []
	for isl in board.islands:
		if post_spot_ok(p, isl.id):
			out.append(isl.id)
	return out


## Felder, in denen der Spieler bauen darf (eigenes Dorf an einer Ecke).
func access_hexes(p: int) -> Array[int]:
	var out: Array[int] = []
	for hi in board.hexes.size():
		if board.hex_res(hi) >= 0 and has_access(p, hi):
			out.append(hi)
	return out


## Erwarteter Ertrag je Runde (alle Würfe einer Runde) als Array mit 5 Zahlen.
func income_of(p: int) -> Array:
	var out: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	for b in buildings_of(p):
		if b.kind == "prod":
			out[b.ware] += float(b.level) * Board.pips(int(board.hexes[b.hex].number)) / 36.0 * players.size()
	return out


# ---------------------------------------------------------------- Handel zwischen Spielern

## Tausch im Zug des aktiven Spielers a mit b: a gibt give, bekommt get (Arrays mit 10 Zahlen).
func can_player_trade(a: int, give: Array, b: int, get: Array) -> bool:
	if phase != Phase.MAIN or a != current or a == b or b < 0 or b >= players.size():
		return false
	if total(give) == 0 or total(get) == 0:
		return false
	# Beide Seiten brauchen Platz für das, was sie unterm Strich dazubekommen.
	for i in GOODS:
		var plus := int(get[i]) - int(give[i])
		if plus > room_for(a, i) and plus > 0 or -plus > room_for(b, i) and plus < 0:
			return false
	return covers(players[a].stock, give) and covers(players[b].stock, get)


func player_trade(a: int, give: Array, b: int, get: Array) -> bool:
	if not can_player_trade(a, give, b, get):
		return false
	for i in GOODS:
		players[a].stock[i] -= give[i]
		players[b].stock[i] -= get[i]
	for i in GOODS:
		_add_stock(a, i, get[i])
		_add_stock(b, i, give[i])
	event.emit("player_trade", {"player": a, "other": b, "give": give, "get": get})
	return true


# ---------------------------------------------------------------- Speichern und Laden

func to_dict() -> Dictionary:
	var pl: Array = []
	for p in players:
		pl.append({
			"people": p.people, "name": p.name, "stock": p.stock.duplicate(), "depots": _int_keys_out(p.depots),
			"fleiss": p.fleiss, "ships_free": p.ships_free, "routes": _int_keys_out(p.routes),
			"posts": p.posts.keys(), "monument": p.monument,
			"provisioned": bool(p.get("provisioned", false)), "extra_built": bool(p.get("extra_built", false)),
		})
	return {
		"mode": "archipel", "version": 1, "seed": seed_value, "rng_state": str(rng.state),
		"current": current, "phase": phase, "turn": turn, "round": round_no, "dice": dice.duplicate(),
		"builds_left": builds_left, "merchant_left": merchant_left, "storm_hex": storm_hex, "storm_turns": storm_turns, "winner": winner,
		"village": Array(village), "harbor": Array(harbor), "road": Array(road), "slots": slots.duplicate(true),
		"visible": visible.keys(), "discovered": discovered.keys(), "players": pl,
		"trade_port": {} if board.trade_port.is_empty() else {
			"edge": board.trade_port.edge, "resource": board.trade_port.resource, "rate": board.trade_port.rate},
	}


static func _int_keys_out(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[str(k)] = d[k].duplicate(true) if (d[k] is Dictionary or d[k] is Array) else d[k]
	return out


static func _ints(a: Array) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out


## Stellt eine Partie aus to_dict() wieder her. Liefert "" oder eine Fehlermeldung.
func from_dict(config: Dictionary, d: Dictionary) -> String:
	if str(d.get("mode", "")) != "archipel":
		return "Kein Archipel-Spielstand"
	var saved: Array = d.get("players", [])
	var peoples: Array = []
	var names: Array = []
	for sp in saved:
		peoples.append(str(sp.get("people", "")))
		names.append(str(sp.get("name", "")))
	var err := setup(config, peoples, int(d.get("seed", 0)), names)
	if err != "":
		return err
	var sv: Array = d.get("village", [])
	var sh: Array = d.get("harbor", [])
	var sr: Array = d.get("road", [])
	var ss: Array = d.get("slots", [])
	if sv.size() != village.size() or sh.size() != harbor.size() or sr.size() != road.size() or ss.size() != slots.size():
		return "Spielstand passt nicht zur Karte"
	for i in village.size():
		village[i] = int(sv[i])
		harbor[i] = bool(sh[i])
	for i in road.size():
		road[i] = int(sr[i])
	for hi in slots.size():
		for s in slots[hi].size():
			var b = ss[hi][s] if s < ss[hi].size() else null
			slots[hi][s] = null if b == null else {
				"owner": int(b.owner), "kind": str(b.kind), "level": int(b.level), "ware": int(b.ware), "paused": false,
			}
			if b != null and str(b.kind) == "work":
				# Verbrauch im laufenden Zug; ältere Stände kennen ihn nicht und starten mit voller Kraft.
				slots[hi][s]["used"] = int(b.get("used", 0))
				slots[hi][s]["bonus_used"] = bool(b.get("bonus_used", false))
	visible.clear()
	for k in d.get("visible", []):
		visible[int(k)] = true
	discovered.clear()
	for k in d.get("discovered", []):
		discovered[int(k)] = true
	for p in players.size():
		var sp: Dictionary = saved[p]
		var pl: Dictionary = players[p]
		pl.stock = _ints(sp.get("stock", empty()))
		pl.fleiss = int(sp.get("fleiss", 0))
		pl.ships_free = int(sp.get("ships_free", 0))
		pl.monument = int(sp.get("monument", 0))
		pl.provisioned = bool(sp.get("provisioned", false))
		pl.extra_built = bool(sp.get("extra_built", false))
		pl.depots = {}
		for k in sp.get("depots", {}):
			pl.depots[int(k)] = _ints(sp.depots[k])
		pl.routes = {}
		for k in sp.get("routes", {}):
			var r: Dictionary = sp.routes[k]
			pl.routes[int(k)] = {"ships": int(r.ships), "home_v": int(r.home_v), "far_v": int(r.far_v), "sails": int(r.get("sails", 0)), "out": bool(r.get("out", false))}
		pl.posts = {}
		for k in sp.get("posts", []):
			pl.posts[int(k)] = true
	current = int(d.get("current", 0))
	phase = int(d.get("phase", Phase.ROLL))
	turn = int(d.get("turn", 1))
	round_no = int(d.get("round", 1))
	dice = _ints(d.get("dice", [0, 0]))
	builds_left = int(d.get("builds_left", 0))
	merchant_left = int(d.get("merchant_left", 0))
	storm_hex = int(d.get("storm_hex", board.market_hex))
	if not board.hexes[storm_hex].land:
		storm_hex = board.market_hex  # Ältere Stände: Auf dem Meer liegt der Sturm nicht mehr.
	storm_turns = int(d.get("storm_turns", 0))
	winner = int(d.get("winner", -1))
	# Der Handelshafen steht im Spielstand; ältere Stände ohne ihn behalten den aus dem Seed gezogenen.
	var tp = d.get("trade_port", null)
	if tp is Dictionary and tp.has("edge"):
		board.set_trade_port(int(tp.edge), int(tp.get("resource", -1)), int(tp.get("rate", 3)))
	if d.has("rng_state"):
		rng.state = int(str(d.rng_state))
	return ""
