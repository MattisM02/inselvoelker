extends SceneTree
## Test der Tier-Bibliothek. Lädt nur die eigenen Dateien (und das Gerüst der Figuren) und die Vorschau-Szene.
## Aufruf: godot --headless --audio-driver Dummy --path . -s res://scripts/aufbau/inhalt/tiere/tiere_test.gd

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")
const Vier = preload("res://scripts/aufbau/inhalt/tiere/tier_vier.gd")
const Klein = preload("res://scripts/aufbau/inhalt/tiere/tier_klein.gd")
const Vogel = preload("res://scripts/aufbau/inhalt/tiere/tier_vogel.gd")
const Insekt = preload("res://scripts/aufbau/inhalt/tiere/tier_insekt.gd")
const TierLeben = preload("res://scripts/aufbau/inhalt/tiere/tier_leben.gd")

## In der LIESMICH dokumentiert: Diese Nummern dürfen sich nie ändern, neue kommen hinten an.
const FEST := {
	"vier": ["stehen", "gehen", "aesen", "sichern", "liegen", "fliehen"],  # i18n: aus
	"klein": ["sitzen", "hoppeln", "fressen", "maennchen", "fliehen"],  # i18n: aus
	"vogel": ["stehen", "picken", "gehen", "fliegen", "gleiten", "flattern"],  # i18n: aus
	"insekt": ["sitzen", "fliegen", "schweben"],  # i18n: aus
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
	_test_dichte()
	_test_sparsam()
	_test_ruhen()
	_test_rudel_und_raeuber()
	_test_luft()
	await _test_demo()
	if _fehler == 0:
		print("TIERE-TEST OK (%d Prüfungen, %d Arten)" % [_geprueft, Art.arten().size()])
	else:
		printerr("TIERE-TEST: %d von %d Prüfungen fehlgeschlagen" % [_fehler, _geprueft])
	quit(1 if _fehler > 0 else 0)


func _test_katalog() -> void:
	var fest := {Vier: FEST.vier, Klein: FEST.klein, Vogel: FEST.vogel, Insekt: FEST.insekt}
	for m in fest:
		var soll: Array = fest[m]
		for i in soll.size():
			_ok(m.NAMEN[i] == soll[i], "Tätigkeit %d heißt %s statt %s" % [i, m.NAMEN[i], soll[i]])  # i18n: aus
	for m in Art.MODULE:
		_ok(m.TEMPO.size() == m.NAMEN.size(), "TEMPO passt nicht zu NAMEN")  # i18n: aus
		for nr in m.RUHE + [m.GANG, m.FLUCHT, m.WACH]:
			_ok(int(nr) >= 0 and int(nr) < m.NAMEN.size(), "Tätigkeit %s gibt es nicht" % nr)  # i18n: aus
	_ok(Art.arten().size() >= 76, "Nur %d Arten im Katalog" % Art.arten().size())  # i18n: aus
	for raum in Art.LEBENSRAUM:
		for e in Art.LEBENSRAUM[raum]:
			_ok(Art.gibt(str(e[0])), "%s: Art %s fehlt im Katalog" % [raum, e[0]])  # i18n: aus
	for biom in ["wiese", "wald", "fels", "lehm", "korn", "heide"]:  # i18n: aus
		_ok(Art.BIOM.has(biom) and not (Art.BIOM[biom] as Array).is_empty(), "BIOM kennt %s nicht" % biom)  # i18n: aus
	for biom in Art.BIOM:
		for art in Art.BIOM[biom]:
			_ok(Art.gibt(str(art)), "BIOM %s: Art %s fehlt im Katalog" % [biom, art])  # i18n: aus
			_ok(not Art.gibt(str(art)) or not (Art.werte(str(art)).zahm and not str(art) in ["schaf", "lamm", "widder", "heidschnucke"]), "BIOM %s: Hoftier %s im Gelände" % [biom, art])  # i18n: aus
	for jaeger in Art.RAEUBER:
		for beute in Art.RAEUBER[jaeger]:
			_ok(Art.gibt(jaeger) and Art.gibt(beute), "Räuber %s oder Beute %s fehlt" % [jaeger, beute])  # i18n: aus
	for art in Art.arten():
		var m := Art.modul(art)
		_ok(Art.nummer(art, m.NAMEN[m.FLUCHT]) == m.FLUCHT, "%s: nummer() findet die Flucht nicht" % art)  # i18n: aus
		var gang: float = Art.schritt(art, m.GANG) * Art.tempo(art, m.GANG) / TAU
		var fl_nr := int(Art.werte(art).get("flucht", m.FLUCHT))  # i18n: aus
		var flucht: float = Art.schritt(art, fl_nr) * Art.tempo(art, fl_nr) / TAU
		_ok(gang > 0.05 and gang < 4.0, "%s bewegt sich mit %.2f m/s" % [art, gang])  # i18n: aus
		if m.LUFT:
			_ok(flucht >= gang and flucht < 12.0, "%s flieht mit %.2f m/s (sonst %.2f)" % [art, flucht, gang])  # i18n: aus
		else:
			_ok(flucht > gang * 2.0 and flucht < 9.0, "%s flieht mit %.2f m/s (geht %.2f)" % [art, flucht, gang])  # i18n: aus
		_ok(Art.hoehe(art) > 0.02 and Art.hoehe(art) < 2.5 and Art.laenge(art) > 0.05, "%s: Maße" % art)  # i18n: aus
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
	_ok(flaechen > 40 and flaechen < 1500, "%s hat %d Flächen" % [art, flaechen])  # i18n: aus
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


## Arten, die besiedle() mit diesem Keim und dieser Dichte setzt: 12 Flecken je Lebensraum des Spiels.
func _besetzung(keim: int, dichte: float, raeume: Array) -> Array:
	var leben := TierLeben.new()
	leben.keim = keim
	if dichte >= 0.0:
		leben.dichte = dichte
	var arten: Array = []
	for raum in raeume:
		for i in 12:
			for id in leben.besiedle(raum, Vector3(i * 40.0, 0, 0), 12.0, 0.7):
				arten.append(leben.art_von(id))
	leben.free()
	return arten


## Die Gesamtdichte (Art.DICHTE): weniger Wild bei gleichem Keim, gleiche Verteilung auf jedem Gerät, Hof bleibt voll.
func _test_dichte() -> void:
	var wild: Array = ["wald", "fels", "wiese", "korn", "heide", "teich"]  # i18n: aus
	_ok(Art.DICHTE > 0.0 and Art.DICHTE <= 0.4, "Art.DICHTE = %s: Wild soll viel seltener sein (höchstens 0,4)" % Art.DICHTE)  # i18n: aus
	var voll := _besetzung(7, 1.0, wild)
	var duenn := _besetzung(7, -1.0, wild)
	_ok(duenn.size() > 0, "mit Art.DICHTE lebt gar kein Wild mehr")  # i18n: aus
	var teil := float(duenn.size()) / float(voll.size())
	_ok(absf(teil - Art.DICHTE) < 0.1, "Dichte %s setzt %d von %d Tieren (%.2f)" % [Art.DICHTE, duenn.size(), voll.size(), teil])  # i18n: aus
	# Monoton: halbe Dichte, deutlich weniger; Dichte 0, kein Wild.
	var halb := _besetzung(7, 0.5, wild)
	_ok(duenn.size() < halb.size() and halb.size() < voll.size(), "Dichte wirkt nicht: %d / %d / %d" % [duenn.size(), halb.size(), voll.size()])  # i18n: aus
	_ok(_besetzung(7, 0.0, wild).is_empty(), "Dichte 0 setzt noch Wild")  # i18n: aus
	# Gleicher Keim, gleiche Tiere in gleicher Folge (Online: jedes Gerät würfelt dasselbe); anderer Keim, andere.
	_ok(duenn == _besetzung(7, -1.0, wild), "gleicher Keim, andere Tiere")  # i18n: aus
	_ok(duenn != _besetzung(8, -1.0, wild), "anderer Keim, dieselben Tiere")  # i18n: aus
	# Wer vorkommt, kommt in seiner üblichen Zahl: Ein Rudel bleibt ein Rudel.
	var leben := TierLeben.new()
	leben.keim = 3
	var rehe := 0
	var flecken := 0
	for i in 60:
		var n := 0
		for id in leben.besiedle("wald", Vector3(i * 40.0, 0, 0), 12.0):  # i18n: aus
			if leben.art_von(id) == "reh":  # i18n: aus
				n += 1
		_ok(n == 0 or n == 3, "Rehe als Rudel zu dritt oder gar nicht, hier %d" % n)  # i18n: aus
		rehe += n
		flecken += 1 if n > 0 else 0
	_ok(flecken > 0 and flecken < 30, "Rehe an %d von 60 Waldflecken" % flecken)  # i18n: aus
	# Hoftiere sind ausgenommen: Der Hof ist bei jeder Dichte voll besetzt.
	leben.raeume()
	leben.dichte = 0.0
	var hof: Array = leben.besiedle("hof", Vector3.ZERO, 12.0)  # i18n: aus
	var soll := 0
	for e in Art.LEBENSRAUM.hof:
		soll += int(e[1])
	_ok(hof.size() == soll, "Hof: %d von %d Tieren" % [hof.size(), soll])  # i18n: aus
	leben.free()


## Ein Leben mit je einer Kuh im Blick der Kamera und weit dahinter; beide gehen 6 m. Liefert [Leben, nah, fern].
func _zwei_kuehe(sparsam: bool, zaehler: Array) -> Array:
	var leben := TierLeben.new()
	leben.keim = 5
	leben.sparsam = sparsam
	leben.set_process(false)
	leben.boden = func(x: float, _z: float) -> float:
		zaehler[0] += 1
		return x * 0.1
	root.add_child(leben)
	var nah := leben.tier("kuh", Vector3.ZERO)  # i18n: aus
	var fern := leben.tier("kuh", Vector3(0, 0, 600))  # i18n: aus
	leben.gehe(nah, Vector3(6, 0, 0))
	leben.gehe(fern, Vector3(6, 0, 600))
	return [leben, nah, fern]


## Sparsam rechnen: Ferne Tiere leben nur jedes vierte Bild, kommen aber gleich weit; der Boden wird nur bei
## Bewegung gemessen; nach dem Entfernen stimmen die gezeichneten Tiere.
func _ist_nah(leben: TierLeben, id: int) -> bool:
	return leben._nahe[id % TierLeben.FERN].has(leben._tiere[id])


## Wer gerechnet hat, dessen Ort und Drehung stehen auch so im Puffer; wer still steht, behält sie.
func _lage_stimmt(f: Dictionary) -> bool:
	return f.l_da == f.ort + f.ab and f.l_dreh == Vector3(f.nick, f.gier, f.roll)


func _test_sparsam() -> void:
	var kamera := Camera3D.new()
	root.add_child(kamera)
	kamera.look_at_from_position(Vector3(0, 30, 26), Vector3.ZERO)
	kamera.current = true
	var z_voll: Array = [0]
	var z_spar: Array = [0]
	var voll := _zwei_kuehe(false, z_voll)
	var spar := _zwei_kuehe(true, z_spar)
	var l_voll: TierLeben = voll[0]
	var l_spar: TierLeben = spar[0]
	# 40 Bilder gehen: Die ferne Kuh rechnet nur jedes vierte Bild, ist danach aber am selben Ort.
	for i in 40:
		l_voll.schritt(1.0 / 60.0)
		l_spar.schritt(1.0 / 60.0)
	_ok(_ist_nah(l_spar, spar[1]) and not _ist_nah(l_spar, spar[2]), "nah/fern falsch erkannt")  # i18n: aus
	_ok(l_voll.ort(voll[1]).x > 0.3, "die Kuh geht nicht: %s" % l_voll.ort(voll[1]))  # i18n: aus
	_ok(l_spar.ort(spar[1]).distance_to(l_voll.ort(voll[1])) < 0.0001, "nahe Kuh: sparsam %s, voll %s" % [l_spar.ort(spar[1]), l_voll.ort(voll[1])])  # i18n: aus
	# (Bis zu drei Bilder Zeit liegen bei ihr noch aufgesammelt: höchstens 3 cm Rückstand.)
	_ok(l_spar.ort(spar[2]).distance_to(l_voll.ort(voll[2])) < 0.03, "ferne Kuh: sparsam %s, voll %s" % [l_spar.ort(spar[2]), l_voll.ort(voll[2])])  # i18n: aus
	# Beide kommen am selben Ziel an.
	for i in 1200:
		if l_voll.zustand(voll[2]) != "gang" and l_spar.zustand(spar[2]) != "gang":  # i18n: aus
			break
		l_voll.schritt(1.0 / 60.0)
		l_spar.schritt(1.0 / 60.0)
	_ok(l_spar.ort(spar[2]).distance_to(l_voll.ort(voll[2])) < 0.0001 and absf(l_spar.ort(spar[2]).x - 6.0) < 0.001, "ferne Kuh am Ziel: sparsam %s, voll %s" % [l_spar.ort(spar[2]), l_voll.ort(voll[2])])  # i18n: aus
	_ok(z_spar[0] < z_voll[0] * 0.75, "sparsam misst den Boden %d-mal, voll %d-mal" % [z_spar[0], z_voll[0]])  # i18n: aus
	# Stehende Tiere messen den Boden nicht neu.
	l_voll.spiele(voll[1], "stehen")  # i18n: aus
	l_voll.spiele(voll[2], "stehen")  # i18n: aus
	l_voll.schritt(0.1)
	z_voll[0] = 0
	for i in 30:
		l_voll.schritt(0.1)
	_ok(z_voll[0] == 0, "stehende Tiere messen den Boden %d-mal" % z_voll[0])  # i18n: aus
	# Versetzen misst neu.
	l_voll.setze(voll[1], Vector3(20, 0, 0))
	l_voll.schritt(0.1)
	_ok(z_voll[0] == 1 and absf(l_voll.ort(voll[1]).y - 2.0) < 0.001, "nach setze(): %d Messungen, Höhe %s" % [z_voll[0], l_voll.ort(voll[1]).y])  # i18n: aus
	# Entfernen und Dazusetzen: gezeichnet wird genau, wer lebt.
	l_spar.entferne(spar[1])
	l_spar.schritt(0.1)
	_ok(_gezeichnet(l_spar) == 1, "nach entferne() %d gezeichnet" % _gezeichnet(l_spar))  # i18n: aus
	for i in 40:
		l_spar.tier("huhn", Vector3(i, 0, 0))  # i18n: aus
	l_spar.schritt(0.1)
	_ok(_gezeichnet(l_spar) == 41 and l_spar.anzahl() == 41, "nach 40 Hühnern %d gezeichnet" % _gezeichnet(l_spar))  # i18n: aus
	# Ohne Kamera rechnen alle jedes Bild.
	kamera.free()
	l_spar._blick_zeit = 0.0
	l_spar.schritt(0.1)
	l_spar.schritt(0.1)
	var alle_nah := true
	for id in l_spar.ids():
		alle_nah = alle_nah and (l_spar._tiere[id].weck > l_spar._uhr or is_zero_approx(l_spar._uhr - float(l_spar._tiere[id].seit)))
	_ok(alle_nah, "ohne Kamera wartet ein Tier")  # i18n: aus
	l_voll.free()
	l_spar.free()


func _test_leben() -> void:
	var leben := TierLeben.new()
	# Die Grenzen unten sind eng: Je nach Zufallsfolge ist ein Zugvogel am Ende noch unterwegs. Mit 10 geht es auf.
	leben.keim = 10
	# Volle Besetzung: Hier soll jede Art einmal leben, unabhängig von der Dichte im Spiel.
	leben.dichte = 1.0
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
	var beute: Array = []
	for jaeger in Art.RAEUBER:
		beute.append_array(Art.RAEUBER[jaeger])
	for id in schreck:
		_ok(leben.art_von(id) in beute, "%s flieht ohne Grund" % leben.art_von(id))  # i18n: aus
	_ok(_gezeichnet(leben) == leben.anzahl(), "%d von %d Tieren gezeichnet" % [_gezeichnet(leben), leben.anzahl()])  # i18n: aus
	# Jedes Tier bleibt beim Laufen, Fliehen und Fliegen ganz im Rahmen seiner Art (sonst verschwände es am Bildrand).
	var draussen := 0
	var falsch := 0
	for runde in 600:
		if runde % 150 == 0:
			leben.scheuche(Vector3.ZERO, 400.0)
		leben.schritt(0.05)
		for id in leben._tiere:
			var f: Dictionary = leben._tiere[id]
			falsch += int(not _lage_stimmt(f))
			var box: AABB = (f.art_mm.node as MultiMeshInstance3D).custom_aabb
			draussen += int(not box.encloses(AABB((f.ort as Vector3) + (f.ab as Vector3), Vector3.ZERO).grow(0.5 * float(f.mass) * (f.mesh as Mesh).get_aabb().size.x)))
	_ok(falsch == 0, "%d-mal steht eine alte Lage im Puffer" % falsch)  # i18n: aus
	_ok(draussen == 0, "%d-mal ein Tier außerhalb des Rahmens seiner Art" % draussen)  # i18n: aus
	for id in alle:
		var ort: Vector3 = leben.ort(id)
		_ok(ort.is_finite() and Vector2(ort.x - mitte.x, ort.z - mitte.z).length() < 30.0, "%s wandert aus dem Revier: %s" % [leben.art_von(id), ort])  # i18n: aus
		if Art.modul(leben.art_von(id)).LUFT:
			_ok(ort.y > 0.499 and ort.y < 12.0, "%s fliegt auf %.2f" % [leben.art_von(id), ort.y])  # i18n: aus
		else:
			_ok(is_equal_approx(ort.y, 0.5), "%s steht nicht auf dem Boden" % leben.art_von(id))  # i18n: aus
		_ok(gewandert.has(leben.art_von(id)), "%s wandert nie" % leben.art_von(id))  # i18n: aus
	# Ein Störer mitten im Revier: scheue Tiere in seiner Nähe fliehen und sind danach weiter weg, zahme bleiben.
	var vorher := {}
	for id in alle:
		vorher[id] = leben.ort(id).distance_to(mitte)
	leben.stoerer = [mitte]
	schreck.clear()
	var schon := {}
	for id in alle:
		if leben.zustand(id) == "flucht":  # i18n: aus
			schon[id] = true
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
		elif float(vorher[id]) < float(w.scheu) * 0.8 and not w.get("falter", false):  # i18n: aus
			_ok(geflohen.has(id), "%s flieht nicht (Abstand %.1f, scheu %.1f)" % [leben.art_von(id), vorher[id], w.scheu])  # i18n: aus
			_ok(leben.ort(id).distance_to(mitte) > float(vorher[id]), "%s flieht nicht weg vom Störer" % leben.art_von(id))  # i18n: aus
	for id in geflohen:
		_ok(id in schreck or schon.has(id), "aufgescheucht fehlt für %s" % leben.art_von(id))  # i18n: aus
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


## Ein stehendes Tier ruht, bis es etwas zu entscheiden hat; geweckt steht es im selben Takt da, als hätte es gerechnet.
func _test_ruhen() -> void:
	var leben := TierLeben.new()
	leben.keim = 3
	root.add_child(leben)
	var id := leben.tier("kuh", Vector3.ZERO)  # i18n: aus
	leben.spiele(id, "aesen", 1.0)  # i18n: aus
	leben.schritt(0.1)
	var f: Dictionary = leben._tiere[id]
	_ok(f.weck > leben._uhr, "eine Kuh in fester Pose ruht nicht")  # i18n: aus
	var takt: float = f.takt
	for i in 5:
		leben.schritt(0.1)
	_ok(f.takt == takt, "eine ruhende Kuh rechnet trotzdem")  # i18n: aus
	leben._wecke(f, leben._uhr)
	_ok(absf(angle_difference(f.takt, takt + float(f.c_takt) * 0.5)) < 0.0001, "geweckt steht die Kuh im falschen Takt")  # i18n: aus
	leben.frei(id)
	leben.schritt(0.1)
	var ort := leben.ort(id)
	leben.gehe(id, ort + Vector3(5, 0, 0))
	_ok(f.weck == 0.0, "gehe() weckt nicht")  # i18n: aus
	leben.schritt(0.1)
	_ok(leben.ort(id).x > ort.x and leben.ort(id).x - ort.x < 0.3, "die Kuh springt beim Losgehen")  # i18n: aus
	# Zwei Leben stellen nie dieselbe Uhr.
	_ok(leben._stoff(f.rig) != Art.FigRig.material(f.rig), "die Tiere teilen ihr Material mit anderen")  # i18n: aus
	leben.free()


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


## Auffliegen und Landen, Kreisen, Gaukeln, Flattern.
func _test_luft() -> void:
	var leben := TierLeben.new()
	leben.keim = 5
	root.add_child(leben)
	# Krähen fliegen gemeinsam auf, landen woanders und stehen dann wieder am Boden.
	var kraehen: Array = leben.rudel("kraehe", Vector3.ZERO, 4.0, 4)  # i18n: aus
	leben.schritt(0.1)
	leben.stoerer = [Vector3(0.5, 0, 0)]
	var hoch := {}
	for i in 40:
		leben.schritt(0.05)
		for id in kraehen:
			hoch[id] = maxf(float(hoch.get(id, 0.0)), leben.ort(id).y)
	for id in kraehen:
		_ok(float(hoch[id]) > 1.5, "Krähe fliegt nicht auf (höchstens %.2f m)" % hoch[id])  # i18n: aus
	leben.stoerer = []
	for i in 300:
		leben.schritt(0.05)
	for id in kraehen:
		var ort: Vector3 = leben.ort(id)
		_ok(absf(ort.y) < 0.01 and leben.zustand(id) != "flucht", "Krähe ist nach 15 s nicht gelandet: %s" % ort)  # i18n: aus
		_ok(ort.distance_to(Vector3(0.5, 0, 0)) > 4.0, "Krähe landet neben dem Störer")  # i18n: aus
		_ok(leben.taetigkeit(id) != Vogel.FLIEGEN and leben.taetigkeit(id) != Vogel.GLEITEN, "Krähe fliegt am Boden")  # i18n: aus
	leben.raeume()
	# Der Adler kreist: bleibt oben, bleibt in seiner Bahn, lässt sich nicht aufscheuchen.
	var adler: int = leben.tier("steinadler", Vector3(20, 0, 20), 5.0)  # i18n: aus
	var tief := INF
	var nah := INF
	var fern := 0.0
	var bogen := 0.0
	var vorher := leben.ort(adler)
	for i in 600:
		leben.schritt(0.1)
		if i == 100:
			leben.scheuche(leben.ort(adler), 30.0)
		var ort2: Vector3 = leben.ort(adler)
		var weit := Vector2(ort2.x - 20.0, ort2.z - 20.0).length()
		if i > 50:
			tief = minf(tief, ort2.y)
			nah = minf(nah, weit)
			fern = maxf(fern, weit)
		bogen += Vector2(ort2.x - vorher.x, ort2.z - vorher.z).length()
		vorher = ort2
	_ok(tief > 5.0, "Adler sinkt auf %.1f m" % tief)  # i18n: aus
	_ok(nah > 2.5 and fern < 12.0, "Adler kreist zwischen %.1f und %.1f m" % [nah, fern])  # i18n: aus
	_ok(bogen > 300.0, "Adler fliegt in 60 s nur %.0f m" % bogen)  # i18n: aus
	_ok(leben.zustand(adler) != "flucht", "Adler lässt sich aufscheuchen")  # i18n: aus
	leben.raeume()
	# Bienen: fliegen und rasten, bleiben beim Fleck und über dem Boden; vor dem Störer weichen sie.
	var bienen: Array = leben.schwarm("biene", Vector3(-10, 0, 0), 3.0, 6)  # i18n: aus
	var flog := {}
	var rastete := {}
	var verirrt := 0
	for i in 600:
		leben.schritt(0.1)
		for id in bienen:
			var ort3: Vector3 = leben.ort(id)
			if leben.zustand(id) == "gang":
				flog[id] = true
			else:
				rastete[id] = true
			if ort3.y < -0.001 or ort3.y > 2.5 or ort3.distance_to(Vector3(-10, 0, 0)) > 7.0:
				verirrt += 1
	_ok(verirrt == 0, "Bienen verirren sich (%d-mal)" % verirrt)  # i18n: aus
	_ok(flog.size() == 6 and rastete.size() == 6, "%d Bienen flogen, %d rasteten" % [flog.size(), rastete.size()])  # i18n: aus
	var biene: int = bienen[0]
	leben.stoerer = [leben.ort(biene) * Vector3(1, 0, 1) + Vector3(0.3, 0, 0)]
	var wich := false
	for i in 20:
		leben.schritt(0.1)
		var s: Vector3 = leben.stoerer[0]
		wich = wich or Vector2(leben.ort(biene).x - s.x, leben.ort(biene).z - s.z).length() > 1.0
	_ok(wich, "Biene weicht dem Störer nicht")  # i18n: aus
	leben.raeume()
	leben.stoerer = []
	# Das Huhn fliegt nicht: es rennt flatternd davon.
	var huhn: int = leben.tier("huhn", Vector3.ZERO, 3.0)  # i18n: aus
	leben.schritt(0.1)
	leben.stoerer = [Vector3(1.0, 0, 0)]
	var flattert := false
	var oben := 0.0
	for i in 20:
		leben.schritt(0.1)
		flattert = flattert or (leben.zustand(huhn) == "flucht" and leben.taetigkeit(huhn) == Vogel.FLATTERN)
		oben = maxf(oben, leben.ort(huhn).y)
	_ok(flattert and oben < 0.01, "Huhn flattert nicht davon (Höhe %.2f)" % oben)  # i18n: aus
	_ok(leben.ort(huhn).distance_to(Vector3(1, 0, 0)) > 2.0, "Huhn läuft nicht weg")  # i18n: aus
	leben.raeume()
	leben.stoerer = []
	# Enten schwimmen auf dem Wasser (x > 0) und gehen an Land wieder zu Fuß; Krähen schwimmen nie.
	leben.wasser = func(x: float, _z: float) -> bool: return x > 0.0
	var nass: int = leben.tier("ente", Vector3(3, 0, 0), 1.0)  # i18n: aus
	var trocken: int = leben.tier("ente", Vector3(-3, 0, 0), 1.0)  # i18n: aus
	var kraehe: int = leben.tier("kraehe", Vector3(3, 0, 3), 1.0)  # i18n: aus
	var schwamm := false
	var falsch := false
	for i in 200:
		leben.schritt(0.1)
		schwamm = schwamm or leben.taetigkeit(nass) == Vogel.SCHWIMMEN
		falsch = falsch or leben.taetigkeit(trocken) == Vogel.SCHWIMMEN or leben.taetigkeit(kraehe) == Vogel.SCHWIMMEN
		falsch = falsch or (i > 2 and leben.taetigkeit(nass) in [Vogel.STEHEN, Vogel.GEHEN, Vogel.PICKEN])
	_ok(schwamm and not falsch, "Ente schwimmt nicht auf dem Wasser oder an Land")  # i18n: aus
	leben.gehe(nass, Vector3(-3, 0, 2))
	for i in 400:
		leben.schritt(0.1)
	_ok(leben.ort(nass).x < 0.0 and leben.taetigkeit(nass) != Vogel.SCHWIMMEN, "Ente kommt nicht an Land: %s" % leben.ort(nass))  # i18n: aus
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
		_ok(ort.is_finite() and absf(ort.x) < 66.0 and ort.z > -42.0 and ort.z < 66.0, "%s läuft aus der Welt: %s" % [demo.leben.art_von(id), ort])  # i18n: aus
	for art in Art.arten():
		_ok(gesehen.has(art), "Die Vorschau zeigt %s nicht" % art)  # i18n: aus
		_ok(demo.TITEL.has(art), "Die Vorschau hat keinen Titel für %s" % art)  # i18n: aus
	demo.queue_free()
	await process_frame
