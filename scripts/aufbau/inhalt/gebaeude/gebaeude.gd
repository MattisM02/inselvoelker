extends RefCounted
## Aufbau-Inhalt: die Gebäude-Bibliothek. Low Poly aus dem Code, Farben an den Ecken, EIN Material für alle
## Gebäude (MultiMesh-tauglich). 1 Einheit = etwa 1 m, Ursprung am Boden in der Mitte, Eingang nach +Z.
##
## Schnittstelle für den Aufbau:
##   Gebaeude.mesh(typ, volksfarbe) -> Mesh           fertiges Gebäude; die Volksfarbe färbt Dach und Akzente
##   Gebaeude.material_schnitt()                      Material mit Uniform „cut“ (Höhe, darüber unsichtbar):
##                                                    cut = fortschritt * Gebaeude.hoehe(typ, volksfarbe)
##   Gebaeude.material()                              dasselbe Aussehen ohne Schnitt
##   Gebaeude.radius(typ)                             Platzbedarf am Boden
## Zusätzlich gebaute Bau-Zustände: Gebaeude.mesh_stufe(typ, volksfarbe, stufe) mit 0 Grundriss, 1 halbfertig,
## 2 fertig (Schnüre und Baustoff, dann Gerüst und Sparren).
## Sichtbare Aufwertung (Ausbau-Stufe lvl 1 … max): Gebaeude.mesh_ausbau(typ, volksfarbe, stufe),
## hoehe_ausbau(…), max_ausbau(typ), rauch_ausbau(typ, stufe) – siehe unten und LIESMICH.md „Ausbau-Stufen“.

const Kit = preload("res://scripts/aufbau/inhalt/gebaeude/g_kit.gd")
const Zivil = preload("res://scripts/aufbau/inhalt/gebaeude/g_zivil.gd")
const Militaer = preload("res://scripts/aufbau/inhalt/gebaeude/g_militaer.gd")
const Wahrzeichen = preload("res://scripts/aufbau/inhalt/gebaeude/g_wahrzeichen.gd")
const Neu = preload("res://scripts/aufbau/inhalt/gebaeude/g_neu.gd")
const Runde3 = preload("res://scripts/aufbau/inhalt/gebaeude/g_runde3.gd")
const Runde4 = preload("res://scripts/aufbau/inhalt/gebaeude/g_runde4.gd")
const Runde5 = preload("res://scripts/aufbau/inhalt/gebaeude/g_runde5.gd")
const Runde6 = preload("res://scripts/aufbau/inhalt/gebaeude/g_runde6.gd")
const Runde7 = preload("res://scripts/aufbau/inhalt/gebaeude/g_runde7.gd")
const Ausbau = preload("res://scripts/aufbau/inhalt/gebaeude/g_ausbau.gd")

const GRUNDRISS := 0
const HALBFERTIG := 1
const FERTIG := 2
const STUFEN: Array[String] = ["Grundriss", "Halbfertig", "Fertig"]  # i18n: aus

## Typ -> Name, Radius am Boden, Gruppe. Die ersten neun Namen sind die Typnamen des Aufbaus (d_game.gd).
## Ab Runde 4 trägt jede Art zusätzlich "stufe": ab welcher Rathaus-Stufe (1–5) sie freigeschaltet ist.
const ARTEN := {
	"dorfplatz": {"name": "Dorfplatz", "r": 3.4, "gruppe": "dorf"},  # i18n: aus
	"huette": {"name": "Wohnhaus (klein)", "r": 2.0, "gruppe": "dorf", "rauch": Vector3(0.7, 4.4, -0.5)},  # i18n: aus
	"lager": {"name": "Lagerhaus", "r": 2.1, "gruppe": "dorf"},  # i18n: aus
	"acker": {"name": "Kornmühle", "r": 2.8, "gruppe": "arbeit"},  # i18n: aus
	"pferch": {"name": "Schafstall", "r": 2.8, "gruppe": "arbeit"},  # i18n: aus
	"schmiede": {"name": "Schmiede", "r": 2.2, "gruppe": "militaer", "rauch": Vector3(-0.85, 4.65, 0.1)},  # i18n: aus
	"kaserne": {"name": "Kaserne", "r": 2.6, "gruppe": "militaer"},  # i18n: aus
	"wachturm": {"name": "Wachturm", "r": 1.6, "gruppe": "militaer"},  # i18n: aus
	"wahrzeichen": {"name": "Wahrzeichen", "r": 4.0, "gruppe": "wahrzeichen"},  # i18n: aus
	"wohnhaus_mittel": {"name": "Wohnhaus (mittel)", "r": 2.5, "gruppe": "dorf", "rauch": Vector3(-1.1, 4.9, -0.6)},  # i18n: aus
	"wohnhaus_gross": {"name": "Wohnhaus (groß)", "r": 3.0, "gruppe": "dorf", "rauch": Vector3(1.5, 6.65, -0.7)},  # i18n: aus
	"holzfaeller": {"name": "Holzfällerhütte", "r": 2.5, "gruppe": "arbeit"},  # i18n: aus
	"bergwerk": {"name": "Bergwerkshaus", "r": 2.9, "gruppe": "arbeit", "rauch": Vector3(1.65, 3.95, -1.0)},  # i18n: aus
	"lehmhuette": {"name": "Lehmhütte", "r": 2.5, "gruppe": "arbeit"},  # i18n: aus
	"palisade": {"name": "Palisade", "r": 2.0, "gruppe": "militaer"},  # i18n: aus
	"palisadentor": {"name": "Palisadentor", "r": 2.0, "gruppe": "militaer"},  # i18n: aus
	"steinmauer": {"name": "Steinmauer", "r": 2.0, "gruppe": "militaer"},  # i18n: aus
	"steinmauertor": {"name": "Steinmauertor", "r": 2.0, "gruppe": "militaer"},  # i18n: aus
	"steinturm": {"name": "Steinwachturm", "r": 1.8, "gruppe": "militaer"},  # i18n: aus
	"eckturm": {"name": "Eckbastion", "r": 2.2, "gruppe": "militaer"},  # i18n: aus
	"markt": {"name": "Markt", "r": 2.8, "gruppe": "arbeit"},  # i18n: aus
	"brunnen": {"name": "Brunnen", "r": 1.6, "gruppe": "dorf"},  # i18n: aus
	"werkstatt": {"name": "Werkstatt", "r": 2.4, "gruppe": "arbeit", "rauch": Vector3(-0.9, 4.75, -0.3)},  # i18n: aus
	"taverne": {"name": "Taverne", "r": 2.6, "gruppe": "dorf"},  # i18n: aus
	"kornspeicher": {"name": "Kornspeicher", "r": 2.8, "gruppe": "dorf"},  # i18n: aus
	"jaegerhuette": {"name": "Jägerhütte", "r": 2.3, "gruppe": "arbeit", "rauch": Vector3(0.15, 3.9, -0.85)},  # i18n: aus
	"ziegelei": {"name": "Ziegelei", "r": 2.8, "gruppe": "arbeit", "rauch": Vector3(-1.15, 4.9, -0.5)},  # i18n: aus
	"heilerhaus": {"name": "Heilerhaus", "r": 2.6, "gruppe": "dorf", "rauch": Vector3(-1.55, 4.65, -0.95)},  # i18n: aus
	"wahrzeichen_handelsliga": {"name": "Kontor der Handelsliga", "r": 4.0, "gruppe": "wahrzeichen"},  # i18n: aus
	"wahrzeichen_bergvolk": {"name": "Bergfried des Bergvolks", "r": 4.0, "gruppe": "wahrzeichen"},  # i18n: aus
	"wahrzeichen_waldlaeufer": {"name": "Hüterbaum der Waldläufer", "r": 4.0, "gruppe": "wahrzeichen"},  # i18n: aus
	"wahrzeichen_seefahrerbund": {"name": "Leuchtfeuer des Seefahrerbunds", "r": 4.0, "gruppe": "wahrzeichen"},  # i18n: aus
	# Runde 4: Wohnen und Dorfleben.
	"bauernkate": {"name": "Bauernkate", "r": 2.2, "gruppe": "dorf", "stufe": 1, "rauch": Vector3(0.95, 4.2, -0.75)},  # i18n: aus
	"reihenhaus": {"name": "Fachwerk-Reihenhaus", "r": 3.0, "gruppe": "dorf", "stufe": 2, "rauch": Vector3(0.4, 5.15, -0.9)},  # i18n: aus
	"stadthaus": {"name": "Stadthaus", "r": 2.4, "gruppe": "dorf", "stufe": 3, "rauch": Vector3(1.0, 6.5, -0.8)},  # i18n: aus
	"rundhaus": {"name": "Rundhaus", "r": 2.1, "gruppe": "dorf", "stufe": 3, "rauch": Vector3(-1.2, 5.0, -1.0)},  # i18n: aus
	"herrenhaus": {"name": "Herrenhaus", "r": 3.4, "gruppe": "dorf", "stufe": 5, "rauch": Vector3(-1.3, 5.55, -1.1)},  # i18n: aus
	"speicherhaus": {"name": "Speicherhaus", "r": 2.5, "gruppe": "dorf", "stufe": 2},  # i18n: aus
	"backhaus": {"name": "Backhaus", "r": 2.4, "gruppe": "arbeit", "stufe": 2, "rauch": Vector3(1.4, 3.9, -0.85)},  # i18n: aus
	# Runde 5: Handwerk.
	"koehlerei": {"name": "Köhlerei", "r": 2.6, "gruppe": "arbeit", "stufe": 1, "rauch": Vector3(-0.8, 2.15, -0.5)},  # i18n: aus
	"imkerei": {"name": "Imkerei", "r": 2.3, "gruppe": "arbeit", "stufe": 1},  # i18n: aus
	"weberei": {"name": "Weberei", "r": 2.6, "gruppe": "arbeit", "stufe": 2, "rauch": Vector3(0.05, 4.3, -0.85)},  # i18n: aus
	"toepferei": {"name": "Töpferei", "r": 2.4, "gruppe": "arbeit", "stufe": 2, "rauch": Vector3(-1.15, 2.45, -0.5)},  # i18n: aus
	"steinmetz": {"name": "Steinmetzhütte", "r": 2.5, "gruppe": "arbeit", "stufe": 2},  # i18n: aus
	"saegewerk": {"name": "Sägewerk", "r": 3.0, "gruppe": "arbeit", "stufe": 2},  # i18n: aus
	"raeucherhaus": {"name": "Räucherhaus", "r": 2.0, "gruppe": "arbeit", "stufe": 2, "rauch": Vector3(-0.3, 5.2, -0.35)},  # i18n: aus
	"gerberei": {"name": "Gerberei", "r": 2.7, "gruppe": "arbeit", "stufe": 3},  # i18n: aus
	"brauerei": {"name": "Brauerei", "r": 2.8, "gruppe": "arbeit", "stufe": 3, "rauch": Vector3(1.4, 3.8, -0.5)},  # i18n: aus
	# Runde 6: Militär.
	"uebungsplatz": {"name": "Übungsplatz", "r": 2.6, "gruppe": "militaer", "stufe": 1},  # i18n: aus
	"bogenturm": {"name": "Bogenschützenturm", "r": 1.8, "gruppe": "militaer", "stufe": 2},  # i18n: aus
	"schildmacherei": {"name": "Schildmacherei", "r": 2.4, "gruppe": "militaer", "stufe": 2, "rauch": Vector3(0.6, 4.3, -0.95)},  # i18n: aus
	"waffenkammer": {"name": "Waffenkammer", "r": 2.4, "gruppe": "militaer", "stufe": 3},  # i18n: aus
	"signalturm": {"name": "Signalturm", "r": 1.7, "gruppe": "militaer", "stufe": 3, "rauch": Vector3(0, 6.7, 0)},  # i18n: aus
	"reiterstall": {"name": "Reiterstall", "r": 3.1, "gruppe": "militaer", "stufe": 4},  # i18n: aus
	"zeughaus": {"name": "Zeughaus", "r": 3.3, "gruppe": "militaer", "stufe": 5},  # i18n: aus
	# Runde 7: Bürger, Prunk und Zier.
	"kraeutergarten": {"name": "Kräutergarten", "r": 2.4, "gruppe": "zier", "stufe": 1},  # i18n: aus
	"marktsaeule": {"name": "Marktsäule", "r": 1.5, "gruppe": "zier", "stufe": 2},  # i18n: aus
	"torbogen": {"name": "Torbogen", "r": 2.3, "gruppe": "zier", "stufe": 2},  # i18n: aus
	"kapelle": {"name": "Kapelle", "r": 2.6, "gruppe": "dorf", "stufe": 3},  # i18n: aus
	"goepel": {"name": "Göpelmühle", "r": 2.9, "gruppe": "arbeit", "stufe": 3},  # i18n: aus
	"buehne": {"name": "Theaterbühne", "r": 2.8, "gruppe": "zier", "stufe": 3},  # i18n: aus
	"zunfthaus": {"name": "Zunfthaus", "r": 2.7, "gruppe": "dorf", "stufe": 4},  # i18n: aus
	"badehaus": {"name": "Badehaus", "r": 2.8, "gruppe": "dorf", "stufe": 4, "rauch": Vector3(1.75, 3.7, -1.32)},  # i18n: aus
	"denkmal": {"name": "Denkmal", "r": 1.7, "gruppe": "zier", "stufe": 4},  # i18n: aus
	"gildenhalle": {"name": "Gildenhalle", "r": 3.5, "gruppe": "dorf", "stufe": 5, "rauch": Vector3(-2.0, 7.15, -0.9)},  # i18n: aus
}

## Farben der vier Völker (Stand data/balance.json); nur für die Zuordnung Farbe -> Volk und die Demo.
const VOELKER := {
	"handelsliga": Color("#E07A2E"),
	"bergvolk": Color("#76132F"),
	"waldlaeufer": Color("#FFAEC9"),
	"seefahrerbund": Color("#2F62AE"),
}

## Holz, Putz, Stein und Bretter je Volk: leicht verschieden, damit ein Dorf stimmig und doch eigen wirkt.
const BAUART := {
	"handelsliga": {"holz": Color("#6b4d34"), "putz": Color("#efe2c0"), "stein": Color("#cfc6b4"), "planke": Color("#b08a5e")},
	"bergvolk": {"holz": Color("#54402f"), "putz": Color("#dbd4c6"), "stein": Color("#bdb5a8"), "planke": Color("#9a7654")},
	"waldlaeufer": {"holz": Color("#7a5a3a"), "putz": Color("#e6dfc0"), "stein": Color("#cdc7b0"), "planke": Color("#b89468")},
	"seefahrerbund": {"holz": Color("#5e5048"), "putz": Color("#f1ebe0"), "stein": Color("#c9c6bd"), "planke": Color("#a89274")},
}

const SCHNITT_SHADER := """
shader_type spatial;
// Beide Seiten zeichnen: Am Schnitt blickt man ins Innere, das Gebäude soll nicht hohl wirken.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Höhe über dem Boden des Gebäudes, ab der nichts mehr gezeichnet wird (Bau wächst aus dem Boden).
uniform float cut = 1000.0;
varying vec3 tint;
varying float hoehe;
void vertex() {
	hoehe = VERTEX.y;
	vec3 c = COLOR.rgb;
	tint = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	if (hoehe > cut) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = FRONT_FACING ? tint : tint * 0.8;
	ROUGHNESS = 1.0;
}
"""

static var _cache := {}
static var _mat: StandardMaterial3D
static var _shader: Shader


## Welches Volk trägt diese Farbe (das nächstliegende)?
static func volk_von(farbe: Color) -> String:
	var best := ""
	var best_d := INF
	for id in VOELKER:
		var c: Color = VOELKER[id]
		var d := Vector3(c.r - farbe.r, c.g - farbe.g, c.b - farbe.b).length_squared()
		if d < best_d:
			best_d = d
			best = id
	return best


## Stil eines Volks: Dach und Akzent aus der Volksfarbe (gedeckt und in der Helligkeit angeglichen), dazu seine Bauart.
static func stil(farbe: Color, volk := "") -> Dictionary:
	if volk == "":
		volk = volk_von(farbe)
	var out: Dictionary = (BAUART[volk] as Dictionary).duplicate()
	var dach := farbe
	dach.s *= 0.74
	dach.v = lerpf(dach.v, 0.74, 0.5)
	out["dach"] = dach
	out["dach2"] = dach.darkened(0.14)
	out["akzent"] = farbe.lerp(Color("#efe4c8"), 0.12)
	out["volk"] = volk
	return out


static func _bauen(typ: String, farbe: Color, stufe: int) -> Dictionary:
	var key := "%s|%s|%d" % [typ, farbe.to_html(), stufe]
	if _cache.has(key):
		return _cache[key]
	var b := Kit.new(stil(farbe), stufe)
	match typ:
		"dorfplatz":
			Zivil.dorfplatz(b)
		"huette", "wohnhaus_klein":
			Zivil.wohnhaus_klein(b)
		"wohnhaus_mittel":
			Zivil.wohnhaus_mittel(b)
		"wohnhaus_gross":
			Zivil.wohnhaus_gross(b)
		"lager":
			Zivil.lagerhaus(b)
		"holzfaeller":
			Zivil.holzfaeller(b)
		"bergwerk":
			Zivil.bergwerk(b)
		"lehmhuette":
			Zivil.lehmhuette(b)
		"acker":
			Zivil.kornmuehle(b)
		"pferch":
			Zivil.schafstall(b)
		"schmiede":
			Militaer.schmiede(b)
		"kaserne":
			Militaer.kaserne(b)
		"wachturm":
			Militaer.wachturm(b)
		"palisade":
			Militaer.palisade(b)
		"palisadentor":
			Militaer.palisadentor(b)
		"steinmauer":
			Neu.steinmauer(b)
		"steinmauertor":
			Neu.steinmauertor(b)
		"steinturm":
			Neu.steinturm(b)
		"eckturm":
			Neu.eckturm(b)
		"markt":
			Neu.markt(b)
		"brunnen":
			Neu.brunnen(b)
		"werkstatt":
			Neu.werkstatt(b)
		"taverne":
			Neu.taverne(b)
		"kornspeicher":
			Runde3.kornspeicher(b)
		"jaegerhuette":
			Runde3.jaegerhuette(b)
		"ziegelei":
			Runde3.ziegelei(b)
		"heilerhaus":
			Runde3.heilerhaus(b)
		"bauernkate":
			Runde4.bauernkate(b)
		"reihenhaus":
			Runde4.reihenhaus(b)
		"stadthaus":
			Runde4.stadthaus(b)
		"rundhaus":
			Runde4.rundhaus(b)
		"herrenhaus":
			Runde4.herrenhaus(b)
		"speicherhaus":
			Runde4.speicherhaus(b)
		"backhaus":
			Runde4.backhaus(b)
		"koehlerei":
			Runde5.koehlerei(b)
		"imkerei":
			Runde5.imkerei(b)
		"weberei":
			Runde5.weberei(b)
		"toepferei":
			Runde5.toepferei(b)
		"steinmetz":
			Runde5.steinmetz(b)
		"saegewerk":
			Runde5.saegewerk(b)
		"raeucherhaus":
			Runde5.raeucherhaus(b)
		"gerberei":
			Runde5.gerberei(b)
		"brauerei":
			Runde5.brauerei(b)
		"uebungsplatz":
			Runde6.uebungsplatz(b)
		"bogenturm":
			Runde6.bogenturm(b)
		"schildmacherei":
			Runde6.schildmacherei(b)
		"waffenkammer":
			Runde6.waffenkammer(b)
		"signalturm":
			Runde6.signalturm(b)
		"reiterstall":
			Runde6.reiterstall(b)
		"zeughaus":
			Runde6.zeughaus(b)
		"kraeutergarten":
			Runde7.kraeutergarten(b)
		"marktsaeule":
			Runde7.marktsaeule(b)
		"torbogen":
			Runde7.torbogen(b)
		"kapelle":
			Runde7.kapelle(b)
		"goepel":
			Runde7.goepel(b)
		"buehne":
			Runde7.buehne(b)
		"zunfthaus":
			Runde7.zunfthaus(b)
		"badehaus":
			Runde7.badehaus(b)
		"denkmal":
			Runde7.denkmal(b)
		"gildenhalle":
			Runde7.gildenhalle(b)
		"wahrzeichen":
			Wahrzeichen.bauen(b, b.s.volk)
		_:
			if typ.begins_with("wahrzeichen_"):
				Wahrzeichen.bauen(b, typ.trim_prefix("wahrzeichen_"))
			else:
				push_error("Gebaeude: unbekannter Typ „%s“" % typ)  # i18n: aus
				Zivil.wohnhaus_klein(b)
	var m := b.mesh()
	var out := {"mesh": m, "hoehe": m.get_aabb().end.y, "flaeche": b.fl, "dreiecke": b.dreiecke}
	_cache[key] = out
	return out


## Fertiges Gebäude. Ein Mesh mit einer Fläche; je Typ und Farbe nur einmal gebaut.
static func mesh(typ: String, volksfarbe: Color) -> Mesh:
	return _bauen(typ, volksfarbe, FERTIG).mesh


## Gebäude in einem Bau-Zustand: 0 Grundriss, 1 halbfertig, 2 fertig.
static func mesh_stufe(typ: String, volksfarbe: Color, stufe: int) -> Mesh:
	return _bauen(typ, volksfarbe, clampi(stufe, GRUNDRISS, FERTIG)).mesh


## Höhe des fertigen Gebäudes (für den Schnitt: cut = fortschritt * hoehe).
static func hoehe(typ: String, volksfarbe: Color) -> float:
	return _bauen(typ, volksfarbe, FERTIG).hoehe


## Grundfläche (X, Z) des Bauplatzes.
static func flaeche(typ: String) -> Vector2:
	return _bauen(typ, VOELKER.handelsliga, FERTIG).flaeche


static func radius(typ: String) -> float:
	return float((ARTEN.get(typ, {}) as Dictionary).get("r", 2.5))


## Wo am fertigen Bau Rauch aufsteigt (Schlot der Ziegelei), im Bezug des Gebäudes; Vector3.ZERO = kein Rauch.
static func rauch(typ: String) -> Vector3:
	return (ARTEN.get(typ, {}) as Dictionary).get("rauch", Vector3.ZERO)


## Ab welcher Rathaus-Stufe (1–5) die Art freigeschaltet ist; Arten ohne Angabe gibt es von Anfang an.
static func rathausstufe(typ: String) -> int:
	return int((ARTEN.get(typ, {}) as Dictionary).get("stufe", 1))


static func name_von(typ: String) -> String:
	return str((ARTEN.get(typ, {}) as Dictionary).get("name", typ))


## Das eine Material aller Gebäude: Die Farben stehen an den Ecken.
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 1.0
		_mat.metallic_specular = 0.0
	return _mat


## Eigenes Material je Baustelle: Uniform „cut“ = Höhe, über der das Gebäude noch unsichtbar ist.
static func material_schnitt(cut := 1000.0) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SCHNITT_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("cut", cut)
	return m


## Fertiger Knoten für Demo und Vorschau.
static func knoten(typ: String, volksfarbe: Color, stufe := FERTIG) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_stufe(typ, volksfarbe, stufe)
	mi.material_override = material()
	return mi


# --- Ausbau-Stufen (sichtbare Aufwertung) -----------------------------------------
# Nicht zu verwechseln mit mesh_stufe() (Bau-Fortschritt 0–2) und rathausstufe() (Freischaltung): Hier geht es um
# die Stufe eines fertigen Gebäudes im Spiel (lvl 1 … max). Stufe 1 ist immer genau mesh(typ, volksfarbe).

## Höchste Ausbau-Stufe des Typs mit eigenem Modell (1 = keine Ausbau-Variante).
static func max_ausbau(typ: String) -> int:
	return int(Ausbau.STUFEN.get(typ, 1))


static func _ausbau(typ: String, farbe: Color, stufe: int) -> Dictionary:
	var n := clampi(stufe, 1, max_ausbau(typ))
	if n <= 1:
		var eins := _bauen(typ, farbe, FERTIG)
		if not eins.has("rauch"):
			eins["rauch"] = rauch(typ)
		return eins
	var key := "%s|%s|a%d" % [typ, farbe.to_html(), n]
	if _cache.has(key):
		return _cache[key]
	var b := Kit.new(stil(farbe), FERTIG)
	var qualm: Vector3 = Ausbau.bauen(b, typ, n)
	var m := b.mesh()
	var out := {"mesh": m, "hoehe": m.get_aabb().end.y, "flaeche": b.fl, "dreiecke": b.dreiecke, "rauch": qualm}
	_cache[key] = out
	return out


## Sichtbar aufgewertetes, fertiges Modell der Ausbau-Stufe (1 … max_ausbau(typ)); je Typ, Farbe und Stufe einmal
## gebaut. Stufen außerhalb werden geklemmt; Typen ohne Ausbau-Variante liefern in jeder Stufe mesh(typ, farbe).
static func mesh_ausbau(typ: String, volksfarbe: Color, stufe: int) -> Mesh:
	return _ausbau(typ, volksfarbe, stufe).mesh


## Höhe des Modells der Ausbau-Stufe (für den Schnitt beim Umbau: cut = fortschritt * hoehe_ausbau(…)).
static func hoehe_ausbau(typ: String, volksfarbe: Color, stufe: int) -> float:
	return _ausbau(typ, volksfarbe, stufe).hoehe


## Wo am Modell der Ausbau-Stufe Rauch aufsteigt (über dem Kaminkopf); Vector3.ZERO = kein Rauch. Stufe 1 = rauch(typ).
static func rauch_ausbau(typ: String, stufe: int) -> Vector3:
	return _ausbau(typ, VOELKER.handelsliga, stufe).rauch


## Kurzer Text, was die Ausbau-Stufe gegenüber der vorigen zeigt (für Demo und Doku); Stufe 1 und Typen ohne
## Ausbau: leer.
static func ausbau_text(typ: String, stufe: int) -> String:
	var texte: Array = Ausbau.BESCHREIBUNG.get(typ, [])
	var n := clampi(stufe, 1, max_ausbau(typ))
	return str(texte[n - 2]) if n >= 2 and n - 2 < texte.size() else ""


## Fertiger Knoten einer Ausbau-Stufe für Demo und Vorschau.
static func knoten_ausbau(typ: String, volksfarbe: Color, stufe: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_ausbau(typ, volksfarbe, stufe)
	mi.material_override = material()
	return mi
