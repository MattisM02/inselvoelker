extends RefCounted
## Aufbau NEU („Dorf“): Regelkern ohne Anzeige. Eine Lichtung im Wald, kein Wasser, kein Sechseckbrett.
## Insulaner holen Rohstoffe an Quellen (Baum, Fels, Lehmgrube, Wildkorn, später Acker und Pferch), tragen sie ins
## Lager und bauen frei gesetzte Gebäude. Alles läuft in festen Schritten und nur über cmd(), damit Computer,
## Spielstand und Leitung (Mitschrift wie im alten Aufbau) denselben Weg nehmen. Konzept: docs/aufbau_neu.md.

signal event(kind: String, data: Dictionary)

const Res = preload("res://scripts/core/res.gd")

const TICKS_PER_SECOND := 10
const CONFIG_PATH := "res://data/dorf.json"
## Abstand, ab dem ein Insulaner an Quelle, Baustelle oder Lager „da“ ist.
const REACH := 0.6
## Freier Streifen zwischen zwei Gebäuden.
const GAP := 0.5
## Höchster Höhenunterschied unter einem Gebäude.
const MAX_SLOPE := 0.9
## Zwölf feste Richtungen (Einheitsvektoren) für Warteplätze am Dorfplatz; ohne Winkelfunktionen im Schritt.
const RING: Array = [
	Vector2(1.0, 0.0), Vector2(0.866, 0.5), Vector2(0.5, 0.866), Vector2(0.0, 1.0), Vector2(-0.5, 0.866), Vector2(-0.866, 0.5),
	Vector2(-1.0, 0.0), Vector2(-0.866, -0.5), Vector2(-0.5, -0.866), Vector2(0.0, -1.0), Vector2(0.5, -0.866), Vector2(0.866, -0.5),
]

var cfg := {}
var seed_value := 0
var tick := 0
var phase := "run"
## Je Spieler: {"people": Volk, "res": [5 Zahlen], "start": Vector2}
var players: Array = []
## Quellen in der Landschaft: {"id", "kind", "x", "z", "left", "var"}; left 0 = abgeerntet (bleibt als Stumpf stehen).
var nodes: Array = []
## Gebäude: {"id", "type", "p", "x", "z", "rot", "done", "work", "queue", "train"}
var buildings: Array = []
var islanders: Array = []
var _next_b := 0
var _next_i := 0

# Gelände: Höhen an den Gitterpunkten, n × n, Mitte der Welt im Ursprung.
var grid_n := 0
var cell := 1.5
var half := 0.0
var play_r := 48.0
var _h := PackedFloat32Array()


static func load_config() -> Dictionary:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		push_error("dorf.json fehlt")
		return {}
	var doc = JSON.parse_string(f.get_as_text())
	return doc if doc is Dictionary else {}


# --- Aufbau der Welt --------------------------------------------------------------

func setup(config: Dictionary, people_ids: Array, world_seed: int) -> void:
	cfg = config
	seed_value = world_seed
	var m: Dictionary = cfg.map
	play_r = float(m.size) * 0.5
	var n := people_ids.size()
	for i in n:
		var at := Vector2.ZERO
		if n > 1:
			at = Vector2.from_angle(TAU * i / n + 0.6) * float(m.start_ring)
		players.append({"people": str(people_ids[i]), "res": Res.from_dict(cfg.start.res), "start": at})
	_build_ground()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_scatter(rng)
	for p in n:
		var s: Vector2 = players[p].start
		var b := _add_building("dorfplatz", p, s.x, s.y, 0, true)
		for k in int(cfg.start.islanders):
			_add_islander(p, b)


func _build_ground() -> void:
	var m: Dictionary = cfg.map
	cell = float(m.cell)
	half = play_r + float(m.border)
	grid_n = int(round(half * 2.0 / cell)) + 1
	_h.resize(grid_n * grid_n)
	for j in grid_n:
		for i in grid_n:
			_h[j * grid_n + i] = _gen_height(-half + i * cell, -half + j * cell)


func _hash(ix: int, iz: int) -> float:
	var v := (ix * 374761393 + iz * 668265263 + seed_value * 1442695041) & 0xFFFFFFFF
	v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
	v = v ^ (v >> 16)
	return float(v & 0xFFFF) / 65535.0


func _noise(x: float, z: float) -> float:
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(_hash(ix, iz), _hash(ix + 1, iz), fx), lerpf(_hash(ix, iz + 1), _hash(ix + 1, iz + 1), fx), fz)


## Sanfte Wellen in der Lichtung, flach um jeden Dorfplatz, zum Rand hin bewaldete Höhen (dort endet die Welt).
func _gen_height(x: float, z: float) -> float:
	var base := (_noise(x * 0.045, z * 0.045) - 0.5) * 3.0 + (_noise(x * 0.13 + 40.0, z * 0.13) - 0.5) * 0.8
	var flat := 1.0
	var clearing := float(cfg.map.clearing)
	for pl in players:
		flat = minf(flat, smoothstep(clearing * 0.45, clearing * 1.4, Vector2(x, z).distance_to(pl.start)))
	var d := sqrt(x * x + z * z)
	var rise := smoothstep(play_r * 0.86, half, d)
	var ridge := (_noise(x * 0.07 + 9.0, z * 0.07 + 3.0) - 0.3) * 7.0
	return 2.0 + base * (0.25 + 0.75 * flat) + rise * rise * (15.0 + ridge) + rise * 2.0


## Höhe des Bodens an einer Stelle (dieselben Dreiecke, die die Ansicht zeichnet).
func height(x: float, z: float) -> float:
	var gx := clampf((x + half) / cell, 0.0, grid_n - 1.001)
	var gz := clampf((z + half) / cell, 0.0, grid_n - 1.001)
	var i := int(gx)
	var j := int(gz)
	var fx := gx - i
	var fz := gz - j
	var h00 := _h[j * grid_n + i]
	var h10 := _h[j * grid_n + i + 1]
	var h01 := _h[(j + 1) * grid_n + i]
	var h11 := _h[(j + 1) * grid_n + i + 1]
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func grid_height(i: int, j: int) -> float:
	return _h[j * grid_n + i]


func _near_start(at: Vector2) -> float:
	var d := 1e9
	for pl in players:
		d = minf(d, at.distance_to(pl.start))
	return d


func _free_spot(at: Vector2, keep: float) -> bool:
	for nd in nodes:
		if at.distance_to(Vector2(nd.x, nd.z)) < keep + float(cfg.nodes[nd.kind].radius):
			return false
	return true


func _add_node(kind: String, at: Vector2, rng: RandomNumberGenerator) -> void:
	nodes.append({"id": nodes.size(), "kind": kind, "x": at.x, "z": at.y, "left": int(cfg.nodes[kind].amount), "var": rng.randi() % 1000})


## Verteilt die Quellen: jeder Dorfplatz bekommt Fels, Lehm und Wildkorn in Reichweite, der Rest liegt frei;
## Bäume stehen locker am Rand der Lichtung und dicht dahinter.
func _scatter(rng: RandomNumberGenerator) -> void:
	var m: Dictionary = cfg.map
	var clearing := float(m.clearing)
	for spec in [["rock", int(m.rocks), 1.05, 1.6], ["clay", int(m.clay), 0.8, 1.35], ["grain", int(m.grain), 0.45, 0.95]]:
		var kind: String = spec[0]
		var per: int = maxi(1, int(spec[1]) / maxi(1, players.size() * 3))
		for pl in players:
			var made := 0
			var tries := 0
			while made < per and tries < 200:
				tries += 1
				var at: Vector2 = pl.start + Vector2.from_angle(rng.randf() * TAU) * clearing * rng.randf_range(spec[2], spec[3])
				if at.length() < play_r - 4.0 and _free_spot(at, 2.6) and _near_start(at) > clearing * float(spec[2]) * 0.9:
					_add_node(kind, at, rng)
					made += 1
		var rest: int = int(spec[1]) - per * players.size()
		var guard := 0
		while rest > 0 and guard < 400:
			guard += 1
			var at2 := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r - 5.0)
			if _near_start(at2) > clearing * 0.9 and _free_spot(at2, 3.0):
				_add_node(kind, at2, rng)
				rest -= 1
	var want := int(m.trees)
	var tries2 := 0
	var trees: Array = []
	while trees.size() < want and tries2 < want * 30:
		tries2 += 1
		var at3 := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (play_r + 2.0)
		var dn := _near_start(at3)
		# Dichte: nichts im Dorfkern, lichte Haine am Rand der Lichtung, dichter Wald dahinter.
		var grove := _noise(at3.x * 0.09 + 70.0, at3.y * 0.09 + 20.0)
		var chance := smoothstep(clearing * 0.7, clearing * 2.1, dn) * 0.85 + (0.35 if grove > 0.62 and dn > clearing * 0.62 else 0.0)
		if rng.randf() > chance:
			continue
		var ok := _free_spot(at3, 1.6)
		if ok:
			for t in trees:
				if at3.distance_to(t) < 1.7:
					ok = false
					break
		if ok:
			trees.append(at3)
	for t in trees:
		_add_node("tree", t, rng)


# --- Abfragen ---------------------------------------------------------------------

func building(id: int) -> Dictionary:
	for b in buildings:
		if int(b.id) == id:
			return b
	return {}


func btype(b: Dictionary) -> Dictionary:
	return cfg.buildings[b.type]


func cost_of(type: String) -> Array:
	return Res.from_dict(cfg.buildings[type].get("cost", {}))


func islander_cost() -> Array:
	return Res.from_dict(cfg.islander.cost)


func pop(p: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.p) == p:
			n += 1
	for b in buildings:
		if int(b.p) == p:
			n += int(b.queue)
	return n


func beds(p: int) -> int:
	var n := 0
	for b in buildings:
		if int(b.p) == p and bool(b.done):
			n += int(btype(b).get("beds", 0))
	return n


func idle_count(p: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.p) == p and str(isl.task) == "idle":
			n += 1
	return n


## Ziel eines Insulaners: Quelle in der Landschaft ("n") oder Gebäude ("b").
func target_pos(tk: String, t: int) -> Vector2:
	if tk == "n":
		return Vector2(nodes[t].x, nodes[t].z)
	var b := building(t)
	return Vector2(b.x, b.z) if not b.is_empty() else Vector2.ZERO


func target_radius(tk: String, t: int) -> float:
	if tk == "n":
		return float(cfg.nodes[nodes[t].kind].radius)
	var b := building(t)
	return float(btype(b).radius) if not b.is_empty() else 0.0


## Liefert die Quelle noch etwas? (Gebäude: fertig gebauter Acker oder Pferch.)
func source_alive(tk: String, t: int) -> bool:
	if t < 0:
		return false
	if tk == "n":
		return t < nodes.size() and int(nodes[t].left) > 0
	var b := building(t)
	return not b.is_empty() and bool(b.done) and btype(b).has("res")


func source_spec(tk: String, t: int) -> Dictionary:
	return cfg.nodes[nodes[t].kind] if tk == "n" else btype(building(t))


func workers_at(tk: String, t: int, p := -1) -> int:
	var n := 0
	for isl in islanders:
		if str(isl.task) != "idle" and str(isl.tk) == tk and int(isl.t) == t and not bool(isl.quit) and (p < 0 or int(isl.p) == p):
			n += 1
	return n


func slots_at(tk: String, t: int) -> int:
	if tk == "n":
		return int(cfg.nodes[nodes[t].kind].slots)
	var b := building(t)
	if b.is_empty():
		return 0
	return 3 if not bool(b.done) else int(btype(b).get("slots", 0))


## Warum ein Gebäude hier nicht stehen kann: "" = geht, sonst "cost", "edge", "steep", "blocked" (Gebäude),
## "tree" (Baum, Fels, Grube im Weg).
func why_not_place(p: int, type: String, x: float, z: float, check_cost := true) -> String:
	if not cfg.buildings.has(type) or type == "dorfplatz":
		return "blocked"
	var r := float(cfg.buildings[type].radius)
	if sqrt(x * x + z * z) > play_r - r - 2.0:
		return "edge"
	for b in buildings:
		if Vector2(x, z).distance_to(Vector2(b.x, b.z)) < r + float(btype(b).radius) + GAP:
			return "blocked"
	for nd in nodes:
		if int(nd.left) > 0 and Vector2(x, z).distance_to(Vector2(nd.x, nd.z)) < r + float(cfg.nodes[nd.kind].radius) * 0.6:
			return "tree"
	var lo := 1e9
	var hi := -1e9
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var hgt := height(x + o.x, z + o.y)
		lo = minf(lo, hgt)
		hi = maxf(hi, hgt)
	if hi - lo > MAX_SLOPE:
		return "steep"
	if check_cost and not Res.covers(players[p].res, cost_of(type)):
		return "cost"
	return ""


func why_not(p: int, name: String, args: Array) -> String:
	if phase != "run" or p < 0 or p >= players.size():
		return "phase"
	match name:
		"send":
			if args.size() != 2 or not (args[0] is String) or not (args[1] is float or args[1] is int):
				return "args"
			var tk: String = args[0]
			var t := int(args[1])
			if tk == "n":
				if t < 0 or t >= nodes.size() or int(nodes[t].left) <= 0:
					return "gone"
			elif tk == "b":
				var b := building(t)
				if b.is_empty() or int(b.p) != p or (bool(b.done) and not btype(b).has("res")):
					return "nothing"
			else:
				return "args"
			if workers_at(tk, t) >= slots_at(tk, t):
				return "full"
			if idle_count(p) == 0:
				return "none_idle"
		"recall":
			if args.size() != 2 or not (args[0] is String) or not (args[1] is float or args[1] is int):
				return "args"
			if workers_at(str(args[0]), int(args[1]), p) == 0:
				return "nothing"
		"build":
			if args.size() != 4 or not (args[0] is String):
				return "args"
			for k in [1, 2, 3]:
				if not (args[k] is float or args[k] is int):
					return "args"
			return why_not_place(p, str(args[0]), float(args[1]), float(args[2]))
		"train":
			if not Res.covers(players[p].res, islander_cost()):
				return "cost"
			if pop(p) >= beds(p):
				return "beds"
		"cancel":
			if args.size() != 1 or not (args[0] is float or args[0] is int):
				return "args"
			var site := building(int(args[0]))
			if site.is_empty() or int(site.p) != p or bool(site.done):
				return "nothing"
		_:
			return "args"
	return ""


# --- Befehle ----------------------------------------------------------------------

func cmd(p: int, name: String, args: Array) -> bool:
	if why_not(p, name, args) != "":
		return false
	match name:
		"send":
			_send(p, str(args[0]), int(args[1]))
		"recall":
			_recall(p, str(args[0]), int(args[1]))
		"build":
			_pay(p, cost_of(str(args[0])))
			var b := _add_building(str(args[0]), p, float(args[1]), float(args[2]), posmod(int(args[3]), 8), false)
			event.emit("placed", {"b": int(b.id), "p": p})
			if idle_count(p) > 0:
				_send(p, "b", int(b.id))
		"train":
			_pay(p, islander_cost())
			var hall := _hall(p)
			if int(hall.queue) == 0:
				hall.train = int(cfg.islander.train_ticks)
			hall.queue = int(hall.queue) + 1
		"cancel":
			var site := building(int(args[0]))
			var back := cost_of(str(site.type))
			for r in Res.COUNT:
				players[p].res[r] = int(players[p].res[r]) + int(back[r])
			for isl in islanders:
				if str(isl.tk) == "b" and int(isl.t) == int(site.id):
					_idle(isl)
			buildings.erase(site)
			event.emit("canceled", {"b": int(site.id), "p": p})
	return true


func _pay(p: int, cost: Array) -> void:
	for r in Res.COUNT:
		players[p].res[r] = int(players[p].res[r]) - int(cost[r])


func _hall(p: int) -> Dictionary:
	for b in buildings:
		if int(b.p) == p and str(b.type) == "dorfplatz":
			return b
	return {}


func _add_building(type: String, p: int, x: float, z: float, rot: int, done: bool) -> Dictionary:
	var b := {"id": _next_b, "type": type, "p": p, "x": x, "z": z, "rot": rot, "done": done,
		"work": 0 if done else int(cfg.buildings[type].work), "queue": 0, "train": 0}
	_next_b += 1
	buildings.append(b)
	return b


func _add_islander(p: int, hall: Dictionary) -> Dictionary:
	var k := _next_i
	var spot := _wait_spot(hall, k)
	var isl := {"id": k, "p": p, "x": spot.x, "z": spot.y, "task": "idle", "tk": "", "t": -1, "st": "idle",
		"res": -1, "n": 0, "w": 0, "quit": false, "hx": spot.x, "hz": spot.y}
	_next_i += 1
	islanders.append(isl)
	return isl


func _wait_spot(hall: Dictionary, k: int) -> Vector2:
	var r := float(btype(hall).radius) + 1.3 + 1.1 * float((k / RING.size()) % 3)
	return Vector2(hall.x, hall.z) + (RING[k % RING.size()] as Vector2) * r


func _idle(isl: Dictionary) -> void:
	isl.task = "idle"
	isl.st = "idle"
	isl.tk = ""
	isl.t = -1
	isl.w = 0
	isl.quit = false


## Der nächste freie Insulaner des Spielers geht zum Ziel (Quelle: ernten, Baustelle: bauen).
func _send(p: int, tk: String, t: int) -> void:
	var at := target_pos(tk, t)
	var best := {}
	var best_d := 1e9
	for isl in islanders:
		if int(isl.p) == p and str(isl.task) == "idle":
			var d := at.distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = isl
	if best.is_empty():
		return
	best.task = "gather" if source_alive(tk, t) else "build"
	best.tk = tk
	best.t = t
	best.st = "go"
	best.w = 0
	best.quit = false
	event.emit("sent", {"isl": int(best.id), "p": p})


func _recall(p: int, tk: String, t: int) -> void:
	for i in range(islanders.size() - 1, -1, -1):
		var isl: Dictionary = islanders[i]
		if int(isl.p) == p and str(isl.task) != "idle" and str(isl.tk) == tk and int(isl.t) == t and not bool(isl.quit):
			if int(isl.n) > 0:
				# Was er trägt, bringt er noch ins Lager.
				isl.quit = true
				isl.st = "back"
			else:
				_idle(isl)
			event.emit("recalled", {"isl": int(isl.id), "p": p})
			return


# --- Zeit -------------------------------------------------------------------------

func step() -> void:
	if phase != "run":
		return
	tick += 1
	for b in buildings:
		if int(b.queue) > 0:
			b.train = int(b.train) - 1
			if int(b.train) <= 0:
				b.queue = int(b.queue) - 1
				b.train = int(cfg.islander.train_ticks) if int(b.queue) > 0 else 0
				var isl := _add_islander(int(b.p), b)
				isl.x = float(b.x)
				isl.z = float(b.z) + float(btype(b).radius) * 0.9
				event.emit("born", {"isl": int(isl.id), "p": int(b.p)})
	for isl in islanders:
		_step_islander(isl)


func _step_islander(isl: Dictionary) -> void:
	match str(isl.task):
		"idle":
			_move(isl, Vector2(isl.hx, isl.hz), -1)
		"gather":
			_gather(isl)
		"build":
			var b := building(int(isl.t))
			if b.is_empty() or bool(b.done):
				_after_build(isl)
				return
			if _move(isl, Vector2(b.x, b.z), int(b.id)) <= float(btype(b).radius) + REACH:
				isl.st = "work"
				b.work = int(b.work) - 1
				if int(b.work) <= 0:
					b.done = true
					event.emit("built", {"b": int(b.id), "p": int(b.p)})
					_after_build(isl)
			else:
				isl.st = "go"


## Nach dem Bauen: Acker und Pferch bewirtschaftet der Erbauer gleich selbst, sonst zur nächsten eigenen Baustelle.
func _after_build(isl: Dictionary) -> void:
	var was := building(int(isl.t))
	if not was.is_empty() and source_alive("b", int(was.id)) and workers_at("b", int(was.id)) <= slots_at("b", int(was.id)):
		isl.task = "gather"
		isl.st = "go"
		isl.w = 0
		return
	var best := {}
	var best_d := 1e9
	for b in buildings:
		if int(b.p) == int(isl.p) and not bool(b.done) and workers_at("b", int(b.id)) < slots_at("b", int(b.id)):
			var d := Vector2(b.x, b.z).distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = b
	if best.is_empty():
		_idle(isl)
	else:
		isl.task = "build"
		isl.t = int(best.id)
		isl.st = "go"


func _gather(isl: Dictionary) -> void:
	var tk := str(isl.tk)
	var t := int(isl.t)
	match str(isl.st):
		"go":
			if not source_alive(tk, t):
				_retarget(isl)
				return
			if _move(isl, target_pos(tk, t), t if tk == "b" else -1) <= target_radius(tk, t) + REACH:
				isl.st = "work"
				isl.w = 0
		"work":
			if not source_alive(tk, t):
				_retarget(isl)
				return
			isl.w = int(isl.w) + 1
			var spec := source_spec(tk, t)
			if int(isl.w) >= int(spec.ticks):
				isl.w = 0
				isl.res = Res.KEYS.find(str(spec.res))
				isl.n = int(isl.n) + 1
				if tk == "n":
					nodes[t].left = int(nodes[t].left) - 1
					if int(nodes[t].left) <= 0:
						event.emit("gone", {"node": t})
				if int(isl.n) >= int(cfg.islander.carry) or not source_alive(tk, t):
					isl.st = "back"
		"back":
			var store := _nearest_store(isl)
			if store.is_empty():
				return
			if _move(isl, Vector2(store.x, store.z), int(store.id)) <= float(btype(store).radius) + REACH:
				var p := int(isl.p)
				if int(isl.n) > 0:
					players[p].res[int(isl.res)] = int(players[p].res[int(isl.res)]) + int(isl.n)
					event.emit("stored", {"p": p, "res": int(isl.res), "n": int(isl.n), "x": float(isl.x), "z": float(isl.z)})
				isl.n = 0
				isl.res = -1
				if bool(isl.quit):
					_idle(isl)
				elif source_alive(tk, t):
					isl.st = "go"
				else:
					_retarget(isl)


## Quelle erschöpft: zur nächsten gleichen Quelle in der Nähe, sonst (nach dem Abliefern) frei.
func _retarget(isl: Dictionary) -> void:
	var found := -1
	if str(isl.tk) == "n" and int(isl.t) >= 0:
		var old: Dictionary = nodes[int(isl.t)]
		var at := Vector2(old.x, old.z)
		var best_d := float(cfg.islander.seek)
		for nd in nodes:
			if str(nd.kind) == str(old.kind) and int(nd.left) > 0 and workers_at("n", int(nd.id)) < slots_at("n", int(nd.id)):
				var d := at.distance_to(Vector2(nd.x, nd.z))
				if d < best_d:
					best_d = d
					found = int(nd.id)
	if found >= 0:
		isl.t = found
		isl.w = 0
		isl.st = "back" if int(isl.n) >= int(cfg.islander.carry) else "go"
	elif int(isl.n) > 0:
		isl.quit = true
		isl.st = "back"
	else:
		_idle(isl)


func _nearest_store(isl: Dictionary) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for b in buildings:
		if int(b.p) == int(isl.p) and bool(b.done) and bool(btype(b).get("store", false)):
			var d := Vector2(b.x, b.z).distance_to(Vector2(isl.x, isl.z))
			if d < best_d:
				best_d = d
				best = b
	return best


## Ein Schritt auf das Ziel zu, um Gebäude herum (außer dem Zielgebäude). Gibt den Abstand zum Ziel zurück.
func _move(isl: Dictionary, to: Vector2, skip: int) -> float:
	var at := Vector2(isl.x, isl.z)
	var d := at.distance_to(to)
	if d < 0.05:
		return d
	var pace := minf(float(cfg.islander.speed) / TICKS_PER_SECOND, d)
	var dir := (to - at) / d
	at += dir * pace
	for b in buildings:
		if int(b.id) == skip:
			continue
		var c := Vector2(b.x, b.z)
		var r := float(btype(b).radius) * 0.9
		var off := at - c
		var ln := off.length()
		if ln < r:
			if ln < 0.001:
				off = Vector2(dir.y, -dir.x)
				ln = 1.0
			# Am Rand entlang weiter: radial hinaus und ein Stück quer zur Laufrichtung.
			var side := Vector2(-off.y, off.x) / ln
			if side.dot(dir) < 0.0:
				side = -side
			at = c + off / ln * r + side * pace * 0.6
	isl.x = at.x
	isl.z = at.y
	return at.distance_to(to)


# --- Stand ------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var ps: Array = []
	for pl in players:
		ps.append({"people": pl.people, "res": (pl.res as Array).duplicate(), "sx": pl.start.x, "sz": pl.start.y})
	return {"v": 1, "seed": seed_value, "tick": tick, "phase": phase, "players": ps, "nodes": nodes.duplicate(true),
		"buildings": buildings.duplicate(true), "islanders": islanders.duplicate(true), "next_b": _next_b, "next_i": _next_i}


## Baut eine Partie aus einem Stand (Spielstand, Anfangsstand für Gäste). false, wenn der Stand nicht passt.
func from_dict(config: Dictionary, d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1 or not (d.get("players") is Array) or (d.players as Array).is_empty():
		return false
	for key in ["nodes", "buildings", "islanders"]:
		if not (d.get(key) is Array):
			return false
	cfg = config
	seed_value = int(d.get("seed", 0))
	tick = int(d.get("tick", 0))
	phase = str(d.get("phase", "run"))
	play_r = float(cfg.map.size) * 0.5
	players = []
	for pl in d.players:
		var res: Array = []
		for r in Res.COUNT:
			res.append(int(pl.res[r]))
		players.append({"people": str(pl.people), "res": res, "start": Vector2(float(pl.sx), float(pl.sz))})
	nodes = []
	for nd in d.nodes:
		if not cfg.nodes.has(str(nd.kind)):
			return false
		nodes.append({"id": nodes.size(), "kind": str(nd.kind), "x": float(nd.x), "z": float(nd.z), "left": int(nd.left), "var": int(nd["var"])})
	buildings = []
	for b in d.buildings:
		if not cfg.buildings.has(str(b.type)) or int(b.p) < 0 or int(b.p) >= players.size():
			return false
		buildings.append({"id": int(b.id), "type": str(b.type), "p": int(b.p), "x": float(b.x), "z": float(b.z), "rot": int(b.rot),
			"done": bool(b.done), "work": int(b.work), "queue": int(b.queue), "train": int(b.train)})
	islanders = []
	for i in d.islanders:
		if int(i.p) < 0 or int(i.p) >= players.size() or not (str(i.task) in ["idle", "gather", "build"]):
			return false
		var t := int(i.t)
		if str(i.tk) == "n" and (t < -1 or t >= nodes.size()):
			return false
		islanders.append({"id": int(i.id), "p": int(i.p), "x": float(i.x), "z": float(i.z), "task": str(i.task), "tk": str(i.tk),
			"t": t, "st": str(i.st), "res": clampi(int(i.res), -1, Res.COUNT - 1), "n": int(i.n), "w": int(i.w),
			"quit": bool(i.quit), "hx": float(i.hx), "hz": float(i.hz)})
	_next_b = int(d.get("next_b", buildings.size()))
	_next_i = int(d.get("next_i", islanders.size()))
	_build_ground()
	return true
