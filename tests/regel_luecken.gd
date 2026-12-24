extends RefCounted
## Regeltests aus den Mutationstests (tools/mutation.py): Jeder Abschnitt schließt eine Lücke, durch die ein
## eingebauter Fehler unbemerkt blieb. Aufgerufen aus tests/run_tests.gd (test_regel_luecken); t ist der
## Testlauf mit check/eq/ok/no und den Hilfen fresh/give/arr.

const Res = preload("res://scripts/core/res.gd")
const Game = preload("res://scripts/core/game.gd")
const AGame = preload("res://scripts/archipel/a_game.gd")
const HexBoard = preload("res://scripts/core/hex_board.gd")
const PlayerState = preload("res://scripts/core/player_state.gd")


static func run(t) -> void:
	_config_copies(t)
	_debug_bounds(t)
	_turn_order_fallback(t)
	_no_points_left_parts(t)
	_dice_faces(t)
	_trade_answer_number(t)
	_monopoly_event(t)
	_leave_while_stealing(t)
	_leave_rules(t)
	_ability_args(t)
	_board_config(t)
	_derive_terrain(t)
	_hot_numbers(t)
	_player_names_and_levels(t)
	_res_describe(t)
	_archipel_start(t)
	_archipel_queries(t)
	_archipel_actions(t)
	_archipel_save_shape(t)


## Volkswerte sind Kopien: Listen und Wörterbücher aus "tuning" dürfen nicht mit balance.json geteilt werden,
## sonst ändert eine Partie die Werte der nächsten.
static func _config_copies(t) -> void:
	var c := {"board": {"preset": "standard"}, "peoples": {"x": {"modifiers": {}, "list": [1, 2],
		"tuning": [{"list": [3, 4], "modifiers": {"m": {"wood": 1}}, "extra": {"k": [5]}}]}}}
	var a := Game.people_for(c, "x", 4)
	t.eq(a.list, [3, 4], "Tuning ersetzt Listen")
	a.list.append(9)
	a.modifiers.m["wood"] = 7
	a.extra.k.append(6)
	var tuning: Dictionary = c.peoples.x.tuning[0]
	t.eq(tuning.list, [3, 4], "Liste aus dem Tuning bleibt unverändert")
	t.eq(int(tuning.modifiers.m.wood), 1, "Wörterbuch aus dem Tuning bleibt unverändert")
	t.eq(tuning.extra.k, [5], "Verschachtelte Liste aus dem Tuning bleibt unverändert")
	var b := Game.people_for(c, "x", 4)
	t.eq(b.list, [3, 4], "Zweite Partie sieht die Grundwerte")


## Testhilfen lehnen fremde Plätze ab, statt abzustürzen; der Debug-Sieg ist als solcher markiert (zählt nicht).
static func _debug_bounds(t) -> void:
	var g = t.fresh(15)
	var n: int = g.players.size()
	t.no(g.debug_give(n, 1), "Rohstoffe für einen Platz hinter dem letzten")
	t.no(g.debug_give(-1, 1), "Rohstoffe für Platz -1")
	t.no(g.debug_win(n), "Sieg für einen Platz hinter dem letzten")
	t.no(g.debug_win(-1), "Sieg für Platz -1")
	t.eq(g.phase, Game.Phase.MAIN, "Partie läuft weiter")
	var seen: Array = []
	g.event.connect(func(k, d): seen.append([k, d]))
	t.ok(g.debug_win(1), "Debug-Sieg")
	t.check(seen.size() == 1 and seen[0][0] == "win" and bool(seen[0][1].get("debug", false)), "Debug-Sieg trägt debug im Ereignis")


## Wer vor bzw. nach p dran ist, auch ohne Zugreihenfolge (Sitzreihenfolge rückwärts bzw. vorwärts).
static func _turn_order_fallback(t) -> void:
	var g = t.fresh(3)
	var n: int = g.players.size()
	g.turn_order = []
	for p in n:
		t.eq(g.prev_in_turn(p), (p - 1 + n) % n, "Ohne Zugreihenfolge: vor %d sitzt %d" % [p, (p - 1 + n) % n])
		t.eq(g._next_in_turn(p), (p + 1) % n, "Ohne Zugreihenfolge: nach %d kommt %d" % [p, (p + 1) % n])
	g.turn_order = [2, 0, 3, 1]
	t.eq(g.prev_in_turn(0), 2, "Zugreihenfolge: vor 0 ist 2 dran")
	t.eq(g.prev_in_turn(2), 1, "Zugreihenfolge: vor dem Ersten ist der Letzte dran")
	t.eq(g._next_in_turn(1), 2, "Zugreihenfolge: nach dem Letzten der Erste")


## Partie ohne erreichbares Ziel: Jede Quelle einzeln hält die Partie offen, ein Titelinhaber zählt nicht als Quelle.
static func _no_points_left_parts(t) -> void:
	var g = _stuck(t)
	t.check(g.no_points_left(), "Nichts mehr baubar, Stapel leer: keine Punkte mehr")
	# Nur noch eine Siedlung am eigenen Weg möglich.
	var path: Dictionary = t.find_path(g, 2)
	g.buildings[path.vertices[0]] = {"player": 0, "city": false}
	for ei in path.edges:
		g.roads[ei] = 0
	g.players[0].settlements_left = 1
	t.check(g.valid_settlement_spots(0).has(path.vertices[2]), "Vorbedingung: Siedlung am Wegende möglich")
	t.check(not g.no_points_left(), "Eine baubare Siedlung hält die Partie offen")
	g.players[0].settlements_left = 0
	t.check(g.no_points_left(), "Ohne Siedlung im Vorrat: keine Punkte mehr")
	# Wer den Längsten Handelsweg schon hat, gewinnt mit weiteren Straßen keine Punkte.
	var h = _stuck(t)
	var long: Dictionary = t.find_path(h, 6)
	h.buildings[long.vertices[0]] = {"player": 1, "city": false}
	for ei in long.edges.slice(0, 5):
		h.roads[ei] = 1
	h.longest_road_holder = 1
	h.players[1].roads_left = 4
	t.check(not h.valid_road_spots(1).is_empty(), "Vorbedingung: Inhaber kann weiterbauen")
	t.check(h.no_points_left(), "Inhaber des Handelswegs mit Straßen: keine Punkte mehr")
	h.longest_road_holder = -1
	t.check(not h.no_points_left(), "Ohne Inhaber: 5 Straßen holen den Titel noch")
	# Ein Gegner mit kurzem Weg holt den Titel nicht, wenn seine Straßen nicht über den längsten Weg reichen.
	h.longest_road_holder = 1
	h.players[1].roads_left = 0
	var avoid := {}
	t.block_around(h, avoid, long.vertices)
	var short: Dictionary = t.find_path(h, 1, avoid)
	h.buildings[short.vertices[0]] = {"player": 2, "city": false}
	h.roads[short.edges[0]] = 2
	h.players[2].roads_left = 4
	t.check(not h.valid_road_spots(2).is_empty(), "Vorbedingung: Gegner kann bauen")
	t.check(h.no_points_left(), "1 + 4 Straßen reichen nicht an den Weg von 5: keine Punkte mehr")
	h.players[2].roads_left = 5
	t.check(not h.no_points_left(), "1 + 5 Straßen überholen den Weg von 5")


## Partie, in der niemand mehr etwas bauen oder ausspielen kann.
static func _stuck(t):
	var g = t.fresh(21)
	g.dev_deck.clear()
	for p in g.players:
		p.cities_left = 0
		p.settlements_left = 0
		p.roads_left = 0
		p.dev_cards.clear()
	return g


## Beide Würfel zeigen jede Augenzahl von 1 bis 6, nie etwas anderes.
static func _dice_faces(t) -> void:
	var g = t.fresh(9)
	var seen := [{}, {}]
	for i in 3000:
		g.pending_dice = []
		var d: Array = g.draw_dice()
		for k in 2:
			seen[k][int(d[k])] = true
	for k in 2:
		var faces: Array = seen[k].keys()
		faces.sort()
		t.eq(faces, [1, 2, 3, 4, 5, 6], "Würfel %d zeigt alle Augen" % (k + 1))
	g.pending_dice = []
	t.eq(g.draw_dice(), g.draw_dice(), "Zweimal gezogen: dieselben Augen")
	for sum in [2, 7, 12]:
		g.pending_dice = []
		var d: Array = g.draw_dice(sum)
		t.check(int(d[0]) + int(d[1]) == sum and int(d[0]) >= 1 and int(d[0]) <= 6 and int(d[1]) >= 1 and int(d[1]) <= 6, "Festgelegte Summe %d" % sum)


## Eine Antwort, die eine andere Angebotsnummer nennt (auch 0), gilt nicht.
static func _trade_answer_number(t) -> void:
	var g = t.fresh(17)
	t.give(g, 0, t.arr(1))
	t.give(g, 1, t.arr(0, 0, 0, 0, 1))
	t.ok(g.propose_trade(1, t.arr(1), t.arr(0, 0, 0, 0, 1)), "Angebot")
	var n := int(g.pending_trade.n)
	for wrong in [0, 1, n + 1]:
		if wrong != n:
			t.no(g.respond_trade(true, "", wrong), "Antwort auf Angebot %d gilt nicht" % wrong)
	t.eq(g.phase, Game.Phase.TRADE_PENDING, "Angebot bleibt offen")
	t.ok(g.respond_trade(true, "", n), "Antwort mit der richtigen Nummer")
	t.eq(g.players[0].res, t.arr(0, 0, 0, 0, 1), "Handel ausgeführt")


## Monopol: Das Ereignis nennt je Spieler, was er abgab; der Ausspielende gibt nichts.
static func _monopoly_event(t) -> void:
	var g = t.fresh(21)
	t.give(g, 1, t.arr(0, 0, 3))
	t.give(g, 2, t.arr(0, 0, 2))
	t.give(g, 0, t.arr(0, 0, 1))
	g.players[0].dev_cards.append({"type": "monopoly", "turn": 0})
	var seen: Array = []
	g.event.connect(func(k, d): if k == "monopoly": seen.append(d))
	t.ok(g.play_dev("monopoly", {"res": Res.WOOL}), "Monopol Wolle")
	t.check(seen.size() == 1, "Ein Monopol-Ereignis")
	if seen.size() == 1:
		t.eq(seen[0].taken, [0, 3, 2, 0], "Abgegeben je Spieler")
		t.eq(int(seen[0].count), 5, "Zusammen 5 Wolle")


## Fehler aus tests/invarianten.gd: Stieg ein Gegner aus, während der Dieb sein Opfer wählt, blieb er (ohne Karten)
## wählbar. Jetzt fällt er heraus; ist niemand mehr übrig, geht der Zug ohne Diebstahl weiter.
static func _leave_while_stealing(t) -> void:
	var g = t.fresh(8)
	var hi: int = t.producing_hex(g)
	var vs: Array = g.board.hexes[hi].vertices
	g.buildings[vs[0]] = {"player": 1, "city": false}
	g.buildings[vs[3]] = {"player": 2, "city": false}
	t.give(g, 1, t.arr(1))
	t.give(g, 2, t.arr(0, 1))
	g.turn_order = [0, 1, 2, 3]
	g.return_phase = Game.Phase.MAIN
	g.phase = Game.Phase.MOVE_STORM
	t.ok(g.move_storm(hi), "Sturm auf das Feld zweier Gegner")
	t.eq(g.phase, Game.Phase.STEAL, "Dieb wählt")
	t.ok(g.leave(1), "Gegner 1 steigt aus")
	t.eq(g.steal_candidates, [2], "Nur noch Gegner 2 ist Opfer")
	t.no(g.steal(1), "Vom Ausgestiegenen wird nicht gezogen")
	t.ok(g.leave(2), "Gegner 2 steigt aus")
	t.eq(g.phase, Game.Phase.MAIN, "Ohne Opfer geht der Zug weiter")
	t.check(Res.total(g.players[0].res) == 0, "Nichts gestohlen")


## Aussteigen ohne Ersatz: wann es geht und was danach gilt (Karten zurück, Figuren bleiben, nie mehr am Zug).
static func _leave_rules(t) -> void:
	var s = Game.new()
	s.setup(t.cfg, ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"], 4, 0)
	t.check(s.leave_block(1) != "", "Im Aufbau kein Aussteigen")
	t.no(s.leave(1), "Im Aufbau kein Aussteigen")
	var g = t.fresh(12)
	g.turn_order = [0, 1, 2, 3]
	t.check(g.leave_block(4) != "" and g.leave_block(-1) != "", "Unbekannter Platz")
	g.phase = Game.Phase.MOVE_STORM
	t.check(g.leave_block(0) != "", "Wer am Zug ist, steigt nicht mitten im Sturm aus")
	t.eq(g.leave_block(2), "", "Ein anderer darf auch jetzt")
	g.phase = Game.Phase.DISCARD
	g.discard_queue = [3]
	g.discard_needed = {3: 4}
	t.check(g.leave_block(3) != "", "Wer abwerfen muss, steigt erst danach aus")
	g.discard_queue = []
	g.discard_needed = {}
	g.phase = Game.Phase.TRADE_PENDING
	g.pending_trade = {"from": 0, "to": 1, "give": t.arr(1), "want": t.arr(0, 1), "n": 1}
	t.check(g.leave_block(2) != "", "Bei offenem Angebot nicht")
	t.no(g.leave(2), "Bei offenem Angebot nicht")
	g.pending_trade = {}
	g.phase = Game.Phase.MAIN
	# Spieler 2 steigt aus: Karten zurück in Bank und Stapel, Figuren bleiben.
	t.give(g, 2, t.arr(2, 1, 0, 0, 3))
	g.players[2].dev_cards = [{"type": "guard", "turn": 0}, {"type": "victory_point", "turn": 0}]
	var v: int = g.board.hexes[t.producing_hex(g)].vertices[0]
	g.buildings[v] = {"player": 2, "city": false}
	var bank: Array = g.bank.duplicate()
	var deck: int = g.dev_deck.size()
	t.ok(g.leave(2), "Spieler 2 steigt aus")
	t.check(g.has_left(2) and not g.turn_order.has(2), "Spieler 2 ist raus")
	t.eq(Res.total(g.players[2].res), 0, "Seine Rohstoffe sind weg")
	t.eq(g.bank, Res.add(bank, t.arr(2, 1, 0, 0, 3)), "… und liegen wieder in der Bank")
	t.eq(g.dev_deck.size(), deck + 2, "Seine Entwicklungskarten liegen wieder im Stapel")
	t.eq(str(g.dev_deck[0]) + str(g.dev_deck[1]), "victory_pointguard", "… und zwar unten")
	t.check(g.buildings.has(v) and g.public_vp(2) == 1, "Seine Figuren und Punkte bleiben")
	t.eq(g._next_in_turn(1), 3, "Nach Spieler 1 kommt jetzt Spieler 3")
	t.eq(g.active, 0, "Spieler 0 bleibt am Zug")
	t.no(g.leave(2), "Zweimal aussteigen geht nicht")
	# Wer am Zug ist, steigt aus: der Nächste ist dran und würfelt.
	var turn: int = g.turn_number
	t.ok(g.leave(0), "Spieler am Zug steigt aus")
	t.check(g.active == 1 and g.phase == Game.Phase.ROLL and g.turn_number == turn + 1, "Der Nächste ist dran")
	t.check(g.leave_block(1) != "" and g.leave_block(3) != "", "Mindestens zwei spielen weiter")
	g.phase = Game.Phase.GAME_OVER
	t.check(g.leave_block(3) != "", "Nach dem Ende nicht mehr")


## Volksfähigkeiten: fehlende Angaben gelten nicht als Rohstoff 0; der Tiefe Stollen braucht ein Gebirge am Gebäude.
static func _ability_args(t) -> void:
	var g = t.fresh(31)
	g.players[0].ability_charge = 9
	t.give(g, 0, t.arr(0, 2))
	t.no(g.use_ability({"give": 1}), "Markttag ohne Wunschrohstoff")
	t.no(g.use_ability({"get": 0}), "Markttag ohne Abgabe")
	t.eq(g.players[0].res, t.arr(0, 2), "Nichts getauscht")
	var h = t.fresh(32)
	h.active = 1
	h.players[1].ability_charge = 9
	var plain := -1
	for vi in h.board.vertices.size():
		var mountain := false
		for hi in h.board.vertices[vi].hexes:
			mountain = mountain or h.board.hexes[hi].terrain == "mountains"
		if not mountain and h.board.vertices[vi].hexes.size() == 3:
			plain = vi
			break
	h.buildings[plain] = {"player": 1, "city": false}
	t.check(h.ability_block_reason(1).begins_with("Kein eigenes"), "Gebäude ohne Gebirge reicht nicht")
	t.no(h.use_ability(), "Tiefer Stollen ohne Gebirge")


## Brettkonfiguration: Fehlt eine der beiden Hafenzahlen, werden die Häfen aus den Verhältnissen berechnet.
static func _board_config(t) -> void:
	var base := {"radius": 2, "terrain_ratio": {"forest": 1}, "harbor_ratio": {"coast_edges": 30, "generic": 4, "per_resource": 1}}
	for given in ["harbors_generic", "harbors_per_resource"]:
		var c := base.duplicate(true)
		c[given] = 3
		var out := HexBoard.resolve_config(c)
		t.check(out.has("harbors_generic") and out.has("harbors_per_resource"), "Nur %s angegeben: beide Hafenzahlen da" % given)
		t.eq([int(out.get("harbors_generic", -1)), int(out.get("harbors_per_resource", -1))], [4, 1], "Nur %s angegeben: aus den Verhältnissen" % given)
	var full := base.duplicate(true)
	full["harbors_generic"] = 6
	full["harbors_per_resource"] = 2
	var out := HexBoard.resolve_config(full)
	t.eq([int(out.harbors_generic), int(out.harbors_per_resource)], [6, 2], "Beide angegeben: bleiben")
	# Null Häfen einer Art ist erlaubt, negativ nicht.
	var zero := HexBoard.resolve_config(full)
	zero["harbors_generic"] = 0
	t.eq(HexBoard.validate_config(zero), "", "Null allgemeine Häfen sind erlaubt")
	zero["harbors_per_resource"] = 0
	t.eq(HexBoard.validate_config(zero), "", "Null Rohstoffhäfen sind erlaubt")
	zero["harbors_generic"] = -1
	t.check(HexBoard.validate_config(zero) != "", "Negative Hafenzahl ist ein Fehler")
	# Eine falsche Konfiguration baut kein halbes Brett (genau eine Fehlermeldung, Brett leer).
	var bad := HexBoard.resolve_config(full)
	bad["terrain"] = {"forest": 3}
	var b := HexBoard.new()
	var rng := RandomNumberGenerator.new()
	var errors: int = t._errlog.count
	var msg := b.generate(bad, {}, rng)
	t.check(msg != "" and b.hexes.is_empty() and b.vertices.is_empty(), "Falsches Brett: Meldung, kein Brett")
	t.eq(t._errlog.count - errors, 1, "Falsches Brett: genau eine Fehlermeldung")
	t._errlog.count = errors


## Landschaften aus den Verhältnissen: größter Rest zuerst, bei Gleichstand größerer Anteil, dann die Reihenfolge;
## gleich viele Felder für ungleiche Anteile sind erlaubt. Hier unabhängig nachgerechnet.
static func _derive_terrain(t) -> void:
	var ratios: Array = [
		{"forest": 4, "pasture": 4, "fields": 4, "hills": 3, "mountains": 3},
		{"hills": 3, "forest": 4, "mountains": 3, "pasture": 4, "fields": 4},
		{"forest": 2, "hills": 1},
		{"forest": 1, "hills": 1, "mountains": 1},
		{"mountains": 5, "forest": 1, "hills": 2.5},
		{"a": 2, "b": 2, "c": 2, "d": 2},
		{"a": 3, "b": 3, "c": 3, "d": 3, "e": 3},
		{"a": 1, "b": 2, "c": 2, "d": 1},
	]
	for ratio in ratios:
		for land in [5, 6, 7, 9, 10, 13, 19, 37, 61, 91]:
			for per_desert in [19.0, 10.0]:
				var got := HexBoard.derive_terrain(land, ratio, per_desert)
				var want := _terrain_expected(land, ratio, per_desert)
				t.eq(got, want, "Landschaften für %d Felder, %s, Wüste je %d" % [land, str(ratio), int(per_desert)])
	t.eq(HexBoard.derive_terrain(5, {}, 19.0), {"desert": 5}, "Ohne Verhältnisse: alles Wüste")


static func _terrain_expected(land: int, ratio: Dictionary, per_desert: float) -> Dictionary:
	var deserts := maxi(1, roundi(land / per_desert))
	var rest := land - deserts
	var keys: Array = ratio.keys()
	var total := 0.0
	for k in keys:
		total += float(ratio[k])
	var out := {}
	var order: Array = []
	var used := 0
	for i in keys.size():
		var q := rest * float(ratio[keys[i]]) / total
		out[keys[i]] = int(floor(q))
		used += int(floor(q))
		order.append({"rem": q - floor(q), "share": float(ratio[keys[i]]), "i": i})
	# Einfache Auswahl statt Sortieren: jeweils den besten noch nicht bedachten Eintrag.
	for j in rest - used:
		var best: Dictionary = {}
		for e in order:
			if e.has("done"):
				continue
			if best.is_empty() or e.rem > best.rem + 1e-9 or (absf(e.rem - best.rem) <= 1e-9 and (e.share > best.share or (e.share == best.share and e.i < best.i))):
				best = e
		best["done"] = true
		out[keys[best.i]] += 1
	out["desert"] = deserts
	return out


## Prüfung „6 und 8 nie nebeneinander“ selbst: Sie muss ein heißes Paar auch erkennen.
static func _hot_numbers(t) -> void:
	var g = t.fresh(5)
	var b = g.board
	t.check(b.numbers_spread() and b._hot_numbers_apart(), "Erzeugtes Brett ist verteilt")
	var land: Array = b.land_hexes()
	for pair in [[6, 8], [8, 8], [6, 6]]:
		var a: int = land[0]
		var n: int = b.neighbors_of_hex(a).filter(func(x): return b.hexes[x].land)[0]
		var keep := [b.hexes[a].number, b.hexes[n].number]
		b.hexes[a].number = pair[0]
		b.hexes[n].number = pair[1]
		t.check(not b._hot_numbers_apart(), "%d neben %d wird erkannt" % pair)
		t.check(not b.numbers_spread(), "%d neben %d: nicht verteilt" % pair)
		b.hexes[a].number = keep[0]
		b.hexes[n].number = keep[1]
	t.check(b.numbers_spread(), "Zurückgesetzt wieder verteilt")


## Namen und Fähigkeitsstufen eines Spielers.
static func _player_names_and_levels(t) -> void:
	var p := PlayerState.new()
	p.index = 2
	t.eq(p.people_name(), "Spieler 3", "Ohne Volk: Spieler und Platznummer ab 1")
	p.people = {"name": "Bergvolk"}
	p.player_name = PlayerState.BOT_NAME
	t.eq(p.short_name(), "Computer – Bergvolk", "Computer heißen nach Volk")
	p.player_name = "Anna"
	t.eq(p.short_name(), "Anna", "Menschen heißen beim Namen")
	p.player_name = ""
	t.eq(p.short_name(), "Bergvolk", "Ohne Namen der Volksname")
	p.people = {"name": "X", "ability": {"amount": 1, "cooldown": 5, "text": "kurz", "text_more": "mehr",
		"levels": [{}, {"amount_plus": 1}, {"amount_plus": 1, "cooldown_minus": 1}]}}
	t.eq(str(p.ability().text), "kurz", "Stufe 1: Grundtext")
	t.eq(int(p.ability().amount), 1, "Stufe 1: Grundmenge")
	p.ability_bought = 1
	t.eq(str(p.ability().text), "mehr", "Stufe 2: Text für die doppelte Menge")
	t.eq([int(p.ability().amount), int(p.ability().cooldown)], [2, 5], "Stufe 2: doppelte Menge, gleiche Abklingzeit")
	p.ability_bought = 5
	t.eq([p.ability_level(), int(p.ability().cooldown)], [3, 4], "Stufe 3 (höchstens): 1 Zug kürzer")
	p.people.ability.levels[1] = {"amount_plus": 0}
	p.ability_bought = 1
	t.eq(str(p.ability().text), "kurz", "Ohne mehr Menge bleibt der Grundtext")


static func _res_describe(t) -> void:
	t.eq(Res.describe([1, 0, 0, 0, 2]), "1 Holz, 2 Erz", "Text nennt nur vorhandene Rohstoffe")
	t.eq(Res.describe(Res.empty()), "nichts", "Leere Menge")
	t.eq(Res.describe([0, 3, 0, 0, 0]), "3 Lehm", "Ein Rohstoff")


## Archipel-Start: Startvorrat samt Bonus für den fehlenden Rohstoff und den Sitzplatz; die zwei Startdörfer
## öffnen zusammen so viele Heimatfelder wie möglich.
static func _archipel_start(t) -> void:
	var base := AGame.load_config()
	for n in [2, 3, 4]:
		for sd in [1, 4, 9, 23, 31, 47, 58, 66, 71, 89]:
			var g := AGame.new()
			var peoples: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"].slice(0, n)
			t.eq(g.setup(base, peoples, sd), "", "Archipel %d Spieler, Seed %d" % [n, sd])
			var start := AGame.from_cost(g.cfg.start.stock)
			var bonus := int(g.cfg.start.missing_bonus)
			var seat: Array = g.cfg.start.get("seat_bonus", [])
			for p in n:
				var stock: Array = g.players[p].stock
				var missing: int = g.board.islands[g.players[p].home].missing
				var extra: int = (bonus if missing >= 0 else 0) + (int(seat[p]) if p < seat.size() else 0)
				# Der Starthafen des Seefahrerbunds deckt nahe Inseln auf; jede bringt still den Entdeckerbonus.
				var found := 0
				if bool(g.people_rule(p, "start_harbor", false)):
					for isl in g.discovered:
						found += 1 if g.board.islands[isl].kind != "home" else 0
				var total := AGame.total(stock) - AGame.total(start) - extra
				t.check(total >= 0 and total <= found * int(g.rules.get("discovery_bonus", 1)), "Startvorrat Platz %d (%d Spieler, Seed %d): %d zu viel" % [p, n, sd, total])
				if missing >= 0:
					t.check(stock[missing] >= start[missing] + bonus, "Fehlender Rohstoff mit Bonus (Platz %d, Seed %d)" % [p, sd])
				for i in AGame.GOODS:
					t.check(stock[i] >= start[i], "Startvorrat nie kleiner (Platz %d, %s)" % [p, AGame.KEYS[i]])
				# Startdörfer: größte Abdeckung der Heimatfelder unter allen nicht benachbarten Paaren.
				var verts := g.island_vertices(int(g.players[p].home))
				# Wertung wie beim Aufbau ohne den Zufallsanteil (< 1): Felder × 100 + Augen + 50 für ein Küstendorf.
				var best := 0.0
				for i in verts.size():
					for j in range(i + 1, verts.size()):
						if not g.board.vertices[verts[i]].neighbors.has(verts[j]):
							best = maxf(best, _start_score(g, [verts[i], verts[j]]))
				var mine := g.villages_of(p)
				t.eq(mine.size(), 2, "Zwei Startdörfer (Platz %d)" % p)
				t.check(_start_score(g, mine) > best - 1.0, "Startdörfer sind das beste Paar (Platz %d, %d Spieler, Seed %d)" % [p, n, sd])


static func _start_score(g, vs: Array) -> float:
	var seen := {}
	var pips := 0
	var coast := false
	for v in vs:
		coast = coast or g.board.vertices[v].coastal
		for hi in g.board.land_hexes_of_vertex(v):
			if not seen.has(hi):
				seen[hi] = true
				pips += g.Board.pips(int(g.board.hexes[hi].number))
	return seen.size() * 100.0 + pips + (50.0 if coast else 0.0)


static func _cover(g, vs: Array) -> int:
	var seen := {}
	for v in vs:
		for hi in g.board.land_hexes_of_vertex(v):
			seen[hi] = true
	return seen.size()


## Archipel-Abfragen, die die Anzeige und die Computer nutzen: freie Felder, Monument-Bedingungen, Handelshafen,
## Sturmziele und das Ereignis zur 7.
static func _archipel_queries(t) -> void:
	var g := AGame.new()
	g.setup(AGame.load_config(), ["handelsliga", "bergvolk", "waldlaeufer"], 6)
	var free := -1
	for hi in g.slots.size():
		if g.board.hexes[hi].land and g.board.hex_res(hi) >= 0 and g.slots[hi][AGame.CENTER_SLOT] == null:
			free = hi
			break
	t.check(free >= 0, "Archipel: ein freies Zahlenfeld")
	t.eq([g.field_level(free), g.field_owner(free)], [0, -1], "Freies Feld: Stufe 0, kein Besitzer")
	t.eq([g.field_level(-1), g.field_level(g.slots.size())], [0, 0], "Außerhalb: Stufe 0")
	var own: Array = g.fields_of(0)
	t.eq(g.field_level(own[0]), 1, "Eigenes Feld: Stufe 1")
	# Monument-Bedingung „Felder auf Stufe 3“ zählt genau diese.
	t.eq(g.need_value(0, "level3"), 0, "Noch kein Feld auf Stufe 3")
	g.slots[own[0]][AGame.CENTER_SLOT].level = 3
	g.slots[own[1]][AGame.CENTER_SLOT].level = 3
	g.slots[own[2]][AGame.CENTER_SLOT].level = 2
	t.eq(g.need_value(0, "level3"), 2, "Zwei Felder auf Stufe 3")
	t.check(g.need_ok(0, {"level3": 2}) and not g.need_ok(0, {"level3": 3}), "Bedingung erfüllt bzw. nicht")
	t.eq(g.need_value(0, "unbekannt"), 0, "Unbekannte Bedingung zählt 0")
	# Handelshafen gilt nur mit eigenem Dorf an einer seiner Ecken.
	if not g.board.trade_port.is_empty():
		t.check(not g.has_port_village(0) and not g.port_applies(0, 0), "Ohne Dorf am Handelshafen kein Kurs")
		var pv: int = int(g.board.trade_port.vertices[0])
		var keep: int = g.village[pv]
		g.village[pv] = 1
		t.check(g.has_port_village(1) and not g.has_port_village(0), "Dorf am Handelshafen zählt nur für seinen Besitzer")
		var res := int(g.board.trade_port.resource)
		t.check(g.port_applies(1, res if res >= 0 else 0), "Kurs des Handelshafens gilt")
		if res >= 0:
			t.check(not g.port_applies(1, (res + 1) % AGame.RAW), "Rohstoffhafen gilt nur für seinen Rohstoff")
		g.village[pv] = keep
	# Sturmziele: nie das aktuelle Feld, nie Meer, Heimatfeld oder eigene kleine Insel.
	for hi in g.storm_targets():
		var h: Dictionary = g.board.hexes[hi]
		t.check(hi != g.storm_hex and h.land and h.terrain != g.Board.HOME_TERRAIN, "Sturmziel %d ist erlaubt" % hi)
		t.check(int(g.board.islands[int(h.island)].get("owner", -1)) < 0, "Sturmziel %d liegt nicht auf einer eigenen Insel" % hi)
	var owned := false
	for isl in g.board.islands:
		owned = owned or int(isl.get("owner", -1)) >= 0
	if owned:
		for hi in g.board.hexes.size():
			var isl: Dictionary = g.board.islands[int(g.board.hexes[hi].island)] if int(g.board.hexes[hi].island) >= 0 else {}
			if g.board.hexes[hi].land and int(isl.get("owner", -1)) >= 0:
				g.visible[hi] = true
		for hi in g.storm_targets():
			t.check(int(g.board.islands[int(g.board.hexes[hi].island)].get("owner", -1)) < 0, "Auch sichtbar: keine eigene Insel als Sturmziel")
	var seen: Array = []
	g.event.connect(func(k, d): seen.append(k))
	t.check(g.roll_with(3, 4), "Archipel: 7 gewürfelt")
	t.check(g.phase == AGame.Phase.STORM and seen.has("storm_pending"), "Bei der 7 wartet der Sturm (Ereignis)")


## Archipel-Aktionen am Rand: Herstellen zählt je Werkstatt mit, Bauen kostet, fremder Zug baut nichts,
## Seewege mit unsinnigen Ecken, Entdeckerbonus, Spielerhandel tauscht beide Seiten, Bau-Ereignis nennt den Spieler.
static func _archipel_actions(t) -> void:
	var g := _a_main(t, 6)
	g.rules["craft_limit"] = 2
	var p := g.current
	var hf := g.home_field(p)
	var ws: Array = g.workshops_of(p)
	t.check(not ws.is_empty(), "Archipel: Startwerkstatt da")
	var w: Dictionary = ws[0]
	var ware := int(w.ware)
	g.players[p].stock[ware] = 8
	t.eq(g.crafts_for(p, ware), Vector2i(2, 2), "Vor dem Herstellen: 2 von 2 frei")
	var rec: Dictionary = g.craft(p, hf, int(w.slot), ware)
	t.check(not rec.is_empty(), "Herstellen")
	t.eq([int(g.workshops_of(p)[0].left), g.crafts_left(p, hf, int(w.slot))], [1, 1], "Danach 1 frei")
	t.eq(g.crafts_for(p, ware), Vector2i(1, 2), "crafts_for zählt mit")
	t.eq(g.crafts_free(p), 1 + (g.workshops_of(p).size() - 1) * 2, "crafts_free summiert alle Werkstätten")
	t.check(g.uncraft(rec), "Zurücknehmen")
	t.eq(g.crafts_for(p, ware), Vector2i(2, 2), "Zurückgenommen: wieder 2 frei")
	t.eq(int(g.slots[hf][int(w.slot)].used), 0, "Verbrauch zurückgesetzt")
	# Bauen kostet: ohne Waren kein Weg, auch wenn er anschließt.
	var road := -1
	for ei in g.road.size():
		if g.road[ei] < 0 and g._road_connects(p, ei):
			road = ei
			break
	var keep: Array = g.players[p].stock.duplicate()
	g.players[p].stock = AGame.empty()
	t.check(not g.can_build_road(p, road) and not g.build_road(p, road), "Weg ohne Waren geht nicht")
	g.players[p].stock = keep
	var seen: Array = []
	g.event.connect(func(k, d): if k == "built": seen.append(d))
	t.check(g.build_road(p, road), "Weg mit Waren")
	t.check(seen.size() == 1 and int(seen[0].get("player", -1)) == p and str(seen[0].get("what", "")) == "road", "Bau-Ereignis nennt Spieler und Art")
	t.check(not g.can_build_road(p, road), "Auf einen gebauten Weg kein zweiter")
	t.check(not g.can_build_road(p, -1) and not g.can_build_road(p, g.road.size()), "Weg außerhalb des Bretts")
	# Würfeln nur zu Zugbeginn.
	var dice: Array = g.dice.duplicate()
	t.check(not g.roll_with(3, 4), "Kein zweiter Wurf in der Bauphase")
	t.check(g.phase == AGame.Phase.MAIN and g.dice == dice, "Bauphase und Würfel bleiben")
	# Monument-Bedingung „Dorf auf der Hauptinsel“ zählt die Dörfer dort.
	t.eq(g.need_value(p, "main_village"), 0, "Kein Dorf auf der Hauptinsel")
	var mains: Array = []
	for vi in g.village.size():
		if g.board.vertex_island[vi] >= 0 and g.board.islands[g.board.vertex_island[vi]].kind == "main" and g.village_spot_free(vi):
			mains.append(vi)
			g.village[vi] = p
			if mains.size() == 2:
				break
	t.eq(g.need_value(p, "main_village"), mains.size(), "Dörfer auf der Hauptinsel gezählt")
	for vi in mains:
		g.village[vi] = -1
	# Fremder Zug: kein Ausbau, auch am eigenen Feld.
	var other := (p + 1) % g.players.size()
	var of: int = g.fields_of(other)[0]
	g.players[other].stock = AGame.empty()
	for i in AGame.RAW:
		g.players[other].stock[i] = 12
	for i in AGame.GOODS:
		g.players[other].stock[i] = 12
	t.check(g.upgrade_cost(other, of, AGame.CENTER_SLOT) != AGame.empty(), "Vorbedingung: Ausbau kostet")
	t.check(not g.can_upgrade(other, of, AGame.CENTER_SLOT), "Ausbau nur im eigenen Zug")
	t.check(not g.can_upgrade(p, -1, AGame.CENTER_SLOT) and not g.can_upgrade(p, g.slots.size(), 0), "Ausbau außerhalb des Bretts")
	# Seeweg mit unsinnigen Ecken (auch wenn die letzte Ecke ein eigener Hafen wäre).
	var last := g.village.size() - 1
	var kv: int = g.village[last]
	var kh: bool = g.harbor[last]
	g.village[last] = p
	g.harbor[last] = true
	t.check(not g.can_build_sealane(p, -1, 0) and not g.can_build_sealane(p, 0, -1), "Seeweg mit Ecke -1")
	t.check(not g.can_build_sealane(p, last, -1), "Seeweg zu Ecke -1")
	# Ecke -1 meint nicht die letzte Ecke (GDScript zählt negative Indizes von hinten).
	for i in AGame.GOODS:
		g.players[p].stock[i] = 12
	var tested := 0
	for to_v in g.village.size():
		if g.cross_spot_ok(p, last, to_v):
			t.check(g.can_build_sealane(p, last, to_v), "Vorbedingung: Seeweg von der letzten Ecke möglich")
			t.check(not g.can_build_sealane(p, -1, to_v), "Seeweg von Ecke -1 geht nicht")
			tested += 1
			break
	for from_v in g.harbors_of(p):
		if from_v != last and g.cross_spot_ok(p, from_v, last):
			t.check(not g.can_build_sealane(p, from_v, -1), "Seeweg nach Ecke -1 geht nicht")
			tested += 1
			break
	g.village[last] = kv
	g.harbor[last] = kh
	# Spielerhandel: beide Seiten geben ab und bekommen.
	var a := g.current
	var b := (a + 1) % g.players.size()
	g.players[a].stock = [3, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	g.players[b].stock = [0, 0, 0, 0, 3, 0, 0, 0, 0, 0]
	t.check(g.player_trade(a, [2, 0, 0, 0, 0, 0, 0, 0, 0, 0], b, [0, 0, 0, 0, 1, 0, 0, 0, 0, 0]), "Spielerhandel")
	t.eq(g.players[a].stock, [1, 0, 0, 0, 1, 0, 0, 0, 0, 0], "Spielerhandel: Anbieter")
	t.eq(g.players[b].stock, [2, 0, 0, 0, 2, 0, 0, 0, 0, 0], "Spielerhandel: Partner")
	# Entdeckerbonus: eine neu entdeckte Insel bringt 1 Rohstoff.
	var d := _a_main(t, 11)
	var q := d.current
	var bonus_seen := []
	d.event.connect(func(k, e): if k == "revealed": bonus_seen.append(e))
	var hv := -1
	for vi in d.villages_of(q):
		if d.board.vertices[vi].coastal and not d.harbor[vi]:
			hv = vi
	if hv >= 0:
		for i in AGame.GOODS:
			d.players[q].stock[i] = 6
		var before := AGame.total(d.players[q].stock)
		var cost := AGame.total(d.cost_of("harbor"))
		t.check(d.build_harbor(q, hv), "Hafen bauen")
		var found := 0
		for e in bonus_seen:
			found += e.islands.size()
		t.eq(AGame.total(d.players[q].stock), before - cost + found * int(d.rules.get("discovery_bonus", 1)), "Je entdeckte Insel 1 Rohstoff (%d Inseln)" % found)


## Archipel in der Bauphase des ersten Spielers (ohne Würfelglück: Wurf 2+3).
static func _a_main(t, sd: int) -> AGame:
	var g := AGame.new()
	g.setup(AGame.load_config(), ["handelsliga", "bergvolk", "waldlaeufer"], sd)
	g.roll_with(2, 3)
	t.eq(g.phase, AGame.Phase.MAIN, "Archipel: Bauphase")
	return g


## Spielstände mit beschädigten Bauten oder einem Sturm auf Feld 0 laden richtig.
static func _archipel_save_shape(t) -> void:
	var g := _a_main(t, 6)
	var d: Dictionary = g.to_dict()
	var hi: int = g.fields_of(0)[0]
	var broken: Dictionary = d.duplicate(true)
	broken.slots[hi][AGame.CENTER_SLOT].erase("owner")
	var g2 := AGame.new()
	t.check(g2.from_dict(AGame.load_config(), broken) != "", "Bau ohne Besitzer: Spielstand beschädigt")
	for key in ["kind", "level", "ware"]:
		var b2: Dictionary = d.duplicate(true)
		b2.slots[hi][AGame.CENTER_SLOT].erase(key)
		t.check(AGame._save_shape_error(b2) != "", "Bau ohne %s: Spielstand beschädigt" % key)
	var land0 := -1
	for i in g.board.hexes.size():
		if g.board.hexes[i].land:
			land0 = i
			break
	var s0: Dictionary = d.duplicate(true)
	s0.storm_hex = land0
	var g3 := AGame.new()
	t.eq(g3.from_dict(AGame.load_config(), s0), "", "Sturm auf Feld %d laden" % land0)
	t.eq(g3.storm_hex, land0, "Sturm bleibt auf Feld %d" % land0)
