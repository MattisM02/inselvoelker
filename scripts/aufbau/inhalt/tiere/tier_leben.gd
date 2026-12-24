extends Node3D
## Das Leben der Tiere: stellt Wild und Hoftiere in ihren Lebensraum und lässt sie von selbst leben.
## Sie ruhen, äsen, wandern in ihrem Revier, sichern, wenn jemand näher kommt, und fliehen, wenn er zu nah ist.
## Ein Rudel flieht gemeinsam; Hasen und Mäuse weichen auch dem Fuchs. Gezeichnet wird je Art ein MultiMesh.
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
## Orte, vor denen das Wild scheut (Insulaner, Wächter, Baustellen): Array aus Vector3.
var stoerer: Array = []
## Weniger Bewegung (Option im Spiel): kein Wandern von selbst, Fliehen bleibt.
var ruhig := false
## Startwert für alle Zufallsvarianten: gleiche Zahl, gleiches Leben.
var keim := 1:
	set(value):
		keim = value
		_rng.seed = value

var _rng := RandomNumberGenerator.new()
var _tiere := {}
var _mm := {}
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
		"lang": float(m.laenge(art)) * groesse,
	}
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


## Übliche Besetzung eines Lebensraums ("wald", "fels", "wiese", "korn", "heide", "hof").
## menge: Faktor auf die Anzahl (0,5 = halb so viele, mindestens eins je Art).
func besiedle(lebensraum: String, mitte: Vector3, radius: float, menge := 1.0) -> Array:
	var liste: Array = []
	for e in Art.LEBENSRAUM.get(lebensraum, []):
		if not Art.gibt(str(e[0])):
			continue
		var n := maxi(1, roundi(float(e[1]) * menge))
		if e[2]:
			liste.append_array(rudel(str(e[0]), _platz(mitte, radius * 0.6), radius * 0.45, n))
		else:
			for i in n:
				liste.append(tier(str(e[0]), _freier_platz(mitte, radius * 0.85, Art.laenge(str(e[0]))), radius * 0.4))
	return liste


func entferne(id: int) -> void:
	_tiere.erase(id)


func raeume() -> void:
	_tiere.clear()


func anzahl() -> int:
	return _tiere.size()


func gibt(id: int) -> bool:
	return _tiere.has(id)


func ids() -> Array:
	return _tiere.keys()


# --- Abfragen und Steuern -----------------------------------------------------------

func ort(id: int) -> Vector3:
	return _tiere[id].ort


func art_von(id: int) -> String:
	return _tiere[id].art


## "ruhe", "gang", "wach" oder "flucht".
func zustand(id: int) -> String:
	return _tiere[id].zustand


func taetigkeit(id: int) -> int:
	return _tiere[id].anim


func setze(id: int, wo: Vector3, gier := NAN) -> void:
	var f: Dictionary = _tiere[id]
	f.ort = wo
	f.heim = wo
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
	f.fest = true
	f.ziel = null
	_wechsle(f, nr)
	if not is_nan(takt):
		f.takt = takt
		f.blende = 0.0


func frei(id: int) -> void:
	var f: Dictionary = _tiere[id]
	f.fest = false
	f.zustand = RUHE
	f.bis = 0.0


## Schickt das Tier zu einem Punkt (gehend oder, mit eilig, fliehend).
func gehe(id: int, ziel: Vector3, eilig := false) -> void:
	var f: Dictionary = _tiere[id]
	f.fest = false
	f.ziel = ziel
	f.zustand = FLUCHT if eilig else GANG
	f.bis = 30.0
	_wechsle(f, f.m.FLUCHT if eilig else f.m.GANG)


## Schreckt alle scheuen Tiere im Umkreis auf (ein Ruf, ein fallender Baum).
func scheuche(von: Vector3, radius := 8.0) -> void:
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		if f.fest or f.a.zahm:
			continue
		if Vector2(f.ort.x - von.x, f.ort.z - von.z).length() <= radius:
			_fliehe(id, f, von, false)


# --- Ablauf -------------------------------------------------------------------------

func _process(delta: float) -> void:
	schritt(delta)


## Ein Zeitschritt (auch von Hand, z. B. im Test).
func schritt(delta: float) -> void:
	for key in _mm:
		_mm[key].n = 0
	var raeuber := {}
	for id in _tiere:
		var jaeger: Dictionary = _tiere[id]
		if Art.RAEUBER.has(jaeger.art):
			raeuber[id] = jaeger
	for id in _tiere:
		var f: Dictionary = _tiere[id]
		if not f.fest:
			_denke(id, f, delta, raeuber)
		_bewege(f, delta)
		f.takt = fposmod(f.takt, TAU)
		f.blende = maxf(0.0, f.blende - delta / BLENDE)
		f.gier = lerp_angle(f.gier, f.gier_soll, minf(1.0, delta * (10.0 if f.zustand == FLUCHT else 5.0)))
		if boden.is_valid():
			f.ort.y = boden.call(f.ort.x, f.ort.z)
		var xf := Transform3D(Basis.from_euler(Vector3(0, f.gier, 0)).scaled(Vector3.ONE * f.mass), f.ort)
		_zeichne(f.mesh, f.rig, xf, Color(f.takt, f.anim, f.keim, float(f.alt) + minf(0.99, f.blende)))
	for key in _mm:
		(_mm[key].mm as MultiMesh).visible_instance_count = _mm[key].n


func _denke(id: int, f: Dictionary, delta: float, raeuber: Dictionary) -> void:
	var a: Dictionary = f.a
	var scheu: float = a.scheu
	# Ein Rudel schreckt mit kleiner Verzögerung nacheinander auf.
	if f.schreck >= 0.0:
		f.schreck -= delta
		if f.schreck < 0.0:
			_fliehe(id, f, f.vor, false)
	f.pruef -= delta
	if f.pruef <= 0.0:
		f.pruef = 0.25
		var gefahr: Variant = _gefahr(id, f, raeuber)
		if gefahr != null:
			var von: Vector3 = gefahr.ort
			var weit: float = gefahr.weit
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
	var m: GDScript = f.m
	var lang: float = m.schritt(f.art, f.anim) * f.mass
	var takt: float = m.tempo(f.art, f.anim) * f.tempo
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


## Nächster Störer oder Räuber in Reichweite als {ort, weit} (null, wenn keiner).
func _gefahr(id: int, f: Dictionary, raeuber: Dictionary) -> Variant:
	var bester := Vector3.ZERO
	var gefunden := false
	var nah: float = maxf(float(f.a.scheu) * 1.7, 3.0)
	for s in stoerer:
		var von: Vector3 = s
		var weit := Vector2(f.ort.x - von.x, f.ort.z - von.z).length()
		if weit < nah:
			nah = weit
			bester = von
			gefunden = true
	for rid in raeuber:
		if rid == id:
			continue
		var jaeger: Dictionary = raeuber[rid]
		if f.art in (Art.RAEUBER[jaeger.art] as Array):
			# Vor dem Räuber weicht die Beute erst auf halbe Entfernung, sonst käme sie nie zur Ruhe.
			var weit2 := Vector2(f.ort.x - jaeger.ort.x, f.ort.z - jaeger.ort.z).length() * 2.0
			if weit2 < nah:
				nah = weit2
				bester = jaeger.ort
				gefunden = true
	return {"ort": bester, "weit": nah} if gefunden else null


func _fliehe(id: int, f: Dictionary, von: Vector3, anstecken: bool) -> void:
	var a: Dictionary = f.a
	var weg := Vector3(f.ort.x - von.x, 0, f.ort.z - von.z)
	if weg.length() < 0.05:
		weg = Vector3(sin(f.gier), 0, cos(f.gier))
	weg = weg.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	var strecke: float = maxf(float(a.scheu), 4.0) * _rng.randf_range(1.0, 1.5)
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
	_wechsle(f, f.m.FLUCHT)
	if neu:
		aufgescheucht.emit(id)
	if anstecken and int(f.gruppe) > 0:
		for oid in _tiere:
			var o: Dictionary = _tiere[oid]
			if oid != id and o.gruppe == f.gruppe and o.zustand != FLUCHT and o.schreck < 0.0 and not o.fest:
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


# --- Zeichnen -----------------------------------------------------------------------

func _zeichne(mesh: Mesh, rig: Dictionary, xf: Transform3D, daten: Color) -> void:
	var key := mesh.get_instance_id()
	if not _mm.has(key):
		_mm[key] = {"mm": null, "n": 0, "node": null, "rig": rig}
		_anlegen(_mm[key], mesh, 16)
	var e: Dictionary = _mm[key]
	var mm: MultiMesh = e.mm
	if e.n >= mm.instance_count:
		# Voll: doppelt so groß neu anlegen.
		var alt: MultiMesh = mm
		_anlegen(e, mesh, alt.instance_count * 2)
		mm = e.mm
		for i in e.n:
			mm.set_instance_transform(i, alt.get_instance_transform(i))
			mm.set_instance_custom_data(i, alt.get_instance_custom_data(i))
	mm.set_instance_transform(e.n, xf)
	mm.set_instance_custom_data(e.n, daten)
	e.n += 1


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
		node.material_override = Art.FigRig.material(e.rig)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Die Tiere stehen überall in der Welt: nie als Ganzes wegschneiden.
		node.custom_aabb = AABB(Vector3(-4096, -64, -4096), Vector3(8192, 512, 8192))
		add_child(node)
		e.node = node
	(e.node as MultiMeshInstance3D).multimesh = mm
