extends RefCounted
## Plan der Stufe „Schwer“: bewertet alle Ziele (Siedlung, Straßen zum Bauplatz, Stadt, Längster Handelsweg,
## Entwicklungskarten mit Stärkster Wache) nach Nutzen je Wartezeit. bot.gd fragt nur das beste Ziel ab.
## Ein Ziel ist {kind, cost, value, eta, spot}: kind = "settlement" | "city" | "road" | "dev",
## cost = Gesamtkosten bis zum Nutzen, eta = geschätzte Runden, spot = Ecke bzw. erste Kante.

const Res = preload("res://scripts/core/res.gd")

## Stellschrauben (tests/ki_sim.gd: --plan=schlüssel:wert zum Ausprobieren).
const DEFAULTS := {
	"pip": 0.16,  # Nutzen eines Produktionspunkts am Anfang, in Siegpunkten
	"new_res": 0.25,  # Rohstoff, den der Spieler noch nicht erzeugt
	"harbor": 0.06,  # je Punkt Hafennutzen (bot.gd)
	"wait": 1.5,  # Runden, die jedes Ziel mindestens „kostet“
	"steal": 0.12,  # Wächter: Sturm weg und eine Karte
	"deny": 0.5,  # Titel einem anderen abnehmen, je Siegpunkt
	"dev_extra": 0.5,  # Fund, Monopol, Wegebau
	"noise": 0.5,  # Schwankung der Bewertung, damit Schwer schlagbar und nicht berechenbar ist
	"slack": 0.5,  # so viele Runden darf ein Nebenziel das beste verzögern
	"start_fresh": 1.5,  # Bauplatz: je Rohstoff, der noch ganz fehlt (in Feldpunkten)
	"storm_vp": 0.3,  # Sturm: wie stark Führende bevorzugt werden
	"victim_card": 2.0,  # Opfer: brauchbare Karten gegen Siegpunkte
	"monopoly": 5.0,  # ab so viel Nutzen wird das Handelsmonopol gespielt
}

## Abweichungen je Volk, damit bei vier Schweren jedes Volk gleich oft gewinnt (tests/ki_sim.gd
## --levels=hard, 3 und 4 Spieler, Stand 22.12.2026 mit Markttag alle 5 Züge). Gelten nur für die Stufe
## Schwer, nicht für die Volkswerte. noise: mehr = schwächer.
const PEOPLE := {"seefahrerbund": {"noise": 1.25}, "bergvolk": {"noise": 1.0}, "waldlaeufer": {"pip": 0.24, "wait": 1.0, "noise": 0.4}, "handelsliga": {"wait": 1.0, "pip": 0.2, "noise": 0.3}}

## Zusätzliche Abweichungen je Brett-Preset (nach PEOPLE angewandt, auch zu dritt): Messung 23.12.2026 mit
## Siegziel 15 / 20 und den Volkswerten je Brett aus data/balance.json (tests/ki_sim.gd --levels=hard).
const PEOPLE_BOARD := {"gross": {"seefahrerbund": {"noise": 1.2}, "bergvolk": {"noise": 0.85}, "handelsliga": {"noise": 0.3}, "waldlaeufer": {"noise": 0.6}}, "riesig": {"waldlaeufer": {"noise": 0.6}, "seefahrerbund": {"noise": 1.2}, "handelsliga": {"noise": 0.5}, "bergvolk": {"noise": 1.2}}}

## Zu dritt zusätzlich (nach PEOPLE_BOARD, Schlüssel "Brett:3"): Messung 23.12.2026 zu dritt je Brett.
const PEOPLE_PLAYERS := {"standard:3": {"waldlaeufer": {"noise": 0.8}, "seefahrerbund": {"noise": 0.9}}, "gross:3": {"seefahrerbund": {"noise": 1.0}, "handelsliga": {"noise": 0.5}}, "riesig:3": {"waldlaeufer": {"noise": 1.0}, "seefahrerbund": {"noise": 0.9}, "handelsliga": {"noise": 0.3}}}

## Stellschrauben für alle Völker; k = base mit den Abweichungen des Volks, das gerade entscheidet.
var base := DEFAULTS.duplicate()
var k := DEFAULTS.duplicate()
var _people := ""


## Stellt k auf das Volk id auf dem Brett board ("Brett" oder "Brett:Spielerzahl") ein (bot.gd vor jeder Entscheidung eines Schweren).
func use_people(id: String, board := "standard") -> void:
	var key := id + "@" + board
	if key == _people:
		return
	_people = key
	k = base.duplicate()
	k.merge(PEOPLE.get(id, {}), true)
	k.merge(PEOPLE_BOARD.get(board.get_slice(":", 0), {}).get(id, {}), true)
	k.merge(PEOPLE_PLAYERS.get(board, {}).get(id, {}), true)


## Alle sinnvollen Ziele von p, bestes zuerst.
func goals(g, p: int, bot) -> Array:
	var pl = g.players[p]
	var prod: Array = bot._production(g, p)
	var rates: Array = []
	for r in Res.COUNT:
		rates.append(g.trade_rate(p, r))
	var win := float(g.cfg.get("win_points", 10))
	var top := 0
	for o in g.players:
		top = maxi(top, g.public_vp(o.index))
	# Produktion zählt früh viel, kurz vor dem Ende kaum noch; fehlen nur noch wenige Punkte, zählen nur Punkte.
	var early := clampf((win - maxf(top, g.total_vp(p))) / (win - 2.0), 0.0, 1.0)
	var out: Array = []
	_add_settlements(g, p, bot, prod, early, out)
	if pl.cities_left > 0:
		for v in g.valid_city_spots(p):
			out.append({"kind": "city", "spot": v, "cost": g.cost_of(p, "city"), "value": 1.0 + early * k.pip * _pips(g, v)})
	var title := longest_road(g, p)
	if not title.is_empty():
		out.append(title)
	_add_dev(g, p, out)
	for o in out:
		o.eta = eta(pl.res, o.cost, prod, rates, g.players.size())
		o.score = o.value / (k.wait + o.eta) * (1.0 + k.noise * _wobble(g, p, o))
	out.sort_custom(func(a, b): return a.score > b.score)
	return out


## Fester „Zufall“ von -1 bis 1 je Zug und Ziel: im selben Zug bleibt die Bewertung gleich.
static func _wobble(g, p: int, goal: Dictionary) -> float:
	return (hash([g.turn_number, p, goal.kind, goal.spot]) % 2001) / 1000.0 - 1.0


## Geschätzte Runden, bis cost bezahlbar ist: Ertrag laut Feldzahlen, Übriges wird zum eigenen Kurs getauscht.
static func eta(have: Array, cost: Array, prod: Array, rates: Array, players: int) -> float:
	var t := 0.0
	while t < 24.0:
		var lack := 0.0
		var spare := 0.0
		for r in Res.COUNT:
			var d: float = have[r] + prod[r] * t * players / 36.0 - cost[r]
			if d < 0.0:
				lack -= d
			else:
				spare += d / rates[r] if t > 0.0 else floorf(d / rates[r])
		if lack <= spare + 0.001:
			return t
		t += 0.5
	return t


func _pips(g, v: int) -> float:
	var s := 0.0
	for hi in g.board.vertices[v].hexes:
		var h = g.board.hexes[hi]
		if h.land and Res.TERRAIN_RES.has(h.terrain):
			s += 6 - absi(7 - int(h.number))
	return s


## Siedlungsplätze am eigenen Netz und solche, zu denen noch 1–3 Straßen fehlen.
func _add_settlements(g, p: int, bot, prod: Array, early: float, out: Array) -> void:
	var pl = g.players[p]
	if pl.settlements_left <= 0:
		return
	var road: Array = g.cost_of(p, "road")
	# Breitensuche ab dem eigenen Netz: Ecke -> [fehlende Straßen, erste Kante].
	var seen := {}
	var queue: Array = []
	for ei in g.roads:
		if g.roads[ei] == p:
			for v in [g.board.edges[ei].a, g.board.edges[ei].b]:
				if not seen.has(v):
					seen[v] = [0, -1]
					queue.append(v)
	while not queue.is_empty():
		var v: int = queue.pop_front()
		var n: int = seen[v][0]
		if g._distance_ok(v):
			var cost: Array = g.cost_of(p, "settlement", v)
			for i in n:
				cost = Res.add(cost, road)
			# Unterwegs kann jemand den Platz wegnehmen.
			var value := (1.0 + early * _place_value(g, p, v, bot, prod)) * pow(0.9, n)
			out.append({"kind": "settlement" if n == 0 else "road", "spot": v if n == 0 else seen[v][1], "cost": cost, "value": value})
		if n >= mini(3, pl.roads_left) or g._blocked_for(p, v):
			continue
		for ei in g.board.vertices[v].edges:
			if g.roads.has(ei):
				continue
			var o: int = g.board.other_end(ei, v)
			if not seen.has(o):
				seen[o] = [n + 1, ei if n == 0 else seen[v][1]]
				queue.append(o)


func _place_value(g, p: int, v: int, bot, prod: Array) -> float:
	var s: float = k.pip * _pips(g, v)
	var fresh := {}
	for hi in g.board.vertices[v].hexes:
		var h = g.board.hexes[hi]
		if h.land and Res.TERRAIN_RES.has(h.terrain) and prod[Res.TERRAIN_RES[h.terrain]] == 0:
			fresh[h.terrain] = true
	s += k.new_res * fresh.size()
	var hb: int = g.board.vertices[v].harbor
	if hb >= 0:
		s += k.harbor * bot._harbor_value(g, p, hb)
	return s


## Längster Handelsweg als Ziel, wenn höchstens max_roads Straßen fehlen (auch das Zurückholen), sonst {}.
func longest_road(g, p: int, max_roads := 3) -> Dictionary:
	var pl = g.players[p]
	if g.longest_road_holder == p or pl.roads_left <= 0:
		return {}
	var mine: int = g.road_length(p)
	var need := int(g.cfg.get("longest_road_min", 5))
	if need - mine > max_roads:
		return {}
	for o in g.players:
		if o.index != p:
			need = maxi(need, g.road_length(o.index) + 1)
	var n := need - mine
	if n > mini(max_roads, pl.roads_left):
		return {}
	var first := extending_road(g, p, mine)
	if first < 0:
		return {}
	var cost := Res.empty()
	for i in n:
		cost = Res.add(cost, g.cost_of(p, "road"))
	var bonus := float(g.cfg.get("bonus_points", 2))
	var value: float = bonus * pow(0.85, n - 1) + (k.deny * bonus if g.longest_road_holder >= 0 else 0.0)
	return {"kind": "road", "spot": first, "cost": cost, "value": value, "title": n == 1}


## Kante, die den eigenen Handelsweg verlängert (bevorzugt mit freiem Ende zum Weiterbauen), oder -1.
static func extending_road(g, p: int, mine: int) -> int:
	var best := -1
	var best_s := 0.0
	for ei in g.valid_road_spots(p):
		g.roads[ei] = p
		var s := float(g.road_length(p) - mine)
		if s > 0.0:
			for v in [g.board.edges[ei].a, g.board.edges[ei].b]:
				for ej in g.board.vertices[v].edges:
					if not g.roads.has(ej) and not g._blocked_for(p, v):
						s += 0.1
		g.roads.erase(ei)
		if s > best_s:
			best_s = s
			best = ei
	return best


## Fehlende Wächter bis zur Stärksten Wache (ausgespielte und eigene auf der Hand zählen), 0 = schon da.
static func guards_missing(g, p: int) -> int:
	if g.largest_army_holder == p:
		return 0
	var need := int(g.cfg.get("largest_army_min", 3))
	if g.largest_army_holder >= 0:
		need = maxi(need, g.players[g.largest_army_holder].played_guards + 1)
	return maxi(0, need - g.players[p].played_guards - g.players[p].dev_count("guard"))


func _add_dev(g, p: int, out: Array) -> void:
	if g.dev_deck.is_empty():
		return
	var deck: Dictionary = g.cfg.get("dev_deck", {})
	var all := 0.0
	for t in deck:
		all += float(deck[t])
	var guard := float(deck.get("guard", 0)) / all
	var vp := float(deck.get("victory_point", 0)) / all
	var bonus := float(g.cfg.get("bonus_points", 2))
	var n := guards_missing(g, p)
	var army := 0.0
	if n > 0:
		army = bonus / (n + 0.5)
		if g.largest_army_holder >= 0:
			army += k.deny * bonus / (n + 0.5)
	var value: float = vp + guard * (army + k.steal) + (1.0 - guard - vp) * k.dev_extra
	out.append({"kind": "dev", "spot": -1, "cost": g.cost_of(p, "dev"), "value": value})
