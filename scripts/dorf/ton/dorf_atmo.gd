extends Node
## Ruhige Ebene unter dem Dorf (Aufbau NEU), komplett aus dem Code, ohne Credits: Wind, der mit dem Herauszoomen zunimmt,
## Vögel am Tag, Grillen am Abend, Regen, Sturm, ganz selten ein Falkenruf hoch oben. Nichts davon drängt sich auf.
## Nah am Boden: Vögel und Grillen deutlich, Wind kaum zu hören. Weit oben: der Boden verstummt (siehe dorf_ton.gd),
## der Wind füllt den Raum, ab und zu ruft ein Falke.
##
##   atmo.setze(world.cam_dist, world.hour, "regen", 0.6, "wald")      # ein Aufruf je Bild genügt
## Pegel und Wahrscheinlichkeiten stehen in ziele() (rein, testbar); schritt(delta) glättet und spielt.

const RATE := 22050
const BUS := "Umgebung"
## Kamera-Abstand (d_kamera.gd: 22 … 175): bis NAH ganz nah am Boden, ab FERN ganz oben.
const DIST_NAH := 30.0
const DIST_FERN := 160.0
## Unter diesem Pegel (dB) wird eine Schleife angehalten.
const STUMM := -55.0
const SCHLEIFE_S := 4.0
## Wie schnell sich die Lautstärke an das Ziel gleitet (dB je Sekunde).
const GLEITEN := 12.0
const BIOME: Array[String] = ["wiese", "wald", "fels", "lehm", "korn", "heide"]
## Vogelrufe je Sekunde (Mittel) je Landschaft, bei klarem Tag und ganz nah.
const VOGEL_RATE := {"wald": 0.3, "wiese": 0.18, "korn": 0.14, "heide": 0.12, "lehm": 0.05, "fels": 0.03}
const GRILLEN_BIOM: Array[String] = ["wiese", "korn", "heide"]

## Eingänge (setze).
var cam_dist := 60.0
var stunde := 9.0
var wetter := "klar"
var staerke := 1.0
var biom := "wiese"
## Aus = alles still (Pause, Menü).
var hoerbar := true
## Für Tests: fester Zufall.
var zufall := RandomNumberGenerator.new()

## Aktuelle Pegel je Ebene in dB (geglättet) und Zähler der gespielten Einzelrufe.
var pegel := {"wind": -80.0, "regen": -80.0, "grillen": -80.0}
var gerufen := {"vogel": 0, "falke": 0}

var _spieler := {}
var _schleifen := {}
var _vogel_t := 3.0
var _falke_t := 45.0


func _ready() -> void:
	zufall.randomize()


static func zoom(dist: float) -> float:
	return smoothstep(DIST_NAH, DIST_FERN, dist)


func setze(dist: float, h: float, art: String, st: float, landschaft: String) -> void:
	cam_dist = dist
	stunde = fposmod(h, 24.0)
	wetter = art
	staerke = clampf(st, 0.0, 1.0)
	biom = landschaft


static func ist_tag(h: float) -> bool:
	return h >= 6.0 and h < 19.0


static func ist_abend(h: float) -> bool:
	return h >= 18.0 or h < 5.0


## Was gerade gewünscht ist: Pegel der Schleifen (dB) und Rufe je Sekunde. Reine Rechnung.
func ziele() -> Dictionary:
	var z := zoom(cam_dist)
	var nah := 1.0 - z
	var trocken := wetter != "regen" and wetter != "sturm" and wetter != "schnee"
	# Wind: nah kaum, weit oben deutlich; Sturm und Regen schieben ihn an.
	var wind := lerpf(-52.0, -23.0, z)
	if wetter == "sturm":
		wind += 9.0 * maxf(staerke, 0.3)
	elif wetter == "regen":
		wind += 3.0
	elif wetter == "nebel":
		wind -= 3.0
	var regen := -80.0
	if wetter == "regen":
		regen = lerpf(-44.0, -29.0, staerke) - 6.0 * z
	elif wetter == "sturm":
		regen = lerpf(-52.0, -34.0, staerke) - 6.0 * z
	var grillen := -80.0
	if ist_abend(stunde) and (wetter == "klar" or wetter == "wolkig") and GRILLEN_BIOM.has(biom):
		grillen = -38.0 - 18.0 * z
		if z > 0.85:
			grillen = -80.0
	var vogel := 0.0
	if ist_tag(stunde) and trocken and wetter != "nebel":
		vogel = float(VOGEL_RATE.get(biom, 0.1)) * nah * nah
	elif ist_tag(stunde) and wetter == "nebel":
		vogel = float(VOGEL_RATE.get(biom, 0.1)) * nah * nah * 0.4
	var falke := 0.0
	if ist_tag(stunde) and trocken and z > 0.6:
		falke = 1.0 / 70.0 * smoothstep(0.6, 0.95, z)
	return {"wind": wind, "regen": regen, "grillen": grillen, "vogel": vogel, "falke": falke}


func _process(delta: float) -> void:
	schritt(delta)


## Einen Zeitschritt: Pegel gleiten zum Ziel, Rufe fallen zufällig. Gibt es kein Fenster, wird nichts abgespielt –
## Pegel und Zähler laufen trotzdem (für Tests).
func schritt(delta: float) -> void:
	var ziel := ziele()
	var hoere := hoerbar and is_inside_tree() and DisplayServer.get_name() != "headless"
	for k in ["wind", "regen", "grillen"]:
		var soll := float(ziel[k]) if hoerbar else -80.0
		pegel[k] = move_toward(float(pegel[k]), soll, GLEITEN * delta)
		if hoere:
			_schleife(k, float(pegel[k]))
	if not hoerbar:
		return
	_vogel_t -= delta
	var vr := float(ziel.vogel)
	if vr <= 0.0:
		_vogel_t = maxf(_vogel_t, 1.0)
	elif _vogel_t <= 0.0:
		gerufen.vogel = int(gerufen.vogel) + 1
		if hoere:
			_ruf("vogel_%d" % zufall.randi_range(0, 2), -28.0 - 10.0 * zoom(cam_dist), zufall.randf_range(0.92, 1.1))
		_vogel_t = zufall.randf_range(0.5, 1.5) / vr
	var fr := float(ziel.falke)
	if fr <= 0.0:
		_falke_t = maxf(_falke_t, 20.0)
	else:
		_falke_t -= delta
		if _falke_t <= 0.0:
			gerufen.falke = int(gerufen.falke) + 1
			if hoere:
				_ruf("falke", -27.0, zufall.randf_range(0.95, 1.05))
			_falke_t = zufall.randf_range(0.6, 1.4) / fr


func _bus() -> String:
	return BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"


func _schleife(k: String, db: float) -> void:
	var p: AudioStreamPlayer = _spieler.get(k)
	if db <= STUMM:
		if p != null and p.playing:
			p.stop()
		return
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = _bus()
		p.stream = _baue(k)
		add_child(p)
		_spieler[k] = p
	p.volume_db = db
	if not p.playing:
		p.play()


func _ruf(kennung: String, db: float, lage: float) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = _bus()
	p.stream = _baue(kennung)
	p.volume_db = db
	p.pitch_scale = lage
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _baue(kennung: String) -> AudioStreamWAV:
	if not _schleifen.has(kennung):
		var s := Atmo_Klang.schleife(kennung) if kennung in ["wind", "regen", "grillen"] else Atmo_Klang.ruf(kennung)
		_schleifen[kennung] = s
	return _schleifen[kennung]


## Erzeugt die Klänge. Eigene Klasse, damit sie ohne Knoten testbar ist.
class Atmo_Klang:
	## Wind: tiefes Rauschen mit langsamen Böen. Regen: gleichmäßiges helles Rauschen.
	## Grillen: zirpende Gruppen. Alle Schleifen sind nahtlos (Anfang und Ende überblendet).
	static func schleife(kennung: String) -> AudioStreamWAV:
		var n := int(SCHLEIFE_S * RATE)
		if kennung == "grillen":
			n = int(2.0 * RATE)
		var ueber := int(0.4 * RATE)
		var roh := PackedFloat32Array()
		roh.resize(n + ueber)
		var z := RandomNumberGenerator.new()
		z.seed = hash(kennung)
		match kennung:
			"wind":
				var a := 0.0
				var b := 0.0
				for i in n + ueber:
					a = lerpf(a, z.randf_range(-1.0, 1.0), 0.03)
					b = lerpf(b, a, 0.05)
					var boe := 0.62 + 0.38 * sin(TAU * 0.5 * float(i) / RATE) * sin(TAU * 0.25 * float(i) / RATE + 0.7)
					roh[i] = b * boe * 7.0
			"regen":
				var tief := 0.0
				var langsam := 0.0
				for i in n + ueber:
					tief = lerpf(tief, z.randf_range(-1.0, 1.0), 0.55)
					langsam = lerpf(langsam, tief, 0.07)
					roh[i] = (tief - langsam) * 0.9
			"grillen":
				for i in n + ueber:
					roh[i] = 0.0
				for gruppe in 4:
					for tr in [[4300.0, 0.0], [4650.0, 0.21]]:
						var start := int((float(gruppe) * 0.5 + float(tr[1]) + z.randf_range(0.0, 0.03)) * RATE)
						var laenge := int(0.16 * RATE)
						for k in laenge:
							var idx := start + k
							if idx >= n:
								break
							var t := float(k) / RATE
							var puls := 0.5 + 0.5 * sin(TAU * 38.0 * t)
							roh[idx] += sin(TAU * float(tr[0]) * t) * puls * sin(PI * float(k) / laenge) * 0.5
		# Nahtlos: das Stück hinter dem Ende wird in den Anfang überblendet.
		var daten := PackedByteArray()
		daten.resize(n * 2)
		var hoch := 0.001
		var fertig := PackedFloat32Array()
		fertig.resize(n)
		for i in n:
			var v := roh[i]
			if i < ueber and kennung != "grillen":
				var w := float(i) / ueber
				v = roh[i] * w + roh[n + i] * (1.0 - w)
			fertig[i] = v
			hoch = maxf(hoch, absf(v))
		for i in n:
			daten.encode_s16(i * 2, int(clampf(fertig[i] / hoch * 0.8, -1.0, 1.0) * 32767.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = daten
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
		return wav

	## Einzelrufe: vogel_0..2 (kurze Rufe aus 3–5 Schleiftönen), falke (lang gezogener, fallender Schrei).
	static func ruf(kennung: String) -> AudioStreamWAV:
		var z := RandomNumberGenerator.new()
		z.seed = hash(kennung)
		var d := 1.25 if kennung == "falke" else 0.9
		var n := int(d * RATE)
		var puffer := PackedFloat32Array()
		puffer.resize(n)
		if kennung == "falke":
			var ph := 0.0
			var ende := int(1.1 * RATE)
			for i in mini(n, ende):
				var t := float(i) / ende
				var hz := lerpf(3300.0, 2300.0, t) * (1.0 + 0.04 * sin(TAU * 17.0 * float(i) / RATE))
				ph += TAU * hz / RATE
				var e := sin(PI * t) ** 1.3 * (0.8 + 0.2 * sin(TAU * 11.0 * float(i) / RATE))
				puffer[i] = (sin(ph) + 0.35 * sin(2.0 * ph) + 0.15 * sin(3.0 * ph)) * e
		else:
			var variante := int(kennung.get_slice("_", 1))
			var teile := 3 + variante
			var start := 0
			for k in teile:
				var laenge := int(z.randf_range(0.05, 0.1) * RATE)
				var f0 := z.randf_range(2600.0, 4300.0)
				var f1 := f0 * (z.randf_range(1.15, 1.4) if (k + variante) % 2 == 0 else z.randf_range(0.7, 0.88))
				var ph := 0.0
				for i in laenge:
					if start + i >= n:
						break
					var t := float(i) / laenge
					ph += TAU * lerpf(f0, f1, t) / RATE
					puffer[start + i] += sin(ph) * sin(PI * t)
				start += laenge + int(z.randf_range(0.03, 0.09) * RATE)
		var daten := PackedByteArray()
		daten.resize(n * 2)
		var hoch := 0.001
		for i in n:
			hoch = maxf(hoch, absf(puffer[i]))
		for i in n:
			daten.encode_s16(i * 2, int(clampf(puffer[i] / hoch * 0.6, -1.0, 1.0) * 32767.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = daten
		return wav
