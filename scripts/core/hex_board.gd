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
## Meerfelder, auf die keine Deko (Leuchtturm, Boote) kommt; im Archipel die Landzungen der Monumente.
var no_deco: Array[int] = []
## Fischerboote als Deko (im Archipel aus: dort kann an jeder Küste ein Steg entstehen).
var deco_boats := true
## Startfeld des Sturms: eine zufällige Wüste (-1, wenn es keine gibt).
var desert_hex := -1
var desert_hexes: Array[int] = []
var radius := 0
## Ecken des äußeren Rings gekappt (Preset „Klein“): siehe coords().
var trim := false

## Reihenfolge, in der die Zahlen 3..11 (ohne 7) reihum verteilt werden: Jede Zahl kommt gleich oft vor,
## übrige Chips gehen zuerst an die mittleren Zahlen, 6 und 8 zuletzt (weniger heiße Felder).
const NUMBER_ORDER: Array[int] = [5, 9, 4, 10, 3, 11, 6, 8]
## Ab so vielen Zahlenchips kommen 2 und 12 je einmal dazu.
const EDGE_NUMBERS_FROM := 10
## Bei wenigen Chips (Brett „Sehr klein“, 6 Felder) die besten Zahlen zuerst: Mit NUMBER_ORDER kämen nur 3 bis 11
## ohne 6 und 8, und ein Rohstoff mit nur einem Feld läge fast sicher auf 3 oder 11.
const SMALL_NUMBER_ORDER: Array[int] = [6, 8, 5, 9, 4, 10, 3, 11]
## Fairness: Jeder Rohstoff braucht mindestens diesen Anteil der durchschnittlichen Pips aller Rohstoffe
## (Vorgabe; überschreibbar mit board.min_resource_pip_share in balance.json).
const MIN_RESOURCE_PIP_SHARE := 0.6
## Versuche für eine faire Zahlenverteilung je 19 Landfelder (skaliert mit der Brettgröße).
const FAIR_ATTEMPTS_PER_19 := 400
## Rohstoffklumpen: höchstens so viele gleiche Landschaften hängen zusammen (gängige Brettspiel-Konvention).
const MAX_TERRAIN_CLUMP := 2
var _min_pip_share := MIN_RESOURCE_PIP_SHARE


## Wahrscheinlichkeitspunkte einer Zahl (Anzahl der Würfelkombinationen von 2W6): 2/12 → 1 … 6/8 → 5.
static func pips(n: int) -> int:
	return 0 if n < 2 or n > 12 or n == 7 else 6 - absi(7 - n)


## Wählt aus dem Abschnitt "board" der balance.json das Preset aus ("preset" oder preset_name) und
## liefert die fertige Brettkonfiguration: gemeinsame Einstellungen + Preset + "preset".
## Fehlen "terrain" oder die Hafenzahlen, werden sie aus den Verhältnissen berechnet (derive_terrain,
## derive_harbors). Ein Preset darf sie auch fest angeben; validate_config prüft dann die Summe.
static func resolve_config(board_cfg: Dictionary, preset_name := "") -> Dictionary:
	var out := {}
	if board_cfg.has("presets"):
		var name := preset_name if preset_name != "" else str(board_cfg.get("preset", "standard"))
		var presets: Dictionary = board_cfg.presets
		if not presets.has(name):
			return {"error": "Brett-Preset fehlt: " + name}
		for k in board_cfg:
			if k != "presets" and k != "preset":
				out[k] = board_cfg[k]
		out.merge(presets[name].duplicate(true), true)
		out["preset"] = name
	else:
		out = board_cfg.duplicate(true)
	var r := int(out.get("radius", -1))
	if r < 1:
		return out
	var trim := bool(out.get("trim", false))
	if not out.has("terrain"):
		out["terrain"] = derive_terrain(land_count(r, trim), out.get("terrain_ratio", {}), float(out.get("fields_per_desert", 19)))
	if not out.has("harbors_generic") or not out.has("harbors_per_resource"):
		if float(out.get("harbor_ratio", {}).get("coast_edges", 30)) <= 0.0:
			return {"error": "Brett: harbor_ratio.coast_edges muss größer als 0 sein"}
		var h := derive_harbors(r, out.get("harbor_ratio", {}), trim)
		out["harbors_generic"] = h.generic
		out["harbors_per_resource"] = h.per_resource
	return out


## Landschaften für land Felder: Wüsten ≈ land / fields_per_desert (mindestens 1), der Rest nach
## ratio (z. B. 4:4:4:3:3) mit größtem Rest gerundet. Eine Landschaft mit größerem Anteil bekommt nie
## weniger Felder als eine mit kleinerem; die Summe ist genau land.
static func derive_terrain(land: int, ratio: Dictionary, fields_per_desert: float) -> Dictionary:
	var deserts := maxi(1, roundi(land / maxf(fields_per_desert, 1.0)))
	var rest := land - deserts
	var keys: Array = ratio.keys()
	var total := 0.0
	for k in keys:
		total += float(ratio[k])
	var out := {}
	if keys.is_empty() or total <= 0.0:
		out["desert"] = land
		return out
	var rem := []
	var used := 0
	for i in keys.size():
		var quota := rest * float(ratio[keys[i]]) / total
		out[keys[i]] = int(floor(quota))
		used += out[keys[i]]
		rem.append([quota - floor(quota), float(ratio[keys[i]]), i])
	# Größter Rest zuerst, bei Gleichstand der größere Anteil, dann die Reihenfolge in balance.json.
	rem.sort_custom(func(a, b): return a[0] > b[0] + 1e-9 or (absf(a[0] - b[0]) <= 1e-9 and (a[1] > b[1] or (a[1] == b[1] and a[2] < b[2]))))
	for j in rest - used:
		out[keys[rem[j][2]]] += 1
	# Sicherheitsnetz: größerer Anteil nie weniger Felder.
	var changed := true
	while changed:
		changed = false
		for a in keys:
			for b in keys:
				if float(ratio[a]) > float(ratio[b]) and out[a] < out[b]:
					out[a] += 1
					out[b] -= 1
					changed = true
	out["desert"] = deserts
	return out


## Häfen proportional zur Küstenlänge: ratio {"coast_edges": 30, "generic": 4, "per_resource": 1} heißt
## 4 Häfen 3:1 und je 1 Hafen 2:1 pro Rohstoff auf 30 Küstenkanten (= Radius 2). Je Rohstoff mindestens 1.
static func derive_harbors(r: int, ratio: Dictionary, trim := false) -> Dictionary:
	var scale := float(coast_edge_count(coords(r, trim)[0])) / float(ratio.get("coast_edges", 30))
	return {
		"generic": maxi(0, roundi(float(ratio.get("generic", 4)) * scale)),
		"per_resource": maxi(1, roundi(float(ratio.get("per_resource", 1)) * scale)),
	}


## Anzahl Landfelder: volles Sechseck (Radius r) oder mit gekappten Ecken (trim: die sechs Eckfelder des
## äußeren Rings fehlen, nur ab Radius 2; so entstehen kleinere Bretter zwischen den Radien, z. B. „Klein“ = 13).
static func land_count(r: int, trim := false) -> int:
	return 3 * r * (r + 1) + 1 - (6 if trim and r >= 2 else 0)


## Eckfeld des Sechsecks: auf einer der drei Achsen durch die Mitte.
static func is_corner_cell(c: Vector2i) -> bool:
	return hex_distance(c) > 0 and (c.x == 0 or c.y == 0 or c.x + c.y == 0)


## [Landkoordinaten, Meerkoordinaten] in fester Reihenfolge (gleich für Erzeugen und Spielstand laden).
## Meer: jedes Nicht-Landfeld im Umkreis, das ein Landfeld berührt (bei vollem Sechseck genau der Ring r + 1).
static func coords(radius: int, trim := false) -> Array:
	var land: Array[Vector2i] = []
	var sea: Array[Vector2i] = []
	var cut := trim and radius >= 2
	for q in range(-radius - 1, radius + 2):
		for r in range(-radius - 1, radius + 2):
			var c := Vector2i(q, r)
			var d := hex_distance(c)
			if d > radius + 1:
				continue
			if d <= radius and not (cut and d == radius and is_corner_cell(c)):
				land.append(c)
			elif d == radius + 1 or cut:
				sea.append(c)
	if cut:
		# Nur Meerfelder, die ein Landfeld berühren (Ring um die gekappte Insel).
		var keep: Array[Vector2i] = []
		for c in sea:
			for dir in DIRS:
				if land.has(c + dir):
					keep.append(c)
					break
		sea = keep
	return [land, sea]


## Küstenkanten (Landfeld grenzt an Nicht-Land) einer Landfeldliste.
static func coast_edge_count(land: Array) -> int:
	var n := 0
	for c in land:
		for dir in DIRS:
			if not land.has(c + dir):
				n += 1
	return n


static func harbor_count(cfg: Dictionary) -> int:
	return int(cfg.get("harbors_generic", 4)) + Res.COUNT * int(cfg.get("harbors_per_resource", 1))


## Prüft eine (aufgelöste) Brettkonfiguration. Leerer Text = in Ordnung, sonst die Fehlermeldung.
static func validate_config(cfg: Dictionary) -> String:
	if cfg.has("error"):
		return str(cfg.error)
	var r := int(cfg.get("radius", -1))
	if r < 1:
		return "Brett: radius muss mindestens 1 sein"
	var terrain: Dictionary = cfg.get("terrain", {})
	var total := 0
	for t in terrain:
		if t != "desert" and not Res.TERRAIN_RES.has(t):
			return "Brett: unbekannte Landschaft '%s'" % t
		if int(terrain[t]) < 0:
			return "Brett: negative Anzahl für '%s'" % t
		total += int(terrain[t])
	var trim := bool(cfg.get("trim", false))
	if total != land_count(r, trim):
		return "Brett: %d Landschaften für %d Landfelder (radius %d)" % [total, land_count(r, trim), r]
	for k in ["harbors_generic", "harbors_per_resource"]:
		if int(cfg.get(k, 0)) < 0:
			return "Brett: %s darf nicht negativ sein" % k
	var coast := coast_edge_count(coords(r, trim)[0])
	var h := harbor_count(cfg)
	if h > coast / 2:
		return "Brett: %d Häfen passen nicht an %d Küstenkanten" % [h, coast]
	return ""


## Zahlenchips für count produzierende Felder: 2..12 ohne 7, 2 und 12 je einmal (ab EDGE_NUMBERS_FROM),
## die übrigen reihum nach NUMBER_ORDER, also gleichmäßig verteilt.
static func number_pool(count: int) -> Array:
	var out: Array = []
	if count >= EDGE_NUMBERS_FROM:
		out.append_array([2, 12])
	var order: Array[int] = NUMBER_ORDER if count >= EDGE_NUMBERS_FROM else SMALL_NUMBER_ORDER
	var i := 0
	while out.size() < count:
		out.append(order[i % order.size()])
		i += 1
	return out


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


## Erzeugt die Insel. cfg ist der Abschnitt "board" (mit oder ohne Presets).
## Passt die Konfiguration nicht (z. B. Landschaften ≠ Landfelder), bleibt das Brett leer und es gibt
## einen Fehler mit Meldung statt einer stillen Fehlbelegung. Rückgabe: leer = in Ordnung.
func generate(board_cfg: Dictionary, trade_cfg: Dictionary, rng: RandomNumberGenerator) -> String:
	hexes.clear()
	hex_at.clear()
	vertices.clear()
	edges.clear()
	harbors.clear()
	desert_hex = -1
	desert_hexes.clear()
	var cfg := resolve_config(board_cfg)
	var err := validate_config(cfg)
	if err != "":
		push_error(err)
		return err
	radius = int(cfg.radius)
	trim = bool(cfg.get("trim", false)) and radius >= 2
	_min_pip_share = float(board_cfg.get("min_resource_pip_share", MIN_RESOURCE_PIP_SHARE))

	var both := coords(radius, trim)
	var land_coords: Array[Vector2i] = both[0]
	var sea_coords: Array[Vector2i] = both[1]

	var terrains: Array = []
	var terrain_cfg: Dictionary = cfg.get("terrain", {})
	for t in terrain_cfg:
		for n in int(terrain_cfg[t]):
			terrains.append(t)
	shuffle(terrains, rng)
	_spread_terrain(land_coords, terrains, rng)

	for i in land_coords.size():
		var c := land_coords[i]
		hex_at[c] = hexes.size()
		hexes.append({"coord": c, "pos": hex_center(c), "terrain": terrains[i], "number": 0, "land": true, "vertices": []})
		if terrains[i] == "desert":
			desert_hexes.append(hexes.size() - 1)
	for c in sea_coords:
		hex_at[c] = hexes.size()
		hexes.append({"coord": c, "pos": hex_center(c), "terrain": "sea", "number": 0, "land": false, "vertices": []})
	if not desert_hexes.is_empty():
		desert_hex = desert_hexes[rng.randi_range(0, desert_hexes.size() - 1)]

	_assign_numbers(rng)
	_build_topology()
	err = _place_harbors(cfg, trade_cfg, rng)
	if err != "":
		push_error(err)
	return err


## Fairness-Wert der aktuellen Zahlen: kleinster Anteil eines Rohstoffs an den durchschnittlichen Pips
## (vorhandene Rohstoffe); 0, wenn ein Rohstoff nur auf 2/3/11/12 liegt (nie mehr als 2 Pips je Feld).
func fairness() -> float:
	var sums := {}
	var best_pips := {}
	for h in hexes:
		if h.land and Res.TERRAIN_RES.has(h.terrain):
			var r: int = Res.TERRAIN_RES[h.terrain]
			sums[r] = int(sums.get(r, 0)) + pips(int(h.number))
			best_pips[r] = maxi(int(best_pips.get(r, 0)), pips(int(h.number)))
	if sums.is_empty():
		return 1.0
	for r in best_pips:
		if best_pips[r] <= 2:
			return 0.0
	var mean := 0.0
	for r in sums:
		mean += sums[r]
	mean /= sums.size()
	var low := INF
	for r in sums:
		low = minf(low, sums[r] / mean)
	return low


## Zahlen auf alle produzierenden Landfelder; 6 und 8 nie nebeneinander.
## Erst die heißen Zahlen (6, 8) auf Felder ohne heißen Nachbarn, danach der Rest zufällig.
## Neu gewürfelt (gleicher Zufallsstrom, also Seed-deterministisch), bis jeder Rohstoff genug Pips hat
## und keiner nur auf 2/3/11/12 liegt; klappt das nie, bleibt die fairste gefundene Verteilung.
func _assign_numbers(rng: RandomNumberGenerator) -> void:
	var producing: Array[int] = []
	for i in hexes.size():
		if hexes[i].land and Res.TERRAIN_RES.has(hexes[i].terrain):
			producing.append(i)
	var hot: Array = []
	var cold: Array = []
	for n in number_pool(producing.size()):
		if n == 6 or n == 8:
			hot.append(n)
		else:
			cold.append(n)
	var attempts := maxi(FAIR_ATTEMPTS_PER_19, FAIR_ATTEMPTS_PER_19 * producing.size() / 18)
	var best: Array = []
	var best_score := -1.0
	for attempt in attempts:
		for i in producing:
			hexes[i].number = 0
		var order := producing.duplicate()
		shuffle(order, rng)
		var rest: Array[int] = []
		var placed := 0
		for i in order:
			if placed < hot.size() and not _has_hot_neighbor(i):
				hexes[i].number = hot[placed]
				placed += 1
			else:
				rest.append(i)
		if placed < hot.size():
			continue
		shuffle(cold, rng)
		for k in rest.size():
			hexes[rest[k]].number = cold[k]
		if not _separate_equal_numbers(rest, rng):
			continue
		var score := fairness()
		if score >= _min_pip_share:
			return
		if score > best_score:
			best_score = score
			best = producing.map(func(i): return hexes[i].number)
	if best.is_empty():
		push_error("Brett: 6 und 8 bzw. gleiche Zahlen lassen sich nicht getrennt verteilen")
		return
	for k in producing.size():
		hexes[producing[k]].number = best[k]


## Gleiche Zahlen nie nebeneinander: Felder mit einem gleichen Nachbarn tauschen ihre Zahl mit einem
## anderen Feld aus fields (nur kalte Zahlen), bis keins mehr übrig ist. Verbraucht nur dann Zufall,
## wenn es etwas zu tauschen gibt. false, wenn es nicht klappt (dann neuer Versuch).
func _separate_equal_numbers(fields: Array, rng: RandomNumberGenerator) -> bool:
	for round_no in 4 * fields.size():
		var bad := -1
		for i in fields:
			if _equal_neighbor(i):
				bad = i
				break
		if bad < 0:
			return true
		var start := rng.randi_range(0, fields.size() - 1)
		var swapped := false
		for k in fields.size():
			var j: int = fields[(start + k) % fields.size()]
			if j == bad or hexes[j].number == hexes[bad].number:
				continue
			var a: int = hexes[bad].number
			hexes[bad].number = hexes[j].number
			hexes[j].number = a
			if not _equal_neighbor(bad) and not _equal_neighbor(j):
				swapped = true
				break
			hexes[j].number = hexes[bad].number
			hexes[bad].number = a
		if not swapped:
			return false
	return not fields.any(func(i): return _equal_neighbor(i))


func _equal_neighbor(i: int) -> bool:
	var n: int = hexes[i].number
	if n == 0:
		return false
	for o in neighbors_of_hex(i):
		if hexes[o].number == n:
			return true
	return false


## Keine zwei gleichen Zahlen und keine zwei roten Zahlen (6, 8) nebeneinander (für Tests und Prüfungen).
func numbers_spread() -> bool:
	for i in hexes.size():
		if _equal_neighbor(i):
			return false
	return _hot_numbers_apart()


## Größte zusammenhängende Gruppe gleicher Landschaft (Rohstoffklumpen).
func largest_terrain_clump() -> int:
	var coords: Array = []
	var terr: Array = []
	for h in hexes:
		if h.land:
			coords.append(h.coord)
			terr.append(h.terrain)
	return _clump_sizes(coords, terr).max() if not coords.is_empty() else 0


## Je Feld die Größe seiner Gruppe gleicher Landschaft.
static func _clump_sizes(coords: Array, terrains: Array) -> Array:
	var index := {}
	for i in coords.size():
		index[coords[i]] = i
	var size: Array = []
	size.resize(coords.size())
	size.fill(0)
	for i in coords.size():
		if size[i] > 0:
			continue
		var group: Array = [i]
		var seen := {i: true}
		var k := 0
		while k < group.size():
			var c: Vector2i = coords[group[k]]
			k += 1
			for d in DIRS:
				var o = index.get(c + d, -1)
				if o >= 0 and not seen.has(o) and terrains[o] == terrains[i]:
					seen[o] = true
					group.append(o)
		for g in group:
			size[g] = group.size()
	return size


static func _clump_excess(coords: Array, terrains: Array) -> int:
	var out := 0
	for n in _clump_sizes(coords, terrains):
		out += maxi(0, int(n) - MAX_TERRAIN_CLUMP)
	return out


## Rohstoffklumpen auflösen: Ein Feld aus einer zu großen Gruppe tauscht die Landschaft mit einem anderen,
## wenn das die Klumpen verkleinert. Verbraucht nur Zufall, wenn ein Klumpen da ist.
static func _spread_terrain(coords: Array, terrains: Array, rng: RandomNumberGenerator) -> void:
	var excess := _clump_excess(coords, terrains)
	var guard := 0
	while excess > 0 and guard < 40 * coords.size():
		guard += 1
		var sizes := _clump_sizes(coords, terrains)
		var big: Array = []
		for i in coords.size():
			if sizes[i] > MAX_TERRAIN_CLUMP:
				big.append(i)
		var a: int = big[rng.randi_range(0, big.size() - 1)]
		var b := rng.randi_range(0, coords.size() - 1)
		if terrains[a] == terrains[b]:
			continue
		var t = terrains[a]
		terrains[a] = terrains[b]
		terrains[b] = t
		var after := _clump_excess(coords, terrains)
		if after <= excess:
			excess = after
		else:
			terrains[b] = terrains[a]
			terrains[a] = t


func _has_hot_neighbor(i: int) -> bool:
	for n in neighbors_of_hex(i):
		if hexes[n].number == 6 or hexes[n].number == 8:
			return true
	return false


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


## Häfen gleichmäßig rund um die Insel: n Zielwinkel im Abstand 360°/n (zufällig gedreht), je Ziel die
## nächstgelegene Küstenkante, die keine Ecke mit einem schon gesetzten Hafen teilt.
## So liegen nie zwei Häfen an benachbarten Kanten oder an derselben Ecke.
## Läuft das in eine Sackgasse (sehr enge Küste), folgen weitere Drehungen und zuletzt gleiche Abstände
## entlang der Küste. Rückgabe: leer = alle Häfen gesetzt, sonst die Fehlermeldung (nichts gesetzt).
func _place_harbors(cfg: Dictionary, trade_cfg: Dictionary, rng: RandomNumberGenerator) -> String:
	var coast: Array = []
	for ei in edges.size():
		if edges[ei].coastal:
			coast.append(ei)
	var kinds: Array = []
	for n in int(cfg.get("harbors_generic", 4)):
		kinds.append(-1)
	for r in Res.COUNT:
		for n in int(cfg.get("harbors_per_resource", 1)):
			kinds.append(r)
	if kinds.is_empty():
		return ""
	shuffle(kinds, rng)
	var count := kinds.size()
	var start := rng.randf() * TAU
	var chosen: Array = []
	for attempt in 24:
		chosen = _harbor_edges_by_angle(coast, count, start + attempt * TAU / (24.0 * count))
		if chosen.size() == count:
			break
	if chosen.size() != count:
		chosen = _harbor_edges_by_spacing(coast, count)
	if chosen.size() != count:
		return "Brett: %d Häfen passen nicht an die Küste" % count
	for k in count:
		var ei: int = chosen[k]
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
	return ""


## Je Zielwinkel die nächste freie Küstenkante. Liefert weniger als count Kanten bei einer Sackgasse.
func _harbor_edges_by_angle(coast: Array, count: int, start: float) -> Array:
	var used := {}
	var out: Array = []
	for k in count:
		var target := start + k * TAU / count
		var ei := -1
		var best := INF
		for c in coast:
			if used.has(edges[c].a) or used.has(edges[c].b):
				continue
			var diff := absf(angle_difference(edge_mid(c).angle(), target))
			if diff < best:
				best = diff
				ei = c
		if ei < 0:
			return out
		used[edges[ei].a] = true
		used[edges[ei].b] = true
		out.append(ei)
	return out


## Rückfallebene: Küstenkanten nach Winkel sortiert und in gleichen Abständen gewählt. Bei
## count ≤ Küste/2 liegt zwischen zwei Häfen immer mindestens eine freie Kante.
func _harbor_edges_by_spacing(coast: Array, count: int) -> Array:
	var sorted := coast.duplicate()
	sorted.sort_custom(func(x, y): return edge_mid(x).angle() < edge_mid(y).angle())
	var out: Array = []
	var used := {}
	for k in count:
		var ei: int = sorted[int(floor(k * sorted.size() / float(count)))]
		if used.has(edges[ei].a) or used.has(edges[ei].b):
			return []
		used[edges[ei].a] = true
		used[edges[ei].b] = true
		out.append(ei)
	return out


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
