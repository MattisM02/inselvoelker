extends Node
## Ton-Bus für Aufbau NEU („Dorf“): Der Kern meldet, WAS geschieht (melde), der Bus entscheidet, WIE es klingt.
## Bis Mattis echte Töne freigibt, spielt er leise PLATZHALTER aus dem Code (ton_platzhalter.gd). Ein echter Ton
## unter assets/sfx/dorf/ ersetzt seinen Platzhalter von selbst. Einbau und Ereignisse: LIESMICH.md daneben,
## Wunschliste zur Freigabe: docs/aufbau_toene.md.
##
##   var ton := DorfTon.new(); add_child(ton); ton.verbinde(game, me)   # Spielereignisse kommen von selbst
##   ton.melde("bewohner_gewaehlt", {"p": me})                          # was nur die Ansicht weiß

const Platzhalter = preload("res://scripts/dorf/ton/ton_platzhalter.gd")
const Geraeusche = preload("res://scripts/dorf/ton/ton_geraeusche.gd")
const Atmo = preload("res://scripts/dorf/ton/dorf_atmo.gd")

## Jedes gemeldete Ereignis, auch gedrosselte und stumme (für Rütteln, Staub, Untertitel, Tests).
signal ereignis(name: String, daten: Dictionary)

const TON_DIR := "res://assets/sfx/dorf/"
## Echte Stimmen (Mattis und Freunde): assets/sounds/aufbau/stimmen/<volk>/<ereignis>[_<art>]_<n>.ogg|wav.
const STIMMEN_DIR := "res://assets/sounds/aufbau/stimmen/"
## Echte Geräusche, falls später welche kommen (ersetzen den Klang aus dem Code): …/geraeusche/<ereignis>[_<art>]_<n>.
const GERAEUSCH_DIR := "res://assets/sounds/aufbau/geraeusche/"
const ENDUNGEN: Array[String] = [".ogg", ".wav"]
## Klänge aus dem Code liegen etwas unter echten Aufnahmen.
const CODE_DB := -3.0
## Weit herausgezoomt: Bodengeräusche leiser (dB bei größter Entfernung) und dumpfer (Tiefpass in Hz nah → fern).
## In der Luft hörbare Dinge (Horn, Donner) werden nur wenig leiser.
const ZOOM_DB_BODEN := 18.0
const ZOOM_DB_LUFT := 5.0
const ZOOM_CUTOFF_NAH := 18000.0
const ZOOM_CUTOFF_FERN := 1400.0
const LUFT: Array[String] = ["warnung", "sieg", "rueckzug", "donner"]
const BODEN_BUS := "DorfBoden"
const BUS := "Effekte"
const STIMMEN := 6
## Platzhalter liegen deutlich unter den echten Effekten.
const PLATZHALTER_DB := -8.0
## Fremde Dörfer klingen leiser als das eigene.
const FREMD_DB := -9.0
## Ab dieser Entfernung zum Ohr (Kamerapunkt am Boden) ist ein Ton mit Ort nicht mehr zu hören.
const HOERWEITE := 60.0
const VARIANTEN := 4
## Tonlage der Platzhalter-Stimme je Volk, damit „je Volk anders“ schon jetzt zu hören ist.
const VOLK_LAGE := {"bergvolk": 0.8, "handelsliga": 1.0, "waldlaeufer": 1.16, "seefahrerbund": 0.92}

## Ereignisse des Busses. gruppe: stimme | befehl | bau | abbau | wehr | welt.
## abstand = frühestens nach so vielen ms wieder zu hören (das Signal feuert trotzdem);
## nur_ich = nur für das eigene Dorf hörbar; volk = echter Ton je Volk gewünscht;
## plan = Bauplan des Platzhalters; arten = Unterarten über daten.art mit eigenem Platzhalter.
const EREIGNISSE := {
	"bewohner_gewaehlt": {"gruppe": "stimme", "abstand": 250, "nur_ich": true, "volk": true,
		"plan": {"f": 520.0, "bis": 620.0, "d": 0.11}},
	"einheit_gewaehlt": {"gruppe": "stimme", "abstand": 250, "nur_ich": true, "volk": true,
		"plan": {"f": 330.0, "bis": 300.0, "d": 0.14}},
	"gebaeude_gewaehlt": {"gruppe": "stimme", "abstand": 200, "nur_ich": true, "volk": false,
		"plan": {"form": "klopf", "f": 240.0, "d": 0.07}},
	"befehl_bestaetigt": {"gruppe": "befehl", "abstand": 150, "nur_ich": true, "volk": true,
		"plan": {"f": 440.0, "d": 0.16, "folge": [1.0, 1.25]}},
	"befehl_zurueck": {"gruppe": "befehl", "abstand": 150, "nur_ich": true, "volk": true,
		"plan": {"f": 440.0, "d": 0.16, "folge": [1.25, 1.0]}},
	"befehl_abgelehnt": {"gruppe": "befehl", "abstand": 200, "nur_ich": true, "volk": false,
		"plan": {"f": 200.0, "bis": 170.0, "d": 0.12}},
	"banner_gesetzt": {"gruppe": "befehl", "abstand": 400, "volk": true,
		"plan": {"f": 196.0, "d": 0.5, "folge": [1.0, 1.5]}},
	"ausbildung_start": {"gruppe": "stimme", "abstand": 200, "volk": true,
		"plan": {"f": 392.0, "d": 0.18, "folge": [1.0, 1.125]},
		"arten": {"waechter": {"f": 262.0, "d": 0.2, "folge": [1.0, 1.0]}}},
	"ausbildung_fertig": {"gruppe": "stimme", "abstand": 200, "volk": true,
		"plan": {"f": 392.0, "d": 0.3, "folge": [1.0, 1.25, 1.5]},
		"arten": {"waechter": {"f": 262.0, "d": 0.36, "folge": [1.0, 1.335, 1.5]}}},
	"bau_gesetzt": {"gruppe": "bau", "abstand": 120,
		"plan": {"form": "klopf", "f": 150.0, "d": 0.12}},
	"bau_treffer": {"gruppe": "bau", "abstand": 70,
		"plan": {"form": "klopf", "f": 320.0, "d": 0.06}},
	"bau_abgebrochen": {"gruppe": "bau", "abstand": 200,
		"plan": {"form": "klopf", "f": 130.0, "bis": 90.0, "d": 0.18}},
	"gebaeude_fertig": {"gruppe": "bau", "abstand": 300,
		"plan": {"f": 523.0, "d": 0.6, "folge": [1.0, 1.25, 1.5, 2.0]}},
	"weg_gelegt": {"gruppe": "bau", "abstand": 60,
		"plan": {"form": "klopf", "f": 420.0, "d": 0.05}},
	"schmuck_gesetzt": {"gruppe": "bau", "abstand": 60,
		"plan": {"form": "klopf", "f": 260.0, "d": 0.08}},
	"abgeraeumt": {"gruppe": "bau", "abstand": 100,
		"plan": {"form": "rausch", "f": 900.0, "bis": 300.0, "d": 0.16}},
	"abbau_treffer": {"gruppe": "abbau", "abstand": 70,
		"plan": {"form": "klopf", "f": 280.0, "d": 0.07},
		"arten": {
			"holz": {"form": "klopf", "f": 210.0, "d": 0.08},
			"stein": {"form": "klopf", "f": 760.0, "d": 0.05},
			"lehm": {"form": "rausch", "f": 500.0, "bis": 200.0, "d": 0.09},
			"getreide": {"form": "rausch", "f": 3200.0, "bis": 1800.0, "d": 0.09},
			"wolle": {"form": "rausch", "f": 4200.0, "d": 0.04},
		}},
	"quelle_erschoepft": {"gruppe": "abbau", "abstand": 300,
		"plan": {"form": "rausch", "f": 1400.0, "bis": 150.0, "d": 0.5}},
	"last_abgelegt": {"gruppe": "abbau", "abstand": 120,
		"plan": {"form": "klopf", "f": 180.0, "d": 0.1}},
	"schritt": {"gruppe": "welt", "abstand": 110,
		"plan": {"form": "rausch", "f": 700.0, "d": 0.03}},
	"tier": {"gruppe": "welt", "abstand": 600,
		"plan": {"f": 700.0, "bis": 520.0, "d": 0.2}},
	"donner": {"gruppe": "welt", "abstand": 1500,
		"plan": {"form": "rausch", "f": 260.0, "bis": 90.0, "d": 1.2}},
	"waffe_fertig": {"gruppe": "wehr", "abstand": 200,
		"plan": {"f": 1320.0, "d": 0.22}},
	"kampf": {"gruppe": "wehr", "abstand": 90,
		"plan": {"form": "klopf", "f": 880.0, "d": 0.07},
		"arten": {
			"treffer": {"form": "klopf", "f": 600.0, "d": 0.08},
			"schild": {"form": "klopf", "f": 190.0, "d": 0.1},
			"fall": {"f": 220.0, "bis": 110.0, "d": 0.3},
		}},
	"warnung": {"gruppe": "wehr", "abstand": 2500,
		"plan": {"f": 660.0, "d": 0.7, "folge": [1.0, 0.75, 1.0, 0.75]}},
	"sieg": {"gruppe": "wehr", "abstand": 3000,
		"plan": {"f": 392.0, "d": 0.9, "folge": [1.0, 1.25, 1.5, 2.0, 2.5]}},
	"rueckzug": {"gruppe": "wehr", "abstand": 3000,
		"plan": {"f": 392.0, "d": 0.8, "folge": [1.5, 1.25, 1.0]}},
}

## Was das Spiel (d_game.gd, Signal event) selbst meldet → [Ereignis des Busses, Unterart].
const SPIEL := {
	"placed": ["bau_gesetzt", ""],
	"built": ["gebaeude_fertig", ""],
	"upgraded": ["gebaeude_fertig", ""],
	"canceled": ["bau_abgebrochen", ""],
	"path": ["weg_gelegt", ""],
	"decor": ["schmuck_gesetzt", ""],
	"razed": ["abgeraeumt", ""],
	"sent": ["befehl_bestaetigt", ""],
	"ordered": ["befehl_bestaetigt", ""],
	"recalled": ["befehl_zurueck", ""],
	"rally": ["banner_gesetzt", ""],
	"born": ["ausbildung_fertig", "bewohner"],
	"enlisted": ["ausbildung_start", "waechter"],
	"guard": ["ausbildung_fertig", "waechter"],
	"forged": ["waffe_fertig", ""],
	"gone": ["quelle_erschoepft", ""],
	"stored": ["last_abgelegt", "res"],
}
## Augenblicke der Figuren (FigSchar.ereignis, Namen aus FigPosen.EREIGNISSE) → Ereignis des Busses.
const FIGUR := {
	"schlag": "abbau_treffer", "nachschlag": "abbau_treffer", "stich": "abbau_treffer", "schnitt": "abbau_treffer",
	"wurf": "abbau_treffer", "ablegen": "last_abgelegt", "vlies": "last_abgelegt", "tritt": "schritt",
}
const ROHSTOFF_ART: Array[String] = ["holz", "lehm", "wolle", "getreide", "stein"]

## Eigener Spieler; -1 = alles gilt als eigenes Dorf.
var ich := -1
## Wo man hinhört (Kamerapunkt am Boden). Ohne Ohr klingt alles gleich nah.
var ohr := Vector2.INF
## Aus = es wird nur gemeldet, nichts gespielt.
var hoerbar := true
## Zähler: wie oft gemeldet, wie oft (über die Drossel hinaus) gespielt. Schlüssel: Ereignis bzw. Ereignis_Art.
var gemeldet := {}
var gespielt := {}
## Für Tests: feste Uhr in ms (−1 = echte Zeit).
var uhr_ms := -1
## Wie weit die Kamera vom Boden weg ist (d_world.cam_dist). 0 = ganz nah, alles klar und voll.
var kamera_dist := 0.0:
	set(v):
		kamera_dist = v
		_boden_filter()
## Ruhige Ebene darunter (Wind, Vögel, Grillen, Regen, Falke); gehört dem Ton-Bus, siehe dorf_atmo.gd.
var atmo: Node = null

var _game = null
var _zuletzt := {}
var _toene := {}
var _pool: Array[AudioStreamPlayer] = []
var _dran := 0
var _boden_eigen := false
## Klänge, die im Hintergrund schon vorgebaut werden (ein Stück je Bild), damit das erste Hören nicht ruckelt.
var _vorbau: Array = []


func _ready() -> void:
	_starte()


## Boden-Bus und ruhige Ebene anlegen (einmal; auch von Hand aufrufbar, falls der Knoten noch nicht bereit ist).
func _starte() -> void:
	if not is_inside_tree():
		return
	if AudioServer.get_bus_index(BODEN_BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BODEN_BUS)
		AudioServer.set_bus_send(i, BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master")
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
		_boden_eigen = true
	if _vorbau.is_empty() and DisplayServer.get_name() != "headless":
		for r in Geraeusche.REZEPTE:
			var teile: PackedStringArray = (r as String).split("/")
			for v in [""] + VOLK_LAGE.keys():
				_vorbau.append([teile[0], teile[1] if teile.size() > 1 else "", v])
	if atmo == null:
		atmo = Atmo.new()
		add_child(atmo)


func _process(_delta: float) -> void:
	if _vorbau.is_empty():
		return
	var e: Array = _vorbau.pop_back()
	ton_fuer(e[0], e[1], e[2])


## Kamera, Tageszeit, Wetter und Landschaft für die ruhige Ebene (alles freiwillig, ein Aufruf je Bild genügt).
func umgebung(dist: float, stunde := 9.0, wetter := "klar", staerke := 1.0, biom := "wiese") -> void:
	_starte()
	kamera_dist = dist
	if atmo != null:
		atmo.setze(dist, stunde, wetter, staerke, biom)


## 0 (ganz nah) … 1 (ganz weit weg): wie sehr Bodengeräusche zurücktreten.
func zoom() -> float:
	return Atmo.zoom(kamera_dist)


func _boden_filter() -> void:
	_starte()
	var i := AudioServer.get_bus_index(BODEN_BUS)
	if i < 0 or AudioServer.get_bus_effect_count(i) == 0:
		return
	var f := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
	if f != null:
		f.cutoff_hz = lerpf(ZOOM_CUTOFF_NAH, ZOOM_CUTOFF_FERN, zoom())


func _exit_tree() -> void:
	trenne()
	if _boden_eigen:
		var i := AudioServer.get_bus_index(BODEN_BUS)
		if i >= 0:
			AudioServer.remove_bus(i)
		_boden_eigen = false
	for p in _pool:
		p.stop()
		p.stream = null


## Meldet ein Ereignis. daten (alles freiwillig): p = Spieler, volk = Volk, art = Unterart, x/z = Ort am Boden,
## db = lauter/leiser. Unbekannte Namen werden abgewiesen (false) – so fällt ein Tippfehler im Test auf.
func melde(was: String, daten: Dictionary = {}) -> bool:
	if not EREIGNISSE.has(was):
		push_warning("DorfTon: unbekanntes Ereignis „%s“" % was)
		return false
	var spec: Dictionary = EREIGNISSE[was]
	gemeldet[was] = int(gemeldet.get(was, 0)) + 1
	ereignis.emit(was, daten)
	var db := lautstaerke(was, daten)
	if db <= -60.0:
		return true
	var art := str(daten.get("art", ""))
	var key := was if art == "" or not (spec.get("arten", {}) as Dictionary).has(art) else was + "_" + art
	var jetzt := uhr_ms if uhr_ms >= 0 else Time.get_ticks_msec()
	if _zuletzt.has(key) and jetzt - int(_zuletzt[key]) < int(spec.get("abstand", 0)):
		return true
	_zuletzt[key] = jetzt
	gespielt[key] = int(gespielt.get(key, 0)) + 1
	_spiele(was, art, str(daten.get("volk", "")), db)
	return true


## Lautstärke eines Ereignisses in dB; −60 = unhörbar (fremdes Dorf bei nur_ich, zu weit weg, stumm geschaltet).
func lautstaerke(was: String, daten: Dictionary) -> float:
	if not hoerbar or not EREIGNISSE.has(was):
		return -60.0
	var db := float(daten.get("db", 0.0))
	if ich >= 0 and daten.has("p") and int(daten.p) != ich:
		if bool(EREIGNISSE[was].get("nur_ich", false)):
			return -60.0
		db += FREMD_DB
	if ohr != Vector2.INF and daten.has("x") and daten.has("z"):
		var weit := ohr.distance_to(Vector2(float(daten.x), float(daten.z))) / HOERWEITE
		if weit >= 1.0:
			return -60.0
		db -= 24.0 * weit * weit
	db -= (ZOOM_DB_LUFT if LUFT.has(was) else ZOOM_DB_BODEN) * zoom()
	return db


## Hängt den Bus an eine Partie: Alles, was d_game.gd über sein Signal event meldet, wird übersetzt (SPIEL),
## mit Volk und – wo bekannt – Ort. Die vorherige Partie wird getrennt.
func verbinde(game, eigener_spieler := -1) -> void:
	trenne()
	_game = game
	ich = eigener_spieler
	if game != null:
		game.event.connect(_on_spiel)


func trenne() -> void:
	if _game != null and is_instance_valid(_game) and _game.event.is_connected(_on_spiel):
		_game.event.disconnect(_on_spiel)
	_game = null


## Für FigSchar.ereignis: ein Augenblick aus der Bewegung einer Figur (Schlag, Schnitt, Tritt …).
## art = was abgebaut wird ("holz", "stein", "lehm", "getreide", "wolle"); beim Hammer am Bau "bau".
func melde_figur(augenblick: String, art := "", daten: Dictionary = {}) -> bool:
	if not FIGUR.has(augenblick):
		return false
	var d := daten.duplicate()
	var was := str(FIGUR[augenblick])
	if art == "bau" and was == "abbau_treffer":
		was = "bau_treffer"
	elif art != "":
		d["art"] = art
	return melde(was, d)


func _on_spiel(kind: String, data: Dictionary) -> void:
	if not SPIEL.has(kind):
		return
	var d := data.duplicate()
	var art := str(SPIEL[kind][1])
	if art == "res":
		art = ROHSTOFF_ART[clampi(int(data.get("res", 0)), 0, ROHSTOFF_ART.size() - 1)]
	if art != "":
		d["art"] = art
	if _game != null and d.has("p") and int(d.p) >= 0 and int(d.p) < _game.players.size():
		d["volk"] = str(_game.players[int(d.p)].people)
	if _game != null and d.has("b") and not d.has("x"):
		for b in _game.buildings:
			if int(b.id) == int(d.b):
				d["x"] = float(b.x)
				d["z"] = float(b.z)
	melde(str(SPIEL[kind][0]), d)


## Der Ton für ein Ereignis: [Ton, ist_platzhalter, Quelle]. Quelle: "datei" | "code" | "platzhalter".
## Echte Dateien gehen vor (assets/sounds/aufbau/geraeusche/, dann assets/sfx/dorf/), die genaueste zuerst:
## <ereignis>_<art>_<volk>, <ereignis>_<volk>, <ereignis>_<art>, <ereignis>; je bis zu VARIANTEN Stück
## (<name>_1.ogg … oder <name>.ogg). Danach der Klang aus dem Code (ton_geraeusche.gd, je Volk gefärbt),
## zuletzt der Platzhalter aus dem Bauplan. Menschliche Stimmen kommen getrennt über stimme_fuer.
func ton_fuer(was: String, art := "", volk := "") -> Array:
	var namen: Array[String] = []
	if art != "" and volk != "":
		namen.append("%s_%s_%s" % [was, art, volk])
	if volk != "":
		namen.append("%s_%s" % [was, volk])
	if art != "":
		namen.append("%s_%s" % [was, art])
	namen.append(was)
	for dir in [GERAEUSCH_DIR, TON_DIR]:
		for n in namen:
			var liste := _dateien(dir, n)
			if not liste.is_empty():
				return [liste[randi() % liste.size()], false, "datei"]
	if Geraeusche.hat_rezept(was, art):
		var key := "~g|%s|%s|%s" % [was, art, volk]
		if not _toene.has(key):
			_toene[key] = [Geraeusche.erzeuge(was, art, volk)]
		return [_toene[key][0], false, "code"]
	return platzhalter_fuer(was, art)


## Der leise Platzhalter-Piepton aus dem Bauplan (für Ereignisse ohne Aufnahme und ohne Klang aus dem Code).
func platzhalter_fuer(was: String, art := "") -> Array:
	var spec: Dictionary = EREIGNISSE.get(was, {})
	var plan: Dictionary = (spec.get("arten", {}) as Dictionary).get(art, spec.get("plan", {}))
	var key := "~" + var_to_str(plan)
	if not _toene.has(key):
		_toene[key] = [Platzhalter.erzeuge(plan)]
	return [_toene[key][0], true, "platzhalter"]


## Eine echte Stimme dieses Volkes (assets/sounds/aufbau/stimmen/<volk>/…) oder null. Genaueste zuerst:
## <ereignis>_<art>, dann <ereignis>.
func stimme_fuer(was: String, art := "", volk := "") -> AudioStream:
	if volk == "" or not VOLK_LAGE.has(volk):
		return null
	var namen: Array[String] = []
	if art != "":
		namen.append("%s_%s" % [was, art])
	namen.append(was)
	for n in namen:
		var liste := _dateien(STIMMEN_DIR + volk + "/", n)
		if not liste.is_empty():
			return liste[randi() % liste.size()]
	return null


## Alle Aufnahmen, die im Stimmen-Ordner eines Volkes schon liegen (Dateiname ohne Endung und Nummer), für die Anzeige
## „was fehlt noch“ und für Tests.
func vorhandene_stimmen(volk: String) -> Array[String]:
	var aus: Array[String] = []
	for datei in ResourceLoader.list_directory(STIMMEN_DIR + volk + "/"):
		var n := str(datei)
		for e in ENDUNGEN:
			if n.ends_with(e):
				n = n.trim_suffix(e)
		var re := RegEx.create_from_string("_\\d+$")
		n = re.sub(n, "")
		if n != "" and not aus.has(n) and not n.begins_with("."):
			aus.append(n)
	return aus


func _dateien(dir: String, n: String) -> Array:
	var key := dir + n
	if _toene.has(key):
		return _toene[key]
	var liste: Array = []
	var pfade: Array[String] = []
	for e in ENDUNGEN:
		pfade.append(dir + n + e)
		for i in range(1, VARIANTEN + 1):
			pfade.append("%s%s_%d%s" % [dir, n, i, e])
	for pfad in pfade:
		if ResourceLoader.exists(pfad):
			liste.append(load(pfad))
	_toene[key] = liste
	return liste


func _spiele(was: String, art: String, volk: String, db: float) -> void:
	# Ohne Fenster (Tests, Dummy-Treiber) wird nichts ausgegeben: Wiedergaben enden dort nie.
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var stimme := stimme_fuer(was, art, volk) if bool(EREIGNISSE[was].get("volk", false)) else null
	var ton := ton_fuer(was, art, volk)
	if _pool.is_empty():
		for i in STIMMEN:
			var neu := AudioStreamPlayer.new()
			add_child(neu)
			_pool.append(neu)
	var bus := BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"
	if not LUFT.has(was) and zoom() > 0.0 and AudioServer.get_bus_index(BODEN_BUS) >= 0:
		bus = BODEN_BUS
	if stimme != null:
		_abspielen(stimme, db, 1.0, bus)
		if ton[2] == "platzhalter":
			return
	_abspielen(ton[0], db + (PLATZHALTER_DB if ton[1] else CODE_DB if ton[2] == "code" else 0.0),
		float(VOLK_LAGE.get(volk, 1.0)) if ton[1] and bool(EREIGNISSE[was].get("volk", false)) else 1.0, bus)


func _abspielen(strom: AudioStream, db: float, lage: float, bus: String) -> void:
	var p := _pool[_dran]
	_dran = (_dran + 1) % _pool.size()
	p.stop()
	p.bus = bus
	p.stream = strom
	p.volume_db = db
	p.pitch_scale = randf_range(0.96, 1.04) * lage
	p.play()
