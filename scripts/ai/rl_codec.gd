extends RefCounted
## Übersetzt eine Partie für ein lernendes Netz: Beobachtung (Zahlenvektor aus Sicht eines Spielers),
## Maske der gültigen Aktionen und Ausführung einer Aktionsnummer. Nur öffentliche Informationen plus
## die eigene Hand. Die Regeln selbst bleiben in scripts/core/game.gd.
## Ein Codec gehört zu genau einer Partie (er merkt sich Zugzähler und angefangene Abwürfe).
## Liegt unter scripts/, damit ein trainiertes Netz später auch als Computergegner laufen kann.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")

const PIPS := {2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 8: 5, 9: 4, 10: 3, 11: 2, 12: 1}
const TERRAINS: Array[String] = ["forest", "hills", "pasture", "fields", "mountains", "desert"]
const PHASE_COUNT := 10
## Höchstens so viele Aktionen in der Hauptphase je Zug, danach bleibt nur „Zug beenden“.
const MAX_MAIN_ACTIONS := 30
const SEATS := 4

# Feste Aktionen
const A_ROLL := 0
const A_END := 1  # Zug beenden bzw. Gratis-Straßen beenden
const A_BUY_DEV := 2
const A_GUARD := 3
const A_ROAD_BUILDING := 4
const A_ABILITY := 5  # Fähigkeit ohne Auswahl (Tiefer Stollen, Pfadfinder)
const A_ACCEPT := 6
const A_DECLINE := 7
const A_BUY_LEVEL := 8  # nächste Stufe der Volksfähigkeit kaufen
const FIXED := 9
const PAIRS := 20  # (geben, bekommen) mit geben != bekommen
const DISCOVERY := 15  # ungeordnete Paare mit Wiederholung aus 5 Rohstoffen

var g
var peoples: Array = []
var n_land := 0
var n_vert := 0
var n_edge := 0
# Abschnitte im Aktionsraum
var off_discovery := 0
var off_monopoly := 0
var off_bank := 0
var off_market := 0
var off_target := 0
var off_discard := 0
var off_offer := 0
var off_settle := 0
var off_city := 0
var off_road := 0
var off_storm := 0
var n_actions := 0
var obs_size := 0

var _turn_seen := -1
var _main_actions := 0
var _offered := false
var _discard_pick: Array = Res.empty()
var _discovery_pairs: Array = []


func _init(game) -> void:
	g = game
	peoples = g.cfg.get("peoples", {}).keys()
	n_land = g.board.land_hexes().size()
	n_vert = g.board.vertices.size()
	n_edge = g.board.edges.size()
	for a in Res.COUNT:
		for b in range(a, Res.COUNT):
			_discovery_pairs.append([a, b])
	off_discovery = FIXED
	off_monopoly = off_discovery + DISCOVERY
	off_bank = off_monopoly + Res.COUNT
	off_market = off_bank + PAIRS
	off_target = off_market + PAIRS
	off_discard = off_target + SEATS - 1
	off_offer = off_discard + Res.COUNT
	off_settle = off_offer + PAIRS * (SEATS - 1)
	off_city = off_settle + n_vert
	off_road = off_city + n_vert
	off_storm = off_road + n_edge
	n_actions = off_storm + n_land
	obs_size = observe(0).size()


## Wer gerade entscheiden muss (auch außerhalb des eigenen Zugs: Abwerfen, Handelsantwort).
func actor() -> int:
	match g.phase:
		Game.Phase.DISCARD:
			return g.discarding_player()
		Game.Phase.TRADE_PENDING:
			return int(g.pending_trade.to)
		Game.Phase.GAME_OVER:
			return -1
	return g.active


static func pair_index(give: int, get_res: int) -> int:
	return give * (Res.COUNT - 1) + (get_res if get_res < give else get_res - 1)


static func pair_of(i: int) -> Array:
	var give := i / (Res.COUNT - 1)
	var k := i % (Res.COUNT - 1)
	return [give, k if k < give else k + 1]


func _sync_turn() -> void:
	if g.turn_number != _turn_seen:
		_turn_seen = g.turn_number
		_main_actions = 0
		_offered = false


func _seat(p: int, rel: int) -> int:
	return (p + rel) % g.players.size()


func _rel(p: int, other: int) -> int:
	return (other - p + g.players.size()) % g.players.size()


# --- Maske -----------------------------------------------------------------------

## 1 = Aktion gültig für Spieler p. Ist p nicht am Zug, ist alles 0.
func mask(p: int) -> PackedByteArray:
	_sync_turn()
	var m := PackedByteArray()
	m.resize(n_actions)
	if p != actor():
		return m
	var pl = g.players[p]
	match g.phase:
		Game.Phase.SETUP_SETTLEMENT:
			for v in g.valid_settlement_spots(p):
				m[off_settle + v] = 1
		Game.Phase.SETUP_ROAD:
			for e in g.valid_road_spots(p):
				m[off_road + e] = 1
		Game.Phase.ROLL:
			m[A_ROLL] = 1
		Game.Phase.DISCARD:
			for r in Res.COUNT:
				if pl.res[r] - _discard_pick[r] > 0:
					m[off_discard + r] = 1
		Game.Phase.MOVE_STORM:
			for hi in g.valid_storm_hexes():
				m[off_storm + hi] = 1
		Game.Phase.STEAL:
			for c in g.steal_candidates:
				m[off_target + _rel(p, c) - 1] = 1
		Game.Phase.ROAD_BUILDING:
			m[A_END] = 1
			for e in g.valid_road_spots(p):
				m[off_road + e] = 1
		Game.Phase.TRADE_PENDING:
			m[A_DECLINE] = 1
			if g.trade_target_can_pay():
				m[A_ACCEPT] = 1
		Game.Phase.MAIN:
			m[A_END] = 1
			if _main_actions < MAX_MAIN_ACTIONS:
				_mask_main(p, m)
	return m


func _mask_main(p: int, m: PackedByteArray) -> void:
	var pl = g.players[p]
	for v in g.affordable_settlement_spots(p):
		m[off_settle + v] = 1
	if pl.cities_left > 0 and g.can_afford(p, g.cost_of(p, "city")):
		for v in g.valid_city_spots(p):
			m[off_city + v] = 1
	if pl.roads_left > 0 and g.can_afford(p, g.cost_of(p, "road")):
		for e in g.valid_road_spots(p):
			m[off_road + e] = 1
	if not g.dev_deck.is_empty() and g.can_afford(p, g.cost_of(p, "dev")):
		m[A_BUY_DEV] = 1
	if g.ability_level_block_reason(p) == "":
		m[A_BUY_LEVEL] = 1
	var playable: Array = g.playable_dev_types(p)
	if playable.has("guard"):
		m[A_GUARD] = 1
	if playable.has("road_building") and pl.roads_left > 0 and not g.valid_road_spots(p).is_empty():
		m[A_ROAD_BUILDING] = 1
	if playable.has("discovery"):
		for i in _discovery_pairs.size():
			var need := Res.empty()
			for r in _discovery_pairs[i]:
				need[r] += 1
			if Res.covers(g.bank, need):
				m[off_discovery + i] = 1
	if playable.has("monopoly"):
		for r in Res.COUNT:
			m[off_monopoly + r] = 1
	if g.ability_block_reason(p) == "":
		match pl.ability().get("id", ""):
			"market_day":
				var n: int = g.ability_amount(p)
				for i in PAIRS:
					var pr := pair_of(i)
					if pl.res[pr[0]] >= n and g.bank[pr[1]] >= n:
						m[off_market + i] = 1
			"privateer":
				for t in g.privateer_targets(p):
					m[off_target + _rel(p, t) - 1] = 1
			"deep_shaft", "pathfinder":
				m[A_ABILITY] = 1
	for i in PAIRS:
		var pr := pair_of(i)
		if pl.res[pr[0]] >= g.trade_rate(p, pr[0]) and g.bank[pr[1]] >= 1:
			m[off_bank + i] = 1
	if not _offered:
		for i in PAIRS:
			var pr := pair_of(i)
			if pl.res[pr[0]] >= 1:
				for k in SEATS - 1:
					# Nur an Mitspieler, die den Wunsch (1 Karte von pr[1]) bezahlen können.
					if k + 1 < g.players.size() and g.players[_seat(p, k + 1)].res[pr[1]] >= 1:
						m[off_offer + i * (SEATS - 1) + k] = 1


# --- Aktion ----------------------------------------------------------------------

## Führt Aktion a für Spieler p aus. Liefert das Ergebnis der Spiellogik ({ok, err}).
func apply(p: int, a: int) -> Dictionary:
	_sync_turn()
	if p != actor():
		return {"ok": false, "err": "Spieler %d ist nicht am Zug." % p}
	if a < 0 or a >= n_actions:
		return {"ok": false, "err": "Ungültige Aktionsnummer %d." % a}
	if g.phase == Game.Phase.MAIN and a != A_END:
		if _main_actions >= MAX_MAIN_ACTIONS:
			return {"ok": false, "err": "Zu viele Aktionen in diesem Zug."}
		_main_actions += 1
	var r := _apply(p, a)
	return r


func _apply(p: int, a: int) -> Dictionary:
	match g.phase:
		Game.Phase.SETUP_SETTLEMENT:
			if a >= off_settle and a < off_city:
				return g.place_setup_settlement(a - off_settle)
		Game.Phase.SETUP_ROAD:
			if a >= off_road and a < off_storm:
				return g.place_setup_road(a - off_road)
		Game.Phase.ROLL:
			if a == A_ROLL:
				return g.roll()
		Game.Phase.DISCARD:
			return _apply_discard(p, a)
		Game.Phase.MOVE_STORM:
			if a >= off_storm:
				return g.move_storm(a - off_storm)
		Game.Phase.STEAL:
			if a >= off_target and a < off_discard:
				return g.steal(_seat(p, a - off_target + 1))
		Game.Phase.ROAD_BUILDING:
			if a == A_END:
				return g.finish_free_roads()
			if a >= off_road and a < off_storm:
				return g.build_free_road(a - off_road)
		Game.Phase.TRADE_PENDING:
			if a == A_ACCEPT or a == A_DECLINE:
				return g.respond_trade(a == A_ACCEPT)
		Game.Phase.MAIN:
			return _apply_main(p, a)
	return {"ok": false, "err": "Aktion %d passt nicht zur Phase %d." % [a, g.phase]}


func _apply_discard(p: int, a: int) -> Dictionary:
	if a < off_discard or a >= off_offer:
		return {"ok": false, "err": "Jetzt muss abgeworfen werden."}
	var r := a - off_discard
	if g.players[p].res[r] - _discard_pick[r] <= 0:
		return {"ok": false, "err": "Diesen Rohstoff hast du nicht mehr."}
	_discard_pick[r] += 1
	if Res.total(_discard_pick) < int(g.discard_needed[p]):
		return {"ok": true, "err": ""}
	var pick: Array = _discard_pick
	_discard_pick = Res.empty()
	return g.discard(p, pick)


func _apply_main(p: int, a: int) -> Dictionary:
	if a == A_END:
		return g.end_turn()
	if a == A_BUY_DEV:
		return g.buy_dev()
	if a == A_BUY_LEVEL:
		return g.buy_ability_level()
	if a == A_GUARD:
		return g.play_dev("guard")
	if a == A_ROAD_BUILDING:
		return g.play_dev("road_building")
	if a == A_ABILITY:
		return g.use_ability({})
	if a >= off_discovery and a < off_monopoly:
		return g.play_dev("discovery", {"res": _discovery_pairs[a - off_discovery].duplicate()})
	if a >= off_monopoly and a < off_bank:
		return g.play_dev("monopoly", {"res": a - off_monopoly})
	if a >= off_bank and a < off_market:
		var pr := pair_of(a - off_bank)
		return g.bank_trade(pr[0], pr[1])
	if a >= off_market and a < off_target:
		var pm := pair_of(a - off_market)
		return g.use_ability({"give": pm[0], "get": pm[1]})
	if a >= off_target and a < off_discard:
		return g.use_ability({"victim": _seat(p, a - off_target + 1)})
	if a >= off_offer and a < off_settle:
		var i := a - off_offer
		var po := pair_of(i / (SEATS - 1))
		var give := Res.empty()
		give[po[0]] = 1
		var want := Res.empty()
		want[po[1]] = 1
		_offered = true
		return g.propose_trade(_seat(p, i % (SEATS - 1) + 1), give, want)
	if a >= off_settle and a < off_city:
		return g.build_settlement(a - off_settle)
	if a >= off_city and a < off_road:
		return g.build_city(a - off_city)
	if a >= off_road and a < off_storm:
		return g.build_road(a - off_road)
	return {"ok": false, "err": "Aktion %d geht in der Hauptphase nicht." % a}


# --- Beobachtung -----------------------------------------------------------------

## Zustand aus Sicht von Spieler p: eigene Hand offen, von den anderen nur Öffentliches.
## Spieler werden relativ zu p geordnet (0 = p selbst, 1 = nächster in Zugreihenfolge, …).
func observe(p: int) -> PackedFloat32Array:
	_sync_turn()
	var o := PackedFloat32Array()
	var n: int = g.players.size()
	# Felder
	for hi in n_land:
		var h = g.board.hexes[hi]
		for t in TERRAINS:
			o.append(1.0 if h.terrain == t else 0.0)
		o.append(float(PIPS.get(int(h.number), 0)) / 5.0)
		# Genaue Zahl: 4 und 10 haben gleich viele Punkte, würfeln aber nicht zusammen.
		o.append(float(int(h.number)) / 12.0)
		o.append(1.0 if hi == g.storm_hex else 0.0)
	# Ecken: Gebäude (relativer Besitzer × Siedlung/Stadt), Hafen, Küste
	for v in n_vert:
		var own := -1
		var city := false
		if g.buildings.has(v):
			own = _rel(p, g.buildings[v].player)
			city = g.buildings[v].city
		for k in SEATS:
			o.append(1.0 if own == k and not city else 0.0)
		for k in SEATS:
			o.append(1.0 if own == k and city else 0.0)
		var hb: int = g.board.vertices[v].harbor
		var hres := -2
		if hb >= 0:
			hres = int(g.board.harbors[hb].resource)
		o.append(1.0 if hres == -1 else 0.0)
		for r in Res.COUNT:
			o.append(1.0 if hres == r else 0.0)
		o.append(1.0 if g.board.vertices[v].coastal else 0.0)
	# Kanten: Straßen (relativer Besitzer)
	for e in n_edge:
		var owner := _rel(p, int(g.roads[e])) if g.roads.has(e) else -1
		for k in SEATS:
			o.append(1.0 if owner == k else 0.0)
	# Phase
	for ph in PHASE_COUNT:
		o.append(1.0 if g.phase == ph else 0.0)
	# Eigene Lage
	var me = g.players[p]
	for r in Res.COUNT:
		o.append(float(me.res[r]) / 10.0)
	for t in Res.DEV_TYPES:
		o.append(float(me.dev_count(t)) / 3.0)
	var playable: Array = g.playable_dev_types(p)
	for t in ["guard", "road_building", "discovery", "monopoly"]:
		o.append(1.0 if playable.has(t) else 0.0)
	for r in Res.COUNT:
		o.append(float(g.trade_rate(p, r)) / 4.0)
	# Punkte relativ zum Siegziel des Bretts (10 / 15 / 20), damit 1.0 überall „gewonnen“ heißt.
	var goal := float(maxi(1, int(g.cfg.get("win_points", 10))))
	o.append(float(g.total_vp(p)) / goal)
	o.append(1.0 if me.dev_played_this_turn else 0.0)
	o.append(1.0 if g.ability_block_reason(p) == "" else 0.0)
	o.append(float(_main_actions) / float(MAX_MAIN_ACTIONS))
	o.append(1.0 if _offered else 0.0)
	for r in Res.COUNT:
		o.append(float(_discard_pick[r]) / 5.0)
	o.append(float(g.discard_needed.get(p, 0)) / 10.0 if g.phase == Game.Phase.DISCARD else 0.0)
	# Alle Spieler relativ zu p (öffentliche Werte)
	for k in SEATS:
		if k >= n:
			for i in peoples.size() + 10:
				o.append(0.0)
			continue
		var q: int = _seat(p, k)
		var pl = g.players[q]
		for id in peoples:
			o.append(1.0 if pl.people_id == id else 0.0)
		o.append(float(g.public_vp(q)) / goal)
		o.append(float(pl.card_count()) / 10.0)
		o.append(float(pl.dev_cards.size()) / 5.0)
		o.append(float(pl.played_guards) / 5.0)
		o.append(float(pl.roads_left) / 15.0)
		o.append(float(pl.settlements_left) / 5.0)
		o.append(float(pl.cities_left) / 4.0)
		o.append(1.0 if g.longest_road_holder == q else 0.0)
		o.append(1.0 if g.largest_army_holder == q else 0.0)
		var cd: int = g.ability_cooldown(q)
		o.append(float(pl.ability_charge) / float(cd) if cd > 0 else 0.0)
	# Bank und Stapel
	var per := float(g.cfg.get("bank_per_resource", 19))
	for r in Res.COUNT:
		o.append(float(g.bank[r]) / per)
	o.append(float(g.dev_deck.size()) / 25.0)
	o.append(minf(float(g.turn_number) / 100.0, 2.0))
	# Offenes Handelsangebot und Diebstahlziele
	var t: Dictionary = g.pending_trade
	for r in Res.COUNT:
		o.append(float(t.give[r]) if not t.is_empty() else 0.0)
	for r in Res.COUNT:
		o.append(float(t.want[r]) if not t.is_empty() else 0.0)
	for k in SEATS:
		o.append(1.0 if not t.is_empty() and k < n and _seat(p, k) == int(t.from) else 0.0)
	for k in SEATS:
		o.append(1.0 if g.phase == Game.Phase.STEAL and k < n and g.steal_candidates.has(_seat(p, k)) else 0.0)
	return o
