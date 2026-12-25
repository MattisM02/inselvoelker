extends SceneTree
## Test der Figuren-Bibliothek. Lädt nur die eigenen Dateien und die Vorschau-Szene.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/figuren/figuren_test.gd

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const FigSchar = preload("res://scripts/aufbau/inhalt/figuren/fig_schar.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")
const FigArbeit = preload("res://scripts/aufbau/inhalt/figuren/fig_arbeit.gd")
const FigGang = preload("res://scripts/aufbau/inhalt/figuren/fig_gang.gd")
const FigTruppen = preload("res://scripts/aufbau/inhalt/figuren/fig_truppen.gd")

## Mit dem Aufbau abgestimmt: Diese Nummern dürfen sich nie ändern (0..11 mit dem Kern, 12..22 mit Helden und Schar).
const FEST: Array = [
	"warten", "gehen", "axt", "tragen", "hacke", "spaten", "sichel", "schere", "hammer", "wache", "marsch", "ueben",
	"saeen", "jubeln", "umsehen", "strecken", "stirn", "sitzen", "laufen", "waffe_tragen", "angriff", "block", "winken",
	"reden", "feierabend", "bogen", "spaehen", "horn",
]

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
	_test_arbeit()
	_test_gang()
	_test_ereignisse()
	_test_augenblicke()
	_test_werkzeug()
	_test_netze()
	_test_schar()
	_test_truppen()
	await _test_demo()
	await _test_demo_truppen()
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
	_ok(P.NAMEN.size() == FEST.size(), "%d Tätigkeiten statt %d: neue hinten an FEST anhängen" % [P.NAMEN.size(), FEST.size()])  # i18n: aus
	_ok(P.nummer("reden") == P.REDEN and P.nummer("gibtsnicht") == -1, "P.nummer")  # i18n: aus
	# Jede Tätigkeit hat genau einen Weg: Löser, Arbeit oder (nur Sitzen) Gelenkwinkel.
	for nr in P.NAMEN.size():
		var wege := int(nr in P.LOESER) + int(nr in P.ARBEIT)
		_ok(wege == 1 or (wege == 0 and nr == P.SITZEN), "%s: %d Rechenwege" % [P.NAMEN[nr], wege])  # i18n: aus


## Jede Tätigkeit: endliche Werte, geschlossene Schleife ohne Sprung, Textur in der erwarteten Größe.
func _test_posen(rig: Dictionary) -> void:
	var n: int = (rig.gelenke as Array).size()
	var anims: int = (rig.namen as Array).size()
	var proben: int = rig.get("proben", FigRig.PROBEN)
	var bild := FigRig.posen_bild(rig)
	_ok(bild.get_width() == proben * (n + 1) and bild.get_height() == anims, "%s: Posen-Textur falsch groß" % rig.name)  # i18n: aus
	_ok(FigRig.rig_bild(rig).get_width() == n, "%s: Rig-Textur falsch groß" % rig.name)  # i18n: aus
	for j in n:
		var elter := int(rig.gelenke[j][1])
		_ok(elter < j, "%s: Gelenk %d hängt an späterem Gelenk %d" % [rig.name, j, elter])  # i18n: aus
	# Ein Schlag darf schnell sein, ein Sprung nicht: Grenze je Stützstelle, bei mehr Stützstellen enger.
	var grenze := 1.3 if proben <= 24 else 1.1
	for nr in anims:
		var groesster := 0.0
		var naht := 0.0
		var vorher := FigRig.pose(rig, nr, float(proben - 1) / proben)
		for s in proben:
			var p := FigRig.pose(rig, nr, float(s) / proben)
			for j in n:
				var e: Vector3 = p.d[j]
				_ok(e.is_finite() and e.length() < 9.0, "%s/%s: Gelenk %d unendlich oder verdreht" % [rig.name, rig.namen[nr], j])  # i18n: aus
				groesster = maxf(groesster, Quaternion.from_euler(e).angle_to(Quaternion.from_euler(vorher.d[j])))
				# Die Textur selbst: Der Shader mischt benachbarte Drehvektoren, sie müssen nah beieinander liegen.
				var a := bild.get_pixel(s * (n + 1) + j, nr)
				var b := bild.get_pixel(((s + 1) % proben) * (n + 1) + j, nr)
				naht = maxf(naht, Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length())
			_ok(p.ort.is_finite() and p.ort.length() < 1.0, "%s/%s: Versatz zu groß" % [rig.name, rig.namen[nr]])  # i18n: aus
			groesster = maxf(groesster, (p.ort - vorher.ort).length() * 4.0)
			vorher = p
		_ok(groesster < grenze, "%s/%s: Sprung von %.2f zwischen zwei Stützstellen" % [rig.name, rig.namen[nr], groesster])  # i18n: aus
		_ok(naht < grenze + 0.1, "%s/%s: Drehvektoren springen um %.2f" % [rig.name, rig.namen[nr], naht])  # i18n: aus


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
		for s in P.PROBEN:
			var t := float(s) / P.PROBEN
			var unten := 9.0
			for seite in [[P.FL, 0.11], [P.FR, -0.11]]:
				for punkt in sohle:
					unten = minf(unten, FigRig.punkt(rig, nr, t, seite[0], punkt + Vector3(seite[1], 0, 0)).y)
			tief = minf(tief, unten)
			hoch = maxf(hoch, unten)
		_ok(tief > -0.002, "%s: Stiefel %.3f im Boden" % [P.NAMEN[nr], tief])  # i18n: aus
		_ok(hoch < 0.002 + float(luft.get(nr, 0.0)), "%s: schwebt %.3f über dem Boden" % [P.NAMEN[nr], hoch])  # i18n: aus


## Abbau und Arbeit: Füße bleiben stehen, Hände am Stiel, der Schlag endet hart am Treffpunkt.
func _test_arbeit() -> void:
	var rig := P.rig()
	var spitze_l := Vector3(0.11, 0, 0.17)
	var tempos := {}
	for nr in P.ARBEIT:
		var name: String = P.NAMEN[nr]
		_ok(not tempos.has(P.TEMPO[nr]), "%s: Tempo %s gibt es schon bei einer anderen Arbeit" % [name, P.TEMPO[nr]])  # i18n: aus
		tempos[P.TEMPO[nr]] = true
		# Der Löser erreicht, was die Tabellen verlangen.
		var m := FigArbeit.messung(nr)
		for teil in m:
			_ok(float(m[teil]) < 0.03, "%s: %s bleibt %.3f vom Ziel" % [name, teil, m[teil]])  # i18n: aus
		if nr == P.TRAGEN:
			continue
		# Standfüße: Die Fußspitze rührt sich nicht (der linke Fuß tritt beim Graben auf das Blatt).
		for seite in [[P.FL, 1.0], [P.FR, -1.0]]:
			if nr == P.SPATEN and seite[0] == P.FL:
				continue
			var punkt := Vector3(spitze_l.x * seite[1], 0, spitze_l.z)
			var start := FigRig.punkt(rig, nr, 0.0, seite[0], punkt)
			var weit := 0.0
			for s in P.PROBEN:
				weit = maxf(weit, FigRig.punkt(rig, nr, float(s) / P.PROBEN, seite[0], punkt).distance_to(start))
			_ok(weit < 0.012, "%s: Fuß %d rutscht %.3f" % [name, seite[0], weit])  # i18n: aus
	# Tragen: Solange ein Fuß am Boden ist, läuft er genau mit dem Boden zurück.
	var weg: float = P.SCHRITT[P.TRAGEN]
	for seite in [[P.FL, 1.0], [P.FR, -1.0]]:
		var punkt := Vector3(spitze_l.x * seite[1], 0, 0)
		var schlupf := 0.0
		var am_boden := 0
		for s in P.PROBEN:
			var a := FigRig.punkt(rig, P.TRAGEN, float(s) / P.PROBEN, seite[0], punkt)
			var b := FigRig.punkt(rig, P.TRAGEN, float(s + 1) / P.PROBEN, seite[0], punkt)
			if a.y < 0.004 and b.y < 0.004:
				am_boden += 1
				schlupf = maxf(schlupf, absf((a.z - b.z) - weg / P.PROBEN))
		_ok(am_boden > P.PROBEN * 0.25, "tragen: Fuß %d steht nur %d von %d Stützstellen flach" % [seite[0], am_boden, P.PROBEN])  # i18n: aus
		_ok(schlupf < 0.003, "tragen: Fuß %d rutscht je Stützstelle %.4f" % [seite[0], schlupf])  # i18n: aus
	# Die Last ist schwer: deutlich vorgebeugt, das Becken sackt nach jedem Aufsetzen.
	var tief := 0.0
	var hoch := -1.0
	for s in P.PROBEN:
		var y := FigRig.pose(rig, P.TRAGEN, float(s) / P.PROBEN).ort.y
		tief = minf(tief, y)
		hoch = maxf(hoch, y)
	_ok(hoch - tief > 0.02 and FigRig.pose(rig, P.TRAGEN, 0.25).d[P.R].x > 0.25, "tragen: wirkt nicht schwer")  # i18n: aus


## Gang, Ruhe und Kampf (fig_gang.gd): Füße erreichen ihre Ziele; im Gang läuft ein Fuß am Boden genau mit dem
## Boden zurück; in Ruhe und Kampf steht wenigstens ein Fuß immer still.
func _test_gang() -> void:
	var rig := P.rig()
	for nr in P.LOESER:
		var name: String = P.NAMEN[nr]
		var m := FigGang.messung(nr)
		for teil in m:
			_ok(float(m[teil]) < 0.03, "%s: %s bleibt %.3f vom Ziel" % [name, teil, m[teil]])  # i18n: aus
	for nr in FigGang.GANG:
		var name: String = P.NAMEN[nr]
		var weg: float = P.SCHRITT[nr]
		for seite in [[P.FL, 0.11], [P.FR, -0.11]]:
			var schlupf := 0.0
			var am_boden := 0
			for s in P.PROBEN:
				var a := FigRig.punkt(rig, nr, float(s) / P.PROBEN, seite[0], Vector3(seite[1], 0, 0.17))
				var b := FigRig.punkt(rig, nr, float(s + 1) / P.PROBEN, seite[0], Vector3(seite[1], 0, 0.17))
				if a.y < 0.004 and b.y < 0.004:
					am_boden += 1
					schlupf = maxf(schlupf, Vector2(a.x - b.x, (a.z - b.z) - weg / P.PROBEN).length())
			_ok(am_boden > P.PROBEN * 0.2, "%s: Fuß %d steht nur %d Stützstellen am Boden" % [name, seite[0], am_boden])  # i18n: aus
			_ok(schlupf < 0.004, "%s: Fuß %d rutscht je Stützstelle %.4f" % [name, seite[0], schlupf])  # i18n: aus
		# Gewicht: Das Becken wandert seitlich über das Standbein und federt auf und ab.
		var seit := Vector2(9, -9)
		var hoch := Vector2(9, -9)
		for s in P.PROBEN:
			var o := FigRig.pose(rig, nr, float(s) / P.PROBEN).ort
			seit = Vector2(minf(seit.x, o.x), maxf(seit.y, o.x))
			hoch = Vector2(minf(hoch.x, o.y), maxf(hoch.y, o.y))
		_ok(seit.y - seit.x > 0.02 and hoch.y - hoch.x > 0.015, "%s: Becken steht starr" % name)  # i18n: aus
	for nr in [P.WARTEN, P.UMSEHEN, P.STRECKEN, P.STIRN, P.REDEN, P.FEIERABEND, P.WINKEN, P.WACHE, P.BLOCK, P.BOGEN, P.SPAEHEN, P.HORN]:
		for seite in [[P.FL, 0.11], [P.FR, -0.11]]:
			var punkt := Vector3(seite[1], 0, 0.17)
			var start := FigRig.punkt(rig, nr, 0.0, seite[0], punkt)
			var weit := 0.0
			for s in P.PROBEN:
				weit = maxf(weit, FigRig.punkt(rig, nr, float(s) / P.PROBEN, seite[0], punkt).distance_to(start))
			_ok(weit < 0.012, "%s: Fuß %d rutscht %.3f" % [P.NAMEN[nr], seite[0], weit])  # i18n: aus
	# Kampf mit Wucht: Der Stoß kommt schnell an und hält dann (wie der Aufprall der Arbeiten).
	var spitze := Vector3(-P.SCHULTER, 0.56, 1.48)
	for e in [[P.ANGRIFF, FigGang.ANGRIFF_STOSS]]:
		var ph: float = e[1]
		var da := FigRig.gelenk_xf(rig, e[0], ph, P.HR) * spitze
		var davor := FigRig.gelenk_xf(rig, e[0], ph - 1.0 / P.PROBEN, P.HR) * spitze
		var danach := FigRig.gelenk_xf(rig, e[0], ph + 1.0 / P.PROBEN, P.HR) * spitze
		_ok(davor.distance_to(da) > 0.06, "angriff: Stoß zu lahm (%.3f)" % davor.distance_to(da))  # i18n: aus
		_ok(da.distance_to(danach) < davor.distance_to(da) * 0.45, "angriff: kein harter Halt")  # i18n: aus
		_ok(da.z > 1.3, "angriff: Speer reicht nur bis %.2f" % da.z)  # i18n: aus


## Augenblicke für Gang und Kampf: auf Stützstellen, aufsteigend, je Durchlauf genau einmal gemeldet.
func _test_augenblicke() -> void:
	for nr in P.MEHR_AUGENBLICKE:
		var name: String = P.NAMEN[nr]
		var vorher := -1.0
		for e in P.MEHR_AUGENBLICKE[nr]:
			var stelle := float(e[0]) * P.PROBEN
			_ok(absf(stelle - roundf(stelle)) < 0.0001, "%s: %s liegt nicht auf einer Stützstelle" % [name, e[1]])  # i18n: aus
			_ok(float(e[0]) > vorher and float(e[0]) < 1.0, "%s: Augenblicke nicht aufsteigend" % name)  # i18n: aus
			vorher = float(e[0])
		var gezaehlt := 0
		var takt := 0.3
		for i in 700:
			var neu := takt + TAU * 3.0 / 700.0
			gezaehlt += P.augenblicke(nr, takt, neu).size()
			takt = neu
		var soll := ((P.EREIGNISSE.get(nr, []) as Array).size() + (P.MEHR_AUGENBLICKE[nr] as Array).size()) * 3
		_ok(gezaehlt == soll, "%s: %d Augenblicke in drei Durchläufen statt %d" % [name, gezaehlt, soll])  # i18n: aus
		_ok(P.alle_augenblicke(nr).size() * 3 == soll, "%s: alle_augenblicke unvollständig" % name)  # i18n: aus
	# Der Gang setzt die Ferse genau beim „tritt“ auf.
	var rig := P.rig()
	for nr in FigGang.GANG:
		var ferse := FigRig.punkt(rig, nr, 0.0, P.FL, Vector3(0.11, 0, -0.095))
		_ok(ferse.y < 0.015, "%s: linke Ferse beim Tritt %.3f über dem Boden" % [P.NAMEN[nr], ferse.y])  # i18n: aus


## Ereignisse: liegen auf Stützstellen, der Hauptschlag trifft P.TREFFER und hält dort hart an.
func _test_ereignisse() -> void:
	var rig := P.rig()
	var spiel := {P.SICHEL: 0.2, P.SCHERE: 0.1, P.SPATEN: 0.1}
	for nr in P.EREIGNISSE:
		var name: String = P.NAMEN[nr]
		_ok(nr in P.ARBEIT, "%s: Ereignisse ohne Arbeit" % name)  # i18n: aus
		var vorher := -1.0
		for e in P.EREIGNISSE[nr]:
			var stelle := float(e[0]) * P.PROBEN
			_ok(absf(stelle - roundf(stelle)) < 0.0001, "%s: %s liegt nicht auf einer Stützstelle" % [name, e[1]])  # i18n: aus
			_ok(float(e[0]) > vorher and float(e[0]) < 1.0, "%s: Ereignisse nicht aufsteigend" % name)  # i18n: aus
			vorher = float(e[0])
	for nr in P.AUFPRALL:
		var name: String = P.NAMEN[nr]
		var ph: float = P.AUFPRALL[nr]
		_ok(is_equal_approx(ph, float(P.EREIGNISSE[nr][0][0])), "%s: AUFPRALL ist nicht das erste Ereignis" % name)  # i18n: aus
		var punkt: Vector3 = P.WZ_SPITZE[nr]
		var da := FigRig.gelenk_xf(rig, nr, ph, P.HR) * punkt
		var soll: Vector3 = P.TREFFER[nr]
		_ok(da.distance_to(soll) < float(spiel.get(nr, 0.03)), "%s: Werkzeug bei %s statt %s" % [name, da, soll])  # i18n: aus
		if nr in [P.AXT, P.HACKE, P.HAMMER, P.SPATEN]:
			# Anlauf, Halt: in der Stützstelle vor dem Aufprall schnell, danach fast still.
			var davor := FigRig.gelenk_xf(rig, nr, ph - 1.0 / P.PROBEN, P.HR) * punkt
			var danach := FigRig.gelenk_xf(rig, nr, ph + 1.0 / P.PROBEN, P.HR) * punkt
			var rein := davor.distance_to(da)
			var raus := da.distance_to(danach)
			_ok(rein > 0.04, "%s: Schlag kommt mit %.3f je Stützstelle zu lahm an" % [name, rein])  # i18n: aus
			_ok(raus < rein * 0.45, "%s: kein harter Halt (%.3f hinein, %.3f hinaus)" % [name, rein, raus])  # i18n: aus
	# Der Helfer meldet jedes Ereignis genau einmal je Durchlauf, auch in kleinen Schritten und über das Ende hinweg.
	for nr in P.EREIGNISSE:
		var gezaehlt := 0
		var takt := 0.3
		for i in 700:
			var neu := takt + TAU * 3.0 / 700.0
			gezaehlt += P.ereignisse(nr, takt, neu).size()
			takt = neu
		_ok(gezaehlt == (P.EREIGNISSE[nr] as Array).size() * 3, "%s: %d Ereignisse in drei Durchläufen" % [P.NAMEN[nr], gezaehlt])  # i18n: aus
	_ok(P.ereignisse(P.WARTEN, 0.0, 99.0).is_empty(), "warten meldet Ereignisse")  # i18n: aus


func _test_werkzeug() -> void:
	var rig := P.rig()
	var soll := {P.AXT: P.WZ_AXT, P.HACKE: P.WZ_HACKE, P.SPATEN: P.WZ_SPATEN, P.SICHEL: P.WZ_SICHEL, P.SCHERE: P.WZ_SCHERE, P.HAMMER: P.WZ_HAMMER, P.SAEEN: P.WZ_SAAT, P.TRAGEN: P.WZ_KIEPE}
	soll[P.HORN] = P.WZ_HORN
	for nr in P.NAMEN.size():
		for s in P.PROBEN:
			var p := FigRig.pose(rig, nr, float(s) / P.PROBEN)
			if nr == P.BOGEN:
				continue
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
		netze["insulaner_" + form] = [FigNetz.insulaner(Color("#E07A2E"), form), P.GELENKE.size(), 2100]
		netze["kleid_" + form] = [FigNetz.insulaner(Color("#76132F"), form, "kleid"), P.GELENKE.size(), 2100]
		netze["waechter_" + form] = [FigNetz.waechter(Color("#2F62AE"), form), P.GELENKE.size(), 2100]
		for key in FigNetz.TRUPPEN:
			netze["%s_%s" % [key, form]] = [FigNetz.truppe(key, Color("#76132F"), form), P.GELENKE.size(), 2300]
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
			gut = gut and uv2[i].x >= 0.0 and uv2[i].x <= float(P.WZ_MAX)
		_ok(gut, "%s: Gelenk, Maske oder Werkzeug einer Ecke ungültig" % name)  # i18n: aus
		# Web/iPad (GLES3): Die Farbe muss roh in CUSTOM0 stecken, COLOR allein wird dort schwarz (Instanzfarbe 0).
		var roh = arrays[Mesh.ARRAY_CUSTOM0]
		var farbig: bool = roh != null and (roh as PackedByteArray).size() == uv.size() * 4
		if farbig:
			for i in range(3, (roh as PackedByteArray).size(), 4):
				farbig = farbig and (roh as PackedByteArray)[i] == 255
		_ok(farbig, "%s: Farbe fehlt in CUSTOM0 (Web zeigt die Figur schwarz)" % name)  # i18n: aus
		var rand := mesh.get_aabb()
		_ok(rand.position.y > -0.02, "%s: reicht in der Ruhepose unter den Boden" % name)  # i18n: aus
	var hoch := FigNetz.insulaner(Color("#E07A2E"), "circle").get_aabb().end.y
	_ok(hoch > 1.6 and hoch < 2.0, "Insulaner ist %.2f hoch" % hoch)  # i18n: aus
	_ok(FigNetz.insulaner(Color("#E07A2E"), "circle") == FigNetz.insulaner(Color("#E07A2E"), "circle"), "Mesh wird nicht wiederverwendet")  # i18n: aus
	_ok("CUSTOM0" in FigRig.SHADER and "RENDERER_COMPATIBILITY" in FigRig.SHADER, "Shader liest CUSTOM0 nicht oder rechnet im Web doppelt um")  # i18n: aus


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


## Truppen (Fassung 3): Schlüssel, Meshes, passende Tätigkeiten, der Bogenschuss und das Horn.
func _test_truppen() -> void:
	var rig := P.rig()
	var farbe := Color("#2F62AE")
	_ok(FigNetz.TRUPPEN == ["bogenschuetze", "speertraeger", "spaeher"] and FigTruppen.KEYS == FigNetz.TRUPPEN, "Schlüssel der Truppen geändert")  # i18n: aus
	_ok(FigNetz.truppe("gibtsnicht", farbe, "circle") == null, "unbekannte Truppe gibt ein Mesh")  # i18n: aus
	var wacht := FigNetz.flaechen(FigNetz.waechter(farbe, "circle"))
	for key in FigNetz.TRUPPEN:
		var m := FigNetz.truppe(key, farbe, "circle")
		_ok(m != null and m == FigNetz.truppe(key, farbe, "circle"), "%s: Mesh wird nicht gemerkt" % key)  # i18n: aus
		_ok(m != FigNetz.truppe(key, farbe, "square"), "%s: je Volk dasselbe Mesh" % key)  # i18n: aus
		var hoch := m.get_aabb().end.y
		_ok(hoch > 1.5 and hoch < 2.0, "%s ist in der Ruhepose %.2f hoch" % [key, hoch])  # i18n: aus
		_ok(m.custom_aabb.encloses(m.get_aabb()), "%s: custom_aabb umschließt das Mesh nicht" % key)  # i18n: aus
		_ok(FigNetz.flaechen(m) > wacht * 0.8, "%s: gröber als der Wächter" % key)  # i18n: aus
		var tat: Dictionary = FigTruppen.TAETIGKEIT[key]
		for anlass in ["stehen", "ruhe", "gehen", "laufen", "angriff", "jubel", "sonder"]:
			_ok(tat.has(anlass), "%s: Tätigkeit für %s fehlt" % [key, anlass])  # i18n: aus
		for anlass in tat:
			for nr in (tat[anlass] if tat[anlass] is Array else [tat[anlass]]):
				_ok(int(nr) >= 0 and int(nr) < P.NAMEN.size(), "%s: %s zeigt auf Tätigkeit %s" % [key, anlass, nr])  # i18n: aus
		_ok(P.SCHRITT.has(tat.gehen) and P.SCHRITT.has(tat.laufen), "%s: Gang ohne Schrittlänge" % key)  # i18n: aus
	# Werkzeug-Teile: Bogenschütze mit Pfeil (zwei Zustände), gespannter und ruhender Sehne; Späher mit zwei Hörnern.
	var zeigt := {}
	for key in FigNetz.TRUPPEN:
		zeigt[key] = {}
		for u in FigNetz.truppe(key, farbe, "circle").surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
			zeigt[key][int(u.x + 0.5)] = true
	_ok(zeigt.bogenschuetze.has(P.WZ_PFEIL) and zeigt.bogenschuetze.has(P.WZ_ZUG) and zeigt.bogenschuetze.has(P.WZ_NICHT + P.WZ_ZUG), "Bogenschütze: Pfeil oder Sehne fehlt")  # i18n: aus
	_ok(zeigt.spaeher.has(P.WZ_HORN) and zeigt.spaeher.has(P.WZ_NICHT + P.WZ_HORN), "Späher: Horn fehlt")  # i18n: aus
	_ok(zeigt.speertraeger.keys() == [0], "Speerträger: trägt Werkzeug-Teile")  # i18n: aus
	_ok("zeig >= 32" in FigRig.SHADER, "Shader kennt umgekehrte Werkzeug-Teile nicht")  # i18n: aus
	# Der Schuss: erst kein Pfeil, dann aufgelegt, dann voller Auszug bis zum Lösen, danach ist der Pfeil fort.
	var folge: Array = []
	for s in P.PROBEN:
		var wz := FigRig.pose(rig, P.BOGEN, float(s) / P.PROBEN).wz
		if folge.is_empty() or folge[-1] != wz:
			folge.append(wz)
	_ok(folge == [0, P.WZ_PFEIL, P.WZ_ZUG, 0], "bogen: Folge der Zustände %s" % [folge])  # i18n: aus
	var los := int(P.BOGEN_SCHUSS * P.PROBEN)
	_ok(FigRig.pose(rig, P.BOGEN, float(los - 1) / P.PROBEN).wz == P.WZ_ZUG and FigRig.pose(rig, P.BOGEN, P.BOGEN_SCHUSS).wz == 0, "bogen: Pfeil löst sich nicht bei BOGEN_SCHUSS")  # i18n: aus
	# Im vollen Auszug liegt die Nocke in der Zughand genau an der gespannten Sehne, der Pfeil zeigt nach vorn.
	for s in range(int(0.5 * P.PROBEN), los):
		var t := float(s) / P.PROBEN
		var nocke := FigRig.gelenk_xf(rig, P.BOGEN, t, P.HR) * P.PFEIL_NOCKE
		var sehne := FigRig.gelenk_xf(rig, P.BOGEN, t, P.HL) * (P.BOGEN_GRIFF + P.bogen_sehne() * P.BOGEN_AUSZUG)
		_ok(nocke.distance_to(sehne) < 0.02, "bogen: Nocke %.3f neben der Sehne (Stützstelle %d)" % [nocke.distance_to(sehne), s])  # i18n: aus
		var wurfarm := FigRig.gelenk_xf(rig, P.BOGEN, t, P.HL).basis * Vector3(0, 0, 1)
		_ok(absf(wurfarm.y) > 0.95, "bogen: Bogen steht im Auszug schief (%.2f)" % wurfarm.y)  # i18n: aus
	var ab := FigTruppen.abflug()
	_ok(ab.basis.z.z > 0.97 and ab.basis.z.y > 0.0, "bogen: Pfeil fliegt nach %s statt nach vorn" % ab.basis.z)  # i18n: aus
	_ok(ab.origin.y > 0.9 and ab.origin.y < 1.3 and absf(ab.origin.x) < 0.25, "bogen: Abflug bei %s" % ab.origin)  # i18n: aus
	# Lösen mit Ruck: die Zughand schnellt zurück.
	var vorher := FigRig.gelenk_xf(rig, P.BOGEN, P.BOGEN_SCHUSS, P.HR) * P.PFEIL_NOCKE
	var danach := FigRig.gelenk_xf(rig, P.BOGEN, P.BOGEN_SCHUSS + 2.0 / P.PROBEN, P.HR) * P.PFEIL_NOCKE
	_ok(danach.z < vorher.z - 0.04, "bogen: Zughand schnellt nicht zurück (%.3f)" % (vorher.z - danach.z))  # i18n: aus
	var pfeil := FigTruppen.pfeil()
	_ok(pfeil.get_aabb().end.z > P.PFEIL_LANG and FigNetz.flaechen(pfeil) < 60, "Pfeil-Mesh falsch")  # i18n: aus
	# Horn: Im Ton liegt das Mundstück am Mund.
	var mund := FigRig.gelenk_xf(rig, P.HORN, 0.5, P.K) * Vector3(0, 1.215, 0.2)
	var stueck := FigRig.gelenk_xf(rig, P.HORN, 0.5, P.HR) * P.HORN_MUND
	_ok(mund.distance_to(stueck) < 0.03, "horn: Mundstück %.3f vom Mund" % mund.distance_to(stueck))  # i18n: aus
	# Spähen: tief am Boden, der Kopf bleibt unter Brusthöhe eines Stehenden.
	_ok((FigRig.gelenk_xf(rig, P.SPAEHEN, 0.3, P.K) * Vector3(0, 1.3, 0)).y < 1.1, "spaehen: kniet nicht")  # i18n: aus
	# Die Schar führt Truppen wie Wächter.
	var schar := FigSchar.new()
	root.add_child(schar)
	var id := schar.truppe("bogenschuetze", farbe, "square")
	schar.spiele(id, "bogen")
	schar.schritt(0.1)
	_ok(schar.taetigkeit(id) == P.BOGEN, "Schar spielt den Bogenschuss nicht")  # i18n: aus
	schar.queue_free()


## Die Vorschau der Truppen lädt, zeigt je Volk die drei Truppen und beschriftet unter dem Bild.
func _test_demo_truppen() -> void:
	var szene: PackedScene = load("res://scenes/aufbau/demo_truppen.tscn")
	_ok(szene != null, "Vorschau der Truppen lädt nicht")  # i18n: aus
	if szene == null:
		return
	var demo: Node = szene.instantiate()
	root.add_child(demo)
	await process_frame
	_ok(demo.figuren.size() == 12, "Vorschau der Truppen zeigt %d Figuren" % demo.figuren.size())  # i18n: aus
	var streifen: Control = demo.get_node("Streifen")  # i18n: aus
	var bild: Control = demo.get_node("Bild")  # i18n: aus
	_ok(streifen.get_global_rect().position.y >= bild.get_global_rect().end.y - 0.5, "Truppen: Beschriftung liegt über dem Bild")  # i18n: aus
	for stufe in 5:
		demo.zeige(stufe)
		for k in 20:
			demo.schritt(0.05)
		_ok(demo.get_node("Streifen/Beschriftung").text != "", "Truppen: Beschriftung fehlt")  # i18n: aus
		for f in demo.figuren:
			_ok(int(f.nr) == int(demo.SCHAU[f.key][stufe][0]), "Truppen: Stufe %d zeigt die falsche Tätigkeit" % stufe)  # i18n: aus
			_ok(((f.ort as Vector3) + (f.weg as Vector3)).length() < 12.0, "Truppen: Figur läuft aus dem Bild")  # i18n: aus
	demo.queue_free()
	await process_frame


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
