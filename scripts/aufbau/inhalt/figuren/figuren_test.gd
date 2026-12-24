extends SceneTree
## Test der Figuren-Bibliothek. Lädt nur die eigenen Dateien und die Vorschau-Szene.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/figuren/figuren_test.gd

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")

## Mit dem Aufbau abgestimmt: Diese Nummern dürfen sich nie ändern.
const FEST: Array = ["warten", "gehen", "axt", "tragen", "hacke", "spaten", "sichel", "schere", "hammer", "wache", "marsch", "ueben"]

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
	_test_nummern()
	for rig in [P.rig(), T.schaf(), T.vogel()]:
		_test_posen(rig)
	_test_fuesse()
	_test_werkzeug()
	_test_netze()
	_test_schar()
	await _test_demo()
	if _fehler == 0:
		print("FIGUREN-TEST OK (%d Prüfungen)" % _geprueft)
	else:
		printerr("FIGUREN-TEST: %d von %d Prüfungen fehlgeschlagen" % [_fehler, _geprueft])
	quit(1 if _fehler > 0 else 0)


func _test_nummern() -> void:
	for i in FEST.size():
		_ok(P.NAMEN[i] == FEST[i], "Tätigkeit %d heißt %s statt %s" % [i, P.NAMEN[i], FEST[i]])  # i18n: aus
	_ok(P.TEMPO.size() == P.NAMEN.size(), "TEMPO passt nicht zu NAMEN")  # i18n: aus
	_ok(T.SCHAF_TEMPO.size() == T.SCHAF_NAMEN.size(), "SCHAF_TEMPO passt nicht zu SCHAF_NAMEN")  # i18n: aus
	_ok(T.VOGEL_TEMPO.size() == T.VOGEL_NAMEN.size(), "VOGEL_TEMPO passt nicht zu VOGEL_NAMEN")  # i18n: aus
	for nr in P.SCHRITT:
		_ok(float(P.SCHRITT[nr]) > 0.0 and int(nr) < P.NAMEN.size(), "SCHRITT %s" % nr)  # i18n: aus
	for nr in P.RUHE:
		_ok(int(nr) < P.NAMEN.size(), "RUHE %s" % nr)  # i18n: aus


## Jede Tätigkeit: endliche Werte, geschlossene Schleife ohne Sprung, Textur in der erwarteten Größe.
func _test_posen(rig: Dictionary) -> void:
	var n: int = (rig.gelenke as Array).size()
	var anims: int = (rig.namen as Array).size()
	var bild := FigRig.posen_bild(rig)
	_ok(bild.get_width() == FigRig.PROBEN * (n + 1) and bild.get_height() == anims, "%s: Posen-Textur falsch groß" % rig.name)  # i18n: aus
	_ok(FigRig.rig_bild(rig).get_width() == n, "%s: Rig-Textur falsch groß" % rig.name)  # i18n: aus
	for j in n:
		var elter := int(rig.gelenke[j][1])
		_ok(elter < j, "%s: Gelenk %d hängt an späterem Gelenk %d" % [rig.name, j, elter])  # i18n: aus
	for nr in anims:
		var groesster := 0.0
		var vorher := FigRig.pose(rig, nr, float(FigRig.PROBEN - 1) / FigRig.PROBEN)
		for s in FigRig.PROBEN:
			var p := FigRig.pose(rig, nr, float(s) / FigRig.PROBEN)
			for j in n:
				var e: Vector3 = p.d[j]
				_ok(e.is_finite() and e.length() < 7.0, "%s/%s: Gelenk %d unendlich oder verdreht" % [rig.name, rig.namen[nr], j])  # i18n: aus
				groesster = maxf(groesster, (e - (vorher.d[j] as Vector3)).length())
			_ok(p.ort.is_finite() and p.ort.length() < 1.0, "%s/%s: Versatz zu groß" % [rig.name, rig.namen[nr]])  # i18n: aus
			groesster = maxf(groesster, (p.ort - vorher.ort).length() * 4.0)
			vorher = p
		_ok(groesster < 1.3, "%s/%s: Sprung von %.2f zwischen zwei Stützstellen" % [rig.name, rig.namen[nr], groesster])  # i18n: aus


## Tiefster Punkt beider Stiefelsohlen: Wer steht oder geht, steht auf dem Boden (nicht darin, nicht darüber).
func _test_fuesse() -> void:
	var rig := P.rig()
	var sohle: Array = [Vector3(0, 0, -0.095), Vector3(0, 0, 0.175)]
	var luft := {P.JUBELN: 0.22, P.LAUFEN: 0.12}
	for nr in P.NAMEN.size():
		if nr == P.SITZEN:
			continue
		var tief := 9.0
		var hoch := -9.0
		for s in FigRig.PROBEN:
			var t := float(s) / FigRig.PROBEN
			var unten := 9.0
			for seite in [[P.SL, 0.11], [P.SR, -0.11]]:
				for punkt in sohle:
					unten = minf(unten, FigRig.punkt(rig, nr, t, seite[0], punkt + Vector3(seite[1], 0, 0)).y)
			tief = minf(tief, unten)
			hoch = maxf(hoch, unten)
		_ok(tief > -0.002, "%s: Stiefel %.3f im Boden" % [P.NAMEN[nr], tief])  # i18n: aus
		_ok(hoch < 0.002 + float(luft.get(nr, 0.0)), "%s: schwebt %.3f über dem Boden" % [P.NAMEN[nr], hoch])  # i18n: aus


func _test_werkzeug() -> void:
	var rig := P.rig()
	var soll := {P.AXT: P.WZ_AXT, P.HACKE: P.WZ_HACKE, P.SPATEN: P.WZ_SPATEN, P.SICHEL: P.WZ_SICHEL, P.SCHERE: P.WZ_SCHERE, P.HAMMER: P.WZ_HAMMER, P.SAEEN: P.WZ_SAAT, P.TRAGEN: P.WZ_KIEPE}
	for nr in P.NAMEN.size():
		for s in FigRig.PROBEN:
			var p := FigRig.pose(rig, nr, float(s) / FigRig.PROBEN)
			_ok(p.wz == int(soll.get(nr, 0)), "%s zeigt Werkzeug %d" % [P.NAMEN[nr], p.wz])  # i18n: aus
	# Der Speer der Wache steht senkrecht, sein Fuß am Boden.
	for s in FigRig.PROBEN:
		var xf := FigRig.gelenk_xf(rig, P.WACHE, float(s) / FigRig.PROBEN, P.HR)
		var stiel := xf.basis * Vector3(0, 0, 1)
		_ok(stiel.y > 0.985, "Wache: Speer steht schief (%.3f)" % stiel.y)  # i18n: aus
		var fuss := xf * Vector3(-P.SCHULTER, 0.56, -0.76)
		_ok(absf(fuss.y) < 0.12, "Wache: Speerfuß bei %.3f" % fuss.y)  # i18n: aus


## Jedes Modell: eine Fläche, ein Material möglich, Gelenke und Werkzeuge gültig, Low Poly.
func _test_netze() -> void:
	var netze := {}
	for form in FigNetz.FORMEN:
		netze["insulaner_" + form] = [FigNetz.insulaner(Color("#E07A2E"), form), P.GELENKE.size(), 1500]
		netze["kleid_" + form] = [FigNetz.insulaner(Color("#76132F"), form, "kleid"), P.GELENKE.size(), 1500]
		netze["waechter_" + form] = [FigNetz.waechter(Color("#2F62AE"), form), P.GELENKE.size(), 1500]
	for r in 5:
		netze["last_%d" % r] = [FigNetz.last(r), P.GELENKE.size(), 300]
	netze["schaf"] = [FigNetz.schaf(), T.SCHAF_GELENKE.size(), 700]
	netze["vogel"] = [FigNetz.vogel(), T.VOGEL_GELENKE.size(), 300]
	for name in netze:
		var mesh: ArrayMesh = netze[name][0]
		_ok(mesh.get_surface_count() == 1, "%s: mehr als eine Fläche" % name)  # i18n: aus
		var flaechen := FigNetz.flaechen(mesh)
		_ok(flaechen > 8 and flaechen <= int(netze[name][2]), "%s: %d Dreiecke" % [name, flaechen])  # i18n: aus
		var arrays := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var gut := uv.size() > 0 and uv2.size() == uv.size() and arrays[Mesh.ARRAY_COLOR] != null
		for i in uv.size():
			gut = gut and uv[i].x >= 0.0 and uv[i].x < float(netze[name][1]) and uv[i].y >= 0.0 and uv[i].y <= 3.0
			gut = gut and uv2[i].x >= 0.0 and uv2[i].x <= float(P.WZ_KIEPE)
		_ok(gut, "%s: Gelenk, Maske oder Werkzeug einer Ecke ungültig" % name)  # i18n: aus
		var rand := mesh.get_aabb()
		_ok(rand.position.y > -0.02, "%s: reicht in der Ruhepose unter den Boden" % name)  # i18n: aus
	var hoch := FigNetz.insulaner(Color("#E07A2E"), "circle").get_aabb().end.y
	_ok(hoch > 1.6 and hoch < 2.0, "Insulaner ist %.2f hoch" % hoch)  # i18n: aus
	_ok(FigNetz.insulaner(Color("#E07A2E"), "circle") == FigNetz.insulaner(Color("#E07A2E"), "circle"), "Mesh wird nicht wiederverwendet")  # i18n: aus


func _test_schar() -> void:
	var schar := FigSchar.new()
	root.add_child(schar)
	var angekommen: Array = []
	schar.angekommen.connect(func(id: int) -> void: angekommen.append(id))
	var a := schar.insulaner(Color("#E07A2E"), "circle")
	var b := schar.waechter(Color("#2F62AE"), "square")
	var c := schar.schaf()
	var d := schar.vogel()
	schar.setze(a, Vector3(1, 0, 1), 0.0)
	schar.gehe(a, Vector3(1, 0, 3))
	schar.spiele(b, "wache")
	schar.spiele(c, T.S_GRASEN)
	schar.ruhe(d)
	schar.last(a, 2)
	for i in 240:
		schar.schritt(1.0 / 60.0)
	_ok(angekommen == [a], "Insulaner meldet seine Ankunft nicht genau einmal: %s" % [angekommen])  # i18n: aus
	_ok(schar.ort(a).distance_to(Vector3(1, 0, 3)) < 0.001, "Insulaner steht nicht am Ziel")  # i18n: aus
	_ok(not schar.unterwegs(a), "Insulaner ist noch unterwegs")  # i18n: aus
	_ok(schar.taetigkeit(b) == P.WACHE and schar.taetigkeit(c) == T.S_GRASEN, "Tätigkeit nach Namen oder Nummer falsch")  # i18n: aus
	var sichtbar := 0
	for kind in schar.get_children():
		sichtbar += (kind as MultiMeshInstance3D).multimesh.visible_instance_count
	_ok(sichtbar == 4, "%d statt 4 Figuren gezeichnet" % sichtbar)  # i18n: aus
	# Viele Figuren: das MultiMesh wächst mit.
	for i in 200:
		schar.setze(schar.insulaner(Color("#E07A2E"), "circle"), Vector3(i, 0, 0))
	schar.schritt(0.1)
	_ok(schar.anzahl() == 204, "Schar zählt falsch")  # i18n: aus
	sichtbar = 0
	for kind in schar.get_children():
		sichtbar += (kind as MultiMeshInstance3D).multimesh.visible_instance_count
	_ok(sichtbar == 204, "%d statt 204 Figuren gezeichnet" % sichtbar)  # i18n: aus
	schar.entferne(a)
	schar.schritt(0.1)
	_ok(not schar.gibt(a), "Entfernte Figur ist noch da")  # i18n: aus
	schar.queue_free()


## Die Vorschau lädt, führt jede Tätigkeit einmal vor und hält alle Figuren im Bild.
func _test_demo() -> void:
	var szene: PackedScene = load("res://scenes/aufbau/demo_figuren.tscn")
	_ok(szene != null, "Vorschau-Szene lädt nicht")  # i18n: aus
	if szene == null:
		return
	var demo: Node = szene.instantiate()
	root.add_child(demo)
	await process_frame
	_ok(demo.schar.anzahl() == 8 + 4 + 7 + 5, "Vorschau zeigt %d Figuren" % demo.schar.anzahl())  # i18n: aus
	_ok(demo.get_node("Streifen/Beschriftung").text != "", "Beschriftung fehlt")  # i18n: aus
	var streifen: Control = demo.get_node("Streifen")  # i18n: aus
	var bild: Control = demo.get_node("Bild")  # i18n: aus
	_ok(streifen.get_global_rect().position.y >= bild.get_global_rect().end.y - 0.5, "Beschriftung liegt über dem Bild")  # i18n: aus
	for i in demo.ZIVIL.size():
		demo._zeige(i)
		for k in 40:
			demo.schar.schritt(0.05)
			await process_frame
		_ok(demo.schar.taetigkeit(demo.zivil[0]) == demo.ZIVIL[i], "Vorschau zeigt Tätigkeit %d nicht" % i)  # i18n: aus
		for id in demo.zivil + demo.wache:
			var ort: Vector3 = demo.schar.ort(id)
			_ok(absf(ort.x) < 12.0 and absf(ort.z) < 8.0, "Figur %d läuft aus dem Bild: %s" % [id, ort])  # i18n: aus
	demo.queue_free()
	await process_frame
