extends SceneTree
## Tests des Spielstands im Aufbau (scripts/aufbau/b_save.gd), ohne Bildschirm. Aufruf:
##   godot --headless --audio-driver Dummy --path . -s res://tests/aufbau_save_test.gd
## Geprüft wird: Der geladene Stand ist derselbe und spielt genauso weiter (samt Zufall und Baufolge); das Schreiben
## ist atomar (Zwischendatei, Sicherung, beiseitegelegte kaputte Datei); verformte Dateien bauen keine Partie.
## Exit-Code 0 = alles bestanden, 1 = mindestens ein Fehler.

const BGame = preload("res://scripts/aufbau/b_game.gd")
const BBot = preload("res://scripts/aufbau/b_bot.gd")
const BSave = preload("res://scripts/aufbau/b_save.gd")
const Game = preload("res://scripts/core/game.gd")
const NetArchipel = preload("res://scripts/net/net_archipel.gd")
const ErrorGuard = preload("res://tests/error_guard.gd")

const P4: Array = ["handelsliga", "bergvolk", "waldlaeufer", "seefahrerbund"]
const SEATS: Array = [{"people": "handelsliga", "bot": false, "name": "Anna"}, {"people": "bergvolk", "bot": true, "name": "", "level": "easy"},
	{"people": "waldlaeufer", "bot": false, "name": "Ben"}, {"people": "seefahrerbund", "bot": true, "name": "", "level": "hard"}]
const OPTS := {"mode": "aufbau", "board": "standard", "speed": "normal"}

var passed := 0
var failed := 0
var _cfg := {}
var _dir := ""


func _initialize() -> void:
	ErrorGuard.install()
	_cfg = Game.load_config("res://data/balance.json", "standard")
	_dir = "user://aufbau_save_test_%d" % OS.get_process_id()
	var tests: Array[String] = ["test_off", "test_roundtrip", "test_setup_phase", "test_atomic", "test_bad_files", "test_delete"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			tests.assign(arg.trim_prefix("--only=").split(","))
	for t in tests:
		var before := failed
		BSave.dir = _dir
		_wipe()
		call(t)
		print("%s  %s" % ["PASS" if failed == before else "FAIL", t])
	BSave.dir = _dir
	_wipe()
	DirAccess.remove_absolute(_dir)
	BSave.dir = ""
	print("AUFBAU_SAVE_TEST Ergebnis: %d Prüfungen bestanden, %d fehlgeschlagen" % [passed, failed])
	quit(ErrorGuard.code(failed == 0))


func check(cond: bool, msg: String) -> bool:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  - ", msg)
	return cond


func eq(a, b, msg: String) -> bool:
	return check(a == b, "%s (erwartet %s, ist %s)" % [msg, str(b), str(a)])


## Alle Dateien des Tests einzeln löschen (auch beiseitegelegte).
func _wipe() -> void:
	for suffix in ["", ".tmp", ".bak", ".broken"]:
		if FileAccess.file_exists(BSave.path() + suffix):
			DirAccess.remove_absolute(BSave.path() + suffix)


func _new_game(seed_value: int) -> BGame:
	var g := BGame.new()
	g.setup(_cfg, BGame.load_aufbau(), P4, seed_value)
	return g


func _bots(g: BGame) -> Array:
	var out: Array = []
	for p in g.players.size():
		out.append(BBot.new(g, p, ["easy", "medium", "hard", "medium"][p]))
	return out


## Spielt mit Computern bis Schritt until (Startplätze eingeschlossen).
func _play(g: BGame, until: int, bots: Array = []) -> void:
	if bots.is_empty():
		bots = _bots(g)
	while g.phase == "setup":
		var p := g.setup_player()
		var c: Array = bots[p].setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	while g.phase == "run" and g.tick < until:
		g.step()
		for b in bots:
			b.think()


func _put(text: String, suffix := "") -> void:
	var f := FileAccess.open(BSave.path() + suffix, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	BSave._cache.clear()


func _doc() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(BSave.path()))


func _tick_of(doc: Dictionary) -> int:
	var g := BSave.build(doc)
	return g.tick if g != null else -1


# ---------------------------------------------------------------- Tests

func test_off() -> void:
	BSave.dir = ""
	var g := _new_game(3)
	check(not BSave.enabled() and not BSave.exists(), "ohne Ordner gibt es keinen Spielstand")
	check(BSave.write(g, "standard", SEATS, OPTS) != "", "ohne Ordner schreibt er nicht")
	eq(BSave.info().status, "empty", "und liest nichts")
	check(BSave.read().is_empty(), "read liefert nichts")


func test_roundtrip() -> void:
	for seed_value in [11, 12, 13]:
		var g := _new_game(seed_value)
		_play(g, 1500 + 700 * (seed_value - 11))
		eq(BSave.write(g, "standard", SEATS, OPTS), "", "Schreiben gelingt")
		check(BSave.exists(), "Spielstand liegt vor")
		var info := BSave.info()
		eq(info.status, "ok", "Spielstand ist ladbar")
		if info.status != "ok":
			continue
		var doc: Dictionary = info.doc
		eq((doc.seats as Array).size(), 4, "vier Plätze")
		eq(str(doc.seats[2].name), "Ben", "Name bleibt")
		eq(str(doc.seats[3].level), "hard", "Stufe des Computers bleibt")
		eq(str(doc.options.board), "standard", "Optionen bleiben")
		eq(BSave.preset_of(doc), "standard", "Brettgröße bleibt")
		var g2 := BSave.build(doc)
		if not check(g2 != null, "die Partie lässt sich aufbauen"):
			continue
		check(not g2.replica, "eine eigene Partie, kein Abbild")
		eq(g2.checksum(), g.checksum(), "derselbe Stand")
		eq(g2.tick, g.tick, "dieselbe Zeit")
		eq(g2.rng.state, g.rng.state, "derselbe Zufall")
		eq(JSON.stringify(g2.snapshot(), "", true, true), JSON.stringify(g.snapshot(), "", true, true), "Zustand Feld für Feld gleich")
		for p in 4:
			eq(g2.vp(p), g.vp(p), "Punkte von Platz %d" % p)
			eq(g2.road_length(p), g.road_length(p), "Handelsweg von Platz %d" % p)
		# Beide spielen mit frischen Computern weiter: Zufall und Baufolge stimmen nur, wenn alles gleich bleibt.
		var a := _bots(g)
		var b := _bots(g2)
		var until := g.tick + 1500
		var same := true
		while g.tick < until and g.phase == "run":
			g.step()
			g2.step()
			for i in 4:
				a[i].think()
				b[i].think()
			if g.tick % 100 == 0 and g.checksum() != g2.checksum():
				same = false
				break
		check(same, "die geladene Partie spielt Schritt für Schritt gleich weiter (Startwert %d)" % seed_value)
		eq(g2.checksum(), g.checksum(), "am Ende derselbe Stand")
		eq(g2.phase, g.phase, "dieselbe Phase")


func test_setup_phase() -> void:
	var g := _new_game(21)
	var bots := _bots(g)
	for n in 3:
		var p := g.setup_player()
		var c: Array = bots[p].setup_choice()
		g.setup_place(p, int(c[0]), int(c[1]))
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "Schreiben bei den Startplätzen")
	var g2 := BSave.build(BSave.read())
	if not check(g2 != null, "Stand der Startplätze lässt sich laden"):
		return
	eq(g2.phase, "setup", "noch bei den Startplätzen")
	eq(g2.setup_player(), g.setup_player(), "derselbe Platz ist dran")
	eq(g2.setup_spots(), g.setup_spots(), "dieselben freien Plätze")
	_play(g, 600, bots)
	_play(g2, 600)
	eq(g2.checksum(), g.checksum(), "beide spielen gleich weiter")


func test_atomic() -> void:
	var g := _new_game(31)
	_play(g, 400)
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "erster Stand")
	var first := g.tick
	check(not FileAccess.file_exists(BSave.path() + ".tmp"), "keine Zwischendatei bleibt liegen")
	_play(g, 800)
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "zweiter Stand")
	var second := g.tick
	check(FileAccess.file_exists(BSave.path() + ".bak"), "der erste Stand ist die Sicherung")
	eq(_tick_of(BSave.read()), second, "gelesen wird der zweite")
	# Datei beim Schreiben abgerissen: Die Sicherung gilt.
	var text := FileAccess.get_file_as_string(BSave.path())
	_put(text.substr(0, text.length() / 2))
	var info := BSave.info()
	eq(info.status, "ok", "abgerissene Datei: die Sicherung ist ladbar")
	check(bool(info.recovered), "und als Sicherung gekennzeichnet")
	eq(_tick_of(info.doc), first, "es ist der erste Stand")
	# Der nächste Stand legt die kaputte Datei beiseite, statt die gute Sicherung zu verdrängen.
	_play(g, 1200)
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "dritter Stand")
	check(FileAccess.file_exists(BSave.path() + ".broken"), "die kaputte Datei liegt beiseite")
	eq(_tick_of(BSave.read()), g.tick, "gelesen wird der dritte")
	var bak = JSON.parse_string(FileAccess.get_file_as_string(BSave.path() + ".bak"))
	check(bak is Dictionary and _tick_of(bak) == first, "die Sicherung ist weiter der erste Stand")
	# Absturz zwischen den beiden Umbenennungen: Nur die Zwischendatei ist da.
	var good := FileAccess.get_file_as_string(BSave.path())
	DirAccess.remove_absolute(BSave.path())
	DirAccess.remove_absolute(BSave.path() + ".bak")
	_put(good, ".tmp")
	check(BSave.exists(), "nur die Zwischendatei: Spielstand liegt vor")
	eq(_tick_of(BSave.read()), g.tick, "die Zwischendatei gilt")
	# Zwischendatei halb geschrieben, kein Stand: nichts zu laden, kein Absturz.
	_put(good.substr(0, 100), ".tmp")
	eq(BSave.info().status, "empty", "halbe Zwischendatei allein ist kein Spielstand")


func test_bad_files() -> void:
	var g := _new_game(41)
	_play(g, 900)
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "guter Stand")
	var good := _doc()
	var cases := {}
	cases["Müll"] = ["broken", "kein json {{{ \u00e4\u00f6"]
	cases["leere Datei"] = ["broken", ""]
	cases["Liste statt Objekt"] = ["broken", "[1, 2, 3]"]
	var d: Dictionary = good.duplicate(true)
	d["format"] = "inselvoelker-archipel"
	cases["fremdes Format"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d["version"] = 99
	cases["neuere Datei"] = ["newer", JSON.stringify(d)]
	d = good.duplicate(true)
	d["rules"] = BGame.SAVE_VERSION + 1
	cases["neuere Regeln"] = ["newer", JSON.stringify(d)]
	d = good.duplicate(true)
	d["rules"] = 0
	cases["ältere Regeln"] = ["outdated", JSON.stringify(d)]
	d = good.duplicate(true)
	d.seats.pop_back()
	cases["ein Platz fehlt"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.seats[0]["people"] = "bergvolk"
	d.seats[1]["people"] = "handelsliga"
	cases["Völker vertauscht"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.seats[0] = 7
	cases["Platz ist eine Zahl"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d["rng"] = "abc"
	cases["Zufall kein Zahlwert"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.erase("game")
	cases["Partie fehlt"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.game["preset"] = "gibtesnicht"
	cases["unbekanntes Brett"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.game["people"] = ["handelsliga", "handelsliga", "waldlaeufer", "seefahrerbund"]
	cases["Volk doppelt"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.game["board"] = {"radius": 99}
	cases["Brett verformt"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	var junk := "kein Zustand".to_utf8_buffer()
	d.game["state"] = {"z": Marshalls.raw_to_base64(junk.compress(FileAccess.COMPRESSION_DEFLATE)), "n": junk.size()}
	cases["Zustand unlesbar"] = ["broken", JSON.stringify(d)]
	d = good.duplicate(true)
	d.game["state"] = {"z": str(d.game.state.z), "n": 2000000000}
	cases["Zustand angeblich riesig"] = ["broken", JSON.stringify(d)]
	# Zustand auspacken, verformen, wieder einpacken: Die Prüfung des Stands muss es merken.
	for bad in ["building", "islander", "res", "phase"]:
		d = good.duplicate(true)
		var st: Dictionary = d.game.state
		st["n"] = int(st.n)
		var s := NetArchipel.unpack(st)
		match bad:
			"building":
				s.buildings["9999"] = {"player": 0, "city": false}
			"islander":
				s.islanders[0]["home"] = 9999
			"res":
				s.players[0].res[0] = -5
			"phase":
				s["phase"] = "over"
		d.game["state"] = NetArchipel.pack(s)
		cases["Zustand verformt (%s)" % bad] = ["broken", JSON.stringify(d)]
	for name in cases:
		_put(str(cases[name][1]))
		var info := BSave.info()
		eq(info.status, str(cases[name][0]), name)
		check(BSave.read().is_empty(), "%s: nichts wird geladen" % name)
	# Eine unlesbare Datei wird nie überschrieben: Der nächste Stand legt sie beiseite.
	_put("kaputt")
	eq(BSave.write(g, "standard", SEATS, OPTS), "", "Schreiben über einer kaputten Datei")
	eq(FileAccess.get_file_as_string(BSave.path() + ".broken"), "kaputt", "die kaputte Datei bleibt erhalten")
	eq(BSave.info().status, "ok", "der neue Stand ist ladbar")


func test_delete() -> void:
	var g := _new_game(51)
	_play(g, 300)
	BSave.write(g, "standard", SEATS, OPTS)
	_play(g, 500)
	BSave.write(g, "standard", SEATS, OPTS)
	check(BSave.exists() and FileAccess.file_exists(BSave.path() + ".bak"), "Stand und Sicherung liegen vor")
	BSave.delete()
	check(not BSave.exists(), "nach dem Löschen liegt nichts mehr vor")
	eq(BSave.info().status, "empty", "und nichts ist ladbar")
