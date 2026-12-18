extends "res://scripts/core/hex_board.gd"
## Karte des Testmodus Archipel: Heimatinseln, Hauptinsel mit Marktplatz, Eilande, Meer dazwischen.
## Nutzt Felder, Ecken und Kanten des heutigen Bretts (hex_board.gd), baut sie aber selbst auf.
## Zusätzlich je Feld: island (Insel-Nummer, -1 = Meer) und kind ("home", "main", "market", "islet", "sea").

const KEYS: Array[String] = ["wood", "brick", "wool", "grain", "ore"]
const RES_TERRAIN: Array[String] = ["forest", "hills", "pasture", "fields", "mountains"]

## Inseln: {id, kind, home_of (Spielerindex oder -1), hexes: Array[int], anchor: Vector2i, strength, missing}
var islands: Array = []
## Insel je Ecke (Ecken gibt es nur an Land).
var vertex_island: Array[int] = []
var market_hex := -1
## Handelshafen an der Küste der Hauptinsel: {edge, vertices, land_hex, sea_hex, resource (-1 = beliebig), rate}.
var trade_port := {}


## Baut die Karte. peoples: Volk je Spieler (Reihenfolge = Sitzplätze). Liefert "" oder eine Fehlermeldung.
func build(cfg: Dictionary, peoples: Array, rng: RandomNumberGenerator) -> String:
	var map: Dictionary = cfg.get("map", {})
	radius = int(map.get("radius", 9))
	var anchors: Array = map.get("home_anchors", [])
	var picks: Array = map.get("anchors_by_count", {}).get(str(peoples.size()), [])
	if picks.size() != peoples.size():
		return "Archipel: keine Heimatplätze für %d Spieler" % peoples.size()
	var land := {}  # Vector2i -> {terrain, number, island, kind}
	# Hauptinsel: Marktplatz in der Mitte, sechs Felder mit allen fünf Rohstoffen.
	var main_id := _add_island("main", -1, Vector2i.ZERO)
	land[Vector2i.ZERO] = {"terrain": "market", "number": 0, "island": main_id, "kind": "market"}
	var main_res: Array = [0, 1, 2, 3, 4, rng.randi_range(0, 4)]
	shuffle(main_res, rng)
	var main_numbers: Array = map.get("main_numbers", [6, 8, 6, 8, 5, 9]).duplicate()
	_spread_numbers(main_numbers, rng)
	for i in 6:
		land[DIRS[i]] = {"terrain": RES_TERRAIN[main_res[i]], "number": int(main_numbers[i]), "island": main_id, "kind": "main"}
	# Heimatinseln: Stärke doppelt, ein Rohstoff fehlt.
	var seats: Array = picks.duplicate()
	shuffle(seats, rng)
	var missing_at := {}  # Ankerplatz -> fehlender Rohstoff
	var shape: Array = map.get("home_shape", [])
	for p in peoples.size():
		var home: Dictionary = cfg.get("homes", {}).get(str(peoples[p]), {})
		var strength := KEYS.find(str(home.get("strength", "wood")))
		var missing := KEYS.find(str(home.get("missing", "ore")))
		var slot := int(seats[p])
		var anchor := Vector2i(int(anchors[slot][0]), int(anchors[slot][1]))
		var id := _add_island("home", p, anchor)
		islands[id].strength = strength
		islands[id].missing = missing
		missing_at[slot] = missing
		var res_list: Array = [strength]
		for r in 5:
			if r != missing:
				res_list.append(r)
		shuffle(res_list, rng)
		var numbers: Array = map.get("home_numbers", [3, 4, 5, 9, 10]).duplicate()
		shuffle(numbers, rng)
		for i in shape.size():
			var c := anchor + Vector2i(int(shape[i][0]), int(shape[i][1]))
			land[c] = {"terrain": RES_TERRAIN[res_list[i % res_list.size()]], "number": int(numbers[i % numbers.size()]), "island": id, "kind": "home"}
	# Eilande: Eiland i liegt neben Heimatplatz i und trägt dessen fehlenden Rohstoff.
	var islets: Array = map.get("islets", [])
	var islet_numbers: Array = map.get("islet_numbers", [5, 9, 4, 10]).duplicate()
	shuffle(islet_numbers, rng)
	var spare: Array = [0, 1, 2, 3, 4]
	shuffle(spare, rng)
	for i in islets.size():
		var c := Vector2i(int(islets[i][0]), int(islets[i][1]))
		var id := _add_island("islet", -1, c)
		var r: int = missing_at.get(i, spare[i % spare.size()])
		land[c] = {"terrain": RES_TERRAIN[r], "number": int(islet_numbers[i % islet_numbers.size()]), "island": id, "kind": "islet"}
	# Alle Felder der Scheibe anlegen, Meer füllt den Rest.
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			var c := Vector2i(q, r)
			if hex_distance(c) > radius:
				continue
			var d: Dictionary = land.get(c, {})
			var is_land := not d.is_empty()
			hex_at[c] = hexes.size()
			hexes.append({
				"coord": c, "pos": hex_center(c), "land": is_land, "vertices": [],
				"terrain": str(d.get("terrain", "sea")), "number": int(d.get("number", 0)),
				"island": int(d.get("island", -1)), "kind": str(d.get("kind", "sea")),
			})
			if is_land:
				islands[int(d.island)].hexes.append(hexes.size() - 1)
	for c in land:
		if not hex_at.has(c):
			return "Archipel: Feld %s liegt außerhalb der Karte" % str(c)
	market_hex = hex_at[Vector2i.ZERO]
	_build_topology()
	vertex_island.resize(vertices.size())
	for vi in vertices.size():
		vertex_island[vi] = -1
		for hi in vertices[vi].hexes:
			if hexes[hi].land:
				vertex_island[vi] = int(hexes[hi].island)
	return ""


func _add_island(kind: String, home_of: int, anchor: Vector2i) -> int:
	islands.append({"id": islands.size(), "kind": kind, "home_of": home_of, "hexes": [], "anchor": anchor, "strength": -1, "missing": -1})
	return islands.size() - 1


## Mischt die Zahlen und dreht sie so, dass möglichst wenige gleiche Zahlen nebeneinander im Ring liegen.
func _spread_numbers(numbers: Array, rng: RandomNumberGenerator) -> void:
	var best: Array = numbers.duplicate()
	var best_pairs := 99
	for attempt in 20:
		shuffle(numbers, rng)
		var pairs := 0
		for i in numbers.size():
			if numbers[i] == numbers[(i + 1) % numbers.size()]:
				pairs += 1
		if pairs < best_pairs:
			best_pairs = pairs
			best = numbers.duplicate()
	for i in numbers.size():
		numbers[i] = best[i]


## Küstenkanten der Hauptinsel: ein Feld der Hauptinsel auf der einen, Meer auf der anderen Seite.
func main_coast_edges() -> Array[int]:
	var out: Array[int] = []
	var main_id := int(hexes[market_hex].island)
	for ei in edges.size():
		var land := 0
		var sea := 0
		for hi in edges[ei].hexes:
			if hexes[hi].land and int(hexes[hi].island) == main_id:
				land += 1
			elif not hexes[hi].land:
				sea += 1
		if land == 1 and sea == 1:
			out.append(ei)
	return out


## Zieht den Handelshafen der Hauptinsel: zufällige Küstenkante, Art wie im klassischen Spiel gezogen
## (je Hafen 3:1 beliebig oder 2:1 für einen Rohstoff, gewichtet wie die 9 klassischen Häfen).
func place_trade_port(port_cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	trade_port = {}
	var coast := main_coast_edges()
	if coast.is_empty():
		return
	var pool: Array = []
	for n in int(port_cfg.get("generic", 4)):
		pool.append(-1)
	for r in KEYS.size():
		for n in int(port_cfg.get("per_resource", 1)):
			pool.append(r)
	var res: int = pool[rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else -1
	var rate := int(port_cfg.get("generic_rate", 3)) if res < 0 else int(port_cfg.get("specific_rate", 2))
	set_trade_port(coast[rng.randi_range(0, coast.size() - 1)], res, rate)


## Legt den Handelshafen auf Kante ei fest (auch beim Laden). Liefert false, wenn ei keine Küste der Hauptinsel ist.
func set_trade_port(ei: int, res: int, rate: int) -> bool:
	if not main_coast_edges().has(ei):
		return false
	var e: Dictionary = edges[ei]
	var land := -1
	var sea := -1
	for hi in e.hexes:
		if hexes[hi].land:
			land = hi
		else:
			sea = hi
	trade_port = {"edge": ei, "vertices": [int(e.a), int(e.b)], "land_hex": land, "sea_hex": sea, "resource": res, "rate": rate}
	return true


## Rohstoff eines Felds (-1 für Meer und Marktplatz).
func hex_res(hi: int) -> int:
	return RES_TERRAIN.find(str(hexes[hi].terrain))


static func coord_distance(a: Vector2i, b: Vector2i) -> int:
	return hex_distance(a - b)


func hex_dist(a: int, b: int) -> int:
	return coord_distance(hexes[a].coord, hexes[b].coord)


## Landfelder an einer Ecke.
func land_hexes_of_vertex(vi: int) -> Array[int]:
	var out: Array[int] = []
	for hi in vertices[vi].hexes:
		if hexes[hi].land:
			out.append(hi)
	return out


## Meerfelder zwischen zwei Ecken (kleinster Feldabstand ihrer Landfelder minus 1).
func sea_between(va: int, vb: int) -> int:
	var best := 999
	for ha in land_hexes_of_vertex(va):
		for hb in land_hexes_of_vertex(vb):
			best = mini(best, hex_dist(ha, hb) - 1)
	return best


## Felder auf der geraden Linie zwischen zwei Feldern (beide Enden eingeschlossen).
func hex_line(a: int, b: int) -> Array[int]:
	var out: Array[int] = []
	var ca: Vector2i = hexes[a].coord
	var cb: Vector2i = hexes[b].coord
	var n := coord_distance(ca, cb)
	if n == 0:
		out.append(a)
		return out
	for i in n + 1:
		var t := float(i) / float(n)
		# Leicht versetzt, damit Punkte genau auf einer Kante eindeutig runden.
		var q := lerpf(float(ca.x) + 1e-6, float(cb.x) + 1e-6, t)
		var r := lerpf(float(ca.y) + 2e-6, float(cb.y) + 2e-6, t)
		var hi: int = hex_at.get(_round_axial(q, r), -1)
		if hi >= 0:
			out.append(hi)
	return out


static func _round_axial(q: float, r: float) -> Vector2i:
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


## Alle Felder im Abstand ≤ dist um ein Feld.
func hexes_within(center: int, dist: int) -> Array[int]:
	var out: Array[int] = []
	var c: Vector2i = hexes[center].coord
	for q in range(-dist, dist + 1):
		for r in range(maxi(-dist, -q - dist), mini(dist, -q + dist) + 1):
			var hi: int = hex_at.get(c + Vector2i(q, r), -1)
			if hi >= 0:
				out.append(hi)
	return out
