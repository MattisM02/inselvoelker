extends RefCounted
## Die Insel: Sechseckfelder (Land und Meer), Ecken als Bauplätze, Kanten als Straßenplätze, Häfen.
## Spitze Sechsecke in axialen Koordinaten (q, r), Kantenlänge 1. 2D-Positionen: x nach rechts, y nach unten.

const Res = preload("res://scripts/core/res.gd")

const SQRT3 := 1.7320508075688772
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

## Felder: {coord, pos, terrain, number, land, vertices: Array[int]}
var hexes: Array = []
var hex_at := {}  # Vector2i -> Feldindex
## Ecken: {pos, hexes, edges, neighbors, coastal, harbor}
var vertices: Array = []
## Kanten: {a, b, hexes, coastal, harbor}
var edges: Array = []
## Häfen: {resource (-1 = beliebig), rate, edge, vertices, sea_hex}
var harbors: Array = []
var desert_hex := -1


static func hex_center(c: Vector2i) -> Vector2:
	return Vector2(SQRT3 * (c.x + c.y * 0.5), 1.5 * c.y)


static func hex_distance(c: Vector2i) -> int:
	return maxi(maxi(absi(c.x), absi(c.y)), absi(c.x + c.y))


static func corner(center: Vector2, i: int) -> Vector2:
	var a := deg_to_rad(60.0 * i - 30.0)
	return center + Vector2(cos(a), sin(a))


static func shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func generate(cfg: Dictionary, trade_cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	hexes.clear()
	hex_at.clear()
	vertices.clear()
	edges.clear()
	harbors.clear()
	desert_hex = -1
	var radius := int(cfg.get("radius", 2))

	var land_coords: Array[Vector2i] = []
	var sea_coords: Array[Vector2i] = []
	for q in range(-radius - 1, radius + 2):
		for r in range(-radius - 1, radius + 2):
			var c := Vector2i(q, r)
			var d := hex_distance(c)
			if d <= radius:
				land_coords.append(c)
			elif d == radius + 1:
				sea_coords.append(c)

	var terrains: Array = []
	var terrain_cfg: Dictionary = cfg.get("terrain", {})
	for t in terrain_cfg:
		for n in int(terrain_cfg[t]):
			terrains.append(t)
	while terrains.size() < land_coords.size():
		terrains.append("desert")
	terrains.resize(land_coords.size())
	shuffle(terrains, rng)

	for i in land_coords.size():
		var c := land_coords[i]
		hex_at[c] = hexes.size()
		hexes.append({"coord": c, "pos": hex_center(c), "terrain": terrains[i], "number": 0, "land": true, "vertices": []})
		if terrains[i] == "desert" and desert_hex < 0:
			desert_hex = hexes.size() - 1
	for c in sea_coords:
		hex_at[c] = hexes.size()
		hexes.append({"coord": c, "pos": hex_center(c), "terrain": "sea", "number": 0, "land": false, "vertices": []})

	_assign_numbers(cfg.get("numbers", []), rng)
	_build_topology()
	_place_harbors(cfg, trade_cfg, rng)


## Zahlen auf alle produzierenden Landfelder; 6 und 8 nie nebeneinander.
func _assign_numbers(numbers: Array, rng: RandomNumberGenerator) -> void:
	var producing: Array[int] = []
	for i in hexes.size():
		if hexes[i].land and hexes[i].terrain != "desert":
			producing.append(i)
	var nums := numbers.duplicate()
	while nums.size() < producing.size():
		nums.append(nums[rng.randi_range(0, nums.size() - 1)] if nums.size() > 0 else 5)
	for attempt in 2000:
		shuffle(nums, rng)
		for k in producing.size():
			hexes[producing[k]].number = int(nums[k])
		if _hot_numbers_apart():
			return


func _hot_numbers_apart() -> bool:
	for h in hexes:
		if h.number != 6 and h.number != 8:
			continue
		for d in DIRS:
			var n = hex_at.get(h.coord + d, -1)
			if n >= 0 and (hexes[n].number == 6 or hexes[n].number == 8):
				return false
	return true


func neighbors_of_hex(i: int) -> Array[int]:
	var out: Array[int] = []
	for d in DIRS:
		var n = hex_at.get(hexes[i].coord + d, -1)
		if n >= 0:
			out.append(n)
	return out


static func _key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 1000.0), roundi(p.y * 1000.0))


func _build_topology() -> void:
	var vkey := {}
	var ekey := {}
	# Ecken und Kanten entstehen nur an Landfeldern; Meerfelder werden danach angehängt.
	for pass_land in [true, false]:
		for hi in hexes.size():
			var h = hexes[hi]
			if h.land != pass_land:
				continue
			var ids: Array[int] = []
			for i in 6:
				var p := corner(h.pos, i)
				var k := _key(p)
				var vid: int = vkey.get(k, -1)
				if vid < 0 and pass_land:
					vid = vertices.size()
					vkey[k] = vid
					vertices.append({"pos": p, "hexes": [], "edges": [], "neighbors": [], "coastal": false, "harbor": -1})
				ids.append(vid)
				if vid >= 0:
					vertices[vid].hexes.append(hi)
			h.vertices = ids
			for i in 6:
				var a := ids[i]
				var b := ids[(i + 1) % 6]
				if a < 0 or b < 0:
					continue
				var ek := Vector2i(mini(a, b), maxi(a, b))
				var eid: int = ekey.get(ek, -1)
				if eid < 0:
					if not pass_land:
						continue
					eid = edges.size()
					ekey[ek] = eid
					edges.append({"a": ek.x, "b": ek.y, "hexes": [], "coastal": false, "harbor": -1})
					vertices[ek.x].edges.append(eid)
					vertices[ek.y].edges.append(eid)
					vertices[ek.x].neighbors.append(ek.y)
					vertices[ek.y].neighbors.append(ek.x)
				edges[eid].hexes.append(hi)
	for v in vertices:
		for hi in v.hexes:
			if not hexes[hi].land:
				v.coastal = true
	for e in edges:
		var land := 0
		for hi in e.hexes:
			if hexes[hi].land:
				land += 1
		e.coastal = land == 1


func _place_harbors(cfg: Dictionary, trade_cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	var coast: Array = []
	for ei in edges.size():
		if edges[ei].coastal:
			coast.append(ei)
	coast.sort_custom(func(x, y): return edge_mid(x).angle() < edge_mid(y).angle())
	var kinds: Array = []
	for n in int(cfg.get("harbors_generic", 4)):
		kinds.append(-1)
	for r in Res.COUNT:
		for n in int(cfg.get("harbors_per_resource", 1)):
			kinds.append(r)
	if coast.is_empty() or kinds.is_empty():
		return
	shuffle(kinds, rng)
	var count := mini(kinds.size(), coast.size() / 2)
	var offset := rng.randi_range(0, coast.size() - 1)
	for k in count:
		var ei: int = coast[(offset + int(floor(k * coast.size() / float(count)))) % coast.size()]
		var e = edges[ei]
		var sea := -1
		for hi in e.hexes:
			if not hexes[hi].land:
				sea = hi
		var res: int = kinds[k]
		var rate := int(trade_cfg.get("generic_harbor_rate", 3)) if res < 0 else int(trade_cfg.get("specific_harbor_rate", 2))
		var hid := harbors.size()
		harbors.append({"resource": res, "rate": rate, "edge": ei, "vertices": [e.a, e.b], "sea_hex": sea})
		e.harbor = hid
		vertices[e.a].harbor = hid
		vertices[e.b].harbor = hid


func edge_mid(ei: int) -> Vector2:
	return (vertices[edges[ei].a].pos + vertices[edges[ei].b].pos) * 0.5


func other_end(ei: int, v: int) -> int:
	return edges[ei].b if edges[ei].a == v else edges[ei].a


func edge_between(a: int, b: int) -> int:
	for ei in vertices[a].edges:
		if other_end(ei, a) == b:
			return ei
	return -1


func land_hexes() -> Array[int]:
	var out: Array[int] = []
	for i in hexes.size():
		if hexes[i].land:
			out.append(i)
	return out
