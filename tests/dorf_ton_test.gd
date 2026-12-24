extends SceneTree
## Ton-Bus für Aufbau NEU: Ereignisse feuern, die Partie meldet von selbst, Platzhalter sind leise und kurz.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_ton_test.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen. Geprüft wird nur, DASS gemeldet wird – nicht der Klang.

const DGame = preload("res://scripts/dorf/d_game.gd")
const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")
const Platzhalter = preload("res://scripts/dorf/ton/ton_platzhalter.gd")
const FigPosen = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

var _fails := 0
var _checks := 0
var _log: Array = []


func _initialize() -> void:
	ErrorGuard.install()
	for t in ["_test_alle_feuern", "_test_unbekannt", "_test_drossel", "_test_hoerbar", "_test_platzhalter",
			"_test_partie", "_test_figuren", "_test_doku"]:
		var before := _fails
		call(t)
		print("%s %s" % ["ok  " if _fails == before else "FEHL", t])
	print("dorf_ton_test: %d Prüfungen, %d Fehler" % [_checks, _fails])
	quit(ErrorGuard.code(_fails == 0))


func check(cond: bool, msg: String) -> bool:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FEHLER: " + msg)
	return cond


func _bus() -> DorfTon:
	var ton := DorfTon.new()
	root.add_child(ton)
	ton.uhr_ms = 0
	_log = []
	ton.ereignis.connect(func(n: String, d: Dictionary) -> void: _log.append([n, d]))
	return ton


func _namen() -> Array:
	return _log.map(func(e: Array) -> String: return str(e[0]))


func _test_alle_feuern() -> void:
	var ton := _bus()
	for n in DorfTon.EREIGNISSE:
		var vorher := _log.size()
		check(ton.melde(n, {"p": 0}), "%s wird angenommen" % n)
		check(_log.size() == vorher + 1 and str(_log[-1][0]) == n, "%s feuert genau einmal" % n)
		check(int(ton.gemeldet.get(n, 0)) == 1 and int(ton.gespielt.get(n, 0)) == 1, "%s gezählt und gespielt" % n)
		ton.uhr_ms += 10000
	# Die im Auftrag genannten Ereignisse gibt es.
	for n in ["bewohner_gewaehlt", "einheit_gewaehlt", "ausbildung_start", "ausbildung_fertig", "gebaeude_fertig",
			"befehl_bestaetigt", "abbau_treffer", "kampf", "warnung"]:
		check(DorfTon.EREIGNISSE.has(n), "Ereignis %s vorhanden" % n)
	ton.free()


func _test_unbekannt() -> void:
	var ton := _bus()
	check(not ton.melde("gibt_es_nicht"), "unbekanntes Ereignis wird abgewiesen")
	check(_log.is_empty(), "unbekanntes Ereignis feuert nicht")
	ton.free()


func _test_drossel() -> void:
	var ton := _bus()
	var abstand := int(DorfTon.EREIGNISSE.abbau_treffer.abstand)
	for i in 5:
		ton.melde("abbau_treffer", {"art": "holz"})
	check(_log.size() == 5, "gedrosselte Ereignisse feuern trotzdem (ist %d)" % _log.size())
	check(int(ton.gespielt.get("abbau_treffer_holz", 0)) == 1, "derselbe Ton im selben Augenblick nur einmal")
	ton.melde("abbau_treffer", {"art": "stein"})
	check(int(ton.gespielt.get("abbau_treffer_stein", 0)) == 1, "eine andere Unterart ist nicht mitgedrosselt")
	ton.uhr_ms += abstand
	ton.melde("abbau_treffer", {"art": "holz"})
	check(int(ton.gespielt.get("abbau_treffer_holz", 0)) == 2, "nach dem Abstand wieder zu hören")
	ton.free()


func _test_hoerbar() -> void:
	var ton := _bus()
	ton.ich = 0
	check(ton.lautstaerke("bewohner_gewaehlt", {"p": 1}) <= -60.0, "fremde Auswahl ist nicht zu hören")
	check(ton.lautstaerke("gebaeude_fertig", {"p": 1}) == DorfTon.FREMD_DB, "fremdes Dorf klingt leiser")
	check(ton.lautstaerke("gebaeude_fertig", {"p": 0}) == 0.0, "eigenes Dorf in voller Lautstärke")
	ton.ohr = Vector2.ZERO
	var nah := ton.lautstaerke("abbau_treffer", {"x": 5.0, "z": 0.0})
	var fern := ton.lautstaerke("abbau_treffer", {"x": 40.0, "z": 0.0})
	check(nah > fern and nah > -1.0, "nah lauter als fern (%.1f / %.1f)" % [nah, fern])
	check(ton.lautstaerke("abbau_treffer", {"x": DorfTon.HOERWEITE + 1.0, "z": 0.0}) <= -60.0, "außer Hörweite stumm")
	ton.melde("abbau_treffer", {"x": 500.0, "z": 0.0})
	check(_log.size() == 1 and ton.gespielt.is_empty(), "außer Hörweite gemeldet, aber nicht gespielt")
	ton.hoerbar = false
	ton.melde("gebaeude_fertig", {"p": 0})
	check(_log.size() == 2 and ton.gespielt.is_empty(), "stumm geschaltet wird weiter gemeldet")
	ton.free()


func _test_platzhalter() -> void:
	var ton := _bus()
	for n in DorfTon.EREIGNISSE:
		var spec: Dictionary = DorfTon.EREIGNISSE[n]
		var arten: Array = [""]
		arten.append_array((spec.get("arten", {}) as Dictionary).keys())
		for art in arten:
			var paar: Array = ton.ton_fuer(n, art, "bergvolk")
			var wav := paar[0] as AudioStreamWAV
			if not check(bool(paar[1]) and wav != null, "%s/%s hat einen Platzhalter (noch kein echter Ton)" % [n, art]):
				continue
			var laenge := wav.get_length()
			check(laenge >= 0.02 and laenge <= 1.5, "%s/%s Länge %.2f s" % [n, art, laenge])
			var spitze := Platzhalter.spitze(wav)
			check(spitze > 0.01 and spitze <= Platzhalter.SPITZE + 0.001, "%s/%s dezent (Ausschlag %.2f)" % [n, art, spitze])
			check(absi(wav.data.decode_s16(wav.data.size() - 2)) < 600, "%s/%s endet ohne Knacken" % [n, art])
	check(ton.ton_fuer("abbau_treffer", "holz")[0] != ton.ton_fuer("abbau_treffer", "stein")[0], "Holz klingt anders als Stein")
	check(ton.ton_fuer("abbau_treffer", "holz")[0] == ton.ton_fuer("abbau_treffer", "holz")[0], "Platzhalter wird nur einmal erzeugt")
	ton.free()


## Eine echte Partie: Was d_game.gd meldet, kommt übersetzt und mit Volk am Bus an.
func _test_partie() -> void:
	var g := DGame.new()
	g.setup(DGame.load_config(), ["bergvolk", "waldlaeufer"], 7)
	var ton := _bus()
	ton.verbinde(g, 0)
	for kind in DorfTon.SPIEL:
		check(DorfTon.EREIGNISSE.has(DorfTon.SPIEL[kind][0]), "Übersetzung %s zeigt auf ein Ereignis" % kind)
	# Gebäude setzen und fertig bauen.
	var at := Vector2.INF
	var s: Vector2 = g.players[0].start
	for ring in range(4, 20):
		for k in 16:
			var c := s + Vector2.from_angle(TAU * k / 16.0) * (ring * 1.5)
			if at == Vector2.INF and g.why_not_place(0, "huette", c.x, c.y, false) == "":
				at = c
	check(g.cmd(0, "build", ["huette", at.x, at.y, 0]), "Hütte gesetzt")
	check(_namen().has("bau_gesetzt"), "Setzen meldet bau_gesetzt")
	check(_namen().has("befehl_bestaetigt"), "der Bautrupp meldet befehl_bestaetigt")
	for k in 240 * DGame.TICKS_PER_SECOND:
		g.step()
		if _namen().has("gebaeude_fertig"):
			break
	if check(_namen().has("gebaeude_fertig"), "Fertigstellung meldet gebaeude_fertig"):
		var d: Dictionary = _log[_namen().find("gebaeude_fertig")][1]
		check(str(d.get("volk", "")) == "bergvolk", "Volk wird mitgegeben (ist „%s“)" % str(d.get("volk", "")))
		check(d.has("x") and Vector2(float(d.x), float(d.z)).distance_to(at) < 0.1, "Ort des Gebäudes wird mitgegeben")
	# Ernten: Insulaner zum nächsten Baum, bis Holz im Lager ankommt.
	var baum := -1
	var best := 1e9
	for nd in g.nodes:
		if str(nd.kind) == "tree" and int(nd.left) > 0 and s.distance_to(Vector2(nd.x, nd.z)) < best:
			best = s.distance_to(Vector2(nd.x, nd.z))
			baum = int(nd.id)
	g.cmd(0, "send", ["n", baum])
	for k in 240 * DGame.TICKS_PER_SECOND:
		g.step()
		if _namen().has("last_abgelegt"):
			break
	if check(_namen().has("last_abgelegt"), "Abliefern meldet last_abgelegt"):
		check(str(_log[_namen().find("last_abgelegt")][1].get("art", "")) == "holz", "Rohstoff wird zur Unterart")
	# Nach dem Trennen kommt nichts mehr an.
	ton.trenne()
	var n := _log.size()
	g.event.emit("built", {"b": 0, "p": 0})
	check(_log.size() == n, "getrennt: keine Meldung mehr")
	ton.free()


## Jeder Augenblick aus der Figuren-Bibliothek hat ein Ereignis am Bus.
func _test_figuren() -> void:
	var ton := _bus()
	for nr in FigPosen.EREIGNISSE:
		for e in FigPosen.EREIGNISSE[nr]:
			check(DorfTon.FIGUR.has(str(e[1])), "Augenblick „%s“ ist zugeordnet" % str(e[1]))
	check(ton.melde_figur("schlag", "holz") and str(_log[-1][0]) == "abbau_treffer" and str(_log[-1][1].art) == "holz",
		"Axthieb → abbau_treffer (holz)")
	check(ton.melde_figur("schlag", "bau") and str(_log[-1][0]) == "bau_treffer", "Hammer am Bau → bau_treffer")
	check(ton.melde_figur("tritt") and str(_log[-1][0]) == "schritt", "Tritt → schritt")
	check(not ton.melde_figur("unbekannt"), "unbekannter Augenblick wird abgewiesen")
	ton.free()


## Wunschliste und Einbau-Doku nennen jedes Ereignis – sonst fehlt Mattis ein Ton zur Freigabe.
func _test_doku() -> void:
	for pfad in ["res://docs/aufbau_toene.md", "res://scripts/dorf/ton/LIESMICH.md"]:
		var text := FileAccess.get_file_as_string(pfad)
		check(text != "", "%s ist lesbar" % pfad)
		for n in DorfTon.EREIGNISSE:
			check(text.contains("`%s`" % n), "%s nennt `%s`" % [pfad, n])
