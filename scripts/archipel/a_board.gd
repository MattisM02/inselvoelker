extends "res://scripts/core/hex_board.gd"
## Karte des Testmodus Archipel: Heimatinseln, Hauptinsel mit Marktplatz, Eilande, Meer dazwischen.
## Nutzt Felder, Ecken und Kanten des heutigen Bretts (hex_board.gd), baut sie aber selbst auf.
## Zusätzlich je Feld: island (Insel-Nummer, -1 = Meer) und kind ("home", "main", "market", "islet", "sea").

const KEYS: Array[String] = ["wood", "brick", "wool", "grain", "ore"]
const RES_TERRAIN: Array[String] = ["forest", "hills", "pasture", "fields", "mountains"]
## Gelände des Heimatfelds (Mitte der Heimatinsel).
const HOME_TERRAIN := "homefield"
## Zweiter Ring der Hauptinsel, im Kreis: gerade Plätze liegen an zwei Feldern des inneren Rings, ungerade sind die Spitzen.
const OUTER_RING: Array[Vector2i] = [Vector2i(1, 1), Vector2i(0, 2), Vector2i(-1, 2), Vector2i(-2, 2), Vector2i(-2, 1), Vector2i(-2, 0),
	Vector2i(-1, -1), Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(2, -1), Vector2i(2, 0)]

## Inseln: {id, kind, home_of (Spielerindex oder -1), hexes: Array[int], anchor: Vector2i, strength, missing,
## owner (nur die eigene kleine Insel: Spieler, der dort allein bauen darf, sonst -1)}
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
	# Dazu je nach Spielerzahl Felder des zweiten Rings (map.main_outer): alle Zahlen kommen vor, 6 und 8 nie nebeneinander.
	var main_coords: Array = []
	for i in 6:
		main_coords.append(DIRS[i])
	var outer_want: Array = map.get("main_outer", {}).get(str(peoples.size()), [])
	for i in outer_want:
		main_coords.append(OUTER_RING[int(i) % OUTER_RING.size()])
	var main_numbers: Array = map.get("main_numbers_by_count", {}).get(str(peoples.size()), map.get("main_numbers", [6, 8, 6, 8, 5, 9])).duplicate()
	var main_res: Array = []
	for i in main_coords.size():
		main_res.append(i % 5)
	shuffle(main_res, rng)
	_place_numbers(main_coords, main_numbers, rng)
	for i in main_coords.size():
		land[main_coords[i]] = {"terrain": RES_TERRAIN[main_res[i]], "number": int(main_numbers[i % main_numbers.size()]), "island": main_id, "kind": "main"}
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
		# Das erste Feld der Form ist das Heimatfeld: keine Zahl, kein Ertrag; dort stehen Werkstätten und Monument.
		for i in shape.size():
			var c := anchor + Vector2i(int(shape[i][0]), int(shape[i][1]))
			if i == 0:
				land[c] = {"terrain": HOME_TERRAIN, "number": 0, "island": id, "kind": "home"}
				continue
			land[c] = {"terrain": RES_TERRAIN[res_list[(i - 1) % res_list.size()]], "number": int(numbers[(i - 1) % numbers.size()]), "island": id, "kind": "home"}
	# Eigene kleine Insel je Spieler: Eiland i liegt neben Heimatplatz i und trägt dessen fehlenden Rohstoff.
	# Nur dieser Spieler darf dort bauen (owner), der Sturm kommt nie hin.
	var islets: Array = map.get("islets", [])
	var islet_numbers: Array = map.get("islet_numbers", [5, 9, 4, 10]).duplicate()
	shuffle(islet_numbers, rng)
	for p in peoples.size():
		var slot := int(seats[p])
		if slot >= islets.size():
			continue
		var c := Vector2i(int(islets[slot][0]), int(islets[slot][1]))
		var id := _add_island("islet", -1, c)
		islands[id]["owner"] = p
		land[c] = {"terrain": RES_TERRAIN[int(missing_at[slot])], "number": int(islet_numbers[slot % islet_numbers.size()]), "island": id, "kind": "islet"}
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
	islands.append({"id": islands.size(), "kind": kind, "home_of": home_of, "hexes": [], "anchor": anchor, "strength": -1, "missing": -1, "owner": -1})
	return islands.size() - 1


## Versuche, bis keine roten und keine gleichen Zahlen nebeneinanderliegen (bricht beim ersten Treffer ab).
const MAIN_NUMBER_ATTEMPTS := 3000
## Alte Spielstände setzen hier 60 (Generator vor dem 23.12.2026), damit ihre Karte gleich bleibt.
var main_number_attempts := MAIN_NUMBER_ATTEMPTS

## Mischt die Zahlen so auf die Felder, dass möglichst keine zwei roten Zahlen (6, 8) und keine gleichen Zahlen nebeneinander liegen.
func _place_numbers(coords: Array, numbers: Array, rng: RandomNumberGenerator) -> void:
	var best: Array = numbers.duplicate()
	var best_bad := 9999
	for attempt in main_number_attempts:
		shuffle(numbers, rng)
		var bad := 0
		for i in coords.size():
			for j in range(i + 1, coords.size()):
				if coord_distance(coords[i], coords[j]) != 1:
					continue
				var a := int(numbers[i % numbers.size()])
				var b := int(numbers[j % numbers.size()])
				if (a == 6 or a == 8) and (b == 6 or b == 8):
					bad += 10
				elif a == b:
					bad += 1
		if bad < best_bad:
			best_bad = bad
			best = numbers.duplicate()
		if bad == 0:
			break
	for i in numbers.size():
		numbers[i] = best[i]


## Heimatfeld der Insel oder -1.
func home_field(isl: int) -> int:
	for hi in islands[isl].hexes:
		if hexes[hi].terrain == HOME_TERRAIN:
			return hi
	return -1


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
