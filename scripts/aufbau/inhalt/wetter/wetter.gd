extends Node3D
## Aufbau-Inhalt, Wetter: die Schnittstelle. Tageszeit, Wetter, Wind und Jahreszeit als ein Knoten.
## Einhängen genügt; er bringt Himmel, Licht, Wolken, Regen, Schnee, Decke und Lichter mit.
## Eigenständig: hängt an keiner Spieldatei und an keiner anderen Bibliothek.
##
##     const Wetter = preload("res://scripts/aufbau/inhalt/wetter/wetter.gd")
##     var wetter = Wetter.new()
##     add_child(wetter)
##     wetter.setze_zeit(7.5)                         # Uhrzeit 0..24
##     wetter.tageslaenge = 600.0                     # ein Tag in 10 Minuten (0 = Uhr steht)
##     wetter.setze("regen", 0.8)                     # klar, wolkig, regen, schnee, nebel, sturm
##     wetter.setze_wind(1.2, Vector2(1, 0.3))        # 0 still, 1 leicht, 3 Sturm
##     wetter.setze_jahreszeit("herbst")
##     wetter.melde_windmaterial(BiMesh.material())   # Bäume, Korn, Fahnen wiegen mit dem Wind
##     wetter.belege(welt, true)                      # Nässe, Schnee, Jahreszeit auf diese Meshes
##
## Alle Übergänge gleiten. `sofort()` springt ans Ziel (Laden eines Spielstands, Vorschaubilder).

signal art_geaendert(art: String, staerke: float)
## Ein Blitz zuckt. staerke 0..1.
signal blitz(staerke: float)
## Der Donner dazu, etwas später. Hier hängt der Aufbau seinen Ton an.
signal donner(staerke: float)

const Farben = preload("res://scripts/aufbau/inhalt/wetter/we_farben.gd")
const Himmel = preload("res://scripts/aufbau/inhalt/wetter/we_himmel.gd")
const Wolken = preload("res://scripts/aufbau/inhalt/wetter/we_wolken.gd")
const Niederschlag = preload("res://scripts/aufbau/inhalt/wetter/we_niederschlag.gd")
const Decke = preload("res://scripts/aufbau/inhalt/wetter/we_decke.gd")
const Lichter = preload("res://scripts/aufbau/inhalt/wetter/we_lichter.gd")

const ARTEN: Array = ["klar", "wolkig", "regen", "schnee", "nebel", "sturm"]
const KANAELE: Array = ["wolken", "regen", "schnee", "nebel", "dunkel", "wind", "blitz"]

var himmel: Himmel
var wolken: Wolken
var regen: Niederschlag
var schnee: Niederschlag
var decke: Decke
var lichter: Lichter

var zeit := Himmel.STIL_STUNDE
## Sekunden für einen ganzen Tag; 0 = die Uhr steht.
var tageslaenge := 0.0
var art := "klar"
var staerke := 1.0
## Grundwind, den das Spiel setzt; das Wetter legt seinen Teil darauf.
var wind_grund := 1.0
var wind_richtung := Vector2(0.94, 0.34)
## 0 Frühling, 1 Sommer, 2 Herbst, 3 Winter.
var jahreszeit := 1.0
## Nässe und Schneeschicht (0..1) wachsen mit dem Niederschlag und gehen danach langsam zurück.
var naesse := 0.0
var schneedecke := 0.0
## 0 schaltet das Aufblitzen ab (Lichtempfindlichkeit, „Bewegung reduzieren“); der Donner bleibt.
var blitz_hell := 1.0
## Folgt dieser Kamera mit Regen und Wolken; ohne Angabe der Kamera des Bildes.
var kamera: Camera3D

var _ist := {}
var _soll := {}
var _tempo := 0.25
var _jahr_soll := 1.0
var _jahr_tempo := 0.0
var _windmaterialien: Array = []
var _blitz := 0.0
var _blitz_warten := 4.0
var _blitz_nach := -1.0
var _blitz_richtung := 20.0
var _donner_in := -1.0
var _donner_staerke := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 2412
	for k in KANAELE:
		_ist[k] = 0.0
	_soll = ziel("klar", 1.0)
	_ist = _soll.duplicate()
	himmel = Himmel.new()
	himmel.name = &"Himmel"
	add_child(himmel)
	wolken = Wolken.new()
	wolken.name = &"Wolken"
	add_child(wolken)
	regen = Niederschlag.neu("regen")
	add_child(regen)
	schnee = Niederschlag.neu("schnee")
	add_child(schnee)
	decke = Decke.new()
	lichter = Lichter.new()
	lichter.name = &"Lichter"
	add_child(lichter)
	for n in [regen, schnee]:
		n.set_meta(&"wetter_frei", true)
	for w in wolken.get_children():
		w.set_meta(&"wetter_frei", true)
	_wende_an(0.0)
	wolken.setze_dichte(_ist["wolken"], true)


func _process(delta: float) -> void:
	if tageslaenge > 0.0:
		zeit = fposmod(zeit + delta * 24.0 / tageslaenge, 24.0)
	for k in KANAELE:
		_ist[k] = move_toward(float(_ist[k]), float(_soll[k]), delta * _tempo)
	if _jahr_tempo > 0.0:
		# Auf dem kürzeren Weg um den Jahreskreis gleiten.
		var weg := fposmod(_jahr_soll - jahreszeit + 2.0, 4.0) - 2.0
		jahreszeit = fposmod(jahreszeit + clampf(weg, -delta * _jahr_tempo, delta * _jahr_tempo), 4.0)
	# Nässe und Schnee sammeln sich und vergehen. Im Winter bleibt der Schnee liegen.
	var winter := 1.0 - clampf(absf(fposmod(jahreszeit - 3.0 + 2.0, 4.0) - 2.0), 0.0, 1.0)
	naesse = clampf(naesse + delta * (float(_ist["regen"]) * 0.22 - 0.03 * (1.0 - float(_ist["regen"]))), 0.0, 1.0)
	var schmelze := lerpf(0.035, 0.0, winter) + float(_ist["regen"]) * 0.12
	schneedecke = clampf(schneedecke + delta * (float(_ist["schnee"]) * 0.11 - schmelze * (1.0 - float(_ist["schnee"]))), 0.0, 1.0)
	_blitzen(delta)
	_wende_an(delta)


# --- Ansteuern ----------------------------------------------------------------------------------

## Uhrzeit 0..24, sofort.
func setze_zeit(stunde: float) -> void:
	zeit = fposmod(stunde, 24.0)
	_wende_an(0.0)


## Wetter wählen. art: eine aus ARTEN. staerke 0..1. uebergang: Sekunden bis zum vollen Wetter.
func setze(art_: String, staerke_ := 1.0, uebergang := 6.0) -> void:
	if not ARTEN.has(art_):
		push_warning("Wetter: unbekannte Art %s" % art_)
		return
	art = art_
	staerke = clampf(staerke_, 0.0, 1.0)
	_soll = ziel(art, staerke)
	_tempo = 1.0 / maxf(uebergang, 0.01)
	if uebergang <= 0.0:
		sofort()
	art_geaendert.emit(art, staerke)


## Grundwind: 0 still, 1 leichter Wind, 3 Sturm. richtung (x, z), wohin er weht.
func setze_wind(staerke_: float, richtung := Vector2.ZERO) -> void:
	wind_grund = clampf(staerke_, 0.0, 4.0)
	if richtung.length() > 0.001:
		wind_richtung = richtung.normalized()
	_wende_an(0.0)


## Jahreszeit als Name ("fruehling", "sommer", "herbst", "winter") oder Zahl 0..4.
## uebergang: Sekunden für den Wechsel; 0 = sofort.
func setze_jahreszeit(j, uebergang := 0.0) -> void:
	var wert := 1.0
	if j is String or j is StringName:
		wert = float(maxi(Farben.JAHRESZEITEN.find(String(j)), 0))
	else:
		wert = fposmod(float(j), 4.0)
	_jahr_soll = wert
	if uebergang <= 0.0:
		jahreszeit = wert
		_jahr_tempo = 0.0
		_wende_an(0.0)
	else:
		_jahr_tempo = 1.0 / uebergang


## Springt ohne Übergang ans Ziel: Wetter voll da, Boden nass oder weiß, wie es zum Wetter gehört.
func sofort() -> void:
	_ist = _soll.duplicate()
	jahreszeit = _jahr_soll
	naesse = 1.0 if float(_ist["regen"]) > 0.05 else 0.0
	schneedecke = minf(float(_ist["schnee"]), 0.85) if float(_ist["schnee"]) > 0.05 else 0.0
	wolken.setze_dichte(_ist["wolken"], true)
	_wende_an(0.0)


func setze_naesse(n: float) -> void:
	naesse = clampf(n, 0.0, 1.0)
	_wende_an(0.0)


func setze_schneedecke(s: float) -> void:
	schneedecke = clampf(s, 0.0, 1.0)
	_wende_an(0.0)


## Ein Material mit den Uniformen `wind` (float) und `wind_richtung` (vec2) folgt ab jetzt dem Wind,
## z. B. BiMesh.material() der Biom-Bibliothek.
func melde_windmaterial(m: ShaderMaterial) -> void:
	if m != null and not _windmaterialien.has(m):
		_windmaterialien.append(m)
		_wende_an(0.0)


## Nässe, Schnee und Jahreszeit auf alle Meshes unter `wurzel` (siehe we_decke.gd).
func belege(wurzel: Node, wiegt := false) -> int:
	return decke.belege(wurzel, wiegt)


## Löst sofort einen Blitz aus (sonst kommen sie im Sturm von selbst).
func blitze(staerke_ := 1.0) -> void:
	_blitz = clampf(staerke_, 0.0, 1.0)
	_blitz_nach = _rng.randf_range(0.09, 0.16)
	_blitz_richtung = _rng.randf_range(-180.0, 180.0)
	_donner_in = _rng.randf_range(0.5, 2.4)
	_donner_staerke = _blitz
	blitz.emit(_blitz)


# --- Abfragen -----------------------------------------------------------------------------------

## 0 Tag … 1 Nacht.
func nacht() -> float:
	return himmel.nacht()


## Wind, wie er gerade weht (Grundwind plus Wetter).
func wind() -> float:
	return wind_grund + float(_ist["wind"])


## Der Kanal, wie er gerade steht: wolken, regen, schnee, nebel, dunkel, wind, blitz (0..1, wind bis 2).
func wert(kanal: String) -> float:
	return float(_ist.get(kanal, 0.0))


## Ob alle Übergänge am Ziel sind.
func ruht() -> bool:
	for k in KANAELE:
		if absf(float(_ist[k]) - float(_soll[k])) > 0.002:
			return false
	return true


## Name der Jahreszeit, die gerade überwiegt.
func jahreszeit_name() -> String:
	return Farben.JAHRESZEITEN[int(round(jahreszeit)) % 4]


## Der Stand als Wörterbuch (für Spielstände) und zurück.
func stand() -> Dictionary:
	return {"zeit": zeit, "art": art, "staerke": staerke, "wind": wind_grund, "richtung": [wind_richtung.x, wind_richtung.y],
		"jahreszeit": _jahr_soll, "naesse": naesse, "schneedecke": schneedecke}


func lade(s: Dictionary) -> void:
	zeit = fposmod(float(s.get("zeit", zeit)), 24.0)
	wind_grund = clampf(float(s.get("wind", wind_grund)), 0.0, 4.0)
	var r = s.get("richtung", null)
	if r is Array and r.size() == 2 and Vector2(float(r[0]), float(r[1])).length() > 0.001:
		wind_richtung = Vector2(float(r[0]), float(r[1])).normalized()
	_jahr_soll = fposmod(float(s.get("jahreszeit", _jahr_soll)), 4.0)
	_jahr_tempo = 0.0
	var a := str(s.get("art", art))
	setze(a if ARTEN.has(a) else "klar", float(s.get("staerke", staerke)), 0.0)
	naesse = clampf(float(s.get("naesse", naesse)), 0.0, 1.0)
	schneedecke = clampf(float(s.get("schneedecke", schneedecke)), 0.0, 1.0)
	_wende_an(0.0)


## Zielwerte der Kanäle für eine Wetterart bei Stärke s.
static func ziel(art_: String, s: float) -> Dictionary:
	var z := {"wolken": 0.14, "regen": 0.0, "schnee": 0.0, "nebel": 0.0, "dunkel": 0.0, "wind": 0.0, "blitz": 0.0}
	match art_:
		"wolkig":
			z["wolken"] = 0.3 + 0.5 * s
			z["dunkel"] = 0.25 * s
		"regen":
			z["wolken"] = 0.65 + 0.35 * s
			z["regen"] = 0.25 + 0.75 * s
			z["nebel"] = 0.12 * s
			z["dunkel"] = 0.45 + 0.3 * s
			z["wind"] = 0.3 * s
		"schnee":
			z["wolken"] = 0.7 + 0.3 * s
			z["schnee"] = 0.25 + 0.75 * s
			z["nebel"] = 0.16 * s
			z["dunkel"] = 0.3 + 0.2 * s
		"nebel":
			z["wolken"] = 0.35
			z["nebel"] = 0.35 + 0.65 * s
			z["dunkel"] = 0.3 * s
		"sturm":
			z["wolken"] = 1.0
			z["regen"] = 0.6 + 0.4 * s
			z["nebel"] = 0.14 * s
			z["dunkel"] = 0.7 + 0.25 * s
			z["wind"] = 0.8 + 1.2 * s
			z["blitz"] = 0.4 + 0.6 * s
	return z


# --- Innen --------------------------------------------------------------------------------------

func _blitzen(delta: float) -> void:
	var lust: float = _ist["blitz"]
	if lust > 0.05:
		_blitz_warten -= delta
		if _blitz_warten <= 0.0:
			_blitz_warten = _rng.randf_range(3.0, 9.0) / lust
			blitze(_rng.randf_range(0.6, 1.0))
	# Der Blitz klingt schnell ab und zuckt einmal nach.
	_blitz = move_toward(_blitz, 0.0, delta * 5.5)
	if _blitz_nach > 0.0:
		_blitz_nach -= delta
		if _blitz_nach <= 0.0:
			_blitz = maxf(_blitz, _donner_staerke * 0.7)
	if _donner_in > 0.0:
		_donner_in -= delta
		if _donner_in <= 0.0:
			donner.emit(_donner_staerke)


func _bezug() -> Vector3:
	var k := kamera
	if k == null and is_inside_tree():
		k = get_viewport().get_camera_3d()
	if k == null:
		return Vector3.ZERO
	# Der Punkt am Boden, auf den die Kamera schaut (höchstens 120 entfernt).
	var vor := -k.global_transform.basis.z
	var p := k.global_position
	var t := 40.0
	if vor.y < -0.05:
		t = clampf(-p.y / vor.y, 0.0, 120.0)
	var q := p + vor * t
	return Vector3(q.x, 0.0, q.z)


func _wende_an(_delta: float) -> void:
	var w := wind()
	var dunkel: float = _ist["dunkel"]
	himmel.zeit = zeit
	himmel.jahreszeit = jahreszeit
	himmel.bedeckung = dunkel
	himmel.nebel = _ist["nebel"]
	himmel.aktualisiere()
	himmel.setze_blitz(_blitz * blitz_hell, _blitz_richtung)

	var mitte := _bezug()
	var licht: float = himmel.tageslicht()
	var nachtwert: float = himmel.nacht()
	# Wolken: tags hell, in der Dämmerung von der Sonne gefärbt, bei Regen grau, nachts blau-dunkel.
	var ton := Color.WHITE.lerp(himmel.sonne.light_color, 0.35).lerp(Farben.WOLKE_REGEN, clampf(dunkel * 1.1, 0.0, 1.0))
	ton = ton.lerp(Color("#5d6a94"), nachtwert * 0.85)
	wolken.mitte = mitte
	wolken.setze_dichte(_ist["wolken"])
	wolken.setze_wind(w, wind_richtung)
	wolken.setze_licht(ton, himmel.zenitfarbe().lerp(himmel.horizontfarbe(), 0.5), _blitz * blitz_hell * 0.6)

	var hell := 0.35 + 0.65 * maxf(licht, 1.0 - nachtwert) * (1.0 - nachtwert * 0.55)
	for n in [regen, schnee]:
		n.mitte = mitte
		n.setze_wind(w, wind_richtung)
	regen.setze_menge(_ist["regen"])
	regen.setze_farbe(Farben.REGEN * hell)
	schnee.setze_menge(_ist["schnee"])
	schnee.setze_farbe(Farben.SCHNEE * lerpf(1.0, 0.62, nachtwert))

	var s: Dictionary = Farben.saison(jahreszeit)
	decke.setze_saison(s["staerke"], s["ton"])
	decke.setze_nass(naesse)
	decke.setze_schnee(schneedecke)
	decke.setze_himmel(himmel.horizontfarbe())
	decke.setze_wind(w, wind_richtung)
	for m in _windmaterialien:
		(m as ShaderMaterial).set_shader_parameter("wind", w)
		(m as ShaderMaterial).set_shader_parameter("wind_richtung", wind_richtung)

	lichter.setze_nacht(maxf(nachtwert, dunkel * 0.55))
	lichter.setze_unruhe(clampf((w - 1.0) * 0.5, 0.0, 1.0))
