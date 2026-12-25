extends Node
## Ruhige Ebene unter dem Dorf (Aufbau NEU), komplett aus dem Code, ohne Credits. Schleifen: Wind (lange, ungleiche
## Böen), Laub (Rascheln im Wald und auf der Wiese), Regen (Rauschen mit Tropfen), Grillen (zwei Tiere, eigener Takt).
## Einzelrufe: Spatzen, Amsel, Meise, Taube am Tag, im Morgengrauen ein kleiner Chor, abends die Amsel, nachts Grillen
## und ab und zu eine Eule, ganz oben selten ein Falke. Lebt das Dorf (der Ton-Bus meldet Bauen und Abbau über
## belebe()), klopft es leise aus der Ferne und auf der Weide bimmelt eine Schafglocke. Nichts davon drängt sich auf:
## alles gleitet weich ineinander, Rufe kommen unregelmäßig und verschieden laut, wie aus verschiedenen Entfernungen.
## Nah am Boden: Vögel, Laub und Grillen deutlich, Wind kaum. Weit oben: der Boden verstummt (dorf_ton.gd), der Wind
## füllt den Raum.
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
## Längen der Schleifen in s (lang genug, dass man keine Wiederholung hört).
const SCHLEIFE_S := {"wind": 12.0, "laub": 8.0, "regen": 8.0, "grillen": 6.0}
const SCHLEIFEN: Array[String] = ["wind", "laub", "regen", "grillen"]
## Wie schnell sich die Lautstärke an das Ziel gleitet (dB je Sekunde).
const GLEITEN := 12.0
## So viele Sekunden braucht die Vogelschar, um sich an Tageszeit und Wetter anzupassen.
const VOGEL_GLEITEN := 6.0
const BIOME: Array[String] = ["wiese", "wald", "fels", "lehm", "korn", "heide"]
## Vogelrufe je Sekunde (Mittel) je Landschaft, bei klarem Tag und ganz nah.
const VOGEL_RATE := {"wald": 0.3, "wiese": 0.18, "korn": 0.14, "heide": 0.12, "lehm": 0.05, "fels": 0.03}
const GRILLEN_BIOM: Array[String] = ["wiese", "korn", "heide"]
## Laub-Pegel ganz nah je Landschaft (dB).
const LAUB_DB := {"wald": -43.0, "wiese": -50.0, "korn": -49.0, "heide": -51.0}
## Einzelrufe (Atmo_Klang.ruf).
const RUFE: Array[String] = ["vogel_0", "vogel_1", "vogel_2", "amsel_0", "amsel_1", "meise", "taube", "eule", "falke",
	"fern_hammer", "schafglocke"]
## Grundpegel je Ruf (dB, ganz nah); dazu kommt eine zufällige Entfernung.
const RUF_DB := {"vogel": -30.0, "amsel": -31.0, "meise": -33.0, "taube": -36.0, "eule": -33.0, "falke": -29.0,
	"fern_hammer": -39.0, "schafglocke": -37.0}

## Eingänge (setze).
var cam_dist := 60.0
var stunde := 9.0
var wetter := "klar"
var staerke := 1.0
var biom := "wiese"
## Wie lebendig das Dorf gerade ist (0 … 1): wächst mit belebe(), klingt in etwa anderthalb Minuten ab.
var leben := 0.0
## Aus = alles still (Pause, Menü).
var hoerbar := true
## Für Tests: fester Zufall.
var zufall := RandomNumberGenerator.new()

## Aktuelle Pegel je Ebene in dB (geglättet) und Zähler der gespielten Einzelrufe (vogel = alle Singvögel).
var pegel := {"wind": -80.0, "laub": -80.0, "regen": -80.0, "grillen": -80.0}
var gerufen := {"vogel": 0, "falke": 0, "eule": 0, "dorf": 0}

var _spieler := {}
var _schleifen := {}
var _vogel_t := 3.0
var _falke_t := 45.0
var _eule_t := 20.0
var _dorf_t := 15.0
var _vogel_glatt := 0.0
## Alle Schleifen und Rufe werden einmal im Hintergrund gebaut (der Wind allein braucht über 100 ms).
var _vorbau_task := -1
var _vorbau: Dictionary = {}


func _ready() -> void:
	zufall.randomize()
	if DisplayServer.get_name() != "headless":
		var kasten := _vorbau
		_vorbau_task = WorkerThreadPool.add_task(func() -> void:
			for k in SCHLEIFEN:
				kasten[k] = Atmo_Klang.schleife(k)
			for k in RUFE:
				kasten[k] = Atmo_Klang.ruf(k))


func _exit_tree() -> void:
	if _vorbau_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_vorbau_task)
		_vorbau_task = -1
	# Laufende Schleifen und Rufe anhalten, sonst hält der Audio-Server sie beim Beenden fest.
	for p in _spieler.values():
		(p as AudioStreamPlayer).stop()
		(p as AudioStreamPlayer).stream = null
	for c in get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).stop()


static func zoom(dist: float) -> float:
	return smoothstep(DIST_NAH, DIST_FERN, dist)


func setze(dist: float, h: float, art: String, st: float, landschaft: String) -> void:
	cam_dist = dist
	stunde = fposmod(h, 24.0)
	wetter = art
	staerke = clampf(st, 0.0, 1.0)
	biom = landschaft


## Das Dorf tut etwas (Bauen, Abbau): die Ferne wird etwas lebendiger.
func belebe(menge := 0.03) -> void:
	leben = minf(1.0, leben + menge)


static func ist_tag(h: float) -> bool:
	return h >= 6.0 and h < 19.0


static func ist_abend(h: float) -> bool:
	return h >= 18.0 or h < 5.0


## Wie sehr es Tag ist (0 … 1), weich: Morgengrauen 4:30–6:30, Dämmerung 18:00–19:30.
static func tag_anteil(h: float) -> float:
	return smoothstep(4.5, 6.5, h) * (1.0 - smoothstep(18.0, 19.5, h))


## Wie sehr es Abend und Nacht ist (Grillen), weich: ab 18:00 bis 19:30 an, morgens 4:00–5:30 aus.
static func abend_anteil(h: float) -> float:
	return maxf(smoothstep(18.0, 19.5, h), 1.0 - smoothstep(4.0, 5.5, h))


## Morgenchor: zwischen 5 und 8 Uhr singen deutlich mehr Vögel.
static func morgen_anteil(h: float) -> float:
	return smoothstep(4.8, 5.8, h) * (1.0 - smoothstep(7.0, 8.5, h))


## Was gerade gewünscht ist: Pegel der Schleifen (dB) und Rufe je Sekunde. Reine Rechnung.
func ziele() -> Dictionary:
	var z := zoom(cam_dist)
	var nah := 1.0 - z
	var trocken := wetter != "regen" and wetter != "sturm" and wetter != "schnee"
	var tag := tag_anteil(stunde)
	# Wind: nah kaum, weit oben deutlich; Sturm und Regen schieben ihn an, nachts ist es etwas stiller.
	var wind := lerpf(-52.0, -23.0, z)
	if wetter == "sturm":
		wind += 9.0 * maxf(staerke, 0.3)
	elif wetter == "regen":
		wind += 3.0
	elif wetter == "nebel":
		wind -= 3.0
	wind -= 2.0 * (1.0 - tag)
	var laub := -80.0
	if LAUB_DB.has(biom) and z < 0.8:
		laub = float(LAUB_DB[biom]) - 22.0 * z - 2.0 * (1.0 - tag)
		if wetter == "sturm":
			laub += 8.0 * maxf(staerke, 0.3)
		elif wetter == "regen":
			laub += 2.0
		elif wetter == "nebel" or wetter == "schnee":
			laub -= 4.0
	var regen := -80.0
	if wetter == "regen":
		regen = lerpf(-44.0, -29.0, staerke) - 6.0 * z
	elif wetter == "sturm":
		regen = lerpf(-52.0, -34.0, staerke) - 6.0 * z
	var grillen := -80.0
	var abend := abend_anteil(stunde)
	if abend > 0.01 and (wetter == "klar" or wetter == "wolkig") and GRILLEN_BIOM.has(biom) and z <= 0.85:
		grillen = maxf(-80.0, -38.0 - 18.0 * z + linear_to_db(abend))
	var vogel := 0.0
	if tag > 0.0 and trocken:
		vogel = float(VOGEL_RATE.get(biom, 0.1)) * nah * nah * tag * (1.0 + 0.8 * morgen_anteil(stunde))
		if wetter == "nebel":
			vogel *= 0.4
	var falke := 0.0
	if ist_tag(stunde) and trocken and z > 0.6:
		falke = 1.0 / 70.0 * smoothstep(0.6, 0.95, z)
	var eule := 0.0
	if (stunde >= 21.0 or stunde < 4.5) and trocken and (biom == "wald" or biom == "wiese" or biom == "heide"):
		eule = 1.0 / 40.0 * nah * (1.6 if biom == "wald" else 1.0)
	var dorf := 0.0
	if tag > 0.5 and wetter != "sturm" and z < 0.75:
		dorf = 1.0 / 14.0 * leben * (1.0 - z)
	return {"wind": wind, "laub": laub, "regen": regen, "grillen": grillen, "vogel": vogel, "falke": falke,
		"eule": eule, "dorf": dorf}


func _process(delta: float) -> void:
	schritt(delta)


## Einen Zeitschritt: Pegel gleiten zum Ziel, Rufe fallen zufällig. Gibt es kein Fenster, wird nichts abgespielt –
## Pegel und Zähler laufen trotzdem (für Tests).
func schritt(delta: float) -> void:
	var ziel := ziele()
	var hoere := hoerbar and is_inside_tree() and DisplayServer.get_name() != "headless"
	leben = move_toward(leben, 0.0, delta / 90.0)
	for k in SCHLEIFEN:
		var soll := float(ziel[k]) if hoerbar else -80.0
		pegel[k] = move_toward(float(pegel[k]), soll, GLEITEN * delta)
		if hoere:
			_schleife(k, float(pegel[k]))
	if not hoerbar:
		return
	var z := zoom(cam_dist)
	# Vögel: die Schar passt sich weich an (kein plötzliches Verstummen, wenn eine Wolke kommt).
	_vogel_glatt = lerpf(_vogel_glatt, float(ziel.vogel), minf(1.0, delta / VOGEL_GLEITEN))
	if float(ziel.vogel) <= 0.0 and _vogel_glatt < 0.004:
		_vogel_glatt = 0.0
	_vogel_t -= delta
	if _vogel_glatt <= 0.0:
		_vogel_t = maxf(_vogel_t, 1.0)
	elif _vogel_t <= 0.0:
		gerufen.vogel = int(gerufen.vogel) + 1
		if hoere:
			var art := _vogelart()
			_ruf(art, float(RUF_DB.get(art.get_slice("_", 0), -30.0)) - 10.0 * z - zufall.randf_range(0.0, 7.0),
				zufall.randf_range(0.93, 1.08))
		_vogel_t = zufall.randf_range(0.4, 1.6) / _vogel_glatt
	_falke_t = _selten(_falke_t, float(ziel.falke), delta, "falke", 20.0, hoere, 0.95, 1.05)
	_eule_t = _selten(_eule_t, float(ziel.eule), delta, "eule", 15.0, hoere, 0.96, 1.04)
	_dorf_t = _selten(_dorf_t, float(ziel.dorf), delta, "dorf", 8.0, hoere, 0.92, 1.08)


## Ein seltener Ruf (Falke, Eule, Dorf): Uhr zählt herunter, dann einmal rufen und neu würfeln.
func _selten(uhr: float, rate: float, delta: float, wer: String, warte: float, hoere: bool, lo: float,
		hi: float) -> float:
	if rate <= 0.0:
		return maxf(uhr, warte)
	uhr -= delta
	if uhr > 0.0:
		return uhr
	gerufen[wer] = int(gerufen.get(wer, 0)) + 1
	if hoere:
		var kennung := wer
		if wer == "dorf":
			kennung = "schafglocke" if (biom == "wiese" or biom == "heide") and zufall.randf() < 0.4 else "fern_hammer"
		_ruf(kennung, float(RUF_DB.get(kennung, -32.0)) - 6.0 * zoom(cam_dist) - zufall.randf_range(0.0, 4.0),
			zufall.randf_range(lo, hi))
	return zufall.randf_range(0.6, 1.4) / rate


## Welcher Singvogel ruft: morgens und abends öfter die Amsel, im Wald auch die Taube, sonst Spatzen und Meisen.
func _vogelart() -> String:
	var r := zufall.randf()
	var amsel := 0.15 + 0.35 * maxf(morgen_anteil(stunde), smoothstep(16.5, 18.5, stunde))
	if r < amsel:
		return "amsel_%d" % zufall.randi_range(0, 1)
	r -= amsel
	if biom == "wald" and r < 0.1:
		return "taube"
	if r < 0.28:
		return "meise"
	return "vogel_%d" % zufall.randi_range(0, 2)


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
		# Nicht immer an derselben Stelle der Schleife anfangen.
		p.play(zufall.randf_range(0.0, float(SCHLEIFE_S.get(k, 4.0)) * 0.9))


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
	if _vorbau_task >= 0 and WorkerThreadPool.is_task_completed(_vorbau_task):
		WorkerThreadPool.wait_for_task_completion(_vorbau_task)
		_vorbau_task = -1
		_schleifen.merge(_vorbau)
	if not _schleifen.has(kennung):
		var s := Atmo_Klang.schleife(kennung) if SCHLEIFEN.has(kennung) else Atmo_Klang.ruf(kennung)
		_schleifen[kennung] = s
	return _schleifen[kennung]


## Erzeugt die Klänge. Eigene Klasse, damit sie ohne Knoten testbar ist.
class Atmo_Klang:
	## Schleifen sind nahtlos: Böen und Wellen haben ganze Perioden je Schleife, das Rauschen hinter dem Ende wird in
	## den Anfang überblendet; die Grillen zirpen nur innerhalb der Schleife.
	static func schleife(kennung: String) -> AudioStreamWAV:
		var laenge := float(SCHLEIFE_S.get(kennung, 4.0))
		var n := int(laenge * RATE)
		var ueber := int(0.5 * RATE)
		var roh := PackedFloat32Array()
		roh.resize(n + ueber)
		var z := RandomNumberGenerator.new()
		z.seed = hash(kennung)
		match kennung:
			"wind":
				# Tiefes Rauschen + ein luftiges Band, das mit den Böen wandert. Böen aus drei Wellen mit ganzen
				# Perioden: ungleichmäßig, aber nahtlos.
				var a := 0.0
				var b := 0.0
				var c := 0.0
				var d := 0.0
				var p1 := z.randf() * TAU
				var p2 := z.randf() * TAU
				var p3 := z.randf() * TAU
				for i in n + ueber:
					var t := float(i) / RATE / laenge
					var boe := 0.56 + 0.24 * sin(TAU * t + p1) + 0.14 * sin(TAU * 3.0 * t + p2) + 0.07 * sin(TAU * 7.0 * t + p3)
					var r := z.randf_range(-1.0, 1.0)
					a = lerpf(a, r, 0.03)
					b = lerpf(b, a, 0.05)
					# Luftband: Bandpass, dessen Mitte mit der Böe steigt.
					var k := 0.08 + 0.12 * boe
					c = lerpf(c, r, k)
					d = lerpf(d, c, k * 0.5)
					roh[i] = b * boe * 7.0 + (c - d) * boe * boe * 0.9
			"laub":
				# Helles Rascheln: Rauschen über 1,5 kHz, in kleinen unregelmäßigen Schüben, in zwei langsamen Wellen.
				var tief := 0.0
				var hoch := 0.0
				var schub := 0.0
				var p1 := z.randf() * TAU
				for i in n + ueber:
					var t := float(i) / RATE / laenge
					var welle := 0.55 + 0.3 * sin(TAU * 2.0 * t + p1) + 0.15 * sin(TAU * 5.0 * t)
					if z.randf() < 0.0016:
						schub = z.randf_range(0.4, 1.0)
					schub *= 0.9993
					var r := z.randf_range(-1.0, 1.0)
					tief = lerpf(tief, r, 0.75)
					hoch = lerpf(hoch, tief, 0.3)
					roh[i] = (tief - hoch) * welle * (0.35 + schub)
			"regen":
				# Gleichmäßiges, nicht zu helles Rauschen, darunter ein weiches Prasseln, darüber einzelne Tropfen.
				var tief := 0.0
				var tief2 := 0.0
				var langsam := 0.0
				var prassel := 0.0
				for i in n + ueber:
					var r := z.randf_range(-1.0, 1.0)
					tief = lerpf(tief, r, 0.45)
					tief2 = lerpf(tief2, tief, 0.6)
					langsam = lerpf(langsam, tief2, 0.06)
					prassel = lerpf(prassel, r, 0.04)
					roh[i] = (tief2 - langsam) * 0.8 + prassel * 0.9
				var tropfen := int(laenge * 22.0)
				for k in tropfen:
					var start := z.randi_range(0, n + ueber - 1)
					var f := z.randf_range(1700.0, 3800.0)
					var amp := z.randf_range(0.05, 0.22)
					var zer := z.randf_range(70.0, 140.0)
					var w := TAU * f / RATE
					var e := amp
					var kz := exp(-zer / RATE)
					var dauer := int(0.05 * RATE)
					for j in dauer:
						var idx := start + j
						if idx >= n + ueber:
							break
						roh[idx] += sin(w * j * (1.0 + 0.3 * float(j) / dauer)) * e * minf(1.0, j / 20.0)
						e *= kz
				# Zum Schluss sanft abrunden: Regen soll rauschen, nicht zischen.
				var weich := 0.0
				for i in n + ueber:
					weich = lerpf(weich, roh[i], 0.5)
					roh[i] = weich
			"grillen":
				# Zwei Grillen mit eigenem Takt und eigener Tonhöhe; jede Strophe 3–4 Pulse, leicht verschieden laut.
				for tier in [[4400.0, 0.52, 1.0, 0.0], [4780.0, 0.79, 0.55, 0.23]]:
					var f := float(tier[0])
					var takt := float(tier[1])
					var t := float(tier[3])
					while t < laenge - 0.35:
						var pulse := 3 + (1 if z.randf() < 0.4 else 0)
						var amp := float(tier[2]) * z.randf_range(0.7, 1.0)
						for p in pulse:
							var anfang := int((t + p * 0.043) * RATE)
							var dauer := int(0.022 * RATE)
							for k in dauer:
								var idx := anfang + k
								if idx >= n:
									break
								var tt := float(k) / RATE
								var huelle := sin(PI * float(k) / dauer) ** 1.5
								roh[idx] += (sin(TAU * f * tt) + 0.2 * sin(TAU * f * 2.0 * tt)) * huelle * amp * 0.5
						t += takt * z.randf_range(0.9, 1.12)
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

	## Einzelrufe, siehe RUFE. Jeder Ruf ist eine Folge von Silben [Hz von, Hz bis, Dauer, Pause, Stärke, Triller].
	static func ruf(kennung: String) -> AudioStreamWAV:
		var z := RandomNumberGenerator.new()
		z.seed = hash(kennung)
		var d := 0.9
		var silben: Array = []
		var oberton := 0.12
		var rauh := 0.0
		var hall := 0.0
		match kennung:
			"falke":
				d = 1.3
				silben = [[3300.0, 2300.0, 1.1, 0.0, 1.0, 11.0]]
				oberton = 0.3
				rauh = 0.18
			"amsel_0", "amsel_1":
				# Flötende Strophe aus 4–6 weichen Tönen, am Ende ein kurzes Zwitschern.
				d = 2.0
				var anzahl := 4 + int(kennung.ends_with("1")) * 2
				for k in anzahl:
					var f0 := z.randf_range(1550.0, 2600.0)
					silben.append([f0, f0 * z.randf_range(0.85, 1.2), z.randf_range(0.1, 0.22), z.randf_range(0.03, 0.08),
						z.randf_range(0.7, 1.0), 0.0])
				for k in 3:
					var f0 := z.randf_range(3000.0, 3600.0)
					silben.append([f0, f0 * 0.8, 0.035, 0.02, 0.35, 0.0])
				oberton = 0.2
				hall = 0.25
			"meise":
				d = 1.3
				for k in 2:
					silben.append([3900.0, 3700.0, 0.07, 0.06, 0.55, 0.0])
					silben.append([2950.0, 2850.0, 0.16, 0.12, 0.8, 0.0])
			"taube":
				# Weiches, tiefes Gurren aus der Ferne.
				d = 1.9
				silben = [[520.0, 470.0, 0.42, 0.12, 0.8, 0.0], [470.0, 450.0, 0.22, 0.08, 0.6, 0.0],
					[500.0, 440.0, 0.6, 0.0, 0.9, 0.0]]
				oberton = 0.18
				rauh = 0.06
			"eule":
				d = 2.1
				silben = [[390.0, 370.0, 0.55, 0.32, 1.0, 0.0], [380.0, 372.0, 0.16, 0.08, 0.6, 0.0],
					[385.0, 365.0, 0.7, 0.0, 0.9, 5.0]]
				oberton = 0.08
				rauh = 0.12
				hall = 0.35
			"fern_hammer":
				return _fern_hammer(z)
			"schafglocke":
				return _schafglocke(z)
			_:
				# Spatzen: 3–5 kurze Schleiftöne, mal steigend, mal fallend, manchmal ein Triller.
				var variante := int(kennung.get_slice("_", 1))
				var teile := 3 + variante
				for k in teile:
					var f0 := z.randf_range(2600.0, 4100.0)
					var f1 := f0 * (z.randf_range(1.15, 1.4) if (k + variante) % 2 == 0 else z.randf_range(0.7, 0.88))
					silben.append([f0, f1, z.randf_range(0.05, 0.1), z.randf_range(0.03, 0.09), z.randf_range(0.7, 1.0),
						32.0 if z.randf() < 0.25 else 0.0])
		var n := int(d * RATE)
		var puffer := PackedFloat32Array()
		puffer.resize(n)
		var start := 0
		var rausch := 0.0
		for s in silben:
			var laenge := int(float(s[2]) * RATE)
			var ph := 0.0
			for i in laenge:
				if start + i >= n:
					break
				var t := float(i) / laenge
				var hz := lerpf(float(s[0]), float(s[1]), t)
				if float(s[5]) > 0.0:
					hz *= 1.0 + 0.03 * sin(TAU * float(s[5]) * float(i) / RATE)
				ph += TAU * hz / RATE
				var huelle := sin(PI * t) ** 0.8 * float(s[4])
				rausch = lerpf(rausch, z.randf_range(-1.0, 1.0), 0.3)
				var ton := sin(ph) + oberton * sin(2.0 * ph)
				puffer[start + i] += (ton * (1.0 - rauh) + rausch * rauh * 2.0) * huelle
			start += laenge + int(float(s[3]) * RATE)
		if hall > 0.0:
			_echo(puffer, hall)
		return _fertig(puffer, 0.6)

	## Ein Echo-Rest wie zwischen Bäumen oder Häusern (zwei kurze, gedämpfte Wiederholungen).
	static func _echo(puffer: PackedFloat32Array, staerke: float) -> void:
		var n := puffer.size()
		var kopie := puffer.duplicate()
		for e in [[int(0.11 * RATE), 0.6], [int(0.23 * RATE), 0.35]]:
			var verz: int = e[0]
			var lp := 0.0
			for i in range(verz, n):
				lp = lerpf(lp, kopie[i - verz], 0.35)
				puffer[i] += lp * staerke * float(e[1])

	## Drei, vier ferne Hammerschläge auf Holz: dumpf, mit einem kleinen Nachhall von den Häusern.
	static func _fern_hammer(z: RandomNumberGenerator) -> AudioStreamWAV:
		var n := int(1.8 * RATE)
		var puffer := PackedFloat32Array()
		puffer.resize(n)
		var schlaege := 3 + z.randi_range(0, 1)
		var t := 0.02
		for k in schlaege:
			var start := int(t * RATE)
			var f := z.randf_range(280.0, 330.0)
			for m in [[f, 1.0, 38.0], [f * 2.3, 0.4, 60.0], [f * 0.45, 0.5, 30.0]]:
				var w := TAU * float(m[0]) / RATE
				var e := float(m[1])
				var kz := exp(-float(m[2]) / RATE)
				for j in int(0.25 * RATE):
					if start + j >= n:
						break
					puffer[start + j] += sin(w * j) * e * minf(1.0, j / 30.0)
					e *= kz
			t += z.randf_range(0.36, 0.48)
		var lp := 0.0
		for i in n:
			lp = lerpf(lp, puffer[i], 0.18)
			puffer[i] = lp
		_echo(puffer, 0.4)
		return _fertig(puffer, 0.55)

	## Eine Schafglocke auf der Weide: zwei, drei unregelmäßige Anschläge, blechern-warm.
	static func _schafglocke(z: RandomNumberGenerator) -> AudioStreamWAV:
		var n := int(1.5 * RATE)
		var puffer := PackedFloat32Array()
		puffer.resize(n)
		var t := 0.0
		for k in 2 + z.randi_range(0, 1):
			var start := int(t * RATE)
			var amp := z.randf_range(0.6, 1.0)
			for m in [[1180.0, 1.0, 7.0], [1185.0, 0.6, 7.5], [2960.0, 0.35, 12.0], [4310.0, 0.15, 18.0], [590.0, 0.2, 6.0]]:
				var w := TAU * float(m[0]) / RATE
				var e := float(m[1]) * amp
				var kz := exp(-float(m[2]) / RATE)
				for j in range(0, n - start):
					if e < 0.002:
						break
					puffer[start + j] += sin(w * j) * e * minf(1.0, j / 25.0)
					e *= kz
			t += z.randf_range(0.25, 0.45)
		return _fertig(puffer, 0.5)

	static func _fertig(puffer: PackedFloat32Array, spitze: float) -> AudioStreamWAV:
		var n := puffer.size()
		var hoch := 0.001
		for i in n:
			hoch = maxf(hoch, absf(puffer[i]))
		var aus := int(0.05 * RATE)
		var daten := PackedByteArray()
		daten.resize(n * 2)
		for i in n:
			var h := minf(1.0, float(n - 1 - i) / aus)
			daten.encode_s16(i * 2, int(clampf(puffer[i] / hoch * spitze * h, -1.0, 1.0) * 32767.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = daten
		return wav
