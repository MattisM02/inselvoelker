extends Node3D
## Die Schar: die bequeme Schau-Variante der Figuren-Bibliothek. Verwaltet beliebig viele Insulaner, Wächter,
## Schafe und Vögel, zeichnet sie je Modell in einem MultiMesh und kümmert sich um das Lebendige: weiches
## Überblenden zwischen Tätigkeiten, Schritte passend zum Weg (keine rutschenden Füße), wechselnde Ruheposen,
## kleine Unterschiede in Größe, Tempo und Farbton.
##
## Wer die Figuren selbst zeichnet (eigenes MultiMesh), braucht die Schar nicht: fig_netz.gd liefert die Meshes,
## fig_rig.gd das Material, die Nummern stehen in fig_posen.gd und fig_tiere.gd.

signal angekommen(id: int)
## Ein Insulaner hat in seiner Arbeit einen Augenblick aus P.EREIGNISSE erreicht ("schlag", "stich", "wurf", …):
## jetzt gehören Ton, Späne und das Zucken des Rohstoffs hin.
signal ereignis(id: int, name: String)

const FigRig = preload("res://scripts/aufbau/inhalt/figuren/fig_rig.gd")
const FigNetz = preload("res://scripts/aufbau/inhalt/figuren/fig_netz.gd")
const P = preload("res://scripts/aufbau/inhalt/figuren/fig_posen.gd")
const T = preload("res://scripts/aufbau/inhalt/figuren/fig_tiere.gd")

const BLENDE := 0.22

## Höhe des Bodens: func(x, z) -> float. Ohne Angabe bleibt die Höhe, die man setzt.
var boden := Callable()
## Weniger Bewegung (Option im Spiel): Ruheposen wechseln nicht von selbst.
var ruhig := false
## Startwert für alle Zufallsvarianten: gleiche Zahl, gleiche Schar.
var keim := 1:
	set(value):
		keim = value
		_rng.seed = value

var _rng := RandomNumberGenerator.new()
var _figuren := {}
var _mm := {}
var _next := 1
var _arten := {}


func _init() -> void:
	_rng.seed = keim
	_arten = {
		"mensch": {"rig": P.rig(), "tempo": P.TEMPO, "schritt": P.SCHRITT, "gang": P.GEHEN, "ruhe": P.RUHE},
		"schaf": {"rig": T.schaf(), "tempo": T.SCHAF_TEMPO, "schritt": T.SCHAF_SCHRITT, "gang": T.S_GEHEN, "ruhe": [T.S_STEHEN, T.S_KAUEN]},
		"vogel": {"rig": T.vogel(), "tempo": T.VOGEL_TEMPO, "schritt": {}, "gang": T.V_HUEPFEN, "ruhe": [T.V_SITZEN, T.V_PICKEN]},
	}


# --- Figuren anlegen ----------------------------------------------------------------

func insulaner(farbe: Color, form: String, art := "kittel") -> int:
	return _neu("mensch", FigNetz.insulaner(farbe, form, art), 0.07)


func waechter(farbe: Color, form: String) -> int:
	return _neu("mensch", FigNetz.waechter(farbe, form), 0.04)


## Truppe nach Schlüssel: "bogenschuetze", "speertraeger" oder "spaeher" (FigNetz.TRUPPEN).
func truppe(key: String, farbe: Color, form: String) -> int:
	return _neu("mensch", FigNetz.truppe(key, farbe, form), 0.05)


## groesse 1 = Mutterschaf, etwa 0,55 = Lamm.
func schaf(groesse := 1.0) -> int:
	var id := _neu("schaf", FigNetz.schaf(), 0.08)
	_figuren[id].mass *= groesse
	return id


func vogel() -> int:
	return _neu("vogel", FigNetz.vogel(), 0.12)


func _neu(art: String, mesh: Mesh, streuung: float) -> int:
	var id := _next
	_next += 1
	_figuren[id] = {
		"art": art, "mesh": mesh, "ort": Vector3.ZERO, "gier": 0.0, "gier_soll": 0.0,
		"mass": 1.0 + _rng.randf_range(-streuung, streuung), "tempo": _rng.randf_range(0.9, 1.12),
		"eile": 1.0, "anim": 0, "takt": _rng.randf() * TAU, "keim": _rng.randf_range(0.02, 0.98),
		"alt": 0, "blende": 0.0, "last": -1, "ziel": null, "gang": 0, "schnell": 1.3,
		"ruhe": false, "ruhe_bis": 0.0, "hoehe": 0.0, "frei": false,
	}
	return id


func entferne(id: int) -> void:
	_figuren.erase(id)


func anzahl() -> int:
	return _figuren.size()


func gibt(id: int) -> bool:
	return _figuren.has(id)


# --- Steuern ------------------------------------------------------------------------

## Stellt die Figur hin. gier: Drehung um die Hochachse, 0 = Blick nach +Z.
func setze(id: int, ort: Vector3, gier := NAN) -> void:
	var f: Dictionary = _figuren[id]
	f.ort = ort
	if not is_nan(gier):
		f.gier = gier
		f.gier_soll = gier


func ort(id: int) -> Vector3:
	return _figuren[id].ort


func blick(id: int, gier: float) -> void:
	_figuren[id].gier_soll = gier


func blick_zu(id: int, punkt: Vector3) -> void:
	var f: Dictionary = _figuren[id]
	var to: Vector3 = punkt - f.ort
	if Vector2(to.x, to.z).length() > 0.01:
		f.gier_soll = atan2(to.x, to.z)


## Tätigkeit als Name ("axt") oder Nummer. eile: Faktor auf das empfohlene Tempo.
func spiele(id: int, was: Variant, eile := 1.0) -> void:
	var f: Dictionary = _figuren[id]
	f.ruhe = false
	f.ziel = null
	f.eile = eile
	_wechsle(f, _nummer(f, was))


## Ruhen: wartet und wechselt von selbst zwischen den Ruheposen.
func ruhe(id: int) -> void:
	var f: Dictionary = _figuren[id]
	f.ziel = null
	f.eile = 1.0
	if not f.ruhe:
		f.ruhe = true
		f.ruhe_bis = 0.0


## Geht zum Ziel (Schritte passend zum Weg) und meldet `angekommen`. gang: Tätigkeit unterwegs (Standard gehen),
## schnell: Meter je Sekunde.
func gehe(id: int, ziel: Vector3, schnell := 1.3, gang: Variant = null) -> void:
	var f: Dictionary = _figuren[id]
	f.ziel = ziel
	f.schnell = schnell
	f.ruhe = false
	f.gang = int(_arten[f.art].gang) if gang == null else _nummer(f, gang)
	_wechsle(f, f.gang)


func unterwegs(id: int) -> bool:
	return _figuren[id].ziel != null


## Last in der Kiepe (0 Holz, 1 Lehm, 2 Wolle, 3 Getreide, 4 Erz; -1 keine). Sichtbar, solange die Figur trägt.
func last(id: int, r: int) -> void:
	_figuren[id].last = r


## Frei fliegende Figur (Vogel): die Höhe wird nicht auf den Boden gesetzt.
func frei(id: int, an := true) -> void:
	_figuren[id].frei = an


## Takt von Hand setzen (0..TAU), etwa für Standbilder mit eile = 0.
func takt(id: int, wert: float) -> void:
	_figuren[id].takt = wert


## Größe der Figur (1 = Grundmaß).
func groesse(id: int, wert: float) -> void:
	_figuren[id].mass = wert


func taetigkeit(id: int) -> int:
	return _figuren[id].anim


func _nummer(f: Dictionary, was: Variant) -> int:
	if was is String or was is StringName:
		var nr := FigRig.nummer(_arten[f.art].rig, str(was))
		assert(nr >= 0, "Unbekannte Tätigkeit: %s" % was)
		return maxi(nr, 0)
	return int(was)


func _wechsle(f: Dictionary, nr: int) -> void:
	if nr == f.anim:
		return
	f.alt = f.anim
	f.blende = 1.0
	f.anim = nr


# --- Jedes Bild ---------------------------------------------------------------------

func _process(delta: float) -> void:
	schritt(delta)


## Bewegt alle Figuren um delta Sekunden weiter und zeichnet sie (läuft sonst von selbst in _process).
func schritt(delta: float) -> void:
	for key in _mm:
		_mm[key].n = 0
	var da: Array = []
	var faellig: Array = []
	# Nur wenn jemand zuhört: sonst kostet die Abfrage bei vielen Figuren unnötig Zeit.
	var melden := has_connections(&"ereignis")
	for id in _figuren:
		var f: Dictionary = _figuren[id]
		var art: Dictionary = _arten[f.art]
		var takt_alt: float = f.takt
		if f.ziel != null:
			var to: Vector3 = f.ziel - f.ort
			if not f.frei:
				to.y = 0.0
			var weg: float = f.schnell * delta
			if to.length() <= weg:
				f.ort += to
				f.ziel = null
				f.ruhe = true
				f.ruhe_bis = 0.0
				da.append(id)
			else:
				f.ort += to.normalized() * weg
				f.gier_soll = atan2(to.x, to.z)
			var lang: float = float((art.schritt as Dictionary).get(f.anim, 0.0)) * f.mass
			if lang > 0.0:
				f.takt += weg / lang * TAU
			else:
				f.takt += float(art.tempo[f.anim]) * f.tempo * delta
		else:
			if f.ruhe and f.ruhe_bis <= 0.0:
				var wahl: Array = art.ruhe
				var nr: int = wahl[0] if ruhig else wahl[_rng.randi() % wahl.size()]
				_wechsle(f, nr)
				# Eine Ruhepose läuft immer ganz durch, dann kommt die nächste.
				var dauer: float = TAU / (float(art.tempo[nr]) * f.tempo)
				f.ruhe_bis = dauer * (1.0 if nr != wahl[0] else float(_rng.randi_range(1, 2)))
				f.takt = 0.0
			f.ruhe_bis -= delta
			f.takt += float(art.tempo[f.anim]) * f.tempo * f.eile * delta
		if melden and f.art == "mensch" and P.EREIGNISSE.has(f.anim):
			for name in P.ereignisse(f.anim, takt_alt, f.takt):
				faellig.append([id, name])
		f.takt = fposmod(f.takt, TAU)
		f.blende = maxf(0.0, f.blende - delta / BLENDE)
		f.gier = lerp_angle(f.gier, f.gier_soll, minf(1.0, delta * 9.0))
		if boden.is_valid() and not f.frei:
			f.ort.y = boden.call(f.ort.x, f.ort.z)
		var xf := Transform3D(Basis.from_euler(Vector3(0, f.gier, 0)).scaled(Vector3.ONE * f.mass), f.ort)
		var daten := Color(f.takt, f.anim, f.keim, float(f.alt) + minf(0.99, f.blende))
		_zeichne(f.mesh, art.rig, xf, daten)
		if f.art == "mensch" and int(f.last) >= 0 and (f.anim == P.TRAGEN or (f.alt == P.TRAGEN and f.blende > 0.0)):
			_zeichne(FigNetz.last(int(f.last)), art.rig, xf, daten)
	for key in _mm:
		(_mm[key].mm as MultiMesh).visible_instance_count = _mm[key].n
	for id in da:
		angekommen.emit(id)
	for e in faellig:
		ereignis.emit(e[0], e[1])


func _zeichne(mesh: Mesh, rig: Dictionary, xf: Transform3D, daten: Color) -> void:
	var key := mesh.get_instance_id()
	if not _mm.has(key):
		_mm[key] = {"mm": null, "n": 0, "node": null, "rig": rig}
		_anlegen(_mm[key], mesh, 32)
	var e: Dictionary = _mm[key]
	var mm: MultiMesh = e.mm
	if e.n >= mm.instance_count:
		# Voll: doppelt so groß neu anlegen (die Figuren davor werden in diesem Bild noch einmal gesetzt).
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
		node.material_override = FigRig.material(e.rig)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Die Figuren stehen überall in der Welt: nie als Ganzes wegschneiden.
		node.custom_aabb = AABB(Vector3(-4096, -64, -4096), Vector3(8192, 512, 8192))
		add_child(node)
		e.node = node
	(e.node as MultiMeshInstance3D).multimesh = mm
