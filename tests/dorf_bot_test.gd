extends SceneTree
## Aufbau NEU („Dorf“): Computer-Dörfer (scripts/dorf/d_bot.gd). Jede Stufe baut ihr eigenes Dorf, ohne einen
## abgelehnten Befehl; Schwer wächst schneller und weiter als Mittel, Mittel als Leicht.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_bot_test.gd

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")
const Sim = preload("res://tests/dorf_sim.gd")

const LEVELS: Array = ["easy", "medium", "hard"]
const PEOPLES: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

var _fails := 0
var _checks := 0
var _cfg := {}


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = DGame.load_config()
	for t in ["_test_values", "_test_levels", "_test_same_moves", "_test_save", "_test_wish", "_test_four", "_test_feierabend",
			"_test_easy_passive", "_test_raids", "_test_ladder", "_test_bonus", "_test_weights", "_test_sim", "_test_hall"]:
		var before := _fails
		call(t)
		print("%s %s" % ["ok  " if _fails == before else "FEHL", t])
	print("dorf_bot_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(ErrorGuard.code(_fails == 0))


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (ist %s, soll %s)" % [msg, str(a), str(b)])


func _new(levels: Array, seed_value: int) -> Array:
	var g := DGame.new()
	g.setup(_cfg, PEOPLES.slice(0, levels.size()), seed_value)
	var bots: Array = []
	for p in levels.size():
		bots.append(DBot.new(g, p, str(levels[p])))
	return [g, bots]


func _run(g: DGame, bots: Array, minutes: float) -> void:
	for k in int(minutes * 60.0 * DGame.TICKS_PER_SECOND):
		g.step()
		for b in bots:
			b.tick()


func _built(g: DGame, p: int, type := "") -> int:
	var n := 0
	for b in g.buildings:
		if int(b.p) == p and bool(b.done) and (type == "" or str(b.type) == type):
			n += 1
	return n


func _decor(g: DGame, p: int) -> int:
	var n := 0
	for d in g.decor:
		if int(d.p) == p and not bool(d.get("gift", false)):
			n += 1
	return n


## Die Stufen stehen in dorf.json und steigen in die richtige Richtung.
func _test_values() -> void:
	var bot: Dictionary = _cfg.get("bot", {})
	for key in ["think_seconds", "grow_seconds", "max_pop", "stock_cap", "stock_max", "actions", "reach", "farm_pop", "lager", "craft_pop", "guards", "schmuck", "ausbau"]:
		if check(bot.has(key), "Wert bot.%s" % key):
			for lv in LEVELS:
				check((bot[key] as Dictionary).has(lv), "bot.%s.%s" % [key, lv])
	var four: Array = LEVELS + ["brutal"]
	for key in bot:
		for lv in four:
			check((bot[key] as Dictionary).has(lv), "bot.%s.%s" % [key, lv])
	for key in ["max_pop", "actions", "reach", "guards", "stock_cap", "stock_max", "ausbau"]:
		for k in 3:
			check(float(bot[key][four[k]]) <= float(bot[key][four[k + 1]]), "%s steigt mit der Stufe (%s → %s)" % [key, four[k], four[k + 1]])
	for key in ["think_seconds", "grow_seconds"]:
		for k in 3:
			check(float(bot[key][four[k]]) > float(bot[key][four[k + 1]]), "%s sinkt mit der Stufe (%s → %s)" % [key, four[k], four[k + 1]])
	eq(float(bot.raid_gap.easy), 0.0, "Leicht greift nie an")
	for k in range(1, 3):
		check(float(bot.raid_gap[four[k]]) > float(bot.raid_gap[four[k + 1]]), "Angriffe häufiger mit der Stufe (%s)" % four[k + 1])
		check(float(bot.raid_margin[four[k]]) >= float(bot.raid_margin[four[k + 1]]), "mutiger mit der Stufe (%s)" % four[k + 1])
	for lv in LEVELS:
		eq(int(bot.yield_bonus[lv]), 0, "%s: kein Ertragsvorteil" % lv)
	check(int(bot.yield_bonus.brutal) > 0 and int(bot.yield_bonus.brutal) <= 25, "Brutal: kleiner Ertragsvorteil")
	eq(DBot.LEVELS.size(), 4, "vier Stufen zur Wahl")
	check(DBot.is_level("brutal") and not DBot.is_level("unsinn"), "Stufen erkannt")
	eq(int(bot.guards.easy), 0, "Leicht stellt keine Wächter")
	for lv in LEVELS:
		check(float(bot.stock_max[lv]) > float(bot.stock_cap[lv]), "%s: Obergrenze über der Sparschwelle" % lv)


## Drei Stufen in derselben Welt, mehrere Welten: Jede baut, keine stockt, die Reihenfolge stimmt.
func _test_levels() -> void:
	for seed_value in [11, 28, 45]:
		var made := _new(LEVELS, seed_value)
		var g: DGame = made[0]
		var bots: Array = made[1]
		_run(g, bots, 6.0)
		var early: Array = [g.pop(0), g.pop(1), g.pop(2)]
		check(early[0] > 4, "Welt %d: Leicht wächst schon in 6 Minuten (%d)" % [seed_value, early[0]])
		check(early[2] > early[1] and early[1] > early[0], "Welt %d: nach 6 Minuten Schwer > Mittel > Leicht (%s)" % [seed_value, str(early)])
		# Bis zum fertigen Dorf: 22 Minuten (Bauzeit 2,5, Kosten x1,5 – vorher 18).
		_run(g, bots, 16.0)
		for p in 3:
			var lv := str(LEVELS[p])
			eq(int(bots[p].refused), 0, "Welt %d %s: kein abgelehnter Befehl" % [seed_value, lv])
			eq(g.pop(p), int(_cfg.bot.max_pop[lv]), "Welt %d %s: Dorf erreicht seine Größe" % [seed_value, lv])
			check(_built(g, p, "huette") >= 2, "Welt %d %s: Hütten gebaut" % [seed_value, lv])
			check(_built(g, p, "acker") >= 1 and _built(g, p, "pferch") >= 1, "Welt %d %s: Acker und Pferch" % [seed_value, lv])
			eq(g.guards(p).size(), int(_cfg.bot.guards[lv]), "Welt %d %s: Wächter wie vorgesehen" % [seed_value, lv])
			for r in Res.COUNT:
				check(int(g.players[p].res[r]) >= 0, "Welt %d %s: kein Vorrat unter null" % [seed_value, lv])
				check(int(g.players[p].res[r]) <= int(_cfg.bot.stock_max[lv]) + 12, "Welt %d %s: hortet nicht über die Obergrenze (%s)" % [seed_value, lv, str(g.players[p].res)])
			# Das Dorf steht beim eigenen Dorfplatz, nicht beim Nachbarn.
			for b in g.buildings:
				if int(b.p) == p:
					var own: float = Vector2(b.x, b.z).distance_to(g.players[p].start)
					for q in 3:
						if q != p:
							check(own < Vector2(b.x, b.z).distance_to(g.players[q].start), "Welt %d %s: %s steht im eigenen Land" % [seed_value, lv, str(b.type)])
		eq(_decor(g, 0), 0, "Welt %d: Leicht schmückt nicht" % seed_value)
		check(_decor(g, 1) >= 4 and _decor(g, 2) >= 4, "Welt %d: Mittel und Schwer schmücken ihr Dorf" % seed_value)
		check(_built(g, 2, "lager") >= 1, "Welt %d: Schwer baut ein zweites Lager" % seed_value)
		eq(_built(g, 0, "wahrzeichen"), 0, "Welt %d: Leicht baut kein Wahrzeichen" % seed_value)
		check(_built(g, 2, "wahrzeichen") == 1, "Welt %d: Schwer krönt sein Dorf mit dem Wahrzeichen" % seed_value)
		eq(_built(g, 0, "schmiede") + _built(g, 0, "kaserne"), 0, "Welt %d: Leicht baut weder Schmiede noch Kaserne" % seed_value)
		check(_built(g, 0) < _built(g, 1) and _built(g, 1) < _built(g, 2), "Welt %d: mehr Gebäude mit der Stufe" % seed_value)


## Gleiche Welt, gleiche Züge (kein Zufall im Computer).
func _test_same_moves() -> void:
	var a := _new(["hard", "medium"], 5)
	var b := _new(["hard", "medium"], 5)
	_run(a[0], a[1], 5.0)
	_run(b[0], b[1], 5.0)
	check(JSON.stringify(a[0].to_dict()) == JSON.stringify(b[0].to_dict()), "zwei Läufe, derselbe Stand")


## Nach dem Laden baut er weiter (seine Uhren stehen nicht im Spielstand).
func _test_save() -> void:
	var made := _new(["hard", "easy"], 9)
	var g: DGame = made[0]
	_run(g, made[1], 4.0)
	var g2 := DGame.new()
	if not check(g2.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mit Computer-Dörfern lädt"):
		return
	var bots: Array = [DBot.new(g2, 0, "hard"), DBot.new(g2, 1, "easy")]
	var pop_before := g2.pop(0)
	_run(g2, bots, 6.0)
	check(g2.pop(0) > pop_before, "wächst nach dem Laden weiter (%d > %d)" % [g2.pop(0), pop_before])
	eq(int(bots[0].refused) + int(bots[1].refused), 0, "kein abgelehnter Befehl nach dem Laden")


## Online am Gast: Er wünscht nur, ausführen darf der Host.
func _test_wish() -> void:
	var made := _new(["hard"], 3)
	var g: DGame = made[0]
	var bot: DBot = made[1][0]
	var wishes: Array = []
	bot.act = func(name: String, args: Array): wishes.append([name, args])
	var before := JSON.stringify(g.to_dict())
	for k in 60:
		bot._next = 0
		bot.tick()
	check(not wishes.is_empty(), "er meldet Wünsche")
	eq(JSON.stringify(g.to_dict()), before, "und ändert die Partie nicht selbst")
	for w in wishes:
		eq(g.why_not(0, str(w[0]), w[1]), "", "Wunsch %s wäre erlaubt" % str(w[0]))


## Vier Dörfer auf einer Karte kommen sich nicht ins Gehege.
func _test_four() -> void:
	var made := _new(["hard", "hard", "medium", "easy"], 21)
	var g: DGame = made[0]
	_run(g, made[1], 12.0)
	for p in 4:
		eq(int(made[1][p].refused), 0, "Platz %d: kein abgelehnter Befehl" % p)
		check(g.pop(p) >= 12, "Platz %d: Dorf gewachsen (%d)" % [p, g.pop(p)])


func _ways(g: DGame, p: int) -> int:
	var n := 0
	for c in g.paths:
		if int(g.paths[c].p) == p:
			n += 1
	return n


## Freie eines Dorfs, die dicht am Dorfplatz stehen.
func _at_hall(g: DGame, p: int) -> int:
	var n := 0
	for isl in g.islanders:
		if int(isl.p) == p and str(isl.task) == "idle" and Vector2(isl.x, isl.z).distance_to(g.players[p].start) < 8.0:
			n += 1
	return n


## Das fertige Dorf (Befund 24.12.: Im Schwer-Dorf standen am Ende 23 von 30 untätig am Dorfplatz, der Vorrat wuchs
## ohne Ende): Der Vorrat hat eine Obergrenze, der Computer baut aus dem Überschuss weiter aus (Pflasterwege,
## Fackeln an den Hütten, Markt), und wer frei ist, schlendert durchs Dorf statt am Dorfplatz zu stehen.
func _test_feierabend() -> void:
	var made := _new(["hard", "medium"], 11)
	var g: DGame = made[0]
	var bots: Array = made[1]
	check(bool(g.players[0].auto) and bool(g.players[1].auto), "Computer-Dörfer sind als solche vermerkt")
	_run(g, bots, 22.0)
	for p in 2:
		var lv := str(["hard", "medium"][p])
		eq(int(bots[p].refused), 0, "%s: kein abgelehnter Befehl" % lv)
		eq(g.pop(p), int(_cfg.bot.max_pop[lv]), "%s: Dorf steht" % lv)
		for r in Res.COUNT:
			check(int(g.players[p].res[r]) <= int(_cfg.bot.stock_max[lv]) + 12, "%s: Vorrat bleibt unter der Obergrenze (%s)" % [lv, str(g.players[p].res)])
		check(_ways(g, p) >= 8, "%s: Pflasterwege zu den Häusern (%d)" % [lv, _ways(g, p)])
		check(_decor(g, p) >= 6 + int(_cfg.bot.ausbau[lv]), "%s: weiter ausgebaut (%d Teile)" % [lv, _decor(g, p)])
		var idle := g.idle_count(p)
		check(idle > 0, "%s: es gibt Freie" % lv)
	# Wer gerade wohin schlendert, wechselt mit dem Takt: gemittelt über zehn Augenblicke im Abstand von 20 s.
	var at_hall := [0, 0]
	var idles := [0, 0]
	for k in 10:
		for p in 2:
			at_hall[p] += _at_hall(g, p)
			idles[p] += g.idle_count(p)
		_run(g, bots, 20.0 / 60.0)
	for p in 2:
		var lv := str(["hard", "medium"][p])
		check(int(at_hall[p]) * 2 < int(idles[p]), "%s: die Freien stehen nicht am Dorfplatz herum (%d von %d, über 10 Augenblicke)" % [lv, at_hall[p], idles[p]])
	# Vorrat steht still, wenn nichts mehr zu bauen ist.
	var stock: Array = (g.players[0].res as Array).duplicate()
	var where := {}
	for isl in g.islanders:
		if int(isl.p) == 0 and str(isl.task) == "idle":
			where[int(isl.id)] = Vector2(isl.x, isl.z)
	_run(g, bots, 3.0)
	# Was die Obergrenze erreicht hat, wächst nicht weiter; was knapp darunter liegt, füllt höchstens der letzte Gang auf.
	var top := int(_cfg.bot.stock_max.hard)
	for r in Res.COUNT:
		if int(stock[r]) >= top:
			eq(int(g.players[0].res[r]), int(stock[r]), "Schwer: fertig heißt fertig, der Vorrat wächst nicht weiter (%s)" % Res.KEYS[r])
		else:
			check(int(g.players[0].res[r]) <= top + 12, "Schwer: knapp unter der Obergrenze nur ein letzter Gang (%s)" % str(g.players[0].res))
	var moved := 0
	for isl in g.islanders:
		if where.has(int(isl.id)) and (where[int(isl.id)] as Vector2).distance_to(Vector2(isl.x, isl.z)) > 3.0:
			moved += 1
	check(moved * 2 > where.size(), "Schwer: die Freien wechseln den Platz (%d von %d)" % [moved, where.size()])
	# Niemand steht in einem Haus.
	for isl in g.islanders:
		for b in g.buildings:
			check(Vector2(isl.x, isl.z).distance_to(Vector2(b.x, b.z)) > float(g.btype(b).radius) * 0.85, "kein Bewohner steht im Haus")
	# Der Vermerk steht im Spielstand; bei Menschen warten die Freien weiter am Dorfplatz.
	var g2 := DGame.new()
	check(g2.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))) and bool(g2.players[0].auto), "Vermerk im Spielstand")
	var h := DGame.new()
	h.setup(_cfg, ["bergvolk"], 4)
	var home := {}
	for isl in h.islanders:
		home[int(isl.id)] = Vector2(isl.x, isl.z)
	for k in 2 * DGame.STROLL_TICKS:
		h.step()
	for isl in h.islanders:
		check((home[int(isl.id)] as Vector2).distance_to(Vector2(isl.x, isl.z)) < 0.1, "Mensch: Freie bleiben am Dorfplatz")

## Eine Partie mit Kampf „alle“, Räubern und Ziel „dorf“: Stufen je Platz. Gibt [Spiel, Computer].
func _war(levels: Array, seed_value: int, goal_n := 20) -> Array:
	var g := DGame.new()
	g.setup(_cfg, PEOPLES.slice(0, levels.size()), seed_value, "mittel", "dorf", goal_n, "alle")
	var bots: Array = []
	for p in levels.size():
		bots.append(DBot.new(g, p, str(levels[p])))
	return [g, bots]


## Leicht greift nie an (kein Banner, kein Räuberlager) und baut langsamer als Mittel.
func _test_easy_passive() -> void:
	for seed_value in [7, 19]:
		var made := _war(["easy", "medium"], seed_value, 40)
		var g: DGame = made[0]
		var flag := [false]
		_run(g, made[1], 10.0)
		var mid := [g.pop(0), g.pop(1)]
		for k in int(15.0 * 60.0 * DGame.TICKS_PER_SECOND):
			g.step()
			for b in made[1]:
				b.tick()
			flag[0] = flag[0] or bool(g.players[0].rally)
		eq(int(made[1][0].raids), 0, "Welt %d: Leicht greift nie an" % seed_value)
		check(not flag[0], "Welt %d: Leicht stellt nie ein Banner" % seed_value)
		check(mid[0] < mid[1], "Welt %d: Leicht baut langsamer (%s)" % [seed_value, str(mid)])
		eq(int(made[1][0].refused), 0, "Welt %d: kein abgelehnter Befehl" % seed_value)


## Ab Mittel greift er an: Schwer plündert oder räumt ein Lager, holt danach die Wächter heim, ohne abgelehnten Befehl.
func _test_raids() -> void:
	for seed_value in [7, 19]:
		var made := _war(["hard", "easy"], seed_value, 40)
		var g: DGame = made[0]
		var loot := [0]
		g.event.connect(func(kind: String, data: Dictionary):
			if kind == "plundered" and int(data.p) == 0:
				loot[0] += int(data.n))
		var home_again := false
		var was_out := false
		for k in int(30.0 * 60.0 * DGame.TICKS_PER_SECOND):
			g.step()
			for b in made[1]:
				b.tick()
			if bool(g.players[0].rally):
				was_out = true
			elif was_out:
				home_again = true
		print("  Welt %d: Schwer %d Angriffe, %d geplündert" % [seed_value, int(made[1][0].raids), loot[0]])
		check(int(made[1][0].raids) >= 2, "Welt %d: Schwer greift an (%d mal)" % [seed_value, int(made[1][0].raids)])
		check(loot[0] > 0, "Welt %d: Schwer plündert bei Leicht (%d)" % [seed_value, loot[0]])
		check(home_again, "Welt %d: und holt die Wächter wieder heim" % seed_value)
		eq(int(made[1][0].refused), 0, "Welt %d: kein abgelehnter Befehl" % seed_value)


## Rangliste: In der Partie gegeneinander gewinnt die höhere Stufe (Ziel 20 Bewohner, Kampf „alle“), Plätze getauscht.
func _test_ladder() -> void:
	var four: Array = LEVELS + ["brutal"]
	for k in 3:
		var wins := 0
		var games := 0
		for seed_value in [3, 14, 25]:
			for swap in [false, true]:
				var lv: Array = [four[k], four[k + 1]] if swap else [four[k + 1], four[k]]
				var made := _war(lv, seed_value)
				var g: DGame = made[0]
				for t in int(40.0 * 60.0 * DGame.TICKS_PER_SECOND):
					g.step()
					for b in made[1]:
						b.tick()
					if g.winner >= 0:
						break
				games += 1
				if g.winner >= 0 and str(lv[g.winner]) == str(four[k + 1]):
					wins += 1
		print("  Rangliste %s gegen %s: %d von %d" % [four[k + 1], four[k], wins, games])
		check(wins >= games - 1, "%s schlägt %s zuverlässig (%d von %d)" % [four[k + 1], four[k], wins, games])


## Brutal bringt etwas mehr heim; der Vorteil steht im Stand und in der Prüfsumme.
func _test_bonus() -> void:
	var made := _new(["brutal", "hard"], 5)
	var g: DGame = made[0]
	eq(int(g.players[0].yb), int(_cfg.bot.yield_bonus.brutal), "Brutal: Vorteil gesetzt")
	eq(int(g.players[1].yb), 0, "Schwer: kein Vorteil")
	var before := g.checksum()
	g.set_bonus(1, 10)
	check(g.checksum() != before, "Vorteil zählt in der Prüfsumme")
	g.set_bonus(1, 0)
	eq(g.checksum(), before, "ohne Vorteil wie vorher")
	_run(g, made[1], 3.0)
	var g2 := DGame.new()
	check(g2.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand lädt")
	eq(int(g2.players[0].yb), int(g.players[0].yb), "Vorteil kommt mit")
	eq(int(g2.players[0].yr), int(g.players[0].yr), "angesammelter Rest kommt mit")
	eq(g2.checksum(), g.checksum(), "gleiche Prüfsumme nach dem Laden")
	var g3 := DGame.new()
	g3.setup(_cfg, PEOPLES.slice(0, 1), 9)
	g3.set_bonus(0, 20)
	var got := 0
	for n in [1, 1, 1, 1, 1, 2, 3]:
		got += g3._bonus_yield(0, n)
	eq(got, 2, "20 Prozent von 10 Stück: zwei mehr")


## Gewichte der Stufe Brutal: Standard = wie ohne Gewichte; Grenzen halten; fehlende Datei = Standard; sie wirken.
func _test_weights() -> void:
	var d := DBot.default_weights()
	for k in DBot.WEIGHT_SPEC:
		eq(float(d[k]), float(DBot.WEIGHT_SPEC[k][0]), "Standard %s" % k)
		check(float(DBot.WEIGHT_SPEC[k][1]) <= float(DBot.WEIGHT_SPEC[k][0]) and float(DBot.WEIGHT_SPEC[k][0]) <= float(DBot.WEIGHT_SPEC[k][2]), "Spanne %s" % k)
	var c := DBot.clamp_weights({"guards": 99.0, "reach": "x", "fremd": 3.0})
	eq(float(c.guards), float(DBot.WEIGHT_SPEC.guards[2]), "zu groß wird begrenzt")
	eq(float(c.reach), 1.0, "Unlesbares = Standard")
	check(not c.has("fremd"), "fremde Schlüssel fallen weg")
	eq(DBot.load_weights("res://data/gibt_es_nicht.json"), {}, "fehlende Datei: Standard")
	check(not DBot.WEIGHT_SPEC.has("yield_bonus"), "Ertragsvorteil nicht trainierbar")
	# Ohne Gewichte und mit lauter Standard-Gewichten: dieselben Züge.
	var a := _new(["brutal", "hard"], 5)
	var g2 := DGame.new()
	g2.setup(_cfg, PEOPLES.slice(0, 2), 5)
	var b := [g2, [DBot.new(g2, 0, "brutal", DBot.default_weights()), DBot.new(g2, 1, "hard")]]
	_run(a[0], a[1], 4.0)
	_run(b[0], b[1], 4.0)
	check(JSON.stringify(a[0].to_dict()) == JSON.stringify(b[0].to_dict()), "Standard-Gewichte spielen wie ohne")
	# Gewichte wirken, aber nur bei Brutal.
	var g3 := DGame.new()
	g3.setup(_cfg, PEOPLES.slice(0, 2), 5)
	var w := DBot.default_weights()
	w.guards = 0.5
	var br := DBot.new(g3, 0, "brutal", w)
	var hd := DBot.new(g3, 1, "hard", w)
	eq(int(br._opt("guards", 0.0)), int(_cfg.bot.guards.brutal) / 2, "Brutal: Gewicht halbiert die Wächter")
	eq(int(hd._opt("guards", 0.0)), int(_cfg.bot.guards.hard), "Schwer: Gewichte gelten nicht")
	# Felder so spät wie erlaubt (farm_pop an der Obergrenze): Das Dorf wächst trotzdem bis zum Ziel, immer gleich.
	var late := DBot.default_weights()
	late.farm_pop = float(DBot.WEIGHT_SPEC.farm_pop[2])
	var l1 := Sim.play(_cfg, ["brutal", "brutal"], [late, late], 3, 20, 30.0)
	var l2 := Sim.play(_cfg, ["brutal", "brutal"], [late, late], 3, 20, 30.0)
	check(int(l1.winner) >= 0, "späte Felder: Partie entschieden (%s)" % str(l1))
	eq(int(l1.refused), 0, "späte Felder: kein abgelehnter Befehl")
	eq(JSON.stringify(l1), JSON.stringify(l2), "späte Felder: gleiche Angaben, gleiches Ergebnis")


## dorf_sim: Partien laufen ohne Fenster durch, ohne Fehler, gleich bei gleichen Angaben; Brutal schlägt Leicht.
func _test_sim() -> void:
	var r1 := Sim.run_games(_cfg, 2, 3, ["brutal", "easy"], [{}, {}], 20, 30.0)
	var r2 := Sim.run_games(_cfg, 2, 3, ["brutal", "easy"], [{}, {}], 20, 30.0)
	eq(r1.errors, [], "keine Fehler")
	eq(int(r1.finished), 2, "beide Partien entschieden")
	eq(int(r1.wins[0]), 2, "Brutal gewinnt beide (Plätze getauscht)")
	eq(JSON.stringify(r1), JSON.stringify(r2), "gleiche Angaben, gleiche Ergebnisse")
	var one := Sim.play(_cfg, ["hard", "medium"], [{}, {}], 4, 20, 30.0)
	eq(int(one.refused), 0, "kein abgelehnter Befehl")
	check(int(one.winner) >= 0 and float(one.minutes) > 1.0, "Sieger mit Dauer (%s)" % str(one))


## Rathaus-Stufen: Schwer baut das Rathaus aus, sobald sein nächster Wunsch gesperrt ist, und baut danach, was die
## neue Stufe freigibt; nie etwas Gesperrtes.
func _test_hall() -> void:
	var made := _new(["hard"], 7)
	var g: DGame = made[0]
	_run(g, made[1], 20.0)
	var lv := g.hall_level(0)
	check(lv >= 2, "Schwer baut das Rathaus aus (Stufe %d)" % lv)
	var stage2 := 0
	for b in g.buildings:
		if int(b.p) == 0:
			check(g.stage_of(str(b.type)) <= maxi(lv, g.hall_level(0)), "%s erst ab Stufe %d" % [b.type, g.stage_of(str(b.type))])
			if g.stage_of(str(b.type)) >= 2:
				stage2 += 1
	check(stage2 > 0, "danach Gebäude der neuen Stufe (%d)" % stage2)
	print("  Rathaus: Stufe %d nach 20 Minuten, %d Gebäude ab Stufe 2" % [lv, stage2])
