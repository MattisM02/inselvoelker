extends RefCounted
## Heuristik-Bot: Computergegner in der Lobby und der Testpartie, dazu Tests und Balancing-Simulation.
## step(g) führt genau eine Aktion für den Spieler aus, der gerade handeln muss.
## Alle Bewertungsgewichte stehen in einem Vektor je Volk (DEFAULT_WEIGHTS = bisheriges Verhalten).
## Trainierte Werte liegen in data/bot_weights.json (tests/evolve.gd), fehlende Schlüssel = Standard.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")
const Planner = preload("res://scripts/ai/planner.gd")

const PIPS := {2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 8: 5, 9: 4, 10: 3, 11: 2, 12: 1}
const MAX_ACTIONS_PER_TURN := 40
const WEIGHTS_PATH := "res://data/bot_weights.json"

## Gewichte und ihre Grenzen [Standard, min, max]. Der Standard entspricht dem handgeschriebenen Bot.
const WEIGHT_SPEC := {
	# Bauplatz: Pips je Rohstoff, neuer Rohstoff, Gebirgszuschlag (Bergvolk), Hafen, Zufall
	"res_wood": [1.0, 0.0, 3.0], "res_brick": [1.0, 0.0, 3.0], "res_wool": [1.0, 0.0, 3.0],
	"res_grain": [1.0, 0.0, 3.0], "res_ore": [1.0, 0.0, 3.0],
	"new_resource": [1.0, 0.0, 5.0],
	"mountain_bonus": [2.0, 0.0, 8.0],
	"harbor": [1.0, 0.0, 5.0],
	"harbor_generic": [0.16, 0.0, 1.0],
	"harbor_specific_base": [0.5, 0.0, 3.0],
	"harbor_specific_prod": [0.15, 0.0, 1.0],
	"vertex_noise": [0.5, 0.0, 2.0],
	# Straßen: Blick auf den übernächsten Bauplatz, Hafen per Straße (Seefahrerbund), Zufall
	"road_lookahead": [0.7, 0.0, 1.5],
	"road_harbor": [2.0, 0.0, 8.0],
	"road_noise": [1.0, 0.0, 3.0],
	# Sturm: eigene Felder meiden, Gegner treffen, Führende stärker
	"storm_self": [3.0, 0.0, 10.0],
	"storm_opponent": [1.0, 0.0, 5.0],
	"storm_vp": [0.2, 0.0, 1.0],
	# Siedlung vs. Stadt (> 1 = Siedlung bevorzugt)
	"settlement_bias": [1.1, 0.3, 3.0],
	# Handel: Annahme nur bis zu dieser Punktzahl des Anbieters, sonst Zufall; eigene Angebote
	"accept_vp_limit": [8.0, 3.0, 11.0],
	"accept_random": [0.2, 0.0, 1.0],
	"player_trade": [1.0, 0.0, 1.0],
	# Bauen, obwohl auf eine Siedlung gespart wird
	"road_while_saving": [0.3, 0.0, 1.0],
	"dev_while_saving": [0.0, 0.0, 1.0],
	# Entwicklungskarten und Fähigkeit
	"guard_random": [0.5, 0.0, 1.0],
	"monopoly_min": [3.0, 1.0, 8.0],
	"ability_use": [1.0, 0.0, 1.0],
}
const RES_WEIGHT_KEYS: Array[String] = ["res_wood", "res_brick", "res_wool", "res_grain", "res_ore"]

## Schwierigkeitsstufen der Computergegner: [Wert, Anzeigename]. Mittel ist der Standard.
const LEVELS: Array = [["easy", "Leicht"], ["medium", "Mittel"], ["hard", "Schwer"]]
const DEFAULT_LEVEL := "medium"
## Fehlerquote je Stufe: so oft wählt der Computer zufällig statt bestmöglich (Bauplatz, Straße,
## Sturm, Opfer) oder lässt eine Bauchance aus. Schwer macht kaum Fehler, spielt mit den
## trainierten Gewichten (data/bot_weights.json) und nach Plan (planner.gd); Leicht nutzt die einfachen Standardgewichte.
const MISTAKES := {"easy": 0.3, "medium": 0.06, "hard": 0.03}
## Leicht: mehr Zufall bei der Platzwahl.
const EASY_NOISE := {"vertex_noise": 4.0, "road_noise": 3.0}

## Grund, sobald ein Computer in diesem Zug nicht mehr zuhört (dann auch kein Gegenvorschlag).
const REASON_NO_MORE := "handelt in diesem Zug nicht mehr"
## So oft sagt ein Computer demselben Anbieter im selben Zug ab, danach hört er nicht mehr zu.
const MAX_REFUSALS := 2
## Eigene Handelsanfragen je Zug und Stufe.
const MAX_OFFERS := {"easy": 1, "medium": 1, "hard": 2}
## Mittel strebt die Stärkste Wache an, wenn ihm höchstens so viele Wächter dazu fehlen (Schwer plant sie selbst).
const ARMY_CHASE := {"medium": 2}
## Ab so vielen sichtbaren Punkten zahlt der alleinige Führende bei Mittel und Schwer drauf.
const LEADER_VP := 5

var rng := RandomNumberGenerator.new()
## Gewichte je Volk: people_id -> {Schlüssel: Wert}. Fehlt ein Volk, gelten die Standardwerte.
var weights := {}
## Stufe je Spielerindex (LEVELS). Fehlt ein Spieler, spielt er wie bisher (trainierte Gewichte,
## keine Absicht-Fehler): so bleiben Balancing-Simulation und Tests unverändert.
var levels := {}
## Begründung der letzten Handelsantwort (fürs Protokoll), sonst "".
var last_reason := ""
var actions_this_turn := 0
var traded_this_turn := false
## Spiel mit Stufen: eigene Anfragen in diesem Zug und Absagen je "Computer:Anbieter" (nach
## MAX_REFUSALS ist für diesen Zug Schluss).
var offers_this_turn := 0
var refusals := {}
## Eigene letzte Anfrage (zum Erkennen einer Absage) und Zug der letzten Absage je "Anbieter:Empfänger".
var _asked := {}
var _rejected := {}
var _turn_seen := -1
## Zielbewertung der Stufe Schwer.
var plan := Planner.new()
## Ziele je Spieler, nur innerhalb eines Schritts gültig (step leert ihn).
var _goal_cache := {}
var _in_step := false


func _init(seed_value := 0, weights_by_people := {}) -> void:
	rng.seed = seed_value
	weights = weights_by_people


static func default_weights() -> Dictionary:
	var out := {}
	for k in WEIGHT_SPEC:
		out[k] = float(WEIGHT_SPEC[k][0])
	return out


## Bringt einen Gewichtsvektor in die Grenzen von WEIGHT_SPEC; fehlende Schlüssel = Standard.
static func clamp_weights(w: Dictionary) -> Dictionary:
	var out := default_weights()
	for k in out:
		if w.has(k):
			out[k] = clampf(float(w[k]), float(WEIGHT_SPEC[k][1]), float(WEIGHT_SPEC[k][2]))
	return out


## Gewichte je Volk aus JSON laden ({"people_id": {Schlüssel: Wert}}). Fehlt die Datei: {} (= Standard).
static func load_weights(path := WEIGHTS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Bot-Gewichte unlesbar: " + path)
		return {}
	var out := {}
	for id in data:
		if data[id] is Dictionary:
			out[id] = clamp_weights(data[id])
	return out


static func level_name(level: String) -> String:
	for e in LEVELS:
		if e[0] == level:
			return e[1]
	return level


static func is_level(level: String) -> bool:
	for e in LEVELS:
		if e[0] == level:
			return true
	return false


## Stufen aus den Plätzen übernehmen ({"bot": bool, "level": String}); Computer ohne Stufe: Mittel.
func set_levels_from_seats(seats: Array) -> void:
	levels = {}
	for i in seats.size():
		if bool(seats[i].get("bot", false)):
			var lv := str(seats[i].get("level", DEFAULT_LEVEL))
			levels[i] = lv if is_level(lv) else DEFAULT_LEVEL


## Spielt p nach Plan (scripts/ai/planner.gd)?
func _plans(p: int) -> bool:
	return levels.get(p, "") == "hard"


## Macht Spieler p diesmal absichtlich einen Fehler? (Ohne Stufe nie; kein Zufallszug, damit sich
## Partien ohne Stufen nicht ändern.)
func _mistake(p: int) -> bool:
	var q := float(MISTAKES.get(levels.get(p, ""), 0.0))
	return q > 0.0 and rng.randf() < q


## Gewicht key für den Spieler p (nach seinem Volk; Leicht: Standardgewichte mit mehr Zufall).
func _w(g, p: int, key: String) -> float:
	if levels.get(p, "") == "easy":
		return float(WEIGHT_SPEC[key][0]) * float(EASY_NOISE.get(key, 1.0))
	var pw = weights.get(g.players[p].people_id)
	if pw != null and pw.has(key):
		return float(pw[key])
	return float(WEIGHT_SPEC[key][0])


## Welcher Spieler muss gerade entscheiden.
static func actor(g) -> int:
	match g.phase:
		Game.Phase.DISCARD:
			return g.discarding_player()
		Game.Phase.TRADE_PENDING:
			return int(g.pending_trade.to)
	return g.active


func step(g) -> Dictionary:
	# Ziele gelten nur für den Stand dieses Schritts (danach ändert die Aktion das Spiel).
	_goal_cache.clear()
	_in_step = true
	var r := _step(g)
	_in_step = false
	_goal_cache.clear()
	return r


## Ziele von p nach Plan, mit den Planwerten seines Volks (auch wenn ein anderer gerade entscheidet,
## etwa beim Abschätzen einer Handelsantwort). Je Schritt nur einmal berechnet.
func _goals(g, p: int) -> Array:
	var key := "%d:%d" % [p, g.turn_number]
	if _goal_cache.has(key):
		return _goal_cache[key]
	var before: String = plan._people
	plan.use_people(str(g.players[p].people_id), _plan_key(g))
	var gs: Array = plan.goals(g, p, self)
	if before != "":
		plan.use_people(before.get_slice("@", 0), before.get_slice("@", 1))
	if _in_step:
		_goal_cache[key] = gs
	return gs


static func _board_preset(g) -> String:
	return str(g.cfg.get("board", {}).get("preset", "standard"))


## Schlüssel für die Planwerte: Brett und Spielerzahl, etwa "gross:3".
static func _plan_key(g) -> String:
	return "%s:%d" % [_board_preset(g), g.players.size()]


func _step(g) -> Dictionary:
	var who := actor(g)
	if _plans(who):
		plan.use_people(str(g.players[who].people_id), _plan_key(g))
	if g.turn_number != _turn_seen:
		_turn_seen = g.turn_number
		actions_this_turn = 0
		traded_this_turn = false
		offers_this_turn = 0
		refusals = {}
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
			if _mistake(g.active):
				return g.steal(g.steal_candidates[rng.randi_range(0, g.steal_candidates.size() - 1)])
			if _plans(g.active):
				return g.steal(_best_victim(g, g.active, g.steal_candidates))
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
			last_reason = ""
			var yes := _accept_trade(g)
			return g.respond_trade(yes, last_reason)
		Game.Phase.MAIN:
			_note_answer(g)
			actions_this_turn += 1
			if actions_this_turn > MAX_ACTIONS_PER_TURN:
				return g.end_turn()
			# Ein Bau zum Sieg geht vor allem anderen, auch vor Absicht-Fehlern.
			var win := _winning_build(g, g.active)
			if not win.is_empty():
				return win
			# Absicht-Fehler: Zug früh beenden, obwohl vielleicht noch etwas ginge; nicht mit so vielen Karten,
			# dass bei einer 7 Abwurf droht (sonst gewinnt bei Leicht vor allem, wer spät abwirft).
			if Res.total(g.players[g.active].res) <= g.discard_limit(g.active) and _mistake(g.active):
				return g.end_turn()
			return _plan_action(g) if _plans(g.active) else _main_action(g)
	return {"ok": false, "err": "Bot: nichts zu tun"}


# --- Bewertung -----------------------------------------------------------------

## Wert eines Bauplatzes: Produktion in Pips (gewichtet je Rohstoff), Zuschlag je neuem Rohstoff,
## dazu der Nutzen eines Hafens. Im Standard sind alle Rohstoffe gleich viel wert; Vorlieben je Volk
## findet tests/evolve.gd.
func _vertex_score(g, v: int, p: int) -> float:
	var s := 0.0
	var seen := {}
	for hi in g.board.vertices[v].hexes:
		var h = g.board.hexes[hi]
		if not h.land or not Res.TERRAIN_RES.has(h.terrain):
			continue
		var pip: float = PIPS.get(int(h.number), 0)
		if hi == g.storm_hex and int(g.players[p].mod("storm_yield_per_building", 0)) == 0:
			pip = floorf(pip / 2.0)
		var r: int = Res.TERRAIN_RES[h.terrain]
		s += pip * _w(g, p, RES_WEIGHT_KEYS[r])
		if not seen.has(r):
			s += _w(g, p, "new_resource")
			seen[r] = true
		if h.terrain == "mountains" and _needs_mountain(g, p):
			s += _w(g, p, "mountain_bonus")
	var hb: int = g.board.vertices[v].harbor
	if hb >= 0:
		s += _harbor_value(g, p, hb) * _w(g, p, "harbor")
	return s + rng.randf() * _w(g, p, "vertex_noise")


## Bergvolk: Der Tiefe Stollen geht nur mit einem eigenen Gebäude am Gebirge.
func _needs_mountain(g, p: int) -> bool:
	return g.players[p].ability().get("id", "") == "deep_shaft" and not g._has_building_at_terrain(p, "mountains")


## Nutzen eines Hafens, den der Spieler noch nicht hat: Kursgewinn, gewichtet mit seiner Produktion.
func _harbor_value(g, p: int, hb: int) -> float:
	if g.has_harbor(p, hb):
		return 0.0
	var harbor = g.board.harbors[hb]
	if int(harbor.resource) < 0:
		# Kursgewinn über alle Rohstoffe (ein 2:1-Hafen deckt nur einen ab).
		var sum := 0.0
		for r in Res.COUNT:
			sum += maxf(0.0, float(g.trade_rate(p, r) - int(harbor.rate)))
		return sum * _w(g, p, "harbor_generic")
	var r := int(harbor.resource)
	var gain := float(g.trade_rate(p, r) - int(harbor.rate))
	if gain <= 0.0:
		return 0.0
	return gain * (_w(g, p, "harbor_specific_base") + _w(g, p, "harbor_specific_prod") * float(_production(g, p)[r]))


## Erwartete Produktion je Rohstoff in Pips (Städte doppelt).
func _production(g, p: int) -> Array:
	var out := [0, 0, 0, 0, 0]
	for v in g.buildings:
		var b = g.buildings[v]
		if b.player != p:
			continue
		for hi in g.board.vertices[v].hexes:
			var h = g.board.hexes[hi]
			if h.land and Res.TERRAIN_RES.has(h.terrain):
				out[Res.TERRAIN_RES[h.terrain]] += PIPS.get(int(h.number), 0) * (2 if b.city else 1)
	return out


func _best_vertex(g, p: int, spots: Array) -> int:
	if spots.size() > 1 and _mistake(p):
		return spots[rng.randi_range(0, spots.size() - 1)]
	var best := -1
	var best_s := -1.0
	# Schwer: Rohstoffe, die noch ganz fehlen, zählen extra (auch bei der zweiten Startsiedlung).
	var fresh: Array = _production(g, p) if _plans(p) else []
	for v in spots:
		var s := _vertex_score(g, v, p)
		if not fresh.is_empty():
			s += _fresh_bonus(g, v, fresh)
		if s > best_s:
			best_s = s
			best = v
	return best


## Zuschlag für Rohstoffe, die der Spieler (prod = Produktion) noch nicht erzeugt.
func _fresh_bonus(g, v: int, prod: Array) -> float:
	var s := 0.0
	var seen := {}
	for hi in g.board.vertices[v].hexes:
		var h = g.board.hexes[hi]
		if h.land and Res.TERRAIN_RES.has(h.terrain):
			var r: int = Res.TERRAIN_RES[h.terrain]
			if prod[r] == 0 and not seen.has(r):
				seen[r] = true
				s += plan.k.start_fresh
	return s


## Kante, deren freies Ende zu einem guten künftigen Bauplatz führt.
func _best_road(g, p: int) -> int:
	var spots: Array = g.valid_road_spots(p)
	if spots.size() > 1 and _mistake(p):
		return spots[rng.randi_range(0, spots.size() - 1)]
	if _plans(p) and not g.is_setup():
		for goal in _goals(g, p):
			if goal.kind == "road":
				return goal.spot
	var best: int = spots[0] if not spots.is_empty() else -1
	var best_s := -1.0
	var reachable := {}
	for v in g.valid_settlement_spots(p):
		reachable[v] = true
	for ei in spots:
		var e = g.board.edges[ei]
		var s := _road_target_score(g, p, ei, reachable)
		if g.players[p].mod("harbor_via_road", false):
			# Dem Seefahrerbund reicht eine Straße an der Hafenecke.
			for v in [e.a, e.b]:
				var hb: int = g.board.vertices[v].harbor
				if hb >= 0:
					s += _w(g, p, "road_harbor") * _harbor_value(g, p, hb)
		s += rng.randf() * _w(g, p, "road_noise")
		if s > best_s:
			best_s = s
			best = ei
	return best


## Wohin führt die Straße? Breitensuche ab ihren Enden über freie Kanten (nicht durch fremde Gebäude)
## bis zu drei Kanten weit; zählt nur Bauplätze, die heute noch nicht erreichbar sind, abgezinst je Schritt.
func _road_target_score(g, p: int, ei: int, reachable: Dictionary) -> float:
	var e = g.board.edges[ei]
	var look := _w(g, p, "road_lookahead")
	var s := 0.0
	var dist := {e.a: 0, e.b: 0}
	var queue: Array = [e.a, e.b]
	while not queue.is_empty():
		var v: int = queue.pop_front()
		var d: int = dist[v]
		if not reachable.has(v) and g._distance_ok(v):
			s = maxf(s, _vertex_score(g, v, p) * pow(look, d))
		if d >= 3:
			continue
		var b = g.buildings.get(v)
		if b != null and b.player != p:
			continue
		for ej in g.board.vertices[v].edges:
			if ej == ei or (g.roads.has(ej) and g.roads[ej] != p):
				continue
			var n: int = g.board.other_end(ej, v)
			if not dist.has(n):
				dist[n] = d + 1
				queue.append(n)
	return s


func _storm_target(g) -> int:
	var me: int = g.active
	var hexes: Array = g.valid_storm_hexes()
	if hexes.size() > 1 and _mistake(me):
		return hexes[rng.randi_range(0, hexes.size() - 1)]
	# Wie ein Mensch: nie aufs eigene Feld und möglichst dorthin, wo es eine Karte zu ziehen gibt, solange
	# ein solches Feld frei ist.
	var fair: Array = hexes.filter(func(hi): return _storm_hits(g, hi, me) == 2)
	if fair.is_empty():
		fair = hexes.filter(func(hi): return _storm_hits(g, hi, me) == 1)
	if not fair.is_empty():
		hexes = fair
	var best: int = hexes[0]
	var best_s := -1000.0
	for hi in hexes:
		var h = g.board.hexes[hi]
		var s := 0.0
		for v in h.vertices:
			if v < 0 or not g.buildings.has(v):
				continue
			var b = g.buildings[v]
			var base := 2.0 if b.city else 1.0
			# Waldläufer verlieren unter dem Sturm weniger (Passiv).
			var lost := maxf(0.0, base - float(g.players[b.player].mod("storm_yield_per_building", 0)))
			var w: float = lost * float(PIPS.get(int(h.number), 0))
			if b.player == me:
				s -= w * _w(g, me, "storm_self")
			else:
				var threat: float = g.public_vp(b.player) * (plan.k.storm_vp if _plans(me) else _w(g, me, "storm_vp"))
				s += w * _w(g, me, "storm_opponent") * (1.0 + threat)
		s += rng.randf() * 0.1
		if s > best_s:
			best_s = s
			best = hi
	return best


## Sturm auf Feld hi für me: 0 = eigenes Gebäude dort oder kein Gegner, 1 = nur Gegner, aber keiner mit
## Karten, 2 = nur Gegner, mindestens einer mit Karten.
func _storm_hits(g, hi: int, me: int) -> int:
	var out := 0
	for v in g.board.hexes[hi].vertices:
		if v < 0 or not g.buildings.has(v):
			continue
		var o: int = g.buildings[v].player
		if o == me:
			return 0
		out = maxi(out, 2 if g.players[o].card_count() > 0 else 1)
	return out


func _discard_choice(g, p: int, n: int) -> Array:
	var hand: Array = g.players[p].res.duplicate()
	var out := Res.empty()
	if _plans(p):
		# Was das Ziel nicht braucht, geht zuerst.
		var target := _target_cost(g, p)
		for k in n:
			var pick := 0
			for r in Res.COUNT:
				if hand[r] > 0 and (hand[pick] == 0 or hand[r] - target[r] > hand[pick] - target[pick]):
					pick = r
			hand[pick] -= 1
			out[pick] += 1
		return out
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
	if _plans(p):
		var gs: Array = _goals(g, p)
		return gs[0].cost if not gs.is_empty() else Res.empty()
	var pl = g.players[p]
	var settle := _cheapest_settlement_cost(g, p)
	if _prefers_settlements(g, p) and not settle.is_empty():
		return settle
	# Kein Siedlungsplatz erreichbar: auf eine Straße sparen, wenn sie näher liegt als eine Stadt
	# (sonst sammelt der Bot nie Holz und Lehm und bleibt bei wenigen Siedlungen stehen).
	if settle.is_empty() and pl.settlements_left > 0 and pl.roads_left > 0 and not g.valid_road_spots(p).is_empty():
		var road: Array = g.cost_of(p, "road")
		if pl.cities_left <= 0 or g.valid_city_spots(p).is_empty() \
				or Res.total(_missing(pl.res, road)) < Res.total(_missing(pl.res, g.cost_of(p, "city"))):
			return road
	if pl.cities_left > 0 and not g.valid_city_spots(p).is_empty():
		return g.cost_of(p, "city")
	if not settle.is_empty():
		return settle
	if not g.dev_deck.is_empty():
		return g.cost_of(p, "dev")
	if pl.roads_left > 0:
		return g.cost_of(p, "road")
	return Res.empty()


## Kosten des billigsten möglichen Siedlungsplatzes (Seefahrerbund: Küste billiger) oder leer.
func _cheapest_settlement_cost(g, p: int) -> Array:
	if g.players[p].settlements_left <= 0:
		return []
	var best: Array = []
	for v in g.valid_settlement_spots(p):
		var c: Array = g.cost_of(p, "settlement", v)
		if best.is_empty() or Res.total(c) < Res.total(best):
			best = c
	return best


## Siedlung oder Stadt als nächstes Ziel? Gewählt wird, was gemessen an den noch fehlenden Karten
## näher liegt. So spielt jedes Volk seine Baukosten aus: Bergvolk (billige Städte) geht früh auf
## Städte, Waldläufer (teure Städte) dehnen sich erst aus.
func _prefers_settlements(g, p: int) -> bool:
	var pl = g.players[p]
	var settle := _cheapest_settlement_cost(g, p)
	if settle.is_empty():
		return false
	if pl.cities_left <= 0 or g.valid_city_spots(p).is_empty():
		return true
	var city: Array = g.cost_of(p, "city")
	var sw := _w(g, p, "settlement_bias")
	var s_score := sw / (1.0 + Res.total(_missing(pl.res, settle)))
	var c_score := 1.0 / (1.0 + Res.total(_missing(pl.res, city)))
	return s_score >= c_score


## Spart der Spieler auf eine Stadt und würde eine Entwicklungskarte sie verzögern?
func _saving_for_city(g, p: int) -> bool:
	var pl = g.players[p]
	if pl.cities_left <= 0 or g.valid_city_spots(p).is_empty() or _prefers_settlements(g, p):
		return false
	var after: Array = pl.res.duplicate()
	var dev: Array = g.cost_of(p, "dev")
	for r in Res.COUNT:
		after[r] -= dev[r]
	return Res.total(_missing(after, g.cost_of(p, "city"))) > Res.total(_missing(pl.res, g.cost_of(p, "city")))


func _missing(have: Array, need: Array) -> Array:
	var m := Res.empty()
	for r in Res.COUNT:
		m[r] = maxi(0, need[r] - have[r])
	return m


func _accept_trade(g) -> bool:
	var t: Dictionary = g.pending_trade
	if not g.trade_target_can_pay():
		# Kein „kann nicht zahlen“: Das verriete bei verdeckten Rohstoffen etwas über die Hand.
		last_reason = ""
		return false
	var me: int = t.to
	if not levels.is_empty():
		var who := "%d:%d" % [me, int(t.from)]
		if int(refusals.get(who, 0)) >= MAX_REFUSALS:
			last_reason = REASON_NO_MORE
			return false
		var v := trade_verdict(g, me, t)
		last_reason = v.reason
		if not v.yes:
			refusals[who] = int(refusals.get(who, 0)) + 1
		return v.yes
	# Grenze gilt fürs Siegziel 10; auf größeren Brettern mitwachsen (15, 20).
	if g.total_vp(t.from) >= _w(g, me, "accept_vp_limit") * float(g.cfg.get("win_points", 10)) / 10.0:
		return false
	var need := _missing(g.players[me].res, _target_cost(g, me))
	for r in Res.COUNT:
		if t.give[r] > 0 and need[r] > 0:
			return true
	return rng.randf() < _w(g, me, "accept_random")


## Faire Antwort im Spiel mit Stufen (auch auf Angebote von Menschen): Jede Karte zählt doppelt, wenn
## der Computer sie für sein nächstes Ziel braucht, sonst einfach; Karten, die er übrig hat, gibt er
## leichter her. Angenommen wird nur, wenn er etwas Gebrauchtes bekommt und es sich lohnt. Mittel und
## Schwer geben nie mehr Karten her, als sie bekommen; wer allein führt, muss sogar draufzahlen. Wer kurz
## vor dem Sieg steht, bekommt nichts. Liefert {yes, reason}; reason steht im Protokoll.
func trade_verdict(g, me: int, t: Dictionary) -> Dictionary:
	if g.total_vp(t.from) >= int(g.cfg.get("win_points", 10)) - 2:
		return {"yes": false, "reason": "hilft niemandem kurz vor dem Sieg"}
	var easy: bool = levels.get(me, "") == "easy"
	var have: Array = g.players[me].res
	var target := _target_cost(g, me)
	var need := _missing(have, target)
	var gain := 0.0
	var loss := 0.0
	var wanted: Array = []
	for r in Res.COUNT:
		var useful := mini(int(t.give[r]), need[r])
		gain += 2.0 * useful + 0.75 * (int(t.give[r]) - useful)
		if useful > 0:
			wanted.append(Res.NAMES[r])
		var cheap := mini(int(t.want[r]), maxi(0, have[r] - int(target[r])))
		loss += (0.75 if easy else 1.0) * cheap + 2.0 * (int(t.want[r]) - cheap)
	if wanted.is_empty():
		# Leicht nimmt manchmal trotzdem an.
		if easy and loss <= gain and rng.randf() < 0.3:
			return {"yes": true, "reason": "nimmt es einfach mal"}
		return {"yes": false, "reason": "braucht nichts davon"}
	if not easy:
		var extra := Res.total(t.give) - Res.total(t.want)
		if extra < 1 and g.public_vp(t.from) >= LEADER_VP and _leads(g, t.from):
			return {"yes": false, "reason": "gibt dem Führenden nichts ohne Aufpreis"}
		if extra < 0 or gain <= loss:
			return {"yes": false, "reason": "will dafür nicht so viel hergeben"}
	elif gain < loss:
		return {"yes": false, "reason": "will dafür nicht so viel hergeben"}
	return {"yes": true, "reason": "braucht " + ", ".join(wanted)}


## Hat p sichtbar mehr Siegpunkte als jeder andere?
func _leads(g, p: int) -> bool:
	for o in g.players:
		if o.index != p and g.public_vp(o.index) >= g.public_vp(p):
			return false
	return true


## Gezielte 1:1-Anfrage im Spiel mit Stufen: nur an Mitspieler, die den Wunsch übrig haben und das
## Angebotene gerade brauchen, nie an den Führenden, und nach einer Absage eine Runde lang nicht
## wieder. Bevorzugt, wer am weitesten hinten liegt. {} = niemand passt, kein Angebot.
func _find_offer(g, p: int, target: Array) -> Dictionary:
	var have: Array = g.players[p].res
	var need := _missing(have, target)
	var best := {}
	var best_s := -1000.0
	for o in g.players:
		var to: int = o.index
		if to == p or _leads(g, to) or g.turn_number - int(_rejected.get("%d:%d" % [p, to], -1000)) <= g.players.size():
			continue
		var theirs := _target_cost(g, to)
		for want in Res.COUNT:
			if need[want] <= 0 or o.res[want] <= theirs[want]:
				continue
			for r in Res.COUNT:
				if r == want or have[r] <= target[r] or o.res[r] >= theirs[r]:
					continue
				var t := {"from": p, "to": to, "give": Res.empty(), "want": Res.empty()}
				t.give[r] = 1
				t.want[want] = 1
				if not trade_verdict(g, to, t).yes:
					continue
				var s: float = have[r] - target[r] - 2.0 * g.public_vp(to)
				if s > best_s:
					best_s = s
					best = t
	return best


## Merkt sich eine Absage auf die letzte eigene Anfrage (der Wunsch kam nicht an).
func _note_answer(g) -> void:
	if _asked.is_empty():
		return
	if g.active == int(_asked.from) and g.turn_number == int(_asked.turn) and g.players[g.active].res[_asked.want] <= int(_asked.had):
		_rejected["%d:%d" % [_asked.from, _asked.to]] = g.turn_number
	_asked = {}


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

	# Volksfähigkeit (Zufall nur, wenn ability_use < 1: so bleibt der Standard-Bot unverändert)
	var use_ability := _w(g, p, "ability_use")
	if g.ability_block_reason(p) == "" and (use_ability >= 1.0 or rng.randf() < use_ability):
		var r2 := _try_ability(g, p)
		if r2.ok:
			return r2

	# Bauen: Stadt > Siedlung > Entwicklung > Straße (Waldläufer: Siedlung zuerst)
	if _prefers_settlements(g, p):
		var aff0: Array = g.affordable_settlement_spots(p)
		if not aff0.is_empty():
			return g.build_settlement(_best_vertex(g, p, aff0))
	if pl.cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")):
		var cs: Array = g.valid_city_spots(p)
		if not cs.is_empty():
			return g.build_city(_best_vertex(g, p, cs))
	var aff: Array = g.affordable_settlement_spots(p)
	if not aff.is_empty():
		return g.build_settlement(_best_vertex(g, p, aff))
	var target := _target_cost(g, p)
	var want_settlement: bool = pl.settlements_left > 0 and not g.valid_settlement_spots(p).is_empty()
	if not g.dev_deck.is_empty() and g.can_afford(p, g.cost_of(p, "dev")):
		var dev_saving := _w(g, p, "dev_while_saving")
		# Keine Entwicklungskarte, wenn sie eine angesparte Stadt verzögert (gleiche Rohstoffe).
		if not _saving_for_city(g, p) and (not want_settlement or _army_chase(g, p) or (dev_saving > 0.0 and rng.randf() < dev_saving)):
			return g.buy_dev()
	# Stufe der Volksfähigkeit: wie eine Entwicklungskarte, nicht auf Kosten einer angesparten Stadt.
	if g.ability_level_block_reason(p) == "" and not _saving_for_city(g, p):
		return g.buy_ability_level()
	if pl.roads_left > 0 and g.can_afford(p, g.cost_of(p, "road")) and not g.valid_road_spots(p).is_empty():
		if not want_settlement or rng.randf() < _w(g, p, "road_while_saving"):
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
			var offer := _w(g, p, "player_trade")
			if not levels.is_empty():
				if offers_this_turn < MAX_OFFERS.get(levels.get(p, ""), 1):
					offers_this_turn += 1
					var t := _find_offer(g, p, target)
					if not t.is_empty():
						var w: int = t.want.find(1)
						_asked = {"from": p, "to": t.to, "want": w, "had": pl.res[w], "turn": g.turn_number}
						return g.propose_trade(t.to, t.give, t.want)
			elif not traded_this_turn and (offer >= 1.0 or rng.randf() < offer):
				traded_this_turn = true
				for r in Res.COUNT:
					if r != want and pl.res[r] - target[r] >= 1:
						var give := Res.empty()
						give[r] = 1
						var get_arr := Res.empty()
						get_arr[want] = 1
						# Nur an Mitspieler, die den Wunsch bezahlen können; kann es keiner, kein Angebot.
						var partners: Array = g.trade_partners(get_arr)
						if partners.is_empty():
							break
						var to: int = partners[rng.randi_range(0, partners.size() - 1)]
						return g.propose_trade(to, give, get_arr)
	# Vor dem Zugende: Wer bei einer 7 abwerfen müsste, gibt die Karten lieber aus.
	return _end_turn(g, p)


## Zug der Stufe Schwer: bestes Ziel bauen; Zweitbestes nur, wenn es das beste nicht verzögert; sonst
## erst mit Mitspielern, dann mit der Bank darauf hinarbeiten.
func _plan_action(g) -> Dictionary:
	var p: int = g.active
	var pl = g.players[p]
	var r := _plan_dev(g, p)
	if not r.is_empty():
		return r
	if g.ability_block_reason(p) == "":
		r = _try_ability(g, p)
		if r.ok:
			return r
	var gs: Array = _goals(g, p)
	if gs.is_empty():
		return _end_turn(g, p)
	# Fehlt nur noch ein Bau zum Sieg, zählt nichts anderes.
	var left: int = int(g.cfg.get("win_points", 10)) - g.total_vp(p)
	for goal in gs:
		if g.can_afford(p, goal.cost) and ((left <= 1 and goal.kind in ["settlement", "city"]) or (left <= 2 and goal.get("title", false))):
			return _do_goal(g, goal)
	var best: Dictionary = gs[0]
	var prod := _production(g, p)
	var rates: Array = range(Res.COUNT).map(func(x): return g.trade_rate(p, x))
	var full: bool = Res.total(pl.res) > g.discard_limit(p)
	for goal in gs:
		var pay: Array = g.cost_of(p, "road") if goal.kind == "road" else goal.cost
		if not g.can_afford(p, pay):
			continue
		if goal == best or full:
			return _do_goal(g, goal)
		var rest: Array = range(Res.COUNT).map(func(x): return pl.res[x] - pay[x])
		if Planner.eta(rest, best.cost, prod, rates, g.players.size()) <= best.eta + plan.k.slack:
			return _do_goal(g, goal)
	# Stufe der Volksfähigkeit kaufen, wenn das beste Ziel dadurch nicht später kommt (oder sonst Abwurf droht).
	if g.ability_level_block_reason(p) == "":
		var lc: Array = g.ability_level_cost(p)
		var left_res: Array = range(Res.COUNT).map(func(x): return pl.res[x] - lc[x])
		if full or Planner.eta(left_res, best.cost, prod, rates, g.players.size()) <= best.eta:
			return g.buy_ability_level()
	var target: Array = best.cost
	var need := _missing(pl.res, target)
	if Res.total(need) == 0:
		return _end_turn(g, p)
	if offers_this_turn < MAX_OFFERS.hard:
		offers_this_turn += 1
		var t := _find_offer(g, p, target)
		if not t.is_empty():
			var w: int = t.want.find(1)
			_asked = {"from": p, "to": t.to, "want": w, "had": pl.res[w], "turn": g.turn_number}
			return g.propose_trade(t.to, t.give, t.want)
	# Bank: was am seltensten kommt, zuerst; gegeben wird, wovon am meisten übrig ist.
	var want := -1
	for x in Res.COUNT:
		if need[x] > 0 and g.bank[x] > 0 and (want < 0 or prod[x] < prod[want]):
			want = x
	var give := -1
	for x in Res.COUNT:
		if pl.res[x] - target[x] >= rates[x] and (give < 0 or pl.res[x] - target[x] - rates[x] > pl.res[give] - target[give] - rates[give]):
			give = x
	if want >= 0 and give >= 0:
		return g.bank_trade(give, want)
	return _end_turn(g, p)


## Siedlung oder Stadt, die p sofort zum Sieg bringt (bester Platz), sonst {}.
func _winning_build(g, p: int) -> Dictionary:
	var gain: int = int(g.cfg.get("win_points", 10)) - g.total_vp(p)
	if gain > 1:
		return {}
	var aff: Array = g.affordable_settlement_spots(p)
	if not aff.is_empty():
		return g.build_settlement(aff[0])
	if g.players[p].cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")):
		var cs: Array = g.valid_city_spots(p)
		if not cs.is_empty():
			return g.build_city(cs[0])
	return {}


## Vor dem Zugende mit mehr Karten als der Abwurfgrenze: lieber eine Straße oder Entwicklungskarte als
## bei einer 7 die Hälfte verlieren. {} = nichts zu bauen.
func _spend_before_end(g, p: int) -> Dictionary:
	var pl = g.players[p]
	if Res.total(pl.res) <= g.discard_limit(p):
		return {}
	if pl.roads_left > 0 and g.can_afford(p, g.cost_of(p, "road")) and not g.valid_road_spots(p).is_empty():
		return g.build_road(_best_road(g, p))
	if not g.dev_deck.is_empty() and g.can_afford(p, g.cost_of(p, "dev")):
		return g.buy_dev()
	return {}


func _end_turn(g, p: int) -> Dictionary:
	var spend := _spend_before_end(g, p)
	return spend if not spend.is_empty() else g.end_turn()


func _do_goal(g, goal: Dictionary) -> Dictionary:
	match goal.kind:
		"settlement":
			return g.build_settlement(goal.spot)
		"city":
			return g.build_city(goal.spot)
		"road":
			return g.build_road(goal.spot)
	return g.buy_dev()


## Opfer für Sturm und Kaperfahrt: wer vorne liegt, dazu die Aussicht auf eine brauchbare Karte.
func _best_victim(g, p: int, from: Array) -> int:
	var need := _missing(g.players[p].res, _target_cost(g, p))
	var best: int = from[0]
	var best_s := -1.0
	for c in from:
		var useful := 0
		for r in Res.COUNT:
			if need[r] > 0:
				useful += g.players[c].res[r]
		var s: float = g.public_vp(c) + plan.k.victim_card * useful / maxi(1, g.players[c].card_count())
		if s > best_s:
			best_s = s
			best = c
	return best


## Entwicklungskarten der Stufe Schwer: Monopol und Fund, wenn sie das Ziel fertig machen oder viel bringen,
## Wächter sofort (Sturm, Karte, Stärkste Wache), Wegebau für ein Straßenziel.
func _plan_dev(g, p: int) -> Dictionary:
	var playable: Array = g.playable_dev_types(p)
	if playable.is_empty():
		return {}
	var gs: Array = _goals(g, p)
	var target: Array = gs[0].cost if not gs.is_empty() else Res.empty()
	var need := _missing(g.players[p].res, target)
	var lack := Res.total(need)
	if playable.has("monopoly"):
		var best := 0
		var best_s := 0.0
		for r in Res.COUNT:
			var n := 0
			for o in g.players:
				if o.index != p:
					n += o.res[r]
			var s := n + 1.0 * mini(n, need[r])
			if s > best_s:
				best_s = s
				best = r
		if best_s >= plan.k.monopoly:
			return g.play_dev("monopoly", {"res": best})
	if playable.has("discovery") and lack > 0 and lack <= 2:
		var picks: Array = []
		for r in Res.COUNT:
			for i in need[r]:
				picks.append(r)
		if picks.size() < 2:
			picks.append(Res.ORE)
		var res: Dictionary = g.play_dev("discovery", {"res": picks})
		if res.ok:
			return res
	if playable.has("guard"):
		return g.play_dev("guard")
	if playable.has("road_building") and g.players[p].roads_left > 0 and not g.valid_road_spots(p).is_empty() \
			and gs.any(func(x): return x.kind == "road"):
		return g.play_dev("road_building")
	return {}


## Fehlen p höchstens ARMY_CHASE Wächter (ausgespielte und auf der Hand) zur Stärksten Wache?
func _army_chase(g, p: int) -> bool:
	var gap := int(ARMY_CHASE.get(levels.get(p, ""), -1))
	var holder: int = g.largest_army_holder
	if gap < 0 or holder == p:
		return false
	var need := int(g.cfg.get("largest_army_min", 3))
	if holder >= 0:
		need = maxi(need, g.players[holder].played_guards + 1)
	var pl = g.players[p]
	return need - pl.played_guards - pl.dev_count("guard") <= gap


func _try_dev(g, p: int, playable: Array) -> Dictionary:
	if playable.has("guard"):
		var hurt := false
		var h = g.board.hexes[g.storm_hex]
		for v in h.vertices:
			if v >= 0 and g.buildings.has(v) and g.buildings[v].player == p:
				hurt = true
		if hurt or _army_chase(g, p) or rng.randf() < _w(g, p, "guard_random"):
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
		if best_n >= _w(g, p, "monopoly_min"):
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
