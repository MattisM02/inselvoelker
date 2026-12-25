extends SceneTree
## Aufbau NEU („Dorf“): Computer-Dörfer (scripts/dorf/d_bot.gd). Jede Stufe baut ihr eigenes Dorf, ohne einen
## abgelehnten Befehl; Schwer wächst schneller und weiter als Mittel, Mittel als Leicht.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_bot_test.gd

const DGame = preload("res://scripts/dorf/d_game.gd")
const DBot = preload("res://scripts/dorf/d_bot.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const LEVELS: Array = ["easy", "medium", "hard"]
const PEOPLES: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]

var _fails := 0
var _checks := 0
var _cfg := {}


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = DGame.load_config()
	for t in ["_test_values", "_test_levels", "_test_same_moves", "_test_save", "_test_wish", "_test_four", "_test_feierabend"]:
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
	for key in ["max_pop", "actions", "reach", "guards", "stock_cap", "stock_max", "ausbau"]:
		check(float(bot[key].easy) <= float(bot[key].medium) and float(bot[key].medium) <= float(bot[key].hard), "%s steigt mit der Stufe" % key)
	for key in ["think_seconds", "grow_seconds"]:
		check(float(bot[key].easy) > float(bot[key].medium) and float(bot[key].medium) > float(bot[key].hard), "%s sinkt mit der Stufe" % key)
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
