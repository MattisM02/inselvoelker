extends SceneTree
## Ton-Bus für Aufbau NEU: Ereignisse feuern, die Partie meldet von selbst, Platzhalter sind leise und kurz.
##   godot --headless --audio-driver Dummy --path . -s res://tests/dorf_ton_test.gd
## Ende mit Code 0, wenn alle Prüfungen bestehen. Geprüft wird nur, DASS gemeldet wird – nicht der Klang.

const DGame = preload("res://scripts/dorf/d_game.gd")
const DorfTon = preload("res://scripts/dorf/ton/dorf_ton.gd")
const Platzhalter = preload("res://scripts/dorf/ton/ton_platzhalter.gd")
const FigPosen = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const Geraeusche = preload("res://scripts/dorf/ton/ton_geraeusche.gd")
const Atmo = preload("res://scripts/dorf/ton/dorf_atmo.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

var _fails := 0
var _checks := 0
var _log: Array = []


func _initialize() -> void:
	ErrorGuard.install()
	# Erst nach dem ersten Bild gilt der Baum als aufgebaut (Knoten bekommen ihr _ready, der Boden-Bus entsteht).
	await process_frame
	for t in ["_test_alle_feuern", "_test_unbekannt", "_test_drossel", "_test_hoerbar", "_test_platzhalter",
			"_test_partie", "_test_figuren", "_test_doku", "_test_geraeusche", "_test_voelker", "_test_stimmen",
			"_test_zoom", "_test_atmo", "_test_feinschliff", "_test_atmo_leben", "_test_scheiben", "_test_nachreichen",
			"_test_vorbau_sparsam"]:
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
			var paar: Array = ton.platzhalter_fuer(n, art)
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


func _wav_ok(wav: AudioStreamWAV, msg: String, lang_max := 2.6) -> void:
	if not check(wav != null, msg + " erzeugt"):
		return
	var l := wav.get_length()
	check(l >= 0.1 and l <= lang_max, "%s Länge %.2f s" % [msg, l])
	var spitze := Platzhalter.spitze(wav)
	check(spitze > 0.05 and spitze <= 0.6, "%s Ausschlag %.2f" % [msg, spitze])
	check(absi(wav.data.decode_s16(wav.data.size() - 2)) < 400, msg + " endet ohne Knacken")


## Die Geräusche aus dem Code: jedes Rezept, jede Unterart, ohne Dateien.
func _test_geraeusche() -> void:
	var ton := _bus()
	for r in Geraeusche.REZEPTE:
		var teile: PackedStringArray = (r as String).split("/")
		_wav_ok(Geraeusche.erzeuge(teile[0], teile[1] if teile.size() > 1 else "", ""), "Rezept " + r)
	# Alle gewünschten Werkzeuge und Dinge haben ein Geräusch.
	for was in ["abbau_treffer/holz", "abbau_treffer/stein", "abbau_treffer/lehm", "abbau_treffer/getreide",
			"abbau_treffer/wolle", "bau_treffer", "waffe_fertig", "schritt", "quelle_erschoepft/holz", "tor", "markt",
			"tier", "donner", "gebaeude_fertig"]:
		check(Geraeusche.REZEPTE.has(was), "Rezept für %s" % was)
	# Der Bus nimmt den Klang aus dem Code, wenn es keine Datei gibt.
	var paar: Array = ton.ton_fuer("abbau_treffer", "holz", "bergvolk")
	check(paar[2] == "code" and not bool(paar[1]), "Axt kommt aus dem Code, kein Platzhalter")
	check(ton.ton_fuer("bewohner_gewaehlt", "", "bergvolk")[2] == "platzhalter", "reine Stimme bleibt Platzhalter, bis aufgenommen")
	check(ton.ton_fuer("abbau_treffer", "holz", "bergvolk")[0] == paar[0], "Klang wird nur einmal erzeugt")
	ton.free()


## Je Volk anders: Werkzeuge und Gebäude klingen nach Baustil, aber stets gleich für dasselbe Volk.
func _test_voelker() -> void:
	var voelker: Array = Geraeusche.STIL.keys()
	for was in [["abbau_treffer", "holz"], ["abbau_treffer", "stein"], ["bau_treffer", ""], ["gebaeude_fertig", ""]]:
		var daten := {}
		for v in voelker:
			var w := Geraeusche.erzeuge(was[0], was[1], v)
			daten[v] = w.data
			check(w.data == Geraeusche.erzeuge(was[0], was[1], v).data, "%s/%s %s klingt immer gleich" % [was[0], was[1], v])
		for i in voelker.size():
			for j in range(i + 1, voelker.size()):
				check(daten[voelker[i]] != daten[voelker[j]], "%s/%s: %s und %s klingen verschieden" % [was[0], was[1], voelker[i], voelker[j]])
	var tief := Geraeusche.erzeuge("waffe_fertig", "", "bergvolk")
	var hoch := Geraeusche.erzeuge("waffe_fertig", "", "waldlaeufer")
	check(tief.data.size() != hoch.data.size() or tief.data != hoch.data, "Amboss je Volk eigen")


## Echte Stimmen: Ordner je Volk, Namen, Auswahl; fehlt eine Datei, bleibt es beim Platzhalter.
func _test_stimmen() -> void:
	var ton := _bus()
	for v in DorfTon.VOLK_LAGE:
		check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(DorfTon.STIMMEN_DIR + v)), "Stimmen-Ordner für %s" % v)
		check(ton.stimme_fuer("bewohner_gewaehlt", "", v) == null, "%s: noch keine Stimme, kein Fehler" % v)
	check(ton.stimme_fuer("bewohner_gewaehlt", "", "gibt_es_nicht") == null, "unbekanntes Volk: keine Stimme")
	check(ton.stimme_fuer("bewohner_gewaehlt", "", "") == null, "ohne Volk: keine Stimme")
	check(ton.vorhandene_stimmen("bergvolk").is_empty(), "Liste der vorhandenen Stimmen leer, solange keine liegt")
	# Eine Probe-Stimme einspeisen, so wie der Import sie finden würde.
	var probe := "res://assets/sounds/aufbau/stimmen/bergvolk/probe_x_1.wav"
	var wav := Platzhalter.erzeuge({"f": 440.0, "d": 0.2})
	ton._toene[DorfTon.STIMMEN_DIR + "bergvolk/bewohner_gewaehlt"] = [wav]
	check(ton.stimme_fuer("bewohner_gewaehlt", "", "bergvolk") == wav, "vorhandene Stimme wird gefunden")
	check(ton.stimme_fuer("bewohner_gewaehlt", "", "waldlaeufer") == null, "andere Völker nehmen sie nicht")
	check(probe != "", "Namensschema bekannt")
	# Die Liste für Mattis nennt jeden Stimmen-Ereignisnamen, den der Bus kennt.
	var liste := FileAccess.get_file_as_string("res://docs/aufbau_stimmen_aufnahme.md")
	check(liste.length() > 1000, "Aufnahmeliste vorhanden")
	for n in ["bewohner_gewaehlt", "befehl_bestaetigt", "befehl_zurueck", "einheit_gewaehlt", "ausbildung_fertig_bewohner",
			"ausbildung_fertig_waechter", "ausbildung_start_waechter", "banner_gesetzt"]:
		check(liste.contains(n), "Aufnahmeliste nennt %s" % n)
		var teile: PackedStringArray = n.split("_")
		var was: String = n
		var art := ""
		for e in ["_bewohner", "_waechter"]:
			if n.ends_with(e):
				was = n.trim_suffix(e)
				art = e.trim_prefix("_")
		check(DorfTon.EREIGNISSE.has(was) and bool(DorfTon.EREIGNISSE[was].get("volk", false)), "%s ist ein Stimmen-Ereignis des Busses" % was)
		check(teile.size() > 0, "Name zerlegbar")
		for v in DorfTon.VOLK_LAGE:
			check(liste.contains("stimmen/%s/%s_1" % [v, n]), "Liste nennt Datei stimmen/%s/%s_1" % [v, n])
	ton.free()


## Weit herausgezoomt: Bodengeräusche leiser, in der Luft nur wenig; nah ändert sich nichts.
func _test_zoom() -> void:
	var ton := _bus()
	var nah := ton.lautstaerke("abbau_treffer", {})
	ton.kamera_dist = 30.0
	check(is_equal_approx(ton.lautstaerke("abbau_treffer", {}), nah), "ab nah-Abstand unverändert")
	ton.kamera_dist = 100.0
	var mitte := ton.lautstaerke("abbau_treffer", {})
	ton.kamera_dist = 175.0
	var fern := ton.lautstaerke("abbau_treffer", {})
	check(nah > mitte and mitte > fern, "je weiter oben, desto leiser (%.1f / %.1f / %.1f)" % [nah, mitte, fern])
	check(fern <= nah - DorfTon.ZOOM_DB_BODEN + 0.01, "ganz oben um die Bodendämpfung leiser")
	var luft := ton.lautstaerke("warnung", {})
	check(luft > fern + 8.0, "Horn trägt weiter als der Boden (%.1f gegen %.1f)" % [luft, fern])
	# Tiefpass auf dem Boden-Bus: dumpfer, je weiter oben.
	var i := AudioServer.get_bus_index(DorfTon.BODEN_BUS)
	check(i >= 0, "Bus für Bodengeräusche steht")
	if i >= 0:
		var f := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
		check(f != null and f.cutoff_hz < 2000.0, "ganz oben dumpf (%.0f Hz)" % (f.cutoff_hz if f != null else -1.0))
		ton.kamera_dist = 0.0
		check(f.cutoff_hz > 15000.0, "ganz nah klar (%.0f Hz)" % f.cutoff_hz)
	ton.umgebung(120.0, 12.0, "klar", 1.0, "wald")
	check(ton.kamera_dist == 120.0 and ton.atmo.cam_dist == 120.0, "umgebung() reicht Kamera und Wetter weiter")
	ton.free()
	check(AudioServer.get_bus_index(DorfTon.BODEN_BUS) < 0, "Bus für Bodengeräusche wird wieder abgebaut")


## Die ruhige Ebene: Wind wächst beim Rauszoomen, Vögel nur am Tag und nah, Grillen abends, Falke nur hoch oben.
func _test_atmo() -> void:
	var a := Atmo.new()
	root.add_child(a)
	a.zufall.seed = 5
	a.setze(25.0, 12.0, "klar", 1.0, "wald")
	var nah := a.ziele()
	a.setze(170.0, 12.0, "klar", 1.0, "wald")
	var fern := a.ziele()
	check(float(fern.wind) > float(nah.wind) + 20.0, "Wind nimmt beim Rauszoomen zu (%.0f → %.0f dB)" % [nah.wind, fern.wind])
	check(float(nah.wind) <= -48.0, "nah kaum Wind (%.0f dB)" % nah.wind)
	check(float(fern.wind) <= -18.0, "oben leise, nicht aufdringlich (%.0f dB)" % fern.wind)
	check(float(nah.vogel) > 0.2 and float(fern.vogel) < 0.01, "Vögel nur nah (%.2f / %.2f)" % [nah.vogel, fern.vogel])
	check(float(nah.falke) == 0.0 and float(fern.falke) > 0.0 and float(fern.falke) < 0.03, "Falke nur hoch oben und selten")
	a.setze(25.0, 22.0, "klar", 1.0, "wiese")
	var nacht := a.ziele()
	check(float(nacht.grillen) > -50.0 and float(nacht.vogel) == 0.0, "abends Grillen statt Vögel")
	a.setze(25.0, 12.0, "klar", 1.0, "wiese")
	check(float(a.ziele().grillen) <= -60.0, "tags keine Grillen")
	a.setze(25.0, 12.0, "regen", 0.8, "wiese")
	var regen := a.ziele()
	check(float(regen.regen) > -45.0 and float(regen.vogel) == 0.0, "Regen: Regenrauschen, keine Vögel")
	a.setze(25.0, 12.0, "sturm", 1.0, "wiese")
	check(float(a.ziele().wind) > float(nah.wind) + 6.0, "Sturm: deutlich mehr Wind")
	a.setze(25.0, 3.0, "klar", 1.0, "fels")
	check(float(a.ziele().grillen) <= -60.0, "im Fels keine Grillen")
	# Zeitschritte: Pegel gleiten, Rufe fallen, ohne Fenster nichts Hörbares.
	a.setze(170.0, 12.0, "klar", 1.0, "wald")
	for i in 40:
		a.schritt(0.5)
	check(float(a.pegel.wind) > -30.0, "Wind ist nach 20 s eingeblendet (%.0f dB)" % a.pegel.wind)
	check(int(a.gerufen.vogel) == 0, "oben keine Vogelrufe")
	a.setze(25.0, 12.0, "klar", 1.0, "wald")
	for i in 120:
		a.schritt(0.5)
	check(int(a.gerufen.vogel) >= 5, "nah im Wald am Tag rufen Vögel (%d in 60 s)" % int(a.gerufen.vogel))
	check(float(a.pegel.wind) < -45.0, "nah ist der Wind wieder fast weg (%.0f dB)" % a.pegel.wind)
	a.hoerbar = false
	for i in 40:
		a.schritt(0.5)
	check(float(a.pegel.wind) <= -79.0, "stumm geschaltet wird alles still")
	# Die Klänge selbst: nahtlose Schleifen, Rufe enden still.
	for k in ["wind", "regen", "grillen"]:
		var w := Atmo.Atmo_Klang.schleife(k)
		check(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_end > 0, "%s ist eine Schleife" % k)
		var d := w.data
		var sprung := absi(d.decode_s16(0) - d.decode_s16(d.size() - 2)) / 32767.0
		check(sprung < 0.25, "%s: Naht ohne Sprung (%.2f)" % [k, sprung])
		check(Platzhalter.spitze(w) > 0.3, "%s hat Inhalt" % k)
	for k in ["vogel_0", "vogel_1", "vogel_2", "falke"]:
		var w := Atmo.Atmo_Klang.ruf(k)
		check(w.loop_mode == AudioStreamWAV.LOOP_DISABLED and w.get_length() > 0.3, "%s ist ein Einzelruf" % k)
		check(absi(w.data.decode_s16(w.data.size() - 2)) < 600, "%s endet ohne Knacken" % k)
	a.free()


## Klänge aus dem Code: Geschwister klingen anders, aber stets gleich; Lautheit ausgeglichen, keine harten Spitzen.
func _test_feinschliff() -> void:
	for r in Geraeusche.REZEPTE:
		var teile: PackedStringArray = (r as String).split("/")
		var was := teile[0]
		var art := teile[1] if teile.size() > 1 else ""
		check(Geraeusche.varianten(was, art) >= 1, "%s hat mindestens einen Klang" % r)
		var w := Geraeusche.erzeuge(was, art, "")
		var m := _laut(w)
		# Ziel-Lautheit −18 dB, Rezepte verschieben bis −11 dB; nichts lauter als −15 dB, nichts unhörbar leise.
		check(m.rms_db < -15.0 and m.rms_db > -34.0, "%s Lautheit %.1f dB im Rahmen" % [r, m.rms_db])
		check(m.spitze <= Geraeusche.SPITZE + 0.001, "%s übersteuert nicht (%.2f)" % [r, m.spitze])
		check(absi(w.data.decode_s16(0)) < 400, "%s beginnt ohne Knacken" % r)
	for was in [["abbau_treffer", "holz"], ["bau_treffer", ""], ["schritt", ""], ["kampf", "treffer"]]:
		check(Geraeusche.varianten(was[0], was[1]) >= 3, "%s/%s hat Geschwister" % was)
		var a := Geraeusche.erzeuge(was[0], was[1], "bergvolk", 1)
		var b := Geraeusche.erzeuge(was[0], was[1], "bergvolk", 2)
		check(a.data != b.data and a.data != Geraeusche.erzeuge(was[0], was[1], "bergvolk").data, "%s/%s: Geschwister klingen verschieden" % was)
		check(a.data == Geraeusche.erzeuge(was[0], was[1], "bergvolk", 1).data, "%s/%s: Geschwister stets gleich" % was)
	check(Geraeusche.varianten("sieg", "") == 1, "Fanfare bleibt eine")
	check(Geraeusche.erzeuge("gibt_es_nicht") == null and Geraeusche.varianten("gibt_es_nicht") == 0, "ohne Rezept nichts")
	# Hörner standen früher 10 dB über den Klopfern; jetzt liegen sie im selben Bereich.
	var horn := float(_laut(Geraeusche.erzeuge("warnung")).rms_db)
	var axt := float(_laut(Geraeusche.erzeuge("abbau_treffer", "holz")).rms_db)
	check(absf(horn - axt) < 5.0, "Horn und Axt gleich laut gemeint (%.1f / %.1f dB)" % [horn, axt])
	# Viele Töne auf einmal werden leiser, aber nie stumm.
	var ton := _bus()
	var leiser := 0.0
	for i in 20:
		leiser = ton.dichte_db()
	check(leiser > 3.0 and leiser <= DorfTon.DICHTE_MAX, "Dichte dämpft (%.1f dB)" % leiser)
	ton.uhr_ms += DorfTon.DICHTE_MS + 10
	check(ton.dichte_db() == 0.0, "nach einer Pause wieder volle Lautstärke")
	ton.free()


func _laut(w: AudioStreamWAV) -> Dictionary:
	var hoch := 0.0
	var summe := 0.0
	var zaehl := 0
	for i in w.data.size() / 2:
		var v := w.data.decode_s16(i * 2) / 32767.0
		hoch = maxf(hoch, absf(v))
		if absf(v) > 0.003:
			summe += v * v
			zaehl += 1
	return {"spitze": hoch, "rms_db": linear_to_db(maxf(sqrt(summe / maxf(zaehl, 1)), 1e-6))}


## Die ruhige Ebene lebt: Laub nur nah, Eule nachts, ferne Arbeit nur, wenn das Dorf etwas tut; weiche Übergänge.
func _test_atmo_leben() -> void:
	var a := Atmo.new()
	root.add_child(a)
	a.zufall.seed = 9
	a.setze(25.0, 12.0, "klar", 1.0, "wald")
	check(float(a.ziele().laub) > -50.0, "nah im Wald raschelt Laub (%.0f dB)" % a.ziele().laub)
	a.setze(170.0, 12.0, "klar", 1.0, "wald")
	check(float(a.ziele().laub) <= -60.0, "oben kein Laub")
	a.setze(25.0, 12.0, "klar", 1.0, "fels")
	check(float(a.ziele().laub) <= -60.0, "im Fels kein Laub")
	a.setze(25.0, 23.0, "klar", 1.0, "wald")
	check(float(a.ziele().eule) > 0.0 and float(a.ziele().vogel) == 0.0, "nachts im Wald ruft die Eule")
	a.setze(25.0, 12.0, "klar", 1.0, "wald")
	check(float(a.ziele().eule) == 0.0, "tags keine Eule")
	check(float(a.ziele().dorf) == 0.0, "ruhiges Dorf: keine fernen Hammerschläge")
	for i in 10:
		a.belebe()
	check(float(a.ziele().dorf) > 0.0, "arbeitendes Dorf klingt aus der Ferne")
	for i in 240:
		a.schritt(0.5)
	check(a.leben < 0.05, "Dorfleben klingt ab (%.2f)" % a.leben)
	check(int(a.gerufen.dorf) >= 1, "ferne Arbeit war zu hören (%d)" % int(a.gerufen.dorf))
	# Weiche Übergänge: Morgengrauen und Dämmerung ohne Sprung.
	check(Atmo.tag_anteil(5.5) > 0.1 and Atmo.tag_anteil(5.5) < 0.9, "Morgengrauen halb hell")
	check(Atmo.abend_anteil(18.75) > 0.1 and Atmo.abend_anteil(18.75) < 0.9, "Grillen setzen langsam ein")
	a.setze(25.0, 6.2, "klar", 1.0, "wald")
	var morgen := float(a.ziele().vogel)
	a.setze(25.0, 11.0, "klar", 1.0, "wald")
	check(morgen > float(a.ziele().vogel), "Morgenchor: früh singen mehr Vögel")
	for k in ["wind", "laub", "regen", "grillen"]:
		var w := Atmo.Atmo_Klang.schleife(k)
		check(w.get_length() >= 6.0, "%s-Schleife lang genug gegen Wiederholung (%.0f s)" % [k, w.get_length()])
	for k in Atmo.RUFE:
		var w := Atmo.Atmo_Klang.ruf(k)
		check(w.get_length() > 0.3 and absi(w.data.decode_s16(w.data.size() - 2)) < 600, "Ruf %s sauber" % k)
	a.free()


## Browser ohne Threads: In Scheiben gebaut klingt es Probe für Probe wie am Stück gebaut.
func _test_scheiben() -> void:
	for r in ["tier", "sieg", "gebaeude_fertig", "abbau_treffer/holz", "donner"]:
		var teile: PackedStringArray = r.split("/")
		var art := teile[1] if teile.size() > 1 else ""
		var kasten: Array = [null]
		var takt := Geraeusche.Takt.new(300)
		Geraeusche.erzeuge_in_scheiben(kasten, takt, teile[0], art, "bergvolk", 0)
		var scheiben := 1
		while kasten[0] == null and scheiben < 100000:
			takt.naechste(300)
			scheiben += 1
		var ganz := Geraeusche.erzeuge(teile[0], art, "bergvolk", 0)
		check(kasten[0] != null and kasten[0].data == ganz.data, "%s: in Scheiben gleich wie am Stück" % r)
		check(scheiben > 3, "%s: der Bau hält zwischendurch an (%d Scheiben)" % [r, scheiben])


class KleinePartie:
	var players := [{"people": "waldlaeufer"}, {"people": "bergvolk"}]


## Ohne Threads kostet der Vorbau Bildzeit: nur Klänge, die in dieser Partie zu hören sein können.
func _test_vorbau_sparsam() -> void:
	var ton := DorfTon.new()
	ton._game = KleinePartie.new()
	ton.ich = 0
	ton.ohne_threads = false
	ton._plane_vorbau()
	var alle := ton._vorbau.duplicate()
	ton.ohne_threads = true
	ton._plane_vorbau()
	var fremd := ton._vorbau.filter(func(e): return e[2] == "bergvolk")
	check(ton._vorbau.all(func(e): return e[2] in ["", "waldlaeufer", "bergvolk"]), "Vorbau: nur Völker, die mitspielen")
	var unnoetig := fremd.filter(func(e): return int(e[3]) > 0 or bool(DorfTon.EREIGNISSE.get(e[0], {}).get("nur_ich", false)))
	check(not fremd.is_empty() and unnoetig.is_empty(), "Vorbau: vom Gegner nur Grundklänge, die man auch hört")
	check(ton._vorbau.filter(func(e): return e[2] == "waldlaeufer") == alle.filter(func(e): return e[2] == "waldlaeufer"),
			"Vorbau: das eigene Volk bleibt vollständig")
	ton._game = null
	ton.free()


## Ein noch nicht gebauter Klang hält das Bild nicht an: Er wird als Nächstes gebaut und nachgereicht oder verfällt.
func _test_nachreichen() -> void:
	var ton := DorfTon.new()
	ton.ohne_threads = true
	root.add_child(ton)
	check(ton.ton_fuer("tier", "", "", false)[0] == null, "bauen = false baut nichts")
	ton._warte_auf("tier", "", "", 0.0, "Master", 1)
	ton._warte_auf("tier", "", "", 0.0, "Master", 1)
	check(ton._vorbau.size() == 1, "derselbe Klang wartet nur einmal")
	ton._vorbau = [["tier", "", "", 0], ["sieg", "", "", 0]]
	ton._wartend.clear()
	ton._warte_auf("tier", "", "", 0.0, "Master", 1)
	check(ton._vorbau == [["sieg", "", "", 0], ["tier", "", "", 0]], "ein vorgemerkter Klang rückt nach vorn, statt doppelt anzustehen")
	ton._vorbau = [["tier", "", "", 0]]
	ton._wartend[ton._code_key("tier", "", "")][0] = Time.get_ticks_msec() + 60000
	ton._process(0.5)
	check(ton._takt != null, "der erste Bau läuft in Scheiben, auch wenn das Bild gerade stockt")
	for i in 5000:
		if ton._takt == null:
			break
		ton._process(0.5)
	check(ton._variante_da("tier", "", "", 0) and ton._wartend.is_empty(), "fertig gebaut und nachgereicht")
	ton._warte_auf("sieg", "", "", 0.0, "Master", 1)
	ton._wartend[ton._code_key("sieg", "", "")][0] = Time.get_ticks_msec() - 1
	ton._process(0.5)
	check(ton._wartend.is_empty() and ton._takt == null, "zu spät: verfällt, Vorbau wartet auf ein flüssiges Bild")
	ton._process(0.01)
	check(ton._takt != null, "Vorbau läuft im flüssigen Bild weiter")
	ton.free()
