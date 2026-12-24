extends SceneTree
## Regeltests für den Aufbau (dritter Modus, Vorschau). Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_tests.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const Game = preload("res://scripts/core/game.gd")
const Res = preload("res://scripts/core/res.gd")
const Sim = preload("res://tests/aufbau_sim.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const PEOPLES: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]

var _fails := 0
var _checks := 0
var _cfg := {}
var _acfg := {}


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = Game.load_config("res://data/balance.json", "standard")
	_acfg = BGame.load_aufbau()
	var tests: Array[String] = [
		"_test_setup", "_test_harvest", "_test_assign", "_test_build", "_test_race", "_test_grow",
		"_test_guard_and_storm", "_test_trade", "_test_offers", "_test_abilities", "_test_titles_and_win", "_test_landmark",
		"_test_snapshot", "_test_bots",
	]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			tests.assign(arg.trim_prefix("--only=").split(","))
	for t in tests:
		var before := _fails
		call(t)
		print("%s %s" % ["ok  " if _fails == before else "FEHL", t])
	print("aufbau_tests: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(ErrorGuard.code(_fails == 0))


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


## Partie nach den Startplätzen (Computer wählen), Uhr auf 0. peoples in Sitzreihenfolge.
func fresh(seed_value := 3, peoples: Array = PEOPLES) -> BGame:
	var g := BGame.new()
	g.setup(_cfg, _acfg.duplicate(true), peoples, seed_value, 0)
	while g.phase == "setup":
		var p := g.setup_player()
		var c: Array = BBot.new(g, p).setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	return g


func give(g: BGame, p: int, n := 20) -> void:
	for r in Res.COUNT:
		g.players[p].res[r] = n


func own(g: BGame, p: int) -> Array:
	var out: Array = []
	for v in g.buildings:
		if int(g.buildings[v].player) == p:
			out.append(int(v))
	return out


func run_until(g: BGame, cond: Callable, limit_s := 600.0) -> bool:
	for n in g.ticks(limit_s):
		if cond.call():
			return true
		g.step()
	return cond.call()


func _test_setup() -> void:
	var g := BGame.new()
	g.setup(_cfg, _acfg, PEOPLES, 5, 2)
	eq(g.phase, "setup", "Partie beginnt mit den Startplätzen")
	eq(g.setup_order, [2, 3, 0, 1, 1, 0, 3, 2], "Startplätze reihum und zurück")
	var spot: int = g.setup_spots()[0]
	check(not g.setup_place(0, spot, g.setup_roads(spot)[0]).ok, "nur wer dran ist, setzt")
	check(g.setup_place(2, spot, g.setup_roads(spot)[0]).ok, "Startsiedlung mit Weg")
	check(not g.setup_spots().has(g.board.vertices[spot].neighbors[0]), "Abstandsregel gilt beim Start")
	eq(g.players[2].card_count(), 0, "erste Siedlung bringt nichts")
	g.step()
	eq(g.tick, 0, "die Uhr steht bis alle gesetzt haben")
	g = fresh()
	eq(g.phase, "run", "nach den Startplätzen läuft die Partie")
	for p in 4:
		eq(own(g, p).size(), 2, "jeder hat zwei Siedlungen")
		eq(g.islanders_of(p).size(), 2 * int(_acfg.start_islanders), "Insulaner an jeder Startsiedlung")
		eq(g.vp(p), 2, "zwei Punkte zum Start")
		check(g.players[p].card_count() >= 1, "zweite Siedlung bringt Rohstoffe")
		eq(g.players[p].settlements_left, 3, "Siedlungsvorrat wie klassisch")
	var working := 0
	for isl in g.islanders:
		if isl.job == "harvest":
			working += 1
			check(g.board.vertices[int(isl.home)].hexes.has(int(isl.hex)), "Insulaner arbeitet an seiner Siedlung")
	check(working >= g.islanders.size() - 2, "neue Insulaner gehen von selbst aufs Feld")


func _test_harvest() -> void:
	var g := fresh()
	var isl: Dictionary = g.islanders_of(0).filter(func(i): return i.job == "harvest")[0]
	var hi := int(isl.hex)
	var r := g.hex_res(hi)
	var before: int = g.players[0].res[r]
	var cycle := roundi(float(_acfg.harvest_base_seconds) * BGame.TICKS_PER_SECOND / g.pips(hi))
	g.storm_hex = -1
	g.storm_move_tick = 1 << 40
	var got := []
	g.event.connect(func(kind, d): if kind == "harvest" and int(d.islander) == int(isl.id): got.append(g.tick))
	for n in cycle * 2 + 2:
		g.step()
	eq(got.size(), 2, "zwei Runden in zwei Rundenzeiten")
	check(not got.is_empty() and absi(int(got[0]) - cycle) <= 1, "eine Runde dauert Grundzeit ÷ Punkte (%d Schritte)" % cycle)
	check(g.players[0].res[r] >= before + 2, "die Ernte liegt im Vorrat")
	# Ergiebigere Felder sind schneller.
	var slow := -1
	var fast := -1
	for h in g.board.land_hexes():
		if g.pips(h) == 1:
			slow = h
		if g.pips(h) == 5:
			fast = h
	if slow >= 0 and fast >= 0:
		var hs: int = g.board.hexes[slow].vertices[0]
		var hf: int = g.board.hexes[fast].vertices[0]
		check(g.work_ticks(slow, hs) > 4 * g.work_ticks(fast, hf), "karges Feld braucht viel länger")
	# Unter dem Sturm wird nicht geerntet; Waldläufer ernten halb so schnell weiter.
	for p in [0, 2]:
		var g2 := fresh()
		g2.storm_move_tick = 1 << 40
		var w: Dictionary = g2.islanders_of(p).filter(func(i): return i.job == "harvest")[0]
		g2.storm_hex = -1
		run_until(g2, func(): return w.act == "work")
		g2.storm_hex = int(w.hex)
		var t0 := int(w.t)
		for n in 40:
			g2.step()
		eq(int(w.t) - t0, 20 if p == 2 else 0, "Arbeit unter dem Sturm (%s)" % PEOPLES[p])


func _test_assign() -> void:
	var g := fresh()
	g.storm_hex = -1
	var home: int = own(g, 0)[0]
	var fields: Array = g.board.vertices[home].hexes.filter(func(h): return g.pips(h) > 0)
	if fields.size() < 2:
		return
	for hi in fields:
		eq(g.slots(0, hi) >= 1, true, "Arbeitsplatz an jedem Feld der Siedlung")
	var free: Array = fields.filter(func(h): return g.workers(0, h) == 0)
	var used: Array = fields.filter(func(h): return g.workers(0, h) > 0)
	check(not g.assign(1, int(used[0])).ok or g.slots(1, int(used[0])) > 0, "fremdes Feld ohne eigene Ecke geht nicht")
	check(g.recall(0, int(used[0])).ok, "abrufen")
	eq(g.workers(0, int(used[0])), 0, "abgerufener Insulaner arbeitet nicht mehr")
	g.run(30)
	eq(g.workers(0, int(used[0])), 0, "von Hand abgerufen bleibt abgerufen")
	check(g.assign(0, int(used[0])).ok, "wieder schicken")
	eq(g.workers(0, int(used[0])), 1, "geschickter Insulaner arbeitet dort")
	if not free.is_empty():
		var n0 := g.workers(0, int(free[0]))
		check(g.assign(0, int(free[0])).ok, "auf ein freies Feld umsetzen")
		eq(g.workers(0, int(free[0])), n0 + 1, "umgesetzt")
		check(not g.assign(0, int(free[0])).ok or g.slots(0, int(free[0])) > 1, "ein Platz je Siedlung und Feld")
	for isl in g.islanders:
		if isl.job == "harvest":
			var same := g.islanders.filter(func(o): return o.job == "harvest" and int(o.home) == int(isl.home) and int(o.hex) == int(isl.hex)).size()
			check(same <= (2 if g.buildings[int(isl.home)].city else 1), "nie mehr Leute als Plätze")


func _test_build() -> void:
	var g := fresh()
	for r in Res.COUNT:
		g.players[0].res[r] = 0
	var roads: Array = g.valid_spots(0, "road")
	check(not roads.is_empty(), "Wege am eigenen Netz möglich")
	eq(g.can_order(0, "road", int(roads[0])), "cost", "ohne Rohstoffe kein Weg")
	give(g, 0)
	check(g.order(0, "road", int(roads[0])).ok, "Weg in Auftrag")
	eq(g.players[0].res[Res.WOOD], 19, "sofort bezahlt")
	check(not g.roads.has(int(roads[0])), "Weg steht noch nicht")
	eq(g.sites.size(), 1, "Baustelle steht")
	eq(g.can_order(1, "road", int(roads[0])), "spot", "Baustelle belegt die Kante")
	check(run_until(g, func(): return g.roads.has(int(roads[0])), 120), "ein Insulaner baut den Weg fertig")
	eq(g.players[0].roads_left, 12, "Wegevorrat sinkt")
	eq(g.sites.size(), 0, "Baustelle ist weg")
	check(run_until(g, func(): return g.islanders_of(0).all(func(i): return int(i.site) < 0 and i.act != "home"), 60), "Bauarbeiter geht heim und arbeitet weiter")
	eq(g.islanders_of(0).filter(func(i): return i.job == "harvest").size(), 4, "alle ernten wieder")
	# Siedlung: am eigenen Weg mit Abstand; bringt einen Insulaner mit.
	var spot := -1
	for n in 12:
		var spots: Array = g.valid_spots(0, "settlement")
		if not spots.is_empty():
			spot = int(spots[0])
			break
		var next: Array = g.valid_spots(0, "road")
		g.order(0, "road", int(next[next.size() - 1]))
		run_until(g, func(): return g.sites.is_empty(), 120)
	if not check(spot >= 0, "Bauplatz für eine Siedlung erreichbar"):
		return
	var people := g.islanders_of(0).size()
	var vp0 := g.vp(0)
	check(g.order(0, "settlement", spot).ok, "Siedlung in Auftrag")
	eq(g.can_order(0, "settlement", spot), "spot", "nicht zweimal am selben Platz")
	check(run_until(g, func(): return g.buildings.has(spot), 120), "Siedlung wird fertig")
	eq(g.vp(0), vp0 + 1, "Siedlung zählt 1 Punkt")
	eq(g.islanders_of(0).size(), people + int(_acfg.new_settlement_islanders), "neue Siedlung bringt Leute mit")
	# Stadt ersetzt die Siedlung.
	check(g.order(0, "city", spot).ok, "Stadt in Auftrag")
	eq(g.can_order(0, "city", spot), "spot", "nur eine Baustelle je Platz")
	check(run_until(g, func(): return bool(g.buildings[spot].city), 120), "Stadt wird fertig")
	eq(g.vp(0), vp0 + 2, "Stadt zählt 2 Punkte")
	eq(g.players[0].cities_left, 3, "Stadtvorrat sinkt")
	eq(g.players[0].settlements_left, 3, "die Siedlung kommt zurück in den Vorrat")
	eq(g.beds(spot), int(_acfg.beds.city), "Stadt hat mehr Schlafplätze")
	eq(g.can_order(1, "city", spot), "spot", "fremde Stadt geht nicht")
	# Volkspreise wie klassisch.
	eq(g.cost_of(1, "city")[Res.ORE], 2, "Bergvolk: Stadt für 2 Erz")
	eq(g.cost_of(2, "city")[Res.ORE], 5, "Waldläufer: Stadt für 5 Erz")
	eq(g.cost_of(0, "road"), [1, 1, 0, 0, 0], "Weg kostet Holz und Lehm")


## Zwei wollen dieselbe Ecke: Wer zuerst bestellt, hat sie.
func _test_race() -> void:
	var g := fresh()
	give(g, 0)
	give(g, 1)
	var spot := -1
	for v in g.board.vertices.size():
		if g._distance_ok(v):
			spot = v
			break
	g.roads[g.board.vertices[spot].edges[0]] = 0
	g.roads[g.board.vertices[spot].edges[1]] = 1
	eq(g.can_order(0, "settlement", spot), "", "Platz frei für Spieler 1")
	eq(g.can_order(1, "settlement", spot), "", "Platz frei für Spieler 2")
	check(g.order(1, "settlement", spot).ok, "Spieler 2 ist schneller")
	eq(g.can_order(0, "settlement", spot), "spot", "die Baustelle hält die Ecke")
	var n: int = g.board.vertices[spot].neighbors[0]
	g.roads[g.board.vertices[n].edges[0]] = 0
	eq(g.can_order(0, "settlement", n), "spot", "Abstandsregel gilt schon für die Baustelle")


func _test_grow() -> void:
	var g := fresh()
	var home: int = own(g, 0)[0]
	give(g, 0)
	eq(g.can_grow(0, home), "full", "Startsiedlung ist voll")
	g.buildings[home].city = true
	eq(g.can_grow(0, home), "", "Stadt hat freie Schlafplätze")
	check(g.grow(0, home).ok, "wachsen")
	eq(g.players[0].res[Res.GRAIN], 19, "kostet 1 Getreide")
	eq(g.players[0].res[Res.WOOL], 19, "kostet 1 Wolle")
	eq(g.players[0].res[Res.ORE], 20, "sonst nichts")
	eq(g.housed(home), 3, "ein Insulaner mehr")
	check(g.grow(0, home).ok, "noch einer")
	eq(g.can_grow(0, home), "full", "vier Schlafplätze in der Stadt")
	eq(g.can_grow(1, home), "spot", "nicht in fremden Häusern")
	for r in Res.COUNT:
		g.players[1].res[r] = 0
	g.buildings[own(g, 1)[0]].city = true
	eq(g.can_grow(1, own(g, 1)[0]), "cost", "ohne Getreide und Wolle kein Wachstum")
	eq(g.islanders_of(0).filter(func(i): return int(i.home) == home and i.job == "harvest").size(), 4, "die Neuen gehen aufs Feld")


func _test_guard_and_storm() -> void:
	var g := fresh()
	var tpd := g.ticks_per_day()
	var every := int(_acfg.storm_every_days)
	eq(g.storm_hex, g.board.desert_hex, "der Sturm beginnt auf der Wüste")
	eq(g.storm_target(), -1, "anfangs keine Vorhersage")
	for n in (every - 1) * tpd:
		g.step()
	var to := g.storm_target()
	check(to >= 0, "Vorhersage einen Tag vorher")
	check(g.board.neighbors_of_hex(g.storm_hex).has(to), "er zieht auf ein Nachbarfeld")
	var from := g.storm_hex
	for n in tpd - 1:
		g.step()
	eq(g.storm_hex, from, "bis zum Tageswechsel bleibt er")
	g.step()
	eq(g.storm_hex, to, "der Sturm zieht wie vorhergesagt")
	eq(g.day(), every + 1, "am Morgen des Tags %d" % (every + 1))
	# Wächter lenken ihn ab.
	for n in (every - 1) * tpd:
		g.step()
	to = g.storm_target()
	var plan: Array = g.storm_plan.duplicate()
	var v: int = g.board.hexes[to].vertices[0]
	g.buildings[v] = {"player": 1, "city": false}
	g._spawn(1, v)
	give(g, 1)
	eq(g.players[1].res[Res.ORE], 20, "Vorrat gefüllt")
	check(g.make_guard(1, v).ok, "Insulaner wird Wächter")
	eq(g.players[1].res[Res.ORE], 19, "Wächter kostet Erz")
	eq(g.guards_of(1), 1, "ein Wächter")
	check(g.hex_guarded(to), "das Feld ist bewacht")
	check(g.storm_target() != to, "der Sturm weicht aus")
	var alt := g.storm_target()
	check(alt < 0 or plan.has(alt), "aufs nächste Feld der Vorhersage")
	for n in tpd:
		g.step()
	check(g.storm_hex != to, "bewachtes Feld bleibt verschont")
	eq(g.can_guard(1, v), "none", "kein freier Insulaner mehr an dieser Siedlung")
	# Handelsliga verliert einen Rohstoff, wenn der Sturm aufs eigene Feld zieht.
	var g2 := fresh()
	var field := -1
	for hi in g2.board.neighbors_of_hex(g2.storm_hex):
		if g2.board.hexes[hi].land:
			field = hi
	g2.buildings[g2.board.hexes[field].vertices[0]] = {"player": 0, "city": false}
	g2.storm_plan = [field]
	g2.players[0].res = [1, 0, 0, 0, 0]
	g2._move_storm()
	eq(g2.players[0].card_count(), 0, "Handelsliga: Sturm kostet 1 Rohstoff")


func _test_trade() -> void:
	var g := fresh()
	for p in 4:
		for h in g.board.harbors.size():
			if g.has_harbor(p, h):
				return  # Startplätze am Hafen: Kurse hängen dann vom Brett ab
	eq(g.trade_rate(0, Res.WOOD), 3, "Handelsliga tauscht 3:1")
	eq(g.trade_rate(2, Res.WOOD), 4, "Bank 4:1")
	eq(g.trade_rate(1, Res.WOOD), int(_acfg.peoples.bergvolk.bank_rate), "Bergvolk nach aufbau.json")
	g.players[2].res = [4, 0, 0, 0, 0]
	check(not g.trade(2, Res.WOOD, Res.WOOD).ok, "nicht gegen dasselbe")
	check(g.trade(2, Res.WOOD, Res.ORE).ok, "4 Holz gegen 1 Erz")
	eq(g.players[2].res, [0, 0, 0, 0, 1], "getauscht")
	check(not g.trade(2, Res.WOOD, Res.ORE).ok, "ohne Vorrat kein Tausch")
	# Hafen 2:1 gilt mit eigener Siedlung.
	var harbor: Dictionary = g.board.harbors.filter(func(h): return int(h.resource) >= 0)[0]
	g.buildings[int(harbor.vertices[0])] = {"player": 2, "city": false}
	eq(g.trade_rate(2, int(harbor.resource)), 2, "Rohstoffhafen 2:1")


## Handel unter Spielern: Angebot an alle (1 gegen 1), wer zuerst annimmt, bekommt es.
func _test_offers() -> void:
	var g := fresh()
	for p in 4:
		g.players[p].res = [0, 0, 0, 0, 0]
	g.players[0].res = [2, 0, 0, 0, 0]
	g.players[1].res = [0, 0, 0, 0, 1]
	g.players[2].res = [0, 0, 0, 0, 1]
	eq(g.why_not(0, "offer", [Res.WOOD, Res.WOOD]), "spot", "nicht gegen dasselbe")
	eq(g.why_not(0, "offer", [Res.ORE, Res.WOOD]), "cost", "nur, was man hat")
	eq(g.why_not(1, "accept", [0]), "none", "ohne Angebot nichts anzunehmen")
	eq(g.why_not(0, "withdraw", []), "none", "ohne Angebot nichts zurückzuziehen")
	check(g.command(0, "offer", [Res.WOOD, Res.ORE]).ok, "Holz gegen Erz angeboten")
	eq(g.offer_of(0).get("give", -1), Res.WOOD, "Angebot steht")
	eq(g.why_not(0, "accept", [0]), "none", "das eigene nimmt man nicht an")
	eq(g.why_not(3, "accept", [0]), "cost", "wem das Verlangte fehlt, der kann nicht")
	eq(g.why_not(1, "accept", [9]), "spot", "Platz außerhalb")
	var total := _res_total(g)
	check(g.command(1, "accept", [0]).ok, "Spieler 2 nimmt an")
	eq(g.players[0].res, [1, 0, 0, 0, 1], "Anbieter: 1 Holz weg, 1 Erz da")
	eq(g.players[1].res, [1, 0, 0, 0, 0], "Annehmer: 1 Erz weg, 1 Holz da")
	eq(_res_total(g), total, "nichts entsteht, nichts verschwindet")
	check(not g.has_offer(0), "das Angebot ist weg")
	check(not g.command(2, "accept", [0]).ok, "der Zweite kommt zu spät")
	# Zurückziehen und ersetzen.
	check(g.command(0, "offer", [Res.WOOD, Res.ORE]).ok, "neues Angebot")
	check(g.command(0, "offer", [Res.ORE, Res.WOOD]).ok, "ein neues ersetzt das alte")
	eq(g.offer_of(0).give, Res.ORE, "es gilt das neue")
	check(g.command(0, "withdraw", []).ok, "zurückgezogen")
	check(not g.has_offer(0), "kein Angebot mehr")
	# Verfällt nach seiner Zeit.
	check(g.command(0, "offer", [Res.WOOD, Res.ORE]).ok, "Angebot für die Frist")
	g.run(float(_acfg.offer_seconds) - 1.0)
	check(g.has_offer(0), "kurz vor Ablauf steht es noch")
	g.run(1.2)
	check(not g.has_offer(0), "nach %d Sekunden verfallen" % int(_acfg.offer_seconds))
	# Verfällt, wenn der Anbieter das Gebotene nicht mehr hat.
	g.players[0].res = [1, 0, 0, 0, 0]
	check(g.command(0, "offer", [Res.WOOD, Res.ORE]).ok, "Angebot mit dem letzten Holz")
	g.players[0].res[Res.WOOD] = 0
	g.step()
	check(not g.has_offer(0), "ohne das Gebotene fällt es weg")
	# Stand, Prüfsumme, Mitschrift.
	g.players[0].res = [3, 0, 0, 0, 0]
	var before := g.checksum()
	g.command(0, "offer", [Res.WOOD, Res.BRICK])
	check(g.checksum() != before, "die Prüfsumme sieht das Angebot")
	var snap := g.snapshot()
	var h := fresh()
	h.restore(JSON.parse_string(JSON.stringify(snap)))
	eq(h.checksum(), g.checksum(), "geladen gleich")
	eq(h.offer_of(0), g.offer_of(0), "Angebot überlebt das Laden")
	g.run(3.0)
	h.run(3.0)
	eq(h.checksum(), g.checksum(), "läuft gleich weiter")
	# Computer untereinander: Mittel und Schwer bieten an und nehmen an, Leicht nimmt nur an.
	var m := fresh()
	var bots: Array = []
	var levels := ["hard", "medium", "easy", "medium"]
	for p in 4:
		bots.append(BBot.new(m, p, levels[p]))
	var seen := {"offer": 0, "deal": 0, "easy_offer": 0, "self": 0, "bad": 0}
	m.event.connect(func(kind: String, d: Dictionary):
		if kind == "offer":
			seen.offer += 1
			if int(d.player) == 2:
				seen.easy_offer += 1
		elif kind == "deal":
			seen.deal += 1
			if int(d.from) == int(d.to):
				seen.self += 1)
	for n in m.ticks(15 * 60.0):
		if m.phase != "run":
			break
		m.step()
		for b in bots:
			b.think()
		for pl in m.players:
			for r in Res.COUNT:
				if int(pl.res[r]) < 0:
					seen.bad += 1
	check(seen.offer >= 5, "Computer bieten einander an (%d Angebote)" % seen.offer)
	check(seen.deal >= 2, "Computer nehmen Angebote an (%d Tausche)" % seen.deal)
	eq(seen.easy_offer, 0, "Leicht bietet selbst nicht an")
	eq(seen.self, 0, "keiner tauscht mit sich selbst")
	eq(seen.bad, 0, "kein Vorrat fällt unter null")


func _res_total(g: BGame) -> int:
	var n := 0
	for pl in g.players:
		for r in Res.COUNT:
			n += int(pl.res[r])
	return n


func _test_abilities() -> void:
	var g := fresh()
	var tpd := g.ticks_per_day()
	for p in 4:
		check(not g.ability_ready(p), "Fähigkeit startet leer")
	for n in tpd * 5:
		g.step()
	for p in 4:
		check(g.ability_ready(p), "nach der Abklingzeit bereit (%s)" % PEOPLES[p])
	# Markttag: 1:1, begrenzt oft.
	g.players[0].res = [9, 0, 0, 0, 0]
	check(g.use_ability(0).ok, "Markttag")
	check(not g.ability_ready(0), "danach lädt sie neu")
	for n in int(_acfg.market_trades):
		eq(g.trade_rate(0, Res.WOOD), 1, "am Markttag 1:1")
		check(g.trade(0, Res.WOOD, Res.ORE).ok, "Markttausch")
	check(g.trade_rate(0, Res.WOOD) > 1, "nach %d Tauschen wieder der alte Kurs" % int(_acfg.market_trades))
	# Pfadfinder: nächster Weg sofort und gratis.
	g.players[2].res = [0, 0, 0, 0, 0]
	check(g.use_ability(2).ok, "Pfadfinder")
	var edge: int = g.valid_spots(2, "road")[0]
	eq(g.can_order(2, "road", edge), "", "Weg ohne Rohstoffe erlaubt")
	check(g.order(2, "road", edge).ok, "Gratisweg")
	check(g.roads.has(edge), "steht sofort")
	eq(g.can_order(2, "road", g.valid_spots(2, "road")[0]), "cost", "nur ein Weg gratis")
	# Kaperfahrt: 1 Rohstoff vom Führenden.
	g.players[0].res = [0, 0, 3, 0, 0]
	g.players[1].res = [0, 0, 0, 0, 0]
	g.players[2].res = [0, 0, 0, 0, 0]
	g.players[3].res = [0, 0, 0, 0, 0]
	eq(g.privateer_target(3), 0, "Ziel hat etwas")
	check(g.use_ability(3).ok, "Kaperfahrt")
	eq(g.players[3].res[Res.WOOL], 1, "ein Rohstoff gewonnen")
	eq(g.players[0].res[Res.WOOL], 2, "dem anderen fehlt er")
	# Tiefer Stollen: eigenes Gebirge schneller.
	var mine := -1
	for hi in g.board.land_hexes():
		if g.board.hexes[hi].terrain == "mountains":
			mine = hi
	var mv: int = g.board.hexes[mine].vertices[0]
	g.buildings[mv] = {"player": 1, "city": false}
	var isl: Dictionary = g._spawn(1, mv)
	g.storm_hex = -1
	g._send(isl, mine)
	run_until(g, func(): return isl.act == "work")
	check(g.use_ability(1).ok, "Tiefer Stollen")
	var t0 := int(isl.t)
	g.step()
	eq(int(isl.t) - t0, int(_acfg.peoples.bergvolk.shaft_speed), "Gebirge im Stollen schneller")
	eq(g.ability_block(1), "charge", "nicht zweimal hintereinander")


func _test_titles_and_win() -> void:
	var g := fresh()
	var hits := []
	g.event.connect(func(kind, d): if kind == "win": hits.append(int(d.player)))
	# Längster Handelsweg: mindestens 5, allein vorn.
	give(g, 0, 60)
	g.px[0].free_road = false
	var built := 0
	while g.road_length(0) < 5 and built < 12:
		var spots: Array = g.valid_spots(0, "road")
		g.roads[int(spots[spots.size() - 1])] = 0
		built += 1
	g._update_titles()
	if g.road_length(0) >= 5:
		eq(g.longest_road_holder, 0, "Längster Handelsweg ab 5 Wegen")
		eq(g.vp(0), 4, "Titel zählt 2 Punkte")
	# Stärkste Wache: mindestens 3 Wächter.
	give(g, 1, 60)
	var homes: Array = own(g, 1)
	check(g.make_guard(1, int(homes[0])).ok and g.make_guard(1, int(homes[0])).ok, "zwei Wächter")
	eq(g.guard_holder, -1, "zwei Wächter reichen nicht")
	check(g.make_guard(1, int(homes[1])).ok, "dritter Wächter")
	eq(g.guard_holder, 1, "Stärkste Wache ab 3 Wächtern")
	eq(g.vp(1), 4, "Titel zählt 2 Punkte")
	# Sieg sofort beim Erreichen des Ziels.
	g.cfg = g.cfg.duplicate()
	g.cfg["win_points"] = 5
	eq(g.phase, "run", "noch läuft die Partie")
	var home: int = homes[0]
	check(g.order(1, "city", home).ok, "Stadt für den letzten Punkt")
	check(run_until(g, func(): return g.phase == "over", 300), "Partie endet")
	eq(g.winner, 1, "wer das Ziel zuerst erreicht, gewinnt")
	eq(hits, [1], "Sieg wird einmal gemeldet")
	var t := g.tick
	g.step()
	eq(g.tick, t, "danach steht die Uhr")
	check(not g.order(1, "road", 0).ok, "nach dem Ende wird nichts mehr gebaut")


func _test_landmark() -> void:
	var g := fresh()
	give(g, 0)
	var home: int = own(g, 0)[0]
	eq(g.can_order(0, "landmark", home), "spot", "Wahrzeichen braucht eine Stadt")
	g.buildings[home].city = true
	eq(g.can_order(0, "landmark", home), "", "an der eigenen Stadt erlaubt")
	check(g.order(0, "landmark", home).ok, "Wahrzeichen in Auftrag")
	eq(g.can_order(0, "landmark", home), "spot", "nur eine Baustelle je Platz")
	var vp0 := g.vp(0)
	check(run_until(g, func(): return g.landmarks.has(0), 300), "Wahrzeichen wird fertig")
	eq(g.vp(0), vp0 + int(_acfg.landmark_points), "Wahrzeichen zählt Punkte")
	g.buildings[own(g, 0)[1]].city = true
	eq(g.can_order(0, "landmark", own(g, 0)[1]), "pieces", "nur ein Wahrzeichen je Volk")


func _test_snapshot() -> void:
	var a: BGame = Sim.play(21, ["medium"], PEOPLES, 6.0, _cfg, _acfg)
	var text := JSON.stringify(a.snapshot())
	var b := BGame.new()
	b.setup(_cfg, _acfg, PEOPLES, 21)
	b.restore(JSON.parse_string(text))
	eq(JSON.stringify(b.snapshot()), text, "Stand übersteht Speichern und Laden")
	var bots_a: Array = []
	var bots_b: Array = []
	for p in 4:
		bots_a.append(BBot.new(a, p))
		bots_b.append(BBot.new(b, p))
	for n in a.ticks(240):
		a.step()
		b.step()
		for p in 4:
			bots_a[p].think()
			bots_b[p].think()
	eq(JSON.stringify(b.snapshot()), JSON.stringify(a.snapshot()), "geladene Partie läuft genau gleich weiter")
	check(a.tick > 0 and a.islanders.size() >= 8, "Partie ist vorangekommen")
	var c: BGame = Sim.play(21, ["medium"], PEOPLES, 6.0, _cfg, _acfg)
	var d: BGame = Sim.play(21, ["medium"], PEOPLES, 6.0, _cfg, _acfg)
	eq(JSON.stringify(c.snapshot()), JSON.stringify(d.snapshot()), "gleicher Startwert, gleiche Partie")


## Ganze Partien mit Computern: enden mit einem Sieger, der Stand bleibt stimmig.
func _test_bots() -> void:
	var minutes: Array = []
	for seed_value in [1, 2, 3, 4, 5, 6]:
		var levels: Array = ["easy", "medium", "hard", "medium"] if seed_value % 2 == 0 else ["medium"]
		var g: BGame = Sim.play(seed_value, levels, PEOPLES, 90.0, _cfg, _acfg)
		if not check(g.winner >= 0, "Partie %d endet mit einem Sieger" % seed_value):
			continue
		minutes.append(g.tick / float(BGame.TICKS_PER_SECOND) / 60.0)
		check(g.vp(g.winner) >= g.win_points(), "Sieger hat das Ziel erreicht")
		for p in 4:
			var pl = g.players[p]
			for r in Res.COUNT:
				check(int(pl.res[r]) >= 0, "kein negativer Vorrat")
			check(pl.roads_left >= 0 and pl.settlements_left >= 0 and pl.cities_left >= 0, "Figurenvorrat nie unter 0")
			if p != g.winner:
				check(g.vp(p) < g.win_points(), "nur einer am Ziel")
		for v in g.buildings:
			check(g.housed(int(v)) <= g.beds(int(v)), "nie mehr Insulaner als Schlafplätze")
			for n in g.board.vertices[int(v)].neighbors:
				check(not g.buildings.has(n), "Abstandsregel hält")
		for isl in g.islanders:
			check(g.buildings.has(int(isl.home)) and int(g.buildings[int(isl.home)].player) == int(isl.player), "Insulaner wohnt im eigenen Haus")
	minutes.sort()
	if not minutes.is_empty():
		print("  Dauer der Computerpartien: %.0f–%.0f min" % [minutes[0], minutes[minutes.size() - 1]])
		check(minutes[0] >= 8.0 and minutes[minutes.size() - 1] <= 45.0, "Partien dauern etwa 20–30 Minuten")
