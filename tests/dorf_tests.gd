extends SceneTree
## Regeltests für Aufbau NEU („Dorf“, Vorschau): Gelände ohne Wasser, Ernten, Tragen, freies Bauen, Wachsen.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_tests.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen.

const DGame = preload("res://scripts/dorf/d_game.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

var _fails := 0
var _checks := 0
var _cfg := {}


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = DGame.load_config()
	var tests: Array[String] = [
		"_test_world", "_test_gather", "_test_slots_and_recall", "_test_exhaust", "_test_place", "_test_build",
		"_test_farm", "_test_train", "_test_bad_commands", "_test_same_seed", "_test_snapshot", "_test_long_run", "_test_smithy", "_test_guards", "_test_deco",
	]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			tests.assign(arg.trim_prefix("--only=").split(","))
	for t in tests:
		var before := _fails
		call(t)
		print("%s %s" % ["ok  " if _fails == before else "FEHL", t])
	print("dorf_tests: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(ErrorGuard.code(_fails == 0))


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (ist %s, soll %s)" % [msg, str(a), str(b)])


func _new(players := 1, seed_value := 7) -> DGame:
	var g := DGame.new()
	g.setup(_cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"].slice(0, players), seed_value)
	return g


func _run(g: DGame, seconds: float) -> void:
	for k in int(seconds * DGame.TICKS_PER_SECOND):
		g.step()


func _nearest(g: DGame, kind: String, at: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for nd in g.nodes:
		if str(nd.kind) == kind and int(nd.left) > 0:
			var d := at.distance_to(Vector2(nd.x, nd.z))
			if d < best_d:
				best_d = d
				best = int(nd.id)
	return best


## Freier Bauplatz in der Nähe des Dorfplatzes.
func _spot(g: DGame, p: int, type: String) -> Vector2:
	var s: Vector2 = g.players[p].start
	for ring in range(4, 20):
		for k in 16:
			var at := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if g.why_not_place(p, type, at.x, at.y, false) == "":
				return at
	return Vector2(999, 999)


## Die Welt: eine Lichtung im Wald, kein Wasser, kein Sechseckbrett; jeder Dorfplatz hat alles Nötige in der Nähe.
func _test_world() -> void:
	for players in [1, 2, 4]:
		var g := _new(players)
		eq(g.players.size(), players, "Spielerzahl")
		var lowest := 1e9
		for j in g.grid_n:
			for i in g.grid_n:
				lowest = minf(lowest, g.grid_height(i, j))
		check(lowest > 0.0, "kein Punkt des Geländes liegt unter null (kein Wasser, kein Meer)")
		check(not ("board" in g), "kein Sechseckbrett im neuen Aufbau")
		var edge := 0.0
		var mid := 0.0
		for k in 24:
			var dir := Vector2.from_angle(TAU * k / 24.0)
			edge += g.height(dir.x * (g.half - 2.0), dir.y * (g.half - 2.0)) / 24.0
			mid += g.height(dir.x * 6.0, dir.y * 6.0) / 24.0
		check(edge > mid + 6.0, "bewaldete Höhen umschließen die Lichtung (Rand %.1f, Mitte %.1f)" % [edge, mid])
		for p in players:
			var s: Vector2 = g.players[p].start
			eq(g.pop(p), int(_cfg.start.islanders), "Start-Insulaner")
			eq(g.beds(p), int(_cfg.buildings.dorfplatz.beds), "Schlafplätze am Dorfplatz")
			for kind in ["tree", "rock", "clay", "grain", "schaf"]:
				var n := _nearest(g, kind, s)
				# Laufweite: Wiese des Dorfes plus eine Landschaft (weites Land seit dem 24.12.).
				var reach := float(_cfg.map.clearing) + 2.0 * float(_cfg.map.patch_r[1]) + 6.0
				check(n >= 0 and s.distance_to(Vector2(g.nodes[n].x, g.nodes[n].z)) < reach, "%s in Reichweite von Dorf %d" % [kind, p])
			eq(g.biome_at(s.x, s.y), "wiese", "der Dorfplatz liegt auf der Wiese")
			for nd in g.nodes:
				check(s.distance_to(Vector2(nd.x, nd.z)) > float(_cfg.buildings.dorfplatz.radius) + 1.0, "nichts steht im Dorfplatz")
		for nd in g.nodes:
			if Vector2(nd.x, nd.z).length() > g.play_r + 2.5:
				check(false, "Quelle außerhalb der Lichtung")
				break
		# Landschaften: jede Art kommt vor, und jede Quelle liegt in ihrer Landschaft.
		var seen := {}
		for pt in g.patches:
			seen[str(pt.kind)] = true
			check(Vector2(pt.x, pt.z).length() < g.play_r, "Landschaft liegt in der Lichtung")
		check(seen.has("wiese"), "freie Wiesen als Bauland im weiten Land")
		seen.erase("wiese")
		eq(seen.size(), 4, "Felsland, Lehmhügel, Kornaue und Heide kommen vor")
		# Weitläufig: reichlich freier Bauplatz, nicht nur am Dorfplatz.
		var free_spots := 0
		for k in 400:
			var at := Vector2.from_angle(k * 2.399) * sqrt(k / 400.0) * (g.play_r - 8.0)
			if g.why_not_place(0, "huette", at.x, at.y, false) == "":
				free_spots += 1
		check(free_spots >= 80, "reichlich freier Bauplatz (%d von 400 Stellen)" % free_spots)
		check(g.patches.size() >= players * 4, "jedes Dorf hat alle vier Landschaften (%d)" % g.patches.size())
		var home := {"rock": "fels", "clay": "lehm", "grain": "korn", "schaf": "heide"}
		var in_forest := 0
		for nd in g.nodes:
			if home.has(str(nd.kind)):
				var near := false
				for pt in g.patches:
					if str(pt.kind) == home[str(nd.kind)] and Vector2(nd.x, nd.z).distance_to(Vector2(pt.x, pt.z)) < float(pt.r):
						near = true
				check(near, "%s liegt in seiner Landschaft (%s)" % [nd.kind, home[str(nd.kind)]])
			elif g.biome_at(nd.x, nd.z) == "wald":
				in_forest += 1
		var trees := g.nodes.filter(func(nd): return str(nd.kind) == "tree").size()
		check(trees >= int(_cfg.map.trees) * 0.7, "genug Bäume (%d)" % trees)
		check(in_forest >= trees * 0.9, "die Bäume stehen im Wald (%d von %d)" % [in_forest, trees])


## Der Kreislauf: schicken, ernten, tragen, einlagern – der Vorrat wächst, die Quelle nimmt ab.
func _test_gather() -> void:
	var g := _new()
	var s: Vector2 = g.players[0].start
	var tree := _nearest(g, "tree", s)
	var before := int(g.players[0].res[Res.WOOD])
	var full := int(g.nodes[tree].left)
	eq(g.idle_count(0), 4, "alle frei")
	check(g.cmd(0, "send", ["n", tree]), "Insulaner zum Baum geschickt")
	eq(g.idle_count(0), 3, "einer arbeitet")
	eq(g.workers_at("n", tree), 1, "Arbeiter am Baum")
	var stored := {"n": 0}
	g.event.connect(func(kind: String, data: Dictionary):
		if kind == "stored":
			stored.n += int(data.n))
	_run(g, 60.0)
	check(int(g.players[0].res[Res.WOOD]) > before, "Holz im Lager")
	eq(int(g.players[0].res[Res.WOOD]) - before, stored.n, "eingelagert = gemeldet")
	var carried := 0
	for isl in g.islanders:
		carried += int(isl.n)
	var taken := 0
	for nd in g.nodes:
		if str(nd.kind) == "tree":
			taken += int(_cfg.nodes.tree.amount) - int(nd.left)
	eq(taken, stored.n + carried, "nichts geht verloren: geerntet = eingelagert + unterwegs")
	check(int(g.nodes[tree].left) < full, "der Baum nimmt ab")


func _test_slots_and_recall() -> void:
	var g := _new()
	var tree := _nearest(g, "tree", g.players[0].start)
	check(g.cmd(0, "send", ["n", tree]) and g.cmd(0, "send", ["n", tree]), "zwei am Baum")
	eq(g.why_not(0, "send", ["n", tree]), "full", "dritter findet keinen Platz")
	check(g.cmd(0, "recall", ["n", tree]), "einer wird abgerufen")
	eq(g.workers_at("n", tree), 1, "einer bleibt")
	eq(g.idle_count(0), 3, "der Abgerufene ist frei")
	check(g.cmd(0, "recall", ["n", tree]), "zweiter abgerufen")
	eq(g.why_not(0, "recall", ["n", tree]), "nothing", "niemand mehr da")
	# Wer etwas trägt, bringt es erst noch ins Lager.
	var g2 := _new()
	var t2 := _nearest(g2, "tree", g2.players[0].start)
	g2.cmd(0, "send", ["n", t2])
	var carrier := {}
	for k in 600:
		g2.step()
		for isl in g2.islanders:
			if int(isl.n) > 0:
				carrier = isl
		if not carrier.is_empty():
			break
	if check(not carrier.is_empty(), "Insulaner trägt Holz"):
		var before := int(g2.players[0].res[Res.WOOD])
		var load := int(carrier.n)
		g2.cmd(0, "recall", ["n", t2])
		_run(g2, 40.0)
		eq(int(g2.players[0].res[Res.WOOD]), before + load, "die Last kommt noch an")
		eq(str(carrier.task), "idle", "danach ist er frei")
		eq(g2.idle_count(0), 4, "alle frei")


## Ein gefällter Baum: der Insulaner geht von selbst zum nächsten; ohne Nachbarn wird er frei.
func _test_exhaust() -> void:
	var g := _new()
	var tree := _nearest(g, "tree", g.players[0].start)
	g.nodes[tree].left = 2
	g.cmd(0, "send", ["n", tree])
	var gone := {"n": 0}
	g.event.connect(func(kind: String, _d: Dictionary):
		if kind == "gone":
			gone.n += 1)
	_run(g, 45.0)
	eq(int(g.nodes[tree].left), 0, "Baum gefällt")
	check(gone.n >= 1, "Ereignis gemeldet")
	var worker := {}
	for isl in g.islanders:
		if str(isl.task) == "gather":
			worker = isl
	if check(not worker.is_empty(), "der Insulaner arbeitet weiter"):
		check(int(worker.t) != tree and str(g.nodes[int(worker.t)].kind) == "tree", "am nächsten Baum")
	eq(g.why_not(0, "send", ["n", tree]), "gone", "zum Stumpf wird niemand geschickt")
	# Einzige Quelle weit und breit: danach frei, die Last ist im Lager.
	var g2 := _new()
	var grain := _nearest(g2, "grain", g2.players[0].start)
	for nd in g2.nodes:
		if str(nd.kind) == "grain" and int(nd.id) != grain:
			nd.left = 0
	g2.nodes[grain].left = 3
	var before := int(g2.players[0].res[Res.GRAIN])
	g2.cmd(0, "send", ["n", grain])
	_run(g2, 60.0)
	eq(int(g2.players[0].res[Res.GRAIN]), before + 3, "alles Korn eingelagert")
	eq(g2.idle_count(0), 4, "danach frei")


## Frei setzen: kein Raster, aber nicht auf Gebäude, Bäume, Steilhang oder außerhalb der Lichtung.
func _test_place() -> void:
	var g := _new()
	var s: Vector2 = g.players[0].start
	eq(g.why_not_place(0, "huette", s.x, s.y), "blocked", "nicht auf dem Dorfplatz")
	var tree := _nearest(g, "tree", s)
	eq(g.why_not_place(0, "huette", g.nodes[tree].x, g.nodes[tree].z), "tree", "nicht auf einem Baum")
	eq(g.why_not_place(0, "huette", g.play_r + 5.0, 0.0), "edge", "nicht im Wald jenseits der Lichtung")
	eq(g.why_not_place(0, "dorfplatz", 10.0, 10.0), "blocked", "kein zweiter Dorfplatz")
	var at := _spot(g, 0, "huette")
	eq(g.why_not_place(0, "huette", at.x, at.y), "", "freier Platz")
	# Kein Raster: ein krummer Ort daneben geht genauso.
	var at2 := at + Vector2(0.37, -0.21)
	eq(g.why_not_place(0, "huette", at2.x, at2.y), "", "beliebige Stelle, kein Feldraster")
	g.players[0].res = Res.empty()
	eq(g.why_not_place(0, "huette", at.x, at.y), "cost", "ohne Rohstoffe kein Bau")
	eq(g.why_not_place(0, "huette", at.x, at.y, false), "", "der Platz selbst wäre frei")


func _test_build() -> void:
	var g := _new()
	var at := _spot(g, 0, "huette")
	var before: Array = (g.players[0].res as Array).duplicate()
	var beds := g.beds(0)
	check(g.cmd(0, "build", ["huette", at.x, at.y, 3]), "Hütte gesetzt")
	var cost := g.cost_of("huette")
	for r in Res.COUNT:
		eq(int(g.players[0].res[r]), int(before[r]) - int(cost[r]), "sofort bezahlt (%s)" % Res.KEYS[r])
	var site: Dictionary = g.buildings[g.buildings.size() - 1]
	check(not bool(site.done), "erst Baustelle")
	eq(int(site.rot), 3, "Drehung übernommen")
	eq(g.beds(0), beds, "Baustelle gibt noch keine Schlafplätze")
	eq(g.workers_at("b", int(site.id)), 1, "ein freier Insulaner baut von selbst")
	eq(g.why_not_place(0, "huette", at.x + 0.5, at.y), "blocked", "die Baustelle hält den Platz")
	_run(g, 40.0)
	check(bool(site.done), "fertig gebaut")
	eq(g.beds(0), beds + int(_cfg.buildings.huette.beds), "Hütte gibt Schlafplätze")
	eq(g.idle_count(0), 4, "der Erbauer ist wieder frei")
	# Abbrechen gibt die Rohstoffe zurück.
	var at2 := _spot(g, 0, "lager")
	var res2: Array = (g.players[0].res as Array).duplicate()
	g.cmd(0, "build", ["lager", at2.x, at2.y, 0])
	var site2: Dictionary = g.buildings[g.buildings.size() - 1]
	check(g.cmd(0, "cancel", [int(site2.id)]), "Baustelle abgebrochen")
	eq(g.players[0].res, res2, "Rohstoffe zurück")
	eq(g.idle_count(0), 4, "Arbeiter frei")
	eq(g.why_not(0, "cancel", [0]), "nothing", "Fertiges lässt sich nicht abbrechen")
	# Ein Lager verkürzt den Weg: Es zählt als Ablage.
	var tree := _nearest(g, "tree", g.players[0].start)
	var near := Vector2(g.nodes[tree].x, g.nodes[tree].z)
	var spot := Vector2(999, 999)
	for k in 24:
		for ring in [4.0, 5.5, 7.0]:
			var c: Vector2 = near + Vector2.from_angle(TAU * k / 24.0) * float(ring)
			if spot.x > 900 and g.why_not_place(0, "lager", c.x, c.y, false) == "":
				spot = c
	if check(spot.x < 900, "Platz für ein Lager am Wald"):
		g.players[0].res = [20, 20, 20, 20, 20]
		g.cmd(0, "build", ["lager", spot.x, spot.y, 0])
		_run(g, 40.0)
		var lager: Dictionary = g.buildings[g.buildings.size() - 1]
		check(bool(lager.done), "Lager fertig")
		g.cmd(0, "send", ["n", tree])
		var seen := {"at": Vector2(999, 999)}
		g.event.connect(func(kind: String, data: Dictionary):
			if kind == "stored":
				seen.at = Vector2(data.x, data.z))
		_run(g, 40.0)
		check(seen.at.distance_to(Vector2(lager.x, lager.z)) < float(_cfg.buildings.lager.radius) + 1.5, "Holz geht ins nahe Lager, nicht zum Dorfplatz")


## Acker und Pferch: Der Erbauer bewirtschaftet sie gleich, sie liefern ohne Ende.
func _test_farm() -> void:
	var g := _new()
	g.players[0].res = [20, 20, 0, 0, 0]
	var at := _spot(g, 0, "acker")
	g.cmd(0, "build", ["acker", at.x, at.y, 0])
	var acker: Dictionary = g.buildings[g.buildings.size() - 1]
	var at2 := _spot(g, 0, "pferch")
	g.cmd(0, "build", ["pferch", at2.x, at2.y, 0])
	var pferch: Dictionary = g.buildings[g.buildings.size() - 1]
	_run(g, 120.0)
	check(bool(acker.done) and bool(pferch.done), "beide gebaut")
	check(int(g.players[0].res[Res.GRAIN]) >= 4, "Getreide vom Acker (%d)" % int(g.players[0].res[Res.GRAIN]))
	check(int(g.players[0].res[Res.WOOL]) >= 4, "Wolle vom Pferch (%d)" % int(g.players[0].res[Res.WOOL]))
	eq(g.workers_at("b", int(acker.id)), 1, "der Erbauer bleibt am Acker")
	check(g.cmd(0, "send", ["b", int(acker.id)]), "zweiter Arbeiter am Acker")
	eq(g.why_not(0, "send", ["b", int(acker.id)]), "full", "zwei Plätze")
	eq(g.why_not(0, "send", ["b", 0]), "nothing", "am Dorfplatz gibt es nichts zu ernten")


func _test_train() -> void:
	var g := _new()
	g.players[0].res = [0, 0, 3, 3, 0]
	check(g.cmd(0, "train", []), "ein Insulaner mehr")
	eq(g.pop(0), 5, "zählt sofort")
	eq(g.why_not(0, "train", []), "beds", "kein Schlafplatz mehr frei")
	eq(g.islanders.size(), 4, "er kommt erst nach der Wartezeit")
	_run(g, float(_cfg.islander.train_ticks) / DGame.TICKS_PER_SECOND + 1.0)
	eq(g.islanders.size(), 5, "da ist er")
	eq(g.idle_count(0), 5, "und ist frei")
	eq(int(g.players[0].res[Res.GRAIN]), 2, "1 Getreide bezahlt")
	g.players[0].res = Res.empty()
	eq(g.why_not(0, "train", []), "cost", "ohne Nahrung kein Wachstum")


## Baut ein Gebäude sofort fertig (für Prüfungen, die erst danach beginnen).
func _built(g: DGame, p: int, type: String) -> Dictionary:
	var at := _spot(g, p, type)
	g.players[p].res = [40, 40, 40, 40, 40]
	check(g.cmd(p, "build", [type, at.x, at.y, 0]), "%s gesetzt" % type)
	var b: Dictionary = g.buildings[g.buildings.size() - 1]
	_run(g, 60.0)
	check(bool(b.done), "%s fertig" % type)
	for isl in g.islanders:
		if str(isl.task) != "idle" and str(isl.task) != "guard":
			g.cmd(p, "recall", [str(isl.tk), int(isl.t)])
	_run(g, 20.0)
	return b


## Schmiede: Ein Insulaner macht aus Erz und Holz Waffen. Ohne Erz wartet er, verbraucht nichts und macht nichts.
func _test_smithy() -> void:
	var g := _new()
	eq(g.arms(0), 0, "am Anfang keine Waffen")
	var b := _built(g, 0, "schmiede")
	check(g.crafts(b), "an der Schmiede wird gearbeitet")
	eq(g.slots_at("b", int(b.id)), 1, "ein Schmied")
	g.players[0].res = [5, 0, 0, 0, 2]
	eq(g.why_not(0, "send", ["b", int(b.id)]), "", "Insulaner zur Schmiede schicken")
	check(g.cmd(0, "send", ["b", int(b.id)]), "geschickt")
	eq(g.why_not(0, "send", ["b", int(b.id)]), "full", "kein zweiter Schmied")
	var smith: Dictionary = g.islanders.filter(func(i): return str(i.task) == "craft")[0]
	_run(g, 30.0)
	eq(g.arms(0), 2, "aus 2 Erz werden 2 Waffen")
	eq(int(g.players[0].res[Res.ORE]), 0, "Erz verbraucht")
	eq(int(g.players[0].res[Res.WOOD]), 3, "je Waffe 1 Holz")
	eq(str(smith.st), "wait", "ohne Erz wartet der Schmied")
	_run(g, 30.0)
	eq(g.arms(0), 2, "ohne Erz keine weitere Waffe")
	eq(int(g.players[0].res[Res.WOOD]), 3, "und kein Holz verbraucht")
	g.players[0].res[Res.ORE] = 1
	_run(g, 10.0)
	eq(g.arms(0), 3, "mit Erz geht es weiter")
	check(g.cmd(0, "recall", ["b", int(b.id)]), "Schmied abrufen")
	eq(str(smith.task), "idle", "er ist wieder frei")


## Wege, Zäune und Zierde setzt der Spieler selbst: Sie rasten ein, kosten, lassen sich abräumen und stehen im Stand.
## Auf Wegen laufen Insulaner schneller.
func _test_deco() -> void:
	var g := _new()
	var s: Vector2 = g.players[0].start
	g.players[0].res = [20, 20, 20, 20, 20]
	eq(g.why_not(0, "deco", ["nix", 0.0, 0.0, 0]), "args", "unbekanntes Teil")
	eq(g.why_not(0, "deco", ["pfad", 0.0]), "args", "zu wenige Angaben")
	eq(g.deco_snap("pfad", 9.3, -6.1, 3), [10.0, -6.0, 0], "Weg rastet auf die Kachelmitte")
	eq(g.deco_snap("holzzaun", 9.3, -6.1, 0), [10.0, -8.0, 0], "Zaun entlang X rastet auf die Kante")
	eq(g.deco_snap("holzzaun", 9.3, -6.1, 3), [8.0, -6.0, 1], "Zaun entlang Z rastet auf die Kante")
	# Eine freie Kachel neben dem Dorfplatz.
	var at := Vector2(999, 999)
	for k in 40:
		var c := s + Vector2(8.0 + 4.0 * k, 12.0)
		var sn0 := g.deco_snap("pflaster", c.x, c.y, 0)
		if at.x > 900 and g.why_not_deco(0, "pflaster", float(sn0[0]), float(sn0[1]), 0) == "" \
				and g.why_not_deco(0, "holzzaun", float(g.deco_snap("holzzaun", c.x, c.y, 0)[0]), float(g.deco_snap("holzzaun", c.x, c.y, 0)[1]), 0) == "":
			at = Vector2(float(sn0[0]), float(sn0[1]))
	check(at.x < 900, "freie Kachel gefunden")
	var brick := int(g.players[0].res[Res.BRICK])
	check(g.cmd(0, "deco", ["pflaster", at.x, at.y, 0]), "Pflaster gesetzt")
	eq(int(g.players[0].res[Res.BRICK]), brick - 1, "kostet 1 Lehm")
	eq(g.props.size(), 1, "ein Teil liegt")
	eq(g.why_not(0, "deco", ["pfad", at.x, at.y, 0]), "taken", "dieselbe Kachel ist belegt")
	check(g.way_speed(at.x, at.y) > 1.2, "auf Pflaster geht es schneller")
	eq(g.way_speed(at.x + 40.0, at.y), 1.0, "daneben nicht")
	check(g.cmd(0, "deco", ["holzzaun", at.x, at.y, 0]), "Zaun an der Kante")
	eq(g.why_not(0, "deco", ["zauntor", at.x, at.y, 0]), "taken", "Kante belegt")
	check(g.cmd(0, "deco", ["holzzaun", at.x, at.y, 1]), "quer dazu geht")
	check(g.cmd(0, "deco", ["fackel", at.x + 1.0, at.y + 1.0, 5]), "Fackel frei gesetzt")
	eq(g.why_not(0, "deco", ["bank", at.x + 1.2, at.y + 1.0, 0]), "taken", "Einzelstücke nicht ineinander")
	eq(g.why_not(0, "deco", ["brunnen", s.x, s.y, 0]), "blocked", "nicht im Dorfplatz")
	eq(g.why_not(0, "deco", ["pfad", g.play_r, 0.0, 0]), "edge", "nicht am Rand")
	g.players[0].res = [0, 0, 0, 0, 0]
	eq(g.why_not(0, "deco", ["pflaster", at.x + 4.0, at.y, 0]), "cost", "ohne Lehm kein Pflaster")
	eq(g.why_not(0, "deco", ["pfad", at.x + 4.0, at.y, 0]) in ["", "tree", "steep"], true, "der Trampelpfad kostet nichts")
	# Tempo: derselbe Weg mit und ohne Pflaster.
	var isl: Dictionary = g.islanders[0]
	isl.x = at.x - 1.5
	isl.z = at.y
	g._move(isl, Vector2(at.x + 1.5, at.y), -1)
	var fast := float(isl.x) - (at.x - 1.5)
	isl.x = at.x + 40.0
	g._move(isl, Vector2(at.x + 43.0, at.y), -1)
	check(fast > (float(isl.x) - (at.x + 40.0)) * 1.2, "Schritt auf Pflaster ist länger")
	# Stand und Abräumen.
	var d := g.to_dict()
	var g2 := DGame.new()
	check(g2.from_dict(_cfg, d), "Stand mit Gesetztem lädt")
	eq(g2.props.size(), g.props.size(), "alles wieder da")
	check(g2.way_speed(at.x, at.y) > 1.2, "der Weg wirkt nach dem Laden")
	eq(JSON.stringify(g2.to_dict()), JSON.stringify(d), "gleicher Stand")
	var bad := d.duplicate(true)
	bad.props[0].type = "nix"
	check(not DGame.new().from_dict(_cfg, bad), "unbekanntes Teil im Stand wird abgelehnt")
	eq(g.why_not(0, "clear", [at.x + 60.0, at.y]), "nothing", "nichts zum Abräumen")
	var n := g.props.size()
	check(g.cmd(0, "clear", [at.x + 1.0, at.y + 1.0]), "Fackel abgeräumt")
	eq(g.props.size(), n - 1, "ein Teil weniger")
	# Ein Gebäude auf dem Weg räumt ihn weg.
	g.players[0].res = [30, 30, 0, 0, 0]
	if g.why_not_place(0, "huette", at.x, at.y) == "":
		check(g.cmd(0, "build", ["huette", at.x, at.y, 0]), "Hütte auf das Pflaster")
		eq(g.way_speed(at.x, at.y), 1.0, "das Pflaster darunter ist weg")


## Kaserne: Aus einem freien Insulaner und einer Waffe wird ein Wächter. Wächter sammeln nicht, stehen an der
## Kaserne und ziehen zum Sammelbanner.
func _test_guards() -> void:
	var g := _new()
	eq(g.why_not(0, "enlist", []), "nothing", "ohne Kaserne kein Wächter")
	eq(g.why_not(0, "rally", [3.0, 3.0]), "nothing", "ohne Wächter kein Banner")
	var b := _built(g, 0, "kaserne")
	eq(g.why_not(0, "enlist", []), "cost", "ohne Waffe kein Wächter")
	g.players[0].arms = 2
	var pop := g.pop(0)
	check(g.cmd(0, "enlist", []), "Insulaner zur Ausbildung")
	eq(g.arms(0), 1, "eine Waffe ausgegeben")
	eq(g.guards(0).size(), 0, "erst üben")
	eq(g.idle_count(0), pop - 1, "er fehlt bei den Freien")
	_run(g, 40.0)
	eq(g.guards(0).size(), 1, "ein Wächter")
	eq(g.pop(0), pop, "Wächter zählen zum Dorf")
	var guard: Dictionary = g.guards(0)[0]
	var home := Vector2(b.x, b.z)
	check(Vector2(guard.x, guard.z).distance_to(home) < float(_cfg.buildings.kaserne.radius) + 4.0, "er steht an der Kaserne")
	# Wächter arbeiten nicht: Zum Baum geht ein anderer.
	var tree := _nearest(g, "tree", g.players[0].start)
	check(g.cmd(0, "send", ["n", tree]), "Holz holen")
	eq(str(guard.task), "guard", "der Wächter bleibt Wächter")
	check(g.cmd(0, "enlist", []), "zweiter Wächter")
	_run(g, 40.0)
	eq(g.guards(0).size(), 2, "zwei Wächter")
	eq(g.why_not(0, "enlist", []), "cost", "Waffen aufgebraucht")
	# Sammelbanner: beide ziehen dorthin und stehen im Ring.
	eq(g.why_not(0, "rally", [900.0, 0.0]), "edge", "Banner nur im Land")
	var spot: Vector2 = g.players[0].start + Vector2(-9, -9)
	check(g.cmd(0, "rally", [spot.x, spot.y]), "Banner gesetzt")
	_run(g, 40.0)
	for w in g.guards(0):
		var d := Vector2(w.x, w.z).distance_to(spot)
		check(d < float(_cfg.guard.ring) + 2.5, "Wächter am Banner (%.1f)" % d)
		eq(str(w.st), "idle", "er steht Wache")
	check(Vector2(g.guards(0)[0].x, g.guards(0)[0].z).distance_to(Vector2(g.guards(0)[1].x, g.guards(0)[1].z)) > 1.0, "sie stehen nicht ineinander")
	# Stand: Waffen, Wächter und Banner überstehen Speichern und Laden.
	var copy := DGame.new()
	check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand geladen")
	eq(copy.guards(0).size(), 2, "Wächter geladen")
	eq(copy.arms(0), 0, "Waffen geladen")
	check(bool(copy.players[0].rally) and absf(float(copy.players[0].rx) - spot.x) < 0.001, "Banner geladen")


## Unsinnige Befehle (auch von der Leitung) ändern nichts und lassen nichts abstürzen.
func _test_bad_commands() -> void:
	var g := _new(2)
	var snap := JSON.stringify(g.to_dict())
	for c in [["send", []], ["send", ["n", -1]], ["send", ["n", 99999]], ["send", ["x", 0]], ["send", [3, "n"]], ["send", ["b", 99]],
			["recall", ["n"]], ["recall", ["b", "x"]], ["build", ["schloss", 0, 0, 0]], ["build", ["huette", "a", 0, 0]], ["build", ["huette"]],
			["cancel", []], ["cancel", ["x"]], ["cancel", [77]], ["fliegen", []], ["train", [1, 2]],
			["enlist", []], ["rally", []], ["rally", ["a", 1]], ["rally", [0, 0]]]:
		if str(c[0]) == "train":
			continue
		check(not g.cmd(0, str(c[0]), c[1]), "abgelehnt: %s %s" % [c[0], str(c[1])])
	check(not g.cmd(5, "train", []) and not g.cmd(-1, "train", []), "fremde Plätze abgelehnt")
	# Fremdes Eigentum: Spieler 1 darf die Baustelle von Spieler 0 weder bebauen noch abbrechen.
	var at := _spot(g, 0, "huette")
	eq(JSON.stringify(g.to_dict()), snap, "nichts verändert")
	g.cmd(0, "build", ["huette", at.x, at.y, 0])
	var site: Dictionary = g.buildings[g.buildings.size() - 1]
	eq(g.why_not(1, "send", ["b", int(site.id)]), "nothing", "fremde Baustelle")
	eq(g.why_not(1, "cancel", [int(site.id)]), "nothing", "fremde Baustelle nicht abbrechen")


func _play(g: DGame, seconds: float) -> void:
	# Ein einfaches Drehbuch: Holz, Lehm, Korn, dann bauen und wachsen.
	var s: Vector2 = g.players[0].start
	g.cmd(0, "send", ["n", _nearest(g, "tree", s)])
	g.cmd(0, "send", ["n", _nearest(g, "clay", s)])
	g.cmd(0, "send", ["n", _nearest(g, "grain", s)])
	for k in int(seconds * DGame.TICKS_PER_SECOND):
		g.step()
		if k == 200:
			var at := _spot(g, 0, "huette")
			g.cmd(0, "build", ["huette", at.x, at.y, 1])
		if k % 300 == 299:
			g.cmd(0, "train", [])
			if g.idle_count(0) > 0:
				g.cmd(0, "send", ["n", _nearest(g, "tree", s)])


func _test_same_seed() -> void:
	var a := _new(1, 11)
	var b := _new(1, 11)
	var c := _new(1, 12)
	eq(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()), "gleicher Startwert, gleiche Welt")
	check(JSON.stringify(a.to_dict()) != JSON.stringify(c.to_dict()), "anderer Startwert, andere Welt")
	_play(a, 120.0)
	_play(b, 120.0)
	eq(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()), "gleiche Befehle, gleiche Partie")


## Stand sichern und laden (Spielstand, Anfangsstand der Gäste): danach läuft die Partie genauso weiter.
func _test_snapshot() -> void:
	var a := _new(2, 5)
	_play(a, 60.0)
	var text := JSON.stringify(a.to_dict())
	var b := DGame.new()
	check(b.from_dict(_cfg, JSON.parse_string(text)), "Stand geladen")
	eq(b.tick, a.tick, "Zeit")
	eq(b.islanders.size(), a.islanders.size(), "Insulaner")
	check(absf(b.height(3.3, -7.1) - a.height(3.3, -7.1)) < 0.001, "dasselbe Gelände")
	for k in 600:
		a.step()
		b.step()
	eq(a.players[0].res, b.players[0].res, "gleicher Vorrat nach dem Laden")
	for i in a.islanders.size():
		check(Vector2(a.islanders[i].x, a.islanders[i].z).distance_to(Vector2(b.islanders[i].x, b.islanders[i].z)) < 0.01, "Insulaner %d am selben Ort" % i)
	var bad := DGame.new()
	check(not bad.from_dict(_cfg, {"v": 2}), "fremde Fassung abgelehnt")
	check(not bad.from_dict(_cfg, {"v": 1, "players": [], "nodes": [], "buildings": [], "islanders": []}), "leerer Stand abgelehnt")
	var broken: Dictionary = JSON.parse_string(text)
	broken.buildings[0].type = "schloss"
	check(not DGame.new().from_dict(_cfg, broken), "unbekanntes Gebäude abgelehnt")


## Zehn Minuten Dorfleben: nie negativer Vorrat, niemand verlässt die Lichtung oder bleibt im Haus stecken.
func _test_long_run() -> void:
	for seed_value in [1, 2, 3]:
		var g := _new(1, seed_value)
		_play(g, 600.0)
		for r in Res.COUNT:
			check(int(g.players[0].res[r]) >= 0, "kein negativer Vorrat")
		check(g.pop(0) <= g.beds(0), "nie mehr Insulaner als Schlafplätze")
		check(g.pop(0) > 4, "das Dorf ist gewachsen (%d)" % g.pop(0))
		check(int(g.players[0].res[Res.WOOD]) > 10, "Holz gesammelt")
		for isl in g.islanders:
			check(Vector2(isl.x, isl.z).length() < g.play_r + 4.0, "Insulaner bleibt in der Lichtung")
			for b in g.buildings:
				if str(isl.task) == "idle":
					check(Vector2(isl.x, isl.z).distance_to(Vector2(b.x, b.z)) > float(g.btype(b).radius) * 0.6, "niemand steht im Haus")
