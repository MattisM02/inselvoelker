extends Node3D
## Das Leben der Tiere: stellt Wild und Hoftiere in ihren Lebensraum und lässt sie von selbst leben.
## Sie ruhen, äsen, wandern in ihrem Revier, sichern, wenn jemand näher kommt, und fliehen, wenn er zu nah ist.
## Ein Rudel flieht gemeinsam; Hasen und Mäuse weichen auch dem Fuchs. Krähen und Rebhühner fliegen auf und
## landen ein Stück weiter, der Steinadler zieht seine Kreise, Falter, Bienen und Libellen gaukeln von Rast zu
## Rast. Gezeichnet wird je Art ein MultiMesh.
##
##   var leben := TierLeben.new()
##   leben.boden = func(x, z): return welt.ground(x, z)      # optional
##   add_child(leben)
##   leben.besiedle("wald", mitte, 14.0)                      # übliche Besetzung eines Lebensraums
##   leben.rudel("reh", mitte, 8.0, 4)                        # oder gezielt
##   leben.stoerer = orte_der_insulaner                       # je Bild oder seltener setzen
##   leben.scheuche(ort, 10.0)                                # einmalig, z. B. ein fallender Baum

## Ein Tier beginnt zu fliehen (für Ton oder aufstiebendes Laub).
signal aufgescheucht(id: int)

const Art = preload("res://scripts/aufbau/inhalt/tiere/tier_art.gd")

const BLENDE := 0.25
const RUHE := "ruhe"
const GANG := "gang"
const WACH := "wach"
const FLUCHT := "flucht"

## Höhe des Bodens: func(x, z) -> float.
var boden := Callable()
## Darf ein Tier dorthin? func(x, z) -> bool. Ohne Angabe überall.
var begehbar := Callable()
## Liegt dort Wasser? func(x, z) -> bool. Enten, Erpel und Gänse schwimmen dort, statt zu gehen.
var wasser := Callable()
## Orte, vor denen das Wild scheut (Insulaner, Wächter, Baustellen): Array aus Vector3.
var stoerer: Array = []
## Gesamtdichte des Wilds bei besiedle(): Anteil der Flecken (0..1), an denen eine Art vorkommt. 1 = alle.
## Vorgabe ist der zentrale Wert Art.DICHTE; Hoftiere (Art.DICHTE_VOLL) und gezielt gesetzte Tiere bleiben.
var dichte: float = Art.DICHTE
## Weniger Bewegung (Option im Spiel): kein Wandern von selbst, Fliehen bleibt.
var ruhig := false
## Startwert für alle Zufallsvarianten: gleiche Zahl, gleiches Leben.
var keim := 1:
	set(value):
		keim = value
		_rng.seed = value

## Sparsam rechnen: Tiere außerhalb aller Blicke leben nur jedes vierte Bild weiter, dann mit der aufgesammelten
## Zeit (gleiches Tempo, gleiche Wege). Was eine Kamera sieht, rechnet jedes Bild. Ohne Kamera rechnen alle.
var sparsam := true
## Die Kameras, die auf die Tiere blicken (Camera3D). Leer: Das Leben sucht sie selbst (alle aktiven Kameras
## seiner 3D-Welt, alle zwei Sekunden neu) – am geteilten Bildschirm also beide Blicke.
var kameras: Array = []

## Ferne Tiere rechnen jedes FERN-te Bild.
const FERN := 4
## Alle wie viel Sekunden ein Tier nach Störern schaut: im Bild, und außerhalb, wo niemand die Flucht sieht.
const PRUEF_NAH := 0.25
const PRUEF_FERN := 1.0
## So lange (s) ruht ein Tier in fester Pose am Stück; geweckt wird es ohnehin, sobald jemand etwas von ihm will.
const FEST_RUHE := 1.0
## Ab diesem Rest (Bogenmaß, rund 0,06 Grad) gilt eine Drehung als fertig.
const GIER_GENAU := 0.001
## Jede Tierart hat einen Rahmen um alle ihre Tiere: Liegt er außerhalb des Bilds, spart die Grafik die ganze Art samt
## Schatten und Bodenfleck. Luft um die Tiere (m), damit er nicht jedes Bild wechselt, und wie oft (s) er neu und
## damit wieder eng gezogen wird. Wer dazwischen hinausläuft, weitet ihn sofort.
const RAHMEN_LUFT := 2.0
const RAHMEN_TAKT := 1.0
## So weit außerhalb des Bilds (Meter) zählt ein Tier noch als sichtbar: Es soll schon laufen, wenn es ins Bild kommt.
const RAND := 5.0

var _rng := RandomNumberGenerator.new()
var _tiere := {}
var _mm := {}
var _rahmen_in := 0.0
## Die Räuber unter den Tieren (id -> Tier), gepflegt beim Setzen und Entfernen.
var _raeuber := {}
## Plätze in den MultiMeshes neu vergeben (nach Setzen oder Entfernen).
var _neu := true
var _bild := 0
## Zeit seit Beginn (s): Wer Bilder auslässt, holt sie daran nach.
var _uhr := 0.0
## Tiere nach Nummer in FERN Reihen, jedes Bild ist eine dran; daneben je Reihe, wer davon zuletzt im Blick war.
var _reihen: Array = []
var _stoffe := {}
var _nahe: Array = []
var _blicke: Array = []
var _blick_zeit := 0.0
var _ebenen: Array = []
var _gefahr_ort := Vector3.ZERO
var _gefahr_weit := 0.0
var _next := 1
var _gruppe := 1


func _init() -> void:
	_rng.seed = keim


# --- Besetzen -----------------------------------------------------------------------

## Stellt ein Tier hin. revier: Radius, in dem es um seinen Platz wandert. gruppe > 0: flieht mit seinem Rudel.
## groesse: 1 = ausgewachsen, etwa 0,55 = Jungtier.
func tier(art: String, wo: Vector3, revier := 6.0, gruppe := 0, groesse := 1.0) -> int:
	var m := Art.modul(art)
	if m == null:
		push_error("tier_leben: unbekannte Art %s" % art)
		return 0
	var id := _next
	_next += 1
	var a: Dictionary = m.art(art)
	_tiere[id] = {
		"art": art, "m": m, "a": a, "mesh": m.netz(art), "rig": m.rig(art), "ort": wo, "gier": _rng.randf() * TAU,
		"gier_soll": 0.0, "mass": groesse * (1.0 + _rng.randf_range(-0.06, 0.06)), "tempo": _rng.randf_range(0.92, 1.1),
		"anim": 0, "alt": 0, "blende": 0.0, "takt": _rng.randf() * TAU, "keim": _rng.randf_range(0.02, 0.98),
		"heim": wo, "revier": revier, "gruppe": gruppe, "zustand": RUHE, "bis": _rng.randf_range(0.0, 3.0),
		"ziel": null, "pruef": _rng.randf() * 0.25, "schreck": -1.0, "vor": Vector3.ZERO, "fest": false,
		"lang": float(m.laenge(art)) * groesse, "flucht": int(a.get("flucht", m.FLUCHT)), "luft": _luftart(m, a),
		"grund": wo.y, "hoch": 0.0, "nick": 0.0, "roll": 0.0, "ab": Vector3.ZERO, "von": wo, "weg": 1.0,
		"gipfel": 0.0, "winkel": _rng.randf() * TAU, "bahn": 0.0, "dreh": 1.0, "phase": _rng.randf() * TAU, "sitz": false,
		# Zum sparsamen Rechnen: wann zuletzt gerechnet, bis wann es ruht (0 = wach), im Blick?, wo der Boden zuletzt gemessen wurde, Platz im MultiMesh,
		# Schrittlänge und Takt der laufenden Tätigkeit, zuletzt geschriebener Ort und Drehung.
		"id": id, "seit": _uhr, "weck": 0.0, "nah": true, "bx": INF, "bz": INF, "mm": null, "art_mm": null, "platz": 0, "c_anim": -1, "c_lang": 0.0, "c_takt": 0.0,
		"l_da": Vector3.INF, "l_dreh": Vector3.ZERO,
		"schwimmt": bool(a.get("schwimmt", false)),
	}
	var f: Dictionary = _tiere[id]
	_neu = true
	if Art.RAEUBER.has(art):
		_raeuber[id] = f
	if f.luft != "":
		var hoehen: Vector2 = a.flughoehe
		f.gipfel = _rng.randf_range(hoehen.x, hoehen.y)
	if f.luft == "kreis":
		f.hoch = f.gipfel
		f.bahn = maxf(6.0, revier * _rng.randf_range(1.2, 2.0))
		f.dreh = 1.0 if _rng.randf() < 0.5 else -1.0
		f.anim = m.GLEITEN
		f.zustand = GANG
		f.bis = _rng.randf_range(6.0, 12.0)
	elif f.luft == "falter":
		f.hoch = f.gipfel
		f.anim = m.SCHWEBEN
	_tiere[id].gier_soll = _tiere[id].gier
	return id


## Mehrere Tiere einer Art, die zusammen leben und zusammen fliehen.
func rudel(art: String, mitte: Vector3, radius: float, anzahl: int) -> Array:
	var liste: Array = []
	var gruppe := _gruppe
	_gruppe += 1
	for i in anzahl:
		var id := tier(art, _freier_platz(mitte, minf(radius, 2.0 + anzahl * 0.6), Art.laenge(art)), radius, gruppe)
		if id > 0:
			_tiere[id].heim = mitte
			liste.append(id)
	return liste


## Übliche Besetzung eines Lebensraums ("wald", "fels", "wiese", "korn", "heide", "hof", "teich").
## menge: Faktor auf die Anzahl (0,5 = halb so viele, mindestens eins je Art, die vorkommt).
## Wie viele Arten überhaupt vorkommen, bestimmt dichte (Vorgabe Art.DICHTE); ganz leer bleibt kein Fleck.
func besiedle(lebensraum: String, mitte: Vector3, radius: float, menge := 1.0) -> Array:
	var liste: Array = []
	var d := 1.0 if lebensraum in Art.DICHTE_VOLL else clampf(dichte, 0.0, 1.0)
	var gewoehnlich: Array = []
	for e in Art.LEBENSRAUM.get(lebensraum, []):
		if not Art.gibt(str(e[0])):
			continue
		if e.size() <= 3:
			gewoehnlich.append(e)
		# Anteil der Flecken, an denen die Art vorkommt: Gesamtdichte mal (bei seltenen Arten) ihr vierter Wert.
		# Aus dem Keim gewürfelt, also auf jedem Gerät gleich.
		var anteil := d * (float(e[3]) if e.size() > 3 else 1.0)
		if anteil < 1.0 and _rng.randf() >= anteil:
			continue
		liste.append_array(_setze_art(e, mitte, radius, menge))
	# Hat der Würfel den Fleck ganz leer gelassen, lebt dort eine der gewöhnlichen Arten.
	if liste.is_empty() and d > 0.0 and not gewoehnlich.is_empty():
		liste.append_array(_setze_art(gewoehnlich[_rng.randi() % gewoehnlich.size()], mitte, radius, menge))
	return liste


## Ein Eintrag aus Art.LEBENSRAUM: [Art, Anzahl, als Rudel].
func _setze_art(e: Array, mitte: Vector3, radius: float, menge: float) -> Array:
	var liste: Array = []
	var n := maxi(1, roundi(float(e[1]) * menge))
	if Art.werte(str(e[0])).get("falter", false):
		# Insekten als kleiner, dichter Schwarm, sonst sieht man sie nicht.
		liste.append_array(schwarm(str(e[0]), _platz(mitte, radius * 0.6), minf(radius * 0.2, 2.5), n))
	elif e[2]:
		liste.append_array(rudel(str(e[0]), _platz(mitte, radius * 0.6), radius * 0.45, n))
	else:
		for i in n:
			liste.append(tier(str(e[0]), _freier_platz(mitte, radius * 0.85, Art.laenge(str(e[0]))), radius * 0.4))
	return liste


## Mehrere Insekten, die um einen Fleck gaukeln (wie rudel(), nur ohne gemeinsames Fliehen).
func schwarm(art: String, mitte: Vector3, radius: float, anzahl: int) -> Array:
	var liste: Array = []
	for i in anzahl:
		var id := tier(art, _platz(mitte, radius), radius)
		if id > 0:
			_tiere[id].heim = mitte
			liste.append(id)
	return liste


func _luftart(m: GDScript, a: Dictionary) -> String:
	if not m.LUFT:
		return ""
	if a.get("falter", false):
		return "falter"
	if a.kreist:
		return "kreis"
	return "vogel" if a.fliegt else ""


func entferne(id: int) -> void:
	_tiere.erase(id)
	_raeuber.erase(id)
	_neu = true


func raeume() -> void:
	_tiere.clear()
	_raeuber.clear()
	_neu = true


func anzahl() -> int:
	return _tiere.size()


func gibt(id: int) -> bool:
	return _tiere.has(id)


func ids() -> Array:
	return _tiere.keys()


# --- Abfragen und Steuern -----------------------------------------------------------

func ort(id: int) -> Vector3:
	return _tiere[id].ort


## Mitte des Reviers (bei Rudel und Schwarm ihr gemeinsamer Fleck).
func revier_mitte(id: int) -> Vector3:
	return _tiere[id].heim


func art_von(id: int) -> String:
	return _tiere[id].art


## "ruhe", "gang", "wach" oder "flucht".
func zustand(id: int) -> String:
	return _tiere[id].zustand


func taetigkeit(id: int) -> int:
	return _tiere[id].anim


func setze(id: int, wo: Vector3, gier := NAN) -> void:
	var f: Dictionary = _tiere[id]
	_wecke(f, _uhr)
	f.ort = wo
	f.heim = wo
	f.grund = wo.y
	f.bx = INF
	if not is_nan(gier):
		f.gier = gier
		f.gier_soll = gier


## Hält das Tier in einer Tätigkeit fest (Name oder Nummer), ohne eigenes Leben. `frei(id)` gibt es zurück.
func spiele(id: int, was: Variant, takt := NAN) -> void:
	var f: Dictionary = _tiere[id]
	var nr: int = Art.nummer(f.art, was) if was is String else int(was)
	if nr < 0:
		push_warning("tier_leben: %s kennt die Tätigkeit %s nicht" % [f.art, was])
		return
	_wecke(f, _uhr)
	f.fest = true
	f.ziel = null
	f.hoch = 0.0
	f.nick = 0.0
	f.roll = 0.0
	f.ab = Vector3.ZERO
	_wechsle(f, nr)
	if not is_nan(takt):
		f.takt = takt
		f.blende = 0.0


func frei(id: int) -> void:
	var f: Dictionary = _tiere[id]
	_wecke(f, _uhr)
	f.fest = false
	f.zustand = RUHE
	f.bis = 0.0


## Schickt das Tier zu einem Punkt (gehend oder, mit eilig, fliehend).
func gehe(id: int, ziel: Vector3, eilig := false) -> void:
	var f: Dictionary = _tiere[id]
	_wecke(f, _uhr)
	f.fest = false
	f.ziel = ziel
	f.zustand = FLUCHT if eilig else GANG
	f.bis = 30.0
	_wechsle(f, f.flucht if eilig and f.luft == "" else f.m.GANG)


## Schreckt alle scheuen Tiere im Umkreis auf (ein Ruf, ein fallender Baum).
func scheuche(von: Vector3, radius := 8.0) -> void:
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		if f.fest or f.a.zahm or f.luft == "kreis" or f.luft == "falter":
			continue
		if Vector2(f.ort.x - von.x, f.ort.z - von.z).length() <= radius:
			_fliehe(id, f, von, false)


# --- Ablauf -------------------------------------------------------------------------

func _process(delta: float) -> void:
	schritt(delta)


## Ein Zeitschritt (auch von Hand, z. B. im Test).
func schritt(delta: float) -> void:
	_bild += 1
	if _neu:
		_ordne()
		_rahmen_in = 0.0
	_rahmen_in -= delta
	if _rahmen_in <= 0.0:
		_rahmen_in = RAHMEN_TAKT
		_rahmen_neu()
	var sparen := sparsam and _suche_blicke(delta)
	var boden_da := boden.is_valid()
	var wasser_da := wasser.is_valid()
	var eben := _uhr
	_uhr += delta
	for f: Dictionary in (_dran() if sparen else _tiere.values()):
		if float(f.weck) > _uhr:
			continue
		if f.weck > 0.0:
			_wecke(f, eben)
		var id: int = f.id
		# Ohne Pause genau delta: Die Differenz der Uhr wäre um einen Rundungsrest daneben.
		var dt: float = delta if f.seit == eben else _uhr - float(f.seit)
		f.seit = _uhr
		var luft: String = f.luft
		if luft == "kreis":
			if f.fest:
				_bewege(f, dt)
			else:
				_kreise(f, dt)
		elif luft == "falter":
			if not f.fest:
				_gaukle(f, dt)
			_bewege(f, dt)
		else:
			if not f.fest:
				_denke(id, f, dt)
			_bewege(f, dt)
			if luft == "vogel" and not f.fest:
				_fliege(f, dt)
			if wasser_da and f.schwimmt and not f.fest:
				_schwimme(f)
		f.takt = fposmod(f.takt, TAU)
		f.blende = maxf(0.0, f.blende - dt / BLENDE)
		if f.gier != f.gier_soll:
			f.gier = lerp_angle(f.gier, f.gier_soll, minf(1.0, dt * (10.0 if f.zustand == FLUCHT else 5.0)))
			if absf(angle_difference(f.gier, f.gier_soll)) < GIER_GENAU:
				f.gier = f.gier_soll
		var ort: Vector3 = f.ort
		# Die Bodenhöhe nur neu messen, wenn das Tier sich bewegt hat.
		if boden_da and (ort.x != f.bx or ort.z != f.bz):
			f.bx = ort.x
			f.bz = ort.z
			f.grund = boden.call(ort.x, ort.z)
		ort.y = float(f.grund) + float(f.hoch)
		f.ort = ort
		var mm: MultiMesh = f.mm
		var platz: int = f.platz
		var da: Vector3 = ort + f.ab
		var dreh := Vector3(f.nick, f.gier, f.roll)
		# Wer still steht und frisst, liegt schon richtig im Puffer: Nur der Takt läuft weiter.
		if da != f.l_da or dreh != f.l_dreh:
			f.l_da = da
			f.l_dreh = dreh
			if not (f.art_mm.rahmen as AABB).has_point(da):
				_rahmen_setze(f.art_mm, (f.art_mm.rahmen as AABB).expand(da).grow(RAHMEN_LUFT))
			mm.set_instance_transform(platz, Transform3D(Basis.from_euler(dreh).scaled(Vector3.ONE * f.mass), da))
		if _steht(f):
			# Der Shader zählt den Takt weiter, bis das Tier wieder etwas zu entscheiden hat.
			var tempo: float = f.c_takt
			f.weck = _uhr + (FEST_RUHE if f.fest else maxf(0.0, minf(f.pruef, f.bis)))
			mm.set_instance_custom_data(platz, Color(fposmod(float(f.takt) - tempo * _uhr, TAU), f.anim, f.keim, -tempo))
		else:
			mm.set_instance_custom_data(platz, Color(f.takt, f.anim, f.keim, float(f.alt) + minf(0.99, f.blende)))
	for stoff: ShaderMaterial in _stoffe.values():
		stoff.set_shader_parameter("uhr", _uhr)


## Steht das Tier ruhig da, ohne dass sich vor der nächsten Entscheidung etwas an ihm ändert? Falter und Adler nie.
func _steht(f: Dictionary) -> bool:
	if f.ziel != null or f.blende > 0.0 or f.c_anim != f.anim or f.schreck >= 0.0 or f.gier != f.gier_soll or f.hoch != 0.0 or f.nick != 0.0:
		return false
	return f.luft != "kreis" and f.luft != "falter" and (f.fest or f.zustand == RUHE or f.zustand == WACH)


## Holt ein ruhendes Tier zurück: Seine Zeiten laufen bis zum Augenblick wann nach, ab dann rechnet es wieder selbst.
func _wecke(f: Dictionary, wann: float) -> void:
	if f.weck <= 0.0:
		return
	var zeit: float = wann - float(f.seit)
	f.weck = 0.0
	f.seit = wann
	f.takt = fposmod(float(f.takt) + float(f.c_takt) * zeit, TAU)
	f.pruef -= zeit
	f.bis -= zeit


## Rundet auf die Genauigkeit, mit der die Grafik den Wert speichert: Sonst liefen Shader und Rechnung auseinander.
static func _halb(wert: float) -> float:
	var b := PackedByteArray([0, 0])
	b.encode_half(0, wert)
	return b.decode_half(0)


## Wer in diesem Bild rechnet: die Reihe, die gerade dran ist, und aus den übrigen nur, wer zuletzt im Blick war.
## So fasst das Bild die fernen Tiere der übrigen Reihen gar nicht an.
func _dran() -> Array:
	var reihe := posmod(-_bild, FERN)
	var jetzt: Array = (_reihen[reihe] as Array).duplicate()
	for r in FERN:
		if r != reihe:
			jetzt.append_array(_nahe[r])
	var nahe: Array = []
	for f: Dictionary in _reihen[reihe]:
		f.nah = _im_blick(f.ort)
		if f.nah:
			nahe.append(f)
	_nahe[reihe] = nahe
	return jetzt


## Vergibt die Plätze in den MultiMeshes neu (je Körperbau eines), nachdem Tiere dazukamen oder gingen.
## Danach zeichnet jedes Tier einmal, auch die fernen.
func _ordne() -> void:
	_neu = false
	_reihen.clear()
	for r in FERN:
		_reihen.append([])
	for key in _mm:
		_mm[key].n = 0
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		var mesh: Mesh = f.mesh
		var key := mesh.get_instance_id()
		if not _mm.has(key):
			_mm[key] = {"mm": null, "n": 0, "node": null, "rig": f.rig, "mesh": mesh, "rahmen": AABB(), "weit": 0.0}
		var e: Dictionary = _mm[key]
		f.platz = e.n
		_reihen[int(id) % FERN].append(f)
		f.nah = true
		e.n += 1
	for key in _mm:
		var e: Dictionary = _mm[key]
		var platz := 16
		while platz < int(e.n):
			platz *= 2
		if e.mm == null or (e.mm as MultiMesh).instance_count < platz:
			_anlegen(e, e.mesh, platz)
		(e.mm as MultiMesh).visible_instance_count = e.n
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		f.art_mm = _mm[(f.mesh as Mesh).get_instance_id()]
		f.mm = f.art_mm.mm
		# Neuer Platz: Lage auf jeden Fall schreiben.
		f.l_da = Vector3.INF
		_wecke(f, _uhr)
	_nahe = _reihen.map(func(r): return (r as Array).duplicate())


## Zieht den Rahmen jeder Art eng um ihre Tiere.
func _rahmen_neu() -> void:
	var eng := {}
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		var key: int = (f.mesh as Mesh).get_instance_id()
		var da: Vector3 = f.ort + f.ab
		eng[key] = (eng[key] as AABB).expand(da) if eng.has(key) else AABB(da, Vector3.ZERO)
		var box: AABB = (f.mesh as Mesh).get_aabb()
		_mm[key].weit = maxf(_mm[key].weit, maxf(box.position.length(), box.end.length()) * float(f.mass))
	for key in eng:
		_rahmen_setze(_mm[key], (eng[key] as AABB).grow(RAHMEN_LUFT))


func _rahmen_setze(e: Dictionary, rahmen: AABB) -> void:
	e.rahmen = rahmen
	(e.node as MultiMeshInstance3D).custom_aabb = rahmen.grow(e.weit)


## Sammelt die Sichtkegel aller Blicke für dieses Bild. false: keine Kamera, dann rechnen alle Tiere jedes Bild.
func _suche_blicke(delta: float) -> bool:
	var liste: Array = kameras
	if liste.is_empty():
		_blick_zeit -= delta
		if _blick_zeit <= 0.0 and is_inside_tree():
			_blick_zeit = 2.0
			_blicke.clear()
			var welt := get_world_3d()
			for k in get_tree().root.find_children("*", "Camera3D", true, false):
				var kamera := k as Camera3D
				if kamera.current and kamera.get_world_3d() == welt:
					_blicke.append(kamera)
		liste = _blicke
	_ebenen.clear()
	for k in liste:
		if is_instance_valid(k) and (k as Camera3D).is_inside_tree():
			_ebenen.append_array((k as Camera3D).get_frustum())
	return not _ebenen.is_empty()


## Liegt der Ort im Sichtkegel einer Kamera (mit RAND Metern Zugabe)? Je Kamera sechs Ebenen, nach außen gerichtet.
func _im_blick(ort: Vector3) -> bool:
	var i := 0
	var n := _ebenen.size()
	while i < n:
		var innen := true
		for j in 6:
			if (_ebenen[i + j] as Plane).distance_to(ort) > RAND:
				innen = false
				break
		if innen:
			return true
		i += 6
	return false


func _denke(id: int, f: Dictionary, delta: float) -> void:
	var a: Dictionary = f.a
	var scheu: float = a.scheu
	# Ein Rudel schreckt mit kleiner Verzögerung nacheinander auf.
	if f.schreck >= 0.0:
		f.schreck -= delta
		if f.schreck < 0.0:
			_fliehe(id, f, f.vor, false)
	f.pruef -= delta
	if f.pruef <= 0.0:
		f.pruef = PRUEF_NAH if f.nah else PRUEF_FERN
		if _gefahr(id, f):
			var von := _gefahr_ort
			var weit := _gefahr_weit
			if a.zahm:
				# Hoftiere heben nur den Kopf.
				if weit < 3.0 and f.zustand == RUHE and f.anim != f.m.WACH:
					_wache(f, von, 2.5)
			elif weit < scheu:
				if f.zustand != FLUCHT or f.ziel == null:
					_fliehe(id, f, von, true)
				else:
					f.vor = von
			elif weit < scheu * 1.7 and f.zustand == RUHE and f.anim != f.m.WACH:
				_wache(f, von, _rng.randf_range(2.5, 4.5))
	f.bis -= delta
	match str(f.zustand):
		RUHE, WACH:
			if f.bis <= 0.0:
				if not ruhig and f.zustand == RUHE and _rng.randf() < 0.4:
					_wandere(f)
				else:
					_ruhe(f)
		GANG:
			if f.ziel == null or f.bis <= 0.0:
				_ruhe(f)
		FLUCHT:
			if f.ziel == null or f.bis <= 0.0:
				# Angekommen: umdrehen und sichern.
				f.ziel = null
				_wache(f, f.vor, _rng.randf_range(2.0, 4.0))


func _bewege(f: Dictionary, delta: float) -> void:
	# Schrittlänge und Takt nur neu holen, wenn die Tätigkeit gewechselt hat.
	if f.c_anim != f.anim:
		var m: GDScript = f.m
		f.c_anim = f.anim
		f.c_lang = m.schritt(f.art, f.anim) * f.mass
		f.c_takt = _halb(m.tempo(f.art, f.anim) * f.tempo)
	var lang: float = f.c_lang
	var takt: float = f.c_takt
	if f.ziel != null and lang > 0.0:
		var to: Vector3 = f.ziel - f.ort
		to.y = 0.0
		var weg: float = lang * takt / TAU * delta
		if to.length() <= weg:
			f.ort += to
			f.ziel = null
		else:
			f.ort += to.normalized() * weg
			f.gier_soll = atan2(to.x, to.z)
		f.takt += weg / lang * TAU
	else:
		f.takt += takt * delta


## Nächster Störer oder Räuber in Reichweite: true, dann stehen Ort und Entfernung in _gefahr_ort und _gefahr_weit.
func _gefahr(id: int, f: Dictionary) -> bool:
	var bester := Vector3.ZERO
	var gefunden := false
	var nah: float = maxf(float(f.a.scheu) * 1.7, 3.0)
	var ort: Vector3 = f.ort
	for s in stoerer:
		var von: Vector3 = s
		var dx := ort.x - von.x
		var dz := ort.z - von.z
		if absf(dx) < nah and absf(dz) < nah:
			var weit := sqrt(dx * dx + dz * dz)
			if weit < nah:
				nah = weit
				bester = von
				gefunden = true
	var art: String = f.art
	for rid in _raeuber:
		if rid == id:
			continue
		var jaeger: Dictionary = _raeuber[rid]
		var dort: Vector3 = jaeger.ort
		# Vor dem Räuber weicht die Beute erst auf halbe Entfernung, sonst käme sie nie zur Ruhe.
		var hx := (ort.x - dort.x) * 2.0
		var hz := (ort.z - dort.z) * 2.0
		if absf(hx) < nah and absf(hz) < nah and art in (Art.RAEUBER[jaeger.art] as Array):
			var weit2 := sqrt(hx * hx + hz * hz)
			if weit2 < nah:
				nah = weit2
				bester = dort
				gefunden = true
	_gefahr_ort = bester
	_gefahr_weit = nah
	return gefunden


func _fliehe(id: int, f: Dictionary, von: Vector3, anstecken: bool) -> void:
	_wecke(f, _uhr)
	var a: Dictionary = f.a
	var weg := Vector3(f.ort.x - von.x, 0, f.ort.z - von.z)
	if weg.length() < 0.05:
		weg = Vector3(sin(f.gier), 0, cos(f.gier))
	weg = weg.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	if f.luft == "vogel" and float(f.hoch) > 0.2:
		return
	var strecke: float = maxf(float(a.scheu), 4.0) * _rng.randf_range(1.0, 1.5)
	if f.luft == "vogel":
		strecke *= 2.0
	var ziel: Vector3 = f.ort + weg * strecke
	# Nicht quer über die ganze Karte: am Rand des weiteren Reviers seitlich ausweichen.
	var grenze: float = maxf(float(f.revier) * 2.5, strecke)
	var heim: Vector3 = f.heim
	if Vector2(ziel.x - heim.x, ziel.z - heim.z).length() > grenze:
		var seite := weg.rotated(Vector3.UP, 1.3 if _rng.randf() < 0.5 else -1.3)
		ziel = f.ort + seite * strecke
		if Vector2(ziel.x - heim.x, ziel.z - heim.z).length() > grenze:
			ziel = heim + (ziel - heim).normalized() * grenze
			ziel.y = f.ort.y
	if not _darf(ziel):
		ziel = _platz(heim, float(f.revier))
	var neu: bool = f.zustand != FLUCHT
	f.ziel = ziel
	f.vor = von
	f.zustand = FLUCHT
	f.bis = 12.0
	f.schreck = -1.0
	_wechsle(f, f.flucht)
	if f.luft == "vogel":
		# Auffliegen: im Bogen zum Landeplatz.
		f.bis = 60.0
		f.von = f.ort
		f.weg = maxf(1.0, Vector2(ziel.x - f.ort.x, ziel.z - f.ort.z).length())
		var hoehen: Vector2 = a.flughoehe
		f.gipfel = _rng.randf_range(hoehen.x, hoehen.y)
	if neu:
		aufgescheucht.emit(id)
	if anstecken and int(f.gruppe) > 0:
		for oid in _tiere:
			var o: Dictionary = _tiere[oid]
			if oid != id and o.gruppe == f.gruppe and o.zustand != FLUCHT and o.schreck < 0.0 and not o.fest:
				_wecke(o, _uhr)
				o.schreck = _rng.randf_range(0.08, 0.45)
				o.vor = von


func _wache(f: Dictionary, zu: Vector3, dauer: float) -> void:
	f.zustand = WACH
	f.bis = dauer
	var to := zu - (f.ort as Vector3)
	if Vector2(to.x, to.z).length() > 0.05:
		f.gier_soll = atan2(to.x, to.z)
	_wechsle(f, f.m.WACH)


func _ruhe(f: Dictionary) -> void:
	var wahl: Array = f.m.RUHE
	var nr: int = wahl[0] if ruhig else wahl[_rng.randi() % wahl.size()]
	f.zustand = RUHE
	f.ziel = null
	_wechsle(f, nr)
	# Eine Ruhepose läuft immer ganz durch.
	var runde: float = TAU / (float(f.m.tempo(f.art, nr)) * float(f.tempo))
	f.bis = runde * float(_rng.randi_range(1, 3))
	f.takt = 0.0


func _wandere(f: Dictionary) -> void:
	var ziel := _freier_platz(f.heim, f.revier, f.lang, f)
	if not _darf(ziel):
		_ruhe(f)
		return
	f.ziel = ziel
	f.zustand = GANG
	f.bis = 40.0
	_wechsle(f, f.m.GANG)


func _wechsle(f: Dictionary, nr: int) -> void:
	if nr == int(f.anim):
		return
	f.alt = f.anim
	f.anim = nr
	f.blende = 0.99


## Schwimmvögel: auf dem Wasser paddeln statt gehen, an Land wieder zu Fuß.
func _schwimme(f: Dictionary) -> void:
	var m: GDScript = f.m
	var nass: bool = float(f.hoch) < 0.05 and bool(wasser.call(f.ort.x, f.ort.z))
	var nr := int(f.anim)
	if nass and (nr == m.STEHEN or nr == m.PICKEN or nr == m.GEHEN or nr == m.FLATTERN):
		_wechsle(f, m.SCHWIMMEN)
	elif not nass and int(f.anim) == m.SCHWIMMEN:
		_wechsle(f, m.GANG if f.ziel != null else m.STEHEN)


func _platz(mitte: Vector3, radius: float) -> Vector3:
	var w := _rng.randf() * TAU
	var r := radius * sqrt(_rng.randf())
	return mitte + Vector3(cos(w) * r, 0, sin(w) * r)


## Ein Platz, an dem (und zu dem unterwegs) kein anderes Tier steht; nach sechs Versuchen der letzte.
func _freier_platz(mitte: Vector3, radius: float, lang: float, selbst: Dictionary = {}) -> Vector3:
	var wo := _platz(mitte, radius)
	for versuch in 6:
		var gut := _darf(wo)
		if gut:
			for oid in _tiere:
				var o: Dictionary = _tiere[oid]
				if is_same(o, selbst):
					continue
				var nah: float = (lang + float(o.lang)) * 0.55
				var dort: Vector3 = o.ziel if o.ziel != null else o.ort
				if Vector2(wo.x - dort.x, wo.z - dort.z).length() < nah:
					gut = false
					break
		if gut:
			break
		wo = _platz(mitte, radius)
	return wo


func _darf(wo: Vector3) -> bool:
	return not begehbar.is_valid() or bool(begehbar.call(wo.x, wo.z))


# --- In der Luft --------------------------------------------------------------------

## Vogel auf der Flucht: steigt im Bogen, gleitet zum Landen aus. Sonst sinkt er zu Boden.
func _fliege(f: Dictionary, delta: float) -> void:
	if f.zustand == FLUCHT and f.ziel != null:
		var ziel: Vector3 = f.ziel
		var rest := Vector2(ziel.x - f.ort.x, ziel.z - f.ort.z).length()
		var u := clampf(1.0 - rest / float(f.weg), 0.0, 1.0)
		f.hoch = float(f.gipfel) * pow(sin(PI * u), 0.7)
		f.nick = lerpf(f.nick, -0.4 * cos(PI * u), minf(1.0, delta * 6.0))
		if u > 0.8:
			_wechsle(f, f.m.GLEITEN)
	else:
		f.hoch = move_toward(f.hoch, 0.0, delta * 6.0)
		f.nick = lerpf(f.nick, 0.0, minf(1.0, delta * 8.0)) if absf(f.nick) > GIER_GENAU else 0.0


## Der Adler: zieht Kreise um seinen Platz, gleitet meist und schlägt ab und zu ein paar Mal.
func _kreise(f: Dictionary, delta: float) -> void:
	var m: GDScript = f.m
	f.bis -= delta
	if f.bis <= 0.0:
		if int(f.anim) == m.GLEITEN and not ruhig:
			_wechsle(f, m.FLIEGEN)
			f.bis = _rng.randf_range(1.4, 2.6)
		else:
			_wechsle(f, m.GLEITEN)
			f.bis = _rng.randf_range(7.0, 14.0)
			# Mal enger, mal weiter, mal höher.
			f.bahn = maxf(6.0, float(f.revier) * _rng.randf_range(1.2, 2.0))
			var hoehen: Vector2 = f.a.flughoehe
			f.gipfel = _rng.randf_range(hoehen.x, hoehen.y)
	var takt: float = m.tempo(f.art, f.anim) * f.tempo
	var schnell: float = m.schritt(f.art, f.anim) * takt / TAU
	var bahn: float = lerpf(Vector2(f.ort.x - f.heim.x, f.ort.z - f.heim.z).length(), f.bahn, minf(1.0, delta * 0.4))
	bahn = maxf(bahn, 3.0)
	f.winkel = fposmod(float(f.winkel) + float(f.dreh) * schnell / bahn * delta, TAU)
	var w: float = f.winkel
	f.ort.x = f.heim.x + cos(w) * bahn
	f.ort.z = f.heim.z + sin(w) * bahn
	f.gier = atan2(-sin(w) * float(f.dreh), cos(w) * float(f.dreh))
	f.gier_soll = f.gier
	f.roll = lerpf(f.roll, float(f.dreh) * 0.36, minf(1.0, delta * 2.0))
	f.hoch = lerpf(f.hoch, f.gipfel, minf(1.0, delta * 0.3))
	f.takt += takt * delta


## Falter, Biene, Libelle: fliegen gaukelnd von Rast zu Rast, sitzen oder schweben dort und weichen Störern.
func _gaukle(f: Dictionary, delta: float) -> void:
	var m: GDScript = f.m
	var a: Dictionary = f.a
	f.phase = fposmod(float(f.phase) + delta * 5.0 * float(f.tempo), TAU * 16.0)
	f.bis -= delta
	if f.zustand == GANG and f.ziel != null:
		var wackel: float = a.wackel
		var seite := Vector3(cos(f.gier), 0, -sin(f.gier))
		f.ab = seite * wackel * sin(f.phase) + Vector3.UP * wackel * 0.6 * sin(float(f.phase) * 1.7)
		f.hoch = move_toward(f.hoch, f.gipfel, delta * 1.2)
		return
	if f.zustand != RUHE:
		# Angekommen: rasten.
		var rast: Vector2 = a.rast
		f.zustand = RUHE
		f.bis = _rng.randf_range(rast.x, rast.y)
		f.sitz = _rng.randf() < float(a.sitzt)
		f.gipfel = _rng.randf_range(0.0, 0.3) if f.sitz else float(f.hoch)
		_wechsle(f, m.SCHWEBEN)
	f.ab = (f.ab as Vector3).lerp(Vector3.ZERO, minf(1.0, delta * 5.0))
	f.hoch = move_toward(f.hoch, f.gipfel, delta * 1.0)
	if f.sitz and is_equal_approx(f.hoch, f.gipfel):
		_wechsle(f, m.SITZEN)
	var los: bool = f.bis <= 0.0 and not ruhig
	var ziel := Vector3.ZERO
	var weicht := false
	# Nach Störern schauen sie wie das übrige Wild viermal je Sekunde, nicht jedes Bild.
	f.pruef -= delta
	if f.pruef > 0.0 and not los:
		return
	f.pruef = 0.25
	var scheu: float = a.scheu
	var ort: Vector3 = f.ort
	for stoer in stoerer:
		var von: Vector3 = stoer
		if absf(ort.x - von.x) >= scheu or absf(ort.z - von.z) >= scheu:
			continue
		var weg := Vector2(ort.x - von.x, ort.z - von.z)
		if weg.length() < scheu and float(f.hoch) < 2.2:
			# Auf und davon, weg vom Störer.
			los = true
			weicht = true
			var fort := Vector3(weg.x, 0, weg.y).normalized() if weg.length() > 0.01 else Vector3(cos(f.phase), 0, sin(f.phase))
			ziel = f.ort + fort.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(1.5, 3.0)
			break
	if los:
		var hoehen: Vector2 = a.flughoehe
		f.ziel = ziel if weicht else _platz(f.heim, f.revier)
		f.zustand = GANG
		f.bis = 30.0
		f.gipfel = _rng.randf_range(hoehen.x, hoehen.y)
		_wechsle(f, m.FLIEGEN)


# --- Zeichnen -----------------------------------------------------------------------

func _anlegen(e: Dictionary, mesh: Mesh, platz: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = platz
	mm.visible_instance_count = 0
	e.mm = mm
	if e.node == null:
		var node := MultiMeshInstance3D.new()
		node.material_override = _stoff(e.rig)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		e.node = node
	(e.node as MultiMeshInstance3D).multimesh = mm


## Eigenes Material je Gerüst: Die Uhr darin gehört diesem Leben allein.
func _stoff(rig: Dictionary) -> ShaderMaterial:
	var vorlage: ShaderMaterial = Art.FigRig.material(rig)
	if not _stoffe.has(vorlage):
		_stoffe[vorlage] = vorlage.duplicate()
	return _stoffe[vorlage]
