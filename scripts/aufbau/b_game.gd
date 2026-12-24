extends RefCounted
## Aufbau (dritter Modus, Vorschau): Regelkern ohne Anzeige.
## Dasselbe Brett wie klassisch, aber niemand würfelt: Insulaner gehen aufs Feld und tragen Rohstoffe heim,
## alle bauen gleichzeitig. Die Zeit läuft in festen Schritten (TICKS_PER_SECOND), jeder Befehl gilt sofort;
## dadurch ist eine Partie wiederholbar und als Stand speicherbar (snapshot/restore).
## Die Brett-Ansicht (scripts/view/board_view.gd) liest board, roads, buildings, storm_hex und players direkt.

signal event(kind: String, data: Dictionary)

const Res = preload("res://scripts/core/res.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")
const Game = preload("res://scripts/core/game.gd")

const TICKS_PER_SECOND := 5
## Fassung der Regeln im Spielstand (b_save.gd): hochzählen, wenn ein alter Stand nicht mehr passt.
const SAVE_VERSION := 2
const CONFIG_PATH := "res://data/aufbau.json"
## Ergiebigkeit eines Felds: die Punkte unter der Zahl.
const PIPS := {2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 8: 5, 9: 4, 10: 3, 11: 2, 12: 1}
const KINDS: Array[String] = ["road", "settlement", "city", "landmark"]
## Wie weit ein Insulaner ins Feld hineingeht (0 = Feldmitte, 1 = bleibt an der Ecke).
const FIELD_SPOT := 0.6

var cfg := {}
var acfg := {}
var rng := RandomNumberGenerator.new()
var board := HexBoard.new()
var players: Array = []
var buildings := {}  # Ecke -> {player, city}
var roads := {}  # Kante -> Spieler
var storm_hex := -1
## "setup" (Startplätze reihum), "run", "over".
var phase := "setup"
var tick := 0
var winner := -1
var setup_order: Array = []
var setup_step := 0
## Insulaner: {id, player, home, job ("harvest", "idle", "guard"), hex, manual, act, t, dur, x0, y0, x1, y1, carry, site}
## act: "out", "work", "back" (Ernte), "to_site", "build", "home" (Baustelle bzw. Heimweg), "idle", "guard".
var islanders: Array = []
## Baustellen: {id, kind, at, player, worker (Insulaner-Id oder -1), progress, need}
var sites: Array = []
var next_id := 1
## Vorhersage: Nachbarfelder des Sturms in der Reihenfolge, in der er sie versucht (leer = keine Vorhersage).
var storm_plan: Array = []
var storm_move_tick := 0
var longest_road_holder := -1
var guard_holder := -1
var landmarks := {}  # Spieler -> Ecke
## Je Spieler: {charge (Tage), market_until, market_left, shaft_until, free_road, harvested}
var px: Array = []
## Mitschrift für die Leitung (null = aus): je ausgeführtem Befehl ["c", Name, Angaben, Zufall], je Zeitschritt
## ["s", Zufall]. Wer dieselbe Mitschrift auf demselben Stand nachspielt (play), hat danach denselben Stand,
## ohne den Zufall des Hosts zu kennen (scripts/net/net_aufbau.gd).
var journal = null
## Nachgespielte Partie (Gast): Der Zufall kommt aus der Mitschrift (feed), nie aus rng.
var replica := false
var feed: Array = []
## Nachgespielt und nicht mehr gleich dem Host (Zufall fehlt, Befehl schlägt fehl, Prüfsumme anders).
var desync := false
var _drawn: Array = []


static func load_aufbau(path := CONFIG_PATH) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Konfiguration fehlt: " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## Neue Partie. config = Game.load_config(), aufbau = load_aufbau(); people_ids in Sitzreihenfolge.
func setup(config: Dictionary, aufbau: Dictionary, people_ids: Array, seed_value: int, start := -1) -> void:
	cfg = config
	acfg = aufbau
	rng.seed = seed_value
	board.generate(cfg.get("board", {}), cfg.get("trade", {}), rng)
	_seat(people_ids)
	var first := start if start >= 0 else rng.randi_range(0, players.size() - 1)
	setup_order.clear()
	for k in players.size():
		setup_order.append((first + k) % players.size())
	for k in range(players.size() - 1, -1, -1):
		setup_order.append((first + k) % players.size())


## Partie auf einem fertigen Brett (board ist schon gesetzt, z. B. aus einem Spielstand oder vom Host): Danach
## restore() mit dem Stand. Hier fällt kein Zufall.
func setup_on_board(config: Dictionary, aufbau: Dictionary, people_ids: Array) -> void:
	cfg = config
	acfg = aufbau
	_seat(people_ids)
	setup_order.clear()


func _seat(people_ids: Array) -> void:
	storm_hex = board.desert_hex
	players.clear()
	px.clear()
	var pieces: Dictionary = cfg.get("pieces", {})
	for i in people_ids.size():
		var p := PlayerState.new()
		p.index = i
		p.people_id = people_ids[i]
		p.people = Game.people_for(cfg, people_ids[i], people_ids.size(), {"name": "Spieler %d" % (i + 1)})
		p.roads_left = int(pieces.get("road", 15))
		p.settlements_left = int(pieces.get("settlement", 5))
		p.cities_left = int(pieces.get("city", 4))
		players.append(p)
		px.append({"charge": 0, "market_until": 0, "market_left": 0, "shaft_until": 0, "free_road": false, "harvested": 0,
			"offer_give": -1, "offer_get": -1, "offer_until": 0})
	setup_step = 0
	phase = "setup"
	tick = 0
	winner = -1
	buildings.clear()
	roads.clear()
	islanders.clear()
	sites.clear()
	landmarks.clear()
	storm_plan.clear()
	longest_road_holder = -1
	guard_holder = -1
	next_id = 1


# --- Hilfen ------------------------------------------------------------------

func _ok() -> Dictionary:
	return {"ok": true, "error": ""}


func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


func _emit(kind: String, data := {}) -> void:
	event.emit(kind, data)


## Zufallszahl 0 … n-1. Der Host schreibt sie mit, die nachgespielte Partie nimmt die mitgeschriebene.
func _rand(n: int) -> int:
	if replica:
		if feed.is_empty():
			desync = true
			return 0
		return clampi(int(feed.pop_front()), 0, maxi(0, n - 1))
	var v := rng.randi_range(0, n - 1)
	if journal != null:
		_drawn.append(v)
	return v


func _take_drawn() -> Array:
	var out := _drawn
	_drawn = []
	return out


## Befehl ausgeführt: in die Mitschrift (args ohne den Spieler p).
func _did(p: int, a: String, args: Array) -> Dictionary:
	if journal != null:
		journal.append(["c", p, a, args, _take_drawn()])
	return _ok()


func ticks(seconds: float) -> int:
	return maxi(1, roundi(seconds * TICKS_PER_SECOND))


func ticks_per_day() -> int:
	return ticks(float(acfg.get("day_seconds", 40)))


## Tag 1, 2, … und Anteil des laufenden Tags (0..1).
func day() -> int:
	return 1 + tick / ticks_per_day()


func day_fraction() -> float:
	return float(tick % ticks_per_day()) / float(ticks_per_day())


func pips(hi: int) -> int:
	return int(PIPS.get(int(board.hexes[hi].number), 0))


func hex_res(hi: int) -> int:
	return int(Res.TERRAIN_RES.get(board.hexes[hi].terrain, -1))


func amod(p: int, key: String, default_value = null):
	return acfg.get("peoples", {}).get(players[p].people_id, {}).get(key, default_value)


func cooldown(p: int) -> int:
	return int(amod(p, "cooldown_days", 3))


func win_points() -> int:
	return int(cfg.get("win_points", 10))


## Baukosten wie klassisch (balance.json samt Volk), dazu "grow", "guard" und "landmark" aus aufbau.json.
func cost_of(p: int, kind: String, at := -1) -> Array:
	if acfg.get("costs", {}).has(kind):
		return Res.from_dict(acfg.costs[kind])
	var base: Dictionary = cfg.get("costs", {}).get(kind, {})
	var over: Dictionary = players[p].mod("costs", {})
	if over.has(kind):
		base = over[kind]
	var c := Res.from_dict(base)
	if kind == "settlement" and at >= 0 and not board.vertices[at].coastal:
		var extra = players[p].mod("inland_settlement_extra", null)
		if extra is Dictionary:
			c = Res.add(c, Res.from_dict(extra))
	if kind == "road" and bool(px[p].free_road):
		return Res.empty()
	return c


func can_afford(p: int, cost: Array) -> bool:
	return Res.covers(players[p].res, cost)


func _pay(p: int, cost: Array) -> void:
	for i in Res.COUNT:
		players[p].res[i] -= int(cost[i])


func islander(id: int):
	for isl in islanders:
		if int(isl.id) == id:
			return isl
	return null


func site_by_id(id: int):
	for s in sites:
		if int(s.id) == id:
			return s
	return null


func islanders_of(p: int) -> Array:
	return islanders.filter(func(isl): return int(isl.player) == p)


func guards_of(p: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.player) == p and isl.job == "guard":
			n += 1
	return n


func beds(v: int) -> int:
	if not buildings.has(v):
		return 0
	return int(acfg.get("beds", {}).get("city" if buildings[v].city else "settlement", 2))


func housed(v: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.home) == v:
			n += 1
	return n


func site_at(kind_group: String, at: int):
	for s in sites:
		if int(s.at) == at and (s.kind == "road") == (kind_group == "edge"):
			return s
	return null


func _pending(p: int, kind: String) -> int:
	var n := 0
	for s in sites:
		if int(s.player) == p and s.kind == kind:
			n += 1
	return n


func vertex_pos(v: int) -> Vector2:
	return board.vertices[v].pos


func site_pos(s: Dictionary) -> Vector2:
	return board.edge_mid(int(s.at)) if s.kind == "road" else vertex_pos(int(s.at))


## Arbeitsplatz eines Insulaners im Feld: zwischen Feldmitte und seiner Ecke.
func field_spot(hi: int, home: int) -> Vector2:
	var c: Vector2 = board.hexes[hi].pos
	return c.lerp(vertex_pos(home), FIELD_SPOT)


## Wo der Insulaner gerade ist (Brettkoordinaten).
func pos_of(isl: Dictionary) -> Vector2:
	var a := Vector2(float(isl.x0), float(isl.y0))
	var b := Vector2(float(isl.x1), float(isl.y1))
	if isl.act in ["out", "back", "to_site", "home"] and int(isl.dur) > 0:
		return a.lerp(b, clampf(float(isl.t) / float(isl.dur), 0.0, 1.0))
	return b


func _set_act(isl: Dictionary, act: String, from: Vector2, to: Vector2, dur: int) -> void:
	isl.act = act
	isl.t = 0
	isl.dur = maxi(1, dur)
	isl.x0 = snappedf(from.x, 0.001)
	isl.y0 = snappedf(from.y, 0.001)
	isl.x1 = snappedf(to.x, 0.001)
	isl.y1 = snappedf(to.y, 0.001)


func _walk_ticks(a: Vector2, b: Vector2) -> int:
	return maxi(1, roundi(a.distance_to(b) * float(acfg.get("walk_seconds", 4)) * TICKS_PER_SECOND))


## Dauer der Arbeit im Feld: eine ganze Runde (hin, ernten, heim) dauert Grundzeit ÷ Punkte.
func work_ticks(hi: int, home: int) -> int:
	var total := float(acfg.get("harvest_base_seconds", 150)) * TICKS_PER_SECOND / float(maxi(1, pips(hi)))
	var walk := _walk_ticks(vertex_pos(home), field_spot(hi, home))
	return maxi(TICKS_PER_SECOND, roundi(total) - 2 * walk)


# --- Punkte und Titel -----------------------------------------------------------

func vp(p: int) -> int:
	var n := 0
	for v in buildings:
		if int(buildings[v].player) == p:
			n += 2 if buildings[v].city else 1
	var bonus := int(cfg.get("bonus_points", 2))
	if longest_road_holder == p:
		n += bonus
	if guard_holder == p:
		n += bonus
	if landmarks.has(p):
		n += int(acfg.get("landmark_points", 2))
	return n


## Für die gemeinsamen Bausteine (Siegtafel, Brett-Ansicht) derselbe Name wie im klassischen Kern.
func total_vp(p: int) -> int:
	return vp(p)


func _check_win() -> void:
	if phase != "run":
		return
	var best := -1
	for p in players.size():
		if vp(p) >= win_points() and (best < 0 or vp(p) > vp(best)):
			best = p
	if best >= 0:
		winner = best
		phase = "over"
		_emit("win", {"player": best, "vp": vp(best)})


func _blocked_for(p: int, v: int) -> bool:
	return buildings.has(v) and int(buildings[v].player) != p


func road_length(p: int) -> int:
	var best := 0
	var starts := {}
	for ei in roads:
		if int(roads[ei]) == p:
			starts[board.edges[ei].a] = true
			starts[board.edges[ei].b] = true
	for v in starts:
		best = maxi(best, _dfs(p, v, {}))
	return best


func _dfs(p: int, v: int, used: Dictionary) -> int:
	var best := 0
	for ei in board.vertices[v].edges:
		if int(roads.get(ei, -1)) != p or used.has(ei):
			continue
		var o: int = board.other_end(ei, v)
		used[ei] = true
		var length := 1
		if not _blocked_for(p, o):
			length += _dfs(p, o, used)
		used.erase(ei)
		best = maxi(best, length)
	return best


## Titel mit Mindestwert: Wer ihn hält, behält ihn bei Gleichstand; sonst braucht es einen alleinigen Ersten.
func _title(old: int, values: Array, minimum: int) -> int:
	var top := 0
	for v in values:
		top = maxi(top, int(v))
	if old >= 0 and int(values[old]) == top and top >= minimum:
		return old
	var leaders: Array = []
	for i in values.size():
		if int(values[i]) == top:
			leaders.append(i)
	return int(leaders[0]) if top >= minimum and leaders.size() == 1 else -1


func _update_titles() -> void:
	var lengths: Array = []
	var guards: Array = []
	for p in players.size():
		lengths.append(road_length(p))
		guards.append(guards_of(p))
	var old := longest_road_holder
	longest_road_holder = _title(old, lengths, int(cfg.get("longest_road_min", 5)))
	if longest_road_holder != old:
		_emit("longest_road", {"player": longest_road_holder})
	old = guard_holder
	guard_holder = _title(old, guards, int(cfg.get("largest_army_min", 3)))
	if guard_holder != old:
		_emit("guard_title", {"player": guard_holder})


# --- Startplätze ----------------------------------------------------------------

func setup_player() -> int:
	return int(setup_order[setup_step]) if phase == "setup" and setup_step < setup_order.size() else -1


func _distance_ok(v: int) -> bool:
	if buildings.has(v) or _settle_site(v):
		return false
	for n in board.vertices[v].neighbors:
		if buildings.has(n) or _settle_site(n):
			return false
	return true


func _settle_site(v: int) -> bool:
	for s in sites:
		if s.kind == "settlement" and int(s.at) == v:
			return true
	return false


func setup_spots() -> Array:
	var out: Array = []
	for v in board.vertices.size():
		if _distance_ok(v):
			out.append(v)
	return out


func setup_roads(v: int) -> Array:
	var out: Array = []
	for ei in board.vertices[v].edges:
		if not roads.has(ei):
			out.append(ei)
	return out


## Startsiedlung mit Weg. Die zweite bringt je 1 Rohstoff der angrenzenden Felder (wie klassisch).
func setup_place(p: int, v: int, ei: int) -> Dictionary:
	if p != setup_player():
		return _fail("turn")
	if v < 0 or v >= board.vertices.size() or not _distance_ok(v):
		return _fail("spot")
	if not setup_roads(v).has(ei):
		return _fail("road")
	buildings[v] = {"player": p, "city": false}
	roads[ei] = p
	players[p].settlements_left -= 1
	players[p].roads_left -= 1
	if setup_step >= players.size():
		for hi in board.vertices[v].hexes:
			var r := hex_res(hi)
			if r >= 0:
				players[p].res[r] += 1
	for n in int(acfg.get("start_islanders", 2)):
		_spawn(p, v)
	_emit("built", {"player": p, "kind": "settlement", "at": v, "setup": true})
	_emit("built", {"player": p, "kind": "road", "at": ei, "setup": true})
	setup_step += 1
	if setup_step >= setup_order.size():
		phase = "run"
		storm_move_tick = int(acfg.get("storm_every_days", 2)) * ticks_per_day()
		for q in players.size():
			_auto_assign(q)
		_emit("start", {})
	return _did(p, "setup_place", [v, ei])


func _spawn(p: int, v: int) -> Dictionary:
	var hp := vertex_pos(v)
	var isl := {"id": next_id, "player": p, "home": v, "job": "idle", "hex": -1, "manual": false, "act": "idle",
		"t": 0, "dur": 1, "x0": snappedf(hp.x, 0.001), "y0": snappedf(hp.y, 0.001), "x1": snappedf(hp.x, 0.001),
		"y1": snappedf(hp.y, 0.001), "carry": -1, "site": -1}
	next_id += 1
	_set_act(isl, "idle", hp, hp, 1)
	islanders.append(isl)
	return isl


# --- Leute einteilen ------------------------------------------------------------

## Arbeitsplätze eines Spielers an einem Feld: je Siedlung an dessen Ecken 1, je Stadt 2.
func slots(p: int, hi: int) -> int:
	var n := 0
	if hex_res(hi) < 0 or pips(hi) <= 0:
		return 0
	for v in board.hexes[hi].vertices:
		if v >= 0 and buildings.has(v) and int(buildings[v].player) == p:
			n += 2 if buildings[v].city else 1
	return n


func workers(p: int, hi: int) -> int:
	var n := 0
	for isl in islanders:
		if int(isl.player) == p and isl.job == "harvest" and int(isl.hex) == hi:
			n += 1
	return n


func _home_free(home: int, hi: int) -> bool:
	if hex_res(hi) < 0 or pips(hi) <= 0 or not board.hexes[hi].land:
		return false
	var cap := 2 if buildings[home].city else 1
	for isl in islanders:
		if int(isl.home) == home and isl.job == "harvest" and int(isl.hex) == hi:
			cap -= 1
	return cap > 0


func _send(isl: Dictionary, hi: int) -> void:
	isl.job = "harvest"
	isl.hex = hi
	if int(isl.site) >= 0 or (isl.act == "back" and int(isl.carry) >= 0):
		return  # baut gerade oder trägt noch heim: danach aufs neue Feld
	isl.carry = -1
	var spot := field_spot(hi, int(isl.home))
	var from := pos_of(isl)
	_set_act(isl, "out", from, spot, _walk_ticks(from, spot))


## Freie, nicht von Hand abgerufene Insulaner gehen aufs ergiebigste freie Feld ihrer Siedlung;
## bei gleicher Ergiebigkeit auf das, wovon der Spieler am wenigsten hat.
func _auto_assign(p: int) -> void:
	for isl in islanders:
		if int(isl.player) != p or isl.job != "idle" or bool(isl.manual):
			continue
		var best := -1
		var best_score := -1.0
		for hi in board.vertices[int(isl.home)].hexes:
			if not _home_free(int(isl.home), hi):
				continue
			var score := pips(hi) * 100.0 - float(players[p].res[hex_res(hi)]) - workers(p, hi) * 10.0
			if score > best_score:
				best_score = score
				best = hi
		if best >= 0:
			_send(isl, best)


## Einen Insulaner aufs Feld schicken: zuerst einen freien, sonst den vom kargsten anderen Feld.
func assign(p: int, hi: int) -> Dictionary:
	var why := can_assign(p, hi)
	if why != "":
		return _fail(why)
	var pick = _assign_pick(p, hi)
	pick.manual = true
	_send(pick, hi)
	_emit("assigned", {"player": p, "hex": hi, "islander": int(pick.id)})
	return _did(p, "assign", [hi])


func can_assign(p: int, hi: int) -> String:
	if phase != "run":
		return "phase"
	if hi < 0 or hi >= board.hexes.size() or slots(p, hi) <= 0:
		return "spot"
	return "" if _assign_pick(p, hi) != null else "full"


func _assign_pick(p: int, hi: int):
	var pick = null
	var pick_score := INF
	for isl in islanders:
		if int(isl.player) != p or isl.job == "guard" or int(isl.hex) == hi:
			continue
		if not board.hexes[hi].vertices.has(int(isl.home)) or not _home_free(int(isl.home), hi):
			continue
		var score := -1.0 if isl.job == "idle" else float(pips(int(isl.hex)))
		if score < pick_score:
			pick_score = score
			pick = isl
	return pick


## Einen Insulaner vom Feld abrufen: Er wartet an seiner Siedlung, bis er wieder geschickt wird.
func recall(p: int, hi: int) -> Dictionary:
	if phase != "run":
		return _fail("phase")
	for isl in islanders:
		if int(isl.player) == p and isl.job == "harvest" and int(isl.hex) == hi:
			isl.job = "idle"
			isl.hex = -1
			isl.manual = true
			if int(isl.site) < 0 and not (isl.act == "back" and int(isl.carry) >= 0):
				isl.carry = -1
				var from := pos_of(isl)
				var hp := vertex_pos(int(isl.home))
				_set_act(isl, "home", from, hp, _walk_ticks(from, hp))
			_emit("recalled", {"player": p, "hex": hi, "islander": int(isl.id)})
			return _did(p, "recall", [hi])
	return _fail("none")


func can_recall(p: int, hi: int) -> String:
	if phase != "run":
		return "phase"
	return "" if hi >= 0 and hi < board.hexes.size() and workers(p, hi) > 0 else "none"


## Neuer Insulaner an einer eigenen Siedlung oder Stadt mit freiem Schlafplatz.
func can_grow(p: int, v: int) -> String:
	if phase != "run":
		return "phase"
	if not buildings.has(v) or int(buildings[v].player) != p:
		return "spot"
	if housed(v) >= beds(v):
		return "full"
	if not can_afford(p, cost_of(p, "grow")):
		return "cost"
	return ""


func grow(p: int, v: int) -> Dictionary:
	var why := can_grow(p, v)
	if why != "":
		return _fail(why)
	_pay(p, cost_of(p, "grow"))
	var isl := _spawn(p, v)
	_auto_assign(p)
	_emit("grown", {"player": p, "at": v, "islander": int(isl.id)})
	return _did(p, "grow", [v])


## Ein Insulaner dieser Siedlung wird Wächter (erntet nicht mehr, lenkt den Sturm ab).
func _guard_candidate(p: int, v: int):
	var pick = null
	for isl in islanders:
		if int(isl.player) == p and int(isl.home) == v and isl.job != "guard" and int(isl.site) < 0:
			if pick == null or (isl.job == "idle" and pick.job != "idle"):
				pick = isl
	return pick


func can_guard(p: int, v: int) -> String:
	if phase != "run":
		return "phase"
	if not buildings.has(v) or int(buildings[v].player) != p:
		return "spot"
	if _guard_candidate(p, v) == null:
		return "none"
	if not can_afford(p, cost_of(p, "guard")):
		return "cost"
	return ""


func make_guard(p: int, v: int) -> Dictionary:
	var why := can_guard(p, v)
	if why != "":
		return _fail(why)
	_pay(p, cost_of(p, "guard"))
	var isl = _guard_candidate(p, v)
	isl.job = "guard"
	isl.hex = -1
	isl.carry = -1
	var from := pos_of(isl)
	var hp := vertex_pos(v)
	_set_act(isl, "home", from, hp, _walk_ticks(from, hp))
	_emit("guard", {"player": p, "at": v, "islander": int(isl.id)})
	_update_titles()
	_auto_assign(p)
	_check_win()
	return _did(p, "make_guard", [v])


func hex_guarded(hi: int) -> bool:
	for isl in islanders:
		if isl.job == "guard" and board.hexes[hi].vertices.has(int(isl.home)):
			return true
	return false


# --- Bauen ----------------------------------------------------------------------

func _touches_own_road(p: int, v: int, with_sites := false) -> bool:
	for ei in board.vertices[v].edges:
		if int(roads.get(ei, -1)) == p:
			return true
		if with_sites:
			for s in sites:
				if s.kind == "road" and int(s.at) == ei and int(s.player) == p:
					return true
	return false


## "" = erlaubt, sonst der Grund: "phase", "spot" (hier nicht), "pieces" (Vorrat leer), "cost" (zu teuer).
func can_order(p: int, kind: String, at: int) -> String:
	if phase != "run":
		return "phase"
	match kind:
		"road":
			if at < 0 or at >= board.edges.size() or roads.has(at) or site_at("edge", at) != null:
				return "spot"
			var e = board.edges[at]
			var linked := false
			for v in [e.a, e.b]:
				if buildings.has(v) and int(buildings[v].player) == p:
					linked = true
				elif not _blocked_for(p, v) and _touches_own_road(p, v, true):
					linked = true
			if not linked:
				return "spot"
			if players[p].roads_left - _pending(p, "road") <= 0:
				return "pieces"
		"settlement":
			if at < 0 or at >= board.vertices.size() or not _distance_ok(at) or not _touches_own_road(p, at):
				return "spot"
			if players[p].settlements_left - _pending(p, "settlement") <= 0:
				return "pieces"
		"city":
			if not buildings.has(at) or int(buildings[at].player) != p or bool(buildings[at].city) or site_at("vertex", at) != null:
				return "spot"
			if players[p].cities_left - _pending(p, "city") <= 0:
				return "pieces"
		"landmark":
			if not buildings.has(at) or int(buildings[at].player) != p or not bool(buildings[at].city) or site_at("vertex", at) != null:
				return "spot"
			if landmarks.has(p) or _pending(p, "landmark") > 0:
				return "pieces"
		_:
			return "spot"
	if not can_afford(p, cost_of(p, kind, at)):
		return "cost"
	return ""


func valid_spots(p: int, kind: String) -> Array:
	var out: Array = []
	var count: int = board.edges.size() if kind == "road" else board.vertices.size()
	for i in count:
		var why := can_order(p, kind, i)
		if why == "" or why == "cost":
			out.append(i)
	return out


## Bauauftrag: wird sofort bezahlt und steht als Baustelle da, bis ein Insulaner sie fertig baut.
## Pfadfinder (free_road): der nächste Weg steht sofort und kostet nichts.
func order(p: int, kind: String, at: int) -> Dictionary:
	var why := can_order(p, kind, at)
	if why != "":
		return _fail(why)
	_pay(p, cost_of(p, kind, at))
	var s := {"id": next_id, "kind": kind, "at": at, "player": p, "worker": -1, "progress": 0,
		"need": ticks(float(acfg.get("build_seconds", {}).get(kind, 10)))}
	next_id += 1
	if kind == "road" and bool(px[p].free_road):
		px[p].free_road = false
		_finish(s)
		return _did(p, "order", [kind, at])
	sites.append(s)
	_emit("site", {"player": p, "kind": kind, "at": at, "id": int(s.id)})
	return _did(p, "order", [kind, at])


func _finish(s: Dictionary) -> void:
	var p := int(s.player)
	var at := int(s.at)
	match str(s.kind):
		"road":
			roads[at] = p
			players[p].roads_left -= 1
		"settlement":
			buildings[at] = {"player": p, "city": false}
			players[p].settlements_left -= 1
			for n in int(acfg.get("new_settlement_islanders", 1)):
				_spawn(p, at)
		"city":
			buildings[at].city = true
			players[p].cities_left -= 1
			players[p].settlements_left += 1
		"landmark":
			landmarks[p] = at
	sites.erase(s)
	_emit("built", {"player": p, "kind": str(s.kind), "at": at})
	_update_titles()
	_auto_assign(p)
	_check_win()


func _assign_workers() -> void:
	for s in sites:
		if int(s.worker) >= 0:
			continue
		var sp := site_pos(s)
		var pick = null
		var best := INF
		for isl in islanders:
			if int(isl.player) != int(s.player) or isl.job == "guard" or int(isl.site) >= 0:
				continue
			if isl.act == "back" and int(isl.carry) >= 0:
				continue
			var d := pos_of(isl).distance_to(sp) - (0.75 if isl.job == "idle" else 0.0)
			if d < best:
				best = d
				pick = isl
		if pick == null:
			continue
		s.worker = int(pick.id)
		pick.site = int(s.id)
		pick.carry = -1
		var from := pos_of(pick)
		_set_act(pick, "to_site", from, sp, _walk_ticks(from, sp))


# --- Handel und Fähigkeiten -----------------------------------------------------

func has_harbor(p: int, h: int) -> bool:
	var harbor = board.harbors[h]
	for v in harbor.vertices:
		if buildings.has(v) and int(buildings[v].player) == p:
			return true
	if players[p].mod("harbor_via_road", false):
		for v in harbor.vertices:
			if _touches_own_road(p, v):
				return true
	return false


func market_open(p: int) -> bool:
	return int(px[p].market_left) > 0 and tick < int(px[p].market_until)


## Tauschkurs mit der Bank: Volk und Häfen eingerechnet; am Markttag 1:1.
func trade_rate(p: int, r: int) -> int:
	if market_open(p):
		return 1
	var rate := int(amod(p, "bank_rate", players[p].mod("bank_rate", cfg.get("trade", {}).get("bank_rate", 4))))
	for h in board.harbors.size():
		var harbor = board.harbors[h]
		if (int(harbor.resource) == -1 or int(harbor.resource) == r) and has_harbor(p, h):
			rate = mini(rate, int(harbor.rate))
	return rate


func can_trade(p: int, give: int, get_res: int) -> String:
	if phase != "run":
		return "phase"
	if give < 0 or give >= Res.COUNT or get_res < 0 or get_res >= Res.COUNT or give == get_res:
		return "spot"
	return "" if int(players[p].res[give]) >= trade_rate(p, give) else "cost"


func trade(p: int, give: int, get_res: int) -> Dictionary:
	var why := can_trade(p, give, get_res)
	if why != "":
		return _fail(why)
	var rate := trade_rate(p, give)
	if market_open(p):
		px[p].market_left = int(px[p].market_left) - 1
	players[p].res[give] -= rate
	players[p].res[get_res] += 1
	_emit("trade", {"player": p, "give": give, "get": get_res, "rate": rate})
	return _did(p, "trade", [give, get_res])


# --- Handel unter Spielern --------------------------------------------------------
# Ein Angebot gilt allen Mitspielern: 1 Rohstoff gegen 1 anderen, eine kurze Zeit lang (aufbau.json offer_seconds).
# Wer zuerst annimmt, bekommt es. Je Spieler steht höchstens eins; ein neues ersetzt das alte.

func has_offer(p: int) -> bool:
	return int(px[p].offer_give) >= 0


## Angebot von Spieler p: {give, get, until} (aus seiner Sicht: gibt give, will get); leer = keins.
func offer_of(p: int) -> Dictionary:
	if not has_offer(p):
		return {}
	return {"give": int(px[p].offer_give), "get": int(px[p].offer_get), "until": int(px[p].offer_until)}


func can_offer(p: int, give: int, want: int) -> String:
	if phase != "run":
		return "phase"
	if give < 0 or give >= Res.COUNT or want < 0 or want >= Res.COUNT or give == want:
		return "spot"
	return "" if int(players[p].res[give]) >= 1 else "cost"


func offer(p: int, give: int, want: int) -> Dictionary:
	var why := can_offer(p, give, want)
	if why != "":
		return _fail(why)
	px[p].offer_give = give
	px[p].offer_get = want
	px[p].offer_until = tick + ticks(float(acfg.get("offer_seconds", 20)))
	_emit("offer", {"player": p, "give": give, "get": want})
	return _did(p, "offer", [give, want])


func withdraw(p: int) -> Dictionary:
	if phase != "run" or not has_offer(p):
		return _fail("none")
	_end_offer(p)
	return _did(p, "withdraw", [])


func _end_offer(p: int) -> void:
	px[p].offer_give = -1
	px[p].offer_get = -1
	px[p].offer_until = 0
	_emit("offer_end", {"player": p})


## Kann Spieler p das Angebot von from annehmen? "cost" = ihm fehlt, was der andere will.
func can_accept(p: int, from: int) -> String:
	if phase != "run":
		return "phase"
	if from < 0 or from >= players.size() or from == p or not has_offer(from):
		return "none"
	if int(players[from].res[int(px[from].offer_give)]) < 1:
		return "none"
	return "" if int(players[p].res[int(px[from].offer_get)]) >= 1 else "cost"


func accept(p: int, from: int) -> Dictionary:
	var why := can_accept(p, from)
	if why != "":
		return _fail(why)
	var give := int(px[from].offer_give)
	var want := int(px[from].offer_get)
	players[from].res[give] -= 1
	players[p].res[give] += 1
	players[p].res[want] -= 1
	players[from].res[want] += 1
	px[from].offer_give = -1
	px[from].offer_get = -1
	px[from].offer_until = 0
	_emit("deal", {"from": from, "to": p, "give": give, "get": want})
	return _did(p, "accept", [from])


func ability_id(p: int) -> String:
	return str(players[p].people.get("ability", {}).get("id", ""))


func ability_ready(p: int) -> bool:
	return phase == "run" and int(px[p].charge) >= cooldown(p)


## Wen die Kaperfahrt trifft: der Mitspieler mit den meisten Punkten, der etwas hat (-1 = niemand).
func privateer_target(p: int) -> int:
	var best := -1
	for q in players.size():
		if q == p or players[q].card_count() <= 0:
			continue
		if best < 0 or vp(q) > vp(best):
			best = q
	return best


func _has_terrain(p: int, terrain: String) -> bool:
	for v in buildings:
		if int(buildings[v].player) == p:
			for hi in board.vertices[v].hexes:
				if board.hexes[hi].terrain == terrain:
					return true
	return false


func ability_block(p: int) -> String:
	if not ability_ready(p):
		return "charge"
	match ability_id(p):
		"deep_shaft":
			return "" if _has_terrain(p, "mountains") else "spot"
		"privateer":
			return "" if privateer_target(p) >= 0 else "none"
		"pathfinder":
			return "pieces" if players[p].roads_left - _pending(p, "road") <= 0 else ""
	return ""


## Volksfähigkeit: Markttag (einen Tag 1:1, bis zu market_trades-mal), Tiefer Stollen (eigene Gebirgsfelder einen
## Tag doppelt so ergiebig), Pfadfinder (nächster Weg sofort und gratis), Kaperfahrt (1 Rohstoff vom Führenden).
func use_ability(p: int) -> Dictionary:
	var why := ability_block(p)
	if why != "":
		return _fail(why)
	px[p].charge = 0
	var data := {"player": p, "id": ability_id(p)}
	match ability_id(p):
		"market_day":
			px[p].market_until = tick + ticks_per_day()
			px[p].market_left = int(acfg.get("market_trades", 3))
		"deep_shaft":
			px[p].shaft_until = tick + ticks_per_day()
		"pathfinder":
			px[p].free_road = true
		"privateer":
			var q := privateer_target(p)
			var r := _random_res(q)
			players[q].res[r] -= 1
			players[p].res[r] += 1
			data["from"] = q
			data["res"] = r
	_emit("ability", data)
	return _did(p, "use_ability", [])


func _random_res(p: int) -> int:
	var n := _rand(players[p].card_count())
	for r in Res.COUNT:
		n -= int(players[p].res[r])
		if n < 0:
			return r
	return 0


# --- Sturm ----------------------------------------------------------------------

## Wohin der Sturm als Nächstes zieht (-1: keine Vorhersage oder er bleibt). Wächter am Ziel lenken ihn
## aufs nächste Feld der Vorhersage ohne Wächter um.
func storm_target() -> int:
	for hi in storm_plan:
		if not hex_guarded(int(hi)):
			return int(hi)
	return -1


## Das eigentlich vorhergesagte Feld, auch wenn Wächter es schützen (für den blassen Pfeil).
func storm_first() -> int:
	return int(storm_plan[0]) if not storm_plan.is_empty() else -1


func _plan_storm() -> void:
	storm_plan.clear()
	if storm_hex < 0:
		return
	for hi in board.neighbors_of_hex(storm_hex):
		if board.hexes[hi].land:
			storm_plan.append(hi)
	for i in range(storm_plan.size() - 1, 0, -1):  # wie HexBoard.shuffle, aber mitgeschrieben
		var j := _rand(i + 1)
		var t = storm_plan[i]
		storm_plan[i] = storm_plan[j]
		storm_plan[j] = t
	_emit("storm_forecast", {"hex": storm_target()})


func _move_storm() -> void:
	var to := storm_target()
	storm_plan.clear()
	if to < 0:
		return
	var from := storm_hex
	storm_hex = to
	_emit("storm", {"from": from, "hex": to})
	for p in players.size():
		var loss := int(amod(p, "storm_loss", 0))
		if loss <= 0 or slots(p, to) <= 0:
			continue
		for n in loss:
			if players[p].card_count() > 0:
				var r := _random_res(p)
				players[p].res[r] -= 1
				_emit("storm_loss", {"player": p, "res": r})


func _day_start() -> void:
	for p in players.size():
		px[p].charge = mini(int(px[p].charge) + 1, cooldown(p))
		var fish := int(amod(p, "fish", 0))
		if fish > 0 and (day() - 1) % maxi(1, int(amod(p, "fish_every_days", 1))) == 0:
			for v in buildings:
				if int(buildings[v].player) == p and board.vertices[v].coastal:
					players[p].res[Res.GRAIN] += fish
					_emit("fish", {"player": p, "at": int(v), "res": Res.GRAIN, "n": fish})
					break
		_auto_assign(p)
	if tick >= storm_move_tick:
		_move_storm()
		storm_move_tick = tick + int(acfg.get("storm_every_days", 2)) * ticks_per_day()
	if storm_plan.is_empty() and storm_move_tick - tick <= ticks_per_day():
		_plan_storm()
	_emit("day", {"day": day()})


# --- Zeit -----------------------------------------------------------------------

## Tempo der Arbeit im Feld in diesem Schritt: 0 unter dem Sturm (Waldläufer jeden zweiten Schritt),
## 2 im Tiefen Stollen auf eigenem Gebirge, sonst 1.
func _work_speed(isl: Dictionary) -> int:
	var p := int(isl.player)
	var hi := int(isl.hex)
	if hi == storm_hex:
		return (tick % 2) if bool(amod(p, "storm_harvest_half", false)) else 0
	if tick < int(px[p].shaft_until) and board.hexes[hi].terrain == "mountains":
		return maxi(1, int(amod(p, "shaft_speed", 2)))
	return 1


func _resume(isl: Dictionary) -> void:
	var hp := vertex_pos(int(isl.home))
	isl.carry = -1
	if isl.job == "guard":
		_set_act(isl, "guard", hp, hp, 1)
	elif isl.job == "harvest" and int(isl.hex) >= 0:
		var spot := field_spot(int(isl.hex), int(isl.home))
		_set_act(isl, "out", hp, spot, _walk_ticks(hp, spot))
	else:
		isl.job = "idle"
		_set_act(isl, "idle", hp, hp, 1)


func _advance(isl: Dictionary) -> void:
	match str(isl.act):
		"idle", "guard":
			return
		"work":
			if isl.job != "harvest":
				_resume(isl)
				return
			isl.t = int(isl.t) + _work_speed(isl)
		"build":
			isl.t = int(isl.t) + 1
			var s = site_by_id(int(isl.site))
			if s != null:
				s.progress = int(isl.t)
		_:
			isl.t = int(isl.t) + 1
	if int(isl.t) < int(isl.dur):
		return
	var here := Vector2(float(isl.x1), float(isl.y1))
	var hp := vertex_pos(int(isl.home))
	match str(isl.act):
		"out":
			_set_act(isl, "work", here, here, work_ticks(int(isl.hex), int(isl.home)))
		"work":
			isl.carry = hex_res(int(isl.hex))
			_set_act(isl, "back", here, hp, _walk_ticks(here, hp))
		"back":
			var r := int(isl.carry)
			if r >= 0:
				var p := int(isl.player)
				players[p].res[r] += 1
				px[p].harvested = int(px[p].harvested) + 1
				_emit("harvest", {"player": p, "res": r, "home": int(isl.home), "islander": int(isl.id)})
			_resume(isl)
		"to_site":
			var s = site_by_id(int(isl.site))
			if s == null:
				isl.site = -1
				_set_act(isl, "home", here, hp, _walk_ticks(here, hp))
			else:
				_set_act(isl, "build", here, here, int(s.need))
		"build":
			var s = site_by_id(int(isl.site))
			isl.site = -1
			_set_act(isl, "home", here, hp, _walk_ticks(here, hp))
			if s != null:
				_finish(s)
		"home":
			_resume(isl)


## Ein Zeitschritt (1/TICKS_PER_SECOND Sekunde).
func step() -> void:
	if phase != "run":
		return
	tick += 1
	if tick % ticks_per_day() == 0:
		_day_start()
	_assign_workers()
	for isl in islanders.duplicate():
		if phase != "run":
			break
		_advance(isl)
	# Angebote verfallen nach ihrer Zeit, oder wenn der Anbieter das Gebotene nicht mehr hat.
	for p in players.size():
		if has_offer(p) and (tick >= int(px[p].offer_until) or int(players[p].res[int(px[p].offer_give)]) < 1):
			_end_offer(p)
	if journal != null:
		journal.append(["s", _take_drawn()])


func run(seconds: float) -> void:
	for n in ticks(seconds):
		step()


# --- Stand ----------------------------------------------------------------------

const STATE_FIELDS: Array[String] = ["storm_hex", "phase", "tick", "winner", "setup_order", "setup_step", "next_id",
	"storm_plan", "storm_move_tick", "longest_road_holder", "guard_holder"]


## Der ganze Stand als JSON-taugliches Dictionary (Brett inklusive über den Startwert seed).
func snapshot() -> Dictionary:
	var d := {"rng": str(rng.state), "buildings": {}, "roads": {}, "landmarks": {}, "islanders": islanders.duplicate(true),
		"sites": sites.duplicate(true), "px": px.duplicate(true), "players": []}
	for k in STATE_FIELDS:
		var v = get(k)
		d[k] = v.duplicate() if v is Array else v
	for v in buildings:
		d.buildings[str(v)] = buildings[v].duplicate()
	for e in roads:
		d.roads[str(e)] = roads[e]
	for p in landmarks:
		d.landmarks[str(p)] = landmarks[p]
	for pl in players:
		d.players.append({"res": pl.res.duplicate(), "roads_left": pl.roads_left, "settlements_left": pl.settlements_left,
			"cities_left": pl.cities_left, "name": pl.player_name})
	# Reihenfolge, in der gebaut wurde: Die Regeln gehen Gebäude und Wege in dieser Folge durch, und auf dem Weg
	# durch eine Datei oder die Leitung (JSON) sortieren sich die Schlüssel um.
	d["order"] = {"buildings": buildings.keys(), "roads": roads.keys(), "landmarks": landmarks.keys()}
	return d


## Schlüssel eines gespeicherten Wörterbuchs in der Folge von snapshot() (fehlt sie: wie sie kommen).
static func _ordered(d: Dictionary, part: String) -> Array:
	var src: Dictionary = d[part]
	var out: Array = []
	var seen := {}
	var order = d.get("order", {}).get(part) if d.get("order") is Dictionary else null
	if order is Array:
		for k in order:
			var key := str(int(k)) if (k is int or k is float) else str(k)
			if not seen.has(key) and (src.has(key) or src.has(int(key))):
				seen[key] = true
				out.append(key if src.has(key) else int(key))
	for k in src:
		if not seen.has(str(k)):
			out.append(k)
	return out


## Stand übernehmen. Vorher setup() mit denselben Völkern und demselben Startwert (das Brett entsteht daraus).
func restore(d: Dictionary) -> void:
	if d.has("rng"):
		rng.state = int(str(d.rng))
	for k in STATE_FIELDS:
		var v = d[k]
		if v is Array:
			set(k, v.map(func(x): return int(x)))
		elif v is float:
			set(k, int(v))
		else:
			set(k, v)
	buildings.clear()
	for v in _ordered(d, "buildings"):
		buildings[int(v)] = {"player": int(d.buildings[v].player), "city": bool(d.buildings[v].city)}
	roads.clear()
	for e in _ordered(d, "roads"):
		roads[int(e)] = int(d.roads[e])
	landmarks.clear()
	for p in _ordered(d, "landmarks"):
		landmarks[int(p)] = int(d.landmarks[p])
	islanders = []
	for src in d.islanders:
		var isl: Dictionary = src.duplicate()
		for k in ["id", "player", "home", "hex", "t", "dur", "carry", "site"]:
			isl[k] = int(isl[k])
		# Wegpunkte bleiben Kommazahlen (aus JSON kommt eine glatte 0.0 als ganze Zahl zurück) und rasten wieder auf
		# Tausendstel: Beim Lesen aus Text kann die letzte Stelle kippen, dann liefe die Partie anders weiter.
		for k in ["x0", "y0", "x1", "y1"]:
			isl[k] = snappedf(float(isl[k]), 0.001)
		islanders.append(isl)
	sites = []
	for src in d.sites:
		var s: Dictionary = src.duplicate()
		for k in ["id", "at", "player", "worker", "progress", "need"]:
			s[k] = int(s[k])
		sites.append(s)
	px = []
	for src in d.px:
		var e: Dictionary = src.duplicate()
		for k in ["charge", "market_until", "market_left", "shaft_until", "harvested", "offer_give", "offer_get", "offer_until"]:
			e[k] = int(e[k])
		px.append(e)
	for i in players.size():
		var pd: Dictionary = d.players[i]
		players[i].res = pd.res.map(func(x): return int(x))
		players[i].roads_left = int(pd.roads_left)
		players[i].settlements_left = int(pd.settlements_left)
		players[i].cities_left = int(pd.cities_left)
		players[i].player_name = str(pd.name)


# --- Leitung ----------------------------------------------------------------------

## Befehle, die über die Leitung gehen dürfen: Name -> Art jeder Angabe nach dem Spieler
## ("v" Ecke, "e" Kante, "h" Feld, "r" Rohstoff, "k" Bauart).
const COMMANDS := {"setup_place": ["v", "e"], "assign": ["h"], "recall": ["h"], "grow": ["v"], "make_guard": ["v"],
	"order": ["k", "x"], "trade": ["r", "r"], "use_ability": [], "offer": ["r", "r"], "accept": ["p"], "withdraw": []}


## Passen die Angaben zu diesem Befehl (Zahl, Art, Bereich)? Ob er erlaubt ist, sagt why_not.
func args_ok(a: String, args: Array) -> bool:
	if not COMMANDS.has(a) or args.size() != COMMANDS[a].size():
		return false
	for i in args.size():
		var v = args[i]
		match str(COMMANDS[a][i]):
			"k":
				if not v is String or not KINDS.has(v):
					return false
			"v":
				if not v is int or v < 0 or v >= board.vertices.size():
					return false
			"e":
				if not v is int or v < 0 or v >= board.edges.size():
					return false
			"h":
				if not v is int or v < 0 or v >= board.hexes.size():
					return false
			"r":
				if not v is int or v < 0 or v >= Res.COUNT:
					return false
			"p":
				if not v is int or v < 0 or v >= players.size():
					return false
			_:
				if not v is int or v < 0 or v >= maxi(board.vertices.size(), board.edges.size()):
					return false
	return true


## Warum Spieler p den Befehl jetzt nicht geben kann ("" = geht), ohne ihn auszuführen.
func why_not(p: int, a: String, args: Array) -> String:
	if p < 0 or p >= players.size() or not args_ok(a, args):
		return "spot"
	match a:
		"setup_place":
			if p != setup_player():
				return "turn"
			if not _distance_ok(int(args[0])):
				return "spot"
			return "" if setup_roads(int(args[0])).has(int(args[1])) else "road"
		"assign":
			return can_assign(p, int(args[0]))
		"recall":
			return can_recall(p, int(args[0]))
		"grow":
			return can_grow(p, int(args[0]))
		"make_guard":
			return can_guard(p, int(args[0]))
		"order":
			return can_order(p, str(args[0]), int(args[1]))
		"trade":
			return can_trade(p, int(args[0]), int(args[1]))
		"use_ability":
			return ability_block(p)
		"offer":
			return can_offer(p, int(args[0]), int(args[1]))
		"accept":
			return can_accept(p, int(args[0]))
		"withdraw":
			return "" if phase == "run" and has_offer(p) else "none"
	return "spot"


## Befehl von Spieler p prüfen und ausführen (derselbe Weg für Mensch, Computer und Leitung).
func command(p: int, a: String, args: Array) -> Dictionary:
	if p < 0 or p >= players.size() or not args_ok(a, args):
		return _fail("spot")
	return callv(a, [p] + args)


## Einen Eintrag der Mitschrift nachspielen (nur replica). false = nicht mehr gleich dem Host.
func play(op: Array) -> bool:
	if op.is_empty():
		return false
	match str(op[0]):
		"c":
			if op.size() != 5 or not op[1] is int or not op[2] is String or not op[3] is Array or not op[4] is Array:
				desync = true
				return false
			feed = op[4].duplicate()
			if not bool(command(int(op[1]), str(op[2]), op[3]).ok):
				desync = true
		"s":
			if op.size() != 2 or not op[1] is Array:
				desync = true
				return false
			feed = op[1].duplicate()
			step()
		"h":
			if op.size() != 3 or int(op[1]) != tick or int(op[2]) != checksum():
				desync = true
		_:
			desync = true
	if not feed.is_empty():
		desync = true
	feed = []
	return not desync


## Prüfsumme des ganzen Stands aus ganzen Zahlen (Orte auf Tausendstel): gleich auf jedem Rechner mit gleichem Stand.
func checksum() -> int:
	var a: Array = [tick, phase.hash(), winner, storm_hex, setup_step, next_id, storm_move_tick, longest_road_holder, guard_holder]
	for x in setup_order:
		a.append(int(x))
	a.append(-7)
	for x in storm_plan:
		a.append(int(x))
	for pl in players:
		for r in Res.COUNT:
			a.append(int(pl.res[r]))
		a.append_array([int(pl.roads_left), int(pl.settlements_left), int(pl.cities_left)])
	for v in buildings:
		a.append_array([int(v), int(buildings[v].player), int(bool(buildings[v].city))])
	for e in roads:
		a.append_array([int(e), int(roads[e])])
	for p in landmarks:
		a.append_array([int(p), int(landmarks[p])])
	for isl in islanders:
		a.append_array([int(isl.id), int(isl.player), int(isl.home), str(isl.job).hash(), int(isl.hex), int(bool(isl.manual)),
			str(isl.act).hash(), int(isl.t), int(isl.dur), int(isl.carry), int(isl.site), roundi(float(isl.x0) * 1000.0),
			roundi(float(isl.y0) * 1000.0), roundi(float(isl.x1) * 1000.0), roundi(float(isl.y1) * 1000.0)])
	for s in sites:
		a.append_array([int(s.id), str(s.kind).hash(), int(s.at), int(s.player), int(s.worker), int(s.progress), int(s.need)])
	for e in px:
		a.append_array([int(e.charge), int(e.market_until), int(e.market_left), int(e.shaft_until), int(bool(e.free_road)), int(e.harvested),
			int(e.offer_give), int(e.offer_get), int(e.offer_until)])
	return a.hash()
