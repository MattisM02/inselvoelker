extends SceneTree
## Test der Tier-Bibliothek. Lädt nur die eigenen Dateien (und das Gerüst der Figuren) und die Vorschau-Szene.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/tiere/tiere_test.gd

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
const Vier = preload("res://scripts/aufbau/inhalt/tiere/tier_vier.gd")
const Klein = preload("res://scripts/aufbau/inhalt/tiere/tier_klein.gd")
const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")

## In der LIESMICH dokumentiert: Diese Nummern dürfen sich nie ändern, neue kommen hinten an.
const FEST := {
	"vier": ["stehen", "gehen", "aesen", "sichern", "liegen", "fliehen"],  # i18n: aus
	"klein": ["sitzen", "hoppeln", "fressen", "maennchen", "fliehen"],  # i18n: aus
}
## Der Shader folgt höchstens sechs Gelenken bis zur Wurzel.
const KETTE := 6

var _fehler := 0
var _geprueft := 0


func _initialize() -> void:
	_lauf.call_deferred()


func _ok(bedingung: bool, text: String) -> void:
	_geprueft += 1
	if not bedingung:
		_fehler += 1
		printerr("FEHLER: ", text)


func _lauf() -> void:
	_test_katalog()
	for art in Art.arten():
		_test_posen(art)
		_test_netz(art)
	_test_fuesse()
	_test_leben()
	_test_rudel_und_raeuber()
	await _test_demo()
	if _fehler == 0:
		print("TIERE-TEST OK (%d Prüfungen, %d Arten)" % [_geprueft, Art.arten().size()])
	else:
		printerr("TIERE-TEST: %d von %d Prüfungen fehlgeschlagen" % [_fehler, _geprueft])
	quit(1 if _fehler > 0 else 0)


func _test_katalog() -> void:
	var fest := {Vier: FEST.vier, Klein: FEST.klein}
	for m in fest:
		var soll: Array = fest[m]
		for i in soll.size():
			_ok(m.NAMEN[i] == soll[i], "Tätigkeit %d heißt %s statt %s" % [i, m.NAMEN[i], soll[i]])  # i18n: aus
	for m in Art.MODULE:
		_ok(m.TEMPO.size() == m.NAMEN.size(), "TEMPO passt nicht zu NAMEN")  # i18n: aus
		for nr in m.RUHE + [m.GANG, m.FLUCHT, m.WACH]:
			_ok(int(nr) >= 0 and int(nr) < m.NAMEN.size(), "Tätigkeit %s gibt es nicht" % nr)  # i18n: aus
	_ok(Art.arten().size() >= 16, "Nur %d Arten im Katalog" % Art.arten().size())  # i18n: aus
	for raum in Art.LEBENSRAUM:
		for e in Art.LEBENSRAUM[raum]:
			_ok(Art.gibt(str(e[0])), "%s: Art %s fehlt im Katalog" % [raum, e[0]])  # i18n: aus
	for jaeger in Art.RAEUBER:
		for beute in Art.RAEUBER[jaeger]:
			_ok(Art.gibt(jaeger) and Art.gibt(beute), "Räuber %s oder Beute %s fehlt" % [jaeger, beute])  # i18n: aus
	for art in Art.arten():
		var m := Art.modul(art)
		_ok(Art.nummer(art, m.NAMEN[m.FLUCHT]) == m.FLUCHT, "%s: nummer() findet die Flucht nicht" % art)  # i18n: aus
		_ok(Art.schritt(art, m.GANG) > 0.0 and Art.schritt(art, m.FLUCHT) > Art.schritt(art, m.GANG), "%s: Schrittlängen" % art)  # i18n: aus
		var gang: float = Art.schritt(art, m.GANG) * Art.tempo(art, m.GANG) / TAU
		var flucht: float = Art.schritt(art, m.FLUCHT) * Art.tempo(art, m.FLUCHT) / TAU
		_ok(gang > 0.05 and gang < 2.0, "%s geht %.2f m/s" % [art, gang])  # i18n: aus
		_ok(flucht > gang * 2.0 and flucht < 9.0, "%s flieht mit %.2f m/s (geht %.2f)" % [art, flucht, gang])  # i18n: aus
		_ok(Art.hoehe(art) > 0.03 and Art.hoehe(art) < 2.5 and Art.laenge(art) > 0.05, "%s: Maße" % art)  # i18n: aus
		_ok(Art.material(art) == Art.material(art) and Art.material(art).shader != null, "%s: Material" % art)  # i18n: aus


## Jede Tätigkeit: endliche Werte, geschlossene Schleife ohne Sprung, Gelenkkette kurz genug für den Shader.
func _test_posen(art: String) -> void:
	var rig := Art.rig(art)
	var n: int = (rig.gelenke as Array).size()
	var anims: int = (rig.namen as Array).size()
	var bild := FigRig.posen_bild(rig)
	_ok(bild.get_width() == FigRig.PROBEN * (n + 1) and bild.get_height() == anims, "%s: Posen-Textur falsch groß" % art)  # i18n: aus
	for j in n:
		var elter := int(rig.gelenke[j][1])
		_ok(elter < j, "%s: Gelenk %d hängt an späterem Gelenk %d" % [art, j, elter])  # i18n: aus
		var tiefe := 1
		while elter >= 0:
			tiefe += 1
			elter = int(rig.gelenke[elter][1])
		_ok(tiefe <= KETTE, "%s: Gelenk %d hängt %d tief" % [art, j, tiefe])  # i18n: aus
	var hoch: float = Art.hoehe(art)
	for nr in anims:
		var groesster := 0.0
		var vorher := FigRig.pose(rig, nr, float(FigRig.PROBEN - 1) / FigRig.PROBEN)
		for s in FigRig.PROBEN:
			var p := FigRig.pose(rig, nr, float(s) / FigRig.PROBEN)
			for j in n:
				var e: Vector3 = p.d[j]
				_ok(e.is_finite() and e.length() < 7.0, "%s/%s: Gelenk %d unendlich oder verdreht" % [art, rig.namen[nr], j])  # i18n: aus
				groesster = maxf(groesster, (e - (vorher.d[j] as Vector3)).length())
			_ok(p.ort.is_finite() and p.ort.length() < maxf(hoch, 0.3) * 1.2, "%s/%s: Versatz zu groß" % [art, rig.namen[nr]])  # i18n: aus
			groesster = maxf(groesster, (p.ort - vorher.ort).length() / maxf(hoch, 0.1) * 2.0)
			vorher = p
		_ok(groesster < 1.3, "%s/%s: Sprung von %.2f zwischen zwei Stützstellen" % [art, rig.namen[nr], groesster])  # i18n: aus


func _test_netz(art: String) -> void:
	var mesh := Art.netz(art)
	var rig := Art.rig(art)
	var n: int = (rig.gelenke as Array).size()
	_ok(mesh == Art.netz(art), "%s: Mesh wird nicht wiederverwendet" % art)  # i18n: aus
	var flaechen := FigNetz.flaechen(mesh)
	_ok(flaechen > 40 and flaechen < 900, "%s hat %d Flächen" % [art, flaechen])  # i18n: aus
	var arrays := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var gut := arrays[Mesh.ARRAY_COLOR] != null and arrays[Mesh.ARRAY_TEX_UV2] != null
	for u in uv:
		if u.x < -0.01 or u.x > n - 0.5 or u.y < -0.01 or u.y > 3.01:
			gut = false
	_ok(gut, "%s: Ecken ohne Farbe oder mit falschem Gelenk" % art)  # i18n: aus
	# Ruhepose: steht auf dem Boden, nicht darunter, und passt zu den gemeldeten Maßen.
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tief := INF
	var oben := -INF
	for p in verts:
		tief = minf(tief, p.y)
		oben = maxf(oben, p.y)
	var hoch: float = Art.hoehe(art)
	_ok(absf(tief) < hoch * 0.06 + 0.005, "%s: tiefste Ecke bei %.3f statt am Boden" % [art, tief])  # i18n: aus
	_ok(oben > hoch * 0.7 and oben < hoch * 2.6, "%s: %.2f hoch, gemeldet %.2f" % [art, oben, hoch])  # i18n: aus
	_ok(mesh.custom_aabb.size.y > oben, "%s: Rahmen zu klein für die Bewegung" % art)  # i18n: aus


## Im Gang steht immer ein Hufpaar am Boden (kein Schweben, kein Versinken).
func _test_fuesse() -> void:
	for art in Vier.ARTEN:
		var a := Vier.art(art)
		var rig := Vier.rig(art)
		var b: float = a.breit
		var zv: float = float(a.lang) * 0.5
		var hufe := [[Vier.VL2, Vector3(b, 0, zv)], [Vier.VR2, Vector3(-b, 0, zv)], [Vier.HL2, Vector3(b, 0, -zv)], [Vier.HR2, Vector3(-b, 0, -zv)]]
		var schlimm := 0.0
		for s in FigRig.PROBEN:
			var tief := INF
			for e in hufe:
				tief = minf(tief, FigRig.punkt(rig, Vier.GEHEN, float(s) / FigRig.PROBEN, e[0], e[1]).y)
			schlimm = maxf(schlimm, absf(tief))
		_ok(schlimm < float(a.h) * 0.03, "%s: Hufe %.3f vom Boden im Gang" % [art, schlimm])  # i18n: aus


func _gezeichnet(leben: TierLeben) -> int:
	var n := 0
	for kind in leben.get_children():
		n += (kind as MultiMeshInstance3D).multimesh.visible_instance_count
	return n


func _test_leben() -> void:
	var leben := TierLeben.new()
	leben.keim = 7
	leben.boden = func(_x: float, _z: float) -> float: return 0.5
	root.add_child(leben)
	var schreck: Array = []
	leben.aufgescheucht.connect(func(id: int) -> void: schreck.append(id))
	var mitte := Vector3(40, 0, 40)
	var alle: Array = []
	for raum in Art.LEBENSRAUM:
		alle.append_array(leben.besiedle(raum, mitte, 14.0))
	_ok(alle.size() == leben.anzahl() and alle.size() >= 20, "besiedle() setzt %d Tiere" % alle.size())  # i18n: aus
	# Zwei Minuten ungestört: alle bleiben im Revier, niemand flieht, jede Art wandert einmal.
	var gewandert := {}
	for i in 1200:
		leben.schritt(0.1)
		for id in alle:
			if leben.zustand(id) == "gang":  # i18n: aus
				gewandert[leben.art_von(id)] = true
	# Nur die Beute des Fuchses darf in dieser Zeit aufschrecken.
	var beute: Array = Art.RAEUBER.fuchs
	for id in schreck:
		_ok(leben.art_von(id) in beute, "%s flieht ohne Grund" % leben.art_von(id))  # i18n: aus
	_ok(_gezeichnet(leben) == leben.anzahl(), "%d von %d Tieren gezeichnet" % [_gezeichnet(leben), leben.anzahl()])  # i18n: aus
	for id in alle:
		var ort: Vector3 = leben.ort(id)
		_ok(ort.is_finite() and Vector2(ort.x - mitte.x, ort.z - mitte.z).length() < 22.0, "%s wandert aus dem Revier: %s" % [leben.art_von(id), ort])  # i18n: aus
		_ok(is_equal_approx(ort.y, 0.5), "%s steht nicht auf dem Boden" % leben.art_von(id))  # i18n: aus
		_ok(gewandert.has(leben.art_von(id)), "%s wandert nie" % leben.art_von(id))  # i18n: aus
	# Ein Störer mitten im Revier: scheue Tiere in seiner Nähe fliehen und sind danach weiter weg, zahme bleiben.
	var vorher := {}
	for id in alle:
		vorher[id] = leben.ort(id).distance_to(mitte)
	leben.stoerer = [mitte]
	schreck.clear()
	var geflohen := {}
	for i in 30:
		leben.schritt(0.1)
		for id in alle:
			if leben.zustand(id) == "flucht":  # i18n: aus
				geflohen[id] = true
	for id in alle:
		var w: Dictionary = Art.werte(leben.art_von(id))
		if w.zahm:
			_ok(not geflohen.has(id), "Zahmes Tier %s flieht" % leben.art_von(id))  # i18n: aus
		elif float(vorher[id]) < float(w.scheu) * 0.8:
			_ok(geflohen.has(id), "%s flieht nicht (Abstand %.1f, scheu %.1f)" % [leben.art_von(id), vorher[id], w.scheu])  # i18n: aus
			_ok(leben.ort(id).distance_to(mitte) > float(vorher[id]), "%s flieht nicht weg vom Störer" % leben.art_von(id))  # i18n: aus
	for id in geflohen:
		_ok(id in schreck, "aufgescheucht fehlt für %s" % leben.art_von(id))  # i18n: aus
	_ok(not geflohen.is_empty(), "Niemand flieht vor dem Störer")  # i18n: aus
	# Der Störer geht: alle beruhigen sich wieder.
	leben.stoerer = []
	for i in 300:
		leben.schritt(0.1)
	for id in alle:
		_ok(leben.zustand(id) != "flucht" or leben.art_von(id) in beute, "%s flieht noch 30 s nach der Störung" % leben.art_von(id))  # i18n: aus
	# begehbar: niemand wählt ein gesperrtes Ziel.
	leben.raeume()
	leben.begehbar = func(x: float, _z: float) -> bool: return x >= 0.0
	var rehe: Array = leben.rudel("reh", Vector3(1.5, 0, 0), 6.0, 5)  # i18n: aus
	for i in 1500:
		leben.schritt(0.1)
	for id in rehe:
		_ok(leben.ort(id).x > -0.5, "Reh steht im gesperrten Gebiet: %s" % leben.ort(id))  # i18n: aus
	# Festhalten und freigeben, entfernen.
	leben.spiele(rehe[0], "liegen", 0.0)  # i18n: aus
	leben.schritt(0.1)
	_ok(leben.taetigkeit(rehe[0]) == Vier.LIEGEN, "spiele() setzt die Tätigkeit nicht")  # i18n: aus
	leben.scheuche(leben.ort(rehe[0]), 3.0)
	_ok(leben.taetigkeit(rehe[0]) == Vier.LIEGEN, "Festgehaltenes Tier lässt sich aufscheuchen")  # i18n: aus
	leben.frei(rehe[0])
	leben.entferne(rehe[1])
	leben.schritt(0.1)
	_ok(not leben.gibt(rehe[1]) and _gezeichnet(leben) == 4, "Entferntes Tier ist noch da")  # i18n: aus
	leben.queue_free()


func _test_rudel_und_raeuber() -> void:
	var leben := TierLeben.new()
	leben.keim = 3
	root.add_child(leben)
	# Ein Reh am Rand sieht den Störer, das ganze Rudel flieht mit.
	var rehe: Array = []
	for i in 4:
		rehe.append(leben.tier("reh", Vector3(i * 3.0, 0, 0), 5.0, 99))  # i18n: aus
	leben.stoerer = [Vector3(-4, 0, 0)]
	var geflohen := {}
	for i in 15:
		leben.schritt(0.1)
		for id in rehe:
			if leben.zustand(id) == "flucht":  # i18n: aus
				geflohen[id] = true
	_ok(geflohen.size() == 4, "Nur %d von 4 Rehen des Rudels fliehen" % geflohen.size())  # i18n: aus
	leben.raeume()
	leben.stoerer = []
	# Der Hase weicht dem Fuchs, der Fuchs bleibt ruhig, das Reh stört er nicht.
	var fuchs: int = leben.tier("fuchs", Vector3.ZERO, 0.5)  # i18n: aus
	var hase: int = leben.tier("hase", Vector3(1.5, 0, 0), 3.0)  # i18n: aus
	var reh: int = leben.tier("reh", Vector3(-2.5, 0, 0), 0.5)  # i18n: aus
	var hase_flieht := false
	var andere := false
	for i in 20:
		leben.schritt(0.1)
		hase_flieht = hase_flieht or leben.zustand(hase) == "flucht"  # i18n: aus
		andere = andere or leben.zustand(fuchs) == "flucht" or leben.zustand(reh) == "flucht"  # i18n: aus
	_ok(hase_flieht, "Der Hase flieht nicht vor dem Fuchs")  # i18n: aus
	_ok(not andere, "Fuchs oder Reh fliehen ohne Grund")  # i18n: aus
	_ok(leben.tier("drache", Vector3.ZERO) == 0, "Unbekannte Art wird angelegt")  # i18n: aus
	leben.queue_free()


## Die Vorschau lädt, zeigt jeden Lebensraum mit Beschriftung unter dem Bild und hält die Tiere in ihrer Welt.
func _test_demo() -> void:
	var szene: PackedScene = load("res://scenes/aufbau/demo_tiere.tscn")  # i18n: aus
	_ok(szene != null, "Vorschau-Szene lädt nicht")  # i18n: aus
	if szene == null:
		return
	var demo: Node = szene.instantiate()
	root.add_child(demo)
	await process_frame
	_ok(demo.leben.anzahl() >= 20, "Vorschau zeigt nur %d Tiere" % demo.leben.anzahl())  # i18n: aus
	var streifen: Control = demo.get_node("Streifen")  # i18n: aus
	var bild: Control = demo.get_node("Bild")  # i18n: aus
	_ok(streifen.get_global_rect().position.y >= bild.get_global_rect().end.y - 0.5, "Beschriftung liegt über dem Bild")  # i18n: aus
	var gesehen := {}
	for i in demo.ORTE.size():
		demo.zeige(i)
		_ok(demo.get_node("Streifen/Beschriftung").text.begins_with(str(demo.ORTE[i][1])), "Beschriftung zu Lebensraum %d fehlt" % i)  # i18n: aus
		for k in 60:
			demo.leben.schritt(0.1)
			demo.schar.schritt(0.1)
			await process_frame
	for id in demo.leben.ids():
		gesehen[demo.leben.art_von(id)] = true
		var ort: Vector3 = demo.leben.ort(id)
		_ok(ort.is_finite() and absf(ort.x) < 66.0 and absf(ort.z) < 42.0, "%s läuft aus der Welt: %s" % [demo.leben.art_von(id), ort])  # i18n: aus
	for art in Art.arten():
		_ok(gesehen.has(art), "Die Vorschau zeigt %s nicht" % art)  # i18n: aus
		_ok(demo.TITEL.has(art), "Die Vorschau hat keinen Titel für %s" % art)  # i18n: aus
	demo.queue_free()
	await process_frame
