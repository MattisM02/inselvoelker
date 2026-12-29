extends RefCounted
## Aufbau-Inhalt: die Dekor-Bibliothek – Wege und Plätze, Zäune und Mauern, Vorräte, Markt, Licht, Stimmung.
## Low Poly aus dem Code, Farben an den Ecken, dasselbe EINE Material wie die Gebäude (MultiMesh-tauglich).
## 1 Einheit = etwa 1 m, Ursprung am Boden in der Mitte, Blick nach +Z; Abschnitte laufen entlang X.
##
## Schnittstelle für den Aufbau:
##   Dekor.dekor_mesh(typ, volksfarbe) -> Mesh     ein Teil; die Volksfarbe färbt Tuch, Bänder und Akzente
##   Dekor.material()                              das Material der Gebäude (Tag)
##   Dekor.material_abend()                        dasselbe Aussehen, Flammen und Laternenglas leuchten;
##                                                 Uniform „abend“ 0 (Tag) bis 1 (Nacht), ein Material für alle
##   Dekor.licht(typ)                              {} oder {pos, farbe, energie, weite} für ein Licht am Teil
##   Dekor.radius(typ), Dekor.laenge(typ)          Platzbedarf; Länge von Abschnitten und Kacheln
##   Dekor.weg_kachel(art, w, s, o, n)             Wegstück und Drehung aus den Anschlüssen der Nachbarn
##   Dekor.lager_typ(ware, anteil)                 Füllung eines Lagers je Rohstoff, "" wenn leer
##   Dekor.fuer_biom(biom)                         Beiwerk, das zu einer Landschaft passt
##   Dekor.kategorie(typ), Dekor.stufe(typ)        "deko" / "platte" / "platte_mauer"; ab welcher Rathaus-Stufe (1–5)
##   Dekor.mass(typ), Dekor.kanten(typ)            Bodenplatten: Grundfläche (X, Z) und die vier Kanten zum Andocken
##   Dekor.mauer_an_platte(…), platte_an_mauer(…)  Mauer rastet auf Plattenkante; Platte dockt bündig an Mauer
##                                                 (Raster und Anker: d_platten.gd, LIESMICH.md)

const Gebaeude = preload("res://scripts/aufbau/inhalt/gebaeude/gebaeude.gd")
const Kit = preload("res://scripts/aufbau/inhalt/dekor/d_kit.gd")
const Wege = preload("res://scripts/aufbau/inhalt/dekor/d_wege.gd")
const Zaun = preload("res://scripts/aufbau/inhalt/dekor/d_zaun.gd")
const Markt = preload("res://scripts/aufbau/inhalt/dekor/d_markt.gd")
const Stimmung = preload("res://scripts/aufbau/inhalt/dekor/d_stimmung.gd")
const Platten = preload("res://scripts/aufbau/inhalt/dekor/d_platten.gd")
const Garten = preload("res://scripts/aufbau/inhalt/dekor/d_garten.gd")
const Prunk = preload("res://scripts/aufbau/inhalt/dekor/d_prunk.gd")

## Farbe für Dekor, das keinem Volk gehört.
const NEUTRAL := Color("#b9a27c")
const GRUPPEN: Array[String] = ["wege", "zaun", "lager", "markt", "licht", "stimmung", "platten", "garten", "prunk"]
const KATEGORIEN: Array[String] = ["deko", "platte", "platte_mauer"]
## Raster der Bodenplatten: Kachel 4 × 4 wie die Wege; Streifen in den Teilern 2 und 1.
const RASTER := Platten.RASTER
const BIOME: Array[String] = ["wiese", "wald", "fels", "lehm", "korn", "heide"]
const WAREN: Array[String] = ["holz", "lehm", "getreide", "wolle", "erz"]
const WEG_ARTEN: Array[String] = ["pfad", "pflaster"]
const WEG_FORMEN: Array[String] = ["gerade", "kurve", "abzweig", "kreuzung", "ende"]

## Typ -> Name, Radius am Boden, Gruppe; „lang“ = Länge entlang X (Abschnitt) bzw. Kante der Kachel.
## Wege (pfad_…, pflaster_…), Lager-Füllung (lager_<ware>_<1–3>) und Beiwerk je Landschaft (deko_<biom>)
## trägt _static_init nach.
static var ARTEN := {
	"marktpflaster": {"name": "Marktpflaster", "r": 2.0, "gruppe": "wege", "lang": 4.0},  # i18n: aus
	"marktmitte": {"name": "Marktplatz-Mitte", "r": 2.0, "gruppe": "wege", "lang": 4.0},  # i18n: aus
	"graben": {"name": "Trockener Graben", "r": 2.0, "gruppe": "wege", "lang": 4.0},  # i18n: aus
	"bruecke": {"name": "Brücke", "r": 3.1, "gruppe": "wege", "lang": 6.0},  # i18n: aus
	"holzzaun": {"name": "Holzzaun", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"zauntor": {"name": "Gatter", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"flechtzaun": {"name": "Flechtzaun (Feldgrenze)", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"lesesteine": {"name": "Lesesteine (Feldgrenze)", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"steinmauer": {"name": "Steinmauer", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"mauerpfeiler": {"name": "Mauerpfeiler", "r": 0.6, "gruppe": "zaun"},  # i18n: aus
	"mauertor": {"name": "Mauertor", "r": 2.0, "gruppe": "zaun", "lang": 4.0},  # i18n: aus
	"heuhaufen": {"name": "Heuhaufen", "r": 1.2, "gruppe": "lager"},  # i18n: aus
	"holzstapel": {"name": "Holzstapel", "r": 1.2, "gruppe": "lager"},  # i18n: aus
	"faesser": {"name": "Fässer", "r": 0.9, "gruppe": "lager"},  # i18n: aus
	"kisten": {"name": "Kisten", "r": 0.9, "gruppe": "lager"},  # i18n: aus
	"sackstapel": {"name": "Sackstapel", "r": 1.2, "gruppe": "lager"},  # i18n: aus
	"marktstand": {"name": "Marktstand (Brot und Krüge)", "r": 2.0, "gruppe": "markt"},  # i18n: aus
	"marktstand_tuch": {"name": "Marktstand (Tuch und Werkzeug)", "r": 2.0, "gruppe": "markt"},  # i18n: aus
	"verkaufstisch_korn": {"name": "Verkaufstisch Brot", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"verkaufstisch_wolle": {"name": "Verkaufstisch Tuch", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"verkaufstisch_ton": {"name": "Verkaufstisch Krüge", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"verkaufstisch_erz": {"name": "Verkaufstisch Eisen", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"banner": {"name": "Banner", "r": 0.6, "gruppe": "markt"},  # i18n: aus
	"fahne": {"name": "Fahnenmast", "r": 1.8, "gruppe": "markt"},  # i18n: aus
	"wimpel": {"name": "Wimpel", "r": 0.9, "gruppe": "markt"},  # i18n: aus
	"wimpelkette": {"name": "Wimpelkette", "r": 2.0, "gruppe": "markt", "lang": 4.0},  # i18n: aus
	"brunnen": {"name": "Trockenbrunnen", "r": 1.4, "gruppe": "markt"},  # i18n: aus
	"bank": {"name": "Bank", "r": 0.9, "gruppe": "markt"},  # i18n: aus
	"pflanzkuebel": {"name": "Pflanzkübel", "r": 0.5, "gruppe": "markt"},  # i18n: aus
	"wegweiser": {"name": "Wegweiser", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_wald": {"name": "Wegweiser Wald", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_fels": {"name": "Wegweiser Felsland", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_lehm": {"name": "Wegweiser Lehmhügel", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_korn": {"name": "Wegweiser Kornaue", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_heide": {"name": "Wegweiser Heide", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"wegweiser_wiese": {"name": "Wegweiser Dorf", "r": 1.1, "gruppe": "markt"},  # i18n: aus
	"fackel": {"name": "Fackel", "r": 0.3, "gruppe": "licht"},  # i18n: aus
	"laterne": {"name": "Laterne", "r": 0.5, "gruppe": "licht"},  # i18n: aus
	"lagerfeuer": {"name": "Lagerfeuer", "r": 1.8, "gruppe": "licht"},  # i18n: aus
	"blumenbeet": {"name": "Blumenbeet", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"laubhaufen": {"name": "Laubhaufen", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"vogelscheuche": {"name": "Vogelscheuche", "r": 0.8, "gruppe": "stimmung"},  # i18n: aus
	"hackklotz": {"name": "Hackklotz", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"schubkarre": {"name": "Schubkarre", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"bienenstand": {"name": "Bienenstand", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"steinmann": {"name": "Steinmann", "r": 0.8, "gruppe": "stimmung"},  # i18n: aus
	"futterraufe": {"name": "Futterraufe", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
	"kuerbisbeet": {"name": "Kürbisbeet", "r": 1.2, "gruppe": "stimmung"},  # i18n: aus
}

## Lichtpunkt je leuchtendem Teil (im Bezug des Teils). Der Aufbau setzt dort abends ein OmniLight3D.
## Die neueren Bibliotheken tragen ihre Lichtpunkte in _static_init nach.
static var LICHT := {
	"fackel": {"pos": Vector3(0, 1.95, 0), "farbe": Color("#ffb869"), "energie": 1.6, "weite": 7.0},
	"laterne": {"pos": Vector3(0.55, 2.05, 0), "farbe": Color("#ffd9a0"), "energie": 1.3, "weite": 8.0},
	"lagerfeuer": {"pos": Vector3(0, 0.7, 0), "farbe": Color("#ffa758"), "energie": 2.4, "weite": 10.0},
}

## Beiwerk, das zu einer Landschaft passt (zum Verstreuen).
const BIOM_DEKO := {
	"wiese": ["deko_wiese", "blumenbeet", "bank", "pflanzkuebel", "bienenstand", "schubkarre"],
	"wald": ["deko_wald", "laubhaufen", "holzstapel", "hackklotz"],
	"fels": ["deko_fels", "lesesteine", "steinmann"],
	"lehm": ["deko_lehm", "lesesteine", "steinmann"],
	"korn": ["deko_korn", "vogelscheuche", "heuhaufen", "flechtzaun", "kuerbisbeet", "schubkarre"],
	"heide": ["deko_heide", "flechtzaun", "futterraufe", "bienenstand"],
}

## Grundstellung der Wegformen als Anschlüsse [−X, +Z, +X, −Z]; eine Vierteldrehung schiebt um eine Stelle.
const WEG_MUSTER := {
	"ende": [true, false, false, false],
	"gerade": [true, false, true, false],
	"kurve": [true, true, false, false],
	"abzweig": [true, true, true, false],
	"kreuzung": [true, true, true, true],
}

const ABEND_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_disabled;  // Streulicht wie im StandardMaterial der übrigen Häuser
// 0 = Tag, 1 = Nacht: Ecken mit Alpha unter 0,55 (Flamme, Laternenglas, Glut) leuchten immer und abends mehr, solche
// mit 0,55 bis 0,75 (Fensterscheiben) nur abends. Sie folgen „fensterlicht“ (0 aus, 1 überall an), das schon in der
// Dämmerung steigt; jedes Haus macht zu seiner Zeit Licht.
uniform float abend = 0.0;
uniform float fensterlicht = 0.0;
uniform float fenster_hell = 1.7;
uniform vec3 fenster_ton : source_color = vec3(1.0, 0.68, 0.32);
varying vec3 tint;
varying float glut;
varying float fenster;
void vertex() {
	vec3 c = COLOR.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// GLES3 (Web, iPad) beleuchtet im sRGB-Raum: Farbe unverändert lassen, sonst wird sie doppelt dunkel.
	tint = c;
#else
	tint = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
	glut = COLOR.a < 0.55 ? 1.0 : 0.0;
	float dran = fract(dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.71))) * 0.6;
	fenster = COLOR.a >= 0.55 && COLOR.a < 0.75 ? smoothstep(dran, dran + 0.25, fensterlicht) : 0.0;
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	EMISSION = tint * (glut * (0.5 + 2.5 * abend) + fenster_ton * fenster * fenster_hell);
}
"""

static var _cache := {}
## Typ -> Skript, das ihn baut (bau(b, typ)); nur für die neueren Bibliotheken.
static var _modul := {}
static var _abend: ShaderMaterial


static func _static_init() -> void:
	var wege := {"pfad": "Trampelpfad", "pflaster": "Pflasterweg"}  # i18n: aus
	var formen := {"gerade": "gerade", "kurve": "Kurve", "abzweig": "Abzweig", "kreuzung": "Kreuzung", "ende": "Ende"}  # i18n: aus
	for art in WEG_ARTEN:
		for form in WEG_FORMEN:
			ARTEN["%s_%s" % [art, form]] = {"name": "%s %s" % [wege[art], formen[form]], "r": 2.0, "gruppe": "wege", "lang": 4.0, "weg": art}
	var waren := {"holz": "Holz", "lehm": "Ziegel", "getreide": "Korn", "wolle": "Wolle", "erz": "Erz"}  # i18n: aus
	for ware in WAREN:
		for stufe in [1, 2, 3]:
			ARTEN["lager_%s_%d" % [ware, stufe]] = {"name": "Lager %s %d/3" % [waren[ware], stufe], "r": 1.2, "gruppe": "lager", "ware": ware}  # i18n: aus
	var biome := {"wiese": "Wiese", "wald": "Wald", "fels": "Felsland", "lehm": "Lehmhügel", "korn": "Kornaue", "heide": "Heide"}  # i18n: aus
	for biom in BIOME:
		ARTEN["deko_" + biom] = {"name": "Beiwerk %s" % biome[biom], "r": 1.0, "gruppe": "stimmung", "biom": biom}  # i18n: aus
	# Neue Bibliotheken bringen ihre Einträge fertig mit (mit kategorie und stufe); _modul merkt, wer sie baut.
	for modul in [Platten, Garten, Prunk]:
		var neu: Dictionary = modul.arten()
		for typ in neu:
			ARTEN[typ] = neu[typ]
			_modul[typ] = modul
		var lichter: Dictionary = (modul as Script).get_script_constant_map().get("LICHT", {})
		for typ in lichter:
			LICHT[typ] = lichter[typ]


static func _bauen(typ: String, farbe: Color) -> Dictionary:
	var key := "%s|%s" % [typ, farbe.to_html()]
	if _cache.has(key):
		return _cache[key]
	var b := Kit.new(Gebaeude.stil(farbe), 2)
	var teile := typ.split("_")
	var kopf := "+modul" if _modul.has(typ) else teile[0]  # i18n: aus
	match kopf:
		"+modul":  # i18n: aus
			_modul[typ].bau(b, typ)
		"pfad", "pflaster":
			Wege.weg(b, teile[0], teile[1] if teile.size() > 1 and WEG_MUSTER.has(teile[1]) else "gerade")
		"marktpflaster":
			Wege.marktpflaster(b)
		"marktmitte":
			Wege.marktmitte(b)
		"graben":
			Wege.graben(b)
		"bruecke":
			Wege.bruecke(b)
		"holzzaun":
			Zaun.holzzaun(b)
		"zauntor":
			Zaun.zauntor(b)
		"flechtzaun":
			Zaun.flechtzaun(b)
		"lesesteine":
			Zaun.lesesteine(b)
		"steinmauer":
			Zaun.steinmauer(b)
		"mauerpfeiler":
			Zaun.mauerpfeiler(b)
		"mauertor":
			Zaun.mauertor(b)
		"heuhaufen":
			Zaun.heuhaufen(b)
		"holzstapel":
			Zaun.holzstapel(b)
		"faesser":
			Zaun.faesser(b)
		"kisten":
			Zaun.kisten(b)
		"sackstapel":
			Zaun.sackstapel(b)
		"lager":
			Zaun.lager(b, teile[1] if teile.size() > 1 else "holz", int(teile[2]) if teile.size() > 2 else 3)
		"marktstand":
			if teile.size() > 1 and teile[1] == "tuch":
				Markt.marktstand(b, "wolle", "erz")
			else:
				Markt.marktstand(b)
		"verkaufstisch":
			Markt.verkaufstisch(b, teile[1] if teile.size() > 1 else "korn")
		"banner":
			Markt.banner(b)
		"fahne":
			Markt.fahne(b)
		"wimpel":
			Markt.wimpel(b)
		"wimpelkette":
			Markt.wimpelkette(b)
		"fackel":
			Markt.fackel(b)
		"laterne":
			Markt.laterne(b)
		"lagerfeuer":
			Markt.lagerfeuer(b)
		"brunnen":
			Markt.brunnen(b)
		"bank":
			Markt.bank(b)
		"pflanzkuebel":
			Markt.pflanzkuebel(b)
		"wegweiser":
			Markt.wegweiser(b, teile[1] if teile.size() > 1 else "")
		"blumenbeet":
			Stimmung.blumenbeet(b)
		"laubhaufen":
			Stimmung.laubhaufen(b)
		"vogelscheuche":
			Stimmung.vogelscheuche(b)
		"hackklotz":
			Stimmung.hackklotz(b)
		"schubkarre":
			Stimmung.schubkarre(b)
		"bienenstand":
			Stimmung.bienenstand(b)
		"steinmann":
			Stimmung.steinmann(b)
		"futterraufe":
			Stimmung.futterraufe(b)
		"kuerbisbeet":
			Stimmung.kuerbisbeet(b)
		"deko":
			Stimmung.biom(b, teile[1] if teile.size() > 1 else "wiese")
		_:
			push_error("Dekor: unbekannter Typ „%s“" % typ)  # i18n: aus
			Zaun.kisten(b)
	var m := b.mesh()
	var out := {"mesh": m, "hoehe": m.get_aabb().end.y, "dreiecke": b.dreiecke}
	_cache[key] = out
	return out


## Ein Dekor-Teil. Ein Mesh mit einer Fläche; je Typ und Farbe nur einmal gebaut.
static func dekor_mesh(typ: String, volksfarbe := NEUTRAL) -> Mesh:
	return _bauen(typ, volksfarbe).mesh


## Gleicher Name wie bei den Gebäuden.
static func mesh(typ: String, volksfarbe := NEUTRAL) -> Mesh:
	return _bauen(typ, volksfarbe).mesh


static func hoehe(typ: String, volksfarbe := NEUTRAL) -> float:
	return _bauen(typ, volksfarbe).hoehe


static func radius(typ: String) -> float:
	return float((ARTEN.get(typ, {}) as Dictionary).get("r", 1.0))


## Länge eines Abschnitts entlang X bzw. Kante einer Kachel; 0 bei Einzelteilen.
static func laenge(typ: String) -> float:
	return float((ARTEN.get(typ, {}) as Dictionary).get("lang", 0.0))


static func name_von(typ: String) -> String:
	return str((ARTEN.get(typ, {}) as Dictionary).get("name", typ))


static func gruppe(typ: String) -> String:
	return str((ARTEN.get(typ, {}) as Dictionary).get("gruppe", ""))


## Kategorie für das Platzieren: "deko" (steht frei), "platte" (flache Bodenschicht im Raster), "platte_mauer"
## (Boden-/Sockelstreifen, der an einer Mauer andockt). Ältere Teile ohne Angabe sind "deko".
static func kategorie(typ: String) -> String:
	return str((ARTEN.get(typ, {}) as Dictionary).get("kategorie", "deko"))


## Ab welcher Rathaus-Stufe (1–5) das Teil freigeschaltet ist; ältere Teile ohne Angabe: 1.
static func stufe(typ: String) -> int:
	return int((ARTEN.get(typ, {}) as Dictionary).get("stufe", 1))


static func ist_platte(typ: String) -> bool:
	return kategorie(typ) != "deko"


## Alle Typen einer Kategorie, in fester Reihenfolge; höchstens bis zu dieser Rathaus-Stufe (0 = alle).
static func typen_kategorie(kategorie_: String, bis_stufe := 0) -> Array[String]:
	var out: Array[String] = []
	for typ in ARTEN:
		if kategorie(typ) == kategorie_ and (bis_stufe <= 0 or stufe(typ) <= bis_stufe):
			out.append(typ)
	return out


## Grundfläche (X, Z) im Raster: bei Platten ihr Maß, sonst Länge bzw. Durchmesser.
static func mass(typ: String) -> Vector2:
	var e: Dictionary = ARTEN.get(typ, {})
	if e.has("mass"):
		return e.mass
	var r := float(e.get("r", 1.0)) * 2.0
	return Vector2(float(e.get("lang", r)), r)


## Die vier Kanten einer Bodenplatte im Bezug des Teils, Reihenfolge wie bei den Wegen [−X, +Z, +X, −Z]:
## {mitte (X, Z), n (nach außen), lang, dreh (rotation.y einer Mauer auf dieser Kante)}. [] bei Dekor.
static func kanten(typ: String) -> Array:
	return Platten.kanten(mass(typ)) if ist_platte(typ) else []


## Nächste Stelle im Raster für die Mitte einer Platte dieses Typs (Welt, X/Z).
static func raster_punkt(typ: String, punkt: Vector2) -> Vector2:
	return Platten.raster_punkt(punkt, mass(typ))


## Mauer magnetisch an eine liegende Platte: die Kante, die punkt am nächsten liegt.
## {pos (Welt, Mitte der Mauer), dreh (rotation.y der Mauer), abstand, kante 0–3}; {} bei Dekor.
static func mauer_an_platte(typ: String, platte_pos: Vector2, platte_dreh: float, punkt: Vector2) -> Dictionary:
	return Platten.mauer_an_platte(mass(typ), platte_pos, platte_dreh, punkt) if ist_platte(typ) else {}


## Stelle der Mauer-Mitte im Bezug des Teils (die Mauer läuft entlang seiner X-Achse): bei Mauer-Anschluss-Teilen
## ihr Feld „mauer“, bei ganzen Platten die Mitte der Kante −Z.
static func mauer_anker(typ: String) -> Vector2:
	var e: Dictionary = ARTEN.get(typ, {})
	return e.mauer if e.has("mauer") else Vector2(0, -mass(typ).y * 0.5)


## Platte oder Anschluss-Teil bündig an eine Mauer (Mitte mauer_pos, rotation.y mauer_dreh): seite +1 / −1 wählt
## die Mauerseite, versatz schiebt von der Mittellinie weg. {pos (Welt, Mitte des Teils), dreh (rotation.y)}.
static func platte_an_mauer(typ: String, mauer_pos: Vector2, mauer_dreh: float, seite := 1, versatz := 0.0) -> Dictionary:
	return Platten.platte_an_mauer(mauer_anker(typ), mauer_pos, mauer_dreh, seite, versatz)


## Alle Typen einer Gruppe (wege, zaun, lager, markt, licht, stimmung, platten, garten, prunk), in fester Reihenfolge.
static func typen(gruppe_ := "") -> Array[String]:
	var out: Array[String] = []
	for typ in ARTEN:
		if gruppe_ == "" or ARTEN[typ].gruppe == gruppe_:
			out.append(typ)
	return out


## Lichtpunkt des Teils oder {}: {pos, farbe, energie, weite}.
static func licht(typ: String) -> Dictionary:
	return LICHT.get(typ, {})


## Beiwerk, das zu einer Landschaft passt.
static func fuer_biom(biom: String) -> Array:
	return BIOM_DEKO.get(biom, [])


## Füllung eines Lagers: ware holz/lehm/getreide/wolle/erz, anteil 0 bis 1. Leer: "".
static func lager_typ(ware: String, anteil: float) -> String:
	if anteil <= 0.0 or not WAREN.has(ware):
		return ""
	return "lager_%s_%d" % [ware, clampi(int(ceil(anteil * 3.0)), 1, 3)]


## Wegstück aus den Anschlüssen der vier Nachbarn: art "pfad" oder "pflaster"; w = −X, s = +Z, o = +X, n = −Z.
## Ergebnis {typ, dreh}: dreh ist die Drehung um Y (rotation.y) in Bogenmaß.
static func weg_kachel(art: String, w: bool, s: bool, o: bool, n: bool) -> Dictionary:
	var soll := [w, s, o, n]
	for form in ["kreuzung", "abzweig", "gerade", "kurve", "ende"]:
		var muster: Array = WEG_MUSTER[form]
		for k in 4:
			var passt := true
			for i in 4:
				if muster[i] != soll[(i + k) % 4]:
					passt = false
					break
			if passt:
				return {"typ": "%s_%s" % [art, form], "dreh": k * PI * 0.5}
	return {"typ": art + "_ende", "dreh": 0.0}


## Das Material der Gebäude: Die Farben stehen an den Ecken.
static func material() -> StandardMaterial3D:
	return Gebaeude.material()


## Ein gemeinsames Material mit leuchtenden Flammen und Laternen. Uniform „abend“: 0 Tag, 1 Nacht.
static func material_abend() -> ShaderMaterial:
	if _abend == null:
		var sh := Shader.new()
		sh.code = ABEND_SHADER
		_abend = ShaderMaterial.new()
		_abend.shader = sh
		_abend.set_shader_parameter("abend", 0.0)
	return _abend


## Fertiger Knoten für Demo und Vorschau; mit_licht setzt bei Fackel, Laterne und Feuer ein OmniLight3D dazu.
static func knoten(typ: String, volksfarbe := NEUTRAL, mit_licht := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = dekor_mesh(typ, volksfarbe)
	mi.material_override = material_abend()
	var l := licht(typ)
	if mit_licht and not l.is_empty():
		var lampe := OmniLight3D.new()
		lampe.name = "Licht"  # i18n: aus
		lampe.position = l.pos
		lampe.light_color = l.farbe
		lampe.light_energy = l.energie
		lampe.omni_range = l.weite
		lampe.omni_attenuation = 1.4
		mi.add_child(lampe)
	return mi
