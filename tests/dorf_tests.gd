extends SceneTree
## Regeltests für Aufbau NEU („Dorf“, Vorschau): Gelände ohne Wasser, Ernten, Tragen, freies Bauen, Wachsen.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_tests.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen.

const DGame = preload("res://scripts/dorf/d_game.gd")
const Res = preload("res://scripts/core/res.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")
const NetChat = preload("res://scripts/net/net_chat.gd")
const NetProto = preload("res://scripts/net/net_proto.gd")


## Stellvertreter der Leitung für den Chat-Test: Host verteilt, Gast schickt.
class FakeHost:
	extends RefCounted
	signal remote_chat(gid: int, seat: int, text: String)
	var out: Array = []

	func broadcast(msg: Dictionary) -> void:
		out.append(msg)


class FakeClient:
	extends RefCounted
	signal chat(seat: int, text: String)
	var out: Array = []

	func send_chat(text: String) -> bool:
		out.append(text)
		return true

var _fails := 0
var _checks := 0
var _cfg := {}
## Die Regeln wie geliefert, mit Rathaus-Stufen (_test_hall). _cfg ohne Stufen: Die übrigen Tests prüfen Bau, Kampf und
## Wirtschaft und bauen dafür alles gleich.
var _staged := {}


func _initialize() -> void:
	ErrorGuard.install()
	_staged = DGame.load_config()
	_cfg = _staged.duplicate(true)
	for t in _cfg.buildings:
		(_cfg.buildings[t] as Dictionary).erase("stufe")
	var tests: Array[String] = [
		"_test_world", "_test_gather", "_test_slots_and_recall", "_test_exhaust", "_test_place", "_test_build",
		"_test_farm", "_test_train", "_test_bad_commands", "_test_same_seed", "_test_snapshot", "_test_save_later", "_test_long_run", "_test_smithy", "_test_guards", "_test_decor", "_test_peoples", "_test_trade", "_test_online", "_test_online_start",
		"_test_bandits", "_test_fog", "_test_goal", "_test_traits", "_test_sky", "_test_fight", "_test_upgrade", "_test_units", "_test_walls", "_test_raid_walls", "_test_wall_corner", "_test_sight", "_test_balance", "_test_troops", "_test_biome_grid", "_test_step_shortcuts", "_test_route_shortcuts", "_test_node_grid", "_test_new_buildings", "_test_village_clear", "_test_training_bar", "_test_no_jitter", "_test_build_fog", "_test_bad_save", "_test_raid_intercept", "_test_decor_close", "_test_sheep_spread", "_test_regrow_village", "_test_towers", "_test_wall_line", "_test_chimney_smoke", "_test_regrow", "_test_gate_line", "_test_roam", "_test_save_versions", "_test_weather_seed", "_test_gate_stuck", "_test_hall", "_test_plates", "_test_way_decor", "_test_way_pull", "_test_floor", "_test_content", "_test_saw_grow", "_test_lasting", "_test_maps", "_test_map_save", "_test_map_bots", "_test_water", "_test_board", "_test_clear_props", "_test_field_bonus", "_test_stock_cap", "_test_map_kinds", "_test_chat",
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


## staged: mit Rathaus-Stufen wie geliefert (Online: Das Abbild des Gastes lädt die echten Regeln).
func _new(players := 1, seed_value := 7, staged := false) -> DGame:
	var g := DGame.new()
	g.setup(_staged if staged else _cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"].slice(0, players), seed_value)
	return g


func _wild(players: int, level: String, seed_value := 7) -> DGame:
	var g := DGame.new()
	g.setup(_cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"].slice(0, players), seed_value, level)
	return g


## Macht n freie Insulaner sofort zu Wächtern (Abkürzung für die Räuber-Tests).
func _make_guards(g: DGame, p: int, n: int) -> Array:
	var made: Array = []
	for isl in g.islanders:
		if made.size() < n and int(isl.p) == p and str(isl.task) == "idle":
			isl.task = "guard"
			isl.st = "idle"
			made.append(isl)
	return made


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
		check(lowest > 0.0, "kein Punkt des Geländes liegt unter null (kein Meer; Teiche sind nur Mulden)")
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
		check(seen.has("huegel") and seen.has("teich"), "Hügel und Teiche geben dem Land Abwechslung")
		seen.erase("huegel")
		seen.erase("teich")
		eq(seen.size(), 4, "Felsland, Lehmhügel, Kornaue und Heide kommen vor")
		for pt in g.patches:
			if str(pt.kind) in ["teich", "huegel"]:
				check(g._near_start(Vector2(pt.x, pt.z)) > float(g.cfg.map.clearing) + float(pt.r), "Hügel und Teiche weit weg vom Dorfplatz")
		for nd in g.nodes:
			if g.in_pond(nd.x, nd.z):
				check(false, "keine Quelle im Teich")
				break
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
	# Unterhalt (Kern 6) isst mit: das Gegessene zählt mit.
	var eaten := {"n": 0}
	g2.event.connect(func(kind: String, d: Dictionary):
		if kind == "upkeep":
			eaten.n += int(d.n))
	g2.cmd(0, "send", ["n", grain])
	_run(g2, 60.0)
	eq(int(g2.players[0].res[Res.GRAIN]) + int(eaten.n), before + 3, "alles Korn eingelagert")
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
	g.players[0].res = [40, 40, 40, 40, 40]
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
	g.players[0].res = [0, 0, 3, 6, 0]
	check(g.cmd(0, "train", []), "ein Insulaner mehr")
	eq(g.pop(0), 5, "zählt sofort")
	eq(g.why_not(0, "train", []), "beds", "kein Schlafplatz mehr frei")
	eq(g.islanders.size(), 4, "er kommt erst nach der Wartezeit")
	_run(g, float(_cfg.islander.train_ticks) / DGame.TICKS_PER_SECOND + 1.0)
	eq(g.islanders.size(), 5, "da ist er")
	eq(g.idle_count(0), 5, "und ist frei")
	eq(int(g.players[0].res[Res.GRAIN]), 6 - int(_cfg.islander.cost.grain), "Getreide bezahlt")
	g.players[0].res = Res.empty()
	eq(g.why_not(0, "train", []), "cost", "ohne Nahrung kein Wachstum")


## Baut ein Gebäude sofort fertig (für Prüfungen, die erst danach beginnen).
func _built(g: DGame, p: int, type: String) -> Dictionary:
	var at := _spot(g, p, type)
	g.players[p].res = [99, 99, 99, 99, 99]
	check(g.cmd(p, "build", [type, at.x, at.y, 0]), "%s gesetzt" % type)
	var b: Dictionary = g.buildings[g.buildings.size() - 1]
	# Bis fertig (die Bauzeit hängt an build_time in dorf.json), höchstens drei Minuten.
	for k in 180:
		if bool(b.done):
			break
		_run(g, 1.0)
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
## Automatisches Speichern nebenher (Nebenfaden, im Browser in Schritten): In der Datei steht der Augenblick des Aufrufs,
## auch wenn das Dorf weiterläuft; die Sicherung ist der vorige Stand, ein beschädigter verdrängt sie nie.
func _test_save_later() -> void:
	const DSave = preload("res://scripts/dorf/d_save.gd")
	var before := [DSave.dir, DSave.threaded]
	DSave.dir = "user://dorf_save_later_%d" % OS.get_process_id()
	var seats: Array = [{"people": "x"}, {"people": "y"}]
	var state_in := func(file: String) -> String: return JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string(file)).game)
	var state_of := func(g: DGame) -> String: return JSON.stringify(JSON.parse_string(JSON.stringify(g.to_dict())))
	for threads in [true, false]:
		DSave.threaded = threads
		DSave.delete()
		var g := _new(2, 5)
		_play(g, 20.0)
		eq(DSave.write(g, seats, {}, {}), "", "sofort gespeichert")
		var first: String = state_of.call(g)
		_play(g, 5.0)
		var second: String = state_of.call(g)
		DSave.write_later(g, seats, {}, {})
		check(DSave.busy(), "Speichern läuft nebenher")
		for i in 40:
			g.step()
			DSave.advance()
		DSave.finish()
		check(not DSave.busy() and state_in.call(DSave.path()) == second, "gespeichert ist der Augenblick des Aufrufs")
		check(state_in.call(DSave.path() + ".bak") == first, "der vorige Stand ist die Sicherung")
		var f := FileAccess.open(DSave.path(), FileAccess.WRITE)
		f.store_string("{ kaputt")
		f.close()
		DSave.write_later(g, seats, {}, {})
		check(not DSave.read().is_empty(), "Lesen wartet auf das laufende Speichern")
		check(FileAccess.file_exists(DSave.path() + ".broken") and state_in.call(DSave.path() + ".bak") == first,
			"beschädigter Stand liegt beiseite, die Sicherung bleibt")
		DSave.write_later(g, seats, {}, {})
		DSave.delete()
		check(not DSave.exists(), "Löschen gilt auch für das laufende Speichern")
		DirAccess.remove_absolute(DSave.path() + ".broken")
	DirAccess.remove_absolute(DSave.dir)
	DSave.dir = before[0]
	DSave.threaded = before[1]


func _test_snapshot() -> void:
	var a := _new(2, 5)
	_play(a, 60.0)
	var text := JSON.stringify(a.to_dict())
	var b := DGame.new()
	check(b.from_dict(_cfg, JSON.parse_string(text)), "Stand geladen")
	# Automatisches Speichern prüft den vorigen Stand nur (read_state), ohne das Gelände zu bauen: sonst stand das Spiel.
	var probe := DGame.new()
	check(probe.read_state(_cfg, JSON.parse_string(text)) and probe._h.is_empty(), "Prüfen baut kein Gelände")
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
	var tol := DGame.new()
	check(tol.from_dict(_cfg, broken), "unbekanntes Gebäude (neuere Fassung): der Stand lädt trotzdem")
	eq(int(tol.load_skipped.get("buildings", 0)), 1, "das unbekannte Gebäude fehlt, sonst alles da")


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


## Freie Wegzelle nahe dem Dorfplatz.
func _free_cell(g: DGame, art: String, skip := {}) -> Vector2i:
	var s: Vector2 = g.players[0].start
	var c0 := g.path_cell(s.x, s.y)
	for ring in range(2, 9):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				var c := c0 + Vector2i(dx, dz)
				if not skip.has(c) and g.why_not_path(0, art, c.x, c.y, false) == "":
					return c
	return Vector2i(999, 999)


func _free_decor(g: DGame, type: String, rot := 0, avoid := Vector2(1e6, 1e6)) -> Vector2:
	var s: Vector2 = g.players[0].start
	for ring in range(5, 24):
		for k in 16:
			var at := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at.distance_to(avoid) > 9.0 and g.why_not_decor(0, type, at.x, at.y, rot, false) == "":
				return at
	return Vector2(999, 999)


## Der Spieler setzt selbst: Wege, Zäune, Mauern, Tore und Schmuck. Bezahlt wird sofort, Abriss gibt zurück.
func _test_decor() -> void:
	var Dekor = load("res://scripts/aufbau/inhalt/dekor/dekor.gd")
	var g := _new(2, 7)
	g.players[0].res = [20, 20, 20, 20, 20]
	# Jedes Teil der Liste gibt es in der Bibliothek, mit denselben Maßen.
	for type in g.cfg.decor_order:
		var spec: Dictionary = g.decor_spec(str(type))
		check(not spec.is_empty(), "%s steht in dorf.json" % type)
		if bool(spec.get("path", false)):
			check(Dekor.ARTEN.has(str(type) + "_gerade") or Dekor.ARTEN.has(str(type)), "Weg %s in der Bibliothek" % type)
			check(float(spec.speed) > 1.0, "auf %s läuft es sich schneller" % type)
		else:
			check(Dekor.ARTEN.has(str(type)), "%s in der Bibliothek" % type)
			eq(float(spec.get("len", 0.0)), float(Dekor.laenge(str(type))), "Länge von %s" % type)
			if not spec.has("len"):
				eq(float(spec.r), float(Dekor.radius(str(type))), "Radius von %s" % type)
	# Wege: auf dem Raster, bezahlt, einmal je Zelle, Abriss gibt zurück.
	var c := _free_cell(g, "pflaster")
	check(c.x < 900, "freie Wegzelle gefunden")
	var brick := int(g.players[0].res[Res.BRICK])
	check(g.cmd(0, "path", ["pflaster", c.x, c.y]), "Pflaster gelegt")
	eq(int(g.players[0].res[Res.BRICK]), brick - 1, "Pflaster kostet 1 Lehm")
	eq(g.why_not(0, "path", ["pflaster", c.x, c.y]), "blocked", "kein zweites Pflaster auf derselben Zelle")
	check(g.cmd(0, "path", ["pfad", c.x, c.y]), "ein Pfad ersetzt das Pflaster")
	eq(int(g.players[0].res[Res.BRICK]), brick, "das ersetzte Pflaster kommt zurück")
	eq(g.why_not(1, "raze", ["w", c.x, c.y]), "nothing", "fremde Wege reißt niemand ab")
	check(g.cmd(0, "raze", ["w", c.x, c.y]), "Weg abgerissen")
	check(g.paths.is_empty(), "die Zelle ist wieder frei")
	var hall: Vector2 = g.players[0].start
	var hc := g.path_cell(hall.x, hall.y)
	eq(g.why_not(0, "path", ["pfad", hc.x, hc.y]), "blocked", "kein Weg unter dem Dorfplatz")
	eq(g.why_not(0, "path", ["pfad", 9999, 0]), "edge", "kein Weg jenseits des Landes")
	eq(g.why_not(0, "path", ["holzzaun", c.x, c.y]), "args", "ein Zaun ist kein Weg")
	eq(g.why_not(0, "decor", ["pfad", 0.0, 0.0, 0]), "args", "ein Weg ist kein Schmuck")
	eq(g.why_not(0, "decor", ["schloss", 0.0, 0.0, 0]), "args", "unbekanntes Teil")
	eq(g.why_not(0, "decor", ["holzzaun", 0.0]), "args", "zu wenige Angaben")
	# Auf dem Weg geht es schneller.
	check(g.cmd(0, "path", ["pflaster", c.x, c.y]), "Pflaster für den Lauf")
	var mid := g.path_mid(c)
	var on := {"x": mid.x - 1.0, "z": mid.y}
	var off := {"x": mid.x - 1.0, "z": mid.y}
	g._move(on, mid + Vector2(1.5, 0.0), -1)
	g.paths.clear()
	g._move(off, mid + Vector2(1.5, 0.0), -1)
	check(float(on.x) > float(off.x) + 0.01, "auf Pflaster kommt man weiter (%.3f zu %.3f)" % [float(on.x) - mid.x, float(off.x) - mid.x])
	# Zaun: frei gesetzt, der nächste rastet bündig an das Ende.
	var at := _free_decor(g, "holzzaun")
	var wood := int(g.players[0].res[Res.WOOD])
	check(g.cmd(0, "decor", ["holzzaun", at.x, at.y, 0]), "Zaun gesetzt")
	eq(int(g.players[0].res[Res.WOOD]), wood - 1, "Zaun kostet 1 Holz")
	eq(g.why_not(0, "decor", ["holzzaun", at.x + 0.4, at.y, 0]), "blocked", "kein Zaun auf dem Zaun")
	var near := g.snap_decor("holzzaun", at.x + 4.5, at.y + 0.6, 0)
	check(near.distance_to(at + Vector2(4.0, 0.0)) < 0.001, "der zweite Abschnitt rastet an das Ende (%s)" % str(near - at))
	var corner := g.snap_decor("holzzaun", at.x + 2.3, at.y - 2.4, 2)
	check(corner.distance_to(at + Vector2(2.0, -2.0)) < 0.001, "ein gedrehter Abschnitt rastet zur Ecke (%s)" % str(corner - at))
	if g.why_not(0, "decor", ["holzzaun", corner.x, corner.y, 2]) == "":
		check(g.cmd(0, "decor", ["holzzaun", corner.x, corner.y, 2]), "Ecke gesetzt")
	var post := g.snap_decor("mauerpfeiler", at.x + 2.5, at.y + 0.5, 0)
	check(post.distance_to(at + Vector2(2.0, 0.0)) < 0.001, "der Pfeiler rastet auf das Ende")
	var far := g.snap_decor("holzzaun", at.x + 30.0, at.y, 0)
	eq(far, Vector2(at.x + 30.0, at.y), "weit weg rastet nichts")
	eq(g.why_not_place(0, "huette", at.x, at.y, false), "blocked", "kein Haus auf dem Zaun")
	eq(g.why_not(0, "decor", ["brunnen", hall.x, hall.y, 0]), "blocked", "kein Schmuck im Dorfplatz")
	var tree := _nearest(g, "tree", hall)
	eq(g.why_not(0, "decor", ["bank", g.nodes[tree].x, g.nodes[tree].z, 0]), "tree", "kein Schmuck im Baum")
	eq(g.why_not(0, "decor", ["bank", g.play_r + 3.0, 0.0, 0]), "edge", "kein Schmuck jenseits des Landes")
	# Einzelteile halten Abstand voneinander, dürfen aber am Zaun stehen.
	var b1 := _free_decor(g, "brunnen", 0, at)
	check(g.cmd(0, "decor", ["brunnen", b1.x, b1.y, 3]), "Brunnen gesetzt")
	eq(g.why_not(0, "decor", ["bank", b1.x + 0.3, b1.y, 0]), "blocked", "nicht ineinander")
	eq(g.why_not(0, "decor", ["bank", at.x, at.y + 0.6, 0]), "", "eine Bank am Zaun geht")
	g.players[0].res = Res.empty()
	eq(g.why_not(0, "decor", ["bank", at.x, at.y + 0.6, 0]), "cost", "ohne Holz keine Bank")
	eq(g.why_not(0, "decor", ["blumenbeet", at.x, at.y + 2.6, 0]), "", "ein Blumenbeet kostet nichts")
	# Abriss: nur eigene Teile, der Preis kommt zurück.
	var fence: Dictionary = g.decor.filter(func(d): return str(d.type) == "holzzaun")[0]
	eq(g.why_not(1, "raze", ["d", int(fence.id)]), "nothing", "fremden Schmuck reißt niemand ab")
	check(g.cmd(0, "raze", ["d", int(fence.id)]), "Zaun abgerissen")
	eq(int(g.players[0].res[Res.WOOD]), 1, "das Holz kommt zurück")
	eq(g.why_not(0, "raze", ["d", int(fence.id)]), "nothing", "weg ist weg")
	eq(g.why_not(0, "raze", ["x", 1]), "args", "unbekannte Art")
	# Ein neues Haus verdrängt den Weg darunter.
	g.players[0].res = [20, 20, 20, 20, 20]
	var spot := _spot(g, 0, "huette")
	var sc := g.path_cell(spot.x, spot.y)
	var smid := g.path_mid(sc)
	if g.why_not(0, "path", ["pfad", sc.x, sc.y]) == "" and g.why_not_place(0, "huette", smid.x, smid.y) == "":
		g.cmd(0, "path", ["pfad", sc.x, sc.y])
		check(g.cmd(0, "build", ["huette", smid.x, smid.y, 0]), "Hütte auf den Weg gesetzt")
		check(not g.paths.has(sc), "der Weg unter der Hütte ist weg")
	# Stand: Schmuck und Wege gehen mit, die Nummern laufen weiter.
	var c2 := _free_cell(g, "pfad")
	g.cmd(0, "path", ["pfad", c2.x, c2.y])
	var text := JSON.stringify(g.to_dict())
	var h := DGame.new()
	check(h.from_dict(_cfg, JSON.parse_string(text)), "Stand mit Schmuck geladen")
	eq(JSON.stringify(h.to_dict()), text, "derselbe Stand nach dem Laden")
	eq(h.decor.size(), g.decor.size(), "Schmuck im Stand")
	eq(h.paths.size(), g.paths.size(), "Wege im Stand")
	var spot2 := _free_decor(h, "bank", 0, at)
	h.cmd(0, "decor", ["bank", spot2.x, spot2.y, 0])
	g.cmd(0, "decor", ["bank", spot2.x, spot2.y, 0])
	eq(int(h.decor[-1].id), int(g.decor[-1].id), "die Nummern laufen nach dem Laden weiter")
	var old: Dictionary = JSON.parse_string(text)
	old.erase("decor")
	old.erase("paths")
	check(DGame.new().from_dict(_cfg, old), "ein älterer Stand ohne Schmuck lädt")
	var bad: Dictionary = JSON.parse_string(text)
	bad.decor[0].type = "schloss"
	var tol := DGame.new()
	check(tol.from_dict(_cfg, bad), "unbekannter Schmuck: der Stand lädt")
	eq(tol.decor.size(), (bad.decor as Array).size() - 1, "nur der unbekannte Schmuck fehlt")
	var bad2: Dictionary = JSON.parse_string(text)
	bad2.paths[0][2] = "holzzaun"
	var tol2 := DGame.new()
	check(tol2.from_dict(_cfg, bad2), "unbekannter Weg: der Stand lädt")
	eq(tol2.paths.size(), (bad2.paths as Array).size() - 1, "nur der unbekannte Weg fehlt")


## Völker-Identität: jedes Volk beginnt mit eigenen Dingen am Dorfplatz und kann sein Wahrzeichen bauen (einmal).
## Alles nur Aussehen: Startvorrat, Kosten und Tempo sind für alle Völker gleich.
func _test_peoples() -> void:
	var g := _new(4)
	var ids: Array = ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"]
	var looks := {}
	for p in 4:
		var mine: Array = g.decor.filter(func(d): return int(d.p) == p)
		check(mine.size() >= 3, "%s beginnt mit eigenen Dingen (%d)" % [ids[p], mine.size()])
		var types: Array = mine.map(func(d): return str(d.type))
		types.sort()
		looks[str(types)] = true
		for d in mine:
			check(bool(d.gift), "Startschmuck ist geschenkt")
			check(Vector2(d.x, d.z).distance_to(g.players[p].start) < 9.0, "und steht am Dorfplatz")
			check(Vector2(d.x, d.z).distance_to(g.players[p].start) > float(_cfg.buildings.dorfplatz.radius), "nicht im Dorfplatz")
		eq(g.players[p].res, g.players[0].res, "gleicher Startvorrat für %s" % ids[p])
	eq(looks.size(), 4, "vier Völker, vier verschiedene Dorfplätze")
	# Geschenktes abreißen bringt nichts ein.
	var gift: Dictionary = g.decor.filter(func(d): return int(d.p) == 0)[0]
	var before: Array = (g.players[0].res as Array).duplicate()
	check(g.cmd(0, "raze", ["d", int(gift.id)]), "Startschmuck lässt sich abreißen")
	eq(g.players[0].res, before, "ohne Erlös")
	# Wahrzeichen: teuer, je Dorf eines, ohne Wirkung auf das Spiel.
	check(_cfg.buildings.has("wahrzeichen") and bool(_cfg.buildings.wahrzeichen.unique), "Wahrzeichen in dorf.json, einmalig")
	check((_cfg.build_order as Array).has("wahrzeichen"), "es steht in der Bauleiste")
	for p in 4:
		g.players[p].res = [60, 60, 60, 60, 60]
		var at := _spot_for(g, p, "wahrzeichen")
		eq(g.why_not(p, "build", ["wahrzeichen", at.x, at.y, 0]), "", "%s kann sein Wahrzeichen setzen" % ids[p])
		check(g.cmd(p, "build", ["wahrzeichen", at.x, at.y, 0]), "gesetzt")
		check(g.has_unique(p, "wahrzeichen"), "es zählt schon als Baustelle")
		var again := _spot_for(g, p, "huette")
		eq(g.why_not_place(p, "wahrzeichen", again.x + 9.0, again.y, false), "one", "kein zweites")
		eq(g.why_not_place(p, "huette", again.x, again.y, false), "", "anderes baut er weiter")
	var beds: Array = [g.beds(0), g.beds(1), g.beds(2), g.beds(3)]
	for b in g.buildings:
		if str(b.type) == "wahrzeichen":
			b.done = true
			b.work = 0
	eq([g.beds(0), g.beds(1), g.beds(2), g.beds(3)], beds, "das Wahrzeichen gibt keine Betten")
	check(not g.btype(g.buildings[-1]).has("res") and not g.btype(g.buildings[-1]).has("store") and not g.btype(g.buildings[-1]).has("craft"), "und keine Arbeit, kein Lager")
	# Stand mit Wahrzeichen und Startschmuck lädt gleich.
	var g2 := DGame.new()
	check(g2.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand lädt")
	eq(JSON.stringify(g2.to_dict()), JSON.stringify(g.to_dict()), "und ist derselbe")
	check(g2.has_unique(2, "wahrzeichen"), "Wahrzeichen bleibt einmalig nach dem Laden")


func _spot_for(g: DGame, p: int, type: String) -> Vector2:
	var s: Vector2 = g.players[p].start
	for ring in range(5, 30):
		for k in 16:
			var at := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if g.why_not_place(p, type, at.x, at.y, false) == "":
				return at
	return Vector2(999, 999)


## Handel unter den Dörfern: Angebot an alle, lot gegen lot, wer zuerst annimmt; verfällt; steht im Stand.
func _test_trade() -> void:
	var g := _new(3, 9)
	var lot := g.trade_lot()
	check(lot >= 1, "Handel hat eine Menge")
	g.players[0].res = [12, 0, 0, 0, 0]
	g.players[1].res = [0, 0, 0, 0, 7]
	g.players[2].res = [0, 0, 0, 0, 2]
	eq(g.why_not(0, "offer", [0, 0]), "args", "gleiche Ware abgelehnt")
	eq(g.why_not(0, "offer", [1, 4]), "cost", "ohne Vorrat kein Angebot")
	eq(g.why_not(0, "offer", [0]), "args", "falsche Angaben abgelehnt")
	eq(g.why_not(1, "accept", [0]), "nothing", "ohne Angebot nichts anzunehmen")
	eq(g.why_not(0, "withdraw", []), "nothing", "ohne Angebot nichts zurückzuziehen")
	check(g.cmd(0, "offer", [0, 4]), "Angebot steht")
	check(g.has_offer(0), "Angebot sichtbar")
	eq(g.why_not(0, "accept", [0]), "nothing", "eigenes Angebot nicht annehmbar")
	eq(g.why_not(2, "accept", [0]), "cost", "wer nicht zahlen kann, nimmt nicht an")
	check(g.cmd(1, "accept", [0]), "Nachbar nimmt an")
	eq(g.players[0].res, [12 - lot, 0, 0, 0, lot], "Anbieter bekommt Erz")
	eq(g.players[1].res, [lot, 0, 0, 0, 7 - lot], "Annehmer bekommt Holz")
	check(not g.has_offer(0), "Angebot nach dem Handel weg")
	# Verfallen nach der Zeit, und wenn das Gebotene fehlt.
	g.players[0].res = [lot, 0, 0, 0, 0]
	check(g.cmd(0, "offer", [0, 4]), "zweites Angebot")
	_run(g, float(g.cfg.trade.offer_seconds) + 1.0)
	check(not g.has_offer(0), "Angebot verfällt")
	check(g.cmd(0, "offer", [0, 4]), "drittes Angebot")
	g.players[0].res[0] = lot - 1
	g.step()
	check(not g.has_offer(0), "Angebot weg, wenn das Gebotene fehlt")
	g.players[0].res[0] = lot
	check(g.cmd(0, "offer", [0, 4]) and g.cmd(0, "withdraw", []) and not g.has_offer(0), "zurückziehen")
	# Im Stand.
	check(g.cmd(0, "offer", [0, 3]), "Angebot für den Stand")
	var b := DGame.new()
	check(b.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mit Angebot geladen")
	eq(b.offer_of(0), g.offer_of(0), "Angebot im Stand")
	var broken: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	broken.players[0].offer = [2, 2, 5]
	check(not DGame.new().from_dict(_cfg, broken), "kaputtes Angebot abgelehnt")


## Online gleich nach dem Anlegen der Welt (so beginnt eine Partie aus der Lobby): vier Dörfer, drei Computer.
func _test_online_start() -> void:
	var NetDorf = load("res://scripts/net/net_dorf.gd")
	var NetProto = load("res://scripts/net/net_proto.gd")
	var DBot = load("res://scripts/dorf/d_bot.gd")
	var host := _new(4, 9, true)
	var kit = NetDorf.new(host)
	var guest = NetDorf.mirror_from(_wire(NetProto, NetDorf.full_of(host)))[0]
	var bots := [DBot.new(host, 1, "hard"), DBot.new(host, 2, "medium"), DBot.new(host, 3, "easy")]
	for k in 600:
		host.step()
		for b in bots:
			b.tick()
		if k % 7 == 6:
			guest.apply_state(_wire(NetProto, kit.state_for(kit.snap(), 0, true)))
			while guest.play_next():
				pass
		if guest.desync:
			check(false, "Abweichung bei Schritt %d" % host.tick)
			return
	check(guest.checked > 10, "Prüfsummen stimmten (%d)" % guest.checked)


## Online: Der Host schreibt mit, der Gast spielt nach – über Text wie auf der Leitung – und hat denselben Stand.
func _test_online() -> void:
	var NetDorf = load("res://scripts/net/net_dorf.gd")
	var NetProto = load("res://scripts/net/net_proto.gd")
	var DBot = load("res://scripts/dorf/d_bot.gd")
	var host := _new(3, 9, true)
	var bots := [DBot.new(host, 1, "hard"), DBot.new(host, 2, "medium")]
	_play(host, 30.0)
	host.players[0].res = [40, 40, 40, 40, 40]
	var kit = NetDorf.new(host)
	var made: Array = NetDorf.mirror_from(_wire(NetProto, NetDorf.full_of(host)))
	check(made[0] != null, "Abbild aus dem Anfangsstand (%s)" % str(made[1]))
	if made[0] == null:
		return
	var guest = made[0]
	eq(guest.checksum(), host.checksum(), "gleicher Anfangsstand")
	var s: Vector2 = host.players[0].start
	var hashes := 0
	for k in 1800:
		host.step()
		for b in bots:
			b.tick()
		if k == 100:
			var r: Dictionary = kit.apply(0, "send", ["n", _nearest(host, "tree", s)])
			check(r.ok, "Wunsch eines Gastes ausgeführt")
		if k == 200:
			var at := _spot(host, 0, "huette")
			check(kit.apply(0, "build", ["huette", at.x + 0.0001234567, at.y, 1]).ok, "Bauwunsch mit krummer Zahl")
		if k % 10 == 9:
			var st: Dictionary = _wire(NetProto, kit.state_for(kit.snap(), 0, true))
			for op in st.ops:
				hashes += 1 if op[0] == "h" else 0
			check(guest.apply_state(st), "Mitschrift angenommen") if k == 9 else guest.apply_state(st)
			while guest.play_next():
				pass
	check(not guest.desync, "Abbild bleibt gleich (Prüfsummen)")
	check(hashes >= 60, "Prüfsummen unterwegs (%d)" % hashes)
	eq(guest.tick, host.tick, "gleiche Zeit")
	eq(guest.checksum(), host.checksum(), "gleicher Stand nach drei Minuten")
	eq(guest.buildings.size(), host.buildings.size(), "gleiche Gebäude")
	# Wünsche, die nicht gehen, kommen nicht in die Mitschrift.
	check(not kit.apply(0, "fliegen", []).ok, "unbekannter Befehl abgelehnt")
	check(not kit.apply(5, "train", []).ok, "fremder Platz abgelehnt")
	check(not kit.apply(0, "build", ["schloss", 0, 0, 0]).ok, "unbekanntes Gebäude abgelehnt")
	eq(host.journal.filter(func(op): return op[0] == "c").size(), 0, "nichts Abgelehntes mitgeschrieben")
	# Ein kaputter Anfangsstand stürzt den Gast nicht ab.
	var broken: Dictionary = host.to_dict()
	broken.players[0].res = "viel"
	eq(NetDorf.state_ok(_cfg, broken), false, "kaputter Stand erkannt")
	check(NetDorf.mirror_from({"mode": "dorf", "state": {"z": 5, "n": 3}})[0] == null, "kaputte Nachricht abgelehnt")
	# Ein Gast, der sich verrechnet, merkt es an der Prüfsumme.
	guest.players[0].res[0] += 1
	guest.apply_state({"ops": [["h", guest.tick, host.checksum()]]})
	guest.play_next()
	check(guest.desync, "Abweichung erkannt")


func _wire(NetProto, d: Dictionary) -> Dictionary:
	var msg: Dictionary = NetProto.decode(NetProto.encode({"t": "x", "d": d}), 1 << 24)
	return msg.get("d", {})


## Räuberlager: weit weg, eigener Zufall (die Welt bleibt gleich), Raubzug auf den größten Vorrat, Abwehr durch
## Wächter zu Hause, sanfte Steigerung, Räumen mit Wächtern am Banner, Stufen, Speichern und gleicher Lauf.
func _test_bandits() -> void:
	var calm := _wild(2, "aus")
	eq(calm.camps.size(), 0, "ohne Räuber keine Lager")
	var g := _wild(2, "mittel")
	eq(g.patches, calm.patches, "Räuber ändern die Landschaft nicht")
	eq(g.nodes.size(), calm.nodes.size(), "Räuber ändern die Quellen nicht")
	eq(g.camps.size(), int(_cfg.bandits.camps), "drei Lager auf mittel")
	for c in g.camps:
		var at := Vector2(c.x, c.z)
		check(g._near_start(at) >= float(_cfg.bandits.keep) * 0.5, "Lager weit weg vom Dorf")
		check(not g.in_pond(at.x, at.y), "Lager nicht im Teich")
		eq(g.why_not_place(0, "huette", at.x, at.y, false), "blocked", "im Lager baut man nicht")
	var easy := _wild(2, "leicht")
	var hard := _wild(2, "schwer")
	check(easy.camps.size() < g.camps.size() and hard.camps.size() > g.camps.size(), "Stufe bestimmt die Zahl der Lager")
	check(int(easy.bandit_level("leicht").every) > int(hard.bandit_level("schwer").every), "leicht seltener als schwer")
	check(int(easy.bandit_level("leicht").take) < int(hard.bandit_level("schwer").take), "leicht nimmt weniger mit")
	eq(_wild(1, "gibtsnicht").wild, "aus", "unbekannte Stufe heißt ohne Räuber")
	# Raubzug: Der Trupp zieht los, nimmt aus dem größten Vorrat und bringt es ins Lager.
	var seen := []
	g.event.connect(func(kind, data): if kind in ["raid_out", "raided", "raid_repelled", "camp_grew", "camp_cleared"]: seen.append([kind, data]))
	var first := -1
	for k in 6000:
		g.step()
		if not seen.is_empty() and first < 0:
			first = g.tick
		if seen.any(func(e): return e[0] == "raided"):
			break
	check(first >= int(g.bandit_level("mittel").first), "der erste Trupp kommt nicht sofort")
	var hit: Array = seen.filter(func(e): return e[0] == "raided")
	if check(hit.size() == 1, "ein Dorf wurde beraubt"):
		var d: Dictionary = hit[0][1]
		eq(int(d.n), int(_cfg.bandits.take), "der Trupp nimmt vier")
		var c: Dictionary = g.camp(int(d.camp))
		eq(int(c.pr), int(d.res), "er trägt die Beute")
		for k in 3000:
			g.step()
			if int(c.pt) < 0:
				break
		eq(int(c.pt), -1, "der Trupp ist zurück")
		eq(int(c.loot[int(d.res)]), int(d.n), "die Beute liegt im Lager")
	# Abwehr: Wächter zu Hause schicken den Trupp leer heim.
	var h := _wild(1, "mittel", 11)
	var log := []
	h.event.connect(func(kind, data): log.append(kind))
	_make_guards(h, 0, 2)
	var before := (h.players[0].res as Array).duplicate()
	# Unterhalt (Kern 6): Was das Dorf isst, ist nicht gestohlen.
	h.event.connect(func(kind, data): if kind == "upkeep": before[Res.GRAIN] -= int(data.n))
	for k in 6000:
		h.step()
		if "raid_repelled" in log or "raided" in log:
			break
	check("raid_repelled" in log and not ("raided" in log), "Wächter wehren den Trupp ab")
	eq(h.players[0].res, before, "nichts gestohlen")
	# Sanfte Steigerung: Ein Lager, das lange steht, wird größer.
	var grow := _wild(1, "mittel", 11)
	grow.tick = int(_cfg.bandits.grow_after)
	grow.step()
	eq(int(grow.camps[0].men), int(_cfg.bandits.grow_men), "nach einer Weile ein Räuber mehr")
	# Räumen: Banner ans Lager, Wächter dort, das Lager fällt, die Beute geht ans Dorf.
	var r := _wild(2, "mittel", 13)
	var c0: Dictionary = r.camps[0]
	var squad := _make_guards(r, 1, 3)
	check(r.cmd(1, "rally", [float(c0.x) + 3.0, float(c0.z)]), "Banner ans Lager")
	for isl in squad:
		isl.x = float(c0.x) + 3.0
		isl.z = float(c0.z)
	c0.loot[Res.WOOL] = 5
	var wool := int(r.players[1].res[Res.WOOL])
	var cleared := []
	r.event.connect(func(kind, data): if kind == "camp_cleared": cleared.append(data))
	var hp := int(c0.hp)
	for k in hp + 50:
		r.step()
		if bool(c0.gone):
			break
	check(bool(c0.gone), "das Lager ist geräumt")
	check(r.tick >= hp / 3, "Räumen dauert")
	if check(cleared.size() == 1, "eine Meldung"):
		eq(int(cleared[0].p), 1, "Beute an das Dorf mit den Wächtern")
	eq(int(r.players[1].res[Res.WOOL]), wool + int(_cfg.bandits.loot.wool) + 5, "Grundbeute und Gestohlenes")
	eq(r.why_not_place(1, "huette", float(c0.x), float(c0.z), false) in ["", "steep", "tree"], true, "wo das Lager stand, darf man bauen")
	var next := int(c0.next)
	r.tick = next + 1
	r.step()
	eq(int(c0.pt), -1, "ein geräumtes Lager schickt niemanden")
	# Speichern und gleicher Lauf.
	var a := _wild(2, "schwer", 5)
	var b := _wild(2, "schwer", 5)
	_run(a, 260.0)
	_run(b, 260.0)
	eq(a.checksum(), b.checksum(), "gleicher Startwert, gleicher Lauf mit Räubern")
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(a.to_dict()))), "Stand mit Lagern lädt")
	eq(back.camps.size(), a.camps.size(), "alle Lager im Stand")
	eq(back.wild, "schwer", "Stufe im Stand")
	_run(a, 60.0)
	_run(back, 60.0)
	eq(back.checksum(), a.checksum(), "nach dem Laden geht es gleich weiter")
	var old := a.to_dict()
	old.erase("camps")
	old.erase("wild")
	var plain := DGame.new()
	check(plain.from_dict(_cfg, old), "alter Stand ohne Lager lädt")
	eq(plain.camps.size(), 0, "dann ohne Räuber")
	var bad := a.to_dict()
	bad.camps[0].pt = 9
	check(not DGame.new().from_dict(_cfg, bad), "falsches Ziel im Lager wird abgelehnt")


## Nebel: Der Dorfplatz ist offen, die Ferne nicht; wer hinläuft, lichtet ihn, und was gesehen ist, bleibt offen.
## Jeder Spieler hat seinen eigenen Nebel; Speichern und Laden behalten ihn.
func _test_fog() -> void:
	var g := _wild(2, "mittel")
	var s0: Vector2 = g.players[0].start
	var s1: Vector2 = g.players[1].start
	check(g.explored(0, s0.x, s0.y), "der eigene Dorfplatz ist offen")
	check(not g.explored(0, s1.x, s1.y), "das Nachbardorf liegt im Nebel")
	check(g.explored(1, s1.x, s1.y), "jeder hat seinen eigenen Nebel")
	var c: Dictionary = g.camps[0]
	check(not g.explored(0, c.x, c.z), "Lager liegen anfangs im Nebel")
	var rev := int(g.seen_rev[0])
	var scout := _make_guards(g, 0, 1)
	check(g.cmd(0, "rally", [float(c.x), float(c.z)]), "Banner in den Nebel")
	for k in 3000:
		g.step()
		if g.explored(0, c.x, c.z):
			break
	check(g.explored(0, c.x, c.z), "der Wächter erkundet das Lager")
	check(int(g.seen_rev[0]) > rev, "der Nebel meldet, dass er sich lichtet")
	check(not g.explored(1, c.x, c.z) or g._near_start(Vector2(c.x, c.z)) < 30.0, "der andere sieht davon nichts")
	var mid := (s0 + Vector2(c.x, c.z)) * 0.5
	check(g.explored(0, mid.x, mid.y), "der Weg dorthin ist offen")
	g.cmd(0, "rally", [s0.x + 6.0, s0.y])
	_run(g, 120.0)
	check(g.explored(0, c.x, c.z), "was gesehen ist, bleibt offen")
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mit Nebel lädt")
	check(back.explored(0, c.x, c.z), "der Nebel ist im Stand")
	check(not back.explored(1, s0.x + 60.0, s0.y + 60.0) or back.explored(1, s0.x + 60.0, s0.y + 60.0) == g.explored(1, s0.x + 60.0, s0.y + 60.0), "der Nebel des anderen auch")
	var old := g.to_dict()
	old.erase("seen")
	var plain := DGame.new()
	check(plain.from_dict(_cfg, old), "alter Stand ohne Nebel lädt")
	check(plain.explored(0, s0.x, s0.y), "dann ist wenigstens das eigene Dorf offen")
	var junk := g.to_dict()
	junk.seen = ["AAAA", 5]
	check(DGame.new().from_dict(_cfg, junk), "kaputter Nebel im Stand wird neu erkundet statt abzustürzen")


func _goal(players: int, name: String, value := 0, level := "aus") -> DGame:
	var g := DGame.new()
	g.setup(_cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"].slice(0, players), 7, level, name, value)
	return g


## Siegziel: frei ohne Ende; Wahrzeichen, großes Dorf, reiches Dorf, Räuber vertrieben. Gewonnen ist einmal, danach
## läuft die Partie weiter. Schwellen wählbar, Stand und gleicher Lauf.
func _test_goal() -> void:
	var free := _goal(2, "frei")
	free.players[0].res[Res.WOOD] = 999
	_run(free, 2.0)
	eq(free.winner, -1, "frei: niemand gewinnt")
	eq(_goal(1, "gibtsnicht").goal, "frei", "unbekanntes Ziel heißt frei")
	eq(_goal(1, "raeuber").goal, "frei", "ohne Räuber kein Räuber-Ziel")
	eq(_goal(1, "dorf").goal_n, 30, "großes Dorf: 30 als Vorgabe")
	eq(_goal(1, "dorf", 40).goal_n, 40, "Schwelle wählbar")
	eq(_goal(1, "dorf", 33).goal_n, 30, "nur angebotene Schwellen")
	eq(_goal(1, "wahrzeichen").goal_n, 0, "Wahrzeichen ohne Schwelle")
	# Reich: zuerst die Schwelle im Vorrat.
	var rich := _goal(2, "reich", 100)
	var won := []
	rich.event.connect(func(kind, data): if kind == "won": won.append(data))
	rich.players[1].res[Res.WOOD] = 100
	rich.step()
	eq(rich.winner, 1, "der Reichere gewinnt")
	eq(won.size(), 1, "eine Siegmeldung")
	rich.players[0].res[Res.WOOD] = 500
	_run(rich, 2.0)
	eq(rich.winner, 1, "gewonnen ist gewonnen")
	eq(won.size(), 1, "keine zweite Meldung")
	var t0 := rich.tick
	_run(rich, 1.0)
	check(rich.tick > t0, "die Partie läuft weiter")
	eq(rich.goal_progress(0), [rich.wealth(0), 100], "Fortschritt: Vorrat und Ziel")
	# Großes Dorf.
	var big := _goal(2, "dorf", 20)
	for k in 20 - big.pop(0):
		big._add_islander(0, big._hall(0))
	big.step()
	eq(big.winner, 0, "zuerst 20 Bewohner")
	# Wahrzeichen: zuerst fertig gebaut.
	var mark := _goal(2, "wahrzeichen")
	var b := _built(mark, 1, "wahrzeichen")
	mark.step()
	eq(mark.winner, 1, "wer das Wahrzeichen fertig hat")
	eq(mark.goal_progress(1)[0], mark.goal_progress(1)[1], "Fortschritt voll")
	# Räuber vertrieben: alle Lager geräumt, die meisten gewinnt.
	var rob := _goal(2, "raeuber", 0, "mittel")
	eq(rob.goal, "raeuber", "Räuber-Ziel mit Räubern")
	for k in rob.camps.size():
		var c: Dictionary = rob.camps[k]
		var siege := [0, 0]
		siege[1 if k > 0 else 0] = 1
		rob._clear_camp(c, siege)
		if k < rob.camps.size() - 1:
			rob.step()
			eq(rob.winner, -1, "erst wenn alle geräumt sind")
	rob.step()
	eq(rob.winner, 1, "wer die meisten Lager geräumt hat")
	# Stand.
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(rich.to_dict()))), "Stand mit Ziel lädt")
	eq([back.goal, back.goal_n, back.winner], ["reich", 100, 1], "Ziel und Sieger im Stand")
	eq(back.checksum(), rich.checksum(), "gleiche Prüfsumme nach dem Laden")
	var bad := rich.to_dict()
	bad.goal_n = 77
	var tg := DGame.new()
	check(tg.from_dict(_cfg, bad), "unbekannte Schwelle (neuere Fassung): der Stand lädt")
	check(tg.goal_n in tg.goal_choices("reich"), "mit einer gültigen Schwelle")
	var old := rich.to_dict()
	for key in ["goal", "goal_n", "winner"]:
		old.erase(key)
	var plain := DGame.new()
	check(plain.from_dict(_cfg, old), "alter Stand ohne Ziel lädt")
	eq(plain.goal, "frei", "dann frei")


## Völker: leichte, faire Vorteile, je einer pro Volk, alle aus der JSON-Datei.
func _test_traits() -> void:
	var g := DGame.new()
	g.setup(_cfg, ["waldlaeufer", "bergvolk", "handelsliga", "seefahrerbund"], 7)
	var tree: Dictionary = _cfg.nodes.tree
	var rock: Dictionary = _cfg.nodes.rock
	check(g.work_ticks(0, tree) < int(tree.ticks), "Waldläufer fällen schneller")
	eq(g.work_ticks(1, tree), int(tree.ticks), "andere fällen normal")
	check(g.work_ticks(1, rock) < int(rock.ticks), "Bergvolk bricht Erz schneller")
	check(float(g.people_trait(1, "craft", 1.0)) < 1.0, "Bergvolk schmiedet schneller")
	eq(g.carry(2), int(_cfg.islander.carry) + 1, "Handelsliga trägt eins mehr")
	eq(g.carry(0), int(_cfg.islander.carry), "andere tragen normal")
	var look := {"p": 3, "task": "idle"}
	var other := {"p": 0, "task": "idle"}
	check(g.sight_of(look) > g.sight_of(other), "Seefahrer sehen weiter")
	# Wächter des Seefahrerbunds marschieren schneller (gleicher Weg, gleiche Zeit).
	var a := {"p": 3, "task": "guard", "x": 0.0, "z": 0.0}
	var b := {"p": 0, "task": "guard", "x": 0.0, "z": 0.0}
	g._move(a, Vector2(0, 40), -1)
	g._move(b, Vector2(0, 40), -1)
	check(float(a.z) > float(b.z), "Seefahrer-Wächter marschieren schneller")
	# Fair: Jedes Volk hat genau einen kleinen Vorteil, keiner mehr als 30 Prozent.
	for id in _cfg.traits:
		for key in _cfg.traits[id]:
			var v = _cfg.traits[id][key]
			if v is Dictionary:
				for r in v:
					check(absf(float(v[r]) - 1.0) <= 0.3, "%s %s klein" % [id, key])
			elif key == "carry":
				check(int(v) <= 1, "%s trägt höchstens eins mehr" % id)
			else:
				check(absf(float(v) - 1.0) <= 0.3, "%s %s klein" % [id, key])
	eq((_cfg.traits as Dictionary).size(), 4, "alle vier Völker")


## Himmel: Uhr und Wetter aus dem Takt, leichte Wirkungen für alle gleich, Stellen, Stand.
func _test_sky() -> void:
	var g := _new(2)
	check(absf(g.hour() - 9.0) < 0.01, "es beginnt um neun")
	check(not g.is_night(), "am Tag")
	_run(g, 60.0)
	check(g.hour() > 9.5, "die Uhr läuft mit dem Takt")
	var tree: Dictionary = _cfg.nodes.tree
	var day_ticks := g.work_ticks(0, tree)
	g.set_hour(22.0)
	check(absf(g.hour() - 22.0) < 0.01 and g.is_night(), "Uhr stellen: Nacht")
	check(g.work_ticks(0, tree) > day_ticks, "nachts arbeitet man etwas langsamer")
	check(float(g.work_ticks(0, tree)) <= day_ticks * 1.3, "aber nur ein wenig")
	_run(g, float(_cfg.sky.night_seconds) + 1.0)
	check(not g.is_night(), "nach der Nacht kommt der Morgen")
	# Wetter: Folge der Partie, Regen bremst, Nebel kürzt die Sicht.
	var w0: Array = g.weather_now()
	eq(w0.size(), 4, "Art, Stärke, Rest, Nummer")
	var rain := -1
	var mist := -1
	var plan: Array = g.weather_plan()
	for k in plan.size():
		if str(plan[k][0]) == "regen":
			rain = k
		if str(plan[k][0]) == "nebel":
			mist = k
	g.set_weather(0, 50.0)
	eq(int(g.weather_now()[3]), 0, "Wetter stellen")
	check(absf(float(g.weather_now()[2]) - 50.0) < 0.2, "mit Restzeit")
	var dry := {"p": 0, "task": "idle", "x": 0.0, "z": 0.0}
	g._move(dry, Vector2(0, 40), -1)
	g.set_weather(rain, 30.0)
	eq(g.weather_art(), "regen", "Regen")
	var wet := {"p": 0, "task": "idle", "x": 0.0, "z": 0.0}
	g._move(wet, Vector2(0, 40), -1)
	check(float(wet.z) < float(dry.z), "im Regen geht man etwas langsamer")
	var eye := {"p": 0, "task": "idle"}
	g.set_weather(0, 50.0)
	var clear := g.sight_of(eye)
	g.set_weather(mist, 30.0)
	check(g.sight_of(eye) < clear, "im Nebel sieht man weniger weit")
	_run(g, 31.0)
	check(g.weather_art() != "nebel", "das Wetter wechselt von selbst")
	# Gleich für alle, im Stand, gleicher Lauf.
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mit Himmel lädt")
	check(absf(back.hour() - g.hour()) < 0.01 and back.weather_now()[3] == g.weather_now()[3], "Uhr und Wetter im Stand")
	eq(back.checksum(), g.checksum(), "gleiche Prüfsumme")
	var old := g.to_dict()
	old.erase("sky0")
	old.erase("wx0")
	check(DGame.new().from_dict(_cfg, old), "alter Stand ohne Himmel lädt")


func _fight(peoples: Array, mode: String, level := "mittel") -> DGame:
	var g := DGame.new()
	g.setup(_cfg, peoples, 7, level, "frei", 0, mode, true)
	return g


## Kampf-Schalter: friedlich ohne Räuber und Anführer; mit Kampf je Volk genau ein Anführer mit seiner Stärke,
## Räuber wehren sich, bei „alle“ plündert man Nachbarn mit Übermacht. Stand und gleicher Lauf.
func _test_fight() -> void:
	var calm := _fight(["bergvolk", "handelsliga"], "friedlich")
	eq(calm.camps.size(), 0, "friedlich: keine Räuber")
	check(calm.hero_of(0).is_empty(), "friedlich: kein Anführer")
	var g := _fight(["bergvolk", "seefahrerbund", "waldlaeufer", "handelsliga"], "raeuber")
	check(g.camps.size() > 0, "mit Kampf: Räuber")
	for p in 4:
		var heroes: Array = g.islanders.filter(func(i): return int(i.p) == p and bool(i.get("hero", false)))
		eq(heroes.size(), 1, "genau ein Anführer je Volk")
		eq(str(heroes[0].task), "guard", "der Anführer steht bei den Wächtern")
		eq(g.pop(p), int(_cfg.start.islanders), "der Anführer braucht kein Bett")
		eq(g.hero_power(p).art, Held_art(str(g.players[p].people)), "Stärke aus der Helden-Bibliothek")
	check(g.why_not(0, "rally", [3.0, 3.0]) == "", "mit dem Anführer lässt sich das Banner setzen")
	# Panzerung: Bergvolk-Wächter beim Anführer zählen mehr in der Abwehr, Ansturm: Seefahrer im Angriff.
	var hero0 := g.hero_of(0)
	var w0 := _make_guards(g, 0, 1)
	w0[0].x = float(hero0.x) + 1.0
	w0[0].z = float(hero0.z)
	check(g._power(w0, "panzerung") > g._power(w0, "ansturm"), "Panzerung wirkt nur in der Abwehr")
	var hero1 := g.hero_of(1)
	var w1 := _make_guards(g, 1, 1)
	w1[0].x = float(hero1.x) + 1.0
	w1[0].z = float(hero1.z)
	check(g._power(w1, "ansturm") > g._power(w1, "panzerung"), "Ansturm wirkt nur im Angriff")
	w1[0].x = float(hero1.x) + 30.0
	eq(g._power(w1, "ansturm"), int(_cfg.combat.guard), "fern vom Anführer keine Stärke")
	# Waldläufer-Anführer ist schneller und sieht weiter.
	var h2 := g.hero_of(2)
	var plain2: Dictionary = g.islanders.filter(func(i): return int(i.p) == 2 and not bool(i.get("hero", false)))[0]
	check(g.sight_of(h2) > g.sight_of({"p": 2, "task": "guard"}), "Pfadmeister sieht weiter")
	var a := h2.duplicate()
	var b2 := h2.duplicate()
	b2.hero = false
	a.x = 0.0; a.z = 0.0; b2.x = 0.0; b2.z = 0.0
	g._move(a, Vector2(0, 40), -1)
	g._move(b2, Vector2(0, 40), -1)
	check(float(a.z) > float(b2.z), "Pfadmeister ist schneller")
	# Marktmeister: Bau in seiner Nähe gibt etwas zurück.
	var h3 := g.hero_of(3)
	var site := g._add_building("lager", 3, float(h3.x) + 4.0, float(h3.z), 0, false)
	var wood := int(g.players[3].res[Res.WOOD])
	g._builder_bonus(site)
	check(int(g.players[3].res[Res.WOOD]) >= wood, "Marktmeister: kein Verlust")
	var site2 := g._add_building("kaserne", 3, float(h3.x) + 4.0, float(h3.z), 0, false)
	wood = int(g.players[3].res[Res.WOOD])
	g._builder_bonus(site2)
	eq(int(g.players[3].res[Res.WOOD]), wood + int(floor(int(_cfg.buildings.kaserne.cost.wood) * 0.15)), "Marktmeister: ein Teil der Kosten zurück")
	# Räuber wehren sich: Zu wenige Belagerer verlieren Wächter, genug Wächter nicht.
	var r := _fight(["bergvolk", "handelsliga"], "raeuber")
	var c: Dictionary = r.camps[0]
	var lone := _make_guards(r, 1, 1)
	r.cmd(1, "rally", [float(c.x) + 3.0, float(c.z)])
	lone[0].x = float(c.x) + 3.0
	lone[0].z = float(c.z)
	var lost := []
	r.event.connect(func(kind, data): if kind == "guard_lost": lost.append(data))
	var hits := []
	r.event.connect(func(kind, data): if kind == "guard_hit": hits.append(data))
	for k in int(_cfg.combat.strike_every) + 1:
		r.step()
	eq(lost.size(), 0, "ein Schlag kostet Lebenskraft, nicht gleich den Wächter")
	check(hits.size() == 1 and int(lone[0].hp) < r.max_hp(lone[0]), "der Gegenschlag trifft")
	for k in int(_cfg.combat.strike_every) * 4:
		r.step()
	eq(lost.size(), 1, "ein einzelner Wächter fällt zurück")
	eq(str(lone[0].task), "idle", "er ist wieder ein freier Bewohner")
	check(not bool(c.gone), "das Lager steht noch")
	# Plündern nur bei „alle“, nur mit Übermacht.
	for mode in ["raeuber", "alle"]:
		var pv := _fight(["bergvolk", "handelsliga"], mode, "aus")
		var raiders := _make_guards(pv, 0, 3)
		var at: Vector2 = pv.players[1].start + Vector2(6, 0)
		pv.cmd(0, "rally", [at.x, at.y])
		for isl in raiders:
			isl.x = at.x
			isl.z = at.y
		var h := pv.hero_of(0)
		h.x = at.x
		h.z = at.y
		var before := int(pv.wealth(1))
		var got := []
		pv.event.connect(func(kind, data): if kind == "plundered": got.append(data))
		for k in 210:
			pv.step()
		if mode == "raeuber":
			eq(got.size(), 0, "ohne „alle“ kein Plündern")
		else:
			check(got.size() >= 2, "mit Übermacht wird geplündert")
			check(pv.wealth(1) < before, "der Nachbar verliert Waren")
	var guarded := _fight(["bergvolk", "handelsliga"], "alle", "aus")
	_make_guards(guarded, 1, 4)
	var few := _make_guards(guarded, 0, 1)
	var spot: Vector2 = guarded.players[1].start + Vector2(6, 0)
	guarded.cmd(0, "rally", [spot.x, spot.y])
	few[0].x = spot.x
	few[0].z = spot.y
	var h0 := guarded.hero_of(0)
	h0.x = spot.x + 30.0
	var w1before := guarded.wealth(1)
	for k in 110:
		guarded.step()
	eq(guarded.wealth(1) >= w1before, true, "gegen starke Wächter holt man nichts")
	eq(str(few[0].task), "idle", "der Angreifer fällt zurück")
	# Stand.
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mit Kampf lädt")
	eq(back.fight, "raeuber", "Schalter im Stand")
	check(not back.hero_of(2).is_empty(), "Anführer im Stand")
	eq(back.checksum(), g.checksum(), "gleiche Prüfsumme")
	var x := g.to_dict()
	x.fight = "krieg"
	var tx := DGame.new()
	check(tx.from_dict(_cfg, x), "unbekannter Schalter: der Stand lädt")
	eq(tx.fight, "raeuber", "mit dem Standard")


func Held_art(people: String) -> String:
	return str(load("res://scripts/aufbau/inhalt/helden/held.gd").staerke(people).art)

## Ausbauen und Abreißen: Stufe kostet den Baupreis mal Faktor, bringt Schlaf- bzw. Arbeitsplätze; Abreißen gibt die
## Hälfte zurück, lässt den Dorfplatz stehen und schickt die Arbeiter heim. Spielstand und Prüfsumme kennen die Stufe.
func _test_upgrade() -> void:
	var g := _new()
	g.players[0].res = [60, 60, 60, 60, 60]
	var at := _spot(g, 0, "huette")
	check(g.cmd(0, "build", ["huette", at.x, at.y, 0]), "Hütte gesetzt")
	var hut: Dictionary = g.buildings[g.buildings.size() - 1]
	eq(g.level(hut), 1, "neu: Stufe 1")
	eq(g.why_not(0, "upgrade", [int(hut.id)]), "nothing", "eine Baustelle lässt sich nicht ausbauen")
	_run(g, 40.0)
	check(bool(hut.done), "fertig")
	eq(g.max_level("huette"), 3, "Hütte: drei Stufen")
	eq(g.max_level("lager"), 1, "Lager: kein Ausbau")
	var beds := g.beds(0)
	var res: Array = (g.players[0].res as Array).duplicate()
	var price := g.upgrade_cost(hut)
	eq(price, g.cost_of("huette"), "Stufe 2 kostet den Baupreis")
	check(g.cmd(0, "upgrade", [int(hut.id)]), "ausgebaut")
	eq(g.level(hut), 2, "Stufe 2")
	eq(g.beds(0), beds + int(_cfg.buildings.huette.up.beds), "mehr Schlafplätze")
	for r in Res.COUNT:
		eq(int(g.players[0].res[r]), int(res[r]) - int(price[r]), "bezahlt (%s)" % Res.KEYS[r])
	var third := g.upgrade_cost(hut)
	eq(int(third[Res.WOOD]), ceili(int(g.cost_of("huette")[Res.WOOD]) * 1.5), "Stufe 3 kostet mehr")
	check(g.cmd(0, "upgrade", [int(hut.id)]), "Stufe 3")
	eq(g.why_not(0, "upgrade", [int(hut.id)]), "max", "höher geht es nicht")
	eq(g.why_not(1, "upgrade", [int(hut.id)]) != "", true, "fremde Gebäude nie")
	g.players[0].res = [0, 0, 0, 0, 0]
	# Acker: Stufe bringt einen Arbeitsplatz mehr.
	g.players[0].res = [60, 60, 60, 60, 60]
	var at2 := _spot(g, 0, "acker")
	g.cmd(0, "build", ["acker", at2.x, at2.y, 0])
	var farm: Dictionary = g.buildings[g.buildings.size() - 1]
	_run(g, 40.0)
	var slots := g.slots_at("b", int(farm.id))
	g.players[0].res = [0, 0, 0, 0, 0]
	eq(g.why_not(0, "upgrade", [int(farm.id)]), "cost", "ohne Vorrat kein Ausbau")
	g.players[0].res = [60, 60, 60, 60, 60]
	check(g.cmd(0, "upgrade", [int(farm.id)]), "Acker ausgebaut")
	eq(g.slots_at("b", int(farm.id)), slots + 1, "ein Arbeitsplatz mehr")
	# Spielstand und Prüfsumme.
	var copy := DGame.new()
	check(copy.from_dict(_cfg, g.to_dict()), "Stand geladen")
	eq(copy.level(copy.building(int(hut.id))), 3, "Stufe im Spielstand")
	eq(copy.checksum(), g.checksum(), "gleiche Prüfsumme")
	# Abreißen.
	eq(g.why_not(0, "raze", ["b", int(g.buildings[0].id)]), "nothing", "der Dorfplatz bleibt")
	var sent := false
	for k in 3:
		sent = g.cmd(0, "send", ["b", int(farm.id)]) or sent
	check(g.workers_at("b", int(farm.id)) > 0, "Arbeiter am Acker")
	var before: Array = (g.players[0].res as Array).duplicate()
	var back := g.raze_refund(farm)
	eq(int(back[Res.WOOD]), int(g.cost_of("acker")[Res.WOOD]) / 2, "die Hälfte zurück")
	check(g.cmd(0, "raze", ["b", int(farm.id)]), "Acker abgerissen")
	check(g.building(int(farm.id)).is_empty(), "weg")
	eq(g.workers_at("b", int(farm.id)), 0, "die Arbeiter sind frei")
	eq(int(g.players[0].res[Res.WOOD]), int(before[Res.WOOD]) + int(back[Res.WOOD]), "Holz zurück")
	eq(g.why_not(0, "raze", ["b", int(farm.id)]), "nothing", "zweimal geht nicht")
	_run(g, 10.0)
	check(g.islanders.all(func(i): return str(i.task) != "gather" or str(i.tk) != "b" or int(i.t) != int(farm.id)), "niemand läuft zum abgerissenen Acker")


## Mehrere Einheiten gemeinsam befehlen: Insulaner an eine Quelle (höchstens so viele, wie Plätze frei sind), an einen
## Ort (sie warten dort), Wächter an einen Ort und an ein Räuberlager (eigener Posten, zählt als Belagerung). Fremde
## Nummern und Unsinn werden abgelehnt. Spielstand und Prüfsumme kennen den Posten.
func _test_units() -> void:
	var g := _wild(2, "mittel")
	var mine: Array = g.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))
	check(mine.size() >= 4, "genug Insulaner")
	var ids: Array = mine.map(func(i): return int(i.id))
	var tree := _nearest(g, "tree", g.players[0].start)
	var slots := g.slots_at("n", tree)
	check(g.cmd(0, "order", [ids, "n", tree]), "alle an den Baum")
	eq(g.workers_at("n", tree), slots, "nur so viele, wie Plätze frei sind")
	# Voll: Die übrigen gehen an freie Bäume ringsum; gibt es keinen, wird abgelehnt.
	eq(g.why_not(0, "order", [ids, "n", tree]), "" if g._free_node_near(0, tree) >= 0 else "full", "voll: Nachbarbaum oder abgelehnt")
	check(ids.all(func(id): return str(g.islander(int(id)).tk) == "n"), "alle Gewählten an einer Quelle")
	var other: Array = g.islanders.filter(func(i): return int(i.p) == 1)
	eq(g.why_not(0, "order", [[int(other[0].id)], "n", tree]), "args", "fremde Insulaner nie")
	eq(g.why_not(0, "order", [[], "n", tree]), "args", "leere Auswahl")
	eq(g.why_not(0, "order", ["x", "n", tree]), "args", "Unsinn")
	eq(g.why_not(0, "order", [[ids[0], ids[0]], "n", tree]), "args", "doppelte Nummer")
	# An einen Ort: sie warten dort.
	var spot: Vector2 = g.players[0].start + Vector2(10, 4)
	check(g.cmd(0, "move", [ids.slice(0, 2), spot.x, spot.y]), "zwei gehen an den Ort")
	_run(g, 12.0)
	for id in ids.slice(0, 2):
		var isl := g.islander(int(id))
		check(Vector2(isl.x, isl.z).distance_to(spot) < 3.0, "Insulaner %d wartet am Ort" % int(id))
	check(g.why_not(0, "move", [ids, 9999.0, 0.0]) != "", "nicht aus der Lichtung")
	# Wächter: eigener Posten, auch am Lager.
	var squad := _make_guards(g, 0, 2)
	var gids: Array = squad.map(func(i): return int(i.id))
	var post: Vector2 = g.players[0].start + Vector2(-9, 6)
	check(g.cmd(0, "move", [gids, post.x, post.y]), "Wächter an einen Ort")
	_run(g, 15.0)
	for isl in squad:
		check(Vector2(isl.x, isl.z).distance_to(post) < 4.0, "Wächter steht am Posten")
	var copy := DGame.new()
	check(copy.from_dict(_cfg, g.to_dict()), "Stand geladen")
	check(bool(copy.islander(int(gids[0])).post), "Posten im Spielstand")
	eq(copy.checksum(), g.checksum(), "gleiche Prüfsumme")
	var c: Dictionary = g.camps[0]
	var worker: Array = mine.filter(func(i): return str(i.task) != "guard")
	eq(g.why_not(0, "order", [[int(worker[0].id)], "c", int(c.id)]), "nothing", "Insulaner greifen nicht an")
	check(g.cmd(0, "order", [gids, "c", int(c.id)]), "Wächter ans Lager")
	var met := false
	for k in 1200:
		g.step()
		if g.besiegers(c, 0) > 0:
			met = true
			break
	check(met, "am Lager zählen sie als Belagerer")
	check(g.cmd(0, "rally", [post.x, post.y]), "Banner setzen")
	check(squad.all(func(i): return not bool(i.post) or str(i.task) != "guard"), "das Banner hebt die Posten auf")


## Mauerecke (Mattis 26.12.2026): ein eigenes Teil, das sich gezielt zum Turm aufwerten lässt. Die Mauer bleibt geschlossen.
func _test_wall_corner() -> void:
	for kind in [["palisade", "wachturm"], ["steinmauer", "eckturm"]]:
		for turn in 8:
			var g := _new()
			var wall := str(kind[0])
			var a: Vector2 = g.players[0].start + Vector2(0, 26)
			# Zwei Abschnitte im rechten Winkel, in jeder der acht Drehungen, dazu einer geradeaus weiter.
			var d: Vector2 = DGame.DIRS[turn]
			var n: Vector2 = DGame.DIRS[posmod(turn + 2, 8)]
			g._add_building(wall, 0, a.x + d.x * 2.0, a.y + d.y * 2.0, turn, true)
			g._add_building(wall, 0, a.x + d.x * 6.0, a.y + d.y * 6.0, turn, true)
			g._add_building(wall, 0, a.x + n.x * 2.0, a.y + n.y * 2.0, posmod(turn + 2, 8), true)
			var tag := "%s, Drehung %d" % [wall, turn]
			var corners := g.wall_corners(0)
			if not check(corners.size() == 1 and Vector2(corners[0].x, corners[0].z).distance_to(a) < 0.05, tag + ": genau eine Ecke, Enden und gerade Stücke zählen nicht (%s)" % str(corners)):
				continue
			g.players[0].res = [0, 0, 0, 0, 0]
			eq(g.why_not(0, "corner", [a.x, a.y, kind[1]]), "cost", tag + ": kostet den Turm")
			g.players[0].res = [50, 50, 50, 50, 50]
			eq(g.why_not(0, "corner", [a.x + 4.0 * d.x, a.y + 4.0 * d.y, kind[1]]), "nothing", tag + ": nur an der Ecke")
			eq(g.why_not(0, "corner", [a.x, a.y, "huette"]), "type", tag + ": nur Türme")
			var before := JSON.stringify(g.wall_joints())
			var count: int = g.buildings.size()
			check(g.cmd(0, "corner", [a.x, a.y, kind[1]]), tag + ": Ecke wird Turm")
			eq(g.buildings.size(), count + 1, tag + ": alle Abschnitte bleiben, der Turm kommt dazu")
			var tw: Dictionary = g.buildings[-1]
			check(str(tw.type) == str(kind[1]) and Vector2(tw.x, tw.z).distance_to(a) < 0.05, tag + ": Turm genau auf der Ecke")
			eq(JSON.stringify(g.wall_joints()), before, tag + ": Mauer unverändert verbunden, kein Loch")
			eq(g.players[0].res[0], 50 - int(g.cost_of(str(kind[1]))[0]), tag + ": bezahlt")
			check(g.wall_corners(0).is_empty(), tag + ": jetzt ist es der Turm, keine Ecke mehr")
			eq(g.why_not(0, "corner", [a.x, a.y, kind[1]]), "nothing", tag + ": kein zweiter Turm")
			# Durch die Ecke kommt niemand: Der Weg von innen nach außen ist gesperrt wie zuvor.
			check(g._wall_between(-1, a + (d + n) * 1.5, a - (d + n) * 1.5), tag + ": Ecke bleibt dicht")
			var copy := DGame.new()
			check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))) and copy.checksum() == g.checksum(), tag + ": Stand geladen")
	# Fremde und unfertige Ecken gehören nicht dazu.
	var h := _new(2)
	var o: Vector2 = h.players[0].start + Vector2(0, 26)
	h._add_building("palisade", 0, o.x + 2.0, o.y, 0, true)
	var side := h._add_building("palisade", 0, o.x, o.y + 2.0, 2, false)
	check(h.wall_corners(0).is_empty(), "unfertig: noch keine Ecke")
	side.done = true
	eq(h.wall_corners(0).size(), 1, "fertig: eine Ecke")
	check(h.wall_corners(1).is_empty() and h.why_not(1, "corner", [o.x, o.y, "wachturm"]) == "nothing", "für den Nachbarn nicht")


## Räuber an Mauern (Mattis 26.12.2026: Sie liefen stumpf dagegen und zitterten): Ein Trupp geht um eine kurze Mauer herum,
## schlägt einen geschlossenen Ring an einer Stelle ein, steht dabei ruhig und kommt durch dieselbe Lücke wieder heim.
func _raid_run(build: Callable, from: Vector2, save_at := -1) -> Dictionary:
	var g := DGame.new()
	g.setup(_cfg, ["waldlaeufer"], 7, "mittel")
	build.call(g)
	g.players[0].res = [50, 50, 50, 50, 50]
	for x in g.camps:
		x.next = 999999
		x.rn = 999999
	var c: Dictionary = g.camps[0]
	var at: Vector2 = g.players[0].start + from
	c.merge({"px": at.x, "pz": at.y, "pt": 0, "pb": false, "pm": 3, "php": 6000, "fl": false, "ro": 0, "men": 4}, true)
	var out := {"hit": {}, "broken": 0, "in": -1, "home": -1, "turns": 0, "same": true}
	g.event.connect(func(kind, data):
		if kind == "wall_hit":
			out.hit[int(data.b)] = true
		elif kind == "wall_broken":
			out.broken += 1
		elif kind in ["raided", "raid_repelled"]:
			out["in"] = g.tick)
	var copy: DGame = null
	var last := Vector2(c.px, c.pz)
	var way := Vector2.ZERO
	for k in 3200:
		g.step()
		if copy != null:
			copy.step()
			out.same = out.same and copy.checksum() == g.checksum()
		if k == save_at:
			copy = DGame.new()
			check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mitten im Angriff geladen")
		var now := Vector2(c.px, c.pz)
		var d := now - last
		if d.length() > 0.02:
			if way.dot(d) < 0.0:
				out.turns += 1
			way = d
		last = now
		if int(c.pt) < 0:
			out.home = g.tick
			break
	return out


func _test_raid_walls() -> void:
	var ring := func(g: DGame, type: String, gate: String, tower: String) -> void:
		var c: Vector2 = g.players[0].start
		for k in 5:
			var o := -8.0 + k * 4.0
			g._add_building(gate if gate != "" and k == 2 else type, 0, c.x + o, c.y + 10.0, 0, true)
			g._add_building(type, 0, c.x + o, c.y - 10.0, 0, true)
			g._add_building(type, 0, c.x + 10.0, c.y + o, 2, true)
			g._add_building(type, 0, c.x - 10.0, c.y + o, 2, true)
		if tower != "":
			for corner in [Vector2(10, 10), Vector2(-10, 10), Vector2(10, -10), Vector2(-10, -10)]:
				g._add_building(tower, 0, c.x + corner.x, c.y + corner.y, 0, true)
	var line := func(g: DGame, n: int) -> void:
		var c: Vector2 = g.players[0].start
		for k in n:
			g._add_building("palisade", 0, c.x + (k - (n - 1) * 0.5) * 4.0, c.y + 12.0, 0, true)
	for spot in [Vector2(0, 30), Vector2(14, 26), Vector2(21, 21)]:
		for kind in [["palisade", "", ""], ["palisade", "palisadentor", ""], ["palisade", "", "eckturm"]]:
			var r := _raid_run(ring.bind(kind[0], kind[1], kind[2]), spot, 200)
			var tag := "Ring %s aus %s" % [str(kind), str(spot)]
			eq(r.broken, 1, tag + ": genau ein Abschnitt fällt")
			eq((r.hit as Dictionary).size(), 1, tag + ": nur auf den schlagen sie ein")
			check(int(r["in"]) > 0, tag + ": sie kommen ins Dorf")
			check(int(r.home) > 0, tag + ": und durch die Lücke wieder heim")
			check(int(r.turns) <= 3, tag + ": kein Zittern (%d Kehrtwenden)" % int(r.turns))
			check(bool(r.same), tag + ": geladener Stand läuft gleich weiter")
	var short := _raid_run(line.bind(3), Vector2(0, 30))
	eq((short.hit as Dictionary).size(), 0, "um eine kurze Mauer gehen sie herum")
	check(int(short.home) > 0 and int(short.turns) <= 3, "ohne Zittern (%s)" % str(short))
	var long := _raid_run(line.bind(15), Vector2(0, 30))
	eq(long.broken, 1, "eine lange Mauer schlagen sie ein")
	check(int(long.home) > 0 and int(long.turns) <= 3, "und kommen heim (%s)" % str(long))


## Befestigung und Hilfsbauten: Kosten im Bau-Menü; Mauern stoßen bündig an, Türme dürfen hinein; eine Mauer sperrt
## Fremde (sie schlagen auf sie ein, bis sie fällt), das eigene Tor lässt eigene Leute durch, Fremde nicht; Türme sehen
## weiter und wehren mit; Markt, Brunnen, Werkstatt und Taverne beschleunigen bzw. legen drauf. Stand und Prüfsumme.
func _test_walls() -> void:
	var menu: Dictionary = _cfg.build_menu
	for t in ["palisade", "palisadentor", "steinmauer", "steinmauertor", "wachturm", "steinturm", "eckturm"]:
		check((menu.befestigung as Array).has(t), "%s in der Reihe Befestigung" % t)
	for t in ["markt", "brunnen", "werkstatt", "taverne"]:
		check((menu.zivil as Array).has(t) or (menu.militaer as Array).has(t), "%s im Bau-Menü" % t)
	for row in menu.values():
		for t in row:
			check(_cfg.buildings.has(t), "%s hat Werte" % t)
	var stone := Res.from_dict(_cfg.buildings.steinmauer.cost)
	check(int(stone[Res.KEYS.find("brick")]) > 0 and int(stone[Res.KEYS.find("wood")]) == 0, "die Steinmauer kostet Stein")
	check(int(_cfg.buildings.steinmauer.hp) > int(_cfg.buildings.palisade.hp), "Stein hält mehr aus als Holz")
	var g := _wild(2, "aus")
	g.players[0].res = [0, 0, 0, 0, 0]
	var s: Vector2 = g.players[0].start
	var at := _spot_for(g, 0, "steinmauer")
	eq(g.why_not_place(0, "steinmauer", at.x, at.y), "cost", "ohne Stein keine Mauer")
	g.players[0].res = [40, 40, 40, 40, 40]
	# Anstoßen: an das Ende der ersten Mauer rastet die zweite ein; quer darüber geht nicht; ein Turm darf hinein.
	check(g.cmd(0, "build", ["steinmauer", at.x, at.y, 0]), "Mauer gebaut")
	var snap := g.snap_wall("steinmauer", at.x + 4.6, at.y + 0.3, 0)
	check(snap.distance_to(at + Vector2(4, 0)) < 0.01, "die nächste rastet bündig ein (%s)" % str(snap - at))
	eq(g.why_not_place(0, "steinmauer", snap.x, snap.y, true, 0), "", "bündig daneben geht")
	eq(g.why_not_place(0, "steinmauer", at.x, at.y, true, 2), "blocked", "quer darüber nicht")
	eq(g.why_not_place(0, "steinmauer", at.x + 1.0, at.y, true, 0), "blocked", "nicht aufeinander")
	eq(g.why_not_place(0, "eckturm", at.x + 2.0, at.y, true), "", "ein Turm darf ans Ende")
	eq(g.why_not_place(0, "huette", at.x, at.y + 1.0, false), "blocked", "kein Haus auf die Mauer")
	eq(g.why_not(0, "build", ["steinmauer", at.x, at.y, 2]), "blocked", "auch der Befehl prüft die Drehung")
	# Sperre: eine lange Mauer quer im Weg, in der Mitte ein Tor.
	var h := _wild(2, "aus")
	var base: Vector2 = h.players[0].start + Vector2(0, 26)
	var gate_id := -1
	var far_id := -1
	for k in range(-5, 6):
		var type := "steinmauertor" if k == 0 else "steinmauer"
		var b := h._add_building(type, 0, base.x + k * 4.0, base.y, 0, true)
		if k == 0:
			gate_id = int(b.id)
		if k == 3:
			far_id = int(b.id)
	var raider := {"x": base.x + 1.0, "z": base.y + 8.0}
	var goal := base + Vector2(1.0, -10.0)
	var crossed := false
	for k in 400:
		h._move(raider, goal, -1)
		if float(raider.z) < base.y:
			crossed = true
	check(not crossed, "die Mauer hält Räuber auf")
	check(raider.has("hit"), "sie wissen, welche Mauer im Weg ist")
	var mine: Dictionary = h.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
	mine.x = base.x + 9.0
	mine.z = base.y + 6.0
	var home := base + Vector2(9.0, -6.0)
	for k in 600:
		h._move(mine, home, -1)
	check(Vector2(mine.x, mine.z).distance_to(home) < 0.5, "eigene Leute gehen durchs Tor")
	var foe: Dictionary = h.islanders.filter(func(i): return int(i.p) == 1)[0]
	foe.x = base.x
	foe.z = base.y + 6.0
	var through := false
	for k in 400:
		var before := float(foe.z)
		h._move(foe, base + Vector2(0, -6.0), -1)
		if before > base.y and float(foe.z) <= base.y and absf(float(foe.x) - base.x) < 21.0:
			through = true
	check(not through, "fremde nicht durchs Tor (höchstens um das offene Ende herum)")
	# Räuber schlagen ein: Die Mauer verliert, bis sie fällt.
	var wall := h.building(int(raider.hit))
	var hp := int(wall.hp)
	h._hit_wall(int(wall.id), 30)
	eq(int(wall.hp), hp - 30, "der Schlag trifft")
	var seen := []
	h.event.connect(func(kind, data): if kind == "wall_broken": seen.append(data))
	h._hit_wall(int(wall.id), hp)
	check(h.building(int(wall.id)).is_empty() and seen.size() == 1, "die Mauer fällt")
	var copy := DGame.new()
	check(copy.from_dict(_cfg, h.to_dict()), "Stand mit Mauern geladen")
	eq(copy.checksum(), h.checksum(), "gleiche Prüfsumme")
	eq(int(copy.building(far_id).hp), int(_cfg.buildings.steinmauer.hp), "Lebenspunkte im Stand")
	check(gate_id >= 0, "Tor steht in der Reihe")
	# Türme: Sicht und Abwehr steigen von Holz über Stein zur Ecke.
	var sights := []
	var guards := []
	for t in ["wachturm", "steinturm", "eckturm"]:
		var q := _wild(1, "aus")
		var d0 := q.defense(0)
		var tw := q._add_building(t, 0, q.players[0].start.x + 12.0, q.players[0].start.y, 0, true)
		guards.append(q.defense(0) - d0)
		q._scout(0)
		var r := 0.0
		for dd in range(10, 40):
			if q.explored(0, float(tw.x) + dd, float(tw.z)):
				r = dd
		sights.append(r)
	check(guards[0] > 0 and guards[0] < guards[1] and guards[1] < guards[2], "Abwehr Wachturm < Steinturm < Eckturm %s" % str(guards))
	check(sights[0] < sights[1] and sights[1] < sights[2], "Sicht Wachturm < Steinturm < Eckturm %s" % str(sights))
	# Taverne: Moral hebt die Abwehr der Wächter, Ausbildung schneller.
	var tv := _wild(1, "aus")
	_make_guards(tv, 0, 2)
	var before := tv.defense(0)
	tv._add_building("taverne", 0, tv.players[0].start.x + 12.0, tv.players[0].start.y, 0, true)
	check(tv.defense(0) > before, "Moral: mehr Abwehr")
	check(tv.speed_of(0, "drill") < 1.0, "Ausbildung schneller")
	eq(tv.speed_of(0, "craft"), 1.0, "ohne Werkstatt nicht schneller geschmiedet")
	tv._add_building("werkstatt", 0, tv.players[0].start.x - 12.0, tv.players[0].start.y, 0, true)
	check(tv.speed_of(0, "craft") < 1.0, "Werkstatt: schneller geschmiedet")
	# Brunnen: in der Nähe kürzere Arbeit, weit weg nicht.
	var spec: Dictionary = {"ticks": 40, "res": "wood"}
	var wp: Vector2 = tv.players[0].start + Vector2(0, 14)
	var plain := tv.work_ticks(0, spec, wp)
	tv._add_building("brunnen", 0, wp.x + 3.0, wp.y, 0, true)
	check(tv.work_ticks(0, spec, wp) < plain, "Brunnen: schneller in der Nähe")
	eq(tv.work_ticks(0, spec, wp + Vector2(40, 0)), plain, "weit weg nicht")
	# Markt: Beim Handel kommt etwas dazu.
	var mk := _new(2, 9)
	mk.players[0].res = [12, 0, 0, 0, 0]
	mk.players[1].res = [0, 0, 0, 0, 12]
	mk._add_building("markt", 1, mk.players[1].start.x + 12.0, mk.players[1].start.y, 0, true)
	check(mk.cmd(0, "offer", [0, 4]), "Angebot")
	check(mk.cmd(1, "accept", [0]), "angenommen")
	eq(int(mk.players[1].res[0]), mk.trade_lot() + 1, "der Markt legt eins drauf")
	eq(int(mk.players[0].res[4]), mk.trade_lot(), "ohne Markt nichts extra")


## Sicht im Nebel: der Anführer sieht weiter als Bewohner und Wächter, mit „Tempo und Sicht“ (Waldläufer) am weitesten;
## Erkunden und „in Sicht“ nehmen dieselben Quellen; gleiche Partie, gleicher Nebel (online gleich).
func _test_sight() -> void:
	var g := DGame.new()
	g.setup(_cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"], 7, "aus", "frei", 0, "raeuber", true)
	var plain: Dictionary = g.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
	var heroes: Dictionary = {}
	for isl in g.islanders:
		if bool(isl.hero):
			heroes[str(g.players[int(isl.p)].people)] = isl
	check(heroes.size() >= 2, "Anführer da (%s)" % str(heroes.keys()))
	for id in heroes:
		check(g.sight_of(heroes[id]) > g.sight_of(plain), "%s: der Anführer sieht weiter" % id)
	if heroes.has("waldlaeufer") and heroes.has("bergvolk"):
		check(g.sight_of(heroes.waldlaeufer) > g.sight_of(heroes.bergvolk), "Waldläufer (Tempo und Sicht) am weitesten")
	var spots := g.sight_spots(0)
	check(spots.size() == g.islanders.filter(func(i): return int(i.p) == 0).size() + g.buildings.filter(func(b): return int(b.p) == 0).size(), "eine Sichtquelle je Bewohner und Gebäude")
	var a := _wild(4, "aus")
	var b := _wild(4, "aus")
	for k in 400:
		a.step()
		b.step()
	eq(a.seen, b.seen, "gleicher Nebel bei gleicher Partie")


## Ein Lager mit n Wächtern belagern (ohne Anführer, ohne Banner): [geräumt?, Sekunden, übrige Wächter].
func _siege(n: int) -> Array:
	var g := _wild(2, "mittel", 11)
	var c: Dictionary = g.camps[0]
	for k in n:
		var isl := g._add_islander(0, g._hall(0))
		isl.task = "guard"
		isl.x = float(c.x) + 1.0
		isl.z = float(c.z) + 1.0 + k * 0.3
		g._post(isl, Vector2(c.x, c.z))
	var t := 0
	while t < 6000 and not bool(c.gone) and g.guards(0).size() > 0:
		g.step()
		t += 1
	return [bool(c.gone), t / float(DGame.TICKS_PER_SECOND), g.guards(0).size()]


## Balancing-Kern (Runde 3): Kämpfe dauern und kosten, Übermacht lohnt; der Start reicht für den ersten Bau,
## aber nicht für alles; große Bauten kosten spürbar mehr als kleine.
func _test_balance() -> void:
	var one := _siege(1)
	check(not bool(one[0]), "ein Wächter allein räumt kein Lager")
	var even := _siege(int(_cfg.bandits.men))
	check(bool(even[0]), "gleich viele Wächter wie Räuber gewinnen")
	check(int(even[2]) < int(_cfg.bandits.men), "aber nicht ohne Verlust (%d übrig)" % int(even[2]))
	check(float(even[1]) >= 15.0, "der Kampf dauert (%.1f s)" % float(even[1]))
	var many := _siege(int(_cfg.bandits.men) * 2)
	check(bool(many[0]) and int(many[2]) == int(_cfg.bandits.men) * 2, "Übermacht gewinnt ohne Verlust")
	check(float(many[1]) >= 8.0 and float(many[1]) < float(even[1]), "auch mit Übermacht keine Sekundensache (%.1f s)" % float(many[1]))
	# Wer überlebt, kommt wieder zu Kräften.
	var g := _wild(1, "aus")
	var w: Array = _make_guards(g, 0, 1)
	w[0].hp = 10
	_run(g, 30.0)
	check(int(w[0].hp) > 10, "Wächter erholt sich (%d)" % int(w[0].hp))
	# Start: genug für eine Hütte, nicht für Hütte, Kaserne und Schmiede zusammen.
	var start := Res.from_dict(_cfg.start.res)
	check(Res.covers(start, g.cost_of("huette")), "der Start reicht für eine Hütte")
	var all := Res.empty()
	for t in ["huette", "kaserne", "schmiede"]:
		var c := g.cost_of(t)
		for r in Res.COUNT:
			all[r] = int(all[r]) + int(c[r])
	check(not Res.covers(start, all), "aber nicht für alles auf einmal")
	var total := func(t: String) -> int:
		var n := 0
		for v in g.cost_of(t):
			n += int(v)
		return n
	check(total.call("wahrzeichen") >= 5 * total.call("huette"), "das Wahrzeichen ist ein großes Ziel")
	check(total.call("kaserne") > total.call("huette"), "Militär kostet mehr als Wohnen")
	# Ausbildung und Wachstum brauchen Zeit, aber keine Ewigkeit.
	check(int(_cfg.guard.drill_ticks) >= 5 * DGame.TICKS_PER_SECOND and int(_cfg.guard.drill_ticks) <= 30 * DGame.TICKS_PER_SECOND, "Ausbildung 5–30 s")
	check(int(_cfg.islander.train_ticks) >= 5 * DGame.TICKS_PER_SECOND and int(_cfg.islander.train_ticks) <= 30 * DGame.TICKS_PER_SECOND, "Nachwuchs 5–30 s")


## Eine fertige Truppe der Art „kind“ am Ort (Abkürzung, ohne Ausbildung).
func _troop(g: DGame, p: int, kind: String, at: Vector2) -> Dictionary:
	var isl := g._add_islander(p, g._hall(p))
	isl.task = "guard"
	isl.kind = kind
	isl.hp = g.max_hp(isl)
	isl.x = at.x
	isl.z = at.y
	return isl


## Platzprüfung: Das Raster über die Quellen findet dieselben Bäume und Felsen im Weg wie das Durchgehen aller, auch nach
## dem Erschöpfen und mit einer neuen Quelle; ein Sammler ohne Quelle nimmt weiter die nächste freie.
func _test_node_grid() -> void:
	var g := DGame.new()
	g.setup(DGame.load_config(), ["waldlaeufer", "bergvolk"], 11, "aus", "frei", 0, "alle", true, "lichtung")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var falsch := 0
	var im_weg := 0
	var nah_falsch := 0
	var nah := 0
	for n in 900:
		if n == 300:
			for k in range(0, g.nodes.size(), 2):
				g.nodes[k].left = 0
		if n == 600:
			var mehr: Dictionary = g.nodes[1].duplicate()
			mehr.id = g.nodes.size()
			mehr.x = 0.0
			mehr.z = 0.0
			mehr.left = 5
			g.nodes.append(mehr)
		var type: String = ["huette", "palisade", "kaserne"][n % 3]
		var x := rng.randf_range(-40.0, 40.0) if n != 600 else 0.5
		var z := rng.randf_range(-40.0, 40.0) if n != 600 else 0.5
		var rot := rng.randi_range(0, 7)
		var wall: bool = g.is_wall(type)
		var body: float = g.wall_thick(type) * 0.5 if wall else float(g.cfg.buildings[type].radius)
		var box := Rect2(Vector2(x, z), Vector2.ZERO)
		if wall:
			var e: Array = g.wall_ends(type, x, z, rot)
			box = box.expand(e[0]).expand(e[1])
		var soll := false
		for nd in g.nodes:
			if int(nd.left) > 0 and g._gap_to(type, x, z, rot, Vector2(nd.x, nd.z)) < body + float(g.cfg.nodes[nd.kind].radius) * 0.6:
				soll = true
				break
		im_weg += int(soll)
		falsch += int(g._node_in_way(type, x, z, rot, body, box) != soll)
		# Schmuck und Wege fragen nach einem Punkt mit Umkreis.
		var q := Vector2(x, z)
		var um := rng.randf_range(0.2, 2.0)
		var nah_soll: bool = g.nodes.any(func(nd): return int(nd.left) > 0 \
			and q.distance_to(Vector2(nd.x, nd.z)) < float(g.cfg.nodes[nd.kind].radius) * 0.6 + um)
		nah += int(nah_soll)
		nah_falsch += int(g._node_near(q, um) != nah_soll)
	check(falsch == 0 and im_weg > 50 and im_weg < 850, "Quellen im Weg wie beim Durchgehen (%d falsch, %d im Weg)" % [falsch, im_weg])
	check(nah_falsch == 0 and nah > 20, "Quellen nahe am Punkt wie beim Durchgehen (%d falsch, %d nah)" % [nah_falsch, nah])
	# Nächste freie Quelle zu mehreren Punkten: wie beim Durchgehen aller Quellen, bei Gleichstand die kleinere Nummer.
	var fern := 0
	var ohne := 0
	for n in 200:
		var kind := str(g.nodes[rng.randi_range(0, g.nodes.size() - 1)].kind)
		var punkte := PackedVector2Array()
		for k in n % 4:
			punkte.append(Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0)))
		var weit: float = [70.0, 14.0, 3.0][n % 3]
		var soll := -1
		var soll_d := weit
		for nd in g.nodes:
			if str(nd.kind) != kind or int(nd.left) <= 0:
				continue
			var d := 1e9
			for q in punkte:
				d = minf(d, q.distance_to(Vector2(nd.x, nd.z)))
			if d < soll_d and g.workers_at("n", int(nd.id)) < g.slots_at("n", int(nd.id)):
				soll_d = d
				soll = int(nd.id)
		ohne += int(soll < 0)
		fern += int(g.nearest_source(kind, punkte, weit) != soll)
	check(fern == 0 and ohne > 10 and ohne < 190, "Nächste Quelle wie beim Durchgehen (%d falsch, %d ohne Fund)" % [fern, ohne])
	# Aufdecken: genau die Zellen im Umkreis, auch am Rand und bei durchlöchertem Nebel.
	var nebel_falsch := 0
	for n in 60:
		var a := PackedByteArray()
		a.resize(g.fog_n * g.fog_n)
		for k in a.size():
			a[k] = int(n % 3 > 0 and rng.randf() < 0.7)
		var q := Vector2(rng.randf_range(-g.half - 5.0, g.half + 5.0), rng.randf_range(-g.half - 5.0, g.half + 5.0))
		var r := rng.randf_range(0.0, 30.0)
		var soll := a.duplicate()
		var lo := g.fog_cell(q.x - r, q.y - r)
		var hi := g.fog_cell(q.x + r, q.y + r)
		for z in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var mid := Vector2(-g.half + (x + 0.5) * DGame.FOG_CELL, -g.half + (z + 0.5) * DGame.FOG_CELL)
				if mid.distance_to(q) <= r + DGame.FOG_CELL * 0.5:
					soll[z * g.fog_n + x] = 1
		var stand := int(g.seen_rev[0])
		g.seen[0] = a.duplicate()
		g._reveal(0, q, r)
		nebel_falsch += int(g.seen[0] != soll or (int(g.seen_rev[0]) != stand) != (soll != a))
	eq(nebel_falsch, 0, "Aufdecken Zelle für Zelle richtig")
	var alt: Dictionary = g.nodes.filter(func(nd): return str(nd.kind) == "tree" and int(nd.left) > 0)[0]
	var isl: Dictionary = g.islanders[0]
	isl.merge({"task": "gather", "tk": "n", "t": int(alt.id), "n": 0, "quit": false}, true)
	alt.left = 0
	var best := -1
	var best_d := float(g.cfg.islander.seek)
	for nd in g.nodes:
		var d := Vector2(alt.x, alt.z).distance_to(Vector2(nd.x, nd.z))
		if str(nd.kind) == "tree" and int(nd.left) > 0 and d < best_d and g.workers_at("n", int(nd.id)) < g.slots_at("n", int(nd.id)):
			best_d = d
			best = int(nd.id)
	g._retarget(isl)
	check(best >= 0 and int(isl.t) == best, "erschöpft: weiter zur nächsten freien Quelle (%d, erwartet %d)" % [int(isl.t), best])


## Wegsuche um Mauern: Ob es einen Weg gibt, sagt die Ausbreitung (_route_exists) wie die ganze Suche, ihre gemerkten
## Sichtlinien stimmen, und der Wegegraph entsteht nur neu, wenn sich Mauern ändern, nicht bei einem neuen Haus.
func _test_route_shortcuts() -> void:
	var g := DGame.new()
	g.setup(DGame.load_config(), ["waldlaeufer", "bergvolk"], 7, "aus", "frei", 0, "alle", true, "lichtung")
	var c: Vector2 = g.players[0].start
	for k in 7:
		var o := -12.0 + k * 4.0
		g._add_building("palisadentor" if k == 3 else "palisade", 0, c.x + o, c.y + 14.0, 0, true)
		g._add_building("palisade", 0, c.x + o, c.y - 14.0, 0, true)
		g._add_building("palisade", 0, c.x + 14.0, c.y + o, 2, true)
		g._add_building("palisade", 0, c.x - 14.0, c.y + o, 2, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var falsch := 0
	var zu := 0
	for n in 40:
		var p := 0 if n % 2 == 0 else -1
		var at := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22.0, 30.0)
		var to := c + Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0))
		var gr := g._route_nodes(p)
		gr.see.fill(0)
		gr.shut.clear()
		var weg: bool = g._route_plan(p, at, to)[1] != INF
		gr.see.fill(0)
		gr.shut.clear()
		var a := PackedByteArray()
		a.resize(gr.pts.size())
		falsch += int(weg != g._route_exists(gr, p, at, to, a, a.duplicate()))
		zu += int(not weg)
		var m: int = gr.pts.size()
		for i in m:
			for j in range(i + 1, m):
				if gr.see[i * m + j] != 0:
					falsch += int((gr.see[i * m + j] == 2) != g._wall_between(p, gr.pts[i], gr.pts[j]))
	check(falsch == 0, "Ausbreitung und Suche sind sich einig, Sichtlinien stimmen (%d falsch)" % falsch)
	check(zu > 0 and zu < 40, "mit und ohne Weg geprüft (%d von 40 zu)" % zu)
	var vorher := g._route_nodes(-1)
	g._add_building("huette", 0, c.x + 5.0, c.y + 5.0, 0, true)
	check(is_same(g._route_nodes(-1), vorher), "ein neues Haus lässt den Wegegraphen stehen")
	g._add_building("palisade", 0, c.x + 30.0, c.y, 0, true)
	check(not is_same(g._route_nodes(-1), vorher), "eine neue Mauer baut ihn neu")


## Abkürzungen im Spielschritt rechnen dasselbe wie der volle Weg: Wetterart je Schritt, Tempo je Truppe, Brunnen.
func _test_step_shortcuts() -> void:
	var g := DGame.new()
	g.setup(DGame.load_config(), ["waldlaeufer", "bergvolk"], 7, "aus", "frei", 0, "alle", true, "lichtung")
	var arten := {}
	var falsch := 0
	for n in 3000:
		g.tick += 7
		if n == 1500:
			g.wx0 += 100.0
		if n == 2000:
			g.seed_value += 1
		if n == 2500:
			g.wx_seeded = not g.wx_seeded
		var art := g.weather_art()
		arten[art] = true
		falsch += int(art != str(g.weather_now()[0]) or art != g.weather_art())
	check(falsch == 0 and arten.size() > 1, "Wetterart je Schritt gemerkt (%d falsch, %d Arten)" % [falsch, arten.size()])
	for kind in g.troop_kinds() + ["", "gibtsnicht"]:
		check(g.unit_speed({"kind": kind}) == float(g.unit_spec(kind).speed), "Tempo der Truppe %s" % kind)
	var soll: Array = g.buildings.filter(func(b): return g.btype(b).has("near"))
	g._near_sync()
	check(g._boost_list == soll, "Gebäude mit Umkreis vollständig (Anfang)")
	var typ := ""
	for k in g.cfg.buildings:
		if (g.cfg.buildings[k] as Dictionary).has("near"):
			typ = str(k)
	var neu: Dictionary = (g.buildings[0] as Dictionary).duplicate(true)
	neu.type = typ
	neu.id = g._next_b
	g._next_b += 1
	g.buildings.append(neu)
	g._near_sync()
	check(typ != "" and g._boost_list.any(func(b): return is_same(b, neu)), "neues Gebäude mit Umkreis zählt sofort")


## Das Raster in biome_at findet dieselbe Landschaft wie das Durchgehen aller Flecken, auch nach einem neuen Fleck.
func _test_biome_grid() -> void:
	for karte in ["lichtung", "seen", "insel"]:
		var g := DGame.new()
		g.setup(DGame.load_config(), ["waldlaeufer", "bergvolk"], 11, "mittel", "frei", 0, "alle", true, karte)
		for runde in 2:
			var falsch := 0
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for n in 3000:
				var x := rng.randf_range(-g.half, g.half)
				var z := rng.randf_range(-g.half, g.half)
				var at := Vector2(x, z)
				var wobble := 0.82 + 0.36 * g._noise(x * 0.11 + 31.0, z * 0.11 + 17.0)
				var soll := "wiese" if g._near_start(at) < float(g.cfg.map.clearing) * wobble else "wald"
				for pt in g.patches:
					if not str(pt.kind) in DGame.RELIEF and at.distance_to(Vector2(pt.x, pt.z)) < float(pt.r) * wobble:
						soll = str(pt.kind)
						break
				falsch += int(g._hex_r <= 0.0 and g.biome_at(x, z) != soll)
			check(falsch == 0, "%s: Landschaft wie beim Durchgehen (%d falsch, Runde %d)" % [karte, falsch, runde])
			g.patches.append({"kind": "fels", "x": 0.0, "z": 0.0, "r": 9.0})


## Neue Truppen (Runde 3): Bogenschütze (Fernkampf, schwach im Nahkampf), Speerträger (zäh, gut gegen Übermacht,
## langsamer), Späher (schnell, sieht weit, schwach im Kampf). Ausbildung in der Kaserne, Befehle wie Wächter.
func _test_troops() -> void:
	var g := _new()
	var kinds: Array = g.troop_kinds()
	for k in ["wache", "bogenschuetze", "speertraeger", "spaeher"]:
		check(kinds.has(k), "Truppe %s" % k)
	eq(g.why_not(0, "enlist", ["drache"]), "args", "unbekannte Truppe")
	eq(g.why_not(0, "enlist", [3]), "args", "Truppe als Zahl")
	eq(g.why_not(0, "enlist", ["spaeher"]), "nothing", "ohne Kaserne keine Truppe")
	var b := _built(g, 0, "kaserne")
	# Ausbildung: Kosten und Waffen je Art.
	for kind in ["bogenschuetze", "speertraeger", "spaeher"]:
		var u := g.unit_spec(kind)
		g.players[0].res = Res.empty()
		g.players[0].arms = 0
		if int(u.arms) > 0 or not Res.from_dict(u.cost).all(func(v): return int(v) == 0):
			eq(g.why_not(0, "enlist", [kind]), "cost", "%s kostet etwas" % kind)
		g.players[0].res = Res.from_dict(u.cost)
		g.players[0].arms = int(u.arms)
		check(g.cmd(0, "enlist", [kind]), "%s zur Ausbildung" % kind)
		eq(g.players[0].res, Res.empty(), "%s: bezahlt" % kind)
		eq(g.arms(0), 0, "%s: Waffe ausgegeben" % kind)
		_run(g, float(u.drill) / DGame.TICKS_PER_SECOND + 20.0)
		var made := g.guards(0).filter(func(i): return str(i.kind) == kind)
		if eq(made.size(), 1, "%s ist ausgebildet" % kind):
			eq(int(made[0].hp), int(u.hp), "%s: volle Lebenskraft" % kind)
	var archer: Dictionary = g.guards(0).filter(func(i): return str(i.kind) == "bogenschuetze")[0]
	var spear: Dictionary = g.guards(0).filter(func(i): return str(i.kind) == "speertraeger")[0]
	var scout: Dictionary = g.guards(0).filter(func(i): return str(i.kind) == "spaeher")[0]
	# Werte stimmen zur Rolle.
	var w := g.unit_spec("wache")
	check(float(g.unit_spec("bogenschuetze").range) > 0.0 and int(g.unit_spec("bogenschuetze").hp) < int(w.hp), "Bogenschütze: Reichweite, wenig Lebenskraft")
	check(int(g.unit_spec("bogenschuetze").arm) < int(w.arm), "Bogenschütze: schwach im Nahkampf")
	check(int(g.unit_spec("speertraeger").hp) > int(w.hp) and float(g.unit_spec("speertraeger").speed) < 1.0, "Speerträger: zäh und langsamer")
	check(float(g.unit_spec("spaeher").speed) > 1.0 and float(g.unit_spec("spaeher").sight) > float(w.sight) * 1.5, "Späher: schnell, große Sicht")
	check(int(g.unit_spec("spaeher").atk) < int(w.atk), "Späher: schwach im Kampf")
	# Sicht: Der Späher deckt mehr auf.
	check(g.sight_of(scout) > g.sight_of(archer) and g.sight_of(archer) > 0.0, "Späher sieht am weitesten")
	# Tempo: Der Späher läuft schneller, der Speerträger langsamer als ein Wächter.
	var guard := _troop(g, 0, "wache", Vector2(0, 0))
	var free := _spot(g, 0, "wahrzeichen")
	for u in [guard, spear, scout]:
		u.x = free.x
		u.z = free.y
		g._move(u, free + Vector2(0, 30), -1)
	check(float(scout.z) > float(guard.z) and float(guard.z) > float(spear.z), "Tempo: Späher > Wächter > Speerträger (%.3f %.3f %.3f)" % [float(scout.z), float(guard.z), float(spear.z)])
	# Mehrfachauswahl: Alle Truppen folgen demselben Befehl.
	var ids := [int(archer.id), int(spear.id), int(scout.id)]
	var to: Vector2 = g.players[0].start + Vector2(8, 8)
	check(g.cmd(0, "move", [ids, to.x, to.y]), "Truppen ziehen gemeinsam")
	for u in [archer, spear, scout]:
		check(bool(u.post), "%s hat den Posten" % str(u.kind))
	# Fernkampf: Am Lager bleiben Bogenschützen auf Abstand und werden nicht getroffen, solange Nahkämpfer vorne stehen.
	var r := _wild(2, "mittel", 11)
	var c: Dictionary = r.camps[0]
	var cp := Vector2(c.x, c.z)
	var a1 := _troop(r, 0, "bogenschuetze", cp + Vector2(25, 0))
	var a2 := _troop(r, 0, "bogenschuetze", cp + Vector2(25, 1))
	var m1 := _troop(r, 0, "speertraeger", cp + Vector2(2, 0))
	check(r.cmd(0, "order", [[int(a1.id), int(a2.id), int(m1.id)], "c", int(c.id)]), "Truppen ans Lager")
	check(Vector2(a1.px, a1.pz).distance_to(cp) > 4.0, "Bogenschützen stehen auf Schussweite (%.1f)" % Vector2(a1.px, a1.pz).distance_to(cp))
	check(Vector2(m1.px, m1.pz).distance_to(cp) < 0.5, "der Speerträger geht ans Lager")
	var hits := {}
	r.event.connect(func(kind, data): if kind == "guard_hit": hits[int(data.isl)] = int(hits.get(int(data.isl), 0)) + 1)
	var hp0 := int(c.hp)
	for k in 400:
		r.step()
	check(int(c.hp) < hp0, "das Lager nimmt Schaden")
	check(r.besiegers(c, 0) == 3 or bool(c.gone), "alle drei belagern (%d)" % r.besiegers(c, 0))
	# Für die Anzeige auf einmal gesucht: dasselbe wie je Lager und Spieler einzeln.
	var einzeln := {}
	for lager in r.camps:
		for sp in r.players.size():
			for isl in r._siege_squad(lager, sp):
				einzeln[int(isl.id)] = Vector2(lager.x, lager.z)
	check(r.siege_fighters() == einzeln and (einzeln.size() == 3 or bool(c.gone)), "Belagerer für die Anzeige (%d)" % einzeln.size())
	eq(int(hits.get(int(a1.id), 0)) + int(hits.get(int(a2.id), 0)), 0, "Schützen bleiben unberührt, solange der Speerträger vorne steht")
	check(int(hits.get(int(m1.id), 0)) > 0, "der Speerträger fängt die Schläge ab")
	# Nahkampf: Ohne Vordermann trifft ein Schlag den Bogenschützen härter als einen Speerträger.
	var q := _wild(2, "mittel", 11)
	var cq: Dictionary = q.camps[0]
	var lone_a := _troop(q, 0, "bogenschuetze", Vector2(cq.x, cq.z))
	var lone_s := _troop(q, 1, "speertraeger", Vector2(cq.x, cq.z))
	var dmg := {}
	q.event.connect(func(kind, data): if kind == "guard_hit": dmg[str(q.islander(int(data.isl)).kind)] = int(data.n))
	q._strike_back(cq, 0, [lone_a])
	q._strike_back(cq, 1, [lone_s])
	check(int(dmg.get("bogenschuetze", 0)) * 2 > 3 * int(dmg.get("speertraeger", 0)), "Bogenschütze im Nahkampf schwach (%s)" % str(dmg))
	# Speerträger gegen Übermacht: mehr Schaden, wenn die Räuber in der Überzahl sind.
	check(q._power([lone_s], "ansturm", true) > q._power([lone_s], "ansturm", false), "Speerträger halten gegen eine Übermacht dagegen")
	# Stand: Art und Lebenskraft überstehen Speichern und Laden, gleicher Lauf.
	a1.hp = 17
	var copy := DGame.new()
	check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(r.to_dict()))), "Stand mit Truppen lädt")
	eq(str(copy.islander(int(a1.id)).kind), "bogenschuetze", "Art im Stand")
	eq(int(copy.islander(int(a1.id)).hp), 17, "Lebenskraft im Stand")
	eq(copy.checksum(), r.checksum(), "gleiche Prüfsumme nach dem Laden")
	var bad := r.to_dict()
	bad.islanders[0].kind = "drache"
	bad.islanders[0].task = "guard"
	var tb := DGame.new()
	check(tb.from_dict(_cfg, bad), "unbekannte Truppe: der Stand lädt")
	eq(str(tb.islanders[0].kind), "wache", "sie wird ein Wächter")
	for k in 200:
		r.step()
		copy.step()
	eq(copy.checksum(), r.checksum(), "gleicher Lauf mit Truppen")
	# Wächter ohne Art bleiben Wächter (ältere Stände).
	eq(g.max_hp({}), int(_cfg.combat.guard_hp), "Wächter ohne Art: Werte der Wache")


## Neue Gebäude (Runde 3): Kornspeicher (Ablage für Getreide und Wolle, Räuber holen sie nicht), Jägerhütte (langsam
## Nahrung, schneller mit Wald), Ziegelei (Lehm schneller, Steinbauten in der Nähe schneller), Heilerhaus
## (Truppen in der Nähe erholen sich schneller). Im Bau-Menü, Werte in dorf.json.
func _test_new_buildings() -> void:
	var menu: Dictionary = _cfg.build_menu
	for t in ["kornspeicher", "heilerhaus"]:
		check((menu.zivil as Array).has(t), "%s im Bau-Menü (zivil)" % t)
	for t in ["jaegerhuette", "ziegelei", "acker", "pferch"]:
		check((menu.arbeit as Array).has(t), "%s im Bau-Menü (Arbeit)" % t)
	for t in ["kornspeicher", "jaegerhuette", "ziegelei", "heilerhaus"]:
		check(_cfg.buildings.has(t), "%s in dorf.json" % t)
		var total := 0
		for v in Res.from_dict(_cfg.buildings[t].cost):
			total += int(v)
		# Rahmen mit dem Kostenfaktor (cost_scale) mitgehoben.
		var dear := float(_cfg.get("cost_scale", 1.0))
		check(total >= 5 and total <= ceili(14 * dear), "%s kostet fair (%d)" % [t, total])
	# Kornspeicher: Getreide geht dorthin, Holz nicht.
	var g := _new()
	var ks := _built(g, 0, "kornspeicher")
	var isl: Dictionary = g.islanders[0]
	isl.x = float(ks.x) + 3.0
	isl.z = float(ks.z)
	isl.res = Res.GRAIN
	eq(int(g._nearest_store(isl).id), int(ks.id), "Getreide in den nahen Kornspeicher")
	isl.res = Res.WOOD
	check(int(g._nearest_store(isl).id) != int(ks.id), "Holz nicht in den Kornspeicher")
	# Räuber: holen kein Getreide und keine Wolle, wenn ein Kornspeicher steht.
	g.players[0].res = [1, 2, 30, 40, 0]
	eq(g._loot_pick(0), Res.BRICK, "Räuber nehmen das Größte, das nicht im Kornspeicher liegt")
	g.players[0].res = [0, 0, 30, 40, 0]
	eq(g._loot_pick(0), Res.WOOD, "nur Gesichertes: nichts Wertvolles (Holz 0)")
	var h := _new()
	h.players[0].res = [1, 2, 30, 40, 0]
	eq(h._loot_pick(0), Res.GRAIN, "ohne Kornspeicher geht das Getreide")
	# Jägerhütte: liefert Getreide, mit Wald schneller.
	var j := _new()
	var hut := _built(j, 0, "jaegerhuette")
	eq(j.slots_at("b", int(hut.id)), int(_cfg.buildings.jaegerhuette.slots), "ein Jäger")
	var spec: Dictionary = _cfg.buildings.jaegerhuette
	var woods := Vector2.INF
	var open := Vector2.INF
	for k in 400:
		var at := Vector2(-110.0 + (k % 20) * 11.0, -110.0 + (k / 20) * 11.0)
		var n := 0
		for nd in j.nodes:
			if str(nd.kind) == "tree" and at.distance_to(Vector2(nd.x, nd.z)) <= float(spec.wild.r):
				n += 1
		if n >= int(spec.wild.trees) and woods == Vector2.INF:
			woods = at
		if n == 0 and open == Vector2.INF:
			open = at
	if check(woods != Vector2.INF and open != Vector2.INF, "Wald und freie Fläche gefunden"):
		check(j.work_ticks(0, spec, woods) < j.work_ticks(0, spec, open), "mit Wald geht die Jagd schneller")
		check(j.work_ticks(0, spec, open) > j.work_ticks(0, _cfg.buildings.acker, open), "ohne Wald langsamer als ein Acker")
	var grain := int(j.players[0].res[Res.GRAIN])
	check(j.cmd(0, "send", ["b", int(hut.id)]), "ein Jäger geht los")
	_run(j, 120.0)
	check(int(j.players[0].res[Res.GRAIN]) > grain, "die Jägerhütte bringt Nahrung")
	# Ziegelei: Steinbau in der Nähe schneller, Holzbau nicht; Lehm in der Nähe schneller.
	var z := _new()
	var zg := _built(z, 0, "ziegelei")
	var near := Vector2(zg.x, zg.z) + Vector2(6, 0)
	var stone := {"type": "steinturm", "x": near.x, "z": near.y}
	var wood := {"type": "wachturm", "x": near.x, "z": near.y}
	check(z.stone_boost(0, stone) < 1.0, "Steinturm nahe der Ziegelei baut schneller")
	eq(z.stone_boost(0, wood), 1.0, "Holzturm nicht")
	var far := {"type": "steinturm", "x": near.x + 200.0, "z": near.y}
	eq(z.stone_boost(0, far), 1.0, "weit weg nicht")
	check(z.work_ticks(0, _cfg.nodes.clay, near) < z.work_ticks(0, _cfg.nodes.clay, near + Vector2(200, 0)), "Lehm nahe der Ziegelei schneller")
	eq(z.work_ticks(0, _cfg.nodes.tree, near), z.work_ticks(0, _cfg.nodes.tree, near + Vector2(200, 0)), "Holz nicht")
	# Heilerhaus: Truppe in der Nähe erholt sich schneller.
	var hh := _new()
	var heal := _built(hh, 0, "heilerhaus")
	var w := _make_guards(hh, 0, 2)
	w[0].x = float(heal.x) + 4.0
	w[0].z = float(heal.z)
	w[1].x = float(heal.x) + 60.0
	w[1].z = float(heal.z)
	w[0].hp = 10
	w[1].hp = 10
	for k in 100:
		hh.tick += 1
		hh._heal(w[0])
		hh._heal(w[1])
	check(int(w[0].hp) > int(w[1].hp) and int(w[1].hp) > 10, "am Heilerhaus schneller gesund (%d gegen %d)" % [int(w[0].hp), int(w[1].hp)])
	# Gleicher Lauf und Stand mit den neuen Gebäuden.
	var copy := DGame.new()
	check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(z.to_dict()))), "Stand mit Ziegelei lädt")
	eq(copy.checksum(), z.checksum(), "gleiche Prüfsumme")


## Das eigene Dorf liegt nie im Nebel (Mattis 25.12.2026): Um jedes eigene Gebäude ist alles erkundet und in Sicht,
## auch wenn gerade niemand dort steht; der Dorfplatz hält die Lichtung offen.
func _test_village_clear() -> void:
	var g := _new()
	var spots_at := func(at: Vector2) -> bool:
		for sp in g.sight_spots(0):
			if (sp[0] as Vector2).distance_to(at) <= float(sp[1]):
				return true
		return false
	var hall: Dictionary = g._hall(0)
	for k in 16:
		var at: Vector2 = Vector2(hall.x, hall.z) + Vector2.from_angle(TAU * k / 16.0) * (float(_cfg.map.clearing) + 4.0)
		check(spots_at.call(at), "Lichtung um den Dorfplatz in Sicht (%s)" % str(at))
	# Ein Gebäude weit draußen: auch ohne Bewohner bleibt sein Umkreis offen und erkundet.
	var far: Vector2 = Vector2(hall.x, hall.z) + Vector2(50, 0)
	var b := g._add_building("lager", 0, far.x, far.y, 0, true)
	for isl in g.islanders:
		isl.x = float(hall.x)
		isl.z = float(hall.z)
	for k in DGame.FOG_EVERY + 1:
		g.step()
	var keep := float(_cfg.buildings.lager.radius) + 10.0
	for k in 12:
		var at: Vector2 = far + Vector2.from_angle(TAU * k / 12.0) * keep
		check(spots_at.call(at), "um das Lager in Sicht (%.0f m)" % keep)
		check(g.explored(0, at.x, at.y), "um das Lager erkundet")
	# Zwischen zwei Häusern im üblichen Abstand liegt kein Nebel.
	var h2 := g._add_building("huette", 0, far.x + 18.0, far.y, 0, true)
	check(spots_at.call(far + Vector2(9, 0)), "zwischen zwei Häusern in Sicht")
	check(spots_at.call(far + Vector2(9, 7)), "auch etwas daneben")
	eq(int(h2.p), 0, "eigenes Haus")
	eq(int(b.p), 0, "eigenes Lager")


## Ausbildung sichtbar: training() steigt am Dorfplatz und an der Kaserne von 0 bis fast 1.
func _test_training_bar() -> void:
	var g := _new()
	var hall: Dictionary = g._hall(0)
	eq(g.training(hall).size(), 0, "ohne Ausbildung keine Balken")
	g.players[0].res = [0, 0, 20, 20, 0]
	g._add_building("huette", 0, hall.x - 12.0, hall.z, 0, true)
	check(g.cmd(0, "train", []), "erster Neuer")
	check(g.cmd(0, "train", []), "zweiter Neuer")
	eq(g.training(hall).size(), 2, "zwei Neue in der Schlange: zwei Balken")
	for k in int(_cfg.islander.train_ticks) / 2:
		g.step()
	var t: Array = g.training(hall)
	check(float(t[0]) > 0.4 and float(t[0]) < 0.6, "Dorfplatz: halb fertig (%.2f)" % float(t[0]))
	eq(float(t[1]), 0.0, "der zweite wartet noch")
	# Kaserne: ein Rekrut übt, sein Balken wächst.
	var kas := g._add_building("kaserne", 0, hall.x + 12.0, hall.z, 0, true)
	g.players[0].arms = 5
	check(g.cmd(0, "enlist", []), "Rekrut angeworben")
	var before: float = -1.0
	var grew := false
	for k in 400:
		g.step()
		var tk: Array = g.training(kas)
		if tk.is_empty():
			break
		if float(tk[0]) > before and before > 0.0:
			grew = true
		before = float(tk[0])
	check(grew, "Kaserne: der Balken wächst beim Üben")
	eq(g.training(kas).size(), 0, "nach der Ausbildung kein Balken mehr")

## Kein Zappeln an Häusern (Mattis 25.12.2026): Liegt der Ruheplatz in einem Haus, steht die Figur still davor; im
## dichten Dorf läuft niemand auf der Stelle hin und her.
## Mattis 25.12.2026 (Räuber): Ein Trupp ist unterwegs angreifbar (Wächter, Anführer), fällt er, verliert das Lager die
## Männer und die Beute geht ans Dorf; die Trupps sind verschieden groß.
func _test_raid_intercept() -> void:
	var g := _wild(1, "mittel")
	var c: Dictionary = g.camps[0]
	c.men = 4
	c.hp = 4 * int(g.cfg.bandits.hp_per_man)
	# Raubzüge der Reihe nach: verschieden große Trupps.
	var sizes := {}
	for k in 6:
		c.pt = -1
		c.next = g.tick
		g._step_camp(c)
		if int(c.pt) >= 0:
			sizes[g.party_men(c)] = true
	check(sizes.size() >= 2, "verschieden große Trupps (%s)" % str(sizes.keys()))
	check(int(c.pt) == 0, "ein Trupp ist unterwegs")
	# Mit Beute auf dem Heimweg stellen ihn sechs Wächter (zwei verlören gegen vier Räuber).
	c.pb = true
	c.pr = 0
	c.pn = 3
	c.px = float(c.x) + 12.0
	c.pz = float(c.z)
	var men0 := int(c.men)
	var party := g.party_men(c)
	var wood0 := int(g.players[0].res[0])
	var gs := _make_guards(g, 0, 6)
	for isl in gs:
		isl.x = float(c.px) + 1.0
		isl.z = float(c.pz)
		# Hingeschickt (Posten): nur sie stellen einen Trupp unterwegs, Wächter zu Hause wehren am Dorf ab.
		isl.post = true
		isl.px = isl.x
		isl.pz = isl.z
	var at0 := Vector2(c.px, c.pz)
	g._step_camp(c)
	eq(Vector2(c.px, c.pz), at0, "gestellt: der Trupp bleibt stehen")
	var broken := false
	for k in 4000:
		for isl in gs:
			isl.x = float(c.px) + 1.0
			isl.z = float(c.pz)
		g.tick += 1
		g._step_camp(c)
		if int(c.pt) < 0:
			broken = true
			break
	check(broken, "der Trupp fällt")
	eq(int(c.men), maxi(1, men0 - party), "das Lager verliert die Männer")
	eq(int(g.players[0].res[0]), wood0 + 3, "die Beute geht ans Dorf")
	# Spielstand kennt den Trupp.
	var h := DGame.new()
	check(h.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand lädt")
	eq(h.checksum(), g.checksum(), "gleiche Prüfsumme")
## Mattis 25.12.2026: Jedes Schaf taugt als Ziel; mehrere Gewählte an ein Schaf verteilen sich auf die Schafe ringsum.
func _test_sheep_spread() -> void:
	var g := _new()
	# 60 je Schaf in dorf.json (Kern 6: Quellen halten), mit node_scale 0,8 (Wolle war knapp) 48.
	eq(int(g.cfg.nodes.schaf.amount), 48, "ein Schaf gibt 48 Wolle")
	# Eine Herde: das Schaf mit den meisten Nachbarn.
	var herd: Array = []
	for nd in g.nodes:
		if str(nd.kind) != "schaf":
			continue
		var near: Array = g.nodes.filter(func(o): return str(o.kind) == "schaf" and Vector2(o.x, o.z).distance_to(Vector2(nd.x, nd.z)) < DGame.SPILL_R)
		if near.size() > herd.size():
			herd = near
	check(herd.size() >= 3, "eine Herde mit mindestens 3 Schafen (%d)" % herd.size())
	var first: Dictionary = herd[0]
	for nd in herd:
		var fc := g.fog_cell(float(nd.x), float(nd.z))
		var sn: PackedByteArray = g.seen[0]
		sn[fc.y * g.fog_n + fc.x] = 1
		g.seen[0] = sn
	var ids: Array = []
	for isl in g.islanders:
		if int(isl.p) == 0 and str(isl.task) == "idle" and not bool(isl.get("hero", false)) and ids.size() < 3:
			ids.append(int(isl.id))
	eq(ids.size(), 3, "drei Freie")
	eq(g.why_not(0, "order", [ids, "n", int(first.id)]), "", "Auftrag geht")
	g.cmd(0, "order", [ids, "n", int(first.id)])
	var at := {}
	for id in ids:
		var isl := g.islander(int(id))
		eq(str(isl.tk), "n", "an einer Quelle")
		at[int(isl.t)] = true
	eq(at.size(), 3, "jeder an ein eigenes Schaf")
	for t in at:
		eq(str(g.nodes[int(t)].kind), "schaf", "und es ist ein Schaf")
		check(g.workers_at("n", int(t)) <= g.slots_at("n", int(t)), "kein Schaf überbelegt")
## Mattis 25.12.2026 („Deko-Raster zu grob“): Zwei Bänke dürfen dicht beieinander stehen, nur nicht ineinander.
func _test_decor_close() -> void:
	var g := _new()
	g.players[0].res = [999, 999, 999, 999, 999]
	var s: Vector2 = g.players[0].start
	var at := Vector2(999, 999)
	for ring in range(7, 30):
		for k in 16:
			var p: Vector2 = s + Vector2.from_angle(TAU * k / 16.0) * ring
			if at.x > 900 and g.why_not(0, "decor", ["bank", p.x, p.y, 0]) == "" and g.why_not(0, "decor", ["bank", p.x + 0.65, p.y, 0]) == "" \
					and g.why_not(0, "decor", ["bank", p.x + 0.4, p.y, 0]) == "":
				at = p
	check(at.x < 900, "Platz für zwei Bänke")
	check(g.cmd(0, "decor", ["bank", at.x, at.y, 0]), "erste Bank")
	# Zwei Bänke (r 0,9): Mindestabstand (0,9 + 0,9) x DECOR_GAP = 0,54 m (vorher 0,9 m).
	eq(g.why_not(0, "decor", ["bank", at.x + 0.65, at.y, 0]), "", "0,65 m daneben geht")
	eq(g.why_not(0, "decor", ["bank", at.x + 0.4, at.y, 0]), "blocked", "0,4 m: ineinander")
	check(g.cmd(0, "decor", ["bank", at.x + 0.65, at.y, 3]), "zweite Bank, um 135° gedreht")
	eq(int(g.decor[g.decor.size() - 1].rot), 3, "Drehung in 45°-Schritten")
## Mattis 25.12.2026: Nie gesehenes Land ist unbebaubar; erkundet, aber gerade außer Sicht, geht.
func _test_build_fog() -> void:
	var g := _new()
	g.players[0].res = [999, 999, 999, 999, 999]
	var s: Vector2 = g.players[0].start
	var dark := Vector2(999, 999)
	for ring in range(8, 80):
		for k in 24:
			var p: Vector2 = s + Vector2.from_angle(TAU * k / 24.0) * ring
			if dark.x > 900 and not g.explored(0, p.x, p.y) and g.why_not_place(0, "huette", p.x, p.y) == "":
				dark = p
	check(dark.x < 900, "es gibt bebaubares, nie gesehenes Land")
	eq(g.why_not(0, "build", ["huette", dark.x, dark.y, 0]), "fog", "nie gesehen: nicht bebaubar")
	var n := g.buildings.size()
	g.cmd(0, "build", ["huette", dark.x, dark.y, 0])
	eq(g.buildings.size(), n, "der Befehl prallt ab")
	# Erkunden: einmal dort gewesen, dann wieder weg.
	var fc := g.fog_cell(dark.x, dark.y)
	var sn: PackedByteArray = g.seen[0]
	sn[fc.y * g.fog_n + fc.x] = 1
	g.seen[0] = sn
	eq(g.why_not(0, "build", ["huette", dark.x, dark.y, 0]), "", "erkundet, außer Sicht: bebaubar")


## Ein beschädigter Spielstand lädt nicht (statt beim Laden abzustürzen); ohne Regeln kein Spiel.
func _test_bad_save() -> void:
	var g := _new()
	var good: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	check(DGame.new().from_dict(_cfg, good.duplicate(true)), "heiler Stand lädt")
	var d: Dictionary = good.duplicate(true)
	(d.players[0] as Dictionary).erase("res")
	check(not DGame.new().from_dict(_cfg, d), "Volk ohne Vorrat: lädt nicht")
	d = good.duplicate(true)
	d.players[0].res = [1, 2]
	check(not DGame.new().from_dict(_cfg, d), "Vorrat zu kurz: lädt nicht")
	d = good.duplicate(true)
	(d.nodes as Array).append(7)
	check(not DGame.new().from_dict(_cfg, d), "Quelle kein Eintrag: lädt nicht")
	check(not DGame.new().from_dict({}, good.duplicate(true)), "ohne Regeln: lädt nicht")


func _test_no_jitter() -> void:
	var g := _new()
	g.players[0].res = [999, 999, 999, 999, 999]
	var at := _spot(g, 0, "huette")
	g.cmd(0, "build", ["huette", at.x, at.y, 0])
	var house: Dictionary = g.buildings[g.buildings.size() - 1]
	house.done = true
	var isl: Dictionary = {}
	for i in g.islanders:
		if int(i.p) == 0 and str(i.task) == "idle" and not bool(i.get("hero", false)):
			isl = i
			break
	g.players[0].auto = false
	isl.hx = at.x + 0.3
	isl.hz = at.y
	_run(g, 10.0)
	var before := Vector2(isl.x, isl.z)
	var path := 0.0
	for k in 30:
		var p0 := Vector2(isl.x, isl.z)
		g.step()
		path += p0.distance_to(Vector2(isl.x, isl.z))
	check(path < 0.2, "Ruheplatz im Haus: die Figur steht still davor (Weg %.2f)" % path)
	check(before.distance_to(at) >= float(_cfg.buildings.huette.radius) * 0.9, "und steht nicht im Haus")
	# Dichtes Dorf: viele Häuser so eng wie erlaubt, alle Insulaner unterwegs oder in Ruhe.
	var g2 := _new()
	g2.players[0].res = [999, 999, 999, 999, 999]
	var s: Vector2 = g2.players[0].start
	for type in ["huette", "lager", "huette", "schmiede", "huette", "brunnen", "huette", "werkstatt", "huette", "huette"]:
		var done := false
		for ring in range(8, 40):
			for k in 32:
				var p := s + Vector2.from_angle(TAU * k / 32.0 + ring * 0.37) * (ring * 0.75)
				if not done and g2.why_not_place(0, type, p.x, p.y, false, k % 8) == "":
					g2.cmd(0, "build", [type, p.x, p.y, k % 8])
					done = true
	for b in g2.buildings:
		b.done = true
	for k in 12:
		g2.cmd(0, "train", [])
		_run(g2, 4.0)
	var hist := {}
	var bad := 0
	for t in 600:
		g2.step()
		for i in g2.islanders:
			var h: Array = hist.get(int(i.id), [])
			h.append(Vector2(i.x, i.z))
			if h.size() > 30:
				h.pop_front()
			hist[int(i.id)] = h
			if h.size() == 30 and t % 10 == 0:
				var walked := 0.0
				for j in range(1, h.size()):
					walked += (h[j] as Vector2).distance_to(h[j - 1])
				if walked > 2.0 and (h[-1] as Vector2).distance_to(h[0]) < walked * 0.25:
					bad += 1
	eq(bad, 0, "im dichten Dorf zappelt niemand")


## Räuber lungern wie Barbaren (Mattis 25.12.2026): Zwischen den Raubzügen streift ein kleiner Trupp mit Pausen ums
## Lager, einmal ein Stück aufs Dorf zu, und kehrt heim; ein Raubzug kommt mal geradewegs, mal über die Flanke.
## Alles ohne Zufall: zwei gleiche Welten bleiben gleich, ein Spielstand mitten im Streifzug lädt gleich.
func _test_roam() -> void:
	var g := _wild(1, "mittel")
	var c: Dictionary = g.camps[0]
	c.men = 3
	c.next = g.tick + 100000
	var home := Vector2(float(c.x), float(c.z))
	var start: Vector2 = g.players[0].start
	var out := 0
	var still := 0
	var far := 0.0
	var peek := INF
	var trips := 0
	var was := 0
	var last := Vector2(c.px, c.pz)
	var big := false
	for k in 9000:
		g._step_camp(c)
		g.tick += 1
		var at := Vector2(float(c.px), float(c.pz))
		if int(c.ro) > 0:
			out += 1
			if at == last:
				still += 1
			far = maxf(far, at.distance_to(home))
			peek = minf(peek, at.distance_to(start))
			big = big or g.party_men(c) > int(c.men)
		if was > 0 and int(c.ro) == 0:
			trips += 1
			eq(at, home, "zurück am Lager")
		was = int(c.ro)
		last = at
	check(not big, "der Trupp ist nie größer als das Lager")
	check(trips >= 5, "der Trupp streift immer wieder umher (%d Streifzüge)" % trips)
	check(out > 0 and still > out / 10, "unterwegs auch Pausen (%d von %d)" % [still, out])
	check(far >= 6.0, "er entfernt sich vom Lager (%.1f m)" % far)
	check(peek < home.distance_to(start) * 0.7, "einmal ein Stück aufs Dorf zu (%.1f von %.1f m)" % [peek, home.distance_to(start)])
	eq(int(c.pt), -1, "Streifen ist kein Raubzug")
	# Raubzüge: der Reihe nach mal geradewegs, mal über die Flanke.
	var flanks := {}
	for r in 5:
		c.ro = 0
		c.pt = -1
		c.pb = false
		c.next = g.tick
		c.px = float(c.x)
		c.pz = float(c.z)
		g._step_camp(c)
		if int(c.pt) >= 0:
			flanks[bool(c.fl)] = true
	eq(flanks.size(), 2, "Anflug wechselt: geradewegs und über die Flanke")
	# Ein Raubzug kann mitten aus dem Streifzug losgehen: dann vom Ort des Trupps.
	c.pt = -1
	c.pm = 0
	c.ro = 0
	c.rn = g.tick
	c.next = g.tick + 100000
	g._step_camp(c)
	for k in 60:
		g._step_camp(c)
		g.tick += 1
	var mid := Vector2(float(c.px), float(c.pz))
	check(int(c.ro) > 0 and mid != home, "unterwegs")
	c.next = g.tick
	g._step_camp(c)
	check(int(c.pt) == 0 and int(c.ro) == 0, "der Raubzug geht los")
	check(Vector2(float(c.px), float(c.pz)).distance_to(mid) < 1.0, "vom Ort des Trupps, nicht vom Lager")
	# Gleich und ladbar.
	var a := _wild(1, "mittel", 9)
	var b := _wild(1, "mittel", 9)
	for k in 3000:
		a.step()
		b.step()
	eq(a.checksum(), b.checksum(), "zwei gleiche Welten bleiben gleich")
	var copy := DGame.new()
	check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(a.to_dict()))), "Stand geladen")
	for k in 1500:
		a.step()
		copy.step()
	eq(copy.checksum(), a.checksum(), "nach dem Laden streifen sie gleich weiter")


## Türme (Mattis 25.12.2026): Sie schießen selbst auf Räubertrupps in Reichweite, je Stufe weiter, stärker und
## schneller; der Ausbau ist teuer. Eine Mauer lässt sich zu einem Turm aufwerten.
func _test_towers() -> void:
	var g := _wild(1, "mittel")
	var c: Dictionary = g.camps[0]
	c.men = 4
	c.next = g.tick + 100000
	var at: Vector2 = g.players[0].start + Vector2(12, 0)
	var tw := g._add_building("steinturm", 0, at.x, at.y, 0, true)
	var st := g.tower_stats(tw)
	c.pt = 0
	c.pb = false
	c.px = at.x + float(st.range) - 1.0
	c.pz = at.y
	c.pm = 2
	c.php = 1000
	var shots := []
	var cb := func(k, d): if k == "tower_shot": shots.append(d)
	g.event.connect(cb)
	for k in int(st.reload):
		g.tick += 1
		g._towers_shoot()
	eq(shots.size(), 1, "ein Schuss je Nachladezeit")
	eq(int(c.php), 1000 - int(st.dmg), "der Schuss trifft mit dmg")
	# Außer Reichweite: kein Schuss.
	c.px = at.x + float(st.range) + 3.0
	shots.clear()
	for k in int(st.reload) * 2:
		g.tick += 1
		g._towers_shoot()
	eq(shots.size(), 0, "außer Reichweite schießt er nicht")
	# Stufen: weiter, stärker, schneller – und teuer.
	var base := g.cost_of("steinturm")
	eq(g.upgrade_cost(tw)[1], ceili(int(base[1]) * 2.5), "Stufe 2 kostet das Zweieinhalbfache")
	g.players[0].res = [999, 999, 999, 999, 999]
	check(g.cmd(0, "upgrade", [int(tw.id)]), "Turm ausgebaut")
	var st2 := g.tower_stats(tw)
	check(float(st2.range) > float(st.range) and int(st2.dmg) > int(st.dmg) and int(st2.reload) < int(st.reload), "Stufe 2: weiter, stärker, schneller")
	eq(g.upgrade_cost(tw)[1], ceili(int(base[1]) * 4.0), "Stufe 3 kostet das Vierfache")
	check(g.cmd(0, "upgrade", [int(tw.id)]), "Stufe 3")
	eq(g.max_level("steinturm"), 3, "drei Stufen")
	# Zerschießt er den Trupp, ist er zerschlagen.
	c.px = at.x + 4.0
	c.php = 1
	var men0 := int(c.men)
	for k in 40:
		g.tick += 1
		g._towers_shoot()
	eq(int(c.pt), -1, "Trupp zerschlagen")
	check(int(c.men) < men0, "das Lager verliert die Männer")
	g.event.disconnect(cb)
	# Mauer → Turm.
	var h := _new()
	h.players[0].res = [99, 99, 99, 99, 99]
	var wp: Vector2 = h.players[0].start + Vector2(14, 6)
	var wall := h._add_building("palisade", 0, wp.x, wp.y, 2, true)
	var gate := h._add_building("palisadentor", 0, wp.x + 10.0, wp.y, 0, true)
	eq(h.why_not(0, "tower", [int(gate.id), "wachturm"]), "nothing", "ein Tor wird kein Turm")
	eq(h.why_not(0, "tower", [int(wall.id), "lager"]), "type", "nur Türme")
	var wood0 := int(h.players[0].res[0])
	var joints0 := JSON.stringify(h.wall_joints())
	check(h.cmd(0, "tower", [int(wall.id), "wachturm"]), "Mauer wird Turm")
	check(not h.building(int(wall.id)).is_empty(), "der Abschnitt bleibt unter dem Turm (kein Loch in der Mauer)")
	var nt: Array = h.buildings.filter(func(b): return str(b.type) == "wachturm" and Vector2(b.x, b.z).distance_to(wp) < 0.01)
	check(nt.size() == 1 and not bool(nt[0].done), "an seiner Stelle die Baustelle des Turms")
	eq(int(h.players[0].res[0]), wood0 - int(h.cost_of("wachturm")[0]), "bezahlt: der Turm")
	eq(h.tower_on(int(wall.id)), nt[0], "der Turm steht auf dem Abschnitt")
	eq(JSON.stringify(h.wall_joints()), joints0, "Mauer unverändert verbunden (keine neuen Enden am Turm)")
	eq(h.why_not(0, "tower", [int(wall.id), "wachturm"]), "nothing", "kein zweiter Turm auf demselben Abschnitt")
	eq(h.why_not(0, "gate", [int(wall.id), "palisadentor"]), "nothing", "unter einem Turm kein Tor")
	eq(h.why_not(0, "raze", ["b", int(wall.id)]), "nothing", "der Abschnitt unter dem Turm bleibt stehen")
	# Gerade Linie aus drei Abschnitten, die Mitte wird Turm, und eine Ecke: Die Mauer bleibt durchgehend.
	var line := h.wall_line("palisade", wp + Vector2(0, 20), wp + Vector2(12, 20))
	var parts: Array = []
	for seg in line:
		parts.append(h._add_building("palisade", 0, float(seg.x), float(seg.z), int(seg.rot), true))
	var corner := h.wall_line("palisade", wp + Vector2(12, 20), wp + Vector2(12, 28))
	for seg in corner:
		parts.append(h._add_building("palisade", 0, float(seg.x), float(seg.z), int(seg.rot), true))
	var joints1 := JSON.stringify(h.wall_joints())
	h.players[0].res = [99, 99, 99, 99, 99]
	check(h.cmd(0, "tower", [int(parts[1].id), "wachturm"]), "Mitte der Linie wird Turm")
	check(h.cmd(0, "tower", [int(parts[3].id), "eckturm"]) or h.cmd(0, "tower", [int(parts[3].id), "wachturm"]), "Abschnitt an der Ecke wird Turm")
	eq(JSON.stringify(h.wall_joints()), joints1, "gerade Linie und Ecke: gleiche Pfeiler wie vorher, kein Loch")
	for b2 in parts:
		check(not h.building(int(b2.id)).is_empty(), "jeder Abschnitt steht noch")
	# Laden behält den Turm auf der Mauer; Abreißen des Turms lässt die Mauer stehen.
	var h2 := DGame.new()
	check(h2.from_dict(_cfg, JSON.parse_string(JSON.stringify(h.to_dict()))), "geladen")
	eq(int(h2.tower_on(int(parts[1].id)).get("id", -1)), int(h.tower_on(int(parts[1].id)).id), "geladen: Turm auf dem Abschnitt")
	var top: Dictionary = h.tower_on(int(parts[1].id))
	top.done = true
	check(h.cmd(0, "raze", ["b", int(top.id)]), "Turm abgerissen")
	check(not h.building(int(parts[1].id)).is_empty() and h.tower_on(int(parts[1].id)).is_empty(), "die Mauer bleibt, der Abschnitt ist wieder frei")


## Mauer ziehen (Mattis 25.12.2026): Eine Linie von A nach B besteht aus bündigen 4-m-Abschnitten in einer der acht
## Richtungen; an Enden, Ecken, T und Kreuzungen steht ein Pfeiler, in der geraden Linie und am Tor nicht.
func _test_wall_line() -> void:
	var g := _new()
	var a := Vector2(300, 300)
	var line := g.wall_line("palisade", a, a + Vector2(16, 0))
	eq(line.size(), 4, "16 m: vier Abschnitte")
	for k in line.size():
		eq(int(line[k].rot), 0, "Richtung Osten")
		var e := g.wall_ends("palisade", float(line[k].x), float(line[k].z), 0)
		if k == 0:
			check((e[0] as Vector2).distance_to(a) < 0.01, "beginnt am Anfang")
		else:
			var prev := g.wall_ends("palisade", float(line[k - 1].x), float(line[k - 1].z), 0)
			check((e[0] as Vector2).distance_to(prev[1]) < 0.01, "Abschnitt %d schließt bündig an" % k)
	var diag := g.wall_line("palisade", a, a + Vector2(11, 11))
	check(int(diag[0].rot) in [1, 7] or int(diag[0].rot) in [3, 5], "schräg: eine Achtelrichtung (%d)" % int(diag[0].rot))
	eq(g.wall_line("palisade", a, a + Vector2(400, 0)).size(), DGame.WALL_LINE_MAX, "höchstens %d auf einmal" % DGame.WALL_LINE_MAX)
	eq(g.wall_line("palisade", a, a + Vector2(0.5, 0)).size(), 1, "kurz: ein Abschnitt")
	# Verbindungen: gerade Linie, dann Ecke, T, Tor.
	for sg in line:
		g._add_building("palisade", 0, float(sg.x), float(sg.z), int(sg.rot), true)
	var j := g.wall_joints()
	eq(j.size(), 2, "gerade Linie: Pfeiler nur an den beiden Enden")
	var end_b := a + Vector2(16, 0)
	var up := g.wall_line("palisade", end_b, end_b + Vector2(0, -8))
	for sg in up:
		g._add_building("palisade", 0, float(sg.x), float(sg.z), int(sg.rot), true)
	var corner := g.wall_joints().filter(func(q): return Vector2(q.x, q.z).distance_to(end_b) < 0.1)
	check(corner.size() == 1 and int(corner[0].n) == 2, "Ecke: ein Pfeiler")
	var mid := a + Vector2(8, 0)
	var t := g.wall_line("palisade", mid, mid + Vector2(0, 8))
	g._add_building("palisade", 0, float(t[0].x), float(t[0].z), int(t[0].rot), true)
	var tee := g.wall_joints().filter(func(q): return Vector2(q.x, q.z).distance_to(mid) < 0.1)
	check(tee.size() == 1 and int(tee[0].n) == 3, "T: ein Pfeiler")
	var h := _new()
	var gl := h.wall_line("palisade", a, a + Vector2(8, 0))
	h._add_building("palisade", 0, float(gl[0].x), float(gl[0].z), 0, true)
	h._add_building("palisadentor", 0, float(gl[1].x), float(gl[1].z), 0, true)
	check(h.wall_joints().filter(func(q): return Vector2(q.x, q.z).distance_to(a + Vector2(4, 0)) < 0.1).is_empty(), "am Tor kein Pfeiler")


## Rauch steigt aus dem Kaminkopf, nicht aus dem Dach (Mattis 25.12.2026): Der Rauchpunkt jedes Hauses mit Kamin
## liegt dicht über den Tonrohren seines Modells (ein Eckpunkt keine 0,55 m entfernt; die Esse der Schmiede ist breit) und oben am Haus.
func _test_chimney_smoke() -> void:
	var _GB = load("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
	for typ in ["huette", "wohnhaus_mittel", "wohnhaus_gross", "schmiede", "bergwerk", "werkstatt", "jaegerhuette", "heilerhaus", "ziegelei"]:
		var at: Vector3 = _GB.rauch(typ)
		if not check(at != Vector3.ZERO, "%s hat einen Rauchpunkt" % typ):
			continue
		var mesh: Mesh = _GB.mesh(typ, Color.WHITE)
		var best := INF
		for si in mesh.get_surface_count():
			for v in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				best = minf(best, (v as Vector3).distance_to(at))
		check(best < 0.55, "%s: Rauch am Kaminkopf (%.2f m)" % [typ, best])
		check(at.y > mesh.get_aabb().end.y * 0.6, "%s: Rauch oben am Haus" % typ)
	eq(_GB.rauch("ziegelei"), Vector3(-1.15, 4.9, -0.5), "Ziegelei unverändert")
	eq(_GB.rauch("lager"), Vector3.ZERO, "ohne Kamin kein Rauch")
	# Der alte Punkt der Hütte lag im Dach.
	var old := Vector3(0.8, 3.0, -0.5)
	check(_GB.rauch("huette").distance_to(old) > 1.0, "Hütte: nicht mehr mitten im Dach")


## Quellen kommen nach (Mattis 25.12.2026: nach 20 Minuten war rund ums Dorf alles leer): Eine leere Quelle wächst
## nach „regrow“ Takten an derselben Stelle voll nach, nicht unter einem Haus; die Kosten bleiben, wie sie sind.
func _test_regrow() -> void:
	var g := _new()
	var st: Vector2 = g.players[0].start
	for kind in ["tree", "clay", "rock"]:
		var nd: Dictionary = {}
		var best := INF
		for o in g.nodes:
			var d := Vector2(o.x, o.z).distance_to(st)
			if str(o.kind) == kind and d < best and not g.village_zone(Vector2(o.x, o.z)):
				best = d
				nd = o
		if not check(not nd.is_empty(), "%s in der Welt" % kind):
			continue
		var wait := int(g.cfg.regrow[kind])
		g.empty_source(int(nd.id))
		var seen := []
		var cb := func(k, d): if k == "regrow": seen.append(int(d.node))
		g.event.connect(cb)
		for k in wait - DGame.REGROW_EVERY:
			g.step()
		eq(int(nd.left), 0, "%s: vor der Zeit noch leer" % kind)
		for k in DGame.REGROW_EVERY * 2:
			g.step()
		eq(int(nd.left), int(g.cfg.nodes[kind].amount), "%s wächst nach %d Takten an derselben Stelle nach" % [kind, wait])
		check(int(nd.id) in seen, "%s: die Welt erfährt es" % kind)
		g.event.disconnect(cb)
	# Unter einem Haus wächst nichts nach.
	var tree: Dictionary = g.nodes.filter(func(o): return str(o.kind) == "tree")[0]
	g.empty_source(int(tree.id))
	g._add_building("lager", 0, float(tree.x), float(tree.z), 0, true)
	check(not g.regrow_free(tree), "unter dem Lager ist kein Platz")
	for k in int(g.cfg.regrow.tree) + 100:
		g.step()
	eq(int(tree.left), 0, "unter dem Lager wächst kein Baum")
	# Nach dem Laden zählt die Wartezeit weiter.
	var h := _new()
	h.nodes[0].left = 0
	h.nodes[0].dry = 5
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(h.to_dict()))), "Stand geladen")
	eq(int(back.nodes[0].dry), 5, "Wartezeit übersteht den Spielstand")
	# Lehm und Fels geben mehr her als ein Baum; seit Kern 6 halten alle Quellen ein ganzes Spiel (Mattis: Ressourcen
	# viel länger haltbar). Die Kosten bleiben teuer.
	eq(int(g.cfg.nodes.clay.amount), 168, "Lehm: 168 je Grube")
	eq(int(g.cfg.nodes.rock.amount), 156, "Fels: 156 je Brocken")
	eq(int(g.cfg.nodes.tree.amount), 42, "Baum: 42 Holz")
	eq(int(g.cfg.nodes.schaf.amount), 48, "Schaf: 48 Wolle")
	eq(g.cfg.buildings.huette.cost, {"wood": 9, "brick": 5}, "Hütte kostet weiter 9 Holz, 5 Lehm")


## Spielstände halten über Versionen (Mattis 26.12.2026): Die Fassung steht im Stand; ein älterer Stand ohne neue Felder
## lädt mit Standardwerten; unbekannte Inhalte einer neueren Fassung fallen heraus, ohne Absturz; kaputte Stände nicht.
func _test_save_versions() -> void:
	var g := _wild(2, "mittel")
	for k in 600:
		g.step()
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	eq(int(d.sv), DGame.SAVE_VERSION, "die Fassung wird geschrieben")
	var back := DGame.new()
	check(back.from_dict(_cfg, d), "gleiche Fassung lädt")
	eq(back.checksum(), g.checksum(), "Hin und zurück: gleiche Prüfsumme")
	eq(JSON.stringify(back.to_dict()), JSON.stringify(g.to_dict()), "Hin und zurück: gleicher Stand")
	# Älterer Stand (Fassung 1): ohne Fassung und ohne alle später dazugekommenen Felder.
	var old: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	for key in ["sv", "decor", "paths", "next_d", "wild", "fight", "goal", "goal_n", "winner", "sky0", "wx0", "camps", "seen"]:
		old.erase(key)
	for pl in old.players:
		for key in ["arms", "rally", "rx", "rz", "auto", "offer"]:
			pl.erase(key)
	for b in old.buildings:
		b.erase("lvl")
		b.erase("hp")
	for i in old.islanders:
		for key in ["hero", "post", "px", "pz", "kind", "hp"]:
			i.erase(key)
	for nd in old.nodes:
		nd.erase("dry")
	var o := DGame.new()
	check(o.from_dict(_cfg, old), "ein Stand der Fassung 1 ohne neue Felder lädt")
	eq(o.buildings.size(), g.buildings.size(), "mit allen Gebäuden")
	check(o.buildings.all(func(b): return int(b.lvl) == 1 and int(b.hp) == int(o.btype(b).get("hp", 0))), "Stufe und Lebenskraft mit Standard")
	eq(o.fight, "raeuber", "Schalter mit Standard")
	eq(int(o.to_dict().sv), DGame.SAVE_VERSION, "beim nächsten Speichern auf der neuen Fassung")
	var o2 := DGame.new()
	check(o2.from_dict(_cfg, JSON.parse_string(JSON.stringify(o.to_dict()))), "der hochgezogene Stand lädt wieder")
	eq(o2.checksum(), o.checksum(), "und bleibt gleich")
	# Neuere Fassung mit unbekannten Inhalten: Gebäude, Quelle, Aufgabe, Landschaft fallen heraus.
	var neu: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	neu.sv = DGame.SAVE_VERSION + 3
	neu.zukunft = {"etwas": 1}
	neu.buildings.append({"id": 9999, "type": "wolkenschloss", "p": 0, "x": 0.0, "z": 0.0, "rot": 0, "done": true, "work": 0, "queue": 0, "train": 0})
	var worker := -1
	for k in (neu.islanders as Array).size():
		if str(neu.islanders[k].tk) == "n" and int(neu.islanders[k].t) >= 0:
			worker = k
			break
	var target := int(neu.islanders[worker].t) if worker >= 0 else -1
	if target >= 0:
		neu.nodes[target].kind = "sternenstaub"
	neu.patches.append({"kind": "kristallwald", "x": 1.0, "z": 1.0, "r": 5.0})
	neu.islanders[0].task = "zaubern"
	var f := DGame.new()
	check(f.from_dict(_cfg, neu), "ein Stand mit unbekannten Inhalten lädt ohne Absturz")
	eq(f.buildings.size(), g.buildings.size(), "das unbekannte Gebäude fehlt")
	eq(int(f.load_skipped.get("buildings", 0)), 1, "einmal übersprungen")
	if target >= 0:
		eq(f.nodes.size(), g.nodes.size() - 1, "die unbekannte Quelle fehlt")
		check(f.nodes.all(func(nd): return int(nd.id) == f.nodes.find(nd)), "die übrigen Quellen rücken nach")
		eq(str(f.islanders[worker].task), "idle", "wer an der weggefallenen Quelle war, steht frei")
	eq(str(f.islanders[0].task), "idle", "unbekannte Aufgabe: frei")
	for i in f.islanders:
		if str(i.tk) == "n" and int(i.t) >= 0:
			check(int(i.t) < f.nodes.size(), "Ziele zeigen auf vorhandene Quellen")
	for k in 300:
		f.step()
	check(f.phase == "run", "und läuft weiter")
	var f2 := DGame.new()
	check(f2.from_dict(_cfg, JSON.parse_string(JSON.stringify(neu))), "zweimal geladen")
	var f3 := DGame.new()
	f3.from_dict(_cfg, JSON.parse_string(JSON.stringify(neu)))
	eq(f3.checksum(), f2.checksum(), "unbekannte Inhalte fallen jedes Mal gleich heraus (gleiche Prüfsumme)")
	# Kaputt bleibt kaputt.
	var bad: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	bad.buildings[0] = "kein Eintrag"
	check(not DGame.new().from_dict(_cfg, bad), "kaputter Eintrag: lädt nicht")
	var bad2: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	bad2.buildings[0].p = 7
	check(not DGame.new().from_dict(_cfg, bad2), "Gebäude eines fremden Spielers: lädt nicht")
	# Die Fixture-Datei: ein Spielstand der Fassung 1, wie ihn ältere Versionen schreiben.
	var fx := FileAccess.get_file_as_string("res://tests/fixtures/dorf_fassung1.json")
	if check(fx != "", "Fixture der Fassung 1 vorhanden"):
		var doc = JSON.parse_string(fx)
		var fg := DGame.new()
		check(doc is Dictionary and fg.from_dict(_cfg, doc.game), "Fixture der Fassung 1 lädt")
		check(fg.buildings.size() > 0 and fg.islanders.size() > 0, "mit Gebäuden und Insulanern")


## Tor in der Mauerlinie (Mattis 25.12.2026): Ein Mauerabschnitt wird an derselben Stelle, gleich ausgerichtet, zum Tor;
## ein Weg läuft durch das Tor hindurch, an der Mauer nicht.
func _test_gate_line() -> void:
	var g := _new()
	g.players[0].res = [99, 99, 99, 99, 99]
	var wp: Vector2 = g.players[0].start + Vector2(16, 8)
	for nd in g.nodes:
		if Vector2(nd.x, nd.z).distance_to(wp) < 8.0:
			nd.left = 0
	var cell: Vector2i = g.path_cell(wp.x, wp.y)
	var mid: Vector2 = g.path_mid(cell)
	var wall := g._add_building("palisade", 0, mid.x, mid.y, 2, true)
	check(g.why_not_path(0, "pfad", cell.x, cell.y) != "", "durch die Mauer kein Weg")
	check(g.cmd(0, "gate", [int(wall.id), "palisadentor"]), "Abschnitt wird Tor")
	var gt: Array = g.buildings.filter(func(b): return str(b.type) == "palisadentor")
	check(gt.size() == 1 and Vector2(gt[0].x, gt[0].z).distance_to(mid) < 0.01 and int(gt[0].rot) == 2, "an derselben Stelle, gleich ausgerichtet")
	check(g.building(int(wall.id)).is_empty(), "der Abschnitt ist weg")
	eq(g.why_not_path(0, "pfad", cell.x, cell.y), "", "durch das Tor darf der Weg")
	check(g.cmd(0, "path", ["pfad", cell.x, cell.y]), "Weg gelegt")
	check(g.paths.has(cell), "der Weg liegt unter dem Tor")
	gt[0].done = true
	eq(g.why_not(0, "gate", [int(gt[0].id), "palisadentor"]), "nothing", "ein Tor wird nicht noch einmal Tor")
	eq(g.why_not(0, "gate", [int(gt[0].id) + 999, "palisadentor"]), "nothing", "ohne Mauer kein Tor")


## Im Dorf wächst nichts nach (Mattis 26.12.2026): nahe an Gebäuden, an Wegen und in einem geschlossenen Mauerring
## bleiben leere Quellen leer; draußen in der Wildnis wachsen sie nach. Ein offener Ring schließt nichts ein.
func _test_regrow_village() -> void:
	var g := _new()
	var st: Vector2 = g.players[0].start
	var dry := func(nd: Dictionary) -> void:
		g.empty_source(int(nd.id))
	var trees: Array = g.nodes.filter(func(o): return str(o.kind) == "tree")
	trees.sort_custom(func(a, b): return Vector2(a.x, a.z).distance_to(st) < Vector2(b.x, b.z).distance_to(st))
	var wild: Array = trees.filter(func(o): return not g.village_zone(Vector2(o.x, o.z)))
	check(wild.size() > 20, "es gibt Wildnis")
	# 1) Nahe an einem Haus.
	var near_house: Dictionary = wild[0]
	var hp := Vector2(near_house.x, near_house.z) + Vector2(float(_cfg.buildings.huette.radius) + 4.0, 0)
	g._add_building("huette", 0, hp.x, hp.y, 0, true)
	check(g.village_zone(Vector2(near_house.x, near_house.z)), "neben der Hütte: Dorf")
	# 2) Neben einem Weg.
	var near_path: Dictionary = {}
	for o in wild:
		if Vector2(o.x, o.z).distance_to(hp) > 30.0:
			near_path = o
			break
	var pc: Vector2i = g.path_cell(float(near_path.x) + 4.0, float(near_path.z))
	g.paths[pc] = {"art": "pfad", "p": 0}
	check(g.village_zone(Vector2(near_path.x, near_path.z)), "am Weg: Dorf")
	# 3) In einem geschlossenen Ring aus Palisaden mit Tor, weit weg von allen Häusern; daneben ein offener Ring.
	var ring_tree: Dictionary = {}
	var open_tree: Dictionary = {}
	for o in wild:
		var q := Vector2(o.x, o.z)
		if q.distance_to(hp) > 40.0 and q.distance_to(st) > 40.0 and not g.village_zone(q):
			if ring_tree.is_empty():
				ring_tree = o
			elif open_tree.is_empty() and q.distance_to(Vector2(ring_tree.x, ring_tree.z)) > 40.0:
				open_tree = o
	for pair in [[ring_tree, true], [open_tree, false]]:
		var c := Vector2(pair[0].x, pair[0].z)
		for k in 3:
			var o := -4.0 + k * 4.0
			g._add_building("palisadentor" if k == 1 else "palisade", 0, c.x + o, c.y + 6.0, 0, true)
			g._add_building("palisade", 0, c.x + o, c.y - 6.0, 0, false)
			g._add_building("palisade", 0, c.x - 6.0, c.y + o, 2, true)
			if bool(pair[1]) or k != 1:
				g._add_building("palisade", 0, c.x + 6.0, c.y + o, 2, true)
	check(g.walled_in(Vector2(ring_tree.x, ring_tree.z)), "im geschlossenen Ring (Tor und Baustelle zählen mit)")
	check(not g.walled_in(Vector2(open_tree.x, open_tree.z)), "im offenen Ring nicht")
	check(not g.walled_in(st + Vector2(0, 80)), "draußen nicht")
	# Alle austrocknen, warten: nur die Wildnis wächst nach.
	var far: Dictionary = wild[wild.size() - 1]
	for nd in [near_house, near_path, ring_tree, open_tree, far]:
		dry.call(nd)
	for k in int(_cfg.regrow.tree) + DGame.REGROW_EVERY * 2:
		g.step()
	eq(int(near_house.left), 0, "neben der Hütte wächst nichts nach")
	eq(int(near_path.left), 0, "am Weg wächst nichts nach")
	eq(int(ring_tree.left), 0, "im Mauerring wächst nichts nach")
	check(int(open_tree.left) > 0, "im offenen Ring schon")
	check(int(far.left) > 0, "in der Wildnis wächst es nach")
	# Ohne Zufall: zwei gleiche Partien, gleiche Zone.
	var h := _new()
	for nd in h.nodes:
		check(h.village_zone(Vector2(nd.x, nd.z)) == _new().village_zone(Vector2(nd.x, nd.z)), "gleiche Zone") if nd.id < 5 else null


## Sägewerk (Kern 6, Mattis): In seinem Umkreis wachsen gefällte Bäume nach „grow.ticks“ Takten nach, auch in der
## Dorf-Zone, aber nicht unter Gebautem; weiter weg wie sonst nicht im Dorf. Holzfällen geht dort schneller. Abgeleitet
## aus den Gebäuden: Ein geladener Stand wächst genauso.
func _test_saw_grow() -> void:
	var g := _new()
	var gw: Dictionary = _cfg.buildings.saegewerk.grow
	eq(str(gw.kind), "tree", "das Sägewerk lässt Bäume nachwachsen")
	var trees: Array = g.nodes.filter(func(o): return str(o.kind) == "tree")
	var st: Vector2 = g.players[0].start
	trees.sort_custom(func(a, b): return Vector2(a.x, a.z).distance_to(st) < Vector2(b.x, b.z).distance_to(st))
	var near: Dictionary = {}
	for o in trees:
		if Vector2(o.x, o.z).distance_to(st) > 30.0:
			near = o
			break
	var c := Vector2(near.x, near.z)
	# Sägewerk 10 m neben dem Baum, eine Hütte daneben macht die Stelle zur Dorf-Zone.
	var saw_at := c + Vector2(10.0, 0.0)
	g._add_building("saegewerk", 0, saw_at.x, saw_at.y, 0, true)
	check(g.village_zone(c), "der Baum steht in der Dorf-Zone")
	var inside: Array = trees.filter(func(o): return Vector2(o.x, o.z).distance_to(saw_at) <= float(gw.near) and o != near)
	var outside: Array = trees.filter(func(o): return Vector2(o.x, o.z).distance_to(saw_at) > float(gw.near) + 3.0 \
		and Vector2(o.x, o.z).distance_to(saw_at) < float(gw.near) + 12.0 and g.village_zone(Vector2(o.x, o.z)))
	for nd in [near] + inside.slice(0, 3) + outside.slice(0, 2):
		g.empty_source(int(nd.id))
	eq(g.grow_ticks(near), int(gw.ticks), "im Umkreis: kurze Frist")
	if not outside.is_empty():
		eq(g.grow_ticks(outside[0]), -1, "außerhalb: keine Frist vom Sägewerk")
	for k in int(gw.ticks) + DGame.REGROW_EVERY * 2:
		g.step()
	eq(int(near.left), int(_cfg.nodes.tree.amount), "am Sägewerk wächst der Baum voll nach")
	for nd in inside.slice(0, 3):
		if g.regrow_free(nd, true):
			check(int(nd.left) > 0, "im Umkreis wächst auch der nächste nach")
	for nd in outside.slice(0, 2):
		eq(int(nd.left), 0, "außerhalb im Dorf wächst nichts nach")
	check(int(gw.ticks) < int(_cfg.regrow.tree), "schneller als in der Wildnis")
	# Unter einem Haus wächst nichts, auch am Sägewerk nicht.
	g.empty_source(int(near.id))
	g._add_building("lager", 0, c.x, c.y, 0, true)
	check(not g.regrow_free(near, true), "unter dem Lager ist kein Platz")
	for k in int(gw.ticks) + DGame.REGROW_EVERY * 2:
		g.step()
	eq(int(near.left), 0, "unter dem Lager wächst nichts nach")
	# Gleich in einer zweiten Partie: kein eigener Zustand, nur die Gebäude zählen.
	var h := _new()
	h._add_building("saegewerk", 0, saw_at.x, saw_at.y, 0, true)
	eq(h.grow_ticks(h.nodes[int(near.id)]), int(gw.ticks), "gleiche Frist in einer zweiten Partie")


## Quellen halten (Kern 6, Mattis: „Ressourcen viel länger haltbar, so dass sie im ganzen Spiel gar nicht erst neu
## erscheinen müssen“): Zwei Bot-Partien bis 20 Bewohner leeren kaum eine Quelle, Nachwachsen bleibt die Ausnahme.
func _test_lasting() -> void:
	check(int(_cfg.nodes.tree.amount) >= 40, "Richtwert Baum: 42 Gänge (vorher 7)")
	check(int(_cfg.nodes.rock.amount) >= 150 and int(_cfg.nodes.clay.amount) >= 150, "Fels und Lehm halten über 150 Gänge")
	var DBot = load("res://scripts/dorf/d_bot.gd")
	var g := _new(2)
	var bots := [DBot.new(g, 0, "brutal", {}), DBot.new(g, 1, "mittel", {})]
	var regrown := [0]
	g.event.connect(func(kind, _d): if kind == "regrow": regrown[0] += 1)
	for t in 6 * 60 * DGame.TICKS_PER_SECOND:
		g.step()
		for b in bots:
			b.tick()
		if g.winner >= 0:
			break
	var empty := 0
	for nd in g.nodes:
		if int(nd.left) <= 0:
			empty += 1
	check(empty <= 12, "nach 6 Minuten kaum leere Quellen (%d)" % empty)
	eq(regrown[0], 0, "in den ersten 6 Minuten wächst nichts nach")


## Wetter je Partie (Mattis 26.12.2026): Die Folge kommt aus dem Seed: anderer Seed, anderes Wetter; gleicher Seed, gleiches
## Wetter; im Stand und in der Prüfsumme; ältere Stände ohne „wxs“ behalten die feste Folge.
func _test_weather_seed() -> void:
	var a := _wild(1, "aus", 3)
	var b := _wild(1, "aus", 3)
	var c := _wild(1, "aus", 4)
	eq(a.weather_plan(), b.weather_plan(), "gleicher Seed: gleiche Folge")
	eq(a.wx0, b.wx0, "gleicher Beginn")
	eq(a.checksum(), b.checksum(), "gleiche Prüfsumme")
	var differ := 0
	for sd in [4, 5, 6, 7, 8, 9]:
		var o := _wild(1, "aus", sd)
		if JSON.stringify(o.weather_plan()) != JSON.stringify(a.weather_plan()):
			differ += 1
	check(differ >= 5, "andere Seeds: anderes Wetter (%d von 6)" % differ)
	eq(str(a.weather_plan()[0][0]), "klar", "jede Partie beginnt bei klarem Himmel")
	eq(a.weather_now()[0], "klar", "beim Start klar")
	var base: Array = _cfg.sky.weather
	eq(a.weather_plan().size(), base.size(), "alle Abschnitte bleiben")
	var arts_a: Array = a.weather_plan().map(func(w): return str(w[0]))
	var arts_b: Array = base.map(func(w): return str(w[0]))
	arts_a.sort()
	arts_b.sort()
	eq(arts_a, arts_b, "dieselben Wetterarten, nur gemischt")
	for w in a.weather_plan():
		check(float(w[2]) >= float(base.map(func(x): return float(x[2])).min()) * (1.0 - DGame.WX_LEN_JITTER) - 1.0, "Länge im Rahmen")
		check(float(w[1]) >= 0.2 and float(w[1]) <= 1.0, "Stärke im Rahmen")
	# Über eine ganze Folge: beide gleich, Schritt für Schritt.
	var seq_a: Array = []
	var seq_b: Array = []
	for k in 40:
		for t in 300:
			a.step()
			b.step()
		seq_a.append(a.weather_now()[0])
		seq_b.append(b.weather_now()[0])
	eq(seq_a, seq_b, "gleicher Seed: Wetter Schritt für Schritt gleich")
	eq(a.checksum(), b.checksum(), "und gleiche Prüfsumme")
	check(seq_a.has("regen") or seq_a.has("nebel") or seq_a.has("wolkig"), "das Wetter wechselt")
	# Stand.
	var back := DGame.new()
	check(back.from_dict(_cfg, JSON.parse_string(JSON.stringify(a.to_dict()))), "Stand lädt")
	eq(back.weather_now(), a.weather_now(), "gleiches Wetter nach dem Laden")
	eq(back.checksum(), a.checksum(), "gleiche Prüfsumme nach dem Laden")
	var old := a.to_dict()
	old.erase("wxs")
	var ob := DGame.new()
	check(ob.from_dict(_cfg, JSON.parse_string(JSON.stringify(old))), "älterer Stand lädt")
	eq(ob.weather_plan(), base.map(func(w): return [str(w[0]), float(w[1]), float(w[2])]), "älterer Stand: feste Folge wie bisher")
	# set_weather wirkt auf die Folge der Partie.
	c.set_weather(2, 10.0)
	eq(c.weather_now()[3], 2, "Wetter stellen trifft den Abschnitt")
	eq(c.weather_now()[0], c.weather_plan()[2][0], "mit der Art dieser Partie")


## Figuren bleiben nicht in Toren hängen (Mattis 26.12.2026): Von vielen Stellen beider Seiten, schräg und gerade, in
## Holz und Stein, laufen eigene Leute durch das Tor ans Ziel, ohne hin und her zu pendeln, und gehen senkrecht hindurch.
func _test_gate_stuck() -> void:
	for kind in [["palisade", "palisadentor"], ["steinmauer", "steinmauertor"]]:
		var h := _wild(1, "aus")
		var base: Vector2 = h.players[0].start + Vector2(0, 26)
		for k in range(-6, 7):
			h._add_building(kind[1] if k == 2 else kind[0], 0, base.x + k * 4.0, base.y, 0, true)
		var gate := base + Vector2(8.0, 0.0)
		var walker: Dictionary = h.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
		var fails := 0
		var worst := 0
		var through_ok := true
		for side in [1.0, -1.0]:
			for sx in [-14.0, -6.0, 0.0, 6.0, 8.0, 9.5, 14.0, 20.0]:
				for gx in [-12.0, 2.0, 8.0, 18.0]:
					walker.x = base.x + sx
					walker.z = base.y + side * 7.0
					var goal := base + Vector2(gx, -side * 8.0)
					var n := 0
					while n < 900 and h._move(walker, goal, -1) > 0.3:
						n += 1
						# Durch die Öffnung geht es senkrecht: Wer auf der Mauerlinie steht, steht im Tor.
						if absf(float(walker.z) - base.y) < 0.3 and absf(float(walker.x) - gate.x) > 1.6 and absf(float(walker.x) - base.x) < 25.0:
							through_ok = false
					if n >= 900:
						fails += 1
					worst = maxi(worst, n)
		eq(fails, 0, "%s: niemand bleibt hängen (längster Weg %d Takte)" % [kind[1], worst])
		check(worst < 600, "%s: kein Umweg und kein Pendeln" % kind[1])
		check(through_ok, "%s: die Mauerlinie wird nur im Tor gekreuzt" % kind[1])
	# Geschlossener Ring (20 m) mit einem Tor, hinein und hinaus; dazu eine schräge Linie.
	for kind in [["palisade", "palisadentor"], ["steinmauer", "steinmauertor"]]:
		var h := _wild(1, "aus")
		var c: Vector2 = h.players[0].start + Vector2(0, 40)
		for k in 5:
			var o := -8.0 + k * 4.0
			h._add_building(kind[1] if k == 2 else kind[0], 0, c.x + o, c.y + 10.0, 0, true)
			h._add_building(kind[0], 0, c.x + o, c.y - 10.0, 0, true)
			h._add_building(kind[0], 0, c.x - 10.0, c.y + o, 2, true)
			h._add_building(kind[0], 0, c.x + 10.0, c.y + o, 2, true)
		var walker: Dictionary = h.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
		var fails := 0
		var worst := 0
		var inside := [Vector2(0, 0), Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7), Vector2(0, 8.5), Vector2(-8.5, 0)]
		var outside := [Vector2(0, 16), Vector2(-16, 16), Vector2(16, -4), Vector2(0, -16), Vector2(-14, -14), Vector2(12, 11)]
		for a in inside:
			for b in outside:
				for way in 2:
					var from: Vector2 = c + (a if way == 0 else b)
					var goal: Vector2 = c + (b if way == 0 else a)
					walker.x = from.x
					walker.z = from.y
					var n := 0
					while n < 1500 and h._move(walker, goal, -1) > 0.3:
						n += 1
					if n >= 1500:
						fails += 1
					worst = maxi(worst, n)
		eq(fails, 0, "%s im Ring: niemand bleibt hängen (längster Weg %d Takte)" % [kind[1], worst])
	# Mitten auf dem Weg gespeichert: Geladen geht es genau gleich weiter.
	var h2 := _wild(1, "aus")
	var c2: Vector2 = h2.players[0].start + Vector2(0, 40)
	for k in 5:
		var o2 := -8.0 + k * 4.0
		h2._add_building("palisadentor" if k == 2 else "palisade", 0, c2.x + o2, c2.y + 10.0, 0, true)
		h2._add_building("palisade", 0, c2.x + o2, c2.y - 10.0, 0, true)
		h2._add_building("palisade", 0, c2.x - 10.0, c2.y + o2, 2, true)
		h2._add_building("palisade", 0, c2.x + 10.0, c2.y + o2, 2, true)
	var w2: Dictionary = h2.islanders.filter(func(i): return int(i.p) == 0 and not bool(i.hero))[0]
	w2.x = c2.x + 7.0
	w2.z = c2.y - 7.0
	var goal2 := c2 + Vector2(16, -4)
	for k in 37:
		h2._move(w2, goal2, -1)
	check(w2.has("via"), "unterwegs mit geplanter Station")
	var copy := DGame.new()
	check(copy.from_dict(_cfg, JSON.parse_string(JSON.stringify(h2.to_dict()))), "Stand mitten auf dem Weg lädt")
	var w3: Dictionary = copy.islander(int(w2.id))
	check(w3.has("via") and Vector2(float(w3.via[0]), float(w3.via[1])).distance_to(Vector2(float(w2.via[0]), float(w2.via[1]))) < 0.0001, "die Station kommt mit")
	for k in 200:
		h2._move(w2, goal2, -1)
		copy._move(w3, goal2, -1)
	check(absf(float(w2.x) - float(w3.x)) < 0.0001 and absf(float(w2.z) - float(w3.z)) < 0.0001, "geladen derselbe Weg")
	check(Vector2(w2.x, w2.z).distance_to(goal2) < 0.5, "und angekommen")


## Rathaus-Stufen: Der Dorfplatz baut sich bis Stufe 5 aus (Preis und Bauzeit je Stufe aus dorf.json); jede Art trägt
## „stufe“ und lässt sich erst bauen, wenn das Rathaus so weit ist. Laufender Ausbau übersteht Speichern und Laden.
func _test_hall() -> void:
	var g := DGame.new()
	g.setup(_staged, ["bergvolk"], 7)
	var hall: Dictionary = g.buildings.filter(func(b): return str(b.type) == "dorfplatz")[0]
	eq(g.hall_level(0), 1, "Start: Rathaus Stufe 1")
	eq(g.max_level("dorfplatz"), DGame.MAX_HALL, "Rathaus bis Stufe 5")
	for t in g.cfg.buildings:
		check(g.stage_of(str(t)) >= 1 and g.stage_of(str(t)) <= DGame.MAX_HALL, "%s: Stufe 1 bis 5" % t)
	check(g.locked(0, "schmiede") and g.locked(0, "wahrzeichen") and not g.locked(0, "huette"), "Stufe 1: Hütte ja, Schmiede und Wahrzeichen nein")
	var s: Vector2 = g.players[0].start
	g.players[0].res = [999, 999, 999, 999, 999]
	eq(g.why_not(0, "build", ["schmiede", s.x + 12.0, s.y, 0]), "stufe", "Schmiede gesperrt: Grund „stufe“")
	var beds0 := g.beds(0)
	var t0: int = g.cfg.buildings.dorfplatz.up.time[0]
	var cost := g.upgrade_cost(hall)
	eq(cost, Res.from_dict(g.cfg.buildings.dorfplatz.up.costs[0]), "Preis der Stufe 2 aus dorf.json")
	check(g.cmd(0, "upgrade", [int(hall.id)]), "Ausbau beginnt")
	eq(int(g.players[0].res[0]), 999 - int(cost[0]), "gleich bezahlt")
	eq(g.hall_level(0), 1, "während des Ausbaus noch Stufe 1")
	eq(g.why_not(0, "upgrade", [int(hall.id)]), "busy", "zweimal zugleich geht nicht")
	# Mitten im Ausbau speichern: Der Stand kommt mit und endet zur selben Zeit.
	for k in t0 * DGame.TICKS_PER_SECOND / 2:
		g.step()
	var g2 := DGame.new()
	check(g2.from_dict(_staged, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand mitten im Ausbau lädt")
	eq(g2.checksum(), g.checksum(), "gleiche Prüfsumme")
	var done_at := -1
	for k in t0 * DGame.TICKS_PER_SECOND:
		g.step()
		g2.step()
		if done_at < 0 and g.hall_level(0) == 2:
			done_at = g.tick
	check(done_at > 0, "Stufe 2 nach der Bauzeit")
	eq(g2.hall_level(0), 2, "geladener Stand auch")
	eq(g2.checksum(), g.checksum(), "beide gleich")
	eq(g.beds(0), beds0 + int(g.cfg.buildings.dorfplatz.up.beds), "ein Bett mehr")
	check(not g.locked(0, "schmiede"), "Stufe 2: Schmiede frei")
	check(g.why_not(0, "build", ["schmiede", s.x + 12.0, s.y, 0]) != "stufe", "Schmiede baubar")
	check(g.locked(0, "steinmauer"), "Steinmauer erst ab Stufe 3")
	for lv in range(3, DGame.MAX_HALL + 1):
		check(g.cmd(0, "upgrade", [int(hall.id)]), "Ausbau auf Stufe %d" % lv)
		for k in int(g.cfg.buildings.dorfplatz.up.time[lv - 2]) * DGame.TICKS_PER_SECOND + 1:
			g.step()
		eq(g.hall_level(0), lv, "Stufe %d erreicht" % lv)
	eq(g.why_not(0, "upgrade", [int(hall.id)]), "max", "über Stufe 5 hinaus nicht")
	check(not g.locked(0, "wahrzeichen"), "Stufe 5: alles frei")
	# Eine neue Art in den Daten: nur „stufe“ setzen, schon gilt die Sperre (datengetrieben).
	var cfg2: Dictionary = _staged.duplicate(true)
	cfg2.buildings["testhaus"] = (cfg2.buildings.huette as Dictionary).duplicate(true)
	cfg2.buildings.testhaus.stufe = 3
	cfg2.buildings["ohnestufe"] = (cfg2.buildings.huette as Dictionary).duplicate(true)
	cfg2.buildings.ohnestufe.erase("stufe")
	var g3 := DGame.new()
	g3.setup(cfg2, ["bergvolk"], 7)
	check(g3.locked(0, "testhaus"), "neue Art mit Stufe 3 gesperrt")
	check(not g3.locked(0, "ohnestufe"), "ohne Angabe: Stufe 1")
	eq(g3.stage_of("gibtsnicht"), 1, "unbekannt: Stufe 1")


## Bodenplatten (Dekor, Kategorie „platte“): liegen im Wege-Raster, tragen die Rathaus-Stufe aus der Bibliothek, und
## Mauern rasten mit der Mittellinie auf ihre Kanten (nur an eigenen Platten). Die Platten bleiben unter der Mauer.
func _test_plates() -> void:
	var Dekor = load("res://scripts/aufbau/inhalt/dekor/dekor.gd")
	eq(float(Dekor.RASTER), DGame.PATH_CELL, "Platten-Raster = Wege-Raster")
	var g := DGame.new()
	g.setup(_staged, ["bergvolk", "handelsliga"], 7)
	g.players[0].res = [99, 99, 99, 99, 99]
	var plates := 0
	for t in g.cfg.decor_order:
		if Dekor.kategorie(str(t)) == "platte":
			plates += 1
			var spec: Dictionary = g.decor_spec(str(t))
			check(bool(spec.get("plate", false)) and bool(spec.get("path", false)), "%s liegt als Platte im Raster" % t)
			eq(int(spec.get("stufe", 1)), Dekor.stufe(str(t)), "%s: Stufe wie in der Bibliothek" % t)
	eq(plates, Dekor.typen_kategorie("platte").size(), "alle Bodenplatten der Bibliothek im Menü")
	var c := _free_cell(g, "platte_kopfstein")
	check(c.x < 900, "freie Zelle")
	eq(g.why_not(0, "path", ["platte_marmor", c.x, c.y]), "stufe", "Marmor erst ab Rathaus Stufe 4")
	check(g.cmd(0, "path", ["platte_kopfstein", c.x, c.y]), "Kopfstein gelegt")
	var mid := g.path_mid(c)
	# Mauer entlang X nahe der Kante +Z: rastet genau auf die Kante.
	var snap := g.snap_wall("palisade", mid.x + 0.7, mid.y + 2.0 + 0.6, 0, 0)
	check(snap.distance_to(mid + Vector2(0, 2)) < 0.001, "Mauer rastet auf die Kante +Z (%s)" % str(snap - mid))
	snap = g.snap_wall("palisade", mid.x - 2.0 - 0.5, mid.y - 0.9, 2, 0)
	check(snap.distance_to(mid + Vector2(-2, 0)) < 0.001, "quer: auf die Kante −X (%s)" % str(snap - mid))
	snap = g.snap_wall("palisade", mid.x + 0.7, mid.y + 2.6, 2, 0)
	check(snap.distance_to(mid + Vector2(0, 2)) > 0.5, "nicht parallel: kein Einrasten")
	snap = g.snap_wall("palisade", mid.x + 0.7, mid.y + 2.6, 0, 1)
	check(snap.distance_to(mid + Vector2(0, 2)) > 0.5, "an fremden Platten rastet nichts")
	snap = g.snap_wall("palisade", mid.x + 0.7, mid.y + 2.0 + 0.6, 0)
	check(snap.distance_to(mid + Vector2(0, 2)) > 0.5, "ohne Spieler (alte Aufrufe) wie bisher")
	# Gezogene Linie ab der Kante: Abschnitt für Abschnitt im Raster.
	var line: Array = g.wall_line("palisade", mid + Vector2(-2.3, 2.4), mid + Vector2(10.0, 2.4), 0)
	check(line.size() >= 2 and Vector2(line[0].x, line[0].z).distance_to(mid + Vector2(0, 2)) < 0.001, "Linie beginnt auf der Kante")
	# Die Mauer auf der Kante lässt die Platte liegen.
	var at := mid + Vector2(0, 2)
	var why := g.why_not_place(0, "palisade", at.x, at.y, true, 0)
	if why == "":
		check(g.cmd(0, "build", ["palisade", at.x, at.y, 0]), "Mauer auf der Kante gesetzt")
		check(g.paths.has(c), "die Platte bleibt unter der Mauer liegen")
	else:
		check(false, "Mauer auf der Kante setzbar (%s)" % why)
	# Ein Haus mitten auf der Platte: Die Platte bleibt als Boden darunter (Belag, Mattis 25.12.2026).
	var c2 := _free_cell(g, "platte_kies", {c: true, c + Vector2i(0, 1): true})
	check(g.cmd(0, "path", ["platte_kies", c2.x, c2.y]), "Kies gelegt")
	var m2 := g.path_mid(c2)
	if g.why_not_place(0, "acker", m2.x, m2.y) == "":
		g.cmd(0, "build", ["acker", m2.x, m2.y, 0])
		check(g.paths.has(c2), "unter dem Haus bleibt die Platte liegen")
	# Stand: Platten kommen mit.
	var g2 := DGame.new()
	check(g2.from_dict(_staged, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand lädt")
	eq(str(g2.paths.get(c, {}).get("art", "")), "platte_kopfstein", "Platte im Stand")
	eq(g2.checksum(), g.checksum(), "gleiche Prüfsumme")


## Schmuck und gelegte Wege schließen sich aus (Mattis 25.12.2026: Fässer mitten auf dem Weg): nicht mitten auf eine
## Wegkachel, am Rand (WAY_EDGE) schon; kein Weg unter stehenden Schmuck; Tore gehören quer auf den Weg.
func _test_way_decor() -> void:
	var g := _new(1, 7)
	g.players[0].res = [99, 99, 99, 99, 99]
	var c := _free_cell(g, "pfad")
	check(c.x < 900, "freie Wegzelle")
	check(g.cmd(0, "path", ["pfad", c.x, c.y]), "Pfad gelegt")
	var m := g.path_mid(c)
	var fb := g._decor_body("faesser")
	check(g._in_way(m, fb), "Fässer mitten auf dem Weg: auf dem Weg")
	eq(g.why_not_decor(0, "faesser", m.x, m.y, 0), "blocked", "Fässer nicht mitten auf den Pfad")
	var lb := g._decor_body("laterne")
	var edge := m + Vector2(DGame.PATH_CELL * 0.5 - DGame.WAY_EDGE + lb + 0.05, 0)
	check(not g._in_way(edge, lb), "Laterne am Rand: neben dem Weg")
	check(not g._in_way(m + Vector2(0, DGame.PATH_CELL * 0.5), 0.3), "Zaun entlang der Kante: neben dem Weg")
	check(bool(g.decor_spec("zauntor").get("way", false)), "ein Tor gehört auf den Weg")
	# Kein Weg unter Schmuck.
	var c2 := _free_cell(g, "pfad", {c: true})
	var m2 := g.path_mid(c2)
	g.decor.append({"id": 950, "type": "faesser", "p": 0, "x": m2.x + 0.4, "z": m2.y, "rot": 0, "gift": true})
	eq(g.why_not(0, "path", ["pfad", c2.x, c2.y]), "blocked", "kein Pfad unter die Fässer")
	g.decor = g.decor.filter(func(d): return int(d.id) != 950)
	g.decor.append({"id": 951, "type": "zauntor", "p": 0, "x": m2.x, "z": m2.y, "rot": 2, "gift": false})
	check(g.why_not(0, "path", ["pfad", c2.x, c2.y]) != "blocked", "unter ein Tor geht der Weg")


## Figuren nehmen den Weg nur bei kleinem Umweg: liegt die Wegkachel nah an der Strecke, steuern sie sie an; liegt
## sie weit ab, gehen sie direkt; ohne Wege direkt. Gleiche Lage, gleiches Ziel.
func _test_way_pull() -> void:
	var g := _new(1, 7)
	var at := Vector2(0.0, 0.0)
	var to := Vector2(40.0, 0.0)
	eq(g._way_aim(at, to), to, "ohne Wege direkt")
	# Eine Kachel knapp neben der Strecke: angesteuert.
	var near := g.path_cell(4.5, 1.0)
	g.paths[near] = {"art": "pflaster", "p": 0}
	check(g._way_aim(at, to).distance_to(g.path_mid(near)) < 0.01, "Weg knapp neben der Strecke: die Figur nimmt ihn")
	g.paths.erase(near)
	# Weit ab (6 m quer bei kurzer Strecke): kein Umweg.
	var far := g.path_cell(2.0, 6.5)
	g.paths[far] = {"art": "pflaster", "p": 0}
	eq(g._way_aim(at, Vector2(10.0, 0.0)), Vector2(10.0, 0.0), "Weg weit ab: die Figur geht direkt")
	# Hinter der Figur: nicht zurück.
	g.paths.erase(far)
	var back := g.path_cell(-4.5, 0.5)
	g.paths[back] = {"art": "pflaster", "p": 0}
	eq(g._way_aim(at, to), to, "Weg hinter der Figur: nicht zurück")
	check(DGame.WAY_DETOUR <= 0.25 and DGame.WAY_PULL > 0.7, "Augenmaß: kleiner Umweg, mäßiger Zug")


## Belag als Bodenschicht (Mattis 25.12.2026): Pflaster liegt unter Häusern und Schmuck, erst Haus dann Pflaster und
## umgekehrt; Schmuck darf auf Pflaster, nicht auf den Pfad. Boden an der Mauer rastet bündig an eine Mauer, auf die
## Seite des Zeigers; die Eckplatte unter ein Mauerende.
func _test_floor() -> void:
	var g := _new(1, 7)
	g.players[0].res = [99, 99, 99, 99, 99]
	check(g.is_floor("pflaster") and g.is_floor("platte_kies") and g.is_floor("mauer_wehrgang"), "Pflaster, Platten, Mauerboden sind Belag")
	check(not g.is_floor("pfad"), "der Pfad ist kein Belag")
	# Erst das Haus, dann Pflaster darunter.
	var at := _spot(g, 0, "huette")
	check(g.cmd(0, "build", ["huette", at.x, at.y, 0]), "Hütte gesetzt")
	var c := g.path_cell(at.x, at.y)
	eq(g.why_not(0, "path", ["pflaster", c.x, c.y]), "", "Pflaster unter das stehende Haus")
	eq(g.why_not(0, "path", ["pfad", c.x, c.y]), "blocked", "einen Pfad nicht")
	check(g.cmd(0, "path", ["pflaster", c.x, c.y]), "Pflaster gelegt")
	# Erst Pflaster, dann das Haus: Das Pflaster bleibt.
	var c2 := _free_cell(g, "pflaster", {c: true})
	check(g.cmd(0, "path", ["pflaster", c2.x, c2.y]), "Pflaster vorher gelegt")
	var m2 := g.path_mid(c2)
	if g.why_not_place(0, "huette", m2.x, m2.y) == "":
		check(g.cmd(0, "build", ["huette", m2.x, m2.y, 0]), "Hütte aufs Pflaster")
		check(g.paths.has(c2), "das Pflaster bleibt unter der Hütte")
	# Schmuck auf Pflaster ja.
	var c3 := _free_cell(g, "pflaster", {c: true, c2: true})
	check(g.cmd(0, "path", ["pflaster", c3.x, c3.y]), "Platz gepflastert")
	var m3 := g.path_mid(c3)
	eq(g.why_not_decor(0, "faesser", m3.x, m3.y, 0), "", "Fässer auf dem Pflaster")
	# Boden an der Mauer.
	var w := _spot(g, 0, "palisade")
	check(g.cmd(0, "build", ["palisade", w.x, w.y, 0]), "Mauer gesetzt")
	var along: Vector2 = DGame.DIRS[0]
	var n := Vector2(-along.y, along.x)
	var sn: Dictionary = g.wallpiece_snap("mauer_bordkante", w.x + 0.6, w.y + n.y * 1.2, 3, 0)
	check(Vector2(sn.x, sn.z).distance_to(w + n * 0.5) < 0.01, "Bordkante bündig an der Mauer, Seite des Zeigers")
	eq(int(sn.rot), 0, "läuft entlang der Mauer")
	var so: Dictionary = g.wallpiece_snap("mauer_bordkante", w.x, w.y - n.y * 1.2, 3, 0)
	check(Vector2(so.x, so.z).distance_to(w - n * 0.5) < 0.01, "andere Seite: gespiegelt")
	eq(int(so.rot), 4, "andere Seite: gedreht")
	var sw: Dictionary = g.wallpiece_snap("mauer_wehrgang", w.x, w.y + 2.0, 0, 0)
	check(Vector2(sw.x, sw.z).distance_to(w + n * 1.0) < 0.01, "Wehrgang (2 tief) liegt neben der Mauer")
	var ss: Dictionary = g.wallpiece_snap("mauer_sockel", w.x + 0.3, w.y + 0.5, 0, 0)
	check(Vector2(ss.x, ss.z).distance_to(w) < 0.01, "Sockel mittig unter der Mauer")
	var ends: Array = g.wall_ends("palisade", w.x, w.y, 0)
	var se: Dictionary = g.wallpiece_snap("mauer_eckplatte", ends[1].x + 0.4, ends[1].y + 0.3, 0, 0)
	check(Vector2(se.x, se.z).distance_to(ends[1]) < 0.01, "Eckplatte unter dem Mauerende")
	var far: Dictionary = g.wallpiece_snap("mauer_bordkante", w.x + 9.0, w.y + 9.0, 2, 0)
	check(Vector2(far.x, far.z).distance_to(w + Vector2(9, 9)) < 0.01 and int(far.rot) == 2, "fern der Mauer: kein Einrasten")
	eq(g.why_not_decor(0, "mauer_bordkante", float(sn.x), float(sn.z), int(sn.rot)), "", "Bordkante setzbar, direkt an der Mauer")
	eq(g.why_not_decor(0, "mauer_sockel", float(ss.x), float(ss.z), int(ss.rot)), "stufe", "Sockel erst ab Rathaus Stufe 2")
	check(g.cmd(0, "decor", ["mauer_bordkante", float(sn.x), float(sn.z), int(sn.rot)]), "Bordkante gelegt")
	var g2 := DGame.new()
	check(g2.from_dict(_cfg, JSON.parse_string(JSON.stringify(g.to_dict()))), "Stand lädt")
	eq(g2.checksum(), g.checksum(), "gleiche Prüfsumme mit Belag")

## Inhalt der Gebäude-Bibliothek (Kern 6): Jede Art, die nicht nur ein Aussehen ist (Ausbau der Hütte, Wahrzeichen je
## Volk), ist baubar – mit fairem Preis, Rathaus-Stufe 1 bis 5, Zweck und Platz im Bau-Panel. Jede Stufe schaltet etwas
## frei, keine ist überladen; späte Stufen sind teurer. Die Wirkungen nutzen nur vorhandene Regeln und greifen.
func _test_content() -> void:
	var Gebaeude = load("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
	var looks: Array = ["wohnhaus_mittel", "wohnhaus_gross"]
	var menu: Array = []
	for k in _staged.build_menu:
		for t in _staged.build_menu[k]:
			check(not menu.has(t), "%s nur einmal im Bau-Panel" % t)
			menu.append(t)
	for t in Gebaeude.ARTEN:
		if not (str(t) in looks or str(t).begins_with("wahrzeichen_")):
			check(_staged.buildings.has(str(t)), "%s aus der Bibliothek ist baubar" % t)
	var per := {}
	var spend := {}
	var known := ["work", "wood", "brick", "ore", "grain", "wool", "stone", "heal", "craft", "drill", "moral", "trade"]
	for t in _staged.buildings:
		if str(t) == "dorfplatz":
			continue
		var b: Dictionary = _staged.buildings[t]
		var st := int(b.get("stufe", 0))
		check(st >= 1 and st <= DGame.MAX_HALL, "%s: Rathaus-Stufe 1 bis 5 (%d)" % [t, st])
		check(str(b.get("info", "")) != "", "%s hat einen Zweck" % t)
		check(menu.has(t), "%s steht im Bau-Panel" % t)
		check(Gebaeude.ARTEN.has(str(t)), "%s hat ein Modell" % t)
		if Gebaeude.ARTEN.has(str(t)):
			check(absf(float(b.radius) - Gebaeude.radius(str(t))) < 0.05, "%s: Platz wie das Modell" % t)
		var total := 0
		for v in Res.from_dict(b.cost):
			total += int(v)
		# Rahmen mit dem Kostenfaktor (cost_scale); das Wahrzeichen ist das eine große Bauwerk.
		var dear := float(_staged.get("cost_scale", 1.0))
		check(total >= 3 and (total <= ceili(50 * dear) or str(t) == "wahrzeichen"), "%s kostet fair (%d)" % [t, total])
		check(int(b.get("work", 0)) > 0, "%s braucht Bauzeit" % t)
		for k in (b.get("boost", {}) as Dictionary):
			check(known.has(str(k)), "%s: Wirkung „%s“ kennt das Spiel" % [t, k])
		per[st] = int(per.get(st, 0)) + 1
		spend[st] = int(spend.get(st, 0)) + total
	for st in range(1, DGame.MAX_HALL + 1):
		var n := int(per.get(st, 0))
		check(n >= 4 and n <= 15, "Stufe %d schaltet %d Gebäude frei (4 bis 15)" % [st, n])
	for st in range(2, DGame.MAX_HALL + 1):
		check(float(spend[st]) / per[st] >= float(spend[st - 1]) / per[st - 1] * 0.9, "Stufe %d im Schnitt nicht billiger als Stufe %d" % [st, st - 1])
	# Wirkungen im Spiel (fertig hingestellt; Bauzeit prüfen andere Tests).
	var g := _new()
	var s: Vector2 = g.players[0].start
	var tree: Dictionary = _cfg.nodes.tree
	var near := s + Vector2(9.0, 0.0)
	var t0 := g.work_ticks(0, tree, near)
	var beds0 := g.beds(0)
	var def0 := g.defense(0)
	for t in ["saegewerk", "bauernkate", "zeughaus", "speicherhaus", "gildenhalle", "zunfthaus", "schildmacherei"]:
		var at := _spot(g, 0, t)
		g.players[0].res = [99, 99, 99, 99, 99]
		check(g.cmd(0, "build", [t, at.x, at.y, 0]), "%s gesetzt" % t)
		var b: Dictionary = g.buildings[g.buildings.size() - 1]
		b.done = true
		b.work = 0
		if t == "saegewerk":
			near = Vector2(b.x, b.z) + Vector2(6.0, 0.0)
			t0 = g.work_ticks(0, tree, Vector2(b.x, b.z) + Vector2(60.0, 0.0))
	check(g.work_ticks(0, tree, near) < t0, "Sägewerk: Holzfällen in der Nähe schneller")
	eq(g.beds(0), beds0 + 2, "Bauernkate: 2 Betten")
	check(g.defense(0) >= def0 + 35, "Zeughaus stärkt die Abwehr")
	check(g.safe_res(0).has(Res.ORE), "Speicherhaus: Erz sicher")
	check(g.speed_of(0, "craft") <= 0.6 and g.speed_of(0, "drill") <= 0.6, "Gildenhalle: schneller schmieden und ausbilden")
	eq(int(g.bonus_of(0, "trade")), 2, "Zunfthaus: 2 Waren mehr je Handel")
	var shield: Dictionary = g.buildings.filter(func(b): return str(b.type) == "schildmacherei")[0]
	check(g.crafts(shield), "Schildmacherei fertigt Waffen")
	# Schmuck: Jedes Teil der Dekor-Bibliothek steht im Spiel (ohne Brücke: Es gibt kein Wasser zu überqueren), mit
	# Stufe 1 bis 5 und genau einem Reiter der Schmucktafel.
	var Dekor = load("res://scripts/aufbau/inhalt/dekor/dekor.gd")
	var tabbed: Array = []
	for k in _staged.decor_tabs:
		for t in _staged.decor_tabs[k]:
			check(not tabbed.has(t), "%s nur in einem Reiter" % t)
			tabbed.append(t)
	for t in Dekor.ARTEN:
		var n := str(t)
		if n == "bruecke" or n.begins_with("pfad_") or n.begins_with("pflaster_") or n.begins_with("lager_") or n.begins_with("deko_"):
			continue
		check(_staged.decor.has(n), "Schmuck %s ist baubar" % n)
	for t in _staged.decor:
		check(tabbed.has(t), "%s steht in einem Reiter" % t)
		check((_staged.decor_order as Array).has(t), "%s steht in decor_order" % t)
		var st := int((_staged.decor[t] as Dictionary).get("stufe", 1))
		check(st >= 1 and st <= DGame.MAX_HALL, "%s: Stufe 1 bis 5" % t)
		if Dekor.ARTEN.has(str(t)) and float(Dekor.laenge(str(t))) > 0.0 and not bool((_staged.decor[t] as Dictionary).get("path", false)):
			eq(float((_staged.decor[t] as Dictionary).get("len", 0.0)), float(Dekor.laenge(str(t))), "%s: Abschnitt so lang wie das Modell" % t)


## Karten (Kern 6): Karten sind Daten (data/dorf_karten.json). Die Lichtung ist die Welt wie immer (dieselben Regeln,
## dieselbe Prüfsumme), gleiche Karte und gleicher Seed geben dieselbe Welt, jede Karte hält ihre Größe und Startplätze.
func _map_game(name: String, players := 2, seed_value := 7) -> DGame:
	var g := DGame.new()
	g.setup(_cfg, ["bergvolk", "handelsliga", "waldlaeufer", "seefahrerbund"].slice(0, players), seed_value, "aus", "frei", 0,
		"raeuber", false, name)
	return g


func _world_sig(g: DGame) -> String:
	var d := g.to_dict()
	return JSON.stringify([d.patches, d.nodes, d.players, g._h.size(), g.height(10.0, -20.0), g.height(-40.0, 33.0)])


func _test_maps() -> void:
	var all: Dictionary = DGame.maps()
	eq(all.reihe, ["lichtung", "weite", "klein", "seen", "insel", "kornland", "bergland", "urwald", "brett"], "neun Karten in fester Reihenfolge")
	for k in all.reihe:
		check(str((all.karten[k] as Dictionary).get("name", "")) != "", "%s hat einen Namen" % k)
	check(DGame.with_map(_cfg, "lichtung") == _cfg, "Lichtung: Regeln unverändert")
	check(is_same(DGame.with_map(_cfg, "gibtsnicht"), _cfg), "unbekannte Karte: Regeln unverändert")
	eq(float(_cfg.map.size), 250.0, "dorf.json bleibt unberührt")
	# Ohne Kartenwahl (wie das Training) dieselbe Welt und Prüfsumme wie mit „lichtung“.
	var plain := _new(3)
	var lich := _map_game("lichtung", 3)
	eq(plain.karte, "lichtung", "Standard: Lichtung")
	eq(_world_sig(plain), _world_sig(lich), "Lichtung = Welt ohne Kartenwahl")
	eq(plain.checksum(), lich.checksum(), "Lichtung: gleiche Prüfsumme")
	for k in all.reihe:
		for n in [2, 4]:
			var a := _map_game(k, n, 11)
			var b := _map_game(k, n, 11)
			eq(_world_sig(a), _world_sig(b), "%s, %d Dörfer: gleiche Karte + Seed = gleiche Welt" % [k, n])
			eq(a.checksum(), b.checksum(), "%s, %d Dörfer: gleiche Prüfsumme" % [k, n])
			var c := _map_game(k, n, 12)
			check(_world_sig(a) != _world_sig(c), "%s: anderer Seed, andere Welt" % k)
			var want := float(DGame.with_map(_cfg, k).map.size) * 0.5
			eq(a.play_r, want, "%s: Größe aus der Karte" % k)
			var ring := float(DGame.with_map(_cfg, k).map.start_ring)
			var out := 0
			for nd in a.nodes:
				# Bäume stehen auch im Randwald, alle anderen Quellen im Spielland; nichts jenseits des Weltrands.
				var lim := a.half if str(nd.kind) == "tree" else a.play_r
				if absf(float(nd.x)) > lim or absf(float(nd.z)) > lim:
					out += 1
			eq(out, 0, "%s, %d Dörfer: alle Quellen im Land" % [k, n])
			for pl in a.players:
				if a._hex_r <= 0.0:
					check(absf((pl.start as Vector2).length() - ring) < 0.01, "%s: Dorf auf dem Startring" % k)
				check(not a.in_pond(pl.start.x, pl.start.y, 4.0), "%s: kein Dorf im Teich" % k)
				# Jedes Dorf hat alle Quellen in Laufweite (wie auf der Lichtung).
				var kinds := {}
				for nd in a.nodes:
					# Auf dem Brett liegt die nächste Wabe einer Art bis zu gut zwei Waben weit (wie im Brettspiel).
					if (pl.start as Vector2).distance_to(Vector2(nd.x, nd.z)) < (80.0 if a._hex_r > 0.0 else 60.0):
						kinds[str(nd.kind)] = true
				for kind in ["tree", "rock", "clay", "grain", "schaf"]:
					check(kinds.has(kind), "%s, %d Dörfer: %s in Laufweite" % [k, n, kind])
	var big := _map_game("weite", 4)
	var small := _map_game("klein", 2)
	check(big.play_r > lich.play_r and small.play_r < lich.play_r, "Weites Land größer, Kleine Lichtung kleiner")
	check(big.checksum() != _map_game("lichtung", 4).checksum(), "die Karte zählt in der Prüfsumme")


## Spielstand und Online: Die Karte steht im Stand; alte Stände (ohne Karte) sind die Lichtung, eine unbekannte Karte
## fällt auf die Lichtung zurück, statt den Stand abzulehnen.
## K4 (Kern 6): Kornland hat mehr Kornaue und Heide, Bergland mehr Felsland und Hügel, Tiefer Wald mehr Bäume und
## weniger Wiese als die Lichtung; jede Karte für 2 und 4 Dörfer spielbar (Dorf erreichbar, Quellen im Land).
func _test_map_kinds() -> void:
	var count := func(g: DGame, kinds: Array) -> int:
		return g.patches.filter(func(pt): return str(pt.kind) in kinds).size()
	for n in [2, 4]:
		var lich := _map_game("lichtung", n, 11)
		var korn := _map_game("kornland", n, 11)
		var berg := _map_game("bergland", n, 11)
		var wald := _map_game("urwald", n, 11)
		check(count.call(korn, ["korn", "heide"]) > count.call(lich, ["korn", "heide"]) + 4, "%d: Kornland mit mehr Kornaue und Heide (%d gegen %d)" % [n, count.call(korn, ["korn", "heide"]), count.call(lich, ["korn", "heide"])])
		eq(count.call(korn, ["fels"]), n, "%d: Kornland: Felsland nur am Dorf" % n)
		check(count.call(berg, ["fels"]) > count.call(lich, ["fels"]) + 3, "%d: Bergland mit mehr Felsland" % n)
		eq(count.call(berg, ["huegel"]), 10, "%d: Bergland mit zehn Hügeln" % n)
		var trees := func(g: DGame) -> int:
			return g.nodes.filter(func(nd): return str(nd.kind) == "tree").size()
		check(trees.call(wald) > trees.call(lich) * 1.3, "%d: Tiefer Wald dichter (%d gegen %d Bäume)" % [n, trees.call(wald), trees.call(lich)])
		check(count.call(wald, ["wiese"]) < count.call(lich, ["wiese"]), "%d: Tiefer Wald mit weniger Wiesen" % n)
		for g in [korn, berg, wald]:
			eq(g.players.size(), n, "%s: alle Dörfer gesetzt" % g.karte)
			for p in n:
				for r in [Res.WOOD, Res.BRICK, Res.GRAIN]:
					var kind: String = {Res.WOOD: "tree", Res.BRICK: "clay", Res.GRAIN: "grain"}[r]
					var near: int = g.nodes.filter(func(nd): return str(nd.kind) == kind and Vector2(nd.x, nd.z).distance_to(g.players[p].start) < 60.0).size()
					check(near > 0, "%s, Dorf %d: %s in Laufweite" % [g.karte, p, kind])


## Online-Chat (Kern 6): säubern, Drossel, Host verteilt an alle, Gast schickt nur Wünsche; die Leitung prüft die
## Form; nichts davon berührt das Spiel (Mitschrift, Prüfsumme).
func _test_chat() -> void:
	eq(NetChat.clean("  Hallo\n\tWelt  "), "Hallo Welt", "Leerraum zusammengefasst")
	eq(NetChat.clean("a\u0007b\u200Bc"), "a b c", "Steuerzeichen raus")
	eq(NetChat.clean("x".repeat(500)).length(), NetChat.MAX_LEN, "gekürzt")
	eq(NetChat.clean("   "), "", "nur Leerraum: nichts")
	eq(NetChat.clean(42), "", "kein Text: nichts")
	var now := {"t": 100000}
	var h := FakeHost.new()
	var hc := NetChat.new(h, null, 0)
	hc.clock = func() -> int: return int(now.t)
	var g := _new(2)
	g.journal = []
	var sum0 := g.checksum()
	check(hc.say("Hallo"), "Host schreibt")
	eq(h.out.size(), 1, "an alle verteilt")
	eq(h.out[0], {"t": "chat", "p": 0, "m": "Hallo"}, "mit Platz und Text")
	eq(hc.lines.size(), 1, "im eigenen Protokoll")
	check(not hc.say("gleich nochmal"), "zu schnell: gedrosselt")
	now.t += NetChat.GAP_MS
	check(hc.say("zwei"), "nach der Pause wieder")
	# Gast über die Leitung: gleiche Drossel je Platz, eigene Zeiten je Platz.
	for k in NetChat.BURST + 2:
		h.remote_chat.emit(5, 1, "Zeile %d" % k)
		now.t += NetChat.GAP_MS
	eq(hc.lines.filter(func(l): return int(l.p) == 1).size(), NetChat.BURST, "höchstens BURST je Fenster")
	h.remote_chat.emit(5, 1, "")
	check(hc.dropped >= 3, "Leeres und Gedrosseltes verworfen")
	now.t += NetChat.WINDOW_MS
	h.remote_chat.emit(5, 1, "wieder da")
	eq(str(hc.lines[-1].m), "wieder da", "nach dem Fenster wieder")
	eq(int(h.out[-1].p), 1, "der Host gibt den Platz des Gastes an")
	# Gast: schickt nur, zeigt erst, was der Host verteilt.
	var c := FakeClient.new()
	var gc := NetChat.new(null, c, 1)
	gc.clock = func() -> int: return int(now.t)
	check(gc.say("Hi Host"), "Gast schickt")
	eq(c.out, ["Hi Host"], "an den Host")
	eq(gc.lines.size(), 0, "noch nicht im Protokoll")
	c.chat.emit(1, "Hi Host")
	eq(gc.lines.size(), 1, "erst das Echo des Hosts")
	for k in NetChat.LOG_MAX + 5:
		c.chat.emit(0, "z%d" % k)
	eq(gc.lines.size(), NetChat.LOG_MAX, "Protokoll begrenzt")
	# Leitung: Form der Gast-Nachricht.
	eq(NetProto.check_client({"t": "chat", "m": "Hallo"}), "", "Chat ist eine erlaubte Nachricht")
	check(NetProto.check_client({"t": "chat", "m": "x".repeat(NetProto.MAX_CHAT + 1)}) != "", "zu lang: Trennung")
	check(NetProto.check_client({"t": "chat", "m": ""}) != "", "leer: Trennung")
	check(NetProto.check_client({"t": "chat", "m": 5}) != "", "kein Text: Trennung")
	check(NetProto.check_client({"t": "chat", "m": "a", "p": 3}) != "", "kein fremder Platz vom Gast")
	# Das Spiel bleibt unberührt.
	eq(g.checksum(), sum0, "Prüfsumme unverändert")
	eq(g.journal.size(), 0, "nichts in der Mitschrift")
	hc.close()
	gc.close()
	check(not h.remote_chat.is_connected(hc._on_guest_chat), "abgemeldet")


func _test_map_save() -> void:
	var g := _map_game("klein", 3)
	for k in 200:
		g.step()
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	eq(str(d.karte), "klein", "Karte im Stand")
	var h := DGame.new()
	check(h.from_dict(_cfg, d), "Stand mit Karte lädt")
	eq(h.karte, "klein", "Karte zurück")
	eq(h.play_r, g.play_r, "Größe zurück")
	eq(h.height(20.0, -30.0), g.height(20.0, -30.0), "Gelände zurück")
	eq(h.checksum(), g.checksum(), "gleiche Prüfsumme nach dem Laden")
	var old: Dictionary = JSON.parse_string(JSON.stringify(_new(2).to_dict()))
	old.erase("karte")
	var o := DGame.new()
	check(o.from_dict(_cfg, old), "alter Stand ohne Karte lädt")
	eq(o.karte, "lichtung", "alter Stand: Lichtung")
	check(not o.load_skipped.has("karte"), "nichts übersprungen")
	d.karte = "kommtnoch"
	var u := DGame.new()
	check(u.from_dict(_cfg, d), "unbekannte Karte: Stand lädt trotzdem")
	eq(u.karte, "lichtung", "unbekannte Karte: Lichtung")
	eq(int(u.load_skipped.get("karte", 0)), 1, "unbekannte Karte gemeldet")
	# Online: Der Gast baut die Karte aus dem Anfangsstand des Hosts nach und rechnet dieselbe Prüfsumme.
	var NetDorf = load("res://scripts/net/net_dorf.gd")
	var NetProto = load("res://scripts/net/net_proto.gd")
	var host := _map_game("weite", 3)
	var kit = NetDorf.new(host)
	var guest = NetDorf.mirror_from(_wire(NetProto, NetDorf.full_of(host)))[0]
	if check(guest != null, "Gast aus dem Anfangsstand"):
		eq(guest.karte, "weite", "Gast: Karte des Hosts")
		eq(guest.play_r, host.play_r, "Gast: Größe des Hosts")
		for k in 420:
			host.step()
			if k % 7 == 6:
				guest.apply_state(_wire(NetProto, kit.state_for(kit.snap(), 0, true)))
				while guest.play_next():
					pass
		check(not guest.desync and guest.checked > 5, "Gast rechnet dieselbe Prüfsumme (%d)" % guest.checked)
	var bad: Dictionary = JSON.parse_string(JSON.stringify(host.to_dict()))
	bad.karte = 5
	check(not NetDorf.state_ok(_cfg, bad), "Karte ohne Text abgelehnt")


## Computer auf jeder Karte: zwei Dörfer bauen fünf Minuten, ohne zu stocken.
func _test_map_bots() -> void:
	var DBot = load("res://scripts/dorf/d_bot.gd")
	for k in DGame.maps().reihe:
		var g := _map_game(str(k), 2, 5)
		var bots := [DBot.new(g, 0, "hard", {}), DBot.new(g, 1, "medium", {})]
		var start := [g.pop(0), g.pop(1)]
		for t in 5 * 60 * DGame.TICKS_PER_SECOND:
			g.step()
			for b in bots:
				b.tick()
		var built := [0, 0]
		for b in g.buildings:
			if bool(b.done) and int(b.p) >= 0:
				built[int(b.p)] += 1
		for p in 2:
			check(g.pop(p) > int(start[p]) and built[p] >= 5, "%s: Dorf %d wächst (%d Bewohner, %d Gebäude)" % [k, p, g.pop(p), built[p]])


## Wasser (Kern 6, K2): Seen sind große Teiche, die Insel hat Meer rundum. Wasser ist nicht bebaubar, trägt keine
## Quellen, und Figuren gleiten am Ufer entlang (wie an Mauern) statt hineinzulaufen. Die Lichtung hat beides nicht.
func _test_water() -> void:
	var lich := _map_game("lichtung", 4)
	eq(lich._coast, 0.0, "Lichtung ohne Küste")
	check(not lich.patches.any(func(pt): return str(pt.kind) == "teich" and float(pt.r) > 7.0), "Lichtung ohne Seen")
	var seen := _map_game("seen", 4)
	var lakes: Array = seen.patches.filter(func(pt): return str(pt.kind) == "teich" and float(pt.r) >= 11.0)
	check(lakes.size() >= 4, "Seenland: große Seen (%d)" % lakes.size())
	for pt in lakes:
		var mid := Vector2(pt.x, pt.z)
		check(seen.in_pond(mid.x, mid.y), "Seemitte ist Wasser")
		check(seen.why_not_place(0, "huette", mid.x, mid.y, false) != "", "im See kein Bauplatz")
		# Der Spiegel steht unter dem Ufer und deutlich über dem Grund (das Wasser ist von oben zu sehen).
		var w := seen.lake_level(pt)
		if check(not is_nan(w), "See hat einen Spiegel"):
			check(seen.height(mid.x, mid.y) < w - 0.5, "Grund unter dem Spiegel")
			var dry := 0
			for a in 12:
				var o: Vector2 = mid + Vector2.from_angle(TAU * a / 12.0) * float(pt.r) * 1.08
				if seen.height(o.x, o.y) >= w:
					dry += 1
			eq(dry, 12, "Ufer rundum über dem Spiegel")
	for pt in lich.patches:
		check(is_nan(lich.lake_level(pt)), "Lichtung: Teiche bleiben Mulden")
	var isle := _map_game("insel", 4)
	check(isle._coast > 0.0, "Insel mit Küste")
	var sea_pts := 0
	for k in 32:
		var far := Vector2.from_angle(TAU * k / 32.0) * (isle.play_r + 10.0)
		if isle.at_sea(far.x, far.y) and isle.in_pond(far.x, far.y):
			sea_pts += 1
		check(isle.height(far.x, far.y) < DGame.SEA_LEVEL, "draußen liegt der Grund unter dem Meer")
		var shore := Vector2.from_angle(TAU * k / 32.0) * (isle.coast_at(far.x, far.y) - 12.0)
		check(isle.height(shore.x, shore.y) > DGame.SEA_LEVEL, "das Land liegt über dem Meer")
	eq(sea_pts, 32, "rings um die Insel Meer")
	for nd in isle.nodes:
		if isle.at_sea(float(nd.x), float(nd.z), 0.5):
			check(false, "Quelle im Meer (%s bei %.0f, %.0f)" % [nd.kind, nd.x, nd.z])
			break
	for pl in isle.players:
		check(isle.coast_at(pl.start.x, pl.start.y) - (pl.start as Vector2).length() > 30.0, "Dorf weit genug vom Strand")
	var out := Vector2(isle.play_r + 5.0, 0.0)
	check(isle.why_not_place(0, "huette", out.x - 20.0, 0.0, false) != "" or not isle.at_sea(out.x - 20.0, 0.0), "im Meer kein Bauplatz")
	# Eine Figur, die ins Meer will, bleibt am Strand und läuft daran entlang.
	var isl: Dictionary = (isle.islanders[0] as Dictionary).duplicate()
	isl.task = "idle"
	var wet := false
	var moved := 0.0
	var last := Vector2(isl.x, isl.z)
	for k in 2500:
		isle._move(isl, Vector2(isle.play_r * 1.4, isle.play_r * 0.3), -1)
		var now := Vector2(isl.x, isl.z)
		if isle.at_sea(now.x, now.y):
			wet = true
		moved += now.distance_to(last)
		last = now
	check(not wet, "Figur nie im Meer")
	check(isle.coast_at(last.x, last.y) - last.length() < 2.0, "Figur steht am Strand (%.1f m)" % (isle.coast_at(last.x, last.y) - last.length()))
	# Determinismus: gleiche Insel, gleicher Strand.
	eq(_map_game("insel", 4).coast_at(13.0, -40.0), isle.coast_at(13.0, -40.0), "gleiche Küste aus gleichem Seed")
	check(_map_game("insel", 4, 8).coast_at(13.0, -40.0) != isle.coast_at(13.0, -40.0), "anderer Seed, andere Küste")


## Klassisches Brett (Kern 6, K3): 19 Waben in Reihen 3-4-5-4-3, Landschaften wie im Brettspiel (4 Wald, 4 Heide,
## 4 Korn, 3 Lehm, 3 Fels), in der Mitte Wiese statt Wüste, Meer rundum; Dörfer an Ecken von drei Waben.
func _test_board() -> void:
	var g := _map_game("brett", 4)
	eq(g._hexes.size(), 19, "19 Waben")
	var rows := {}
	var kinds := {}
	for h in g._hexes:
		rows[int(h.r)] = int(rows.get(int(h.r), 0)) + 1
		kinds[str(h.kind)] = int(kinds.get(str(h.kind), 0)) + 1
	eq([rows[-2], rows[-1], rows[0], rows[1], rows[2]], [3, 4, 5, 4, 3], "Reihen 3-4-5-4-3")
	eq(kinds, {"wald": 4, "heide": 4, "korn": 4, "lehm": 3, "fels": 3, "wiese": 1}, "Landschaften wie im Brettspiel")
	eq(str(g._hexes[g.hex_of(0.0, 0.0)].kind), "wiese", "in der Mitte Wiese statt Wüste")
	for i in g._hexes.size():
		var c: Vector2 = g._hexes[i].c
		eq(g.hex_of(c.x, c.y), i, "Wabe %d unter ihrer Mitte" % i)
		check(g.shore(c.x, c.y) > 5.0, "Wabe %d im Land" % i)
		if g._near_start(c) > 30.0:
			eq(g.biome_at(c.x, c.y), str(g._hexes[i].kind), "Landschaft der Wabe %d" % i)
	# Wabenkanten: Kurz vor und hinter der Kante zwischen zwei Waben gelten deren Landschaften (gerade Grenzen).
	var straight := 0
	var tried := 0
	for i in g._hexes.size():
		for j in g._hexes.size():
			var a: Vector2 = g._hexes[i].c
			var b: Vector2 = g._hexes[j].c
			if i < j and a.distance_to(b) < g._hex_r * 1.8 and str(g._hexes[i].kind) != str(g._hexes[j].kind):
				var mid := (a + b) * 0.5
				var dir := (b - a).normalized()
				if g._near_start(mid) < 40.0:
					continue
				tried += 1
				var pa := mid - dir * 3.0
				var pb := mid + dir * 3.0
				if g.biome_at(pa.x, pa.y) == str(g._hexes[i].kind) and g.biome_at(pb.x, pb.y) == str(g._hexes[j].kind):
					straight += 1
	check(tried > 5 and straight >= tried * 0.85, "Grenzen folgen den Wabenkanten (%d von %d)" % [straight, tried])
	# Meer rundum: außerhalb des Bretts Wasser, Wabenecken am Rand am Strand.
	for k in 24:
		var far := Vector2.from_angle(TAU * k / 24.0) * g._hex_r * 5.0
		check(g.at_sea(far.x, far.y) and g.in_pond(far.x, far.y), "rings um das Brett Meer")
	for pl in g.players:
		var touching := 0
		for h in g._hexes:
			if absf((h.c as Vector2).distance_to(pl.start) - g._hex_r) < 0.5:
				touching += 1
		eq(touching, 3, "Dorf an einer Ecke von drei Waben")
		check(g.shore(pl.start.x, pl.start.y) > 25.0, "Dorf weit genug vom Strand")
	for nd in g.nodes:
		if g.at_sea(float(nd.x), float(nd.z), 0.5):
			check(false, "Quelle im Meer")
			break
	# Gleicher Seed, gleiches Brett; andere Seeds, andere Verteilung; Laden baut dasselbe Brett.
	var same := _map_game("brett", 4)
	eq(JSON.stringify(same._hexes), JSON.stringify(g._hexes), "gleicher Seed, gleiches Brett")
	var other := 0
	for sd in [8, 9, 10]:
		if JSON.stringify(_map_game("brett", 4, sd)._hexes) != JSON.stringify(g._hexes):
			other += 1
	check(other >= 2, "andere Seeds, andere Verteilung (%d von 3)" % other)
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	var h2 := DGame.new()
	check(h2.from_dict(_cfg, d), "Brett lädt")
	eq(JSON.stringify(h2._hexes), JSON.stringify(g._hexes), "geladen: dasselbe Brett")
	eq(h2.checksum(), g.checksum(), "geladen: gleiche Prüfsumme")
	eq(h2.height(10.0, 20.0), g.height(10.0, 20.0), "geladen: gleiches Gelände")


## Beiwerk räumen (Auswahl-System, Kern 6): ["p", x, z] merkt die Stelle im Spielstand; doppelt, im Nebel, außerhalb
## der Karte oder mit falschen Angaben geht es nicht. Ohne Geräumtes bleiben Prüfsumme und Stand wie vorher.
## Feld-Bonus (Kern 6): Acker in der Kornaue, Pferch auf der Heide arbeiten schneller; auf der Wiese nicht; Quellen und
## andere Gebäude nie. Gleiche Lage, gleiche Zahl (nur Daten und Lage).
func _test_field_bonus() -> void:
	var g := _new(1)
	var fb: Dictionary = _cfg.field_bonus
	check(float(fb.f) > 0.0 and float(fb.f) < 1.0, "Faktor in data/dorf.json")
	eq(g.field_biome("acker"), "korn", "Acker gehört in die Kornaue")
	eq(g.field_biome("pferch"), "heide", "Pferch auf die Heide")
	eq(g.field_biome("huette"), "", "Hütte ohne Feld-Bonus")
	var spots := {}
	for pt in g.patches:
		if not spots.has(str(pt.kind)):
			spots[str(pt.kind)] = Vector2(pt.x, pt.z)
	check(spots.has("korn") and spots.has("heide"), "die Karte hat Kornaue und Heide (%s)" % str(spots.keys()))
	var wiese: Vector2 = g.players[0].start + Vector2(4.0, 0.0)
	eq(g.biome_at(wiese.x, wiese.y), "wiese", "am Dorf Wiese")
	var acker: Dictionary = _cfg.buildings.acker
	var plain := g.work_ticks(0, acker, wiese)
	if spots.has("korn"):
		var k: Vector2 = spots.korn
		eq(g.biome_at(k.x, k.y), "korn", "Mitte der Kornaue")
		check(g.work_ticks(0, acker, k) < plain, "Acker in der Kornaue schneller (%d < %d)" % [g.work_ticks(0, acker, k), plain])
		eq(g.work_ticks(0, acker, k), maxi(1, roundi(float(acker.ticks) * float(fb.f))), "genau um den Faktor")
		eq(g.field_bonus_pct("acker", k), 25, "+25 % in der Anzeige")
		eq(g.field_bonus_pct("pferch", k), 0, "Pferch in der Kornaue: kein Bonus")
		eq(g.work_ticks(0, _cfg.nodes.grain, k), g.work_ticks(0, _cfg.nodes.grain, wiese), "Quellen ohne Feld-Bonus")
		eq(_new(1).work_ticks(0, acker, k), g.work_ticks(0, acker, k), "gleiche Karte, gleiche Zahl")
	if spots.has("heide"):
		var h: Vector2 = spots.heide
		check(g.work_ticks(0, _cfg.buildings.pferch, h) < g.work_ticks(0, _cfg.buildings.pferch, wiese), "Pferch auf der Heide schneller")
	eq(g.field_bonus_pct("acker", wiese), 0, "auf der Wiese kein Bonus")


## Lager und Unterhalt (Kern 6, Balance Schritt 1): Lagerplatz aus Grundwert, Dorfplatz-Stufe und Lagerbauten;
## Gesammeltes darüber verdirbt; das Dorf isst Getreide; ohne hungert es und arbeitet langsamer. Stand und Prüfsumme
## ohne Hunger wie bisher.
func _test_stock_cap() -> void:
	var g := _new(1)
	var st: Dictionary = _cfg.stock
	for r in Res.COUNT:
		eq(g.stock_cap(0, r), int(st.base), "Grundwert %s" % Res.KEYS[r])
	var s: Vector2 = g.players[0].start
	g._add_building("lager", 0, s.x + 10.0, s.y, 0, true)
	eq(g.stock_cap(0, Res.WOOD), int(st.base) + int(st.store.lager), "Lager: mehr Platz für alles")
	var ks := g._add_building("kornspeicher", 0, s.x - 10.0, s.y, 0, true)
	eq(g.stock_cap(0, Res.GRAIN), int(st.base) + int(st.store.lager) + int(st.store.kornspeicher), "Kornspeicher: Getreide")
	eq(g.stock_cap(0, Res.WOOD), int(st.base) + int(st.store.lager), "Kornspeicher: kein Holz")
	ks.done = false
	eq(g.stock_cap(0, Res.GRAIN), int(st.base) + int(st.store.lager), "Baustelle zählt nicht")
	ks.done = true
	ks.lvl = 2
	eq(g.stock_cap(0, Res.GRAIN), int(st.base) + int(st.store.lager) + 2 * int(st.store.kornspeicher), "je Stufe mehr")
	var hall: Dictionary = g.buildings[0]
	hall.lvl = 3
	eq(g.stock_cap(0, Res.ORE), int(st.base) + int(st.store.lager) + 2 * int(st.hall), "Dorfplatz je Stufe")
	# Abliefern über den Lagerplatz: Der Rest verdirbt.
	var g2 := _new(1)
	var cap := g2.stock_cap(0, Res.WOOD)
	g2.players[0].res[Res.WOOD] = cap - 2
	var isl: Dictionary = g2.islanders[0]
	var tree := -1
	for i in g2.nodes.size():
		if str(g2.nodes[i].kind) == "tree":
			tree = i
			break
	var h0: Dictionary = g2.buildings[0]
	isl.task = "gather"
	isl.tk = "n"
	isl.t = tree
	isl.st = "back"
	isl.res = Res.WOOD
	isl.n = 4
	isl.x = float(h0.x)
	isl.z = float(h0.z)
	g2._gather(isl)
	eq(int(g2.players[0].res[Res.WOOD]), cap, "voll bis zum Lagerplatz, nicht darüber")
	eq(int(isl.n), 0, "abgeliefert")
	# Unterhalt: Getreide je Bewohner; ohne Getreide Hunger, dann langsamer.
	var g3 := _new(1)
	var sum0 := g3.checksum()
	var every := int(st.upkeep_every)
	var need := g3.upkeep_need(0)
	eq(need, ceili(float(g3.pop(0)) / float(st.upkeep_per)), "Bedarf aus der Zahl der Bewohner")
	check(need > 0, "das Dorf isst")
	g3.players[0].res[Res.GRAIN] = need + 3
	var tree_spec: Dictionary = _cfg.nodes.tree
	var plain := g3.work_ticks(0, tree_spec)
	g3.tick = every - 1
	g3.step()
	eq(int(g3.players[0].res[Res.GRAIN]), 3, "Unterhalt bezahlt")
	check(not g3.hungry(0), "satt")
	check(not g3.to_dict().players[0].has("hg"), "ohne Hunger kein Eintrag im Stand")
	g3.players[0].res[Res.GRAIN] = 0
	g3.tick = 2 * every - 1
	g3.step()
	check(g3.hungry(0), "ohne Getreide: Hunger")
	check(g3.work_ticks(0, tree_spec) > plain, "hungrig dauert die Arbeit länger")
	var d := g3.to_dict()
	check(d.players[0].has("hg"), "Hunger im Stand")
	var g4 := DGame.new()
	check(g4.from_dict(_cfg, JSON.parse_string(JSON.stringify(d))), "Stand geladen")
	check(g4.hungry(0), "Hunger nach dem Laden")
	eq(g4.checksum(), g3.checksum(), "gleiche Prüfsumme nach dem Laden")
	g3.tick = int(g3.players[0].hg)
	check(not g3.hungry(0), "der Hunger vergeht")
	check(sum0 != 0, "Prüfsumme")


func _test_clear_props() -> void:
	var g := _new(2)
	var sum0 := g.checksum()
	check(not g.to_dict().has("cleared"), "ohne Geräumtes kein Eintrag im Stand")
	var at: Vector2 = g.players[0].start + Vector2(6.0, 2.0)
	check(g.explored(0, at.x, at.y), "Stelle am Dorf erkundet")
	eq(g.why_not(0, "raze", ["p", at.x]), "args", "ohne z")
	eq(g.why_not(0, "raze", ["p", at.x, "z"]), "args", "z keine Zahl")
	eq(g.why_not(0, "raze", ["p", g.play_r + 5.0, 0.0]), "nothing", "außerhalb der Karte")
	var far: Vector2 = g.players[1].start
	if not g.explored(0, far.x, far.y):
		eq(g.why_not(0, "raze", ["p", far.x, far.y]), "nothing", "im Nebel nicht")
	var res0: Array = (g.players[0].res as Array).duplicate()
	check(g.cmd(0, "raze", ["p", at.x, at.y]), "Beiwerk geräumt")
	eq(g.players[0].res, res0, "Räumen kostet nichts und bringt nichts")
	check(g.is_cleared(at.x + 0.2, at.y - 0.2), "die Stelle gilt als geräumt")
	check(not g.is_cleared(at.x + 3.0, at.y), "daneben nicht")
	eq(g.why_not(0, "raze", ["p", at.x + 0.1, at.y]), "nothing", "dieselbe Stelle nicht zweimal")
	check(g.checksum() != sum0, "Geräumtes zählt in der Prüfsumme")
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.to_dict()))
	var h := DGame.new()
	check(h.from_dict(_cfg, d), "Stand mit Geräumtem lädt")
	eq(h.cleared.size(), 1, "Geräumtes überlebt Speichern und Laden")
	eq(h.checksum(), g.checksum(), "gleiche Prüfsumme nach dem Laden")
	# Ein Stand ohne Eintrag (älter) lädt ohne Geräumtes.
	d.erase("cleared")
	check(h.from_dict(_cfg, d) and h.cleared.is_empty(), "älterer Stand: nichts geräumt")
